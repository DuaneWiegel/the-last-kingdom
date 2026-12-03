class_name World
extends RefCounted

var w: int = 0
var h: int = 0
var seed_value: int = 0
var shape: String = "continents"
var land_tiles: int = 0

var terrain := PackedByteArray()
var elevation := PackedFloat32Array()
var fertility := PackedByteArray()
var r_wood := PackedByteArray()
var r_stone := PackedByteArray()
var r_iron := PackedByteArray()
var r_food := PackedByteArray()
var owner_sid := PackedInt32Array()
var owner_kid := PackedInt32Array()
var variant := PackedByteArray()
var road := PackedByteArray()
var structure := PackedInt32Array()
var spawn_sites := PackedInt32Array()

func _init(p_w: int = 0, p_h: int = 0) -> void:
	if p_w > 0 and p_h > 0:
		resize(p_w, p_h)

func resize(p_w: int, p_h: int) -> void:
	w = p_w
	h = p_h
	var n := w * h
	terrain.resize(n)
	elevation.resize(n)
	fertility.resize(n)
	r_wood.resize(n)
	r_stone.resize(n)
	r_iron.resize(n)
	r_food.resize(n)
	owner_sid.resize(n)
	owner_kid.resize(n)
	variant.resize(n)
	road.resize(n)
	structure.resize(n)
	owner_sid.fill(-1)
	owner_kid.fill(-1)
	structure.fill(Defs.Struct.NONE)

func idx(x: int, y: int) -> int:
	return y * w + x

func x_of(i: int) -> int:
	return i % w

func y_of(i: int) -> int:
	return i / w

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h

func in_bounds_idx(i: int) -> bool:
	return i >= 0 and i < w * h

func is_water(i: int) -> bool:
	var t := terrain[i]
	return t == Defs.Terrain.OCEAN or t == Defs.Terrain.SHALLOW

func is_land(i: int) -> bool:
	return not is_water(i)

func walkable(i: int) -> bool:
	return in_bounds_idx(i) and Defs.is_walkable_terrain(terrain[i])

func walkable_xy(x: int, y: int) -> bool:
	return in_bounds(x, y) and walkable(idx(x, y))

func move_cost(i: int) -> float:
	return Defs.TERRAIN_MOVE_COST[terrain[i]] * (0.65 if road[i] > 0 else 1.0)

func neighbors4(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := i % w
	var y := i / w
	if y > 0:
		out.append(i - w)
	if y < h - 1:
		out.append(i + w)
	if x > 0:
		out.append(i - 1)
	if x < w - 1:
		out.append(i + 1)
	return out

func ring(i: int, radius: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := i % w
	var y := i / w
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius + 1:
				continue
			var nx := x + dx
			var ny := y + dy
			if in_bounds(nx, ny):
				out.append(ny * w + nx)
	return out

func count_terrain() -> Dictionary:
	var counts := {}
	for t in Defs.TERRAIN_COUNT:
		counts[t] = 0
	for i in w * h:
		counts[int(terrain[i])] += 1
	return counts

func nearest_water_distance(i: int, max_radius: int = 12) -> int:
	var cx := i % w
	var cy := i / w
	for r in range(1, max_radius + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var nx := cx + dx
				var ny := cy + dy
				if in_bounds(nx, ny) and is_water(ny * w + nx):
					return r
	return max_radius + 1

func owner_kingdom_at(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return -1
	return owner_kid[idx(x, y)]

func reset_ownership() -> void:
	owner_sid.fill(-1)
	owner_kid.fill(-1)

func to_dict() -> Dictionary:
	return {
		"w": w,
		"h": h,
		"seed_value": seed_value,
		"shape": shape,
		"land_tiles": land_tiles,
		"terrain": Marshalls.raw_to_base64(terrain),
		"elevation": Marshalls.raw_to_base64(elevation.to_byte_array()),
		"fertility": Marshalls.raw_to_base64(fertility),
		"r_wood": Marshalls.raw_to_base64(r_wood),
		"r_stone": Marshalls.raw_to_base64(r_stone),
		"r_iron": Marshalls.raw_to_base64(r_iron),
		"r_food": Marshalls.raw_to_base64(r_food),
		"owner_sid": Marshalls.raw_to_base64(owner_sid.to_byte_array()),
		"owner_kid": Marshalls.raw_to_base64(owner_kid.to_byte_array()),
		"variant": Marshalls.raw_to_base64(variant),
		"road": Marshalls.raw_to_base64(road),
		"structure": Marshalls.raw_to_base64(structure.to_byte_array()),
		"spawn_sites": Marshalls.raw_to_base64(spawn_sites.to_byte_array()),
	}

static func from_dict(d: Dictionary) -> World:
	var world := World.new(int(d.get("w", 0)), int(d.get("h", 0)))
	world.seed_value = int(d.get("seed_value", 0))
	world.shape = String(d.get("shape", "continents"))
	world.land_tiles = int(d.get("land_tiles", 0))
	world.terrain = Marshalls.base64_to_raw(String(d.get("terrain", "")))
	world.elevation = _to_f32(String(d.get("elevation", "")))
	world.fertility = Marshalls.base64_to_raw(String(d.get("fertility", "")))
	world.r_wood = Marshalls.base64_to_raw(String(d.get("r_wood", "")))
	world.r_stone = Marshalls.base64_to_raw(String(d.get("r_stone", "")))
	world.r_iron = Marshalls.base64_to_raw(String(d.get("r_iron", "")))
	world.r_food = Marshalls.base64_to_raw(String(d.get("r_food", "")))
	var n := world.w * world.h
	world.owner_sid = _to_i32(String(d.get("owner_sid", "")), n)
	world.owner_kid = _to_i32(String(d.get("owner_kid", "")), n)
	world.variant = Marshalls.base64_to_raw(String(d.get("variant", "")))
	world.road = Marshalls.base64_to_raw(String(d.get("road", "")))
	world.structure = _to_i32(String(d.get("structure", "")), n)
	world.spawn_sites = Marshalls.base64_to_raw(String(d.get("spawn_sites", ""))).to_int32_array()
	return world

static func _to_f32(b64: String) -> PackedFloat32Array:
	if b64.is_empty():
		return PackedFloat32Array()
	return Marshalls.base64_to_raw(b64).to_float32_array()

static func _to_i32(b64: String, expected: int) -> PackedInt32Array:
	if b64.is_empty():
		var empty := PackedInt32Array()
		empty.resize(expected)
		return empty
	return Marshalls.base64_to_raw(b64).to_int32_array()
