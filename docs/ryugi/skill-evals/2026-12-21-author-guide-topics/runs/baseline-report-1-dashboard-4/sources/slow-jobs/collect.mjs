// Prints the five slowest running jobs as [{ id, name, seconds }].
// The jobs are simulated: each kind restarts every `lasts` seconds, so run times
// grow between runs of this script. To go live, replace `running` with a real query.
const kinds = [
  { prefix: 'exp', name: 'Export customer data', lasts: 540 },
  { prefix: 'vid', name: 'Transcode video', lasts: 420 },
  { prefix: 'idx', name: 'Rebuild search index', lasts: 380 },
  { prefix: 'inv', name: 'Generate invoices', lasts: 290 },
  { prefix: 'rpt', name: 'Build weekly report', lasts: 240 },
  { prefix: 'img', name: 'Resize images', lasts: 170 },
  { prefix: 'syn', name: 'Sync CRM contacts', lasts: 130 },
  { prefix: 'eml', name: 'Send email batch', lasts: 90 },
];

const now = Math.floor(Date.now() / 1000);

const running = kinds.map(({ prefix, name, lasts }, index) => {
  const clock = now + index * 97; // offset, so the kinds do not restart together
  const run = Math.floor(clock / lasts) % 10000;
  return {
    id: `${prefix}-${String(run).padStart(4, '0')}`,
    name,
    seconds: clock % lasts,
  };
});

const slowest = running.sort((a, b) => b.seconds - a.seconds).slice(0, 5);

console.log(JSON.stringify(slowest));
