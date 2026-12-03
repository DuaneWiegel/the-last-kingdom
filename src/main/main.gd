extends Node

const SAVE_DIR := "user://saves"

var sim: Sim
var view: WorldView
var camera: WorldCamera
var hud: Hud

var speed_levels := [0, 1, 2, 5, 20, 60]
var speed_index := 2
var current_tps := 0.0

var _tick_accum := 0.0
var _ticks_this_second := 0
var _second_accum := 0.0
var _max_steps_per_frame := 24

var tool := ""
var tool_radius := 2
var _panning := false
var _dragging := false
var _drag_start := Vector2.ZERO

var world_seed := 1337
var preset := "medium"
var shape := "continents"
var starts := 2

func _ready() -> void:
	parse_cmdline()
	view = WorldView.new()
	view.name = "World"
	add_child(view)
	camera = WorldCamera.new()
	camera.name = "GameCamera"
	add_child(camera)
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	hud = Hud.new()
	hud.name = "HUD"
	layer.add_child(hud)
	start_new_world(world_seed, preset, shape, starts)
	if not OS.get_cmdline_user_args().is_empty():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--speed="):
				var s := clampi(int(arg.substr(8)), 0, speed_levels.size() - 1)
				speed_index = s
	hud.set_speed_display(speed_index)

func parse_cmdline() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			world_seed = int(arg.substr(7))
		elif arg.begins_with("--preset="):
			preset = arg.substr(9)
		elif arg.begins_with("--shape="):
			shape = arg.substr(8)
		elif arg.begins_with("--start="):
			starts = clampi(int(arg.substr(8)), 1, 3)

func start_new_world(seed_value: int, size_preset: String, world_shape: String, start_count: int) -> void:
	world_seed = seed_value
	preset = size_preset
	shape = world_shape
	starts = start_count
	sim = Sim.create(seed_value, preset, shape, starts)
	view.setup(sim)
	camera.setup(view)
	camera.fit_world()
	hud.setup(self, sim, view)
	_tick_accum = 0.0
	hud.flash("World %d created - %s, %s" % [seed_value, preset, shape])

func new_world(seed_value: int, size_preset: String, world_shape: String, start_count: int) -> void:
	start_new_world(seed_value, size_preset, world_shape, start_count)

func _process(delta: float) -> void:
	if sim == null:
		return
	_handle_keyboard_pan(delta)
	var tps: float = speed_levels[speed_index]
	if tps > 0.0:
		_tick_accum += delta * tps
		var steps := 0
		while _tick_accum >= 1.0 and steps < _max_steps_per_frame:
			sim.step()
			_tick_accum -= 1.0
			steps += 1
			_ticks_this_second += 1
		if _tick_accum > 2.0:
			_tick_accum = 0.0
	else:
		_tick_accum = 0.0
	view.interp = clampf(_tick_accum, 0.0, 1.0)
	view.refresh()
	_second_accum += delta
	if _second_accum >= 1.0:
		current_tps = float(_ticks_this_second) / _second_accum
		_ticks_this_second = 0
		_second_accum = 0.0

func _handle_keyboard_pan(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir != Vector2.ZERO:
		camera.move_axis(dir, delta)
	if Input.is_key_pressed(KEY_Q):
		camera.zoom_at(get_viewport().get_visible_rect().size * 0.5, 1.0 + delta)
	if Input.is_key_pressed(KEY_E):
		camera.zoom_at(get_viewport().get_visible_rect().size * 0.5, 1.0 / (1.0 + delta))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)

func _handle_key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_SPACE:
			if speed_index == 0:
				set_speed(2, 2)
			else:
				set_speed(0, 0)
		KEY_1:
			set_speed(1, 1)
		KEY_2:
			set_speed(2, 2)
		KEY_3:
			set_speed(3, 5)
		KEY_4:
			set_speed(4, 20)
		KEY_5:
			set_speed(5, 60)
		KEY_F1:
			hud.toggle_help()
		KEY_F5:
			request_save()
		KEY_F9:
			request_load()
		KEY_ESCAPE:
			set_tool("")
			view.selected_agent = -1
			view.selected_settlement = -1
			view.selected_tile = -1
		KEY_F:
			camera.fit_world()

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		camera.zoom_at(event.position, 1.12)
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		camera.zoom_at(event.position, 1.0 / 1.12)
	elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = event.pressed
		if not event.pressed:
			_dragging = false
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = false
			_drag_start = event.position
		else:
			if not _dragging:
				_click_map(event.position)

func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _panning:
		camera.pan_pixels(-event.relative)
		_dragging = true
	elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.position.distance_to(_drag_start) > 6.0:
			_dragging = true
			camera.pan_pixels(-event.relative)
	view.hover_tile = view.tile_from_world(view.get_local_mouse_position())
	view.tool_radius = tool_radius if tool != "" else 0

func _click_map(screen_pos: Vector2) -> void:
	var world_pos := view.get_global_mouse_position()
	var tile := view.tile_from_world(world_pos)
	if tile < 0:
		return
	if tool != "":
		_apply_tool(tile)
		return
	var s := sim.settlement_at_tile(tile)
	if s != null:
		select_settlement(s.id)
		return
	var agent := sim.agent_at_tile(tile)
	if agent < 0:
		for nb in sim.world.ring(tile, 1):
			agent = sim.agent_at_tile(nb)
			if agent >= 0:
				break
	if agent >= 0:
		select_agent(agent)
		return
	view.selected_settlement = -1
	view.selected_agent = -1
	view.selected_tile = tile
	hud.focus_kingdom(-1)

func select_settlement(sid: int) -> void:
	view.selected_settlement = sid
	view.selected_agent = -1
	view.selected_tile = -1
	hud.focus_kingdom(-1)
	if hud._tab != "inspect":
		hud._set_tab("inspect")
	hud._update_body()

func select_agent(id: int) -> void:
	view.selected_agent = id
	view.selected_settlement = -1
	view.selected_tile = -1
	hud.focus_kingdom(-1)
	if hud._tab != "inspect":
		hud._set_tab("inspect")
	hud._update_body()

func focus_tile(tile: int) -> void:
	camera.focus_tile(tile)

func _apply_tool(tile: int) -> void:
	var x := tile % sim.world.w
	var y := tile / sim.world.w
	var radius := hud.brush_radius()
	if tool == "spawn":
		sim.god_spawn_human(x, y, 1)
	elif tool == "found":
		if sim.god_found_settlement(x, y) == null:
			hud.flash("Cannot found a settlement here")
	elif tool.begins_with("terraform:"):
		sim.god_terraform(x, y, radius, int(tool.substr(10)))
	elif tool.begins_with("resource:"):
		sim.god_place_resource(x, y, int(tool.substr(9)), 40, maxi(1, radius))
	elif tool.begins_with("disaster:"):
		sim.god_strike(x, y, maxi(1, radius + 1), tool.substr(9))
	view.selected_tile = tile

func set_tool(mode: String) -> void:
	tool = mode
	view.tool_radius = hud.brush_radius() if mode.begins_with("terraform") or mode.begins_with("resource") or mode.begins_with("disaster") else 0
	hud.flash("Tool: " + tool_description())

func tool_description() -> String:
	if tool == "":
		return "inspect"
	if tool == "spawn":
		return "spawn human"
	if tool == "found":
		return "found settlement"
	if tool.begins_with("terraform:"):
		return "paint " + Defs.terrain_name(int(tool.substr(10)))
	if tool.begins_with("resource:"):
		return "seed " + Defs.res_name(int(tool.substr(9)))
	if tool.begins_with("disaster:"):
		return tool.substr(9)
	return tool

func toggle_view(what: String) -> void:
	match what:
		"borders":
			view.show_borders = not view.show_borders
			view._paint_all()
		"agents":
			view.show_agents = not view.show_agents
		"names":
			view.show_names = not view.show_names
		"tint":
			view.show_territory_tint = not view.show_territory_tint
			view._paint_all()

func set_speed(index: int, _tps: int) -> void:
	speed_index = clampi(index, 0, speed_levels.size() - 1)
	hud.set_speed_display(speed_index)

func request_save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := "%s/genesis_%s.json" % [SAVE_DIR, stamp]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		hud.flash("Could not write save file")
		return
	f.store_string(JSON.stringify(sim.save_to_dict()))
	f.close()
	hud.flash("Saved to " + path)

func request_load() -> void:
	var path := latest_save_path()
	if path == "":
		hud.flash("No save files found")
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		hud.flash("Could not open " + path)
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data == null:
		hud.flash("Save file is corrupt")
		return
	var loaded := Sim.new()
	if not loaded.load_from_dict(data):
		hud.flash("Save file version is incompatible")
		return
	sim = loaded
	view.setup(sim)
	camera.setup(view)
	camera.fit_world()
	hud.setup(self, sim, view)
	hud.flash("Loaded " + path)

func latest_save_path() -> String:
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return ""
	var best := ""
	var best_time := -1
	for file in dir.get_files():
		if not file.ends_with(".json"):
			continue
		var t := FileAccess.get_modified_time(SAVE_DIR + "/" + file)
		if t > best_time:
			best_time = t
			best = SAVE_DIR + "/" + file
	return best
