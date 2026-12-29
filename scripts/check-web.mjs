#!/usr/bin/env node
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const WEB = path.join(ROOT, 'web');

const html = fs.readFileSync(path.join(WEB, 'index.html'), 'utf8');
for (const tag of [
  'viewport-fit=cover',
  'apple-mobile-web-app-capable',
  'apple-mobile-web-app-status-bar-style',
  'apple-touch-icon.png',
  'apple-touch-startup-image',
  'site.webmanifest',
  'sw.js'
]) {
  assert.ok(html.includes(tag), `web/index.html missing ${tag}`);
}

const manifest = JSON.parse(fs.readFileSync(path.join(WEB, 'site.webmanifest'), 'utf8'));
assert.equal(manifest.display, 'standalone', 'manifest display must be standalone');

for (const img of ['apple-touch-icon.png', 'icon-192.png', 'icon-512.png', 'splash-portrait.png', 'splash-landscape.png']) {
  const buf = fs.readFileSync(path.join(WEB, img));
  assert.equal(buf.slice(0, 4).toString('hex'), '89504e47', `${img} must be a valid PNG`);
}

console.log('check-web: all PWA checks passed');
