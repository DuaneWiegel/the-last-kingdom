class_name Settlement
extends RefCounted

const STRUCT_KINDS := 13

var id: int = -1
var name := ""
var cx := 0
var cy := 0
var kingdom := -1
var founded_tick := 0
var destroyed := false
var radius := 2
var pop := 0
var adults := 0
var children := 0
var homeless := 0

var stock := PackedFloat32Array([90.0, 60.0, 30.0, 8.0])
var production := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var consumption := 0.0
var food_security := 1.0
var soil := 1.0
var counts := PackedInt32Array()
var structures := PackedInt32Array()
var build_type := Defs.Struct.NONE
var build_progress := 0.0
var build_plan_index := 0
var materials_paid := false
var build_stall := 0

var happiness := 55.0
var stability := 60.0
var culture := 0.0
var prestige := 0.0
var defense := 0.0
var wealth := 0.0
var techs := {}
var tech_mask := 0
var tech_points := 0.0
var food_mult := 1.0
var build_mult := 1.0
var army_mult := 1.0
var unrest := 0
var famine_ticks := 0
var last_birth_tick := 0
var last_migration_tick := 0
var last_expansion_tick := -999
var war_pressure := 0.0
var threat := 0.0

var members := PackedInt32Array()
var owned_tiles := PackedInt32Array()
var tiles_food := PackedInt32Array()
var tiles_wood := PackedInt32Array()
var tiles_stone := PackedInt32Array()
var tiles_iron := PackedInt32Array()
var claims := {}
var agent_tile := {}

func _init(p_id: int = -1, p_name: String = "", p_cx: int = 0, p_cy: int = 0) -> void:
	id = p_id
	name = p_name
	cx = p_cx
	cy = p_cy
	counts.resize(STRUCT_KINDS)
	counts.fill(0)

func center_tile(world: World) -> int:
	return world.idx(cx, cy)

func housing_capacity() -> int:
	return 4 + counts[Defs.Struct.HOUSE] * 4 + counts[Defs.Struct.BARRACKS] * 2

func storage_cap(res: int) -> float:
	match res:
		Defs.Res.FOOD:
			return 140.0 + counts[Defs.Struct.GRANARY] * 220.0
		Defs.Res.WOOD:
			return 120.0 + counts[Defs.Struct.HOUSE] * 3.0
		Defs.Res.STONE:
			return 120.0
		_:
			return 90.0

func desired_radius() -> int:
	if pop < 8:
		return 2
	if pop < 18:
		return 3
	if pop < 32:
		return 4
	if pop < 55:
		return 5
	if pop < 90:
		return 6
	if pop < 140:
		return 7
	return 8

func has_tech(tid: String) -> bool:
	return techs.has(tid)

func tech_index(tid: String) -> int:
	for i in Defs.TECHS.size():
		if String(Defs.TECHS[i]["id"]) == tid:
			return i
	return -1

func learn_tech(tid: String) -> void:
	techs[tid] = true
	var idx := tech_index(tid)
	if idx >= 0:
		tech_mask |= 1 << idx
	recompute_tech_effects()

func knows_mask(idx: int) -> bool:
	return idx >= 0 and (tech_mask & (1 << idx)) != 0

func recompute_tech_effects() -> void:
	food_mult = 1.0
	if knows_mask(tech_index("agriculture")):
		food_mult *= 1.25
	if knows_mask(tech_index("irrigation")):
		food_mult *= 1.2
	build_mult = 1.3 if knows_mask(tech_index("masonry")) else 1.0
	army_mult = 1.0
	if knows_mask(tech_index("bronze")):
		army_mult += 0.3
	if knows_mask(tech_index("siege")):
		army_mult += 0.15

func add_stock(res: int, amount: float) -> void:
	stock[res] = minf(storage_cap(res), stock[res] + amount)

func take_stock(res: int, amount: float) -> float:
	var taken: float = minf(stock[res], amount)
	stock[res] -= taken
	return taken

func rebuild_territory(world: World) -> void:
	for t in owned_tiles:
		if world.owner_sid[t] == id:
			world.owner_sid[t] = -1
			world.owner_kid[t] = -1
	owned_tiles.clear()
	radius = desired_radius()
	var center := center_tile(world)
	for t in world.ring(center, radius):
		if world.is_water(t):
			continue
		if world.owner_sid[t] != -1 and world.owner_sid[t] != id:
			continue
		world.owner_sid[t] = id
		world.owner_kid[t] = kingdom
		owned_tiles.append(t)
	claims.clear()
	agent_tile.clear()
	rebuild_work_lists(world)

func release_all_tiles(world: World) -> void:
	for t in owned_tiles:
		if world.owner_sid[t] == id:
			world.owner_sid[t] = -1
			world.owner_kid[t] = -1
	owned_tiles.clear()
	claims.clear()
	agent_tile.clear()

func set_kingdom(world: World, kid: int) -> void:
	kingdom = kid
	for t in owned_tiles:
		world.owner_kid[t] = kid

func rebuild_work_lists(world: World) -> void:
	tiles_food.resize(0)
	tiles_wood.resize(0)
	tiles_stone.resize(0)
	tiles_iron.resize(0)
	for t in owned_tiles:
		if world.r_food[t] > 0 or world.structure[t] == Defs.Struct.FARM:
			tiles_food.append(t)
		if world.r_wood[t] > 0:
			tiles_wood.append(t)
		if world.r_stone[t] > 0:
			tiles_stone.append(t)
		if world.r_iron[t] > 0:
			tiles_iron.append(t)

func tile_list_for(kind: int) -> PackedInt32Array:
	match kind:
		Defs.Res.FOOD:
			return tiles_food
		Defs.Res.WOOD:
			return tiles_wood
		Defs.Res.STONE:
			return tiles_stone
		_:
			return tiles_iron

func claim_tile(kind: int, agent_id: int) -> int:
	if agent_tile.has(agent_id):
		return agent_tile[agent_id]
	var pool := tile_list_for(kind)
	var best_tile := -1
	var best_amount := -1.0
	for t in pool:
		if claims.has(t):
			continue
		var amount := 0.0
		match kind:
			Defs.Res.FOOD:
				amount = world_food_at(t)
			Defs.Res.WOOD:
				amount = _wood_amount(t)
			Defs.Res.STONE:
				amount = _stone_amount(t)
			_:
				amount = _iron_amount(t)
		if amount > best_amount:
			best_amount = amount
			best_tile = t
	if best_tile >= 0:
		claims[best_tile] = agent_id
		agent_tile[agent_id] = best_tile
	return best_tile

var _world_ref: World

func bind_world(world: World) -> void:
	_world_ref = world

func world_food_at(t: int) -> float:
	if _world_ref == null:
		return 0.0
	if _world_ref.structure[t] == Defs.Struct.FARM:
		return 100.0
	return float(_world_ref.r_food[t])

func _wood_amount(t: int) -> float:
	return float(_world_ref.r_wood[t]) if _world_ref != null else 0.0

func _stone_amount(t: int) -> float:
	return float(_world_ref.r_stone[t]) if _world_ref != null else 0.0

func _iron_amount(t: int) -> float:
	return float(_world_ref.r_iron[t]) if _world_ref != null else 0.0

func release_agent(agent_id: int) -> void:
	if agent_tile.has(agent_id):
		var t: int = agent_tile[agent_id]
		claims.erase(t)
		agent_tile.erase(agent_id)

func has_structure_at(t: int) -> bool:
	return _world_ref != null and _world_ref.structure[t] != Defs.Struct.NONE

func place_structure(world: World, kind: int) -> int:
	var best_tile := -1
	var best_score := -1e9
	var center := center_tile(world)
	var cx_t := center % world.w
	var cy_t := center / world.w
	for t in owned_tiles:
		if world.structure[t] != Defs.Struct.NONE:
			continue
		if t == center:
			continue
		var tt := int(world.terrain[t])
		if tt == Defs.Terrain.OCEAN or tt == Defs.Terrain.SHALLOW:
			continue
		var tx := t % world.w
		var ty := t / world.w
		var dist: int = absi(tx - cx_t) + absi(ty - cy_t)
		var score := -float(dist) * 3.0
		match kind:
			Defs.Struct.FARM:
				if tt == Defs.Terrain.MOUNTAIN or tt == Defs.Terrain.SNOW or tt == Defs.Terrain.ROCK:
					continue
				if world.fertility[t] < 38:
					continue
				score += world.fertility[t] * 1.6
			Defs.Struct.QUARRY, Defs.Struct.MINE:
				if tt != Defs.Terrain.MOUNTAIN and tt != Defs.Terrain.ROCK:
					score -= 70.0
				if world.r_stone[t] + world.r_iron[t] <= 0:
					score -= 40.0
			Defs.Struct.LUMBER_CAMP:
				if tt != Defs.Terrain.FOREST:
					score -= 25.0
			_:
				score += 6.0 if dist <= 2 else 0.0
		if score > best_score:
			best_score = score
			best_tile = t
	if best_tile < 0:
		return -1
	world.structure[best_tile] = kind
	structures.append(best_tile)
	counts[kind] += 1
	if kind == Defs.Struct.FARM:
		world.r_food[best_tile] = maxi(world.r_food[best_tile], 40)
		world.fertility[best_tile] = mini(100, world.fertility[best_tile] + 12)
	return best_tile

func choose_build(world: World) -> int:
	var plan := Defs.BUILD_ORDER
	for step in plan.size():
		var idx := (build_plan_index + step) % plan.size()
		var kind: int = plan[idx]
		if kind == Defs.Struct.FARM and counts[Defs.Struct.FARM] >= 4 + int(pop / 6):
			continue
		if kind == Defs.Struct.HOUSE and housing_capacity() > pop + 2:
			continue
		if kind == Defs.Struct.WALL and counts[Defs.Struct.WALL] >= 3:
			continue
		if kind == Defs.Struct.BARRACKS and counts[Defs.Struct.BARRACKS] >= 2:
			continue
		build_plan_index = (idx + 1) % plan.size()
		return kind
	return Defs.Struct.HOUSE

func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"cx": cx,
		"cy": cy,
		"kingdom": kingdom,
		"founded_tick": founded_tick,
		"destroyed": destroyed,
		"radius": radius,
		"pop": pop,
		"adults": adults,
		"children": children,
		"stock": SimSer.enc(stock),
		"production": SimSer.enc(production),
		"consumption": consumption,
		"food_security": food_security,
		"soil": soil,
		"counts": SimSer.enc(counts),
		"structures": SimSer.enc(structures),
		"build_type": build_type,
		"build_progress": build_progress,
		"build_plan_index": build_plan_index,
		"materials_paid": materials_paid,
		"build_stall": build_stall,
		"happiness": happiness,
		"stability": stability,
		"culture": culture,
		"prestige": prestige,
		"defense": defense,
		"wealth": wealth,
		"techs": techs.keys(),
		"tech_mask": tech_mask,
		"tech_points": tech_points,
		"unrest": unrest,
		"famine_ticks": famine_ticks,
		"last_birth_tick": last_birth_tick,
		"last_migration_tick": last_migration_tick,
		"last_expansion_tick": last_expansion_tick,
		"war_pressure": war_pressure,
		"threat": threat,
		"owned_tiles": SimSer.enc(owned_tiles),
	}

static func from_dict(d: Dictionary) -> Settlement:
	var s := Settlement.new(int(d.get("id", -1)), String(d.get("name", "")), int(d.get("cx", 0)), int(d.get("cy", 0)))
	s.kingdom = int(d.get("kingdom", -1))
	s.founded_tick = int(d.get("founded_tick", 0))
	s.destroyed = bool(d.get("destroyed", false))
	s.radius = int(d.get("radius", 2))
	s.pop = int(d.get("pop", 0))
	s.adults = int(d.get("adults", 0))
	s.children = int(d.get("children", 0))
	s.stock = SimSer.f32(d.get("stock", ""), 4)
	s.production = SimSer.f32(d.get("production", ""), 4)
	s.consumption = float(d.get("consumption", 0.0))
	s.food_security = float(d.get("food_security", 1.0))
	s.soil = float(d.get("soil", 1.0))
	s.counts = SimSer.i32(d.get("counts", ""), STRUCT_KINDS)
	s.structures = SimSer.i32(d.get("structures", ""), 0)
	s.build_type = int(d.get("build_type", Defs.Struct.NONE))
	s.build_progress = float(d.get("build_progress", 0.0))
	s.build_plan_index = int(d.get("build_plan_index", 0))
	s.materials_paid = bool(d.get("materials_paid", false))
	s.build_stall = int(d.get("build_stall", 0))
	s.happiness = float(d.get("happiness", 55.0))
	s.stability = float(d.get("stability", 60.0))
	s.culture = float(d.get("culture", 0.0))
	s.prestige = float(d.get("prestige", 0.0))
	s.defense = float(d.get("defense", 0.0))
	s.wealth = float(d.get("wealth", 0.0))
	for tid in d.get("techs", []):
		s.techs[String(tid)] = true
	s.tech_mask = int(d.get("tech_mask", 0))
	s.recompute_tech_effects()
	s.tech_points = float(d.get("tech_points", 0.0))
	s.unrest = int(d.get("unrest", 0))
	s.famine_ticks = int(d.get("famine_ticks", 0))
	s.last_birth_tick = int(d.get("last_birth_tick", 0))
	s.last_migration_tick = int(d.get("last_migration_tick", 0))
	s.last_expansion_tick = int(d.get("last_expansion_tick", -999))
	s.war_pressure = float(d.get("war_pressure", 0.0))
	s.threat = float(d.get("threat", 0.0))
	s.owned_tiles = SimSer.i32(d.get("owned_tiles", ""), 0)
	return s
