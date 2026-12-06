const [origin, token, team] = process.argv.slice(2);
if (!origin || !token || !team) {
  console.error('usage: node ios/scripts/seed-dashboard.ts <origin> <api token> <team space id>');
  process.exit(1);
}

const headers = { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' };

const hashOf = async (data: string) =>
  [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(data)))]
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');

async function call(path: string, init: RequestInit) {
  const res = await fetch(`${origin}${path}`, init);
  const body = (await res.json().catch(() => null)) as Record<string, any> | null;
  return { status: res.status, body };
}

async function create(type: string, extra: Record<string, unknown> = {}) {
  const made = await call('/api/artifacts', { method: 'POST', headers, body: JSON.stringify({ type, visibility: 'private', ...extra }) });
  if (made.status !== 200) throw new Error(`create ${type}: ${made.status} ${JSON.stringify(made.body)}`);
  return made.body!.id as string;
}

async function publish(id: string, title: string, files: Record<string, string>, payload: unknown) {
  const manifest = await Promise.all(Object.entries(files).map(async ([path, data]) => ({ path, hash: await hashOf(data) })));
  const body = JSON.stringify({ title, payload, files: manifest });
  let done = await call(`/api/artifacts/${id}/versions`, { method: 'POST', headers, body });
  if (done.status === 409 && Array.isArray(done.body?.missing)) {
    const byHash = new Map(await Promise.all(Object.values(files).map(async (data) => [await hashOf(data), data] as const)));
    for (const hash of done.body!.missing as string[])
      await fetch(`${origin}/api/artifacts/${id}/blobs/${hash}`, { method: 'PUT', headers: { Authorization: headers.Authorization }, body: byHash.get(hash)! });
    done = await call(`/api/artifacts/${id}/versions`, { method: 'POST', headers, body });
  }
  if (done.status !== 200) throw new Error(`publish ${title}: ${done.status} ${JSON.stringify(done.body)}`);
  return id;
}

const paragraph = (text: string) => ({
  type: 'paragraph',
  version: 1,
  children: [{ type: 'text', version: 1, text, format: 0, style: '', mode: 'normal', detail: 0 }],
});
const doc = (title: string, text: string) => ({
  title,
  state: { root: { type: 'root', version: 1, children: [paragraph(text)] } },
});

async function document(title: string, project: string | undefined, text: string, space?: string) {
  const id = await create('document', { ...(project ? { project } : {}), ...(space ? { space } : {}) });
  return publish(id, title, { 'doc.xml': `<doc><p>${text}</p></doc>` }, doc(title, text));
}

const ids = {
  retry: await document('Retry policy', 'innei/ryugi-cloud', 'Retry failed delivery at most three times.'),
  sync: await document('Sync diagram notes', undefined, 'How the hub and Cloud trade edits.'),
  hero: await publish(await create('html', { project: 'innei/artideck' }), 'Landing hero', { 'index.html': '<title>Landing hero</title><h1>Hero</h1>' }, { title: 'Landing hero' }),
  dashboard: await document('iOS dashboard', 'innei/ryugi-cloud', 'The signed-in library on the phone.'),
  draft: await create('document', { project: 'innei/artideck' }),
  draftVerify: await create('verify', { project: 'innei/artideck' }),
  roadmap: await document('Team roadmap', 'acme/web', 'What the team ships next.', team),
};
console.log(JSON.stringify(ids));
