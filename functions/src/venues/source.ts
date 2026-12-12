// Where findMatches reads venues from.
//
//   VENUE_SOURCE=firestore (default): the `venues` collection written by
//     `npm run seed` (and later by moderation). Each doc carries
//     publicSummary.features, so matching needs one read per venue, no joins.
//   VENUE_SOURCE=fixtures: functions/shared/venues.json, copied from
//     app/assets/fixtures/venues.json by `npm run sync:contracts`. For running
//     without the Firestore emulator.
//
// Careful: with VENUE_SOURCE=firestore and no Firestore emulator running, the
// Admin SDK talks to the real project. Start the full suite: firebase emulators:start.
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { getFirestore } from 'firebase-admin/firestore';
import type { MatchVenue, VenueFeature } from '../matching/engine.js';

let fixtureCache: MatchVenue[] | undefined;

function loadFixtures(): MatchVenue[] {
  if (fixtureCache) return fixtureCache;
  const candidates = [
    resolve(process.cwd(), 'shared/venues.json'),
    resolve(process.cwd(), '../app/assets/fixtures/venues.json'),
  ];
  const found = candidates.find((p) => existsSync(p));
  if (!found) throw new Error('venues fixture not found: run npm run sync:contracts');
  fixtureCache = JSON.parse(readFileSync(found, 'utf8')).venues as MatchVenue[];
  return fixtureCache;
}

/** Firestore venue doc -> the shape matching and the app use. */
export function venueFromDoc(id: string, data: Record<string, unknown>): MatchVenue {
  const summary = (data.publicSummary ?? {}) as { features?: VenueFeature[]; rating?: MatchVenue['rating'] };
  return {
    id,
    name: String(data.name ?? id),
    type: String(data.type ?? ''),
    areaId: String(data.areaId ?? ''),
    address: data.address ?? null,
    contact: data.contact ?? null,
    fictional: data.isSynthetic === true,
    rating: summary.rating ?? null,
    coverage: (data.publicSummary as { coverage?: unknown } | undefined)?.coverage ?? null,
    features: summary.features ?? [],
  };
}

export async function loadVenues(): Promise<MatchVenue[]> {
  if ((process.env.VENUE_SOURCE ?? 'firestore') === 'fixtures') return loadFixtures();
  const snap = await getFirestore().collection('venues').get();
  return snap.docs.map((d) => venueFromDoc(d.id, d.data()));
}
