// Streams the state of the job queue: one JSON line on stdout per change.
//
// The numbers are simulated. To go live, replace newQueue and queue.tick with
// reads from the real queue and keep the shape of snapshot.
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
	historyMinutes = 30
	targetDepth    = 120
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
	rng      *rand.Rand
	depth    int
	finished [60]int // jobs finished in each of the last 60 seconds
	next     int     // slot of finished to overwrite next
	history  []point
}

func minuteLabel(t time.Time) string { return t.Format("15:04") }

// newQueue starts with a full history so the chart is not empty at first.
func newQueue(now time.Time) *queue {
	q := &queue{
		rng:   rand.New(rand.NewSource(now.UnixNano())),
		depth: targetDepth,
	}
	for i := range q.finished {
		q.finished[i] = q.rng.Intn(5)
	}
	for ago := historyMinutes - 1; ago >= 0; ago-- {
		q.depth += q.rng.Intn(31) - 15 + (targetDepth-q.depth)/8
		if q.depth < 0 {
			q.depth = 0
		}
		at := now.Add(-time.Duration(ago) * time.Minute)
		q.history = append(q.history, point{minuteLabel(at), q.depth})
	}
	return q
}

// tick advances the simulation by one second.
func (q *queue) tick(now time.Time) {
	arrived := q.rng.Intn(5)
	// Drift back towards the target so depth does not wander off.
	if q.depth < targetDepth && q.rng.Intn(4) == 0 {
		arrived++
	}
	done := q.rng.Intn(5)
	if q.depth > targetDepth && q.rng.Intn(4) == 0 {
		done++
	}
	if done > q.depth+arrived {
		done = q.depth + arrived
	}
	q.depth += arrived - done
	q.finished[q.next] = done
	q.next = (q.next + 1) % len(q.finished)

	// The last point is the current minute and follows the live depth.
	label := minuteLabel(now)
	last := len(q.history) - 1
	if q.history[last].Minute == label {
		q.history[last].Depth = q.depth
		return
	}
	q.history = append(q.history, point{label, q.depth})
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
	q := newQueue(time.Now())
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
		// os.Stdout is unbuffered, so each line reaches the hub at once.
		if _, err := fmt.Fprintf(os.Stdout, "%s\n", line); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	emit()
	ticker := time.NewTicker(time.Second)
	defer ticker.Stop()
	for now := range ticker.C {
		q.tick(now)
		emit()
	}
}
