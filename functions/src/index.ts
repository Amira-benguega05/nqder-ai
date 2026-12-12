// Nqder AI backend: callable entry points (M2).
//
// Region: europe-west1 (close to the eur3 Firestore). The Flutter app must use
//   FirebaseFunctions.instanceFor(region: 'europe-west1').
import { setGlobalOptions } from 'firebase-functions/v2';
import { onCall, type CallableRequest } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import { initializeApp } from 'firebase-admin/app';
import { getStorage } from 'firebase-admin/storage';
import { createAi, loadRegistry, SECTIONS, type ImageInput, type ProfileNeed, type Section } from './ai/index.js';
import { appError, withEnvelope } from './common/errors.js';
import { obj, id, optId, mediaIdOf, optString } from './common/input.js';
import { requireCaller, requireModerator } from './common/auth.js';
import { parseMeasurement, parseModeration, parseWithdraw } from './evidence/rules.js';
import { checkCanSubmit, findInspection, getVenue, improvementPlanFor, listPending, markConflicts, moderate, releaseConflicts, saveInspection, saveMeasurement, withdraw } from './evidence/store.js';
import { findMatches as runMatching, type MatchQuery, type NeedInput } from './matching/engine.js';
import { loadVenues } from './venues/source.js';
import { parseRecognition, parseReview, parseReviewModeration } from './reviews/rules.js';
import { issueRecognition as issue, listPendingReviews, moderateReview as decideReview, revokeRecognition as revoke, saveReview } from './reviews/store.js';

initializeApp();
setGlobalOptions({ region: 'europe-west1', maxInstances: 10 });

// Emulator: put GEMINI_API_KEY=... in functions/.secret.local (git-ignored).
// Deployed: firebase functions:secrets:set GEMINI_API_KEY
// AI_MODEL / AI_TIMEOUT_MS are plain settings in functions/.env, which Firebase uploads at deploy:
// never put the key or AI_PROVIDER=mock there (local mock mode goes in functions/.env.local).
const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');

let ai: ReturnType<typeof createAi> | undefined;
const getAi = () => (ai ??= createAi()); // lazily, once the secret is in process.env

const MAX_QUERY_CHARS = 500;

// ------------------------------------------------------------ input helpers

function profile(v: unknown): ProfileNeed[] {
  if (v === undefined || v === null) return [];
  if (!Array.isArray(v)) throw appError('INVALID_ARGUMENT', 'profile must be an array');
  const known = new Set(getAi().registry.featureIds);
  return v.map((raw, i) => {
    const n = obj(raw);
    if (typeof n.feature_id !== 'string' || !known.has(n.feature_id)) {
      throw appError('INVALID_FEATURE_ID', `profile[${i}].feature_id is not in the feature registry`);
    }
    if (n.level !== 'essential' && n.level !== 'preferred') throw appError('INVALID_ARGUMENT', `profile[${i}].level must be essential or preferred`);
    const min = n.min_value;
    if (min !== undefined && min !== null && (typeof min !== 'number' || !Number.isFinite(min) || min < 0)) {
      throw appError('INVALID_ARGUMENT', `profile[${i}].min_value must be a positive number`);
    }
    return { feature_id: n.feature_id, level: n.level, min_value: (min as number | null | undefined) ?? null };
  });
}

/** Reads the uploaded photo from Storage: media/{uid}/{mediaId} (see storage.rules). */
async function loadImage(uid: string, mediaId: string): Promise<ImageInput> {
  const file = getStorage().bucket().file(`media/${uid}/${mediaId}`);
  const [exists] = await file.exists();
  if (!exists) throw appError('NOT_FOUND', `No uploaded photo ${mediaId} for this user`);
  const [[bytes], [meta]] = await Promise.all([file.download(), file.getMetadata()]);
  return { mimeType: String(meta.contentType ?? 'image/jpeg'), base64: bytes.toString('base64') };
}

// ------------------------------------------------------------ callables

/**
 * parseSearch: free text + saved profile -> editable draft filters.
 * Guests allowed (anonymous auth or none). The app shows the result for the
 * user to confirm/edit before calling findMatches.
 */
export const parseSearch = onCall(
  { secrets: [GEMINI_API_KEY], timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const d = obj(req.data);
    const query = typeof d.query === 'string' ? d.query.trim() : '';
    if (!query) throw appError('INVALID_ARGUMENT', 'query is required');
    if (query.length > MAX_QUERY_CHARS) throw appError('INVALID_ARGUMENT', `query longer than ${MAX_QUERY_CHARS} characters`);
    return getAi().parseSearch({ query, profile: profile(d.profile) });
  }),
);

/**
 * inspectContribution: photo (mediaId) and/or review -> candidate observations,
 * evidence gaps and follow-up requests. Saved as pending observations and open
 * requests (with ids, for submitMeasurement's requestId); verified venue state
 * never changes here.
 *
 * Input: { venueId, section, reviewText?, mediaId?, idempotencyKey? }
 *   mediaId = file name the app uploaded to Storage at media/{uid}/{mediaId},
 *   with or without an image extension (abc123 or abc123.jpg).
 *   idempotencyKey: a UUID per submission; a repeat returns the first result (no second AI call).
 * Who: any signed-in user; an owner account only for its own venue.
 */
export const inspectContribution = onCall(
  { secrets: [GEMINI_API_KEY], timeoutSeconds: 60, memory: '512MiB' },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireCaller(req, 'Sign in to submit evidence');
    const d = obj(req.data);
    const venueId = id(d.venueId, 'venueId');
    if (typeof d.section !== 'string' || !SECTIONS.includes(d.section as Section)) {
      throw appError('INVALID_ARGUMENT', `section must be one of ${SECTIONS.join(', ')}`);
    }
    const section = d.section as Section;
    const reviewText = optString(d.reviewText, 'reviewText');
    const mediaId = d.mediaId === undefined || d.mediaId === null ? null : mediaIdOf(d.mediaId);
    if (!reviewText && !mediaId) throw appError('INVALID_ARGUMENT', 'Send a photo (mediaId), a review, or both');
    const key = optId(d.idempotencyKey, 'idempotencyKey');

    const repeat = await findInspection(caller, key);
    if (repeat) return repeat;
    checkCanSubmit(caller, await getVenue(venueId));

    const image = mediaId ? await loadImage(caller.uid, mediaId) : null;
    const result = await getAi().inspectContribution({ venueId, section, reviewText, image, mediaId });
    const saved = await saveInspection(caller, result, reviewText, key);
    const conflicts = await markConflicts(venueId, (saved.observations as { id: string }[]).map((o) => o.id), getRegistry());
    return { ...saved, conflicts };
  }),
);

// ------------------------------------------------------------ evidence and moderation

/**
 * submitMeasurement: a measured value (e.g. door clear width 82 cm, tape
 * measure, date) -> one pending observation. Never sets verified state.
 *
 * Input: { venueId, featureId, value, unit, measuredAt, method, requestId?, mediaId?, note?, idempotencyKey? }
 *   mediaId: optional photo of the measurement (e.g. the tape), uploaded first to media/{uid}/{mediaId}.
 *   numeric features: value number + the registry unit; other features: value true/false.
 *   method: tape_measure | count | visit | photo. requestId: the follow-up request it answers.
 * Who: any signed-in user; an owner account only for its own venue.
 */
export const submitMeasurement = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireCaller(req, 'Sign in to submit a measurement');
    const m = parseMeasurement(obj(req.data), getRegistry(), new Date());
    checkCanSubmit(caller, await getVenue(m.venueId));
    const saved = await saveMeasurement(caller, m);
    const conflicts = await markConflicts(m.venueId, [saved.observationId], getRegistry());
    return { ...saved, conflict: conflicts.length > 0 };
  }),
);

/**
 * withdrawObservations: the submitter drops their own pending observations,
 * e.g. AI findings the owner marked "Incorrect" before sending (EF-02).
 * All or nothing. Input: { observationIds: string[] (1-50), reason? }
 */
export const withdrawObservations = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireCaller(req);
    const { observationIds, reason } = parseWithdraw(obj(req.data));
    const res = await withdraw(caller, observationIds, reason);
    return { ...res, restored: await releaseConflicts(observationIds, getRegistry()) };
  }),
);

/**
 * getImprovementPlan: the owner checklist (S5) for one venue: prioritized items
 * with action, rationale, evidence needed, guideline reference and status
 * (open | resubmitted). Template-based from M5's guideline library, no model call.
 * Who: the venue's owner, or a moderator. Input: { venueId }
 */
export const getImprovementPlan = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireCaller(req);
    const venueId = id(obj(req.data).venueId, 'venueId');
    const venue = await getVenue(venueId);
    if (caller.role !== 'moderator' && venue.ownerId !== caller.uid) {
      throw appError('PERMISSION_DENIED', 'Only the venue owner or a moderator can see its improvement plan');
    }
    return improvementPlanFor(venueId, getRegistry());
  }),
);

/**
 * listPendingEvidence: moderator only. Pending observations, oldest first, with
 * the venue name, the feature's current state and the photo's Storage path,
 * plus `reviews`: pending experience reviews (decide them with moderateReview).
 * Input: { venueId?, limit? (default 50, max 200) }
 */
export const listPendingEvidence = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    requireModerator(req);
    const d = req.data == null ? {} : obj(req.data);
    const limit = typeof d.limit === 'number' && d.limit > 0 ? Math.min(Math.floor(d.limit), 200) : 50;
    const venueId = optId(d.venueId, 'venueId');
    const [items, reviews] = await Promise.all([listPending(venueId, limit), listPendingReviews(venueId, limit)]);
    return { items, count: items.length, reviews };
  }),
);

/**
 * moderateObservation: moderator only, never on their own submission or venue.
 * approve -> feature state verified (with reviewedAt, validUntil, reviewer),
 * publicSummary recomputed, audit event written, all in one transaction.
 * reject -> observation rejected + audit event; feature state unchanged, except that a
 *   conflict it caused is lifted (`restored`) once no contradicting report is left.
 * A credible report that contradicts a fresh verified value (submitMeasurement,
 * inspectContribution) sets the feature to "conflicting" until a moderator decides.
 *
 * Input: { observationId, decision: "approve" | "reject", reason, value?, unit? }
 *   value/unit: optional correction (e.g. the moderator re-measured 81 cm).
 */
export const moderateObservation = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const input = parseModeration(obj(req.data));
    const res = await moderate(requireModerator(req), input, getRegistry());
    const restored = input.decision === 'reject' ? await releaseConflicts([input.observationId], getRegistry()) : [];
    return { ...res, restored };
  }),
);

// ------------------------------------------------------------ matching

let registry: ReturnType<typeof loadRegistry> | undefined;
const getRegistry = () => (registry ??= loadRegistry());

function optRegistryId(v: unknown, field: string, allowed: string[]): string | null {
  if (v === undefined || v === null || v === '') return null;
  if (typeof v !== 'string' || !allowed.includes(v)) throw appError('INVALID_ARGUMENT', `${field} must be one of ${allowed.join(', ')}`);
  return v;
}

function needs(v: unknown, field: string): NeedInput[] {
  if (v === undefined || v === null) return [];
  if (!Array.isArray(v)) throw appError('INVALID_ARGUMENT', `${field} must be an array`);
  const reg = getRegistry();
  return v.map((raw, i) => {
    const n = obj(raw);
    const def = typeof n.feature_id === 'string' ? reg.feature(n.feature_id) : undefined;
    if (!def) throw appError('INVALID_FEATURE_ID', `${field}[${i}].feature_id is not in the feature registry`);
    const value = n.value ?? true;
    const ok =
      value === true ||
      (typeof value === 'number' && Number.isFinite(value) && value >= 0 && def.type === 'numeric') ||
      (typeof value === 'string' && def.preferenceOnly === true && value.length <= 40);
    if (!ok) throw appError('INVALID_ARGUMENT', `${field}[${i}].value is not valid for ${def.id}`);
    return { feature_id: def.id, value: value as NeedInput['value'] };
  });
}

/**
 * findMatches: the confirmed filters (parseSearch output after the user edits
 * it, or manual filters) -> every candidate venue with matches /
 * needs_confirmation / incompatible and per-need reasons. Guests allowed.
 *
 * Input: { category?, area_id?, essential: [{feature_id, value}], preferred: [...] }
 *   value: true (presence), a number in the feature's unit (door_clearance 90 = at least 90 cm;
 *   stairs 0 = at most 0 steps), or "quiet" for quiet_hours (preference only).
 */
export const findMatches = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const d = obj(req.data);
    const reg = getRegistry();
    const query: MatchQuery = {
      category: optRegistryId(d.category, 'category', reg.categories.map((c) => c.id)),
      area_id: optRegistryId(d.area_id, 'area_id', reg.areas.map((a) => a.id)),
      essential: needs(d.essential, 'essential'),
      preferred: needs(d.preferred, 'preferred'),
    };
    const now = new Date();
    const results = runMatching(await loadVenues(), query, now);
    return { query, evaluatedAt: now.toISOString(), results };
  }),
);

// ------------------------------------------------------------ reviews and recognition

/**
 * submitReview: an experience review (rating 1-5, text, visit date, optional
 * photo with consent). Saved pending; counts in the stars only once published.
 * Input: { venueId, rating, text, visitDate, mediaId?, photoConsent?, idempotencyKey? }
 * Who: any signed-in user except the venue's owner.
 */
export const submitReview = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireCaller(req, 'Sign in to write a review');
    const r = parseReview(obj(req.data), new Date());
    const venue = await getVenue(r.venueId);
    if (venue.ownerId === caller.uid) throw appError('PERMISSION_DENIED', 'Owners cannot review their own venue');
    return saveReview(caller, r);
  }),
);

/**
 * moderateReview: moderator only, never own review or own venue.
 * Input: { reviewId, decision: "publish" | "reject", reason }. Publishing recomputes the stars.
 */
export const moderateReview = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => decideReview(requireModerator(req), parseReviewModeration(obj(req.data)), getRegistry())),
);

/**
 * issueRecognition: moderator only. A scoped mark ("step-free entrance and door
 * width verified"), never a general "accessible" label. Every check in scope must
 * be verified available and fresh; it expires with the earliest evidence and
 * ends if one of those checks stops being verified. Shown as venue.recognition.
 * Input: { venueId, scope: [featureId], reason }
 */
export const issueRecognition = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => issue(requireModerator(req), parseRecognition(obj(req.data), getRegistry()))),
);

/** revokeRecognition: moderator only. Input: { recognitionId, reason } */
export const revokeRecognition = onCall(
  { timeoutSeconds: 30 },
  withEnvelope(async (req: CallableRequest) => {
    const caller = requireModerator(req);
    const d = obj(req.data);
    const reason = optString(d.reason, 'reason', 500)?.trim();
    if (!reason) throw appError('INVALID_ARGUMENT', 'reason is required (recorded in the audit trail)');
    return revoke(caller, id(d.recognitionId, 'recognitionId'), reason);
  }),
);
