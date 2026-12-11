// Recorded inference (spec V3 p.14 + work plan p.8 "fallback hierarchy"):
// when live AI is unavailable, replay a REAL earlier model answer for the same
// input, clearly labelled mode "recorded" with its recording date. Never shown
// as live. Only the raw model output is stored; it goes through the same
// server validation as a live answer. Photos are stored as a SHA-256 hash only.
//
// Record:  AI_RECORD=1 AI_PROVIDER=gemini npm run ai:inspect -- ...   (one live call)
// Replay:  automatic when a live call fails, or force with AI_PROVIDER=offline.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { normalize } from './registry.js';

export interface Recording {
  kind: 'inspect' | 'search';
  key: string; // exact input (text + image hash)
  looseKey: string; // same text, any photo bytes (apps may re-encode the photo)
  input: Record<string, unknown>;
  output: unknown; // raw model output, re-validated on replay
  model: string | null;
  promptVersion: string;
  recordedAt: string;
}

const sha = (s: string) => createHash('sha256').update(s).digest('hex');

export function inspectKeys(section: string, reviewText: string | null | undefined, imageBase64: string | null | undefined) {
  const review = normalize(reviewText ?? '');
  const imageSha256 = imageBase64 ? sha(imageBase64) : null;
  return {
    key: sha(`inspect|${section}|${review}|${imageSha256 ?? '-'}`),
    looseKey: sha(`inspect|${section}|${review}|${imageSha256 ? 'photo' : '-'}`),
    imageSha256,
  };
}

export function searchKeys(query: string, profile: unknown[] = []) {
  const key = sha(`search|${normalize(query)}|${JSON.stringify(profile)}`);
  return { key, looseKey: sha(`search|${normalize(query)}`) };
}

function storePath(): string {
  // An explicit path always wins, even if the file does not exist yet.
  if (process.env.NQDER_RECORDINGS) return resolve(process.env.NQDER_RECORDINGS);
  const cwd = process.cwd();
  const fromFunctions = resolve(cwd, 'recordings/recordings.json'); // npm scripts, emulator, deploy
  const fromRepoRoot = resolve(cwd, 'functions/recordings/recordings.json');
  if (existsSync(fromFunctions)) return fromFunctions;
  if (existsSync(fromRepoRoot)) return fromRepoRoot;
  return existsSync(resolve(cwd, 'functions')) ? fromRepoRoot : fromFunctions;
}

let cache: Recording[] | null = null;

export function loadRecordings(): Recording[] {
  if (cache) return cache;
  const p = storePath();
  cache = existsSync(p) ? (JSON.parse(readFileSync(p, 'utf8')).recordings ?? []) : [];
  return cache!;
}

export function findRecording(key: string, looseKey: string): { rec: Recording; match: 'exact' | 'same_text' } | null {
  const all = loadRecordings();
  const exact = all.find((r) => r.key === key);
  if (exact) return { rec: exact, match: 'exact' };
  const loose = [...all].reverse().find((r) => r.looseKey === looseKey);
  return loose ? { rec: loose, match: 'same_text' } : null;
}

export function saveRecording(rec: Recording): string {
  const p = storePath();
  const all = loadRecordings().filter((r) => r.key !== rec.key);
  all.push(rec);
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, JSON.stringify({
    note: 'Real Gemini outputs replayed only when live AI is unavailable, always labelled "recorded". Photos stored as SHA-256 only.',
    recordings: all,
  }, null, 2) + '\n');
  cache = all;
  return p;
}

/** Tests only: forget the in-memory copy so a new NQDER_RECORDINGS path is read. */
export function resetRecordingsCache() {
  cache = null;
}

export const recordingEnabled = () => process.env.AI_RECORD === '1';
