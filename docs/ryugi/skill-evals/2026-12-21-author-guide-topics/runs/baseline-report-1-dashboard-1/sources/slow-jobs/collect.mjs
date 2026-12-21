// Prints the five slowest running jobs as [{ id, name, seconds }].
//
// The jobs are simulated. To go live, replace runningJobs with a query of the
// real queue that returns the same fields.

// Each worker repeats one job; `duration` is how many seconds a run takes.
const workers = [
  { name: 'video-transcode', duration: 840 },
  { name: 'nightly-export', duration: 610 },
  { name: 'search-reindex', duration: 470 },
  { name: 'invoice-pdf', duration: 95 },
  { name: 'image-resize', duration: 40 },
  { name: 'email-digest', duration: 180 },
  { name: 'webhook-retry', duration: 260 },
  { name: 'report-rollup', duration: 330 },
];

// Working from the clock keeps a job's id and start time the same across runs.
function runningJobs(now) {
  return workers.map(({ name, duration }, index) => {
    const run = Math.floor(now / duration);
    return {
      id: `job-${index + 1}${String(run % 10000).padStart(4, '0')}`,
      name,
      seconds: now % duration,
    };
  });
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
