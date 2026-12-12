// Loads local settings for CLI runs, the same files the Firebase emulator reads
// (Node >= 20.12 built-in loader, which never overrides a variable already set,
// so the first file wins):
//   .secret.local  GEMINI_API_KEY (never committed, never deployed)
//   .env.local     local overrides, e.g. AI_PROVIDER=mock (never deployed)
//   .env           plain settings, uploaded by Firebase at deploy: no key here
import { existsSync, readFileSync } from 'node:fs';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { ImageInput } from '../../src/ai/types.js';

const functionsDir = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
for (const name of ['.secret.local', '.env.local', '.env']) {
  const p = resolve(functionsDir, name);
  if (existsSync(p)) process.loadEnvFile(p);
}

export function readImage(path: string): ImageInput {
  const ext = extname(path).toLowerCase();
  const mimeType = ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg';
  return { mimeType, base64: readFileSync(path).toString('base64') };
}

export function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}
