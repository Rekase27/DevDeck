import { build } from 'esbuild';
import { mkdir, stat } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const outfile = resolve(root, 'dist/devdeck-bridge.js');

await mkdir(dirname(outfile), { recursive: true });

await build({
  entryPoints: [resolve(root, 'src/bridge.ts')],
  bundle: true,
  format: 'iife',
  target: ['es2020'],
  platform: 'browser',
  minify: true,
  sourcemap: false,
  legalComments: 'none',
  outfile,
  banner: {
    js: '/* DevDeck Shared Web Bridge v1.0.0 */',
  },
});

const info = await stat(outfile);
console.log(`Built ${outfile} (${(info.size / 1024).toFixed(2)} KB)`);
