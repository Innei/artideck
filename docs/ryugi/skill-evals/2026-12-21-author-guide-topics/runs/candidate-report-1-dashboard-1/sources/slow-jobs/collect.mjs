// Prints the five slowest running jobs as [{ id, name, seconds }], slowest first.
// To go live, replace runningJobs with a query to the real queue.

// Each simulated worker repeats one kind of job, which takes `duration` seconds.
const workers = [
  { name: 'export-invoices', duration: 412 },
  { name: 'rebuild-search-index', duration: 655 },
  { name: 'resize-images', duration: 95 },
  { name: 'sync-contacts', duration: 238 },
  { name: 'send-digest', duration: 174 },
  { name: 'transcode-video', duration: 540 },
  { name: 'import-csv', duration: 317 },
  { name: 'generate-report', duration: 286 },
  { name: 'purge-cache', duration: 62 },
  { name: 'backup-database', duration: 723 },
];

// Runs share no state, so a job's id and elapsed time come from the clock:
// the same job keeps its id and grows older from one run to the next.
function runningJobs(now) {
  return workers.map(({ name, duration }, index) => {
    const round = Math.floor(now / duration) % 10000;
    return {
      id: `job-${round * workers.length + index}`,
      name,
      seconds: now % duration,
    };
  });
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
