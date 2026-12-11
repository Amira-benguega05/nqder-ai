// Wire types for the three AI services. The matching JSON Schemas live in
// contracts/schemas and are what M2/M3/M4 build against. Keep both in sync.

export type Localized = Partial<Record<'fr' | 'ar' | 'en', string>>;

export type Section = 'entrance' | 'interior' | 'wc' | 'parking' | 'seating';
export const SECTIONS: Section[] = ['entrance', 'interior', 'wc', 'parking', 'seating'];

/**
 * How the result was produced. Only "live" is a fresh model answer.
 * recorded = a real earlier model answer replayed during an outage (show the date);
 * fallback = keyword rules, no AI; mock = offline development.
 */
export type AiMode = 'live' | 'recorded' | 'mock' | 'fallback';

export interface AiMeta {
  mode: AiMode;
  provider: string;
  model: string | null;
  promptVersion: string;
  registryVersion: string;
  createdAt: string; // ISO
  latencyMs: number;
  attempts: number;
  /** Set when live inference failed and a recorded or fallback result was used. */
  error?: { code: string; message: string };
  /** mode "recorded": when the replayed model answer was produced, and how the input matched. */
  recordedAt?: string;
  recordedMatch?: 'exact' | 'same_text';
}

// ---------------------------------------------------------------- inspection

export interface ImageInput {
  mimeType: string; // image/jpeg | image/png | image/webp
  base64: string;
}

export interface InspectRequest {
  venueId: string;
  section: Section;
  reviewText?: string | null;
  image?: ImageInput | null;
  /** Ids the backend stored the evidence under, echoed back for provenance. */
  mediaId?: string | null;
  reviewId?: string | null;
}

export type Polarity = 'positive' | 'negative' | 'uncertain';
export type ObservationSource = 'photo' | 'review';

export interface Observation {
  feature_id: string;
  /** Short snake_case label, e.g. steps_visible, ramp_candidate, reported_narrow. */
  observation: string;
  /** positive = feature seems present/usable, negative = barrier/absent, uncertain = unclear. */
  polarity: Polarity;
  /** Only set when stated as a number in the review (never estimated from a photo, except a visible step count). */
  value: number | null;
  unit: string | null;
  source: ObservationSource;
  /** Exact words from the review (source=review). */
  quote: string | null;
  /** What in the photo supports this (source=photo). */
  visible_cue: string | null;
  /** Always "pending": AI output can never be verified. */
  status: 'pending';
}

export type RequestKind = 'photo' | 'measurement' | 'count' | 'note';

export interface FollowUpRequest {
  feature_id: string;
  kind: RequestKind;
  unit: string | null;
  instruction: Localized;
  /** Why this evidence is needed. */
  reason: string;
}

export interface InspectResponse {
  venueId: string;
  section: Section;
  mediaId: string | null;
  reviewId: string | null;
  observations: Observation[];
  requests: FollowUpRequest[];
  /** Things mentioned that are outside the feature registry (shown, not stored as features). */
  unsupported: string[];
  /** Items the server removed from the model output, for transparency and debugging. */
  rejected: { item: unknown; reason: string }[];
  meta: AiMeta;
}

// ---------------------------------------------------------------- search

export type NeedLevel = 'essential' | 'preferred';

export interface ProfileNeed {
  feature_id: string;
  level: NeedLevel;
  /** Numeric requirement in the feature's unit, e.g. door_clearance >= 90 (cm). */
  min_value?: number | null;
}

export interface SearchRequest {
  query: string;
  profile?: ProfileNeed[];
}

export interface FilterNeed {
  feature_id: string;
  /** true for boolean presence, a number for a minimum numeric requirement, or "quiet" for quiet_hours. */
  value: boolean | number | string;
  unit: string | null;
  /** Where this filter came from: the saved profile, the query, or both. */
  origin: 'profile' | 'query' | 'profile+query';
}

export interface SearchResponse {
  query: string;
  category: string | null;
  area_id: string | null;
  essential: FilterNeed[];
  preferred: FilterNeed[];
  /** Words the parser could not map to a category, area or feature. Shown to the user. */
  unresolved: string[];
  /** Notes for the confirm screen, e.g. "quiet_hours can only be a preference". */
  notes: string[];
  meta: AiMeta;
}

// ---------------------------------------------------------------- improvement plan

export type EvidenceState =
  | 'unknown'
  | 'reported'
  | 'ai_observed'
  | 'user_reported'
  | 'verified_available'
  | 'verified_unavailable'
  | 'conflicting'
  | 'stale'
  | 'not_applicable';

export interface VenueFeatureState {
  featureId: string;
  state: EvidenceState;
  value?: number | boolean | string | null;
  unit?: string | null;
  validUntil?: string | null;
}

export interface ImprovementRequest {
  venueId: string;
  features: VenueFeatureState[];
  /** Latest pending AI observations/requests for this venue (optional). */
  observations?: Observation[];
  requests?: FollowUpRequest[];
  now?: string; // ISO, for tests
}

export type ImprovementPriority = 'critical_barrier' | 'critical_gap' | 'evidence_gap' | 'preference';

export interface ImprovementItem {
  id: string; // deterministic: venueId:featureId
  venueId: string;
  feature_id: string;
  /** Stable code for logic and tests, e.g. "no evidence", "verification expired". */
  issue: string;
  /** Ready-to-show issue line (fr/ar/en) for the owner checklist screen. */
  issue_text: Localized;
  action: Localized;
  rationale: Localized;
  priority: ImprovementPriority;
  status: 'open';
  evidence_request: unknown;
  /** Ready-to-show evidence line (fr/ar/en), e.g. "Mesure au mètre ruban en cm, avec photo, datée". */
  evidence_text: Localized | null;
  guideline_ref: { id: string; source: string; section: string | null; status: string } | null;
}

export interface ImprovementResponse {
  venueId: string;
  items: ImprovementItem[];
  notes: Localized[];
  meta: AiMeta;
}
