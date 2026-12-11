// Where findMatches reads venues from.
//
//   VENUE_SOURCE=fixtures (default until the seed loader, BE-02, lands):
//     functions/shared/venues.json, copied from app/assets/fixtures/venues.json
//     by `npm run sync:contracts`. Same five fictional venues M3 builds against.
//   VENUE_SOURCE=firestore:
//     the `venues` collection, one doc per venue in the same shape as the
//     fixture (doc id = venue id, `features` = public feature states).
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { getFirestore } from 'firebase-admin/firestore';
import type { MatchVenue } from '../matching/engine.js';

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

export async function loadVenues(): Promise<MatchVenue[]> {
  if ((process.env.VENUE_SOURCE ?? 'fixtures') === 'firestore') {
    const snap = await getFirestore().collection('venues').get();
    return snap.docs.map((d) => ({ ...d.data(), id: d.id, features: d.get('features') ?? [] }) as MatchVenue);
  }
  return loadFixtures();
}
