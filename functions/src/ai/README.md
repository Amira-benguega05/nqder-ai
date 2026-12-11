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

They throw `AiError` only for invalid input (`retryable: false`). Provider
failures never throw: the result comes back with `meta.mode = "fallback"`.
The core (`src/ai/`) has no `import.meta` and compiles as CommonJS or ESM, so
it drops into the Firebase TypeScript template as is.

## For M2: Firebase (Functions v2 + TypeScript)

```ts
// functions/src/index.ts (M2)
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import { getStorage } from 'firebase-admin/storage';
import { createAi, toErrorEnvelope } from './ai/index.js';

const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY'); // exposed to the AI module as process.env.GEMINI_API_KEY
let ai: ReturnType<typeof createAi> | undefined;
const getAi = () => (ai ??= createAi()); // create lazily, after the secret is available

export const inspectContribution = onCall({ secrets: [GEMINI_API_KEY], timeoutSeconds: 60 }, async (req) => {
  // 1. auth + role check (owner of venue or citizen), 2. load image bytes from Storage by mediaId
  const { venueId, section, reviewText, mediaId } = req.data;
  let image = null;
  if (mediaId) {
    const [bytes] = await getStorage().bucket().file(`media/${mediaId}`).download(); // your storage path
    image = { mimeType: 'image/jpeg', base64: bytes.toString('base64') };
  }
  try {
    const result = await getAi().inspectContribution({ venueId, section, reviewText, image, mediaId });
    // 3. write result.observations to observations/ with status "pending" + result.meta (model/prompt version)
    return result;
  } catch (e) {
    const env = toErrorEnvelope(e);
    throw new HttpsError(env.code === 'invalid_argument' ? 'invalid-argument' : 'internal', env.message, env);
  }
});

export const parseSearch = onCall({ secrets: [GEMINI_API_KEY] }, async (req) => getAi().parseSearch(req.data));
```

Setup:
- Env/secret: set `AI_PROVIDER=gemini` and `AI_MODEL=gemini-3.5-flash-lite` in `functions/.env` (non-secret).
  Key: `firebase functions:secrets:set GEMINI_API_KEY` (deploy, needs Blaze) or put
  `GEMINI_API_KEY=...` in `functions/.secret.local` for the emulator. Never in Git or Flutter.
- Shared files: deploy uploads only `functions/`, so `npm run build` first runs
  `npm run sync:contracts`, copying `contracts/features.json`, `contracts/areas.json`
  and `docs/sources/guidelines.json` into `functions/shared/` (git-ignored). Use
  `"predeploy": ["npm --prefix \"$RESOURCE_DIR\" run build"]` in `firebase.json`.
- Image size: send `mediaId` from Flutter (upload to Storage first) rather than base64 in the
  callable payload. The AI accepts images up to 6 MB (jpeg/png/webp/heic).
- `package.json`/`tsconfig.json` in `functions/` were created by M1 only to run the AI
  module; merge them into yours (keep the `scripts` and `devDependencies` entries for AI).
  CLIs and tests live outside `src/` (`scripts/ai`, `test/`) so Firebase's build ignores them.

## Guardrails (enforced in code, covered by `test/ai.test.mts`)

- Model output is schema-constrained (feature IDs are an enum from `contracts/features.json`) **and** re-validated on the server.
- Unknown feature IDs, invalid kinds and any `status`/verified field are dropped (listed in `rejected`).
- No dimensions from photos (`value: null`); only a visible step count is allowed.
- Review numbers kept only if literally in the review; every review observation needs a quote that really appears in the review.
- Quietness never from a photo; `quiet_hours` is never an essential filter.
- Profile essentials can never be removed by the parser; the stricter numeric requirement wins.
- Fixed evidence-gap rules: unmeasured door → tape measurement; ramp/steps → full-approach photo; WC → composite check.
- One retry on failure/malformed output, then keyword fallback, labelled `fallback` (never presented as live AI).
- Every result records provider, model, prompt version, registry version, latency and attempts.

## Fallback hierarchy and the demo switch

`live` → `recorded` → `fallback`. If the live call fails (after one retry), the
service replays a **real earlier Gemini answer** for the same input from
`functions/recordings/recordings.json`, labelled `meta.mode = "recorded"` with
`meta.recordedAt`. If there is no recording, the keyword fallback runs
(`"fallback"`, no photo reading). Replays go through the same validation as live answers.

- Record (1 live call each): `AI_RECORD=1 AI_PROVIDER=gemini npm run ai:inspect -- --section entrance --image <photo> --review "<text>"`
  or `AI_RECORD=1 AI_PROVIDER=gemini npm run ai:search -- "<query>"`.
- Demo on bad Wi-Fi: set `AI_PROVIDER=offline` → no model calls, recordings then keyword fallback.
- Matching: exact input first (text + photo hash); else same text with another photo
  (apps may re-encode images) → `recordedMatch: "same_text"`.
- UI rule (M3/M4): show a visible label for `recorded` ("Réponse IA enregistrée le …") and
  `fallback` ("Analyse sans IA"). Never present them as live.
- Current recordings (11 Dec 2026, gemini-3.5-flash-lite): demo inspection (dev ramp photo +
  "Kayen ramp f lmedkhal, bessah lbab dayeq."), searches "quiet café near Didouche, no steps" and
  "café calme près de Didouche, sans marches". **Re-record with M6's real demo photo before the demo.**

## Run locally

Test console (real module in your browser, binds to localhost only): `npm run ai:console` → http://localhost:8787.
Offline and mock runs are free; each live run is one Gemini call.

```bash
cd functions
npm install
cp .env.example .env          # set AI_PROVIDER=gemini and GEMINI_API_KEY for live calls
npm test                      # guardrail tests (offline)
npm run typecheck             # core + scripts
npm run ai:eval               # offline eval on data/eval_cases (add --live for real calls, 1 call per case)
npm run ai:smoke -- --image ../data/dev_images/entrance_ramp.jpg
npm run ai:search -- "qahwa hadya f didouche bla drouj" --door 90
npm run ai:inspect -- --section entrance --image ../data/dev_images/entrance_steps.jpg --review "Kayen ramp f lmedkhal, bessah lbab dayeq."
npm run ai:fixtures           # regenerate contracts/fixtures/ai.*.json
```

Provider: Google Gemini free tier (key from aistudio.google.com). The model name
is a setting (`AI_MODEL`); keys stay in `functions/.env`, never in Git or the app.
Free-tier inputs may be used by Google to improve its models: send only
consented or staged photos.
