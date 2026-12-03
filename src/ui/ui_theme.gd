class_name UiTheme
extends RefCounted

const BG := Color("#0d1218")
const PANEL := Color("#161f29")
const PANEL_LIGHT := Color("#1e2a37")
const BORDER := Color("#2c3b4a")
const TEXT := Color("#e6e0d2")
const MUTED := Color("#8fa0b0")
const GOLD := Color("#d9b44a")
const GREEN := Color("#7fbf6a")
const RED := Color("#d4625c")
const BLUE := Color("#6aa8d8")

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 13
	theme.set_stylebox("panel", "PanelContainer", _panel_box(PANEL))
	theme.set_stylebox("panel", "Panel", _panel_box(PANEL))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "RichTextLabel", TEXT)
	theme.set_color("default_color", "RichTextLabel", TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", 13)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_stylebox("normal", "Button", _button_box(PANEL_LIGHT, BORDER))
	theme.set_stylebox("hover", "Button", _button_box(Color("#2a3a4b"), BORDER.lightened(0.2)))
	theme.set_stylebox("pressed", "Button", _button_box(Color("#34495e"), GOLD))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_stylebox("disabled", "Button", _button_box(Color("#141b22"), BORDER))
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_stylebox("normal", "LineEdit", _button_box(Color("#101820"), BORDER))
	theme.set_stylebox("normal", "OptionButton", _button_box(PANEL_LIGHT, BORDER))
	theme.set_stylebox("hover", "OptionButton", _button_box(Color("#2a3a4b"), BORDER))
	theme.set_stylebox("pressed", "OptionButton", _button_box(Color("#34495e"), GOLD))
	theme.set_color("font_color", "OptionButton", TEXT)
	theme.set_stylebox("panel", "PopupMenu", _panel_box(PANEL))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())
	return theme

static func _panel_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = BORDER
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

static func _button_box(color: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box

static func kind_color(kind: int) -> String:
	match kind:
		Defs.Ev.WAR, Defs.Ev.BATTLE:
			return "#e08a7a"
		Defs.Ev.PEACE, Defs.Ev.ALLIANCE:
			return "#8fd0a0"
		Defs.Ev.KINGDOM:
			return "#e6c36a"
		Defs.Ev.DISASTER, Defs.Ev.COLLAPSE:
			return "#d4625c"
		Defs.Ev.TECH, Defs.Ev.CULTURE:
			return "#7fb8e0"
		Defs.Ev.SETTLEMENT, Defs.Ev.MIGRATION:
			return "#b8cfa8"
		_:
			return "#c8c2b4"

static func fmt_num(v: float) -> String:
	if absf(v) >= 1000.0:
		return "%dk" % int(v / 1000.0)
	return str(int(round(v)))
