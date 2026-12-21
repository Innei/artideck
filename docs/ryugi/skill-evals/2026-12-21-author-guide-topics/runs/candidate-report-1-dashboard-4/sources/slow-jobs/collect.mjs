// Prints the five slowest running jobs as [{ id, name, seconds }], slowest first.
// The jobs are simulated: each worker repeats one job, and its run time comes from
// the clock, so a job keeps its id and ages between runs. To show real jobs,
// replace runningJobs with a query of the queue.
const workers = [
  { name: 'video-transcode', duration: 540 },
  { name: 'nightly-export', duration: 420 },
  { name: 'search-reindex', duration: 370 },
  { name: 'invoice-batch', duration: 290 },
  { name: 'thumbnail-batch', duration: 230 },
  { name: 'email-digest', duration: 190 },
  { name: 'webhook-retry', duration: 130 },
  { name: 'cache-warmup', duration: 80 },
];

function runningJobs(now) {
  return workers.map(({ name, duration }, index) => {
    const run = Math.floor(now / duration);
    return {
      id: `job-${1000 + (run % 1000) * workers.length + index}`,
      name,
      seconds: now % duration,
    };
  });
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
