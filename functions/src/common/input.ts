// Input checks shared by every callable. Each throws the error envelope.
import { appError } from './errors.js';

export const ID_RE = /^[A-Za-z0-9_-]{1,128}$/;
// Storage file name: an id plus an optional image extension (abc123 or abc123.jpg). No other dots, so no "../".
const MEDIA_ID_RE = /^[A-Za-z0-9_-]{1,128}(\.(jpg|jpeg|png|webp|heic))?$/i;

export function obj(data: unknown, field = 'Request body'): Record<string, unknown> {
  if (!data || typeof data !== 'object' || Array.isArray(data)) throw appError('INVALID_ARGUMENT', `${field} must be an object`);
  return data as Record<string, unknown>;
}

export function id(v: unknown, field: string): string {
  if (typeof v !== 'string' || !ID_RE.test(v)) throw appError('INVALID_ARGUMENT', `${field} must be an id ([A-Za-z0-9_-], max 128)`);
  return v;
}

export function optId(v: unknown, field: string): string | null {
  return v === undefined || v === null || v === '' ? null : id(v, field);
}

export function mediaIdOf(v: unknown): string {
  if (typeof v !== 'string' || !MEDIA_ID_RE.test(v)) {
    throw appError('INVALID_ARGUMENT', 'mediaId must be an id with an optional image extension (e.g. abc123.jpg)');
  }
  return v;
}

export function optString(v: unknown, field: string, max = 4000): string | null {
  if (v === undefined || v === null || v === '') return null;
  if (typeof v !== 'string') throw appError('INVALID_ARGUMENT', `${field} must be a string`);
  if (v.length > max) throw appError('INVALID_ARGUMENT', `${field} longer than ${max} characters`);
  return v;
}

/** ISO date or date-time string, returned as given. */
export function optDate(v: unknown, field: string): string | null {
  if (v === undefined || v === null || v === '') return null;
  if (typeof v !== 'string' || Number.isNaN(new Date(v).getTime())) throw appError('INVALID_ARGUMENT', `${field} must be an ISO date`);
  return v;
}
