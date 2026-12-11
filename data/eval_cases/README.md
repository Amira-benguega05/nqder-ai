# AI evaluation cases

Run: `cd functions && npm run ai:eval` (offline mock, free) or
`npm run ai:eval -- --live` (real model; each case = 1 API call, mind the free quota).
Options: `--only search|inspect`, `--file <name>.json`, `--delay 1500` (ms between live calls).

| File | Author | Purpose |
|---|---|---|
| `dev_search.json`, `dev_inspect.json` | M1 | Development cases from the V3 test table. Used while writing prompts, so **not** a fair accuracy measure. |
| `heldout_search.json`, `heldout_inspect.json` | **M6** | Held-out cases (≥20 inspection, 8–12 search), never shown to M1 while tuning prompts. Report these numbers. |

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
`must_not` entries: `{feature_id}` = feature must not be observed at all;
`{feature_id, polarity}` = not with that polarity; `{feature_id, with_value: true}` = must not carry a number.
