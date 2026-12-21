// Streams the state of a simulated job queue: one JSON line whenever it changes.
// To go live, replace simulator.step with reads from the real queue.
package main

import (
	"encoding/json"
	"fmt"
	"math"
	"math/rand"
	"os"
	"time"
)

const (
	historyMinutes = 30
	startDepth     = 45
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

type simulator struct {
	depth     int
	finished  [60]int // jobs finished in each of the last 60 seconds
	perMinute int
	history   []point
}

// draw returns a random count from 0 to 10 with the given mean.
func draw(mean float64) int {
	n := 0
	for i := 0; i < 10; i++ {
		if rand.Float64() < mean/10 {
			n++
		}
	}
	return n
}

// step advances the queue by the second at now and reports whether it changed.
func (s *simulator) step(now time.Time) bool {
	depth, perMinute := s.depth, s.perMinute

	// Arrivals swell and ebb over about 12 minutes; workers speed up with a backlog.
	arrived := draw(2.2 + 0.7*math.Sin(float64(now.Unix())/115))
	done := draw(math.Min(1.3+float64(s.depth)/50, 6))
	if done > s.depth+arrived {
		done = s.depth + arrived
	}
	s.depth += arrived - done

	slot := now.Unix() % 60
	s.perMinute += done - s.finished[slot]
	s.finished[slot] = done

	// The current minute's point follows the depth until the minute ends.
	minute := now.Format("15:04")
	last := len(s.history) - 1
	newMinute := last < 0 || s.history[last].Minute != minute
	if newMinute {
		s.history = append(s.history, point{Minute: minute, Depth: s.depth})
		if len(s.history) > historyMinutes {
			s.history = s.history[1:]
		}
	} else {
		s.history[last].Depth = s.depth
	}

	return newMinute || s.depth != depth || s.perMinute != perMinute
}

func main() {
	// os.Stdout is unbuffered, so each line reaches the hub at once.
	out := json.NewEncoder(os.Stdout)
	emit := func(s *simulator) {
		if err := out.Encode(snapshot{s.depth, s.perMinute, s.history}); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	// Play the past minutes first, so the chart opens with a full history.
	sim := &simulator{depth: startDepth}
	now := time.Now()
	for t := now.Add(-(historyMinutes - 1) * time.Minute); !t.After(now); t = t.Add(time.Second) {
		sim.step(t)
	}
	emit(sim)

	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for t := range ticker.C {
		if sim.step(t) {
			emit(sim)
		}
	}
}
