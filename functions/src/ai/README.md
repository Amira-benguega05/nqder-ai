# AI module (M1)

Three services, one shared registry. The AI **proposes**; the backend stores
results as `pending`; only a moderator changes verified state; M2's matching
engine decides compatibility.

| Service | What it does | Model call? |
|---|---|---|
| `inspectContribution` | Photo and/or review (Darija, French, Arabic, mixed) → observations, evidence gaps, follow-up requests | Yes (vision) |
| `parseSearch` | Free-text query + saved profile → editable draft filters + unresolved terms | Yes (text) |
| `improvementPlan` | Venue evidence states + pending findings → prioritized owner checklist from M5's guideline library | No (templates) |

Contracts: [`contracts/schemas/ai.schema.json`](../../../contracts/schemas/ai.schema.json) ·
samples: [`contracts/fixtures/ai.*.json`](../../../contracts/fixtures/) ·
types: [`types.ts`](types.ts).

## For M2: how to call it

```ts
import { createAi } from './ai/index.js';
const ai = createAi(); // reads AI_PROVIDER, GEMINI_API_KEY, AI_MODEL from env

const result = await ai.inspectContribution({ venueId, section: 'entrance', reviewText, image: { mimeType, base64 } });
// store result.observations as pending observations (+ modelVersion = result.meta.model / promptVersion)

const draft = await ai.parseSearch({ query, profile }); // show to the user to confirm/edit before findMatches
const checklist = ai.improvementPlan({ venueId, features, observations, requests });
```

Functions are framework-agnostic: wrap them in Firebase callables or Express.
They throw `AiError` only for invalid input (`retryable: false`). Provider
failures never throw: the result comes back with `meta.mode = "fallback"`.

## Guardrails (enforced in code, covered by `ai.test.ts`)

- Model output is schema-constrained (feature IDs are an enum from `contracts/features.json`) **and** re-validated on the server.
- Unknown feature IDs, invalid kinds and any `status`/verified field are dropped (listed in `rejected`).
- No dimensions from photos (`value: null`); only a visible step count is allowed.
- Review numbers kept only if literally in the review; every review observation needs a quote that really appears in the review.
- Quietness never from a photo; `quiet_hours` is never an essential filter.
- Profile essentials can never be removed by the parser; the stricter numeric requirement wins.
- Fixed evidence-gap rules: unmeasured door → tape measurement; ramp/steps → full-approach photo; WC → composite check.
- One retry on failure/malformed output, then keyword fallback, labelled `fallback` (never presented as live AI).
- Every result records provider, model, prompt version, registry version, latency and attempts.

## Run locally

```bash
cd functions
npm install
cp .env.example .env          # set AI_PROVIDER=gemini and GEMINI_API_KEY for live calls
npm test                      # guardrail tests (offline)
npm run ai:smoke -- --image ../data/dev_images/entrance_ramp.jpg
npm run ai:search -- "qahwa hadya f didouche bla drouj" --door 90
npm run ai:inspect -- --section entrance --image ../data/dev_images/entrance_steps.jpg --review "Kayen ramp f lmedkhal, bessah lbab dayeq."
npm run ai:fixtures           # regenerate contracts/fixtures/ai.*.json
```

Provider: Google Gemini free tier (key from aistudio.google.com). The model name
is a setting (`AI_MODEL`); keys stay in `functions/.env`, never in Git or the app.
Free-tier inputs may be used by Google to improve its models: send only
consented or staged photos.
