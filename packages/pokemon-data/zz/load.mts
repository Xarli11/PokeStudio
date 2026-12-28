// Temporal: carga completa desde una instantánea de PokeAPI/api-data. KILL_AT=n => SIGKILL antes de la escritura n.
import { readFileSync } from 'node:fs';
import { createClient } from '@supabase/supabase-js';
import { createPokeApiClient } from '../src/pokeapi-client';
import { fetchAndNormalize } from '../src/pipeline';
import { validateExploreDataset } from '../src/validate';
import { persistDataset } from '../src/persist';
const dir = process.argv[2]!; const killAt = Number(process.env.KILL_AT ?? 0); const dry = process.env.DRY === '1';
const BASE = 'https://pokeapi.co/api/v2/';
const read = (p: string) => JSON.parse(readFileSync(`${dir}/${p}/index.json`, 'utf8').replaceAll('"/api/v2/', `"${BASE}`));
const cache = { async get(url: string) {
  if (!url.startsWith(BASE)) throw new Error('URL inesperada ' + url);
  const [res, id] = url.slice(BASE.length).split('?')[0]!.split('/').filter(Boolean);
  if (!id) return read(res!);
  if (/^\d+$/.test(id)) return read(`${res}/${id}`);
  const ref = read(res!).results.find((r: any) => r.name === id); if (!ref) throw new Error('sin ' + url);
  return read(ref.url.slice(BASE.length).replace(/\/$/, ''));
}, async set() {} };
const api = createPokeApiClient({ cache }); const r = await fetchAndNormalize(api, { concurrency: 12 });
const dataset: any = { ...r, provenance: { sourceId: 'pokeapi', sourceUrl: 'https://pokeapi.co/api/v2', license: 'BSD-3-Clause (PokéAPI data license)', fetchedAt: new Date().toISOString(), importerVersion: '1.0.0-phase-1b' } };
const issues = validateExploreDataset(dataset);
console.log(`peticiones de red ${api.requestCount()}; fallos ${r.normalizationFailures.length}; incidencias ${issues.length}; aprendizajes ${r.learnsetEntries.length}; máquinas ${r.machines.length}`, issues.slice(0, 5));
if (issues.length || r.normalizationFailures.length || api.requestCount()) process.exit(3);
if (dry) process.exit(0);
if (!['127.0.0.1', 'localhost'].includes(new URL(process.env.SUPABASE_URL!).hostname)) throw new Error('solo base local');
let writes = 0; const t = Date.now();
const client: any = createClient(process.env.SUPABASE_URL!, process.env.SUPABASE_SECRET_KEY!, { auth: { autoRefreshToken: false, persistSession: false }, global: { fetch: async (i: any, o: any) => {
  if (!['GET', 'HEAD'].includes(o?.method ?? 'GET') && ++writes === killAt) { console.log(`SIGKILL en la escritura ${writes}: ${o.method} ${String(i).split('/rest/v1/')[1]!.split('?')[0]}`); process.kill(process.pid, 'SIGKILL'); await new Promise(() => {}); }
  return fetch(i, o); } } });
try { await persistDataset(client, dataset); } catch (e) { console.log('ERROR_PERSIST', (e as Error).message); process.exitCode = 4; }
console.log(`persistencia ${((Date.now() - t) / 1000).toFixed(1)}s; escrituras ${writes}; memoria ${Math.round(process.memoryUsage().rss / 1e6)} MB`);
