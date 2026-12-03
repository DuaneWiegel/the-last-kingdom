# Known limitations

## Verification gaps

- **No visual verification of the running game.** The build environment has no GPU, no display server and no
  OpenGL/Vulkan driver, so the Godot renderer never produced a frame. Terrain, structures, borders, agents and the
  minimap were verified by rendering the same `MapPainter` offline to PNG and inspecting it
  (`docs/images/preview_world.png`, `docs/images/preview_terrain.png`).
- **The Control-based UI has never been seen.** It is constructed, laid out and exercised headlessly by
  `--mode=ui` (panels exist, tabs switch, inspectors fill, tools apply, save/load works), but spacing, text
  overflow, font rendering, tooltip placement and colour contrast on a real display are unverified. Expect to adjust
  sizes and margins after the first desktop run.
- **No audio.** There are no sounds or music.
- **Fonts** are Godot's built-in sans-serif, not a pixel font. The pixel-art aesthetic is carried by the world
  rendering and colour palette rather than the typography.

## Simulation scope

- **Wars are abstract.** Battles resolve between settlement armies by strength, casualties and war score. Soldiers
  visibly march toward enemy towns, but there are no tactical battles, sieges or unit control.
- **No naval or river transport.** Coasts block movement; islands are unreachable except by divine intervention, so
  archipelago maps produce isolated civilisations.
- **Trade is a light abstraction.** Markets and the trade technology generate wealth and improve relations; there are
  no caravans, routes or prices.
- **Technology is a fixed linear list of eight discoveries**, researched by scholars, shared inside a kingdom.
- **Diplomacy is pairwise**: relations, alliances, war and peace. Allies do not automatically join wars, and there
  are no coalitions, marriages or vassalage.
- **Culture, prestige and morale** affect happiness, succession and research but do not yet produce distinct art
  styles, religions or laws.
- **People have no family model.** Births are settlement-level, names are generated, and there are no households,
  inheritance or marriage between identified individuals.
- **No player avatar or direct control.** God mode only; the player cannot command individuals.
- **Colonisation and migration move people instantly** at the moment a settlement is founded or a migrant is
  reassigned, rather than animating a full caravan journey.

## Technical limits

- **Agent cap:** 12,000. Above roughly 1,000 people the simulation drops below ~100 ticks/s in this unoptimised
  build, so the top speed settings become less effective late in a crowded world.
- **World sizes** are 112×84, 160×120 and 240×160. Larger worlds increase generation time (1.4 s at large) and
  memory but are not exposed in the UI.
- **Saves** are JSON with base64-packed arrays (~0.7 MB for a medium world). They are written to
  `user://saves/` and load without a thumbnail or metadata preview; loading picks the most recent file.
- **No save migration.** Saves carry a version tag and are rejected when it differs; there is no converter.
- **Regrowth is approximated** by visiting one eighth of the map per tick with 8× increments, so a single tile's
  resource value can appear to jump when observed tick-by-tick.
- **The minimap and labels** refresh periodically rather than every frame.
- **Rendering at very low zoom** draws people as dots and skips some of them to keep the draw call count sane.
- **Only tested on Linux x86_64.** The bootstrap script covers Linux and macOS downloads, and export presets exist
  for Linux, Windows and macOS, but no exported binary or other platform was run here.
- **Engine binaries are never committed**; `tools/bootstrap.sh` fetches the pinned build and verifies its checksum.

## Gameplay balance caveats

- Balance was tuned by headless soak runs, not by playing. Population growth, war lethality and colonisation pace are
  plausible but not yet "fun-tested"; expect to adjust the constants listed in
  [the desktop handoff](DESKTOP_HANDOFF.md).
- Long runs (8,000+ ticks on a medium map) fill most of the map with settlements, after which the world becomes a
  dense web of borders and wars. That is intended, but it means the most interesting phase is the first few
  centuries.
- Extreme seeds can still produce a world where one cradle never grows (poor site, early plague) and a single
  kingdom dominates. Emergent, but not every seed is a good story.
