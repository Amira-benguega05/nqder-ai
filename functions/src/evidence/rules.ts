// Evidence rules (BE-04), pure: no Firestore, `now` passed in.
//
// Everything a person or the AI submits is an observation with status
// "pending". Only a moderator turns one into feature state, never on their own
// submission or their own venue. Verified state always carries reviewedAt and
// validUntil (freshness), so it turns stale on its own.
import type { FeatureDef, Registry } from '../ai/registry.js';
import { appError } from '../common/errors.js';
import { optDate, optString, optId, id, mediaIdOf } from '../common/input.js';
import type { Role } from '../common/auth.js';
import { effectiveState, type VenueFeature } from '../matching/engine.js';

export type SourceType = 'photo' | 'review' | 'measurement';
/**
 * withdrawn = the submitter dropped it before a decision (e.g. marked an AI finding incorrect).
 * superseded = an older pending report on the same feature, answered by evidence a moderator approved.
 */
export type ObservationStatus = 'pending' | 'approved' | 'rejected' | 'withdrawn' | 'superseded';
export const METHODS = ['tape_measure', 'count', 'visit', 'photo'] as const;
export type Method = (typeof METHODS)[number];

export interface ObservationDoc {
  venueId: string;
  featureId: string;
  sourceType: SourceType;
  status: ObservationStatus;
  value: number | boolean | string | null;
  unit: string | null;
  submittedBy: string;
  submitterRole: Role;
  createdAt: string;
  /** When the evidence was captured (photo/review time, or the measurement date). */
  capturedAt: string;
  section?: string | null;
  observation?: string | null;
  polarity?: 'positive' | 'negative' | 'uncertain' | null;
  quote?: string | null;
  visibleCue?: string | null;
  mediaId?: string | null;
  requestId?: string | null;
  method?: Method | null;
  note?: string | null;
  inspectionId?: string | null;
  modelVersion?: string | null;
  promptVersion?: string | null;
  inferenceMode?: string | null;
  reviewedBy?: string | null;
  reviewedAt?: string | null;
  decisionReason?: string | null;
}

export interface FeatureUpdate {
  state: 'verified_available' | 'verified_unavailable' | 'user_reported';
  value: number | boolean | string | null;
  unit: string | null;
  sourceType: SourceType;
  method: string | null;
  capturedAt: string;
  reviewedAt: string;
  validUntil: string | null;
}

// ------------------------------------------------------------ measurement input

export interface MeasurementInput {
  venueId: string;
  featureId: string;
  value: number | boolean;
  unit: string | null;
  measuredAt: string;
  method: Method;
  requestId: string | null;
  /** Optional photo of the measurement (e.g. the tape), uploaded to media/{uid}/{mediaId}. */
  mediaId: string | null;
  note: string | null;
  idempotencyKey: string | null;
}

export function parseMeasurement(d: Record<string, unknown>, reg: Registry, now: Date): MeasurementInput {
  const venueId = id(d.venueId, 'venueId');
  const def = typeof d.featureId === 'string' ? reg.feature(d.featureId) : undefined;
  if (!def) throw appError('INVALID_FEATURE_ID', 'featureId is not in the feature registry');
  if (def.preferenceOnly) throw appError('INVALID_ARGUMENT', `${def.id} is a dated preference, not a measurement: submit it as a review`);

  let value: number | boolean;
  let unit: string | null = null;
  if (def.type === 'numeric') {
    if (typeof d.value !== 'number' || !Number.isFinite(d.value) || d.value < 0 || d.value > 10000) {
      throw appError('INVALID_ARGUMENT', `${def.id} needs a number in ${def.unit}`);
    }
    if (d.unit !== def.unit) throw appError('INVALID_ARGUMENT', `${def.id} is measured in ${def.unit}; send unit "${def.unit}"`);
    value = d.value;
    unit = def.unit;
  } else {
    if (typeof d.value !== 'boolean') throw appError('INVALID_ARGUMENT', `${def.id} needs true (present) or false (absent)`);
    value = d.value;
  }

  if (!METHODS.includes(d.method as Method)) throw appError('INVALID_ARGUMENT', `method must be one of ${METHODS.join(', ')}`);
  const measuredAt = optDate(d.measuredAt, 'measuredAt');
  if (!measuredAt) throw appError('INVALID_ARGUMENT', 'measuredAt is required (when the measurement was taken)');
  if (new Date(measuredAt).getTime() > now.getTime() + 24 * 3600 * 1000) throw appError('INVALID_ARGUMENT', 'measuredAt is in the future');

  return {
    venueId,
    featureId: def.id,
    value,
    unit,
    measuredAt,
    method: d.method as Method,
    requestId: optId(d.requestId, 'requestId'),
    mediaId: d.mediaId == null || d.mediaId === '' ? null : mediaIdOf(d.mediaId),
    note: optString(d.note, 'note', 500),
    idempotencyKey: optId(d.idempotencyKey, 'idempotencyKey'),
  };
}

// ------------------------------------------------------------ withdraw

export function parseWithdraw(d: Record<string, unknown>): { observationIds: string[]; reason: string | null } {
  if (!Array.isArray(d.observationIds) || d.observationIds.length === 0 || d.observationIds.length > 50) {
    throw appError('INVALID_ARGUMENT', 'observationIds must list 1 to 50 ids');
  }
  const observationIds = [...new Set(d.observationIds.map((x, i) => id(x, `observationIds[${i}]`)))];
  return { observationIds, reason: optString(d.reason, 'reason', 500) };
}

/** Only the submitter, only while pending. */
export function checkCanWithdraw(obs: Pick<ObservationDoc, 'submittedBy' | 'status'>, uid: string): void {
  if (obs.submittedBy !== uid) throw appError('PERMISSION_DENIED', 'You can only withdraw evidence you submitted');
  if (obs.status !== 'pending') throw appError('CONFLICT', `This evidence was already ${obs.status}`);
}

// ------------------------------------------------------------ moderation

export interface ModerationInput {
  observationId: string;
  decision: 'approve' | 'reject';
  reason: string;
  /** Optional corrected value (e.g. the moderator re-measured). */
  value: number | boolean | string | null;
  unit: string | null;
}

export function parseModeration(d: Record<string, unknown>): ModerationInput {
  const observationId = id(d.observationId, 'observationId');
  if (d.decision !== 'approve' && d.decision !== 'reject') throw appError('INVALID_ARGUMENT', 'decision must be approve or reject');
  const reason = optString(d.reason, 'reason', 500);
  if (!reason || !reason.trim()) throw appError('INVALID_ARGUMENT', 'reason is required (recorded in the audit trail)');
  const v = d.value;
  if (v !== undefined && v !== null && typeof v !== 'number' && typeof v !== 'boolean' && typeof v !== 'string') {
    throw appError('INVALID_ARGUMENT', 'value must be a number, true/false or a short text');
  }
  return {
    observationId,
    decision: d.decision,
    reason: reason.trim(),
    value: (v as ModerationInput['value']) ?? null,
    unit: optString(d.unit, 'unit', 20),
  };
}

/**
 * Independence check: the moderator may not decide on evidence they submitted
 * or on a venue they own. Already-decided evidence cannot be decided again.
 */
export function checkCanModerate(obs: ObservationDoc, venueOwnerId: string | null, moderatorUid: string): void {
  if (obs.submittedBy === moderatorUid) throw appError('PERMISSION_DENIED', 'You cannot moderate evidence you submitted');
  if (venueOwnerId && venueOwnerId === moderatorUid) throw appError('PERMISSION_DENIED', 'You cannot moderate evidence for a venue you own');
  if (obs.status !== 'pending') throw appError('CONFLICT', `This evidence was already ${obs.status}`);
}

const addDays = (d: Date, days: number) => new Date(d.getTime() + days * 86400000).toISOString().slice(0, 10);

/** The feature state an approval produces. Throws when the evidence cannot establish it. */
export function decideApproval(
  obs: ObservationDoc, def: FeatureDef, input: Pick<ModerationInput, 'value' | 'unit'>, now: Date, freshnessDays: number,
): FeatureUpdate {
  const base = {
    sourceType: obs.sourceType,
    method: obs.method ?? (obs.sourceType === 'measurement' ? null : obs.sourceType),
    capturedAt: obs.capturedAt,
    reviewedAt: now.toISOString(),
  };

  // quiet_hours: a moderator can accept a dated report, never "verify" quietness.
  if (def.preferenceOnly) {
    const value = typeof input.value === 'string' ? input.value
      : typeof obs.value === 'string' ? obs.value
        : obs.polarity === 'negative' ? 'busy' : obs.polarity === 'positive' ? 'quiet' : null;
    if (value === null) throw appError('INVALID_ARGUMENT', `Approving ${def.id} needs a value (quiet or busy)`);
    return { ...base, state: 'user_reported', value, unit: null, validUntil: null };
  }

  if (def.type === 'numeric') {
    const value = input.value ?? obs.value;
    if (typeof value !== 'number' || !Number.isFinite(value) || value < 0) {
      throw appError('INVALID_ARGUMENT', `Approving ${def.id} needs a measured value in ${def.unit}: send value, or reject and request a measurement`);
    }
    const unit = input.unit ?? obs.unit ?? def.unit;
    if (unit !== def.unit) throw appError('INVALID_ARGUMENT', `${def.id} is measured in ${def.unit}, not ${unit}`);
    return { ...base, state: 'verified_available', value, unit, validUntil: addDays(now, freshnessDays) };
  }

  // boolean / composite: present (true) or absent (false).
  if (input.value !== null && typeof input.value !== 'boolean') throw appError('INVALID_ARGUMENT', `${def.id} takes true or false`);
  const value = typeof input.value === 'boolean' ? input.value
    : typeof obs.value === 'boolean' ? obs.value
      : obs.polarity === 'positive' ? true : obs.polarity === 'negative' ? false : null;
  if (value === null) throw appError('INVALID_ARGUMENT', `This evidence is uncertain: send value true or false to approve ${def.id}`);
  return {
    ...base,
    state: value ? 'verified_available' : 'verified_unavailable',
    value,
    unit: null,
    validUntil: addDays(now, freshnessDays),
  };
}

// ------------------------------------------------------------ conflicts

/** Snapshot of the verified state a conflict suspends; restored if every contradicting report is rejected or withdrawn. */
export interface ConflictInfo {
  prior: { state: string; value: unknown; unit: string | null; reviewedAt: string | null; validUntil: string | null; reviewerId: string | null };
  observationIds: string[];
  since: string;
}

/** Measurement noise allowed before a number counts as a contradiction (cm: 3 cm or 5%; counts: none). */
export function tolerance(def: Pick<FeatureDef, 'unit'>, verified: number): number {
  return def.unit === 'cm' ? Math.max(3, 0.05 * Math.abs(verified)) : 0;
}

/**
 * Does this report contradict the feature's verified, fresh state?
 * Numbers must differ beyond the tolerance; other features need a clear
 * polarity (or a true/false measurement) against the verified outcome.
 * Vague reports ("narrow door" with no number) and preferences never do.
 * For a feature already conflicting, compare with the suspended verified state.
 */
export function contradicts(
  feature: (VenueFeature & { conflict?: ConflictInfo | null }) | undefined,
  obs: Pick<ObservationDoc, 'value' | 'polarity'>,
  def: Pick<FeatureDef, 'type' | 'unit' | 'preferenceOnly'>,
  now: Date,
): boolean {
  if (!feature || def.preferenceOnly) return false;
  const base: VenueFeature = feature.state === 'conflicting' && feature.conflict
    ? ({ ...feature, ...feature.conflict.prior, featureId: feature.featureId } as VenueFeature)
    : feature;
  const state = effectiveState(base, now);
  if (state !== 'verified_available' && state !== 'verified_unavailable') return false;
  if (def.type === 'numeric') {
    if (typeof obs.value !== 'number' || typeof base.value !== 'number') return false;
    return Math.abs(obs.value - base.value) > tolerance(def, base.value);
  }
  const says = typeof obs.value === 'boolean' ? (obs.value ? 'positive' : 'negative') : obs.polarity;
  return (state === 'verified_available' && says === 'negative') || (state === 'verified_unavailable' && says === 'positive');
}
