# Nqder AI backend (Cloud Functions + Firebase)

TypeScript callable functions in `europe-west1`, Firestore, Storage and Auth.
Everything runs locally on the Firebase emulators; live Gemini is optional.

## Prerequisites

- Node.js 22 and npm
- Java 21 (for the Firestore/Storage emulators)
- Firebase CLI: `npm i -g firebase-tools`, then `firebase login`

## First run (emulators, no AI key needed)

```bash
cd functions
npm install
cp .env.example .env
echo "AI_PROVIDER=mock" > .env.local      # no Gemini calls; remove for live AI
npm run build
cd .. && firebase emulators:start         # Auth 9099, Functions 5001, Firestore 8080, Storage 9199, UI 4000
```

In a second terminal:

```bash
cd functions
npm run smoke      # seeds venues, creates demo accounts, runs the full demo story (50 checks)
```

`PASS: the full demo story works on the emulators` means the backend is ready.

## Scripts (in `functions/`)

| Script | What it does |
|---|---|
| `npm run build` | Syncs `contracts/`, guidelines and the venue fixture into `shared/`, then compiles to `lib/`. The emulator reloads `lib/`. |
| `npm test` | Unit tests (rules, matching, seed, AI). No emulator needed. |
| `npm run seed` | Loads `app/assets/fixtures/venues.json` into the **emulator** Firestore (refuses without `FIRESTORE_EMULATOR_HOST`). `--dry-run`, `--file <path>`. Re-running resets the seeded data. |
| `npm run demo:accounts` | Creates the emulator-only demo accounts (below). |
| `npm run smoke` | seed + demo accounts + end-to-end demo story against the running emulators. |
| `npm run ai:eval` / `ai:smoke` / `ai:search` / `ai:inspect` | M1's AI tools (see `src/ai/`). |

## Demo accounts (emulator only)

| Email | Role | Notes |
|---|---|---|
| `citizen@nqder.test` | citizen | searches, reviews |
| `owner@nqder.test` | owner | owns Café Atlas (`ven_cafe_atlas`) |
| `moderator@nqder.test` | moderator | independent verifier |

Password: `DEMO_PASSWORD` in `.env.example`. Roles are the `role` custom claim; sign in again after `demo:accounts` to get it. Users without a claim (including anonymous guests) are citizens.

## AI modes

| Mode | When | Behaviour |
|---|---|---|
| live | `GEMINI_API_KEY` set, no `AI_PROVIDER` | Gemini (`AI_MODEL`), timeout `AI_TIMEOUT_MS`, no retry after a timeout |
| recorded | a live call fails, or `AI_PROVIDER=offline` | Replays a real answer from `recordings/` for the same input |
| fallback | live fails and no recording matches | Keyword reading of the review, `meta.mode = "fallback"` |
| mock | `AI_PROVIDER=mock`, or no key at all | Deterministic, no network; cannot read photos |

The mode used is in every AI response as `meta.mode`. Details: [src/ai/README.md](src/ai/README.md).

Key: put `GEMINI_API_KEY=...` in `functions/.secret.local` (git-ignored) for the emulator and scripts; for deployed functions use `firebase functions:secrets:set GEMINI_API_KEY`. Never put it in `.env`.

## Callables (region `europe-west1`)

Errors are `HttpsError` with `details = { code, message, retryable }`; codes: `UNAUTHENTICATED`, `PERMISSION_DENIED`, `INVALID_ARGUMENT`, `INVALID_FEATURE_ID`, `NOT_FOUND`, `CONFLICT`, `AI_UNAVAILABLE`, `AI_INVALID_OUTPUT`, `INTERNAL`.

| Callable | Who | Input | Result |
|---|---|---|---|
| `parseSearch` | anyone | `{ query, profile? }` | editable draft filters |
| `findMatches` | anyone | `{ category?, area_id?, essential[], preferred[] }` | venues with `matches / needs_confirmation / incompatible` and reasons |
| `inspectContribution` | signed in; owner only own venue | `{ venueId, section, reviewText?, mediaId?, idempotencyKey? }` | pending observations + requests (with ids), `conflicts: [featureId]` |
| `withdrawObservations` | submitter | `{ observationIds[], reason? }` | drops own pending findings, `restored: [featureId]` |
| `submitMeasurement` | signed in; owner only own venue | `{ venueId, featureId, value, unit, measuredAt, method, requestId?, mediaId?, note?, idempotencyKey? }` | pending observation, `conflict: true/false` |
| `getImprovementPlan` | venue owner, moderator | `{ venueId }` | owner checklist, item status `open / resubmitted` |
| `listPendingEvidence` | moderator | `{ venueId?, limit? }` | `items` (observations) + `reviews` |
| `moderateObservation` | moderator, not own submission/venue | `{ observationId, decision: approve/reject, reason, value?, unit? }` | new feature state + audit id, `superseded`, `restored` (on reject) |
| `submitReview` | signed in, not the venue owner | `{ venueId, rating 1-5, text, visitDate, mediaId?, photoConsent?, idempotencyKey? }` | pending review |
| `moderateReview` | moderator, not own review/venue | `{ reviewId, decision: publish/reject, reason }` | publish recomputes stars |
| `issueRecognition` | moderator, not own venue | `{ venueId, scope[featureId], reason }` | scoped, expiring recognition |
| `revokeRecognition` | moderator | `{ recognitionId, reason }` | revoked |

Conflicts: a new report that credibly contradicts a fresh verified value (a number off by more than 3 cm or 5% for widths, any difference for counts, or a clear opposite yes/no) sets the feature to `conflicting`: matching says needs confirmation and the owner checklist shows it. Vague reports ("narrow door") and preferences never do. Rejecting or withdrawing every contradicting report restores the verified value (`restored`); approving evidence on the feature settles it.

Photos: upload first to Storage `media/{uid}/{mediaId}` (image, < 6 MB), then pass `mediaId`.

## Data the app reads directly (Firestore rules)

| Path | Readable by |
|---|---|
| `venues/{id}` (with `publicSummary`, `recognition`) | anyone |
| `feature_catalog`, `areas`, `categories` | anyone |
| `reviews/{id}` | anyone if published; author and moderators otherwise |
| `venues/{id}/features/{f}` (full evidence record) | venue owner, moderators |
| `venue_owners/{venueId}` | that owner, moderators |
| `users/{uid}` (`role`, `owns`) | that user |

Everything else (observations, requests, inspections, recognitions, audit_events) is server-only. No client writes anywhere: all changes go through the callables.

## Connecting the Flutter app to the emulators

```dart
FirebaseFunctions.instanceFor(region: 'europe-west1').useFunctionsEmulator(host, 5001);
FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
FirebaseAuth.instance.useAuthEmulator(host, 9099);
FirebaseStorage.instance.useStorageEmulator(host, 9199);
```

`host` is `10.0.2.2` on the Android emulator, or the laptop's LAN IP on a real phone.

## Demo on a phone (Spark plan, no billing)

The phone talks to the emulators on the laptop over Wi-Fi. `firebase.json` binds them to `0.0.0.0`, and the Android app allows plain HTTP (`usesCleartextTraffic`) because the emulators do not use HTTPS.

1. Laptop and phone on the same network (your own hotspot is safest: venue Wi-Fi often blocks device-to-device traffic).
2. Laptop IP: `ipconfig getifaddr en0` (macOS). It changes with the network: rebuild the APK if it does.
3. `firebase emulators:start` from the repo root; allow incoming connections if macOS asks (Java and Node).
4. `cd functions && npm run smoke` once: seeds the venues and demo accounts (and checks everything, 50 checks).
5. Build and install the app (in `app/`):
   ```bash
   flutter build apk --release --dart-define=USE_EMULATORS=true --dart-define=EMULATOR_HOST=<laptop IP>
   ```
   No `firebase_config.json` needed for this mode.
6. Check from the phone's browser: `http://<laptop IP>:4000` shows the Emulator UI.

Data in the emulators is lost when they stop. Re-run step 4 after every restart.

## Deploy

```bash
firebase functions:secrets:set GEMINI_API_KEY
firebase deploy --only functions,firestore,storage
```

Before the first deploy (checked with `firebase deploy --dry-run` on 2026-12-12):
- The project must be on the **Blaze** plan: Cloud Functions needs Cloud Build and Artifact Registry.
- **Storage** must be set up once in the Firebase console (Storage > Get started), default bucket `nqder-ai.firebasestorage.app`.
- Firestore rules compile against the real project; composite indexes are in `firestore.indexes.json`.

`predeploy` runs build and tests. Seed and demo accounts are emulator-only by design; real data needs its own load.
