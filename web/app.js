/* CatNest Mobile PWA — iPhone-first pixel sanctuary companion.
 * Zero external dependencies. Supports EN / 简体中文 / 繁體中文,
 * touch physics toys, 7-piece Cat Tree, Meadow Walk, Tidy Mode,
 * synthesized Web Audio cues, and CN1: SHA-256 save codes.
 */
'use strict';

const SAVE_KEY = 'catnest.mobile.v1';
const CN_PREFIX = 'CN1:';
const CN_SALT = 'catnest-save-v1';

const LANGS = {
  en: {
    treats: 'Treats', pets: 'Pets', tidy: 'Tidy', sound: 'Sound', close: 'Close',
    room: 'Room', shop: 'Shop', family: 'Family', walk: 'Walk', more: 'More',
    feed: 'Feed', pat: 'Pat', rename: 'Rename', sitter: '7-Day Sitter', save: 'Save',
    hunger: 'Hunger', thirst: 'Thirst', mood: 'Mood', bond: 'Bond',
    buy: 'Buy', owned: 'Owned', adopt: 'Adopt', upgrade: 'Upgrade',
    exportCode: 'Export Save Code', importCode: 'Import Save Code',
    copyOk: 'Save code copied', importOk: 'Save imported', importBad: 'Invalid save code',
    walkTip: 'Drag to throw the ball', catchBonus: 'Good catch! +12 treats',
    language: 'Language', theme: 'Room Theme', diary: 'Diary',
    reset: 'Reset Save', petInfo: 'Pet Info', catTree: 'Cat Tree',
    autoFeeder: 'Auto Feeder', waterTank: 'Water Tank', playhouse: 'Playhouse',
    aquarium: 'Aquarium', adoptCat: 'Adopt Cat', adoptDog: 'Adopt Dog',
    yarn: 'Yarn Ball', feather: 'Feather Wand', ball: 'Bouncy Ball', catnip: 'Catnip',
    needsTreats: 'Not enough treats', maxReached: 'Max level',
    sitterOn: 'Sitter active', kitten: 'Kitten', adult: 'Adult',
    breed: 'Breed', coat: 'Coat', saved: 'Saved locally'
  },
  zh: {
    treats: '鱼干', pets: '宠物', tidy: '整洁', sound: '音效', close: '关闭',
    room: '房间', shop: '鱼干铺', family: '家谱', walk: '遛狗', more: '更多',
    feed: '喂食', pat: '摸摸', rename: '改名', sitter: '7天托管', save: '保存',
    hunger: '饱食', thirst: '饮水', mood: '心情', bond: '亲密',
    buy: '购买', owned: '已拥有', adopt: '领养', upgrade: '升级',
    exportCode: '导出存档码', importCode: '导入存档码',
    copyOk: '存档码已复制', importOk: '存档已导入', importBad: '存档码无效',
    walkTip: '拖动抛球给狗狗捡', catchBonus: '接住啦！+12 鱼干',
    language: '语言', theme: '房间主题', diary: '日记',
    reset: '重置存档', petInfo: '宠物资料', catTree: '猫爬架',
    autoFeeder: '自动喂食器', waterTank: '大水箱', playhouse: '游乐屋',
    aquarium: '水族箱', adoptCat: '领养猫咪', adoptDog: '领养小狗',
    yarn: '毛线球', feather: '逗猫棒', ball: '弹力球', catnip: '猫薄荷',
    needsTreats: '鱼干不足', maxReached: '已满级',
    sitterOn: '托管中', kitten: '幼猫', adult: '成猫',
    breed: '品种', coat: '毛色', saved: '已保存在本地'
  },
  'zh-Hant': {
    treats: '魚乾', pets: '寵物', tidy: '整潔', sound: '音效', close: '關閉',
    room: '房間', shop: '魚乾鋪', family: '家譜', walk: '遛狗', more: '更多',
    feed: '餵食', pat: '摸摸', rename: '改名', sitter: '7天託管', save: '儲存',
    hunger: '飽食', thirst: '飲水', mood: '心情', bond: '親密',
    buy: '購買', owned: '已擁有', adopt: '領養', upgrade: '升級',
    exportCode: '匯出存檔碼', importCode: '匯入存檔碼',
    copyOk: '存檔碼已複製', importOk: '存檔已匯入', importBad: '存檔碼無效',
    walkTip: '拖動拋球給狗狗撿', catchBonus: '接住啦！+12 魚乾',
    language: '語言', theme: '房間主題', diary: '日記',
    reset: '重置存檔', petInfo: '寵物資料', catTree: '貓爬架',
    autoFeeder: '自動餵食器', waterTank: '大水箱', playhouse: '遊樂屋',
    aquarium: '水族箱', adoptCat: '領養貓咪', adoptDog: '領養小狗',
    yarn: '毛線球', feather: '逗貓棒', ball: '彈力球', catnip: '貓薄荷',
    needsTreats: '魚乾不足', maxReached: '已滿級',
    sitterOn: '託管中', kitten: '幼貓', adult: '成貓',
    breed: '品種', coat: '毛色', saved: '已儲存在本地'
  }
};

const COATS = [
  { id: 'ginger', name: 'Ginger', body: '#e8964c', ear: '#b85c24', belly: '#fbe4c4' },
  { id: 'calico', name: 'Calico', body: '#f4ede2', ear: '#d97a38', belly: '#ffffff', patch: '#3d3430' },
  { id: 'tuxedo', name: 'Tuxedo', body: '#2f2b36', ear: '#1b1820', belly: '#f2eee9' },
  { id: 'grey', name: 'Blue Grey', body: '#8f96a6', ear: '#5d6473', belly: '#d9dde6' },
  { id: 'cream', name: 'Cream', body: '#f2dfc2', ear: '#c9a679', belly: '#fff6e8' }
];

const DOG_BREEDS = [
  { id: 'shiba', name: 'Shiba Inu', body: '#d9914b', ear: '#9e5d24', belly: '#f6e7cf' },
  { id: 'corgi', name: 'Corgi', body: '#de9a4e', ear: '#a66524', belly: '#ffffff' },
  { id: 'pom', name: 'Pomeranian', body: '#f0be6e', ear: '#c48d39', belly: '#fff2d6' },
  { id: 'husky', name: 'Husky', body: '#6f7787', ear: '#3a3f4a', belly: '#f2f4f7' },
  { id: 'bichon', name: 'Bichon', body: '#f7f4ee', ear: '#e0d8cc', belly: '#ffffff' },
  { id: 'dachshund', name: 'Dachshund', body: '#6e452b', ear: '#452816', belly: '#b57b4a' }
];

const THEMES = {
  wood: { name: 'Warm Wood', wall: '#322836', floor: '#5e4332', rug: '#9c4e46', trim: '#8a684d' },
  loft: { name: 'Cozy Loft', wall: '#28313e', floor: '#4d4642', rug: '#4e7b8a', trim: '#6b7280' },
  moon: { name: 'Moonlit Attic', wall: '#1d1c30', floor: '#382f3c', rug: '#6a5296', trim: '#564c6b' },
  sakura: { name: 'Sakura Sunroom', wall: '#422c38', floor: '#694a42', rug: '#d48aa0', trim: '#9e7076' }
};

/* ---------- Pure JS SHA-256 (synchronous & offline for CN1: save codes) ---------- */
function sha256Hex(ascii) {
  const bytes = new TextEncoder().encode(ascii);
  const K = [
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
  ];
  const H = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];
  const bitLen = bytes.length * 8;
  const padLen = ((bytes.length + 9 + 63) >> 6) << 6;
  const buf = new Uint8Array(padLen);
  buf.set(bytes);
  buf[bytes.length] = 0x80;
  const dv = new DataView(buf.buffer);
  dv.setUint32(padLen - 4, bitLen >>> 0, false);
  dv.setUint32(padLen - 8, Math.floor(bitLen / 0x100000000), false);
  const rotr = (x, n) => (x >>> n) | (x << (32 - n));
  const w = new Uint32Array(64);
  for (let i = 0; i < padLen; i += 64) {
    for (let j = 0; j < 16; j++) w[j] = dv.getUint32(i + j * 4, false);
    for (let j = 16; j < 64; j++) {
      const s0 = rotr(w[j - 15], 7) ^ rotr(w[j - 15], 18) ^ (w[j - 15] >>> 3);
      const s1 = rotr(w[j - 2], 17) ^ rotr(w[j - 2], 19) ^ (w[j - 2] >>> 10);
      w[j] = (w[j - 16] + s0 + w[j - 7] + s1) >>> 0;
    }
    let [a, b, c, d, e, f, g, h] = H;
    for (let j = 0; j < 64; j++) {
      const S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      const ch = (e & f) ^ ((~e) & g);
      const t1 = (h + S1 + ch + K[j] + w[j]) >>> 0;
      const S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const t2 = (S0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + t1) >>> 0; d = c; c = b; b = a; a = (t1 + t2) >>> 0;
    }
    H[0] = (H[0] + a) >>> 0; H[1] = (H[1] + b) >>> 0; H[2] = (H[2] + c) >>> 0; H[3] = (H[3] + d) >>> 0;
    H[4] = (H[4] + e) >>> 0; H[5] = (H[5] + f) >>> 0; H[6] = (H[6] + g) >>> 0; H[7] = (H[7] + h) >>> 0;
  }
  return H.map((x) => x.toString(16).padStart(8, '0')).join('');
}

function toB64Url(str) {
  const bytes = new TextEncoder().encode(str);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function fromB64Url(b64u) {
  let b64 = b64u.replace(/-/g, '+').replace(/_/g, '/');
  while (b64.length % 4) b64 += '=';
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

function encodeSaveCode(s) {
  const b64u = toB64Url(JSON.stringify(s));
  const sum = sha256Hex(`${CN_SALT}:${b64u}`).slice(0, 12);
  return `${CN_PREFIX}${b64u}.${sum}`;
}

function decodeSaveCode(raw) {
  const t = String(raw || '').trim();
  if (!t.startsWith(CN_PREFIX)) throw new Error('bad-prefix');
  const body = t.slice(CN_PREFIX.length);
  const dot = body.indexOf('.');
  if (dot < 0) throw new Error('bad-body');
  const b64u = body.slice(0, dot);
  const sum = body.slice(dot + 1).toLowerCase();
  const expected = sha256Hex(`${CN_SALT}:${b64u}`).slice(0, 12);
  if (sum !== expected) throw new Error('bad-sum');
  return JSON.parse(fromB64Url(b64u));
}

/* ---------- State ---------- */
function defaultState() {
  return {
    version: 1,
    lang: 'en',
    sound: true,
    tidyMode: false,
    theme: 'wood',
    treats: 120,
    catTreeLevel: 2,
    autoFeeder: 1,
    waterTank: false,
    playhouse: false,
    aquarium: true,
    toys: ['yarn'],
    cats: [
      { id: 'c1', kind: 'cat', name: 'Mochi', coat: 'ginger', stage: 'adult', hunger: 82, thirst: 78, mood: 88, bond: 24, sitterUntil: 0 },
      { id: 'c2', kind: 'cat', name: 'Boba', coat: 'calico', stage: 'kitten', hunger: 75, thirst: 80, mood: 90, bond: 18, sitterUntil: 0 }
    ],
    dogs: [
      { id: 'd1', kind: 'dog', name: 'Kiko', breed: 'shiba', hunger: 80, thirst: 76, mood: 86, bond: 20, sitterUntil: 0 }
    ],
    diary: ['Welcome to CatNest Mobile.'],
    lastTick: Date.now()
  };
}

function loadState() {
  try {
    const raw = localStorage.getItem(SAVE_KEY);
    if (!raw) return defaultState();
    const parsed = JSON.parse(raw);
    if (!parsed || !Array.isArray(parsed.cats)) return defaultState();
    return Object.assign(defaultState(), parsed);
  } catch {
    return defaultState();
  }
}

let state = loadState();
function saveState() {
  state.lastTick = Date.now();
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(state)); } catch {}
}
function L(key) {
  return (LANGS[state.lang] && LANGS[state.lang][key]) || LANGS.en[key] || key;
}
function addDiary(msg) {
  state.diary = [msg, ...(state.diary || [])].slice(0, 14);
}

/* ---------- Web Audio ---------- */
let audioCtx = null;
function unlockAudio() {
  if (!state.sound) return;
  const AC = window.AudioContext || window.webkitAudioContext;
  if (!AC) return;
  if (!audioCtx) audioCtx = new AC();
  if (audioCtx.state === 'suspended' && audioCtx.resume) audioCtx.resume().catch(() => {});
}
function chirp(kind) {
  if (!state.sound || !audioCtx) return;
  const now = audioCtx.currentTime;
  const osc = audioCtx.createOscillator();
  const gain = audioCtx.createGain();
  osc.connect(gain);
  gain.connect(audioCtx.destination);
  if (kind === 'pat') {
    osc.type = 'sine';
    osc.frequency.setValueAtTime(520, now);
    osc.frequency.exponentialRampToValueAtTime(760, now + 0.09);
  } else if (kind === 'buy') {
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(660, now);
    osc.frequency.setValueAtTime(880, now + 0.07);
  } else {
    osc.type = 'sine';
    osc.frequency.setValueAtTime(420, now);
  }
  gain.gain.setValueAtTime(0.06, now);
  gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.16);
  osc.start(now);
  osc.stop(now + 0.17);
}

/* ---------- Simulation Entities ---------- */
let view = 'room';
const canvas = document.getElementById('stage');
const ctx = canvas.getContext('2d');
let W = 390, H = 844;
const actors = new Map();
const particles = [];
const toy = { x: 0.5, y: 0.72, vx: 0, vy: 0, r: 14, color: '#eb6b56' };
const ball = { x: 0.25, y: 0.75, vx: 0, vy: 0, r: 12, active: false };
const walkDog = { x: 0.22, vx: 0 };
const fish = [
  { x: 0.2, y: 0.3, dir: 1, c: '#f2b84b' },
  { x: 0.65, y: 0.55, dir: -1, c: '#eb6b56' },
  { x: 0.45, y: 0.72, dir: 1, c: '#5ec49f' }
];

function allPets() {
  return [...(state.cats || []), ...(state.dogs || [])];
}
function ensureActor(p, idx) {
  let a = actors.get(p.id);
  if (!a) {
    a = { x: 0.16 + ((idx * 0.23) % 0.68), y: 0.72, tx: 0.5, dir: 1, phase: Math.random() * 6.28, act: 'walk', timer: 1.5 };
    actors.set(p.id, a);
  }
  return a;
}
function burstHearts(nx, ny, n = 5) {
  for (let i = 0; i < n; i++) {
    particles.push({ x: nx * W + (Math.random() - 0.5) * 28, y: ny * H - 16, vy: -35 - Math.random() * 25, life: 0.9 + Math.random() * 0.4 });
  }
}

/* ---------- Toast & Bottom Sheet ---------- */
let toastTimer = 0;
function toast(msg) {
  const el = document.getElementById('toast');
  el.textContent = msg;
  el.hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { el.hidden = true; }, 2200);
}

const sheet = document.getElementById('sheet');
const sheetBackdrop = document.getElementById('sheet-backdrop');
const sheetTitle = document.getElementById('sheet-title');
const sheetBody = document.getElementById('sheet-body');

function openSheet(title, buildFn) {
  sheetTitle.textContent = title;
  sheetBody.innerHTML = '';
  buildFn(sheetBody);
  sheet.hidden = false;
  sheetBackdrop.hidden = false;
}
function closeSheet() {
  sheet.hidden = true;
  sheetBackdrop.hidden = true;
  if (view === 'room') setActiveTab('room');
  else if (view === 'walk') setActiveTab('walk');
}

document.getElementById('sheet-close').addEventListener('click', closeSheet);
sheetBackdrop.addEventListener('click', closeSheet);

function mk(tag, props = {}, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props)) {
    if (k === 'class') el.className = v;
    else if (k === 'onClick') el.addEventListener('click', v);
    else el.setAttribute(k, v);
  }
  for (const c of kids) if (c != null) el.append(c);
  return el;
}

function barRow(label, val, color) {
  const pct = Math.max(0, Math.min(100, Math.round(val)));
  const fill = mk('div', { class: 'bar-fill', style: `width:${pct}%;background:${color}` });
  return mk('div', { class: 'bar-row' }, mk('span', {}, label), mk('div', { class: 'bar-track' }, fill), mk('span', {}, `${pct}`));
}

function openPetSheet(pet) {
  const isCat = pet.kind === 'cat';
  const meta = isCat
    ? (COATS.find((c) => c.id === pet.coat) || COATS[0]).name
    : (DOG_BREEDS.find((d) => d.id === pet.breed) || DOG_BREEDS[0]).name;
  openSheet(pet.name, (body) => {
    body.append(
      mk('div', { class: 'card card-col' },
        mk('div', { class: 'card-info' },
          mk('b', {}, `${pet.name} · ${meta}`),
          mk('small', {}, `${isCat ? L(pet.stage || 'adult') : L('breed')}${pet.sitterUntil > Date.now() ? ' · ' + L('sitterOn') : ''}`)
        ),
        mk('div', { class: 'bar-wrap', style: 'margin-top:10px' },
          barRow(L('hunger'), pet.hunger, '#f2b84b'),
          barRow(L('thirst'), pet.thirst, '#5ec49f'),
          barRow(L('mood'), pet.mood, '#eb6b56'),
          barRow(L('bond'), Math.min(100, pet.bond), '#c490f5')
        )
      ),
      mk('div', { class: 'btn-row' },
        mk('button', { class: 'btn primary', onClick: () => {
          pet.hunger = Math.min(100, pet.hunger + 22);
          pet.thirst = Math.min(100, pet.thirst + 14);
          pet.mood = Math.min(100, pet.mood + 8);
          pet.bond = Math.min(100, pet.bond + 2);
          state.treats = Math.max(0, state.treats);
          chirp('buy'); saveState(); syncHUD(); openPetSheet(pet);
        } }, L('feed')),
        mk('button', { class: 'btn', onClick: () => {
          pet.mood = Math.min(100, pet.mood + 12);
          pet.bond = Math.min(100, pet.bond + 3);
          const a = actors.get(pet.id);
          if (a) burstHearts(a.x, a.y, 6);
          chirp('pat'); saveState(); openPetSheet(pet);
        } }, L('pat')),
        mk('button', { class: 'btn', onClick: () => {
          const cost = isCat ? 50 : 100;
          if (state.treats < cost) return toast(L('needsTreats'));
          state.treats -= cost;
          pet.sitterUntil = Date.now() + 7 * 86400 * 1000;
          addDiary(`Sitter hired for ${pet.name}`);
          chirp('buy'); saveState(); syncHUD(); openPetSheet(pet);
        } }, `${L('sitter')} (${isCat ? 50 : 100})`)
      ),
      mk('div', { class: 'card card-col' },
        (() => {
          const inp = mk('input', { value: pet.name, maxlength: '16' });
          const btn = mk('button', { class: 'btn', style: 'margin-top:8px', onClick: () => {
            const v = inp.value.trim();
            if (v) { pet.name = v; saveState(); toast(L('saved')); openPetSheet(pet); }
          } }, L('rename'));
          return mk('div', {}, inp, btn);
        })()
      )
    );
  });
}

function openShopSheet() {
  openSheet(L('shop'), (body) => {
    const buyItem = (title, desc, cost, disabled, onBuy, label = L('buy')) =>
      mk('div', { class: 'card' },
        mk('div', { class: 'card-info' }, mk('b', {}, title), mk('small', {}, desc)),
        mk('button', { class: 'btn primary', disabled: disabled ? 'disabled' : null, onClick: () => {
          if (state.treats < cost) return toast(L('needsTreats'));
          state.treats -= cost;
          onBuy();
          chirp('buy'); saveState(); syncHUD(); openShopSheet();
        } }, disabled ? L('owned') : `${label} (${cost})`)
      );

    body.append(
      buyItem(L('catTree'), `Lv ${state.catTreeLevel} / 7`, 40 + state.catTreeLevel * 15, state.catTreeLevel >= 7, () => {
        state.catTreeLevel++;
        addDiary(`Upgraded Cat Tree to Lv ${state.catTreeLevel}`);
      }, L('upgrade')),
      buyItem(L('autoFeeder'), `Lv ${state.autoFeeder} / 5`, 45, state.autoFeeder >= 5, () => {
        state.autoFeeder++;
      }, L('upgrade')),
      buyItem(L('waterTank'), L('thirst'), 50, state.waterTank, () => { state.waterTank = true; }),
      buyItem(L('playhouse'), L('mood'), 90, state.playhouse, () => { state.playhouse = true; }),
      buyItem(L('aquarium'), 'Pixel fish tank', 60, state.aquarium, () => { state.aquarium = true; }),
      buyItem(L('adoptCat'), 'New kitten companion', 80, false, () => {
        const coat = COATS[state.cats.length % COATS.length];
        state.cats.push({ id: 'c' + Date.now(), kind: 'cat', name: coat.name, coat: coat.id, stage: 'kitten', hunger: 90, thirst: 90, mood: 95, bond: 10, sitterUntil: 0 });
        addDiary(`Adopted a ${coat.name} kitten`);
      }, L('adopt')),
      buyItem(L('adoptDog'), '6 breeds (max 4)', 100, state.dogs.length >= 4, () => {
        const br = DOG_BREEDS[state.dogs.length % DOG_BREEDS.length];
        state.dogs.push({ id: 'd' + Date.now(), kind: 'dog', name: br.name, breed: br.id, hunger: 90, thirst: 90, mood: 95, bond: 10, sitterUntil: 0 });
        addDiary(`Adopted a ${br.name} puppy`);
      }, L('adopt'))
    );
  });
}

function openFamilySheet() {
  openSheet(L('family'), (body) => {
    for (const p of allPets()) {
      const sub = p.kind === 'cat' ? `${L(p.stage || 'adult')} · ${p.coat}` : p.breed;
      body.append(mk('div', { class: 'card' },
        mk('div', { class: 'card-info' }, mk('b', {}, p.name), mk('small', {}, `${sub} · ${L('bond')} ${Math.round(p.bond)}`)),
        mk('button', { class: 'btn', onClick: () => openPetSheet(p) }, L('petInfo'))
      ));
    }
    body.append(mk('div', { class: 'card card-col' },
      mk('div', { class: 'card-info' }, mk('b', {}, L('diary'))),
      ...(state.diary || []).map((line) => mk('small', { style: 'color:rgba(247,241,230,.75)' }, line))
    ));
  });
}

function openMoreSheet() {
  openSheet(L('more'), (body) => {
    // Language
    body.append(mk('div', { class: 'card card-col' },
      mk('div', { class: 'card-info' }, mk('b', {}, L('language'))),
      mk('div', { class: 'btn-row', style: 'margin-top:8px' },
        ['en', 'zh', 'zh-Hant'].map((code) =>
          mk('button', { class: `btn${state.lang === code ? ' primary' : ''}`, onClick: () => {
            state.lang = code; saveState(); syncHUD(); openMoreSheet();
          } }, code === 'en' ? 'English' : code === 'zh' ? '简体中文' : '繁體中文')
        )
      )
    ));
    // Themes
    body.append(mk('div', { class: 'card card-col' },
      mk('div', { class: 'card-info' }, mk('b', {}, L('theme'))),
      mk('div', { class: 'btn-row', style: 'margin-top:8px' },
        Object.keys(THEMES).map((id) =>
          mk('button', { class: `btn${state.theme === id ? ' primary' : ''}`, onClick: () => {
            state.theme = id; saveState(); openMoreSheet();
          } }, THEMES[id].name)
        )
      )
    ));
    // Save code import/export (CN1:)
    const area = mk('textarea', { placeholder: 'CN1:...' });
    body.append(mk('div', { class: 'card card-col' },
      mk('div', { class: 'card-info' }, mk('b', {}, `${L('exportCode')} / ${L('importCode')}`)),
      mk('div', { style: 'margin-top:8px' }, area),
      mk('div', { class: 'btn-row', style: 'margin-top:8px' },
        mk('button', { class: 'btn primary', onClick: () => {
          const code = encodeSaveCode(state);
          area.value = code;
          if (navigator.clipboard) navigator.clipboard.writeText(code).catch(() => {});
          toast(L('copyOk'));
        } }, L('exportCode')),
        mk('button', { class: 'btn', onClick: () => {
          try {
            const raw = area.value.trim();
            const data = raw.startsWith(CN_PREFIX) ? decodeSaveCode(raw) : JSON.parse(raw);
            if (!data || typeof data !== 'object') throw new Error('invalid');
            if (typeof data.fishTreats === 'number') state.treats = data.fishTreats;
            if (typeof data.treats === 'number') state.treats = data.treats;
            if (Array.isArray(data.cats)) state.cats = data.cats;
            if (Array.isArray(data.dogs)) state.dogs = data.dogs;
            if (typeof data.catTreeLevel === 'number') state.catTreeLevel = data.catTreeLevel;
            saveState(); syncHUD(); toast(L('importOk'));
          } catch {
            toast(L('importBad'));
          }
        } }, L('importCode')),
        mk('button', { class: 'btn coral', onClick: () => {
          state = defaultState(); actors.clear(); saveState(); syncHUD(); closeSheet(); toast(L('saved'));
        } }, L('reset'))
      )
    ));
  });
}

/* ---------- HUD & Tab Bar ---------- */
function syncHUD() {
  document.getElementById('stat-treats').textContent = Math.floor(state.treats);
  document.getElementById('lbl-treats').textContent = L('treats');
  document.getElementById('stat-pets').textContent = allPets().length;
  document.getElementById('lbl-pets').textContent = L('pets');
  const tidy = document.getElementById('btn-tidy');
  tidy.textContent = L('tidy');
  tidy.classList.toggle('on', !!state.tidyMode);
  tidy.setAttribute('aria-pressed', state.tidyMode ? 'true' : 'false');
  const snd = document.getElementById('btn-sound');
  snd.textContent = L('sound');
  snd.classList.toggle('on', !!state.sound);
  snd.setAttribute('aria-pressed', state.sound ? 'true' : 'false');
  document.getElementById('sheet-close').textContent = L('close');
  for (const b of document.querySelectorAll('.tab')) {
    b.textContent = L(b.dataset.tab);
  }
}

function setActiveTab(name) {
  for (const b of document.querySelectorAll('.tab')) {
    b.classList.toggle('on', b.dataset.tab === name);
  }
}

document.getElementById('btn-tidy').addEventListener('click', () => {
  unlockAudio();
  state.tidyMode = !state.tidyMode;
  chirp('tap'); saveState(); syncHUD();
});
document.getElementById('btn-sound').addEventListener('click', () => {
  state.sound = !state.sound;
  if (state.sound) { unlockAudio(); chirp('tap'); }
  saveState(); syncHUD();
});
for (const b of document.querySelectorAll('.tab')) {
  b.addEventListener('click', () => {
    unlockAudio();
    const tab = b.dataset.tab;
    setActiveTab(tab);
    if (tab === 'room') { view = 'room'; closeSheet(); }
    else if (tab === 'walk') { view = 'walk'; ball.active = false; closeSheet(); toast(L('walkTip')); }
    else if (tab === 'shop') openShopSheet();
    else if (tab === 'family') openFamilySheet();
    else if (tab === 'more') openMoreSheet();
  });
}

/* ---------- Canvas Resize & Input ---------- */
function resize() {
  const dpr = Math.min(2, window.devicePixelRatio || 1);
  W = window.innerWidth;
  H = window.innerHeight;
  canvas.width = Math.round(W * dpr);
  canvas.height = Math.round(H * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
}
window.addEventListener('resize', resize);
resize();

let drag = null;
canvas.addEventListener('pointerdown', (e) => {
  unlockAudio();
  drag = { x: e.clientX, y: e.clientY, t: performance.now() };
});
canvas.addEventListener('pointerup', (e) => {
  if (!drag) return;
  const dx = e.clientX - drag.x;
  const dy = e.clientY - drag.y;
  const dist = Math.hypot(dx, dy);
  drag = null;

  if (view === 'walk') {
    ball.x = e.clientX / W;
    ball.y = Math.min(0.76, e.clientY / H);
    ball.vx = Math.max(-0.9, Math.min(0.9, dx * 0.008 || 0.38));
    ball.vy = -0.35 + Math.max(-0.5, dy * 0.004);
    ball.active = true;
    chirp('pat');
    return;
  }

  if (dist > 26) {
    toy.x = e.clientX / W;
    toy.y = e.clientY / H;
    toy.vx = dx * 0.01;
    toy.vy = dy * 0.01 - 0.15;
    chirp('tap');
    return;
  }

  // Hit-test pets
  const pets = allPets();
  for (let i = pets.length - 1; i >= 0; i--) {
    const p = pets[i];
    const a = actors.get(p.id);
    if (!a) continue;
    if (Math.hypot(e.clientX - a.x * W, e.clientY - (a.y * H - 18)) < 34) {
      p.mood = Math.min(100, p.mood + 6);
      p.bond = Math.min(100, p.bond + 1);
      burstHearts(a.x, a.y, 4);
      chirp('pat');
      saveState();
      openPetSheet(p);
      return;
    }
  }
});

// Left-edge swipe guard so iOS doesn't trigger back navigation
canvas.addEventListener('touchstart', (e) => {
  if (e.touches.length === 1 && e.touches[0].clientX <= 22) e.preventDefault();
}, { passive: false });

document.addEventListener('visibilitychange', () => {
  if (document.hidden) saveState();
  else if (state.sound && audioCtx && audioCtx.state === 'suspended') audioCtx.resume().catch(() => {});
});
window.addEventListener('pagehide', saveState);

if (navigator.storage && navigator.storage.persist && (window.matchMedia('(display-mode: standalone)').matches || navigator.standalone)) {
  navigator.storage.persist().catch(() => {});
}

/* ---------- Drawing Helpers ---------- */
function drawPet(x, y, pal, dir, scale, bob, isDog) {
  ctx.save();
  ctx.translate(x, y + bob);
  ctx.scale(dir * scale, scale);
  // Shadow
  ctx.fillStyle = 'rgba(0,0,0,0.24)';
  ctx.beginPath(); ctx.ellipse(0, 2, 20, 6, 0, 0, Math.PI * 2); ctx.fill();
  // Tail
  ctx.fillStyle = pal.ear;
  ctx.fillRect(-24, -18, 8, isDog ? 6 : 14);
  // Body
  ctx.fillStyle = pal.body;
  ctx.fillRect(-16, -24, 32, 22);
  ctx.fillStyle = pal.belly;
  ctx.fillRect(-8, -14, 16, 12);
  // Legs
  ctx.fillStyle = pal.body;
  ctx.fillRect(-13, -4, 7, 6);
  ctx.fillRect(6, -4, 7, 6);
  // Head
  ctx.fillStyle = pal.body;
  ctx.fillRect(-10, -40, 26, 20);
  // Ears
  ctx.fillStyle = pal.ear;
  ctx.fillRect(-10, -46, 7, 8);
  ctx.fillRect(9, -46, 7, 8);
  // Eyes & nose
  ctx.fillStyle = '#1d1720';
  ctx.fillRect(2, -33, 3, 4);
  ctx.fillRect(10, -33, 3, 4);
  ctx.fillStyle = '#eb6b56';
  ctx.fillRect(6, -28, 4, 3);
  ctx.restore();
}

function drawRoom(dt, t) {
  const th = THEMES[state.theme] || THEMES.wood;
  const floorY = H * 0.72;
  ctx.fillStyle = th.wall;
  ctx.fillRect(0, 0, W, floorY);
  // Window with time-of-day sky
  const hr = new Date().getHours();
  const night = hr < 6 || hr >= 19;
  const wx = W * 0.5 - 58, wy = H * 0.17;
  ctx.fillStyle = night ? '#1b2238' : '#78b8e6';
  ctx.fillRect(wx, wy, 116, 86);
  ctx.strokeStyle = th.trim; ctx.lineWidth = 6; ctx.strokeRect(wx, wy, 116, 86);
  ctx.beginPath(); ctx.moveTo(wx + 58, wy); ctx.lineTo(wx + 58, wy + 86); ctx.moveTo(wx, wy + 43); ctx.lineTo(wx + 116, wy + 43); ctx.stroke();
  if (night) {
    ctx.fillStyle = '#fff5cc';
    ctx.beginPath(); ctx.arc(wx + 86, wy + 24, 12, 0, Math.PI * 2); ctx.fill();
  }
  // Floor
  ctx.fillStyle = th.floor;
  ctx.fillRect(0, floorY, W, H - floorY);
  ctx.fillStyle = th.trim;
  ctx.fillRect(0, floorY - 4, W, 8);
  // Rug
  ctx.fillStyle = th.rug;
  ctx.beginPath(); ctx.ellipse(W * 0.5, floorY + 26, Math.min(180, W * 0.36), 24, 0, 0, Math.PI * 2); ctx.fill();

  // Aquarium
  if (state.aquarium) {
    const ax = W * 0.1, ay = floorY - 76;
    ctx.fillStyle = '#2c6b87'; ctx.fillRect(ax, ay, 84, 52);
    ctx.strokeStyle = '#d9d2c5'; ctx.lineWidth = 3; ctx.strokeRect(ax, ay, 84, 52);
    for (const f of fish) {
      f.x += f.dir * dt * 0.25;
      if (f.x > 0.85 || f.x < 0.12) f.dir *= -1;
      ctx.fillStyle = f.c;
      ctx.fillRect(ax + f.x * 74, ay + f.y * 42, 8, 4);
    }
  }

  // 7-piece Cat Tree
  const tx = W * 0.78;
  ctx.fillStyle = '#8a684d';
  if (state.catTreeLevel >= 1) ctx.fillRect(tx - 38, floorY - 12, 76, 12);
  if (state.catTreeLevel >= 2) ctx.fillRect(tx - 8, floorY - 82, 16, 70);
  if (state.catTreeLevel >= 3) ctx.fillRect(tx - 36, floorY - 90, 72, 10);
  if (state.catTreeLevel >= 4) ctx.fillRect(tx + 12, floorY - 140, 12, 50);
  if (state.catTreeLevel >= 5) { ctx.fillStyle = '#c49b76'; ctx.fillRect(tx - 32, floorY - 134, 42, 34); }
  if (state.catTreeLevel >= 6) { ctx.fillStyle = '#eb6b56'; ctx.fillRect(tx - 34, floorY - 160, 56, 12); }
  if (state.catTreeLevel >= 7) { ctx.fillStyle = '#f2b84b'; ctx.beginPath(); ctx.arc(tx - 6, floorY - 178, 12, 0, Math.PI * 2); ctx.fill(); }

  // Toy physics
  if (!state.tidyMode) {
    toy.vy += 0.9 * dt;
    toy.x += toy.vx * dt;
    toy.y += toy.vy * dt;
    if (toy.y > 0.76) { toy.y = 0.76; toy.vy *= -0.55; toy.vx *= 0.88; }
    if (toy.x < 0.06 || toy.x > 0.94) { toy.vx *= -0.7; toy.x = Math.max(0.06, Math.min(0.94, toy.x)); }
    ctx.fillStyle = toy.color;
    ctx.beginPath(); ctx.arc(toy.x * W, toy.y * H, toy.r, 0, Math.PI * 2); ctx.fill();
  }

  // Pets
  const pets = allPets();
  pets.forEach((p, idx) => {
    const a = ensureActor(p, idx);
    if (state.tidyMode) {
      a.tx = 0.16 + (idx / Math.max(1, pets.length - 1 || 1)) * 0.68;
      a.x += (a.tx - a.x) * Math.min(1, dt * 4);
      a.act = 'idle';
    } else {
      a.timer -= dt;
      if (a.timer <= 0) {
        a.tx = 0.12 + Math.random() * 0.76;
        a.timer = 2 + Math.random() * 3.5;
      }
      const diff = a.tx - a.x;
      if (Math.abs(diff) > 0.01) {
        a.dir = diff > 0 ? 1 : -1;
        a.x += a.dir * Math.min(Math.abs(diff), dt * 0.11);
      }
    }
    const pal = p.kind === 'cat'
      ? (COATS.find((c) => c.id === p.coat) || COATS[0])
      : (DOG_BREEDS.find((d) => d.id === p.breed) || DOG_BREEDS[0]);
    const scale = p.kind === 'cat' && p.stage === 'kitten' ? 0.78 : 1.05;
    const bob = Math.sin(t * 5 + a.phase) * (state.tidyMode ? 1 : 2.5);
    drawPet(a.x * W, floorY + 12 + (idx % 2) * 14, pal, a.dir, scale, bob, p.kind === 'dog');
  });
}

function drawWalk(dt, t) {
  const groundY = H * 0.72;
  ctx.fillStyle = '#78b8e6'; ctx.fillRect(0, 0, W, groundY);
  ctx.fillStyle = '#7cc576'; ctx.fillRect(0, groundY, W, H - groundY);
  // Ball physics
  if (ball.active) {
    ball.vy += 1.05 * dt;
    ball.x += ball.vx * dt;
    ball.y += ball.vy * dt;
    if (ball.y > 0.75) { ball.y = 0.75; ball.vy *= -0.52; ball.vx *= 0.86; }
    if (ball.x < 0.05 || ball.x > 0.95) { ball.vx *= -0.7; ball.x = Math.max(0.05, Math.min(0.95, ball.x)); }
    ctx.fillStyle = '#f2e84b';
    ctx.beginPath(); ctx.arc(ball.x * W, ball.y * H, ball.r, 0, Math.PI * 2); ctx.fill();
  }
  const dog = state.dogs[0] || { breed: 'shiba', name: 'Kiko' };
  const pal = DOG_BREEDS.find((d) => d.id === dog.breed) || DOG_BREEDS[0];
  const targetX = ball.active ? ball.x : 0.25;
  const diff = targetX - walkDog.x;
  const dir = diff >= 0 ? 1 : -1;
  if (Math.abs(diff) > 0.025) walkDog.x += dir * dt * 0.34;
  else if (ball.active) {
    ball.active = false;
    state.treats += 12;
    burstHearts(walkDog.x, 0.72, 6);
    chirp('buy'); saveState(); syncHUD(); toast(L('catchBonus'));
  }
  drawPet(walkDog.x * W, groundY + 12, pal, dir, 1.25, Math.abs(diff) > 0.025 ? Math.sin(t * 14) * 5 : 0, true);
}

let last = performance.now();
function loop(now) {
  requestAnimationFrame(loop);
  const dt = Math.min(0.05, (now - last) / 1000);
  last = now;
  const t = now / 1000;
  if (view === 'walk') drawWalk(dt, t);
  else drawRoom(dt, t);

  // Heart particles
  for (let i = particles.length - 1; i >= 0; i--) {
    const pt = particles[i];
    pt.y += pt.vy * dt;
    pt.life -= dt;
    if (pt.life <= 0) { particles.splice(i, 1); continue; }
    ctx.fillStyle = `rgba(235, 107, 86, ${Math.min(1, pt.life)})`;
    ctx.beginPath(); ctx.arc(pt.x, pt.y, 4, 0, Math.PI * 2); ctx.fill();
  }
}

syncHUD();
requestAnimationFrame(loop);
