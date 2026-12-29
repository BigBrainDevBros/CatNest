// CatNest Mobile PWA — Entry point wiring simulation, UI, audio, and service worker.

import { loadSave, persistSave, createDefaultSave } from './save.js';
import { AudioCues, SanctuarySim } from './sim.js';
import { CatNestUI } from './ui.js';
import { clearSpriteCache } from './pixelart.js';

class CatNestApp {
  constructor() {
    this.isNew = false;
    const loaded = loadSave();
    if (loaded) {
      this.save = loaded;
    } else {
      this.save = createDefaultSave('cat', 'en');
      this.isNew = true;
    }
    this.audio = new AudioCues(this.save);
    this.canvas = document.getElementById('room-canvas');
    this.sim = new SanctuarySim(
      this.canvas,
      this.save,
      this.audio,
      (reason) => {
        if (reason === 'tick') {
          persistSave(this.save);
          this.ui.updateHUD();
        } else {
          this.ui.saveAndRefresh();
        }
      },
      (petId) => {
        this.ui.selectPetById(petId);
        this.ui.updateHUD();
      },
    );
    this.ui = new CatNestUI(this);
  }

  start() {
    this.sim.start();
    this.ui.updateHUD();
    window.addEventListener('resize', () => this.sim.resize());
    window.addEventListener('pagehide', () => persistSave(this.save));
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden') persistSave(this.save);
    });
    if (this.isNew) {
      this.ui.showStarterPicker((starter) => {
        this.replaceSave(createDefaultSave(starter, this.save.language || 'en'));
      });
    }
    if ('serviceWorker' in navigator) {
      navigator.serviceWorker.register('./sw.js').catch(() => {});
    }
  }

  replaceSave(nextSave) {
    this.save = nextSave;
    clearSpriteCache();
    this.sim.setSave(this.save);
    persistSave(this.save);
    this.ui.updateHUD();
    if (this.ui.activeTab) this.ui.renderSheet();
  }
}

const app = new CatNestApp();
app.start();
