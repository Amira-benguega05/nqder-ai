// One small interface between our services and any LLM provider.
// Live provider: Google Gemini (free tier via AI Studio), called over REST so
// there is no SDK version to pin. The key is read from server env only.
import type { ImageInput } from './types.js';

export class AiError extends Error {
  constructor(
    public code: 'config' | 'timeout' | 'provider' | 'rate_limited' | 'invalid_output' | 'blocked',
    message: string,
    public retryable = true,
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
  provider: 'gemini' | 'mock';
  apiKey: string | null;
  model: string;
  timeoutMs: number;
}

export function readConfig(env: NodeJS.ProcessEnv = process.env): AiConfig {
  const provider = (env.AI_PROVIDER ?? (env.GEMINI_API_KEY ? 'gemini' : 'mock')) as AiConfig['provider'];
  return {
    provider: provider === 'gemini' ? 'gemini' : 'mock',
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
      const code = res.status === 429 ? 'rate_limited' : 'provider';
      throw new AiError(code, `Gemini HTTP ${res.status}: ${raw.slice(0, 300)}`, res.status === 429 || res.status >= 500);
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

/** Run a model call; on failure retry once (spec AI-06), then rethrow. */
export async function withOneRetry<T>(fn: () => Promise<T>): Promise<{ value: T; attempts: number }> {
  try {
    return { value: await fn(), attempts: 1 };
  } catch (e) {
    if (e instanceof AiError && !e.retryable) throw e;
    return { value: await fn(), attempts: 2 };
  }
}
