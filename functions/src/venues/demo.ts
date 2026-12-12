// Demo accounts for the emulator (spec: owner, independent moderator, citizen).
// Fixed uids so the seed can set the venue owner without depending on run order.
// Emulator-only test accounts: scripts/demo-accounts.mts refuses to touch a real project.
export const DEMO_ACCOUNTS = [
  { uid: 'demo_owner', email: 'owner@nqder.test', displayName: 'Demo owner (Café Atlas)', role: 'owner' },
  { uid: 'demo_moderator', email: 'moderator@nqder.test', displayName: 'Demo moderator', role: 'moderator' },
  { uid: 'demo_citizen', email: 'citizen@nqder.test', displayName: 'Demo citizen', role: 'citizen' },
] as const;

/** venueId -> owner uid applied by the seed when the seed file names no owner. */
export const DEMO_OWNERS: Record<string, string> = {
  ven_cafe_atlas: 'demo_owner',
};
