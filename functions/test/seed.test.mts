// Seed loader and publicSummary (BE-02). Pure functions only; no emulator needed.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { loadRegistry } from '../src/ai/registry.js';
import { validateSeed, buildSeedWrites, type SeedFile } from '../src/venues/seed.js';
import { buildPublicSummary } from '../src/venues/summary.js';
import { venueFromDoc } from '../src/venues/source.js';
import { findMatches } from '../src/matching/engine.js';

const reg = loadRegistry();
const NOW = new Date('2026-12-12T10:00:00Z');
const fixture: SeedFile = JSON.parse(readFileSync(resolve(process.cwd(), '../app/assets/fixtures/venues.json'), 'utf8'));
const clone = (): SeedFile => structuredClone(fixture);

test('the shared venue fixture is a valid seed', () => {
  assert.deepEqual(validateSeed(fixture, reg), []);
});

test('invalid seeds are rejected with a precise message each', () => {
  const s = clone();
  const v = s.venues[0];
  v.areaId = 'paris';
  v.fictional = false;
  v.features = [
    { featureId: 'rampp', state: 'unknown' },
    { featureId: 'ramp', state: 'verified' },
    { featureId: 'door_clearance', state: 'user_reported', value: '92cm' as unknown as number },
    { featureId: 'step_free_entrance', state: 'verified_available', value: true, reviewedAt: '2026-12-10' },
  ];
  s.venues[1].id = s.venues[0].id;
  const errors = validateSeed(s, reg).join('\n');
  for (const expected of ['"rampp" is not in contracts/features.json', 'state "verified" is not one of', 'areaId "paris"',
    'must be labelled "fictional": true', 'door_clearance value must be a number', 'needs validUntil', 'duplicate venue id']) {
    assert.ok(errors.includes(expected), `missing error: ${expected}\n${errors}`);
  }
});

test('seed writes are deterministic (safe to rerun)', () => {
  assert.deepEqual(buildSeedWrites(fixture, reg, NOW, 'test'), buildSeedWrites(fixture, reg, NOW, 'test'));
});

test('one venue doc per venue; every registry feature appears in the public summary', () => {
  const writes = buildSeedWrites(fixture, reg, NOW, 'test');
  const venues = writes.filter((w) => /^venues\/[^/]+$/.test(w.path));
  assert.equal(venues.length, fixture.venues.length);
  for (const w of venues) {
    const ids = (w.data.publicSummary as { features: { featureId: string }[] }).features.map((f) => f.featureId);
    assert.deepEqual(ids, reg.featureIds);
    assert.equal(w.data.isSynthetic, true);
  }
  assert.equal(writes.filter((w) => w.path.startsWith('feature_catalog/')).length, reg.features.length);
});

test('public summary never exposes reviewer or evidence ids', () => {
  const writes = buildSeedWrites(fixture, reg, NOW, 'test');
  const pub = JSON.stringify(writes.filter((w) => /^venues\/[^/]+$/.test(w.path)).map((w) => w.data));
  assert.ok(!pub.includes('reviewerId') && !pub.includes('evidenceIds'));
  const priv = writes.find((w) => /^venues\/[^/]+\/features\//.test(w.path))!;
  assert.ok('reviewerId' in priv.data && 'evidenceIds' in priv.data);
});

test('coverage: quiet_hours and not-applicable excluded, expired verification not counted', () => {
  const s = buildPublicSummary([
    { featureId: 'step_free_entrance', state: 'verified_available', value: true, validUntil: '2027-01-01' },
    { featureId: 'door_clearance', state: 'verified_available', value: 82, validUntil: '2026-11-01' }, // stale
    { featureId: 'ramp', state: 'not_applicable' },
    { featureId: 'stairs', state: 'verified_unavailable', value: 2, validUntil: '2027-01-01' },
    { featureId: 'quiet_hours', state: 'user_reported', value: 'quiet' },
  ], [], reg, NOW);
  const physical = reg.features.filter((f) => !f.preferenceOnly).length;
  assert.deepEqual(s.coverage, { verified: 2, applicable: physical - 1 });
});

test('stars: mean and count of published reviews only', () => {
  const s = buildPublicSummary([], [
    { rating: 5, visitDate: '2026-12-01', moderationState: 'published' },
    { rating: 4, visitDate: '2026-12-08', moderationState: 'published' },
    { rating: 1, visitDate: '2026-12-10', moderationState: 'pending' },
  ], reg, NOW);
  assert.deepEqual(s.rating, { mean: 4.5, count: 2, lastVisit: '2026-12-08' });
  assert.equal(buildPublicSummary([], [], reg, NOW).rating.mean, null);
});

test('matching on seeded Firestore docs gives the same result as on the fixture', () => {
  const writes = buildSeedWrites(fixture, reg, NOW, 'test');
  const fromDocs = writes.filter((w) => /^venues\/[^/]+$/.test(w.path)).map((w) => venueFromDoc(w.path.split('/')[1], w.data));
  for (const door of [75, 90]) {
    const q = { category: 'cafe', area_id: 'didouche', essential: [{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: door }], preferred: [] };
    const a = findMatches(fromDocs, q, NOW).map((m) => [m.venue.id, m.state]);
    const b = findMatches(fixture.venues, q, NOW).map((m) => [m.venue.id, m.state]);
    assert.deepEqual(new Map(a as [string, string][]), new Map(b as [string, string][]), `door ${door}`);
  }
});
