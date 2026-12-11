// Regenerates contracts/fixtures/ai.* from the real pipeline (mock provider),
// so the samples M2/M3/M4 build against always match the code.
// npm run ai:fixtures
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAi } from '../../src/ai/index.js';
import { MockProvider } from '../../src/ai/mock.js';
import { loadRegistry } from '../../src/ai/registry.js';

const dir = resolve(dirname(fileURLToPath(import.meta.url)), '../../../contracts/fixtures');
mkdirSync(dir, { recursive: true });
const reg = loadRegistry();
const ai = createAi({ provider: new MockProvider(reg), registry: reg });
const save = (name: string, data: unknown) => {
  writeFileSync(resolve(dir, name), JSON.stringify(data, null, 2) + '\n');
  console.log('wrote', name);
};
const stable = <T extends { meta: any }>(r: T): T => ({ ...r, meta: { ...r.meta, createdAt: '2026-12-11T10:00:00.000Z', latencyMs: 0 } });

const inspectReq = {
  venueId: 'ven_cafe_atlas', section: 'entrance' as const, mediaId: 'media_demo_entrance', reviewId: null,
  reviewText: 'Kayen ramp f lmedkhal, bessah lbab dayeq.',
  image: { mimeType: 'image/jpeg', base64: '<base64 bytes, resolved by the backend from mediaId>' },
};
save('ai.inspect.request.json', inspectReq);
const inspectRes = stable(await ai.inspectContribution({ ...inspectReq, image: null }));
save('ai.inspect.response.json', { ...inspectRes, mediaId: inspectReq.mediaId });

const searchReq = { query: 'quiet café near Didouche, no steps', profile: [{ feature_id: 'door_clearance', level: 'essential' as const, min_value: 90 }] };
save('ai.search.request.json', searchReq);
save('ai.search.response.json', stable(await ai.parseSearch(searchReq)));

const improveReq = {
  venueId: 'ven_cafe_atlas',
  features: [
    { featureId: 'step_free_entrance', state: 'verified_available' as const, validUntil: '2027-03-01T00:00:00Z' },
    { featureId: 'accessible_parking', state: 'not_applicable' as const },
  ],
  observations: inspectRes.observations,
  requests: inspectRes.requests,
  now: '2026-12-11T10:00:00Z',
};
save('ai.improvement.request.json', improveReq);
save('ai.improvement.response.json', stable(ai.improvementPlan(improveReq)));
