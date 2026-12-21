// Streams the state of a simulated job queue: one JSON line on stdout each time
// it changes. To use a real queue, replace step with reads from it.
package main

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"time"
)

const (
	historyMinutes = 60
	windowSeconds  = 60
	minuteFormat   = "15:04"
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

type queue struct {
	depth    int
	finished [windowSeconds]int // jobs finished in each of the last 60 seconds
	next     int                // slot of finished to overwrite
	history  []point
}

// step advances the queue by one second.
func (q *queue) step() {
	arrived, done := rand.Intn(5), rand.Intn(5)
	// Lean back toward a normal depth so the walk does not drift away.
	if q.depth < 60 {
		arrived++
	} else if q.depth > 160 {
		done++
	}
	if done > q.depth+arrived {
		done = q.depth + arrived
	}
	q.depth += arrived - done
	q.finished[q.next] = done
	q.next = (q.next + 1) % windowSeconds
}

func (q *queue) perMinute() int {
	total := 0
	for _, n := range q.finished {
		total += n
	}
	return total
}

// record keeps the latest depth of each minute, for the last hour.
func (q *queue) record(now time.Time) {
	minute := now.Format(minuteFormat)
	if n := len(q.history); n > 0 && q.history[n-1].Minute == minute {
		q.history[n-1].Depth = q.depth
		return
	}
	q.history = append(q.history, point{Minute: minute, Depth: q.depth})
	if len(q.history) > historyMinutes {
		q.history = q.history[len(q.history)-historyMinutes:]
	}
}

func main() {
	q := &queue{depth: 110}

	// Simulate the past hour so the chart is full from the first line.
	now := time.Now()
	for s := historyMinutes*60 - 1; s >= 0; s-- {
		q.step()
		q.record(now.Add(-time.Duration(s) * time.Second))
	}

	// Stdout is unbuffered here, so each Encode sends a whole line at once.
	out := json.NewEncoder(os.Stdout)
	emit := func() {
		if err := out.Encode(snapshot{q.depth, q.perMinute(), q.history}); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}
	emit()

	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for range ticker.C {
		depth, rate, last := q.depth, q.perMinute(), q.history[len(q.history)-1]
		q.step()
		q.record(time.Now())
		if q.depth != depth || q.perMinute() != rate || q.history[len(q.history)-1] != last {
			emit()
		}
	}
}
