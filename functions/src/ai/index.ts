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
import { GeminiProvider, readConfig, type AiConfig, type LlmProvider } from './provider.js';
import { MockProvider } from './mock.js';
import { inspectContribution } from './inspectContribution.js';
import { parseSearch } from './parseSearch.js';
import { improvementPlan } from './improvementPlan.js';
import type { ImprovementRequest, InspectRequest, SearchRequest } from './types.js';

export * from './types.js';
export { AiError } from './provider.js';
export { loadRegistry } from './registry.js';

export function createProvider(cfg: AiConfig = readConfig(), reg: Registry = loadRegistry()): LlmProvider {
  return cfg.provider === 'gemini' ? new GeminiProvider(cfg) : new MockProvider(reg);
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
