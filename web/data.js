// CatNest Mobile PWA — Exact desktop catalogs, palettes, rules, and trilingual L10n.

export const INK = {
  clear: 0,
  outline: 1, base: 2, stripe: 3, shade: 4, white: 5, whiteShade: 6,
  eye: 7, lid: 8, nose: 9, innerEar: 10, blush: 11, tongue: 12,
  bowl: 13, bowlDark: 14, bowlRim: 15, food: 16, foodLight: 17,
  heart: 18, heartLight: 19, zzz: 20,
  yarn: 21, yarnDark: 22, yarnLight: 23,
  gold: 24, goldDark: 25, goldLight: 26,
  mouseGray: 27, mouseDark: 28, pink: 29,
  wood: 30, woodDark: 31, woodLight: 32, knob: 33,
  feather1: 34, feather2: 35, feather3: 36,
  laserBody: 37, laserRed: 38, laserGlow: 39,
  cardboard: 40, cardboardDark: 41, cardboardLight: 42,
  sisal: 43, sisalDark: 44,
  fishBlue: 45, fishOrange: 46, fishLight: 47,
  leaf: 48, leafDark: 49, cloth: 50, clothDark: 51,
  plastic: 52, plasticDark: 53, bubble: 54, bubbleShine: 55,
  shelf: 56, shelfDark: 57, slot: 58, sparkle: 59, note: 60,
  fur: 61, furShade: 62, furCream: 63, dogNose: 64, collar: 65, collarTag: 66,
  sky: 67, skyLight: 68, cloud: 69, cloudShade: 70, hill: 71, hillDark: 72,
  grass: 73, grassDark: 74, grassLight: 75,
  dirt: 76, dirtDark: 77, flowerY: 78, flowerW: 79, flowerP: 80,
  trunk: 81, trunkDark: 82, ball: 83, ballLine: 84,
  accessoryPrimary: 85, accessoryAccent: 86,
};

export function hexToRGB(hex) {
  return [(hex >> 16) & 255, (hex >> 8) & 255, hex & 255];
}

export function scaleRGB([r, g, b], f) {
  return [Math.min(255, Math.round(r * f)), Math.min(255, Math.round(g * f)), Math.min(255, Math.round(b * f))];
}

export function rgbToHex([r, g, b]) {
  return `#${((1 << 24) + (r << 16) + (g << 8) + b).toString(16).slice(1)}`;
}

export function luminance([r, g, b]) {
  return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
}

export function mixHex(a, b, t) {
  const k = Math.max(0, Math.min(1, t));
  const ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
  const br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
  return ((Math.round(ar + (br - ar) * k) << 16) |
    (Math.round(ag + (bg - ag) * k) << 8) |
    Math.round(ab + (bb - ab) * k));
}

export const FUR_COLORS = {
  black: { hex: 0x3D3A44, stripeHex: 0x2A2830, en: 'Black', zhHans: '黑色', zhHant: '黑色' },
  gray: { hex: 0x8D97A8, stripeHex: 0x667085, en: 'Blue Gray', zhHans: '蓝灰色', zhHant: '藍灰色' },
  orange: { hex: 0xF0A04B, stripeHex: 0xC46F2A, en: 'Orange', zhHans: '橘色', zhHant: '橘色' },
  cream: { hex: 0xF4DBB0, stripeHex: 0xDDAE76, en: 'Cream', zhHans: '奶油色', zhHant: '奶油色' },
  chocolate: { hex: 0x8C5B3A, stripeHex: 0x603C25, en: 'Chocolate', zhHans: '巧克力色', zhHant: '巧克力色' },
};

export const COAT_PATTERNS = {
  solid: { en: 'Solid', zhHans: '纯色', zhHant: '純色' },
  tabby: { en: 'Tabby', zhHans: '虎斑', zhHant: '虎斑' },
  spotted: { en: 'Spotted', zhHans: '豹纹点点', zhHant: '豹紋點點' },
  tuxedo: { en: 'Tuxedo', zhHans: '礼服', zhHant: '禮服' },
  calico: { en: 'Calico', zhHans: '三花', zhHant: '三花' },
  colorpoint: { en: 'Colorpoint', zhHans: '重点色', zhHant: '重點色' },
};

export const EYE_COLORS = {
  standard: { hex: null, en: 'Classic', zhHans: '经典', zhHant: '經典' },
  amber: { hex: 0xE6A12E, en: 'Amber', zhHans: '琥珀', zhHant: '琥珀' },
  emerald: { hex: 0x3FB87B, en: 'Emerald', zhHans: '翡翠绿', zhHant: '翡翠綠' },
  sky: { hex: 0x58B4F2, en: 'Sky Blue', zhHans: '天空蓝', zhHant: '天空藍' },
  odd: { hex: 0x58B4F2, hex2: 0xE6A12E, en: 'Odd-Eyed', zhHans: '异瞳', zhHant: '異瞳' },
};

export const EAR_STYLES = ['pointed', 'folded'];
export const TAIL_STYLES = ['standard', 'fluffy', 'bobtail'];

export const ACCESSORIES = {
  redCollar: { price: 35, primary: 0xD94B5A, accent: 0xFFE27A, head: false, en: 'Red Collar', zhHans: '红项圈', zhHant: '紅項圈' },
  goldBell: { price: 45, primary: 0xF2C14E, accent: 0xFFE27A, head: false, en: 'Gold Bell', zhHans: '金铃铛', zhHant: '金鈴鐺' },
  bowTie: { price: 55, primary: 0xD94B5A, accent: 0xFAF0E6, head: false, en: 'Bow Tie', zhHans: '小领结', zhHant: '小領結' },
  bandana: { price: 60, primary: 0x4E8CD6, accent: 0x9BC7F5, head: false, en: 'Bandana', zhHans: '三角巾', zhHant: '三角巾' },
  leafHat: { price: 70, primary: 0x5DAE52, accent: 0x9EE08A, head: true, en: 'Leaf Hat', zhHans: '树叶帽', zhHant: '樹葉帽' },
  knitScarf: { price: 80, primary: 0xE67E45, accent: 0xF7C68E, head: false, en: 'Knit Scarf', zhHans: '针织围巾', zhHant: '針織圍巾' },
  pixelGlasses: { price: 95, primary: 0x262933, accent: 0x8ED8F8, head: true, en: 'Pixel Glasses', zhHans: '像素墨镜', zhHant: '像素墨鏡' },
  inkRibbon: { price: 100, primary: 0x3D4652, accent: 0xD8E1EB, head: true, en: 'Ink Ribbon', zhHans: '水墨发带', zhHant: '水墨髮帶' },
  tinyCrown: { price: 140, primary: 0xF2C14E, accent: 0xFF5C7C, head: true, en: 'Tiny Crown', zhHans: '小皇冠', zhHant: '小皇冠' },
  santaSuit: { price: 0, primary: 0xD6303C, accent: 0xFFFFFF, head: true, limited: true, en: 'Santa Suit', zhHans: '圣诞服', zhHant: '聖誕服' },
};

export const ROOM_THEMES = {
  classicWood: {
    price: 0, en: 'Classic Wood', zhHans: '原木经典', zhHant: '原木經典',
    wood: 0xB07A4F, woodDark: 0x7E5131, woodLight: 0xD29A68,
    shelf: 0x4A3020, shelfDark: 0x2E1E14, slot: 0x5C3D26,
    cloth: 0xE8D7B0, clothDark: 0xB8A27A, knob: 0xF2C14E,
    wall: 0xF2E3C6, wallStripe: 0xEAD6B2, wallDot: 0xE0C79C,
    rug: 0xC9544D, rugDark: 0xA23F3A,
  },
  inkBamboo: {
    price: 120, en: 'Ink & Bamboo', zhHans: '水墨竹影', zhHant: '水墨竹影',
    wood: 0x5B7A5E, woodDark: 0x3A5240, woodLight: 0x82A684,
    shelf: 0x29382E, shelfDark: 0x1B2620, slot: 0x35493C,
    cloth: 0xDDE5D5, clothDark: 0xAEBFA6, knob: 0xE5D39E,
    wall: 0xE6EDE0, wallStripe: 0xD9E3D1, wallDot: 0xB9CBB0,
    rug: 0x6E8F6A, rugDark: 0x4F6E4C,
  },
  pastelStudio: {
    price: 140, en: 'Pastel Studio', zhHans: '奶油画室', zhHant: '奶油畫室',
    wood: 0xD8A7B1, woodDark: 0xB07B88, woodLight: 0xF0CCD4,
    shelf: 0x7A5763, shelfDark: 0x593E48, slot: 0x916B78,
    cloth: 0xFFF2E6, clothDark: 0xE2CBB8, knob: 0xFFE29A,
    wall: 0xFBE7EC, wallStripe: 0xF5D8E0, wallDot: 0xE9BFCB,
    rug: 0x9FC6E8, rugDark: 0x7AA7CF,
  },
  nightLantern: {
    price: 160, en: 'Night Lantern', zhHans: '夜灯暖居', zhHant: '夜燈暖居',
    wood: 0x6A4C3E, woodDark: 0x432E25, woodLight: 0x8F6855,
    shelf: 0x2B1E1A, shelfDark: 0x1A1210, slot: 0x3D2A24,
    cloth: 0xE6C28A, clothDark: 0xB88E56, knob: 0xFFBC42,
    wall: 0x5A4655, wallStripe: 0x524050, wallDot: 0x6E5868,
    rug: 0x8C3B3B, rugDark: 0x6B2B2B,
  },
  christmas: {
    price: 160, en: 'Christmas Cabin', zhHans: '圣诞小屋', zhHant: '聖誕小屋',
    wood: 0x8E4B36, woodDark: 0x5F2E22, woodLight: 0xB5694D,
    shelf: 0x3A2019, shelfDark: 0x26140F, slot: 0x4E2C22,
    cloth: 0xF4E9DA, clothDark: 0xCDB9A2, knob: 0xF2C14E,
    wall: 0x3F6B52, wallStripe: 0x396249, wallDot: 0xE9DFC8,
    rug: 0xB93A3A, rugDark: 0x8F2A2A,
  },
  sakura: {
    price: 150, en: 'Sakura', zhHans: '樱花', zhHant: '櫻花',
    wood: 0xC98F8A, woodDark: 0x9A6360, woodLight: 0xE8B8B0,
    shelf: 0x6B4448, shelfDark: 0x4A2E32, slot: 0x825A5E,
    cloth: 0xFFF0F2, clothDark: 0xE6C6CC, knob: 0xFFB7C9,
    wall: 0xFFF1F3, wallStripe: 0xFDE6EA, wallDot: 0xF4A9BC,
    rug: 0xE58CA3, rugDark: 0xC46C85,
  },
  ocean: {
    price: 150, en: 'Ocean', zhHans: '海洋', zhHant: '海洋',
    wood: 0x4F86A6, woodDark: 0x345F7C, woodLight: 0x7DB3CE,
    shelf: 0x24465C, shelfDark: 0x173141, slot: 0x32596F,
    cloth: 0xE4F3F5, clothDark: 0xB4D2D8, knob: 0xFFD98A,
    wall: 0xCFE9F2, wallStripe: 0xC2E1EC, wallDot: 0x86BFD6,
    rug: 0x2F7FA3, rugDark: 0x22627F,
  },
  starryNight: {
    price: 180, en: 'Starry Night', zhHans: '星空', zhHant: '星空',
    wood: 0x4C4A80, woodDark: 0x312F58, woodLight: 0x706DAE,
    shelf: 0x211F3D, shelfDark: 0x15142A, slot: 0x2E2C52,
    cloth: 0xDAD6F2, clothDark: 0xA9A3D0, knob: 0xFFE066,
    wall: 0x2E2D55, wallStripe: 0x29284D, wallDot: 0xF2DF8E,
    rug: 0x6A4FA0, rugDark: 0x4F3A7C,
  },
};

export function getSkyPhase(date = new Date()) {
  const m = date.getHours() * 60 + date.getMinutes();
  if (m >= 300 && m < 420) return 'dawn';
  if (m >= 420 && m < 1050) return 'day';
  if (m >= 1050 && m < 1170) return 'sunset';
  return 'night';
}

export function getRoomColors(themeId = 'classicWood', phase = getSkyPhase()) {
  const t = ROOM_THEMES[themeId] || ROOM_THEMES.classicWood;
  let skyTop = 0x6FB7F0, skyBottom = 0xBFE4FA, hill = 0x8CCB7A, hillDark = 0x6CB264, sun = 0xFFE066;
  if (phase === 'dawn') { skyTop = 0x8FA9DC; skyBottom = 0xF7C6A3; hill = 0x8A86A8; hillDark = 0x6C6890; sun = 0xFFD98A; }
  if (phase === 'sunset') { skyTop = 0x6B5BA8; skyBottom = 0xF59A5B; hill = 0x6E5A80; hillDark = 0x54446A; sun = 0xFF8C42; }
  if (phase === 'night') { skyTop = 0x0E1633; skyBottom = 0x2A3466; hill = 0x1E2A4A; hillDark = 0x16203A; sun = 0xF4F1D0; }
  return { ...t, rugTrim: t.knob, skyTop, skyBottom, hill, hillDark, sun, phase };
}

export function makePalette(coat = { base: 'orange' }, accessory = null, themeId = 'classicWood') {
  const fc = FUR_COLORS[coat?.base] || FUR_COLORS.orange;
  const base = hexToRGB(fc.hex);
  const dark = luminance(base) < 0.35;
  const t = ROOM_THEMES[themeId] || ROOM_THEMES.classicWood;
  const acc = accessory ? ACCESSORIES[accessory] : null;
  const p = new Array(87);
  const set = (k, hex) => { p[k] = hexToRGB(hex); };
  p[INK.clear] = [0, 0, 0];
  set(INK.outline, dark ? 0x16131A : 0x2B2228);
  p[INK.base] = base;
  set(INK.stripe, fc.stripeHex);
  p[INK.shade] = scaleRGB(base, 0.84);
  set(INK.white, 0xFAF7F2);
  set(INK.whiteShade, 0xDCD6CC);
  set(INK.eye, dark ? 0xE9C46A : 0x2B2228);
  set(INK.lid, dark ? 0x8A8494 : 0x2B2228);
  set(INK.nose, 0xE7849A);
  set(INK.innerEar, 0xEFA3B0);
  set(INK.blush, 0xF5B3BC);
  set(INK.tongue, 0xF0617F);
  set(INK.bowl, 0x4F86C6);
  set(INK.bowlDark, 0x3866A3);
  set(INK.bowlRim, 0x8DB6E6);
  set(INK.food, 0xA8642E);
  set(INK.foodLight, 0xD08A48);
  set(INK.heart, 0xFF5C7C);
  set(INK.heartLight, 0xFFC2CE);
  set(INK.zzz, 0xD6DEF7);
  set(INK.yarn, 0xE5677D); set(INK.yarnDark, 0xB9445C); set(INK.yarnLight, 0xF6A3B2);
  set(INK.gold, 0xF2C14E); set(INK.goldDark, 0xC48A1E); set(INK.goldLight, 0xFFE9A6);
  set(INK.mouseGray, 0x9C9AA5); set(INK.mouseDark, 0x6E6C78); set(INK.pink, 0xF29BB0);
  set(INK.wood, t.wood); set(INK.woodDark, t.woodDark); set(INK.woodLight, t.woodLight); set(INK.knob, t.knob);
  set(INK.feather1, 0x8E6CE0); set(INK.feather2, 0x4CC3B5); set(INK.feather3, 0xF06A9B);
  set(INK.laserBody, 0x3A3F4B); set(INK.laserRed, 0xFF3B3B); set(INK.laserGlow, 0xFF9A9A);
  set(INK.cardboard, 0xC99B62); set(INK.cardboardDark, 0x9C7244); set(INK.cardboardLight, 0xE2BE8A);
  set(INK.sisal, 0xD8C29A); set(INK.sisalDark, 0xA88F63);
  set(INK.fishBlue, 0x5AA9E6); set(INK.fishOrange, 0xF39A3D); set(INK.fishLight, 0xCFE8FA);
  set(INK.leaf, 0x6FBF5B); set(INK.leafDark, 0x3E8A3A); set(INK.cloth, t.cloth); set(INK.clothDark, t.clothDark);
  set(INK.plastic, 0x57A0D3); set(INK.plasticDark, 0x3A73A0); set(INK.bubble, 0xBFE9FF); set(INK.bubbleShine, 0xFFFFFF);
  set(INK.shelf, t.shelf); set(INK.shelfDark, t.shelfDark); set(INK.slot, t.slot);
  set(INK.sparkle, 0xFFE066); set(INK.note, 0x6A5AD0);
  set(INK.fur, 0xFFFBF3); set(INK.furShade, 0xEADCC6); set(INK.furCream, 0xF6DDB8);
  set(INK.dogNose, 0x4A3530); set(INK.collar, 0xE0414F); set(INK.collarTag, 0xF2C14E);
  set(INK.sky, 0x9FD4F5); set(INK.skyLight, 0xC9E8FA); set(INK.cloud, 0xFFFFFF); set(INK.cloudShade, 0xDCEEFA);
  set(INK.hill, 0x8CCB7A); set(INK.hillDark, 0x6CB264); set(INK.grass, 0x79C25B); set(INK.grassDark, 0x58A447); set(INK.grassLight, 0x9AD872);
  set(INK.dirt, 0xD8B98A); set(INK.dirtDark, 0xBF9C6C); set(INK.flowerY, 0xFFD447); set(INK.flowerW, 0xFFF8F0); set(INK.flowerP, 0xF59AC0);
  set(INK.trunk, 0x8A5A3B); set(INK.trunkDark, 0x6A4129); set(INK.ball, 0xD7F05A); set(INK.ballLine, 0xF8FFE0);
  set(INK.accessoryPrimary, acc ? acc.primary : 0xD94B5A);
  set(INK.accessoryAccent, acc ? acc.accent : 0xF2C14E);
  return p;
}

export const TOY_ORDER = ['yarn', 'bell', 'mouse', 'wand', 'laser', 'box', 'scratcher', 'fish', 'catnip', 'bubbles'];
export const TOY_UNLOCK_PRICES = [0, 0, 40, 60, 80, 100, 120, 150, 180, 220];
export const TOY_INFO = {
  yarn: { en: 'Yarn Ball', zhHans: '毛线球', zhHant: '毛線球', bounce: 0.3, w: 20, h: 14 },
  bell: { en: 'Bell Ball', zhHans: '铃铛球', zhHant: '鈴鐺球', bounce: 0.55, w: 14, h: 22 },
  mouse: { en: 'Wind-up Mouse', zhHans: '发条老鼠', zhHant: '發條老鼠', bounce: 0.2, w: 20, h: 10 },
  wand: { en: 'Feather Wand', zhHans: '逗猫棒', zhHant: '逗貓棒', bounce: 0, w: 26, h: 30 },
  laser: { en: 'Laser Pointer', zhHans: '激光笔', zhHant: '雷射筆', bounce: 0, w: 14, h: 8 },
  box: { en: 'Cardboard Box', zhHans: '纸箱', zhHant: '紙箱', bounce: 0, w: 28, h: 18 },
  scratcher: { en: 'Scratching Post', zhHans: '猫抓柱', zhHant: '貓抓柱', bounce: 0, w: 18, h: 26 },
  fish: { en: 'Fish Plush', zhHans: '小鱼玩偶', zhHant: '小魚玩偶', bounce: 0.2, w: 18, h: 12 },
  catnip: { en: 'Catnip Pouch', zhHans: '猫薄荷包', zhHant: '貓薄荷包', bounce: 0.2, w: 16, h: 24 },
  bubbles: { en: 'Bubble Machine', zhHans: '泡泡机', zhHant: '泡泡機', bounce: 0, w: 34, h: 36 },
};

export const FEEDER_PRICES = [80, 120, 180, 260, 360];
export const FEEDER_CAPACITY = [0, 4, 8, 12, 18, 25];
export const TANK_PRICES = [70, 120, 180];
export const CAT_TREE_PRICES = [50, 80, 120, 170, 230, 300, 380];
export const CAT_TREE_PIECE_NAMES = [
  { en: 'base & scratching post', zhHans: '底座和磨爪柱', zhHant: '底座和磨爪柱' },
  { en: 'cat condo', zhHans: '小猫窝', zhHant: '小貓窩' },
  { en: 'hammock deck', zhHans: '吊床平台', zhHant: '吊床平台' },
  { en: 'pom-pom deck', zhHans: '毛球平台', zhHant: '毛球平台' },
  { en: 'lookout', zhHans: '瞭望台', zhHant: '瞭望台' },
  { en: 'cushion bed', zhHans: '软垫床', zhHant: '軟墊床' },
  { en: 'crown perch', zhHans: '猫王冠顶台', zhHant: '貓王冠頂台' },
];

export const TREAT_PRICE = 30;
export const TREATS_PER_DAY = 3;
export const CATNIP_PRICE = 25;
export const CATNIP_COOLDOWN = 180;
export const RENAME_CARD_PRICE = 50;
export const DOG_PRICES = [150, 200, 260, 330];
export const MAX_DOGS = 4;
export const DOG_HOUSE_PRICES = [120, 180, 260];
export const SNAKE_PRICES = [120, 170, 230];
export const MAX_SNAKES = 3;
export const TIGER_PRICES = [300, 400];
export const MAX_TIGERS = 2;
export const MAX_CRITTERS_EACH = 2;
export const BIRD_PRICES = [80, 110];
export const HAMSTER_PRICES = [90, 120];
export const AQUARIUM_PRICES = [150, 220, 320];
export const AQUARIUM_CAPS = [3, 5, 8];
export const SITTER_PRICES = { cat: 50, dog: 100, snake: 50, tiger: 100, bird: 50, hamster: 50 };

export const DOG_BREEDS = {
  pomeranian: { en: 'Pomeranian', zhHans: '博美', zhHant: '博美', fur: 0xF4B76A, shade: 0xC98842, cream: 0xFFF2DC, ears: 'small', tail: 'curl', marks: 'none', fluffy: true, legs: 3, extra: 0 },
  shiba: { en: 'Shiba Inu', zhHans: '柴犬', zhHant: '柴犬', fur: 0xE29B4D, shade: 0xB8732F, cream: 0xFFF5E4, ears: 'big', tail: 'curl', marks: 'bib', fluffy: false, legs: 3, extra: 1 },
  husky: { en: 'Husky', zhHans: '哈士奇', zhHant: '哈士奇', fur: 0x6E7887, shade: 0x49515E, cream: 0xF5F7FA, ears: 'big', tail: 'plume', marks: 'mask', fluffy: false, legs: 4, extra: 2 },
  corgi: { en: 'Corgi', zhHans: '柯基', zhHant: '柯基', fur: 0xE6A14E, shade: 0xBD782E, cream: 0xFFF8EB, ears: 'big', tail: 'stub', marks: 'bib', fluffy: false, legs: 2, extra: 2 },
  bichon: { en: 'Bichon', zhHans: '比熊', zhHant: '比熊', fur: 0xFFFDF8, shade: 0xE2D6C3, cream: 0xFFFFFF, ears: 'floppy', tail: 'curl', marks: 'none', fluffy: true, legs: 3, extra: 0 },
  dachshund: { en: 'Dachshund', zhHans: '腊肠', zhHant: '臘腸', fur: 0x8F5634, shade: 0x633820, cream: 0xC98A5B, ears: 'floppy', tail: 'thin', marks: 'none', fluffy: false, legs: 2, extra: 4 },
};

export const SNAKE_SPECIES = {
  cornSnake: { en: 'Corn Snake', zhHans: '玉米蛇', zhHant: '玉米蛇', base: 0xE88D4F, pattern: 0xB84A2F, belly: 0xF7E3C6 },
  ballPython: { en: 'Ball Python', zhHans: '球蟒', zhHant: '球蟒', base: 0xB88B4A, pattern: 0x4E3622, belly: 0xF0DFC2 },
  milkSnake: { en: 'Milk Snake', zhHans: '牛奶蛇', zhHant: '牛奶蛇', base: 0xD94B4B, pattern: 0x2B2228, belly: 0xFAF4E8 },
  greenTree: { en: 'Green Tree Python', zhHans: '绿树蟒', zhHant: '綠樹蟒', base: 0x5DAE52, pattern: 0xE8DF6A, belly: 0xD6F0C0 },
};

export const AQUA_SPECIES = {
  goldfish: { price: 30, minLevel: 1, maxCount: null, color: 0xF39A3D, fin: 0xFFE2A8, en: 'Goldfish', zhHans: '金鱼', zhHant: '金魚' },
  clownfish: { price: 45, minLevel: 1, maxCount: null, color: 0xF26D2E, fin: 0xFFFFFF, en: 'Clownfish', zhHans: '小丑鱼', zhHant: '小丑魚' },
  jellyfish: { price: 60, minLevel: 1, maxCount: null, color: 0xC29BFF, fin: 0xF0D9FF, en: 'Jellyfish', zhHans: '小水母', zhHant: '小水母' },
  axolotl: { price: 70, minLevel: 1, maxCount: null, color: 0xF5B3CC, fin: 0xE06B94, en: 'Axolotl', zhHans: '六角恐龙', zhHant: '六角恐龍' },
  turtle: { price: 85, minLevel: 2, maxCount: null, color: 0x5EA85C, fin: 0x8F6D42, en: 'Little Turtle', zhHans: '小乌龟', zhHant: '小烏龜' },
  orca: { price: 260, minLevel: 3, maxCount: 1, color: 0x232630, fin: 0xFFFFFF, en: 'Baby Orca', zhHans: '小虎鲸', zhHant: '小虎鯨' },
};

export const PET_HOMES = {
  catHouse: { prices: [0, 90, 150], hangs: false, en: 'Cat House', zhHans: '猫房子', zhHant: '貓房子' },
  terrarium: { prices: [0, 90, 150], hangs: false, en: 'Terrarium', zhHans: '饲养箱', zhHant: '飼養箱' },
  birdPerch: { prices: [0, 80, 130], hangs: true, en: 'Hanging Bird Cage', zhHans: '小鸟吊笼', zhHant: '小鳥吊籠' },
  hamsterCage: { prices: [0, 85, 140], hangs: false, en: 'Hamster Cage', zhHans: '仓鼠笼', zhHant: '倉鼠籠' },
  dogBed: { prices: [0, 90, 150], hangs: false, en: 'Dog Bed', zhHans: '狗垫', zhHant: '狗墊' },
  tigerDen: { prices: [0, 130, 210], hangs: false, en: 'Tiger Den', zhHans: '老虎窝', zhHant: '老虎窩' },
  playhouse: { prices: [180, 260, 360], hangs: false, en: 'Playhouse', zhHans: '游乐屋', zhHant: '遊樂屋' },
  branch1: { prices: [90], hangs: true, en: 'Hanging Branch', zhHans: '垂下来的树枝', zhHant: '垂下來的樹枝' },
};

export const ROOM_DECOR = {
  fireplace: { price: 160, glows: true, en: 'Fireplace', zhHans: '壁炉', zhHant: '壁爐' },
  bookshelf: { price: 120, glows: false, en: 'Bookshelf', zhHans: '书架', zhHant: '書架' },
  gallery: { price: 80, glows: false, en: 'Picture Wall', zhHans: '照片墙', zhHant: '照片牆' },
  christmasTree: { price: 150, glows: true, en: 'Christmas Tree', zhHans: '圣诞树', zhHant: '聖誕樹' },
  stringLights: { price: 60, glows: true, en: 'String Lights', zhHans: '小彩灯', zhHant: '小彩燈' },
};

export const BADGES = [
  { id: 'firstPurr', reward: 20, en: 'First Purr', zhHans: '初次呼噜', zhHant: '初次呼嚕' },
  { id: 'windowAcrobat', reward: 20, en: 'Window Acrobat', zhHans: '窗口飞檐', zhHant: '視窗飛簷' },
  { id: 'toyCollector', reward: 50, en: 'Toy Collector', zhHans: '玩具收藏家', zhHant: '玩具收藏家' },
  { id: 'fullTree', reward: 50, en: 'Tree Architect', zhHans: '爬架建筑师', zhHant: '爬架建築師' },
  { id: 'hundredHours', reward: 50, en: '100 Hours Together', zhHans: '百小时相伴', zhHant: '百小時相伴' },
  { id: 'bestFriends', reward: 20, en: 'Best Friends', zhHans: '莫逆之交', zhHant: '莫逆之交' },
  { id: 'firstLitter', reward: 20, en: 'First Litter', zhHans: '猫丁兴旺', zhHant: '貓丁興旺' },
  { id: 'treatLover', reward: 20, en: 'Treat Connoisseur', zhHans: '猫条鉴赏家', zhHant: '貓條鑑賞家' },
  { id: 'accessoryFan', reward: 20, en: 'Stylist', zhHans: '小小造型师', zhHant: '小小造型師' },
  { id: 'themeDesigner', reward: 20, en: 'Interior Designer', zhHans: '软装设计师', zhHant: '軟裝設計師' },
  { id: 'multiScreen', reward: 20, en: 'Screen Explorer', zhHans: '跨屏探险家', zhHant: '跨屏探險家' },
  { id: 'catpediaMaster', reward: 50, en: 'Catpedia Scholar', zhHans: '猫猫图鉴通', zhHant: '貓貓圖鑑通' },
  { id: 'crossSpeciesPals', reward: 30, en: 'Cross-Species Pals', zhHans: '猫狗一家亲', zhHant: '貓狗一家親' },
  { id: 'trickMaster', reward: 40, en: 'Trick Master', zhHans: '训犬大师', zhHant: '訓犬大師' },
  { id: 'fluffyPup', reward: 25, en: 'Fluffy & Pampered', zhHans: '蓬松小甜心', zhHant: '蓬鬆小甜心' },
  { id: 'packLeader', reward: 30, en: 'Pack Harmony', zhHans: '汪汪小分队', zhHant: '汪汪小分隊' },
];

export const WISHES = [
  { id: 'petCat', reward: 15, en: 'Pet a cat today', zhHans: '今天摸摸猫咪', zhHant: '今天摸摸貓咪' },
  { id: 'playToy', reward: 15, en: 'Play with a toy', zhHans: '陪猫咪玩一次玩具', zhHant: '陪貓咪玩一次玩具' },
  { id: 'feedTreat', reward: 15, en: 'Share a cat treat', zhHans: '喂一根猫条', zhHant: '餵一根貓條' },
  { id: 'refillBowl', reward: 15, en: 'Top up food or water', zhHans: '加满猫粮或饮水', zhHant: '加滿貓糧或飲水' },
  { id: 'pamperPet', reward: 15, en: 'Pamper a pup or cat', zhHans: '照顾小狗或陪猫咪互动', zhHant: '照顧小狗或陪貓咪互動' },
];

export const WISH_ALL_BONUS = 25;

export const STARTER_PETS = [
  { id: 'cat', en: 'Cat', zhHans: '小猫', zhHant: '小貓', descEn: 'Cozy kitten friend', descZhHans: '软乎乎的小猫伙伴', descZhHant: '軟乎乎的小貓夥伴' },
  { id: 'dog', en: 'Puppy', zhHans: '小狗', zhHant: '小狗', descEn: 'Ready for meadow walks', descZhHans: '爱去草地散步', descZhHant: '愛去草地散步' },
  { id: 'snake', en: 'Snake', zhHans: '小蛇', zhHant: '小蛇', descEn: 'Calm terrarium buddy', descZhHans: '安静的饲养箱伙伴', descZhHant: '安靜的飼養箱夥伴' },
  { id: 'aquarium', en: 'Fish Tank', zhHans: '鱼缸', zhHant: '魚缸', descEn: 'Two goldfish included', descZhHans: '附带两条金鱼', descZhHant: '附帶兩條金魚' },
  { id: 'tiger', en: 'Tiger Cub', zhHans: '小老虎', zhHant: '小老虎', descEn: 'Rare playful cub', descZhHans: '稀有的小老虎', descZhHant: '稀有的小老虎' },
];

export const STUDY_CONFIG = { studySeconds: 25 * 60, restSeconds: 5 * 60, rewardFish: 15 };

export const NAMES_EN = [
  'Mochi', 'Pudding', 'Cinnamon', 'Biscuit', 'Olive', 'Maple', 'Clover', 'Hazel',
  'Peanut', 'Waffle', 'Cookie', 'Muffin', 'Ginger', 'Nutmeg', 'Peppermint', 'Truffle',
  'Pumpkin', 'Miso', 'Tofu', 'Matcha', 'Latte', 'Cocoa', 'Honey', 'Peach',
  'Luna', 'Milo', 'Oliver', 'Bella', 'Willow', 'Jasper', 'Sunny', 'Bubbles',
];
export const NAMES_ZH = [
  '年糕', '布丁', '汤圆', '麻薯', '奶茶', '蛋挞', '泡芙', '团子',
  '毛球', '豆豆', '糖糖', '栗子', '花生', '核桃', '奶昔', '可可',
  '拿铁', '抹茶', '桃子', '柚子', '橘子', '芝麻', '咪咪', '胖橘',
];

// Raw values of the desktop's Trait and DogTrait enums. An unknown name makes it reject the save.
export const TRAITS_CAT = ['glutton', 'sleepy', 'playful', 'clingy', 'timid', 'lively', 'curious', 'independent', 'zen', 'collector'];
export const TRAITS_DOG = ['loyal', 'goofy', 'energetic', 'gentle', 'curious', 'foodie', 'protective', 'cuddly'];

export function dailyWishesForDay(dayStr) {
  let hash = 14695981039346656037n;
  const prime = 1099511628211n;
  const mask = (1n << 64n) - 1n;
  const bytes = new TextEncoder().encode(dayStr);
  for (const b of bytes) {
    hash ^= BigInt(b);
    hash = (hash * prime) & mask;
  }
  const n = BigInt(WISHES.length);
  const first = Number(hash % n);
  let second = Number(((hash / n) + 1n) % n);
  if (second === first) second = (first + 1) % WISHES.length;
  return [WISHES[first], WISHES[second]];
}

export function tr(lang, en, zhHans, zhHant) {
  if (lang === 'zh-Hans') return zhHans || en;
  if (lang === 'zh-Hant') return zhHant || zhHans || en;
  return en;
}

export function localizedObj(lang, obj) {
  if (!obj) return '';
  return tr(lang, obj.en, obj.zhHans, obj.zhHant);
}

export function randomName(lang) {
  const pool = lang === 'en' ? NAMES_EN : NAMES_ZH;
  return pool[Math.floor(Math.random() * pool.length)];
}

export function todayKey(d = new Date()) {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}
