// CatNest Mobile PWA — Desktop SaveData schema, CN1: codec (SHA-256), and Genetics 2.0.
//
// The desktop app's Swift types (Sources/CatNest/save/savestore.swift) are the one save format.
// Swift rejects a whole code when a required field is missing or an enum value is unknown, so
// records here use the desktop names and units; saves written by older web versions are upgraded
// by toDesktopSchema().

import {
  FUR_COLORS, COAT_PATTERNS, EYE_COLORS, EAR_STYLES, TAIL_STYLES,
  DOG_BREEDS, SNAKE_SPECIES, TRAITS_CAT, TRAITS_DOG, TREATS_PER_DAY,
  TOY_ORDER, randomName, todayKey, dailyWishesForDay, WISH_ALL_BONUS,
} from './data.js';

export const SAVE_KEY = 'catnest_web_save_v2';
const LEGACY_KEY = 'catnest_web_save_v1';
const CODE_PREFIX = 'CN1:';
const CODE_SALT = 'catnest-save-v1:';

// Pure JS SHA-256 (synchronous, works in browsers & Node without HTTPS WebCrypto)
const K256 = new Uint32Array([
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
]);

export function sha256Hex(str) {
  const utf8 = new TextEncoder().encode(str);
  const len = utf8.length;
  const bitLen = len * 8;
  const paddedLen = Math.ceil((len + 9) / 64) * 64;
  const buf = new Uint8Array(paddedLen);
  buf.set(utf8);
  buf[len] = 0x80;
  const view = new DataView(buf.buffer);
  view.setUint32(paddedLen - 4, bitLen >>> 0, false);
  view.setUint32(paddedLen - 8, Math.floor(bitLen / 0x100000000), false);

  let h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
  let h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;
  const w = new Uint32Array(64);
  const rotr = (n, x) => (x >>> n) | (x << (32 - n));

  for (let i = 0; i < paddedLen; i += 64) {
    for (let t = 0; t < 16; t++) w[t] = view.getUint32(i + t * 4, false);
    for (let t = 16; t < 64; t++) {
      const s0 = rotr(7, w[t - 15]) ^ rotr(18, w[t - 15]) ^ (w[t - 15] >>> 3);
      const s1 = rotr(17, w[t - 2]) ^ rotr(19, w[t - 2]) ^ (w[t - 2] >>> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) >>> 0;
    }
    let a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (let t = 0; t < 64; t++) {
      const S1 = rotr(6, e) ^ rotr(11, e) ^ rotr(25, e);
      const ch = (e & f) ^ ((~e) & g);
      const t1 = (h + S1 + ch + K256[t] + w[t]) >>> 0;
      const S0 = rotr(2, a) ^ rotr(13, a) ^ rotr(22, a);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const t2 = (S0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + t1) >>> 0;
      d = c; c = b; b = a; a = (t1 + t2) >>> 0;
    }
    h0 = (h0 + a) >>> 0; h1 = (h1 + b) >>> 0; h2 = (h2 + c) >>> 0; h3 = (h3 + d) >>> 0;
    h4 = (h4 + e) >>> 0; h5 = (h5 + f) >>> 0; h6 = (h6 + g) >>> 0; h7 = (h7 + h) >>> 0;
  }
  return [h0, h1, h2, h3, h4, h5, h6, h7].map((v) => v.toString(16).padStart(8, '0')).join('');
}

function bytesToBase64Url(bytes) {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlToBytes(b64u) {
  const b64 = b64u.replace(/-/g, '+').replace(/_/g, '/');
  const pad = b64.length % 4 ? '='.repeat(4 - (b64.length % 4)) : '';
  const bin = atob(b64 + pad);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

// Swift's .iso8601 date format has no fractions of a second; older macOS versions reject them.
function wholeSeconds(key, value) {
  return typeof value === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d+Z$/.test(value)
    ? value.replace(/\.\d+Z$/, 'Z')
    : value;
}

export function encodeSaveCode(saveData) {
  const json = JSON.stringify(saveData, wholeSeconds);
  const b64u = bytesToBase64Url(new TextEncoder().encode(json));
  const check = sha256Hex(CODE_SALT + b64u).slice(0, 12);
  return `${CODE_PREFIX}${b64u}.${check}`;
}

export function decodeSaveCode(code) {
  const trimmed = String(code || '').trim();
  if (!trimmed.startsWith(CODE_PREFIX)) throw new Error('Invalid save code prefix');
  const body = trimmed.slice(CODE_PREFIX.length);
  const dot = body.indexOf('.');
  if (dot <= 0) throw new Error('Missing checksum');
  const b64u = body.slice(0, dot);
  const check = body.slice(dot + 1).toLowerCase();
  const expected = sha256Hex(CODE_SALT + b64u).slice(0, 12);
  if (check !== expected) throw new Error('Checksum mismatch');
  const json = new TextDecoder().decode(base64UrlToBytes(b64u));
  const parsed = JSON.parse(json);
  return normalizeSave(parsed);
}

export function uid() {
  if (typeof crypto !== 'undefined' && crypto.randomUUID) return crypto.randomUUID().toUpperCase();
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16).toUpperCase();
  });
}

function pick(arr) { return arr[Math.floor(Math.random() * arr.length)]; }

export function randomCoat() {
  const tabby = Math.random() < 0.5;
  const pattern = tabby ? pick(['tabby', 'spotted']) : pick(['solid', 'tuxedo', 'calico', 'colorpoint']);
  return {
    base: pick(Object.keys(FUR_COLORS)),
    tabby,
    whiteSpotting: pick([0, 0, 0, 0.15, 0.3, 0.5, 0.7, 0.9]),
    pattern,
    eyeColor: pick(Object.keys(EYE_COLORS)),
    earStyle: Math.random() < 0.18 ? 'folded' : 'pointed',
    tailStyle: Math.random() < 0.2 ? pick(['fluffy', 'bobtail']) : 'standard',
  };
}

export function inheritCoat(a, b) {
  let base = Math.random() < 0.5 ? a.base : b.base;
  if (Math.random() < 0.1) base = pick(Object.keys(FUR_COLORS));
  const tabbyChance = (a.tabby && b.tabby) ? 0.9 : ((a.tabby || b.tabby) ? 0.5 : 0.1);
  const tabby = Math.random() < tabbyChance;
  const whiteSpotting = Math.round(Math.min(1, Math.max(0, ((a.whiteSpotting || 0) + (b.whiteSpotting || 0)) / 2 + (Math.random() * 0.3 - 0.15))) * 100) / 100;
  return {
    base,
    tabby,
    whiteSpotting,
    pattern: Math.random() < 0.5 ? (a.pattern || 'solid') : (b.pattern || 'solid'),
    eyeColor: Math.random() < 0.5 ? (a.eyeColor || 'standard') : (b.eyeColor || 'standard'),
    earStyle: Math.random() < 0.5 ? (a.earStyle || 'pointed') : (b.earStyle || 'pointed'),
    tailStyle: Math.random() < 0.5 ? (a.tailStyle || 'standard') : (b.tailStyle || 'standard'),
  };
}

// Same rule as the desktop's Kinship: parents are known by id, or only by name in older saves.
export function areRelated(catA, catB) {
  if (!catA || !catB || catA.id === catB.id) return true;
  const self = (c) => [c.id, c.name];
  const parents = (c) => [...(c.parentIDs || []), ...(c.parents || [])];
  const pa = parents(catA);
  const pb = parents(catB);
  return self(catA).some((k) => pb.includes(k))
    || self(catB).some((k) => pa.includes(k))
    || pa.some((k) => pb.includes(k));
}

export function growthStage(ageSeconds = 0) {
  const hours = ageSeconds / 3600;
  if (hours < 10) return 'kitten';
  if (hours < 40) return 'young';
  return 'adult';
}

// Age = the companion clock now minus its reading when the cat arrived (bornAt), as on the desktop.
export function catStage(save, cat) {
  return growthStage(Math.max(0, (save.companionSeconds || 0) - (cat.bornAt || 0)));
}

function randomPair(all) {
  const first = pick(all);
  return [first, pick(all.filter((t) => t !== first))];
}

// A cat keeps mood and bond inside `needs`; every other pet keeps them on the record itself.
export function petStats(species, record) {
  const n = record.needs || {};
  const own = species === 'cat' ? n : record;
  return {
    mood: own.mood,
    bond: own.bond,
    fullness: n.fullness ?? record.fullness,
    hydration: n.hydration,
    energy: n.energy,
  };
}

export function cheerPet(species, record, mood, bond = 0) {
  if (species === 'cat' && !record.needs) record.needs = {};
  const own = species === 'cat' ? record.needs : record;
  own.mood = Math.min(1, (own.mood ?? 0.7) + mood);
  // Cat bond has no ceiling (the last desktop level needs 220); other pets stop at 100.
  own.bond = species === 'cat' ? (own.bond || 0) + bond : Math.min(100, (own.bond || 0) + bond);
}

export function createCatRecord(lang = 'en', overrides = {}) {
  const coat = overrides.coat || randomCoat();
  return {
    id: uid(),
    name: overrides.name || randomName(lang),
    coat,
    sex: Math.random() < 0.5 ? 'female' : 'male',
    adoptedAt: new Date().toISOString(),
    bornAt: 0,
    feedCount: 0,
    inCage: false,
    breedReadyAt: 0,
    kids: 0,
    needs: { fullness: 0.85, hydration: 0.85, energy: 0.9, mood: 0.8, bond: 10 },
    traits: randomPair(TRAITS_CAT),
    ...overrides,
  };
}

// Adds a cat that arrives now, so its age starts at zero.
export function addCat(save, lang = 'en', overrides = {}) {
  const cat = createCatRecord(lang, { bornAt: save.companionSeconds || 0, ...overrides });
  save.cats.push(cat);
  return cat;
}

export function addKitten(save, lang, a, b) {
  const kitten = addCat(save, lang, {
    coat: inheritCoat(a.coat, b.coat),
    parents: [a.name, b.name],
    parentIDs: [a.id, b.id],
  });
  for (const parent of [a, b]) parent.kids = (parent.kids || 0) + 1;
  return kitten;
}

// The desktop coat colour (DogBreed.colors index) and critter look closest to the web artwork,
// so a pet keeps its appearance when it moves to the desktop.
const WEB_DOG_COLOR = { pomeranian: 2, dachshund: 1 };
const WEB_CRITTER_LOOK = { bird: 1, hamster: 0 };

export function createDogRecord(lang = 'en', overrides = {}) {
  const breed = overrides.breed || pick(Object.keys(DOG_BREEDS));
  return {
    id: uid(),
    name: overrides.name || randomName(lang),
    look: { breed, color: WEB_DOG_COLOR[breed] || 0 },
    walkNeed: 0.8,
    mood: 0.8,
    bond: 10,
    walks: 0,
    adoptedAt: new Date().toISOString(),
    lastWalkAt: null,
    needs: { fullness: 0.85, energy: 0.9, hygiene: 0.8, play: 0.8, walkNeed: 0.8 },
    traits: randomPair(TRAITS_DOG),
    tricks: ['sit'],
    treatsFed: 0,
    brushes: 0,
    ...overrides,
  };
}

export function createSnakeRecord(lang = 'en', overrides = {}) {
  return {
    id: uid(),
    name: overrides.name || randomName(lang),
    species: overrides.species || pick(Object.keys(SNAKE_SPECIES)),
    adoptedAt: new Date().toISOString(),
    mood: 0.8,
    bond: 10,
    treatsFed: 0,
    sheds: 0,
    ...overrides,
  };
}

export function createTigerRecord(lang = 'en', overrides = {}) {
  return {
    id: uid(),
    name: overrides.name || randomName(lang),
    adoptedAt: new Date().toISOString(),
    mood: 0.85,
    bond: 12,
    treatsFed: 0,
    ...overrides,
  };
}

export function createCritterRecord(kind, lang = 'en', overrides = {}) {
  return {
    id: uid(),
    name: overrides.name || randomName(lang),
    kind,
    look: WEB_CRITTER_LOOK[kind] || 0,
    adoptedAt: new Date().toISOString(),
    mood: 0.85,
    bond: 10,
    ...overrides,
  };
}

export function createDefaultSave(starter = 'cat', lang = 'en') {
  const now = new Date().toISOString();
  const day = todayKey();
  const base = {
    version: 1,
    name: randomName(lang),
    coat: randomCoat(),
    companionSeconds: 0,
    adoptedAt: now,
    feedCount: 0,
    lastFedAt: null,
    userHidden: false,
    toys: TOY_ORDER.map((kind, i) => ({ kind, inCabinet: i >= 2, x: null, slot: i })),
    cats: [],
    dogs: [],
    snakes: [],
    tigers: [],
    critters: [],
    aquarium: null,
    scale: 1,
    bowlFood: 1,
    water: 1,
    treats: TREATS_PER_DAY,
    treatDay: day,
    language: lang,
    tutorialDone: true,
    fish: 120,
    fishClock: 0,
    unlockedToys: ['yarn', 'bell'],
    diary: [{ at: now, text: `Welcome to CatNest!` }],
    departed: [],
    feederLevel: 0,
    feederStock: 0,
    tankLevel: 0,
    treePieces: 0,
    redeemedPromos: [],
    hideInFullscreen: false,
    dailyBonusDay: day,
    immortalMode: true,
    soundEnabled: true,
    soundVolume: 0.6,
    unlockedAccessories: [],
    unlockedThemes: ['classicWood'],
    activeTheme: 'classicWood',
    unlockedBadges: [],
    wishDay: day,
    completedWishes: [],
    dogHouse: null,
    givenAway: [],
    starter,
    petHomes: {},
    renameCards: 0,
    neatFocus: false,
    tucked: [],
    petCalls: true,
    tidyMode: false,
    ownedDecor: [],
    hiddenDecor: [],
    sitters: {},
    strayFriend: null,
  };

  if (starter === 'cat') {
    const c = createCatRecord(lang, { name: base.name, coat: base.coat });
    base.cats = [c];
    base.petHomes.catHouse = { level: 1, offsetX: null };
  } else if (starter === 'dog') {
    base.dogs = [createDogRecord(lang)];
    base.petHomes.dogBed = { level: 1, offsetX: null };
  } else if (starter === 'snake') {
    base.snakes = [createSnakeRecord(lang)];
    base.petHomes.terrarium = { level: 1, offsetX: null };
  } else if (starter === 'aquarium') {
    base.aquarium = {
      level: 1,
      offsetX: null,
      creatures: [
        { id: uid(), name: lang === 'en' ? 'Bubbles' : '泡泡', species: 'goldfish', adoptedAt: now, meals: 0 },
        { id: uid(), name: lang === 'en' ? 'Goldie' : '小金', species: 'goldfish', adoptedAt: now, meals: 0 },
      ],
    };
  } else if (starter === 'tiger') {
    base.tigers = [createTigerRecord(lang)];
    base.petHomes.tigerDen = { level: 1, offsetX: null };
  }
  return base;
}

// Trait names earlier web versions invented, and the desktop trait that means the same.
const OLD_CAT_TRAITS = { lazy: 'sleepy', shy: 'timid', foodie: 'glutton', neat: 'zen', zoomy: 'lively' };
const OLD_DOG_TRAITS = { smart: 'curious', alert: 'protective' };

function renameKey(obj, from, to) {
  if (!obj || !(from in obj)) return;
  if (obj[to] === undefined && obj[from] !== null) obj[to] = obj[from];
  delete obj[from];
}

function upgradeTraits(record, oldNames, all) {
  if (!Array.isArray(record.traits)) return;
  record.traits = [...new Set(record.traits.map((t) => oldNames[t] || t))];
  // The desktop replaces a lone trait with a new random pair, so add the second one here.
  if (record.traits.length === 1) record.traits.push(pick(all.filter((t) => t !== record.traits[0])));
}

function upgradeCat(cat, save) {
  if (cat.sex === undefined) cat.sex = (cat.female ?? Math.random() < 0.5) ? 'female' : 'male';
  if (cat.bornAt === undefined) cat.bornAt = (save.companionSeconds || 0) - (cat.companionSeconds || 0);
  if (cat.feedCount === undefined) cat.feedCount = 0;
  if (cat.inCage === undefined) cat.inCage = false;
  if (cat.breedReadyAt === undefined) cat.breedReadyAt = 0;
  if (!cat.needs) cat.needs = {};
  renameKey(cat.needs, 'hunger', 'fullness');
  renameKey(cat.needs, 'thirst', 'hydration');
  // Older web versions counted petting outside `needs`, also for cats that came from the desktop.
  if (cat.mood !== undefined) cat.needs.mood = cat.mood;
  if (cat.bond !== undefined) cat.needs.bond = (cat.needs.bond || 0) + cat.bond;
  if (cat.accessory) cat.equippedAccessory = cat.accessory;
  if (cat.renames > 0) cat.renamed = true;
  if (cat.parentIds?.length && !cat.parentIDs) {
    cat.parentIDs = cat.parentIds;
    cat.parents = cat.parentIds.map((id) => save.cats.find((c) => c.id === id)?.name).filter(Boolean);
  }
  for (const k of ['female', 'companionSeconds', 'mood', 'bond', 'accessory', 'renames', 'parentIds']) delete cat[k];
  upgradeTraits(cat, OLD_CAT_TRAITS, TRAITS_CAT);
}

function upgradeDog(dog) {
  if (dog.look && dog.look.color === undefined) dog.look.color = WEB_DOG_COLOR[dog.look.breed] || 0;
  if (dog.look) delete dog.look.variant;
  renameKey(dog.needs, 'hunger', 'fullness');
  renameKey(dog.needs, 'fun', 'play');
  // The desktop reads the copy inside `needs`; older web versions only updated the outer one.
  if (dog.needs && dog.walkNeed !== undefined) dog.needs.walkNeed = dog.walkNeed;
  upgradeTraits(dog, OLD_DOG_TRAITS, TRAITS_DOG);
}

// Upgrades a save from any web version to the desktop schema. Safe to run again, and it leaves
// fields it does not know alone.
function toDesktopSchema(save) {
  for (const cat of save.cats) upgradeCat(cat, save);
  for (const cat of save.cats) {
    // Without this the desktop recounts every cat's kids and forgets the ones given away.
    if (cat.kids === undefined) cat.kids = save.cats.filter((c) => c.parentIDs?.includes(cat.id) || c.parents?.includes(cat.name)).length;
  }
  save.dogs.forEach(upgradeDog);
  for (const pet of [...save.snakes, ...save.tigers]) renameKey(pet, 'meals', 'treatsFed');
  for (const pet of save.critters) if (pet.look === undefined) pet.look = WEB_CRITTER_LOOK[pet.kind] || 0;
  for (const pet of [...save.dogs, ...save.snakes, ...save.tigers, ...save.critters]) {
    if (pet.renames > 0) pet.renamed = true;
    delete pet.renames;
  }

  // fishClock is the companion-clock reading at the last fish payout. Older web versions kept a
  // 0-30 second counter in it, which the desktop would read as hours of unpaid fish. A real
  // reading is never more than one desktop payout (600 s) behind.
  const total = save.companionSeconds;
  if (!(save.fishClock <= total && save.fishClock >= total - 600)) save.fishClock = total;

  // Oldest first, like the desktop, which drops entries from the front when the diary is full.
  save.diary.sort((a, b) => Date.parse(a.at) - Date.parse(b.at));
}

// What a field missing from a desktop save means there, for the fields the web needs to exist.
// Other fields stay missing: filling in web defaults would change the player's desktop settings.
function missingFieldDefaults() {
  return {
    version: 1,
    companionSeconds: 0,
    adoptedAt: new Date().toISOString(),
    fish: 0,
    petCalls: true,
    toys: TOY_ORDER.map((kind, i) => ({ kind, inCabinet: true, x: null, slot: i })),
    unlockedToys: [...TOY_ORDER],
    aquarium: null,
    dogHouse: null,
  };
}

export function normalizeSave(raw) {
  if (!raw || typeof raw !== 'object') return createDefaultSave('cat', 'en');
  const merged = { ...missingFieldDefaults(), ...raw };
  if (!raw.cats && (raw.starter || 'cat') === 'cat') {
    // The earliest desktop saves have a single cat, kept in the outer fields.
    const outer = { name: raw.name, coat: raw.coat, needs: raw.needs, feedCount: raw.feedCount };
    merged.cats = [createCatRecord(raw.language || 'en', JSON.parse(JSON.stringify(outer)))];
  }
  if (!Array.isArray(merged.cats)) merged.cats = [];
  if (!Array.isArray(merged.dogs)) merged.dogs = [];
  if (!Array.isArray(merged.snakes)) merged.snakes = [];
  if (!Array.isArray(merged.tigers)) merged.tigers = [];
  if (!Array.isArray(merged.critters)) merged.critters = [];
  if (!Array.isArray(merged.unlockedToys)) merged.unlockedToys = [...TOY_ORDER];
  if (!Array.isArray(merged.unlockedAccessories)) merged.unlockedAccessories = [];
  if (!Array.isArray(merged.unlockedThemes)) merged.unlockedThemes = ['classicWood'];
  if (!merged.unlockedThemes.includes('classicWood')) merged.unlockedThemes.unshift('classicWood');
  if (!Array.isArray(merged.unlockedBadges)) merged.unlockedBadges = [];
  if (!Array.isArray(merged.completedWishes)) merged.completedWishes = [];
  if (!Array.isArray(merged.ownedDecor)) merged.ownedDecor = [];
  if (!Array.isArray(merged.hiddenDecor)) merged.hiddenDecor = [];
  if (!Array.isArray(merged.redeemedPromos)) merged.redeemedPromos = [];
  if (!Array.isArray(merged.diary)) merged.diary = [];
  if (!Array.isArray(merged.givenAway)) merged.givenAway = [];
  if (!merged.petHomes || typeof merged.petHomes !== 'object') merged.petHomes = {};
  if (!merged.sitters || typeof merged.sitters !== 'object') merged.sitters = {};

  // Daily resets
  const today = todayKey();
  if (merged.treatDay !== today) {
    merged.treatDay = today;
    merged.treats = Math.max(merged.treats || 0, TREATS_PER_DAY);
  }
  if (merged.wishDay !== today) {
    merged.wishDay = today;
    merged.completedWishes = [];
  }
  toDesktopSchema(merged);
  return merged;
}

export function loadSave() {
  if (typeof localStorage === 'undefined') return null;
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (raw) return normalizeSave(JSON.parse(raw));
    const legacy = localStorage.getItem(LEGACY_KEY);
    if (legacy) {
      const old = JSON.parse(legacy);
      const migrated = createDefaultSave('cat', old.lang || 'en');
      if (typeof old.fish === 'number') migrated.fish = Math.max(migrated.fish, old.fish);
      return normalizeSave(migrated);
    }
  } catch {
    // ignore corrupt localStorage
  }
  return null;
}

export function persistSave(save) {
  if (typeof localStorage === 'undefined') return;
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(save));
  } catch {
    // storage quota ignored
  }
}

export function completeWish(save, wishId) {
  const today = todayKey();
  if (save.wishDay !== today) {
    save.wishDay = today;
    save.completedWishes = [];
  }
  const active = dailyWishesForDay(today);
  const match = active.find((w) => w.id === wishId);
  if (!match || save.completedWishes.includes(wishId)) return 0;
  save.completedWishes.push(wishId);
  let reward = match.reward;
  if (active.every((w) => save.completedWishes.includes(w.id))) reward += WISH_ALL_BONUS;
  save.fish = (save.fish || 0) + reward;
  return reward;
}

export function checkPromoCode(code, redeemed = []) {
  const clean = String(code || '').trim().toUpperCase().replace(/[^A-Z0-9-]/g, '');
  if (!clean) return { status: 'empty' };
  const digest = sha256Hex(`catnest-promo-v1:${clean}`).slice(0, 16);
  // Welcome promo codes (hashed)
  const PROMOS = {
    [sha256Hex('catnest-promo-v1:CATNEST').slice(0, 16)]: { id: 'welcome', fish: 100, treats: 2 },
    [sha256Hex('catnest-promo-v1:MEOW2026').slice(0, 16)]: { id: 'meow2026', fish: 150, treats: 3 },
  };
  const hit = PROMOS[digest];
  if (!hit) return { status: 'invalid' };
  if (redeemed.includes(hit.id)) return { status: 'already' };
  return { status: 'ok', ...hit };
}
