# Nqder AI: Flutter app (citizen, establishment and moderation)

Citizen screens from the V3 specification, built by M3. Runs fully offline on
fixture data until the backend (M2) is ready.

## Run

```bash
flutter pub get
flutter test          # 9 tests: parser, matching acceptance cases, RTL switch
flutter run           # Android device or emulator
flutter run -d chrome # quick check in a browser
```

## What is in it

| Screen | File | Spec |
| --- | --- | --- |
| S1 My access needs | `lib/features/citizen/needs/needs_screen.dart` | Essential / preferred / not needed per feature, optional door width (cm), guest profile on device |
| S2 Search | `lib/features/citizen/search/search_screen.dart` | Free text (Darja, French, Arabic, English) to editable filters; profile essentials locked; unresolved terms shown; manual filters always work |
| Results | `lib/features/citizen/search/results_screen.dart` | Grouped: matches, needs confirmation, not compatible. Stars never move a venue between groups |
| S3 Venue detail | `lib/features/citizen/venue/venue_screen.dart` | Verdict with a reason per need; every feature with state, value, source, check date and expiry; stars kept separate; "ask the venue" for unknown needs |
| Contribution | `lib/features/citizen/contribute/contribute_screen.dart` | Rating, review, visit date, optional photo with consent; always pending moderation |
| Mode switch | `lib/app/shell.dart` | Bottom bar: Citizen, Venue, Moderation. Roles are enforced by the backend, not by this switch |
| Venue home | `lib/features/owner/owner_home_screen.dart` | Owner's venue, verified checks, top of the plan, scoped recognition (only verified criteria, with dates) |
| S4 Guided inspection | `lib/features/owner/inspection_screen.dart` | Section, optional photo, Darja/French/Arabic text, one consent, "Analyse with AI" |
| S4 AI findings | `lib/features/owner/findings_screen.dart` | Each finding with source, quote and what the AI cannot confirm; owner marks it correct or wrong; requested evidence; "recorded response" badge when the AI is not live |
| Follow-up evidence | `lib/features/owner/follow_up_screen.dart` | Value in cm, date, notes, optional photo; always pending, the owner cannot verify their own evidence |
| S5 Improvement plan | `lib/features/owner/checklist_screen.dart` | Priority, status, action, evidence needed, guideline reference marked as external and to be validated |
| S6 Moderation | `lib/features/moderation/moderation_screen.dart` | Pending evidence, editable value, required reason, approve or reject; the public page and matching update after approval |

Shared, for M4 to reuse:

- `lib/core/widgets/evidence_photo_picker.dart`: section, camera or gallery, consent checkbox.
- `lib/core/widgets/common.dart`: page scaffold with language switch, status pill, loading and error views, rating summary, date formatting.
- `lib/core/theme/app_theme.dart`: colours, type scale, status styles (icon + words, never colour alone).
- `lib/core/l10n/strings.dart`: all interface copy in French, Arabic and English.

## Languages

French by default; the switch is in every app bar. Arabic is laid out right to
left automatically and uses Latin digits for dates. Feature, area and category
labels come from `assets/fixtures/features.json` and `areas.json` (the shared
registry), so one ID is used everywhere.

## Connecting the backend (M2)

Screens only talk to `NqderRepository` (`lib/core/data/repository.dart`).
Write a class that implements it with the callable Functions
(`parseSearch`, `findMatches`, `submitReview`, `inspectContribution`,
`submitMeasurement`, `checklist`, `moderate`, ...) and pass it in
`lib/main.dart` instead of `FixtureRepository`. Nothing else changes.

The demo accounts (`DemoAccounts.owner`, `DemoAccounts.moderator`) stand in
for signed-in users until Firebase Auth is connected. The fixture already
refuses what the server must refuse: an owner verifying their own evidence,
a moderator reviewing their own submission, a decision with no reason.
The AI findings come from a recorded response (`modelVersion: fixture-v1`)
and the screen says so.

- Errors: throw `ApiError(code, message, retryable)`; every screen shows a retry state.
- `FixtureRepository` imitates parsing and matching only so the screens can be
  demoed offline. The authoritative matching rules stay in the backend; the
  app never decides compatibility itself.
- DTO field names follow the spec's data model (page 13). Fixture venues are
  fictional and labelled as such in the interface.

## Accessibility

48 dp minimum targets, visible focus ring, screen reader labels on statuses,
stars, choices and cards, live regions for loading, errors and results, text
that wraps at large font sizes. Still to test on a real Android device with
TalkBack (M6, DT-05).

## Font

Readex Pro (SIL Open Font License, `assets/fonts/OFL.txt`), chosen for reading
ease in both Latin and Arabic.


## Sign-in and backend

Citizens never need an account. The Établissement and Modération tabs ask for
a sign-in; the role comes from the server (ID token custom claim
`role: "owner"` or `role: "moderator"`), the app only reads it.

Three ways to run:

| Mode | Command | What happens |
| --- | --- | --- |
| Demo (default) | `flutter run` | No server. Local data, "Continue with the demo account" on the sign-in screens. |
| Emulators | `flutter run --dart-define=USE_EMULATORS=true` (Android emulator: add `--dart-define=EMULATOR_HOST=10.0.2.2`) | Firebase Auth and Functions emulators (`firebase emulators:start --only auth,functions`). |
| Real project | `flutter run --dart-define-from-file=firebase_config.json` | Copy `firebase_config.example.json` to `firebase_config.json` (git-ignored) and fill it from the Firebase console. |

What goes to the server (Firebase mode):

- Search: `parseSearch`, `findMatches` (`REMOTE_MATCHING=false` keeps matching local).
- Venues and published reviews: Firestore `venues/{id}` (publicSummary) and `reviews`.
- Owner: their venues from `users/{uid}.owns`; `inspectContribution` (photo uploaded
  first to `media/{uid}/{mediaId}`); findings marked wrong are dropped with
  `withdrawObservations`; `submitMeasurement` (with `requestId` and an optional photo);
  `getImprovementPlan`.
- Moderator: `listPendingEvidence` (evidence and reviews, with photos),
  `moderateObservation`, `moderateReview`, `issueRecognition`, `revokeRecognition`.
- Citizen reviews: `submitReview` (pending until published).
- Recognition: read from `venues/{id}.recognition`, hidden once `expiresAt` has passed.
- Still local: "ask the venue" (no callable yet).

End-to-end check on the emulators (from the repo root, with the functions built):
`firebase emulators:start`, then in `functions/`: `npm run seed && npm run demo:accounts`,
then `flutter run -d chrome --dart-define=USE_EMULATORS=true`. Demo accounts:
`owner@nqder.test`, `moderator@nqder.test` (password: `DEMO_PASSWORD`, see
`functions/.env.example`).

`test/backend_contract_test.dart` checks the app against a real
`findMatches` response from the emulator.
