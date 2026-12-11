// Loads the shared registry files so the AI uses exactly the same IDs as the
// backend and the app (DRY). Paths resolve from the repo root; override with
// NQDER_REPO_ROOT if the functions folder is deployed elsewhere.
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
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

const here = dirname(fileURLToPath(import.meta.url));
// functions/src/ai -> repo root (also works from functions/lib/ai after build)
const repoRoot = process.env.NQDER_REPO_ROOT ?? resolve(here, '../../..');

function readJson(rel: string): any {
  return JSON.parse(readFileSync(resolve(repoRoot, rel), 'utf8'));
}

let cached: Registry | null = null;

export function loadRegistry(): Registry {
  if (cached) return cached;
  const f = readJson('contracts/features.json');
  const a = readJson('contracts/areas.json');
  const g = readJson('docs/sources/guidelines.json');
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
