// Copies the shared registry files into functions/shared/ so they ship with a
// Firebase deploy (only the functions/ folder is uploaded). Run before build/deploy:
//   npm run sync:contracts
// Suggested firebase.json:  "functions": { "predeploy": ["npm --prefix \"$RESOURCE_DIR\" run build"] }
import { copyFileSync, mkdirSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const functionsDir = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const repo = resolve(functionsDir, '..');
const files = {
  'features.json': 'contracts/features.json',
  'areas.json': 'contracts/areas.json',
  'guidelines.json': 'docs/sources/guidelines.json',
  // Interim venue data for findMatches (VENUE_SOURCE=fixtures) until the M6 seed loader lands.
  'venues.json': 'app/assets/fixtures/venues.json',
};
mkdirSync(resolve(functionsDir, 'shared'), { recursive: true });
for (const [name, src] of Object.entries(files)) {
  copyFileSync(resolve(repo, src), resolve(functionsDir, 'shared', name));
  console.log(`shared/${name} <- ${src}`);
}
