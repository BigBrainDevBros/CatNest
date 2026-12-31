// Shared by check-web.mjs: runs the real web code on fixed input and builds the save codes that
// tests/catnesttests/websavetests.swift decodes. Randomness and the clock are pinned, so the same
// web code always gives the same codes and check-web.mjs can tell when the stored ones are stale.

import fs from 'node:fs';
import path from 'node:path';

export const NOW = Date.UTC(2026, 11, 31, 12, 0, 0, 250);

function pinned(run) {
  const real = { Date, random: Math.random, uuid: crypto.randomUUID, tz: process.env.TZ };
  let seed = 1;
  let ids = 0;
  process.env.TZ = 'UTC';
  globalThis.Date = class extends real.Date {
    constructor(...args) { super(...(args.length ? args : [NOW])); }
    static now() { return NOW; }
  };
  Math.random = () => { seed = (seed * 48271) % 2147483647; return seed / 2147483647; };
  Object.defineProperty(crypto, 'randomUUID', {
    configurable: true,
    value: () => `00000000-0000-4000-8000-${String(++ids).padStart(12, '0')}`,
  });
  try {
    return run();
  } finally {
    globalThis.Date = real.Date;
    Math.random = real.random;
    Object.defineProperty(crypto, 'randomUUID', { configurable: true, value: real.uuid });
    if (real.tz === undefined) delete process.env.TZ; else process.env.TZ = real.tz;
  }
}

// Runs the room's real update() without a canvas.
export function playFor(sim, save, seconds) {
  const room = Object.create(sim.SanctuarySim.prototype);
  Object.assign(room, {
    save, time: 0, lastPersist: 0, width: 390, height: 700, floorY: 500, mode: 'room', catnipUntil: 0, drag: null,
    particles: [], entities: new Map(), toyStates: new Map(), study: { tick() {}, isStudying: false },
    audio: { play() {} }, onChange() {},
  });
  room.syncEntities();
  for (let i = 0; i < seconds * 10; i++) room.update(0.1);
  return save;
}

// What the web shows for a save. The Swift test works out the same facts from the decoded code.
function facts(web, save) {
  const name = (r) => r.name;
  return {
    fish: save.fish,
    cats: save.cats.map((c) => ({
      name: c.name, sex: c.sex, stage: web.catStage(save, c), traits: c.traits,
      bond: web.petStats('cat', c).bond, mood: web.petStats('cat', c).mood,
      fullness: web.petStats('cat', c).fullness, hydration: web.petStats('cat', c).hydration,
      accessory: c.equippedAccessory ?? null, renamed: c.renamed === true, kids: c.kids, parents: c.parents ?? [],
    })),
    dogs: save.dogs.map((d) => ({ name: d.name, breed: d.look.breed, traits: d.traits, bond: d.bond, walks: d.walks })),
    snakes: save.snakes.map((s) => `${s.name} ${s.species}`),
    tigers: save.tigers.map(name),
    critters: save.critters.map((c) => `${c.name} ${c.kind}`),
    fishTank: (save.aquarium?.creatures ?? []).map((c) => c.species),
  };
}

export function buildWebFixtures({ web, data, sim, root }) {
  const stored = (file) => JSON.parse(fs.readFileSync(path.join(root, 'tests/fixtures', file), 'utf8'));
  const { code: desktopCode } = stored('desktop-save.json');
  return pinned(() => {
    const out = {};
    const add = (key, save) => { out[key] = { code: web.encodeSaveCode(save), facts: facts(web, save) }; };

    for (const { id } of data.STARTER_PETS) {
      add(`starter ${id}`, playFor(sim, web.createDefaultSave(id, 'en'), 90));
    }

    // Everything the web can hand out, with every value it can write into an enum field.
    const all = web.createDefaultSave('cat', 'zh-Hans');
    all.companionSeconds = all.fishClock = 50 * 3600;
    for (const base of Object.keys(data.FUR_COLORS)) web.addCat(all, 'en', { coat: { ...web.randomCoat(), base } });
    for (const pattern of Object.keys(data.COAT_PATTERNS)) web.addCat(all, 'en', { coat: { ...web.randomCoat(), pattern } });
    for (const eyeColor of Object.keys(data.EYE_COLORS)) web.addCat(all, 'en', { coat: { ...web.randomCoat(), eyeColor } });
    for (const earStyle of data.EAR_STYLES) web.addCat(all, 'en', { coat: { ...web.randomCoat(), earStyle } });
    for (const tailStyle of data.TAIL_STYLES) web.addCat(all, 'en', { coat: { ...web.randomCoat(), tailStyle } });
    for (const trait of data.TRAITS_CAT) web.addCat(all, 'en', { traits: [trait, data.TRAITS_CAT.find((t) => t !== trait)] });
    for (const id of Object.keys(data.ACCESSORIES)) web.addCat(all, 'en', { equippedAccessory: id });
    web.addKitten(all, 'en', all.cats[1], all.cats[2]);
    all.dogs = Object.keys(data.DOG_BREEDS).map((breed) => web.createDogRecord('en', { breed }));
    for (const trait of data.TRAITS_DOG) {
      all.dogs.push(web.createDogRecord('en', { traits: [trait, data.TRAITS_DOG.find((t) => t !== trait)] }));
    }
    all.snakes = Object.keys(data.SNAKE_SPECIES).map((species) => web.createSnakeRecord('en', { species }));
    all.tigers = [web.createTigerRecord('en')];
    all.critters = ['bird', 'hamster'].map((kind) => web.createCritterRecord(kind, 'en'));
    all.aquarium = {
      level: 3,
      offsetX: null,
      creatures: Object.keys(data.AQUA_SPECIES).map((species) => (
        { id: web.uid(), name: species, species, adoptedAt: new Date().toISOString(), meals: 0 })),
    };
    for (const kind of Object.keys(data.PET_HOMES)) all.petHomes[kind] = { level: 1 };
    all.dogHouse = { level: 2, offsetX: null };
    all.sitters[all.cats[0].id] = new Date().toISOString();
    all.unlockedAccessories = Object.keys(data.ACCESSORIES);
    all.unlockedThemes = Object.keys(data.ROOM_THEMES);
    all.ownedDecor = Object.keys(data.ROOM_DECOR);
    all.unlockedBadges = data.BADGES.map((b) => b.id);
    all.completedWishes = data.WISHES.map((w) => w.id);
    add('everything', all);
    for (const theme of Object.keys(data.ROOM_THEMES)) {
      add(`theme ${theme}`, { ...web.createDefaultSave('snake', 'en'), activeTheme: theme });
    }

    add('desktop untouched', web.decodeSaveCode(desktopCode));
    const visited = web.decodeSaveCode(desktopCode);
    web.addCat(visited, 'en');
    web.addKitten(visited, 'en', visited.cats[0], visited.cats[visited.cats.length - 1]);
    visited.dogs.push(web.createDogRecord('en'));
    visited.critters.push(web.createCritterRecord('hamster', 'en'));
    web.cheerPet('cat', visited.cats[0], 0.1, 2);
    add('desktop played on web', playFor(sim, visited, 90));

    for (const [key, { code }] of Object.entries(stored('legacy-web-codes.json'))) add(key, web.decodeSaveCode(code));
    return out;
  });
}
