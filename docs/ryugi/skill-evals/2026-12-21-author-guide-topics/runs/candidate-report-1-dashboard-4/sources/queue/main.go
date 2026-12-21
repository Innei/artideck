// Streams the state of a simulated job queue: one JSON line on stdout each time
// it changes. To show a real queue, replace step with a read of that queue.
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math"
	"math/rand"
	"os"
	"time"
)

const historyMinutes = 30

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
	finished [60]int // jobs finished in each of the last 60 seconds
	history  []point
}

// step advances the simulation by the one second that ends at t.
func (q *queue) step(t time.Time) {
	wave := 1.5 * math.Sin(2*math.Pi*float64(t.Unix()%900)/900)
	arrived := int(math.Round(4 + wave + 2*rand.Float64()))
	done := int(math.Round(2 + 2*rand.Float64() + float64(q.depth)/60))

	q.depth += arrived
	if done > q.depth {
		done = q.depth
	}
	q.depth -= done
	q.finished[t.Unix()%60] = done

	// The current minute's point follows the depth until the minute ends.
	minute := t.Format("15:04")
	if n := len(q.history); n > 0 && q.history[n-1].Minute == minute {
		q.history[n-1].Depth = q.depth
		return
	}
	q.history = append(q.history, point{minute, q.depth})
	if len(q.history) > historyMinutes {
		q.history = q.history[1:]
	}
}

func (q *queue) snapshot() snapshot {
	total := 0
	for _, n := range q.finished {
		total += n
	}
	return snapshot{Depth: q.depth, PerMinute: total, History: q.history}
}

func main() {
	q := &queue{depth: 120}
	// Start in the past so the first line already carries a full history.
	last := time.Now().Truncate(time.Second).Add(-historyMinutes * time.Minute)
	var printed []byte

	update := func() {
		now := time.Now().Truncate(time.Second)
		for last.Before(now) {
			last = last.Add(time.Second)
			q.step(last)
		}
		line, err := json.Marshal(q.snapshot())
		if err != nil {
			fmt.Fprintln(os.Stderr, "encode:", err)
			os.Exit(1)
		}
		if bytes.Equal(line, printed) {
			return
		}
		// os.Stdout is unbuffered, so each line leaves at once.
		if _, err := os.Stdout.Write(append(line, '\n')); err != nil {
			fmt.Fprintln(os.Stderr, "write:", err)
			os.Exit(1)
		}
		printed = line
	}

	update()
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for range ticker.C {
		update()
	}
}
