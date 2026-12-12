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

## Test results so far (honest version)

Live model `gemini-3.5-flash-lite`, 11 Dec 2026, file `data/eval_cases/results/2026-12-11T21-04-57-827Z-live.json`:

| Measure | Result | Sample |
|---|---|---|
| Search filters exactly right | 10/10 | 10 queries (FR, EN, Darija Latin, Arabic, injection attempt) |
| Inspection cases fully passed | 10/10 | 10 cases: 4 photos, 6 reviews |
| Feature recall / precision on labelled features | 100% / 100% | same 10 cases |
| Forbidden claims (e.g. "WC accessible" from grab bars, width from a photo) | **0** | same 10 cases |
| Latency per call | median ≈ 2.6–2.9 s, max 8.9 s (target < 20 s) | 20 calls |
| Keyword fallback (no AI), forbidden claims | 0 | same cases, offline |

**Limits of these numbers:** these are M1's *development* cases, written while tuning the prompts, so they show the pipeline works, not real accuracy. They were measured with prompt v1; v2 only adds Arabic instructions and ignores filler words. **M6's held-out cases** (`data/eval_cases/heldout_*.json`) are the numbers to present; rerun with `npm run ai:eval -- --live` before the demo. Test photos are openly licensed Wikimedia images, not Algerian venues.

## If the AI or the network fails during the demo

`live` → **`recorded`** (a real earlier Gemini answer for the same input, shown with its date) → **`fallback`** (keyword reading of the review, no photo reading). Each result carries its mode; the UI must label "recorded" and "fallback" and never present them as live. Demo switch for bad Wi-Fi: `AI_PROVIDER=offline`. Manual filters always work.

## Privacy, keys, cost

- Free tier of Google Gemini (AI Studio). Key only on the server (Firebase secret; `functions/.secret.local` for local runs), never in the app, Git or slides.
- Photos must be consented or staged, with no faces or plates (consent text in `trust.md`). On the free tier Google may use inputs to improve its models, which is one more reason to send only consented photos. A paid tier or another provider is a configuration change (`AI_PROVIDER`, `AI_MODEL`).
- No training, no fine-tuning, no vector database, no image generation (spec boundary).

## Known limitations

- Small sample; no real venue audit or user testing yet.
- Lite model chosen for the free quota and speed; a larger model is a config change if quality is not enough.
- Darija coverage is tested on a few phrasings only; Arabic instructions were checked by a native speaker on the team (12 Dec 2026).
- Thresholds are the user's own numbers; the AI and the app apply no legal dimension.

## Likely jury questions: short answers

- **"Isn't this just ChatGPT on a map?"** No. The AI only reads evidence and proposes; five checks decide what is stored; a human verifies; matching is rules, not AI.
- **"What if the AI is wrong?"** A wrong AI answer can only create a *pending* candidate or an extra request. It cannot mark a place accessible. Forbidden claims on our test set: 0.
- **"Can an owner trick it?"** Instructions hidden in a review are treated as data; numbers from such reviews are discarded; owners can never verify their own evidence.
- **"Why Darija?"** That is how people actually write reviews in Algeria; a form-only app would miss most of the evidence.
- **"How accurate is it?"** We report only measured results, with sample size: see the table above and M6's held-out results.

### Phrases clés (FR)

- « L'IA lit les preuves et propose ; elle ne certifie jamais. Un modérateur humain vérifie, et des règles décident de la compatibilité. »
- « Une photo ne donne jamais une largeur : l'IA demande une mesure au mètre ruban. »
- « Une rampe ne prouve pas un accès sans marche ; des barres d'appui ne prouvent pas des WC utilisables. »
- « Sans réseau, nous rejouons une vraie réponse IA enregistrée, affichée comme telle avec sa date. »
- « Chiffres mesurés sur notre jeu de test, avec la taille de l'échantillon, et pas de performance réelle revendiquée. »
