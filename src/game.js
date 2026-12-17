import { THREE, threeInfo } from './three.js';
import {
  POS, PILE, MAX_CAPYS, TIERS, TIER_UNLOCK, SELL_UPGRADES, FRIEND_BOOST, FRIEND_BOOST_MAX,
  RIDE_INCOME, TUTORIAL, PREMIUM, WORLD, TERRACE, tierDef, fmtMoney, clamp,
} from './config.js';
import { store, advanceTutorial } from './store.js';
import { createRenderer } from './renderer.js';
import { buildWorld } from './world.js';
import { Farm } from './farm.js';
import { PlayerController, isTyping } from './player.js';
import { RemoteWorld } from './remote.js';
import { Net } from './network.js';
import { UI } from './ui.js';
import { WorldLabels } from './labels.js';
import { createAvatar, animateAvatar, padLabelMesh } from './models.js';
import { sfx, setAudioEnabled, isAudioEnabled } from './audio.js';

let renderer, scene, camera, isWebGPU, labels, world, farm, player, remoteWorld, net, ui;
let avatar;
let time = 0;
let ridePopupT = 0;
let autoCollectT = 0;
let autoLootT = 0;
let netSendT = 0;
let saveT = 0;
let labelT = 0;
let leaderT = 0;
let leaderboard = [];
let currentPrompt = null;
let tutorialArrowGroup = null;
let tutorialArrows = [];
let worldLabelHandles = new Map();
let audioOn = true;
let lastInteractKey = false;

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------
function groundY(x, z) {
  if (x >= TERRACE.x0 + 0.35 && x <= TERRACE.x1 - 0.35 && z >= TERRACE.z0 + 0.35 && z <= TERRACE.z1 - 0.35) return TERRACE.y;
  return 0;
}

// Every walkable region overlaps its neighbours a little so the player never gets
// stuck on a seam between a deck and a bridge.
function inBridge(x, z, b, m = 0.8) {
  return x >= b.x0 - m && x <= b.x1 + m && z >= b.z0 - m && z <= b.z1 + m;
}

function neighbourAt(x, z) {
  const half = WORLD.neighbourHalf - 0.5;
  for (const nb of WORLD.neighbours) {
    if (!remoteWorld.isOccupied(nb.key)) continue;
    if (Math.abs(x - nb.x) <= half + 0.4 && Math.abs(z - nb.z) <= half + 0.4) return nb;
    if (inBridge(x, z, nb.bridge)) return nb;
  }
  return null;
}

function isWalkable(x, z) {
  const F = WORLD.farm;
  if (x >= F.x0 + 0.45 && x <= F.x1 - 0.45 && z >= F.z0 + 0.45 && z <= F.z1 - 0.45) return true;
  const B = WORLD.farmBridge;
  if (x >= B.x0 - 0.35 && x <= B.x1 + 0.35 && z >= B.z0 - 0.6 && z <= B.z1 + 1.8) return true;
  const I = WORLD.island;
  if (Math.hypot(x - I.x, z - I.z) <= I.r + 0.15) return true;
  if (neighbourAt(x, z)) return true;
  return false;
}

function playerArea() {
  const x = player.pos.x, z = player.pos.z;
  const nb = neighbourAt(x, z);
  if (nb) {
    return { area: 'visiting', visiting: remoteWorld.slots.get(nb.key) || null, px: x - nb.x, pz: z - nb.z };
  }
  const I = WORLD.island;
  const F = WORLD.farm;
  const inFarm = x >= F.x0 && x <= F.x1 && z >= F.z0 && z <= F.z1;
  if (!inFarm && z < -22.5 && Math.hypot(x - I.x, z - I.z) <= I.r + 0.5) {
    return { area: 'island', px: x - I.x, pz: z - I.z };
  }
  return { area: 'farm', px: x, pz: z };
}

const _pv = new THREE.Vector3();
function popupAt(x, y, z, text, cls = '') {
  _pv.set(x, y, z).project(camera);
  if (_pv.z > 1 || _pv.z < -1) return;
  ui.popup(text, (_pv.x * 0.5 + 0.5) * window.innerWidth, (-_pv.y * 0.5 + 0.5) * window.innerHeight, cls);
}

function priceTag(n) { return fmtMoney(n); }

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------
function doBuy(count) {
  if (ui.modal) return;
  const res = store.buyCapybara(count);
  if (!res.ok) { sfx.error(); ui.toast(res.msg, 'bad'); return; }
  farm.sync();
  sfx.buy();
  popupAt(player.pos.x, 2.1, player.pos.z, `-${fmtMoney(res.price)}`, 'spend');
  ui.toast(`Bought ${count} ${tierDef(res.tier).name}${count > 1 ? 's' : ''}!`, 'good');
}

function doUpgradeTier() {
  if (ui.modal) return;
  const res = store.upgradeBuyTier();
  if (!res.ok) { sfx.error(); ui.toast(res.msg, 'bad'); return; }
  sfx.unlock();
  ui.toast(`Buy tier upgraded → ${tierDef(res.tier).name}!`, 'good');
  popupAt(POS.upgradeTier.x, 2.8, POS.upgradeTier.z, `Tier ${res.tier}!`, 'gain');
}

function doUpgradeSell() {
  if (ui.modal) return;
  const res = store.upgradeSell();
  if (!res.ok) { sfx.error(); ui.toast(res.msg, 'bad'); return; }
  sfx.unlock();
  ui.toast(`Sell rate upgraded: $${res.rate} per second!`, 'good');
  popupAt(POS.board.x, 4.8, POS.board.z, `$${res.rate}/s!`, 'gain');
}

function doSell() {
  if (ui.modal) return;
  const res = store.sellCarried();
  if (!res.ok) { ui.toast('You are not carrying any food. Collect some from the conveyor pile first.', 'bad'); return; }
  sfx.deposit();
  popupAt(POS.barn.x, 2.2, POS.barn.z, `${fmtMoney(res.amount)} queued`, 'collect');
  ui.toast(`Queued ${res.count} Capybara food (${fmtMoney(res.amount)}) — it sells at $${store.sellRate()}/s, collect the cash at the barn.`, 'good');
}

function doCollectBarn() {
  if (ui.modal) return;
  const res = store.collectBarn();
  if (!res.ok) { ui.toast('The barn has no cash yet — food sales build up cash here.', 'bad'); return; }
  sfx.coin();
  popupAt(POS.barn.x, 2.4, POS.barn.z, `+${fmtMoney(res.amount)}`, 'gain');
}

function doCollectPile() {
  if (ui.modal) return;
  const n = store.collectPile();
  if (n <= 0) return;
  sfx.collect();
  popupAt(PILE.x, 2.2, PILE.z, `+${n} food`, 'collect');
}

function doMount(uid) {
  if (ui.modal) return;
  const res = store.mount(uid);
  if (!res.ok) return;
  player.riding = true;
  farm.sync();
  sfx.mount();
  const c = store.state.owned.find(x => x.uid === uid);
  if (c) ui.toast(`You are riding a ${tierDef(c.tier).name}! (+$2/s — click Stow Away Capybara to put it away)`, 'good');
}

function doDismount() {
  if (!store.state.ridingUid) return;
  store.dismount();
  player.riding = false;
  farm.sync();
  sfx.collect();
}

function doStow() {
  const res = store.stowRidden();
  if (!res.ok) return;
  player.riding = false;
  farm.sync();
  sfx.collect();
  ui.toast(`Stowed away a ${tierDef(res.tier).name}. It stopped producing until you bring it back.`);
}

function doUnstow() {
  const res = store.unstow();
  if (!res.ok) { sfx.error(); ui.toast(res.msg || 'Cannot bring back a Capybara.', 'bad'); return; }
  farm.sync();
  sfx.buy();
  ui.toast(`Brought back a ${tierDef(res.tier).name}!`, 'good');
}

function doPack(id) {
  const res = store.claimCashPack(id);
  if (!res.ok) return;
  sfx.coin();
  ui.toast(`Dev claim: +${fmtMoney(res.amount)} (cash packs are a dev placeholder until payments are connected)`, 'good');
  popupAt(player.pos.x, 2.3, player.pos.z, `+${fmtMoney(res.amount)}`, 'gain');
}

function devUnlock(key) {
  if (!key) return;
  const res = store.unlockPremium(key);
  if (!res.ok) return;
  sfx.unlock();
  ui.toast(`${PREMIUM[key].label} unlocked (dev unlock)!`, 'good');
}

function doRename(name) {
  if (!name || !name.trim()) return;
  store.rename(name);
  sfx.buy();
  ui.toast(`Farmer name saved: ${store.state.name}`, 'good');
}

function doReset() {
  store.reset();
  farm.sync();
  player.reset(POS.spawn.x, POS.spawn.z);
  ui.closeModal();
  ui.toast('Progress reset. Fresh farm, fresh $10!', 'good');
}

function toggleAudio() {
  audioOn = !audioOn;
  setAudioEnabled(audioOn);
  ui.toast(audioOn ? 'Sound on' : 'Sound off');
}

function copyInvite() {
  const url = `${location.origin}${location.pathname}?name=${encodeURIComponent(store.state.name)}`;
  const done = () => ui.toast('Invite link copied! Send it to a friend — you will see each other online.', 'good');
  if (navigator.clipboard?.writeText) {
    navigator.clipboard.writeText(url).then(done).catch(() => ui.toast(url));
  } else {
    ui.toast(url);
  }
}

// ---------------------------------------------------------------------------
// Interaction detection
// ---------------------------------------------------------------------------
function findInteraction() {
  const s = store.state;
  if (ui.modal) return null;
  if (player.riding) return { key: 'E', label: 'Dismount', action: doDismount, padId: null };
  const px = player.pos.x, pz = player.pos.z;
  let best = null;
  const consider = (d, r, label, action, padId = null) => {
    if (d > r) return;
    const score = d / r;
    if (!best || score < best.score) best = { score, key: 'E', label, action, padId };
  };

  for (const pad of POS.buyPads) {
    const d = Math.hypot(px - pad.x, pz - pad.z);
    if (pad.premium) {
      if (s.prem[pad.premium]) {
        consider(d, pad.r, 'Auto Loot active ✓', () => ui.toast('Auto Loot is active — it sells food straight from the pile.'), pad.id);
      } else {
        consider(d, pad.r, `Unlock Auto Loot — Premium (${PREMIUM.autoLoot.price})`, () => ui.openPremium(pad.premium), pad.id);
      }
      continue;
    }
    const def = tierDef(s.buyTier);
    const price = def.price * pad.count;
    if (s.owned.length + pad.count > MAX_CAPYS) {
      consider(d, pad.r, `Buy ${pad.count} ${def.name} — farm full!`, () => { sfx.error(); ui.toast('Farm is full! Merge Capybaras to make room.', 'bad'); }, pad.id);
    } else if (s.money < price) {
      consider(d, pad.r, `Buy ${pad.count} ${def.name} — ${priceTag(price)} (need ${priceTag(price - s.money)} more)`, () => { sfx.error(); ui.toast(`Not enough money! You need ${fmtMoney(price)}.`, 'bad'); }, pad.id);
    } else {
      consider(d, pad.r, `Buy ${pad.count} ${def.name} — ${priceTag(price)}`, () => doBuy(pad.count), pad.id);
    }
  }

  // Upgrade buy tier
  {
    const pad = POS.upgradeTier;
    const d = Math.hypot(px - pad.x, pz - pad.z);
    if (s.buyTier < TIERS.length) {
      const next = s.buyTier + 1;
      const need = TIER_UNLOCK[next - 1];
      const have = s.stats.bought;
      if (have >= need) consider(d, pad.r, `Upgrade Buy Tier → ${tierDef(next).name}`, doUpgradeTier, 'upgradeTier');
      else consider(d, pad.r, `Unlock ${tierDef(next).name}: buy ${need} Capybaras in total (${have}/${need})`, () => { sfx.error(); ui.toast(`Buy ${need} Capybaras in total to unlock ${tierDef(next).name}. You have bought ${have}.`, 'bad'); }, 'upgradeTier');
    } else {
      consider(d, pad.r, 'Buy Tier MAX', () => ui.toast('Buy tier is maxed out — all tiers unlocked!'), 'upgradeTier');
    }
  }

  // Collection pile
  {
    const d = Math.hypot(px - PILE.x, pz - PILE.z);
    if (s.pile.length > 0) consider(d, PILE.r, `Collect Capybara Food (${s.pile.length})`, doCollectPile, 'pile');
  }

  // Barn: deposit food into the sell queue, or collect the cash it has sold for
  {
    const pad = POS.barn;
    const d = Math.hypot(px - pad.x, pz - pad.z);
    if (s.carried.length > 0) {
      const value = store.carriedValue() * store.moneyMult() * store.friendBoost;
      consider(d, pad.r, `Sell Capybara Food (+${fmtMoney(value)})`, doSell, 'barn');
    } else if (s.barnCash >= 1) {
      consider(d, pad.r, `Collect Cash ${fmtMoney(s.barnCash)}`, doCollectBarn, 'barn');
    } else if (s.barnPending >= 1) {
      const rate = store.sellRate() + (player.riding ? RIDE_INCOME : 0);
      consider(d, pad.r, `Selling Capybara Food… ${fmtMoney(s.barnPending)} left (${rate}/s)`, () => ui.toast('Your food is converting to cash at the sell rate — wait here, or ride a Capybara for +$2 per second.', 'good'), 'barn');
    } else {
      consider(d, pad.r, 'Deposit Capybara Food — collect food first', () => ui.toast('Collect food from the conveyor pile first, then sell it here.', 'bad'), 'barn');
    }
  }

  // Sell-rate board
  {
    const pad = POS.board;
    const d = Math.hypot(px - pad.x, pz - pad.z);
    const next = SELL_UPGRADES[s.sellLevel + 1];
    if (next) {
      if (s.money >= next.cost) consider(d, pad.r, `Upgrade Sell Rate ${next.label} — ${priceTag(next.cost)}`, doUpgradeSell, 'board');
      else consider(d, pad.r, `Upgrade Sell Rate ${next.label} — need ${priceTag(next.cost)}`, () => { sfx.error(); ui.toast(`Need ${fmtMoney(next.cost)} to upgrade the sell rate.`, 'bad'); }, 'board');
    } else {
      consider(d, pad.r, 'Sell Rate MAX', () => ui.toast('Sell rate is maxed out!'), 'board');
    }
  }

  // Auto Collect premium pad
  {
    const pad = POS.autoCollect;
    const d = Math.hypot(px - pad.x, pz - pad.z);
    if (s.prem.autoCollect) consider(d, pad.r, 'Auto Collect active ✓', () => ui.toast('Auto Collect is active — it fills your bag from the pile.'), 'autoCollect');
    else consider(d, pad.r, `Unlock Auto Collect — Premium (${PREMIUM.autoCollect.price})`, () => ui.openPremium('autoCollect'), 'autoCollect');
  }

  // Ride a capybara
  {
    let nearest = null;
    for (const e of farm.capys.values()) {
      const c = e.obj.root.position;
      const d = Math.hypot(px - c.x, pz - c.z);
      if (d <= 3.2 && (!nearest || d < nearest.d)) nearest = { e, d };
    }
    if (nearest) consider(nearest.d, 3.2, `Ride ${tierDef(nearest.e.tier).name}`, () => doMount(nearest.e.uid));
  }

  return best;
}

// ---------------------------------------------------------------------------
// World label text
// ---------------------------------------------------------------------------
function updatePadLabels() {
  const s = store.state;
  const H = worldLabelHandles;
  const set = (id, html, visible = true) => {
    const h = H.get(id);
    if (!h) return;
    h.setVisible(visible);
    if (visible) h.setText(html);
  };
  const d = tierDef(s.buyTier);

  for (const pad of POS.buyPads) {
    if (pad.premium) {
      if (s.prem[pad.premium]) {
        set(pad.id, `<span class="lbl-title">Auto Loot</span><span class="lbl-sub good">✓ Unlocked</span>`);
      } else {
        set(pad.id, `<span class="lbl-title">Auto Loot</span><span class="lbl-prem">${'PREMIUM'}</span><span class="lbl-price gold">${PREMIUM.autoLoot.price}</span>`);
      }
      continue;
    }
    const price = d.price * pad.count;
    const full = s.owned.length + pad.count > MAX_CAPYS;
    const poor = s.money < price;
    set(pad.id, `<span class="lbl-title">Buy ${pad.count} ${d.name}</span><span class="lbl-price ${full || poor ? 'red' : ''}">${fmtMoney(price)}</span>`);
  }

  // merge pad
  set('merge', `<span class="lbl-title yellow big">Merge!</span>`);

  // upgrade tier pad
  if (s.buyTier < TIERS.length) {
    const next = s.buyTier + 1;
    const need = TIER_UNLOCK[next - 1];
    const have = s.stats.bought;
    set('upgradeTier',
      `<span class="lbl-title">Upgrade Buy Tier</span>` +
      `<span class="lbl-row">${d.name} <span class="arr">▸</span> ${tierDef(next).name}</span>` +
      `<span class="lbl-bar"><span style="width:${Math.min(100, (have / need) * 100).toFixed(0)}%"></span></span>` +
      `<span class="lbl-sub">${have} / ${need} bought</span>`);
  } else {
    set('upgradeTier', `<span class="lbl-title">Upgrade Buy Tier</span><span class="lbl-sub">MAX — every tier unlocked!</span>`);
  }

  // auto collect pad
  if (s.prem.autoCollect) {
    set('autoCollect', `<span class="lbl-title">Auto Collect</span><span class="lbl-sub good">✓ Unlocked</span>`);
  } else {
    set('autoCollect', `<span class="lbl-title">Auto Collect</span><span class="lbl-prem">PREMIUM</span><span class="lbl-price gold">${PREMIUM.autoCollect.price}</span>`);
  }

  // barn
  if (s.carried.length > 0) {
    const value = store.carriedValue() * store.moneyMult() * store.friendBoost;
    set('barn', `<span class="lbl-title">Sell Capybara Food</span><span class="lbl-price">+${fmtMoney(value)}</span><span class="lbl-sub">${s.carried.length} food in your bag</span>`);
  } else if (s.barnCash >= 1) {
    set('barn', `<span class="lbl-title">Collect Cash</span><span class="lbl-price">${fmtMoney(s.barnCash)}</span><span class="lbl-sub">sold and waiting</span>`);
  } else if (s.barnPending >= 1) {
    const rate = store.sellRate() + (player.riding ? RIDE_INCOME : 0);
    set('barn', `<span class="lbl-title">Selling Capybara Food</span><span class="lbl-price">${fmtMoney(s.barnPending)}</span><span class="lbl-sub">${rate} per second</span>`);
  } else {
    set('barn', `<span class="lbl-title">Deposit Capybara Food</span><span class="lbl-sub">Sell your bag here</span>`);
  }

  // sell board
  {
    const next = SELL_UPGRADES[s.sellLevel + 1];
    const boostPct = Math.round((store.friendBoost - 1) * 100);
    const revealed = s.pile.length > 0 || s.carried.length > 0 || s.stats.soldFood > 0;
    const pileTxt = revealed ? `${s.pile.length}` : '?';
    set('board',
      `<span class="lbl-title brown">Selling Capybara Food</span>` +
      `<span class="lbl-sub brown">${boostPct > 0 ? `(Friend Boost +${boostPct}%)` : '(No Friend Boost)'}</span>` +
      `<span class="lbl-row big"><span class="food-mini"></span> ${pileTxt}</span>` +
      `<span class="lbl-row small">Sell queue: ${fmtMoney(s.barnPending)} @ $${store.sellRate()}/s</span>` +
      `<span class="lbl-row small">+$${RIDE_INCOME} per second while riding</span>` +
      `<span class="lbl-row small">Cash ready: ${fmtMoney(s.barnCash)}</span>` +
      (next
        ? `<span class="lbl-up">${next.label} — ${fmtMoney(next.cost)}</span>`
        : `<span class="lbl-up">Sell rate MAX</span>`));
  }

  set('island', `<span class="lbl-title">Central Island</span><span class="lbl-sub">Cross the bridge to meet friends</span>`);
}

// ---------------------------------------------------------------------------
// Tutorial arrows (row of green chevrons pointing at the next goal)
// ---------------------------------------------------------------------------
function buildTutorialArrows() {
  tutorialArrowGroup = new THREE.Group();
  scene.add(tutorialArrowGroup);
  const geo = padLabelMesh();
  for (let i = 0; i < 4; i++) {
    const wrap = new THREE.Group();
    const mat = new THREE.MeshBasicMaterial({
      color: 0x82ff5c, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false, fog: false,
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.rotation.x = -Math.PI / 2;
    mesh.scale.setScalar(1.5);
    wrap.add(mesh);
    tutorialArrowGroup.add(wrap);
    tutorialArrows.push({ wrap, mesh, mat });
  }
  tutorialArrowGroup.visible = false;
}

function updateTutorialArrows(step) {
  if (!tutorialArrowGroup) return;
  if (!step) { tutorialArrowGroup.visible = false; return; }
  const tgt = step.target(store.state);
  const dx = tgt[0] - player.pos.x, dz = tgt[2] - player.pos.z;
  const dist = Math.hypot(dx, dz);
  if (dist < 2.6) { tutorialArrowGroup.visible = false; return; }
  tutorialArrowGroup.visible = true;
  const nx = dx / dist, nz = dz / dist;
  const heading = Math.atan2(-nx, -nz);
  for (let i = 0; i < tutorialArrows.length; i++) {
    const a = tutorialArrows[i];
    const d = 1.8 + i * 0.95 + Math.sin(time * 4 - i * 0.9) * 0.18;
    const x = player.pos.x + nx * d;
    const z = player.pos.z + nz * d;
    const gy = groundY(x, z);
    a.wrap.position.set(x, gy + 0.16, z);
    a.wrap.rotation.y = heading;
    const pulse = 0.55 + 0.45 * Math.sin(time * 5 - i * 1.1);
    a.mat.opacity = 0.35 + pulse * 0.55;
    a.mesh.scale.setScalar(1.35 + pulse * 0.25);
  }
}

// ---------------------------------------------------------------------------
// Main loop
// ---------------------------------------------------------------------------
function frameUpdate(dt) {
  time += dt;
  const s = store.state;

  // riding state
  const rideEntry = s.ridingUid ? farm.capys.get(s.ridingUid) : null;
  player.riding = !!rideEntry;

  // movement
  player.update(dt, isWalkable);
  player.pos.y = groundY(player.pos.x, player.pos.z);
  player.updateCamera(dt);

  // my area (used for multiplayer visits)
  const areaInfo = playerArea();

  // friend boost from visitors + visiting
  let friendCount = 0;
  if (net.players) {
    for (const r of net.players) {
      if (r.id === net.selfId) continue;
      if (r.area === 'visiting' && r.visiting === net.selfId) friendCount++;
    }
  }
  if (areaInfo.area === 'visiting' && areaInfo.visiting) friendCount++;
  store.friendBoost = Math.min(1 + FRIEND_BOOST_MAX, 1 + FRIEND_BOOST * friendCount);

  // merge pad detection
  const onMergePad = !player.riding && Math.hypot(player.pos.x - POS.merge.x, player.pos.z - POS.merge.z) <= POS.merge.r - 0.4;

  // farm: production, conveyor, pile, merging, particles
  farm.update(dt, time, {
    onMergePad,
    ridingUid: s.ridingUid,
    player: { x: player.pos.x, y: player.pos.y, z: player.pos.z, yaw: player.yaw },
    playerMoving: player.moving,
    onMerge: (res) => {
      const def = tierDef(res.to);
      ui.toast(`Merged two ${tierDef(res.from).name}s → ${def.name}!`, 'good');
      popupAt(player.pos.x, 2.4, player.pos.z, `${def.name}!`, 'gain');
    },
    onMergeFail: (msg) => {
      ui.toast(msg, 'bad');
    },
  });

  // avatar
  if (rideEntry) {
    const tpl = tierDef(rideEntry.tier);
    const sc = 0.78 + (rideEntry.tier - 1) * 0.034;
    avatar.root.position.set(player.pos.x, player.pos.y + 1.1 * sc - 0.6, player.pos.z);
    avatar.root.rotation.y = player.yaw;
    animateAvatar(avatar, dt, time, player.moving, true);
  } else {
    avatar.root.position.set(player.pos.x, player.pos.y + player.jumpY, player.pos.z);
    avatar.root.rotation.y = player.yaw;
    animateAvatar(avatar, dt, time, player.moving, false);
  }

  // The barn's sell queue converts deposited food into cash; riding adds +$2/s.
  if (!ui.modal) store.addBarnTick(dt, rideEntry ? RIDE_INCOME : 0);
  if (rideEntry && !ui.modal) {
    ridePopupT += dt;
    if (ridePopupT >= 0.7) {
      ridePopupT = 0;
      if (s.barnPending > 0) {
        popupAt(player.pos.x, 2.6, player.pos.z, `+$${RIDE_INCOME}/s sell`, 'gain');
      }
    }
  }

  // premium auto collect
  if (s.prem.autoCollect && !ui.modal) {
    autoCollectT += dt;
    if (autoCollectT >= 0.45) {
      autoCollectT = 0;
      const n = Math.min(5, s.pile.length);
      if (n > 0) {
        s.carried.push(...s.pile.splice(0, n));
        s.tutorial.collect = Math.min(3, s.tutorial.collect + n);
        s.stats.collected += n;
        store._dirty = true;
        sfx.collect();
        popupAt(PILE.x, 2.0, PILE.z, `+${n} food`, 'collect');
      }
    }
  }

  // premium auto loot
  if (s.prem.autoLoot && !ui.modal) {
    autoLootT += dt;
    if (autoLootT >= 0.8) {
      autoLootT = 0;
      const before = s.pile.length;
      const value = store.autoSellPile(8);
      if (value > 0) {
        sfx.coin();
        popupAt(PILE.x, 2.2, PILE.z, `+${fmtMoney(value)}`, 'gain');
        store._dirty = true;
      }
      void before;
    }
  }

  // tutorial
  advanceTutorial();
  const tStep = s.tutorialStep < TUTORIAL.length ? TUTORIAL[s.tutorialStep] : null;
  const tutorialCtx = tStep
    ? { title: tStep.title, text: tStep.text, progress: tStep.progress ? tStep.progress(s) : '' }
    : null;
  updateTutorialArrows(tStep);

  // interaction prompt + pad highlights
  currentPrompt = findInteraction();
  if (currentPrompt && !lastInteractKey) { /* handled on keydown */ }
  for (const pad of Object.values(world.pads)) {
    const d = Math.hypot(player.pos.x - pad.x, player.pos.z - pad.z);
    const near = d <= pad.r + 1.1;
    const active = (currentPrompt && currentPrompt.padId === pad.id) || (pad.id === 'merge' && onMergePad);
    pad.ring.visible = near || active;
    if (pad.ring.visible) {
      pad.ring.material.color.setHex(active ? 0xfffbe0 : 0xffe36a);
      pad.ring.material.opacity = active ? 0.95 : 0.45;
      const pulse = 1 + Math.sin(time * 4) * 0.05;
      pad.ring.scale.setScalar(active ? pulse * 1.03 : 1);
    }
  }

  // world visuals
  world.update(dt, time);

  // remote players
  remoteWorld.update(net.players || [], net.selfId, dt, time);

  // labels
  labelT += dt;
  if (labelT >= 0.12) {
    labelT = 0;
    updatePadLabels();
  }
  labels.update(camera, window.innerWidth, window.innerHeight);

  // multiplayer sync (~8 Hz)
  if (net.connected) {
    netSendT += dt;
    if (netSendT >= 0.125) {
      netSendT = 0;
      net.send({
        t: 'state',
        s: {
          name: s.name,
          color: s.colorIdx,
          money: Math.floor(s.money),
          owned: s.owned.map(c => c.tier),
          total: s.owned.length + s.stowed.length,
          px: areaInfo.px,
          pz: areaInfo.pz,
          area: areaInfo.area,
          visiting: areaInfo.visiting || null,
          heading: player.yaw,
          moving: player.moving,
        },
      });
    }
  }

  // leaderboard refresh
  leaderT += dt;
  if (leaderT >= 12) { leaderT = 0; refreshLeaderboard(); }

  // autosave
  saveT += dt;
  if (saveT >= 3) { saveT = 0; store.save(); }

  // HUD
  const friends = (net.players || []).filter(r => r.id !== net.selfId);
  ui.update(s, {
    dt,
    boost: store.friendBoost,
    tutorial: tutorialCtx,
    prompt: currentPrompt,
    riding: !!rideEntry,
    netConnected: net.connected,
    online: (net.players || []).length,
    friends: friends.map(r => ({
      name: r.name, color: r.color ?? 0, total: r.total ?? 0,
      status: r.area === 'visiting' && r.visiting === net.selfId
        ? 'Visiting your farm (+25%)'
        : r.area === 'visiting'
          ? 'Visiting a friend'
          : r.area === 'island'
            ? 'On the Central Island'
            : 'On their farm',
    })),
    leaderboard,
    audio: audioOn,
    isWebGPU,
    rendererNote: threeInfo().reason,
  });
}

// ---------------------------------------------------------------------------
// Boot
// ---------------------------------------------------------------------------
export async function boot() {
  store.init();
  const loadingEl = document.getElementById('loading');
  const loadingText = document.getElementById('loading-text');

  const container = document.getElementById('app');
  let r;
  try {
    r = await createRenderer(container);
  } catch (err) {
    console.error(err);
    if (loadingText) loadingText.textContent = 'This game needs WebGPU or WebGL 2. Please try a recent Chrome, Edge or Safari.';
    return;
  }
  renderer = r.renderer; scene = r.scene; camera = r.camera; isWebGPU = r.isWebGPU;

  labels = new WorldLabels(document.getElementById('labels'));
  world = buildWorld(scene);
  farm = new Farm(scene, labels);
  farm.sync();

  player = new PlayerController(camera, renderer.domElement);
  player.reset(POS.spawn.x, POS.spawn.z);

  avatar = createAvatar(store.state.colorIdx);
  scene.add(avatar.root);

  remoteWorld = new RemoteWorld(scene, labels);

  buildTutorialArrows();

  // label handles for world signage
  for (const def of world.labels) {
    // Big boards only show when you are near them; far-away signs fade out instead of
    // stacking on top of the HUD.
    const maxDist = def.id === 'island' ? 72 : def.id === 'board' ? 34 : 52;
    worldLabelHandles.set(def.id, labels.add('', def.cls, { x: def.x, y: def.y, z: def.z, maxDist, minDist: 0 }));
  }

  ui = new UI({
    getState: () => store.state,
    stow: doStow,
    unstow: doUnstow,
    buy: doBuy,
    upgradeTier: doUpgradeTier,
    devUnlock,
    pack: doPack,
    reset: doReset,
    rename: doRename,
    toggleAudio,
    copyInvite,
  });

  // E key interaction
  window.addEventListener('keydown', (e) => {
    if (e.code !== 'KeyE' || isTyping(e)) return;
    if (ui.modal) return;
    if (currentPrompt) currentPrompt.action();
  });

  // multiplayer
  const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
  net = new Net(`${proto}//${location.host}/ws`);
  net.on('open', () => {
    net.send({ t: 'hello', name: store.state.name, color: store.state.colorIdx });
  });
  net.on('join', (p) => {
    if (p && p.id !== net.selfId) ui.toast(`${p.name} joined the farms!`, 'good');
  });
  net.on('close', () => {
    if (ui) ui.toast('Multiplayer disconnected — retrying…');
  });
  net.connect();

  // leaderboard
  refreshLeaderboard();
  setInterval(refreshLeaderboard, 60000);

  // save before leaving
  window.addEventListener('beforeunload', () => store.save(true));
  document.addEventListener('visibilitychange', () => { if (document.hidden) store.save(true); });

  // first update ticks labels
  updatePadLabels();

  if (loadingEl) loadingEl.classList.add('hidden');

  let last = performance.now();
  function frame(now) {
    const dt = Math.min(0.05, Math.max(0.0001, (now - last) / 1000));
    last = now;
    try {
      frameUpdate(dt);
    } catch (err) {
      console.error('[frame]', err);
    }
    renderer.render(scene, camera);
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
}

async function refreshLeaderboard() {
  try {
    const res = await fetch('/api/leaderboard');
    if (!res.ok) return;
    const data = await res.json();
    if (Array.isArray(data)) leaderboard = data;
  } catch { /* offline is fine */ }
}

