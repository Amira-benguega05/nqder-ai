// Loads the shared registry files so the AI uses exactly the same IDs as the
// backend and the app (DRY). Works under CommonJS and ESM (no import.meta).
//
// Lookup order for each file:
//   1. $NQDER_SHARED_DIR/<name>         (explicit override)
//   2. <functions>/shared/<name>         (copied by `npm run sync:contracts`; this
//                                         is what a Firebase deploy ships, since
//                                         only the functions/ folder is uploaded)
//   3. <repo>/contracts/... or docs/...  (local development from the repo)
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import type { Localized } from './types.js';

export interface FeatureDef {
  id: string;
  type: 'boolean' | 'numeric' | 'composite' | 'time_dependent' | 'categorical';
  unit: string | null;
  priority: number;
  preferenceOnly?: boolean;
  labels: Localized;
  hints?: Localized;
}

export interface AreaDef {
  id: string;
  labels: Localized;
  aliases: string[];
}

export interface GuidelineSnippet {
  id: string;
  feature_id: string; // "*" = applies to every venue
  priority: 'critical' | 'evidence_gap' | 'preference' | 'reference_note';
  action: Localized;
  evidence_request: Record<string, unknown> | null;
  reference: { source: string; section?: string; text?: string } | null;
  applies_to?: string;
  status: string;
}

export interface Registry {
  version: string;
  features: FeatureDef[];
  featureIds: string[];
  feature(id: string): FeatureDef | undefined;
  areas: AreaDef[];
  categories: AreaDef[];
  guidelines: GuidelineSnippet[];
  guidelinesVersion: string;
}

export const SHARED_FILES = {
  'features.json': 'contracts/features.json',
  'areas.json': 'contracts/areas.json',
  'guidelines.json': 'docs/sources/guidelines.json',
} as const;

function readShared(name: keyof typeof SHARED_FILES): any {
  const cwd = process.cwd(); // functions/ for npm scripts, the emulator and deployed Functions
  const candidates = [
    process.env.NQDER_SHARED_DIR && resolve(process.env.NQDER_SHARED_DIR, name),
    resolve(cwd, 'shared', name),
    resolve(cwd, '..', SHARED_FILES[name]),
    resolve(cwd, SHARED_FILES[name]),
  ].filter((p): p is string => !!p);
  const found = candidates.find((p) => existsSync(p));
  if (!found) throw new Error(`AI registry file ${name} not found (looked in: ${candidates.join(', ')}). Run "npm run sync:contracts" in functions/.`);
  return JSON.parse(readFileSync(found, 'utf8'));
}

let cached: Registry | null = null;

export function loadRegistry(): Registry {
  if (cached) return cached;
  const f = readShared('features.json');
  const a = readShared('areas.json');
  const g = readShared('guidelines.json');
  const features: FeatureDef[] = f.features;
  if (!Array.isArray(features) || features.length === 0) {
    throw new Error('contracts/features.json has no features');
  }
  const byId = new Map(features.map((x) => [x.id, x]));
  cached = {
    version: f.version ?? 'unversioned',
    features,
    featureIds: features.map((x) => x.id),
    feature: (id) => byId.get(id),
    areas: a.areas ?? [],
    categories: a.categories ?? [],
    guidelines: g.snippets ?? [],
    guidelinesVersion: g.version ?? 'unversioned',
  };
  return cached;
}

/** Lower-case, strip accents and collapse spaces, for alias and quote matching. */
export function normalize(s: string): string {
  return s
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[ً-ْ]/g, '') // Arabic diacritics
    .replace(/[’'`"«»“”.,;:!?()\[\]]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}
