// improvementPlan: venue evidence state + pending AI findings -> prioritized
// owner checklist. Deterministic templates from M5's guideline library
// (docs/sources/guidelines.json), retrieved by feature ID ("lightweight RAG").
// No model call: the spec makes AI wording optional, and this keeps every
// action traceable to a vetted snippet.
import { loadRegistry, type GuidelineSnippet, type Registry } from './registry.js';
import type {
  EvidenceState, ImprovementItem, ImprovementPriority, ImprovementRequest, ImprovementResponse, Localized,
} from './types.js';

export const IMPROVEMENT_TEMPLATE_VERSION = 'improve.v1';

const ORDER: ImprovementPriority[] = ['critical_barrier', 'critical_gap', 'evidence_gap', 'preference'];

const RATIONALE: Record<string, Localized> = {
  barrier: {
    en: 'A moderator verified this barrier. People who need this feature are told the venue is incompatible.',
    fr: 'Un modérateur a vérifié cet obstacle. Les personnes qui ont besoin de ce critère voient le lieu comme incompatible.',
  },
  reported: {
    en: 'A problem was reported but not verified. Current evidence cannot establish compatibility.',
    fr: "Un problème a été signalé mais pas vérifié. Les preuves actuelles ne permettent pas d'établir la compatibilité.",
  },
  conflict: {
    en: 'Reports disagree, so this feature cannot count as a match until it is rechecked.',
    fr: "Les signalements se contredisent : ce critère ne peut pas compter tant qu'il n'est pas revérifié.",
  },
  stale: {
    en: 'The last verification has expired. People see "needs recheck" until new evidence is verified.',
    fr: 'La dernière vérification a expiré. Les personnes voient « à revérifier » tant que de nouvelles preuves ne sont pas vérifiées.',
  },
  unknown: {
    en: 'No verified evidence yet. Anyone who needs this feature sees "needs confirmation".',
    fr: "Aucune preuve vérifiée. Toute personne qui a besoin de ce critère voit « à confirmer ».",
  },
  preference: {
    en: 'Optional information that helps people choose; it never blocks a match.',
    fr: "Information facultative qui aide à choisir ; elle ne bloque jamais une correspondance.",
  },
};

function pickSnippet(reg: Registry, featureId: string): GuidelineSnippet | undefined {
  const all = reg.guidelines.filter((g) => g.feature_id === featureId);
  return all.find((g) => g.priority === 'critical') ?? all[0];
}

export function improvementPlan(req: ImprovementRequest, reg: Registry = loadRegistry()): ImprovementResponse {
  const started = Date.now();
  const now = req.now ? new Date(req.now) : new Date();
  const stateOf = new Map(req.features.map((f) => [f.featureId, f]));
  const items: ImprovementItem[] = [];

  for (const f of reg.features) {
    const vf = stateOf.get(f.id);
    let state: EvidenceState = vf?.state ?? 'unknown';
    const verified = state === 'verified_available' || state === 'verified_unavailable';
    if (verified && vf?.validUntil && new Date(vf.validUntil) < now) state = 'stale';
    if (state === 'not_applicable') continue;

    const pendingNeg = (req.observations ?? []).find((o) => o.feature_id === f.id && o.polarity === 'negative');
    const pendingAny = (req.observations ?? []).find((o) => o.feature_id === f.id);
    const aiRequest = (req.requests ?? []).find((r) => r.feature_id === f.id);
    const snippet = pickSnippet(reg, f.id);

    let priority: ImprovementPriority;
    let issue: string;
    let rationale: Localized;

    if (state === 'verified_available') {
      if (!pendingNeg) continue; // fresh, verified and uncontested: nothing to do
      priority = 'critical_gap';
      issue = `new report conflicts with verified state: ${pendingNeg.observation}`;
      rationale = RATIONALE.conflict;
    } else if (state === 'verified_unavailable') {
      priority = 'critical_barrier';
      issue = 'verified barrier';
      rationale = RATIONALE.barrier;
    } else if (f.preferenceOnly) {
      priority = 'preference';
      issue = state === 'stale' ? 'dated information expired' : 'no dated information';
      rationale = RATIONALE.preference;
    } else {
      const fromSnippet: ImprovementPriority =
        snippet?.priority === 'critical' ? 'critical_gap' : snippet?.priority === 'preference' ? 'preference' : 'evidence_gap';
      priority = pendingNeg ? 'critical_gap' : fromSnippet;
      if (state === 'conflicting') { issue = 'conflicting reports'; rationale = RATIONALE.conflict; }
      else if (state === 'stale') { issue = 'verification expired'; rationale = RATIONALE.stale; }
      else if (pendingNeg) { issue = `reported: ${pendingNeg.observation}${pendingNeg.quote ? ` ("${pendingNeg.quote}")` : ''}`; rationale = RATIONALE.reported; }
      else if (pendingAny) { issue = `reported, needs verification: ${pendingAny.observation}`; rationale = RATIONALE.unknown; }
      else if (state === 'unknown') { issue = 'no evidence'; rationale = RATIONALE.unknown; }
      else { issue = 'reported, not verified'; rationale = RATIONALE.unknown; }
    }

    items.push({
      id: `${req.venueId}:${f.id}`,
      venueId: req.venueId,
      feature_id: f.id,
      issue,
      action: snippet?.action ?? aiRequest?.instruction ?? { en: `Provide verified evidence for ${f.labels.en ?? f.id}.` },
      rationale,
      priority,
      status: 'open',
      evidence_request: snippet?.evidence_request ?? (aiRequest ? { kind: aiRequest.kind, unit: aiRequest.unit } : null),
      guideline_ref: snippet
        ? { id: snippet.id, source: snippet.reference?.source ?? 'unknown', section: snippet.reference?.section ?? null, status: snippet.status }
        : null,
    });
  }

  items.sort((a, b) =>
    ORDER.indexOf(a.priority) - ORDER.indexOf(b.priority)
    || (reg.feature(a.feature_id)!.priority - reg.feature(b.feature_id)!.priority));

  const notes = reg.guidelines.filter((g) => g.feature_id === '*').map((g) => g.action);

  return {
    venueId: req.venueId,
    items,
    notes,
    meta: {
      mode: 'live',
      provider: 'templates',
      model: null,
      promptVersion: IMPROVEMENT_TEMPLATE_VERSION,
      registryVersion: `${reg.version}+guidelines-${reg.guidelinesVersion}`,
      createdAt: new Date().toISOString(),
      latencyMs: Date.now() - started,
      attempts: 0,
    },
  };
}
