// Prints the five slowest jobs as [{ id, name, seconds }], slowest first.
// To go live, replace runningJobs() with a query to the real queue.

// Each simulated worker repeats one job; `lasts` is how many seconds it takes.
const workers = [
  { name: 'video-transcode', lasts: 610 },
  { name: 'nightly-export', lasts: 480 },
  { name: 'search-reindex', lasts: 390 },
  { name: 'invoice-pdf', lasts: 95 },
  { name: 'image-resize', lasts: 40 },
  { name: 'email-digest', lasts: 150 },
  { name: 'webhook-retry', lasts: 210 },
  { name: 'backup-verify', lasts: 540 },
];

// Worked out from the clock, so a job keeps its id and ages between runs.
function runningJobs(now) {
  return workers.map(({ name, lasts }, index) => {
    const run = Math.floor(now / lasts);
    return {
      id: `job-${(run % 10000) * workers.length + index}`,
      name,
      seconds: now % lasts,
    };
  });
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
