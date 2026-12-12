// Deterministic, server-authoritative matching (BE-05; spec V3 p.10).
//
//   any essential verified unmet                          -> incompatible
//   else any essential unknown / reported / AI-observed /
//        stale / conflicting / not applicable / unmeasured -> needs_confirmation
//   else                                                  -> matches
//
// Ranked by state, then preferred needs satisfied, then stars, then name.
// Pure: no Firestore, no clock. The UIs only display `reasons`; they never
// re-implement these rules.

export type EvidenceState =
  | 'unknown'
  | 'ai_observed'
  | 'user_reported'
  | 'verified_available'
  | 'verified_unavailable'
  | 'conflicting'
  | 'stale'
  | 'not_applicable';

export type MatchState = 'matches' | 'needs_confirmation' | 'incompatible';
export type Outcome = 'pass' | 'fail' | 'unknown';
export type Comparison = 'gte' | 'lte';

export type ReasonCode =
  | 'verified' // verified and meets the need
  | 'verified_unavailable' // verified absent / barrier
  | 'below_required' // measured value smaller than a minimum (gte)
  | 'above_maximum' // measured value larger than a maximum (lte)
  | 'measurement_missing' // verified present but no measured value for a numeric need
  | 'unknown' // no evidence
  | 'reported_only' // AI-observed or user-reported: candidate, not verified
  | 'stale' // verification expired
  | 'conflicting' // credible conflicting reports
  | 'not_applicable' // documented as not applicable: never satisfies a need
  | 'preference_reported' // dated report satisfies a preference (quiet_hours)
  | 'preference_not_met';

export interface VenueFeature {
  featureId: string;
  state: string;
  value?: boolean | number | string | null;
  unit?: string | null;
  capturedAt?: string | null;
  reviewedAt?: string | null;
  validUntil?: string | null;
  sourceType?: string | null;
  [extra: string]: unknown;
}

export interface MatchVenue {
  id: string;
  name: string;
  type: string;
  areaId: string;
  rating?: { mean: number; count: number } | null;
  features: VenueFeature[];
  [extra: string]: unknown;
}

/** One need as parseSearch returns it and the app confirms it. */
export interface NeedInput {
  feature_id: string;
  /** true = presence; number = numeric requirement in the feature's unit; string = preference value ("quiet"). */
  value: boolean | number | string;
}

export interface MatchQuery {
  category: string | null;
  area_id: string | null;
  essential: NeedInput[];
  preferred: NeedInput[];
}

export interface Reason {
  feature_id: string;
  essential: boolean;
  outcome: Outcome;
  code: ReasonCode;
  /** Effective state at `now` (verified + expired -> stale). */
  state: EvidenceState;
  value: boolean | number | string | null;
  unit: string | null;
  /** The numeric requirement that was compared, if any. */
  required: number | null;
  comparison: Comparison | null;
  capturedAt: string | null;
  reviewedAt: string | null;
  validUntil: string | null;
}

export interface VenueMatch<V extends MatchVenue = MatchVenue> {
  venue: V;
  state: MatchState;
  reasons: Reason[];
  preferredSatisfied: number;
  /** Preferences with no usable evidence, shown explicitly (e.g. "quietness unknown"). */
  unknownPreferences: string[];
}

export interface MatchOptions {
  /** Direction per numeric feature. Default: stairs is a maximum, everything else a minimum. */
  comparisons?: Record<string, Comparison>;
  /** Features that can only ever be preferences (spec: quiet_hours). */
  preferenceOnly?: string[];
}

const DEFAULT_COMPARISONS: Record<string, Comparison> = { stairs: 'lte' };
const DEFAULT_PREFERENCE_ONLY = ['quiet_hours'];
export const EVIDENCE_STATES: EvidenceState[] = [
  'unknown', 'ai_observed', 'user_reported', 'verified_available',
  'verified_unavailable', 'conflicting', 'stale', 'not_applicable',
];
const STATE_RANK: Record<MatchState, number> = { matches: 0, needs_confirmation: 1, incompatible: 2 };

/** verified_* past validUntil becomes stale; anything unrecognised is unknown. */
export function effectiveState(f: VenueFeature | undefined, now: Date): EvidenceState {
  if (!f) return 'unknown';
  const s = (EVIDENCE_STATES as string[]).includes(f.state) ? (f.state as EvidenceState) : 'unknown';
  if ((s === 'verified_available' || s === 'verified_unavailable') && f.validUntil) {
    const until = new Date(f.validUntil);
    if (!Number.isNaN(until.getTime()) && until.getTime() < now.getTime()) return 'stale';
  }
  return s;
}

interface MergedNeed {
  feature_id: string;
  essential: boolean;
  value: boolean | number | string;
}

/** Dedupes needs per feature: essential wins; for numbers the stricter requirement wins. */
function mergeNeeds(q: MatchQuery, opts: Required<MatchOptions>): MergedNeed[] {
  const out = new Map<string, MergedNeed>();
  const add = (n: NeedInput, essential: boolean) => {
    const ess = essential && !opts.preferenceOnly.includes(n.feature_id);
    const prev = out.get(n.feature_id);
    if (!prev) {
      out.set(n.feature_id, { feature_id: n.feature_id, essential: ess, value: n.value });
      return;
    }
    prev.essential = prev.essential || ess;
    if (typeof n.value === 'number') {
      if (typeof prev.value !== 'number') prev.value = n.value;
      else prev.value = comparisonOf(n.feature_id, opts) === 'lte' ? Math.min(prev.value, n.value) : Math.max(prev.value, n.value);
    }
  };
  for (const n of q.essential) add(n, true);
  for (const n of q.preferred) add(n, false);
  // Essentials first, in request order.
  return [...out.values()].sort((a, b) => Number(b.essential) - Number(a.essential));
}

function comparisonOf(featureId: string, opts: Required<MatchOptions>): Comparison {
  return opts.comparisons[featureId] ?? 'gte';
}

function evaluateNeed(need: MergedNeed, f: VenueFeature | undefined, now: Date, opts: Required<MatchOptions>): Reason {
  const state = effectiveState(f, now);
  const numeric = typeof need.value === 'number' ? need.value : null;
  const comparison = numeric === null ? null : comparisonOf(need.feature_id, opts);
  const base = {
    feature_id: need.feature_id,
    essential: need.essential,
    state,
    value: f?.value ?? null,
    unit: f?.unit ?? null,
    required: numeric,
    comparison,
    capturedAt: f?.capturedAt ?? null,
    reviewedAt: f?.reviewedAt ?? null,
    validUntil: f?.validUntil ?? null,
  };
  const r = (outcome: Outcome, code: ReasonCode): Reason => ({ ...base, outcome, code });

  // Preference-only features (quiet_hours): a dated report is enough to rank,
  // never enough to pass an essential (they are never essential, see mergeNeeds).
  if (opts.preferenceOnly.includes(need.feature_id)) {
    const usable = state === 'user_reported' || state === 'verified_available';
    // value true means "the usual good value": quiet for quiet_hours.
    const wanted = need.value === true ? 'quiet' : need.value;
    if (usable && typeof wanted === 'string' && f?.value === wanted) return r('pass', 'preference_reported');
    if (usable && f?.value != null && f.value !== wanted) return r('fail', 'preference_not_met');
    return r('unknown', state === 'stale' ? 'stale' : 'unknown');
  }

  switch (state) {
    case 'verified_unavailable':
      return r('fail', 'verified_unavailable');
    case 'verified_available': {
      if (numeric === null) return r('pass', 'verified');
      const v = typeof f?.value === 'number' ? f.value : null;
      if (v === null) return r('unknown', 'measurement_missing');
      if (comparison === 'lte') return v <= numeric ? r('pass', 'verified') : r('fail', 'above_maximum');
      return v >= numeric ? r('pass', 'verified') : r('fail', 'below_required');
    }
    case 'stale':
      return r('unknown', 'stale');
    case 'conflicting':
      return r('unknown', 'conflicting');
    case 'not_applicable':
      return r('unknown', 'not_applicable');
    case 'ai_observed':
    case 'user_reported':
      return r('unknown', 'reported_only');
    default:
      return r('unknown', 'unknown');
  }
}

export function evaluateVenue<V extends MatchVenue>(venue: V, q: MatchQuery, now: Date, options: MatchOptions = {}): VenueMatch<V> {
  const opts: Required<MatchOptions> = {
    comparisons: { ...DEFAULT_COMPARISONS, ...options.comparisons },
    preferenceOnly: options.preferenceOnly ?? DEFAULT_PREFERENCE_ONLY,
  };
  const byId = new Map(venue.features.map((f) => [f.featureId, f]));
  const reasons = mergeNeeds(q, opts).map((n) => evaluateNeed(n, byId.get(n.feature_id), now, opts));

  const ess = reasons.filter((x) => x.essential);
  const state: MatchState = ess.some((x) => x.outcome === 'fail')
    ? 'incompatible'
    : ess.some((x) => x.outcome !== 'pass')
      ? 'needs_confirmation'
      : 'matches';
  const prefs = reasons.filter((x) => !x.essential);
  return {
    venue,
    state,
    reasons,
    preferredSatisfied: prefs.filter((x) => x.outcome === 'pass').length,
    unknownPreferences: prefs.filter((x) => x.outcome === 'unknown').map((x) => x.feature_id),
  };
}

export function findMatches<V extends MatchVenue>(venues: V[], q: MatchQuery, now: Date, options: MatchOptions = {}): VenueMatch<V>[] {
  return venues
    .filter((v) => (!q.category || v.type === q.category) && (!q.area_id || v.areaId === q.area_id))
    .map((v) => evaluateVenue(v, q, now, options))
    .sort((a, b) =>
      STATE_RANK[a.state] - STATE_RANK[b.state] ||
      b.preferredSatisfied - a.preferredSatisfied ||
      (b.venue.rating?.mean ?? 0) - (a.venue.rating?.mean ?? 0) ||
      a.venue.name.localeCompare(b.venue.name));
}
