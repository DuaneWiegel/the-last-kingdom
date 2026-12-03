# World seeds

A seed fixes terrain, resources, starting sites, names and every random decision afterwards. The same seed and
build always produce the same history.

## How to use

In game: **New World → Seed** (plus size, shape and number of cradle settlements).

From the command line:

```bash
./tools/godot.sh --path . -- --seed=2024 --preset=medium --shape=continents --start=3
```

Headless, to reproduce a run and print its history:

```bash
./tools/soak.sh 2024 12000 medium
```

## Curated seeds

| Seed | Size | Shape | Cradles | Character |
| --- | --- | --- | ---: | --- |
| `2024` | medium | continents | 3 | Balanced: three kingdoms, colonial expansion, a long war near year 120, recovery to ~440 people by year 500. |
| `7` | medium | continents | 3 | Expansive: 47 settlements and ~775 people by year 333; soil exhaustion and repeated border wars in the old core. |
| `99` | large | continents | 2 | Slow burn: two kingdoms separated by distance, contact and one long war; ~385 people by year 250. |
| `5150` | medium | continents | 3 | Contested: two kingdoms form inside 40 years and fight over a shared river valley. |
| `12345` | small | continents | 2 | Cramped: little arable land, early friction, fast consolidation. |
| `777` | medium | continents | 1 | Single cradle: a slow, patient build-up with one civilisation radiating outward. |
| `4242` | small | archipelago | 2 | Fragmented: islands limit expansion, so kingdoms fight over the same shores. |
| `31337` | medium | pangaea | 3 | One landmass, three crowns, early contact and dense borders. |

Seeds are just integers; anything from `0` to `2^31-1` works, as does `--preset=small|medium|large` and
`--shape=continents|archipelago|pangaea`.

## What actually drives outcomes

Emergence comes from rules, not from seed-specific scripts. The levers that matter most:

- **Starting sites**: chosen by fertility, nearby forest, stone and fresh water, spaced 15–32 tiles apart. A cradle
  with poor farmland grows slowly and becomes prey.
- **Geography**: rivers and coasts feed early farming; mountains gate stone and iron; forests gate housing. Kingdoms
  separated by ocean or mountain ranges meet late, so their wars are shorter and later.
- **Soil exhaustion**: old, dense settlements lose farm output over centuries, pushing expansion or decline.
- **Personality**: each kingdom inherits aggression and expansionism from random rolls at founding, which shapes
  whether it digs in or declares war.
- **Chance**: plagues, droughts, wildfires, earthquakes and meteors rewrite local fortunes.

Because the simulation is deterministic, two runs with the same seed, size, shape, cradle count and engine build
produce identical history. Changing the engine build or any balance constant changes outcomes.
