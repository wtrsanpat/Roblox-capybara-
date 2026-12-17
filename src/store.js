import {
  TIERS, TIER_UNLOCK, SELL_UPGRADES, PREMIUM, CASH_PACKS,
  MAX_CAPYS, AVATAR_NAMES, tierDef,
} from './config.js';

const SAVE_PREFIX = 'mcf_save_v1_';

function randomName() {
  const n = Math.floor(100 + Math.random() * 900);
  return 'Farmer' + n;
}

export function resolvePlayerName() {
  const params = new URLSearchParams(location.search);
  const fromUrl = params.get('name');
  if (fromUrl && fromUrl.trim()) return fromUrl.trim().slice(0, 16);
  let n = sessionStorage.getItem('mcf_name');
  if (!n) { n = randomName(); sessionStorage.setItem('mcf_name', n); }
  return n;
}

function freshState(name) {
  return {
    version: 1,
    name,
    colorIdx: Math.floor(Math.random() * AVATAR_NAMES.length),
    money: 10,
    carried: [],           // tiers of food currently carried
    pile: [],               // tiers of food waiting on the collection pad
    barnPending: 0,         // $ value deposited at the barn, waiting to sell at the sell rate
    barnCash: 0,            // sold $ waiting to be collected
    owned: [],              // [{uid, tier}]
    stowed: [],             // [tier]
    nextUid: 1,
    ridingUid: null,
    buyTier: 1,
    sellLevel: 0,
    prem: { autoCollect: false, autoLoot: false, doubleMoney: false },
    tutorialStep: 0,
    tutorial: { collect: 0, sold: 0, barnCollected: 0, merges: 0, ridden: false },
    stats: { earned: 0, collected: 0, soldFood: 0, merged: 0, bought: 0 },
  };
}

export const store = {
  state: null,
  friendBoost: 1,          // set by main from multiplayer presence
  listeners: new Set(),
  _dirty: false,

  init() {
    const name = resolvePlayerName();
    let loaded = null;
    try {
      const raw = localStorage.getItem(SAVE_PREFIX + name);
      if (raw) loaded = JSON.parse(raw);
    } catch { /* ignore corrupt saves */ }
    this.state = loaded && loaded.version === 1 ? Object.assign(freshState(name), loaded) : freshState(name);
    this.state.name = name;
    // sanity
    if (!Array.isArray(this.state.owned)) this.state.owned = [];
    if (!Array.isArray(this.state.stowed)) this.state.stowed = [];
    if (!Array.isArray(this.state.carried)) this.state.carried = [];
    if (!Array.isArray(this.state.pile)) this.state.pile = [];
    if (!Number.isFinite(this.state.barnPending)) this.state.barnPending = 0;
    if (!Number.isFinite(this.state.barnCash)) this.state.barnCash = 0;
    return this.state;
  },

  on(fn) { this.listeners.add(fn); return () => this.listeners.delete(fn); },
  emit() { for (const fn of this.listeners) fn(this.state); },
  touch() { this._dirty = true; this.emit(); },

  save(force = false) {
    if (!this.state) return;
    if (!this._dirty && !force) return;
    this._dirty = false;
    try { localStorage.setItem(SAVE_PREFIX + this.state.name, JSON.stringify(this.state)); } catch { /* storage full */ }
  },

  // ---- helpers ----
  ownedCount() { return this.state.owned.length + this.state.stowed.length; },
  tierPrice(tier) { return tierDef(tier).price; },
  moneyMult() { return this.state.prem.doubleMoney ? 2 : 1; },
  sellRate() { return SELL_UPGRADES[this.state.sellLevel].rate; },
  nextSellUpgrade() { return SELL_UPGRADES[this.state.sellLevel + 1] || null; },
  nextTier() { return this.state.buyTier < TIERS.length ? this.state.buyTier + 1 : null; },
  nextTierNeed() { const t = this.nextTier(); return t ? TIER_UNLOCK[t - 1] : 0; },
  carriedValue() {
    let v = 0;
    for (const t of this.state.carried) v += tierDef(t).value;
    return v;
  },
  pileValue() {
    let v = 0;
    for (const t of this.state.pile) v += tierDef(t).value;
    return v;
  },

  // ---- economy actions ----
  buyCapybara(count) {
    const s = this.state;
    const tier = s.buyTier;
    const def = tierDef(tier);
    const price = def.price * count;
    if (s.owned.length + count > MAX_CAPYS) {
      return { ok: false, msg: 'Farm is full! Merge capybaras to make room.' };
    }
    if (s.money < price) return { ok: false, msg: 'Not enough money!' };
    s.money -= price;
    for (let i = 0; i < count; i++) s.owned.push({ uid: s.nextUid++, tier });
    s.stats.bought += count;
    this.touch();
    return { ok: true, price, tier, count };
  },

  boughtCount() { return this.state.stats.bought; },

  upgradeBuyTier() {
    const s = this.state;
    const next = this.nextTier();
    if (!next) return { ok: false, msg: 'Already at the highest buy tier!' };
    const need = TIER_UNLOCK[next - 1];
    if (s.stats.bought < need) {
      return { ok: false, msg: `Buy ${need} Capybaras in total to unlock ${tierDef(next).name}` };
    }
    s.buyTier = next;
    this.touch();
    return { ok: true, tier: next };
  },

  upgradeSell() {
    const s = this.state;
    const up = SELL_UPGRADES[s.sellLevel + 1];
    if (!up) return { ok: false, msg: 'Sell rate is maxed out!' };
    if (s.money < up.cost) return { ok: false, msg: 'Not enough money!' };
    s.money -= up.cost;
    s.sellLevel++;
    this.touch();
    return { ok: true, level: s.sellLevel, rate: up.rate };
  },

  addCarried(tiers) {
    const s = this.state;
    let n = 0;
    for (const t of tiers) { s.carried.push(t); n++; }
    this.touch();
    return n;
  },

  collectPile() {
    const s = this.state;
    if (!s.pile.length) return 0;
    const n = s.pile.length;
    s.carried.push(...s.pile);
    s.pile.length = 0;
    s.tutorial.collect = Math.min(3, s.tutorial.collect + n);
    s.stats.collected += n;
    this.touch();
    return n;
  },

  sellCarried() {
    const s = this.state;
    const n = s.carried.length;
    if (!n) return { ok: false, amount: 0 };
    // The value goes into the barn's sell queue; it becomes cash over time.
    const value = this.carriedValue() * this.moneyMult() * this.friendBoost;
    s.carried.length = 0;
    s.barnPending += value;
    s.stats.soldFood += n;
    if (n > 0) s.tutorial.sold += 1;
    this.touch();
    return { ok: true, amount: value, count: n };
  },

  collectBarn() {
    const s = this.state;
    if (s.barnCash < 1) return { ok: false, amount: 0 };
    const amount = s.barnCash;
    s.barnCash = 0;
    s.money += amount;
    s.stats.earned += amount;
    s.tutorial.barnCollected += 1;
    this.touch();
    return { ok: true, amount };
  },

  // Convert the sell queue into collectable cash at the sell rate (+ riding bonus).
  addBarnTick(dt, ridingBonus = 0) {
    const s = this.state;
    if (s.barnPending <= 0) return 0;
    const rate = this.sellRate() + ridingBonus;
    const drain = Math.min(s.barnPending, rate * dt);
    s.barnPending -= drain;
    s.barnCash += drain;
    if (drain > 0) this._dirty = true;
    return drain;
  },

  addMoney(amount) {
    this.state.money += amount;
    this.state.stats.earned += amount;
    this.touch();
  },

  // Auto Loot: sells food straight from the pile, one tier batch at a time.
  autoSellPile(maxItems) {
    const s = this.state;
    if (!s.pile.length) return 0;
    const taken = s.pile.splice(0, maxItems);
    let value = 0;
    for (const t of taken) value += tierDef(t).value;
    value *= this.moneyMult() * this.friendBoost;
    s.money += value;
    s.stats.earned += value;
    s.stats.soldFood += taken.length;
    this.touch();
    return value;
  },

  // Merge: combine the highest tier that has at least two capybaras.
  mergeHighest() {
    const s = this.state;
    if (s.ridingUid) return { ok: false, msg: 'Hop off before merging!' };
    for (let t = TIERS.length - 1; t >= 1; t--) {
      const matches = s.owned.filter(c => c.tier === t);
      if (matches.length >= 2) {
        if (t >= TIERS.length) return { ok: false, msg: 'Max tier reached — those Capybaras are already Mythic!' };
        const a = matches[0], b = matches[1];
        s.owned = s.owned.filter(c => c !== a && c !== b);
        const merged = { uid: s.nextUid++, tier: t + 1 };
        s.owned.push(merged);
        s.tutorial.merges += 1;
        s.stats.merged += 1;
        this.touch();
        return { ok: true, from: t, to: t + 1, uid: merged.uid };
      }
    }
    return { ok: false, msg: 'You need two Capybaras of the same tier to merge.' };
  },

  stowRidden() {
    const s = this.state;
    if (!s.ridingUid) return { ok: false };
    const c = s.owned.find(x => x.uid === s.ridingUid);
    if (!c) { s.ridingUid = null; return { ok: false }; }
    s.owned = s.owned.filter(x => x.uid !== c.uid);
    s.stowed.push(c.tier);
    s.ridingUid = null;
    this.touch();
    return { ok: true, tier: c.tier };
  },

  unstow() {
    const s = this.state;
    if (!s.stowed.length) return { ok: false, msg: 'No stowed Capybaras.' };
    if (s.owned.length >= MAX_CAPYS) return { ok: false, msg: 'Farm is full! Merge capybaras to make room.' };
    const tier = s.stowed.pop();
    s.owned.push({ uid: s.nextUid++, tier });
    this.touch();
    return { ok: true, tier };
  },

  mount(uid) {
    const s = this.state;
    if (s.ridingUid) return { ok: false };
    const c = s.owned.find(x => x.uid === uid);
    if (!c) return { ok: false };
    s.ridingUid = uid;
    s.tutorial.ridden = true;
    this.touch();
    return { ok: true, uid };
  },

  dismount() {
    if (!this.state.ridingUid) return;
    this.state.ridingUid = null;
    this.touch();
  },

  // ---- premium (dev unlock / test purchase path) ----
  unlockPremium(key) {
    if (!PREMIUM[key]) return { ok: false };
    this.state.prem[key] = true;
    this.touch();
    return { ok: true };
  },

  claimCashPack(id) {
    const pack = CASH_PACKS.find(p => p.id === id);
    if (!pack) return { ok: false };
    this.addMoney(pack.amount);
    return { ok: true, amount: pack.amount };
  },

  rename(name) {
    const clean = (name || '').trim().slice(0, 16) || this.state.name;
    if (clean === this.state.name) return;
    const old = this.state.name;
    this.state.name = clean;
    sessionStorage.setItem('mcf_name', clean);
    try { localStorage.removeItem(SAVE_PREFIX + old); } catch { /* ignore */ }
    this._dirty = true;
    this.save(true);
    this.emit();
  },

  reset() {
    const name = this.state.name;
    try { localStorage.removeItem(SAVE_PREFIX + name); } catch { /* ignore */ }
    const colorIdx = this.state.colorIdx;
    this.state = freshState(name);
    this.state.colorIdx = colorIdx;
    this._dirty = true;
    this.save(true);
    this.emit();
  },

  // ---- tutorial ----
  currentTutorial() {
    const s = this.state;
    return s.tutorialStep < TUTORIAL_LEN ? TUTORIAL_LIST[s.tutorialStep] : null;
  },
};

import { TUTORIAL } from './config.js';
const TUTORIAL_LIST = TUTORIAL;
const TUTORIAL_LEN = TUTORIAL.length;

// Advance tutorial when the current step is complete (called by main loop).
export function advanceTutorial() {
  const s = store.state;
  let changed = false;
  while (s.tutorialStep < TUTORIAL_LIST.length && TUTORIAL_LIST[s.tutorialStep].done(s)) {
    s.tutorialStep++;
    changed = true;
  }
  if (changed) store.touch();
  return changed;
}
