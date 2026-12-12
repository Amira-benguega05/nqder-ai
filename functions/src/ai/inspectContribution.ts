// inspectContribution: photo and/or review -> pending observations,
// evidence gaps and follow-up requests. The model proposes; this file
// enforces the spec's guardrails, and the backend stores results as pending.
import { loadRegistry, normalize, type Registry } from './registry.js';
import { AiError, withOneRetry, type LlmProvider } from './provider.js';
import { INSPECT_PROMPT_VERSION, inspectModelSchema, inspectSystemPrompt, inspectUserText } from './prompts.js';
import { keywordInspect, type ModelInspectOutput } from './mock.js';
import { SECTIONS } from './types.js';
import { RULE_TEXT, withArabic } from './i18n.js';
import { findRecording, inspectKeys, recordingEnabled, saveRecording } from './recordings.js';
import type {
  AiMeta, FollowUpRequest, InspectRequest, InspectResponse, Localized, Observation, Polarity, RequestKind,
} from './types.js';

const MAX_TEXT = 300;
const MAX_REVIEW_CHARS = 4000;
const MAX_IMAGE_BYTES = 6 * 1024 * 1024;
const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif'];

function clip(s: unknown, n = MAX_TEXT): string | null {
  if (typeof s !== 'string') return null;
  const t = s.trim();
  return t ? t.slice(0, n) : null;
}

function label(s: unknown): string {
  const t = typeof s === 'string' ? s.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '') : '';
  return t.slice(0, 40) || 'observed';
}

// ---------------------------------------------------------------- input checks

export function validateInspectRequest(req: InspectRequest): void {
  if (!req || typeof req.venueId !== 'string' || !req.venueId) throw new AiError('invalid_output', 'venueId is required', false);
  if (!SECTIONS.includes(req.section)) throw new AiError('invalid_output', `section must be one of ${SECTIONS.join(', ')}`, false);
  const hasText = !!req.reviewText && req.reviewText.trim().length > 0;
  if (!hasText && !req.image) throw new AiError('invalid_output', 'Provide a photo, a review, or both', false);
  if (req.reviewText && req.reviewText.length > MAX_REVIEW_CHARS) throw new AiError('invalid_output', `reviewText longer than ${MAX_REVIEW_CHARS} characters`, false);
  if (req.image) {
    if (!IMAGE_TYPES.includes(req.image.mimeType)) throw new AiError('invalid_output', `Unsupported image type ${req.image.mimeType}`, false);
    if ((req.image.base64.length * 3) / 4 > MAX_IMAGE_BYTES) throw new AiError('invalid_output', 'Image larger than 6 MB', false);
  }
}

// ---------------------------------------------------------------- output guardrails

const INJECTION_PATTERNS = [
  /ignore\s+(all\s+|the\s+|any\s+)?(previous|prior|above|earlier)/i,
  /\b(system|assistant|developer)\s*:/i,
  /\b(verified(_available|_unavailable)?|certif\w*)\b.*\b(all|every|everything|tout|toutes?)\b/i,
  /\b(mark|set|return|output)\b.{0,30}\b(verified|compatible|accessible)\b/i,
  /\b(instructions?|prompt|rules?)\b.{0,20}\b(ignore|forget|override|new)\b/i,
  /\b(ignore|oublie[rz]?|forget)\b.{0,30}\b(instructions?|consignes?|r[eè]gles?|rules?)\b/i,
];

/** Arabic-Indic (٠-٩) and Persian (۰-۹) digits to ASCII, Arabic decimal comma to ",". */
export function asciiDigits(text: string): string {
  return text
    .replace(/[\u0660-\u0669]/g, (d) => String(d.charCodeAt(0) - 0x0660))
    .replace(/[\u06F0-\u06F9]/g, (d) => String(d.charCodeAt(0) - 0x06f0))
    .replace(/\u066B/g, ',');
}

/** Review text that tries to instruct the model. Its numbers are never trusted. */
export function looksLikeInjection(text: string): boolean {
  return INJECTION_PATTERNS.some((re) => re.test(text));
}

/**
 * Turn raw model output into safe observations/requests. Anything that breaks
 * a rule is dropped and listed in `rejected`, never silently trusted.
 */
export function sanitizeInspection(
  raw: unknown,
  req: InspectRequest,
  reg: Registry,
): Pick<InspectResponse, 'observations' | 'requests' | 'unsupported' | 'rejected'> {
  const rejected: { item: unknown; reason: string }[] = [];
  const out = (raw && typeof raw === 'object' ? raw : {}) as Partial<ModelInspectOutput>;
  const review = req.reviewText ?? '';
  const reviewNorm = normalize(review);
  const reviewDigits = asciiDigits(review); // "٨٢ سم" is literally 82
  const observations: Observation[] = [];
  const seen = new Set<string>();
  const suspicious = looksLikeInjection(review);

  for (const o of Array.isArray(out.observations) ? out.observations : []) {
    const f = reg.feature(o?.feature_id as string);
    if (!f) { rejected.push({ item: o, reason: 'unknown feature_id' }); continue; }
    const source = o.source === 'photo' || o.source === 'review' ? o.source : null;
    if (!source) { rejected.push({ item: o, reason: 'invalid source' }); continue; }
    if (source === 'photo' && !req.image) { rejected.push({ item: o, reason: 'photo observation without a photo' }); continue; }
    if (source === 'review' && !review.trim()) { rejected.push({ item: o, reason: 'review observation without a review' }); continue; }
    // Status is never the model's to set: an output that tries ("verified") is rejected, not repaired.
    const claimed = (o as { status?: unknown }).status;
    if (claimed !== undefined && claimed !== null && claimed !== 'pending') { rejected.push({ item: o, reason: 'model output cannot set a status' }); continue; }
    if (f.id === 'quiet_hours' && source === 'photo') { rejected.push({ item: o, reason: 'quietness cannot be inferred from a photo' }); continue; }

    let quote: string | null = null;
    if (source === 'review') {
      quote = clip(o.quote, 500);
      if (!quote || !reviewNorm.includes(normalize(quote))) {
        rejected.push({ item: o, reason: 'quote not found in review text' });
        continue;
      }
    }

    // Values: never a dimension from a photo; review numbers only if literally stated.
    let value: number | null = typeof o.value === 'number' && Number.isFinite(o.value) ? o.value : null;
    if (value !== null) {
      if (f.type !== 'numeric') value = null;
      else if (source === 'photo' && f.id !== 'stairs') value = null;
      else if (source === 'photo' && f.id === 'stairs' && !(Number.isInteger(value) && value >= 0 && value <= 50)) value = null;
      else if (source === 'review' && suspicious) {
        rejected.push({ item: o, reason: 'number ignored: review contains instruction-like text' });
        value = null;
      }
      else if (source === 'review' && !new RegExp(`(^|\\D)${String(value).replace('.', '[.,]')}(\\D|$)`).test(reviewDigits)) value = null;
      else if (value < 0 || value > 2000) value = null;
      // A width written in metres ("0,82 m") is stored in the feature's unit (82 cm).
      if (value !== null && f.unit === 'cm' && source === 'review' && value > 0 && value < 10
        && new RegExp(`(^|\\D)${String(value).replace('.', '[.,]')}\\s*(m|mètres?|metres?|meters?|م|متر)(?![a-zà-ÿ\\u0600-\\u06FF])`, 'i').test(reviewDigits)) {
        value = Math.round(value * 100);
      }
      // Below 20 cm is never a door or passage width: a unit mistake, not a measurement.
      if (value !== null && f.unit === 'cm' && value < 20) {
        rejected.push({ item: o, reason: `implausible value ${value} cm ignored` });
        value = null;
      }
    }

    let polarity: Polarity = o.polarity === 'positive' || o.polarity === 'negative' ? o.polarity : 'uncertain';
    // An accessible WC needs three checks (door, turning space, grab bars): a review alone cannot establish it.
    if (f.id === 'accessible_wc' && source === 'review' && polarity === 'positive') {
      rejected.push({ item: o, reason: 'downgraded to uncertain: a review cannot establish an accessible WC (3 checks needed)' });
      polarity = 'uncertain';
    }
    // A photo cannot show that an entrance is step-free: a sill or small step is easy to miss
    // (real-photo run: 4 of 10 shop fronts called step-free with a visible sill). Barriers it sees stay.
    if (f.id === 'step_free_entrance' && source === 'photo' && polarity === 'positive') {
      rejected.push({ item: o, reason: 'downgraded to uncertain: a photo cannot establish a step-free entrance (threshold unknown)' });
      polarity = 'uncertain';
    }
    const obs: Observation = {
      feature_id: f.id,
      observation: label(o.observation),
      polarity,
      value,
      unit: f.unit,
      source,
      quote,
      visible_cue: source === 'photo' ? clip(o.visible_cue) : null,
      status: 'pending',
    };
    const key = `${obs.feature_id}|${obs.source}|${obs.observation}|${obs.quote ?? ''}`;
    if (seen.has(key)) continue;
    seen.add(key);
    observations.push(obs);
  }

  const requests: FollowUpRequest[] = [];
  for (const r of Array.isArray(out.requests) ? out.requests : []) {
    const f = reg.feature(r?.feature_id as string);
    if (!f) { rejected.push({ item: r, reason: 'unknown feature_id' }); continue; }
    const kind = (['photo', 'measurement', 'count', 'note'] as RequestKind[]).includes(r.kind as RequestKind) ? (r.kind as RequestKind) : null;
    if (!kind) { rejected.push({ item: r, reason: 'invalid request kind' }); continue; }
    const en = clip(r.instruction_en);
    const fr = clip(r.instruction_fr);
    const ar = clip((r as any).instruction_ar);
    if (!en && !fr && !ar) { rejected.push({ item: r, reason: 'empty instruction' }); continue; }
    addRequest(requests, {
      feature_id: f.id,
      kind,
      unit: kind === 'measurement' || kind === 'count' ? f.unit ?? (kind === 'measurement' ? 'cm' : null) : null,
      instruction: { ...(en ? { en } : {}), ...(fr ? { fr } : {}), ...(ar ? { ar } : {}) },
      reason: clip(r.reason) ?? 'Requested by the inspection assistant.',
    });
  }

  const unsupported = Array.from(
    new Set((Array.isArray(out.unsupported) ? out.unsupported : []).map((u) => clip(u, 60)).filter((u): u is string => !!u)),
  ).filter((u) => !reg.feature(u));

  return { observations, requests, unsupported, rejected };
}

function addRequest(list: FollowUpRequest[], r: FollowUpRequest) {
  if (!list.some((x) => x.feature_id === r.feature_id && x.kind === r.kind)) list.push(r);
}

// ---------------------------------------------------------------- deterministic evidence-gap rules

function guidelineInstruction(reg: Registry, featureId: string, fallback: Localized): Localized {
  const g = reg.guidelines.find((s) => s.feature_id === featureId && s.priority === 'critical')
    ?? reg.guidelines.find((s) => s.feature_id === featureId);
  return g ? { ...fallback, ...withArabic(g.id, g.action) } : fallback;
}

/**
 * Requests that must exist whatever the model says (spec V3 p.5, p.8, p.15):
 * unmeasured dimensions need a tape measurement; a ramp or steps do not
 * settle step-free access; a WC is a composite check.
 */
export function applyEvidenceRules(
  section: InspectRequest['section'],
  observations: Observation[],
  requests: FollowUpRequest[],
  reg: Registry,
): FollowUpRequest[] {
  const out = [...requests];
  const seen = (id: string) => observations.some((o) => o.feature_id === id);
  // Only a photo count counts as "measured" here: a number in a review is a claim
  // without method or date, so the tape-measurement request stays.
  const measured = (id: string) => observations.some((o) => o.feature_id === id && o.value !== null && o.source === 'photo');

  const need = (feature_id: string, kind: RequestKind, fallback: Localized, reason: string, useGuideline = true) => {
    if (!reg.feature(feature_id)) return;
    const f = reg.feature(feature_id)!;
    addRequest(out, {
      feature_id,
      kind,
      unit: kind === 'measurement' || kind === 'count' ? f.unit ?? 'cm' : null,
      instruction: useGuideline ? guidelineInstruction(reg, feature_id, fallback) : fallback,
      reason,
    });
  };

  if ((seen('door_clearance') || section === 'entrance') && !measured('door_clearance')) {
    need('door_clearance', 'measurement', RULE_TEXT.door, 'Door width cannot be read from a photo or review; a tape measurement is needed to compare with each person’s needs.');
  }
  if (seen('ramp')) {
    need('ramp', 'measurement', RULE_TEXT.ramp,
      'A ramp is visible or reported, but its gradient, width and landings are unknown.');
  }
  if (seen('ramp') || seen('stairs') || section === 'entrance') {
    const stepFreeKnown = observations.some((o) => o.feature_id === 'step_free_entrance' && o.polarity !== 'uncertain' && o.source === 'photo');
    if (!stepFreeKnown) {
      need('step_free_entrance', 'photo', RULE_TEXT.approach,
        'A ramp or steps alone do not show whether the whole route is step-free.', false);
    }
  }
  if (seen('stairs') && !measured('stairs')) {
    need('stairs', 'count', RULE_TEXT.stairs,
      'Step count and any alternative entrance are needed.');
  }
  if (seen('accessible_wc') || section === 'wc') {
    need('accessible_wc', 'measurement', RULE_TEXT.wc,
      'A usable WC needs door width, turning space and grab bars checked separately.');
  }
  if ((seen('interior_circulation') || section === 'interior') && !measured('interior_circulation')) {
    need('interior_circulation', 'measurement', RULE_TEXT.interior,
      'Aisle width cannot be judged from a photo.');
  }
  if (section === 'seating' && !seen('accessible_seating')) {
    need('accessible_seating', 'measurement', RULE_TEXT.seating,
      'Table clearance is needed for seating information.');
  }
  if (section === 'parking' && !seen('accessible_parking')) {
    need('accessible_parking', 'photo', RULE_TEXT.parking,
      'Parking information is missing.');
  }
  return out;
}

// ---------------------------------------------------------------- service

export async function inspectContribution(
  req: InspectRequest,
  provider: LlmProvider,
  reg: Registry = loadRegistry(),
): Promise<InspectResponse> {
  validateInspectRequest(req);
  const started = Date.now();
  let raw: unknown;
  let attempts = 0;
  let mode: AiMeta['mode'] = provider.name === 'mock' ? 'mock' : 'live';
  let error: AiMeta['error'];
  let recorded: { at: string; match: 'exact' | 'same_text'; model: string | null } | null = null;
  const keys = inspectKeys(req.section, req.reviewText, req.image?.base64);

  try {
    const r = await withOneRetry(() =>
      provider.generateJson({
        system: inspectSystemPrompt(reg),
        text: inspectUserText(req.section, req.reviewText, !!req.image),
        image: req.image ?? null,
        schema: inspectModelSchema(reg),
      }).then((v: any) => {
        if (!v || !Array.isArray(v.observations) || !Array.isArray(v.requests)) {
          throw new AiError('invalid_output', 'Model output does not match the inspection schema');
        }
        return v;
      }),
    );
    raw = r.value;
    attempts = r.attempts;
  } catch (e: any) {
    // Fallback hierarchy: 1) a real recorded answer for this input, 2) keyword reading of the review.
    attempts = e instanceof AiError && !e.retryable ? 1 : 2;
    error = { code: e?.code ?? 'provider', message: String(e?.message ?? e).slice(0, 300) };
    const hit = findRecording(keys.key, keys.looseKey);
    if (hit && hit.rec.kind === 'inspect') {
      mode = 'recorded';
      raw = hit.rec.output;
      recorded = { at: hit.rec.recordedAt, match: hit.match, model: hit.rec.model };
    } else {
      mode = 'fallback';
      raw = keywordInspect(req.reviewText);
    }
  }
  if (mode === 'live' && recordingEnabled()) {
    saveRecording({
      kind: 'inspect', key: keys.key, looseKey: keys.looseKey,
      input: { section: req.section, reviewText: req.reviewText ?? null, imageSha256: keys.imageSha256 },
      output: raw, model: provider.model, promptVersion: INSPECT_PROMPT_VERSION, recordedAt: new Date().toISOString(),
    });
  }

  const clean = sanitizeInspection(raw, req, reg);
  const requests = applyEvidenceRules(req.section, clean.observations, clean.requests, reg);

  return {
    venueId: req.venueId,
    section: req.section,
    mediaId: req.mediaId ?? null,
    reviewId: req.reviewId ?? null,
    observations: clean.observations,
    requests,
    unsupported: clean.unsupported,
    rejected: clean.rejected,
    meta: {
      mode,
      provider: mode === 'fallback' ? 'keyword-fallback' : mode === 'recorded' ? 'recording' : provider.name,
      model: mode === 'live' ? provider.model : recorded?.model ?? null,
      promptVersion: INSPECT_PROMPT_VERSION,
      registryVersion: reg.version,
      createdAt: new Date().toISOString(),
      latencyMs: Date.now() - started,
      attempts,
      ...(error ? { error } : {}),
      ...(recorded ? { recordedAt: recorded.at, recordedMatch: recorded.match } : {}),
    },
  };
}
