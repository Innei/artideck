// Command queue streams the state of a simulated job queue: one JSON line on
// stdout at the start, then one whenever the state changes.
// To go live, replace the body of (*queue).step with reads from the real queue.
package main

import (
	"encoding/json"
	"fmt"
	"math/rand"
	"os"
	"reflect"
	"time"
)

const (
	tick           = 2 * time.Second
	ticksPerMinute = int(time.Minute / tick)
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
	depth    int
	finished []int // jobs finished in each tick of the last minute
	history  []point
}

func newQueue(now time.Time) *queue {
	q := &queue{depth: targetDepth}
	// Invent the past so the chart has a line from the first second.
	for m := historyMinutes - 1; m >= 0; m-- {
		for i := 0; i < ticksPerMinute; i++ {
			q.step(now.Add(-time.Duration(m) * time.Minute))
		}
	}
	return q
}

// step advances the simulation by one tick.
func (q *queue) step(now time.Time) {
	// Arrivals lean towards the target depth, so the queue wanders without
	// running away.
	arrived := rand.Intn(9) + (targetDepth-q.depth)/20
	if arrived < 0 {
		arrived = 0
	}
	finished := rand.Intn(9)
	if finished > q.depth+arrived {
		finished = q.depth + arrived
	}
	q.depth += arrived - finished

	q.finished = append(q.finished, finished)
	if len(q.finished) > ticksPerMinute {
		q.finished = q.finished[1:]
	}

	// The current minute's point follows the depth until the minute ends.
	minute := now.Format("15:04")
	if n := len(q.history); n > 0 && q.history[n-1].Minute == minute {
		q.history[n-1].Depth = q.depth
		return
	}
	q.history = append(q.history, point{Minute: minute, Depth: q.depth})
	if len(q.history) > historyMinutes {
		q.history = q.history[1:]
	}
}

func (q *queue) snapshot() snapshot {
	perMinute := 0
	for _, n := range q.finished {
		perMinute += n
	}
	return snapshot{
		Depth:     q.depth,
		PerMinute: perMinute,
		History:   append([]point{}, q.history...),
	}
}

func main() {
	q := newQueue(time.Now())
	// os.Stdout is unbuffered, so each line reaches the hub at once.
	out := json.NewEncoder(os.Stdout)

	emit := func(s snapshot) {
		if err := out.Encode(s); err != nil {
			fmt.Fprintln(os.Stderr, "write snapshot:", err)
			os.Exit(1)
		}
	}

	last := q.snapshot()
	emit(last)
	for now := range time.Tick(tick) {
		q.step(now)
		if next := q.snapshot(); !reflect.DeepEqual(next, last) {
			emit(next)
			last = next
		}
	}
}
