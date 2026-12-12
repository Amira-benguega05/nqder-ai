// Roles live in the `role` custom claim, set only by the server
// (scripts/demo-accounts.mts for the demo). The app can read it but never change it.
// A signed-in user without a claim (e.g. an anonymous guest) is a citizen.
import type { CallableRequest } from 'firebase-functions/v2/https';
import { appError } from './errors.js';

export type Role = 'citizen' | 'owner' | 'moderator';

export interface Caller {
  uid: string;
  role: Role;
}

export function requireCaller(req: CallableRequest, message = 'Sign in first'): Caller {
  if (!req.auth) throw appError('UNAUTHENTICATED', message);
  const claim = req.auth.token.role;
  const role: Role = claim === 'owner' || claim === 'moderator' ? claim : 'citizen';
  return { uid: req.auth.uid, role };
}

export function requireModerator(req: CallableRequest): Caller {
  const c = requireCaller(req);
  if (c.role !== 'moderator') throw appError('PERMISSION_DENIED', 'Moderator role required');
  return c;
}
