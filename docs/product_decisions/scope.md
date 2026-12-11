# PR-01 · Scope freeze

Owner: M5 · Freeze by: H1 · Checked: 11 Dec 2026

The MVP proves one thing: a citizen's essential need, an owner's photo and a moderator's check together change a match result, with source and date shown. Everything outside that loop is P1 or later.

Labels: **Sourced** (page opened, see `docs/sources/sources.md`) · **Proposal** (team decision) · **To validate** (needs qualified local input).

## User problem (Proposal wording)

A person with access needs in Algiers cannot tell, before leaving home, whether a café has a step, a narrow door or an unusable WC. When information exists, nobody can see who checked it or when. Owners do not know which barrier matters most or how to prove an improvement.

Context we can state (Sourced):

- Algeria ratified the UN Convention on the Rights of Persons with Disabilities in 2009.
- Law 25-01 of 20 February 2025 covers the protection and promotion of persons with disabilities.
- Executive Decree 26-98 of 31 January 2026 sets accessibility modalities; article 2 says buildings and public places must meet technical norms.
- We have not read the decree's technical norms, so we quote no Algerian dimension.

## Primary journey (one story, rehearsed end to end)

1. Citizen sets essential needs (step-free entrance, door width in cm) and a preferred need (quiet).
2. Citizen types "café calme près de Didouche, sans marches"; AI returns editable filters.
3. Café Atlas shows "needs confirmation": entrance verified, door width unknown.
4. Owner uploads an entrance photo and a Darija review; AI finds a ramp candidate and asks for a tape measurement.
5. Owner submits 82 cm; the owner cannot verify it.
6. An independent moderator approves with reason and date.
7. Profile A (needs 75 cm) now matches the door criterion; Profile B (needs 90 cm) does not. Owner sees the next checklist item.

The owner's 82 cm stays a report until the moderator approves it; only then does the server recompute each profile's match.

## Five demo venues (Proposal, all fictional)

Each venue exercises one evidence state from the test table. M6 builds the seed; M5 confirms no name matches a real Algiers business before H2.

| Venue ID | Name (fictional) | Type · area | Demo role | Key evidence state |
| --- | --- | --- | --- | --- |
| ven_cafe_atlas | Café Atlas | Café · Didouche | Main demo venue | Entrance verified; door unknown, then verified 82 cm |
| ven_le_jardin | Le Jardin | Café · Didouche | Fully documented match | All selected essentials verified; door 92 cm; quiet note dated |
| ven_dar_bahia | Dar Bahia | Restaurant · Didouche | Verified incompatible | Stairs only; step-free verified unavailable |
| ven_el_qods | El Qods | Restaurant · Hydra | Conflict | Ramp seen in photo; review says ramp is blocked |
| ven_les_arcades | Les Arcades | Café · Hydra | Stale | WC verified once, validUntil passed |

## Eight P0 checks (IDs frozen from the specification)

| Feature ID | Value type | Unit | Counts as verified (Proposal) |
| --- | --- | --- | --- |
| step_free_entrance | composite | — | Moderator confirms continuous route and threshold from photo + visit |
| stairs | numeric (count) | steps | Photo + count; alternative entrance noted |
| ramp | composite | cm (rise, length, width) | Photo + tape measurements; ramp alone never proves step-free |
| door_clearance | numeric | cm | Tape measurement of the clear opening, with date |
| accessible_wc | composite | cm | Door, turning space and grab bars each checked; a sign alone never counts |
| interior_circulation | numeric | cm | Narrowest aisle measured |
| accessible_parking | composite | cm | Bay and access aisle measured, or "not applicable" with reason |
| accessible_seating | composite | cm | Under-table height and clear floor space measured |

Quietness is a dated, optional preference note (`quiet_hours`), not a ninth check. No photo can set it.

## P1 and out of scope (frozen)

- **P1**, only after the full P0 loop works: map of seed coordinates, voluntary practical-needs review tags, broader sensory features, owner claim and disputes.
- **Later:** AI before/after images, payments and promoted listings.
- **Out:** nationwide data, custom model training, route navigation, medical diagnosis, legal certification.
- If behind schedule, cut in the work plan's order. Never cut source/date display, unknown handling or role checks.

## Open checks before H2

- [ ] Confirm no venue name matches a real business in Algiers.
- [ ] Team sign-off on the eight "counts as verified" rules.
