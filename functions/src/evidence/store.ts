// Firestore side of evidence (BE-04). Collections (all server-only in rules):
//   inspections/{id}        one AI inspection: who, what, model/prompt version, full response
//   observations/{id}       pending evidence (AI photo/review findings, measurements)
//   evidence_requests/{id}  follow-up requests the AI asked for (open -> answered -> resolved)
//   audit_events/{id}       every moderator decision, never updated
import { getFirestore, FieldValue, type Firestore } from 'firebase-admin/firestore';
import type { InspectResponse } from '../ai/index.js';
import type { Registry } from '../ai/registry.js';
import type { Caller } from '../common/auth.js';
import { appError } from '../common/errors.js';
import type { VenueFeature } from '../matching/engine.js';
import { buildPublicSummary, type PublicReview } from '../venues/summary.js';
import {
  checkCanModerate, decideApproval,
  type MeasurementInput, type ModerationInput, type ObservationDoc,
} from './rules.js';

const db = (): Firestore => getFirestore();
export const freshnessDays = () => Number(process.env.FRESHNESS_DAYS) || 90;

export interface VenueDoc {
  name: string;
  ownerId: string | null;
  [k: string]: unknown;
}

export async function getVenue(venueId: string): Promise<VenueDoc> {
  const snap = await db().doc(`venues/${venueId}`).get();
  if (!snap.exists) throw appError('NOT_FOUND', `Unknown venue ${venueId}`);
  return snap.data() as VenueDoc;
}

/** Citizens may submit for any venue; an owner account only for the venue it owns. */
export function checkCanSubmit(caller: Caller, venue: VenueDoc): void {
  if (caller.role === 'owner' && venue.ownerId !== caller.uid) {
    throw appError('PERMISSION_DENIED', 'Owner accounts can only submit evidence for their own venue');
  }
}

// ------------------------------------------------------------ inspection

export type StoredInspection = InspectResponse & {
  inspectionId: string;
  observations: (InspectResponse['observations'][number] & { id: string })[];
  requests: (InspectResponse['requests'][number] & { id: string })[];
};

export async function findInspection(caller: Caller, key: string | null): Promise<StoredInspection | null> {
  if (!key) return null;
  const snap = await db().doc(`inspections/i_${caller.uid}_${key}`).get();
  return snap.exists ? (snap.get('response') as StoredInspection) : null;
}

/** Stores the AI result as pending observations + open requests. Never touches feature state. */
export async function saveInspection(
  caller: Caller, result: InspectResponse, reviewText: string | null, key: string | null,
): Promise<StoredInspection> {
  const now = new Date().toISOString();
  const ref = key ? db().doc(`inspections/i_${caller.uid}_${key}`) : db().collection('inspections').doc();
  const batch = db().batch();

  const observations = result.observations.map((o) => {
    const oref = db().collection('observations').doc();
    const doc: ObservationDoc = {
      venueId: result.venueId,
      featureId: o.feature_id,
      sourceType: o.source,
      status: 'pending',
      value: o.value,
      unit: o.unit,
      submittedBy: caller.uid,
      submitterRole: caller.role,
      createdAt: now,
      capturedAt: now,
      section: result.section,
      observation: o.observation,
      polarity: o.polarity,
      quote: o.quote,
      visibleCue: o.visible_cue,
      mediaId: o.source === 'photo' ? result.mediaId : null,
      inspectionId: ref.id,
      modelVersion: result.meta.model,
      promptVersion: result.meta.promptVersion,
      inferenceMode: result.meta.mode,
    };
    batch.set(oref, doc);
    return { ...o, id: oref.id };
  });

  const requests = result.requests.map((r) => {
    const rref = db().collection('evidence_requests').doc();
    batch.set(rref, {
      venueId: result.venueId, featureId: r.feature_id, kind: r.kind, unit: r.unit,
      instruction: r.instruction, reason: r.reason, status: 'open',
      inspectionId: ref.id, createdFor: caller.uid, createdAt: now,
    });
    return { ...r, id: rref.id };
  });

  const response: StoredInspection = { ...result, inspectionId: ref.id, observations, requests };
  batch.set(ref, {
    venueId: result.venueId, section: result.section, submittedBy: caller.uid, submitterRole: caller.role,
    mediaId: result.mediaId, reviewText, createdAt: now, meta: result.meta, response,
  });
  await batch.commit();
  return response;
}

// ------------------------------------------------------------ measurement

export async function saveMeasurement(caller: Caller, m: MeasurementInput): Promise<{ observationId: string; status: 'pending' }> {
  const ref = m.idempotencyKey ? db().doc(`observations/m_${caller.uid}_${m.idempotencyKey}`) : db().collection('observations').doc();
  return db().runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (existing.exists) {
      const e = existing.data() as ObservationDoc;
      if (e.venueId === m.venueId && e.featureId === m.featureId && e.value === m.value) return { observationId: ref.id, status: 'pending' as const };
      throw appError('CONFLICT', 'idempotencyKey was already used for a different measurement');
    }
    if (m.requestId) {
      const req = await tx.get(db().doc(`evidence_requests/${m.requestId}`));
      if (!req.exists) throw appError('NOT_FOUND', `Unknown requestId ${m.requestId}`);
      if (req.get('venueId') !== m.venueId || req.get('featureId') !== m.featureId) {
        throw appError('INVALID_ARGUMENT', 'requestId belongs to another venue or feature');
      }
      tx.update(req.ref, { status: 'answered', answeredBy: caller.uid, observationId: ref.id, answeredAt: new Date().toISOString() });
    }
    const doc: ObservationDoc = {
      venueId: m.venueId,
      featureId: m.featureId,
      sourceType: 'measurement',
      status: 'pending',
      value: m.value,
      unit: m.unit,
      submittedBy: caller.uid,
      submitterRole: caller.role,
      createdAt: new Date().toISOString(),
      capturedAt: m.measuredAt,
      method: m.method,
      note: m.note,
      requestId: m.requestId,
    };
    tx.set(ref, doc);
    return { observationId: ref.id, status: 'pending' as const };
  });
}

// ------------------------------------------------------------ moderator list

export async function listPending(venueId: string | null, limit: number) {
  let q = db().collection('observations').where('status', '==', 'pending');
  if (venueId) q = q.where('venueId', '==', venueId);
  const snap = await q.get();
  const pending = snap.docs
    .map((d) => ({ id: d.id, ...(d.data() as ObservationDoc) }))
    .sort((a, b) => a.createdAt.localeCompare(b.createdAt))
    .slice(0, limit);

  // Context for each item: venue name and the feature's current state.
  const venues = new Map<string, VenueDoc | null>();
  const features = new Map<string, VenueFeature | null>();
  await Promise.all([...new Set(pending.map((o) => o.venueId))].map(async (v) => {
    const s = await db().doc(`venues/${v}`).get();
    venues.set(v, s.exists ? (s.data() as VenueDoc) : null);
  }));
  await Promise.all([...new Set(pending.map((o) => `${o.venueId}/features/${o.featureId}`))].map(async (p) => {
    const s = await db().doc(`venues/${p}`).get();
    features.set(p, s.exists ? (s.data() as VenueFeature) : null);
  }));

  return pending.map((o) => {
    const f = features.get(`${o.venueId}/features/${o.featureId}`);
    return {
      ...o,
      venueName: venues.get(o.venueId)?.name ?? null,
      /** Storage path of the photo (moderators may read media/** in storage.rules). */
      photoPath: o.mediaId ? `media/${o.submittedBy}/${o.mediaId}` : null,
      current: f ? { state: f.state, value: f.value ?? null, unit: f.unit ?? null, reviewedAt: f.reviewedAt ?? null, validUntil: f.validUntil ?? null } : { state: 'unknown' },
    };
  });
}

// ------------------------------------------------------------ moderation

/**
 * Approve or reject one pending observation. One transaction: feature state,
 * observation status, linked request, publicSummary and the audit event change
 * together or not at all.
 */
export async function moderate(caller: Caller, input: ModerationInput, reg: Registry) {
  const obsRef = db().doc(`observations/${input.observationId}`);
  const auditRef = db().collection('audit_events').doc();

  return db().runTransaction(async (tx) => {
    // ---- reads (all before writes)
    const obsSnap = await tx.get(obsRef);
    if (!obsSnap.exists) throw appError('NOT_FOUND', `Unknown observation ${input.observationId}`);
    const obs = obsSnap.data() as ObservationDoc;
    const venueRef = db().doc(`venues/${obs.venueId}`);
    const venueSnap = await tx.get(venueRef);
    if (!venueSnap.exists) throw appError('NOT_FOUND', `Unknown venue ${obs.venueId}`);
    const venue = venueSnap.data() as VenueDoc;
    checkCanModerate(obs, venue.ownerId, caller.uid);

    const def = reg.feature(obs.featureId);
    if (!def) throw appError('INVALID_FEATURE_ID', `Observation has unknown feature ${obs.featureId}`);
    const featureRef = venueRef.collection('features').doc(obs.featureId);
    const [featuresSnap, reviewsSnap] = await Promise.all([
      tx.get(venueRef.collection('features')),
      tx.get(db().collection('reviews').where('venueId', '==', obs.venueId)),
    ]);
    const features = featuresSnap.docs.map((d) => ({ ...(d.data() as VenueFeature), featureId: d.id }));
    const prior = features.find((f) => f.featureId === obs.featureId) ?? { featureId: obs.featureId, state: 'unknown' };
    const now = new Date();
    const decidedAt = now.toISOString();

    // ---- decide
    const decision = {
      status: input.decision === 'approve' ? 'approved' : 'rejected',
      reviewedBy: caller.uid,
      reviewedAt: decidedAt,
      decisionReason: input.reason,
    };
    let next: VenueFeature | null = null;
    if (input.decision === 'approve') {
      const u = decideApproval(obs, def, input, now, freshnessDays());
      next = {
        ...prior,
        ...u,
        featureId: obs.featureId,
        reviewerId: caller.uid,
        latestReportAt: obs.capturedAt,
      };
    }

    // ---- writes
    tx.update(obsRef, decision);
    if (next) {
      tx.set(featureRef, { ...next, evidenceIds: FieldValue.arrayUnion(obsRef.id) }, { merge: true });
      const all = features.filter((f) => f.featureId !== obs.featureId).concat(next);
      const reviews = reviewsSnap.docs.map((d) => d.data() as PublicReview);
      tx.update(venueRef, { publicSummary: buildPublicSummary(all, reviews, reg, now) });
      if (obs.requestId) tx.set(db().doc(`evidence_requests/${obs.requestId}`), { status: 'resolved', resolvedAt: decidedAt }, { merge: true });
    }
    const pick = (f: VenueFeature | null) => f && { state: f.state, value: f.value ?? null, unit: f.unit ?? null, validUntil: f.validUntil ?? null };
    tx.create(auditRef, {
      actorId: caller.uid,
      actorRole: caller.role,
      action: `observation.${input.decision}`,
      targetId: obsRef.id,
      venueId: obs.venueId,
      featureId: obs.featureId,
      priorState: pick(prior),
      newState: next ? pick(next) : pick(prior),
      reason: input.reason,
      timestamp: decidedAt,
    });

    return {
      observationId: obsRef.id,
      status: decision.status,
      auditEventId: auditRef.id,
      feature: next ? pick(next) : pick(prior),
    };
  });
}
