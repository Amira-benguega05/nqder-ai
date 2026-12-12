// Matching acceptance tests (work plan M2 acceptance, spec V3 p.7, p.10, p.15).
// Pure function: no Firestore, no clock (now is passed in).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { evaluateVenue, findMatches, type MatchVenue, type MatchQuery } from '../src/matching/engine.js';

const NOW = new Date('2026-12-12T10:00:00Z');
const FRESH = '2027-03-01';
const EXPIRED = '2026-11-30';

const venue = (id: string, features: MatchVenue['features'], o: Partial<MatchVenue> = {}): MatchVenue => ({
  id, name: id, type: 'cafe', areaId: 'didouche', rating: { mean: 4, count: 3 }, features, ...o,
});
const door = (value: number | null, state = 'verified_available', validUntil = FRESH) =>
  ({ featureId: 'door_clearance', state, value, unit: 'cm', validUntil });
const entrance = (state = 'verified_available', validUntil: string | undefined = FRESH) =>
  ({ featureId: 'step_free_entrance', state, value: state === 'verified_available' ? true : null, validUntil });
const q = (essential: MatchQuery['essential'], preferred: MatchQuery['preferred'] = []): MatchQuery =>
  ({ category: null, area_id: null, essential, preferred });

test('82 cm verified door passes a 75 cm need and fails a 90 cm need', () => {
  const v = venue('dar', [entrance(), door(82)]);
  const a = evaluateVenue(v, q([{ feature_id: 'door_clearance', value: 75 }]), NOW);
  const b = evaluateVenue(v, q([{ feature_id: 'door_clearance', value: 90 }]), NOW);
  assert.equal(a.state, 'matches');
  assert.equal(a.reasons[0].outcome, 'pass');
  assert.equal(b.state, 'incompatible');
  assert.equal(b.reasons[0].outcome, 'fail');
  assert.equal(b.reasons[0].code, 'below_required');
  assert.equal(b.reasons[0].required, 90);
});

test('exact threshold passes (82 cm door, 82 cm need)', () => {
  const r = evaluateVenue(venue('v', [door(82)]), q([{ feature_id: 'door_clearance', value: 82 }]), NOW);
  assert.equal(r.state, 'matches');
});

test('unknown WC never passes an essential need', () => {
  const v = venue('v', [entrance(), { featureId: 'accessible_wc', state: 'unknown' }]);
  const r = evaluateVenue(v, q([{ feature_id: 'accessible_wc', value: true }]), NOW);
  assert.equal(r.state, 'needs_confirmation');
  assert.equal(r.reasons[0].outcome, 'unknown');
});

test('a feature with no record at all is unknown, not a pass', () => {
  const r = evaluateVenue(venue('v', []), q([{ feature_id: 'accessible_wc', value: true }]), NOW);
  assert.equal(r.state, 'needs_confirmation');
  assert.equal(r.reasons[0].state, 'unknown');
});

test('stale entrance (verification expired) never passes', () => {
  const v = venue('v', [entrance('verified_available', EXPIRED)]);
  const r = evaluateVenue(v, q([{ feature_id: 'step_free_entrance', value: true }]), NOW);
  assert.equal(r.state, 'needs_confirmation');
  assert.equal(r.reasons[0].state, 'stale');
  assert.equal(r.reasons[0].code, 'stale');
});

test('stale verified-unavailable is also only needs_confirmation (old barrier may be fixed)', () => {
  const v = venue('v', [{ featureId: 'step_free_entrance', state: 'verified_unavailable', value: false, validUntil: EXPIRED }]);
  const r = evaluateVenue(v, q([{ feature_id: 'step_free_entrance', value: true }]), NOW);
  assert.equal(r.state, 'needs_confirmation');
});

test('conflicting, AI-observed, user-reported and not-applicable never pass an essential', () => {
  for (const state of ['conflicting', 'ai_observed', 'user_reported', 'not_applicable']) {
    const v = venue('v', [{ featureId: 'ramp', state, value: true }]);
    const r = evaluateVenue(v, q([{ feature_id: 'ramp', value: true }]), NOW);
    assert.equal(r.state, 'needs_confirmation', state);
    assert.equal(r.reasons[0].outcome, 'unknown', state);
  }
});

test('verified door with no measured width needs a measurement for a numeric need', () => {
  const r = evaluateVenue(venue('v', [door(null)]), q([{ feature_id: 'door_clearance', value: 75 }]), NOW);
  assert.equal(r.state, 'needs_confirmation');
  assert.equal(r.reasons[0].code, 'measurement_missing');
});

test('verified unmet essential wins over unknown ones (incompatible)', () => {
  const v = venue('v', [{ featureId: 'step_free_entrance', state: 'verified_unavailable', value: false, validUntil: FRESH }]);
  const r = evaluateVenue(v, q([{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'accessible_wc', value: true }]), NOW);
  assert.equal(r.state, 'incompatible');
});

test('stairs: a maximum step count is compared as <= (0 steps passes, 3 fails)', () => {
  const need = q([{ feature_id: 'stairs', value: 0 }]);
  const ok = evaluateVenue(venue('a', [{ featureId: 'stairs', state: 'verified_available', value: 0, unit: 'steps', validUntil: FRESH }]), need, NOW);
  const ko = evaluateVenue(venue('b', [{ featureId: 'stairs', state: 'verified_available', value: 3, unit: 'steps', validUntil: FRESH }]), need, NOW);
  assert.equal(ok.state, 'matches');
  assert.equal(ko.state, 'incompatible');
});

test('preferences never change the match state; unknown preference is reported', () => {
  const v = venue('v', [entrance()]);
  const r = evaluateVenue(v, q([{ feature_id: 'step_free_entrance', value: true }], [{ feature_id: 'quiet_hours', value: 'quiet' }]), NOW);
  assert.equal(r.state, 'matches');
  const pref = r.reasons.find((x) => x.feature_id === 'quiet_hours')!;
  assert.equal(pref.essential, false);
  assert.equal(pref.outcome, 'unknown');
  assert.deepEqual(r.unknownPreferences, ['quiet_hours']);
});

test('quiet_hours sent as essential is treated as a preference only', () => {
  const v = venue('v', [entrance()]);
  const r = evaluateVenue(v, q([{ feature_id: 'quiet_hours', value: 'quiet' }]), NOW);
  assert.equal(r.state, 'matches');
  assert.equal(r.reasons[0].essential, false);
});

test('a dated quiet report satisfies the quiet preference; "busy" does not', () => {
  const quiet = venue('a', [{ featureId: 'quiet_hours', state: 'user_reported', value: 'quiet', capturedAt: '2026-12-02' }]);
  const busy = venue('b', [{ featureId: 'quiet_hours', state: 'user_reported', value: 'busy', capturedAt: '2026-12-02' }]);
  const need = q([], [{ feature_id: 'quiet_hours', value: 'quiet' }]);
  assert.equal(evaluateVenue(quiet, need, NOW).preferredSatisfied, 1);
  assert.equal(evaluateVenue(busy, need, NOW).preferredSatisfied, 0);
});

test('a feature in both essential and preferred counts once, as essential', () => {
  const r = evaluateVenue(venue('v', [entrance()]), q([{ feature_id: 'step_free_entrance', value: true }], [{ feature_id: 'step_free_entrance', value: true }]), NOW);
  assert.equal(r.reasons.length, 1);
  assert.equal(r.reasons[0].essential, true);
});

test('two numeric needs on the same feature: the stricter one applies', () => {
  const r = evaluateVenue(venue('v', [door(82)]), q([{ feature_id: 'door_clearance', value: 75 }, { feature_id: 'door_clearance', value: 90 }]), NOW);
  assert.equal(r.reasons.length, 1);
  assert.equal(r.reasons[0].required, 90);
  assert.equal(r.state, 'incompatible');
});

test('a five-star venue with an unmet essential is ranked below compatible venues and never "matches"', () => {
  const star = venue('star', [{ featureId: 'step_free_entrance', state: 'verified_unavailable', value: false, validUntil: FRESH }], { rating: { mean: 5, count: 40 } });
  const ok = venue('ok', [entrance()], { rating: { mean: 3, count: 2 } });
  const unsure = venue('unsure', [entrance('user_reported')], { rating: { mean: 4.9, count: 10 } });
  const res = findMatches([star, unsure, ok], q([{ feature_id: 'step_free_entrance', value: true }]), NOW);
  assert.deepEqual(res.map((r) => [r.venue.id, r.state]), [
    ['ok', 'matches'], ['unsure', 'needs_confirmation'], ['star', 'incompatible'],
  ]);
});

test('ranking inside a state: more preferences satisfied first', () => {
  const a = venue('a', [entrance()]);
  const b = venue('b', [entrance(), { featureId: 'accessible_seating', state: 'verified_available', value: true, validUntil: FRESH }]);
  const res = findMatches([a, b], q([{ feature_id: 'step_free_entrance', value: true }], [{ feature_id: 'accessible_seating', value: true }]), NOW);
  assert.deepEqual(res.map((r) => r.venue.id), ['b', 'a']);
});

test('category and area filter the candidate list', () => {
  const res = findMatches(
    [venue('c1', []), venue('r1', [], { type: 'restaurant' }), venue('c2', [], { areaId: 'hydra' })],
    { category: 'cafe', area_id: 'didouche', essential: [], preferred: [] }, NOW);
  assert.deepEqual(res.map((r) => r.venue.id), ['c1']);
});

test('demo story: after moderator verifies 82 cm, profile A (75) matches and B (90) does not', () => {
  const before = venue('atlas', [entrance(), door(null, 'user_reported', '')]);
  const after = venue('atlas', [entrance(), door(82)]);
  const A = q([{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: 75 }]);
  const B = q([{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: 90 }]);
  assert.equal(evaluateVenue(before, A, NOW).state, 'needs_confirmation');
  assert.equal(evaluateVenue(before, B, NOW).state, 'needs_confirmation');
  assert.equal(evaluateVenue(after, A, NOW).state, 'matches');
  assert.equal(evaluateVenue(after, B, NOW).state, 'incompatible');
});

test('quiet_hours preference sent as true counts as "quiet"', () => {
  const v = venue('q', [{ featureId: 'quiet_hours', state: 'user_reported', value: 'quiet' }]);
  const r = evaluateVenue(v, q([], [{ feature_id: 'quiet_hours', value: true }]), NOW);
  assert.equal(r.reasons[0].outcome, 'pass');
  assert.equal(r.preferredSatisfied, 1);
});
