import { copyFile, mkdir, readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const bridgeRoot = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const repoRoot = resolve(bridgeRoot, '../..');
const source = resolve(bridgeRoot, 'dist/devdeck-bridge.js');

const targets = [
  resolve(repoRoot, 'apps/ios/DevDeck/Resources/WebBridge/devdeck-bridge.js'),
  resolve(repoRoot, 'apps/android/app/src/main/assets/web-bridge/devdeck-bridge.js'),
];

const checkOnly = process.argv.includes('--check');

if (!existsSync(source)) {
  console.error(`Missing bundle: ${source}. Run "npm run build" first.`);
  process.exit(1);
}

const sourceBytes = await readFile(source);

if (checkOnly) {
  let failed = false;
  for (const target of targets) {
    if (!existsSync(target)) {
      console.error(`Missing synced asset: ${target}`);
      failed = true;
      continue;
    }
    const targetBytes = await readFile(target);
    if (!sourceBytes.equals(targetBytes)) {
      console.error(`Out-of-sync asset: ${target}. Run "npm run sync-assets".`);
      failed = true;
    }
  }
  if (failed) {
    process.exit(1);
  }
  console.log('All synced web-bridge assets match dist/devdeck-bridge.js.');
} else {
  for (const target of targets) {
    await mkdir(dirname(target), { recursive: true });
    await copyFile(source, target);
    console.log(`Synced -> ${target}`);
  }
}
