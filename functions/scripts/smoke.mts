// End-to-end demo story against the running emulators (firebase emulators:start).
//
//   npm run smoke      (re-seeds, resets demo accounts, then runs the story)
//
// Citizen search -> owner AI inspection -> owner submits 82 cm -> independent
// moderator approves -> profile A (>= 75 cm) matches, profile B (>= 90 cm) does not.
// Also checks the role rules on the way. Prints PASS/FAIL per step; exit 1 on any failure.
import { randomUUID } from 'node:crypto';

const PROJECT = process.env.GCLOUD_PROJECT ?? 'nqder-ai';
const FN = `http://${process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001'}/${PROJECT}/europe-west1`;
const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '127.0.0.1:9099'}/identitytoolkit.googleapis.com/v1`;
const FIRESTORE = `http://${process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080'}/v1/projects/${PROJECT}/databases/(default)/documents`;
const STORAGE = `http://${process.env.FIREBASE_STORAGE_EMULATOR_HOST ?? '127.0.0.1:9199'}/v0/b/${PROJECT}.firebasestorage.app/o`;
const PASSWORD = process.env.DEMO_PASSWORD || 'nqder-demo-2026';
const VENUE = 'ven_cafe_atlas';

let failures = 0;
const check = (name: string, ok: boolean, detail = '') => {
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  (${detail})` : ''}`);
};

async function signIn(email: string): Promise<string> {
  const r = await fetch(`${AUTH}/accounts:signInWithPassword?key=fake`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: PASSWORD, returnSecureToken: true }),
  });
  const j = await r.json() as { idToken?: string };
  if (!j.idToken) throw new Error(`Cannot sign in ${email}: run npm run demo:accounts`);
  return j.idToken;
}

type CallResult = { result?: any; error?: { details?: { code: string } } };
async function call(name: string, data: unknown, token?: string): Promise<CallResult> {
  const r = await fetch(`${FN}/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ data }),
  });
  return r.json() as Promise<CallResult>;
}
const errCode = (r: CallResult) => r.error?.details?.code ?? (r.error ? 'UNKNOWN' : 'OK');

const profile = (door: number) => ({
  category: 'cafe', area_id: 'didouche',
  essential: [{ feature_id: 'step_free_entrance', value: true }, { feature_id: 'door_clearance', value: door }],
  preferred: [{ feature_id: 'quiet_hours', value: 'quiet' }],
});
const atlasState = async (door: number) =>
  ((await call('findMatches', profile(door))).result?.results ?? []).find((m: any) => m.venue.id === VENUE)?.state;

const owner = await signIn('owner@nqder.test');
const moderator = await signIn('moderator@nqder.test');
const citizen = await signIn('citizen@nqder.test');

// 0:00 citizen search
check('before: profile A (75 cm) needs confirmation', (await atlasState(75)) === 'needs_confirmation');
check('before: profile B (90 cm) needs confirmation', (await atlasState(90)) === 'needs_confirmation');

// 0:45 owner AI inspection
const insp = await call('inspectContribution', {
  venueId: VENUE, section: 'entrance', reviewText: 'Kayen ramp f lmedkhal, bessah lbab dayeq.', idempotencyKey: randomUUID(),
}, owner);
const doorRequest = insp.result?.requests?.find((r: any) => r.feature_id === 'door_clearance' && r.kind === 'measurement');
check('owner inspection returns pending observations with ids', Array.isArray(insp.result?.observations) && insp.result.observations.every((o: any) => o.id && o.status === 'pending'), `mode=${insp.result?.meta?.mode}`);
check('AI asks for a door tape measurement', !!doorRequest?.id);
const ramp = insp.result?.observations?.find((o: any) => o.feature_id === 'ramp');
check('citizen cannot withdraw the owner\'s finding', errCode(await call('withdrawObservations', { observationIds: [ramp?.id] }, citizen)) === 'PERMISSION_DENIED');
check('owner withdraws a finding marked "Incorrect"', (await call('withdrawObservations', { observationIds: [ramp?.id], reason: 'marked incorrect' }, owner)).result?.status === 'withdrawn');
check('withdrawn finding cannot be withdrawn again', errCode(await call('withdrawObservations', { observationIds: [ramp?.id] }, owner)) === 'CONFLICT');

const doorItem = async () => (await call('getImprovementPlan', { venueId: VENUE }, owner)).result?.items?.find((i: any) => i.feature_id === 'door_clearance');
check('owner checklist has the door item, status open', (await doorItem())?.status === 'open');
check('citizen cannot see the owner checklist', errCode(await call('getImprovementPlan', { venueId: VENUE }, citizen)) === 'PERMISSION_DENIED');

const ownUser = await fetch(`${FIRESTORE}/users/demo_owner`, { headers: { Authorization: `Bearer ${owner}` } });
const ownDoc = await ownUser.json() as any;
check('owner reads own users doc and finds the venue it owns', JSON.stringify(ownDoc.fields?.owns ?? '').includes(VENUE));
check('owner cannot read another user\'s doc', (await fetch(`${FIRESTORE}/users/demo_citizen`, { headers: { Authorization: `Bearer ${owner}` } })).status === 403);

check('owner cannot inspect a venue they do not own', errCode(await call('inspectContribution', { venueId: 'ven_le_jardin', section: 'entrance', reviewText: 'ok' }, owner)) === 'PERMISSION_DENIED');

// 1:30 owner submits 82 cm, moderator approves
const tape = await fetch(`${STORAGE}?name=${encodeURIComponent('media/demo_owner/tape_82.jpg')}`, {
  method: 'POST', headers: { Authorization: `Bearer ${owner}`, 'Content-Type': 'image/jpeg' }, body: new Uint8Array([0xff, 0xd8, 0xff, 0xd9]),
});
check('owner uploads a photo of the tape', tape.ok, `HTTP ${tape.status}`);
const key = randomUUID();
const measurement = { mediaId: 'tape_82.jpg', venueId: VENUE, featureId: 'door_clearance', value: 82, unit: 'cm', method: 'tape_measure', measuredAt: new Date().toISOString().slice(0, 10), requestId: doorRequest?.id, idempotencyKey: key };
const sub = await call('submitMeasurement', measurement, owner);
const obsId = sub.result?.observationId;
check('owner submits 82 cm -> pending observation', sub.result?.status === 'pending' && !!obsId, errCode(sub));
check('same idempotencyKey does not create a second observation', (await call('submitMeasurement', measurement, owner)).result?.observationId === obsId);
check('submitting is not verifying: still needs confirmation', (await atlasState(75)) === 'needs_confirmation');
check('checklist door item is now resubmitted', (await doorItem())?.status === 'resubmitted');
check('measurement with a photo that was never uploaded is refused', errCode(await call('submitMeasurement', { ...measurement, mediaId: 'missing.jpg', idempotencyKey: randomUUID() }, owner)) === 'NOT_FOUND');

check('owner cannot approve their own evidence', errCode(await call('moderateObservation', { observationId: obsId, decision: 'approve', reason: 'mine' }, owner)) === 'PERMISSION_DENIED');
check('citizen cannot list pending evidence', errCode(await call('listPendingEvidence', {}, citizen)) === 'PERMISSION_DENIED');
check('guest cannot moderate', errCode(await call('moderateObservation', { observationId: obsId, decision: 'approve', reason: 'x' })) === 'UNAUTHENTICATED');

const pending = await call('listPendingEvidence', { venueId: VENUE }, moderator);
check('moderator sees the 82 cm measurement with its tape photo', !!pending.result?.items?.some((o: any) => o.id === obsId && o.value === 82 && o.photoPath === 'media/demo_owner/tape_82.jpg'));
check('withdrawn finding is not in the pending list', !pending.result?.items?.some((o: any) => o.id === ramp?.id));

const approve = await call('moderateObservation', { observationId: obsId, decision: 'approve', reason: 'Tape measurement photo checked; independent demo moderator' }, moderator);
check('moderator approves -> door verified 82 cm with expiry', approve.result?.feature?.state === 'verified_available' && approve.result?.feature?.value === 82 && !!approve.result?.feature?.validUntil, errCode(approve));
check('approved evidence cannot be approved twice', errCode(await call('moderateObservation', { observationId: obsId, decision: 'approve', reason: 'again' }, moderator)) === 'CONFLICT');

// 2:15 matching changed
check('after: profile A (75 cm) matches', (await atlasState(75)) === 'matches');
check('after: profile B (90 cm) is incompatible', (await atlasState(90)) === 'incompatible');
check('approval supersedes the older AI "narrow door" finding', (approve.result?.superseded ?? []).length >= 1);
check('after: door item leaves the owner checklist', !(await doorItem()));

// Conflicts: a credible contradiction suspends the verified value until a moderator decides
const contra = (v: number) => ({ venueId: VENUE, featureId: 'door_clearance', value: v, unit: 'cm', method: 'tape_measure', measuredAt: new Date().toISOString().slice(0, 10), idempotencyKey: randomUUID() });
const near = await call('submitMeasurement', contra(81), citizen);
check('citizen measures 81 cm (within tolerance) -> no conflict', near.result?.conflict === false);
await call('moderateObservation', { observationId: near.result?.observationId, decision: 'reject', reason: 'smoke cleanup' }, moderator);
const c1 = await call('submitMeasurement', contra(70), citizen);
check('citizen measures 70 cm -> door becomes conflicting', c1.result?.conflict === true, errCode(c1));
check('conflict: profile A now needs confirmation', (await atlasState(75)) === 'needs_confirmation');
check('conflict: owner checklist shows the door again', !!(await doorItem()));
const rj = await call('moderateObservation', { observationId: c1.result?.observationId, decision: 'reject', reason: 'Tape photo shows the door half open' }, moderator);
check('moderator rejects it -> verified 82 cm restored', (rj.result?.restored ?? []).includes('door_clearance'), errCode(rj));
check('restored: profile A matches again', (await atlasState(75)) === 'matches');
const c2 = await call('submitMeasurement', contra(70), citizen);
check('second contradiction -> conflicting again', c2.result?.conflict === true);
const wd = await call('withdrawObservations', { observationIds: [c2.result?.observationId], reason: 'measured the wrong door' }, citizen);
check('submitter withdraws it -> verified state restored', (wd.result?.restored ?? []).includes('door_clearance') && (await atlasState(75)) === 'matches', errCode(wd));

// BE-06: reviews and recognition
const venueDoc = async () => (await (await fetch(`${FIRESTORE}/venues/${VENUE}`)).json() as any).fields;
const starCount = async () => Number((await venueDoc()).publicSummary.mapValue.fields.rating.mapValue.fields.count.integerValue);
check('public venue doc does not expose ownerId', !('ownerId' in (await venueDoc())));
const starsBefore = await starCount();
const rev = await call('submitReview', { venueId: VENUE, rating: 5, text: 'Personnel patient, entrée sans marche.', visitDate: new Date().toISOString().slice(0, 10), idempotencyKey: randomUUID() }, citizen);
check('citizen review saved as pending', rev.result?.moderationState === 'pending', errCode(rev));
check('owner cannot review their own venue', errCode(await call('submitReview', { venueId: VENUE, rating: 5, text: 'best', visitDate: '2026-12-01' }, owner)) === 'PERMISSION_DENIED');
check('pending review does not change the stars', (await starCount()) === starsBefore);
check('moderator sees the review in the pending list', !!(await call('listPendingEvidence', { venueId: VENUE }, moderator)).result?.reviews?.some((r: any) => r.id === rev.result?.reviewId));
check('citizen cannot publish a review', errCode(await call('moderateReview', { reviewId: rev.result?.reviewId, decision: 'publish', reason: 'x' }, citizen)) === 'PERMISSION_DENIED');
const pub = await call('moderateReview', { reviewId: rev.result?.reviewId, decision: 'publish', reason: 'Experience review, no personal data' }, moderator);
check('moderator publishes -> star count +1', pub.result?.moderationState === 'published' && (await starCount()) === starsBefore + 1, errCode(pub));

const scope = ['step_free_entrance', 'door_clearance'];
check('owner cannot issue recognition', errCode(await call('issueRecognition', { venueId: VENUE, scope, reason: 'x' }, owner)) === 'PERMISSION_DENIED');
check('recognition refused when a check is not verified', errCode(await call('issueRecognition', { venueId: VENUE, scope: [...scope, 'accessible_wc'], reason: 'x' }, moderator)) === 'CONFLICT');
const rec = await call('issueRecognition', { venueId: VENUE, scope, reason: 'Entrance and door width verified' }, moderator);
check('moderator issues scoped recognition with criteria version and expiry', rec.result?.status === 'active' && !!rec.result?.expiresAt && !!rec.result?.criteriaVersion, errCode(rec));
check('recognition shows on the public venue doc', !!(await venueDoc()).recognition?.mapValue);
check('moderator revokes it', (await call('revokeRecognition', { recognitionId: rec.result?.recognitionId, reason: 'demo reset' }, moderator)).result?.status === 'revoked');
check('revoked recognition leaves the venue doc', !(await venueDoc()).recognition?.mapValue);

console.log(failures ? `\n${failures} step(s) FAILED` : '\nPASS: the full demo story works on the emulators');
process.exit(failures ? 1 : 0);
