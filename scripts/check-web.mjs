import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import assert from 'node:assert/strict';

const root = process.cwd();
const webDir = path.join(root, 'web');

const requiredFiles = [
  'index.html', 'style.css', 'app.js', 'data.js', 'pixelart.js',
  'catart.js', 'save.js', 'sim.js', 'ui.js', 'sw.js', 'site.webmanifest',
  'apple-touch-icon.png', 'icon-192.png', 'icon-512.png',
];

for (const f of requiredFiles) {
  const full = path.join(webDir, f);
  assert(fs.existsSync(full), `Missing web asset: ${f}`);
}

// Syntax-check every JS module in web/
const jsFiles = fs.readdirSync(webDir).filter((f) => f.endsWith('.js'));
for (const f of jsFiles) {
  execFileSync(process.execPath, ['--check', path.join(webDir, f)], { stdio: 'inherit' });
}

// Validate index.html PWA tags and ES module entry
const html = fs.readFileSync(path.join(webDir, 'index.html'), 'utf8');
assert(html.includes('viewport-fit=cover'), 'index.html missing viewport-fit=cover');
assert(html.includes('apple-mobile-web-app-capable'), 'index.html missing apple-mobile-web-app-capable');
assert(html.includes('type="module" src="./app.js"'), 'index.html missing ES module app.js entry');

// Validate manifest JSON
const manifest = JSON.parse(fs.readFileSync(path.join(webDir, 'site.webmanifest'), 'utf8'));
assert(manifest.name && manifest.display === 'standalone', 'site.webmanifest must define standalone display');

// Automated CN1 save code round-trip test against desktop SaveData schema
const { createDefaultSave, encodeSaveCode, decodeSaveCode } = await import(
  path.join(webDir, 'save.js')
);
const sample = createDefaultSave('cat', 'en');
sample.fish = 777;
sample.treePieces = 5;
sample.ownedDecor = ['fireplace', 'stringLights'];
const code = encodeSaveCode(sample);
assert(code.startsWith('CN1:') && code.includes('.'), 'Invalid CN1 save code format');
const decoded = decodeSaveCode(code);
assert.equal(decoded.fish, 777, 'Round-trip fish mismatch');
assert.equal(decoded.treePieces, 5, 'Round-trip treePieces mismatch');
assert.deepEqual(decoded.ownedDecor, ['fireplace', 'stringLights'], 'Round-trip ownedDecor mismatch');
assert(Array.isArray(decoded.cats) && decoded.cats.length === 1, 'Round-trip cats mismatch');

// Verify exact desktop CatArtist 36x34 PixelGrid rendering across stages & poses
const { drawCatGrid } = await import(path.join(webDir, 'catart.js'));
for (const stage of ['kitten', 'young', 'adult']) {
  for (const pose of ['stand', 'walk', 'sit', 'sleep', 'loaf', 'dangle', 'lick', 'happyBounce']) {
    const grid = drawCatGrid({ base: 'orange', tabby: true, whiteSpotting: 0.3 }, stage, pose, 0, false, false, null);
    assert.equal(grid.width, 36, 'CatGrid width must be 36');
    assert.equal(grid.height, 34, 'CatGrid height must be 34');
    assert(grid.cells.some((c) => c > 0), `Empty CatGrid for ${stage}/${pose}`);
  }
}

console.log(`check-web passed: ${jsFiles.length} JS modules, PWA assets, CN1 round-trip, and exact 36x34 CatArtist verified.`);
