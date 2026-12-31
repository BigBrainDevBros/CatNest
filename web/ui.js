// CatNest Mobile PWA — Desktop-faithful warm wood & paper UI sheets adapted for touchscreens.

import {
  FUR_COLORS, COAT_PATTERNS, ROOM_THEMES, ACCESSORIES, ROOM_DECOR,
  TOY_ORDER, TOY_UNLOCK_PRICES, TOY_INFO,
  FEEDER_PRICES, FEEDER_CAPACITY, TANK_PRICES, CAT_TREE_PRICES, CAT_TREE_PIECE_NAMES,
  TREAT_PRICE, TREATS_PER_DAY, CATNIP_PRICE, RENAME_CARD_PRICE,
  DOG_PRICES, MAX_DOGS, DOG_BREEDS, DOG_HOUSE_PRICES,
  SNAKE_PRICES, MAX_SNAKES, SNAKE_SPECIES,
  TIGER_PRICES, MAX_TIGERS, MAX_CRITTERS_EACH, BIRD_PRICES, HAMSTER_PRICES,
  AQUA_SPECIES, AQUARIUM_PRICES, AQUARIUM_CAPS,
  PET_HOMES, SITTER_PRICES, BADGES, STARTER_PETS,
  dailyWishesForDay, todayKey, tr, localizedObj,
} from './data.js';
import {
  getDogSprite, getSnakeSprite, getTigerSprite, getCritterSprite, clearSpriteCache,
} from './pixelart.js';
import { getExactCatSprite, clearCatSpriteCache } from './catart.js';
import {
  createCatRecord, createDogRecord, createSnakeRecord, createTigerRecord, createCritterRecord,
  inheritCoat, areRelated, growthStage, completeWish, checkPromoCode,
  encodeSaveCode, decodeSaveCode, uid, createDefaultSave, persistSave,
} from './save.js';

function el(tag, attrs = {}, children = []) {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') n.className = v;
    else if (k === 'text') n.textContent = v;
    else if (k.startsWith('on') && typeof v === 'function') n.addEventListener(k.slice(2).toLowerCase(), v);
    else if (v !== null && v !== undefined && v !== false) n.setAttribute(k, v === true ? '' : String(v));
  }
  for (const c of children) if (c) n.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
  return n;
}

export class CatNestUI {
  constructor(app) {
    this.app = app;
    this.activeTab = null; // null | pets | care | shop | journal | more
    this.shopCategory = 'all';
    this.selectedPetIdx = 0;
    this.toastTimer = null;

    this.sheetBackdrop = document.getElementById('sheet-backdrop');
    this.sheetTitle = document.getElementById('sheet-title');
    this.sheetBody = document.getElementById('sheet-body');
    this.sheetClose = document.getElementById('sheet-close');
    this.starterModal = document.getElementById('starter-modal');
    this.toastEl = document.getElementById('toast');
    this.hudFish = document.getElementById('hud-fish');
    this.hudTreats = document.getElementById('hud-treats');
    this.hudStudy = document.getElementById('hud-study');
    this.meadowBar = document.getElementById('meadow-bar');

    this.sheetClose.addEventListener('click', () => this.closeSheet());
    this.sheetBackdrop.addEventListener('click', (e) => {
      if (e.target === this.sheetBackdrop) this.closeSheet();
    });
    document.querySelectorAll('.tab-btn').forEach((btn) => {
      btn.addEventListener('click', () => this.toggleTab(btn.dataset.tab));
    });
    document.getElementById('meadow-exit').addEventListener('click', () => {
      this.app.sim.exitMeadowWalk();
      this.meadowBar.hidden = true;
    });
    document.getElementById('btn-study').addEventListener('click', () => this.openTab('more'));
    document.getElementById('btn-tidy').addEventListener('click', () => {
      const s = this.app.save;
      s.tidyMode = !s.tidyMode;
      this.app.sim.toyStates.forEach((st, idx) => {});
      let i = 0;
      for (const st of this.app.sim.toyStates.values()) {
        st.x = 56 + i * 38;
        st.y = this.app.sim.floorY + 34;
        st.vx = 0; st.vy = 0;
        i++;
      }
      this.toast(s.tidyMode ? 'Tidy Mode on' : 'Room tidied');
      this.saveAndRefresh();
    });
  }

  get save() { return this.app.save; }
  get lang() { return this.save.language || 'en'; }
  t(en, zhHans, zhHant) { return tr(this.lang, en, zhHans, zhHant); }

  toast(msg) {
    this.toastEl.textContent = msg;
    this.toastEl.hidden = false;
    clearTimeout(this.toastTimer);
    this.toastTimer = setTimeout(() => { this.toastEl.hidden = true; }, 2200);
  }

  saveAndRefresh() {
    persistSave(this.save);
    this.app.sim.syncEntities();
    this.updateHUD();
    if (this.activeTab) this.renderSheet();
  }

  updateHUD() {
    this.hudFish.textContent = String(this.save.fish || 0);
    this.hudTreats.textContent = String(this.save.treats || 0);
    const st = this.app.sim.study;
    if (st.phase === 'ready') {
      this.hudStudy.textContent = this.t('Focus', '专注', '專注');
    } else {
      const rem = Math.ceil(st.remaining());
      const mm = String(Math.floor(rem / 60)).padStart(2, '0');
      const ss = String(rem % 60).padStart(2, '0');
      this.hudStudy.textContent = `${mm}:${ss}`;
    }
    // Update tab labels
    const labels = {
      pets: this.t('Pets', '宠物', '寵物'),
      care: this.t('Care', '照顾', '照顧'),
      shop: this.t('Shop', '商店', '商店'),
      journal: this.t('Journal', '日志', '日誌'),
      more: this.t('More', '更多', '更多'),
    };
    document.querySelectorAll('.tab-btn').forEach((btn) => {
      const span = btn.querySelector('span');
      if (span && labels[btn.dataset.tab]) span.textContent = labels[btn.dataset.tab];
      btn.classList.toggle('active', btn.dataset.tab === this.activeTab);
    });
  }

  showStarterPicker(onPick) {
    const grid = this.starterModal.querySelector('.starter-grid');
    grid.innerHTML = '';
    for (const s of STARTER_PETS) {
      const card = el('button', {
        class: 'cn-card starter-card',
        onClick: () => {
          this.starterModal.hidden = true;
          onPick(s.id);
        },
      }, [
        el('div', { class: 'starter-name', text: localizedObj(this.lang, s) }),
        el('div', { class: 'cn-sub', text: tr(this.lang, s.descEn, s.descZhHans, s.descZhHant) }),
      ]);
      grid.appendChild(card);
    }
    this.starterModal.hidden = false;
  }

  toggleTab(tab) {
    if (this.activeTab === tab) this.closeSheet();
    else this.openTab(tab);
  }

  openTab(tab) {
    this.activeTab = tab;
    this.sheetBackdrop.hidden = false;
    this.updateHUD();
    this.renderSheet();
  }

  selectPetById(id) {
    const list = this.app.sim.allPetRecords();
    const idx = list.findIndex((p) => p.record.id === id);
    if (idx >= 0) this.selectedPetIdx = idx;
    this.updateHUD();
  }

  closeSheet() {
    this.activeTab = null;
    this.sheetBackdrop.hidden = true;
    this.updateHUD();
  }

  renderSheet() {
    this.sheetBody.innerHTML = '';
    if (this.activeTab === 'pets') this._renderPets();
    else if (this.activeTab === 'care') this._renderCare();
    else if (this.activeTab === 'shop') this._renderShop();
    else if (this.activeTab === 'journal') this._renderJournal();
    else if (this.activeTab === 'more') this._renderMore();
  }

  _bar(label, value) {
    const pct = Math.max(0, Math.min(100, Math.round((value ?? 0.8) * 100)));
    return el('div', { class: 'stat-row' }, [
      el('span', { class: 'stat-label', text: label }),
      el('div', { class: 'stat-track' }, [el('div', { class: 'stat-fill', style: `width:${pct}%` })]),
      el('span', { class: 'stat-val', text: `${pct}%` }),
    ]);
  }

  _renderPets() {
    this.sheetTitle.textContent = this.t('Character Card', '宠物卡片', '寵物卡片');
    const list = this.app.sim.allPetRecords();
    if (list.length === 0) {
      this.sheetBody.appendChild(el('p', { class: 'cn-sub', text: this.t('No pets yet. Adopt one in the Shop!', '还没有宠物，去商店领养吧！', '還沒有寵物，去商店領養吧！') }));
      return;
    }
    this.selectedPetIdx = Math.max(0, Math.min(list.length - 1, this.selectedPetIdx));
    const { species, record } = list[this.selectedPetIdx];

    // Switcher
    const nav = el('div', { class: 'pet-switcher' }, [
      el('button', { class: 'cn-btn sm', text: '<', onClick: () => { this.selectedPetIdx = (this.selectedPetIdx - 1 + list.length) % list.length; this.renderSheet(); } }),
      el('div', { class: 'pet-title', text: `${record.name} (${this.selectedPetIdx + 1}/${list.length})` }),
      el('button', { class: 'cn-btn sm', text: '>', onClick: () => { this.selectedPetIdx = (this.selectedPetIdx + 1) % list.length; this.renderSheet(); } }),
    ]);
    this.sheetBody.appendChild(nav);

    // Portrait canvas
    const port = el('canvas', { class: 'pet-portrait', width: 96, height: 84 });
    const pctx = port.getContext('2d');
    pctx.imageSmoothingEnabled = false;
    const theme = this.save.activeTheme || 'classicWood';
    let spr;
    if (species === 'cat') spr = getExactCatSprite(record.coat || { base: 'orange' }, growthStage(record.companionSeconds || 0), 'sit', 0, false, false, record.accessory, theme);
    else if (species === 'dog') spr = getDogSprite(record.look?.breed || 'shiba', 'happy', 0, theme);
    else if (species === 'snake') spr = getSnakeSprite(record.species || 'cornSnake', 'coil', 0, theme);
    else if (species === 'tiger') spr = getTigerSprite('sit', 0, theme);
    else spr = getCritterSprite(species, 'happy', 0, theme);
    pctx.drawImage(spr, 6, 4, 84, 74);

    const coatDesc = species === 'cat'
      ? `${localizedObj(this.lang, FUR_COLORS[record.coat?.base || 'orange'])} · ${localizedObj(this.lang, COAT_PATTERNS[record.coat?.pattern || 'solid'])}`
      : (species === 'dog' ? localizedObj(this.lang, DOG_BREEDS[record.look?.breed || 'shiba']) : species);
    const stage = species === 'cat' ? growthStage(record.companionSeconds || 0) : species;
    const infoCard = el('div', { class: 'cn-card pet-header' }, [
      port,
      el('div', { class: 'pet-meta' }, [
        el('div', { class: 'pet-name', text: record.name }),
        el('div', { class: 'cn-sub', text: coatDesc }),
        el('div', { class: 'cn-sub', text: `${this.t('Stage', '阶段', '階段')}: ${stage} · ${this.t('Bond', '亲密', '親密')}: ${Math.round(record.bond || 0)}` }),
        record.traits?.length ? el('div', { class: 'cn-sub', text: `${this.t('Traits', '性格', '性格')}: ${record.traits.join(', ')}` }) : null,
      ]),
    ]);
    this.sheetBody.appendChild(infoCard);

    // Needs
    const n = record.needs || { hunger: 0.85, thirst: 0.85, energy: 0.9, fun: 0.8 };
    const bars = el('div', { class: 'cn-card' }, [
      this._bar(this.t('Mood', '心情', '心情'), record.mood ?? 0.8),
      this._bar(this.t('Hunger', '饱食', '飽食'), n.hunger ?? 0.85),
      this._bar(this.t('Thirst', '饮水', '飲水'), n.thirst ?? 0.85),
      this._bar(this.t('Energy', '精力', '精力'), n.energy ?? 0.9),
    ]);
    this.sheetBody.appendChild(bars);

    // Actions
    const actions = el('div', { class: 'btn-grid' }, [
      el('button', {
        class: 'cn-btn',
        text: this.t('Pet', '摸摸', '摸摸'),
        onClick: () => {
          record.bond = Math.min(100, (record.bond || 0) + 2);
          record.mood = Math.min(1, (record.mood || 0.7) + 0.1);
          this.app.audio.play(species === 'dog' ? 'bark' : 'meow');
          if (species === 'cat') completeWish(this.save, 'petCat');
          else completeWish(this.save, 'pamperPet');
          this.toast(`${record.name} ♥`);
          this.saveAndRefresh();
        },
      }),
      el('button', {
        class: 'cn-btn',
        text: this.t('Rename', '改名', '改名'),
        onClick: () => {
          const isFree = (record.renames || 0) === 0;
          if (!isFree && (this.save.renameCards || 0) <= 0) {
            this.toast(this.t('Buy a Rename Card in Shop', '请先在商店买改名卡', '請先在商店買改名卡'));
            return;
          }
          const next = prompt(this.t('New name:', '新名字：', '新名字：'), record.name);
          if (!next || !next.trim()) return;
          record.name = next.trim().slice(0, 18);
          record.renames = (record.renames || 0) + 1;
          if (!isFree) this.save.renameCards -= 1;
          this.saveAndRefresh();
        },
      }),
    ]);
    if (species === 'dog') {
      actions.appendChild(el('button', {
        class: 'cn-btn accent',
        text: this.t('Meadow Walk', '草地散步', '草地散步'),
        onClick: () => {
          this.closeSheet();
          this.app.sim.startMeadowWalk(record.id);
          this.meadowBar.hidden = false;
        },
      }));
    }
    if (species === 'cat' && this.save.cats.length >= 2) {
      actions.appendChild(el('button', {
        class: 'cn-btn',
        text: this.t('Adopt Kitten', '繁殖小猫', '繁殖小貓'),
        onClick: () => {
          const mate = this.save.cats.find((c) => !areRelated(c, record));
          if (!mate) {
            this.toast(this.t('No unrelated mate yet', '暂无非近亲伴侣', '暫無非近親伴侶'));
            return;
          }
          const kit = createCatRecord(this.lang, {
            coat: inheritCoat(record.coat, mate.coat),
            parentIds: [record.id, mate.id],
          });
          this.save.cats.push(kit);
          this.save.diary.unshift({ at: new Date().toISOString(), text: `${record.name} & ${mate.name} welcomed ${kit.name}!` });
          this.toast(`${kit.name}!`);
          this.saveAndRefresh();
        },
      }));
    }
    const sitterCost = SITTER_PRICES[species] || 50;
    actions.appendChild(el('button', {
      class: 'cn-btn',
      text: `${this.t('Sitter', '托管', '託管')} (${sitterCost})`,
      onClick: () => {
        if ((this.save.fish || 0) < sitterCost) return this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
        this.save.fish -= sitterCost;
        const until = new Date(Date.now() + 24 * 3600 * 1000).toISOString();
        this.save.sitters[record.id] = until;
        this.toast(this.t('Pet Sitter active for 24h', '托管 24 小时已开启', '託管 24 小時已開啟'));
        this.saveAndRefresh();
      },
    }));
    this.sheetBody.appendChild(actions);

    // Accessories for cats
    if (species === 'cat') {
      const accCard = el('div', { class: 'cn-card' }, [
        el('div', { class: 'card-title', text: this.t('Accessories', '饰品', '飾品') }),
      ]);
      const grid = el('div', { class: 'chip-grid' });
      grid.appendChild(el('button', {
        class: `cn-btn sm ${!record.accessory ? 'accent' : ''}`,
        text: this.t('None', '无', '無'),
        onClick: () => { record.accessory = null; this.saveAndRefresh(); },
      }));
      for (const [id, spec] of Object.entries(ACCESSORIES)) {
        const owned = this.save.unlockedAccessories.includes(id) || spec.limited;
        const label = localizedObj(this.lang, spec) + (owned ? '' : ` (${spec.price})`);
        grid.appendChild(el('button', {
          class: `cn-btn sm ${record.accessory === id ? 'accent' : ''}`,
          text: label,
          onClick: () => {
            if (owned) {
              record.accessory = id;
              this.saveAndRefresh();
            } else if ((this.save.fish || 0) >= spec.price) {
              this.save.fish -= spec.price;
              this.save.unlockedAccessories.push(id);
              record.accessory = id;
              this.saveAndRefresh();
            } else {
              this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
            }
          },
        }));
      }
      accCard.appendChild(grid);
      this.sheetBody.appendChild(accCard);
    }
  }

  _renderCare() {
    this.sheetTitle.textContent = this.t('Care & Toy Cabinet', '照顾与玩具柜', '照顧與玩具櫃');
    const quick = el('div', { class: 'btn-grid' }, [
      el('button', {
        class: 'cn-btn',
        text: this.t('Refill Food Bowl', '加满猫粮', '加滿貓糧'),
        onClick: () => {
          this.save.bowlFood = 1;
          if ((this.save.feederLevel || 0) > 0) this.save.feederStock = FEEDER_CAPACITY[this.save.feederLevel];
          completeWish(this.save, 'refillBowl');
          this.toast(this.t('Bowl refilled!', '猫粮加满啦！', '貓糧加滿啦！'));
          this.saveAndRefresh();
        },
      }),
      el('button', {
        class: 'cn-btn',
        text: this.t('Refill Water', '加满饮水', '加滿飲水'),
        onClick: () => {
          this.save.water = 1;
          completeWish(this.save, 'refillBowl');
          this.toast(this.t('Water refilled!', '水加满啦！', '水加滿啦！'));
          this.saveAndRefresh();
        },
      }),
      el('button', {
        class: 'cn-btn',
        text: `${this.t('Give Treat', '喂猫条', '餵貓條')} (${this.save.treats || 0})`,
        onClick: () => {
          if ((this.save.treats || 0) <= 0) return this.toast(this.t('No treats left', '没有猫条了', '沒有貓條了'));
          this.save.treats -= 1;
          this.save.fish = (this.save.fish || 0) + 10;
          completeWish(this.save, 'feedTreat');
          this.app.audio.play('meow');
          this.saveAndRefresh();
        },
      }),
      el('button', {
        class: 'cn-btn',
        text: `${this.t('Catnip', '猫薄荷', '貓薄荷')} (${CATNIP_PRICE})`,
        onClick: () => {
          if ((this.save.fish || 0) < CATNIP_PRICE) return this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
          this.save.fish -= CATNIP_PRICE;
          this.app.sim.sprinkleCatnip();
          this.saveAndRefresh();
        },
      }),
    ]);
    this.sheetBody.appendChild(quick);

    // Toy Cabinet (10 toys)
    const cab = el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Toy Cabinet (10)', '玩具柜 (10)', '玩具櫃 (10)') }),
    ]);
    const list = el('div', { class: 'shop-grid' });
    TOY_ORDER.forEach((kind, i) => {
      const unlocked = (this.save.unlockedToys || []).includes(kind);
      const tObj = (this.save.toys || []).find((x) => x.kind === kind);
      const onFloor = unlocked && tObj && !tObj.inCabinet;
      const price = TOY_UNLOCK_PRICES[i];
      list.appendChild(el('div', { class: 'shop-item' }, [
        el('div', { class: 'shop-name', text: localizedObj(this.lang, TOY_INFO[kind]) }),
        el('button', {
          class: `cn-btn sm ${onFloor ? 'accent' : ''}`,
          text: unlocked
            ? (onFloor ? this.t('Store', '收回', '收回') : this.t('Place', '拿出来', '拿出來'))
            : `${price} fish`,
          onClick: () => {
            if (!unlocked) {
              if ((this.save.fish || 0) < price) return this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
              this.save.fish -= price;
              this.save.unlockedToys.push(kind);
              if (tObj) tObj.inCabinet = false;
            } else if (tObj) {
              tObj.inCabinet = !tObj.inCabinet;
            }
            this.saveAndRefresh();
          },
        }),
      ]));
    });
    cab.appendChild(list);
    this.sheetBody.appendChild(cab);
  }

  _shopCard(name, detail, btnText, price, disabled, onBuy) {
    return el('div', { class: 'shop-item' }, [
      el('div', { class: 'shop-name', text: name }),
      el('div', { class: 'cn-sub', text: detail }),
      el('button', {
        class: `cn-btn sm ${disabled ? 'muted' : ''}`,
        text: price !== null ? `${btnText} · ${price}` : btnText,
        disabled,
        onClick: () => {
          if (disabled) return;
          if (price !== null && (this.save.fish || 0) < price) {
            return this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
          }
          if (price !== null) this.save.fish -= price;
          onBuy();
          this.app.audio.play('fish');
          this.saveAndRefresh();
        },
      }),
    ]);
  }

  _renderShop() {
    this.sheetTitle.textContent = `${this.t('Fish Shop', '小鱼干商店', '小魚乾商店')} · ${this.save.fish || 0}`;
    // Same tabs, order and grouping as the desktop shop: each pet sits next to its home.
    const cats = [
      { id: 'all', label: this.t('All', '全部', '全部') },
      { id: 'cats', label: this.t('Cats', '猫', '貓'), items: ['adoptCat', 'feeder', 'tank', 'treat', 'tree', 'catHouse', 'renameCard'] },
      { id: 'dogs', label: this.t('Dogs', '狗', '狗'), items: ['dog', 'dogHouse', 'dogBed'] },
      { id: 'smallPets', label: this.t('Small Pets', '小动物', '小動物'), items: ['snake', 'terrarium', 'bird', 'birdPerch', 'hamster', 'hamsterCage', 'tiger', 'tigerDen'] },
      { id: 'fishTank', label: this.t('Fish Tank', '鱼缸', '魚缸'), items: ['aquarium', ...Object.keys(AQUA_SPECIES)] },
      { id: 'toys', label: this.t('Toys', '玩具', '玩具'), items: ['playhouse'] },
      { id: 'room', label: this.t('Room', '小屋', '小屋'), items: Object.keys(ROOM_DECOR) },
    ];
    const tabs = el('div', { class: 'cat-tabs' });
    for (const { id, label } of cats) {
      tabs.appendChild(el('button', {
        class: `cat-tab ${this.shopCategory === id ? 'active' : ''}`,
        text: label,
        onClick: () => { this.shopCategory = id; this.renderSheet(); },
      }));
    }
    this.sheetBody.appendChild(tabs);

    // Promo redeem button
    this.sheetBody.appendChild(el('button', {
      class: 'cn-btn sm full',
      text: this.t('Redeem Promo Code', '输入兑换码', '輸入兌換碼'),
      onClick: () => {
        const code = prompt(this.t('Enter promo code (e.g. CATNEST):', '输入兑换码：', '輸入兌換碼：'));
        const res = checkPromoCode(code, this.save.redeemedPromos);
        if (res.status === 'ok') {
          this.save.redeemedPromos.push(res.id);
          this.save.fish = (this.save.fish || 0) + res.fish;
          this.save.treats = (this.save.treats || 0) + res.treats;
          this.toast(`+${res.fish} fish, +${res.treats} treats!`);
          this.saveAndRefresh();
        } else if (res.status === 'already') {
          this.toast(this.t('Already redeemed', '已经兑换过了', '已經兌換過了'));
        } else if (res.status === 'invalid') {
          this.toast(this.t('Invalid code', '兑换码无效', '兌換碼無效'));
        }
      },
    }));

    const grid = el('div', { class: 'shop-grid' });
    const cards = {};

    const fLv = this.save.feederLevel || 0;
    cards.feeder = this._shopCard(
      this.t('Auto Feeder', '自动喂食器', '自動餵食器'),
      `Lv ${fLv}/5`,
      fLv < 5 ? (fLv === 0 ? this.t('Buy', '买', '買') : this.t('Upgrade', '升级', '升級')) : this.t('Max', '满级', '滿級'),
      fLv < 5 ? FEEDER_PRICES[fLv] : null,
      fLv >= 5,
      () => { this.save.feederLevel = fLv + 1; this.save.feederStock = FEEDER_CAPACITY[this.save.feederLevel]; },
    );
    const tLv = this.save.tankLevel || 0;
    cards.tank = this._shopCard(
      this.t('Big Water Tank', '大水箱', '大水箱'),
      `Lv ${tLv}/3`,
      tLv < 3 ? this.t('Upgrade', '升级', '升級') : this.t('Max', '满级', '滿級'),
      tLv < 3 ? TANK_PRICES[tLv] : null,
      tLv >= 3,
      () => { this.save.tankLevel = tLv + 1; },
    );
    const tp = this.save.treePieces || 0;
    cards.tree = this._shopCard(
      this.t('Cat Tree', '猫爬架', '貓爬架'),
      tp < 7 ? localizedObj(this.lang, CAT_TREE_PIECE_NAMES[tp]) : `${tp}/7`,
      tp < 7 ? this.t('Add piece', '加一块', '加一塊') : this.t('Complete', '已搭满', '已搭滿'),
      tp < 7 ? CAT_TREE_PRICES[tp] : null,
      tp >= 7,
      () => { this.save.treePieces = tp + 1; },
    );
    cards.treat = this._shopCard(
      this.t('Cat Treat', '猫条', '貓條'),
      `${this.save.treats || 0}/${TREATS_PER_DAY}`,
      this.t('Buy', '买', '買'),
      TREAT_PRICE,
      (this.save.treats || 0) >= TREATS_PER_DAY,
      () => { this.save.treats = (this.save.treats || 0) + 1; },
    );
    cards.renameCard = this._shopCard(
      this.t('Rename Card', '改名卡', '改名卡'),
      `x${this.save.renameCards || 0}`,
      this.t('Buy', '买', '買'),
      RENAME_CARD_PRICE,
      false,
      () => { this.save.renameCards = (this.save.renameCards || 0) + 1; },
    );

    cards.adoptCat = this._shopCard(
      this.t('Adopt Cat', '领养小猫', '領養小貓'),
      `${this.save.cats.length}`,
      this.t('Adopt', '领养', '領養'),
      100,
      false,
      () => {
        this.save.cats.push(createCatRecord(this.lang));
        this.save.petHomes.catHouse = this.save.petHomes.catHouse || { level: 1, offsetX: null };
      },
    );
    const dCount = this.save.dogs.length;
    cards.dog = this._shopCard(
      this.t('Adopt Puppy', '领养小狗', '領養小狗'),
      `${dCount}/${MAX_DOGS}`,
      dCount < MAX_DOGS ? this.t('Adopt', '领养', '領養') : this.t('Full', '已满', '已滿'),
      dCount < MAX_DOGS ? DOG_PRICES[dCount] : null,
      dCount >= MAX_DOGS,
      () => {
        this.save.dogs.push(createDogRecord(this.lang));
        this.save.petHomes.dogBed = this.save.petHomes.dogBed || { level: 1, offsetX: null };
      },
    );
    const sCount = this.save.snakes.length;
    cards.snake = this._shopCard(
      this.t('Adopt Snake', '领养小蛇', '領養小蛇'),
      `${sCount}/${MAX_SNAKES}`,
      sCount < MAX_SNAKES ? this.t('Adopt', '领养', '領養') : this.t('Full', '已满', '已滿'),
      sCount < MAX_SNAKES ? SNAKE_PRICES[sCount] : null,
      sCount >= MAX_SNAKES,
      () => {
        this.save.snakes.push(createSnakeRecord(this.lang));
        this.save.petHomes.terrarium = this.save.petHomes.terrarium || { level: 1, offsetX: null };
      },
    );
    const tiCount = this.save.tigers.length;
    cards.tiger = this._shopCard(
      this.t('Adopt Tiger Cub', '领养小老虎', '領養小老虎'),
      `${tiCount}/${MAX_TIGERS}`,
      tiCount < MAX_TIGERS ? this.t('Adopt', '领养', '領養') : this.t('Full', '已满', '已滿'),
      tiCount < MAX_TIGERS ? TIGER_PRICES[tiCount] : null,
      tiCount >= MAX_TIGERS,
      () => {
        this.save.tigers.push(createTigerRecord(this.lang));
        this.save.petHomes.tigerDen = this.save.petHomes.tigerDen || { level: 1, offsetX: null };
      },
    );
    const bCount = this.save.critters.filter((c) => c.kind === 'bird').length;
    cards.bird = this._shopCard(
      this.t('Little Bird', '小鸟', '小鳥'),
      `${bCount}/${MAX_CRITTERS_EACH}`,
      bCount < MAX_CRITTERS_EACH ? this.t('Adopt', '领养', '領養') : this.t('Full', '已满', '已滿'),
      bCount < MAX_CRITTERS_EACH ? BIRD_PRICES[bCount] : null,
      bCount >= MAX_CRITTERS_EACH,
      () => {
        this.save.critters.push(createCritterRecord('bird', this.lang));
        this.save.petHomes.birdPerch = this.save.petHomes.birdPerch || { level: 1, offsetX: null };
      },
    );
    const hCount = this.save.critters.filter((c) => c.kind === 'hamster').length;
    cards.hamster = this._shopCard(
      this.t('Hamster', '仓鼠', '倉鼠'),
      `${hCount}/${MAX_CRITTERS_EACH}`,
      hCount < MAX_CRITTERS_EACH ? this.t('Adopt', '领养', '領養') : this.t('Full', '已满', '已滿'),
      hCount < MAX_CRITTERS_EACH ? HAMSTER_PRICES[hCount] : null,
      hCount >= MAX_CRITTERS_EACH,
      () => {
        this.save.critters.push(createCritterRecord('hamster', this.lang));
        this.save.petHomes.hamsterCage = this.save.petHomes.hamsterCage || { level: 1, offsetX: null };
      },
    );
    const aq = this.save.aquarium;
    const aqLv = aq ? aq.level : 0;
    cards.aquarium = this._shopCard(
      this.t('Aquarium', '鱼缸', '魚缸'),
      aqLv ? `Lv ${aqLv}/3 (${aq.creatures.length}/${AQUARIUM_CAPS[aqLv - 1]})` : this.t('Not owned', '未购买', '未購買'),
      aqLv < 3 ? (aqLv === 0 ? this.t('Buy', '买', '買') : this.t('Upgrade', '升级', '升級')) : this.t('Max', '满级', '滿級'),
      aqLv < 3 ? AQUARIUM_PRICES[aqLv] : null,
      aqLv >= 3,
      () => {
        if (!this.save.aquarium) this.save.aquarium = { level: 1, offsetX: null, creatures: [] };
        else this.save.aquarium.level += 1;
      },
    );
    if (aq) {
      const cap = AQUARIUM_CAPS[(aq.level || 1) - 1];
      for (const [sp, spec] of Object.entries(AQUA_SPECIES)) {
        const locked = aq.level < spec.minLevel;
        const full = aq.creatures.length >= cap;
        const oneOnly = spec.maxCount && aq.creatures.filter((c) => c.species === sp).length >= spec.maxCount;
        cards[sp] = this._shopCard(
          localizedObj(this.lang, spec),
          locked ? `Lv ${spec.minLevel}+` : (oneOnly ? this.t('Max 1', '限1只', '限1隻') : `${aq.creatures.length}/${cap}`),
          this.t('Add', '领养', '領養'),
          locked || full || oneOnly ? null : spec.price,
          locked || full || oneOnly,
          () => { aq.creatures.push({ id: uid(), name: localizedObj(this.lang, spec), species: sp, adoptedAt: new Date().toISOString(), meals: 0 }); },
        );
      }
    }

    const dhLv = this.save.dogHouse ? (this.save.dogHouse.level || 1) : 0;
    cards.dogHouse = this._shopCard(
      this.t('Dog House', '狗窝', '狗窩'),
      `Lv ${dhLv}/3`,
      dhLv < 3 ? (dhLv === 0 ? this.t('Buy', '买', '買') : this.t('Upgrade', '升级', '升級')) : this.t('Max', '满级', '滿級'),
      dhLv < 3 ? DOG_HOUSE_PRICES[dhLv] : null,
      dhLv >= 3,
      () => {
        if (!this.save.dogHouse) this.save.dogHouse = { level: 1, offsetX: null };
        else this.save.dogHouse.level += 1;
      },
    );
    for (const [hk, spec] of Object.entries(PET_HOMES)) {
      if (hk === 'branch1') continue;
      const cur = this.save.petHomes[hk] ? (this.save.petHomes[hk].level || 1) : 0;
      const max = spec.prices.length;
      cards[hk] = this._shopCard(
        localizedObj(this.lang, spec),
        `Lv ${cur}/${max}`,
        cur < max ? (cur === 0 ? this.t('Buy', '买', '買') : this.t('Upgrade', '升级', '升級')) : this.t('Max', '满级', '滿級'),
        cur < max ? spec.prices[cur] : null,
        cur >= max,
        () => { this.save.petHomes[hk] = { level: cur + 1, offsetX: null }; },
      );
    }

    for (const [dk, spec] of Object.entries(ROOM_DECOR)) {
      const owned = this.save.ownedDecor.includes(dk);
      cards[dk] = this._shopCard(
        localizedObj(this.lang, spec),
        spec.glows ? this.t('Glows at night', '夜间发光', '夜間發光') : this.t('Wall decor', '墙面装饰', '牆面裝飾'),
        owned ? this.t('Owned', '已拥有', '已擁有') : this.t('Buy', '买', '買'),
        owned ? null : spec.price,
        owned,
        () => { this.save.ownedDecor.push(dk); },
      );
    }

    for (const { id, items = [] } of cats) {
      if (this.shopCategory !== 'all' && this.shopCategory !== id) continue;
      for (const key of items) if (cards[key]) grid.appendChild(cards[key]);
    }
    this.sheetBody.appendChild(grid);
  }

  _renderJournal() {
    this.sheetTitle.textContent = this.t('Journal & Badges', '日志与徽章', '日誌與徽章');
    const wishes = dailyWishesForDay(todayKey());
    const wishCard = el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Daily Wishes', '每日心愿', '每日心願') }),
    ]);
    for (const w of wishes) {
      const done = this.save.completedWishes.includes(w.id);
      wishCard.appendChild(el('div', { class: 'list-row' }, [
        el('span', { text: `${done ? '[Done] ' : '[ ] '}${localizedObj(this.lang, w)}` }),
        el('span', { class: 'cn-sub', text: `+${w.reward}` }),
      ]));
    }
    this.sheetBody.appendChild(wishCard);

    const badgeCard = el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: `${this.t('Badges', '徽章', '徽章')} (${this.save.unlockedBadges.length}/${BADGES.length})` }),
    ]);
    const bGrid = el('div', { class: 'chip-grid' });
    for (const b of BADGES) {
      const ok = this.save.unlockedBadges.includes(b.id);
      bGrid.appendChild(el('span', { class: `badge-chip ${ok ? 'unlocked' : ''}`, text: localizedObj(this.lang, b) }));
    }
    badgeCard.appendChild(bGrid);
    this.sheetBody.appendChild(badgeCard);

    const diaryCard = el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Cat Diary', '猫咪日记', '貓咪日記') }),
    ]);
    for (const entry of (this.save.diary || []).slice(0, 12)) {
      diaryCard.appendChild(el('div', { class: 'list-row' }, [
        el('span', { text: entry.text }),
      ]));
    }
    this.sheetBody.appendChild(diaryCard);
  }

  _renderMore() {
    this.sheetTitle.textContent = this.t('Room, Study & Save', '小屋、学习与存档', '小屋、學習與存檔');
    // Study Timer
    const st = this.app.sim.study;
    const rem = Math.ceil(st.remaining());
    const mm = String(Math.floor(rem / 60)).padStart(2, '0');
    const ss = String(rem % 60).padStart(2, '0');
    this.sheetBody.appendChild(el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: `${this.t('Study Timer', '学习计时', '學習計時')} · ${mm}:${ss}` }),
      el('div', { class: 'btn-grid' }, [
        el('button', {
          class: 'cn-btn accent',
          text: st.phase === 'ready' ? this.t('Start 25m', '开始 25m', '開始 25m') : (st.isPaused ? this.t('Resume', '继续', '繼續') : this.t('Pause', '暂停', '暫停')),
          onClick: () => {
            if (st.phase === 'ready') st.start();
            else if (st.isPaused) st.resume();
            else st.pause();
            this.renderSheet();
          },
        }),
        el('button', {
          class: 'cn-btn',
          text: this.t('Reset', '重置', '重置'),
          onClick: () => { st.reset(); this.renderSheet(); },
        }),
      ]),
    ]));

    // Room Themes
    const themeCard = el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Room Themes', '小屋主题', '小屋主題') }),
    ]);
    const tGrid = el('div', { class: 'chip-grid' });
    for (const [id, spec] of Object.entries(ROOM_THEMES)) {
      const owned = this.save.unlockedThemes.includes(id);
      const active = this.save.activeTheme === id;
      tGrid.appendChild(el('button', {
        class: `cn-btn sm ${active ? 'accent' : ''}`,
        text: localizedObj(this.lang, spec) + (owned ? '' : ` (${spec.price})`),
        onClick: () => {
          if (owned) {
            this.save.activeTheme = id;
            clearSpriteCache();
            this.saveAndRefresh();
          } else if ((this.save.fish || 0) >= spec.price) {
            this.save.fish -= spec.price;
            this.save.unlockedThemes.push(id);
            this.save.activeTheme = id;
            clearSpriteCache();
            this.saveAndRefresh();
          } else {
            this.toast(this.t('Not enough fish', '小鱼干不够', '小魚乾不夠'));
          }
        },
      }));
    }
    themeCard.appendChild(tGrid);
    this.sheetBody.appendChild(themeCard);

    // Language & Audio
    this.sheetBody.appendChild(el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Preferences', '偏好设置', '偏好設定') }),
      el('div', { class: 'chip-grid' }, [
        el('button', { class: `cn-btn sm ${this.lang === 'en' ? 'accent' : ''}`, text: 'EN', onClick: () => { this.save.language = 'en'; this.saveAndRefresh(); } }),
        el('button', { class: `cn-btn sm ${this.lang === 'zh-Hans' ? 'accent' : ''}`, text: '简体', onClick: () => { this.save.language = 'zh-Hans'; this.saveAndRefresh(); } }),
        el('button', { class: `cn-btn sm ${this.lang === 'zh-Hant' ? 'accent' : ''}`, text: '繁體', onClick: () => { this.save.language = 'zh-Hant'; this.saveAndRefresh(); } }),
        el('button', { class: `cn-btn sm ${this.save.soundEnabled ? 'accent' : ''}`, text: this.save.soundEnabled ? this.t('Sound On', '声音开', '聲音開') : this.t('Sound Off', '声音关', '聲音關'), onClick: () => { this.save.soundEnabled = !this.save.soundEnabled; this.saveAndRefresh(); } }),
        el('button', { class: `cn-btn sm ${this.save.petCalls ? 'accent' : ''}`, text: this.save.petCalls ? this.t('Calls On', '叫声开', '叫聲開') : this.t('Calls Off', '叫声关', '叫聲關'), onClick: () => { this.save.petCalls = !this.save.petCalls; this.saveAndRefresh(); } }),
      ]),
    ]));

    // Desktop CN1 Save Code Export/Import
    this.sheetBody.appendChild(el('div', { class: 'cn-card' }, [
      el('div', { class: 'card-title', text: this.t('Desktop Save Code (CN1)', '桌面存档码 (CN1)', '桌面存檔碼 (CN1)') }),
      el('div', { class: 'btn-grid' }, [
        el('button', {
          class: 'cn-btn',
          text: this.t('Copy Save Code', '复制存档码', '複製存檔碼'),
          onClick: async () => {
            const code = encodeSaveCode(this.save);
            try { await navigator.clipboard.writeText(code); this.toast(this.t('Copied CN1 save code!', '已复制存档码！', '已複製存檔碼！')); }
            catch { prompt('Copy CN1 code:', code); }
          },
        }),
        el('button', {
          class: 'cn-btn',
          text: this.t('Import Save Code', '导入存档码', '導入存檔碼'),
          onClick: () => {
            const code = prompt(this.t('Paste CN1: save code:', '粘贴 CN1: 存档码：', '貼上 CN1: 存檔碼：'));
            if (!code) return;
            try {
              const loaded = decodeSaveCode(code);
              this.app.replaceSave(loaded);
              this.toast(this.t('Save imported!', '存档已导入！', '存檔已導入！'));
            } catch (err) {
              this.toast(this.t('Invalid save code', '存档码无效', '存檔碼無效'));
            }
          },
        }),
        el('button', {
          class: 'cn-btn muted',
          text: this.t('New Sanctuary', '重新开始', '重新開始'),
          onClick: () => {
            if (!confirm(this.t('Start a new sanctuary?', '确定重新开始吗？', '確定重新開始嗎？'))) return;
            this.closeSheet();
            this.showStarterPicker((starter) => this.app.replaceSave(createDefaultSave(starter, this.lang)));
          },
        }),
      ]),
    ]));
  }
}
