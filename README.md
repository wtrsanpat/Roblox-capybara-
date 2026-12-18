# My Capybara Farm — Roblox remake

A Roblox remake of the browser game *My Capybara Farm* (Three.js + WebGPU), built
in the Roblox Studio place **Cappy Bar Game.** (place id `83297960232898`). The
original browser game is in this repository's earlier commits.

Everything from the browser game is here — the 8 capybara tiers and their food,
the conveyor belts, the collection pile, the barn sell queue, merging, riding,
the Central Island bridge, Premium dev unlocks and the tutorial — but the farm is
the compact "smallest end" version: **30 capybaras (3 rows of 10)** on a 68 × 60
stud farm, and every pad buys, sells, collects, merges or upgrades **straight
away when you step on it** (there is no `E` key any more).

The 3D models are low-poly meshes generated with **Roblox Cube 3D** on this Mac
(`~/cube3d`) and uploaded to the place with Open Cloud.

## Play it

1. Open Roblox Studio with the place open and press **Play** (F5). The world,
   scripts and remotes are built by `Main` when the server starts.
2. Walk with **W A S D**, jump with **Space**.
3. **Step onto any pad** — it acts immediately:
   - Orange pads **buy** 1 / 5 / 10 / 25 capybaras (hold still to keep buying).
   - The **collection pile** empties your food into your bag.
   - The **barn pad** sells your bag into the sell queue; stand there while it
     sells and the cash is collected for you.
   - The **Merge!** pad merges two capybaras of the same tier into the next tier.
   - The blue **Upgrade Buy Tier** pad unlocks the next tier once you have
     bought enough capybaras in total.
   - The **Selling Capybara Food** board upgrades the sell rate.
   - The yellow **Auto Loot / Auto Collect** pads unlock those Premium features.
4. **Walk into a capybara** to ride it: **W A S D** steers, **Space** hops off,
   riding adds **+$2 per second** to the sell rate. The HUD buttons
   **Hop Off**, **Stow Away Capybara** and **Bring Back Capybara** do the same.
5. The HUD has the **Shop**, **Index**, **Friends**, **Settings** and
   **Premium** pages; Premium sits behind free **Dev unlock** buttons (payments
   are not connected, exactly like the browser game).

The farm is shared co-op: everyone in the server works on the same farm, and
every extra farmer adds **+25 %** cash (up to +100 %).

## What is in the place

| Where | What |
|---|---|
| `ReplicatedStorage.CapybaraFarm.Shared.Config` | all game data: tiers, prices, sell upgrades, pads, layout, labels, tutorial |
| `ReplicatedStorage.CapybaraFarm.Shared.Format` | money / number formatting |
| `ServerScriptService.CapybaraFarm.Main` | server entry: remotes, players, saving, the game loop, sign board text |
| `ServerScriptService.CapybaraFarm.WorldBuilder` | builds the whole map (platform, terrace, belts, pads, barn, board, pond, island, bridge, fence, decor, clouds) |
| `ServerScriptService.CapybaraFarm.FarmService` | the farm state: buying, production, conveyor belt, pile, barn queue, merging, riding, Premium |
| `ServerScriptService.CapybaraFarm.PadService` | auto-triggering pads, pad highlight rings, walking into a capybara to mount |
| `ServerScriptService.CapybaraFarm.TemplateStore` | turns the Cube 3D meshes into capybara / food / prop templates |
| `StarterPlayer.StarterPlayerScripts.CapybaraFarmClient.Main` | the client: HUD sync, ride steering, sounds, toasts and popups |
| `StarterPlayer.StarterPlayerScripts.CapybaraFarmClient.Hud` | the chunky storybook HUD, floating world labels and the modal pages |
| `ReplicatedStorage.CapybaraFarmModels` | the uploaded Cube 3D models: capybara, barn, grass, lily, reeds, lotus, tree, windmill |

The server keeps the whole state and publishes it as attributes on
`ReplicatedStorage.CapybaraFarm.State` (`Money`, `BuyTier`, `SellLevel`,
`BarnPending`, `BarnCash`, `PileCount`, `OwnedCount`, `Owned1..8`, tutorial
title / text, the floating label texts `buy1_t`, `buy1_p`, …) which the client
reads every frame. The client talks back with the `Action` remote
(`Buy`, `UpgradeTier`, `UpgradeSell`, `UnlockPremium`, `Pack`, `Stow`, `Unstow`,
`Dismount`, `Reset`) and the `Ride` remote (steer direction).

Progress is saved to a DataStore (`CapybaraFarm`, key `capybara_farm_coop_v1`)
every 25 seconds and on shutdown. In Studio the save needs **Game Settings →
Security → Enable Studio Access to APIs**; without it the game runs in memory and
only prints a warning.

## Project layout

```
src/shared/Config.luau      all game data and layout
src/shared/Format.luau      money formatting
src/server/*.luau           server scripts (pushed to ServerScriptService.CapybaraFarm)
src/client/*.luau           client scripts (pushed to StarterPlayerScripts.CapybaraFarmClient)
tools/sync_to_studio.py     pushes src/ into the open Studio place
tools/roblox_mcp.py         small stdio bridge to Studio's MCP server
tools/upload_models.py      uploads the Cube 3D GLBs with Open Cloud and inserts them
tools/cube3d_generate.py    text-to-3D with Cube 3D (~/cube3d), decimates to low-poly
tools/cube3d_postprocess.py pymeshlab decimation + GLB export (Cube 3D venv)
assets/cube3d/<name>/       generated low-poly meshes (output.obj, output.glb)
```

## Regenerate / re-upload the models

```bash
# 1. generate a low-poly mesh with Cube 3D (needs the Metal GPU: run from Terminal)
python3 tools/cube3d_generate.py capybara
python3 tools/cube3d_generate.py --all

# 2. upload the GLB with Open Cloud and insert it into ReplicatedStorage.CapybaraFarmModels
python3 tools/upload_models.py [name ...]
```

The upload folder Roblox Studio approved for this creator is
`/Users/aryan/Documents/Ai Projects/Roblox capybara/assets/cube3d`; the generator writes
a copy of each GLB there.

## Push code changes to Studio

```bash
python3 tools/sync_to_studio.py --check   # loadstring-check every script in Studio
python3 tools/sync_to_studio.py           # write every script into the place
```

Edit the Luau in `src/`, run the sync, then press Play in Studio.

## Differences from the browser game

- **Quantity at the smallest end:** the farm holds 30 capybaras (3 rows of 10
  instead of 3 rows of 40 / 120), the map is 68 × 60 studs, and the buy options
  are 1 / 5 / 10 / 25. Every capybara, tier, food, price, interval, sell-rate
  upgrade, Premium feature and tutorial step is unchanged.
- **No E key:** every pad triggers the moment you step on it (buying repeats
  while you stand on a buy pad, merging repeats on the Merge pad, the barn sells
  your bag and collects the cash for you, and the Premium pads unlock their
  feature straight away). Riding starts when you walk into a capybara.
- **Co-op instead of tabs:** all players on the server share one farm and wallet
  (the browser game gave every tab its own farm and neighbour decks), so the
  friend boost comes from the other farmers in the server.
- **Roblox multiplayer replaces the WebSocket room** and the browser
  `localStorage` save becomes a DataStore.
