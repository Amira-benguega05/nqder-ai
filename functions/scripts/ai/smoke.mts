// AI-01 smoke test: one live text call and (optionally) one image call.
// npm run ai:smoke -- [--image path.jpg]
import { arg, readImage } from './env.mjs';
import { createAi } from '../../src/ai/index.js';

const ai = createAi();
console.log(`provider=${ai.provider.name} model=${ai.provider.model ?? '-'}`);
if (ai.provider.name === 'mock') console.log('NOTE: mock mode. Put GEMINI_API_KEY in functions/.secret.local and run with AI_PROVIDER=gemini for live calls.');

const s = await ai.parseSearch({ query: 'quiet café near Didouche, no steps' });
console.log('\nparseSearch:', s.meta.mode, `${s.meta.latencyMs}ms`, s.meta.error ?? '');
console.log(JSON.stringify({ category: s.category, area_id: s.area_id, essential: s.essential, preferred: s.preferred, unresolved: s.unresolved }, null, 2));

const image = arg('image');
const r = await ai.inspectContribution({
  venueId: 'smoke',
  section: 'entrance',
  reviewText: 'Kayen ramp f lmedkhal, bessah lbab dayeq.',
  image: image ? readImage(image) : null,
});
console.log('\ninspectContribution:', r.meta.mode, `${r.meta.latencyMs}ms`, r.meta.error ?? '');
console.log(JSON.stringify({ observations: r.observations, requests: r.requests.map((q) => `${q.feature_id}/${q.kind}`), rejected: r.rejected }, null, 2));
