// parseSearch: free-text request -> editable draft filters. The user confirms
// them before findMatches runs. Essential needs from the saved profile are
// always kept: the model can add or strengthen needs, never remove them.
import { loadRegistry, type Registry } from './registry.js';
import { AiError, withOneRetry, type LlmProvider } from './provider.js';
import { SEARCH_PROMPT_VERSION, searchModelSchema, searchSystemPrompt, searchUserText } from './prompts.js';
import { keywordSearch, type ModelSearchOutput } from './mock.js';
import { findRecording, recordingEnabled, saveRecording, searchKeys } from './recordings.js';
import type { AiMeta, FilterNeed, ProfileNeed, SearchRequest, SearchResponse } from './types.js';

const MAX_QUERY = 500;

export function validateSearchRequest(req: SearchRequest, reg: Registry): void {
  if (!req || typeof req.query !== 'string') throw new AiError('invalid_output', 'query is required', false);
  if (req.query.length > MAX_QUERY) throw new AiError('invalid_output', `query longer than ${MAX_QUERY} characters`, false);
  for (const n of req.profile ?? []) {
    if (!reg.feature(n.feature_id)) throw new AiError('invalid_output', `unknown profile feature_id ${n.feature_id}`, false);
    if (n.level !== 'essential' && n.level !== 'preferred') throw new AiError('invalid_output', `invalid level for ${n.feature_id}`, false);
  }
}

interface Draft { feature_id: string; essential: boolean; min: number | null; fromProfile: boolean; fromQuery: boolean }

function validMin(v: unknown): number | null {
  return typeof v === 'number' && Number.isFinite(v) && v > 0 && v <= 2000 ? v : null;
}

/** Validate model output and merge it with the saved profile. Pure and deterministic. */
export function buildFilters(
  raw: unknown,
  req: SearchRequest,
  reg: Registry,
): Omit<SearchResponse, 'meta' | 'query'> {
  const out = (raw && typeof raw === 'object' ? raw : {}) as Partial<ModelSearchOutput>;
  const notes: string[] = [];
  const unresolved: string[] = [];
  const drafts = new Map<string, Draft>();

  const put = (feature_id: string, essential: boolean, min: number | null, from: 'profile' | 'query') => {
    const f = reg.feature(feature_id);
    if (!f) return;
    if (f.type !== 'numeric') min = null;
    const d = drafts.get(feature_id) ?? { feature_id, essential: false, min: null, fromProfile: false, fromQuery: false };
    d.essential = d.essential || essential; // can only be strengthened
    d.min = d.min === null ? min : min === null ? d.min : Math.max(d.min, min); // keep the stricter requirement
    if (from === 'profile') d.fromProfile = true; else d.fromQuery = true;
    drafts.set(feature_id, d);
  };

  // 1. Profile first: these can never be dropped.
  for (const n of req.profile ?? []) put(n.feature_id, n.level === 'essential', validMin(n.min_value), 'profile');

  // 2. Model output, validated.
  for (const [list, essential] of [[out.essential, true], [out.preferred, false]] as const) {
    for (const n of Array.isArray(list) ? list : []) {
      let id = n?.feature_id;
      if (id === 'stairs') {
        // "no steps" means a step-free entrance, not a requirement for stairs.
        id = 'step_free_entrance';
        notes.push('"stairs" was read as a step-free entrance requirement.');
      }
      if (!reg.feature(id)) { if (typeof id === 'string') unresolved.push(id); continue; }
      put(id, essential, validMin(n.min_value), 'query');
    }
  }

  // 3. Preference-only features (quiet_hours) are never essential.
  for (const d of drafts.values()) {
    if (reg.feature(d.feature_id)?.preferenceOnly && d.essential) {
      d.essential = false;
      notes.push(`${d.feature_id} can only be a preference: it is based on dated reports, not a verified check.`);
    }
  }

  const toNeed = (d: Draft): FilterNeed => {
    const f = reg.feature(d.feature_id)!;
    return {
      feature_id: d.feature_id,
      value: d.feature_id === 'quiet_hours' ? 'quiet' : d.min ?? true,
      unit: d.min !== null ? f.unit : null,
      origin: d.fromProfile && d.fromQuery ? 'profile+query' : d.fromProfile ? 'profile' : 'query',
    };
  };
  const byPriority = (a: Draft, b: Draft) => (reg.feature(a.feature_id)!.priority - reg.feature(b.feature_id)!.priority);
  const all = [...drafts.values()].sort(byPriority);

  const category = typeof out.category === 'string' && reg.categories.some((c) => c.id === out.category) ? out.category : null;
  const area_id = typeof out.area_id === 'string' && reg.areas.some((a) => a.id === out.area_id) ? out.area_id : null;
  for (const u of Array.isArray(out.unresolved) ? out.unresolved : []) {
    if (typeof u === 'string' && u.trim()) unresolved.push(u.trim().slice(0, 60));
  }
  if (unresolved.some((u) => /wheelchair|fauteuil|كرسي/i.test(u))) {
    notes.push('A wheelchair mention does not set dimensions: choose your actual door, route and turning needs.');
  }

  return {
    category,
    area_id,
    essential: all.filter((d) => d.essential).map(toNeed),
    preferred: all.filter((d) => !d.essential).map(toNeed),
    unresolved: Array.from(new Set(unresolved)).slice(0, 10),
    notes: Array.from(new Set(notes)),
  };
}

export async function parseSearch(
  req: SearchRequest,
  provider: LlmProvider,
  reg: Registry = loadRegistry(),
): Promise<SearchResponse> {
  validateSearchRequest(req, reg);
  const started = Date.now();
  let raw: unknown;
  let attempts = 0;
  let mode: AiMeta['mode'] = provider.name === 'mock' ? 'mock' : 'live';
  let error: AiMeta['error'];
  let recorded: { at: string; match: 'exact' | 'same_text'; model: string | null } | null = null;
  const keys = searchKeys(req.query);

  if (!req.query.trim()) {
    raw = { category: null, area_id: null, essential: [], preferred: [], unresolved: [] };
  } else {
    try {
      const r = await withOneRetry(() =>
        provider.generateJson({
          system: searchSystemPrompt(reg),
          text: searchUserText(req.query),
          schema: searchModelSchema(reg),
        }).then((v: any) => {
          if (!v || !Array.isArray(v.essential) || !Array.isArray(v.preferred)) {
            throw new AiError('invalid_output', 'Model output does not match the search schema');
          }
          return v;
        }),
      );
      raw = r.value;
      attempts = r.attempts;
    } catch (e: any) {
      attempts = e instanceof AiError && !e.retryable ? 1 : 2;
      error = { code: e?.code ?? 'provider', message: String(e?.message ?? e).slice(0, 300) };
      const hit = findRecording(keys.key, keys.looseKey);
      if (hit && hit.rec.kind === 'search') {
        mode = 'recorded';
        raw = hit.rec.output;
        recorded = { at: hit.rec.recordedAt, match: hit.match, model: hit.rec.model };
      } else {
        mode = 'fallback';
        raw = keywordSearch(req.query, reg);
      }
    }
    if (mode === 'live' && recordingEnabled()) {
      // The raw model output does not include the profile merge, so one recording serves any profile.
      saveRecording({
        kind: 'search', key: keys.key, looseKey: keys.looseKey, input: { query: req.query },
        output: raw, model: provider.model, promptVersion: SEARCH_PROMPT_VERSION, recordedAt: new Date().toISOString(),
      });
    }
  }

  return {
    query: req.query,
    ...buildFilters(raw, req, reg),
    meta: {
      mode,
      provider: mode === 'fallback' ? 'keyword-fallback' : mode === 'recorded' ? 'recording' : provider.name,
      model: mode === 'live' ? provider.model : recorded?.model ?? null,
      promptVersion: SEARCH_PROMPT_VERSION,
      registryVersion: reg.version,
      createdAt: new Date().toISOString(),
      latencyMs: Date.now() - started,
      attempts,
      ...(error ? { error } : {}),
      ...(recorded ? { recordedAt: recorded.at, recordedMatch: recorded.match } : {}),
    },
  };
}
