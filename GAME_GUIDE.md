# My Capybara Farm — The Game Guide

Everything about the game: what it is, how to run it on your Mac, how to play, how to edit
it, and how to put it online for friends. The short version lives in [README.md](README.md).

## 1. What is My Capybara Farm?

**My Capybara Farm** is a complete, playable, low-poly 3D farming game that runs in the
browser. It is a ground-up rebuild of a classic horse-farm game, re-themed around
**capybaras**:

- You start with **$10** on a grassy, studded low-poly farm surrounded by water.
- You buy **capybaras** on the buy pads (they cost in-game cash — no Robux, no Roblox).
- Every capybara automatically produces **capybara food** (grasses and aquatic plants, which
  is what real capybaras eat): *Fresh Grass, Water Lily, Reeds, Sedge Bundle, Golden Grass,
  Lotus Bloom, Royal Reed, Mythic Bloom*.
- Food hops onto a moving **conveyor belt**, merges onto the **central belt**, and piles up
  on the **collection pad** at the end.
- You walk to the pile, press `E` to **collect** food into your bag, carry it to the red
  **barn**, and press `E` to **sell** it into the barn's **sell queue** — which converts
  food value into cash at your **sell rate** ($1/s at the start). When the queue has
  converted, you press `E` at the barn to **Collect Cash**.
- There are **8 capybara tiers** with different models, accessories, prices, intervals, food
  values and unlock requirements, plus **merging** (two of the same tier become the next tier
  on the Capybara-face Merge pad).
- You can **ride** any capybara (`E`), earn a **+$2/s sell-rate bonus** while riding, and
  **Stow Away / Bring Back** it with the HUD button.
- **Premium features** are clearly marked and testable locally via a **Dev unlock (free)**
  button: *2X Money*, *Auto Collect*, *Auto Loot*, plus dev cash packs. Payments are not
  connected yet — the Premium modal is the single place to wire a payment provider.
- **Multiplayer**: every open tab (or browser on the same server) is another farmer. Players
  appear in the **Friends** list, get their own farm deck around the **Central Island**, and
  boost each other's cash by **+25% per visiting friend** (up to +100%). You walk across a
  bridge from your farm to the Central Island and across another bridge to visit a friend's farm.
- A **Tutorial** (pink banner + green chevrons) walks new players through the first
  session, and progress is **saved automatically** to the browser's `localStorage`.

Everything is **procedural**: the capybaras, food, trees, barn, windmill, water, clouds,
rainbow, pads and sounds are generated in code — there are no downloaded model, texture or
audio files to license.

## 2. Run it on your Mac (or any computer)

**Requirements:** [Node.js 20 or newer](https://nodejs.org) and [Git](https://git-scm.com).

This repository is currently **private**. To run it you need access (ask the owner to add you as
a collaborator), or **fork** it on GitHub and clone your fork instead.

```bash
# 1. Get the code (replace the URL with your fork if you forked it)
git clone https://github.com/wtrsanpat/Roblox-capybara-.git
cd Roblox-capybara-

# 2. Install the three dependencies (three, vite, ws)
npm install

# 3. Start the game: Vite dev server + WebSocket multiplayer on port 5173
npm run dev
```

Now open **<http://localhost:5173>** in **Chrome or Edge** (best: WebGPU) or Safari (WebGL 2
fallback). The game starts immediately — no build step is needed in dev mode.

- The terminal should print `My Capybara Farm running at http://localhost:5173`.
- Press `Ctrl+C` in the terminal to stop the server.
- To use a different port: `PORT=8080 npm run dev` → <http://localhost:8080>.
- In dev, edits to any file in `src/` appear after a browser refresh (Vite re-serves them).

### Play with a friend on the same Wi-Fi

The server listens on every network interface, so anyone on your network can open it:

1. Find your Mac's address: **System Settings → Wi-Fi → Details → IP Address** (e.g.
   `192.168.1.23`), or run `ipconfig getifaddr en0` in Terminal.
2. A friend opens `http://192.168.1.23:5173` in their browser (allow incoming connections
   if macOS asks).
3. Open a **second tab** at <http://localhost:5173/?name=Buddy> to test multiplayer on one
   Mac. Each tab is a separate farmer (each tab uses `sessionStorage` for its name, so two tabs
   on `localhost` are two players unless you pass the same `?name=`).

### Production build

```bash
npm run build          # writes the optimized site to dist/
npm run preview        # serves dist/ + WebSocket on http://localhost:5173
```

`npm run preview` sets `NODE_ENV=production`; the same server serves the built files from
`dist/` and keeps the WebSocket room and `/api/leaderboard` working. You can also run
`NODE_ENV=production node server/server.mjs` directly (or `PORT=80 ...`).

## 3. Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` or arrow keys | Walk (relative to where the camera is looking) |
| Drag the mouse | Orbit the camera around your farmer |
| Mouse wheel | Zoom in / out |
| `E` | Interact: buy, collect food, sell, collect cash, upgrade, ride, dismount |
| `Space` | Jump (on foot) |
| `Esc` | Close an open modal |
| HUD buttons | Index, Friends, Settings, 2X Money, cash packs, Stow Away / Bring Back Capybara |

On the touch/phone side, the mouse-drag look maps to dragging on a touch screen, but the game
is designed for a desktop keyboard and mouse.

## 4. How to play (the full loop)

1. **Start** with $10 at the farm's front. The Tutorial banner says *Buy your first Capybara*.
2. **Buy** — walk to an orange **Buy** pad and press `E`. Buy 1 costs $7 (Buy 5 / 25 / 100
   cost 5× / 25× / 100× the tier price and are blocked when the farm is full — the farm holds
   120 capybaras).
3. **Produce** — every few seconds a capybara drops a food item with a small hop. The food rides
   the feeder belt in front of the capybara row, joins the central belt, and slides onto the
   round **collection pad**.
4. **Collect** — walk to the collection pad (it shows the pile count) and press `E`. Everything
   in the pile goes into your bag (the bottom-centre pill).
5. **Sell** — walk to the barn pad in front of the red barn and press `E`. Your bag's value
   joins the barn's **sell queue**. The queue converts to cash at your **sell rate** — **$1 per
   second** at the start (shown on the sell board: *Sell queue: $X @ $1/s*). When cash is ready,
   the barn prompt becomes **Collect Cash $X** — press `E`.
6. **Upgrade the buy tier** — the blue pad with the capybara statue upgrades which tier the buy
   pads sell. It needs **total capybaras bought** (lifetime, so merging doesn't slow it): 3, 10,
   25, 60, 150, 350 and 800 for tiers 2–8.
7. **Merge** — with two capybaras of the same tier, walk onto the stone **Merge!** pad (the one
   with the capybara face). They merge automatically into the next tier with a particle burst
   and a toast.
8. **Upgrade the sell rate** — the **Selling Capybara Food** board in front of the barn shows
   your sell rate and the next upgrade ($60 for +1/s → 2/s, then $500, $4,000, $30,000,
   $200,000, $1,500,000). Walk up and press `E`.
9. **Ride** — walk up to a capybara and press `E`. Your farmer sits on it and you drive it with
   `WASD`; **riding adds +$2/s to the sell rate** (so the queue drains faster while you ride).
   The green **Stow Away Capybara** button puts the capybara away (it stops producing),
   the blue **Bring Back Capybara (n)** button returns it to the row.
10. **Decorate the background** — the pond behind the farm has capybaras swimming in it, and the
    Central Island is a shared hub connected by bridges.

### Tiers

| Tier | Name | Food | Value ($ each) | Every | Price | Unlock (total bought) | Accessory |
|---|---|---|---|---|---|---|---|
| 1 | Capybara | Fresh Grass | 1 | 5.0s | $7 | start | — |
| 2 | Meadow Capybara | Water Lily | 4 | 5.5s | $40 | 3 | lily pad hat |
| 3 | River Capybara | Reeds | 16 | 6.0s | $240 | 10 | reed crown |
| 4 | Marsh Capybara | Sedge Bundle | 70 | 6.5s | $1,400 | 25 | ear flower |
| 5 | Golden Capybara | Golden Grass | 300 | 7.0s | $8,000 | 60 | golden crown |
| 6 | Lily Capybara | Lotus Bloom | 1,300 | 7.5s | $48,000 | 150 | lotus hat |
| 7 | Royal Capybara | Royal Reed | 5,500 | 8.0s | $280,000 | 350 | royal crown |
| 8 | Mythic Capybara | Mythic Bloom | 24,000 | 9.0s | $1,600,000 | 800 | mythic halo |

Tips: a tier-1 capybara repays its $7 after ~35 s of selling; higher tiers repay in minutes
and multiply with tier **value**. Merging two of the same tier is always better value than
selling their food separately. The only money sources are food you sell, riding's +$2/s sell rate
bonus, and the Auto Loot premium — there is **no free idle income**, so nothing is "too easy".

### Daily-style progression in one session

Buy 1 → collect 3 food (Tutorial) → sell → collect cash → buy a second capybara → merge on
the Merge pad → ride a capybara. After that it's free play: build up a farm, climb tiers, upgrade
sell rate, and visit friends on the Central Island.

### Saving and your name

Your name is your save file: `localStorage` key `mcf_save_v1_<name>`, written every 3 seconds,
on page hide, and on every action. Open a tab with `?name=YourName` to set it, or rename in
**Settings** (this moves you to a new save under the new name — the old save is deleted). The
shared leaderboard is stored on the server: `server/data/players.json` and `GET /api/leaderboard`.

## 5. Editing the game

Open `src/` in your favourite editor (VS Code, Zed, …). Most balancing is data in
[`src/config.js`](src/config.js):

| I want to change… | Where |
|---|---|
| Starting money | `freshState()` in `src/store.js` (`money: 10`) |
| Tier names, food names, values, intervals, prices, colors | `TIERS` in `src/config.js` |
| Unlock requirements | `TIER_UNLOCK` in `src/config.js` |
| Sell-rate upgrades (rate + cost) | `SELL_UPGRADES` in `src/config.js` |
| Riding bonus | `RIDE_INCOME` in `src/config.js` |
| Friend boost | `FRIEND_BOOST`, `FRIEND_BOOST_MAX` |
| Wobble on the row / belt positions / pads positions | `SLOT_X0`, `SLOT_DX`, `ROW_A`, `ROW_B`, `ROW_C`, `BELT`, `PILE`, `POS` in `src/config.js` |
| Bridges, island, neighbour deck size | `WORLD` in `src/config.js` |
| Premium prices / text | `PREMIUM` and `CASH_PACKS` in `src/config.js` |
| Tutorial steps and targets | `TUTORIAL` in `src/config.js` (each step has `target(s)` and `done(s)`) |
| Capybara models, foods, props, avatar | `src/models.js` (`createCapybara`, `foodGeometry`, `createAvatar`, …) |
| World layout / visuals | `src/world.js` |
| HUD, modals, button text | `src/ui.js` and `src/style.css` |
| Multiplayer sync rate and server | `setInterval` / message handlers in `server/server.mjs` and `src/network.js` |

**Examples**

- *Cheaper first capybara*: set `TIERS[0].price = 5` — the pad label, shop, and buy
  logic all read from this table, nothing else needs changing.
- *Slower production*: raise `interval` in `TIERS`, e.g. Tier 1 `interval: 8.0`.
- *Faster sell queue*: raise the first `rate` in `SELL_UPGRADES`.
- *Add or remove capybara row*: `SLOTS_PER_ROW` / `MAX_CAPYS` and the terrace in
  `WORLD` / `TERRACE`.
- *New food look*: add a branch for the tier in `foodGeometry()` in `src/models.js`.
- *Add a tutorial step*: append an entry to `TUTORIAL` with `title`, `text`,
  `target: (s) => [x, y, z]` and `done: (s) => bool`.

After editing, run `npm run dev` (or refresh the dev tab) to try it; `npx vite build` should
pass before you commit. New code should follow the style of the existing modules (ES modules,
plain functions, JSDoc-free comments, no build-time dependencies added without npm install).

## 6. Project structure

```
index.html                 page shell: canvas container, HUD, labels, modal root, loading overlay
src/main.js                entry: detects WebGPU/WebCodecs, loads three + the game module
src/three.js               runtime loader: `three/webgpu` when supported, else `three` (WebGL 2)
src/game.js                boot(), game loop, interaction detection, tutorial arrows, economy ticks
src/renderer.js             renderer/scene/camera/sky/sun lights, resize
src/config.js               ALL game data: tiers, positions, economy, premium, tutorial, formatting
src/store.js                state, save/load, buy/merge/stow/ride/sell actions, tutorial advance
src/models.js               procedural low-poly geometries and materials: capybaras, food, props…
src/world.js                farm platform, terrace, belt, pond swimmers, fences, island, bridges…
src/farm.js                 capybara instances, conveyor items, pile visual, merge pad, particles
src/player.js                WASD walk, camera orbit, jump, collision against isWalkable()
src/remote.js                remote players: platforms, remote farms, avatars, labels, visitors
src/network.js               WebSocket client with reconnect
src/labels.js                DOM labels pinned to 3D points (projected each frame)
src/ui.js                    HUD, Shop / Index / Friends / Settings / Premium modals, toasts
src/audio.js                 tiny WebAudio synth (buy, coin, merge, mount, unlock…)
src/style.css                chunky storybook UI, pads labels, labels, modals
server/server.mjs            Vite middleware (dev) / static dist (prod) + WS room + leaderboard API
server/data/players.json     leaderboard profiles (created at runtime, git-ignored)
```

**Data flow:** `main.js` → `game.js` boots the renderer/world/farm/player/remote/ui/net →
each frame: `player.update` → `farm.update` (production, belt, pile, merge) → `remote.update` →
`labels.update` → `ui.update` → `renderer.render`. `store` is the single source of truth;
UI and 3D read from it, and only `store` methods change it (the farm only mutates the pile
array directly, then marks the store dirty).

**Renderer selection:** `src/main.js` waits for `initThree()` in `src/three.js`. It tries
`three/webgpu` only if `navigator.gpu` **and** `VideoFrame` (WebCodecs) exist **and** an
adapter is returned; otherwise it imports the standard `three` WebGL 2 build. This is why the game
still boots in Safari 17 (WebGL 2) while Chrome/Edge get WebGPU. Settings shows the active
renderer and the reason.

**Multiplayer model:** the server runs one room (`/ws`). Clients send `hello` then `state` at
8 Hz (name, color, money, capybara tiers, position local to the area, heading, moving,
visiting). The server broadcasts the roster at 8 Hz, prunes players that stop sending state for
25 s, persists top profiles to `server/data/players.json`, and serves `GET /api/leaderboard`.
Remote farms are rendered deterministically from the roster: each remote player (in id order) gets
the first free neighbour deck (east, west, north); you can walk across the bridges to it, and
+25% friend boost applies while a friend is visiting you or you are on their deck. The server is
presence-only; each client simulates its own farm.

## 7. Put it online (deploy)

The whole game is one Node process: `server/server.mjs`. For production:

```bash
npm install
npm run build
NODE_ENV=production PORT=8080 node server/server.mjs
```

- Serve it **over HTTPS** (e.g. behind Caddy/Nginx or a host that terminates TLS) so the browser
  allows `wss://` WebSockets. The client picks `ws://` or `wss://` automatically from the page
  URL, and connects to `/ws` on the same host.
- Any static host can serve `dist/`, but multiplayer needs the WebSocket server (`/ws`) and
  `/api/leaderboard`; a static-only host must proxy `/ws` to `server.mjs` and host `/api/leaderboard`.
- `server/data/players.json` is the only stateful file — put it on a persistent disk if you host
  in a container. There is no database yet (fine for small groups; replace `profiles` with a real
  DB for bigger deployments).
- The game is stateless on the client except `localStorage`, so a CDN or cache is fine for `dist/`
  assets (`index.json`, `assets/*`).

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| Blank blue screen, HUD visible, no 3D | Check the browser console. A browser without WebGPU and WebCodecs falls back to WebGL 2; if you see `VideoFrame` errors, make sure you're on this latest version (the loader in `src/three.js` guards it). |
| Page says "Could not start" | Look at the console / terminal (`.mjs` prints the error). Run `npm install` again if `three` or `ws` are missing. |
| Port 5173 already in use | Stop the old server (`Ctrl+C`), or `PORT=8080 npm run dev`. |
| "Offline — multiplayer reconnecting…" | The server isn't running or `/ws` is blocked (proxy/firewall). On localhost check the terminal; on a network check the Wi-Fi IP and port. |
| Friends list shows a ghost player | Players time out after 25 s without state messages; a background tab throttles timers — keep the game tab visible, or reload it. |
| No sound | Browsers only start audio after a click/keypress — click a button or press `E` once. Toggle sound in Settings. |
| Want a fresh farm | **Settings → Reset progress** (or clear `localStorage` key `mcf_save_v1_<name>`). |
| WebGPU looks wrong / driver bugs | Settings shows "WebGL 2 fallback" in Safari or on unsupported GPUs; in Chrome check `chrome://gpu`. The fallback is supported and tested. |
| Editor/IDE can't resolve `three/webgpu` | It's resolved at runtime by `src/three.js`; editors may not know the bare name in other files — that's expected. |

## 9. Contributing

1. Fork the repo (or use a branch if you have write access), clone your fork, `npm install`,
   `npm run dev`.
2. Edit, test in the browser (`Chrome` + a second tab `?name=Buddy` for multiplayer), and run
   `npx vite build` before committing.
3. Commit only game sources — `node_modules/`, `dist/`, `.npm-cache/`, `server/data/` and your
   local saves are git-ignored.
4. Open a pull request describing what changed (mechanics numbers, new tier, UI polish, etc.),
   with a screenshot or the numbers you tested.

Ideas welcome: new capybara tiers/accessories, more food models, a proper "finish now" premium
for the sell queue, daily quests, capybara emotes/skins, a real database + accounts for the
leaderboard, and additional maps connected to the Central Island.

## 10. Limits & notes

- **All assets are procedural** (Three.js geometry + vertex colours, canvas textures, WebAudio
  tones). Nothing was taken from the referenced asset sites; add external models only if their
  licence allows redistribution and you credit the author.
- **Payments are not connected.** Premium and cash packs are dev-unlocked inside the Premium
  modal; wire Stripe / Paddle / Lemon Squeezy there when you're ready to charge.
- **Multiplayer is a single-room presence server** with in-memory profiles. It is fine for small
  groups on one server; it is not a trusted/competitive backend (clients report their own money).
- **Inspect/visuals:** rendering is WebGPU-first with a WebGL 2 fallback; the camera is
  third-person orbit and avoids the barn building; water is a displaced low-poly plane and jets.
- **Licence:** this repository is private at the time of writing; no licence is included yet —
  ask the owner before reusing the code elsewhere.
