// Prints the five slowest running jobs as [{ id, name, seconds }].
//
// The jobs are simulated. To go live, replace runningJobs with a read from the
// real queue that returns the same fields.

// Each job runs for `lasts` seconds, then starts again under a new id. Run time
// comes from the clock, so it keeps growing from one run of this script to the next.
const JOBS = [
  { key: 'exp', name: 'export-invoices', lasts: 412 },
  { key: 'vid', name: 'transcode-video', lasts: 655 },
  { key: 'idx', name: 'rebuild-search-index', lasts: 538 },
  { key: 'eml', name: 'send-digest-emails', lasts: 187 },
  { key: 'img', name: 'resize-images', lasts: 94 },
  { key: 'crm', name: 'sync-crm-contacts', lasts: 276 },
  { key: 'rpt', name: 'monthly-usage-report', lasts: 349 },
  { key: 'bak', name: 'backup-attachments', lasts: 721 },
];

function runningJobs(nowSeconds) {
  return JOBS.map(({ key, name, lasts }) => ({
    id: `${key}-${Math.floor(nowSeconds / lasts) % 10000}`,
    name,
    seconds: nowSeconds % lasts,
  }));
}

const slowest = runningJobs(Math.floor(Date.now() / 1000))
  .sort((a, b) => b.seconds - a.seconds)
  .slice(0, 5);

console.log(JSON.stringify(slowest));
