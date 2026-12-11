// One error envelope for every callable (spec V3 p.13): { code, message, retryable }.
// Thrown as HttpsError(firebaseCode, message, envelope) so the Flutter app reads
// the envelope from FirebaseFunctionsException.details. No stack traces reach the client.
import { HttpsError, type FunctionsErrorCode } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions';
import { AiError } from '../ai/index.js';

export type AppErrorCode =
  | 'UNAUTHENTICATED'
  | 'PERMISSION_DENIED'
  | 'INVALID_ARGUMENT'
  | 'INVALID_FEATURE_ID'
  | 'NOT_FOUND'
  | 'CONFLICT'
  | 'AI_UNAVAILABLE'
  | 'AI_INVALID_OUTPUT'
  | 'INTERNAL';

export interface ErrorEnvelope {
  code: AppErrorCode;
  message: string;
  retryable: boolean;
}

const FIREBASE_CODE: Record<AppErrorCode, FunctionsErrorCode> = {
  UNAUTHENTICATED: 'unauthenticated',
  PERMISSION_DENIED: 'permission-denied',
  INVALID_ARGUMENT: 'invalid-argument',
  INVALID_FEATURE_ID: 'invalid-argument',
  NOT_FOUND: 'not-found',
  CONFLICT: 'already-exists',
  AI_UNAVAILABLE: 'unavailable',
  AI_INVALID_OUTPUT: 'internal',
  INTERNAL: 'internal',
};

const RETRYABLE: Record<AppErrorCode, boolean> = {
  UNAUTHENTICATED: false,
  PERMISSION_DENIED: false,
  INVALID_ARGUMENT: false,
  INVALID_FEATURE_ID: false,
  NOT_FOUND: false,
  CONFLICT: false,
  AI_UNAVAILABLE: true,
  AI_INVALID_OUTPUT: true,
  INTERNAL: true,
};

export function appError(code: AppErrorCode, message: string): HttpsError {
  const envelope: ErrorEnvelope = { code, message, retryable: RETRYABLE[code] };
  return new HttpsError(FIREBASE_CODE[code], message, envelope);
}

/** Converts anything thrown inside a callable into the envelope. */
export function toHttpsError(e: unknown): HttpsError {
  if (e instanceof HttpsError) return e;
  if (e instanceof AiError) {
    // The AI services only throw for bad input; provider outages come back as
    // results with meta.mode = "recorded" | "fallback".
    if (e.code === 'invalid_output' && !e.retryable) return appError('INVALID_ARGUMENT', e.message);
    if (e.code === 'invalid_output') return appError('AI_INVALID_OUTPUT', e.message);
    if (e.code === 'config') {
      logger.error('AI configuration error', { message: e.message });
      return appError('AI_UNAVAILABLE', 'AI service is not configured');
    }
    return appError('AI_UNAVAILABLE', e.message);
  }
  logger.error('Unhandled error in callable', e);
  return appError('INTERNAL', 'Unexpected server error');
}

/** Wraps a callable handler so every failure leaves as the envelope. */
export function withEnvelope<A extends unknown[], R>(fn: (...args: A) => Promise<R>) {
  return async (...args: A): Promise<R> => {
    try {
      return await fn(...args);
    } catch (e) {
      throw toHttpsError(e);
    }
  };
}
