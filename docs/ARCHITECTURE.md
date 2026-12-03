# Architecture

Genesis is a deterministic simulation with three thin layers around it. The rule that keeps it honest: nothing in
`src/sim/` may reference a Node, texture, viewport, theme or input event.

## Layer map

| Layer | Path | Responsibility |
| --- | --- | --- |
| Simulation | `src/sim/` | World generation, inhabitants, settlements, kingdoms, diplomacy, war, events, history, save format |
| Rendering | `src/render/` | Procedural pixel art, tile painting, chunked world textures, camera |
| Interface | `src/ui/` | HUD, inspector, realms, chronicle, charts, god tools |
| Shell | `src/main/` | Main scene, tick loop, input, tool dispatch, save/load to `user://saves` |
| Verification | `tests/` | Headless unit tests, soak, benchmark, art preview, UI smoke |

## Simulation core

### World

`World` stores flat packed arrays indexed by `y * w + x`:

`terrain`, `elevation`, `fertility`, `r_wood`, `r_stone`, `r_iron`, `r_food`, `owner_sid`, `owner_kid`,
`variant`, `road`, `structure`, plus ranked `spawn_sites`.

World generation (`worldgen.gd`) uses seeded `FastNoiseLite` layered at three frequencies and then ranks tiles by
percentile rather than absolute value, so land fraction, hills and mountains are stable regardless of noise
distribution. Rivers walk downhill from high sources, carving `RIVER` tiles and lakes; coasts become beaches.
Resources are seeded by terrain and fertility.

### Inhabitants

`AgentPool` is a struct-of-arrays pool with stable slot ids, a free list and an active list, capped at 12,000.
Each slot stores position, previous position, goal, settlement/kingdom, role, state, work tile, age, health, hunger,
energy, morale, prestige, four traits, decision cooldown, stuck counter, gender, name seed, birth tick, rations and
travel destination.

Think/act split: every 3–7 ticks a person re-evaluates their goal (`_agent_think`); every tick they eat, move and
work (`_agent_act`). Utility comes from role quotas rather than scoring every option: the settlement decides how
many farmers, woodcutters, builders and soldiers it needs and assigns idle adults to those slots; individuals then
decide how to satisfy the role (claim a tile, walk, work, rest, migrate).

### Settlements

`Settlement` owns stores (`food`, `wood`, `stone`, `iron`), per-building counts and tile list, a build plan with
material and labour costs, happiness, stability, soil quality, culture, prestige, technology mask, territory tiles,
work-tile lists per resource, and tile claims.

Territory grows with population (`desired_radius`) and claims only unowned land, so borders form naturally where
neighbours meet. Work tiles are claimed per worker; when a farm is completed or territory changes, claims are
released and re-assigned so farmers move to better land.

Economy per tick: people eat from stores in proportion to age and role; farmers harvest farm or wild tiles with
seasonal and soil multipliers; woodcutters/quarrymen/miners deplete tiles (cutting out a forest turns it to grass);
builders spend materials and labour on the next planned building; spoilage drains food above 60 % of capacity.

### Kingdoms and diplomacy

A settlement of 20+ people crowns a sovereign (highest prestige adult), founding a kingdom. Colonies inherit their
parent's kingdom. Kingdoms track relations, alliances, wars, treasury, culture, technology and war exhaustion.

Every 24 ticks diplomacy runs: relations drift toward neutral, shared borders create friction, aggressive and
stronger kingdoms press their neighbours, trade tech improves relations, high relations can become alliances, and
very low relations trigger declarations of war when the aggressor is not outmatched.

Wars resolve as battles every 12 ticks between the largest settlements within reach: army strength depends on
soldiers, barracks, leader presence, happiness and military tech; casualties kill soldiers first, then civilians;
war score accumulates and high score captures a settlement (population transfer, unrest). Wars end through
exhaustion or a duration cap. Losing the last settlement collapses a kingdom; distant, unstable settlements can
secede.

### Determinism

All randomness flows through `SimRng`, a 32-bit xorshift stream with explicit serialisable state. `Sim.state_hash()`
fingerprints tick, RNG, people, stores, kingdoms, relations and war scores. Tests assert that two identically seeded
worlds share a hash after 600 ticks and that a save/load round-trip continues identically for 200 more.

Determinism required care in two places: never calling GDScript's global `randf()` (the RNG methods are deliberately
named `next_float`, `range_float`, `range_int` so they cannot be shadowed by built-ins), and rebuilding transient
work-tile claims on load from the persisted `work_tile` fields so post-load claiming follows the same order.

## Rendering

No image assets ship with the project. `PixelArt` draws every tile, structure, person silhouette and icon into
`Image` objects at startup using deterministic noise and hand-placed pixels, then wraps them in `ImageTexture`s.

`MapPainter` composes terrain, roads, territory tint and kingdom borders into an image. `WorldView` splits the world
into 32×32-tile chunks, each with its own `Image`/`ImageTexture`/`Sprite2D`, and patches only dirty tiles reported by
the simulation, uploading only affected chunk textures. Structures, people, labels and overlays are drawn in a single
`_draw()` pass with view culling; people are drawn as two rectangles (body in kingdom colour, head in skin) and
simplified to dots when zoomed out. The minimap is a 1-pixel-per-tile image rebuilt periodically.

The same `MapPainter` runs headless in `--mode=preview`, which is how the art was checked without a GPU.

## Interface

`Hud` builds the entire interface in code with a shared `Theme`:

- top bar: date, population/settlement/kingdom/war counts, speed buttons, save/load/new world/help
- left: divine tools (spawn, found city, disasters, terrain, resources, brush size, view toggles)
- right: tabs for Inspect / Realms / History / Charts
- bottom: event ticker and a clickable minimap

Selection lives on `WorldView` (`selected_agent`, `selected_settlement`, `selected_tile`), so the inspector and the
renderer never need to agree on a separate model.

## Tick pipeline

```
tick += 1
regrow resources (1/8 of the map per tick, 8× increments)
refresh settlement membership
per settlement: count people, assign roles, build, mood, soil, territory, births, migration,
                immigration, colonisation, research, trade
per person: age, eat, health, think (staggered), act (move/work/rest)
remove dead
kingdoms: found, succeed, relocate capital, secede, collapse
every 24: diplomacy    every 12: wars and colonisation scan
modifiers, random disasters, cleanup, history sampling
```

## Save format

`Sim.save_to_dict()` produces JSON with a version tag, tick, RNG state, every world array (base64 packed), the agent
pool, all settlements and kingdoms, the chronicle and active modifiers. `load_from_dict` refuses other versions,
rebinds world references, rebuilds membership, work-tile claims and the path cache, then the simulation continues.
