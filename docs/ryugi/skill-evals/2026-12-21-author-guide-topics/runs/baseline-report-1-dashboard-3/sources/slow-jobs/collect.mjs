// Prints the five slowest running jobs as [{ id, name, seconds }], slowest first.
// The jobs are simulated: each worker repeats one job, and the clock alone decides
// how far along it is, so run times grow steadily from one run to the next.
// To use real jobs, replace `running` with a query of the queue.
const workers = [
  { key: 'A', name: 'Export invoices', duration: 412 },
  { key: 'B', name: 'Resize images', duration: 95 },
  { key: 'C', name: 'Rebuild search index', duration: 684 },
  { key: 'D', name: 'Send digest emails', duration: 238 },
  { key: 'E', name: 'Sync customers', duration: 327 },
  { key: 'F', name: 'Transcode video', duration: 541 },
  { key: 'G', name: 'Generate report', duration: 176 },
  { key: 'H', name: 'Import CSV', duration: 289 },
];

const now = Math.floor(Date.now() / 1000);

const running = workers.map(({ key, name, duration }) => ({
  id: `${key}-${Math.floor(now / duration) % 10000}`,
  name,
  seconds: now % duration,
}));

const slowest = running.sort((a, b) => b.seconds - a.seconds).slice(0, 5);

console.log(JSON.stringify(slowest));
