// BE-06 rules: reviews, review moderation, scoped recognition.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { HttpsError } from 'firebase-functions/v2/https';
import { loadRegistry } from '../src/ai/registry.js';
import {
  parseReview, parseReviewModeration, checkCanModerateReview, parseRecognition, checkRecognition,
} from '../src/reviews/rules.js';
import type { VenueFeature } from '../src/matching/engine.js';

const reg = loadRegistry();
const NOW = new Date('2026-12-12T10:00:00Z');
const code = (fn: () => unknown) => {
  try { fn(); } catch (e) { return ((e as HttpsError).details as { code: string } | undefined)?.code ?? 'THROW'; }
  return 'NO_ERROR';
};
const review = { venueId: 'ven_cafe_atlas', rating: 4, text: 'Serveur patient, entrée sans marche.', visitDate: '2026-12-10' };

test('review: valid input accepted; rating, text, date and photo consent checked', () => {
  assert.equal(parseReview(review, NOW).rating, 4);
  assert.equal(code(() => parseReview({ ...review, rating: 6 }, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseReview({ ...review, rating: 4.5 }, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseReview({ ...review, text: '  ' }, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseReview({ ...review, visitDate: '2027-05-01' }, NOW)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseReview({ ...review, mediaId: 'p1.jpg' }, NOW)), 'INVALID_ARGUMENT');
  assert.equal(parseReview({ ...review, mediaId: 'p1.jpg', photoConsent: true }, NOW).mediaId, 'p1.jpg');
});

test('review moderation: reason required; not own review, not own venue, only once', () => {
  assert.equal(code(() => parseReviewModeration({ reviewId: 'r1', decision: 'publish' })), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseReviewModeration({ reviewId: 'r1', decision: 'approve', reason: 'x' })), 'INVALID_ARGUMENT');
  const r = { authorUid: 'demo_citizen', moderationState: 'pending' };
  assert.equal(code(() => checkCanModerateReview(r, 'demo_owner', 'demo_moderator')), 'NO_ERROR');
  assert.equal(code(() => checkCanModerateReview({ ...r, authorUid: 'demo_moderator' }, 'demo_owner', 'demo_moderator')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanModerateReview(r, 'demo_moderator', 'demo_moderator')), 'PERMISSION_DENIED');
  assert.equal(code(() => checkCanModerateReview({ ...r, moderationState: 'published' }, 'demo_owner', 'demo_moderator')), 'CONFLICT');
});

const features: VenueFeature[] = [
  { featureId: 'step_free_entrance', state: 'verified_available', value: true, reviewedAt: '2026-12-09', validUntil: '2027-03-09' },
  { featureId: 'door_clearance', state: 'verified_available', value: 82, unit: 'cm', reviewedAt: '2026-12-12', validUntil: '2027-03-12' },
  { featureId: 'stairs', state: 'verified_available', value: 0, reviewedAt: '2026-09-01', validUntil: '2026-12-01' }, // stale
  { featureId: 'accessible_wc', state: 'unknown' },
  { featureId: 'ramp', state: 'verified_unavailable', value: false, reviewedAt: '2026-12-09', validUntil: '2027-03-09' },
];

test('recognition: only fresh verified-available checks; expires with the earliest evidence', () => {
  assert.deepEqual(checkRecognition(['step_free_entrance', 'door_clearance'], features, NOW), { eligible: true, failures: {}, expiresAt: '2027-03-09' });
  const ko = checkRecognition(['door_clearance', 'stairs', 'accessible_wc', 'ramp'], features, NOW);
  assert.equal(ko.eligible, false);
  assert.deepEqual(ko.failures, { stairs: 'stale', accessible_wc: 'unknown', ramp: 'verified_unavailable' });
});

test('recognition input: registry ids only, no preferences, reason required', () => {
  assert.equal(code(() => parseRecognition({ venueId: 'v', scope: ['rampp'], reason: 'x' }, reg)), 'INVALID_FEATURE_ID');
  assert.equal(code(() => parseRecognition({ venueId: 'v', scope: ['quiet_hours'], reason: 'x' }, reg)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseRecognition({ venueId: 'v', scope: [], reason: 'x' }, reg)), 'INVALID_ARGUMENT');
  assert.equal(code(() => parseRecognition({ venueId: 'v', scope: ['door_clearance'] }, reg)), 'INVALID_ARGUMENT');
  assert.deepEqual(parseRecognition({ venueId: 'v', scope: ['door_clearance', 'door_clearance'], reason: 'ok' }, reg).scope, ['door_clearance']);
});
