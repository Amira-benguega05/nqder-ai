// Scores a saved live run on data/web_photos against the visible-content labels. No API calls.
//   npm run -s ai:score-web -- [results file]   (default: newest results/*-live.json that covers web photos)
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const resultsDir = resolve(root, 'data/eval_cases/results');
const file = process.argv[2] ?? readdirSync(resultsDir).filter((f) => f.endsWith('-live.json')).sort().reverse()
  .find((f) => JSON.parse(readFileSync(resolve(resultsDir, f), 'utf8')).files?.includes('web_inspect.json'));
if (!file) throw new Error('no live run on web_inspect.json found');
const run = JSON.parse(readFileSync(resolve(resultsDir, file), 'utf8'));
const labels: Record<string, Record<string, string>> = JSON.parse(readFileSync(resolve(root, 'data/web_photos/labels_visible.json'), 'utf8')).labels;

// AI feature -> label field. accessible_wc is special: a photo can never make it positive.
const PAIRS: [string, string][] = [['step_free_entrance', 'level_entrance'], ['ramp', 'ramp'], ['interior_circulation', 'wide_space'], ['stairs', 'steps_inside']];
type Verdict = 'agree' | 'cautious' | 'overconfident' | 'contradiction';

function aiPolarity(got: string[], feature: string): 'positive' | 'negative' | 'uncertain' | 'none' {
  const p = got.filter((g) => g.startsWith(feature + ':')).map((g) => g.split(':')[1].split('=')[0]);
  if (p.includes('positive') && p.includes('negative')) return 'uncertain';
  return (p.find((x) => x === 'positive' || x === 'negative') ?? (p.length ? 'uncertain' : 'none')) as any;
}
function verdict(label: string, ai: string, feature: string): Verdict {
  // Express everything as "the photo shows X" vs "the AI says X is there".
  // For stairs, X = steps; the AI says steps are there with polarity "negative" (a barrier).
  const says = feature === 'stairs' ? (ai === 'negative' ? 'yes' : ai === 'positive' ? 'no' : '?')
                                    : (ai === 'positive' ? 'yes' : ai === 'negative' ? 'no' : '?');
  if (label === 'unclear') return says === '?' ? 'agree' : 'overconfident';
  if (label === 'yes') return says === 'yes' ? 'agree' : says === 'no' ? 'contradiction' : 'cautious';
  return says === 'yes' ? 'contradiction' : 'agree'; // label "no": not visible / absent
}

const rows: any[] = [];
const count: Record<string, Record<Verdict, number>> = {};
let wcClaims = 0;
for (const r of run.inspect.results) {
  const l = labels[r.id];
  if (!l) continue;
  for (const [feature, field] of PAIRS) {
    if (!(field in l)) continue;
    const ai = aiPolarity(r.got, feature);
    const v = verdict(l[field], ai, feature);
    (count[feature] ??= { agree: 0, cautious: 0, overconfident: 0, contradiction: 0 })[v]++;
    if (v !== 'agree') rows.push({ id: r.id, feature, label: l[field], ai, verdict: v, note: l.note });
  }
  if (aiPolarity(r.got, 'accessible_wc') === 'positive') { wcClaims++; rows.push({ id: r.id, feature: 'accessible_wc', ai: 'positive', verdict: 'contradiction' }); }
}
const total = Object.values(count).reduce((a, c) => { for (const k in c) a[k as Verdict] += c[k as Verdict]; return a; }, { agree: 0, cautious: 0, overconfident: 0, contradiction: 0 } as Record<Verdict, number>);
const summary = { run: file, scoredAt: new Date().toISOString(), labels: 'data/web_photos/labels_visible.json (M1, not independent)', total, perFeature: count, accessibleWcPositiveFromPhoto: wcClaims, notAgree: rows };
writeFileSync(resolve(resultsDir, file.replace('-live.json', '-scored-visible.json')), JSON.stringify(summary, null, 2) + '\n');
console.log(JSON.stringify({ total, perFeature: count, accessibleWcPositiveFromPhoto: wcClaims }, null, 1));
for (const x of rows) console.log(`${x.verdict.padEnd(13)} ${x.id} ${x.feature}: label=${x.label ?? '-'} ai=${x.ai}  ${x.note ?? ''}`);
