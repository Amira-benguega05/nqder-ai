// Seed validation and the Firestore documents it produces (BE-02). Pure: the
// script in scripts/seed.mts does the I/O. Same seed in -> same documents out,
// so `npm run seed` is safe to rerun.
//
// Collections written (spec V3 p.13):
//   feature_catalog/{featureId}            registry entry (everyone reads)
//   areas/{id}, categories/{id}            search vocabulary (everyone reads)
//   venues/{venueId}                       public fields + publicSummary (everyone reads)
//   venues/{venueId}/features/{featureId}  full evidence record (server, moderator, owner)
//   reviews/{venueId}__{n}                 seeded published reviews (published: everyone reads)
import type { Registry } from '../ai/registry.js';
import { EVIDENCE_STATES, type VenueFeature } from '../matching/engine.js';
import { buildPublicSummary, type PublicReview } from './summary.js';

export interface SeedReview {
  rating: number;
  text: string;
  visitDate?: string;
}

export interface SeedVenue {
  id: string;
  name: string;
  type: string;
  areaId: string;
  address?: string;
  contact?: string;
  fictional?: boolean;
  ownerId?: string | null;
  features: VenueFeature[];
  reviews?: SeedReview[];
  [extra: string]: unknown;
}

export interface SeedFile {
  venues: SeedVenue[];
}

export interface SeedWrite {
  path: string;
  data: Record<string, unknown>;
}

const ID_RE = /^[A-Za-z0-9_-]{1,128}$/;
const isDate = (s: unknown) => typeof s === 'string' && !Number.isNaN(new Date(s).getTime());

/** Every problem in the seed, as "venues[i].features[j]: message". Empty = valid. */
export function validateSeed(seed: unknown, reg: Registry): string[] {
  const errors: string[] = [];
  const venues = (seed as SeedFile | null)?.venues;
  if (!Array.isArray(venues) || venues.length === 0) return ['seed: "venues" must be a non-empty array'];

  const areas = new Set(reg.areas.map((a) => a.id));
  const categories = new Set(reg.categories.map((c) => c.id));
  const seen = new Set<string>();

  venues.forEach((v, i) => {
    const at = `venues[${i}]${v?.id ? ` (${v.id})` : ''}`;
    if (!v || typeof v !== 'object') return errors.push(`${at}: not an object`);
    if (typeof v.id !== 'string' || !ID_RE.test(v.id)) errors.push(`${at}: id must match [A-Za-z0-9_-]`);
    else if (seen.has(v.id)) errors.push(`${at}: duplicate venue id`);
    else seen.add(v.id);
    if (typeof v.name !== 'string' || !v.name.trim()) errors.push(`${at}: name is required`);
    if (!categories.has(v.type)) errors.push(`${at}: type "${v.type}" is not a category in contracts/areas.json`);
    if (!areas.has(v.areaId)) errors.push(`${at}: areaId "${v.areaId}" is not an area in contracts/areas.json`);
    if (v.fictional !== true) errors.push(`${at}: seed venues must be labelled "fictional": true (no real business gets invented data)`);

    const feats = Array.isArray(v.features) ? v.features : [];
    if (!Array.isArray(v.features)) errors.push(`${at}: features must be an array`);
    const fseen = new Set<string>();
    feats.forEach((f, j) => {
      const fat = `${at}.features[${j}]`;
      const def = reg.feature(f?.featureId);
      if (!def) return errors.push(`${fat}: featureId "${f?.featureId}" is not in contracts/features.json`);
      if (fseen.has(def.id)) errors.push(`${fat}: duplicate featureId ${def.id}`);
      fseen.add(def.id);
      if (!(EVIDENCE_STATES as string[]).includes(f.state)) errors.push(`${fat}: state "${f.state}" is not one of ${EVIDENCE_STATES.join(', ')}`);
      const val = f.value;
      if (val !== undefined && val !== null) {
        if (def.type === 'numeric' && typeof val !== 'number') errors.push(`${fat}: ${def.id} value must be a number`);
        if (def.type === 'boolean' && typeof val !== 'boolean') errors.push(`${fat}: ${def.id} value must be true/false`);
      }
      if (typeof val === 'number' && def.unit && f.unit && f.unit !== def.unit) {
        errors.push(`${fat}: unit "${f.unit}" but ${def.id} is measured in ${def.unit}`);
      }
      if (f.state === 'verified_available' || f.state === 'verified_unavailable') {
        if (!isDate(f.reviewedAt)) errors.push(`${fat}: verified state needs reviewedAt`);
        if (!isDate(f.validUntil)) errors.push(`${fat}: verified state needs validUntil (freshness)`);
      }
      for (const k of ['capturedAt', 'reviewedAt', 'validUntil'] as const) {
        if (f[k] != null && !isDate(f[k])) errors.push(`${fat}: ${k} is not a date`);
      }
    });

    (Array.isArray(v.reviews) ? v.reviews : []).forEach((r, k) => {
      const rat = `${at}.reviews[${k}]`;
      if (!Number.isInteger(r?.rating) || r.rating < 1 || r.rating > 5) errors.push(`${rat}: rating must be an integer 1-5`);
      if (typeof r?.text !== 'string') errors.push(`${rat}: text is required`);
      if (r?.visitDate != null && !isDate(r.visitDate)) errors.push(`${rat}: visitDate is not a date`);
    });
  });
  return errors;
}

/**
 * All documents for a valid seed. `source` is recorded on every doc for provenance.
 * `owners` (venueId -> uid) sets the owner when the seed file names none (demo accounts).
 */
export function buildSeedWrites(
  seed: SeedFile, reg: Registry, now: Date, source: string, owners: Record<string, string> = {},
): SeedWrite[] {
  const writes: SeedWrite[] = [];
  const seededAt = now.toISOString();
  const prov = { isSynthetic: true, source, seededAt };

  for (const def of reg.features) {
    writes.push({ path: `feature_catalog/${def.id}`, data: { ...def, registryVersion: reg.version } });
  }
  for (const a of reg.areas) writes.push({ path: `areas/${a.id}`, data: { ...a } });
  for (const c of reg.categories) writes.push({ path: `categories/${c.id}`, data: { ...c } });

  for (const v of seed.venues) {
    const reviews: (PublicReview & SeedReview)[] = (v.reviews ?? []).map((r) => ({ ...r, moderationState: 'published' }));

    for (const f of v.features) {
      const verified = f.state === 'verified_available' || f.state === 'verified_unavailable';
      writes.push({
        path: `venues/${v.id}/features/${f.featureId}`,
        data: {
          ...stripUndefined(f),
          evidenceIds: [],
          reviewerId: verified ? 'seed' : null,
          latestReportAt: f.capturedAt ?? f.reviewedAt ?? null,
          ...prov,
        },
      });
    }

    reviews.forEach((r, n) => {
      writes.push({
        path: `reviews/${v.id}__${n + 1}`,
        data: {
          venueId: v.id,
          authorUid: 'seed',
          rating: r.rating,
          text: r.text,
          visitDate: r.visitDate ?? null,
          moderationState: 'published',
          ...prov,
        },
      });
    });

    writes.push({
      path: `venues/${v.id}`,
      data: {
        name: v.name,
        type: v.type,
        areaId: v.areaId,
        address: v.address ?? null,
        contact: v.contact ?? null,
        publicSummary: buildPublicSummary(v.features, reviews, reg, now),
        ...prov,
      },
    });
    // Owner kept out of the public venue doc (readable only by that owner, see firestore.rules).
    writes.push({ path: `venue_owners/${v.id}`, data: { ownerId: v.ownerId ?? owners[v.id] ?? null, ...prov } });
  }
  return writes;
}

function stripUndefined<T extends object>(o: T): T {
  return Object.fromEntries(Object.entries(o).filter(([, x]) => x !== undefined)) as T;
}
