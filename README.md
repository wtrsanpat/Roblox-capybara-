# My Capybara Farm

A fully playable, low-poly 3D farming game for the browser — a complete rebuild of the
original horse-farm concept, re-themed around **capybaras**. Built with Three.js and its
**WebGPU renderer** (with an automatic WebGL 2 fallback), served locally with Vite and a
WebSocket multiplayer server. All models, textures and sounds are procedural — nothing to
download or license.

> This is a standalone web project: no Roblox Studio, Lua or Robux anywhere. The older
> Roblox research notes live in the separate `Roblox-Game-Dev-Guide` repository.
> For everything — mechanics, editing, deploying, troubleshooting — see
> [GAME_GUIDE.md](GAME_GUIDE.md).

## Download & run on your Mac (or any computer)

You need **[Node.js 20 or newer](https://nodejs.org)** and [Git](https://git-scm.com/).
This repository is **private**: ask the owner to add you as a collaborator, or **Fork** it on
GitHub (public forks are allowed from private repos) and clone your fork instead.

```bash
git clone https://github.com/wtrsanpat/Roblox-capybara-.git
cd Roblox-capybara-
npm install                     # installs three, vite and ws
npm run dev                     # http://localhost:5173 — Vite dev server + WebSocket multiplayer
```

Now open **<http://localhost:5173>** in **Chrome or Edge** (WebGPU) or Safari (WebGL 2
fallback). The terminal prints `My Capybara Farm running at http://localhost:5173`. Press
`Ctrl+C` to stop; use `PORT=8080 npm run dev` for another port.

Edit anything in `src/` and refresh the browser; data like prices, values and timings lives in
[`src/config.js`](src/config.js). See [GAME_GUIDE.md](GAME_GUIDE.md#5-editing-the-game) for
what to change where.

### Build & preview

```bash
npm run build         # builds dist/
npm run preview       # serves dist/ + WebSocket on http://localhost:5173
```

### Play with friends

Open a **second tab** on the same URL (each tab gets its own farmer, or add `?name=Buddy` to
name yourself). Everyone in the room appears in your Friends list, gets a platform deck around
the Central Island, and boosts your cash when you visit each other. Friends on the same Wi-Fi can
open `http://<your-Mac's-IP>:5173` (e.g. `http://192.168.1.23:5173`).

## Controls

| Input | Action |
|---|---|
| `W A S D` / arrows | Move (camera-relative) |
| Drag mouse | Orbit the camera |
| Mouse wheel | Zoom |
| `E` | Interact (buy, collect, sell, upgrade, ride, dismount) |
| `Space` | Jump (on foot) |

## The gameplay loop

1. You start with **$10** in a field with an empty farm, a conveyor belt and a barn.
2. Walk to a **Buy Capybara** pad and press `E` — a Tier 1 Capybara costs **$7**.
3. Each capybara produces **Capybara food** every few seconds (capybaras eat grasses and
   aquatic vegetation, so the food tiers are *Fresh Grass, Water Lily, Reeds, Sedge Bundle,
   Golden Grass, Lotus Bloom, Royal Reed, Mythic Bloom*). Food hops from the capybara onto the
   conveyor, rides the feeder belt to the central belt, and slides into the **collection pile**.
4. Walk to the pile and press `E` to collect food into your bag.
5. Walk to the **barn** and press `E`: your bag joins the **sell queue**. It converts to
   cash at your sell rate (**$1 per second** at the start) — each `$1` of food value takes
   one second to sell. Press `E` again to **Collect Cash** once it has converted. There is no
   free passive income: money only comes from food you made and sold.
6. Buy more capybaras (Buy 1 / 5 / 25 / 100 pads), unlock higher buy tiers at the **Upgrade
   Buy Tier** pad (lifetime capybaras bought unlocks the next tier), and **merge** two
   capybaras of the same tier into the next tier on the **Merge!** pad (a stone ring with a
   capybara face).
7. **Ride** any capybara with `E` — riding adds **+$2 per second to the sell rate** while
   you are on it, and the **Stow Away Capybara** button puts it away (it stops producing);
   **Bring Back Capybara** returns it.
8. The **Selling Capybara Food** board shows the sell queue, your sell rate (starts at $1/s,
   upgradeable `+1/s`, `+2/s`, `+4/s`, …), the riding bonus, cash already sold and the next
   upgrade.
9. Higher tiers have unique models/accessories (lily pad hat, reed crown, flower, golden crown,
   lotus, royal crown, mythic halo), bigger size, slower production, far higher prices and
   much better value.

### Capybara tiers

| Tier | Name | Food | Value | Every | Price | Unlock (total bought) |
|---|---|---|---|---|---|---|
| 1 | Capybara | Fresh Grass | $1 | 5.0s | $7 | start |
| 2 | Meadow Capybara | Water Lily | $4 | 5.5s | $40 | 3 |
| 3 | River Capybara | Reeds | $16 | 6.0s | $240 | 10 |
| 4 | Marsh Capybara | Sedge Bundle | $70 | 6.5s | $1,400 | 25 |
| 5 | Golden Capybara | Golden Grass | $300 | 7.0s | $8,000 | 60 |
| 6 | Lily Capybara | Lotus Bloom | $1,300 | 7.5s | $48,000 | 150 |
| 7 | Royal Capybara | Royal Reed | $5,500 | 8.0s | $280,000 | 350 |
| 8 | Mythic Capybara | Mythic Bloom | $24,000 | 9.0s | $1,600,000 | 800 |

Every tier pays back its price over time (Tier 1 after ~35 s, Tier 8 after ~10 minutes), and
sell-rate upgrades double the queue speed at $60, $500, $4,000, $30,000, $200,000 and
$1,500,000. Merging two capybaras is worth far more than selling their food separately.

The farm holds **120 capybaras** (three rows of 40 along the back terrace).

### Premium (no Robux)

Premium features are clearly marked and testable through a **“Dev unlock (free)”** button in
the Premium modal — real payments are **not connected yet**; the modal is the single place to
plug in a payment provider later.

- **2X Money** — doubles the value of every deposit into the sell queue (and Auto Loot sales).
- **Auto Collect** — fills your bag from the conveyor pile automatically.
- **Auto Loot** — sells food straight from the pile automatically.
- Cash packs ($100 / $5.00K / $250.00K) are dev claims for now.

### Friends & visiting

- The server keeps one shared room and broadcasts presence ~8×/second.
- Each friend gets one of the three decks around the **Central Island** (east / west / north),
  connected by wooden bridges you walk across. You can walk over the farm bridge to the island
  and onto their deck to see their capybaras and avatar.
- **Friend Boost**: +25% cash while a friend is visiting your farm, or while you are standing
  on a friend's farm (up to +100%). It multiplies every deposit into the sell queue and Auto Loot sales.
- The **Friends** modal lists who is online and what they are doing, and gives you an invite link.

### Tutorial

A pink **Tutorial** banner and a path of green chevrons guide the first session:
buy your first capybara → collect 3 food → sell food at the barn → collect cash from the barn
→ buy a second capybara → merge two capybaras → ride a capybara.

## Saving

Progress saves automatically to `localStorage` (key `mcf_save_v1_<farmer name>`) every 3
seconds, when leaving the page, and on every action. Your name (and therefore your save) is per
tab: use **Settings** to rename, or open `?name=YourName`. Shared leaderboard profiles are
stored by the server in `server/data/players.json` and served at `/api/leaderboard`.

## Project layout

```
index.html               page shell (canvas, HUD, labels, modal roots)
src/main.js              entry: picks WebGPU or WebGL 2 before loading any game module
src/three.js             runtime loader for `three/webgpu` / `three`
src/renderer.js           renderer + scene, camera, lights, sky
src/game.js               boot, game loop, HUD wiring, tutorial arrows, interactions, economy ticks
src/config.js             tiers, layout, prices, upgrades, premium, tutorial steps
src/store.js              player state, save/load, economy + merge/stow actions
src/models.js             procedural low-poly models (capybaras, avatar, food, barn, trees, pads…)
src/world.js              farm, belt, pond swimmers, fences, island, bridges, clouds, rainbow
src/farm.js               capybara instances, food conveyor, collection pile, merge pad, particles
src/player.js             WASD movement, camera, jump, walkable checks
src/remote.js             remote players, their farms, presence rendering
src/network.js            WebSocket client
src/labels.js             DOM world labels
src/ui.js                 HUD, modals (Shop, Index, Friends, Settings, Premium), toasts, popups
src/audio.js              tiny WebAudio sound effects
src/style.css             chunky storybook UI
server/server.mjs         Vite middleware/static server + WebSocket room + leaderboard API
```

## Notes and limits

- **WebGPU** is used automatically in Chrome/Edge (and Safari 26+). The `three/webgpu` module
  needs WebCodecs (`VideoFrame`), so the loader checks for WebGPU *and* WebGPU’s build before
  importing it; otherwise the game runs on WebGL 2. The active renderer is shown in Settings.
- All models, textures and sounds are procedural (no external asset downloads), so everything is
  self-contained and licence-clean.
- Multiplayer is server-authoritative for presence only; each client simulates its own farm.
  Deploying means hosting `server/server.mjs` (production mode serves `dist/`) on a public host
  with HTTPS/WSS.
- The tall barn could hide the camera when standing right at its door; the camera now lifts and
  stays in front of the barn instead.
