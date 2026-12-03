class_name ChartsPanel
extends Control

var sim: Sim
var _font: Font

func _ready() -> void:
	_font = ThemeDB.fallback_font

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.PANEL, true)
	if sim == null:
		return
	var stats := sim.chronicle.stats
	if stats.size() < 2:
		draw_string(_font, Vector2(12, 24), "Gathering history...", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.MUTED)
		return
	var pad := 28.0
	var graph_h := (size.y - pad * 2.0) / 3.0
	var graph_w := size.x - pad * 2.0
	if graph_w < 40.0 or graph_h < 20.0:
		return
	var first_tick := int(stats[0]["t"])
	var last_tick := int(stats[stats.size() - 1]["t"])
	var span := maxf(1.0, float(last_tick - first_tick))
	var max_pop := 1.0
	var max_king := 1.0
	for s in stats:
		max_pop = maxf(max_pop, float(s.get("pop", 0)))
		max_king = maxf(max_king, float(s.get("king", 0)))
	_draw_graph(Rect2(pad, pad, graph_w, graph_h), stats, "pop", max_pop,
		"Population", UiTheme.GREEN, first_tick, span, false)
	_draw_graph(Rect2(pad, pad + graph_h + 10.0, graph_w, graph_h), stats, "hap", 100.0,
		"Happiness", UiTheme.GOLD, first_tick, span, true)
	_draw_graph(Rect2(pad, pad + graph_h * 2.0 + 20.0, graph_w, graph_h), stats, "king", max_king,
		"Kingdoms", UiTheme.BLUE, first_tick, span, false)

func _draw_graph(rect: Rect2, stats: Array, key: String, max_value: float, title: String, color: Color, first_tick: int, span: float, fixed: bool) -> void:
	draw_rect(rect, Color(0, 0, 0, 0.18), true)
	draw_rect(rect, UiTheme.BORDER, false, 1.0)
	draw_string(_font, rect.position + Vector2(4, -6), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.MUTED)
	var points := PackedVector2Array()
	var denom := maxf(1.0, max_value)
	for i in stats.size():
		var s: Dictionary = stats[i]
		var x := rect.position.x + clampf(float(int(s["t"]) - first_tick) / span, 0.0, 1.0) * rect.size.x
		var y := rect.position.y + rect.size.y - clampf(float(s.get(key, 0)) / denom, 0.0, 1.0) * rect.size.y
		points.append(Vector2(x, y))
	if points.size() >= 2:
		draw_polyline(points, color, 1.6, true)
	var last_value := float(stats[stats.size() - 1].get(key, 0))
	var label := str(int(round(last_value)))
	if fixed:
		label += "%"
	draw_string(_font, rect.position + Vector2(rect.size.x - 34, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
