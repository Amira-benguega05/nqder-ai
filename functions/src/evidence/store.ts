// Firestore side of evidence (BE-04). Collections (all server-only in rules):
//   inspections/{id}        one AI inspection: who, what, model/prompt version, full response
//   observations/{id}       pending evidence (AI photo/review findings, measurements)
//   evidence_requests/{id}  follow-up requests the AI asked for (open -> answered -> resolved)
//   audit_events/{id}       every moderator decision, never updated
import { getFirestore, FieldValue, type Firestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import type { FollowUpRequest, ImprovementItem, ImprovementResponse, InspectResponse, Observation } from '../ai/index.js';
import { improvementPlan } from '../ai/improvementPlan.js';
import type { Registry } from '../ai/registry.js';
import type { Caller } from '../common/auth.js';
import { appError } from '../common/errors.js';
import type { VenueFeature } from '../matching/engine.js';
import { buildPublicSummary, type PublicReview } from '../venues/summary.js';
import {
  checkCanModerate, checkCanWithdraw, contradicts, decideApproval, type ConflictInfo,
  type MeasurementInput, type ModerationInput, type ObservationDoc,
} from './rules.js';

const db = (): Firestore => getFirestore();
export const freshnessDays = () => Number(process.env.FRESHNESS_DAYS) || 90;

export interface VenueDoc {
  name: string;
  ownerId: string | null;
  [k: string]: unknown;
}

/** The venue doc plus its owner (kept in the private venue_owners/{venueId}). */
export async function getVenue(venueId: string): Promise<VenueDoc> {
  const [snap, owner] = await Promise.all([db().doc(`venues/${venueId}`).get(), db().doc(`venue_owners/${venueId}`).get()]);
  if (!snap.exists) throw appError('NOT_FOUND', `Unknown venue ${venueId}`);
  return { ...snap.data(), ownerId: (owner.get('ownerId') as string | undefined) ?? null } as VenueDoc;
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
  if (m.mediaId) {
    const [exists] = await getStorage().bucket().file(`media/${caller.uid}/${m.mediaId}`).exists();
    if (!exists) throw appError('NOT_FOUND', `No uploaded photo ${m.mediaId} for this user`);
  }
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
      mediaId: m.mediaId,
      note: m.note,
      requestId: m.requestId,
    };
    tx.set(ref, doc);
    return { observationId: ref.id, status: 'pending' as const };
  });
}

// ------------------------------------------------------------ withdraw

/** The submitter drops pending observations (e.g. AI findings marked incorrect). All or nothing. */
export async function withdraw(caller: Caller, ids: string[], reason: string | null) {
  const refs = ids.map((i) => db().doc(`observations/${i}`));
  return db().runTransaction(async (tx) => {
    const snaps = await Promise.all(refs.map((r) => tx.get(r)));
    snaps.forEach((s, i) => {
      if (!s.exists) throw appError('NOT_FOUND', `Unknown observation ${ids[i]}`);
      checkCanWithdraw(s.data() as ObservationDoc, caller.uid);
    });
    const at = new Date().toISOString();
    for (const r of refs) tx.update(r, { status: 'withdrawn', withdrawnAt: at, withdrawReason: reason });
    tx.create(db().collection('audit_events').doc(), {
      actorId: caller.uid, actorRole: caller.role, action: 'observation.withdraw',
      targetIds: ids, reason, timestamp: at,
    });
    return { withdrawn: ids, status: 'withdrawn' as const };
  });
}

// ------------------------------------------------------------ improvement plan

export type ChecklistStatus = 'open' | 'resubmitted';

/**
 * Owner checklist (S5): M1's template-based improvementPlan over the venue's
 * current evidence, pending findings and open requests. No model call.
 * status: "resubmitted" when new evidence for that feature awaits a moderator,
 * else "open". An item disappears once its feature is verified and fresh.
 */
export async function improvementPlanFor(venueId: string, reg: Registry): Promise<Omit<ImprovementResponse, 'items'> & { items: (Omit<ImprovementItem, 'status'> & { status: ChecklistStatus })[] }> {
  const venueRef = db().doc(`venues/${venueId}`);
  const [features, pending, requests] = await Promise.all([
    venueRef.collection('features').get(),
    db().collection('observations').where('venueId', '==', venueId).where('status', '==', 'pending').get(),
    db().collection('evidence_requests').where('venueId', '==', venueId).where('status', 'in', ['open', 'answered']).get(),
  ]);
  const obs = pending.docs.map((d) => d.data() as ObservationDoc);
  const plan = improvementPlan({
    venueId,
    features: features.docs.map((d) => {
      const f = d.data() as VenueFeature;
      return { featureId: d.id, state: f.state as never, value: (f.value ?? null) as never, unit: f.unit ?? null, validUntil: f.validUntil ?? null };
    }),
    observations: obs.map((o): Observation => ({
      feature_id: o.featureId, observation: o.observation ?? o.sourceType, polarity: o.polarity ?? 'uncertain',
      value: typeof o.value === 'number' ? o.value : null, unit: o.unit, source: o.sourceType === 'photo' ? 'photo' : 'review',
      quote: o.quote ?? null, visible_cue: o.visibleCue ?? null, status: 'pending',
    })),
    requests: requests.docs.map((d) => {
      const r = d.data();
      return { feature_id: r.featureId, kind: r.kind, unit: r.unit ?? null, instruction: r.instruction ?? {}, reason: r.reason ?? '' } as FollowUpRequest;
    }),
  }, reg);
  const resubmitted = new Set(obs.filter((o) => o.sourceType === 'measurement').map((o) => o.featureId));
  return { ...plan, items: plan.items.map((i) => ({ ...i, status: resubmitted.has(i.feature_id) ? 'resubmitted' : 'open' })) };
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
    const [venueSnap, ownerSnap] = await Promise.all([tx.get(venueRef), tx.get(db().doc(`venue_owners/${obs.venueId}`))]);
    if (!venueSnap.exists) throw appError('NOT_FOUND', `Unknown venue ${obs.venueId}`);
    const venue = { ...venueSnap.data(), ownerId: (ownerSnap.get('ownerId') as string | undefined) ?? null } as VenueDoc;
    checkCanModerate(obs, venue.ownerId, caller.uid);

    const def = reg.feature(obs.featureId);
    if (!def) throw appError('INVALID_FEATURE_ID', `Observation has unknown feature ${obs.featureId}`);
    const featureRef = venueRef.collection('features').doc(obs.featureId);
    const [featuresSnap, reviewsSnap, samePending] = await Promise.all([
      tx.get(venueRef.collection('features')),
      tx.get(db().collection('reviews').where('venueId', '==', obs.venueId)),
      tx.get(db().collection('observations').where('venueId', '==', obs.venueId).where('featureId', '==', obs.featureId).where('status', '==', 'pending')),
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
    const superseded: string[] = [];
    if (input.decision === 'approve') {
      const u = decideApproval(obs, def, input, now, freshnessDays());
      next = {
        ...prior,
        ...u,
        featureId: obs.featureId,
        reviewerId: caller.uid,
        latestReportAt: obs.capturedAt,
        conflict: null, // a moderator decision on the feature settles any conflict
      };
    }

    // ---- writes
    tx.update(obsRef, decision);
    if (next) {
      tx.set(featureRef, { ...next, evidenceIds: FieldValue.arrayUnion(obsRef.id) }, { merge: true });
      const all = features.filter((f) => f.featureId !== obs.featureId).concat(next);
      const reviews = reviewsSnap.docs.map((d) => d.data() as PublicReview);
      const rec = venue.recognition as { id?: string; scope?: string[] } | null | undefined;
      // A recognised check that is no longer verified available ends the recognition.
      const endsRecognition = !!rec?.scope?.includes(obs.featureId) && next.state !== 'verified_available';
      tx.update(venueRef, { publicSummary: buildPublicSummary(all, reviews, reg, now), ...(endsRecognition ? { recognition: null } : {}) });
      if (endsRecognition && rec?.id) tx.update(db().doc(`recognitions/${rec.id}`), { status: 'lapsed', endedAt: decidedAt, endedBy: obsRef.id });
      if (obs.requestId) tx.set(db().doc(`evidence_requests/${obs.requestId}`), { status: 'resolved', resolvedAt: decidedAt }, { merge: true });
      // Older pending reports on this feature are answered by the approved evidence.
      // Reports submitted after it stay pending and still show as conflicts.
      for (const d of samePending.docs) {
        if (d.id === obsRef.id || (d.get('createdAt') as string) > obs.createdAt) continue;
        tx.update(d.ref, { status: 'superseded', supersededBy: obsRef.id, reviewedBy: caller.uid, reviewedAt: decidedAt });
        superseded.push(d.id);
      }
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
      superseded,
      timestamp: decidedAt,
    });

    return {
      observationId: obsRef.id,
      status: decision.status,
      auditEventId: auditRef.id,
      superseded,
      feature: next ? pick(next) : pick(prior),
    };
  });
}

// ------------------------------------------------------------ conflicts

type FeatureWithConflict = VenueFeature & { conflict?: ConflictInfo | null; reviewerId?: string | null };

/**
 * After new pending reports are saved: any that credibly contradicts a fresh
 * verified state suspends it as "conflicting" (matching then says needs
 * confirmation, the owner checklist shows it) until a moderator decides.
 * The verified snapshot is kept in feature.conflict.prior. Returns the flagged featureIds.
 */
export async function markConflicts(venueId: string, observationIds: string[], reg: Registry): Promise<string[]> {
  if (!observationIds.length) return [];
  const venueRef = db().doc(`venues/${venueId}`);
  return db().runTransaction(async (tx) => {
    const obsSnaps = await Promise.all(observationIds.map((i) => tx.get(db().doc(`observations/${i}`))));
    const [featuresSnap, reviewsSnap] = await Promise.all([
      tx.get(venueRef.collection('features')), tx.get(db().collection('reviews').where('venueId', '==', venueId)),
    ]);
    const features = new Map(featuresSnap.docs.map((d) => [d.id, { ...(d.data() as FeatureWithConflict), featureId: d.id }]));
    const now = new Date();
    const at = now.toISOString();
    const flagged = new Set<string>();
    for (const o of obsSnaps) {
      if (!o.exists || o.get('status') !== 'pending') continue;
      const obs = o.data() as ObservationDoc;
      const def = reg.feature(obs.featureId);
      const f = features.get(obs.featureId);
      if (!def || !f || !contradicts(f, obs, def, now)) continue;
      const conflict: ConflictInfo = f.state === 'conflicting' && f.conflict
        ? { ...f.conflict, observationIds: [...new Set([...f.conflict.observationIds, o.id])] }
        : {
          prior: { state: f.state, value: f.value ?? null, unit: f.unit ?? null, reviewedAt: f.reviewedAt ?? null, validUntil: f.validUntil ?? null, reviewerId: f.reviewerId ?? null },
          observationIds: [o.id],
          since: at,
        };
      features.set(obs.featureId, { ...f, state: 'conflicting', conflict });
      flagged.add(obs.featureId);
    }
    if (!flagged.size) return [];
    for (const fid of flagged) {
      const f = features.get(fid)!;
      tx.set(venueRef.collection('features').doc(fid), { state: 'conflicting', conflict: f.conflict, latestReportAt: at }, { merge: true });
      tx.create(db().collection('audit_events').doc(), {
        actorId: 'system', actorRole: 'system', action: 'feature.conflict', targetId: fid, venueId, featureId: fid,
        priorState: f.conflict!.prior, observationIds: f.conflict!.observationIds, reason: 'new report contradicts the verified state', timestamp: at,
      });
    }
    const reviews = reviewsSnap.docs.map((d) => d.data() as PublicReview);
    tx.update(venueRef, { publicSummary: buildPublicSummary([...features.values()], reviews, reg, now) });
    return [...flagged];
  });
}

/**
 * A contradicting report was rejected or withdrawn: drop it from the conflict;
 * when none is left, restore the suspended verified state.
 */
export async function releaseConflicts(observationIds: string[], reg: Registry): Promise<string[]> {
  if (!observationIds.length) return [];
  return db().runTransaction(async (tx) => {
    const obsSnaps = await Promise.all(observationIds.map((i) => tx.get(db().doc(`observations/${i}`))));
    const keys = new Map<string, { venueId: string; featureId: string }>();
    for (const o of obsSnaps) if (o.exists) keys.set(`${o.get('venueId')}/${o.get('featureId')}`, { venueId: o.get('venueId'), featureId: o.get('featureId') });
    const venues = [...new Set([...keys.values()].map((k) => k.venueId))];
    const loaded = await Promise.all(venues.map(async (v) => {
      const ref = db().doc(`venues/${v}`);
      const [fs, rs] = await Promise.all([tx.get(ref.collection('features')), tx.get(db().collection('reviews').where('venueId', '==', v))]);
      return { v, ref, features: new Map(fs.docs.map((d) => [d.id, { ...(d.data() as FeatureWithConflict), featureId: d.id }])), reviews: rs.docs.map((d) => d.data() as PublicReview) };
    }));
    const now = new Date();
    const at = now.toISOString();
    const restored: string[] = [];
    for (const { v, ref, features, reviews } of loaded) {
      let changed = false;
      for (const { featureId } of [...keys.values()].filter((k) => k.venueId === v)) {
        const f = features.get(featureId);
        if (!f || f.state !== 'conflicting' || !f.conflict) continue;
        const left = f.conflict.observationIds.filter((i) => !observationIds.includes(i));
        if (left.length === f.conflict.observationIds.length) continue;
        const fref = ref.collection('features').doc(featureId);
        if (left.length) {
          tx.set(fref, { conflict: { ...f.conflict, observationIds: left } }, { merge: true });
          continue;
        }
        const p = f.conflict.prior;
        const back = { state: p.state, value: p.value, unit: p.unit, reviewedAt: p.reviewedAt, validUntil: p.validUntil, reviewerId: p.reviewerId, conflict: null };
        tx.set(fref, back, { merge: true });
        features.set(featureId, { ...f, ...back } as FeatureWithConflict);
        tx.create(db().collection('audit_events').doc(), {
          actorId: 'system', actorRole: 'system', action: 'feature.conflict_cleared', targetId: featureId, venueId: v, featureId,
          newState: p, observationIds: f.conflict.observationIds, reason: 'contradicting reports rejected or withdrawn', timestamp: at,
        });
        restored.push(featureId);
        changed = true;
      }
      if (changed) tx.update(ref, { publicSummary: buildPublicSummary([...features.values()], reviews, reg, now) });
    }
    return restored;
  });
}
