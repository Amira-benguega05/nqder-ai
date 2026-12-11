// Console matching preview: must agree with M3's FixtureRepository.findMatches.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { matchVenues, type Venue, type Filters } from '../scripts/ai/match-preview.mjs';

const NOW = new Date('2026-12-12T10:00:00Z');
const atlas = (door: Venue['features'][number]): Venue => ({
  id: 'ven_cafe_atlas', name: 'Café Atlas', type: 'cafe', areaId: 'didouche', rating: { mean: 4.5 },
  features: [
    { featureId: 'step_free_entrance', state: 'verified_available', value: true, validUntil: '2027-03-09' },
    door,
  ],
});
const doorUnknown = { featureId: 'door_clearance', state: 'unknown', unit: 'cm' };
const door82 = { featureId: 'door_clearance', state: 'verified_available', value: 82, unit: 'cm', validUntil: '2027-03-12' };
const f = (min: number): Filters => ({
  category: 'cafe', area_id: 'didouche',
  essential: [{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: min, unit: 'cm' }],
  preferred: [{ feature_id: 'quiet_hours', value: 'quiet' }],
});

test('pitch: unknown door width is "to confirm", never a match', () => {
  const [m] = matchVenues(f(90), [atlas(doorUnknown)], NOW);
  assert.equal(m.state, 'needs_confirmation');
});

test('pitch: after 82 cm is verified, profile A (75) matches and profile B (90) is incompatible', () => {
  assert.equal(matchVenues(f(75), [atlas(door82)], NOW)[0].state, 'matches');
  const b = matchVenues(f(90), [atlas(door82)], NOW)[0];
  assert.equal(b.state, 'incompatible');
  assert.deepEqual(b.reasons.find((r) => r.feature_id === 'door_clearance')?.outcome, 'fail');
});

test('expired verification counts as stale and does not satisfy an essential need', () => {
  const v = atlas({ featureId: 'door_clearance', state: 'verified_available', value: 95, unit: 'cm', validUntil: '2026-11-18' });
  const [m] = matchVenues(f(90), [v], NOW);
  assert.equal(m.state, 'needs_confirmation');
  assert.equal(m.reasons.find((r) => r.feature_id === 'door_clearance')?.state, 'stale');
});

test('category and area filter venues out; matches sort before "to confirm"', () => {
  const other: Venue = { ...atlas(door82), id: 'x', name: 'Elsewhere', areaId: 'hydra' };
  const conf: Venue = { ...atlas(doorUnknown), id: 'y', name: 'Unknown door' };
  const out = matchVenues(f(75), [conf, other, atlas(door82)], NOW);
  assert.deepEqual(out.map((m) => m.name), ['Café Atlas', 'Unknown door']);
});
