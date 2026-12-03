# Benchmarks

All numbers measured in the cloud sandbox used to build Genesis, headless (`--headless`, dummy renderer), so they
measure simulation cost only and exclude rendering and UI.

- CPU: 5 vCPU x86_64 virtual machine
- RAM: 5.9 GiB
- OS: Linux 6.18, no GPU, no display
- Engine: Godot `4.3.stable.official.77dcf97d8`
- Build: GDScript, unoptimised debug build (the editor binary, not an export template)

## Scaling (medium world, 160×120)

Command: `./tools/benchmark.sh 7 9000` (seed 7, three cradles). Each row samples a window of consecutive ticks at the
moment the population first reaches the listed size.

| Population | Settlements | Kingdoms | ms per tick | Ticks per second |
| ---: | ---: | ---: | ---: | ---: |
| 50 | 3 | 0 | 0.79 | ~1,270 |
| 100 | 4 | 3 | 0.99 | ~1,010 |
| 150 | 8 | 3 | 1.46 | ~685 |
| 200 | 11 | 3 | 2.30 | ~435 |
| 300 | 19 | 3 | 3.20 | ~310 |
| 400 | 26 | 3 | 4.15 | ~240 |
| 500 | 33 | 3 | 5.97 | ~170 |
| 700 | 41 | 3 | 7.61 | ~130 |
| 900 | 53 | 3 | 10.07 | ~99 |

Full run: 9,000 ticks in 41.1 s (219 ticks/s average), ending at 940 people, 54 settlements, 4 kingdoms, 2 wars.

Practical reading:

- Hundreds of inhabitants simulate several hundred ticks per second, far above the 60 ticks/s maximum game speed.
- Around 1,000 inhabitants the simulation still runs at ~100 ticks/s, so 20× and 60× remain usable.
- The 12,000-agent hard cap would run at roughly 1–2 ticks/s; that is a safety limit, not a target.

## Where the time goes

Profile at 102 people, 8 settlements (`--mode=profile`, 900 ticks):

| Phase | ms/tick | Share |
| --- | ---: | ---: |
| Agent updates (vitals 0.16, think 0.07, act 0.23) | 0.49 | 49 % |
| Resource regrowth (1/8 of the map per tick) | 0.33 | 33 % |
| Settlement economy, roles, building, mood | 0.14 | 14 % |
| Membership refresh | 0.03 | 3 % |
| Kingdoms, diplomacy, war, events, history | < 0.01 | < 1 % |

Agent updates dominate and scale linearly with population. Regrowth is a fixed cost of map size. Settlement cost
scales with settlement count, which is why the 900-person case is slower than pure agent count suggests.

Optimisations already applied, each verified by profile:

- BFS distance fields are cached per goal tile instead of per agent, and only used for long journeys
  (migration, war, colonisation); local movement is a greedy 8-neighbour step.
- Work-tile claims are persistent, so workers do not rescan the territory every tick.
- Technology effects are cached as a bit mask and multipliers rather than dictionary lookups per farmer per tick.
- Resource regrowth touches one eighth of the map per tick with 8× increments.
- Pathing and neighbour loops avoid per-step array allocation.

## World generation

| Preset | Tiles | Generation time |
| --- | ---: | ---: |
| Small (112×84) | 9,408 | ~0.35 s |
| Medium (160×120) | 19,200 | ~0.65 s |
| Large (240×160) | 38,400 | ~1.36 s |

Generation is one-off; the UI blocks on it when a new world is created. It is dominated by noise evaluation, river
carving and spawn-site scoring.

## Saves

A medium-world save at tick ~30 is ~676 KB of JSON (packed arrays base64-encoded). Larger worlds and longer histories
grow linearly with tile count and history length; a 12,000-tick medium save is roughly 1 MB.

## Reproducing

```bash
./tools/bootstrap.sh
./tools/benchmark.sh 7 9000
```

Add `--mode=profile --ticks=900 --seed=2024` to the headless scene for the phase breakdown. Numbers vary by host;
relative shape (linear in people, step at settlement growth) is stable.
