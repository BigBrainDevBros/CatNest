// CatNest Mobile PWA — Multi-species simulation, toy physics, Meadow Walk, and Study Timer.

import {
  FEEDER_CAPACITY, TOY_ORDER, TOY_INFO, STUDY_CONFIG, getSkyPhase,
} from './data.js';
import {
  getDogSprite, getSnakeSprite, getTigerSprite, getCritterSprite,
  getToySprite, getStationSprite, getCatTreeSprite, getHomeSprite, getDecorSprite,
  drawRoomBackdrop, drawAquarium, drawMeadowBackdrop,
} from './pixelart.js';
import { CAT_CANVAS, LIFE_STAGE_DIMS, getExactCatSprite, getIconSprite } from './catart.js';
import { completeWish, catStage, cheerPet } from './save.js';

export class AudioCues {
  constructor(save) {
    this.save = save;
    this.ctx = null;
  }
  play(kind) {
    if (!this.save.soundEnabled) return;
    if ((kind === 'meow' || kind === 'bark' || kind === 'purr') && !this.save.petCalls) return;
    try {
      if (!this.ctx) {
        const AC = window.AudioContext || window.webkitAudioContext;
        if (AC) this.ctx = new AC();
      }
      if (!this.ctx) return;
      if (this.ctx.state === 'suspended') this.ctx.resume().catch(() => {});
      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const gain = this.ctx.createGain();
      osc.connect(gain);
      gain.connect(this.ctx.destination);
      const vol = (this.save.soundVolume || 0.6) * 0.14;
      gain.gain.setValueAtTime(0.001, now);
      if (kind === 'meow') {
        osc.type = 'triangle';
        osc.frequency.setValueAtTime(520, now);
        osc.frequency.exponentialRampToValueAtTime(760, now + 0.08);
        osc.frequency.exponentialRampToValueAtTime(420, now + 0.24);
        gain.gain.linearRampToValueAtTime(vol, now + 0.03);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.26);
        osc.start(now); osc.stop(now + 0.27);
      } else if (kind === 'bark') {
        osc.type = 'square';
        osc.frequency.setValueAtTime(280, now);
        osc.frequency.exponentialRampToValueAtTime(160, now + 0.12);
        gain.gain.linearRampToValueAtTime(vol * 0.7, now + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.14);
        osc.start(now); osc.stop(now + 0.15);
      } else if (kind === 'chime' || kind === 'fish') {
        osc.type = 'sine';
        osc.frequency.setValueAtTime(660, now);
        osc.frequency.exponentialRampToValueAtTime(990, now + 0.12);
        gain.gain.linearRampToValueAtTime(vol, now + 0.02);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.2);
        osc.start(now); osc.stop(now + 0.21);
      } else {
        osc.type = 'sine';
        osc.frequency.setValueAtTime(440, now);
        gain.gain.linearRampToValueAtTime(vol * 0.5, now + 0.01);
        gain.gain.exponentialRampToValueAtTime(0.001, now + 0.06);
        osc.start(now); osc.stop(now + 0.07);
      }
    } catch {
      // audio blocked
    }
  }
}

export class StudyTimer {
  constructor() {
    this.phase = 'ready'; // ready | study | rest
    this.endsAt = null;
    this.pausedLeft = null;
    this.rounds = 0;
  }
  get isStudying() { return this.phase === 'study' && this.pausedLeft === null; }
  get isPaused() { return this.pausedLeft !== null; }
  get length() { return this.phase === 'rest' ? STUDY_CONFIG.restSeconds : STUDY_CONFIG.studySeconds; }
  remaining(now = Date.now()) {
    if (this.pausedLeft !== null) return this.pausedLeft;
    if (!this.endsAt) return this.length;
    return Math.max(0, (this.endsAt - now) / 1000);
  }
  progress(now = Date.now()) {
    if (this.phase === 'ready') return 0;
    return Math.max(0, Math.min(1, 1 - this.remaining(now) / this.length));
  }
  start(now = Date.now()) {
    this.phase = 'study';
    this.pausedLeft = null;
    this.endsAt = now + STUDY_CONFIG.studySeconds * 1000;
  }
  pause(now = Date.now()) {
    if (this.phase === 'ready' || this.isPaused) return;
    this.pausedLeft = this.remaining(now);
    this.endsAt = null;
  }
  resume(now = Date.now()) {
    if (this.pausedLeft === null) return;
    this.endsAt = now + this.pausedLeft * 1000;
    this.pausedLeft = null;
  }
  skip(now = Date.now()) {
    if (this.phase === 'study') {
      this.phase = 'rest';
      this.endsAt = now + STUDY_CONFIG.restSeconds * 1000;
    } else {
      this.phase = 'study';
      this.endsAt = now + STUDY_CONFIG.studySeconds * 1000;
    }
    this.pausedLeft = null;
  }
  reset() {
    this.phase = 'ready';
    this.endsAt = null;
    this.pausedLeft = null;
  }
  tick(now = Date.now()) {
    if (this.isPaused || !this.endsAt || now < this.endsAt) return null;
    const finished = this.phase;
    if (finished === 'study') {
      this.rounds += 1;
      this.phase = 'rest';
      this.endsAt = now + STUDY_CONFIG.restSeconds * 1000;
    } else {
      this.phase = 'study';
      this.endsAt = now + STUDY_CONFIG.studySeconds * 1000;
    }
    return finished;
  }
}

export class SanctuarySim {
  constructor(canvas, save, audio, onChange, onSelectPet) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.save = save;
    this.audio = audio;
    this.onChange = onChange;
    this.onSelectPet = onSelectPet;
    this.study = new StudyTimer();

    this.width = 390;
    this.height = 700;
    this.floorY = 500;
    this.time = 0;
    this.lastTs = 0;
    this.rafId = null;
    this.entities = new Map();
    this.toyStates = new Map();
    this.particles = [];
    this.catnipUntil = 0;
    this.drag = null;
    this.mode = 'room'; // room | meadow
    this.walkDogId = null;
    this.walkBall = null;
    this.walkDogX = 120;
    this.walkFetches = 0;
    this.lastPersist = 0;
    this.hitTargets = [];

    this._bindEvents();
    this.syncEntities();
  }

  setSave(save) {
    this.save = save;
    this.audio.save = save;
    this.entities.clear();
    this.toyStates.clear();
    this.syncEntities();
  }

  resize() {
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    const rect = this.canvas.getBoundingClientRect();
    this.width = Math.max(300, Math.round(rect.width));
    this.height = Math.max(400, Math.round(rect.height));
    this.canvas.width = Math.round(this.width * dpr);
    this.canvas.height = Math.round(this.height * dpr);
    this.ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    this.ctx.imageSmoothingEnabled = false;
    this.floorY = Math.round(this.height * 0.72);
  }

  start() {
    this.resize();
    this.lastTs = performance.now();
    const loop = (ts) => {
      const dt = Math.min(0.05, Math.max(0.001, (ts - this.lastTs) / 1000));
      this.lastTs = ts;
      this.update(dt);
      this.render();
      this.rafId = requestAnimationFrame(loop);
    };
    this.rafId = requestAnimationFrame(loop);
  }

  stop() {
    if (this.rafId) cancelAnimationFrame(this.rafId);
    this.rafId = null;
  }

  allPetRecords() {
    const out = [];
    for (const r of this.save.cats || []) out.push({ species: 'cat', record: r });
    for (const r of this.save.dogs || []) out.push({ species: 'dog', record: r });
    for (const r of this.save.snakes || []) out.push({ species: 'snake', record: r });
    for (const r of this.save.tigers || []) out.push({ species: 'tiger', record: r });
    for (const r of this.save.critters || []) out.push({ species: r.kind || 'bird', record: r });
    return out;
  }

  syncEntities() {
    const alive = new Set();
    const list = this.allPetRecords();
    list.forEach(({ species, record }, i) => {
      alive.add(record.id);
      if (!this.entities.has(record.id)) {
        const x = 60 + ((i * 73) % Math.max(120, this.width - 120));
        this.entities.set(record.id, {
          id: record.id,
          species,
          x,
          y: this.floorY + 24 + (i % 3) * 18,
          vx: (Math.random() < 0.5 ? -1 : 1) * (species === 'snake' ? 18 : 28),
          facingLeft: false,
          pose: 'stand',
          timer: 1 + Math.random() * 3,
          happyUntil: 0,
        });
      }
    });
    for (const id of this.entities.keys()) {
      if (!alive.has(id)) this.entities.delete(id);
    }

    // Toys on floor
    if (!Array.isArray(this.save.toys)) {
      this.save.toys = TOY_ORDER.map((kind, i) => ({ kind, inCabinet: i >= 2, x: null, slot: i }));
    }
    this.save.toys.forEach((t, i) => {
      if (!this.toyStates.has(t.kind)) {
        this.toyStates.set(t.kind, {
          kind: t.kind,
          x: typeof t.x === 'number' ? t.x : 70 + ((i * 55) % Math.max(120, this.width - 140)),
          y: this.floorY + 34,
          vx: 0,
          vy: 0,
          activeUntil: 0,
          dotX: null,
        });
      }
    });
  }

  spawnParticles(x, y, type, count = 4) {
    for (let i = 0; i < count; i++) {
      this.particles.push({
        x: x + (Math.random() * 20 - 10),
        y: y - Math.random() * 8,
        vx: (Math.random() * 24 - 12),
        vy: -22 - Math.random() * 20,
        life: 1 + Math.random() * 0.5,
        age: 0,
        type,
      });
    }
  }

  sprinkleCatnip() {
    this.catnipUntil = this.time + 22;
    this.save.cats.forEach((c) => {
      const e = this.entities.get(c.id);
      if (e) {
        e.pose = 'play';
        e.happyUntil = this.time + 8;
        this.spawnParticles(e.x, e.y - 40, 'leaf', 5);
      }
      cheerPet('cat', c, 0.2);
    });
    this.audio.play('meow');
    this.onChange('catnip');
  }

  startMeadowWalk(dogId) {
    this.mode = 'meadow';
    this.walkDogId = dogId;
    this.walkDogX = Math.round(this.width * 0.3);
    this.walkBall = null;
    this.walkFetches = 0;
  }

  exitMeadowWalk() {
    this.mode = 'room';
    this.walkDogId = null;
    this.walkBall = null;
  }

  update(dt) {
    this.time += dt;
    this.save.companionSeconds = (this.save.companionSeconds || 0) + dt;
    // fishClock is the companion-clock reading at the last payout, as on the desktop. At most one
    // payout per frame, however far behind it is.
    const sinceFish = this.save.companionSeconds - (this.save.fishClock ?? this.save.companionSeconds);
    if (sinceFish >= 30) {
      this.save.fishClock = this.save.companionSeconds - (sinceFish % 30);
      const petsCount = Math.max(1, this.allPetRecords().length);
      this.save.fish = (this.save.fish || 0) + Math.min(6, petsCount);
      this.onChange('fish');
    }

    // Study timer tick
    const studyDone = this.study.tick();
    if (studyDone === 'study') {
      this.save.fish = (this.save.fish || 0) + STUDY_CONFIG.rewardFish;
      this.save.diary.push({ at: new Date().toISOString(), text: `Finished a focus session (+${STUDY_CONFIG.rewardFish} fish)!` });
      this.audio.play('chime');
      this.onChange('study');
    }

    // Auto-feeder refills empty bowl
    if ((this.save.bowlFood || 0) <= 0.08 && (this.save.feederLevel || 0) > 0 && (this.save.feederStock || 0) > 0) {
      this.save.bowlFood = 1;
      this.save.feederStock = Math.max(0, this.save.feederStock - 1);
      this.audio.play('chime');
      this.onChange('feeder');
    }

    // Gentle needs decay
    const drainScale = this.study.isStudying ? 0.3 : 1;
    const tankScale = 1 / (1 + (this.save.tankLevel || 0) * 0.5);
    this.save.bowlFood = Math.max(0, (this.save.bowlFood ?? 1) - dt * 0.0022 * drainScale);
    this.save.water = Math.max(0, (this.save.water ?? 1) - dt * 0.0018 * drainScale * tankScale);

    // Update particles
    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.age += dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.age >= p.life) this.particles.splice(i, 1);
    }

    if (this.mode === 'meadow') {
      this._updateMeadow(dt);
      return;
    }

    // Update pets
    const catnipActive = this.time < this.catnipUntil;
    for (const { species, record } of this.allPetRecords()) {
      const e = this.entities.get(record.id);
      if (!e) continue;
      if (this.drag && this.drag.type === 'pet' && this.drag.id === e.id) {
        e.pose = 'dangle';
        continue;
      }
      e.timer -= dt;
      if (e.happyUntil > this.time) {
        e.pose = 'happy';
        continue;
      }
      if (this.study.isStudying) {
        e.pose = 'sleep';
        continue;
      }
      if (e.timer <= 0) {
        const r = Math.random();
        if (catnipActive && species === 'cat') {
          e.pose = r < 0.5 ? 'happyBounce' : 'walk';
          e.vx = (Math.random() < 0.5 ? -1 : 1) * 76;
          e.timer = 1.2 + Math.random();
        } else if (species === 'cat') {
          const st = catStage(this.save, record);
          const ws = (LIFE_STAGE_DIMS[st] || LIFE_STAGE_DIMS.adult).walkSpeed;
          if (r < 0.16) { e.pose = 'sleep'; e.vx = 0; e.timer = 4 + Math.random() * 5; }
          else if (r < 0.28) { e.pose = 'loaf'; e.vx = 0; e.timer = 3 + Math.random() * 4; }
          else if (r < 0.40) { e.pose = 'sit'; e.vx = 0; e.timer = 2.5 + Math.random() * 3; }
          else if (r < 0.50) { e.pose = 'lick'; e.vx = 0; e.timer = 2.5 + Math.random() * 2; }
          else if (r < 0.58) { e.pose = 'stretch'; e.vx = 0; e.timer = 1.6 + Math.random() * 1.2; }
          else if (r < 0.64) { e.pose = 'yawn'; e.vx = 0; e.timer = 1.4 + Math.random() * 1; }
          else if (r < 0.70) { e.pose = 'earScratch'; e.vx = 0; e.timer = 1.8 + Math.random() * 1; }
          else if (r < 0.76) { e.pose = 'headTilt'; e.vx = 0; e.timer = 2 + Math.random() * 1.5; }
          else if (r < 0.82) { e.pose = 'roll'; e.vx = 0; e.timer = 2 + Math.random() * 1.5; }
          else { e.pose = 'walk'; e.vx = (Math.random() < 0.5 ? -1 : 1) * ws; e.timer = 2.5 + Math.random() * 3.5; }
        } else if (r < 0.25) {
          e.pose = 'sleep';
          e.vx = 0;
          e.timer = 4 + Math.random() * 5;
        } else if (r < 0.45) {
          e.pose = 'sit';
          e.vx = 0;
          e.timer = 2.5 + Math.random() * 3;
        } else {
          e.pose = species === 'snake' ? 'slither' : 'walk';
          e.vx = (Math.random() < 0.5 ? -1 : 1) * (species === 'snake' ? 18 : 28);
          e.timer = 2.5 + Math.random() * 3.5;
        }
      }
      if (e.pose === 'walk' || e.pose === 'slither' || e.pose === 'play') {
        e.x += e.vx * dt;
        e.facingLeft = e.vx < 0;
        if (e.x < 38) { e.x = 38; e.vx = Math.abs(e.vx); }
        if (e.x > this.width - 38) { e.x = this.width - 38; e.vx = -Math.abs(e.vx); }
      }
      if (species === 'bird') {
        e.y = this.floorY - 95 + Math.sin(this.time * 2.5 + e.x * 0.02) * 14;
        e.pose = Math.abs(e.vx) > 5 ? 'fly' : e.pose;
      }
    }

    // Update toys on floor
    for (const t of this.save.toys || []) {
      if (t.inCabinet || !(this.save.unlockedToys || []).includes(t.kind)) continue;
      const st = this.toyStates.get(t.kind);
      if (!st) continue;
      if (this.drag && this.drag.type === 'toy' && this.drag.id === t.kind) continue;
      const active = this.time < st.activeUntil;
      if (t.kind === 'mouse' && active) {
        st.vx = st.vx || 64;
      }
      if (t.kind === 'bubbles' && active && Math.random() < dt * 4) {
        this.spawnParticles(st.x, st.y - 26, 'bubble', 1);
      }
      if (t.kind === 'laser' && active) {
        if (st.dotX === null || Math.random() < dt * 2.5) {
          st.dotX = 40 + Math.random() * (this.width - 80);
        }
      } else {
        st.dotX = null;
      }
      st.x += st.vx * dt;
      st.y += st.vy * dt;
      const gy = this.floorY + 34;
      if (st.y < gy) st.vy += 420 * dt;
      if (st.y >= gy) {
        st.y = gy;
        const b = (TOY_INFO[t.kind] && TOY_INFO[t.kind].bounce) || 0.2;
        if (Math.abs(st.vy) > 40 && b > 0) st.vy = -st.vy * b;
        else st.vy = 0;
        st.vx *= Math.pow(0.18, dt);
      }
      if (st.x < 28) { st.x = 28; st.vx = Math.abs(st.vx) * 0.7; }
      if (st.x > this.width - 28) { st.x = this.width - 28; st.vx = -Math.abs(st.vx) * 0.7; }
      t.x = Math.round(st.x);
    }

    if (this.time - this.lastPersist > 5) {
      this.lastPersist = this.time;
      this.onChange('tick');
    }
  }

  _updateMeadow(dt) {
    const gy = Math.round(this.height * 0.62) + 44;
    if (this.walkBall) {
      this.walkBall.x += this.walkBall.vx * dt;
      this.walkBall.y += this.walkBall.vy * dt;
      if (this.walkBall.y < gy) this.walkBall.vy += 380 * dt;
      if (this.walkBall.y >= gy) {
        this.walkBall.y = gy;
        this.walkBall.vy = Math.abs(this.walkBall.vy) > 30 ? -this.walkBall.vy * 0.45 : 0;
        this.walkBall.vx *= Math.pow(0.25, dt);
      }
      const dx = this.walkBall.x - this.walkDogX;
      if (Math.abs(dx) > 14) {
        this.walkDogX += Math.sign(dx) * 140 * dt;
      } else if (Math.abs(this.walkBall.vx) < 20) {
        this.walkBall = null;
        this.walkFetches += 1;
        this.save.fish = (this.save.fish || 0) + 5;
        const dog = (this.save.dogs || []).find((d) => d.id === this.walkDogId);
        if (dog) {
          dog.bond = Math.min(100, (dog.bond || 0) + 4);
          dog.walkNeed = Math.max(0, (dog.walkNeed ?? 0.8) - 0.15);
          if (dog.needs) dog.needs.walkNeed = dog.walkNeed;
          dog.walks = (dog.walks || 0) + (this.walkFetches === 1 ? 1 : 0);
        }
        this.spawnParticles(this.walkDogX, gy - 42, 'heart', 4);
        this.audio.play('bark');
        this.onChange('walk');
      }
    }
  }

  render() {
    const ctx = this.ctx;
    ctx.imageSmoothingEnabled = false;
    this.hitTargets = [];

    if (this.mode === 'meadow') {
      const { groundY } = drawMeadowBackdrop(ctx, this.width, this.height, this.time);
      const dog = (this.save.dogs || []).find((d) => d.id === this.walkDogId) || (this.save.dogs || [])[0];
      const sprite = getDogSprite(dog?.look?.breed || 'shiba', this.walkBall ? 'run' : 'happy', Math.floor(this.time * 6), this.save.activeTheme);
      ctx.drawImage(sprite, Math.round(this.walkDogX - 45), Math.round(groundY - 68), 90, 72);
      if (this.walkBall) {
        ctx.fillStyle = '#D7F05A';
        ctx.beginPath();
        ctx.arc(this.walkBall.x, this.walkBall.y - 8, 9, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = '#2B2228';
        ctx.lineWidth = 2;
        ctx.stroke();
      }
      this._renderParticles(ctx);
      return;
    }

    const theme = this.save.activeTheme || 'classicWood';
    const { floorY } = drawRoomBackdrop(ctx, this.width, this.height, theme, getSkyPhase(), this.time);
    this.floorY = floorY;
    const frame = Math.floor(this.time * 3);

    // Wall decor (behind pets)
    const ownedDecor = this.save.ownedDecor || [];
    const hiddenDecor = new Set(this.save.hiddenDecor || []);
    const decorPos = {
      fireplace: [18, floorY - 72, 66, 72],
      bookshelf: [this.width - 78, floorY - 102, 63, 102],
      gallery: [Math.round(this.width * 0.5 - 39), floorY - 178, 78, 54],
      christmasTree: [Math.round(this.width * 0.18), floorY - 96, 63, 96],
      stringLights: [Math.round(this.width * 0.5 - 66), 54, 132, 44],
    };
    for (const d of ownedDecor) {
      if (hiddenDecor.has(d) || !decorPos[d]) continue;
      const [dx, dy, dw, dh] = decorPos[d];
      ctx.drawImage(getDecorSprite(d, theme, frame), dx, dy, dw, dh);
    }

    // Cat Tree (0-7 pieces)
    if ((this.save.treePieces || 0) > 0) {
      const tx = Math.round(this.width * 0.72) - 38;
      const ty = floorY - 148;
      ctx.drawImage(getCatTreeSprite(this.save.treePieces, theme), tx, ty, 92, 160);
    }

    // Pet Homes & Dog House
    const homeKeys = Object.keys(this.save.petHomes || {});
    homeKeys.forEach((k, idx) => {
      const lv = (this.save.petHomes[k] && this.save.petHomes[k].level) || 1;
      const hx = 14 + idx * 62;
      const hy = k === 'birdPerch' ? 76 : floorY - 56;
      ctx.drawImage(getHomeSprite(k, lv, theme), hx, hy, 64, 60);
    });
    if (this.save.dogHouse) {
      ctx.drawImage(getHomeSprite('dogHouse', this.save.dogHouse.level || 1, theme), this.width - 80, floorY - 52, 68, 62);
    }

    // Aquarium
    if (this.save.aquarium) {
      const aqX = Math.round(this.width * 0.06);
      const aqY = floorY - 72;
      drawAquarium(ctx, aqX, aqY, 96, 62, this.save.aquarium, this.time);
      this.hitTargets.push({ type: 'aquarium', x: aqX, y: aqY, w: 96, h: 62 });
    }

    // Stations: Bowl, Fountain, Treats
    const bowlX = Math.round(this.width * 0.14);
    const bowlY = floorY - 18;
    ctx.drawImage(getStationSprite('bowl', this.save.feederLevel || 0, this.save.bowlFood ?? 1, theme), bowlX, bowlY, 56, 56);
    this.hitTargets.push({ type: 'bowl', x: bowlX, y: bowlY, w: 56, h: 56 });

    const fntX = bowlX + 64;
    ctx.drawImage(getStationSprite('fountain', this.save.tankLevel || 0, this.save.water ?? 1, theme), fntX, bowlY, 56, 56);
    this.hitTargets.push({ type: 'fountain', x: fntX, y: bowlY, w: 56, h: 56 });

    const trX = fntX + 64;
    ctx.drawImage(getStationSprite('treats', 0, this.save.treats || 0, theme), trX, bowlY, 56, 56);
    this.hitTargets.push({ type: 'treats', x: trX, y: bowlY, w: 56, h: 56 });

    // Toys on floor
    for (const t of this.save.toys || []) {
      if (t.inCabinet || !(this.save.unlockedToys || []).includes(t.kind)) continue;
      const st = this.toyStates.get(t.kind);
      if (!st) continue;
      const active = this.time < st.activeUntil;
      const spr = getToySprite(t.kind, active, frame, theme);
      ctx.drawImage(spr, Math.round(st.x - 24), Math.round(st.y - 40), 48, 40);
      this.hitTargets.push({ type: 'toy', id: t.kind, x: st.x - 26, y: st.y - 42, w: 52, h: 46 });
      if (st.dotX !== null) {
        ctx.fillStyle = '#FF3B3B';
        ctx.beginPath();
        ctx.arc(st.dotX, this.floorY + 34, 5, 0, Math.PI * 2);
        ctx.fill();
      }
    }

    // Pets (sorted by y)
    const records = this.allPetRecords();
    records.sort((a, b) => (this.entities.get(a.record.id)?.y || 0) - (this.entities.get(b.record.id)?.y || 0));
    for (const { species, record } of records) {
      const e = this.entities.get(record.id);
      if (!e) continue;
      let spr;
      let w = 72, h = 62;
      if (species === 'cat') {
        const stage = catStage(this.save, record);
        const ps = Math.max(2, Math.min(4, Math.round(this.width / 120)));
        const fCount = (e.pose === 'walk' || e.pose === 'lick') ? 4 : 2;
        const speed = e.pose === 'walk' ? 6 : (e.pose === 'sleep' ? 1.2 : 3);
        const catFrame = Math.floor(this.time * speed) % fCount;
        const blink = (Math.floor(this.time * 0.7 + e.x * 0.01) % 7 === 0) && (this.time % 1 < 0.14);
        spr = getExactCatSprite(record.coat || { base: 'orange' }, stage, e.pose, catFrame, blink, e.facingLeft, record.equippedAccessory, theme);
        w = CAT_CANVAS.width * ps;
        h = CAT_CANVAS.height * ps;
        ctx.drawImage(spr, Math.round(e.x - w / 2), Math.round(e.y - h + ps), w, h);
        this.hitTargets.push({ type: 'pet', id: record.id, x: e.x - w / 2, y: e.y - h, w, h: h + 8 });
        continue;
      } else if (species === 'dog') { spr = getDogSprite(record.look?.breed || 'shiba', e.pose, frame, theme); w = 78; }
      else if (species === 'snake') { spr = getSnakeSprite(record.species || 'cornSnake', e.pose, frame, theme); w = 64; h = 36; }
      else if (species === 'tiger') { spr = getTigerSprite(e.pose, frame, theme); w = 84; h = 68; }
      else { spr = getCritterSprite(species, e.pose, frame, theme); w = 44; h = 40; }

      ctx.save();
      if (e.facingLeft) {
        ctx.translate(Math.round(e.x), 0);
        ctx.scale(-1, 1);
        ctx.drawImage(spr, -Math.round(w / 2), Math.round(e.y - h + 6), w, h);
      } else {
        ctx.drawImage(spr, Math.round(e.x - w / 2), Math.round(e.y - h + 6), w, h);
      }
      ctx.restore();
      this.hitTargets.push({ type: 'pet', id: record.id, x: e.x - w / 2, y: e.y - h, w, h: h + 8 });
    }

    this._renderParticles(ctx);
  }

  _renderParticles(ctx) {
    const heartSpr = getIconSprite('heart', this.save.activeTheme || 'classicWood');
    for (const p of this.particles) {
      const alpha = Math.max(0, 1 - p.age / p.life);
      ctx.globalAlpha = alpha;
      if (p.type === 'heart') {
        ctx.drawImage(heartSpr, Math.round(p.x - 10), Math.round(p.y - 10), 21, 21);
      } else if (p.type === 'bubble') {
        ctx.fillStyle = '#BFE9FF';
        ctx.fillRect(p.x - 4, p.y - 4, 8, 8);
        ctx.fillStyle = '#FFFFFF';
        ctx.fillRect(p.x - 2, p.y - 2, 2, 2);
      } else if (p.type === 'leaf') {
        ctx.fillStyle = '#6FBF5B';
        ctx.fillRect(p.x - 3, p.y - 3, 6, 4);
      } else {
        ctx.fillStyle = '#FFE066';
        ctx.fillRect(p.x - 2, p.y - 2, 4, 4);
      }
    }
    ctx.globalAlpha = 1;
  }

  _pos(ev) {
    const r = this.canvas.getBoundingClientRect();
    return { x: ev.clientX - r.left, y: ev.clientY - r.top };
  }

  _bindEvents() {
    this.canvas.addEventListener('pointerdown', (ev) => {
      const pt = this._pos(ev);
      if (this.mode === 'meadow') {
        const gy = Math.round(this.height * 0.62) + 44;
        const targetX = Math.max(60, Math.min(this.width - 40, pt.x));
        this.walkBall = { x: this.walkDogX + 24, y: gy - 32, vx: (targetX - this.walkDogX) * 1.6, vy: -220 };
        return;
      }
      for (let i = this.hitTargets.length - 1; i >= 0; i--) {
        const t = this.hitTargets[i];
        if (pt.x >= t.x && pt.x <= t.x + t.w && pt.y >= t.y && pt.y <= t.y + t.h) {
          this.drag = { type: t.type, id: t.id, startX: pt.x, startY: pt.y, lastX: pt.x, moved: false };
          return;
        }
      }
    });

    this.canvas.addEventListener('pointermove', (ev) => {
      if (!this.drag) return;
      const pt = this._pos(ev);
      const dx = pt.x - this.drag.startX;
      const dy = pt.y - this.drag.startY;
      if (Math.hypot(dx, dy) > 8) this.drag.moved = true;
      if (this.drag.moved && this.drag.type === 'pet') {
        const e = this.entities.get(this.drag.id);
        if (e) { e.x = Math.max(30, Math.min(this.width - 30, pt.x)); e.y = Math.max(90, Math.min(this.height - 80, pt.y)); }
      } else if (this.drag.moved && this.drag.type === 'toy') {
        const st = this.toyStates.get(this.drag.id);
        if (st) {
          st.x = Math.max(28, Math.min(this.width - 28, pt.x));
          st.y = Math.max(90, Math.min(this.floorY + 34, pt.y));
          st.vx = (pt.x - this.drag.lastX) * 28;
          st.vy = -80;
        }
      }
      this.drag.lastX = pt.x;
    });

    const endDrag = () => {
      if (!this.drag) return;
      const d = this.drag;
      this.drag = null;
      if (!d.moved) {
        if (d.type === 'pet') {
          const e = this.entities.get(d.id);
          if (e) {
            e.happyUntil = this.time + 2.2;
            this.spawnParticles(e.x, e.y - 42, 'heart', 4);
            this.audio.play(e.species === 'dog' ? 'bark' : 'meow');
            const rec = this.allPetRecords().find((p) => p.record.id === d.id)?.record;
            if (rec) {
              cheerPet(e.species, rec, 0.08, 1);
            }
            if (e.species === 'cat') completeWish(this.save, 'petCat');
            else completeWish(this.save, 'pamperPet');
            this.onSelectPet(d.id);
          }
        } else if (d.type === 'toy') {
          const st = this.toyStates.get(d.id);
          if (st) {
            st.activeUntil = this.time + 7;
            st.vy = -170;
            st.vx = (Math.random() - 0.5) * 140;
            this.audio.play('chime');
            completeWish(this.save, 'playToy');
            this.onChange('toy');
          }
        } else if (d.type === 'bowl') {
          this.save.bowlFood = 1;
          if ((this.save.feederLevel || 0) > 0) this.save.feederStock = FEEDER_CAPACITY[this.save.feederLevel];
          this.audio.play('chime');
          completeWish(this.save, 'refillBowl');
          this.onChange('bowl');
        } else if (d.type === 'fountain') {
          this.save.water = 1;
          this.audio.play('chime');
          completeWish(this.save, 'refillBowl');
          this.onChange('fountain');
        } else if (d.type === 'treats' && (this.save.treats || 0) > 0) {
          this.save.treats -= 1;
          this.save.fish = (this.save.fish || 0) + 10;
          this.audio.play('meow');
          completeWish(this.save, 'feedTreat');
          this.onChange('treat');
        } else if (d.type === 'aquarium') {
          (this.save.aquarium?.creatures || []).forEach((c) => { c.meals = (c.meals || 0) + 1; });
          this.spawnParticles(Math.round(this.width * 0.06) + 48, this.floorY - 40, 'bubble', 5);
          this.audio.play('chime');
          this.onChange('aquarium');
        }
      } else if (d.type === 'pet') {
        const e = this.entities.get(d.id);
        if (e && e.species !== 'bird') e.y = this.floorY + 28;
      }
    };
    this.canvas.addEventListener('pointerup', endDrag);
    this.canvas.addEventListener('pointercancel', endDrag);
  }
}
