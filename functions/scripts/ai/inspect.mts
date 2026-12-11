// npm run ai:inspect -- --section entrance --image path.jpg --review "Kayen ramp f lmedkhal, bessah lbab dayeq."
import { arg, readImage } from './env.mjs';
import { createAi } from '../../src/ai/index.js';
import type { Section } from '../../src/ai/types.js';

const ai = createAi();
const image = arg('image');
const res = await ai.inspectContribution({
  venueId: arg('venue') ?? 'demo_venue',
  section: (arg('section') ?? 'entrance') as Section,
  reviewText: arg('review') ?? null,
  image: image ? readImage(image) : null,
});
console.log(JSON.stringify(res, null, 2));
