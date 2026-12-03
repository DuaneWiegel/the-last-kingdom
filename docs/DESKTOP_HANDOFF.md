# Desktop testing handoff

Genesis was built and verified headless. Everything below is the work that requires a real screen, a real GPU and
human judgement about whether the thing is *fun*.

## 1. Get it running

```bash
git clone <this repo> && cd genesis
./tools/bootstrap.sh                 # pinned Godot 4.3-stable, checksum verified
./tools/godot.sh --path .            # run immediately
./tools/godot.sh --path . --editor   # or open the project
```

Requirements: Godot 4.3 (the bootstrap script installs it), 64-bit Linux/macOS on x86_64, ~200 MB disk.
No other runtime, network access, paid API or external asset is needed.

First launch generates a medium-sized world with two rival cradle settlements and starts at 2× speed.

## 2. Visual QA checklist

Nothing in this list has been seen yet. Work top to bottom.

**First impression**
- [ ] Terrain reads as coherent pixel art at 1× zoom: grass tufts, tree canopies, mountain peaks, river flow, beach
      sand, ocean wave dashes.
- [ ] Kingdom borders are visible without being garish; territory tint does not muddy the terrain.
- [ ] People are legible at 1× (4×5 px body plus head) and remain distinguishable when zoomed out to dots.
- [ ] Settlement name labels do not overlap each other or the top bar at normal zoom.

**Layout (1440×900 and 1280×720)**
- [ ] Top bar fits: title, date, stats, speed buttons, Save/Load/New World/? without clipping.
- [ ] Left divine-tools panel does not collide with the minimap; every button label is fully visible.
- [ ] Right inspector tabs and body do not overflow; long settlement text scrolls instead of clipping.
- [ ] Bottom ticker is readable and does not sit under the minimap.
- [ ] At 1280×720 nothing overlaps; at 2560×1440 panels stay anchored to the edges.

**Interaction**
- [ ] Mouse wheel zooms toward the cursor and clamps at both ends; right-drag pans; WASD pans.
- [ ] Clicking a town selects it and fills the inspector; clicking a person shows their traits; clicking empty land
      shows terrain and resources.
- [ ] Every divine tool applies where clicked, brush radius is respected, and `Esc` cancels.
- [ ] Speed buttons and `Space` pause/resume; 60× is smooth even with hundreds of people.
- [ ] Realms tab: clicking a kingdom opens its page and its settlement links fly the camera there.
- [ ] History tab: events appear in colour-coded order; clicking a located event moves the camera.
- [ ] Charts tab draws three readable time series as the world runs.
- [ ] Save then Load restores exactly the same world, including camera position is *not* required (camera resets).
- [ ] New World dialog: seed, size, shape and cradle count all take effect.

**Feel and balance**
- [ ] At 20× speed, a new world produces its first kingdom within a minute or two.
- [ ] Wars are noticeable but not constant; a war should visibly reduce population and then recover.
- [ ] Famines happen in crowded towns, not in every town.
- [ ] Leaving the game untouched for ten minutes produces a story you can read in the History tab.

## 3. Export a native build

Export templates are not installed here (they are a ~500 MB download and are not committed).

1. In the editor: **Editor → Manage Export Templates → Download and Install** for 4.3.
2. The repo ships `export_presets.cfg` with presets for:
   - `Linux/X11` → `build/linux/genesis.x86_64`
   - `Windows Desktop` → `build/windows/genesis.exe`
   - `macOS` → `build/macos/genesis.zip`
3. **Project → Export → Export Project**, or headless:

```bash
./tools/godot.sh --headless --path . --export-release "Linux/X11" build/linux/genesis.x86_64
```

`build/` is gitignored. Do not commit exported binaries.

## 4. Balance knobs

All in `src/sim/sim.gd` unless noted; change, then run `./tools/run_tests.sh` and `./tools/soak.sh 2024 8000`.

| Constant | Current | Effect |
| --- | --- | --- |
| `BIRTH_RATE` | 0.00075 | births per adult per tick (scaled by happiness, food buffer, housing) |
| `FOOD_ADULT` / `FOOD_CHILD` | 0.26 / 0.14 | daily food need; drives famine pressure |
| `FARM_YIELD` / `WILD_YIELD` / `BASE_YIELD` | 1.35 / 0.85 / 0.55 | farming economy |
| `WOOD_YIELD` / `STONE_YIELD` / `IRON_YIELD` | 0.32 / 0.22 / 0.10 | extraction speed; wood gates housing |
| `MAX_SETTLEMENTS` | 80 | hard ceiling on towns per world |
| `_expansion` | pop ≥ 36, 320-tick cooldown | colonisation pace |
| soil depletion (`_update_soil`) | 0.00006 × farmers, floor 0.2 | boom–bust cycle in old cores |
| war losses (`_battle`) | 0.2–1.5 per battle, battles every 12 ticks | war lethality |
| war exhaustion cap | 34 | war duration |
| `STRUCT_*` in `src/sim/defs.gd` | wood/stone/labour costs | build pace |
| `Defs.TECHS` costs | 120–360 | research pace |

Useful experiments: halve `BIRTH_RATE` for a slower, more political world; raise `MAX_SETTLEMENTS` to 120 for a
crowded map; set war losses to 0 to watch pure economic/demographic history.

## 5. Known rough edges to fix first

1. UI spacing and text overflow (highest risk, never seen on screen).
2. Label collisions when many towns are close together; consider hiding names below a population threshold.
3. Agent dots at low zoom may look like noise; consider a density-clustered rendering mode.
4. Terrain borders at chunk seams: confirm the 32×32-tile chunk edges are invisible when territory changes.
5. Default window is 1440×900; verify the HUD on a laptop screen at 1366×768.
6. No audio: decide whether ambient sound and event stings are worth adding.
7. Save/load has no menu — it always writes a timestamped file and loads the newest. A slot list would be better.

## 6. What the simulation should show you

A good ten-minute observation, at 20× or 60×:

1. A cradle town climbs past 20 people, crowns a sovereign, and the History tab starts filling with kingdom events.
2. Farmers move onto farms as they are built; forests near town visibly thin out and turn to grass.
3. At ~36 people a colony party leaves and founds a daughter town, which inherits the kingdom and expands the border.
4. Two kingdoms meet, friction builds, a war is declared, battles trade casualties, one side may lose a town.
5. A famine or plague interrupts growth; the town recovers or is abandoned; wanderers found something new.
6. Centuries later, soil exhaustion and crowding in the oldest towns force reform, decline or war.

If instead you see stasis (no kingdom after ~1,500 ticks), constant war, or instant extinction, adjust the knobs in
section 4 and rerun `./tools/soak.sh`.
