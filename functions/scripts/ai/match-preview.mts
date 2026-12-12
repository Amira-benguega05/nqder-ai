// Matching preview for the local console: runs M2's real engine
// (functions/src/matching/engine.ts, the same code the findMatches callable uses)
// on the app's fixture venues, so a parseSearch result can be checked end to end.
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { findMatches, type MatchQuery, type MatchVenue, type NeedInput } from '../../src/matching/engine.js';

export interface PreviewFilters { category: string | null; area_id: string | null; essential: { feature_id: string; value: unknown }[]; preferred: { feature_id: string; value: unknown }[] }

const need = (n: { feature_id: string; value: unknown }): NeedInput => ({ feature_id: n.feature_id, value: (n.value ?? true) as NeedInput['value'] });

export function previewMatches(filters: PreviewFilters, venues: MatchVenue[], now = new Date()) {
  const q: MatchQuery = { category: filters.category ?? null, area_id: filters.area_id ?? null, essential: (filters.essential ?? []).map(need), preferred: (filters.preferred ?? []).map(need) };
  return findMatches(venues, q, now).map((m) => ({
    venueId: m.venue.id, name: m.venue.name, type: m.venue.type, areaId: m.venue.areaId,
    state: m.state, preferredSatisfied: m.preferredSatisfied, unknownPreferences: m.unknownPreferences, reasons: m.reasons,
  }));
}

/** The app's fixture venues (same file findMatches uses with VENUE_SOURCE=fixtures). */
export function loadFixtureVenues(repo: string): { venues: MatchVenue[]; source: string } {
  for (const rel of ['functions/shared/venues.json', 'app/assets/fixtures/venues.json']) {
    const p = resolve(repo, rel);
    if (existsSync(p)) return { venues: JSON.parse(readFileSync(p, 'utf8')).venues, source: rel };
  }
  return { venues: [], source: 'none' };
}
