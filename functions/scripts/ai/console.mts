// Local AI test console: runs the REAL AI module from this repo in your browser.
//   cd functions && npm run ai:console      -> http://localhost:8787
// Binds to 127.0.0.1 only. The Gemini key stays in functions/.secret.local on this machine.
// Each "live" run is one API call (two on a retry); "offline" and "mock" cost nothing.
import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import './env.mjs';
import { createAi, toErrorEnvelope } from '../../src/ai/index.js';
import { GeminiProvider, OfflineProvider, readConfig } from '../../src/ai/provider.js';
import { MockProvider } from '../../src/ai/mock.js';
import { loadRegistry } from '../../src/ai/registry.js';
import { loadRecordings } from '../../src/ai/recordings.js';
import { loadFixtureVenues, previewMatches } from './match-preview.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const repo = resolve(here, '../../..');
const PORT = Number(process.env.AI_CONSOLE_PORT ?? 8787);
const reg = loadRegistry();
const cfg = readConfig();
let liveCalls = 0;

type Mode = 'live' | 'offline' | 'mock';
function aiFor(mode: Mode) {
  if (mode === 'live') {
    if (!cfg.apiKey) throw Object.assign(new Error('GEMINI_API_KEY is not set in functions/.secret.local'), { status: 400 });
    const p = new GeminiProvider({ ...cfg, provider: 'gemini' });
    const counted = { name: p.name, model: p.model, generateJson: (r: any) => { liveCalls++; return p.generateJson(r); } };
    return createAi({ provider: counted, registry: reg });
  }
  return createAi({ provider: mode === 'offline' ? new OfflineProvider() : new MockProvider(reg), registry: reg });
}

function body(req: IncomingMessage): Promise<any> {
  return new Promise((ok, fail) => {
    const chunks: Buffer[] = [];
    let size = 0;
    req.on('data', (c: Buffer) => { size += c.length; if (size > 12e6) { fail(new Error('Request too large')); req.destroy(); } else chunks.push(c); });
    req.on('end', () => { try { ok(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}')); } catch { fail(new Error('Invalid JSON')); } });
    req.on('error', fail);
  });
}

function send(res: ServerResponse, status: number, data: unknown, type = 'application/json') {
  res.writeHead(status, { 'content-type': type, 'cache-control': 'no-store' });
  res.end(type === 'application/json' ? JSON.stringify(data) : (data as string | Buffer));
}

const devImagesDir = resolve(repo, 'data/dev_images');

const server = createServer(async (req, res) => {
  const url = new URL(req.url ?? '/', 'http://localhost');
  try {
    if (req.method === 'GET' && url.pathname === '/') {
      return send(res, 200, readFileSync(resolve(here, 'console.html')), 'text/html; charset=utf-8');
    }
    if (req.method === 'GET' && url.pathname === '/api/status') {
      return send(res, 200, {
        model: cfg.model,
        keySet: !!cfg.apiKey,
        liveCalls,
        registryVersion: reg.version,
        features: reg.features.map((f) => ({ id: f.id, label: f.labels, type: f.type, unit: f.unit, preferenceOnly: !!f.preferenceOnly })),
        areas: reg.areas.map((a) => ({ id: a.id, label: a.labels.fr })),
        recordings: loadRecordings().map((r) => ({ kind: r.kind, input: r.input, recordedAt: r.recordedAt, model: r.model })),
        devImages: existsSync(devImagesDir) ? readdirSync(devImagesDir).filter((f) => /\.(jpe?g|png|webp)$/i.test(f)) : [],
      });
    }
    if (req.method === 'GET' && url.pathname.startsWith('/dev-images/')) {
      const name = url.pathname.slice('/dev-images/'.length);
      if (!/^[\w.-]+$/.test(name)) return send(res, 400, { message: 'bad name' });
      const p = resolve(devImagesDir, name);
      if (!existsSync(p)) return send(res, 404, { message: 'not found' });
      const ext = extname(p).toLowerCase();
      return send(res, 200, readFileSync(p), ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg');
    }
    if (req.method === 'POST' && url.pathname === '/api/match') {
      // No AI call: applies the confirmed filters to the app's fixture venues.
      const data = await body(req);
      const { venues, source } = loadFixtureVenues(repo);
      return send(res, 200, { source, total: venues.length, matches: previewMatches(data.filters, venues) });
    }
    if (req.method === 'POST' && url.pathname.startsWith('/api/')) {
      const data = await body(req);
      const mode: Mode = ['live', 'offline', 'mock'].includes(data.mode) ? data.mode : 'offline';
      const ai = aiFor(mode);
      const record = mode === 'live' && data.record === true;
      if (record) process.env.AI_RECORD = '1';
      try {
        if (url.pathname === '/api/inspect') return send(res, 200, await ai.inspectContribution(data.request));
        if (url.pathname === '/api/search') return send(res, 200, await ai.parseSearch(data.request));
        if (url.pathname === '/api/plan') return send(res, 200, ai.improvementPlan(data.request));
      } finally {
        if (record) delete process.env.AI_RECORD;
      }
    }
    send(res, 404, { message: 'Not found' });
  } catch (e: any) {
    const env = toErrorEnvelope(e);
    send(res, e?.status ?? 400, { ...env, message: e?.message ?? env.message });
  }
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`Nqder AI console: http://localhost:${PORT}`);
  console.log(`model ${cfg.model} · key ${cfg.apiKey ? 'set' : 'MISSING (live mode disabled)'} · Ctrl+C to stop`);
});
