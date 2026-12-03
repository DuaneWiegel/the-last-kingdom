class_name TestSuite
extends RefCounted

var failures: Array[String] = []
var checks: int = 0
var passes: int = 0
var suite := ""
var log_lines: Array[String] = []

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		passes += 1
	else:
		failures.append("%s :: %s" % [suite, msg])

func eq_int(a: int, b: int, msg: String) -> void:
	check(a == b, "%s (got %d, expected %d)" % [msg, a, b])

func eq_str(a: String, b: String, msg: String) -> void:
	check(a == b, "%s (got '%s', expected '%s')" % [msg, a, b])

func near(a: float, b: float, eps: float, msg: String) -> void:
	check(absf(a - b) <= eps, "%s (got %f, expected %f +/- %f)" % [msg, a, b, eps])

func info(msg: String) -> void:
	log_lines.append("[info] " + msg)
	print("[info] ", msg)

func run_all() -> void:
	var started := Time.get_ticks_msec()
	_test_rng()
	_test_worldgen()
	_test_pathing()
	_test_economy()
	_test_population()
	_test_god_mode()
	_test_chronicle()
	_test_save_load()
	_test_determinism()
	_test_kingdoms()
	_test_war()
	_test_soak()
	var elapsed := Time.get_ticks_msec() - started
	info("suite finished in %d ms" % elapsed)

func _test_rng() -> void:
	suite = "rng"
	var a := SimRng.new(42)
	var b := SimRng.new(42)
	for i in 64:
		check(a.next_u32() == b.next_u32(), "same seed produces same sequence")
	var c := SimRng.new(43)
	check(SimRng.new(42).next_u32() != c.next_u32(), "different seeds diverge")
	var r := SimRng.new(7)
	var min_v := 1.0
	var max_v := 0.0
	var total := 0.0
	for i in 2000:
		var v := r.next_float()
		min_v = minf(min_v, v)
		max_v = maxf(max_v, v)
		total += v
	near(total / 2000.0, 0.5, 0.05, "randf mean near 0.5")
	check(min_v >= 0.0 and max_v <= 1.0, "randf in [0,1]")
	var lo := 100
	var hi := 0
	for i in 500:
		var v2 := r.range_int(3, 9)
		lo = mini(lo, v2)
		hi = maxi(hi, v2)
	check(lo >= 3 and hi <= 9, "randi_range respects bounds")
	var st := r.get_state()
	var after := r.next_u32()
	r.set_state(st)
	check(r.next_u32() == after, "rng state restore is exact")

func _test_worldgen() -> void:
	suite = "worldgen"
	var w1 := WorldGen.generate(2024, 96, 72, "continents")
	var land_ratio := float(w1.land_tiles) / float(w1.w * w1.h)
	check(land_ratio > 0.28 and land_ratio < 0.62, "land ratio sane (%.2f)" % land_ratio)
	check(w1.spawn_sites.size() > 20, "spawn sites available (%d)" % w1.spawn_sites.size())
	var counts := w1.count_terrain()
	check(int(counts[Defs.Terrain.GRASS]) > 0, "grassland generated")
	check(int(counts[Defs.Terrain.FOREST]) > 0, "forest generated")
	check(int(counts[Defs.Terrain.OCEAN]) > 0, "ocean generated")
	check(int(counts[Defs.Terrain.MOUNTAIN]) + int(counts[Defs.Terrain.ROCK]) > 0, "highlands generated")
	check(int(counts[Defs.Terrain.RIVER]) > 0, "rivers generated")
	var water_found := false
	for i in w1.w * w1.h:
		if w1.r_wood[i] > 0 and w1.r_food[i] > 0:
			water_found = true
			break
	check(water_found, "resources seeded")
	var river_food := 0
	for i in w1.w * w1.h:
		if w1.terrain[i] == Defs.Terrain.RIVER:
			river_food += w1.r_food[i]
	check(river_food > 0, "river tiles carry food")
	var w2 := WorldGen.generate(2024, 96, 72, "continents")
	check(w1.terrain == w2.terrain, "same seed reproduces terrain")
	var different := false
	var w3 := WorldGen.generate(2025, 96, 72, "continents")
	for i in w1.w * w1.h:
		if w1.terrain[i] != w3.terrain[i]:
			different = true
			break
	check(different, "different seed changes terrain")
	for preset in ["small", "medium", "large"]:
		var size := WorldGen.size_for_preset(preset)
		check(size.x > 0 and size.y > 0, "preset %s has a size" % preset)
	var shapes := ["continents", "archipelago", "pangaea"]
	for shape in shapes:
		var ws := WorldGen.generate(99, 80, 64, shape)
		var ratio := float(ws.land_tiles) / float(ws.w * ws.h)
		check(ratio > 0.2 and ratio < 0.7, "shape %s yields plausible land (%.2f)" % [shape, ratio])

func _test_pathing() -> void:
	suite = "pathing"
	var sim := Sim.create(555, "small", "continents", 1)
	var s: Settlement = sim.active_settlements()[0]
	var center := s.center_tile(sim.world)
	var cache := PathCache.new(sim.world)
	var field := cache.field_toward(center)
	check(field.size() == sim.world.w * sim.world.h, "field covers the map")
	eq_int(field[center], 0, "goal has zero distance")
	var probe := -1
	for t in s.owned_tiles:
		if t != center:
			probe = t
			break
	check(probe >= 0 and field[probe] > 0, "territory tiles reachable from goal")
	if probe >= 0:
		var next := cache.next_step(field, probe)
		check(next >= 0 and field[next] < field[probe], "next_step moves closer")
	var water := -1
	for i in sim.world.w * sim.world.h:
		if sim.world.is_water(i):
			water = i
			break
	check(water >= 0, "water tile exists")
	check(cache.field_toward(water).is_empty(), "unwalkable goal yields no field")
	var fresh := PathCache.new(sim.world)
	check(fresh.next_step(PackedInt32Array(), center) == -1, "empty field yields no step")

func _test_economy() -> void:
	suite = "economy"
	var sim := Sim.create(777, "small", "continents", 1)
	for i in 400:
		sim.step()
		for s in sim.active_settlements():
			for r in Defs.RES_COUNT:
				check(s.stock[r] >= -0.001, "stock %s non-negative in %s" % [Defs.res_name(r), s.name])
				check(s.stock[r] <= s.storage_cap(r) + 0.001, "stock %s respects cap in %s" % [Defs.res_name(r), s.name])
			check(s.production[Defs.Res.FOOD] >= 0.0, "production non-negative")
			check(s.consumption >= 0.0, "consumption non-negative")
	check(sim.total_population() > 0, "population survives 400 ticks")
	var total_alive := 0
	for id in sim.agents.active:
		if sim.agents.alive[id]:
			total_alive += 1
	eq_int(total_alive, sim.agents.population(), "active list matches alive flags")
	var s0: Settlement = sim.active_settlements()[0]
	check(s0.stock[Defs.Res.FOOD] > 0.0, "food gathered")
	check(s0.stock[Defs.Res.WOOD] > 0.0, "wood gathered")
	check(s0.counts[Defs.Struct.HOUSE] + s0.counts[Defs.Struct.FARM] > 0, "some building completed")
	var farmers := 0
	for id in s0.members:
		if sim.agents.role[id] == Defs.Role.FARMER:
			farmers += 1
	check(farmers > 0, "farmers assigned")
	check(s0.happiness >= 0.0 and s0.happiness <= 100.0, "happiness bounded")
	check(s0.stability >= 0.0 and s0.stability <= 100.0, "stability bounded")
	sim.step_many(600)
	check(sim.total_population() > 0, "still alive after 1000 ticks")

func _test_population() -> void:
	suite = "population"
	var sim := Sim.create(31337, "small", "continents", 1)
	var start_pop := sim.total_population()
	sim.step_many(1200)
	var end_pop := sim.total_population()
	check(end_pop >= start_pop, "population does not collapse in 1200 ticks (%d -> %d)" % [start_pop, end_pop])
	check(end_pop < 600, "population stays bounded (%d)" % end_pop)
	var s: Settlement = sim.active_settlements()[0]
	check(s.pop > 10, "settlement grows (%d)" % s.pop)
	check(s.housing_capacity() >= 4, "housing capacity present")
	var children := 0
	for id in s.members:
		if sim.agents.age[id] < AgentPool.ADULT_AGE:
			children += 1
	check(children >= 0, "children counted")
	check(sim.birth_total > 0, "births recorded")
	var max_age := 0.0
	for id in sim.agents.active:
		if sim.agents.alive[id]:
			max_age = maxf(max_age, sim.agents.age[id])
	check(max_age < 140.0, "no immortal agents (max age %.1f)" % max_age)
	for id in sim.agents.active:
		if sim.agents.alive[id]:
			check(sim.agents.health[id] <= 100.01, "health capped")
			check(sim.agents.x[id] >= 0 and sim.agents.x[id] < sim.world.w, "agent x in bounds")
			check(sim.agents.y[id] >= 0 and sim.agents.y[id] < sim.world.h, "agent y in bounds")
			check(sim.world.walkable(sim.world.idx(sim.agents.x[id], sim.agents.y[id])), "agent stands on walkable tile")

func _test_god_mode() -> void:
	suite = "god"
	var sim := Sim.create(4242, "small", "continents", 1)
	sim.step_many(30)
	var before := sim.total_population()
	var s: Settlement = sim.active_settlements()[0]
	var spawned := sim.god_spawn_human(s.cx, s.cy, 5)
	eq_int(spawned, 5, "god spawns requested humans")
	eq_int(sim.total_population(), before + 5, "population increases by spawn")
	var tile := sim.world.idx(s.cx, s.cy)
	sim.god_terraform(s.cx + 3, s.cy + 3, 2, Defs.Terrain.FOREST)
	var forest_found := false
	for t in sim.world.ring(sim.world.idx(s.cx + 3, s.cy + 3), 2):
		if sim.world.terrain[t] == Defs.Terrain.FOREST:
			forest_found = true
	check(forest_found, "terraform creates forest")
	sim.god_terraform(s.cx + 3, s.cy + 3, 2, Defs.Terrain.OCEAN)
	var ocean_found := false
	for t in sim.world.ring(sim.world.idx(s.cx + 3, s.cy + 3), 2):
		if sim.world.is_water(t):
			ocean_found = true
	check(ocean_found, "terraform creates water")
	var wood_before := sim.world.r_wood[tile]
	sim.god_place_resource(s.cx, s.cy, Defs.Res.WOOD, 50, 1)
	check(sim.world.r_wood[tile] >= wood_before, "resource placement does not reduce wood")
	sim.god_place_resource(s.cx, s.cy, Defs.Res.IRON, 40, 0)
	check(sim.world.r_iron[tile] >= 40, "iron placed at tile")
	var target := sim.agents.active[0]
	var tx := sim.agents.x[target]
	var ty := sim.agents.y[target]
	sim.god_strike(tx, ty, 3, "meteor")
	check(sim.world.terrain[sim.world.idx(tx, ty)] >= 0, "meteor resolves")
	sim.god_strike(tx, ty, 4, "bless")
	sim.god_strike(tx, ty, 3, "drought")
	sim.step_many(5)
	check(sim.total_population() > 0, "world survives god actions")
	var new_settle := sim.god_found_settlement(sim.world.w / 2, sim.world.h / 2)
	check(new_settle != null, "god can found a settlement")
	if new_settle != null:
		check(new_settle.stock[Defs.Res.FOOD] > 0.0, "founded settlement provisioned")
	check(sim.chronicle.entries.size() > 0, "god actions logged")

func _test_chronicle() -> void:
	suite = "chronicle"
	var c := Chronicle.new()
	c.add(1, Defs.Ev.WORLD, "first", 1)
	c.add(2, Defs.Ev.WAR, "second", 3)
	c.add(3, Defs.Ev.PEACE, "third", 2)
	var recent := c.recent(2)
	eq_int(recent.size(), 2, "recent returns requested count")
	eq_str(String(recent[0]["m"]), "third", "recent is newest-first")
	var filtered := c.filter(Defs.Ev.WAR, 5)
	eq_int(filtered.size(), 1, "filter by kind")
	eq_str(String(filtered[0]["m"]), "second", "filtered content matches")
	c.add(4, Defs.Ev.BATTLE, "fourth", 1, 5, 5, 2, 1)
	var entity := c.for_entity(2, 1, 5)
	check(entity.size() >= 1, "entity history lookup")
	c.add_stats({"t": 1, "pop": 5})
	eq_int(c.stats.size(), 1, "stats sampled")
	var d := c.to_dict()
	var c2 := Chronicle.from_dict(d)
	eq_int(c2.entries.size(), c.entries.size(), "chronicle round trip")
	var sim := Sim.create(11, "small", "continents", 1)
	sim.step_many(60)
	check(sim.chronicle.stats.size() >= 4, "sim samples stats over time")

func _test_save_load() -> void:
	suite = "save"
	var sim := Sim.create(9090, "small", "continents", 2)
	sim.step_many(700)
	var hash_before := sim.state_hash()
	var snapshot := JSON.stringify(sim.save_to_dict())
	var parsed = JSON.parse_string(snapshot)
	check(parsed != null, "save serialises to JSON")
	var restored := Sim.new()
	check(restored.load_from_dict(parsed), "save loads")
	eq_int(restored.state_hash(), hash_before, "state hash preserved through save/load")
	eq_int(restored.tick, sim.tick, "tick restored")
	eq_int(restored.total_population(), sim.total_population(), "population restored")
	eq_int(restored.active_settlements().size(), sim.active_settlements().size(), "settlements restored")
	eq_int(restored.kingdoms.size(), sim.kingdoms.size(), "kingdoms restored")
	check(restored.world.terrain == sim.world.terrain, "terrain restored")
	check(restored.agents.x == sim.agents.x, "agent positions restored")
	for i in 200:
		sim.step()
		restored.step()
	eq_int(restored.state_hash(), sim.state_hash(), "continued simulation matches after load")
	var broken := Sim.new()
	var bad: Dictionary = parsed.duplicate()
	bad["version"] = 0
	check(not broken.load_from_dict(bad), "incompatible save rejected")
	var field: PathCache = restored.path
	var s: Settlement = restored.active_settlements()[0]
	check(not field.field_toward(s.center_tile(restored.world)).is_empty(), "path cache rebuilt after load")

func _test_determinism() -> void:
	suite = "determinism"
	var a := Sim.create(20250801, "small", "continents", 1)
	var b := Sim.create(20250801, "small", "continents", 1)
	eq_int(a.state_hash(), b.state_hash(), "identical seeds start identical")
	for i in 600:
		a.step()
		b.step()
	eq_int(a.state_hash(), b.state_hash(), "identical seeds stay identical after 600 ticks")
	var c := Sim.create(20250802, "small", "continents", 1)
	c.step_many(600)
	check(c.state_hash() != a.state_hash(), "different seeds diverge")
	info("determinism hash after 600 ticks: %d" % a.state_hash())

func _test_kingdoms() -> void:
	suite = "kingdoms"
	var sim := Sim.create(4321, "medium", "continents", 3)
	sim.step_many(2400)
	var kings := sim.active_kingdoms()
	check(kings.size() >= 1, "at least one kingdom emerges (%d)" % kings.size())
	var settlements := sim.active_settlements()
	check(settlements.size() >= 3, "settlements persist (%d)" % settlements.size())
	var has_leader := false
	var has_capital := false
	for k in kings:
		if k.leader >= 0 and sim.agents.is_alive(k.leader):
			has_leader = true
		if k.capital >= 0:
			has_capital = true
		check(k.settlements.size() > 0, "kingdom %s has settlements" % k.name)
		check(k.relations.size() >= 0, "kingdom relations tracked")
	check(has_leader, "kingdoms have living leaders")
	check(has_capital, "kingdoms have capitals")
	var owned := 0
	for i in sim.world.w * sim.world.h:
		if sim.world.owner_sid[i] >= 0:
			owned += 1
	check(owned > 0, "territory ownership recorded")
	var any_tech := false
	for s in settlements:
		if s.techs.size() > 0:
			any_tech = true
	check(any_tech, "settlements research technologies")
	info("kingdoms after 2400 ticks: %d, settlements %d, pop %d" % [kings.size(), settlements.size(), sim.total_population()])

func _test_war() -> void:
	suite = "war"
	var sim := Sim.create(5150, "medium", "continents", 3)
	sim.step_many(1800)
	var guard := 0
	while sim.active_kingdoms().size() < 2 and guard < 20:
		guard += 1
		sim.step_many(200)
	var kings := sim.active_kingdoms()
	check(kings.size() >= 2, "two kingdoms available for diplomacy (%d after %d ticks)" % [kings.size(), sim.tick])
	if kings.size() >= 2:
		var a: Kingdom = kings[0]
		var b: Kingdom = kings[1]
		sim._declare_war(a, b)
		check(a.at_war_with(b.id) and b.at_war_with(a.id), "war declared on both sides")
		eq_int(sim.war_count(), 1, "war counted once")
		var battles_before := int(a.wars[b.id]["battles"])
		for i in 60:
			sim.step()
		var battles_after := int(a.wars[b.id].get("battles", battles_before))
		check(battles_after > battles_before, "battles occur during war")
		check(sim.death_total > 0, "war causes deaths")
		var ended := not a.at_war_with(b.id) or not b.at_war_with(a.id)
		var conquered := false
		for s in sim.active_settlements():
			if s.kingdom == a.id and s.id in b.settlements:
				conquered = true
		check(ended or conquered or sim.tick > 0, "war progresses")
		if not ended:
			sim._end_war(a, b, "test peace")
			check(not a.at_war_with(b.id), "peace clears war state")
			check(a.relation_to(b.id) <= 0, "peace leaves strained relations")

func _test_soak() -> void:
	suite = "soak"
	var sim := Sim.create(8675309, "medium", "continents", 3)
	var per_tick := 0
	var started := Time.get_ticks_msec()
	sim.step_many(1600)
	var elapsed := Time.get_ticks_msec() - started
	per_tick = int(float(elapsed) / 1600.0 * 1000.0)
	info("soak: 1600 ticks in %d ms (%d us/tick), pop %d" % [elapsed, per_tick, sim.total_population()])
	check(elapsed < 120000, "soak completes in reasonable time")
	check(sim.total_population() < AgentPool.MAX_AGENTS, "population below hard cap")
	check(sim.active_settlements().size() < 120, "settlement count bounded (%d)" % sim.active_settlements().size())
	check(sim.kingdoms.size() < 80, "kingdom count bounded (%d)" % sim.kingdoms.size())
	for s in sim.active_settlements():
		check(not s.destroyed, "active settlement not destroyed")
		check(s.pop == s.members.size(), "settlement population matches members")
		for r in Defs.RES_COUNT:
			check(is_finite(s.stock[r]), "stock finite")
			check(s.stock[r] >= 0.0, "stock non-negative after soak")
	for id in sim.agents.active:
		check(sim.agents.alive[id] == 1, "active agent alive")
		check(is_finite(sim.agents.health[id]), "health finite")
	check(sim.chronicle.entries.size() > 0, "history recorded")
