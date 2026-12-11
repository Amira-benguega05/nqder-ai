# Nqder AI: Flutter app (citizen side)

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
(`parseSearch`, `findMatches`, `submitReview`, ...) and pass it in
`lib/main.dart` instead of `FixtureRepository`. Nothing else changes.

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
