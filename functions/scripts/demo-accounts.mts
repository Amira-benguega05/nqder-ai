// Creates the three demo accounts on the Auth EMULATOR and sets their role
// claim (owner, independent moderator, citizen). Safe to rerun.
//
//   npm run demo:accounts
//
// Password: DEMO_PASSWORD from the environment, else the emulator-only default
// in functions/.env.example. Refuses to run without the emulators.
// Run `npm run seed` too: it makes demo_owner the owner of Café Atlas.
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { DEMO_ACCOUNTS, DEMO_OWNERS } from '../src/venues/demo.js';

if (!process.env.FIREBASE_AUTH_EMULATOR_HOST || !process.env.FIRESTORE_EMULATOR_HOST) {
  console.error('FIREBASE_AUTH_EMULATOR_HOST and FIRESTORE_EMULATOR_HOST must be set. Refusing: demo accounts are emulator-only.');
  process.exit(1);
}
const password = process.env.DEMO_PASSWORD || 'nqder-demo-2026';

initializeApp({ projectId: process.env.GCLOUD_PROJECT ?? 'nqder-ai' });
const auth = getAuth();
const db = getFirestore();

for (const a of DEMO_ACCOUNTS) {
  try {
    await auth.updateUser(a.uid, { email: a.email, password, displayName: a.displayName });
  } catch {
    await auth.createUser({ uid: a.uid, email: a.email, password, displayName: a.displayName });
  }
  await auth.setCustomUserClaims(a.uid, { role: a.role });
  const owns = Object.entries(DEMO_OWNERS).filter(([, uid]) => uid === a.uid).map(([v]) => v);
  await db.doc(`users/${a.uid}`).set({ role: a.role, locale: 'fr', isDemo: true, owns });
  console.log(`${a.role.padEnd(9)} ${a.email.padEnd(22)} uid=${a.uid}${owns.length ? `  owns ${owns.join(', ')}` : ''}`);
}
console.log('Demo accounts ready (password: DEMO_PASSWORD, see functions/.env.example). Sign in again to get the new role claim.');
