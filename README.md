# Genesis — Autonomous Civilization Simulator

Genesis generates a world, seeds it with a handful of people, and then gets out of the way. Inhabitants forage,
farm, cut forests, mine hills, marry into households, build towns, crown kings, squabble over borders and go to
war — without the player issuing a single order. You are a god, not a general: you can nudge the world, then watch.

Built with **Godot 4.3** and GDScript. No runtime dependencies, no external assets, no paid services.

![A generated world after 100 simulated years](docs/images/preview_world.png)

*The image above is produced by the same map painter the game uses, rendered offline to PNG because this
environment has no GPU. The interactive UI has not been visually verified — see [the desktop handoff](docs/DESKTOP_HANDOFF.md).*

## What is in the box

- **Procedural worlds** — fractal elevation, sea-level percentiles, rivers that carve downhill, biome classification
  by moisture and temperature, per-tile wood/stone/iron/food deposits, and scored settlement sites. Three shapes
  (continents, archipelago, pangaea) and three sizes, all driven by a seed.
- **Individual inhabitants** — every person has an age, health, hunger, energy, morale, prestige, gender, name and
  four behavioural traits. They eat from the settlement granary, work tiles, rest, socialise, migrate, marry into
  colonies, fight and die. Simulated as a struct-of-arrays pool that scales to thousands.
- **Settlements and economy** — role assignment (farmer, woodcutter, quarryman, miner, builder, soldier, scholar,
  sovereign), buildings with material and labour costs, food and material stores with spoilage, housing caps,
  happiness, stability, soil exhaustion, famines, immigration and overseas colonisation.
- **Kingdoms and diplomacy** — settlements grow into kingdoms with a capital, a sovereign chosen by prestige,
  succession, secession, relations, alliances, border friction, war, battles, conquest, collapse and peace.
- **History and analytics** — a chronicle of foundations, crowns, deaths, discoveries, battles, plagues and collapses,
  plus sampled population/kingdom/happiness time series and in-game charts.
- **God mode** — spawn wanderers, found cities, paint terrain, seed resources, bless, drought, wildfire, earthquake,
  plague and meteor strikes, inspect any person, town, kingdom or tile, pause and accelerate up to 60×.
- **Determinism and saves** — one 32-bit xorshift stream drives all randomness; identical seeds replay identically,
  and save/load round-trips to a byte-identical simulation that keeps diverging identically.

## Quick start

```bash
./tools/bootstrap.sh          # downloads and checksum-verifies Godot 4.3-stable into .tools/
./tools/godot.sh --path . --editor   # open the project in the Godot editor
./tools/godot.sh --path .            # or run the game directly
```

`tools/bootstrap.sh` pins `Godot_v4.3-stable_linux.x86_64.zip` and verifies it against the SHA512 published in
Godot's `SHA512-SUMS.txt`. Engine binaries never enter Git (`.tools/` is ignored).

Headless (no display required):

```bash
./tools/run_tests.sh                    # unit + simulation + save/load + UI smoke
./tools/soak.sh 2024 12000 medium       # 12,000-tick stability run with history
./tools/benchmark.sh 7 9000             # ms/tick as the population grows
```

Command-line options for the game scene: `--seed=2024 --preset=small|medium|large --shape=continents|archipelago|pangaea --start=1..3 --speed=0..5`.

## Controls

| Input | Action |
| --- | --- |
| `Space` | pause / resume |
| `1`–`5` | 1×, 2×, 5×, 20×, 60× speed |
| `WASD` / arrows | pan |
| mouse wheel | zoom at cursor |
| right-drag | pan |
| left click | inspect, or apply the selected divine tool |
| `Esc` | cancel tool / deselect |
| `F1` | help, `F5` save, `F9` load, `F` fit world |

## Under the hood

Simulation and rendering are strictly separate: `src/sim/` never imports a Node, texture or viewport, so the entire
world runs headless and deterministically. Rendering (`src/render/`) paints a chunked tile image from simulation
state, and the UI (`src/ui/`) is pure Godot Control code reading simulation data. See
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

```
src/sim/     defs, rng, world, worldgen, agents, settlements, kingdoms, chronicle, pathing, save format, Sim
src/render/  procedural pixel art, map painter, chunked world view, camera
src/ui/      theme, HUD, inspector, chronicle, charts
src/main/    Main scene: tick loop, input, tools, save/load
tests/       headless runner: unit tests, soak, benchmark, art preview, UI smoke
tools/       bootstrap, test/bench/soak wrappers
docs/        architecture, testing, benchmarks, seeds, limitations, desktop handoff
```

## Example seeds

| Seed | Size | Cradles | What tends to happen |
| --- | --- | --- | --- |
| `2024` | medium | 3 | Three rival kingdoms, early colonisation, a long war around year 120, slow recovery to ~450 people by year 500. |
| `7` | medium | 3 | Fast, expansive world: 47 settlements and ~775 people by year 333, repeated border wars, soil exhaustion in old core towns. |
| `99` | large | 2 | Two kingdoms on a big continent, late contact and a single long war; ~385 people by year 250. |
| `5150` | medium | 3 | Two kingdoms form within 40 years and immediately contest the same river valley. |
| `12345` | small | 2 | Compact island world; cramped territory and fast border friction. |

Pass them with `--seed=2024 --preset=medium --start=3`, or use **New World** in-game.

## Engine and verification

- Pinned engine: `4.3.stable.official.77dcf97d8`, downloaded from the official Godot GitHub release and checksum-verified.
- Headless: `tools/run_tests.sh` runs 4,686 assertions covering world generation, pathing, economy accounting,
  population dynamics, kingdoms, war, god tools, chronicle, save/load integrity, determinism and a 1,600-tick soak,
  then a UI smoke test that instantiates the real scene and drives tools, tabs, save and load.
- Performance: ~1 ms/tick at 100 inhabitants, ~10 ms/tick at ~900, on a 5-vCPU cloud sandbox. Details in
  [docs/BENCHMARKS.md](docs/BENCHMARKS.md).

## Known limitations

No GPU was available in the build environment, so the interface has been exercised headlessly (layout, signals,
tool application, save/load) but never seen on screen. There is no audio yet, no naval or river transport, wars are
resolved abstractly, and the default font is Godot's built-in sans rather than a pixel font. The full list, with
workarounds and next steps, is in [docs/KNOWN_LIMITATIONS.md](docs/KNOWN_LIMITATIONS.md).
