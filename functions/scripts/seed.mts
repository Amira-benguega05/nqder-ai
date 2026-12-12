// Loads the demo seed into the Firestore EMULATOR (BE-02). Safe to rerun:
// every run leaves exactly the seed's documents (stale seeded docs are removed).
//
//   npm run seed                         seed app/assets/fixtures/venues.json
//   npm run seed -- --file data/seed/venues.json   (path from the repo root, e.g. M6's seed)
//   npm run seed -- --dry-run            validate and print, write nothing
//
// Refuses to run unless FIRESTORE_EMULATOR_HOST is set: it never writes to the
// real project. (`npm run seed` sets it to 127.0.0.1:8080.)
import { readFileSync } from 'node:fs';
import { dirname, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { loadRegistry } from '../src/ai/registry.js';
import { validateSeed, buildSeedWrites, type SeedFile, type SeedWrite } from '../src/venues/seed.js';
import { DEMO_OWNERS } from '../src/venues/demo.js';

const repo = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const argv = process.argv.slice(2);
const fileArg = argv.includes('--file') ? argv[argv.indexOf('--file') + 1] : 'app/assets/fixtures/venues.json';
const dryRun = argv.includes('--dry-run');
const file = resolve(repo, fileArg);
const source = relative(repo, file);

const reg = loadRegistry();
const seed = JSON.parse(readFileSync(file, 'utf8')) as SeedFile;
const errors = validateSeed(seed, reg);
if (errors.length) {
  console.error(`Seed ${source} is invalid (${errors.length} problems):\n  ${errors.join('\n  ')}`);
  process.exit(1);
}
const writes = buildSeedWrites(seed, reg, new Date(), source, DEMO_OWNERS);
const count = (prefix: RegExp) => writes.filter((w) => prefix.test(w.path)).length;
console.log(`Seed ${source}: valid. ${count(/^venues\/[^/]+$/)} venues, ${count(/^venues\/.+\/features\//)} feature records, ` +
  `${count(/^reviews\//)} reviews, ${count(/^feature_catalog\//)} catalog entries, registry ${reg.version}.`);
if (dryRun) process.exit(0);

if (!process.env.FIRESTORE_EMULATOR_HOST) {
  console.error('FIRESTORE_EMULATOR_HOST is not set. Refusing to write: this script only seeds the emulator.');
  process.exit(1);
}
initializeApp({ projectId: process.env.GCLOUD_PROJECT ?? 'nqder-ai' });
const db = getFirestore();

await prune(db, writes);
for (let i = 0; i < writes.length; i += 400) {
  const batch = db.batch();
  for (const w of writes.slice(i, i + 400)) batch.set(db.doc(w.path), w.data);
  await batch.commit();
}
console.log(`Wrote ${writes.length} documents to the emulator at ${process.env.FIRESTORE_EMULATOR_HOST}.`);

/** Removes seeded documents that are no longer in the seed, so reruns converge. */
async function prune(db: Firestore, writes: SeedWrite[]) {
  const keep = new Set(writes.map((w) => w.path));
  let removed = 0;
  for (const col of ['feature_catalog', 'areas', 'categories']) {
    for (const d of (await db.collection(col).get()).docs) {
      if (!keep.has(d.ref.path)) { await d.ref.delete(); removed++; }
    }
  }
  for (const d of (await db.collection('venues').where('isSynthetic', '==', true).get()).docs) {
    if (!keep.has(d.ref.path)) { await db.recursiveDelete(d.ref); removed++; continue; }
    for (const f of (await d.ref.collection('features').get()).docs) {
      if (!keep.has(f.ref.path)) { await f.ref.delete(); removed++; }
    }
  }
  for (const d of [
    ...(await db.collection('reviews').where('isSynthetic', '==', true).get()).docs,
    ...(await db.collection('venue_owners').where('isSynthetic', '==', true).get()).docs,
  ]) {
    if (!keep.has(d.ref.path)) { await d.ref.delete(); removed++; }
  }
  if (removed) console.log(`Removed ${removed} stale seeded documents.`);
}
