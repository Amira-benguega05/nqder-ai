// Public entry point of the AI module for M2's backend.
//
//   import { createAi } from './ai/index.js';
//   const ai = createAi();                       // reads AI_PROVIDER / GEMINI_API_KEY / AI_MODEL
//   await ai.inspectContribution({ venueId, section, reviewText, image });
//   await ai.parseSearch({ query, profile });
//   ai.improvementPlan({ venueId, features, observations, requests });
//
// Results are proposals: the backend stores observations as "pending" and
// only a moderator can change verified state.
import { loadRegistry, type Registry } from './registry.js';
import { GeminiProvider, OfflineProvider, readConfig, type AiConfig, type LlmProvider } from './provider.js';
import { MockProvider } from './mock.js';
import { inspectContribution } from './inspectContribution.js';
import { parseSearch } from './parseSearch.js';
import { improvementPlan } from './improvementPlan.js';
import type { ImprovementRequest, InspectRequest, SearchRequest } from './types.js';

export * from './types.js';
import { AiError } from './provider.js';
export { AiError };
export { loadRegistry } from './registry.js';

/**
 * Error envelope (spec V3 p.13): { code, message, retryable }, with the same
 * codes as the backend's src/common/errors.ts (toHttpsError), for code that
 * runs without Firebase (local console, scripts). Callables use withEnvelope.
 * Only invalid input throws from the AI services; provider outages come back
 * as results with meta.mode = "recorded" | "fallback".
 */
export type AiEnvelopeCode = 'INVALID_ARGUMENT' | 'AI_INVALID_OUTPUT' | 'AI_UNAVAILABLE' | 'INTERNAL';
export function toErrorEnvelope(e: unknown): { code: AiEnvelopeCode; message: string; retryable: boolean } {
  if (e instanceof AiError) {
    if (e.code === 'invalid_output' && !e.retryable) return { code: 'INVALID_ARGUMENT', message: e.message, retryable: false };
    if (e.code === 'invalid_output') return { code: 'AI_INVALID_OUTPUT', message: e.message, retryable: true };
    if (e.code === 'config') return { code: 'AI_UNAVAILABLE', message: 'AI service is not configured', retryable: true };
    return { code: 'AI_UNAVAILABLE', message: e.message, retryable: true };
  }
  return { code: 'INTERNAL', message: 'Unexpected server error', retryable: true };
}

export function createProvider(cfg: AiConfig = readConfig(), reg: Registry = loadRegistry()): LlmProvider {
  if (cfg.provider === 'gemini') return new GeminiProvider(cfg);
  if (cfg.provider === 'offline') return new OfflineProvider();
  return new MockProvider(reg);
}

export function createAi(opts: { provider?: LlmProvider; registry?: Registry } = {}) {
  const reg = opts.registry ?? loadRegistry();
  const provider = opts.provider ?? createProvider(readConfig(), reg);
  return {
    provider,
    registry: reg,
    inspectContribution: (req: InspectRequest) => inspectContribution(req, provider, reg),
    parseSearch: (req: SearchRequest) => parseSearch(req, provider, reg),
    improvementPlan: (req: ImprovementRequest) => improvementPlan(req, reg),
  };
}
