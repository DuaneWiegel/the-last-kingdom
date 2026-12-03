extends Node

var args := {}

func _ready() -> void:
	args = _parse_args(OS.get_cmdline_user_args())
	var mode := String(args.get("mode", "tests"))
	match mode:
		"tests":
			_run_tests()
		"soak":
			_run_soak()
		"bench":
			_run_bench()
		"profile":
			_run_profile()
		"preview":
			_run_preview()
		"ui":
			_run_ui_smoke()
		"loaddiff":
			_run_loaddiff()
		_:
			push_error("Unknown mode: " + mode)
			get_tree().quit(2)

func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out := {}
	for a in raw:
		if a.begins_with("--"):
			var body := a.substr(2)
			var eq := body.find("=")
			if eq >= 0:
				out[body.substr(0, eq)] = body.substr(eq + 1)
			else:
				out[body] = "true"
	return out

func _run_tests() -> void:
	var suite := TestSuite.new()
	suite.run_all()
	print("")
	print("================ TEST SUMMARY ================")
	for line in suite.log_lines:
		print(line)
	if suite.failures.is_empty():
		print("PASS: %d checks" % suite.checks)
	else:
		print("FAIL: %d failures out of %d checks" % [suite.failures.size(), suite.checks])
		for f in suite.failures.slice(0, 40):
			print("  x ", f)
		if suite.failures.size() > 40:
			print("  ... %d more" % (suite.failures.size() - 40))
	print("==============================================")
	get_tree().quit(0 if suite.failures.is_empty() else 1)

func _run_soak() -> void:
	var seed_value := int(args.get("seed", "777"))
	var preset := String(args.get("preset", "medium"))
	var ticks := int(args.get("ticks", "6000"))
	var every := int(args.get("every", "500"))
	var shape := String(args.get("shape", "continents"))
	var starts := int(args.get("start", "1"))
	var verbose := String(args.get("verbose", "1")) == "1"
	print("[soak] seed=%d preset=%s ticks=%d shape=%s start=%d" % [seed_value, preset, ticks, shape, starts])
	var started := Time.get_ticks_msec()
	var gen_started := Time.get_ticks_msec()
	var sim := Sim.create(seed_value, preset, shape, starts)
	print("[soak] worldgen %d ms, land %d/%d" % [Time.get_ticks_msec() - gen_started, sim.world.land_tiles, sim.world.w * sim.world.h])
	var checkpoint := 0
	var max_pop := 0
	var max_set := 0
	var max_king := 0
	var min_pop := 1 << 30
	for i in ticks:
		sim.step()
		max_pop = maxi(max_pop, sim.total_population())
		max_set = maxi(max_set, sim.active_settlements().size())
		max_king = maxi(max_king, sim.active_kingdoms().size())
		if i == 0:
			min_pop = sim.total_population()
		min_pop = mini(min_pop, sim.total_population())
		if (i + 1) % every == 0 or i == ticks - 1:
			checkpoint += 1
			var sample := sim.chronicle.stats[sim.chronicle.stats.size() - 1] if not sim.chronicle.stats.is_empty() else {}
			print("[soak] t=%d pop=%d set=%d king=%d wars=%d births=%d deaths=%d hap=%.1f food=%.1f" % [
				sim.tick, sim.total_population(), sim.active_settlements().size(),
				sim.active_kingdoms().size(), sim.war_count(), sim.birth_total, sim.death_total,
				float(sample.get("hap", 0.0)), float(sample.get("food", 0.0))])
			if verbose:
				for sv in sim.active_settlements():
					var farmers := 0
					var woodcutters := 0
					var builders := 0
					var soldiers := 0
					var idle := 0
					for id in sv.members:
						match sim.agents.role[id]:
							Defs.Role.FARMER:
								farmers += 1
							Defs.Role.WOODCUTTER:
								woodcutters += 1
							Defs.Role.BUILDER:
								builders += 1
							Defs.Role.SOLDIER:
								soldiers += 1
							Defs.Role.NONE, Defs.Role.IDLE:
								idle += 1
					var hist := PackedInt32Array()
					hist.resize(Defs.Role.size())
					for id in sv.members:
						hist[sim.agents.role[id]] += 1
					var hist_txt := ""
					for r in Defs.Role.size():
						if hist[r] > 0:
							hist_txt += "%s:%d " % [Defs.role_name(r), hist[r]]
					print("      roles ", hist_txt)
					var shown := 0
					for id in sv.members:
						if sim.agents.role[id] == Defs.Role.FARMER and shown < 4:
							shown += 1
							var wt: int = sim.agents.work_tile[id]
							var at_tile: int = sim.world.idx(sim.agents.x[id], sim.agents.y[id])
							print("      farmer ", id, " work=", wt, " struct=", (sim.world.structure[wt] if wt >= 0 else -9), " rf=", (sim.world.r_food[wt] if wt >= 0 else -9), " atwork=", at_tile == wt, " state=", Defs.state_name(sim.agents.state[id]), " tile_owned=", (sim.world.owner_sid[wt] if wt >= 0 else -9), " farm_tiles=", sv.tiles_food.size())
					print("   %-12s pop=%-3d ad=%-3d cap=%-3d F=%-2d W=%-2d B=%-2d S=%-2d I=%-2d farms=%-2d houses=%-2d prod=%.1f cons=%.1f food=%.0f/%.0f wood=%.0f stone=%.0f build=%s %.0f%% hap=%.0f" % [
						sv.name, sv.pop, sv.adults, sv.housing_capacity(), farmers, woodcutters, builders, soldiers, idle,
						sv.counts[Defs.Struct.FARM], sv.counts[Defs.Struct.HOUSE], sv.production[Defs.Res.FOOD],
						sv.consumption, sv.stock[Defs.Res.FOOD], sv.storage_cap(Defs.Res.FOOD),
						sv.stock[Defs.Res.WOOD], sv.stock[Defs.Res.STONE],
						Defs.struct_name(sv.build_type), 100.0 * sv.build_progress / maxf(1.0, float(Defs.STRUCT_LABOR[sv.build_type])),
						sv.happiness])
	var elapsed := Time.get_ticks_msec() - started
	var tps := float(ticks) / maxf(0.001, float(elapsed) / 1000.0)
	print("[soak] range pop %d..%d, settlements max %d, kingdoms max %d" % [min_pop, max_pop, max_set, max_king])
	print("[soak] %d ticks in %d ms => %.0f ticks/sec, events=%d" % [ticks, elapsed, tps, sim.chronicle.entries.size()])
	var notable := sim.chronicle.recent(12, 2)
	for e in notable:
		print("[history] y%d %s" % [Defs.year_of(int(e["t"])), e["m"]])
	var ks := sim.active_kingdoms()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			var a: Kingdom = ks[i]
			var b: Kingdom = ks[j]
			print("[diplo] %s <-> %s rel=%d friction=%d war=%s size=%d/%d" % [
				a.name, b.name, a.relation_to(b.id), sim._border_friction(a, b),
				str(a.at_war_with(b.id)), a.settlements.size(), b.settlements.size()])
	print("[soak] final hash=%d" % sim.state_hash())
	_write_artifact(seed_value, preset, shape, ticks, started, sim)
	get_tree().quit(0)

func _write_artifact(seed_value: int, preset: String, shape: String, ticks: int, started: int, sim: Sim) -> void:
	var dir := "res://artifacts"
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/soak_%d.json" % [dir, seed_value]
	var payload := {
		"seed": seed_value,
		"preset": preset,
		"shape": shape,
		"ticks": ticks,
		"tick": sim.tick,
		"population": sim.total_population(),
		"settlements": sim.active_settlements().size(),
		"kingdoms": sim.active_kingdoms().size(),
		"births": sim.birth_total,
		"deaths": sim.death_total,
		"wars": sim.war_total,
		"conquests": sim.conquest_total,
		"hash": sim.state_hash(),
		"stats": sim.chronicle.stats,
	}
	var f := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload))
		f.close()
		print("[soak] wrote %s" % path)

func _run_bench() -> void:
	var ticks := int(args.get("ticks", "2000"))
	var preset := String(args.get("preset", "medium"))
	var seed_value := int(args.get("seed", "1234"))
	var starts := int(args.get("start", "3"))
	var bench_shape := String(args.get("shape", "continents"))
	print("[bench] preset=%s ticks=%d seed=%d start=%d shape=%s" % [preset, ticks, seed_value, starts, bench_shape])
	var gen_start := Time.get_ticks_msec()
	var sim := Sim.create(seed_value, preset, bench_shape, starts)
	var gen_ms := Time.get_ticks_msec() - gen_start
	print("[bench] worldgen=%d ms, land tiles=%d" % [gen_ms, sim.world.land_tiles])
	var measured := 0
	var window_start := Time.get_ticks_msec()
	var window_ticks := 0
	var next_report := 50
	for i in ticks:
		sim.step()
		measured += 1
		window_ticks += 1
		if sim.total_population() >= next_report:
			var now := Time.get_ticks_msec()
			var ms := float(now - window_start)
			print("[bench] pop~%d: %.2f ms/tick (%d ticks sampled) set=%d king=%d" % [
				next_report, ms / maxf(1.0, float(window_ticks)), window_ticks,
				sim.active_settlements().size(), sim.active_kingdoms().size()])
			if next_report < 200:
				next_report += 50
			elif next_report < 500:
				next_report += 100
			elif next_report < 1000:
				next_report += 200
			else:
				next_report += 400
			window_start = Time.get_ticks_msec()
			window_ticks = 0
		if sim.total_population() >= 3000:
			break
	var total_ms := Time.get_ticks_msec() - gen_start
	var tps := float(measured) / maxf(0.001, float(total_ms) / 1000.0)
	print("[bench] simulated %d ticks, final pop=%d, sets=%d, kings=%d, wars=%d" % [
		measured, sim.total_population(), sim.active_settlements().size(), sim.active_kingdoms().size(), sim.war_count()])
	print("[bench] total %d ms => %.0f ticks/sec average" % [total_ms, tps])
	print("[bench] final hash=%d" % sim.state_hash())
	get_tree().quit(0)

func _run_profile() -> void:
	var ticks := int(args.get("ticks", "600"))
	var preset := String(args.get("preset", "medium"))
	var seed_value := int(args.get("seed", "4242"))
	var starts := int(args.get("start", "3"))
	var sim := Sim.create(seed_value, preset, "continents", starts)
	sim.step_many(800)
	sim.profile_enabled = true
	var t0 := Time.get_ticks_msec()
	sim.step_many(ticks)
	var wall := Time.get_ticks_msec() - t0
	var names := ["regrow", "members", "settlements", "agents", "compact", "kingdoms", "diplomacy", "wars", "pioneers/stats", "events/cleanup", "agent vitals", "agent think", "agent act"]
	print("[profile] pop=%d set=%d king=%d ticks=%d wall=%d ms (%.2f ms/tick)" % [
		sim.total_population(), sim.active_settlements().size(), sim.active_kingdoms().size(),
		ticks, wall, float(wall) / float(ticks)])
	var total := 0.0
	for i in 10:
		total += sim.profile_us[i]
	for i in 13:
		print("[profile] %-14s %6.2f ms/tick (%4.1f%%)" % [names[i], sim.profile_us[i] / float(ticks) / 1000.0,
			100.0 * sim.profile_us[i] / maxf(1.0, total)])
	get_tree().quit(0)

func _run_preview() -> void:
	var seed_value := int(args.get("seed", "2024"))
	var preset := String(args.get("preset", "medium"))
	var ticks := int(args.get("ticks", "2400"))
	var starts := int(args.get("start", "3"))
	var sim := Sim.create(seed_value, preset, "continents", starts)
	sim.step_many(ticks)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	var terrain_tex := PixelArt.build_terrain_atlas()
	var structure_tex := PixelArt.structure_atlas()
	terrain_tex.get_image().save_png("res://artifacts/atlas_terrain.png")
	structure_tex.get_image().save_png("res://artifacts/atlas_structures.png")
	var painter := MapPainter.new(sim, terrain_tex.get_image())
	painter.structure_atlas = structure_tex.get_image()
	var map := painter.paint_world(true, true)
	map.save_png("res://artifacts/preview_map.png")
	var small := map.duplicate()
	small.resize(sim.world.w * 4, sim.world.h * 4, Image.INTERPOLATE_NEAREST)
	small.save_png("res://artifacts/preview_map_small.png")
	var focus: Settlement = sim.active_settlements()[0]
	for s in sim.active_settlements():
		if s.kingdom >= 0 and s.pop > focus.pop:
			focus = s
	var crop_x := clampi(focus.cx * PixelArt.TILE - 160, 0, maxi(0, map.get_width() - 320))
	var crop_y := clampi(focus.cy * PixelArt.TILE - 120, 0, maxi(0, map.get_height() - 240))
	var crop := map.get_region(Rect2i(crop_x, crop_y, 320, 240))
	crop.resize(960, 720, Image.INTERPOLATE_NEAREST)
	crop.save_png("res://artifacts/preview_crop.png")
	print("[preview] saved %dx%d map, pop=%d set=%d king=%d" % [
		map.get_width(), map.get_height(), sim.total_population(),
		sim.active_settlements().size(), sim.active_kingdoms().size()])
	get_tree().quit(0)

var _ui_failures: Array[String] = []

func _ui_check(cond: bool, msg: String) -> void:
	if not cond:
		_ui_failures.append(msg)

func _run_ui_smoke() -> void:
	_ui_failures.clear()
	var packed: PackedScene = load("res://src/main/Main.tscn")
	_ui_check(packed != null, "Main scene loads")
	var scene = packed.instantiate()
	add_child(scene)
	for i in 5:
		await get_tree().process_frame
	var main = scene
	var sim: Sim = main.sim
	var hud: Hud = main.hud
	var view: WorldView = main.view
	_ui_check(sim != null, "simulation created")
	_ui_check(hud != null and hud.top_bar != null, "HUD built")
	_ui_check(view != null and view.painter != null, "world view built")
	_ui_check(sim.total_population() > 0, "inhabitants exist")
	var vp := Vector2(1440, 900)
	if get_viewport() != null:
		vp = get_viewport().get_visible_rect().size
	_ui_check(hud.date_label != null and hud.date_label.text.length() > 0, "date label populated")
	_ui_check(hud.stats_label != null and hud.stats_label.text.contains("pop"), "stats label populated")
	_ui_check(hud.inspector_body != null, "inspector exists")
	_ui_check(hud.minimap != null, "minimap exists")
	_ui_check(hud.charts != null, "charts exist")
	var top_rect: Rect2 = hud.date_label.get_global_rect()
	_ui_check(top_rect.position.x >= 0.0 and top_rect.position.y >= 0.0, "header inside viewport")
	_ui_check(hud.help_panel != null and not hud.help_panel.visible, "help hidden by default")
	hud.toggle_help()
	await get_tree().process_frame
	_ui_check(hud.help_panel.visible, "help toggles on")
	hud.toggle_help()
	_ui_check(not hud.help_panel.visible, "help toggles off")
	hud._on_new_world()
	_ui_check(hud.new_world_panel.visible, "new world dialog opens")
	hud._on_new_world()
	_ui_check(not hud.new_world_panel.visible, "new world dialog closes")
	var s0: Settlement = sim.active_settlements()[0]
	main.select_settlement(s0.id)
	await get_tree().process_frame
	hud._update_body()
	_ui_check(hud.inspector_body.text.contains(s0.name), "settlement inspector shows name")
	_ui_check(hud.inspector_body.text.contains("Stores"), "settlement inspector shows economy")
	var agent_id: int = sim.agents.active[0]
	main.select_agent(agent_id)
	hud._update_body()
	_ui_check(hud.inspector_body.text.contains(sim.agents.name_of(agent_id)), "agent inspector shows name")
	hud._on_tab("realms")
	_ui_check(hud.realm_body.visible, "realms tab visible")
	hud._update_body()
	hud._on_tab("history")
	_ui_check(hud.chron_body.visible, "history tab visible")
	hud._update_body()
	_ui_check(hud.chron_body.text.contains("CHRONICLE"), "history has content")
	hud._on_tab("charts")
	_ui_check(hud.charts.visible, "charts tab visible")
	hud._on_tab("inspect")
	var tile_before := int(sim.world.terrain[sim.world.idx(s0.cx + 4, s0.cy + 4)])
	main.set_tool("terraform:%d" % Defs.Terrain.MOUNTAIN)
	main._apply_tool(sim.world.idx(s0.cx + 4, s0.cy + 4))
	_ui_check(int(sim.world.terrain[sim.world.idx(s0.cx + 4, s0.cy + 4)]) == Defs.Terrain.MOUNTAIN, "terraform tool applies")
	main.set_tool("resource:1")
	main._apply_tool(sim.world.idx(s0.cx + 4, s0.cy + 4))
	_ui_check(sim.world.r_wood[sim.world.idx(s0.cx + 4, s0.cy + 4)] > 0, "resource tool applies")
	var pop_before := sim.total_population()
	main.set_tool("spawn")
	main._apply_tool(sim.world.idx(s0.cx, s0.cy))
	_ui_check(sim.total_population() == pop_before + 1, "spawn tool adds an inhabitant")
	main.set_tool("")
	main.toggle_view("borders")
	main.toggle_view("borders")
	main.toggle_view("tint")
	main.toggle_view("tint")
	main.speed_index = 0
	var tick_before := sim.tick
	for i in 3:
		await get_tree().process_frame
	_ui_check(sim.tick == tick_before, "paused simulation does not advance")
	main.set_speed(3, 5)
	for i in 30:
		await get_tree().process_frame
	_ui_check(sim.tick > tick_before, "running simulation advances")
	main.set_speed(0, 0)
	main.request_save()
	_ui_check(main.latest_save_path() != "", "save file written")
	var tick_at_save := sim.tick
	main.request_load()
	await get_tree().process_frame
	_ui_check(main.sim != null and main.sim.tick == tick_at_save, "load restores the saved tick")
	_ui_check(main.sim.total_population() > 0, "loaded world has people")
	_ui_check(main.hud.inspector_body != null, "HUD survives reload")
	var tex := view.minimap_texture()
	_ui_check(tex != null, "minimap texture generated")
	var map_size := view.world_size_px()
	_ui_check(map_size.x > 0 and map_size.y > 0, "world has pixel size")
	view.interp = 0.5
	for i in 3:
		await get_tree().process_frame
	scene.queue_free()
	print("[ui] checks complete")
	if _ui_failures.is_empty():
		print("PASS: ui smoke")
		get_tree().quit(0)
	else:
		print("FAIL: %d ui issues" % _ui_failures.size())
		for f in _ui_failures:
			print("  x ", f)
		get_tree().quit(1)

func _fingerprint(sim: Sim) -> Dictionary:
	var d := {}
	d["sim.tick"] = sim.tick
	d["sim.rng"] = sim.rng.get_state()
	d["agents.count"] = sim.agents.population()
	d["agents.free"] = str(sim.agents.free_slots)
	d["set.count"] = sim.settlements.size()
	d["king.count"] = sim.kingdoms.size()
	for s in sim.settlements:
		var p := "s%d." % s.id
		d[p + "pop"] = s.pop
		d[p + "stock"] = str(s.stock)
		d[p + "happiness"] = s.happiness
		d[p + "stability"] = s.stability
		d[p + "foodsec"] = s.food_security
		d[p + "famine"] = s.famine_ticks
		d[p + "build"] = "%d/%.4f/%s/%d" % [s.build_type, s.build_progress, str(s.materials_paid), s.build_plan_index]
		d[p + "tech"] = "%d/%.3f" % [s.tech_mask, s.tech_points]
		d[p + "counts"] = str(s.counts)
		d[p + "structures"] = str(s.structures)
		d[p + "homes"] = str(s.owned_tiles)
		d[p + "claims"] = str(s.claims)
		d[p + "atiles"] = str(s.agent_tile)
		d[p + "warp"] = s.war_pressure
		d[p + "threat"] = s.threat
		d[p + "wealth"] = s.wealth
		d[p + "culture"] = s.culture
		d[p + "prestige"] = s.prestige
		d[p + "lastExp"] = s.last_expansion_tick
		d[p + "radius"] = s.radius
	for k in sim.kingdoms:
		var p2 := "k%d." % k.id
		d[p2 + "settle"] = str(k.settlements)
		d[p2 + "leader"] = k.leader
		d[p2 + "capital"] = k.capital
		d[p2 + "rel"] = str(k.relations)
		d[p2 + "wars"] = str(k.wars)
		d[p2 + "allies"] = str(k.allies)
		d[p2 + "treas"] = k.treasury
		d[p2 + "exh"] = k.war_exhaustion
		d[p2 + "lastwar"] = k.last_war_tick
		d[p2 + "aggr"] = k.aggression
		d[p2 + "exp"] = k.expansionism
		d[p2 + "culture"] = k.culture
		d[p2 + "prestige"] = k.prestige
		d[p2 + "collapsed"] = k.collapsed
	for id in sim.agents.active:
		var p3 := "a%d." % id
		d[p3 + "pos"] = "%d,%d:%d,%d:%d" % [sim.agents.x[id], sim.agents.y[id], sim.agents.prev_x[id], sim.agents.prev_y[id], sim.agents.moved[id]]
		d[p3 + "goal"] = "%d/%d/%d/%d" % [sim.agents.goal[id], sim.agents.work_tile[id], sim.agents.destination[id], sim.agents.sid[id]]
		d[p3 + "vitals"] = "%.3f/%.3f/%.3f/%.3f/%.3f" % [sim.agents.age[id], sim.agents.health[id], sim.agents.hunger[id], sim.agents.energy[id], sim.agents.morale[id]]
		d[p3 + "role"] = "%d/%d/%d/%d" % [sim.agents.role[id], sim.agents.state[id], sim.agents.cooldown[id], sim.agents.stuck[id]]
		d[p3 + "trait"] = "%.3f/%.3f/%.3f/%.3f/%.3f" % [sim.agents.trait_agg[id], sim.agents.trait_ind[id], sim.agents.trait_soc[id], sim.agents.trait_cur[id], sim.agents.prestige[id]]
		d[p3 + "extra"] = "%.3f/%d/%d/%d" % [sim.agents.rations[id], sim.agents.name_id[id], sim.agents.birth_tick[id], sim.agents.kid[id]]
	return d

func _run_loaddiff() -> void:
	var sim := Sim.create(4242, "small", "continents", 2)
	sim.step_many(300)
	var before := _fingerprint(sim)
	var parsed = JSON.parse_string(JSON.stringify(sim.save_to_dict()))
	var restored := Sim.new()
	if not restored.load_from_dict(parsed):
		print("[loaddiff] load failed")
		get_tree().quit(1)
		return
	var after := _fingerprint(restored)
	var diffs := 0
	for k in before.keys():
		if not after.has(k):
			print("[loaddiff] missing key ", k)
			diffs += 1
		elif str(before[k]) != str(after[k]):
			print("[loaddiff] immediate diff ", k, ": ", before[k], " != ", after[k])
			diffs += 1
		if diffs > 20:
			break
	print("[loaddiff] immediate diffs=", diffs)
	var tick_found := -1
	for step in 60:
		sim.step()
		restored.step()
		if sim.state_hash() != restored.state_hash():
			tick_found = step
			break
	print("[loaddiff] first divergence after ", tick_found, " ticks")
	if tick_found >= 0:
		var fa := _fingerprint(sim)
		var fb := _fingerprint(restored)
		var shown := 0
		for k in fa.keys():
			if not fb.has(k) or str(fa[k]) != str(fb[k]):
				print("[loaddiff] diff ", k, ": ", fa.get(k), " != ", fb.get(k))
				shown += 1
				if shown >= 25:
					break
	get_tree().quit(0)
