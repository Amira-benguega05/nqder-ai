// Evidence and moderation rules (BE-04; work plan M2 acceptance, spec FR06/FR08).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { HttpsError } from 'firebase-functions/v2/https';
import { loadRegistry } from '../src/ai/registry.js';
import { parseMeasurement, parseModeration, parseWithdraw, checkCanWithdraw, checkCanModerate, decideApproval, type ObservationDoc } from '../src/evidence/rules.js';
import { evaluateVenue, type VenueFeature } from '../src/matching/engine.js';

const reg = loadRegistry();
const NOW = new Date('2026-12-12T10:00:00Z');
const def = (id: string) => reg.feature(id)!;
const code = (fn: () => unknown) => {
  try { fn(); } catch (e) { return (e as HttpsError).details && ((e as HttpsError).details as { code: string }).code; }
  return 'NO_ERROR';
};
const obs = (o: Partial<ObservationDoc> = {}): ObservationDoc => ({
  venueId: 'ven_cafe_atlas', featureId: 'door_clearance', sourceType: 'measurement', status: 'pending',
  value: 82, unit: 'cm', submittedBy: 'demo_owner', submitterRole: 'owner',
  createdAt: '2026-12-12T09:00:00Z', capturedAt: '2026-12-12', method: 'tape_measure', ...o,
});
const measurement = { venueId: 'ven_cafe_atlas', featureId: 'door_clearance', value: 82, unit: 'cm', method: 'tape_measure', measuredAt: '2026-12-12' };

// ---------------------------------------------------------------- measurement input

test('measurement: 82 cm door with tape measure is accepted', () => {
  const m = parseMeasurement(measurement, reg, NOW);
  assert.equal(m.value, 82);
  assert.equal(m.unit, 'cm');
});

test('measurement: invalid feature id, wrong unit, missing date, future date, quiet_hours are rejected', () => {
  assert.equal(code(() => parseMeasurement({ ...measurement, featureId: 'rampp' }, reg, NOW)), 'INVALID_FEATURE_ID');
  assert.equal(code(() => parseMeasurement({ ...measurement, unit: 'mm' }, reg, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseMeasurement({ ...measurement, value: '82' }, reg, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseMeasurement({ ...measurement, measuredAt: undefined }, reg, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseMeasurement({ ...measurement, measuredAt: '2027-06-01' }, reg, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseMeasurement({ ...measurement, method: 'guess' }, reg, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseMeasurement({ ...measurement, featureId: 'quiet_hours', value: true, unit: null }, reg, NOW)), 'INVALID_ARGUMENT');
});

test('measurement: a submitter cannot send a state, only a value', () => {
  const m = parseMeasurement({ ...measurement, state: 'verified_available', status: 'approved' }, reg, NOW) as unknown as Record<string, unknown>;
  assert.ok(!('state' in m) && !('status' in m));
});

// ---------------------------------------------------------------- moderation

test('moderation: reason is required', () => {
  assert.equal(code(() => parseModeration({ observationId: 'o1', decision: 'approve' })), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseModeration({ observationId: 'o1', decision: 'maybe', reason: 'x' })), 'INVALID_ARGUMENT');
});

test('owner cannot verify their own evidence; moderator cannot moderate own venue or own submission', () => {
  assert.equal(code(() => checkCanModerate(obs(), 'demo_owner', 'demo_owner')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanModerate(obs({ submittedBy: 'demo_citizen' }), 'demo_moderator', 'demo_moderator')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanModerate(obs({ submittedBy: 'demo_moderator' }), 'demo_owner', 'demo_moderator')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanModerate(obs(), 'demo_owner', 'demo_moderator')), 'NO_ERROR');
});

test('already decided evidence cannot be decided again', () => {
  assert.equal(code(() => checkCanModerate(obs({ status: 'approved' }), 'demo_owner', 'demo_moderator')), 'CONFLICT');
});

test('approving a measurement: verified with value, review date and 90-day expiry', () => {
  const u = decideApproval(obs(), def('door_clearance'), { value: null, unit: null }, NOW, 90);
  assert.deepEqual(
    { state: u.state, value: u.value, unit: u.unit, capturedAt: u.capturedAt, validUntil: u.validUntil },
    { state: 'verified_available', value: 82, unit: 'cm', capturedAt: '2026-12-12', validUntil: '2027-03-12' },
  );
  assert.equal(u.reviewedAt, NOW.toISOString());
});

test('approving an AI "narrow door" observation without a value is refused (no invented width)', () => {
  const ai = obs({ sourceType: 'review', value: null, observation: 'reported_narrow', polarity: 'negative', method: null });
  assert.equal(code(() => decideApproval(ai, def('door_clearance'), { value: null, unit: null }, NOW, 90)), 'INVALID_ARGUMENT');
  // ...unless the moderator records the value they measured.
  assert.equal(decideApproval(ai, def('door_clearance'), { value: 78, unit: 'cm' }, NOW, 90).value, 78);
});

test('boolean features follow polarity; uncertain needs an explicit value', () => {
  const ramp = (polarity: ObservationDoc['polarity']) => obs({ featureId: 'ramp', sourceType: 'photo', value: null, unit: null, polarity, method: null });
  assert.equal(decideApproval(ramp('positive'), def('ramp'), { value: null, unit: null }, NOW, 90).state, 'verified_available');
  assert.equal(decideApproval(ramp('negative'), def('ramp'), { value: null, unit: null }, NOW, 90).state, 'verified_unavailable');
  assert.equal(code(() => decideApproval(ramp('uncertain'), def('ramp'), { value: null, unit: null }, NOW, 90)), 'INVALID_ARGUMENT');
  assert.equal(code(() => decideApproval(ramp('positive'), def('ramp'), { value: 3, unit: null }, NOW, 90)), 'INVALID_ARGUMENT');
});

test('quiet_hours approval stays a dated report, never verified', () => {
  const q = obs({ featureId: 'quiet_hours', sourceType: 'review', value: null, unit: null, polarity: 'positive', method: null });
  const u = decideApproval(q, def('quiet_hours'), { value: null, unit: null }, NOW, 90);
  assert.equal(u.state, 'user_reported');
  assert.equal(u.value, 'quiet');
  assert.equal(u.validUntil, null);
});

test('demo story: approved 82 cm moves Café Atlas from needs_confirmation to A matches / B incompatible', () => {
  const before: VenueFeature[] = [
    { featureId: 'step_free_entrance', state: 'verified_available', value: true, validUntil: '2027-03-09' },
    { featureId: 'door_clearance', state: 'unknown' },
  ];
  const venue = (features: typeof before) => ({ id: 'ven_cafe_atlas', name: 'Café Atlas', type: 'cafe', areaId: 'didouche', features });
  const q = (door: number) => ({ category: null, area_id: null, essential: [{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: door }], preferred: [] });
  assert.equal(evaluateVenue(venue(before), q(75), NOW).state, 'needs_confirmation');

  const u = decideApproval(obs(), def('door_clearance'), { value: null, unit: null }, NOW, 90);
  const after = before.map((f) => (f.featureId === 'door_clearance' ? { featureId: 'door_clearance', ...u } : f));
  assert.equal(evaluateVenue(venue(after), q(75), NOW).state, 'matches');
  assert.equal(evaluateVenue(venue(after), q(90), NOW).state, 'incompatible');
});

test('measurement: optional photo of the tape (mediaId with extension); bad names rejected', () => {
  assert.equal(parseMeasurement({ ...measurement, mediaId: 'tape_82.jpg' }, reg, NOW).mediaId, 'tape_82.jpg');
  assert.equal(parseMeasurement(measurement, reg, NOW).mediaId, null);
  assert.equal(code(() => parseMeasurement({ ...measurement, mediaId: '../x.jpg' }, reg, NOW)), 'INVALID_ARGUMENT');
});

test('withdraw: submitter only, pending only, 1-50 ids', () => {
  assert.deepEqual(parseWithdraw({ observationIds: ['a', 'a', 'b'] }).observationIds, ['a', 'b']);
  assert.equal(code(() => parseWithdraw({ observationIds: [] })), 'INVALID_ARGUMENT');
  assert.equal(code(() => checkCanWithdraw(obs(), 'demo_owner')), 'NO_ERROR');
  assert.equal(code(() => checkCanWithdraw(obs(), 'demo_citizen')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanWithdraw(obs({ status: 'approved' }), 'demo_owner')), 'CONFLICT');
});

test('conflict: only credible contradictions of fresh verified state', async () => {
  const { contradicts } = await import('../src/evidence/rules.js');
  const door = reg.feature('door_clearance')!;
  const ramp = reg.feature('step_free_entrance')!;
  const quiet = reg.feature('quiet_hours')!;
  const vDoor = { featureId: 'door_clearance', state: 'verified_available', value: 82, unit: 'cm', validUntil: '2027-03-12' };
  assert.equal(contradicts(vDoor, { value: 75, polarity: null }, door, NOW), true, '75 vs 82 cm');
  assert.equal(contradicts(vDoor, { value: 80, polarity: null }, door, NOW), false, 'within 3 cm');
  assert.equal(contradicts(vDoor, { value: null, polarity: 'negative' }, door, NOW), false, 'vague "narrow" is not a contradiction');
  assert.equal(contradicts({ ...vDoor, validUntil: '2026-01-01' }, { value: 60, polarity: null }, door, NOW), false, 'stale: nothing to contradict');
  assert.equal(contradicts({ ...vDoor, state: 'unknown' }, { value: 60, polarity: null }, door, NOW), false);
  const vStep = { featureId: 'step_free_entrance', state: 'verified_available', value: true, validUntil: '2027-03-12' };
  assert.equal(contradicts(vStep, { value: null, polarity: 'negative' }, ramp, NOW), true);
  assert.equal(contradicts(vStep, { value: false, polarity: null }, ramp, NOW), true);
  assert.equal(contradicts(vStep, { value: null, polarity: 'uncertain' }, ramp, NOW), false);
  assert.equal(contradicts({ ...vStep, state: 'verified_unavailable' }, { value: null, polarity: 'positive' }, ramp, NOW), true);
  assert.equal(contradicts({ featureId: 'quiet_hours', state: 'verified_available', value: 'quiet', validUntil: '2027-03-12' }, { value: 'busy', polarity: 'negative' }, quiet, NOW), false);
  const already = { ...vDoor, state: 'conflicting', conflict: { prior: { state: 'verified_available', value: 82, unit: 'cm', reviewedAt: null, validUntil: '2027-03-12', reviewerId: 'm' }, observationIds: ['o1'], since: '' } };
  assert.equal(contradicts(already, { value: 70, polarity: null }, door, NOW), true, 'compares with the suspended verified value');
});
