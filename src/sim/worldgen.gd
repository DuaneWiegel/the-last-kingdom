class_name WorldGen
extends RefCounted

const SIZE_PRESETS := {
	"small": Vector2i(112, 84),
	"medium": Vector2i(160, 120),
	"large": Vector2i(240, 160),
}

static func size_for_preset(preset: String) -> Vector2i:
	return SIZE_PRESETS.get(preset, SIZE_PRESETS["medium"])

static func generate(p_seed: int, w: int, h: int, shape: String = "continents", land_fraction: float = 0.45) -> World:
	var world := World.new(w, h)
	world.seed_value = p_seed
	world.shape = shape
	var rng := SimRng.new(p_seed ^ 0x5F3759DF)
	var n := w * h
	var min_dim := float(mini(w, h))

	var elev_noise := FastNoiseLite.new()
	elev_noise.seed = p_seed & 0x7FFFFFFF
	elev_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	elev_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	elev_noise.fractal_octaves = 6
	elev_noise.fractal_lacunarity = 2.0
	elev_noise.fractal_gain = 0.48
	elev_noise.frequency = (2.4 if shape != "archipelago" else 5.2) / min_dim

	var moist_noise := FastNoiseLite.new()
	moist_noise.seed = (p_seed + 7919) & 0x7FFFFFFF
	moist_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	moist_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	moist_noise.fractal_octaves = 4
	moist_noise.frequency = 3.4 / min_dim

	var temp_noise := FastNoiseLite.new()
	temp_noise.seed = (p_seed + 15413) & 0x7FFFFFFF
	temp_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	temp_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	temp_noise.fractal_octaves = 3
	temp_noise.frequency = 2.1 / min_dim

	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = (p_seed + 33023) & 0x7FFFFFFF
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 12.0 / min_dim

	var raw := PackedFloat32Array()
	raw.resize(n)
	var moisture := PackedFloat32Array()
	moisture.resize(n)
	var temperature := PackedFloat32Array()
	temperature.resize(n)

	for y in h:
		var lat: float = 1.0 - absf(float(y) / float(h - 1) * 2.0 - 1.0)
		for x in w:
			var i := y * w + x
			var nx := float(x) / float(w) * 2.0 - 1.0
			var ny := float(y) / float(h) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny * 0.85)
			var e := elev_noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var shape_bias := 0.0
			match shape:
				"pangaea":
					shape_bias = (1.0 - minf(d, 1.0)) * 0.30
				"archipelago":
					shape_bias = (1.0 - minf(d, 1.0)) * 0.12 + detail_noise.get_noise_2d(float(x) * 3.0, float(y) * 3.0) * 0.10
				_:
					shape_bias = (1.0 - minf(d, 1.0)) * 0.55
			raw[i] = e + shape_bias
			moisture[i] = moist_noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			temperature[i] = clampf(lat * 1.15 - 0.06 + temp_noise.get_noise_2d(float(x), float(y)) * 0.22, 0.0, 1.0)

	var sorted := Array(raw)
	sorted.sort()
	var sea_raw: float = sorted[int(clampf(round(float(n) * (1.0 - land_fraction)), 1.0, float(n - 2)))]
	var hill_raw: float = sorted[int(clampf(float(n) * 0.80, 1.0, float(n - 2)))]
	var mount_raw: float = sorted[int(clampf(float(n) * 0.91, 2.0, float(n - 1)))]
	var lo: float = sorted[0]
	var hi: float = sorted[n - 1]
	var span: float = maxf(hi - lo, 0.0001)

	var sea_v := (sea_raw - lo) / span
	var hill_v := (hill_raw - lo) / span
	var mount_v := (mount_raw - lo) / span

	for y in h:
		for x in w:
			var i := y * w + x
			var v := (raw[i] - lo) / span
			world.elevation[i] = v
			var t := clampf(temperature[i] - maxf(0.0, v - sea_v) * 0.55, 0.0, 1.0)
			if v < sea_v - 0.035:
				world.terrain[i] = Defs.Terrain.OCEAN
			elif v < sea_v:
				world.terrain[i] = Defs.Terrain.SHALLOW
			elif v >= mount_v and t > 0.22:
				world.terrain[i] = Defs.Terrain.MOUNTAIN
			elif v >= hill_v:
				world.terrain[i] = Defs.Terrain.SNOW if t < 0.18 else Defs.Terrain.ROCK
			elif t < 0.16:
				world.terrain[i] = Defs.Terrain.SNOW
			elif t < 0.30:
				world.terrain[i] = Defs.Terrain.TUNDRA
			elif moisture[i] < 0.30 and t > 0.45:
				world.terrain[i] = Defs.Terrain.DESERT
			elif moisture[i] > 0.68 and v < sea_v + 0.06:
				world.terrain[i] = Defs.Terrain.SWAMP
			elif moisture[i] > 0.52:
				world.terrain[i] = Defs.Terrain.FOREST
			else:
				world.terrain[i] = Defs.Terrain.GRASS

	_carve_coasts(world, rng)
	_carve_rivers(world, rng, true)
	_carve_rivers(world, rng, false)
	_seed_resources(world, rng, moisture, temperature)
	_score_spawn_sites(world, rng)
	world.land_tiles = 0
	for i in n:
		if not world.is_water(i):
			world.land_tiles += 1
	return world

static func _carve_coasts(world: World, rng: SimRng) -> void:
	for i in world.w * world.h:
		if world.is_water(i):
			continue
		var t := int(world.terrain[i])
		if t == Defs.Terrain.MOUNTAIN or t == Defs.Terrain.SNOW:
			continue
		var coastal := false
		for nb in world.neighbors4(i):
			if world.is_water(nb):
				coastal = true
				break
		if coastal and rng.chance(0.72):
			world.terrain[i] = Defs.Terrain.BEACH

static func _carve_rivers(world: World, rng: SimRng, allow_lakes: bool) -> void:
	var n := world.w * world.h
	var sources := PackedInt32Array()
	for i in n:
		var t := int(world.terrain[i])
		if world.is_water(i):
			continue
		if t == Defs.Terrain.MOUNTAIN or t == Defs.Terrain.SNOW or t == Defs.Terrain.ROCK:
			sources.append(i)
	if sources.is_empty():
		return
	var river_count := maxi(3, n / 2200)
	for r in river_count:
		var src: int = sources[rng.range_int(0, sources.size() - 1)]
		var current := src
		var steps := 0
		var x := current % world.w
		var y := current / world.w
		var best_e := world.elevation[current]
		while steps < 260:
			steps += 1
			x = current % world.w
			y = current / world.w
			if world.is_water(current):
				break
			if steps > 2:
				if int(world.terrain[current]) != Defs.Terrain.BEACH:
					world.terrain[current] = Defs.Terrain.RIVER
			var next := -1
			var next_e := best_e
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx := x + dx
					var ny := y + dy
					if not world.in_bounds(nx, ny):
						continue
					var ni := ny * world.w + nx
					var e := world.elevation[ni]
					if e < next_e:
						next_e = e
						next = ni
			if next == -1:
				if allow_lakes and rng.chance(0.6):
					world.terrain[current] = Defs.Terrain.SHALLOW
					for nb in world.neighbors4(current):
						if rng.chance(0.5) and world.is_land(nb):
							world.terrain[nb] = Defs.Terrain.SWAMP
				break
			current = next
			best_e = next_e

static func _seed_resources(world: World, rng: SimRng, moisture: PackedFloat32Array, temperature: PackedFloat32Array) -> void:
	var n := world.w * world.h
	for i in n:
		var t := int(world.terrain[i])
		var f := 34.0 + moisture[i] * 42.0
		f -= absf(temperature[i] - 0.55) * 34.0
		if t == Defs.Terrain.RIVER or _adjacent_to_water(world, i):
			f += 18.0
		match t:
			Defs.Terrain.GRASS:
				f += 12.0
			Defs.Terrain.FOREST:
				f += 8.0
			Defs.Terrain.DESERT:
				f -= 30.0
			Defs.Terrain.SWAMP:
				f -= 4.0
			Defs.Terrain.MOUNTAIN, Defs.Terrain.SNOW:
				f -= 34.0
			Defs.Terrain.ROCK:
				f -= 20.0
			Defs.Terrain.BEACH:
				f -= 12.0
		world.fertility[i] = int(clampf(f, 0.0, 100.0))
		world.variant[i] = rng.range_int(0, 2)
		world.r_wood[i] = 0
		world.r_stone[i] = 0
		world.r_iron[i] = 0
		world.r_food[i] = 0
		match t:
			Defs.Terrain.FOREST:
				world.r_wood[i] = rng.range_int(38, 78)
				world.r_food[i] = rng.range_int(2, 7)
			Defs.Terrain.SWAMP:
				world.r_wood[i] = rng.range_int(10, 26)
				world.r_food[i] = rng.range_int(1, 5)
			Defs.Terrain.GRASS:
				world.r_wood[i] = rng.range_int(2, 12)
				world.r_food[i] = rng.range_int(4, 12)
			Defs.Terrain.RIVER:
				world.r_food[i] = rng.range_int(9, 20)
				world.r_wood[i] = rng.range_int(4, 14)
			Defs.Terrain.BEACH:
				world.r_food[i] = rng.range_int(2, 7)
			Defs.Terrain.TUNDRA:
				world.r_wood[i] = rng.range_int(1, 7)
				world.r_food[i] = rng.range_int(1, 4)
			Defs.Terrain.DESERT:
				world.r_food[i] = rng.range_int(0, 2)
			Defs.Terrain.MOUNTAIN:
				world.r_stone[i] = rng.range_int(80, 170)
				if rng.chance(0.48):
					world.r_iron[i] = rng.range_int(14, 55)
			Defs.Terrain.ROCK:
				world.r_stone[i] = rng.range_int(40, 95)
				if rng.chance(0.34):
					world.r_iron[i] = rng.range_int(8, 30)
			Defs.Terrain.SNOW:
				world.r_stone[i] = rng.range_int(18, 55)
				world.r_food[i] = rng.range_int(0, 2)
		if world.r_wood[i] > 0:
			world.r_wood[i] = int(world.r_wood[i] * (0.75 + world.fertility[i] / 200.0))
		world.r_food[i] = int(world.r_food[i] * (0.6 + world.fertility[i] / 100.0))

static func _adjacent_to_water(world: World, i: int) -> bool:
	var x := i % world.w
	var y := i / world.w
	if world.in_bounds(x - 1, y) and world.is_water((y) * world.w + x - 1):
		return true
	if world.in_bounds(x + 1, y) and world.is_water((y) * world.w + x + 1):
		return true
	if world.in_bounds(x, y - 1) and world.is_water((y - 1) * world.w + x):
		return true
	if world.in_bounds(x, y + 1) and world.is_water((y + 1) * world.w + x):
		return true
	return false

static func _score_spawn_sites(world: World, rng: SimRng) -> void:
	var scored := PackedInt32Array()
	var scores := PackedFloat32Array()
	var n := world.w * world.h
	for i in n:
		if world.is_water(i) or not world.walkable(i):
			continue
		var t := int(world.terrain[i])
		if t == Defs.Terrain.MOUNTAIN or t == Defs.Terrain.SNOW:
			continue
		var walk_area := 0
		var forest_near := 0
		var stone_near := 0
		var water_near := 99
		for r in range(1, 4):
			for j in world.ring(i, r):
				if not world.walkable(j):
					continue
				walk_area += 1
				if int(world.terrain[j]) == Defs.Terrain.FOREST:
					forest_near += 1
				if int(world.terrain[j]) == Defs.Terrain.MOUNTAIN or int(world.terrain[j]) == Defs.Terrain.ROCK:
					stone_near += 1
		for j in world.ring(i, 5):
			if world.is_water(j):
				var d := maxi(abs(j % world.w - i % world.w), abs(j / world.w - i / world.w))
				water_near = mini(water_near, d)
		if walk_area < 18:
			continue
		if water_near > 5:
			continue
		var score := world.fertility[i] * 0.9 + minf(forest_near, 30) * 1.6 + minf(stone_near, 20) * 1.2
		score += (6 - water_near) * 4.0 + walk_area * 0.5 + rng.next_float() * 6.0
		scored.append(i)
		scores.append(score)
	var order := range(scored.size())
	order.sort_custom(func(a, b): return scores[a] > scores[b])
	var site_list := PackedInt32Array()
	for k in order.size():
		site_list.append(scored[order[k]])
		if site_list.size() >= 600:
			break
	world.spawn_sites = site_list
