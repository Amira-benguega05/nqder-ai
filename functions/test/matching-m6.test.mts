// M6's wheelchair-user matching cases (data/eval_cases/heldout_m6_matching.json, DT-03/DT-04)
// run through the backend engine. M6 feature IDs are placeholders: mapped to the registry here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { findMatches, type MatchVenue, type NeedInput } from '../src/matching/engine.js';

const MAP: Record<string, string> = {
  ramp_present: 'ramp', door_clearance_cm: 'door_clearance', wc_accessible: 'accessible_wc',
  adjustable_seating: 'accessible_seating', quiet_hours: 'quiet_hours', step_free_entrance: 'step_free_entrance',
};
const EXPECTED: Record<string, string> = { compatible: 'matches', incompatible: 'incompatible', unconfirmed: 'needs_confirmation' };

const data = JSON.parse(readFileSync(resolve(process.cwd(), '../data/eval_cases/heldout_m6_matching.json'), 'utf8'));
const now = new Date(`${data.meta.evaluation_date}T12:00:00Z`);

function state(s: { value: unknown; status: string }): string {
  if (s.status === 'verified') return s.value === false ? 'verified_unavailable' : 'verified_available';
  return s.status; // unknown | conflicting
}

for (const c of data.cases) {
  test(`M6 ${c.id}: ${c.expected.result}`, () => {
    const venue: MatchVenue = {
      id: c.venue.id, name: c.venue.id, type: c.venue.type, areaId: 'any', rating: c.venue.rating ?? null,
      features: Object.entries(c.seed as Record<string, any>).map(([k, s]) => ({
        featureId: MAP[k], state: state(s), value: s.value, validUntil: s.validUntil ?? null,
      })),
    };
    const need = (n: any): NeedInput => ({ feature_id: MAP[n.feature], value: n.value });
    const [m] = findMatches([venue], { category: null, area_id: null, essential: c.profile.essential.map(need), preferred: c.profile.preferred.map(need) }, now);
    assert.equal(m.state, EXPECTED[c.expected.result], JSON.stringify(m.reasons.map((r) => [r.feature_id, r.outcome, r.code])));
  });
}
