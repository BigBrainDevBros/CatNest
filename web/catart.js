// CatNest Mobile PWA — Exact 1:1 port of desktop CatArtist (Sources/CatNest/cats/catart.swift)
// and LifeStage.dims (Sources/CatNest/cats/growth.swift).

import { INK, makePalette, EYE_COLORS, hexToRGB } from './data.js';
import { PixelGrid, Part } from './pixelart.js';

export const CAT_CANVAS = {
  width: 36,
  height: 34,
  footY: 1,
  centerX: 18,
};

export const LIFE_STAGE_DIMS = {
  kitten: { bodyW: 9, bodyH: 5, legH: 2, headW: 9, headH: 7, tailLen: 5, legW: 1, paws: true, walkSpeed: 38 },
  young: { bodyW: 11, bodyH: 6, legH: 3, headW: 9, headH: 7, tailLen: 7, legW: 1, paws: true, walkSpeed: 46 },
  adult: { bodyW: 14, bodyH: 8, legH: 3, headW: 11, headH: 9, tailLen: 9, legW: 2, paws: true, walkSpeed: 52 },
};

const REGION_WHITE_THRESHOLD = {
  paw: 0.12,
  chest: 0.22,
  muzzle: 0.32,
  belly: 0.42,
  blaze: 0.55,
  leg: 0.6,
  tailTip: 0.66,
  haunch: 0.8,
  back: 0.88,
  head: 2,
  forehead: 2,
  ear: 2,
  tail: 2,
};

const TAIL_UP = [[-1, 0], [-2, 1], [-2, 2], [-3, 3], [-3, 4], [-3, 5], [-2, 6], [-2, 7], [-1, 8]];
const TAIL_BACK = [[-1, 0], [-2, 0], [-3, 1], [-4, 1], [-5, 1], [-6, 2]];
const TAIL_GROUND = [[-1, 0], [-2, 0], [-3, 0], [-4, 0], [-5, 1], [-5, 2], [-5, 3], [-4, 4], [-4, 5]];
const TAIL_HANG = [[-1, 0], [-2, -1], [-2, -2], [-3, -3], [-3, -4], [-4, -4], [-5, -4], [-6, -3], [-7, -3]];

const idiv = (a, b) => Math.trunc(a / b);

function santaSuitInk(region, far) {
  if (region === 'chest' || region === 'belly') return INK.accessoryAccent;
  if (region === 'back' || region === 'haunch' || region === 'leg') return far ? INK.yarnDark : INK.accessoryPrimary;
  return null;
}

function drawSantaHat(g, c, top, big) {
  const hat = new Part();
  const half = big ? 3 : 2;
  const rows = big
    ? [[-2, 2, 1], [-1, 3, 2], [0, 4, 3], [2, 5, 4]]
    : [[-1, 2, 1], [0, 3, 2]];
  for (const [x0, x1, dy] of rows) {
    for (let x = x0; x <= x1; x++) hat.add(c + x, top + dy, INK.accessoryPrimary);
  }
  const [tx, ty] = big ? [5, 2] : [4, 1];
  for (let dx = 0; dx <= 1; dx++) {
    for (let dy = 0; dy <= 1; dy++) hat.add(c + tx + dx, top + ty + dy, INK.accessoryAccent);
  }
  for (let x = -half; x <= half; x++) hat.add(c + x, top, INK.accessoryAccent);
  g.stamp(hat, 'full');
}

export class CatArtist {
  constructor(coat, dims, accessory = null) {
    this.coat = coat || { base: 'orange', tabby: false, whiteSpotting: 0 };
    this.dims = dims || LIFE_STAGE_DIMS.adult;
    this.legWidth = this.dims.legW;
    this.bigPaws = this.dims.paws;
    this.accessory = accessory || null;
    this.foot = CAT_CANVAS.footY;
    this.cx = CAT_CANVAS.centerX;
  }

  fur(region, stripe = false, far = false) {
    if (this.accessory === 'santaSuit') {
      const cloth = santaSuitInk(region, far);
      if (cloth !== null) return cloth;
    }
    const white = Math.min(Math.max(this.coat.whiteSpotting || 0, 0), 1);
    const thr = REGION_WHITE_THRESHOLD[region] ?? 2;
    if (white >= thr) return far ? INK.whiteShade : INK.white;
    if (this.coat.tabby && stripe) return INK.stripe;
    return far ? INK.shade : INK.base;
  }

  draw(pose = 'stand', frame = 0, eyesClosed = false, facingLeft = false) {
    const g = new PixelGrid(CAT_CANVAS.width, CAT_CANVAS.height);
    const eyes = eyesClosed ? 'closed' : 'open';
    switch (pose) {
      case 'stand':
        this.drawSide(g, 0, 'normal', frame, { kind: 'normal', eyes });
        break;
      case 'walk':
        this.drawSide(g, frame % 4, 'normal', idiv(frame, 2), { kind: 'normal', eyes });
        break;
      case 'crouch':
        this.drawSide(g, 0, 'crouch', 0, { kind: 'normal', eyes });
        break;
      case 'leap':
        this.drawSide(g, 0, 'leap', 0, { kind: 'normal', eyes: 'open' });
        break;
      case 'eat':
        this.drawSide(g, 0, 'normal', 0, { kind: 'eating', bob: frame % 2 });
        break;
      case 'sit':
        this.drawSit(g, frame, eyes, null);
        break;
      case 'lick':
        this.drawSit(g, 0, 'closed', frame % 4);
        break;
      case 'stretch':
        this.drawStretch(g, frame % 2);
        break;
      case 'yawn':
        this.drawSit(g, 0, 'closed', null, { kind: 'yawn', open: frame % 2 === 1 });
        break;
      case 'earScratch':
        this.drawSit(g, 0, 'closed', null, { kind: 'earScratch', f: frame % 2 });
        break;
      case 'treat':
        this.drawSit(g, frame, 'closed', null, { kind: 'treat', f: frame % 2 });
        break;
      case 'beg':
        this.drawScratch(g, frame % 2, true, eyes);
        break;
      case 'loaf':
        this.drawLoaf(g, frame, eyes);
        break;
      case 'sleep':
        this.drawSleep(g, frame % 2);
        break;
      case 'dangle':
        this.drawDangle(g, frame % 2);
        break;
      case 'swat':
        this.drawSide(g, 0, 'normal', 1, { kind: 'normal', eyes: 'open' }, frame % 2);
        break;
      case 'sniff':
        this.drawSide(g, 0, 'normal', frame, { kind: 'lowered', bob: frame % 2 });
        break;
      case 'scratch':
        this.drawScratch(g, frame % 2, false, 'closed');
        break;
      case 'roll':
        this.drawRoll(g, frame % 2);
        break;
      case 'headTilt':
        this.drawSit(g, frame, eyes, null, { kind: 'headTilt', f: frame % 2 });
        break;
      case 'snuggle':
        this.drawSnuggle(g, frame % 2);
        break;
      case 'happyBounce':
      case 'happy':
        this.drawHappyBounce(g, frame % 2);
        break;
      default:
        this.drawSide(g, 0, 'normal', frame, { kind: 'normal', eyes });
        break;
    }
    if (facingLeft) g.flipHorizontally();
    return g;
  }

  drawSide(g, legPhase, legs, tailFrame, head, swat = null) {
    const d = this.dims;
    const foot = this.foot;
    const legH = legs === 'crouch' ? Math.max(1, d.legH - 1) : d.legH;
    const span = d.bodyW + d.headW - 3 + 2;
    const bx0 = this.cx - idiv(span, 2) + 2;
    const bx1 = bx0 + d.bodyW - 1;
    const by0 = foot + legH;
    const by1 = by0 + d.bodyH - 1;

    if (legs === 'leap') {
      this.drawTail(g, [bx0, by1 - 1], TAIL_BACK, 0, 6);
    } else {
      this.drawTail(g, [bx0, by1 - 1], TAIL_UP, tailFrame % 2 === 1 ? 1 : 0);
    }

    let backFar, backNear, frontFar, frontNear;
    if (this.legWidth === 1) {
      const space = this.bigPaws ? 3 : 2;
      backFar = bx0 + 1; backNear = backFar + space;
      frontNear = bx1 - (this.bigPaws ? 1 : 0); frontFar = frontNear - space;
    } else {
      const gap = d.bodyW >= 12 ? 1 : 0;
      backFar = bx0; backNear = bx0 + 2 + gap;
      frontFar = bx1 - 3 - gap; frontNear = bx1 - 1;
    }
    let bottomA = foot, bottomB = foot;
    if (legPhase === 1) {
      backNear += 1; frontFar += 1; backFar -= 1; frontNear -= 1; bottomA += 1;
    } else if (legPhase === 3) {
      backFar += 1; frontNear += 1; backNear -= 1; frontFar -= 1; bottomB += 1;
    }
    if (legs === 'leap') {
      backFar = bx0 - 2; backNear = bx0;
      frontFar = bx1 - 1; frontNear = bx1 + 1;
      bottomA = foot + 1; bottomB = foot + 1;
    }

    this.drawLeg(g, backFar, bottomB, by0, true);
    this.drawLeg(g, frontFar, bottomA, by0, true);

    const body = new Part();
    const bellyRows = d.bodyH >= 6 ? 2 : 1;
    body.roundRect(bx0, by0, bx1, by1, 2, (x, y) => {
      const lx = x - bx0, ly = y - by0;
      if (ly < bellyRows) return this.fur(lx >= d.bodyW - 4 ? 'chest' : 'belly');
      if (lx >= d.bodyW - 3 && ly <= idiv(d.bodyH, 2)) return this.fur('chest');
      return this.fur('back', lx % 3 === 1);
    });
    g.stamp(body, 'silhouette');

    this.drawLeg(g, backNear, bottomA, by0, false);
    if (swat !== null) {
      if (swat === 0) {
        this.drawLeg(g, frontNear - 2 + this.legWidth, foot + 2, by0, false, 'full');
      } else {
        const arm = new Part();
        for (let x = bx1 - 1; x <= bx1 + 3; x++) {
          for (let y = by0 - this.legWidth + 1; y <= by0; y++) {
            arm.add(x, y, x >= bx1 + 2 ? this.fur('paw') : this.fur('leg'));
          }
        }
        g.stamp(arm, 'full');
      }
    } else {
      this.drawLeg(g, frontNear, bottomB, by0, false);
    }

    if (head.kind === 'normal') {
      this.drawHead(g, bx1 - 2, by1 - 2, head.eyes);
    } else if (head.kind === 'eating') {
      const hx0 = bx1 - 1;
      this.drawHead(g, hx0, foot + 1 + head.bob, 'closed');
      this.drawBowl(g, hx0 + d.headW - 3, foot);
    } else if (head.kind === 'lowered') {
      this.drawHead(g, bx1 - 1, foot + 1 + head.bob, 'open');
    }
  }

  drawScratch(g, frame, beg = false, eyes = 'closed') {
    const d = this.dims;
    const foot = this.foot;
    const torsoH = d.legH + d.bodyH + idiv(d.legH, 2) + 1;
    const haunchW = idiv(d.bodyW, 2) + 1;
    const haunchH = idiv((d.legH + d.bodyH) * 2, 3);
    const chestW = Math.max(4, idiv(d.bodyW, 3) + 1);
    const sx0 = this.cx - idiv(haunchW + 4, 2);
    const chestX1 = sx0 + haunchW + 1;
    const chestX0 = chestX1 - chestW + 1;

    this.drawTail(g, [sx0, foot + 1], TAIL_GROUND, frame);

    const haunch = new Part();
    haunch.roundRect(sx0, foot, sx0 + haunchW - 1, foot + haunchH - 1, 3, (x, y) => (
      y === foot ? this.fur('belly') : this.fur('haunch', (x - sx0) % 3 === 1)
    ));
    g.stamp(haunch, 'silhouette');

    const chest = new Part();
    chest.roundRect(chestX0, foot + 1, chestX1, foot + torsoH - 1, 2, (x, y) => (
      x - chestX0 >= chestW - 3 ? this.fur('chest') : this.fur('back', (y - foot) % 3 === 1)
    ));
    g.stamp(chest, 'silhouette');
    this.drawLeg(g, chestX0, foot, foot + 2, false);

    const hx0 = idiv(chestX0 + chestX1, 2) - idiv(d.headW, 2) - 2;
    const hy0 = foot + torsoH - 2;
    this.drawHead(g, hx0, hy0, eyes);

    const armBottom = foot + idiv(torsoH, 2);
    if (beg) {
      const top = hy0 - 1 + frame;
      this.drawLeg(g, chestX1, armBottom, top, true, 'full', false);
      this.drawLeg(g, chestX1 + this.legWidth + 1, armBottom, top, false, 'full', false);
      return;
    }
    this.drawLeg(g, chestX1, armBottom, hy0 + (frame === 0 ? 1 : 3), true, 'full', false);
    this.drawLeg(g, chestX1 + this.legWidth + 1, armBottom, hy0 + (frame === 0 ? 3 : 1), false, 'full', false);
  }

  drawRoll(g, frame) {
    const d = this.dims;
    const foot = this.foot;
    const lw = d.bodyW + 1, lh = Math.max(3, d.bodyH - 1);
    const lx0 = this.cx - idiv(lw, 2) - 2;
    const lx1 = lx0 + lw - 1;

    this.drawTail(g, [lx0, foot + 1], TAIL_GROUND, frame);

    const body = new Part();
    body.roundRect(lx0, foot, lx1, foot + lh - 1, 3, (x, y) => (
      y - foot >= lh - 2 ? this.fur('belly') : this.fur('back', (x - lx0) % 3 === 1)
    ));
    g.stamp(body, 'silhouette');

    const legLen = Math.max(2, d.legH);
    const xs = [lx0 + 2, lx0 + 4 + (d.bodyW >= 12 ? 1 : 0), lx1 - 6, lx1 - 4];
    xs.forEach((x, i) => {
      const up = (i + frame) % 2 === 0 ? legLen : legLen - 1;
      const base = foot + lh - 1;
      const leg = new Part();
      for (let y = base; y <= base + up; y++) {
        for (let dx = 0; dx < this.legWidth; dx++) {
          leg.add(x + dx, y, y === base + up ? this.fur('paw', false, i % 2 === 0) : this.fur('leg', false, i % 2 === 0));
        }
      }
      g.stamp(leg, 'silhouette');
    });

    this.drawHead(g, lx1 - idiv(d.headW, 2), foot, 'closed');
    g.anchor = { x: lx0 + idiv(lw, 2), y: foot + lh + 1 };
  }

  drawSit(g, tailFrame, eyes, lickFrame, extra = { kind: 'none' }) {
    const d = this.dims;
    const foot = this.foot;
    const torsoH = d.legH + d.bodyH;
    const haunchW = idiv(d.bodyW, 2) + 2;
    const haunchH = idiv(torsoH * 2, 3) + 1;
    const chestW = Math.max(4, idiv(d.bodyW, 3) + 1);
    const sx0 = this.cx - idiv(haunchW + 2, 2);
    const chestX1 = sx0 + haunchW + 1;
    const chestX0 = chestX1 - chestW + 1;

    this.drawTail(g, [sx0, foot + 1], TAIL_GROUND, tailFrame % 2 === 1 ? 1 : 0);

    const haunch = new Part();
    haunch.roundRect(sx0, foot, sx0 + haunchW - 1, foot + haunchH - 1, 3, (x, y) => {
      const lx = x - sx0, ly = y - foot;
      return ly === 0 ? this.fur('belly') : this.fur('haunch', lx % 3 === 1);
    });
    g.stamp(haunch, 'silhouette');

    const chest = new Part();
    chest.roundRect(chestX0, foot, chestX1, foot + torsoH - 1, 2, (x, y) => {
      if (x - chestX0 >= chestW - 3) return this.fur('chest');
      return this.fur('back', (y - foot) % 3 === 1);
    });
    g.stamp(chest, 'silhouette');

    const licking = lickFrame !== null;
    let bob = (lickFrame ?? 1) % 2 === 0 ? -1 : 0;
    let mouth = 'closed';
    let headShiftX = 0;
    let tiltDir = 0;
    if (extra.kind === 'yawn' && extra.open) { bob = 1; mouth = 'open'; }
    else if (extra.kind === 'earScratch') { bob = extra.f === 0 ? 0 : -1; }
    else if (extra.kind === 'treat') { bob = extra.f === 0 ? -1 : 0; mouth = extra.f === 0 ? 'tongue' : 'closed'; }
    else if (extra.kind === 'headTilt') { headShiftX = extra.f === 0 ? 1 : -1; tiltDir = extra.f === 0 ? 1 : -1; }

    const hx0 = idiv(chestX0 + chestX1, 2) + 1 - idiv(d.headW, 2) + headShiftX;
    const hy0 = foot + torsoH - 2 + bob;
    const c = hx0 + idiv(d.headW, 2);

    if (licking) {
      this.drawLeg(g, chestX1 - this.legWidth + 1, foot, foot + idiv(torsoH, 2), true);
      this.drawHead(g, hx0, hy0, 'closed');
      const lf = lickFrame;
      const pawLift = lf === 2 ? 1 : 0;
      const paw = new Part();
      const armBottom = Math.max(foot + idiv(torsoH, 2), hy0 - 3 + pawLift);
      for (let y = armBottom; y <= hy0 + pawLift; y++) {
        for (let x = c + 1; x <= c + this.legWidth; x++) {
          paw.add(x, y, y >= hy0 - 1 + pawLift ? this.fur('paw') : this.fur('leg'));
        }
      }
      g.stamp(paw, 'full');
      if (lf === 0 || lf === 2) g.set(c, hy0, INK.tongue);
    } else {
      this.drawLeg(g, chestX1 - this.legWidth + 1, foot, foot + idiv(torsoH, 2), false, 'full');
      this.drawHead(g, hx0, hy0, eyes, mouth, tiltDir);
    }

    if (extra.kind === 'earScratch') {
      const leg = new Part();
      const x0 = sx0 + idiv(haunchW, 2), y0 = foot + haunchH - 1;
      const x1 = hx0 - 1, y1 = hy0 + idiv(d.headH, 2) - 1 + extra.f;
      leg.line(x0, y0, x1, y1, this.fur('leg'));
      if (this.legWidth > 1) leg.line(x0, y0 - 1, x1, y1 - 1, this.fur('leg'));
      leg.add(x1, y1, this.fur('paw'));
      leg.add(x1, y1 + 1, this.fur('paw'));
      g.stamp(leg, 'full');
    }
  }

  drawStretch(g, frame) {
    const d = this.dims;
    const foot = this.foot;
    const span = d.bodyW + d.headW - 3 + 2;
    const bx0 = this.cx - idiv(span, 2) + 1;
    const bx1 = bx0 + d.bodyW - 1;
    const by0 = foot + d.legH;
    const dropMax = d.legH + frame;

    this.drawTail(g, [bx0, by0 + d.bodyH - 2], TAIL_UP, frame);

    const backFar = this.legWidth === 1 ? bx0 + 1 : bx0;
    this.drawLeg(g, backFar, foot, by0, true);
    this.drawLeg(g, backFar + (this.legWidth === 1 ? (this.bigPaws ? 3 : 2) : 2), foot, by0, false);

    const body = new Part();
    for (let x = bx0; x <= bx1; x++) {
      const lx = x - bx0;
      const drop = idiv(lx * dropMax, Math.max(1, d.bodyW - 1));
      const y0 = Math.max(foot, by0 - drop), y1 = by0 + d.bodyH - 1 - drop;
      if (y1 < y0) continue;
      for (let y = y0; y <= y1; y++) {
        if ((lx === 0 || lx === d.bodyW - 1) && (y === y0 || y === y1)) continue;
        body.add(x, y, y === y0 ? this.fur(lx >= d.bodyW - 4 ? 'chest' : 'belly') : this.fur('back', lx % 3 === 1));
      }
    }
    g.stamp(body, 'silhouette');

    const hx0 = bx1 - 2;
    const arms = new Part();
    const armEnd = hx0 + d.headW + 1;
    for (let x = bx1 - 1; x <= armEnd; x++) {
      for (let dy = 0; dy < this.legWidth; dy++) {
        arms.add(x, foot + dy, x >= armEnd - 1 ? this.fur('paw') : this.fur('leg'));
      }
    }
    g.stamp(arms, 'full');
    this.drawHead(g, hx0, foot + this.legWidth, 'closed');
  }

  drawLoaf(g, tailFrame, eyes) {
    const d = this.dims;
    const foot = this.foot;
    const lw = d.bodyW + 1, lh = d.bodyH;
    const span = 3 + lw + idiv(d.headW, 2);
    const lx0 = this.cx - idiv(span, 2) + 3;
    const lx1 = lx0 + lw - 1;

    this.drawTail(g, [lx0, foot + 1], TAIL_GROUND, tailFrame % 2 === 1 ? 1 : 0);

    const body = new Part();
    body.roundRect(lx0, foot, lx1, foot + lh - 1, 3, (x, y) => {
      const lx = x - lx0, ly = y - foot;
      if (ly === 0) return this.fur('belly');
      if (lx >= lw - 4 && ly < idiv(lh, 2)) return this.fur('chest');
      return this.fur('back', lx % 3 === 1);
    });
    g.stamp(body, 'silhouette');

    const paws = new Part();
    for (let x = lx1 - 1; x <= lx1 + 2; x++) paws.add(x, foot, this.fur('paw'));
    g.stamp(paws, 'full');

    this.drawHead(g, lx1 - idiv(d.headW, 2) - 1, foot + lh - 3, eyes);
  }

  drawSleep(g, breath) {
    const d = this.dims;
    const foot = this.foot;
    const lw = d.bodyW + 1, lh = d.bodyH - 1 + breath;
    const span = 3 + lw + idiv(d.headW, 2);
    const lx0 = this.cx - idiv(span, 2) + 3;
    const lx1 = lx0 + lw - 1;

    this.drawTail(g, [lx0, foot + 1], TAIL_GROUND, 0);

    const body = new Part();
    body.roundRect(lx0, foot, lx1, foot + lh - 1, 3, (x, y) => {
      const lx = x - lx0, ly = y - foot;
      if (ly === 0) return this.fur('belly');
      return this.fur('back', lx % 3 === 1);
    });
    g.stamp(body, 'silhouette');
    this.drawHead(g, lx1 - idiv(d.headW, 2) - 1, foot, 'closed');
  }

  drawSnuggle(g, breath) {
    const d = this.dims;
    const foot = this.foot;
    const lw = d.bodyW, lh = d.bodyH + breath;
    const lx0 = this.cx - idiv(lw, 2);
    const lx1 = lx0 + lw - 1;

    this.drawTail(g, [lx0, foot + 1], TAIL_GROUND, 0, 6);
    const body = new Part();
    body.roundRect(lx0, foot, lx1, foot + lh - 1, 3, (x, y) => {
      const lx = x - lx0, ly = y - foot;
      if (ly === 0) return this.fur('belly');
      return this.fur('back', lx % 3 === 1);
    });
    g.stamp(body, 'silhouette');
    this.drawHead(g, lx1 - idiv(d.headW, 2) - 2, foot + 1, 'closed');
  }

  drawHappyBounce(g, frame) {
    const d = this.dims;
    const foot = this.foot;
    const lift = frame === 1 ? 2 : 0;
    const span = d.bodyW + d.headW - 3 + 2;
    const bx0 = this.cx - idiv(span, 2) + 2;
    const bx1 = bx0 + d.bodyW - 1;
    const by0 = foot + d.legH + lift;
    const by1 = by0 + d.bodyH - 1;

    this.drawTail(g, [bx0, by1 - 1], TAIL_UP, frame);
    this.drawLeg(g, bx0 + 1, foot + lift, by0, true);
    this.drawLeg(g, bx1 - this.legWidth, foot + lift, by0, true);
    const body = new Part();
    body.roundRect(bx0, by0, bx1, by1, 2, (x, y) => {
      const lx = x - bx0, ly = y - by0;
      if (ly < 2) return this.fur(lx >= d.bodyW - 4 ? 'chest' : 'belly');
      return this.fur('back', lx % 3 === 1);
    });
    g.stamp(body, 'silhouette');
    this.drawLeg(g, bx0 + 2, foot + lift, by0, false);
    this.drawLeg(g, bx1 - this.legWidth - 1, foot + lift + (frame === 1 ? 1 : 0), by0, false);
    this.drawHead(g, bx1 - 2, by1 - 2 + (frame === 1 ? 1 : 0), 'closed');
  }

  drawDangle(g, swing) {
    const d = this.dims;
    const foot = this.foot;
    const vw = d.bodyH, vh = d.bodyW - 3;
    const vx0 = this.cx - idiv(vw, 2), vx1 = vx0 + vw - 1;
    const vy0 = foot + d.legH, vy1 = vy0 + vh - 1;

    this.drawTail(g, [vx0, vy0 + 2], TAIL_HANG, swing);

    this.drawLeg(g, vx0 + swing + (this.legWidth === 1 ? 1 : 0), foot, vy0 + 1, false, 'silhouette', false);
    this.drawLeg(g, vx1 - this.legWidth + 1 + swing - (this.legWidth === 1 ? 1 : 0), foot, vy0 + 1, false, 'silhouette', false);

    const body = new Part();
    body.roundRect(vx0, vy0, vx1, vy1, 2, (x, y) => {
      const center = Math.abs(2 * x - (vx0 + vx1)) <= idiv(vw, 2);
      return center ? this.fur('belly') : this.fur('back', (y - vy0) % 3 === 1);
    });
    g.stamp(body, 'silhouette');

    const armTop = vy1 - 2, armBottom = vy1 - 3 - d.legH;
    this.drawLeg(g, vx0 - 1, armBottom, armTop, false, 'full', false);
    this.drawLeg(g, vx1 + 2 - this.legWidth, armBottom, armTop, false, 'full', false);

    this.drawHead(g, this.cx - idiv(d.headW, 2), vy1 - 1, 'open');
  }

  drawTail(g, base, path, sway, maxLen = 99) {
    const p = new Part();
    const n = Math.min(this.dims.tailLen, path.length, maxLen);
    for (let i = 0; i < n; i++) {
      let [dx, dy] = path[i];
      if (i >= idiv(n, 2)) dx += sway;
      const region = i >= n - 2 ? 'tailTip' : 'tail';
      const ink = this.fur(region, i % 2 === 1);
      p.add(base[0] + dx, base[1] + dy, ink);
      if (this.dims.bodyW >= 14) {
        p.add(base[0] + dx, base[1] + dy + 1, ink);
        if (i === n - 1) p.add(base[0] + dx - 1, base[1] + dy, ink);
      }
    }
    g.stamp(p, 'silhouette');
  }

  drawLeg(g, x, bottom, top, far, outline = 'silhouette', paw = true) {
    if (top < bottom) return;
    const p = new Part();
    for (let y = bottom; y <= top; y++) {
      const ly = y - bottom;
      for (let dx = 0; dx < this.legWidth; dx++) {
        const ink = ly === 0 ? this.fur('paw', false, far) : this.fur('leg', ly % 2 === 0, far);
        p.add(x + dx, y, ink);
      }
    }
    if (this.bigPaws && paw) p.add(x + this.legWidth, bottom, this.fur('paw', false, far));
    g.stamp(p, outline);
  }

  drawHead(g, x0, y0, eyes, mouth = 'closed', tilt = 0) {
    const w = this.dims.headW, h = this.dims.headH;
    const c = x0 + idiv(w, 2);
    const gap = idiv(w, 2) - 2;
    const eyeY = y0 + idiv(h, 2) - 1;
    const noseY = eyeY - 1;
    const isPlushAdult = h >= 9;

    const p = new Part();
    p.roundRect(x0, y0, x0 + w - 1, y0 + h - 1, 2, (x, y) => {
      const ly = y - y0, dxc = Math.abs(x - c);
      if (y <= noseY && dxc <= 1) return this.fur('muzzle');
      if (dxc === 0 && y > noseY && ly < h - 1) return this.fur('blaze');
      const forehead = ly >= h - 2;
      const stripe = (ly === h - 1 && dxc % 2 === 0 && dxc <= 2)
        || (ly === h - 2 && dxc === 1)
        || (ly === idiv(h, 2) && (x === x0 || x === x0 + w - 1));
      return this.fur(forehead ? 'forehead' : 'head', stripe);
    });
    if (isPlushAdult) {
      p.add(x0 - 1, noseY, this.fur('head'));
      p.add(x0 - 1, noseY + 1, this.fur('head'));
      p.add(x0 + w, noseY, this.fur('head'));
      p.add(x0 + w, noseY + 1, this.fur('head'));
    }
    const earBase = w >= 11 ? 3 : 2;
    const leftLift = tilt < 0 ? 1 : 0;
    const rightLift = tilt > 0 ? 1 : 0;
    for (let r = 0; r < earBase; r++) {
      for (let i = 0; i < earBase - r; i++) {
        p.add(x0 + 1 + i, y0 + h + r + leftLift, this.fur('ear'));
        p.add(x0 + w - 2 - i, y0 + h + r + rightLift, this.fur('ear'));
      }
    }
    g.stamp(p, 'full');

    g.set(x0 + 2, y0 + h + leftLift, INK.innerEar);
    g.set(x0 + w - 3, y0 + h + rightLift, INK.innerEar);

    if (eyes === 'open') {
      if (isPlushAdult) {
        const leftX = c - gap;
        const rightX = c + gap - 1;
        for (const ex of [leftX, rightX]) {
          g.set(ex, eyeY, INK.eye);
          g.set(ex + 1, eyeY, INK.eye);
          g.set(ex, eyeY + 1, INK.white);
          g.set(ex + 1, eyeY + 1, INK.eye);
        }
      } else {
        for (const ex of [c - gap, c + gap]) {
          g.set(ex, eyeY, INK.eye);
          g.set(ex, eyeY + 1, INK.eye);
        }
      }
    } else {
      for (const ex of [c - gap - 1, c - gap, c + gap, c + gap + 1]) {
        g.set(ex, eyeY, INK.lid);
      }
    }

    g.set(c, noseY, INK.nose);
    if (mouth === 'tongue') {
      g.set(c, Math.max(y0, noseY - 1), INK.tongue);
    } else if (mouth === 'open') {
      for (let y = Math.max(y0, noseY - 2); y < Math.max(y0 + 1, noseY); y++) {
        for (let x = c - 1; x <= c + 1; x++) g.set(x, y, INK.tongue);
      }
    }
    g.set(c - gap - 1, noseY, INK.blush);
    g.set(c + gap + 1, noseY, INK.blush);
    if (isPlushAdult) {
      g.set(c - gap - 2, noseY, INK.blush);
      g.set(c + gap + 2, noseY, INK.blush);
    }
    if (this.accessory) {
      this.drawAccessory(g, this.accessory, x0, y0, w, h, c, gap, eyeY);
    }
    g.anchor = { x: c, y: y0 };
  }

  drawAccessory(g, accessory, x0, y0, w, h, c, gap, eyeY) {
    if (accessory === 'redCollar') {
      for (let x = c - 2; x <= c + 2; x++) g.set(x, y0, INK.accessoryPrimary);
      g.set(c, y0, INK.accessoryAccent);
    } else if (accessory === 'goldBell') {
      for (let x = c - 2; x <= c + 2; x++) g.set(x, y0, INK.accessoryPrimary);
      g.set(c, Math.max(0, y0 - 1), INK.accessoryAccent);
    } else if (accessory === 'bowTie') {
      for (let x = c - 2; x <= c + 2; x++) g.set(x, y0, INK.accessoryPrimary);
      g.set(c, y0, INK.accessoryAccent);
      g.set(c - 2, Math.max(0, y0 - 1), INK.accessoryPrimary);
      g.set(c + 2, Math.max(0, y0 - 1), INK.accessoryPrimary);
    } else if (accessory === 'bandana') {
      for (let x = c - 2; x <= c + 2; x++) g.set(x, y0, INK.accessoryPrimary);
      for (let x = c - 1; x <= c + 1; x++) g.set(x, Math.max(0, y0 - 1), INK.accessoryPrimary);
      g.set(c, Math.max(0, y0 - 1), INK.accessoryAccent);
    } else if (accessory === 'knitScarf') {
      for (let x = c - 3; x <= c + 3; x++) g.set(x, y0, (x - c) % 2 === 0 ? INK.accessoryPrimary : INK.accessoryAccent);
      g.set(c + 2, Math.max(0, y0 - 1), INK.accessoryPrimary);
      g.set(c + 2, Math.max(0, y0 - 2), INK.accessoryAccent);
    } else if (accessory === 'tinyCrown') {
      const top = y0 + h;
      for (let x = c - 2; x <= c + 2; x++) g.set(x, top, INK.accessoryPrimary);
      g.set(c - 2, top + 1, INK.accessoryPrimary);
      g.set(c, top + 1, INK.accessoryPrimary);
      g.set(c + 2, top + 1, INK.accessoryPrimary);
      g.set(c, top, INK.accessoryAccent);
    } else if (accessory === 'leafHat') {
      const top = y0 + h;
      g.set(c - 1, top, INK.accessoryPrimary);
      g.set(c, top, INK.accessoryAccent);
      g.set(c + 1, top, INK.accessoryPrimary);
      g.set(c, top + 1, INK.accessoryPrimary);
      g.set(c + 1, top + 1, INK.accessoryAccent);
    } else if (accessory === 'pixelGlasses') {
      for (const ex of [c - gap, c + gap]) {
        g.set(ex - 1, eyeY + 1, INK.accessoryPrimary);
        g.set(ex, eyeY + 1, INK.accessoryPrimary);
        g.set(ex + 1, eyeY + 1, INK.accessoryPrimary);
        g.set(ex, eyeY, INK.accessoryPrimary);
        g.set(ex - 1, eyeY, INK.accessoryAccent);
      }
      g.set(c, eyeY + 1, INK.accessoryPrimary);
    } else if (accessory === 'santaSuit') {
      drawSantaHat(g, c, y0 + h - 1, h >= 9);
    } else if (accessory === 'inkRibbon') {
      const top = y0 + h;
      for (let x = c - 2; x <= c + 2; x++) g.set(x, top, INK.accessoryPrimary);
      g.set(c, top, INK.accessoryAccent);
      g.set(c - 3, top - 1, INK.accessoryPrimary);
      g.set(c + 3, top - 1, INK.accessoryPrimary);
    }
  }

  drawBowl(g, x0, y0) {
    const p = new Part();
    for (let x = x0 + 1; x <= x0 + 4; x++) p.add(x, y0, INK.bowlDark);
    for (let x = x0; x <= x0 + 5; x++) {
      p.add(x, y0 + 1, INK.bowl);
      p.add(x, y0 + 2, INK.bowlRim);
    }
    for (let x = x0 + 1; x <= x0 + 4; x++) p.add(x, y0 + 3, x % 2 === 0 ? INK.food : INK.foodLight);
    g.stamp(p, 'full');
  }
}

export function drawCatGrid(coat, stage = 'adult', pose = 'stand', frame = 0, eyesClosed = false, facingLeft = false, accessory = null) {
  const dims = LIFE_STAGE_DIMS[stage] || LIFE_STAGE_DIMS.adult;
  const artist = new CatArtist(coat, dims, accessory);
  return artist.draw(pose, frame, eyesClosed, facingLeft);
}

const catCanvasCache = new Map();
export function clearCatSpriteCache() { catCanvasCache.clear(); }

export function getExactCatSprite(coat, stage = 'adult', pose = 'stand', frame = 0, eyesClosed = false, facingLeft = false, accessory = null, theme = 'classicWood') {
  const key = `${coat?.base || 'orange'}:${coat?.tabby ? 1 : 0}:${coat?.whiteSpotting || 0}:${coat?.eyeColor || 'standard'}:${stage}:${pose}:${frame}:${eyesClosed ? 1 : 0}:${facingLeft ? 1 : 0}:${accessory || ''}:${theme}`;
  let c = catCanvasCache.get(key);
  if (c) return c;
  if (catCanvasCache.size > 320) catCanvasCache.clear();
  const grid = drawCatGrid(coat, stage, pose, frame, eyesClosed, facingLeft, accessory);
  const pal = makePalette(coat, accessory, theme);
  const eyeSpec = EYE_COLORS[coat?.eyeColor || 'standard'];
  const ov = eyeSpec && eyeSpec.hex ? { [INK.eye]: hexToRGB(eyeSpec.hex) } : null;
  c = grid.toCanvas(pal, ov);
  catCanvasCache.set(key, c);
  return c;
}

const iconCache = new Map();
export function getIconSprite(kind = 'heart', theme = 'classicWood') {
  const key = `${kind}:${theme}`;
  let c = iconCache.get(key);
  if (c) return c;
  const pal = makePalette({ base: 'orange' }, null, theme);
  const grid = kind === 'zzz'
    ? PixelGrid.fromRows(['####', '..#.', '.#..', '####'], INK.zzz, INK.zzz)
    : PixelGrid.fromRows(['.#.#.', '#o###', '#####', '.###.', '..#..'], INK.heart, INK.heartLight);
  c = grid.toCanvas(pal);
  iconCache.set(key, c);
  return c;
}
