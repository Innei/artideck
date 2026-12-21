// Streams the state of a simulated job queue: one JSON line on stdout each
// time it changes. To go live, replace step with reads from the real queue.
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"time"
)

const historyMinutes = 60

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
	rng      *rand.Rand
	depth    int
	finished [60]int // jobs finished in each of the last 60 steps
	next     int
	history  []point
}

// step advances the queue by one second. Workers speed up as the queue grows,
// so the depth wanders around 40 instead of running away.
func (q *queue) step(now time.Time) {
	q.depth += q.rng.Intn(9)
	done := q.rng.Intn(5) + q.depth/20
	if done > q.depth {
		done = q.depth
	}
	q.depth -= done
	q.finished[q.next] = done
	q.next = (q.next + 1) % len(q.finished)

	// The newest point follows the current depth until its minute ends.
	minute := now.Format("15:04")
	if last := len(q.history) - 1; last >= 0 && q.history[last].Minute == minute {
		q.history[last].Depth = q.depth
		return
	}
	q.history = append(q.history, point{Minute: minute, Depth: q.depth})
	if len(q.history) > historyMinutes {
		q.history = q.history[len(q.history)-historyMinutes:]
	}
}

func (q *queue) snapshot() snapshot {
	perMinute := 0
	for _, n := range q.finished {
		perMinute += n
	}
	return snapshot{Depth: q.depth, PerMinute: perMinute, History: q.history}
}

func main() {
	q := &queue{rng: rand.New(rand.NewSource(time.Now().UnixNano())), depth: 40}

	// Simulate the past hour first, so the chart opens with a full line.
	now := time.Now()
	for t := now.Add(-historyMinutes * time.Minute); !t.After(now); t = t.Add(time.Second) {
		q.step(t)
	}

	var previous []byte
	emit := func() {
		line, err := json.Marshal(q.snapshot())
		if err != nil {
			fmt.Fprintln(os.Stderr, "encode snapshot:", err)
			os.Exit(1)
		}
		if bytes.Equal(line, previous) {
			return
		}
		previous = line
		// os.Stdout is unbuffered, so each line leaves at once.
		if _, err := fmt.Fprintf(os.Stdout, "%s\n", line); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	emit()
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for t := range ticker.C {
		q.step(t)
		emit()
	}
}
