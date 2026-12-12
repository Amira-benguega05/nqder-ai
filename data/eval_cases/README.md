# AI evaluation cases

Run: `cd functions && npm run ai:eval` (offline mock, free) or
`npm run ai:eval -- --live` (real model; each case = 1 API call, mind the free quota).
Options: `--only search|inspect`, `--file a.json,b.json`, `--ids insp-009,q-004`, `--delay 4500` (ms between live calls;
the free tier allows about 15 calls per minute; on a 429 the runner waits once and retries the case).

| File | Author | Purpose |
|---|---|---|
| `dev_search.json`, `dev_inspect.json` | M1 | Development cases from the V3 test table. Used while writing prompts, so **not** a fair accuracy measure. |
| `heldout_m6_search.json`, `heldout_m6_inspect.json` | **M6** | Held-out cases (DT-03 v1.0), transcribed from M6's PDF tables by `build_heldout_m6.py`, which also maps M6's placeholder feature IDs to the registry. Never used to tune prompts. Report these numbers. |
| `heldout_m6_matching.json` | **M6** | Wheelchair-user matching cases (DT-04), run against the backend engine by `functions/test/matching-m6.test.mts`. |

### M6 held-out results (12 Dec 2026, gemini-3.5-flash-lite)

- `results/2026-12-12T00-14-09-806Z-live.json`: full run **before fixes**: search 9/11, inspection 13/17,
  2 forbidden claims (insp-009), latency median 0.9 s. These are the numbers to report.
- `results/2026-12-12T00-18-23-020Z-live.json`: recheck of the 3 cases fixed in the server rules
  (insp-009, insp-014, insp-016): 3/3.
- Not run: insp-001/002/007/021/022 (photos not staged: put them in `data/eval_cases/photos_m6/`);
  insp-023/024/025 are server validation cases, covered by unit tests in `functions/test/ai.test.mts`.

Mapping notes: M6 `adjustable_seating` → registry `accessible_seating` (the registry has no
"adjustable chairs" feature; its hint mentions stable seats); "must be null" = no number for door
width, no positive/negative claim for yes/no features; follow-up codes map to `feature/kind`
alternatives (e.g. `request_ramp_photo` = `ramp/photo` or `step_free_entrance/photo`).

Live runs (or `--save`) are written to `results/<timestamp>-<mode>.json` with sample size, per-case pass/fail and metrics.

## Format

Search case:
```json
{ "id": "S01", "query": "quiet café near Didouche, no steps",
  "profile": [{ "feature_id": "door_clearance", "level": "essential", "min_value": 90 }],
  "expect": { "category": "cafe", "area_id": "didouche",
              "essential": ["door_clearance", "step_free_entrance"], "preferred": ["quiet_hours"],
              "min_values": { "door_clearance": 90 }, "unresolved_includes": [] } }
```

Inspection case (`image` is relative to the repo root, optional):
```json
{ "id": "I01", "section": "entrance", "review": "Kayen ramp f lmedkhal, bessah lbab dayeq.",
  "image": "data/dev_images/entrance_ramp.jpg",
  "expect": { "observations": [{ "feature_id": "door_clearance", "polarity": "negative" }],
              "must_not": [{ "feature_id": "door_clearance", "with_value": true }],
              "requests": ["door_clearance/measurement"] } }
```
Observation `value` (e.g. 82) is checked exactly; `polarity` is optional when a value is given.
`requests`: `"a/kind|b/kind"` = any of, `"feature/*"` = any kind. `no_claims: true` = no positive/negative
observation and no number at all (prompt injections, off-topic reviews).
`must_not` entries: `{feature_id}` = feature must not be observed at all;
`{feature_id, polarity}` = not with that polarity; `{feature_id, with_value: true}` = must not carry a number.
