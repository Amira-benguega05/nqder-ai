// One small interface between our services and any LLM provider.
// Live provider: Google Gemini (free tier via AI Studio), called over REST so
// there is no SDK version to pin. The key is read from server env only.
import type { ImageInput } from './types.js';

export class AiError extends Error {
  constructor(
    public code: 'config' | 'timeout' | 'provider' | 'rate_limited' | 'invalid_output' | 'blocked',
    message: string,
    public retryable = true,
    /** For rate limits: how long the provider asked us to wait. */
    public retryAfterMs: number | null = null,
  ) {
    super(message);
  }
}

/** Gemini-style response schema (OpenAPI subset: type, properties, required, enum, items, nullable). */
export type ModelSchema = Record<string, unknown>;

export interface GenerateRequest {
  system: string;
  text: string;
  image?: ImageInput | null;
  schema: ModelSchema;
}

export interface LlmProvider {
  name: string;
  model: string | null;
  generateJson(req: GenerateRequest): Promise<unknown>;
}

export interface AiConfig {
  provider: 'gemini' | 'mock' | 'offline';
  apiKey: string | null;
  model: string;
  timeoutMs: number;
}

export function readConfig(env: NodeJS.ProcessEnv = process.env): AiConfig {
  const provider = (env.AI_PROVIDER ?? (env.GEMINI_API_KEY ? 'gemini' : 'mock')) as AiConfig['provider'];
  return {
    provider: provider === 'gemini' || provider === 'offline' ? provider : 'mock',
    apiKey: env.GEMINI_API_KEY || null,
    model: env.AI_MODEL || 'gemini-3.5-flash-lite',
    timeoutMs: Number(env.AI_TIMEOUT_MS) || 20000,
  };
}

export class GeminiProvider implements LlmProvider {
  name = 'gemini';
  constructor(private cfg: AiConfig) {
    if (!cfg.apiKey) throw new AiError('config', 'GEMINI_API_KEY is not set', false);
  }
  get model() {
    return this.cfg.model;
  }

  async generateJson(req: GenerateRequest): Promise<unknown> {
    const parts: unknown[] = [{ text: req.text }];
    if (req.image) parts.push({ inlineData: { mimeType: req.image.mimeType, data: req.image.base64 } });
    const body = {
      systemInstruction: { parts: [{ text: req.system }] },
      contents: [{ role: 'user', parts }],
      generationConfig: {
        temperature: 0.1,
        responseMimeType: 'application/json',
        responseSchema: req.schema,
      },
    };
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(this.cfg.model)}:generateContent`;
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), this.cfg.timeoutMs);
    let res: Response;
    try {
      res = await fetch(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-goog-api-key': this.cfg.apiKey! },
        body: JSON.stringify(body),
        signal: ctrl.signal,
      });
    } catch (e: any) {
      throw new AiError(e?.name === 'AbortError' ? 'timeout' : 'provider', `Gemini request failed: ${e?.message ?? e}`);
    } finally {
      clearTimeout(timer);
    }
    const raw = await res.text();
    if (!res.ok) {
      // Never echo the key; the body from Google does not contain it.
      if (res.status === 429) {
        // Google sends RetryInfo, e.g. "retryDelay": "17s"
        const m = raw.match(/"retryDelay"\s*:\s*"(\d+(?:\.\d+)?)s"/);
        const after = m ? Math.ceil(Number(m[1]) * 1000) : null;
        throw new AiError('rate_limited', `Gemini rate limit (HTTP 429)${after ? `, retry after ${after} ms` : ''}`, true, after);
      }
      throw new AiError('provider', `Gemini HTTP ${res.status}: ${raw.slice(0, 300)}`, res.status >= 500);
    }
    let data: any;
    try {
      data = JSON.parse(raw);
    } catch {
      throw new AiError('invalid_output', 'Gemini returned non-JSON envelope');
    }
    const cand = data?.candidates?.[0];
    if (!cand) {
      throw new AiError('blocked', `No candidate (promptFeedback: ${JSON.stringify(data?.promptFeedback ?? {})})`, false);
    }
    const text: string | undefined = cand?.content?.parts?.map((p: any) => p.text ?? '').join('');
    if (!text) throw new AiError('invalid_output', `Empty output (finishReason ${cand.finishReason})`);
    try {
      return JSON.parse(text);
    } catch {
      throw new AiError('invalid_output', 'Model output is not valid JSON');
    }
  }
}

/** Demo switch for a bad network: never calls the model, so recordings or the keyword fallback are used. */
export class OfflineProvider implements LlmProvider {
  name = 'offline';
  model = null;
  async generateJson(): Promise<unknown> {
    throw new AiError('provider', 'Offline mode (AI_PROVIDER=offline): live AI disabled', false);
  }
}

export const RATE_LIMIT_WAIT_MS = 2000;
export const RATE_LIMIT_MAX_WAIT_MS = 5000;

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

/**
 * Run a model call; on failure retry once (spec AI-06), then rethrow so the
 * caller falls back. On a rate limit we wait before the retry (2 s, or what the
 * provider asks if that is at most 5 s). If the provider asks for longer, we do
 * not retry: the person gets the fallback at once instead of a frozen screen.
 * After a timeout we do not retry either: a second wait of AI_TIMEOUT_MS could
 * outlast the callable's own deadline (parseSearch: 30 s), and then the person
 * would get an error instead of the recorded or keyword fallback.
 */
export async function withOneRetry<T>(
  fn: () => Promise<T>,
  opts: { wait?: (ms: number) => Promise<void> } = {},
): Promise<{ value: T; attempts: number }> {
  const wait = opts.wait ?? sleep;
  try {
    return { value: await fn(), attempts: 1 };
  } catch (e) {
    if (e instanceof AiError && (!e.retryable || e.code === 'timeout')) throw e;
    if (e instanceof AiError && e.code === 'rate_limited') {
      const ms = e.retryAfterMs ?? RATE_LIMIT_WAIT_MS;
      if (ms > RATE_LIMIT_MAX_WAIT_MS) throw e;
      await wait(ms);
    }
    return { value: await fn(), attempts: 2 };
  }
}
