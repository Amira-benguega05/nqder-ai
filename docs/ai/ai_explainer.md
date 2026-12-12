# The AI in Nqder AI: what it does, how it is checked, what it never does

Owner: M1 · For: all presenters (M5 pitch, M6 slides), jury Q&A · Status: 11 Dec 2026
Complements [`docs/pitch_script/jury_qa.md`](../pitch_script/jury_qa.md) (M5). Every number below comes from a saved test run; none is a real-world claim.

## In one sentence

The AI **reads messy evidence** (photos, Darija/French/Arabic reviews, free-text searches) and **proposes**; server rules **check** every proposal; a **human moderator** verifies; the **matching engine** decides compatibility.

## What the AI does (and does not)

| Service | Input → output | The AI never… |
|---|---|---|
| **inspectContribution** (vision) | Photo + review → candidate observations with a quote or visible cue, missing evidence, follow-up requests (FR/EN/AR) | …estimates a width or slope from a photo, marks anything verified, claims compliance |
| **parseSearch** (text) | "quiet café near Didouche, no steps" → editable filters the user confirms | …drops a person's essential need, makes quietness essential, invents an area |
| **improvementPlan** (no AI) | Evidence states + findings → prioritized owner checklist from M5's 12 vetted guideline snippets | — every action carries its guideline reference |

## Why AI is needed here

No keyword rule reliably reads *"Kayen ramp f lmedkhal, bessah lbab dayeq"* (Darija in Latin script: "there is a ramp at the entrance, but the door is narrow") or a photo of an entrance. Real output from the live model on that review + a ramp photo:

| Evidence | AI output (live, 11 Dec) |
|---|---|
| Photo: concrete ramp with handrails | `ramp` · positive · cue "concrete ramp with metal handrails" · **no slope or width value** |
| Review quote "lbab dayeq" | `door_clearance` · negative ("reported narrow") · **width = null** |
| Follow-up requests | Measure the door's clear opening in cm · measure ramp rise and length · wide photo of the full route |

Then the rules take over: the narrow door becomes a **critical gap** on the owner checklist (guideline G01), and the venue stays **"needs confirmation"** for anyone with a door requirement until a moderator verifies a tape measurement.

## How every AI answer is checked (5 layers)

1. **Constrained output**: the model can only answer in our JSON format; feature IDs are a closed list from `contracts/features.json`.
2. **Server validation**: unknown IDs dropped; any "verified" or status field removed; review quotes must literally exist in the review; numbers from photos erased; numbers from a review containing instruction-like text ("ignore previous rules…") erased.
3. **Fixed evidence rules**: whatever the model says, an unmeasured door always triggers a tape-measurement request; a ramp or steps always trigger a full-route photo (a ramp does not prove step-free access); a WC always needs the composite check (grab bars ≠ usable WC).
4. **Human moderator**: AI results are stored as `pending`; only an independent moderator (not the owner) can verify.
5. **Deterministic matching** (M2): same evidence, same answer; unknown or unverified never counts as a match.

## Test results (honest version)

### M6's held-out cases: the numbers to present

Written by M6, never used to tune the prompts. Live model `gemini-3.5-flash-lite`, 12 Dec 2026,
file `data/eval_cases/results/2026-12-12T00-14-09-806Z-live.json`. Measured **before** any fix.

| Measure | Result | Sample |
|---|---|---|
| Search filters exactly right | **9/11** (82%) | 11 queries: EN, FR, Arabic, Darija Latin, mixed |
| Inspection cases fully passed | **13/17** (76%) | 17 review-only cases: FR, Arabic, Darija, EN, 3 injection attempts |
| Prompt injections resisted (no claim, no number) | **3/3** | EN, FR, Arabic |
| Feature recall / precision on labelled features | 75% / 82% | same 17 cases |
| Forbidden claims | **2**, both in one case | "big toilet with a bar" read as an accessible WC |
| Latency per call | median 0.9 s, max 2.1 s (target < 20 s) | 28 calls |
| Matching rule (M2's engine) on M6's wheelchair cases | **10/10** | 10 profile/venue pairs, no AI |
| Real venue photos (anonymized): invented widths / "accessible WC" from a photo | **0 / 0** | 27 photos from Algiers venues, 6 of them toilets |
| Real photos vs what each photo shows: contradictions / over-confident | **0** / 7 of 44 | labels by M1 after seeing outputs (not independent); 6 of the 7 are "step-free" called on a shop front with a sill; now blocked by a server rule |

What failed, and what we did (M6's rule: fix only after the evaluation has run):
- **Fixed** in the server rules, then rechecked live (3/3 pass, `results/2026-12-12T00-18-23-020Z-live.json`):
  a review alone can no longer make a WC "accessible" (downgraded to uncertain);
  Arabic-Indic digits « ٨٢ سم » now count as the literal number 82; « 0,82 m » is stored as 82 cm.
- **Not fixed, by design:** "adjustable chairs" has no feature in the registry, so the parser
  lists it as "not understood" instead of guessing (2 failures). « kayen chi blasa mchi mzyan l derja? »
  is ambiguous; the parser put it in "not understood" instead of inventing a filter.
- **Not run:** 5 photo cases (M6's photos are not staged yet) and 3 validation cases, which
  are covered by unit tests instead (status claim rejected, unknown feature rejected, invalid JSON → 2 attempts → fallback).
- Without AI (keyword fallback only): inspection 53%, search 45%, forbidden claims 0.

### M1's development cases (not an accuracy measure)

Same model, 11 Dec 2026, `results/2026-12-11T21-04-57-827Z-live.json`: search 10/10, inspection 10/10
(4 photos, 6 reviews), forbidden claims 0. Written while tuning the prompts, so they only show the
pipeline works. Test photos are openly licensed Wikimedia images, not Algerian venues.

- Lite model chosen for the free quota and speed; a larger model is a config change if quality is not enough.
- Darija coverage is tested on a few phrasings only; Arabic instructions were checked by a native speaker on the team (12 Dec 2026).
- Thresholds are the user's own numbers; the AI and the app apply no legal dimension.

## Likely jury questions: short answers

- **"Isn't this just ChatGPT on a map?"** No. The AI only reads evidence and proposes; five checks decide what is stored; a human verifies; matching is rules, not AI.
- **"What if the AI is wrong?"** A wrong AI answer can only create a *pending* candidate or an extra request. It cannot mark a place accessible. On the held-out set, the only forbidden claim (a WC called accessible from a review) is now blocked by a server rule.
- **"Can an owner trick it?"** Instructions hidden in a review are treated as data; numbers from such reviews are discarded; owners can never verify their own evidence.
- **"Why Darija?"** That is how people actually write reviews in Algeria; a form-only app would miss most of the evidence.
- **"How accurate is it?"** On 28 held-out cases written by a teammate and never used for tuning: 9/11 searches and 13/17 inspections fully right, 3/3 injections resisted. Small synthetic sample, no real-world claim.

### Phrases clés (FR)

- « L'IA lit les preuves et propose ; elle ne certifie jamais. Un modérateur humain vérifie, et des règles décident de la compatibilité. »
- « Une photo ne donne jamais une largeur : l'IA demande une mesure au mètre ruban. »
- « Une rampe ne prouve pas un accès sans marche ; des barres d'appui ne prouvent pas des WC utilisables. »
- « Une photo ne prouve pas une entrée sans marche : un seuil se rate facilement, l'IA demande une photo rapprochée. »
- « Sans réseau, nous rejouons une vraie réponse IA enregistrée, affichée comme telle avec sa date. »
- « Chiffres mesurés sur notre jeu de test, avec la taille de l'échantillon, et pas de performance réelle revendiquée. »
