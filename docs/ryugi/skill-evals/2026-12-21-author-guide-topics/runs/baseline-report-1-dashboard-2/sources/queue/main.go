// Streams the state of a simulated job queue: one JSON line at the start, then
// one each time the state changes. To go live, replace newSimulation and step
// with reads from the real queue and keep the snapshot shape.
package main

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"time"
)

const (
	historyMinutes = 30
	usualDepth     = 120
)

type point struct {
	Minute string `json:"minute"`
	Depth  int    `json:"depth"`
}

type snapshot struct {
	Depth     int     `json:"depth"`
	PerMinute int     `json:"perMinute"`
	History   []point `json:"history"`
}

type simulation struct {
	snapshot
	finished [60]int // jobs finished in each of the last 60 seconds
	second   int     // slot of finished to overwrite next
}

func minuteLabel(t time.Time) string {
	return t.Format("15:04")
}

// newSimulation makes up the past half hour so the chart starts full.
func newSimulation(now time.Time) *simulation {
	s := &simulation{}
	depth := usualDepth
	for ago := historyMinutes - 1; ago >= 0; ago-- {
		depth = max(0, depth+rand.Intn(31)-15+(usualDepth-depth)/8)
		at := now.Add(-time.Duration(ago) * time.Minute)
		s.History = append(s.History, point{minuteLabel(at), depth})
	}
	s.Depth = depth
	for i := range s.finished {
		s.finished[i] = rand.Intn(9)
		s.PerMinute += s.finished[i]
	}
	return s
}

// step advances the queue by one second and reports whether anything changed.
func (s *simulation) step(now time.Time) bool {
	oldDepth, oldPerMinute := s.Depth, s.PerMinute

	arrived := rand.Intn(9)
	// Workers speed up on a long queue and slow down on a short one.
	capacity := max(0, rand.Intn(9)+(s.Depth-usualDepth)/20)
	done := min(capacity, s.Depth+arrived)
	s.Depth += arrived - done

	s.PerMinute += done - s.finished[s.second]
	s.finished[s.second] = done
	s.second = (s.second + 1) % len(s.finished)

	// The last point follows the current minute until the next one begins.
	label := minuteLabel(now)
	last := len(s.History) - 1
	newMinute := s.History[last].Minute != label
	if newMinute {
		s.History = append(s.History[1:], point{label, s.Depth})
	} else {
		s.History[last].Depth = s.Depth
	}

	return newMinute || s.Depth != oldDepth || s.PerMinute != oldPerMinute
}

func main() {
	// Encode writes straight to stdout, unbuffered, and ends each value with a newline.
	out := json.NewEncoder(os.Stdout)
	emit := func(s snapshot) {
		if err := out.Encode(s); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	sim := newSimulation(time.Now())
	emit(sim.snapshot)

	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for now := range ticker.C {
		if sim.step(now) {
			emit(sim.snapshot)
		}
	}
}
