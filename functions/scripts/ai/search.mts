// npm run ai:search -- "quiet café near Didouche, no steps" [--door 90]
import { arg } from './env.mjs';
import { createAi } from '../../src/ai/index.js';
import type { ProfileNeed } from '../../src/ai/types.js';

const ai = createAi();
const query = process.argv.slice(2).find((a, i, all) => !a.startsWith('--') && !all[i - 1]?.startsWith('--')) ?? '';
const profile: ProfileNeed[] = [];
const door = arg('door');
if (door) profile.push({ feature_id: 'door_clearance', level: 'essential', min_value: Number(door) });
const res = await ai.parseSearch({ query, profile });
console.log(JSON.stringify(res, null, 2));
