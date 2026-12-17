import {
  TIERS, TIER_UNLOCK, PREMIUM, CASH_PACKS, SELL_UPGRADES, MAX_CAPYS,
  tierDef, fmtMoney, FRIEND_BOOST,
} from './config.js';

const SVG_CAPY = `<svg viewBox="0 0 64 64" class="ic"><rect x="10" y="16" width="44" height="38" rx="14" fill="#b98a5a" stroke="#4a2e18" stroke-width="3.5"/><rect x="14" y="41" width="36" height="18" rx="9" fill="#d9b184"/><rect x="13" y="4" width="12" height="16" rx="6" fill="#9a6f45" stroke="#4a2e18" stroke-width="3.5"/><rect x="39" y="4" width="12" height="16" rx="6" fill="#9a6f45" stroke="#4a2e18" stroke-width="3.5"/><circle cx="24" cy="30" r="3.8" fill="#2a1b12"/><circle cx="40" cy="30" r="3.8" fill="#2a1b12"/><circle cx="22.8" cy="28.8" r="1.2" fill="#fff"/><circle cx="38.8" cy="28.8" r="1.2" fill="#fff"/><ellipse cx="32" cy="41" rx="8.5" ry="6" fill="#c99b62"/><circle cx="29" cy="40" r="1.7" fill="#2a1b12"/><circle cx="35" cy="40" r="1.7" fill="#2a1b12"/></svg>`;
const SVG_BOOK = `<svg viewBox="0 0 48 48" class="ic"><rect x="8" y="8" width="32" height="34" rx="6" fill="#ff9fe0" stroke="#7a1f5a" stroke-width="3"/><rect x="13" y="14" width="22" height="5" rx="2.5" fill="#fff"/><path d="M28 8c6 0 10 4 10 10-4 0-10-2-10-10z" fill="#ffd94a" stroke="#7a1f5a" stroke-width="2.5"/><rect x="14" y="25" width="18" height="4" rx="2" fill="#ffd0f0"/><rect x="14" y="32" width="12" height="4" rx="2" fill="#ffd0f0"/></svg>`;
const SVG_FRIENDS = `<svg viewBox="0 0 64 64" class="ic"><circle cx="24" cy="24" r="11" fill="#b98a5a" stroke="#4a2e18" stroke-width="3"/><circle cx="44" cy="28" r="9" fill="#d9b184" stroke="#4a2e18" stroke-width="3"/><rect x="9" y="36" width="30" height="20" rx="10" fill="#b98a5a" stroke="#4a2e18" stroke-width="3"/><rect x="33" y="40" width="24" height="16" rx="8" fill="#d9b184" stroke="#4a2e18" stroke-width="3"/><circle cx="19" cy="24" r="2.8" fill="#2a1b12"/><circle cx="29" cy="24" r="2.8" fill="#2a1b12"/></svg>`;
const SVG_GEAR = `<svg viewBox="0 0 64 64" class="ic"><path d="M32 8l4 7 8-2 2 8 7 4-4 7 4 7-7 4-2 8-8-2-4 7-4-7-8 2-2-8-7-4 4-7-4-7 7-4 2-8 8 2z" fill="#c9a7ff" stroke="#4a2a7a" stroke-width="3.5" stroke-linejoin="round"/><circle cx="32" cy="32" r="8" fill="#8a5cf0" stroke="#4a2a7a" stroke-width="3.5"/></svg>`;
const SVG_COIN = `<svg viewBox="0 0 64 64" class="ic"><circle cx="32" cy="32" r="24" fill="#ffd23c" stroke="#8a5a00" stroke-width="4"/><circle cx="32" cy="32" r="17" fill="#ffe66a"/><text x="32" y="43" text-anchor="middle" font-size="30" font-weight="900" fill="#a86a00" font-family="Arial Black, Arial">$</text></svg>`;
const SVG_FOOD = `<svg viewBox="0 0 64 64" class="ic"><path d="M32 56C14 48 10 34 18 24c5 4 9 6 14 5-4-6-4-14 0-22 7 8 10 16 8 24 5-4 9-9 11-15 5 10 3 30-19 40z" fill="#6fd44a" stroke="#2f6a1f" stroke-width="3.5" stroke-linejoin="round"/><path d="M32 54V30" stroke="#2f6a1f" stroke-width="3.5" stroke-linecap="round"/></svg>`;
const SVG_LOCK = `<svg viewBox="0 0 64 64" class="ic"><rect x="12" y="28" width="40" height="30" rx="8" fill="#ffd94a" stroke="#7a4a00" stroke-width="4"/><path d="M21 28v-7a11 11 0 0122 0v7" fill="none" stroke="#7a4a00" stroke-width="5" stroke-linecap="round"/><circle cx="32" cy="42" r="4.5" fill="#7a4a00"/></svg>`;

function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

export class UI {
  constructor(actions) {
    this.actions = actions;
    this.root = document.getElementById('hud');
    this.modalRoot = document.getElementById('modal-root');
    this.toastRoot = document.getElementById('toasts');
    this.popupRoot = document.getElementById('popups');
    this.modal = null;
    this.premiumKey = null;
    this.premiumNote = '';
    this._cache = new Map();
    this._modalTimer = 0;
    this._build();
    this._cache = new Map();
    this._bindModal();
    window.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && this.modal) this.closeModal();
    });
    // never leave keyboard focus on a button after a click, so WASD / Space keep working
    window.addEventListener('click', (e) => {
      const btn = e.target && e.target.closest ? e.target.closest('button') : null;
      if (btn) setTimeout(() => btn.blur(), 0);
    });
  }

  _build() {
    this.root.innerHTML = `
      <div class="hud-topleft">
        <button class="avatar-btn" id="btn-shop" title="Open the Capybara Shop">${SVG_CAPY}</button>
        <div class="avatar-name" id="hud-name">Farmer</div>
      </div>
      <div class="hud-topcenter">
        <button class="hud-btn pink" id="btn-index"><span class="ic-wrap">${SVG_BOOK}</span><span>Index</span></button>
      </div>
      <div class="hud-topright">
        <button class="hud-btn icon-btn friends" id="btn-friends" title="Friends">${SVG_FRIENDS}</button>
        <button class="hud-btn icon-btn gear" id="btn-settings" title="Settings">${SVG_GEAR}</button>
      </div>
      <div class="hud-tutorial hidden" id="tutorial">
        <div class="tut-title">Tutorial</div>
        <div class="tut-text" id="tut-text"></div>
      </div>
      <div class="hud-left">
        <div class="perm-note">PERMANENT!</div>
        <button class="pill-btn green prem" id="btn-prem-2x">
          <span class="pill-main">2X Money</span>
          <span class="pill-sub" id="prem-2x-sub">Only $2.99</span>
        </button>
        <button class="pill-btn yellow cashpack" id="pack-100" data-pack="pack100">$100</button>
        <button class="pill-btn yellow cashpack" id="pack-5k" data-pack="pack5k">$5.00K</button>
        <button class="pill-btn yellow cashpack" id="pack-250k" data-pack="pack250k">$250.00K</button>
        <div class="hud-status">
          <div class="chip" id="chip-premium" title="Premium status"><div class="chip-ic">${SVG_LOCK}</div><div class="chip-lbl" id="chip-prem-lbl">Inactive</div></div>
          <div class="chip" id="chip-friend" title="Friend boost"><div class="chip-ic">${SVG_FRIENDS}</div><div class="chip-lbl" id="chip-friend-lbl">0%</div></div>
        </div>
        <button class="pill-btn green cash-pill" id="cash-pill"><span id="cash-amount">$10</span><span id="cash-mult">1x Cash</span></button>
      </div>
      <div class="hud-bottomcenter">
        <div class="prompt hidden" id="prompt"></div>
        <div class="ride-btns">
          <button class="pill-btn green small hidden" id="btn-stow">Stow Away Capybara</button>
          <button class="pill-btn blue small hidden" id="btn-unstow">Bring Back Capybara</button>
        </div>
        <div class="food-pill" id="food-pill"><span class="pill-ic">${SVG_FOOD}</span><span id="food-count">0</span></div>
      </div>
      <div class="hud-bottomright">
        <div class="total-pill"><span class="pill-ic">${SVG_CAPY}</span><span id="total-count">Total Capybaras: 0</span></div>
      </div>
      <div class="net-pill" id="net-pill">Connecting…</div>
      <div class="help-line">WASD move · drag to look · wheel zoom · E interact · Space jump</div>
    `;

    const $ = (id) => document.getElementById(id);
    this.$ = {
      shop: $('btn-shop'), index: $('btn-index'), friends: $('btn-friends'), settings: $('btn-settings'),
      name: $('hud-name'), tutorial: $('tutorial'), tutText: $('tut-text'),
      prem2x: $('btn-prem-2x'), prem2xSub: $('prem-2x-sub'),
      pack100: $('pack-100'), pack5k: $('pack-5k'), pack250k: $('pack-250k'),
      chipPremium: $('chip-premium'), chipPremLbl: $('chip-prem-lbl'),
      chipFriend: $('chip-friend'), chipFriendLbl: $('chip-friend-lbl'),
      cashPill: $('cash-pill'), cashAmount: $('cash-amount'), cashMult: $('cash-mult'),
      prompt: $('prompt'), stow: $('btn-stow'), unstow: $('btn-unstow'),
      foodCount: $('food-count'), foodPill: $('food-pill'), totalCount: $('total-count'),
      netPill: $('net-pill'),
    };

    this.$.shop.addEventListener('click', () => this.openModal('shop'));
    this.$.index.addEventListener('click', () => this.openModal('index'));
    this.$.friends.addEventListener('click', () => this.openModal('friends'));
    this.$.settings.addEventListener('click', () => this.openModal('settings'));
    this.$.prem2x.addEventListener('click', () => this.openPremium('doubleMoney'));
    for (const [id, pack] of [['pack100', 'pack100'], ['pack5k', 'pack5k'], ['pack250k', 'pack250k']]) {
      this.$[id].addEventListener('click', () => this.openPremium('pack:' + pack));
    }
    this.$.chipPremium.addEventListener('click', () => this.openPremium(null));
    this.$.chipFriend.addEventListener('click', () => this.openModal('friends'));
    this.$.stow.addEventListener('click', () => this.actions.stow());
    this.$.unstow.addEventListener('click', () => this.actions.unstow());
  }

  _bindModal() {
    this.modalRoot.addEventListener('click', (e) => {
      if (e.target === this.modalRoot) { this.closeModal(); return; }
      const btn = e.target.closest('[data-act]');
      if (!btn) return;
      const act = btn.dataset.act;
      const key = btn.dataset.key;
      const id = btn.dataset.id;
      switch (act) {
        case 'close': this.closeModal(); break;
        case 'devUnlock': this.actions.devUnlock(key); break;
        case 'pack': this.actions.pack(id, true); break;
        case 'buyTier': this.actions.upgradeTier(); break;
        case 'buy': this.actions.buy(Number(btn.dataset.count || 1)); break;
        case 'reset': this.actions.reset(); break;
        case 'toggleAudio': this.actions.toggleAudio(); break;
        case 'copyInvite': this.actions.copyInvite(); break;
        case 'openShop': this.openModal('shop'); break;
        case 'openPremium': this.openPremium(key || null); break;
        case 'openFriends': this.openModal('friends'); break;
        default: break;
      }
    });
    this.modalRoot.addEventListener('submit', (e) => {
      e.preventDefault();
      const form = e.target;
      if (form.id === 'rename-form') {
        const input = form.querySelector('input');
        this.actions.rename(input.value);
      }
    });
  }

  // -------------------------------------------------------------------------
  // Small feedback helpers
  // -------------------------------------------------------------------------
  toast(msg, kind = '') {
    const el = document.createElement('div');
    el.className = 'toast ' + kind;
    el.textContent = msg;
    this.toastRoot.appendChild(el);
    setTimeout(() => {
      el.classList.add('out');
      setTimeout(() => el.remove(), 350);
    }, 2400);
    while (this.toastRoot.children.length > 5) this.toastRoot.firstChild.remove();
  }

  popup(text, x, y, cls = '') {
    if (!Number.isFinite(x) || !Number.isFinite(y)) return;
    const el = document.createElement('div');
    el.className = 'popup ' + cls;
    el.textContent = text;
    el.style.left = x.toFixed(0) + 'px';
    el.style.top = y.toFixed(0) + 'px';
    this.popupRoot.appendChild(el);
    setTimeout(() => el.remove(), 950);
  }

  set(key, el, prop, value) {
    if (this._cache.get(key) === value) return;
    this._cache.set(key, value);
    if (prop === 'html') el.innerHTML = value;
    else if (prop === 'text') el.textContent = value;
    else if (prop === 'class') el.className = value;
  }

  // -------------------------------------------------------------------------
  // Per-frame HUD update
  // -------------------------------------------------------------------------
  update(state, ctx) {
    const $ = this.$;
    this.set('money', $.cashAmount, 'text', fmtMoney(state.money));
    this.set('cashMult', $.cashMult, 'text', `${state.prem.doubleMoney ? 2 : 1}x Cash`);
    this.set('food', $.foodCount, 'text', String(state.carried.length));
    $.foodPill.classList.toggle('pulse', state.carried.length > 0);
    const total = state.owned.length;
    this.set('total', $.totalCount, 'text', `Total Capybaras: ${total}`);
    this.set('name', $.name, 'text', state.name);
    this.set('prem2xSub', $.prem2xSub, 'text', state.prem.doubleMoney ? 'Owned ✓' : `Only ${PREMIUM.doubleMoney.price}`);
    const anyPrem = state.prem.doubleMoney || state.prem.autoCollect || state.prem.autoLoot;
    this.set('chipPrem', $.chipPremLbl, 'text', anyPrem ? 'Active' : 'Inactive');
    const boostPct = Math.round((ctx.boost - 1) * 100);
    this.set('chipFriend', $.chipFriendLbl, 'text', `${boostPct}%`);
    $.chipFriend.title = boostPct > 0
      ? `Friend boost +${boostPct}% — keep a friend on your farm or visit theirs`
      : 'No friends boosting your farm yet — visit a friend over the bridge';

    // Tutorial banner
    if (ctx.tutorial) {
      this.set('tut', $.tutText, 'html', `${esc(ctx.tutorial.title)}${ctx.tutorial.progress || ''}<div class="tut-sub">${esc(ctx.tutorial.text)}</div>`);
      if ($.tutorial.classList.contains('hidden')) $.tutorial.classList.remove('hidden');
    } else if (!$.tutorial.classList.contains('hidden')) {
      $.tutorial.classList.add('hidden');
    }

    // Interaction prompt
    if (ctx.prompt) {
      this.set('prompt', $.prompt, 'html', `<span class="key">${esc(ctx.prompt.key || 'E')}</span><span>${esc(ctx.prompt.label)}</span>`);
      if ($.prompt.classList.contains('hidden')) $.prompt.classList.remove('hidden');
    } else if (!$.prompt.classList.contains('hidden')) {
      $.prompt.classList.add('hidden');
    }

    // Riding / stow buttons
    $.stow.classList.toggle('hidden', !ctx.riding);
    $.unstow.classList.toggle('hidden', ctx.riding || state.stowed.length === 0);
    if (state.stowed.length && !ctx.riding) {
      this.set('unstow', $.unstow, 'text', `Bring Back Capybara (${state.stowed.length})`);
    }

    // Connection pill
    if (ctx.netConnected) {
      const others = Math.max(0, (ctx.online || 0) - 1);
      this.set('net', $.netPill, 'text', others > 0 ? `Online · ${others} friend${others === 1 ? '' : 's'}` : 'Online · nobody else yet');
      $.netPill.classList.toggle('off', false);
    } else {
      this.set('net', $.netPill, 'text', 'Offline — multiplayer reconnecting…');
      $.netPill.classList.toggle('off', true);
    }

    // Refresh open modals (throttled) so prices / counts stay live
    if (this.modal) {
      this._modalTimer += ctx.dt || 0;
      const typing = this.modal === 'settings' && document.activeElement && document.activeElement.tagName === 'INPUT';
      if (this._modalTimer > 0.4 && !typing) {
        this._modalTimer = 0;
        this._renderModal(ctx);
      }
    }
  }

  // -------------------------------------------------------------------------
  // Modals
  // -------------------------------------------------------------------------
  openModal(name) {
    this.modal = name;
    this._modalTimer = 0;
    this._renderModal({});
  }

  openPremium(key) {
    this.modal = 'premium';
    this.premiumKey = key;
    this._modalTimer = 0;
    this._renderModal({});
  }

  closeModal() {
    this.modal = null;
    this.modalRoot.innerHTML = '';
    this.modalRoot.classList.add('hidden');
  }

  _renderModal(ctx) {
    const s = this.actions.getState();
    if (!this.modal || !s) return;
    let html = '';
    if (this.modal === 'shop') html = this._shopHtml(s);
    else if (this.modal === 'index') html = this._indexHtml(s, ctx);
    else if (this.modal === 'friends') html = this._friendsHtml(s, ctx);
    else if (this.modal === 'settings') html = this._settingsHtml(s, ctx);
    else if (this.modal === 'premium') html = this._premiumHtml(s);
    this.modalRoot.innerHTML = `<div class="modal">${html}</div>`;
    this.modalRoot.classList.remove('hidden');
  }

  _head(title, cls = 'pink') {
    return `<div class="modal-head ${cls}"><h2>${title}</h2><button class="modal-x" data-act="close" title="Close">✕</button></div>`;
  }

  _shopHtml(s) {
    const tier = tierDef(s.buyTier);
    const next = store_nextTier(s);
    const bought = s.stats.bought;
    const counts = [1, 5, 25, 100];
    const rows = TIERS.map((t) => {
      const owned = s.owned.filter(c => c.tier === t.tier).length;
      const unlocked = t.tier <= s.buyTier;
      const canUnlock = bought >= TIER_UNLOCK[t.tier - 1];
      return `
        <div class="tier-row ${unlocked ? 'unlocked' : canUnlock ? 'ready' : 'locked'}">
          <div class="tier-badge" style="background:#${t.color.toString(16).padStart(6, '0')}">${SVG_CAPY}</div>
          <div class="tier-info">
            <div class="tier-name">Tier ${t.tier} · ${esc(t.name)}</div>
            <div class="tier-sub">${esc(t.food)} · $${t.value} each · 1 every ${t.interval}s</div>
          </div>
          <div class="tier-right">
            <div class="tier-owned">${owned} owned</div>
            <div class="tier-price">${unlocked ? `${fmtMoney(t.price)} to buy` : canUnlock ? 'Ready to unlock at the Upgrade pad' : `Buy ${TIER_UNLOCK[t.tier - 1]} in total to unlock`}</div>
          </div>
        </div>`;
    }).join('');

    return `${this._head('Capybara Shop')}
      <div class="modal-body">
        <div class="shop-buybox">
          <div class="shop-now">
            <div class="shop-now-title">Now buying: <b>Tier ${s.buyTier} · ${esc(tier.name)}</b></div>
            <div class="shop-sub">Produces <b>${esc(tier.food)}</b> worth $${tier.value} · one every ${tier.interval}s</div>
            <div class="shop-now-price">Your money: <b>${fmtMoney(s.money)}</b></div>
          </div>
          <div class="buy-row">
            ${counts.map(c => {
              const price = tier.price * c;
              const full = s.owned.length + c > MAX_CAPYS;
              return `<button class="pill-btn yellow buy-btn" data-act="buy" data-count="${c}" ${full ? 'disabled' : ''}>
                Buy ${c}<span class="buy-price">$${price >= 1000 ? fmtMoney(price).slice(1) : price}</span>
              </button>`;
            }).join('')}
          </div>
          <button class="pill-btn blue wide" data-act="buyTier">
            ${next ? `Upgrade Buy Tier → ${esc(tierDef(next).name)} (${bought} / ${TIER_UNLOCK[next - 1]} bought)` : 'Buy Tier: MAX'}
          </button>
        </div>
        <div class="tier-list">${rows}</div>
        <div class="shop-foot">Tier 1 starts at $7. Merging two Capybaras of the same tier makes the next tier for free — step on the Merge pad. Sales are paid through the barn's sell queue, so selling takes time — upgrade the sell rate at the Selling board.</div>
      </div>`;
  }

  _indexHtml(s, ctx) {
    const counts = {};
    for (const c of s.owned) counts[c.tier] = (counts[c.tier] || 0) + 1;
    for (const t of s.stowed) counts[t] = (counts[t] || 0) + 1;
    const cards = TIERS.map((t) => {
      const n = counts[t.tier] || 0;
      const discovered = n > 0;
      return `<div class="idx-card ${discovered ? '' : 'locked'}">
        <div class="idx-ic" style="background:#${t.color.toString(16).padStart(6, '0')}">${discovered ? SVG_CAPY : '?'}</div>
        <div class="idx-name">Tier ${t.tier}</div>
        <div class="idx-food">${discovered ? esc(t.food) : '???'}</div>
        <div class="idx-count">${discovered ? `${n}× · $${t.value}` : 'Not discovered'}</div>
      </div>`;
    }).join('');
    const lb = (ctx.leaderboard || []).map((p, i) =>
      `<div class="lb-row"><span class="lb-rank">#${i + 1}</span><span class="lb-name">${esc(p.name)}</span><span class="lb-val">${p.total} capybaras · ${fmtMoney(p.money)}</span></div>`).join('')
      || '<div class="lb-empty">No farms on the leaderboard yet — play a session to appear here.</div>';
    return `${this._head('Capybara Index')}
      <div class="modal-body">
        <div class="idx-stats">
          <div><b>${ownedCount(s)}</b><span>Capybaras</span></div>
          <div><b>${Math.floor(s.stats.soldFood)}</b><span>Food sold</span></div>
          <div><b>${fmtMoney(s.stats.earned)}</b><span>Total earned</span></div>
          <div><b>${s.stats.merged}</b><span>Merges</span></div>
        </div>
        <div class="idx-grid">${cards}</div>
        <div class="section-title">Top Farms</div>
        <div class="lb-list">${lb}</div>
        <div class="modal-foot-row">
          <button class="pill-btn pink" data-act="openShop">Open Capybara Shop</button>
          <button class="pill-btn blue" data-act="openFriends">Friends</button>
        </div>
      </div>`;
  }

  _friendsHtml(s, ctx) {
    const list = ctx.friends || [];
    const rows = list.length
      ? list.map(f => `<div class="friend-row">
          <div class="friend-ic" style="background:#${[0x3b82f6, 0xef4444, 0x22c55e, 0xf59e0b, 0xa855f7, 0xec4899, 0x14b8a6, 0xf97316][f.color % 8].toString(16).padStart(6, '0')}">${SVG_CAPY}</div>
          <div class="friend-info"><b>${esc(f.name)}</b><span>${esc(f.status)}</span></div>
          <div class="friend-total">${f.total} capybaras</div>
        </div>`).join('')
      : `<div class="lb-empty">No friends online right now. Open this game in a second browser tab (or send the invite link) and you will show up in each other's friends list.</div>`;
    return `${this._head('Friends', 'blue')}
      <div class="modal-body">
        <div class="friends-you">
          <div class="friends-you-row"><span>Your farmer</span><b>${esc(s.name)}</b></div>
          <button class="pill-btn blue small" data-act="copyInvite">Copy invite link</button>
        </div>
        <div class="friend-boost-note">Friend Boost: while a friend is visiting <b>your</b> farm, or while you are visiting <b>theirs</b>, you earn
          <b>+${Math.round(FRIEND_BOOST * 100)}%</b> cash (up to +100%). Walk over the north bridge to the Central Island and across to a friend's farm to visit.</div>
        <div class="section-title">Online now (${list.length})</div>
        <div class="friend-list">${rows}</div>
      </div>`;
  }

  _settingsHtml(s, ctx) {
    const audio = ctx.audio ? 'Sound: ON' : 'Sound: OFF';
    return `${this._head('Settings', 'purple')}
      <div class="modal-body">
        <form id="rename-form" class="rename-form" autocomplete="off">
          <label>Farmer name</label>
          <div class="rename-row">
            <input type="text" maxlength="16" value="${esc(s.name)}" placeholder="Your name" />
            <button class="pill-btn green small" type="submit">Save</button>
          </div>
        </form>
        <div class="settings-grid">
          <div class="set-row"><span>Renderer</span><b>${ctx.isWebGPU ? 'WebGPU' : 'WebGL 2 fallback'}</b></div>
          <div class="set-row"><span>Multiplayer</span><b>${ctx.netConnected ? 'Connected' : 'Reconnecting…'}</b></div>
          <div class="set-row"><span>Friends online</span><b>${ctx.friends ? ctx.friends.length : 0}</b></div>
          <div class="set-row"><span>Sell rate</span><b>$${SELL_UPGRADES[s.sellLevel].rate} per second</b></div>
          <div class="set-row"><span>Riding income</span><b>$2 per second</b></div>
        </div>
        <div class="section-title">Controls</div>
        <div class="controls-list">
          <div><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd> move</div>
          <div><kbd>Drag</kbd> look around · <kbd>Wheel</kbd> zoom</div>
          <div><kbd>E</kbd> interact · buy · collect · sell · ride</div>
          <div><kbd>Space</kbd> jump</div>
        </div>
        <div class="modal-foot-row">
          <button class="pill-btn blue" data-act="toggleAudio">${audio}</button>
          <button class="pill-btn red" data-act="reset">Reset progress</button>
        </div>
        <div class="shop-foot">Progress is saved automatically in this browser under your farmer name.</div>
      </div>`;
  }

  _premiumHtml(s) {
    const items = Object.entries(PREMIUM).map(([key, p]) => {
      const owned = !!s.prem[key];
      return `<div class="prem-row ${owned ? 'owned' : ''}">
        <div class="prem-ic">${owned ? SVG_CAPY : SVG_LOCK}</div>
        <div class="prem-info">
          <div class="prem-name">${esc(p.label)} <span class="prem-price">${esc(p.price)}</span></div>
          <div class="prem-desc">${esc(p.desc)}</div>
        </div>
        ${owned
          ? '<div class="prem-owned">OWNED ✓</div>'
          : `<button class="pill-btn green small" data-act="devUnlock" data-key="${key}">Dev unlock (free)</button>`}
      </div>`;
    }).join('');
    const packs = CASH_PACKS.map(p => `<button class="pill-btn yellow small" data-act="pack" data-id="${p.id}">${esc(p.label)} <span class="pack-price">${esc(p.price)}</span></button>`).join('');
    return `${this._head('Premium', 'purple')}
      <div class="modal-body">
        <div class="prem-note">Real payments are not connected yet. Every premium button below has a clearly marked
          <b>Dev unlock</b> so you can test it locally — hook this modal up to a payment provider to go live.</div>
        <div class="prem-list">${items}</div>
        <div class="section-title">Cash packs (dev claim)</div>
        <div class="pack-row">${packs}</div>
        <div class="shop-foot">Auto Collect fills your bag from the conveyor pile. Auto Loot sells straight from the pile. 2X Money doubles selling, the barn and riding income.</div>
      </div>`;
  }
}

function ownedCount(s) { return s.owned.length + s.stowed.length; }
function store_nextTier(s) { return s.buyTier < TIERS.length ? s.buyTier + 1 : null; }
