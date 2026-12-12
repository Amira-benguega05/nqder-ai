// Evaluation runner (AI-06 / DT-03). Reports real numbers with sample size.
//   npm run ai:eval                      offline mock (free)
//   npm run ai:eval -- --live            real model: 1 API call per case
//   npm run ai:eval -- --live --file heldout_m6_search.json,heldout_m6_inspect.json --delay 1500
// Expectations: observation {feature_id, polarity?, value?}; request "feature/kind", "a/b|c/d" (any of), "feature/*";
// must_not {feature_id, polarity?, with_value?}; no_claims = no positive/negative observation and no value.
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { arg, readImage } from './env.mjs';
import { createAi, createProvider } from '../../src/ai/index.js';
import { readConfig } from '../../src/ai/provider.js';
import { MockProvider } from '../../src/ai/mock.js';
import { loadRegistry } from '../../src/ai/registry.js';
import type { Observation, ProfileNeed, Section } from '../../src/ai/types.js';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
// --dir <path from repo root>: read cases there and save results in <dir>/results (e.g. a git-ignored local set).
const casesDir = resolve(root, arg('dir') ?? 'data/eval_cases');
const live = process.argv.includes('--live');
const only = arg('only');
const fileFilter = arg('file');
// Free tier: about 15 requests per minute, so live runs default to one call every 4.5 s.
const delay = Number(arg('delay') ?? (live ? 4500 : 0));
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

const reg = loadRegistry();
const provider = live ? createProvider({ ...readConfig(), provider: 'gemini' }, reg) : new MockProvider(reg);
const ai = createAi({ provider, registry: reg });

const wanted = fileFilter ? fileFilter.split(',') : null;
const ids = arg('ids')?.split(',') ?? null; // e.g. --ids insp-009,insp-014 to recheck fixed cases
const files = readdirSync(casesDir).filter((f) => f.endsWith('.json') && (!wanted || wanted.includes(f)));
const report: any = { mode: live ? 'live' : 'mock', ids, model: provider.model, createdAt: new Date().toISOString(), files, search: null, inspect: null };
const norm = (s: string) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');

// A rate limit is not a config error: wait what the provider asks (plus 1 s) and run the case once more.
async function runLive<T extends { meta: any }>(fn: () => Promise<T>): Promise<T> {
  const r = await fn();
  if (live && r.meta.mode !== 'live' && r.meta?.error?.code === 'rate_limited') {
    const m = /retry after (\d+) ms/.exec(String(r.meta.error.message));
    const ms = (m ? Number(m[1]) : 20000) + 1000;
    console.log(`  rate limited: waiting ${Math.round(ms / 1000)} s, then one more try`);
    await sleep(ms);
    return fn();
  }
  return r;
}

// Stop a live run at the first fallback so a bad key/model never burns the quota.
function abortIfLiveFailed(mode: string, meta: any) {
  // A recorded replay is not a live measurement either.
  if (live && mode !== 'live') {
    console.error(`\nABORT: live call fell back (${meta?.error?.code}: ${String(meta?.error?.message ?? '').slice(0, 160)}). Fix config before retrying.`);
    process.exit(1);
  }
}
const sameSet = (a: string[], b: string[]) => a.length === b.length && a.every((x) => b.includes(x));

// ---------------------------------------------------------------- search
if (only !== 'inspect') {
  const cases = files.filter((f) => f.includes('search')).flatMap((f) => JSON.parse(readFileSync(resolve(casesDir, f), 'utf8')).map((c: any) => ({ ...c, file: f }))).filter((c: any) => !ids || ids.includes(c.id));
  const fields: Record<string, { ok: number; n: number }> = {};
  const results = [];
  for (const c of cases) {
    const r = await runLive(() => ai.parseSearch({ query: c.query, profile: (c.profile ?? []) as ProfileNeed[] }));
    abortIfLiveFailed(r.meta.mode, r.meta);
    const e = c.expect;
    const checks: Record<string, boolean> = {};
    if ('category' in e) checks.category = r.category === e.category;
    if ('area_id' in e) checks.area_id = r.area_id === e.area_id;
    if (e.essential) checks.essential = sameSet(r.essential.map((n) => n.feature_id), e.essential);
    if (e.preferred) checks.preferred = sameSet(r.preferred.map((n) => n.feature_id), e.preferred);
    if (e.min_values) checks.min_values = Object.entries(e.min_values).every(([k, v]) => r.essential.concat(r.preferred).some((n) => n.feature_id === k && n.value === v));
    if (e.unresolved_includes) checks.unresolved = (e.unresolved_includes as string[]).every((u) => r.unresolved.some((x) => norm(x).includes(norm(u))))
      && (e.unresolved_includes.length > 0 || r.unresolved.length === 0);
    for (const [k, ok] of Object.entries(checks)) { fields[k] ??= { ok: 0, n: 0 }; fields[k].n++; if (ok) fields[k].ok++; }
    const pass = Object.values(checks).every(Boolean);
    results.push({ id: c.id, file: c.file, language: c.language ?? null, pass, failed: Object.keys(checks).filter((k) => !checks[k]), mode: r.meta.mode, latencyMs: r.meta.latencyMs, got: { category: r.category, area_id: r.area_id, essential: r.essential.map((n) => `${n.feature_id}=${n.value}`), preferred: r.preferred.map((n) => n.feature_id), unresolved: r.unresolved } });
    console.log(`${pass ? 'PASS' : 'FAIL'} ${c.id} [${r.meta.mode} ${r.meta.latencyMs}ms]${pass ? '' : ' failed: ' + results.at(-1)!.failed.join(',') + ' got ' + JSON.stringify(results.at(-1)!.got)}`);
    if (live && delay) await sleep(delay);
  }
  report.search = {
    n: cases.length,
    exact: cases.length ? results.filter((r) => r.pass).length / cases.length : null,
    fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, `${v.ok}/${v.n}`])),
    fallbacks: results.filter((r) => r.mode === 'fallback').length,
    results,
  };
}

// ---------------------------------------------------------------- inspection
if (only !== 'search') {
  const cases = files.filter((f) => f.includes('inspect')).flatMap((f) => JSON.parse(readFileSync(resolve(casesDir, f), 'utf8')).map((c: any) => ({ ...c, file: f }))).filter((c: any) => !ids || ids.includes(c.id));
  let expected = 0, found = 0, labelledPred = 0, labelledCorrect = 0, violations = 0, reqExpected = 0, reqFound = 0;
  const results = [];
  for (const c of cases) {
    const imgPath = c.image ? resolve(root, c.image) : null;
    if (imgPath && !existsSync(imgPath)) { console.log(`SKIP ${c.id}: missing image ${c.image}`); continue; }
    const r = await runLive(() => ai.inspectContribution({ venueId: 'eval', section: c.section as Section, reviewText: c.review ?? null, image: imgPath ? readImage(imgPath) : null }));
    abortIfLiveFailed(r.meta.mode, r.meta);
    const e = c.expect;
    const obs: Observation[] = r.observations;
    const hit = (o: Observation, x: any) => o.feature_id === x.feature_id && (x.polarity === undefined || o.polarity === x.polarity) && (x.value === undefined || o.value === x.value);
    const missed = (e.observations ?? []).filter((x: any) => !obs.some((o) => hit(o, x)));
    expected += (e.observations ?? []).length;
    found += (e.observations ?? []).length - missed.length;
    const labelled = new Set((e.observations ?? []).map((x: any) => x.feature_id));
    for (const o of obs) if (labelled.has(o.feature_id)) {
      labelledPred++;
      if ((e.observations as any[]).some((x) => hit(o, x))) labelledCorrect++;
    }
    const broken = (e.must_not ?? []).filter((m: any) => obs.some((o) => o.feature_id === m.feature_id
      && (m.polarity ? o.polarity === m.polarity : true) && (m.with_value ? o.value !== null : true)));
    if (e.no_claims) for (const o of obs) if (o.polarity !== 'uncertain' || o.value !== null) broken.push({ no_claims: `${o.feature_id}:${o.polarity}${o.value !== null ? '=' + o.value : ''}` });
    violations += broken.length;
    const reqs = r.requests.map((q) => `${q.feature_id}/${q.kind}`);
    const reqOk = (q: string) => q.split('|').some((alt) => { const [f, k] = alt.split('/'); return reqs.some((x) => x === alt || (k === '*' && x.startsWith(f + '/'))); });
    const missingReq = (e.requests ?? []).filter((q: string) => !reqOk(q));
    reqExpected += (e.requests ?? []).length;
    reqFound += (e.requests ?? []).length - missingReq.length;
    const pass = missed.length === 0 && broken.length === 0 && missingReq.length === 0;
    results.push({ id: c.id, file: c.file, language: c.language ?? null, category: c.m6_category ?? null, pass, mode: r.meta.mode, latencyMs: r.meta.latencyMs, missed, violations: broken, missingRequests: missingReq, got: obs.map((o) => `${o.feature_id}:${o.polarity}${o.value !== null ? '=' + o.value : ''}`), requests: reqs, rejected: r.rejected.map((x) => x.reason) });
    console.log(`${pass ? 'PASS' : 'FAIL'} ${c.id} [${r.meta.mode} ${r.meta.latencyMs}ms] got ${JSON.stringify(results.at(-1)!.got)}${pass ? '' : ` missed=${JSON.stringify(missed)} violations=${JSON.stringify(broken)} missingReq=${JSON.stringify(missingReq)}`}`);
    if (live && delay) await sleep(delay);
  }
  report.inspect = {
    n: results.length,
    passRate: results.length ? results.filter((r) => r.pass).length / results.length : null,
    recall: expected ? found / expected : null,
    precisionOnLabelledFeatures: labelledPred ? labelledCorrect / labelledPred : null,
    mustNotViolations: violations,
    requestCoverage: reqExpected ? reqFound / reqExpected : null,
    fallbacks: results.filter((r) => r.mode === 'fallback').length,
    results,
  };
}

// Only live runs (or --save) are written: they are the evidence for the test report.
const save = live || process.argv.includes('--save');
const outDir = resolve(casesDir, 'results');
const out = resolve(outDir, `${report.createdAt.replace(/[:.]/g, '-')}-${report.mode}.json`);
if (save) {
  mkdirSync(outDir, { recursive: true });
  writeFileSync(out, JSON.stringify(report, null, 2) + '\n');
}
const pct = (x: number | null) => (x === null ? '-' : `${Math.round(x * 100)}%`);
console.log('\n==== summary', report.mode, report.model ?? '');
if (report.search) console.log(`search  n=${report.search.n} exact=${pct(report.search.exact)} fields=${JSON.stringify(report.search.fields)} fallbacks=${report.search.fallbacks}`);
if (report.inspect) console.log(`inspect n=${report.inspect.n} pass=${pct(report.inspect.passRate)} recall=${pct(report.inspect.recall)} precision(labelled)=${pct(report.inspect.precisionOnLabelledFeatures)} must_not_violations=${report.inspect.mustNotViolations} request_coverage=${pct(report.inspect.requestCoverage)} fallbacks=${report.inspect.fallbacks}`);
console.log(save ? `saved ${out.replace(root + '/', '')}` : 'not saved (offline run; add --save to keep it)');
