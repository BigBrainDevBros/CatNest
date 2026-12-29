// CatNest Mobile PWA — Authentic PixelGrid renderer & desktop-faithful sprite generator.

import {
  INK, makePalette, getRoomColors, getSkyPhase,
  DOG_BREEDS, SNAKE_SPECIES, AQUA_SPECIES, EYE_COLORS, hexToRGB, rgbToHex,
} from './data.js';

export class Part {
  constructor() { this.pixels = []; }
  add(x, y, ink) { this.pixels.push({ x: x | 0, y: y | 0, ink }); }
  roundRect(x0, y0, x1, y1, radius, inkFn) {
    if (x1 < x0 || y1 < y0) return;
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const dx = Math.min(x - x0, x1 - x);
        const dy = Math.min(y - y0, y1 - y);
        if (dx + dy < radius) continue;
        this.add(x, y, typeof inkFn === 'function' ? inkFn(x, y) : inkFn);
      }
    }
  }
  rect(x0, y0, x1, y1, ink) { this.roundRect(x0, y0, x1, y1, 0, ink); }
  ellipse(cx, cy, rx, ry, inkFn) {
    const x0 = Math.floor(cx - rx), x1 = Math.ceil(cx + rx);
    const y0 = Math.floor(cy - ry), y1 = Math.ceil(cy + ry);
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const dx = (x - cx) / rx, dy = (y - cy) / ry;
        if (dx * dx + dy * dy <= 1.08) this.add(x, y, typeof inkFn === 'function' ? inkFn(x, y) : inkFn);
      }
    }
  }
  line(x0, y0, x1, y1, ink) {
    let x = x0 | 0, y = y0 | 0;
    const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0);
    const sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    let err = dx + dy;
    while (true) {
      this.add(x, y, ink);
      if (x === x1 && y === y1) break;
      const e2 = 2 * err;
      if (e2 >= dy) { err += dy; x += sx; }
      if (e2 <= dx) { err += dx; y += sy; }
    }
  }
}

export class PixelGrid {
  constructor(width, height) {
    this.width = width;
    this.height = height;
    this.cells = new Uint8Array(width * height);
  }
  contains(x, y) { return x >= 0 && y >= 0 && x < this.width && y < this.height; }
  get(x, y) { return this.contains(x, y) ? this.cells[y * this.width + x] : 0; }
  set(x, y, ink) { if (this.contains(x, y)) this.cells[y * this.width + x] = ink; }
  stamp(part, outline = 'full') {
    if (outline !== 'none') {
      const occ = new Set();
      for (const p of part.pixels) occ.add((p.y + 100) * 1000 + (p.x + 100));
      for (const p of part.pixels) {
        for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const nx = p.x + dx, ny = p.y + dy;
          if (occ.has((ny + 100) * 1000 + (nx + 100))) continue;
          if (outline === 'silhouette' && this.get(nx, ny) !== 0) continue;
          this.set(nx, ny, INK.outline);
        }
      }
    }
    for (const p of part.pixels) this.set(p.x, p.y, p.ink);
  }
  flipHorizontally() {
    for (let y = 0; y < this.height; y++) {
      for (let x = 0; x < Math.floor(this.width / 2); x++) {
        const a = y * this.width + x;
        const b = y * this.width + (this.width - 1 - x);
        const tmp = this.cells[a];
        this.cells[a] = this.cells[b];
        this.cells[b] = tmp;
      }
    }
    if (this.anchor) this.anchor = { x: this.width - 1 - this.anchor.x, y: this.anchor.y };
  }
  static fromRows(rows, mainInk, highlightInk, outline = true) {
    const w = Math.max(0, ...rows.map((r) => r.length)) + 2;
    const h = rows.length + 2;
    const part = new Part();
    rows.forEach((row, i) => {
      const y = h - 2 - i;
      for (let j = 0; j < row.length; j++) {
        const ch = row[j];
        if (ch === '#') part.add(j + 1, y, mainInk);
        else if (ch === 'o') part.add(j + 1, y, highlightInk);
      }
    });
    const g = new PixelGrid(w, h);
    g.stamp(part, outline ? 'full' : 'none');
    return g;
  }
  toCanvas(palette, overrides = null) {
    const c = document.createElement('canvas');
    c.width = this.width;
    c.height = this.height;
    const ctx = c.getContext('2d');
    const img = ctx.createImageData(this.width, this.height);
    const d = img.data;
    // PixelGrid has y=0 at bottom; canvas has y=0 at top.
    for (let y = 0; y < this.height; y++) {
      const cy = this.height - 1 - y;
      for (let x = 0; x < this.width; x++) {
        const ink = this.cells[y * this.width + x];
        if (!ink) continue;
        const rgb = (overrides && overrides[ink]) || palette[ink] || [43, 34, 40];
        const i = (cy * this.width + x) * 4;
        d[i] = rgb[0]; d[i + 1] = rgb[1]; d[i + 2] = rgb[2]; d[i + 3] = 255;
      }
    }
    ctx.putImageData(img, 0, 0);
    return c;
  }
}

const spriteCache = new Map();
function cached(key, fn) {
  let c = spriteCache.get(key);
  if (c) return c;
  if (spriteCache.size > 260) spriteCache.clear();
  c = fn();
  spriteCache.set(key, c);
  return c;
}

export function clearSpriteCache() { spriteCache.clear(); }

function furInk(coat, x, y, region, santa) {
  if (santa) {
    if (region === 'chest' || region === 'belly') return INK.accessoryAccent;
    if (region === 'back' || region === 'haunch' || region === 'leg') return INK.accessoryPrimary;
  }
  const pat = coat.pattern || (coat.tabby ? 'tabby' : 'solid');
  const w = coat.whiteSpotting || 0;
  if (pat === 'tuxedo' && (region === 'chest' || region === 'belly' || y <= 4)) return INK.white;
  if (pat === 'colorpoint' && (region === 'leg' || region === 'ear' || region === 'tail' || region === 'face')) return INK.stripe;
  if (pat === 'calico') {
    const h = (x * 7 + y * 13) % 11;
    if (h < 3) return INK.white;
    if (h === 3 || h === 4) return INK.stripe;
  }
  if (w > 0 && region === 'belly' && w >= 0.15) return INK.white;
  if (w >= 0.5 && (region === 'chest' || y <= 4)) return INK.white;
  if (w >= 0.85 && (x + y) % 5 !== 0) return INK.white;
  if (pat === 'tabby' && ((x + y) % 4 === 0 && region === 'back')) return INK.stripe;
  if (pat === 'spotted' && ((x % 3 === 0 && y % 3 === 0) && region === 'back')) return INK.stripe;
  if (region === 'belly') return INK.shade;
  return INK.base;
}

export function getCatSprite(coat, pose = 'stand', frame = 0, accessory = null, theme = 'classicWood') {
  const key = `cat:${coat.base}:${coat.pattern || (coat.tabby ? 'tabby' : 'solid')}:${coat.whiteSpotting || 0}:${coat.eyeColor || 'standard'}:${coat.earStyle || 'pointed'}:${coat.tailStyle || 'standard'}:${pose}:${frame & 1}:${accessory || ''}:${theme}`;
  return cached(key, () => {
    const g = new PixelGrid(28, 24);
    const pal = makePalette(coat, accessory, theme);
    const santa = accessory === 'santaSuit';
    const asleep = pose === 'sleep' || pose === 'loaf';
    const sit = pose === 'sit' || pose === 'happy';
    const f = frame & 1;
    const eyeOv = {};
    const eyeSpec = EYE_COLORS[coat.eyeColor || 'standard'];
    if (eyeSpec && eyeSpec.hex) eyeOv[INK.eye] = hexToRGB(eyeSpec.hex);

    // Tail
    const tail = new Part();
    if (coat.tailStyle === 'bobtail') {
      tail.rect(4, asleep ? 4 : 8, 6, asleep ? 6 : 10, INK.base);
    } else if (coat.tailStyle === 'fluffy') {
      tail.ellipse(4, asleep ? 5 : 10 + f, 2.2, 3.2, () => INK.base);
    } else if (!asleep) {
      tail.line(6, 7, 3, 12 + f, INK.base);
      tail.line(3, 12 + f, 4, 15 + f, INK.stripe);
    } else {
      tail.line(5, 4, 10, 3, INK.base);
    }
    g.stamp(tail, 'full');

    // Legs (if not sleeping/loaf)
    if (!asleep) {
      const legs = new Part();
      const s = pose === 'walk' || pose === 'play' ? (f ? 1 : -1) : 0;
      if (pose === 'dangle') {
        legs.rect(9, 1, 11, 5, furInk(coat, 9, 2, 'leg', santa));
        legs.rect(16, 1, 18, 5, furInk(coat, 16, 2, 'leg', santa));
      } else {
        legs.rect(8 + s, 1, 10 + s, 5, furInk(coat, 8, 2, 'leg', santa));
        legs.rect(16 - s, 1, 18 - s, 5, furInk(coat, 16, 2, 'leg', santa));
      }
      g.stamp(legs, 'full');
    }

    // Body
    const body = new Part();
    if (asleep) {
      body.roundRect(6, 2, 20, 9, 3, (x, y) => furInk(coat, x, y, y < 5 ? 'belly' : 'back', santa));
    } else if (sit) {
      body.roundRect(8, 4, 19, 12, 3, (x, y) => furInk(coat, x, y, x > 14 ? 'chest' : 'back', santa));
    } else {
      body.roundRect(6, 5, 20, 11, 2, (x, y) => furInk(coat, x, y, y < 7 ? 'belly' : 'back', santa));
    }
    g.stamp(body, 'full');

    // Head
    const hx = asleep ? 18 : 17;
    const hy = asleep ? 8 : (pose === 'eat' || pose === 'drink' ? 7 : 13);
    const head = new Part();
    head.roundRect(hx - 5, hy - 3, hx + 5, hy + 4, 2, (x, y) => furInk(coat, x, y, 'face', santa));
    // Ears
    if (coat.earStyle === 'folded') {
      head.rect(hx - 5, hy + 3, hx - 3, hy + 5, INK.base);
      head.rect(hx + 3, hy + 3, hx + 5, hy + 5, INK.base);
    } else {
      head.rect(hx - 4, hy + 5, hx - 2, hy + 7, INK.base);
      head.add(hx - 3, hy + 6, INK.innerEar);
      head.rect(hx + 2, hy + 5, hx + 4, hy + 7, INK.base);
      head.add(hx + 3, hy + 6, INK.innerEar);
    }
    g.stamp(head, 'full');

    // Face
    if (asleep) {
      g.set(hx - 2, hy, INK.lid); g.set(hx - 1, hy, INK.lid);
      g.set(hx + 2, hy, INK.lid); g.set(hx + 3, hy, INK.lid);
    } else if (pose === 'happy') {
      g.set(hx - 2, hy + 1, INK.eye); g.set(hx - 3, hy, INK.eye); g.set(hx - 1, hy, INK.eye);
      g.set(hx + 2, hy + 1, INK.eye); g.set(hx + 1, hy, INK.eye); g.set(hx + 3, hy, INK.eye);
    } else {
      g.set(hx - 2, hy + 1, INK.eye);
      g.set(hx + 2, hy + 1, INK.eye);
    }
    g.set(hx, hy - 1, INK.nose);
    g.set(hx - 4, hy - 1, INK.blush);
    g.set(hx + 4, hy - 1, INK.blush);

    // Accessories
    if (accessory === 'redCollar' || accessory === 'goldBell' || accessory === 'bowTie' || accessory === 'bandana' || accessory === 'knitScarf') {
      for (let x = hx - 4; x <= hx + 4; x++) g.set(x, hy - 4, INK.accessoryPrimary);
      if (accessory === 'goldBell') g.set(hx, hy - 5, INK.accessoryAccent);
      if (accessory === 'bowTie') { g.set(hx - 1, hy - 4, INK.accessoryAccent); g.set(hx + 1, hy - 4, INK.accessoryAccent); }
      if (accessory === 'bandana') { g.set(hx, hy - 5, INK.accessoryPrimary); g.set(hx - 1, hy - 5, INK.accessoryAccent); g.set(hx + 1, hy - 5, INK.accessoryAccent); }
    } else if (accessory === 'tinyCrown') {
      const c = new Part();
      c.rect(hx - 2, hy + 5, hx + 2, hy + 6, INK.accessoryPrimary);
      c.add(hx - 2, hy + 7, INK.accessoryPrimary);
      c.add(hx, hy + 7, INK.accessoryAccent);
      c.add(hx + 2, hy + 7, INK.accessoryPrimary);
      g.stamp(c, 'full');
    } else if (accessory === 'leafHat') {
      const l = new Part();
      l.rect(hx - 3, hy + 5, hx + 2, hy + 6, INK.accessoryPrimary);
      l.add(hx, hy + 7, INK.accessoryAccent);
      g.stamp(l, 'full');
    } else if (accessory === 'pixelGlasses') {
      g.set(hx - 3, hy + 1, INK.accessoryPrimary); g.set(hx - 2, hy + 1, INK.accessoryAccent); g.set(hx - 1, hy + 1, INK.accessoryPrimary);
      g.set(hx, hy + 1, INK.accessoryPrimary);
      g.set(hx + 1, hy + 1, INK.accessoryPrimary); g.set(hx + 2, hy + 1, INK.accessoryAccent); g.set(hx + 3, hy + 1, INK.accessoryPrimary);
    } else if (accessory === 'inkRibbon') {
      g.rect && null;
      const r = new Part();
      r.rect(hx - 4, hy + 4, hx + 4, hy + 4, INK.accessoryPrimary);
      r.add(hx - 5, hy + 3, INK.accessoryAccent);
      g.stamp(r, 'none');
    } else if (santa) {
      const hat = new Part();
      hat.rect(hx - 3, hy + 5, hx + 3, hy + 5, INK.accessoryAccent);
      hat.rect(hx - 2, hy + 6, hx + 2, hy + 7, INK.accessoryPrimary);
      hat.rect(hx, hy + 8, hx + 3, hy + 8, INK.accessoryPrimary);
      hat.rect(hx + 3, hy + 6, hx + 4, hy + 7, INK.accessoryAccent);
      g.stamp(hat, 'full');
    }

    return g.toCanvas(pal, Object.keys(eyeOv).length ? eyeOv : null);
  });
}

export function getDogSprite(breed = 'shiba', pose = 'stand', frame = 0, theme = 'classicWood') {
  const key = `dog:${breed}:${pose}:${frame & 1}:${theme}`;
  return cached(key, () => {
    const b = DOG_BREEDS[breed] || DOG_BREEDS.shiba;
    const g = new PixelGrid(30, 24);
    const pal = makePalette({ base: 'orange' }, null, theme);
    const ov = {
      [INK.fur]: hexToRGB(b.fur),
      [INK.furShade]: hexToRGB(b.shade),
      [INK.furCream]: hexToRGB(b.cream),
    };
    const f = frame & 1;
    const asleep = pose === 'sleep' || pose === 'lie';
    const tail = new Part();
    if (b.tail === 'curl') tail.ellipse(5, asleep ? 6 : 11 + f, 2, 2.5, INK.fur);
    else if (b.tail === 'plume') tail.line(6, 8, 3, 14 + f, INK.furShade);
    else if (b.tail === 'stub') tail.rect(5, 8, 6, 9, INK.fur);
    else tail.line(5, 7, 2, 10 + f, INK.furShade);
    g.stamp(tail, 'full');

    const len = 12 + (b.extra || 0);
    if (!asleep) {
      const legs = new Part();
      const s = pose === 'walk' || pose === 'run' ? (f ? 1 : -1) : 0;
      const h = Math.max(2, b.legs || 3);
      legs.rect(8 + s, 1, 10 + s, h + 1, INK.furShade);
      legs.rect(6 + len - 2 - s, 1, 6 + len - s, h + 1, INK.furShade);
      g.stamp(legs, 'full');
    }
    const body = new Part();
    const by = asleep ? 2 : 2 + b.legs;
    body.roundRect(6, by, 6 + len, by + 6, 2, (x, y) => (b.marks === 'bib' && y <= by + 2) ? INK.furCream : INK.fur);
    g.stamp(body, 'full');

    const hx = 6 + len - 1;
    const hy = asleep ? 7 : by + 8;
    const head = new Part();
    head.roundRect(hx - 4, hy - 3, hx + 5, hy + 4, b.fluffy ? 3 : 2, (x, y) => {
      if (b.marks === 'mask' && y <= hy) return INK.furCream;
      if (b.marks === 'bib' && y <= hy - 1) return INK.furCream;
      return INK.fur;
    });
    if (b.ears === 'big') {
      head.rect(hx - 3, hy + 5, hx - 1, hy + 8, INK.furShade);
      head.rect(hx + 2, hy + 5, hx + 4, hy + 8, INK.furShade);
    } else if (b.ears === 'floppy') {
      head.rect(hx - 5, hy - 1, hx - 4, hy + 3, INK.furShade);
      head.rect(hx + 5, hy - 1, hx + 6, hy + 3, INK.furShade);
    } else {
      head.rect(hx - 3, hy + 5, hx - 2, hy + 6, INK.fur);
      head.rect(hx + 2, hy + 5, hx + 3, hy + 6, INK.fur);
    }
    g.stamp(head, 'full');
    // Collar + tag
    for (let x = hx - 3; x <= hx + 3; x++) g.set(x, hy - 4, INK.collar);
    g.set(hx + 1, hy - 5, INK.collarTag);
    if (asleep) {
      g.set(hx - 1, hy + 1, INK.lid); g.set(hx + 2, hy + 1, INK.lid);
    } else {
      g.set(hx - 1, hy + 1, INK.eye); g.set(hx + 2, hy + 1, INK.eye);
    }
    g.set(hx + 4, hy - 1, INK.dogNose);
    if (pose === 'leash' || pose === 'happy') g.set(hx + 4, hy - 2, INK.tongue);
    return g.toCanvas(pal, ov);
  });
}

export function getSnakeSprite(species = 'cornSnake', pose = 'slither', frame = 0, theme = 'classicWood') {
  const key = `snake:${species}:${pose}:${frame & 1}:${theme}`;
  return cached(key, () => {
    const s = SNAKE_SPECIES[species] || SNAKE_SPECIES.cornSnake;
    const g = new PixelGrid(26, 14);
    const pal = makePalette({ base: 'orange' }, null, theme);
    const ov = { [INK.base]: hexToRGB(s.base), [INK.stripe]: hexToRGB(s.pattern), [INK.white]: hexToRGB(s.belly) };
    const f = frame & 1;
    const p = new Part();
    if (pose === 'coil' || pose === 'sleep') {
      p.ellipse(12, 4, 7, 3, (x, y) => (x + y) % 3 === 0 ? INK.stripe : INK.base);
      p.ellipse(14, 7, 3.5, 2.5, INK.base);
    } else {
      for (let x = 2; x <= 18; x++) {
        const y = 3 + Math.round(Math.sin((x + f * 3) * 0.55) * 1.4);
        p.add(x, y, x % 4 === 0 ? INK.stripe : INK.base);
        p.add(x, y + 1, x % 4 === 0 ? INK.stripe : INK.base);
      }
      p.roundRect(18, 4, 22, 8, 1, INK.base);
    }
    g.stamp(p, 'full');
    g.set(20, 6, pose === 'sleep' ? INK.lid : INK.eye);
    if (pose === 'tongue' || (f && pose === 'slither')) {
      g.set(23, 5, INK.tongue); g.set(24, 5, INK.tongue);
    }
    return g.toCanvas(pal, ov);
  });
}

export function getTigerSprite(pose = 'stand', frame = 0, theme = 'classicWood') {
  const key = `tiger:${pose}:${frame & 1}:${theme}`;
  return cached(key, () => {
    const g = new PixelGrid(32, 26);
    const pal = makePalette({ base: 'orange' }, null, theme);
    const ov = { [INK.base]: hexToRGB(0xF09B3E), [INK.stripe]: hexToRGB(0x2B2228), [INK.white]: hexToRGB(0xFFF4E0) };
    const f = frame & 1;
    const asleep = pose === 'sleep' || pose === 'loaf';
    const p = new Part();
    if (!asleep) {
      const s = pose === 'walk' ? (f ? 1 : -1) : 0;
      p.rect(7 + s, 1, 10 + s, 6, INK.base);
      p.rect(18 - s, 1, 21 - s, 6, INK.base);
    }
    p.roundRect(6, asleep ? 2 : 6, 22, asleep ? 10 : 13, 3, (x, y) => {
      if (y <= (asleep ? 4 : 7)) return INK.white;
      return x % 4 === 0 ? INK.stripe : INK.base;
    });
    p.line(6, asleep ? 5 : 9, 2, asleep ? 6 : 14 + f, INK.base);
    p.roundRect(19, asleep ? 5 : 10, 29, asleep ? 13 : 19, 3, (x, y) => (y <= (asleep ? 7 : 12) ? INK.white : (x === 24 && y >= 15 ? INK.stripe : INK.base)));
    p.rect(20, asleep ? 14 : 20, 22, asleep ? 15 : 21, INK.base);
    p.rect(26, asleep ? 14 : 20, 28, asleep ? 15 : 21, INK.base);
    g.stamp(p, 'full');
    g.set(22, asleep ? 10 : 15, asleep ? INK.lid : INK.eye);
    g.set(26, asleep ? 10 : 15, asleep ? INK.lid : INK.eye);
    g.set(24, asleep ? 8 : 13, INK.nose);
    return g.toCanvas(pal, ov);
  });
}

export function getCritterSprite(kind = 'bird', pose = 'stand', frame = 0, theme = 'classicWood') {
  const key = `critter:${kind}:${pose}:${frame & 1}:${theme}`;
  return cached(key, () => {
    const g = new PixelGrid(18, 16);
    const pal = makePalette({ base: 'cream' }, null, theme);
    const f = frame & 1;
    const p = new Part();
    if (kind === 'bird') {
      p.ellipse(9, 7, 4.5, 4, (x, y) => (y < 6 ? INK.white : INK.fishBlue));
      if (pose === 'fly') p.rect(4, 9 + f, 14, 11 + f, INK.fishLight);
      else p.ellipse(7, 7, 2.5, 1.8, INK.plasticDark);
      p.add(14, 8, INK.gold); p.add(15, 8, INK.goldDark);
      g.stamp(p, 'full');
      g.set(11, 9, pose === 'sleep' ? INK.lid : INK.eye);
    } else {
      p.ellipse(9, 6, 5, 4.2, (x, y) => (y < 5 ? INK.white : INK.cardboardLight));
      p.add(6, 10, INK.innerEar); p.add(12, 10, INK.innerEar);
      g.stamp(p, 'full');
      g.set(7, 7, pose === 'sleep' ? INK.lid : INK.eye);
      g.set(11, 7, pose === 'sleep' ? INK.lid : INK.eye);
      g.set(9, 6, INK.nose);
    }
    return g.toCanvas(pal);
  });
}

export function getToySprite(kind, active = false, frame = 0, theme = 'classicWood') {
  const key = `toy:${kind}:${active ? 1 : 0}:${frame & 1}:${theme}`;
  return cached(key, () => {
    const pal = makePalette({ base: 'orange' }, null, theme);
    const g = new PixelGrid(24, 20);
    const p = new Part();
    if (kind === 'yarn') {
      p.ellipse(11, 6, 5, 5, (x, y) => ((x + y) % 3 === 0 ? INK.yarnDark : INK.yarn));
      p.line(15, 3, 21, 2, INK.yarnLight);
    } else if (kind === 'bell') {
      p.ellipse(11, 6, 4.5, 4.5, INK.gold);
      p.add(11, 4, INK.outline); p.add(11, 9, INK.goldLight);
    } else if (kind === 'mouse') {
      p.ellipse(11, 4, 5, 3, INK.mouseGray);
      p.add(14, 6, INK.pink); p.line(6, 4, 2, 5 + (frame & 1), INK.pink);
      p.add(10, 7, active ? INK.goldLight : INK.gold);
    } else if (kind === 'wand') {
      p.line(4, 2, 18, 15, INK.wood);
      p.line(18, 15, 19, 8, INK.cloth);
      p.ellipse(19, 6, 2.5, 2, INK.feather1);
      p.add(21, 7, INK.feather2); p.add(17, 7, INK.feather3);
    } else if (kind === 'laser') {
      p.rect(5, 3, 16, 6, INK.laserBody);
      p.add(17, 4, active ? INK.laserRed : INK.laserGlow);
      p.add(17, 5, active ? INK.laserRed : INK.laserGlow);
    } else if (kind === 'box') {
      p.rect(3, 1, 20, 12, INK.cardboard);
      p.rect(3, 11, 20, 13, INK.cardboardLight);
      p.rect(5, 1, 18, 3, INK.cardboardDark);
    } else if (kind === 'scratcher') {
      p.rect(4, 1, 18, 3, INK.wood);
      p.rect(9, 4, 13, 16, INK.sisal);
      p.rect(6, 16, 16, 18, INK.woodLight);
    } else if (kind === 'fish') {
      p.ellipse(11, 5, 6, 3.2, (x) => (x < 10 ? INK.fishBlue : INK.fishLight));
      p.rect(3, 3, 5, 7, INK.fishBlue);
      p.add(14, 6, INK.eye);
    } else if (kind === 'catnip') {
      p.roundRect(7, 2, 16, 13, 2, INK.cloth);
      p.rect(9, 5, 14, 9, INK.leaf);
      p.add(11, 10, INK.leafDark);
    } else {
      p.roundRect(6, 1, 17, 13, 2, INK.plastic);
      p.rect(8, 13, 15, 16, INK.plasticDark);
      if (active) { p.add(11, 18, INK.bubble); p.add(15, 17, INK.bubbleShine); }
    }
    g.stamp(p, 'full');
    return g.toCanvas(pal);
  });
}

export function getStationSprite(kind, level = 0, fill = 1, theme = 'classicWood') {
  const key = `station:${kind}:${level}:${Math.round(fill * 4)}:${theme}`;
  return cached(key, () => {
    const pal = makePalette({ base: 'orange' }, null, theme);
    const g = new PixelGrid(26, 26);
    if (kind === 'bowl') {
      if (level > 0) {
        const tower = new Part();
        tower.roundRect(6, 4, 19, 14 + Math.min(8, level * 2), 2, INK.plastic);
        tower.rect(9, 7, 16, 11 + Math.min(6, level), INK.foodLight);
        g.stamp(tower, 'full');
      }
      const bowl = new Part();
      bowl.roundRect(4, 1, 21, 7, 2, INK.bowl);
      bowl.rect(5, 6, 20, 7, INK.bowlRim);
      if (fill > 0.05) {
        const fh = fill > 0.5 ? 2 : 1;
        bowl.rect(7, 7, 18, 7 + fh, INK.food);
        if (fill > 0.3) bowl.rect(9, 8, 16, 7 + fh, INK.foodLight);
      }
      g.stamp(bowl, 'full');
    } else if (kind === 'fountain') {
      const h = 10 + level * 3;
      const f = new Part();
      f.roundRect(5, 1, 20, h, 2, INK.plastic);
      if (fill > 0.05) f.rect(7, 3, 18, Math.max(4, Math.round(3 + (h - 4) * fill)), INK.bubble);
      f.rect(11, h, 14, h + 3, INK.plasticDark);
      f.add(12, h + 4, INK.bubbleShine);
      g.stamp(f, 'full');
    } else if (kind === 'treats') {
      const s = new Part();
      s.rect(3, 1, 22, 4, INK.wood);
      s.rect(4, 4, 21, 5, INK.woodLight);
      g.stamp(s, 'full');
      const count = Math.round(fill);
      for (let i = 0; i < count; i++) {
        const st = new Part();
        st.rect(5 + i * 6, 5, 8 + i * 6, 12, INK.heart);
        st.rect(5 + i * 6, 10, 8 + i * 6, 11, INK.white);
        g.stamp(st, 'full');
      }
    }
    return g.toCanvas(pal);
  });
}

export function getCatTreeSprite(pieces = 0, theme = 'classicWood') {
  const key = `tree:${pieces}:${theme}`;
  return cached(key, () => {
    const pal = makePalette({ base: 'orange' }, null, theme);
    const g = new PixelGrid(38, 66);
    if (pieces <= 0) return g.toCanvas(pal);
    const p = new Part();
    // 1: base & scratching post
    p.rect(5, 1, 32, 4, INK.wood);
    p.rect(11, 5, 15, 22, INK.sisal);
    p.rect(24, 5, 28, 22, INK.sisal);
    // 2: cat condo
    if (pieces >= 2) {
      p.roundRect(7, 14, 22, 26, 1, INK.cardboard);
      p.rect(11, 15, 18, 21, INK.shelfDark);
    }
    // 3: hammock deck
    if (pieces >= 3) {
      p.rect(4, 26, 33, 29, INK.woodLight);
      p.rect(16, 23, 29, 26, INK.cloth);
    }
    // 4: pom-pom deck
    if (pieces >= 4) {
      p.rect(15, 29, 19, 39, INK.sisal);
      p.rect(8, 39, 26, 42, INK.wood);
      p.line(23, 39, 23, 33, INK.clothDark);
      p.ellipse(23, 32, 1.5, 1.5, INK.heart);
    }
    // 5: lookout
    if (pieces >= 5) {
      p.rect(24, 29, 28, 49, INK.sisal);
      p.rect(17, 49, 35, 52, INK.woodLight);
    }
    // 6: cushion bed
    if (pieces >= 6) {
      p.roundRect(18, 52, 34, 56, 2, INK.cloth);
    }
    // 7: crown perch
    if (pieces >= 7) {
      p.rect(12, 56, 26, 59, INK.gold);
      p.add(12, 60, INK.goldLight); p.add(19, 61, INK.goldLight); p.add(26, 60, INK.goldLight);
    }
    g.stamp(p, 'full');
    return g.toCanvas(pal);
  });
}

export function getHomeSprite(kind, level = 1, theme = 'classicWood') {
  const key = `home:${kind}:${level}:${theme}`;
  return cached(key, () => {
    const pal = makePalette({ base: 'orange' }, null, theme);
    const g = new PixelGrid(28, 26);
    const p = new Part();
    if (kind === 'dogHouse' || kind === 'catHouse' || kind === 'playhouse') {
      const roof = kind === 'playhouse' ? INK.fishBlue : (level >= 3 ? INK.gold : INK.heart);
      p.rect(4, 1, 23, 14, INK.wood);
      p.rect(9, 1, 18, 9, INK.shelfDark);
      p.rect(2, 14, 25, 18, roof);
      p.rect(6, 18, 21, 21, roof);
      if (level >= 2) p.rect(2, 13, 25, 14, INK.goldLight);
    } else if (kind === 'terrarium') {
      p.rect(3, 1, 24, 15, INK.bubble);
      p.rect(3, 1, 24, 4, INK.cardboardLight);
      p.rect(4, 14, 23, 16, INK.woodDark);
      p.rect(6, 4, 8, 9, INK.leaf);
      p.rect(18, 4, 20, 10, INK.leafDark);
    } else if (kind === 'birdPerch') {
      p.line(14, 24, 14, 18, INK.goldDark);
      p.roundRect(7, 4, 20, 18, 3, INK.gold);
      p.rect(9, 7, 18, 16, INK.skyLight);
      p.line(8, 10, 19, 10, INK.wood);
    } else if (kind === 'hamsterCage') {
      p.roundRect(3, 1, 24, 15, 2, INK.plastic);
      p.rect(5, 3, 22, 13, INK.white);
      p.ellipse(17, 8, 4, 4, INK.gold);
    } else {
      // dogBed / tigerDen
      p.roundRect(3, 1, 24, 8, 3, kind === 'tigerDen' ? INK.cardboardDark : INK.cloth);
      p.roundRect(6, 2, 21, 6, 2, level >= 2 ? INK.heartLight : INK.white);
    }
    g.stamp(p, 'full');
    return g.toCanvas(pal);
  });
}

export function getDecorSprite(kind, theme = 'classicWood', frame = 0) {
  const key = `decor:${kind}:${theme}:${frame & 1}`;
  return cached(key, () => {
    const pal = makePalette({ base: 'orange' }, null, theme);
    const f = frame & 1;
    if (kind === 'fireplace') {
      const g = new PixelGrid(22, 24);
      const b = new Part(); b.rect(2, 1, 19, 18, INK.mouseGray); g.stamp(b, 'full');
      for (let y = 1; y <= 11; y++) for (let x = 6; x <= 15; x++) g.set(x, y, INK.shelfDark);
      for (let x = 7; x <= 14; x++) {
        const h = 4 + ((x + f) % 3) * 2;
        for (let y = 2; y <= h; y++) g.set(x, y, y > 5 ? INK.fishOrange : (y > 3 ? INK.gold : INK.goldLight));
      }
      const m = new Part(); m.rect(1, 18, 20, 20, INK.wood); g.stamp(m, 'full');
      return g.toCanvas(pal);
    }
    if (kind === 'bookshelf') {
      const g = new PixelGrid(21, 34);
      const fr = new Part(); fr.rect(1, 1, 19, 32, INK.wood); g.stamp(fr, 'full');
      const cols = [INK.heart, INK.fishBlue, INK.gold, INK.leaf, INK.feather2, INK.fishOrange];
      for (const y of [3, 11, 19, 26]) {
        for (let yy = y; yy < y + 5; yy++) for (let x = 3; x <= 17; x++) g.set(x, yy, INK.shelfDark);
        for (let x = 3; x <= 17; x += 2) {
          const c = cols[(x + y) % cols.length];
          for (let yy = y; yy < y + 4 + (x % 2); yy++) g.set(x, yy, c);
        }
      }
      return g.toCanvas(pal);
    }
    if (kind === 'gallery') {
      const g = new PixelGrid(26, 18);
      const fr = new Part(); fr.rect(1, 4, 12, 15, INK.gold); fr.rect(3, 6, 10, 13, INK.skyLight);
      fr.rect(15, 7, 24, 16, INK.gold); fr.rect(17, 9, 22, 14, INK.furCream); g.stamp(fr, 'full');
      g.set(19, 12, INK.heart); g.set(20, 11, INK.heart); g.set(20, 12, INK.heart);
      return g.toCanvas(pal);
    }
    if (kind === 'christmasTree') {
      const g = new PixelGrid(21, 32);
      const pot = new Part(); pot.rect(7, 1, 13, 4, INK.heart); g.stamp(pot, 'full');
      const tr = new Part();
      for (const [y0, half] of [[5, 8], [11, 7], [17, 5]]) {
        for (let k = 0; k <= 8; k++) {
          const w = Math.round(half * (1 - k / 9));
          for (let x = 10 - w; x <= 10 + w; x++) tr.add(x, y0 + k, (x + k) % 4 === 0 ? INK.leafDark : INK.leaf);
        }
      }
      g.stamp(tr, 'full');
      g.set(10, 27, f ? INK.goldLight : INK.gold);
      g.set(7, 10, f ? INK.heart : INK.gold); g.set(13, 12, f ? INK.gold : INK.fishBlue);
      g.set(9, 18, INK.heart); g.set(11, 22, INK.goldLight);
      return g.toCanvas(pal);
    }
    const g = new PixelGrid(24, 8);
    const inks = [INK.heart, INK.gold, INK.leaf, INK.fishBlue];
    for (let x = 0; x < 24; x++) {
      const y = 6 - Math.round(Math.sin((x / 24) * Math.PI) * 3);
      g.set(x, y, INK.leafDark);
      if (x % 6 === 3) {
        const c = inks[(Math.floor(x / 6) + f) % inks.length];
        g.set(x, y - 1, c); g.set(x, y - 2, c);
      }
    }
    return g.toCanvas(pal);
  });
}

export function drawRoomBackdrop(ctx, w, h, themeId, phase = getSkyPhase(), time = 0) {
  const c = getRoomColors(themeId, phase);
  const floorY = Math.round(h * 0.72);
  const wallH = floorY;

  // Wallpaper stripes
  ctx.fillStyle = `#${c.wall.toString(16).padStart(6, '0')}`;
  ctx.fillRect(0, 0, w, wallH);
  ctx.fillStyle = `#${c.wallStripe.toString(16).padStart(6, '0')}`;
  const stripeW = Math.max(24, Math.round(w / 14));
  for (let x = 0; x < w; x += stripeW * 2) ctx.fillRect(x, 0, stripeW, wallH);

  // Subtle wallpaper dots/motifs
  ctx.fillStyle = `#${c.wallDot.toString(16).padStart(6, '0')}`;
  for (let y = 26; y < wallH - 18; y += 36) {
    for (let x = 18; x < w; x += 40) {
      ctx.fillRect(x + ((y / 36) % 2) * 18, y, 4, 4);
    }
  }

  // Window with live sky phase
  const winW = Math.min(200, Math.round(w * 0.46));
  const winH = Math.min(130, Math.round(h * 0.2));
  const winX = Math.round((w - winW) / 2);
  const winY = Math.max(54, Math.round(h * 0.14));
  const woodHex = `#${c.wood.toString(16).padStart(6, '0')}`;
  const woodDarkHex = `#${c.woodDark.toString(16).padStart(6, '0')}`;
  ctx.fillStyle = '#2B2228';
  ctx.fillRect(winX - 8, winY - 8, winW + 16, winH + 16);
  ctx.fillStyle = woodHex;
  ctx.fillRect(winX - 5, winY - 5, winW + 10, winH + 10);

  const grad = ctx.createLinearGradient(0, winY, 0, winY + winH);
  grad.addColorStop(0, `#${c.skyTop.toString(16).padStart(6, '0')}`);
  grad.addColorStop(1, `#${c.skyBottom.toString(16).padStart(6, '0')}`);
  ctx.fillStyle = grad;
  ctx.fillRect(winX, winY, winW, winH);

  // Sun / Moon & stars
  ctx.fillStyle = `#${c.sun.toString(16).padStart(6, '0')}`;
  ctx.fillRect(winX + Math.round(winW * 0.72), winY + 14, 18, 18);
  if (phase === 'night') {
    ctx.fillStyle = '#FFF9D6';
    for (let i = 0; i < 12; i++) {
      const sx = winX + ((i * 37 + 11) % (winW - 8));
      const sy = winY + ((i * 19 + 7) % Math.round(winH * 0.55));
      if (Math.sin(time * 2 + i) > -0.3) ctx.fillRect(sx, sy, 3, 3);
    }
  }
  // Hills
  ctx.fillStyle = `#${c.hillDark.toString(16).padStart(6, '0')}`;
  ctx.fillRect(winX, winY + winH - 28, winW, 28);
  ctx.fillStyle = `#${c.hill.toString(16).padStart(6, '0')}`;
  ctx.fillRect(winX, winY + winH - 18, winW, 18);
  // Window mullions
  ctx.fillStyle = woodDarkHex;
  ctx.fillRect(winX + Math.round(winW / 2) - 2, winY, 4, winH);
  ctx.fillRect(winX, winY + Math.round(winH / 2) - 2, winW, 4);

  // Baseboard
  ctx.fillStyle = woodDarkHex;
  ctx.fillRect(0, floorY - 10, w, 10);
  ctx.fillStyle = woodHex;
  ctx.fillRect(0, floorY - 8, w, 6);

  // Wood plank floor
  ctx.fillStyle = woodHex;
  ctx.fillRect(0, floorY, w, h - floorY);
  ctx.fillStyle = woodDarkHex;
  for (let y = floorY + 18; y < h; y += 22) {
    ctx.fillRect(0, y, w, 2);
  }
  // Rug
  const rugW = Math.round(w * 0.68);
  const rugH = Math.min(72, Math.round((h - floorY) * 0.45));
  const rugX = Math.round((w - rugW) / 2);
  const rugY = floorY + 14;
  ctx.fillStyle = `#${c.rugTrim.toString(16).padStart(6, '0')}`;
  ctx.fillRect(rugX - 4, rugY - 4, rugW + 8, rugH + 8);
  ctx.fillStyle = `#${c.rugDark.toString(16).padStart(6, '0')}`;
  ctx.fillRect(rugX, rugY, rugW, rugH);
  ctx.fillStyle = `#${c.rug.toString(16).padStart(6, '0')}`;
  ctx.fillRect(rugX + 6, rugY + 6, rugW - 12, rugH - 12);

  // Night dim overlay (warm cozy mood)
  if (phase === 'night') {
    ctx.fillStyle = 'rgba(14, 22, 51, 0.24)';
    ctx.fillRect(0, 0, w, h);
  }
  return { floorY, roomColors: c };
}

export function drawAquarium(ctx, x, y, w, h, aqua, time) {
  const lv = Math.max(1, Math.min(3, aqua.level || 1));
  ctx.fillStyle = '#2B2228';
  ctx.fillRect(x - 3, y - 3, w + 6, h + 6);
  ctx.fillStyle = '#7AA9C4';
  ctx.fillRect(x, y, w, h);
  ctx.fillStyle = '#3B6F99';
  ctx.fillRect(x + 3, y + 6, w - 6, h - 14);
  // Gravel
  ctx.fillStyle = '#D8B98A';
  ctx.fillRect(x + 3, y + h - 8, w - 6, 5);
  // Kelp
  ctx.fillStyle = '#5DAE52';
  for (let i = 0; i < 2 + lv; i++) {
    const kx = x + 10 + i * Math.floor((w - 20) / (1 + lv));
    const sway = Math.round(Math.sin(time * 2 + i) * 2);
    ctx.fillRect(kx + sway, y + h - 22, 3, 14);
  }
  // Bubbles
  ctx.fillStyle = 'rgba(220, 245, 255, 0.8)';
  for (let i = 0; i < 4; i++) {
    const bx = x + 12 + ((i * 19) % (w - 20));
    const by = y + h - 12 - (((time * 18 + i * 15) % (h - 22)));
    ctx.fillRect(bx, by, 3, 3);
  }
  // Creatures
  (aqua.creatures || []).forEach((cr, idx) => {
    const spec = AQUA_SPECIES[cr.species] || AQUA_SPECIES.goldfish;
    const fx = x + 10 + ((Math.sin(time * (0.6 + idx * 0.15) + idx * 2.1) * 0.5 + 0.5) * (w - 24));
    const fy = y + 14 + ((idx * 13) % Math.max(12, h - 28)) + Math.sin(time * 2 + idx) * 2;
    const col = `#${spec.color.toString(16).padStart(6, '0')}`;
    const fin = `#${spec.fin.toString(16).padStart(6, '0')}`;
    const sz = cr.species === 'orca' ? 14 : (cr.species === 'turtle' ? 10 : 8);
    ctx.fillStyle = col;
    ctx.fillRect(Math.round(fx), Math.round(fy), sz, Math.max(5, sz - 3));
    ctx.fillStyle = fin;
    ctx.fillRect(Math.round(fx - 3), Math.round(fy + 1), 3, Math.max(3, sz - 5));
    ctx.fillStyle = '#2B2228';
    ctx.fillRect(Math.round(fx + sz - 3), Math.round(fy + 1), 2, 2);
  });
}

export function drawMeadowBackdrop(ctx, w, h, time) {
  const grad = ctx.createLinearGradient(0, 0, 0, h * 0.65);
  grad.addColorStop(0, '#9FD4F5');
  grad.addColorStop(1, '#D6EEFC');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, w, h);

  // Clouds
  ctx.fillStyle = '#FFFFFF';
  for (let i = 0; i < 3; i++) {
    const cx = ((time * 12 + i * 160) % (w + 80)) - 40;
    const cy = 50 + (i % 2) * 32;
    ctx.fillRect(cx, cy, 48, 16);
    ctx.fillRect(cx + 10, cy - 8, 28, 10);
  }
  // Hills
  const gy = Math.round(h * 0.62);
  ctx.fillStyle = '#6CB264';
  ctx.fillRect(0, gy - 26, w, 28);
  ctx.fillStyle = '#8CCB7A';
  ctx.fillRect(0, gy - 12, w, 14);
  // Grass & path
  ctx.fillStyle = '#79C25B';
  ctx.fillRect(0, gy, w, h - gy);
  ctx.fillStyle = '#D8B98A';
  ctx.fillRect(0, gy + 28, w, 34);
  ctx.fillStyle = '#BF9C6C';
  ctx.fillRect(0, gy + 58, w, 4);
  // Flowers
  const flowerCols = ['#FFD447', '#FFF8F0', '#F59AC0'];
  for (let i = 0; i < 10; i++) {
    ctx.fillStyle = flowerCols[i % 3];
    ctx.fillRect((i * 47 + 16) % w, gy + 10 + (i % 2) * 62, 5, 5);
  }
  return { groundY: gy + 44 };
}
