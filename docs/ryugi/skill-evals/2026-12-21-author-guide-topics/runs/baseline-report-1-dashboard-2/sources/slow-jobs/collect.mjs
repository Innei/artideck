// Prints the five slowest running jobs as [{ id, name, seconds }], slowest first.
// To go live, replace runningJobs with a query to the real queue.

// Each made-up worker repeats one job; `duration` is how many seconds it takes.
const workers = [
  { prefix: 'exp', name: 'Export invoices', duration: 412 },
  { prefix: 'vid', name: 'Transcode video', duration: 655 },
  { prefix: 'idx', name: 'Rebuild search index', duration: 538 },
  { prefix: 'img', name: 'Resize images', duration: 97 },
  { prefix: 'crm', name: 'Sync CRM contacts', duration: 284 },
  { prefix: 'rpt', name: 'Build weekly report', duration: 346 },
  { prefix: 'eml', name: 'Send digest emails', duration: 173 },
  { prefix: 'bak', name: 'Back up database', duration: 721 },
];

// Working from the clock keeps a job's id, and lets its time grow, between runs.
function runningJobs(now) {
  return workers.map(({ prefix, name, duration }) => ({
    id: `${prefix}-${Math.floor(now / duration) % 10000}`,
    name,
    seconds: now % duration,
  }));
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
