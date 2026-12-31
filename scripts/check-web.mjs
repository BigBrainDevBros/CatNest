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

// Saves must survive the trip between this web app and the Swift desktop app. The Swift half of
// the check is tests/catnesttests/websavetests.swift; both sides share tests/fixtures/.
const web = await import(path.join(webDir, 'save.js'));
const data = await import(path.join(webDir, 'data.js'));
const sim = await import(path.join(webDir, 'sim.js'));
const { buildWebFixtures, playFor } = await import(path.join(root, 'scripts', 'web-fixtures.mjs'));
const fixture = (name) => path.join(root, 'tests', 'fixtures', name);
const readFixture = (name) => JSON.parse(fs.readFileSync(fixture(name), 'utf8'));
const payload = (c) => JSON.parse(Buffer.from(c.slice(4, c.indexOf('.')), 'base64url').toString());

// Desktop -> web: ages, bond and names as the desktop shows them
const desktopCode = readFixture('desktop-save.json').code;
const fromDesktop = decodeSaveCode(desktopCode);
assert.deepEqual(
  fromDesktop.cats.map((c) => [c.name, c.sex, web.catStage(fromDesktop, c), web.petStats('cat', c).bond]),
  [['Momo', 'female', 'adult', 180], ['Teen', 'male', 'young', 0], ['Baby', 'male', 'kitten', 0]],
  'Desktop cats changed on the web',
);
assert(web.areRelated(fromDesktop.cats[0], fromDesktop.cats[2]), 'Desktop kitten lost its parents');
web.cheerPet('cat', fromDesktop.cats[0], 0.1, 2);
assert.equal(fromDesktop.cats[0].needs.bond, 182, 'Petting on the web lowered a desktop cat bond');

// Life stages change at the desktop's hours (LifeStage in growth.swift)
for (const [hours, stage] of [[0, 'kitten'], [9.99, 'kitten'], [10, 'young'], [39.99, 'young'], [40, 'adult']]) {
  assert.equal(web.catStage({ companionSeconds: (100 + hours) * 3600 }, { bornAt: 360000 }), stage, `Stage at ${hours} h`);
}

// fishClock is a companion-clock reading: 60 s with 5 pets is two payouts, plus one if a desktop save is overdue
for (const fishClock of [undefined, 360000, 359800, 12]) {
  const pets = decodeSaveCode(desktopCode);
  pets.fishClock = fishClock;
  const save = decodeSaveCode(encodeSaveCode(pets));
  const perPayout = Math.min(6, save.cats.length + save.dogs.length + save.snakes.length + save.tigers.length + save.critters.length);
  playFor(sim, save, 61);
  const payouts = (save.fish - pets.fish) / perPayout;
  assert(payouts >= 2 && payouts <= 3, `fishClock ${fishClock} paid ${payouts} times in 61 s`);
  assert(save.companionSeconds - save.fishClock < 30, `fishClock ${fishClock} fell behind`);
}

// Codes copied from older web versions keep everything
const legacy = readFixture('legacy-web-codes.json');
const home = decodeSaveCode(legacy['legacy web household'].code);
assert.deepEqual(
  home.cats.map((c) => [c.name, c.sex, web.catStage(home, c), c.needs.bond, c.traits.slice(0, c.name === 'Milo' ? 1 : 2)]),
  [
    ['年糕', 'female', 'adult', 42, ['sleepy', 'timid']],
    ['Milo', 'male', 'young', 100, ['glutton']],
    ['Kit', 'female', 'kitten', 10, ['zen', 'lively']],
  ],
  'Legacy web cats changed',
);
assert.equal(home.fish, 777, 'Legacy web fish changed');
assert.equal(home.cats[0].equippedAccessory, 'tinyCrown', 'Legacy accessory lost');
assert.equal(home.cats[0].renamed, true, 'Legacy rename forgotten');
assert.deepEqual(home.cats[2].parents, ['年糕', 'Milo'], 'Legacy parents lost');
assert.deepEqual([home.dogs[0].bond, home.dogs[0].walks, home.dogs[0].needs.walkNeed], [33, 2, 0.2], 'Legacy dog changed');
assert.deepEqual([home.snakes, home.tigers, home.critters].map((l) => l.map((p) => p.name)), [['Noodle'], ['Tora'], ['Kiwi', 'Nut']]);
assert.deepEqual(home.diary.map((e) => e.text), ['Welcome to CatNest!', '年糕 & Milo welcomed Kit!'], 'Diary order');
const visited = decodeSaveCode(legacy['legacy desktop save after old web'].code);
assert.deepEqual([visited.fish, visited.cats[1].needs.bond, visited.cats[1].equippedAccessory], [555, 6, 'bowTie']);

// Upgrading twice changes nothing, and fields the web does not know stay
const again = { ...payload(encodeSaveCode(home)), fromTheFuture: { x: 1 } };
again.cats[0].fromTheFuture = 2;
assert.deepEqual(payload(encodeSaveCode(web.normalizeSave(structuredClone(again)))), again, 'Second load changed the save');

// The stored web codes are what the current web code produces
const webCodes = `${JSON.stringify(buildWebFixtures({ web, data, sim, root }), null, 2)}\n`;
if (process.argv.includes('--update')) fs.writeFileSync(fixture('web-codes.json'), webCodes);
assert(
  fs.readFileSync(fixture('web-codes.json'), 'utf8') === webCodes,
  'tests/fixtures/web-codes.json is stale: run "node scripts/check-web.mjs --update", then "swift test"',
);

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

console.log(`check-web passed: ${jsFiles.length} JS modules, PWA assets, CN1 round-trip, desktop save interop, and exact 36x34 CatArtist verified.`);
