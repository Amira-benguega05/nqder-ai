// Preview of venue matching, for the local console only.
// It mirrors M3's FixtureRepository.findMatches (app/lib/core/data/fixture_repository.dart)
// so we can see what the app would show for a parseSearch result.
// The authoritative rule belongs to the backend (functions/src/matching, M2): this is NOT it.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';

export type MatchState = 'matches' | 'needs_confirmation' | 'incompatible';
export type Outcome = 'pass' | 'fail' | 'unknown';

export interface FilterNeed { feature_id: string; value: unknown; unit?: string | null }
export interface Filters { category: string | null; area_id: string | null; essential: FilterNeed[]; preferred: FilterNeed[] }

export interface VenueFeature { featureId: string; state: string; value?: unknown; unit?: string | null; validUntil?: string | null }
export interface Venue { id: string; name: string; type: string; areaId: string; rating?: { mean?: number }; features: VenueFeature[] }

export interface Reason { feature_id: string; essential: boolean; outcome: Outcome; state: string; value: unknown; unit: string | null; required: number | null }
export interface VenueMatch { venueId: string; name: string; type: string; areaId: string; state: MatchState; preferredSatisfied: number; reasons: Reason[] }

/** Verified evidence past its expiry counts as stale (same as VenueFeature.effectiveState). */
function effectiveState(f: VenueFeature, now: Date): string {
  const verified = f.state === 'verified_available' || f.state === 'verified_unavailable';
  if (verified && f.validUntil && new Date(f.validUntil) < now) return 'stale';
  return f.state;
}

function evaluate(v: Venue, need: FilterNeed, now: Date, essential: boolean): Reason {
  const f = v.features.find((x) => x.featureId === need.feature_id) ?? { featureId: need.feature_id, state: 'unknown' };
  const state = effectiveState(f, now);
  const required = typeof need.value === 'number' ? need.value : null;
  let outcome: Outcome;
  if (need.feature_id === 'quiet_hours') {
    // Preference only: a dated report counts, unknown stays visible.
    outcome = f.value === 'quiet' && state === 'user_reported' ? 'pass' : f.value === 'busy' ? 'fail' : 'unknown';
  } else if (state === 'verified_unavailable') {
    outcome = 'fail';
  } else if (state === 'verified_available') {
    if (required !== null) {
      outcome = typeof f.value !== 'number' ? 'unknown' : f.value >= required ? 'pass' : 'fail';
    } else outcome = 'pass';
  } else {
    // unknown, ai_observed, user_reported, stale, conflicting, not_applicable:
    // never satisfies an essential requirement.
    outcome = 'unknown';
  }
  return { feature_id: need.feature_id, essential, outcome, state, value: f.value ?? null, unit: f.unit ?? null, required };
}

const ORDER: MatchState[] = ['matches', 'needs_confirmation', 'incompatible'];

export function matchVenues(filters: Filters, venues: Venue[], now = new Date()): VenueMatch[] {
  const out: (VenueMatch & { rating: number })[] = [];
  for (const v of venues) {
    if (filters.category && v.type !== filters.category) continue;
    if (filters.area_id && v.areaId !== filters.area_id) continue;
    const reasons = filters.essential.map((n) => evaluate(v, n, now, true));
    let preferredSatisfied = 0;
    for (const n of filters.preferred) {
      const r = evaluate(v, n, now, false);
      if (r.outcome === 'pass') preferredSatisfied++;
      reasons.push(r);
    }
    const ess = reasons.filter((r) => r.essential);
    const state: MatchState = ess.some((r) => r.outcome === 'fail') ? 'incompatible'
      : ess.some((r) => r.outcome === 'unknown') ? 'needs_confirmation' : 'matches';
    out.push({ venueId: v.id, name: v.name, type: v.type, areaId: v.areaId, state, preferredSatisfied, reasons, rating: v.rating?.mean ?? 0 });
  }
  out.sort((a, b) => ORDER.indexOf(a.state) - ORDER.indexOf(b.state) || b.preferredSatisfied - a.preferredSatisfied || b.rating - a.rating);
  return out.map(({ rating: _r, ...m }) => m);
}

/** Venues from the app fixture: main's latest copy via git when available, else the local file. */
export function loadFixtureVenues(repo: string): { venues: Venue[]; source: string } {
  const rel = 'app/assets/fixtures/venues.json';
  try {
    const txt = execFileSync('git', ['-C', repo, 'show', `origin/main:${rel}`], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
    return { venues: JSON.parse(txt).venues, source: `origin/main:${rel}` };
  } catch { /* no git or no origin/main: use the working copy */ }
  const p = resolve(repo, rel);
  if (!existsSync(p)) return { venues: [], source: 'none' };
  return { venues: JSON.parse(readFileSync(p, 'utf8')).venues, source: rel };
}
