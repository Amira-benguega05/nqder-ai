# PR-06 · AI vs rules, impact, incentives and jury Q&A

Owner: M5 · Ready by: H7 · Every presenter reads this before rehearsal.

The AI reads messy input; deterministic rules and a human decide anything that affects safety or trust. That split is the answer to most jury risk questions.

## Who decides what

| Step | Decided by | Why |
| --- | --- | --- |
| Read photo and Darija/French/Arabic review | AI (inspectContribution) | Unstructured, multilingual input; no rule can parse it |
| Turn a search sentence into filters | AI (parseSearch), then the user confirms | Convenience only; manual filters always work |
| Accept AI output | Server schema validation | Rejects unknown feature IDs, missing units, injected instructions |
| Mark a feature verified | Human moderator, not the owner | AI and owners cannot write verified state |
| Compatible / needs confirmation / incompatible | Deterministic findMatches on the server | Same input, same answer; testable |
| Checklist actions | Templates from the guideline library; AI wording optional | Every action carries a reference |

## Impact measures (what we will report, not claims)

The demo can report only results from M6's labelled test set, with its sample size. No real-world performance exists yet.

| Measure | Definition | Demo status |
| --- | --- | --- |
| False-positive matches | Venues shown compatible while an essential need is unknown or unmet | Target zero on the demo set |
| Unknown handling | Share of test cases where missing evidence stays unknown | Measured by M6 on ≥20 cases |
| Feature precision / recall | AI candidates vs labelled ground truth | Measured by M6; report sample size |
| Search filter accuracy | Exact and partial match of parsed filters | Measured on 8–12 queries |
| Verified improvements | Features moved from unknown to verified per venue | Counted in seed after demo |
| Latency | List and AI response times on event network | Measured, not guaranteed |

## Business incentives (Proposal)

- **Owners:** free checklist and a dated, shareable recognition that brings customers who need that information.
- **Citizens:** free search and contribution; no diagnosis or certificate asked.
- **Later revenue options:** disclosed promoted listings that never change ranking or match; paid on-site verification visits; anonymised gap reports for municipalities or tourism bodies.
- **Pilot partners to approach:** disability associations and local authorities in Algiers. No partner has agreed to anything yet.

## Jury Q&A

| Likely question | Answer line | Who answers |
| --- | --- | --- |
| AccessNow already uses AI on photos. What is new? | Their AI tags and rates. Ours refuses to guess dimensions, asks for the missing measurement, and matches each person's own numbers. We add Darija and an owner action plan. | M5 |
| Can the AI make a dangerous mistake? | It can only propose. The server rejects invalid output, a human verifies, and unknown never counts as a match. | M1 |
| Are you certifying venues? | No. Every page says it is not a certification; recognition lists only verified criteria and expires. | M5 |
| Which legal thresholds do you use? | None. Users set their own numbers. ADA values appear only as a cited reference; Algerian norms need qualified review. | M5 |
| How accurate is it? | We report M6's test results with sample size. We have no real-world accuracy yet. | M6 |
| Can an owner fake evidence? | Owners cannot verify their own submissions; moderators review method, date and photo, and conflicts suspend status. | M2 |
| What about privacy? | Consent before upload, no faces or plates, EXIF stripped, needs saved privately, no diagnosis asked. | M2 / M5 |
| Why would owners join? | A free, specific to-do list and visibility to customers who need exactly that information. | M5 |
| Are you the first in Algeria? | We don't claim that. HandiTour, for example, works on accessible hotels in Algeria. | M5 |
| What if the AI API is down? | Manual entry and manual filters still work; a recorded inference is labelled "recorded". | M1 |

## Limitations to state openly

- No user testing, venue audit or accuracy benchmark has been done.
- Five fictional venues; nothing about a real business is shown.
- Guideline snippets are unvalidated; Algerian technical norms not yet reviewed.
- Moderation depends on trained, independent people, which the pilot must recruit.

## Roadmap (Proposal)

1. **Pilot:** real consenting cafés in one Algiers district, a qualified assessor validating the guideline library, and people with disabilities testing the app.
2. **Next:** P1 features (map, practical-needs tags, broader sensory checks, owner claims and disputes).
3. **Later:** more venue categories reusing the same schema, optional OpenStreetMap export following its licence.
