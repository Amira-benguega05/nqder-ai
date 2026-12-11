// Loads functions/.env for local CLI runs (Node >= 20.12 built-in loader).
import { existsSync, readFileSync } from 'node:fs';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { ImageInput } from '../../src/ai/types.js';

const envPath = resolve(dirname(fileURLToPath(import.meta.url)), '../../.env');
if (existsSync(envPath)) process.loadEnvFile(envPath);

export function readImage(path: string): ImageInput {
  const ext = extname(path).toLowerCase();
  const mimeType = ext === '.png' ? 'image/png' : ext === '.webp' ? 'image/webp' : 'image/jpeg';
  return { mimeType, base64: readFileSync(path).toString('base64') };
}

export function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}
