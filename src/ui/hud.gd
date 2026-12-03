class_name Hud
extends Control

var main: Node
var sim: Sim
var view: WorldView

var top_bar: PanelContainer
var date_label: Label
var stats_label: Label
var speed_label: Label
var tool_label: Label
var ticker: Label
var inspector_body: RichTextLabel
var realm_body: RichTextLabel
var chron_body: RichTextLabel
var charts: ChartsPanel
var minimap: TextureRect
var help_panel: PanelContainer
var new_world_panel: PanelContainer

var new_seed_edit: LineEdit
var new_size_option: OptionButton
var new_shape_option: OptionButton
var new_start_option: OptionButton
var brush_spin: SpinBox

var _tab := "inspect"
var _tab_buttons := {}
var _bodies := {}
var _update_accum := 0.0
var _focus_kingdom := -1
var _speed_index := 0
var _built := false
var flash_text := ""
var flash_time := 0.0

func setup(p_main: Node, p_sim: Sim, p_view: WorldView) -> void:
	main = p_main
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
	if not _built:
		_build()
		_built = true
	bind_sim(p_sim, p_view)

func bind_sim(p_sim: Sim, p_view: WorldView) -> void:
	sim = p_sim
	view = p_view
	_focus_kingdom = -1
	if charts != null:
		charts.sim = p_sim
	_update_header()
	_update_body()

func _build() -> void:
	_build_top_bar()
	_build_left_panel()
	_build_right_panel()
	_build_minimap()
	_build_ticker()
	_build_help()
	_build_new_world()

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p

func _label(text: String, font_size: int = 13, color: Color = UiTheme.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _button(text: String, callback: Callable, tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(callback)
	return b

func _build_top_bar() -> void:
	var bar := _panel()
	top_bar = bar
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_top = 6
	bar.offset_bottom = 54
	add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	bar.add_child(hb)
	var title := _label("GENESIS", 21, UiTheme.GOLD)
	title.add_theme_constant_override("outline_size", 0)
	hb.add_child(title)
	date_label = _label("Year 1 - Spring", 14, UiTheme.MUTED)
	hb.add_child(date_label)
	stats_label = _label("", 13, UiTheme.TEXT)
	hb.add_child(stats_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	speed_label = _label("paused", 13, UiTheme.GOLD)
	hb.add_child(speed_label)
	var speeds := [0, 1, 2, 5, 20, 60]
	var names := ["||", "1x", "2x", "5x", "20x", "60x"]
	for i in speeds.size():
		var b := _button(names[i], _on_speed.bind(i, speeds[i]), "Simulation speed")
		b.custom_minimum_size = Vector2(40, 0)
		hb.add_child(b)
	hb.add_child(_button("Save", _on_save, "Save the world (F5)"))
	hb.add_child(_button("Load", _on_load, "Load the newest save (F9)"))
	hb.add_child(_button("New World", _on_new_world, "Generate a new world"))
	hb.add_child(_button("?", _on_help, "Help (F1)"))

func _build_left_panel() -> void:
	var panel := _panel()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = 8
	panel.offset_top = 62
	panel.offset_right = 246
	panel.offset_bottom = 560
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	vbox.add_child(_label("DIVINE TOOLS", 14, UiTheme.GOLD))
	tool_label = _label("Tool: inspect", 12, UiTheme.BLUE)
	vbox.add_child(tool_label)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(grid)
	grid.add_child(_button("Spawn human", _on_tool.bind("spawn"), "Click the map to place a wanderer"))
	grid.add_child(_button("Found city", _on_tool.bind("found"), "Click the map to found a settlement"))
	grid.add_child(_button("Bless", _on_tool.bind("disaster:bless"), "Fertility and food around the click"))
	grid.add_child(_button("Meteor", _on_tool.bind("disaster:meteor"), "A devastating impact"))
	grid.add_child(_button("Plague", _on_tool.bind("disaster:plague"), "Infect the nearest settlement"))
	grid.add_child(_button("Drought", _on_tool.bind("disaster:drought"), "Crops fail for a season"))
	grid.add_child(_button("Wildfire", _on_tool.bind("disaster:fire"), "Burn the forests"))
	grid.add_child(_button("Quake", _on_tool.bind("disaster:quake"), "Shatter buildings"))
	vbox.add_child(_label("TERRAIN", 13, UiTheme.GOLD))
	var ter_grid := GridContainer.new()
	ter_grid.columns = 3
	ter_grid.add_theme_constant_override("h_separation", 4)
	ter_grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(ter_grid)
	var terrains := [
		["Grass", Defs.Terrain.GRASS], ["Forest", Defs.Terrain.FOREST], ["Mountain", Defs.Terrain.MOUNTAIN],
		["Water", Defs.Terrain.OCEAN], ["River", Defs.Terrain.RIVER], ["Sand", Defs.Terrain.BEACH],
	]
	for entry in terrains:
		ter_grid.add_child(_button(String(entry[0]), _on_tool.bind("terraform:%d" % int(entry[1])), "Paint terrain"))
	vbox.add_child(_label("RESOURCES", 13, UiTheme.GOLD))
	var res_grid := GridContainer.new()
	res_grid.columns = 4
	res_grid.add_theme_constant_override("h_separation", 4)
	vbox.add_child(res_grid)
	for r in Defs.RES_COUNT:
		res_grid.add_child(_button(Defs.res_name(r), _on_tool.bind("resource:%d" % r), "Enrich tiles"))
	var brush_row := HBoxContainer.new()
	brush_row.add_child(_label("Brush", 12, UiTheme.MUTED))
	brush_spin = SpinBox.new()
	brush_spin.min_value = 0
	brush_spin.max_value = 8
	brush_spin.value = 2
	brush_spin.custom_minimum_size = Vector2(70, 0)
	brush_row.add_child(brush_spin)
	vbox.add_child(brush_row)
	vbox.add_child(_button("Cancel tool (Esc)", _on_cancel_tool))
	vbox.add_child(_label("VIEW", 13, UiTheme.GOLD))
	var toggles := GridContainer.new()
	toggles.columns = 2
	vbox.add_child(toggles)
	toggles.add_child(_check("Borders", true, _on_toggle.bind("borders")))
	toggles.add_child(_check("Agents", true, _on_toggle.bind("agents")))
	toggles.add_child(_check("Names", true, _on_toggle.bind("names")))
	toggles.add_child(_check("Territory", true, _on_toggle.bind("tint")))

func _check(text: String, pressed: bool, callback: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = pressed
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_color_override("font_color", UiTheme.TEXT)
	c.toggled.connect(func(_v: bool): callback.call())
	return c

func _build_right_panel() -> void:
	var panel := _panel()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -356
	panel.offset_right = -8
	panel.offset_top = 62
	panel.offset_bottom = -42
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vbox.add_child(tabs)
	for entry in [["Inspect", "inspect"], ["Realms", "realms"], ["History", "history"], ["Charts", "charts"]]:
		var key := String(entry[1])
		var b := _button(String(entry[0]), _on_tab.bind(key))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tab_buttons[key] = b
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(body)
	inspector_body = _rich_body(body)
	realm_body = _rich_body(body)
	chron_body = _rich_body(body)
	charts = ChartsPanel.new()
	charts.set_anchors_preset(Control.PRESET_FULL_RECT)
	charts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(charts)
	_bodies = {"inspect": inspector_body, "realms": realm_body, "history": chron_body}
	_set_tab("inspect")

func _rich_body(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.bbcode_enabled = true
	r.scroll_active = true
	r.scroll_following = false
	r.selection_enabled = true
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_font_size_override("bold_font_size", 14)
	r.add_theme_constant_override("line_separation", 2)
	r.meta_clicked.connect(_on_meta_clicked)
	parent.add_child(r)
	return r

func _build_minimap() -> void:
	var panel := _panel()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 8
	panel.offset_right = 246
	panel.offset_top = -212
	panel.offset_bottom = -40
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)
	vbox.add_child(_label("WORLD MAP", 12, UiTheme.GOLD))
	minimap = TextureRect.new()
	minimap.custom_minimum_size = Vector2(220, 140)
	minimap.stretch_mode = TextureRect.STRETCH_SCALE
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.gui_input.connect(_on_minimap_input)
	vbox.add_child(minimap)

func _build_ticker() -> void:
	var bar := _panel()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_top = -38
	bar.offset_bottom = -6
	add_child(bar)
	ticker = _label("", 12, UiTheme.MUTED)
	ticker.clip_text = true
	bar.add_child(ticker)

func _build_help() -> void:
	help_panel = _panel()
	help_panel.set_anchors_preset(Control.PRESET_CENTER)
	help_panel.offset_left = -330
	help_panel.offset_right = 330
	help_panel.offset_top = -240
	help_panel.offset_bottom = 240
	help_panel.visible = false
	add_child(help_panel)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = false
	r.add_theme_font_size_override("normal_font_size", 13)
	r.text = "[b][color=#d9b44a]GENESIS - A CIVILIZATION SANDBOX[/color][/b]\n\n" + \
		"You are a god, not a general. The world runs itself: people are born, work, build, trade, scheme, secede and die.\n\n" + \
		"[b]Controls[/b]\n" + \
		"  Space - pause / resume\n" + \
		"  1..5 - simulation speed\n" + \
		"  WASD / arrows - pan the map\n" + \
		"  Mouse wheel - zoom, drag with right mouse - pan\n" + \
		"  Left click - inspect, or apply the selected divine tool\n" + \
		"  Esc - cancel tool / deselect\n" + \
		"  F1 - this help, F5 save, F9 load\n\n" + \
		"[b]Reading the world[/b]\n" + \
		"  Kingdom colours tint their territory and people.\n" + \
		"  Click a settlement to inspect its economy and buildings; click a person to read their traits.\n" + \
		"  The History tab records every foundation, crown, war and disaster.\n\n" + \
		"[b]Tip[/b]  Try dropping a few settlers on an empty coast, then watch a rival civilization grow."
	help_panel.add_child(r)
	var close := _button("Close", _on_help)
	close.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	close.offset_left = -70
	close.offset_top = -30
	close.offset_right = -6
	close.offset_bottom = -4
	help_panel.add_child(close)

func _build_new_world() -> void:
	new_world_panel = _panel()
	new_world_panel.set_anchors_preset(Control.PRESET_CENTER)
	new_world_panel.offset_left = -220
	new_world_panel.offset_right = 220
	new_world_panel.offset_top = -160
	new_world_panel.offset_bottom = 160
	new_world_panel.visible = false
	add_child(new_world_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	new_world_panel.add_child(vbox)
	vbox.add_child(_label("CREATE A WORLD", 16, UiTheme.GOLD))
	var seed_row := HBoxContainer.new()
	seed_row.add_child(_label("Seed", 13, UiTheme.MUTED))
	new_seed_edit = LineEdit.new()
	new_seed_edit.text = str(randi() % 1000000)
	new_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(new_seed_edit)
	vbox.add_child(seed_row)
	var size_row := HBoxContainer.new()
	size_row.add_child(_label("Size", 13, UiTheme.MUTED))
	new_size_option = OptionButton.new()
	new_size_option.add_item("Small (112x84)")
	new_size_option.add_item("Medium (160x120)")
	new_size_option.add_item("Large (240x160)")
	new_size_option.select(1)
	new_size_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(new_size_option)
	vbox.add_child(size_row)
	var shape_row := HBoxContainer.new()
	shape_row.add_child(_label("Shape", 13, UiTheme.MUTED))
	new_shape_option = OptionButton.new()
	new_shape_option.add_item("Continents")
	new_shape_option.add_item("Archipelago")
	new_shape_option.add_item("Pangaea")
	new_shape_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shape_row.add_child(new_shape_option)
	vbox.add_child(shape_row)
	var start_row := HBoxContainer.new()
	start_row.add_child(_label("Cradles", 13, UiTheme.MUTED))
	new_start_option = OptionButton.new()
	new_start_option.add_item("One cradle")
	new_start_option.add_item("Two rivals")
	new_start_option.add_item("Three rivals")
	new_start_option.select(1)
	new_start_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_row.add_child(new_start_option)
	vbox.add_child(start_row)
	var row := HBoxContainer.new()
	row.add_child(_button("Generate", _on_generate))
	row.add_child(_button("Cancel", _on_new_world))
	vbox.add_child(row)

func flash(text: String) -> void:
	flash_text = text
	flash_time = 3.5
	if ticker != null:
		ticker.text = text

func set_speed_display(index: int) -> void:
	_speed_index = index

func toggle_help() -> void:
	help_panel.visible = not help_panel.visible

func _process(delta: float) -> void:
	if sim == null:
		return
	if flash_time > 0.0:
		flash_time -= delta
	_update_accum += delta
	if _update_accum < 0.25:
		return
	_update_accum = 0.0
	_update_header()
	_update_body()

func _update_header() -> void:
	if ticker == null or date_label == null:
		return
	date_label.text = "Year %d - %s" % [Defs.year_of(sim.tick), Defs.season_of(sim.tick)]
	var pop := sim.total_population()
	var setts := sim.active_settlements().size()
	var kings := sim.active_kingdoms().size()
	var wars := sim.war_count()
	stats_label.text = "pop %d   settlements %d   kingdoms %d   wars %d" % [pop, setts, kings, wars]
	var ms := ""
	if Engine.get_frames_per_second() > 0:
		ms = "   (%.0f ticks/s)" % main.current_tps
	speed_label.text = ("paused" if main.speed_index == 0 else "%dx%s" % [main.speed_levels[main.speed_index], ms])
	tool_label.text = "Tool: " + (main.tool_description() if main.has_method("tool_description") else "inspect")
	if minimap != null:
		var tex := view.minimap_texture()
		if tex != null:
			minimap.texture = tex
	_ticker_reset()

func _ticker_reset() -> void:
	if ticker == null:
		return
	if flash_time > 0.0:
		ticker.text = flash_text
		return
	var recent := sim.chronicle.recent(1, 0)
	if recent.is_empty():
		ticker.text = ""
		return
	var e: Dictionary = recent[0]
	ticker.text = "Year %d - %s" % [Defs.year_of(int(e["t"])), String(e["m"])]

func _update_body() -> void:
	if inspector_body == null:
		return
	match _tab:
		"inspect":
			inspector_body.text = _inspect_bbcode()
		"realms":
			realm_body.text = _realms_bbcode()
		"history":
			chron_body.text = _history_bbcode()
		"charts":
			charts.sim = sim
	for key in _bodies.keys():
		_bodies[key].visible = (key == _tab)
	charts.visible = (_tab == "charts")

func _set_tab(key: String) -> void:
	_tab = key
	for k in _tab_buttons.keys():
		_tab_buttons[k].button_pressed = (k == key)
	if not _bodies.is_empty():
		for k in _bodies.keys():
			_bodies[k].visible = (k == key)
		charts.visible = (key == "charts")

func _on_tab(key: String) -> void:
	_set_tab(key)
	_update_body()

func _inspect_bbcode() -> String:
	if view == null or sim == null:
		return ""
	if _focus_kingdom >= 0 and _focus_kingdom < sim.kingdoms.size():
		return _kingdom_bbcode(sim.kingdoms[_focus_kingdom])
	if view.selected_settlement >= 0 and view.selected_settlement < sim.settlements.size():
		var s: Settlement = sim.settlements[view.selected_settlement]
		if not s.destroyed:
			return _settlement_bbcode(s)
	if view.selected_agent >= 0 and sim.agents.is_alive(view.selected_agent):
		return _agent_bbcode(view.selected_agent)
	if view.selected_tile >= 0:
		return _tile_bbcode(view.selected_tile)
	return "[color=#8fa0b0]Click a settlement or a person to inspect them.\n\nUse [b]Divine Tools[/b] on the left to meddle: spawn wanderers, raise mountains, strike a city with plague, or bless the fields.\n\nDrag with the right mouse button to pan; scroll to zoom.[/color]"

func _settlement_bbcode(s: Settlement) -> String:
	var lines := PackedStringArray()
	var title_color := "#e6c36a"
	var k := sim._kingdom(s.kingdom)
	var banner := "Independent"
	if k != null:
		banner = "Kingdom of " + k.name
	lines.append("[b][color=%s]%s[/color][/b]" % [title_color, s.name])
	lines.append("[color=#8fa0b0]%s - founded year %d[/color]" % [banner, Defs.year_of(s.founded_tick)])
	lines.append("")
	lines.append("[b]People[/b]  %d total, %d adults, %d children" % [s.pop, s.adults, s.children])
	lines.append("Housing %d / %d    Happiness %d    Stability %d" % [s.pop, s.housing_capacity(), int(s.happiness), int(s.stability)])
	lines.append("Soil quality %d%%" % int(s.soil * 100.0))
	lines.append("")
	lines.append("[b]Stores[/b]")
	for r in Defs.RES_COUNT:
		lines.append("  %-6s %5d / %d" % [Defs.res_name(r), int(s.stock[r]), int(s.storage_cap(r))])
	lines.append("  food per day: +%.1f gathered, -%.1f eaten" % [s.production[Defs.Res.FOOD], s.consumption])
	lines.append("")
	lines.append("[b]Buildings[/b]")
	for kind in range(1, Defs.Struct.size()):
		if s.counts[kind] > 0:
			lines.append("  %s x%d" % [Defs.struct_name(kind), s.counts[kind]])
	if s.build_type != Defs.Struct.NONE:
		var pct := int(100.0 * s.build_progress / maxf(1.0, float(Defs.STRUCT_LABOR[s.build_type])))
		lines.append("  [i]building %s (%d%%)[/i]" % [Defs.struct_name(s.build_type), pct])
	if s.famine_ticks > 0:
		lines.append("[color=#d4625c]Famine has gripped this place for %d days.[/color]" % s.famine_ticks)
	lines.append("")
	lines.append("[b]Realm[/b]")
	lines.append("  Territory %d tiles, defence %d" % [s.owned_tiles.size(), int(s.defense)])
	if s.techs.size() > 0:
		var names := PackedStringArray()
		for tid in s.techs.keys():
			for tech in Defs.TECHS:
				if String(tech["id"]) == String(tid):
					names.append(String(tech["name"]))
		lines.append("  Knowledge: " + ", ".join(names))
	lines.append("")
	lines.append("[color=#8fa0b0]Click the map near this settlement to follow its people.[/color]")
	return "\n".join(lines)

func _agent_bbcode(id: int) -> String:
	var a := sim.agents
	var s := sim._settle(a.sid[id])
	var lines := PackedStringArray()
	lines.append("[b][color=#e6c36a]%s[/color][/b]" % a.name_of(id))
	var role := Defs.role_name(a.role[id])
	var state := Defs.state_name(a.state[id])
	lines.append("[color=#8fa0b0]%s, %d years old - %s[/color]" % [role, int(a.age[id]), s.name if s != null else "a wanderer"])
	lines.append("")
	lines.append("[b]Condition[/b]")
	lines.append("  Health  %d" % int(a.health[id]))
	lines.append("  Hunger  %d" % int(a.hunger[id]))
	lines.append("  Energy  %d" % int(a.energy[id]))
	lines.append("  Doing   %s" % state)
	lines.append("")
	lines.append("[b]Character[/b]")
	lines.append("  Aggression %d, Industry %d" % [int(a.trait_agg[id] * 100), int(a.trait_ind[id] * 100)])
	lines.append("  Sociability %d, Curiosity %d" % [int(a.trait_soc[id] * 100), int(a.trait_cur[id] * 100)])
	lines.append("  Prestige %d" % int(a.prestige[id]))
	if s != null and s.kingdom >= 0 and s.kingdom < sim.kingdoms.size():
		var k: Kingdom = sim.kingdoms[s.kingdom]
		if k.leader == id:
			lines.append("  [color=#e6c36a]Sovereign of %s[/color]" % k.name)
	return "\n".join(lines)

func _tile_bbcode(t: int) -> String:
	var w := sim.world
	var lines := PackedStringArray()
	lines.append("[b][color=#e6c36a]%s[/color][/b] at %d, %d" % [Defs.terrain_name(w.terrain[t]), t % w.w, t / w.w])
	lines.append("[color=#8fa0b0]Elevation %d, fertility %d[/color]" % [int(w.elevation[t] * 100), w.fertility[t]])
	lines.append("")
	lines.append("[b]Resources[/b]")
	lines.append("  Food %d, Wood %d, Stone %d, Iron %d" % [w.r_food[t], w.r_wood[t], w.r_stone[t], w.r_iron[t]])
	if w.structure[t] != Defs.Struct.NONE:
		lines.append("  Structure: " + Defs.struct_name(w.structure[t]))
	var s := sim.settlement_at_tile(t)
	if s != null:
		lines.append("")
		lines.append("Territory of [b]%s[/b]" % s.name)
	elif w.owner_sid[t] >= 0:
		lines.append("")
		lines.append("Unclaimed frontier of settlement %d" % w.owner_sid[t])
	var agents := 0
	for id in sim.agents.active:
		if sim.agents.alive[id] and sim.agents.x[id] == t % w.w and sim.agents.y[id] == t / w.w:
			agents += 1
	lines.append("")
	lines.append("People here: %d" % agents)
	return "\n".join(lines)

func _kingdom_bbcode(k: Kingdom) -> String:
	var lines := PackedStringArray()
	lines.append("[b][color=#e6c36a]%s[/color][/b]" % k.name)
	lines.append("[color=#8fa0b0]Founded year %d - capital %s[/color]" % [Defs.year_of(k.founded_tick), k.capital_name])
	lines.append("")
	var leader_name := "vacant"
	if k.leader >= 0 and sim.agents.is_alive(k.leader):
		leader_name = sim.agents.name_of(k.leader)
	lines.append("[b]Sovereign[/b] " + leader_name)
	var pop := 0
	for sid in k.settlements:
		var s := sim._settle(sid)
		if s != null:
			pop += s.pop
	lines.append("[b]People[/b] %d across %d settlements" % [pop, k.settlements.size()])
	lines.append("[b]Character[/b] aggression %d, expansion %d, culture %d" % [
		int(k.aggression * 100), int(k.expansionism * 100), int(k.culture)])
	lines.append("")
	lines.append("[b]Settlements[/b]")
	for sid in k.settlements:
		var s2 := sim._settle(sid)
		if s2 != null:
			lines.append("  [url=tile:%d]%s[/url] - %d people" % [s2.cx + s2.cy * sim.world.w, s2.name, s2.pop])
	lines.append("")
	lines.append("[b]Diplomacy[/b]")
	var any := false
	for other in sim.active_kingdoms():
		if other.id == k.id:
			continue
		any = true
		var rel := k.relation_to(other.id)
		var status := "peace"
		if k.at_war_with(other.id):
			status = "[color=#d4625c]war[/color]"
		elif k.allied_with(other.id):
			status = "[color=#8fd0a0]allied[/color]"
		lines.append("  %s: %s (%d)" % [other.name, status, rel])
	if not any:
		lines.append("  No neighbours known.")
	lines.append("")
	lines.append("[color=#8fa0b0]Click a settlement above to fly there.[/color]")
	return "\n".join(lines)

func _realms_bbcode() -> String:
	var lines := PackedStringArray()
	var kings := sim.active_kingdoms()
	lines.append("[b][color=#e6c36a]REALMS OF THE WORLD[/color][/b]\n")
	if kings.is_empty():
		lines.append("[color=#8fa0b0]No kingdom has arisen yet. Settlements grow into kingdoms once they pass 26 souls.[/color]")
	for k in kings:
		var pop := 0
		for sid in k.settlements:
			var s := sim._settle(sid)
			if s != null:
				pop += s.pop
		var hex := k.color.to_html(false)
		lines.append("[color=#%s]###[/color] [url=kid:%d][b]%s[/b][/url] - %d people, %d settlements" % [hex, k.id, k.name, pop, k.settlements.size()])
		var leader := "no ruler"
		if k.leader >= 0 and sim.agents.is_alive(k.leader):
			leader = sim.agents.name_of(k.leader)
		var wars := ""
		if not k.wars.is_empty():
			var names := PackedStringArray()
			for enemy in k.wars.keys():
				var ek := sim._kingdom(int(enemy))
				if ek != null:
					names.append(ek.name)
			wars = "  [color=#d4625c]at war with %s[/color]" % ", ".join(names)
		lines.append("    %s%s" % [leader, wars])
	var indep := 0
	for s in sim.active_settlements():
		if s.kingdom < 0:
			indep += 1
	lines.append("\n[color=#8fa0b0]%d independent settlements remain unaligned.[/color]" % indep)
	return "\n".join(lines)

func _history_bbcode() -> String:
	var lines := PackedStringArray()
	lines.append("[b][color=#e6c36a]CHRONICLE[/color][/b]\n")
	var entries := sim.chronicle.recent(120, 1)
	if entries.is_empty():
		lines.append("[color=#8fa0b0]History has not yet begun.[/color]")
	for e in entries:
		var col := UiTheme.kind_color(int(e["k"]))
		var loc := ""
		if int(e["x"]) >= 0 and sim.world.in_bounds(int(e["x"]), int(e["y"])):
			loc = "[url=tile:%d] " % (int(e["x"]) + int(e["y"]) * sim.world.w)
		lines.append("[color=#6d7c8a]Y%d[/color] [color=%s]%s[/color]%s" % [Defs.year_of(int(e["t"])), col, String(e["m"]), loc])
	return "\n".join(lines)

func _on_speed(index: int, ticks: int) -> void:
	main.set_speed(index, ticks)

func _on_tool(mode: String) -> void:
	main.set_tool(mode)

func _on_cancel_tool() -> void:
	main.set_tool("")

func _on_toggle(what: String) -> void:
	main.toggle_view(what)

func _on_save() -> void:
	main.request_save()

func _on_load() -> void:
	main.request_load()

func _on_new_world() -> void:
	new_world_panel.visible = not new_world_panel.visible

func _on_help() -> void:
	help_panel.visible = not help_panel.visible

func _on_generate() -> void:
	var seed_value := int(new_seed_edit.text) if new_seed_edit.text.is_valid_int() else randi() % 999999
	var size_keys := ["small", "medium", "large"]
	var shape_keys := ["continents", "archipelago", "pangaea"]
	var preset: String = size_keys[clampi(new_size_option.selected, 0, 2)]
	var shape: String = shape_keys[clampi(new_shape_option.selected, 0, 2)]
	var starts := clampi(new_start_option.selected + 1, 1, 3)
	new_world_panel.visible = false
	_focus_kingdom = -1
	main.new_world(seed_value, preset, shape, starts)

func _on_meta_clicked(meta: Variant) -> void:
	var text := String(meta)
	if text.begins_with("tile:"):
		var tile := int(text.substr(5))
		view.selected_tile = tile
		view.selected_settlement = -1
		view.selected_agent = -1
		_focus_kingdom = -1
		main.focus_tile(tile)
		_set_tab("inspect")
	elif text.begins_with("kid:"):
		_focus_kingdom = int(text.substr(4))
		_set_tab("inspect")
		var k := sim._kingdom(_focus_kingdom)
		if k != null and k.capital >= 0 and k.capital < sim.settlements.size():
			main.focus_tile(sim.settlements[k.capital].cx + sim.settlements[k.capital].cy * sim.world.w)

func _on_minimap_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var local: Vector2 = event.position / minimap.size
		var tx := int(local.x * sim.world.w)
		var ty := int(local.y * sim.world.h)
		if sim.world.in_bounds(tx, ty):
			main.focus_tile(ty * sim.world.w + tx)

func brush_radius() -> int:
	return int(brush_spin.value) if brush_spin != null else 2

func focus_kingdom(kid: int) -> void:
	_focus_kingdom = kid
	_set_tab("inspect")
