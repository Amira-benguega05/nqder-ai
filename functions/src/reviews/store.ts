// BE-06 Firestore side: reviews (pending -> published | rejected) and recognitions.
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import type { Registry } from '../ai/registry.js';
import type { Caller } from '../common/auth.js';
import { appError } from '../common/errors.js';
import type { VenueFeature } from '../matching/engine.js';
import { buildPublicSummary, type PublicReview } from '../venues/summary.js';
import { checkCanModerateReview, checkRecognition, RECOGNITION_CRITERIA_VERSION, type RecognitionInput, type ReviewInput, type ReviewModerationInput } from './rules.js';

const db = (): Firestore => getFirestore();
const ownerOf = async (venueId: string) => ((await db().doc(`venue_owners/${venueId}`).get()).get('ownerId') as string | undefined) ?? null;

export interface ReviewDoc {
  venueId: string;
  authorUid: string;
  rating: number;
  text: string;
  visitDate: string;
  mediaId: string | null;
  moderationState: 'pending' | 'published' | 'rejected';
  createdAt: string;
  [k: string]: unknown;
}

/** A review is saved pending; only published reviews count in the stars. Idempotent with a key. */
export async function saveReview(caller: Caller, r: ReviewInput): Promise<{ reviewId: string; moderationState: 'pending' }> {
  if (r.mediaId) {
    const [exists] = await getStorage().bucket().file(`media/${caller.uid}/${r.mediaId}`).exists();
    if (!exists) throw appError('NOT_FOUND', `No uploaded photo ${r.mediaId} for this user`);
  }
  const ref = r.idempotencyKey ? db().doc(`reviews/r_${caller.uid}_${r.idempotencyKey}`) : db().collection('reviews').doc();
  const body = { venueId: r.venueId, rating: r.rating, text: r.text, visitDate: r.visitDate, mediaId: r.mediaId };
  return db().runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (existing.exists) {
      const e = existing.data() as ReviewDoc;
      const same = (Object.keys(body) as (keyof typeof body)[]).every((k) => e[k] === body[k]);
      if (!same) throw appError('CONFLICT', 'idempotencyKey was already used for a different review');
      return { reviewId: ref.id, moderationState: 'pending' as const };
    }
    tx.create(ref, { ...body, authorUid: caller.uid, authorRole: caller.role, photoConsent: !!r.mediaId, moderationState: 'pending', createdAt: new Date().toISOString() });
    return { reviewId: ref.id, moderationState: 'pending' as const };
  });
}

/** Pending reviews for the moderator queue, oldest first. */
export async function listPendingReviews(venueId: string | null, limit: number) {
  let q = db().collection('reviews').where('moderationState', '==', 'pending');
  if (venueId) q = q.where('venueId', '==', venueId);
  const docs = (await q.get()).docs.map((d) => ({ id: d.id, ...(d.data() as ReviewDoc) }))
    .sort((a, b) => a.createdAt.localeCompare(b.createdAt)).slice(0, limit);
  const names = new Map<string, string | null>();
  await Promise.all([...new Set(docs.map((d) => d.venueId))].map(async (v) => names.set(v, ((await db().doc(`venues/${v}`).get()).get('name') as string) ?? null)));
  return docs.map((d) => ({ ...d, venueName: names.get(d.venueId) ?? null, photoPath: d.mediaId ? `media/${d.authorUid}/${d.mediaId}` : null }));
}

/** Publish or reject; publishing recomputes the venue's stars. One transaction with the audit event. */
export async function moderateReview(caller: Caller, input: ReviewModerationInput, reg: Registry) {
  const ref = db().doc(`reviews/${input.reviewId}`);
  const auditRef = db().collection('audit_events').doc();
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw appError('NOT_FOUND', `Unknown review ${input.reviewId}`);
    const review = snap.data() as ReviewDoc;
    const venueRef = db().doc(`venues/${review.venueId}`);
    const [venueSnap, ownerSnap, featuresSnap, reviewsSnap] = await Promise.all([
      tx.get(venueRef), tx.get(db().doc(`venue_owners/${review.venueId}`)),
      tx.get(venueRef.collection('features')), tx.get(db().collection('reviews').where('venueId', '==', review.venueId)),
    ]);
    if (!venueSnap.exists) throw appError('NOT_FOUND', `Unknown venue ${review.venueId}`);
    checkCanModerateReview(review, (ownerSnap.get('ownerId') as string | undefined) ?? null, caller.uid);

    const now = new Date();
    const at = now.toISOString();
    const state = input.decision === 'publish' ? 'published' : 'rejected';
    tx.update(ref, { moderationState: state, moderatedBy: caller.uid, moderatedAt: at, decisionReason: input.reason });
    let rating = (venueSnap.get('publicSummary') as { rating?: unknown } | undefined)?.rating ?? null;
    if (state === 'published') {
      const features = featuresSnap.docs.map((d) => ({ ...(d.data() as VenueFeature), featureId: d.id }));
      const reviews = reviewsSnap.docs.map((d) => (d.id === ref.id ? { ...(d.data() as PublicReview), moderationState: 'published' } : (d.data() as PublicReview)));
      const summary = buildPublicSummary(features, reviews, reg, now);
      rating = summary.rating;
      tx.update(venueRef, { publicSummary: summary });
    }
    tx.create(auditRef, { actorId: caller.uid, actorRole: caller.role, action: `review.${input.decision}`, targetId: ref.id, venueId: review.venueId, reason: input.reason, timestamp: at });
    return { reviewId: ref.id, moderationState: state, auditEventId: auditRef.id, rating };
  });
}

// ------------------------------------------------------------ recognition

export async function issueRecognition(caller: Caller, input: RecognitionInput) {
  const venueRef = db().doc(`venues/${input.venueId}`);
  const recRef = db().collection('recognitions').doc();
  const auditRef = db().collection('audit_events').doc();
  return db().runTransaction(async (tx) => {
    const [venueSnap, featuresSnap] = await Promise.all([tx.get(venueRef), tx.get(venueRef.collection('features'))]);
    if (!venueSnap.exists) throw appError('NOT_FOUND', `Unknown venue ${input.venueId}`);
    const owner = await ownerOf(input.venueId);
    if (owner === caller.uid) throw appError('PERMISSION_DENIED', 'You cannot recognise a venue you own');
    const now = new Date();
    const features = featuresSnap.docs.map((d) => ({ ...(d.data() as VenueFeature), featureId: d.id }));
    const el = checkRecognition(input.scope, features, now);
    if (!el.eligible) {
      throw appError('CONFLICT', `Not eligible: ${Object.entries(el.failures).map(([f, s]) => `${f} is ${s}`).join(', ')}`);
    }
    const at = now.toISOString();
    const prior = venueSnap.get('recognition') as { id?: string } | null | undefined;
    if (prior?.id) tx.update(db().doc(`recognitions/${prior.id}`), { status: 'replaced', endedAt: at, endedBy: recRef.id });
    const publicRec = { id: recRef.id, scope: input.scope, criteriaVersion: RECOGNITION_CRITERIA_VERSION, issuedAt: at, expiresAt: el.expiresAt };
    tx.create(recRef, { ...publicRec, venueId: input.venueId, status: 'active', issuedBy: caller.uid, reason: input.reason });
    tx.update(venueRef, { recognition: publicRec });
    tx.create(auditRef, { actorId: caller.uid, actorRole: caller.role, action: 'recognition.issue', targetId: recRef.id, venueId: input.venueId, scope: input.scope, reason: input.reason, timestamp: at });
    return { recognitionId: recRef.id, ...publicRec, status: 'active', auditEventId: auditRef.id };
  });
}

export async function revokeRecognition(caller: Caller, recognitionId: string, reason: string) {
  const recRef = db().doc(`recognitions/${recognitionId}`);
  const auditRef = db().collection('audit_events').doc();
  return db().runTransaction(async (tx) => {
    const snap = await tx.get(recRef);
    if (!snap.exists) throw appError('NOT_FOUND', `Unknown recognition ${recognitionId}`);
    if (snap.get('status') !== 'active') throw appError('CONFLICT', `This recognition is already ${snap.get('status')}`);
    const venueRef = db().doc(`venues/${snap.get('venueId')}`);
    const venueSnap = await tx.get(venueRef);
    const at = new Date().toISOString();
    tx.update(recRef, { status: 'revoked', endedAt: at, revokedBy: caller.uid, revokeReason: reason });
    if ((venueSnap.get('recognition') as { id?: string } | null)?.id === recognitionId) tx.update(venueRef, { recognition: null });
    tx.create(auditRef, { actorId: caller.uid, actorRole: caller.role, action: 'recognition.revoke', targetId: recognitionId, venueId: snap.get('venueId'), reason, timestamp: at });
    return { recognitionId, status: 'revoked', auditEventId: auditRef.id };
  });
}
