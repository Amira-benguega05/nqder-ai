// publicSummary: the one document the citizen list and venue screen read
// (no joins). Recomputed by the server whenever evidence or reviews change
// (seed now; moderation in BE-04). Pure: no Firestore, `now` passed in.
//
// Three separate signals (spec V3 p.10):
//   features  - per-feature evidence state, value, source and dates (public fields only)
//   rating    - mean/count of PUBLISHED 1-5 experience reviews
//   coverage  - verified applicable checks / applicable checks
import type { Registry } from '../ai/registry.js';
import { effectiveState, type VenueFeature } from '../matching/engine.js';

/** Fields of a feature record that anyone may read. Reviewer ids and evidence ids stay private. */
export const PUBLIC_FEATURE_FIELDS = [
  'featureId', 'state', 'value', 'unit', 'sourceType', 'method',
  'capturedAt', 'reviewedAt', 'validUntil', 'note',
] as const;

export interface PublicReview {
  rating: number;
  visitDate?: string | null;
  moderationState: string;
}

export interface PublicSummary {
  features: Partial<VenueFeature>[];
  rating: { mean: number | null; count: number; lastVisit: string | null };
  coverage: { verified: number; applicable: number };
  updatedAt: string;
}

export function publicFeature(f: VenueFeature): Partial<VenueFeature> {
  const out: Record<string, unknown> = {};
  for (const k of PUBLIC_FEATURE_FIELDS) {
    if (f[k] !== undefined) out[k] = f[k];
  }
  return out as Partial<VenueFeature>;
}

export function buildPublicSummary(
  features: VenueFeature[],
  reviews: PublicReview[],
  reg: Registry,
  now: Date,
): PublicSummary {
  const byId = new Map(features.map((f) => [f.featureId, f]));

  // Every registry feature appears, so "unknown" is explicit rather than missing.
  const all: VenueFeature[] = reg.features.map((def) => byId.get(def.id) ?? { featureId: def.id, state: 'unknown' });

  // Coverage counts physical checks only (preference-only quiet_hours excluded),
  // minus documented not-applicable ones. Verified absence counts as covered.
  let applicable = 0;
  let verified = 0;
  for (const def of reg.features) {
    if (def.preferenceOnly) continue;
    const s = effectiveState(byId.get(def.id), now);
    if (s === 'not_applicable') continue;
    applicable++;
    if (s === 'verified_available' || s === 'verified_unavailable') verified++;
  }

  const published = reviews.filter((r) => r.moderationState === 'published');
  const mean = published.length
    ? Math.round((published.reduce((s, r) => s + r.rating, 0) / published.length) * 10) / 10
    : null;
  const lastVisit = published.map((r) => r.visitDate ?? '').filter(Boolean).sort().at(-1) ?? null;

  return {
    features: all.map(publicFeature),
    rating: { mean, count: published.length, lastVisit },
    coverage: { verified, applicable },
    updatedAt: now.toISOString(),
  };
}
