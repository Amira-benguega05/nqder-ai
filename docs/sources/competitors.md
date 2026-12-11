# PR-02 · Competitor comparison

Owner: M5 · Checked: 11 Dec 2026 · Sources in `sources.md`

AI photo analysis is **not** our differentiator: AccessNow already uses AI to tag ramps and stairs in entrance photos and rate places automatically. Our defensible difference is what happens after the photo: the AI asks for the missing measurement, a human verifies, and the match is computed against each person's own numbers.

| | Wheelmap | AccessNow | HandiTour | Nqder AI (Proposal) |
| --- | --- | --- | --- | --- |
| Who, where | Sozialhelden e.V., Berlin; worldwide on OpenStreetMap since 2010 | Canadian startup; global listings | Sétif agency and app founded by Djamila Touabet | Hackathon MVP, five fictional Algiers venues |
| What it covers | Public places, mainly wheelchair access; nearly 2 million rated places | Places in about 100 countries; Verified program since 2022 with over 1,000 locations | Hotels with accessible rooms | Cafés and restaurants; eight physical checks |
| Rating model | Traffic light: green, yellow, red, grey (unknown) | Community ratings plus expert Verified listings | Not described in the source we found | Per-person match: compatible, needs confirmation, incompatible |
| How data arrives | Crowdsourced edits | Community mappers; Verified mappers with lived experience | Founder sourced hotels | Owner and citizen uploads; moderator verification |
| AI use | No product AI feature found in our check | Google AI image recognition tags ramps, automatic doors, stairs; AI summaries | None found | Extracts candidates, refuses to infer dimensions, requests measurements |
| Owner improvement | None found | Verified assessment with a report and recommendations, plus a badge | None found | Self-serve checklist tied to guideline references |
| Business model | Non-profit; regional map product | Business listings and Verified program | Hotels pay a share of each booking | Proposal only; see `jury_qa.md` |

## Where Nqder AI is different (Proposal)

- **Gap-aware AI.** The model leaves an unseen dimension null and asks for a tape measurement. It never turns a photo into a rating.
- **Personal numeric matching.** A verified 82 cm door passes a 75 cm need and fails a 90 cm need. A single wheelchair colour cannot express that.
- **Local languages.** Reviews and search in Darija, French and Arabic, including mixed-script Darija.
- **Evidence to action.** Each owner gap becomes a prioritised task with the evidence needed and a source reference, without waiting for a paid audit.
- **Visible uncertainty.** Unknown, stale and conflicting evidence are separate public states and never count as a match.

## Claims we must not make

- "First in Algeria" or "first AI accessibility app". HandiTour operates in Algeria and AccessNow already uses AI on photos.
- Any compliance or certification claim, under Algerian law or any standard.
- Any accuracy figure, user count or market size. We have tested nothing on real users or venues.
- That competitors "have no AI" or "have no owner tools". Say "we did not find" and give the check date.
- HandiTour details beyond the 2021 article; we could not confirm its current status.
