# Testing

Everything runs headless; no display, GPU or audio device is required.

```bash
./tools/run_tests.sh     # 4,686 assertions + UI smoke test
```

The script bootstraps Godot if needed, imports the project once, runs the simulation suite and then the UI smoke
test. Exit code is non-zero on any failure.

## Suite contents

`tests/test_suite.gd`, driven by `tests/headless_main.gd --mode=tests`:

| Area | What is asserted |
| --- | --- |
| RNG | same seed reproduces the stream, different seeds diverge, mean/bounds of `next_float`, state save/restore is exact |
| World generation | land fraction in range for all shapes, every major terrain present, rivers exist, resources seeded, spawn sites available, same seed → identical terrain, different seed → different terrain |
| Pathing | BFS field covers the map, goal distance is zero, neighbours step closer, water goals produce no field, empty field yields no step |
| Economy | stores never negative or above capacity for 400 ticks, production/consumption non-negative, at least one building finishes, farmers assigned, happiness/stability bounded, society alive after 1,000 ticks |
| Population | growth over 1,200 ticks, bounded population, births recorded, age cap, health cap, all people inside the map and on walkable tiles |
| God mode | spawn count, terraforming to forest and to water, resource placement, meteor/plague/drought/bless without crash, divinely founded settlement provisioned and logged |
| Chronicle | ordering, filtering, entity lookup, stats sampling, save round-trip |
| Save/load | JSON serialisation, hash preserved, tick/population/settlements/kingdoms/terrain/people restored, 200 further ticks identical after load, incompatible version rejected, path cache rebuilt |
| Determinism | two seeded worlds identical at start and after 600 ticks, different seed diverges |
| Kingdoms | a kingdom emerges by 2,400 ticks, living sovereign, capital, territory ownership, technology researched |
| War | declaration is bilateral, counted once, battles occur, deaths recorded, conquest or peace, peace clears war state |
| Soak | 1,600 ticks in bounded time, population and settlement/kingdom counts bounded, no negative or non-finite stores, active list matches alive flags, history recorded |

## UI smoke test

`--mode=ui` instantiates the real `Main.tscn` and drives it without a display:

- scene loads, simulation, HUD and world view exist, inhabitants exist
- header/date/stats populated, inspector, minimap and charts present
- help and new-world dialogs toggle
- selecting a settlement and a person fills the inspector with their data
- Realms, History and Charts tabs switch and render content
- terraform, resource, spawn tools change the world; founded cities and disasters do not crash
- pause really pauses; running advances the tick
- save writes a file, load restores the same tick and population, HUD survives reload
- minimap texture and world pixel size exist, interpolation set, several frames rendered

This validates wiring, layout construction and data flow — not pixels. See
[the desktop handoff](DESKTOP_HANDOFF.md) for the visual checks that remain.

## Soak runs

Long headless runs used to hunt crashes, extinctions and runaway growth:

| Seed | Size | Cradles | Ticks | Result |
| --- | --- | --- | ---: | --- |
| 7 | medium | 3 | 8,000 | 47 settlements, 3 kingdoms, 775 people, repeated border wars, no crash |
| 2024 | medium | 3 | 12,000 | 27 settlements, 3 kingdoms, 440 people after wars and recovery |
| 99 | large | 2 | 6,000 | 24 settlements, 2 kingdoms, 385 people, late contact war |
| 5150 | medium | 3 | 5,800 | two kingdoms contesting one valley, heavy early warfare |
| 4321 | medium | 3 | 2,400 | 14 settlements, 2 kingdoms, 227 people |

Earlier versions of the simulation reproduced two pathologies that are now covered by tests and design guards:
exponential growth to thousands of people on a full map (bounded now by colonisation ceilings, soil exhaustion,
spoilage and housing), and a war death-spiral that extinguished the world (softened by shorter wars, lower
casualties, immigration and faster recovery).

## Art preview (no GPU)

`--mode=preview` renders the terrain atlas, structure atlas, full world map and a 3× zoom crop to `artifacts/*.png`
using the same `MapPainter` the game uses. This is how the pixel art was reviewed in an environment without a
display:

```bash
/workspace/.tools/Godot_v4.3-stable_linux.x86_64 --headless --path . res://tests/HeadlessMain.tscn \
  -- --mode=preview --seed=2024 --ticks=2400
```

## Determinism debugging

`--mode=loaddiff` fingerprints every settlement, kingdom and person field, loads a save, reports immediate
mismatches and then steps both simulations in lockstep until hashes diverge, printing the first differing fields.
It was used to find stale work-tile claims after territory changes.
