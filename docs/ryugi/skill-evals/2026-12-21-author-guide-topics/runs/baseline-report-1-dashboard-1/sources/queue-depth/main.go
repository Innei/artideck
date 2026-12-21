// Streams the state of the job queue: one JSON line on stdout per change.
//
// The queue is simulated. To go live, replace step with a read of the real
// queue and drop the warm-up loop in main.
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"time"
)

const (
	historyMinutes = 60
	rateWindow     = 60 // seconds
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
	state    snapshot
	finished [rateWindow]int // jobs finished in each of the last 60 seconds
	next     int
}

// step advances the simulation by one second.
func (q *queue) step(now time.Time) {
	waiting := q.state.Depth + rand.Intn(5)
	done := rand.Intn(4)
	// A deeper queue drains faster, so the depth settles around 50.
	if rand.Intn(100) < q.state.Depth {
		done++
	}
	if done > waiting {
		done = waiting
	}
	q.state.Depth = waiting - done

	q.state.PerMinute += done - q.finished[q.next]
	q.finished[q.next] = done
	q.next = (q.next + 1) % rateWindow

	// The last point follows the current minute until the next one begins.
	minute := now.Format("15:04")
	history := q.state.History
	if n := len(history); n > 0 && history[n-1].Minute == minute {
		history[n-1].Depth = q.state.Depth
		return
	}
	history = append(history, point{Minute: minute, Depth: q.state.Depth})
	if len(history) > historyMinutes {
		history = history[len(history)-historyMinutes:]
	}
	q.state.History = history
}

func main() {
	q := &queue{state: snapshot{Depth: 50}}

	// Simulate the past hour so the chart starts with a full history.
	start := time.Now()
	for s := historyMinutes * 60; s > 0; s-- {
		q.step(start.Add(-time.Duration(s) * time.Second))
	}

	var last []byte
	emit := func() {
		line, err := json.Marshal(q.state)
		if err != nil {
			fmt.Fprintln(os.Stderr, "encode snapshot:", err)
			os.Exit(1)
		}
		if bytes.Equal(line, last) {
			return
		}
		last = line
		// os.Stdout is unbuffered, so each line is sent at once.
		if _, err := os.Stdout.Write(append(line, '\n')); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	emit()
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for now := range ticker.C {
		q.step(now)
		emit()
	}
}
