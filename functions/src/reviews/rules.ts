// BE-06 rules, pure (no Firestore, `now` passed in):
//   reviews      - experience ratings, pending until a moderator publishes them
//   recognition  - a scoped, dated, revocable mark, only for checks verified and still fresh
import type { Registry } from '../ai/registry.js';
import { appError } from '../common/errors.js';
import { id, mediaIdOf, optDate, optId, optString } from '../common/input.js';
import { effectiveState, type VenueFeature } from '../matching/engine.js';

// ------------------------------------------------------------ reviews

export interface ReviewInput {
  venueId: string;
  rating: number;
  text: string;
  visitDate: string;
  mediaId: string | null;
  idempotencyKey: string | null;
}

export function parseReview(d: Record<string, unknown>, now: Date): ReviewInput {
  const venueId = id(d.venueId, 'venueId');
  const rating = d.rating;
  if (typeof rating !== 'number' || !Number.isInteger(rating) || rating < 1 || rating > 5) {
    throw appError('INVALID_ARGUMENT', 'rating must be a whole number from 1 to 5');
  }
  const text = optString(d.text, 'text', 2000)?.trim() ?? '';
  if (!text) throw appError('INVALID_ARGUMENT', 'text is required');
  const visitDate = optDate(d.visitDate, 'visitDate');
  if (!visitDate) throw appError('INVALID_ARGUMENT', 'visitDate is required');
  if (new Date(visitDate).getTime() > now.getTime() + 24 * 3600 * 1000) throw appError('INVALID_ARGUMENT', 'visitDate is in the future');
  const mediaId = d.mediaId == null || d.mediaId === '' ? null : mediaIdOf(d.mediaId);
  if (mediaId && d.photoConsent !== true) throw appError('INVALID_ARGUMENT', 'photoConsent must be true to attach a photo');
  return { venueId, rating, text, visitDate, mediaId, idempotencyKey: optId(d.idempotencyKey, 'idempotencyKey') };
}

export interface ReviewModerationInput {
  reviewId: string;
  decision: 'publish' | 'reject';
  reason: string;
}

export function parseReviewModeration(d: Record<string, unknown>): ReviewModerationInput {
  const reviewId = id(d.reviewId, 'reviewId');
  if (d.decision !== 'publish' && d.decision !== 'reject') throw appError('INVALID_ARGUMENT', 'decision must be publish or reject');
  const reason = optString(d.reason, 'reason', 500)?.trim();
  if (!reason) throw appError('INVALID_ARGUMENT', 'reason is required (recorded in the audit trail)');
  return { reviewId, decision: d.decision, reason };
}

/** Same independence rule as evidence: not your own review, not your own venue, only once. */
export function checkCanModerateReview(
  review: { authorUid: string; moderationState: string }, venueOwnerId: string | null, moderatorUid: string,
): void {
  if (review.authorUid === moderatorUid) throw appError('PERMISSION_DENIED', 'You cannot moderate your own review');
  if (venueOwnerId && venueOwnerId === moderatorUid) throw appError('PERMISSION_DENIED', 'You cannot moderate reviews of a venue you own');
  if (review.moderationState !== 'pending') throw appError('CONFLICT', `This review was already ${review.moderationState}`);
}

// ------------------------------------------------------------ recognition

export const RECOGNITION_CRITERIA_VERSION = 'recognition.v1';

export interface RecognitionInput {
  venueId: string;
  scope: string[];
  reason: string;
}

export function parseRecognition(d: Record<string, unknown>, reg: Registry): RecognitionInput {
  const venueId = id(d.venueId, 'venueId');
  if (!Array.isArray(d.scope) || d.scope.length === 0) throw appError('INVALID_ARGUMENT', 'scope must list at least one featureId');
  const scope = [...new Set(d.scope)].map((f, i) => {
    const def = typeof f === 'string' ? reg.feature(f) : undefined;
    if (!def) throw appError('INVALID_FEATURE_ID', `scope[${i}] is not in the feature registry`);
    if (def.preferenceOnly) throw appError('INVALID_ARGUMENT', `${def.id} is a preference and cannot be recognised`);
    return def.id;
  });
  const reason = optString(d.reason, 'reason', 500)?.trim();
  if (!reason) throw appError('INVALID_ARGUMENT', 'reason is required (recorded in the audit trail)');
  return { venueId, scope, reason };
}

export interface Eligibility {
  eligible: boolean;
  /** featureId -> why it does not qualify (e.g. "stale", "unknown", "verified_unavailable"). */
  failures: Record<string, string>;
  /** The recognition expires with its earliest-expiring evidence. */
  expiresAt: string | null;
}

/**
 * Recognition covers only what was independently verified as available and is
 * still fresh. It never says "accessible" in general: only the listed checks.
 */
export function checkRecognition(scope: string[], features: VenueFeature[], now: Date): Eligibility {
  const byId = new Map(features.map((f) => [f.featureId, f]));
  const failures: Record<string, string> = {};
  const until: string[] = [];
  for (const fid of scope) {
    const f = byId.get(fid);
    const state = effectiveState(f, now);
    if (state !== 'verified_available') { failures[fid] = state; continue; }
    if (!f?.validUntil) { failures[fid] = 'no_expiry'; continue; }
    until.push(String(f.validUntil));
  }
  const eligible = Object.keys(failures).length === 0;
  return { eligible, failures, expiresAt: eligible ? until.sort()[0] : null };
}
