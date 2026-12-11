// Offline stand-ins that return output in the SAME format as the live model,
// so the rest of the pipeline (validation, rules) is exercised identically.
// Results produced here are labelled mode "mock" or "fallback", never "live".
import { normalize, type Registry } from './registry.js';
import type { GenerateRequest, LlmProvider } from './provider.js';
import {
  BLOCKED_WORDS, FEATURE_WORDS, MUST_WORDS, NARROW_WORDS, NEGATIVE_WORDS, POSITIVE_WORDS,
  QUIET_WORDS, STEP_FREE_PHRASES, UNSUPPORTED_HINTS, containsAny,
} from './lexicon.js';

// ---------------------------------------------------------------- search

export interface ModelSearchOutput {
  category: string | null;
  area_id: string | null;
  essential: { feature_id: string; min_value: number | null }[];
  preferred: { feature_id: string; min_value: number | null }[];
  unresolved: string[];
}

/** Deterministic keyword parser: the manual fallback when AI is unavailable. */
export function keywordSearch(query: string, reg: Registry): ModelSearchOutput {
  const q = normalize(query);
  const out: ModelSearchOutput = { category: null, area_id: null, essential: [], preferred: [], unresolved: [] };

  for (const c of reg.categories) if (containsAny(q, [c.id, ...c.aliases.map(normalize)])) { out.category = c.id; break; }
  for (const a of reg.areas) if (containsAny(q, [a.id, ...a.aliases.map(normalize)])) { out.area_id = a.id; break; }

  const must = !!containsAny(q, MUST_WORDS);
  const add = (feature_id: string, essential: boolean, min_value: number | null = null) => {
    const list = essential ? out.essential : out.preferred;
    if (!list.some((n) => n.feature_id === feature_id)) list.push({ feature_id, min_value });
  };

  const stepFree = containsAny(q, STEP_FREE_PHRASES);
  if (stepFree) add('step_free_entrance', true);
  if (containsAny(q, QUIET_WORDS)) add('quiet_hours', false);

  // "door 90 cm", "porte de 90cm", "lbab 0.9 m"
  const doorNum = q.match(/(?:door|doorway|porte|lbab|bab)[^0-9]{0,15}(\d+(?:[.,]\d+)?)\s*(cm|m)\b/);
  if (doorNum) {
    let v = Number(doorNum[1].replace(',', '.'));
    if (doorNum[2] === 'm') v = Math.round(v * 100);
    add('door_clearance', true, v);
  }
  for (const [fid, words] of Object.entries(FEATURE_WORDS)) {
    if (fid === 'stairs' || fid === 'door_clearance') continue; // stairs words are covered by step-free phrases
    if (fid === 'ramp' && stepFree) continue;
    if (containsAny(q, words)) add(fid, must);
  }
  if (containsAny(q, ['wheelchair', 'fauteuil roulant', 'fauteuil', 'kursi', 'كرسي متحرك'])) out.unresolved.push('wheelchair');
  for (const [hint] of Object.entries(UNSUPPORTED_HINTS)) if (containsAny(q, [hint])) out.unresolved.push(hint);
  return out;
}

// ---------------------------------------------------------------- inspection

export interface ModelInspectOutput {
  observations: {
    feature_id: string; observation: string; polarity: string; value: number | null;
    source: string; quote: string | null; visible_cue: string | null;
  }[];
  requests: { feature_id: string; kind: string; instruction_en: string; instruction_fr: string; instruction_ar?: string; reason: string }[];
  unsupported: string[];
}

/** Keyword review reader. It cannot see photos, so it never invents photo observations. */
export function keywordInspect(reviewText: string | null | undefined): ModelInspectOutput {
  const out: ModelInspectOutput = { observations: [], requests: [], unsupported: [] };
  if (!reviewText || !reviewText.trim()) return out;
  // Split into clauses on punctuation and "but"/"bessah"/"mais", keeping original text for quotes.
  const clauses = reviewText.split(/[.,;!?\n]|\b(?:bessah|mais|but|walakin)\b|لكن/i).map((s) => s.trim()).filter(Boolean);
  for (const clause of clauses) {
    const n = normalize(clause);
    for (const [fid, words] of Object.entries(FEATURE_WORDS)) {
      if (!containsAny(n, words)) continue;
      let polarity = 'uncertain';
      let observation = 'mentioned';
      if (containsAny(n, NARROW_WORDS)) { polarity = 'negative'; observation = 'reported_narrow'; }
      else if (containsAny(n, BLOCKED_WORDS)) { polarity = 'negative'; observation = 'reported_blocked'; }
      else if (containsAny(n, NEGATIVE_WORDS)) { polarity = 'negative'; observation = 'reported_absent'; }
      else if (containsAny(n, POSITIVE_WORDS)) {
        // A WC mention is never proof of a usable WC (composite check): keep it uncertain.
        polarity = fid === 'stairs' ? 'negative' : fid === 'accessible_wc' ? 'uncertain' : 'positive';
        observation = 'reported_present';
      }
      const num = n.match(/(\d+(?:[.,]\d+)?)\s*cm\b/);
      out.observations.push({
        feature_id: fid, observation, polarity,
        value: num && (fid === 'door_clearance' || fid === 'interior_circulation') ? Number(num[1].replace(',', '.')) : null,
        source: 'review', quote: clause, visible_cue: null,
      });
    }
    // Quietness only when stated together with a time or day (spec: dated note).
    if (containsAny(n, QUIET_WORDS) && /\b(\d{1,2}\s*h|matin|soir|morning|evening|lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|monday|tuesday|wednesday|thursday|friday|saturday|sunday|sbah|l3cheya)\b/.test(n)) {
      out.observations.push({ feature_id: 'quiet_hours', observation: 'reported_quiet_time', polarity: 'positive', value: null, source: 'review', quote: clause, visible_cue: null });
    }
    for (const [hint, name] of Object.entries(UNSUPPORTED_HINTS)) if (containsAny(n, [hint]) && !out.unsupported.includes(name)) out.unsupported.push(name);
  }
  return out;
}

export class MockProvider implements LlmProvider {
  name = 'mock';
  model = null;
  constructor(private reg: Registry) {}
  async generateJson(req: GenerateRequest): Promise<unknown> {
    const props = (req.schema as any).properties ?? {};
    if ('observations' in props) {
      const m = req.text.match(/<review_data>\n([\s\S]*?)\n<\/review_data>/);
      return keywordInspect(m ? m[1] : null);
    }
    const m = req.text.match(/<query_data>\n([\s\S]*?)\n<\/query_data>/);
    return keywordSearch(m ? m[1] : '', this.reg);
  }
}
