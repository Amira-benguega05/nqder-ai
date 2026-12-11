// improvementPlan: venue evidence state + pending AI findings -> prioritized
// owner checklist. Deterministic templates from M5's guideline library
// (docs/sources/guidelines.json), retrieved by feature ID ("lightweight RAG").
// No model call: the spec makes AI wording optional, and this keeps every
// action traceable to a vetted snippet.
import { loadRegistry, type GuidelineSnippet, type Registry } from './registry.js';
import { RATIONALE, evidenceText, issueText, withArabic, type IssueKind } from './i18n.js';
import type {
  EvidenceState, ImprovementItem, ImprovementPriority, ImprovementRequest, ImprovementResponse, Localized,
} from './types.js';

export const IMPROVEMENT_TEMPLATE_VERSION = 'improve.v2';

const ORDER: ImprovementPriority[] = ['critical_barrier', 'critical_gap', 'evidence_gap', 'preference'];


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
    let kind: IssueKind;
    let rationale: Localized;

    if (state === 'verified_available') {
      if (!pendingNeg) continue; // fresh, verified and uncontested: nothing to do
      priority = 'critical_gap';
      issue = `new report conflicts with verified state: ${pendingNeg.observation}`;
      kind = 'conflicts_verified';
      rationale = RATIONALE.conflict;
    } else if (state === 'verified_unavailable') {
      priority = 'critical_barrier';
      issue = 'verified barrier';
      kind = 'verified_barrier';
      rationale = RATIONALE.barrier;
    } else if (f.preferenceOnly) {
      priority = 'preference';
      issue = state === 'stale' ? 'dated information expired' : 'no dated information';
      kind = state === 'stale' ? 'dated_info_expired' : 'no_dated_info';
      rationale = RATIONALE.preference;
    } else {
      const fromSnippet: ImprovementPriority =
        snippet?.priority === 'critical' ? 'critical_gap' : snippet?.priority === 'preference' ? 'preference' : 'evidence_gap';
      priority = pendingNeg ? 'critical_gap' : fromSnippet;
      if (state === 'conflicting') { issue = 'conflicting reports'; kind = 'conflicting'; rationale = RATIONALE.conflict; }
      else if (state === 'stale') { issue = 'verification expired'; kind = 'expired'; rationale = RATIONALE.stale; }
      else if (pendingNeg) { issue = `reported: ${pendingNeg.observation}${pendingNeg.quote ? ` ("${pendingNeg.quote}")` : ''}`; kind = 'reported_problem'; rationale = RATIONALE.reported; }
      else if (pendingAny) { issue = `reported, needs verification: ${pendingAny.observation}`; kind = 'reported_check'; rationale = RATIONALE.unknown; }
      else if (state === 'unknown') { issue = 'no evidence'; kind = 'no_evidence'; rationale = RATIONALE.unknown; }
      else { issue = 'reported, not verified'; kind = 'reported_unverified'; rationale = RATIONALE.unknown; }
    }

    const evidenceReq = snippet?.evidence_request ?? (aiRequest ? { kind: aiRequest.kind, unit: aiRequest.unit, date_required: true } : null);
    items.push({
      id: `${req.venueId}:${f.id}`,
      venueId: req.venueId,
      feature_id: f.id,
      issue,
      issue_text: issueText(kind, f.labels, kind === 'reported_problem' ? pendingNeg?.quote : null),
      action: snippet ? withArabic(snippet.id, snippet.action) : aiRequest?.instruction ?? { en: `Provide verified evidence for ${f.labels.en ?? f.id}.` },
      rationale,
      priority,
      status: 'open',
      evidence_request: evidenceReq,
      evidence_text: evidenceText(evidenceReq as Record<string, unknown> | null),
      guideline_ref: snippet
        ? { id: snippet.id, source: snippet.reference?.source ?? 'unknown', section: snippet.reference?.section ?? null, status: snippet.status }
        : null,
    });
  }

  items.sort((a, b) =>
    ORDER.indexOf(a.priority) - ORDER.indexOf(b.priority)
    || (reg.feature(a.feature_id)!.priority - reg.feature(b.feature_id)!.priority));

  const notes = reg.guidelines.filter((g) => g.feature_id === '*').map((g) => withArabic(g.id, g.action));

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
