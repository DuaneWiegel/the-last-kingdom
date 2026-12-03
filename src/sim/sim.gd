class_name Sim
extends RefCounted

signal ticked(tick: int)
signal logged(entry: Dictionary)

const SAVE_VERSION := 3

const FOOD_ADULT := 0.26
const FOOD_CHILD := 0.14
const FOOD_SOLDIER := 0.05
const FARM_YIELD := 1.35
const WILD_YIELD := 0.85
const BASE_YIELD := 0.55
const WOOD_YIELD := 0.32
const STONE_YIELD := 0.22
const IRON_YIELD := 0.10
const BIRTH_RATE := 0.00075
const MAX_SETTLEMENTS := 80
const BUILD_LABOR_RATE := 1.5
const START_STOCK := [165.0, 80.0, 30.0, 4.0]
const NEIGHBOR_DX := [0, 1, 1, 1, 0, -1, -1, -1]
const NEIGHBOR_DY := [-1, -1, 0, 1, 1, 1, 0, -1]

var world: World
var agents: AgentPool
var path: PathCache
var settlements: Array[Settlement] = []
var kingdoms: Array[Kingdom] = []
var chronicle: Chronicle
var rng: SimRng
var modifiers: Array[Dictionary] = []

var tick: int = 0
var world_seed: int = 0
var size_preset: String = "medium"
var shape: String = "continents"
var birth_total: int = 0
var death_total: int = 0
var conquest_total: int = 0
var war_total: int = 0
var interval_births: int = 0
var interval_deaths: int = 0

var profile_enabled := false
var profile_us := PackedFloat32Array()

var dirty_tiles := PackedInt32Array()
var dirty_all := true
var _dirty_seen := {}

func _init() -> void:
	rng = SimRng.new(1)
	chronicle = Chronicle.new()
	agents = AgentPool.new()

static func create(p_seed: int, preset: String = "medium", world_shape: String = "continents", start_settlements: int = 1) -> Sim:
	var sim := Sim.new()
	sim.generate(p_seed, preset, world_shape, start_settlements)
	return sim

func generate(p_seed: int, preset: String = "medium", world_shape: String = "continents", start_settlements: int = 1) -> void:
	world_seed = p_seed
	size_preset = preset
	shape = world_shape
	var size := WorldGen.size_for_preset(preset)
	world = WorldGen.generate(p_seed, size.x, size.y, world_shape)
	path = PathCache.new(world)
	agents = AgentPool.new()
	rng = SimRng.new(p_seed ^ 0x2C1B3C6D)
	settlements.clear()
	kingdoms.clear()
	chronicle = Chronicle.new()
	modifiers.clear()
	tick = 0
	birth_total = 0
	death_total = 0
	conquest_total = 0
	war_total = 0
	interval_births = 0
	interval_deaths = 0
	dirty_tiles.clear()
	_dirty_seen.clear()
	dirty_all = true
	chronicle.add(0, Defs.Ev.WORLD, "The world of Genesis takes shape. Seed %d, %s, %d by %d leagues." % [p_seed, world_shape, world.w, world.h], 3)
	var sites := _choose_start_sites(maxi(1, start_settlements))
	for site in sites:
		_found_initial_settlement(site)
	_sample_stats()

func _choose_start_sites(count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var candidates: PackedInt32Array = world.spawn_sites
	for t in candidates:
		var ok := true
		for chosen in out:
			var dx: int = absi((t % world.w) - (chosen % world.w))
			var dy: int = absi((t / world.w) - (chosen / world.w))
			var d := dx + dy
			if d < 15:
				ok = false
				break
			if out.size() >= 1 and absi(d - 22) > 10:
				ok = false
				break
		if ok:
			out.append(t)
		if out.size() >= count:
			break
	if out.is_empty():
		out.append(candidates[0] if not candidates.is_empty() else world.idx(world.w / 2, world.h / 2))
	return out

func _found_initial_settlement(tile: int) -> void:
	var s := found_settlement(tile, PackedInt32Array(), -1, "The first settlers gather here.")
	if s == null:
		return
	s.stock[Defs.Res.FOOD] = minf(START_STOCK[0], s.storage_cap(Defs.Res.FOOD))
	s.stock[Defs.Res.WOOD] = minf(START_STOCK[1], s.storage_cap(Defs.Res.WOOD))
	s.stock[Defs.Res.STONE] = minf(START_STOCK[2], s.storage_cap(Defs.Res.STONE))
	s.stock[Defs.Res.IRON] = minf(START_STOCK[3], s.storage_cap(Defs.Res.IRON))
	var positions := _spawn_spots(s, 12)
	var roster := [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 5]
	for i in roster.size():
		var spot: int = positions[i % positions.size()]
		var age := 0.0
		match int(roster[i]):
			0:
				age = rng.range_float(18.0, 27.0)
			1:
				age = rng.range_float(24.0, 34.0)
			2:
				age = rng.range_float(8.0, 13.0)
			3:
				age = rng.range_float(1.0, 7.0)
			4:
				age = rng.range_float(44.0, 52.0)
			_:
				age = rng.range_float(15.0, 20.0)
		var id := agents.spawn(s.id, -1, spot % world.w, spot / world.w, age, rng, tick)
		if id >= 0:
			agents.health[id] = rng.range_float(80.0, 100.0)
			agents.prestige[id] = rng.range_float(0.0, 14.0)
	s.place_structure(world, Defs.Struct.HOUSE)
	s.place_structure(world, Defs.Struct.FARM)
	s.rebuild_territory(world)
	s.pop = agents.active.size()
	s.happiness = 62.0

func _spawn_spots(s: Settlement, count: int) -> PackedInt32Array:
	var spots := PackedInt32Array()
	var center := s.center_tile(world)
	var tries := 0
	while spots.size() < count and tries < 400:
		tries += 1
		var t := center
		var r := rng.range_int(0, 2)
		if r > 0:
			var ring := world.ring(center, r)
			if not ring.is_empty():
				t = ring[rng.range_int(0, ring.size() - 1)]
		if world.walkable(t):
			spots.append(t)
	if spots.is_empty():
		spots.append(center)
	return spots

func _settle(sid: int) -> Settlement:
	if sid < 0 or sid >= settlements.size():
		return null
	var s := settlements[sid]
	return null if s.destroyed else s

func _kingdom(kid: int) -> Kingdom:
	if kid < 0 or kid >= kingdoms.size():
		return null
	var k := kingdoms[kid]
	return null if k.collapsed else k

func active_settlements() -> Array[Settlement]:
	var out: Array[Settlement] = []
	for s in settlements:
		if not s.destroyed:
			out.append(s)
	return out

func active_kingdoms() -> Array[Kingdom]:
	var out: Array[Kingdom] = []
	for k in kingdoms:
		if not k.collapsed:
			out.append(k)
	return out

func total_population() -> int:
	return agents.population()

func war_count() -> int:
	var c := 0
	for k in kingdoms:
		if not k.collapsed:
			c += k.wars.size()
	return c / 2

func found_settlement(tile: int, founders: PackedInt32Array, parent_kingdom: int, reason: String) -> Settlement:
	if not world.walkable(tile):
		return null
	var x := tile % world.w
	var y := tile / world.w
	if _settlement_near(x, y, 6) != null:
		return null
	var s := Settlement.new(settlements.size(), _unique_settlement_name(), x, y)
	s.founded_tick = tick
	s.bind_world(world)
	settlements.append(s)
	if parent_kingdom >= 0 and _kingdom(parent_kingdom) != null:
		var k := kingdoms[parent_kingdom]
		s.kingdom = parent_kingdom
		k.add_settlement(s.id)
	s.rebuild_territory(world)
	s.happiness = 58.0
	s.stability = 65.0
	for id in founders:
		if agents.is_alive(id):
			agents.sid[id] = s.id
			agents.kid[id] = s.kingdom
			agents.x[id] = x
			agents.y[id] = y
			agents.goal[id] = -1
			agents.work_tile[id] = -1
			agents.state[id] = Defs.St.Idle
			s.members.append(id)
	s.pop = s.members.size()
	if world.fertility[tile] >= 36:
		s.place_structure(world, Defs.Struct.FARM)
	if s.members.size() >= 3:
		s.place_structure(world, Defs.Struct.HOUSE)
	s.rebuild_territory(world)
	_mark_dirty_radius(x, y, s.radius + 1)
	chronicle.add(tick, Defs.Ev.SETTLEMENT, "%s is founded. %s" % [s.name, reason], 3 if founders.is_empty() else 2, x, y, s.id, s.kingdom)
	if parent_kingdom >= 0:
		chronicle.add(tick, Defs.Ev.SETTLEMENT, "%s settles the frontier under the banner of %s." % [s.name, kingdoms[parent_kingdom].name], 1, x, y, s.id, parent_kingdom)
	return s

func _unique_settlement_name() -> String:
	for attempt in 40:
		var n: String = Defs.SETTLEMENT_PREFIX[rng.range_int(0, Defs.SETTLEMENT_PREFIX.size() - 1)]
		n += Defs.SETTLEMENT_SUFFIX[rng.range_int(0, Defs.SETTLEMENT_SUFFIX.size() - 1)]
		var used := false
		for s in settlements:
			if s.name == n:
				used = true
				break
		if not used:
			return n
	return "Nameless"

func _settlement_near(x: int, y: int, radius: int) -> Settlement:
	var best: Settlement = null
	var best_d := 1 << 30
	for s in settlements:
		if s.destroyed:
			continue
		var d: int = abs(s.cx - x) + abs(s.cy - y)
		if d <= radius and d < best_d:
			best_d = d
			best = s
	return best

func settlement_at_tile(tile: int) -> Settlement:
	if tile < 0 or tile >= world.w * world.h:
		return null
	var sid := world.owner_sid[tile]
	return _settle(sid)

func nearest_settlement(x: int, y: int, max_dist: int = 1 << 30) -> Settlement:
	var best: Settlement = null
	var best_d := max_dist
	for s in settlements:
		if s.destroyed:
			continue
		var d: int = abs(s.cx - x) + abs(s.cy - y)
		if d < best_d:
			best_d = d
			best = s
	return best

func agent_at_tile(tile: int) -> int:
	for id in agents.active:
		if agents.alive[id] and agents.x[id] == tile % world.w and agents.y[id] == tile / world.w:
			return id
	return -1

func step_many(count: int) -> void:
	for i in count:
		step()

func step() -> void:
	tick += 1
	if not profile_enabled:
		_regrow()
		_refresh_members()
		_tick_settlements()
		_tick_agents()
		agents.compact()
		_tick_kingdoms()
		if tick % 24 == 0:
			_tick_diplomacy()
		if tick % 9 == 0:
			_tick_wars()
		if tick % 12 == 0:
			_tick_pioneers()
			_sample_stats()
		_tick_modifiers()
		_tick_random_events()
		_cleanup()
		ticked.emit(tick)
		return
	if profile_us.size() != 16:
		profile_us.resize(16)
		profile_us.fill(0.0)
	var t0 := Time.get_ticks_usec()
	_regrow()
	var t1 := Time.get_ticks_usec()
	_refresh_members()
	var t2 := Time.get_ticks_usec()
	_tick_settlements()
	var t3 := Time.get_ticks_usec()
	_tick_agents()
	var t4 := Time.get_ticks_usec()
	agents.compact()
	var t5 := Time.get_ticks_usec()
	_tick_kingdoms()
	var t6 := Time.get_ticks_usec()
	if tick % 24 == 0:
		_tick_diplomacy()
	var t7 := Time.get_ticks_usec()
	if tick % 12 == 0:
		_tick_wars()
	var t8 := Time.get_ticks_usec()
	if tick % 12 == 0:
		_tick_pioneers()
		_sample_stats()
	var t9 := Time.get_ticks_usec()
	_tick_modifiers()
	if tick % 1 == 0:
		_tick_random_events()
	_cleanup()
	var t10 := Time.get_ticks_usec()
	profile_us[0] += float(t1 - t0)
	profile_us[1] += float(t2 - t1)
	profile_us[2] += float(t3 - t2)
	profile_us[3] += float(t4 - t3)
	profile_us[4] += float(t5 - t4)
	profile_us[5] += float(t6 - t5)
	profile_us[6] += float(t7 - t6)
	profile_us[7] += float(t8 - t7)
	profile_us[8] += float(t9 - t8)
	profile_us[9] += float(t10 - t9)
	ticked.emit(tick)

func _regrow() -> void:
	var terrain := world.terrain
	var r_wood := world.r_wood
	var r_stone := world.r_stone
	var r_food := world.r_food
	var r_iron := world.r_iron
	var fert := world.fertility
	var n := world.w * world.h
	for i in range(tick & 7, n, 8):
		var t := terrain[i]
		if t == Defs.Terrain.FOREST or t == Defs.Terrain.SWAMP:
			if r_wood[i] < 120:
				r_wood[i] = mini(120, r_wood[i] + 8)
		elif t == Defs.Terrain.GRASS and r_wood[i] > 0 and r_wood[i] < 20:
			r_wood[i] = mini(20, r_wood[i] + 8)
		if r_stone[i] > 0 and r_stone[i] < 200:
			r_stone[i] += 1
		if r_iron[i] > 0 and r_iron[i] < 80:
			r_iron[i] += 1
		if r_food[i] < 15 + fert[i] / 4:
			r_food[i] = mini(255, r_food[i] + 4)

func _refresh_members() -> void:
	for s in settlements:
		if s.destroyed:
			continue
		s.members.resize(0)
		s.production.fill(0.0)
		s.consumption = 0.0
	for id in agents.active:
		if agents.alive[id] == 0:
			continue
		var sid := agents.sid[id]
		if sid >= 0 and sid < settlements.size() and not settlements[sid].destroyed:
			settlements[sid].members.append(id)
func _tick_settlements() -> void:
	for s in settlements:
		if s.destroyed:
			continue
		s.pop = s.members.size()
		s.adults = 0
		s.children = 0
		for id in s.members:
			if agents.age[id] >= AgentPool.ADULT_AGE:
				s.adults += 1
			else:
				s.children += 1
		if s.pop == 0:
			_destroy_settlement(s, "abandoned")
			continue
		_assign_roles(s)
		_tick_build(s)
		_update_mood(s)
		_update_soil(s)
		_update_territory(s)
		_births(s)
		_migrations(s)
		_assimilate(s)
		_expansion(s)
		_research(s)
		_market_trade(s)

func _market_trade(s: Settlement) -> void:
	if s.counts[Defs.Struct.MARKET] > 0:
		s.wealth += float(s.counts[Defs.Struct.MARKET]) * 0.02
		if _kingdom(s.kingdom) != null:
			kingdoms[s.kingdom].treasury += 0.01

func _assign_roles(s: Settlement) -> void:
	var adults_list := PackedInt32Array()
	var role_counts := PackedInt32Array()
	role_counts.resize(Defs.Role.size())
	for id in s.members:
		if agents.age[id] < AgentPool.ADULT_AGE:
			if agents.role[id] != Defs.Role.CHILD:
				agents.role[id] = Defs.Role.CHILD
				_release_tile(s, id)
			continue
		if agents.role[id] == Defs.Role.CHILD:
			agents.role[id] = Defs.Role.NONE
		adults_list.append(id)
		role_counts[agents.role[id]] += 1
	var targets := PackedInt32Array()
	targets.resize(Defs.Role.size())
	var consumption: float = maxf(s.consumption, float(s.pop) * 0.26)
	var farmers := int(ceil(consumption / 1.0)) + 1
	if s.adults < 5:
		farmers = maxi(1, s.adults - 1)
	targets[Defs.Role.FARMER] = mini(farmers, s.adults)
	var at_war := _kingdom_at_war(s.kingdom)
	var soldiers := 0
	if at_war:
		soldiers = int(ceil(float(s.adults) * 0.18))
	elif s.threat > 0.5:
		soldiers = 1
	targets[Defs.Role.SOLDIER] = mini(soldiers, maxi(0, s.adults - 3))
	targets[Defs.Role.BUILDER] = 0 if s.adults < 6 else (2 if s.pop > 22 else 1)
	targets[Defs.Role.WOODCUTTER] = 0 if s.adults < 4 else (2 if s.stock[Defs.Res.WOOD] < 45.0 else 1)
	if s.adults < 7:
		targets[Defs.Role.WOODCUTTER] = mini(1, maxi(0, s.adults - 2))
	targets[Defs.Role.QUARRYMAN] = 1 if (s.adults >= 9 and s.stock[Defs.Res.STONE] < 90.0) else 0
	targets[Defs.Role.MINER] = 1 if (s.adults >= 12 and (s.counts[Defs.Struct.MINE] > 0 or s.counts[Defs.Struct.QUARRY] > 0) and s.stock[Defs.Res.IRON] < 60.0) else 0
	targets[Defs.Role.SCHOLAR] = 1 if (s.adults >= 14 and s.counts[Defs.Struct.TEMPLE] > 0) else 0
	targets[Defs.Role.LEADER] = role_counts[Defs.Role.LEADER]
	var total := 0
	for r in range(Defs.Role.CHILD, Defs.Role.size()):
		total += targets[r]
	if total > s.adults:
		var excess := total - s.adults
		for r in [Defs.Role.SCHOLAR, Defs.Role.MINER, Defs.Role.QUARRYMAN, Defs.Role.BUILDER, Defs.Role.WOODCUTTER]:
			if excess <= 0:
				break
			var cut: int = mini(targets[r], excess)
			targets[r] -= cut
			excess -= cut
	var idle := PackedInt32Array()
	for id in adults_list:
		if agents.role[id] == Defs.Role.NONE or agents.role[id] == Defs.Role.IDLE:
			idle.append(id)
	for role in [Defs.Role.FARMER, Defs.Role.BUILDER, Defs.Role.WOODCUTTER, Defs.Role.QUARRYMAN, Defs.Role.MINER, Defs.Role.SOLDIER, Defs.Role.SCHOLAR]:
		var target: int = targets[role]
		var current: int = role_counts[role]
		while current < target and not idle.is_empty():
			var id: int = idle[idle.size() - 1]
			idle.resize(idle.size() - 1)
			if agents.role[id] == role:
				continue
			if role != Defs.Role.BUILDER and role != Defs.Role.SOLDIER:
				var kind := _res_for_role(role)
				if s.tile_list_for(kind).is_empty():
					continue
			_release_tile(s, id)
			agents.role[id] = role
			agents.work_tile[id] = -1
			agents.state[id] = Defs.St.Idle
			agents.cooldown[id] = 0
			current += 1
		for id in adults_list:
			if current <= target:
				break
			if agents.role[id] == role:
				_release_tile(s, id)
				agents.role[id] = Defs.Role.IDLE
				agents.work_tile[id] = -1
				agents.state[id] = Defs.St.Idle
				current -= 1

func _res_for_role(role: int) -> int:
	match role:
		Defs.Role.FARMER:
			return Defs.Res.FOOD
		Defs.Role.WOODCUTTER:
			return Defs.Res.WOOD
		Defs.Role.QUARRYMAN:
			return Defs.Res.STONE
		Defs.Role.MINER:
			return Defs.Res.IRON
	return Defs.Res.FOOD

func _release_tile(s: Settlement, id: int) -> void:
	s.release_agent(id)
	agents.work_tile[id] = -1

func _tick_build(s: Settlement) -> void:
	if s.build_type == Defs.Struct.NONE:
		s.build_type = s.choose_build(world)
		s.build_progress = 0.0
		s.materials_paid = false
	if not s.materials_paid:
		var kind := s.build_type
		if s.stock[Defs.Res.WOOD] >= Defs.STRUCT_WOOD[kind] and s.stock[Defs.Res.STONE] >= Defs.STRUCT_STONE[kind]:
			s.stock[Defs.Res.WOOD] -= Defs.STRUCT_WOOD[kind]
			s.stock[Defs.Res.STONE] -= Defs.STRUCT_STONE[kind]
			s.materials_paid = true
		else:
			s.build_stall += 1
			if s.build_stall > 90:
				s.build_stall = 0
				s.build_plan_index = (s.build_plan_index + 1) % Defs.BUILD_ORDER.size()
				s.build_type = s.choose_build(world)
				s.build_progress = 0.0
			return
	var builders := 0
	for id in s.members:
		if agents.role[id] == Defs.Role.BUILDER:
			var d: int = abs(agents.x[id] - s.cx) + abs(agents.y[id] - s.cy)
			if d <= 3:
				builders += 1
	if builders <= 0:
		return
	s.build_progress += builders * BUILD_LABOR_RATE * s.build_mult
	if s.build_progress >= float(Defs.STRUCT_LABOR[s.build_type]):
		var placed := s.place_structure(world, s.build_type)
		if placed >= 0:
			_mark_dirty_radius(placed % world.w, placed / world.w, 1)
			if s.build_type in [Defs.Struct.TEMPLE, Defs.Struct.MONUMENT, Defs.Struct.BARRACKS, Defs.Struct.MARKET]:
				chronicle.add(tick, Defs.Ev.SETTLEMENT, "%s completes a %s." % [s.name, Defs.struct_name(s.build_type)], 1, s.cx, s.cy, s.id, s.kingdom)
			if s.build_type == Defs.Struct.FARM:
				s.rebuild_work_lists(world)
				_reset_jobs(s)
		s.build_type = Defs.Struct.NONE
		s.build_progress = 0.0
		s.materials_paid = false
		s.build_stall = 0
		s.build_plan_index = (s.build_plan_index + 1) % Defs.BUILD_ORDER.size()

func _update_mood(s: Settlement) -> void:
	var cap := maxf(1.0, float(s.housing_capacity()))
	var buffer: float = s.stock[Defs.Res.FOOD] / maxf(1.0, s.consumption * 20.0)
	s.food_security = clampf(buffer, 0.0, 2.0)
	if buffer < 0.25:
		s.famine_ticks += 1
	else:
		s.famine_ticks = maxi(0, s.famine_ticks - 2)
	var target := 48.0
	target += minf(22.0, buffer * 22.0)
	target += float(s.counts[Defs.Struct.TEMPLE]) * 5.0
	target += float(s.counts[Defs.Struct.WELL]) * 2.0
	target += float(s.counts[Defs.Struct.MARKET]) * 2.5
	target += float(s.counts[Defs.Struct.MONUMENT]) * 3.5
	target += float(s.counts[Defs.Struct.GRANARY]) * 2.0
	target -= maxf(0.0, float(s.pop) - cap) * 2.2
	target -= minf(18.0, float(s.famine_ticks) * 0.6)
	target -= s.war_pressure * 12.0
	target += minf(8.0, s.culture * 0.03)
	if s.kingdom >= 0 and _kingdom(s.kingdom) != null and kingdoms[s.kingdom].capital == s.id:
		target += 3.0
	s.happiness = lerpf(s.happiness, clampf(target, 0.0, 100.0), 0.12)
	var food_cap := s.storage_cap(Defs.Res.FOOD)
	if s.stock[Defs.Res.FOOD] > food_cap * 0.6:
		s.stock[Defs.Res.FOOD] -= (s.stock[Defs.Res.FOOD] - food_cap * 0.6) * 0.004
	var stability_target := 55.0 + (s.happiness - 50.0) * 0.7 - s.war_pressure * 15.0 - s.unrest * 4.0
	s.stability = lerpf(s.stability, clampf(stability_target, 0.0, 100.0), 0.08)
	s.defense = float(s.counts[Defs.Struct.WALL]) * 4.0 + float(s.counts[Defs.Struct.BARRACKS]) * 1.5
	var guard := 0
	for id in s.members:
		if agents.role[id] == Defs.Role.SOLDIER:
			guard += 1
	s.defense += float(guard) * (1.0 + (s.army_mult - 1.0) * 1.3)
	s.war_pressure = maxf(0.0, s.war_pressure - 0.02)
	if s.famine_ticks == 40:
		chronicle.add(tick, Defs.Ev.DISASTER, "Famine grips %s as the granaries run dry." % s.name, 2, s.cx, s.cy, s.id, s.kingdom)

func _update_soil(s: Settlement) -> void:
	var farmers := 0
	for id in s.members:
		if agents.role[id] == Defs.Role.FARMER:
			farmers += 1
	if farmers > 4:
		s.soil = maxf(0.2, s.soil - 0.00006 * float(farmers))
	else:
		s.soil = minf(1.0, s.soil + 0.00008)

func _update_territory(s: Settlement) -> void:
	if s.desired_radius() != s.radius:
		s.rebuild_territory(world)
		_reset_jobs(s)
		_mark_dirty_radius(s.cx, s.cy, maxi(s.radius, 8))

func _reset_jobs(s: Settlement) -> void:
	s.claims.clear()
	s.agent_tile.clear()
	for id in s.members:
		var role := agents.role[id]
		if role == Defs.Role.FARMER or role == Defs.Role.WOODCUTTER or role == Defs.Role.QUARRYMAN or role == Defs.Role.MINER:
			agents.work_tile[id] = -1
			agents.state[id] = Defs.St.Idle
			agents.cooldown[id] = 0

func _births(s: Settlement) -> void:
	if s.adults < 2:
		return
	var capacity := s.housing_capacity()
	var housing := 1.0 if s.pop < capacity else 0.12
	var buffer: float = s.stock[Defs.Res.FOOD] / maxf(1.0, s.consumption * 20.0)
	var chance: float = float(s.adults) * BIRTH_RATE * (s.happiness / 60.0) * clampf((buffer - 0.3) / 0.9, 0.0, 1.2) * housing
	if not rng.chance(chance):
		return
	if agents.population() >= AgentPool.MAX_AGENTS:
		return
	var spot := s.center_tile(world)
	var id := agents.spawn(s.id, s.kingdom, spot % world.w, spot / world.w, 0.0, rng, tick)
	if id < 0:
		return
	agents.hunger[id] = 20.0
	agents.energy[id] = 90.0
	birth_total += 1
	interval_births += 1
	s.last_birth_tick = tick
	if rng.chance(0.03):
		chronicle.add(tick, Defs.Ev.BIRTH, "%s is born in %s." % [agents.name_of(id), s.name], 1, s.cx, s.cy, s.id, s.kingdom)

func _migrations(s: Settlement) -> void:
	if tick % 24 != 0:
		return
	var pressure := 0.0
	if s.happiness < 36.0:
		pressure += (36.0 - s.happiness) / 36.0
	if s.pop > s.housing_capacity():
		pressure += 0.4
	if s.famine_ticks > 20:
		pressure += 0.5
	if pressure <= 0.0 or s.adults < 8:
		return
	if not rng.chance(pressure * 0.5):
		return
	var emigrants := PackedInt32Array()
	for id in s.members:
		if agents.age[id] < AgentPool.ADULT_AGE or agents.role[id] == Defs.Role.LEADER:
			continue
		if agents.trait_cur[id] > 0.45 and rng.chance(0.3):
			emigrants.append(id)
		if emigrants.size() >= 3:
			break
	if emigrants.is_empty():
		return
	var destination := _best_destination(s)
	for id in emigrants:
		_release_tile(s, id)
		agents.role[id] = Defs.Role.NONE
		if destination != null:
			agents.sid[id] = destination.id
			agents.kid[id] = destination.kingdom
			agents.goal[id] = destination.center_tile(world)
			agents.destination[id] = destination.id
			agents.state[id] = Defs.St.Migrate
			agents.rations[id] = 5.0
		else:
			agents.sid[id] = -1
			agents.kid[id] = -1
			agents.destination[id] = -1
			agents.goal[id] = -1
			agents.state[id] = Defs.St.Migrate
			agents.rations[id] = 6.0
		agents.work_tile[id] = -1
		s.last_migration_tick = tick
	if destination != null:
		chronicle.add(tick, Defs.Ev.MIGRATION, "Settlers leave %s for %s." % [s.name, destination.name], 1, s.cx, s.cy, s.id, s.kingdom)
	else:
		chronicle.add(tick, Defs.Ev.MIGRATION, "Hungry families abandon %s and strike out into the wilds." % s.name, 2, s.cx, s.cy, s.id, s.kingdom)

func _expansion(s: Settlement) -> void:
	if tick % 48 != 0 or s.pop < 36 or s.adults < 22:
		return
	if active_settlements().size() >= MAX_SETTLEMENTS:
		return
	if tick - s.last_expansion_tick < 320:
		return
	if s.stock[Defs.Res.FOOD] < s.consumption * 30.0 or s.happiness < 45.0:
		return
	if not rng.chance(0.55):
		return
	var site := _best_expansion_site(s)
	if site < 0:
		return
	var volunteers := PackedInt32Array()
	for id in s.members:
		if agents.age[id] < AgentPool.ADULT_AGE or agents.role[id] == Defs.Role.LEADER:
			continue
		if agents.health[id] < 55.0:
			continue
		volunteers.append(id)
		if volunteers.size() >= 4:
			break
	if volunteers.size() < 3:
		return
	var child := -1
	for id in s.members:
		if agents.age[id] < AgentPool.ADULT_AGE and rng.chance(0.4):
			child = id
			break
	if child >= 0:
		volunteers.append(child)
	var parent_name := s.name
	var target := found_settlement(site, volunteers, s.kingdom, "Settlers from %s seek new farmland." % parent_name)
	if target == null:
		return
	s.last_expansion_tick = tick
	target.stock[Defs.Res.FOOD] = minf(target.storage_cap(Defs.Res.FOOD), s.stock[Defs.Res.FOOD] * 0.25)
	target.stock[Defs.Res.WOOD] = minf(target.storage_cap(Defs.Res.WOOD), s.stock[Defs.Res.WOOD] * 0.3)
	s.stock[Defs.Res.FOOD] *= 0.75
	s.stock[Defs.Res.WOOD] *= 0.7
	for id in volunteers:
		agents.destination[id] = -1
		agents.goal[id] = -1
		agents.rations[id] = 0.0
		agents.state[id] = Defs.St.Idle
	chronicle.add(tick, Defs.Ev.SETTLEMENT, "%s sends settlers to found %s." % [parent_name, target.name], 2, target.cx, target.cy, target.id, target.kingdom)

func _best_expansion_site(s: Settlement) -> int:
	var best := -1
	var best_score := -1e9
	var center := s.center_tile(world)
	for r in [7, 9, 11, 13, 16, 19]:
		for t in world.ring(center, r):
			if not _expansion_site_ok(t):
				continue
			var score := float(world.fertility[t]) + float(world.r_wood[t]) * 0.3 + float(world.r_stone[t]) * 0.15
			score += rng.next_float() * 8.0
			var rival := _nearest_foreign_settlement(s, t)
			if rival != null:
				var rd: int = absi((t % world.w) - rival.cx) + absi((t / world.w) - rival.cy)
				if rd < 18:
					var amb := 0.5
					var kk := _kingdom(s.kingdom)
					if kk != null:
						amb = kk.expansionism
					score += (18.0 - float(rd)) * amb
			if score > best_score:
				best_score = score
				best = t
		if best >= 0 and best_score > 90.0:
			break
	return best

func _nearest_foreign_settlement(s: Settlement, t: int) -> Settlement:
	var x := t % world.w
	var y := t / world.w
	var best: Settlement = null
	var best_d := 1 << 30
	for other in settlements:
		if other.destroyed or other.id == s.id:
			continue
		if other.kingdom == s.kingdom and s.kingdom >= 0:
			continue
		var d: int = absi(other.cx - x) + absi(other.cy - y)
		if d < best_d:
			best_d = d
			best = other
	return best

func _expansion_site_ok(t: int) -> bool:
	if not world.walkable(t):
		return false
	var tt := int(world.terrain[t])
	if tt == Defs.Terrain.MOUNTAIN or tt == Defs.Terrain.SNOW or tt == Defs.Terrain.DESERT:
		return false
	if world.fertility[t] < 32:
		return false
	if _settlement_near(t % world.w, t / world.w, 7) != null:
		return false
	var walkable_near := 0
	for nb in world.ring(t, 2):
		if world.walkable(nb):
			walkable_near += 1
	return walkable_near >= 12

func _assimilate(s: Settlement) -> void:
	if tick % 24 != 0 or s.pop >= s.housing_capacity() or s.members.size() == 0:
		return
	for id in agents.active:
		if agents.alive[id] == 0 or agents.sid[id] >= 0:
			continue
		if agents.age[id] < AgentPool.ADULT_AGE or agents.health[id] < 35.0:
			continue
		var d: int = absi(agents.x[id] - s.cx) + absi(agents.y[id] - s.cy)
		if d > s.radius + 1:
			continue
		if rng.chance(0.65):
			_join_settlement(id, s)
			agents.kid[id] = s.kingdom
			agents.rations[id] = 0.0

func _best_destination(from: Settlement) -> Settlement:
	var best: Settlement = null
	var best_score := -1e9
	for s in settlements:
		if s.destroyed or s.id == from.id:
			continue
		if s.kingdom >= 0 and from.kingdom >= 0 and s.kingdom != from.kingdom:
			var k := _kingdom(from.kingdom)
			if k != null and k.at_war_with(s.kingdom):
				continue
		var d: int = abs(s.cx - from.cx) + abs(s.cy - from.cy)
		if d > 70:
			continue
		var score: float = s.happiness + float(s.housing_capacity() - s.pop) * 3.0 - float(d) * 0.6
		if score > best_score:
			best_score = score
			best = s
	if best != null and best_score < 30.0:
		return null
	return best

func _research(s: Settlement) -> void:
	var scholars := 0
	for id in s.members:
		if agents.role[id] == Defs.Role.SCHOLAR:
			scholars += 1
	if scholars <= 0:
		return
	var rate := float(scholars) * 0.55 + float(s.counts[Defs.Struct.TEMPLE]) * 0.05 + s.culture * 0.0005
	rate *= 1.0 + s.happiness / 200.0
	s.tech_points += rate
	var next := _next_tech(s)
	if next.is_empty():
		return
	if s.tech_points >= float(next["cost"]):
		s.tech_points = 0.0
		_grant_tech(s, String(next["id"]))

func _next_tech(s: Settlement) -> Dictionary:
	for t in Defs.TECHS:
		var tid := String(t["id"])
		if _has_tech(s, tid):
			continue
		return t
	return {}

func _grant_tech(s: Settlement, tid: String) -> void:
	s.learn_tech(tid)
	var k := _kingdom(s.kingdom)
	if k != null:
		k.techs[tid] = true
		k.prestige += 8.0
	var tech_label := tid
	for t in Defs.TECHS:
		if String(t["id"]) == tid:
			tech_label = String(t["name"])
	chronicle.add(tick, Defs.Ev.TECH, "%s discovers %s." % [s.name, tech_label], 2, s.cx, s.cy, s.id, s.kingdom)
	for other in settlements:
		if other.destroyed or s.kingdom < 0 or other.kingdom != s.kingdom:
			continue
		other.learn_tech(tid)

func _has_tech(s: Settlement, tid: String) -> bool:
	return s.knows_mask(s.tech_index(tid))

func _tick_agents() -> void:
	if not profile_enabled:
		for id in agents.active:
			if agents.alive[id] == 0:
				continue
			var sid := agents.sid[id]
			var s: Settlement = null
			if sid >= 0 and sid < settlements.size():
				s = settlements[sid]
				if s.destroyed:
					s = null
			_tick_agent_vitals(id, s)
			if agents.alive[id] == 0:
				continue
			agents.cooldown[id] -= 1
			if agents.cooldown[id] <= 0:
				agents.cooldown[id] = rng.range_int(3, 7)
				_agent_think(id, s)
			_agent_act(id, s)
		return
	if profile_us.size() != 16:
		profile_us.resize(16)
		profile_us.fill(0.0)
	for id in agents.active:
		if agents.alive[id] == 0:
			continue
		var sid := agents.sid[id]
		var s: Settlement = null
		if sid >= 0 and sid < settlements.size():
			s = settlements[sid]
			if s.destroyed:
				s = null
		var ta := Time.get_ticks_usec()
		_tick_agent_vitals(id, s)
		var tb := Time.get_ticks_usec()
		profile_us[10] += float(tb - ta)
		if agents.alive[id] == 0:
			continue
		agents.cooldown[id] -= 1
		if agents.cooldown[id] <= 0:
			agents.cooldown[id] = rng.range_int(3, 7)
			_agent_think(id, s)
		var tc := Time.get_ticks_usec()
		profile_us[11] += float(tc - tb)
		_agent_act(id, s)
		profile_us[12] += float(Time.get_ticks_usec() - tc)

func _tick_agent_vitals(id: int, s: Settlement) -> void:
	agents.age[id] += 1.0 / float(Defs.TICKS_PER_YEAR)
	agents.prev_x[id] = agents.x[id]
	agents.prev_y[id] = agents.y[id]
	agents.moved[id] = 0
	var need := FOOD_ADULT if agents.age[id] >= AgentPool.ADULT_AGE else FOOD_CHILD
	if agents.role[id] == Defs.Role.SOLDIER:
		need += FOOD_SOLDIER
	if s != null:
		if s.stock[Defs.Res.FOOD] >= need:
			s.stock[Defs.Res.FOOD] -= need
			s.consumption += need
			agents.hunger[id] = maxf(0.0, agents.hunger[id] - 3.0)
		else:
			agents.hunger[id] += 1.35
	else:
		if agents.rations[id] >= need:
			agents.rations[id] -= need
			agents.hunger[id] = maxf(0.0, agents.hunger[id] - 2.0)
		else:
			agents.hunger[id] += 1.1
	if agents.hunger[id] > 60.0:
		agents.health[id] -= 0.22
	if agents.hunger[id] > 92.0:
		agents.health[id] -= 0.7
	if agents.hunger[id] < 20.0 and agents.energy[id] > 30.0:
		agents.health[id] = minf(100.0, agents.health[id] + 0.06)
	var span: float = 56.0 + float(agents.name_id[id] % 23) + agents.health[id] * 0.06
	if agents.age[id] > span:
		agents.health[id] -= 0.12 + (agents.age[id] - span) * 0.015
	if agents.health[id] <= 0.0:
		_kill_agent(id, "illness" if agents.hunger[id] < 90.0 else "starvation")
		return
	if agents.age[id] > span + 2.0 and rng.chance(0.002 + (agents.age[id] - span) * 0.0004):
		_kill_agent(id, "old age")

func _kill_agent(id: int, cause: String) -> void:
	if not agents.is_alive(id):
		return
	var s := _settle(agents.sid[id])
	var was_leader := false
	var home_name := "the wilds"
	var home_kid := -1
	if s != null:
		home_name = s.name
		home_kid = s.kingdom
		_release_tile(s, id)
		var k := _kingdom(s.kingdom)
		if k != null and k.leader == id:
			was_leader = true
	var agent_name := agents.name_of(id)
	agents.kill(id)
	death_total += 1
	interval_deaths += 1
	if was_leader:
		var k2 := _kingdom(home_kid)
		if k2 != null:
			chronicle.add(tick, Defs.Ev.KINGDOM, "%s, ruler of %s, dies of %s." % [agent_name, k2.name, cause], 3, agents.x[id], agents.y[id], -1, k2.id)
	elif rng.chance(0.04):
		chronicle.add(tick, Defs.Ev.DEATH, "%s of %s dies of %s." % [agent_name, home_name, cause], 1, agents.x[id], agents.y[id], -1, home_kid)

func _agent_think(id: int, s: Settlement) -> void:
	if agents.energy[id] < 16.0:
		agents.state[id] = Defs.St.Rest
		return
	if agents.state[id] == Defs.St.Rest and agents.energy[id] < 82.0:
		return
	if agents.age[id] < AgentPool.ADULT_AGE:
		agents.state[id] = Defs.St.Idle
		if s != null and rng.chance(0.35):
			var spot := _wander_target(s)
			if spot >= 0:
				agents.goal[id] = spot
		return
	if s == null:
		if agents.state[id] != Defs.St.Migrate:
			agents.state[id] = Defs.St.Migrate
		if agents.destination[id] >= 0:
			var dest := _settle(agents.destination[id])
			if dest != null:
				agents.goal[id] = dest.center_tile(world)
		return
	match agents.role[id]:
		Defs.Role.SOLDIER:
			_soldier_think(id, s)
		Defs.Role.BUILDER:
			agents.goal[id] = s.center_tile(world)
			agents.state[id] = Defs.St.Work if _at(id, agents.goal[id]) else Defs.St.Travel
		Defs.Role.LEADER:
			if rng.chance(0.4):
				var spot := _wander_target(s)
				if spot >= 0:
					agents.goal[id] = spot
			agents.state[id] = Defs.St.Idle
		Defs.Role.NONE, Defs.Role.IDLE, Defs.Role.CHILD:
			agents.state[id] = Defs.St.Idle
			if rng.chance(0.25):
				var spot := _wander_target(s)
				if spot >= 0:
					agents.goal[id] = spot
		_:
			var need_tile := agents.work_tile[id] < 0
			if not need_tile and agents.role[id] != Defs.Role.FARMER:
				if _tile_amount(agents.work_tile[id], _res_for_role(agents.role[id])) <= 0.0:
					need_tile = true
			if need_tile:
				var kind := _res_for_role(agents.role[id])
				agents.work_tile[id] = s.claim_tile(kind, id)
			if agents.work_tile[id] >= 0:
				agents.goal[id] = agents.work_tile[id]
				agents.state[id] = Defs.St.Work if _at(id, agents.goal[id]) else Defs.St.Travel
			else:
				agents.state[id] = Defs.St.Idle

func _soldier_think(id: int, s: Settlement) -> void:
	var k := _kingdom(s.kingdom)
	if k != null and not k.wars.is_empty():
		var enemy_kid: int = k.wars.keys()[0]
		var target := _weakest_settlement_of(enemy_kid)
		if target != null:
			agents.goal[id] = target.center_tile(world)
			agents.destination[id] = target.id
			agents.state[id] = Defs.St.Travel if not _at(id, agents.goal[id]) else Defs.St.Fight
			return
	if rng.chance(0.3):
		var spot := _wander_target(s)
		if spot >= 0:
			agents.goal[id] = spot
	agents.state[id] = Defs.St.Idle

func _wander_target(s: Settlement) -> int:
	var center := s.center_tile(world)
	var cx := center % world.w
	var cy := center / world.w
	for attempt in 6:
		var nx := cx + rng.range_int(-2, 2)
		var ny := cy + rng.range_int(-2, 2)
		if world.walkable_xy(nx, ny):
			return ny * world.w + nx
	return -1

func _tile_amount(t: int, res: int) -> float:
	if t < 0:
		return 0.0
	match res:
		Defs.Res.WOOD:
			return float(world.r_wood[t])
		Defs.Res.STONE:
			return float(world.r_stone[t])
		Defs.Res.IRON:
			return float(world.r_iron[t])
	return float(world.r_food[t])

func _at(id: int, tile: int) -> bool:
	return world.idx(agents.x[id], agents.y[id]) == tile

func _agent_act(id: int, s: Settlement) -> void:
	match agents.state[id]:
		Defs.St.Rest:
			agents.energy[id] = minf(100.0, agents.energy[id] + 2.6)
			if s != null and s.happiness > 45.0:
				agents.morale[id] = minf(100.0, agents.morale[id] + 0.05)
		Defs.St.Work:
			_work(id, s)
		Defs.St.Idle:
			agents.energy[id] = minf(100.0, agents.energy[id] + 1.0)
			if agents.goal[id] >= 0 and not _at(id, agents.goal[id]):
				_move_agent(id, 1)
			if s != null and rng.chance(0.02):
				s.culture += 0.01 * (1.0 + agents.trait_soc[id])
		Defs.St.Travel, Defs.St.Migrate, Defs.St.Fight:
			_move_agent(id, 3 if agents.state[id] == Defs.St.Migrate else 2)
			agents.energy[id] = maxf(0.0, agents.energy[id] - 0.28)
			if agents.goal[id] >= 0 and _at(id, agents.goal[id]):
				var dest_id := agents.destination[id]
				if dest_id >= 0 and dest_id != agents.sid[id]:
					var dest := _settle(dest_id)
					if dest != null:
						_join_settlement(id, dest)
				agents.goal[id] = -1
				agents.destination[id] = -1
				agents.state[id] = Defs.St.Idle
				agents.cooldown[id] = 0
		_:
			agents.energy[id] = minf(100.0, agents.energy[id] + 0.6)

func _work(id: int, s: Settlement) -> void:
	if s == null:
		return
	var t := agents.work_tile[id]
	if t < 0:
		agents.state[id] = Defs.St.Idle
		return
	if not _at(id, t):
		_move_agent(id, 2)
		return
	var season := _food_season()
	var yield_amount := 0.0
	var kind := Defs.Res.FOOD
	match agents.role[id]:
		Defs.Role.FARMER:
			var on_farm := world.structure[t] == Defs.Struct.FARM
			yield_amount = (FARM_YIELD if on_farm else WILD_YIELD) * season
			yield_amount *= 0.62 + float(world.fertility[t]) / 130.0
			yield_amount *= s.food_mult
			yield_amount *= _food_multiplier(agents.x[id], agents.y[id])
			if not on_farm:
				yield_amount = maxf(BASE_YIELD * season, minf(yield_amount, float(world.r_food[t]) * 0.5 + 0.12))
				world.r_food[t] = maxi(0, world.r_food[t] - 1)
			kind = Defs.Res.FOOD
		Defs.Role.WOODCUTTER:
			kind = Defs.Res.WOOD
			var bonus := 1.25 if s.counts[Defs.Struct.LUMBER_CAMP] > 0 else 1.0
			yield_amount = minf(WOOD_YIELD * bonus, float(world.r_wood[t]))
			world.r_wood[t] = int(maxf(0.0, float(world.r_wood[t]) - yield_amount))
			if world.r_wood[t] <= 0 and world.terrain[t] == Defs.Terrain.FOREST:
				world.terrain[t] = Defs.Terrain.GRASS
				_mark_dirty_tile(t)
		Defs.Role.QUARRYMAN:
			kind = Defs.Res.STONE
			var bonus2 := 1.3 if s.counts[Defs.Struct.QUARRY] > 0 else 1.0
			yield_amount = minf(STONE_YIELD * bonus2, float(world.r_stone[t]))
			world.r_stone[t] = int(maxf(0.0, float(world.r_stone[t]) - yield_amount))
		Defs.Role.MINER:
			kind = Defs.Res.IRON
			var bonus3 := 1.35 if s.counts[Defs.Struct.MINE] > 0 else 1.0
			yield_amount = minf(IRON_YIELD * bonus3, float(world.r_iron[t]))
			world.r_iron[t] = int(maxf(0.0, float(world.r_iron[t]) - yield_amount))
		Defs.Role.SCHOLAR:
			s.tech_points += 0.5
			s.culture += 0.08
			agents.energy[id] = maxf(0.0, agents.energy[id] - 0.4)
			return
		_:
			return
	if yield_amount <= 0.0:
		if agents.role[id] != Defs.Role.FARMER:
			_release_tile(s, id)
			agents.state[id] = Defs.St.Idle
		return
	s.add_stock(kind, yield_amount)
	s.production[kind] += yield_amount
	agents.energy[id] = maxf(0.0, agents.energy[id] - 0.55)
	agents.hunger[id] += 0.15

func _food_season() -> float:
	match Defs.season_of(tick):
		"Winter":
			return 0.52
		"Autumn":
			return 1.22
		"Spring":
			return 0.92
		_:
			return 1.08

func _join_settlement(id: int, dest: Settlement) -> void:
	if dest == null or dest.destroyed:
		return
	agents.sid[id] = dest.id
	agents.kid[id] = dest.kingdom
	agents.destination[id] = -1
	agents.role[id] = Defs.Role.NONE
	agents.work_tile[id] = -1
	agents.state[id] = Defs.St.Idle

func _move_agent(id: int, steps: int) -> void:
	var goal := agents.goal[id]
	if goal < 0:
		return
	for step in steps:
		var cur := agents.y[id] * world.w + agents.x[id]
		if cur == goal:
			return
		var gx := goal % world.w
		var gy := goal / world.w
		var dist: int = abs(agents.x[id] - gx) + abs(agents.y[id] - gy)
		var nxt := -1
		if dist > 9:
			var field := path.field_toward(goal)
			nxt = path.next_step(field, cur)
		else:
			nxt = _greedy_step(cur, goal)
		if nxt < 0 or nxt == cur:
			agents.stuck[id] += 1
			if agents.stuck[id] > 5:
				agents.stuck[id] = 0
				agents.goal[id] = -1
				agents.work_tile[id] = -1
				agents.state[id] = Defs.St.Idle
			return
		agents.stuck[id] = 0
		agents.x[id] = nxt % world.w
		agents.y[id] = nxt / world.w
		agents.moved[id] = 1

func _greedy_step(cur: int, goal: int) -> int:
	var w := world.w
	var h := world.h
	var terrain := world.terrain
	var walk := Defs.TERRAIN_WALKABLE
	var cx := cur % w
	var cy := cur / w
	var gx := goal % w
	var gy := goal / w
	var best := -1
	var best_d: int = absi(cx - gx) + absi(cy - gy)
	for k in 8:
		var dx: int = NEIGHBOR_DX[k]
		var dy: int = NEIGHBOR_DY[k]
		var nx := cx + dx
		var ny := cy + dy
		if nx < 0 or ny < 0 or nx >= w or ny >= h:
			continue
		var ni := ny * w + nx
		if not walk[terrain[ni]]:
			continue
		if dx != 0 and dy != 0:
			if not walk[terrain[cy * w + nx]] or not walk[terrain[ny * w + cx]]:
				continue
		var d: int = absi(nx - gx) + absi(ny - gy)
		if d < best_d:
			best_d = d
			best = ni
	return best
func _tick_kingdoms() -> void:
	for s in settlements:
		if s.destroyed:
			continue
		if s.kingdom < 0 and s.pop >= 20 and tick % 6 == 0:
			_found_kingdom(s)
	for k in kingdoms:
		if k.collapsed:
			continue
		if k.settlements.is_empty():
			_collapse_kingdom(k, "has no settlements left")
			continue
		var cap := _settle(k.capital)
		if cap == null:
			var new_cap := _largest_settlement(k)
			if new_cap == null:
				_collapse_kingdom(k, "has no settlements left")
				continue
			k.capital = new_cap.id
			k.capital_name = new_cap.name
			cap = new_cap
		if k.leader < 0 or not agents.is_alive(k.leader) or agents.sid[k.leader] != cap.id:
			_succession(k)
		if tick % 120 == 0:
			var new_largest := _largest_settlement(k)
			if new_largest != null and new_largest.pop > cap.pop + 8:
				k.capital = new_largest.id
				k.capital_name = new_largest.name
		if tick % 240 == 0 and k.settlements.size() >= 2:
			_maybe_secession(k)

func _largest_settlement(k: Kingdom) -> Settlement:
	var best: Settlement = null
	for sid in k.settlements:
		var s := _settle(sid)
		if s == null:
			continue
		if best == null or s.pop > best.pop:
			best = s
	return best

func _found_kingdom(s: Settlement) -> void:
	var k := Kingdom.new(kingdoms.size())
	k.name_index = rng.range_int(0, Defs.KINGDOM_NAMES.size() - 1)
	k.name = Defs.KINGDOM_NAMES[k.name_index]
	for other in kingdoms:
		if not other.collapsed and other.name == k.name:
			k.name = k.name + " the Second"
			break
	k.color = Defs.kingdom_color(k.id)
	k.capital = s.id
	k.capital_name = s.name
	k.founded_tick = tick
	k.sigil = rng.range_int(0, 7)
	k.aggression = rng.range_float(0.15, 0.9)
	k.expansionism = rng.range_float(0.2, 0.95)
	k.culture = s.culture
	kingdoms.append(k)
	s.kingdom = k.id
	s.set_kingdom(world, k.id)
	for id in s.members:
		agents.kid[id] = k.id
	k.add_settlement(s.id)
	_succession(k)
	chronicle.add(tick, Defs.Ev.KINGDOM, "%s crowns its first sovereign. The realm of %s is born." % [s.name, k.name], 3, s.cx, s.cy, s.id, k.id)

func _succession(k: Kingdom) -> void:
	var cap := _settle(k.capital)
	var best := -1
	var best_score := -1e9
	if cap != null:
		for id in cap.members:
			if agents.age[id] < AgentPool.ADULT_AGE or agents.health[id] < 25.0:
				continue
			var score: float = agents.prestige[id] + agents.age[id] * 0.25 + agents.morale[id] * 0.1 + agents.trait_agg[id] * 12.0
			if agents.role[id] == Defs.Role.LEADER:
				score += 10.0
			if score > best_score:
				best_score = score
				best = id
	if best < 0:
		for sid in k.settlements:
			var s := _settle(sid)
			if s == null:
				continue
			for id in s.members:
				if agents.age[id] < AgentPool.ADULT_AGE:
					continue
				var sc: float = agents.prestige[id] + agents.age[id] * 0.2
				if sc > best_score:
					best_score = sc
					best = id
	if best < 0:
		_collapse_kingdom(k, "has no heir")
		return
	var previous := k.leader
	if previous >= 0 and agents.is_alive(previous):
		agents.role[previous] = Defs.Role.IDLE
		var ps := _settle(agents.sid[previous])
		if ps != null:
			_release_tile(ps, previous)
	k.leader = best
	agents.role[best] = Defs.Role.LEADER
	agents.prestige[best] += 12.0
	agents.morale[best] = minf(100.0, agents.morale[best] + 15.0)
	agents.work_tile[best] = -1
	agents.kid[best] = k.id
	var home := _settle(agents.sid[best])
	if home != null:
		home.prestige += 5.0
		k.capital = home.id
		k.capital_name = home.name
	chronicle.add(tick, Defs.Ev.KINGDOM, "%s takes the throne of %s." % [agents.name_of(best), k.name], 2, agents.x[best], agents.y[best], agents.sid[best], k.id)

func _maybe_secession(k: Kingdom) -> void:
	if k.settlements.size() < 3:
		return
	var cap := _settle(k.capital)
	if cap == null:
		return
	for sid in k.settlements:
		var s := _settle(sid)
		if s == null or s.id == cap.id:
			continue
		var d: int = abs(s.cx - cap.cx) + abs(s.cy - cap.cy)
		if d < 14 or s.stability > 38.0 or s.pop < 20:
			continue
		if not rng.chance(0.10):
			continue
		var nk := Kingdom.new(kingdoms.size())
		nk.name_index = rng.range_int(0, Defs.KINGDOM_NAMES.size() - 1)
		nk.name = Defs.KINGDOM_NAMES[nk.name_index]
		nk.color = Defs.kingdom_color(nk.id)
		nk.capital = s.id
		nk.capital_name = s.name
		nk.founded_tick = tick
		nk.aggression = rng.range_float(0.2, 0.9)
		nk.expansionism = rng.range_float(0.2, 0.9)
		kingdoms.append(nk)
		k.remove_settlement(s.id)
		s.kingdom = nk.id
		s.set_kingdom(world, nk.id)
		for id in s.members:
			agents.kid[id] = nk.id
		nk.add_settlement(s.id)
		for tid in k.techs.keys():
			nk.techs[tid] = true
		nk.recompute_tech_effects()
		k.set_relation(nk.id, -45)
		nk.set_relation(k.id, -45)
		_succession(nk)
		chronicle.add(tick, Defs.Ev.COLLAPSE, "%s breaks away from %s and crowns its own king." % [s.name, k.name], 3, s.cx, s.cy, s.id, nk.id)
		return

func _kingdom_at_war(kid: int) -> bool:
	var k := _kingdom(kid)
	return k != null and not k.wars.is_empty()

func _weakest_settlement_of(kid: int) -> Settlement:
	var k := _kingdom(kid)
	if k == null:
		return null
	var best: Settlement = null
	var best_score := 1e9
	for sid in k.settlements:
		var s := _settle(sid)
		if s == null:
			continue
		var score := s.defense * 4.0 + float(s.pop) * 0.5
		if score < best_score:
			best_score = score
			best = s
	return best

func _tick_diplomacy() -> void:
	var ks := active_kingdoms()
	for k in ks:
		for other in ks:
			if other.id == k.id:
				continue
			if k.relations.has(other.id):
				var rel := k.relation_to(other.id)
				k.add_relation(other.id, 1 if rel < 0 else (-1 if rel > 0 else 0))
			else:
				k.set_relation(other.id, rng.range_int(-10, 10))
			if k.at_war_with(other.id):
				continue
			var friction := _border_friction(k, other)
			if friction > 0:
				k.add_relation(other.id, -friction)
				if k.aggression > 0.55 and _kingdom_strength(k) > _kingdom_strength(other) * 1.15:
					k.add_relation(other.id, -1)
			if k.allied_with(other.id):
				k.add_relation(other.id, 1)
			if k.has_tech("trade") and k.relation_to(other.id) > 20:
				k.treasury += 0.5
				k.add_relation(other.id, 1)
			if k.relation_to(other.id) > 62 and not k.allied_with(other.id) and rng.chance(0.25):
				k.allies[other.id] = true
				other.allies[k.id] = true
				chronicle.add(tick, Defs.Ev.ALLIANCE, "%s and %s swear an alliance." % [k.name, other.name], 2, -1, -1, -1, k.id)
			if _should_declare_war(k, other):
				_declare_war(k, other)

func _border_friction(a: Kingdom, b: Kingdom) -> int:
	var closest := 1 << 30
	for sid in a.settlements:
		var sa := _settle(sid)
		if sa == null:
			continue
		for oid in b.settlements:
			var sb := _settle(oid)
			if sb == null:
				continue
			var d: int = abs(sa.cx - sb.cx) + abs(sa.cy - sb.cy)
			if d < closest:
				closest = d
	if closest <= 6:
		return 3
	if closest <= 12:
		return 2
	if closest <= 18:
		return 1
	return 0

func _should_declare_war(k: Kingdom, other: Kingdom) -> bool:
	if k.at_war_with(other.id) or other.collapsed:
		return false
	if tick - k.last_war_tick < 200:
		return false
	if k.allied_with(other.id):
		return false
	var rel := k.relation_to(other.id)
	if rel > -28:
		return false
	var prox := _border_friction(k, other)
	if prox <= 0:
		return false
	var my_strength := _kingdom_strength(k)
	var their_strength := _kingdom_strength(other)
	if my_strength < their_strength * 0.75:
		return false
	var chance := 0.05 + k.aggression * 0.10 + k.expansionism * 0.05
	return rng.chance(chance)

func _kingdom_strength(k: Kingdom) -> float:
	var total := 0.0
	for sid in k.settlements:
		var s := _settle(sid)
		if s == null:
			continue
		total += float(s.pop) * 0.4 + s.defense * 2.0 + float(s.counts[Defs.Struct.BARRACKS]) * 6.0
	return total

func _declare_war(a: Kingdom, b: Kingdom) -> void:
	a.wars[b.id] = {"start": tick, "score": 0.0, "our_losses": 0, "their_losses": 0, "battles": 0}
	b.wars[a.id] = {"start": tick, "score": 0.0, "our_losses": 0, "their_losses": 0, "battles": 0}
	a.last_war_tick = tick
	b.last_war_tick = tick
	a.war_exhaustion = 0.0
	b.war_exhaustion = 0.0
	war_total += 1
	a.allies.erase(b.id)
	b.allies.erase(a.id)
	chronicle.add(tick, Defs.Ev.WAR, "%s declares war on %s." % [a.name, b.name], 3, -1, -1, -1, a.id)
	for s in settlements:
		if s.destroyed:
			continue
		if s.kingdom == a.id or s.kingdom == b.id:
			s.war_pressure = 1.0

func _tick_wars() -> void:
	var ks := active_kingdoms()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var a := ks[i]
			var b := ks[j]
			if not a.at_war_with(b.id) or not b.at_war_with(a.id):
				continue
			_battle(a, b)

func _battle(a: Kingdom, b: Kingdom) -> void:
	var la := _largest_settlement(a)
	var lb := _largest_settlement(b)
	if la == null or lb == null:
		_end_war(a, b, "both sides have nothing left to fight for")
		return
	var dist: int = abs(la.cx - lb.cx) + abs(la.cy - lb.cy)
	if dist > 40:
		return
	var strength_a := _settlement_army(la)
	var strength_b := _settlement_army(lb) * 1.15 + lb.defense * 0.8
	var total := maxf(strength_a + strength_b, 0.01)
	var ratio := strength_a / total
	var war_a: Dictionary = a.wars[b.id]
	var war_b: Dictionary = b.wars[a.id]
	var losses_a := int(round(0.2 + 1.3 * (1.0 - ratio)))
	var losses_b := int(round(0.2 + 1.3 * ratio))
	_casualties(la, losses_a)
	_casualties(lb, losses_b)
	war_a["our_losses"] = int(war_a["our_losses"]) + losses_a
	war_a["their_losses"] = int(war_a["their_losses"]) + losses_b
	war_b["our_losses"] = int(war_b["our_losses"]) + losses_b
	war_b["their_losses"] = int(war_b["their_losses"]) + losses_a
	war_a["battles"] = int(war_a["battles"]) + 1
	war_b["battles"] = int(war_b["battles"]) + 1
	var delta := (ratio - 0.5) * 11.0
	war_a["score"] = float(war_a["score"]) + delta
	war_b["score"] = float(war_b["score"]) - delta
	a.war_exhaustion += losses_a * 4.0 + 0.4
	b.war_exhaustion += losses_b * 4.0 + 0.4
	la.war_pressure = 0.6
	lb.war_pressure = 0.6
	if rng.chance(0.25):
		chronicle.add(tick, Defs.Ev.BATTLE, "Battle at the borders of %s and %s. %d and %d fall." % [la.name, lb.name, losses_a, losses_b], 2, lb.cx, lb.cy, lb.id, a.id)
	var score := float(war_a["score"])
	if score > 55.0:
		_conquer(a, b, lb)
		war_a["score"] = 0.0
		war_b["score"] = 0.0
	elif a.war_exhaustion > 34.0 or b.war_exhaustion > 34.0 or tick - int(war_a["start"]) > 200:
		_end_war(a, b, "both realms are exhausted")

func _settlement_army(s: Settlement) -> float:
	var soldiers := 0.0
	for id in s.members:
		if agents.role[id] == Defs.Role.SOLDIER:
			soldiers += 1.0
		elif agents.role[id] == Defs.Role.LEADER:
			soldiers += 0.6
	return soldiers * s.army_mult + float(s.counts[Defs.Struct.BARRACKS]) * 2.0 + s.happiness * 0.02

func _casualties(s: Settlement, count: int) -> void:
	var targets := PackedInt32Array()
	for id in s.members:
		if agents.role[id] == Defs.Role.SOLDIER or agents.role[id] == Defs.Role.LEADER:
			targets.append(id)
	if targets.is_empty():
		for id in s.members:
			if agents.age[id] >= AgentPool.ADULT_AGE:
				targets.append(id)
	for k in count:
		if targets.is_empty():
			break
		var idx := rng.range_int(0, targets.size() - 1)
		var id := targets[idx]
		targets.remove_at(idx)
		_kill_agent(id, "war")

func _conquer(victor: Kingdom, loser: Kingdom, s: Settlement) -> void:
	loser.remove_settlement(s.id)
	s.kingdom = victor.id
	s.set_kingdom(world, victor.id)
	victor.add_settlement(s.id)
	victor.conquests += 1
	conquest_total += 1
	for id in s.members:
		agents.kid[id] = victor.id
	for tid in victor.techs.keys():
		s.learn_tech(tid)
	if s.techs.is_empty():
		for tid in victor.techs.keys():
			s.learn_tech(tid)
	s.happiness = maxf(10.0, s.happiness - 25.0)
	s.stability = maxf(5.0, s.stability - 30.0)
	s.war_pressure = 0.0
	_casualties(s, int(float(s.pop) * 0.06))
	chronicle.add(tick, Defs.Ev.WAR, "%s falls to the armies of %s." % [s.name, victor.name], 3, s.cx, s.cy, s.id, victor.id)
	for sid in victor.settlements:
		var vs := _settle(sid)
		if vs != null:
			vs.prestige += 6.0
	if loser.settlements.is_empty():
		_collapse_kingdom(loser, "was conquered")
	elif loser.capital < 0:
		var nl := _largest_settlement(loser)
		if nl != null:
			loser.capital = nl.id
			loser.capital_name = nl.name

func _end_war(a: Kingdom, b: Kingdom, reason: String) -> void:
	a.wars.erase(b.id)
	b.wars.erase(a.id)
	a.set_relation(b.id, -18)
	b.set_relation(a.id, -18)
	a.war_exhaustion = 0.0
	b.war_exhaustion = 0.0
	for s in settlements:
		if s.destroyed:
			continue
		if s.kingdom == a.id or s.kingdom == b.id:
			s.war_pressure = 0.0
	chronicle.add(tick, Defs.Ev.PEACE, "%s and %s make peace; %s." % [a.name, b.name, reason], 2, -1, -1, -1, a.id)

func _collapse_kingdom(k: Kingdom, reason: String) -> void:
	if k.collapsed:
		return
	k.collapsed = true
	chronicle.add(tick, Defs.Ev.COLLAPSE, "The realm of %s collapses: it %s." % [k.name, reason], 3, -1, -1, -1, k.id)
	for other in kingdoms:
		if other.collapsed:
			continue
		other.wars.erase(k.id)
		other.allies.erase(k.id)
	for sid in k.settlements:
		var s := _settle(sid)
		if s == null:
			continue
		s.kingdom = -1
		s.set_kingdom(world, -1)
		s.happiness = maxf(15.0, s.happiness - 15.0)
		s.stability = maxf(10.0, s.stability - 25.0)
		for id in s.members:
			agents.kid[id] = -1
	if agents.is_alive(k.leader):
		agents.kid[k.leader] = -1
		agents.role[k.leader] = Defs.Role.IDLE
	k.settlements.clear()
	k.leader = -1
	k.wars.clear()

func _tick_pioneers() -> void:
	var wanderers := PackedInt32Array()
	for id in agents.active:
		if agents.alive[id] == 0:
			continue
		if agents.sid[id] == -1 and agents.age[id] >= AgentPool.ADULT_AGE and agents.health[id] > 35.0:
			wanderers.append(id)
	if wanderers.size() < 2:
		return
	for i in wanderers.size():
		var id := wanderers[i]
		if not agents.is_alive(id) or agents.sid[id] != -1:
			continue
		var t := world.idx(agents.x[id], agents.y[id])
		if not _valid_site(t):
			continue
		var group := PackedInt32Array()
		for j in wanderers.size():
			var other := wanderers[j]
			if not agents.is_alive(other) or agents.sid[other] != -1:
				continue
			var d: int = abs(agents.x[other] - agents.x[id]) + abs(agents.y[other] - agents.y[id])
			if d <= 5:
				group.append(other)
		if group.size() < 2:
			continue
		var s := found_settlement(t, group, -1, "%s leads a band of pioneers to a new home." % agents.name_of(id))
		if s != null:
			s.stock[Defs.Res.FOOD] = 45.0
			s.stock[Defs.Res.WOOD] = 30.0
			for gid in group:
				agents.rations[gid] = 0.0
				agents.destination[gid] = -1
				agents.goal[gid] = -1
			return

func _valid_site(t: int) -> bool:
	if not world.walkable(t):
		return false
	var tt := int(world.terrain[t])
	if tt == Defs.Terrain.MOUNTAIN or tt == Defs.Terrain.SNOW or tt == Defs.Terrain.DESERT:
		return false
	if world.fertility[t] < 22:
		return false
	if _settlement_near(t % world.w, t / world.w, 8) != null:
		return false
	return true

func _tick_modifiers() -> void:
	if modifiers.is_empty():
		return
	var keep: Array[Dictionary] = []
	for m in modifiers:
		if int(m["until"]) > tick:
			keep.append(m)
	modifiers = keep

func _food_multiplier(x: int, y: int) -> float:
	var mult := 1.0
	for m in modifiers:
		var kind := String(m["kind"])
		if kind != "drought" and kind != "bounty":
			continue
		var dx: int = x - int(m["x"])
		var dy: int = y - int(m["y"])
		if dx * dx + dy * dy <= int(m["radius"]) * int(m["radius"]):
			mult *= float(m["magnitude"])
	return mult

func _tick_random_events() -> void:
	var active := active_settlements()
	if active.is_empty():
		return
	if not rng.chance(0.00007 * float(active.size()) + 0.00002):
		return
	var victim: Settlement = active[rng.range_int(0, active.size() - 1)]
	var roll := rng.next_float()
	if roll < 0.30:
		_plague(victim, rng.range_int(20, 55))
	elif roll < 0.52:
		_drought(victim.cx, victim.cy, rng.range_int(14, 26), rng.range_int(50, 110))
	elif roll < 0.70:
		_wildfire(victim.cx, victim.cy, rng.range_int(5, 9))
	elif roll < 0.84:
		_earthquake(victim.cx, victim.cy, rng.range_int(4, 7))
	else:
		_bounty(victim.cx, victim.cy, rng.range_int(10, 18))

func _plague(s: Settlement, duration: int) -> void:
	if s == null or s.destroyed:
		return
	var killed := 0
	var targets := s.members.duplicate()
	for id in targets:
		if not agents.is_alive(id):
			continue
		var chance := 0.10
		if _has_tech(s, "medicine"):
			chance *= 0.5
		if agents.age[id] > 45.0:
			chance *= 1.6
		if rng.chance(chance):
			_kill_agent(id, "plague")
			killed += 1
	if killed > 0:
		s.happiness = maxf(5.0, s.happiness - 14.0)
		chronicle.add(tick, Defs.Ev.DISASTER, "Plague sweeps %s; %d perish." % [s.name, killed], 3, s.cx, s.cy, s.id, s.kingdom)
		for other in settlements:
			if other.destroyed or other.id == s.id:
				continue
			if abs(other.cx - s.cx) + abs(other.cy - s.cy) < 16 and rng.chance(0.35):
				for id in other.members.duplicate():
					if rng.chance(0.04):
						_kill_agent(id, "plague")
				other.happiness = maxf(5.0, other.happiness - 8.0)
		modifiers.append({"kind": "plague", "x": s.cx, "y": s.cy, "radius": 16, "until": tick + duration, "magnitude": 0.0})

func _drought(x: int, y: int, radius: int, duration: int) -> void:
	modifiers.append({"kind": "drought", "x": x, "y": y, "radius": radius, "until": tick + duration, "magnitude": 0.55})
	chronicle.add(tick, Defs.Ev.DISASTER, "A cruel drought settles over the land near %d,%d." % [x, y], 2, x, y)
	for s in settlements:
		if s.destroyed:
			continue
		if abs(s.cx - x) + abs(s.cy - y) <= radius:
			s.happiness = maxf(10.0, s.happiness - 6.0)

func _bounty(x: int, y: int, radius: int) -> void:
	modifiers.append({"kind": "bounty", "x": x, "y": y, "radius": radius, "until": tick + 80, "magnitude": 1.35})
	chronicle.add(tick, Defs.Ev.DISASTER, "Unseasonal abundance blesses the fields near %d,%d." % [x, y], 1, x, y)

func _wildfire(x: int, y: int, radius: int) -> void:
	var burned := 0
	for t in world.ring(world.idx(x, y), radius):
		if int(world.terrain[t]) == Defs.Terrain.FOREST and rng.chance(0.7):
			world.terrain[t] = Defs.Terrain.GRASS
			world.r_wood[t] = 0
			_mark_dirty_tile(t)
			burned += 1
	if burned > 0:
		chronicle.add(tick, Defs.Ev.DISASTER, "Wildfire consumes %d wooded tracts near %d,%d." % [burned, x, y], 2, x, y)
		for s in settlements:
			if not s.destroyed and abs(s.cx - x) + abs(s.cy - y) < radius + 4:
				s.happiness = maxf(5.0, s.happiness - 5.0)

func _earthquake(x: int, y: int, radius: int) -> void:
	var destroyed := 0
	for s in settlements:
		if s.destroyed or abs(s.cx - x) + abs(s.cy - y) > radius:
			continue
		for id in s.members.duplicate():
			if rng.chance(0.03):
				_kill_agent(id, "earthquake")
		for t in s.owned_tiles:
			if world.structure[t] != Defs.Struct.NONE and rng.chance(0.18):
				world.structure[t] = Defs.Struct.NONE
				destroyed += 1
				_mark_dirty_tile(t)
		if destroyed > 0:
			_recount_structures(s)
		s.happiness = maxf(5.0, s.happiness - 12.0)
	if destroyed > 0:
		chronicle.add(tick, Defs.Ev.DISASTER, "An earthquake shatters %d structures near %d,%d." % [destroyed, x, y], 2, x, y)

func _recount_structures(s: Settlement) -> void:
	s.counts.fill(0)
	s.structures.clear()
	for t in s.owned_tiles:
		if world.structure[t] != Defs.Struct.NONE:
			s.counts[world.structure[t]] += 1
			s.structures.append(t)

func _cleanup() -> void:
	for s in settlements:
		if not s.destroyed and s.pop <= 0 and tick > s.founded_tick:
			_destroy_settlement(s, "left empty")

func _destroy_settlement(s: Settlement, reason: String) -> void:
	if s.destroyed:
		return
	s.destroyed = true
	s.release_all_tiles(world)
	var k := _kingdom(s.kingdom)
	if k != null:
		k.remove_settlement(s.id)
	chronicle.add(tick, Defs.Ev.COLLAPSE, "%s is lost: %s." % [s.name, reason], 3, s.cx, s.cy, s.id, s.kingdom)
	for id in s.members:
		if agents.is_alive(id):
			agents.sid[id] = -1
			agents.kid[id] = -1
			agents.role[id] = Defs.Role.NONE
			agents.work_tile[id] = -1
			agents.state[id] = Defs.St.Migrate
			agents.rations[id] = 2.0
			agents.destination[id] = -1
			agents.goal[id] = -1
	s.members.resize(0)
	if k != null and k.capital == s.id:
		var nl := _largest_settlement(k)
		if nl != null:
			k.capital = nl.id
			k.capital_name = nl.name
	_mark_dirty_radius(s.cx, s.cy, 9)

func _sample_stats() -> void:
	chronicle.add_stats(_live_sample())
	interval_births = 0
	interval_deaths = 0

func _live_sample() -> Dictionary:
	var total_pop := 0
	var food := 0.0
	var hap := 0.0
	var count := 0
	var techs := 0
	for s in settlements:
		if s.destroyed:
			continue
		total_pop += s.pop
		food += s.stock[Defs.Res.FOOD]
		hap += s.happiness
		count += 1
		techs += s.techs.size()
	for k in kingdoms:
		if not k.collapsed:
			techs += k.techs.size()
	return {
		"t": tick,
		"pop": total_pop,
		"set": count,
		"king": active_kingdoms().size(),
		"wars": war_count(),
		"food": food,
		"hap": hap / maxf(1.0, float(count)),
		"tech": techs,
		"births": interval_births,
		"deaths": interval_deaths,
	}

func _mark_dirty_tile(t: int) -> void:
	if dirty_all:
		return
	if _dirty_seen.has(t):
		return
	_dirty_seen[t] = true
	dirty_tiles.append(t)

func _mark_dirty_radius(x: int, y: int, r: int) -> void:
	if dirty_all:
		return
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var nx := x + dx
			var ny := y + dy
			if world.in_bounds(nx, ny):
				_mark_dirty_tile(ny * world.w + nx)

func consume_dirty_tiles() -> PackedInt32Array:
	var out := dirty_tiles
	dirty_tiles = PackedInt32Array()
	_dirty_seen.clear()
	return out

func god_spawn_human(x: int, y: int, count: int = 1, age_years: float = -1.0) -> int:
	if not world.in_bounds(x, y):
		return 0
	var spawned := 0
	for i in count:
		var tx := x
		var ty := y
		for attempt in 12:
			var nx := x + rng.range_int(-2, 2)
			var ny := y + rng.range_int(-2, 2)
			if world.walkable_xy(nx, ny):
				tx = nx
				ty = ny
				break
		var age := age_years if age_years > 0.0 else rng.range_float(16.0, 40.0)
		var id := agents.spawn(-1, -1, tx, ty, age, rng, tick)
		if id < 0:
			break
		agents.rations[id] = 8.0
		agents.state[id] = Defs.St.Migrate
		spawned += 1
	if spawned > 0:
		chronicle.add(tick, Defs.Ev.WORLD, "A band of %d travellers appear from nowhere." % spawned, 2, x, y)
	return spawned

func god_terraform(x: int, y: int, radius: int, terrain: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var nx := x + dx
			var ny := y + dy
			if not world.in_bounds(nx, ny):
				continue
			var t := ny * world.w + nx
			world.terrain[t] = terrain
			world.elevation[t] = 0.62 if terrain == Defs.Terrain.MOUNTAIN else 0.42
			if terrain == Defs.Terrain.OCEAN or terrain == Defs.Terrain.SHALLOW:
				world.structure[t] = Defs.Struct.NONE
				world.owner_sid[t] = -1
				world.owner_kid[t] = -1
			world.fertility[t] = 65 if terrain == Defs.Terrain.GRASS or terrain == Defs.Terrain.RIVER else 20
			match terrain:
				Defs.Terrain.FOREST:
					world.r_wood[t] = 60
					world.r_food[t] = 4
				Defs.Terrain.MOUNTAIN:
					world.r_stone[t] = 90
					world.r_iron[t] = 30
				Defs.Terrain.RIVER:
					world.r_food[t] = 14
				Defs.Terrain.GRASS:
					world.r_food[t] = 8
					world.r_wood[t] = 4
				_:
					world.r_wood[t] = 0
					world.r_stone[t] = 0
					world.r_iron[t] = 0
					world.r_food[t] = 2
			_mark_dirty_tile(t)
	path.clear()
	_rebuild_settlement_territories()
	chronicle.add(tick, Defs.Ev.WORLD, "The land itself shifts near %d,%d." % [x, y], 1, x, y)

func _rebuild_settlement_territories() -> void:
	for s in settlements:
		if not s.destroyed:
			s.rebuild_territory(world)
			_reset_jobs(s)

func god_place_resource(x: int, y: int, res: int, amount: int, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var nx := x + dx
			var ny := y + dy
			if not world.in_bounds(nx, ny):
				continue
			var t := ny * world.w + nx
			match res:
				Defs.Res.FOOD:
					world.r_food[t] = mini(255, int(world.r_food[t]) + amount)
				Defs.Res.WOOD:
					world.r_wood[t] = mini(255, int(world.r_wood[t]) + amount)
					if world.terrain[t] == Defs.Terrain.GRASS:
						world.terrain[t] = Defs.Terrain.FOREST
				Defs.Res.STONE:
					world.r_stone[t] = mini(255, int(world.r_stone[t]) + amount)
				_:
					world.r_iron[t] = mini(255, int(world.r_iron[t]) + amount)
			_mark_dirty_tile(t)
	for s in settlements:
		if not s.destroyed:
			s.rebuild_work_lists(world)
			_reset_jobs(s)
	chronicle.add(tick, Defs.Ev.WORLD, "%s blooms in the land near %d,%d." % [Defs.res_name(res), x, y], 1, x, y)

func god_strike(x: int, y: int, radius: int, kind: String) -> void:
	match kind:
		"meteor":
			var killed := 0
			for t in world.ring(world.idx(x, y), radius):
				if rng.chance(0.4):
					world.terrain[t] = Defs.Terrain.ROCK
					world.r_wood[t] = 0
					world.r_food[t] = 0
					_mark_dirty_tile(t)
			for id in agents.active.duplicate():
				if not agents.alive[id]:
					continue
				if abs(agents.x[id] - x) + abs(agents.y[id] - y) <= radius:
					_kill_agent(id, "a falling star")
					killed += 1
			chronicle.add(tick, Defs.Ev.DISASTER, "A meteor strikes the world at %d,%d. %d perish." % [x, y, killed], 3, x, y)
		"plague":
			var s := nearest_settlement(x, y, 8)
			if s != null:
				_plague(s, 80)
		"bless":
			_bounty(x, y, radius)
			for s in settlements:
				if not s.destroyed and abs(s.cx - x) + abs(s.cy - y) <= radius:
					s.happiness = minf(100.0, s.happiness + 18.0)
					s.stock[Defs.Res.FOOD] = minf(s.storage_cap(Defs.Res.FOOD), s.stock[Defs.Res.FOOD] + 60.0)
			chronicle.add(tick, Defs.Ev.WORLD, "A golden light blesses the land at %d,%d." % [x, y], 2, x, y)
		"drought":
			_drought(x, y, radius, 80)
		"fire":
			_wildfire(x, y, radius)
		"quake":
			_earthquake(x, y, radius + 2)
		_:
			pass
	path.clear()
	_rebuild_settlement_territories()

func god_found_settlement(x: int, y: int) -> Settlement:
	var s := found_settlement(world.idx(x, y), PackedInt32Array(), -1, "Raised by a divine hand.")
	if s == null:
		return null
	s.stock[Defs.Res.FOOD] = 120.0
	s.stock[Defs.Res.WOOD] = 60.0
	god_spawn_human(x, y, 6)
	for id in agents.active:
		if agents.alive[id] and agents.sid[id] == -1 and abs(agents.x[id] - x) + abs(agents.y[id] - y) <= 3:
			agents.sid[id] = s.id
			agents.kid[id] = s.kingdom
			agents.destination[id] = -1
			agents.goal[id] = -1
			agents.rations[id] = 0.0
	return s

func save_to_dict() -> Dictionary:
	var set_list := []
	for s in settlements:
		set_list.append(s.to_dict())
	var king_list := []
	for k in kingdoms:
		king_list.append(k.to_dict())
	return {
		"version": SAVE_VERSION,
		"engine": "Godot 4.3",
		"tick": tick,
		"world_seed": world_seed,
		"size_preset": size_preset,
		"shape": shape,
		"rng": rng.get_state(),
		"birth_total": birth_total,
		"death_total": death_total,
		"conquest_total": conquest_total,
		"war_total": war_total,
		"interval_births": interval_births,
		"interval_deaths": interval_deaths,
		"world": world.to_dict(),
		"agents": agents.to_dict(),
		"settlements": set_list,
		"kingdoms": king_list,
		"chronicle": chronicle.to_dict(),
		"modifiers": modifiers,
	}

func load_from_dict(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != SAVE_VERSION:
		return false
	tick = int(d.get("tick", 0))
	world_seed = int(d.get("world_seed", 0))
	size_preset = String(d.get("size_preset", "medium"))
	shape = String(d.get("shape", "continents"))
	rng = SimRng.new(1)
	rng.set_state(int(d.get("rng", 1)))
	birth_total = int(d.get("birth_total", 0))
	death_total = int(d.get("death_total", 0))
	conquest_total = int(d.get("conquest_total", 0))
	war_total = int(d.get("war_total", 0))
	interval_births = int(d.get("interval_births", 0))
	interval_deaths = int(d.get("interval_deaths", 0))
	world = World.from_dict(d.get("world", {}))
	agents = AgentPool.from_dict(d.get("agents", {}))
	chronicle = Chronicle.from_dict(d.get("chronicle", {}))
	modifiers.clear()
	for m in d.get("modifiers", []):
		modifiers.append(m)
	settlements.clear()
	for sd in d.get("settlements", []):
		var s := Settlement.from_dict(sd)
		s.bind_world(world)
		s.rebuild_work_lists(world)
		settlements.append(s)
	kingdoms.clear()
	for kd in d.get("kingdoms", []):
		kingdoms.append(Kingdom.from_dict(kd))
	path = PathCache.new(world)
	dirty_tiles.clear()
	_dirty_seen.clear()
	dirty_all = true
	_repair_after_load()
	return true

func _repair_after_load() -> void:
	var members_by_sid := {}
	for id in agents.active:
		if agents.alive[id] == 0:
			continue
		var sid := agents.sid[id]
		if sid < 0 or sid >= settlements.size() or settlements[sid].destroyed:
			agents.sid[id] = -1
			agents.work_tile[id] = -1
			continue
		if not members_by_sid.has(sid):
			members_by_sid[sid] = []
		members_by_sid[sid].append(id)
	for s in settlements:
		s.members.resize(0)
		s.claims.clear()
		s.agent_tile.clear()
		var list: Array = members_by_sid.get(s.id, [])
		for id in list:
			s.members.append(id)
			var wt := agents.work_tile[id]
			if wt >= 0 and world.owner_sid[wt] == s.id:
				s.claims[wt] = id
				s.agent_tile[id] = wt
			elif wt >= 0:
				agents.work_tile[id] = -1
		if s.kingdom >= kingdoms.size() or (s.kingdom >= 0 and kingdoms[s.kingdom].collapsed):
			s.kingdom = -1
			s.set_kingdom(world, -1)
	for k in kingdoms:
		var alive_list := PackedInt32Array()
		for sid in k.settlements:
			if sid >= 0 and sid < settlements.size() and not settlements[sid].destroyed:
				alive_list.append(sid)
		k.settlements = alive_list
		if k.leader >= 0 and not agents.is_alive(k.leader):
			k.leader = -1

func state_hash() -> int:
	var h := 2166136261
	h = _hash_mix(h, tick)
	h = _hash_mix(h, rng.get_state())
	h = _hash_mix(h, world_seed)
	h = _hash_mix(h, agents.population())
	for id in agents.active:
		if agents.alive[id] == 0:
			continue
		h = _hash_mix(h, id * 7 + agents.x[id] * 131 + agents.y[id] * 17)
		h = _hash_mix(h, int(agents.age[id] * 100.0) + int(agents.health[id] * 10.0))
		h = _hash_mix(h, int(agents.hunger[id] * 10.0) + agents.role[id] * 3 + agents.sid[id] * 11)
	for s in settlements:
		h = _hash_mix(h, s.id * 13 + s.pop * 3 + s.kingdom * 5)
		for r in Defs.RES_COUNT:
			h = _hash_mix(h, int(s.stock[r] * 100.0))
	for k in kingdoms:
		h = _hash_mix(h, k.id * 17 + k.settlements.size() * 3 + k.leader)
		for other in k.relations.keys():
			h = _hash_mix(h, int(other) * 31 + int(k.relations[other]))
		for enemy in k.wars.keys():
			h = _hash_mix(h, int(enemy) * 37 + int(float(k.wars[enemy].get("score", 0.0)) * 10.0))
	return h

func _hash_mix(h: int, v: int) -> int:
	var x := (h ^ v) & 0xFFFFFFFF
	x = (x * 16777619) & 0xFFFFFFFF
	return x
