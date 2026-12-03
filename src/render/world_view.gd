class_name WorldView
extends Node2D

const CHUNK_TILES := 32
const PX := PixelArt.TILE

var sim: Sim
var terrain_atlas: Image
var terrain_tex: ImageTexture
var structure_tex: ImageTexture
var camera: Camera2D

var chunks_x: int = 0
var chunks_y: int = 0
var chunk_nodes: Array[Sprite2D] = []
var chunk_images: Array[Image] = []
var chunk_textures: Array[ImageTexture] = []
var chunk_dirty := PackedByteArray()

var show_borders := true
var show_agents := true
var show_names := true
var show_structures := true
var show_territory_tint := true
var interp: float = 0.0
var selected_agent := -1
var selected_settlement := -1
var selected_tile := -1
var hover_tile := -1
var tool_radius := 0
var tool_hint := ""

var _font: Font
var _frame := 0
var _minimap: Image
var _minimap_tex: ImageTexture
var _minimap_dirty := true
var painter: MapPainter

func _ready() -> void:
	_font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if terrain_tex == null:
		terrain_tex = PixelArt.build_terrain_atlas()
		terrain_atlas = terrain_tex.get_image()
	if structure_tex == null:
		structure_tex = PixelArt.structure_atlas()
	if painter == null:
		painter = MapPainter.new(null, terrain_atlas)
		painter.structure_atlas = structure_tex.get_image()

func setup(p_sim: Sim) -> void:
	sim = p_sim
	if terrain_tex == null:
		terrain_tex = PixelArt.build_terrain_atlas()
		terrain_atlas = terrain_tex.get_image()
	if structure_tex == null:
		structure_tex = PixelArt.structure_atlas()
	if painter == null:
		painter = MapPainter.new(p_sim, terrain_atlas)
		painter.structure_atlas = structure_tex.get_image()
	painter.sim = p_sim
	painter.atlas = terrain_atlas
	painter.show_borders = show_borders
	painter.show_territory_tint = show_territory_tint
	painter.reset_cache()
	_clear_chunks()
	_build_chunks()
	_paint_all()
	_minimap = null
	_minimap_tex = null
	_minimap_dirty = true
	queue_redraw()

func world_size_px() -> Vector2:
	if sim == null:
		return Vector2.ZERO
	return Vector2(sim.world.w * PX, sim.world.h * PX)

func _clear_chunks() -> void:
	for node in chunk_nodes:
		node.queue_free()
	chunk_nodes.clear()
	chunk_images.clear()
	chunk_textures.clear()
	chunk_dirty.clear()

func _build_chunks() -> void:
	chunks_x = int(ceil(float(sim.world.w) / float(CHUNK_TILES)))
	chunks_y = int(ceil(float(sim.world.h) / float(CHUNK_TILES)))
	chunk_dirty.resize(chunks_x * chunks_y)
	chunk_dirty.fill(0)
	for cy in chunks_y:
		for cx in chunks_x:
			var w := mini(CHUNK_TILES, sim.world.w - cx * CHUNK_TILES)
			var h := mini(CHUNK_TILES, sim.world.h - cy * CHUNK_TILES)
			var img := Image.create(w * PX, h * PX, false, Image.FORMAT_RGBA8)
			var tex := ImageTexture.create_from_image(img)
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.centered = false
			sprite.position = Vector2(cx * CHUNK_TILES * PX, cy * CHUNK_TILES * PX)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.z_index = -1
			add_child(sprite)
			chunk_nodes.append(sprite)
			chunk_images.append(img)
			chunk_textures.append(tex)

func _paint_all() -> void:
	if painter != null:
		painter.show_borders = show_borders
		painter.show_territory_tint = show_territory_tint
		painter.reset_cache()
	for i in chunk_images.size():
		chunk_dirty[i] = 1
	for t in sim.world.w * sim.world.h:
		_paint_tile(t)
	_flush_chunks()
	sim.dirty_all = false
	sim.consume_dirty_tiles()

func _chunk_index(tx: int, ty: int) -> int:
	var cx := tx / CHUNK_TILES
	var cy := ty / CHUNK_TILES
	return cy * chunks_x + cx

func _paint_tile(t: int) -> void:
	var w := sim.world.w
	var tx := t % w
	var ty := t / w
	var ci := _chunk_index(tx, ty)
	var img: Image = chunk_images[ci]
	var lx := (tx % CHUNK_TILES) * PX
	var ly := (ty % CHUNK_TILES) * PX
	painter.paint_tile(img, t, lx, ly)
	chunk_dirty[ci] = 1

func _flush_chunks() -> void:
	for i in chunk_nodes.size():
		if chunk_dirty[i] == 1:
			chunk_textures[i].update(chunk_images[i])
			chunk_dirty[i] = 0

func refresh() -> void:
	if sim == null:
		return
	if sim.dirty_all:
		_paint_all()
		return
	var dirty := sim.consume_dirty_tiles()
	var limit := mini(dirty.size(), 3500)
	for i in limit:
		_paint_tile(dirty[i])
	_flush_chunks()
	_frame += 1
	if _frame % 45 == 0:
		_minimap_dirty = true

func _process(_delta: float) -> void:
	if sim == null:
		return
	queue_redraw()

func visible_rect() -> Rect2:
	if camera == null:
		return Rect2(0, 0, 1920, 1080)
	var view := get_viewport_rect().size / camera.zoom
	var center := camera.get_screen_center_position()
	return Rect2(center - view * 0.5, view)

func _draw() -> void:
	if sim == null:
		return
	var view := visible_rect()
	if show_structures:
		_draw_structures(view)
	if show_agents:
		_draw_agents(view)
	if show_names:
		_draw_labels(view)
	_draw_overlays(view)

func _draw_structures(view: Rect2) -> void:
	var structures := structure_tex
	for s in sim.settlements:
		if s.destroyed:
			continue
		var sx := s.cx * PX
		var sy := s.cy * PX
		if not view.grow(64).has_point(Vector2(sx, sy)):
			continue
		for t in s.structures:
			var tx := t % sim.world.w
			var ty := t / sim.world.w
			var kind := int(sim.world.structure[t])
			if kind <= 0 or kind >= Defs.Struct.size():
				continue
			var px := tx * PX - (PixelArt.STRUCT_SIZE - PX) / 2
			var py := ty * PX - (PixelArt.STRUCT_SIZE - PX) / 2
			draw_texture_rect_region(structures, Rect2(px, py, PixelArt.STRUCT_SIZE, PixelArt.STRUCT_SIZE),
				Rect2(kind * PixelArt.STRUCT_SIZE, 0, PixelArt.STRUCT_SIZE, PixelArt.STRUCT_SIZE))

func _draw_agents(view: Rect2) -> void:
	var zoom := 1.0
	if camera != null:
		zoom = camera.zoom.x
	var a := sim.agents
	var r := view.grow(16)
	var step := 1
	if zoom < 0.45:
		step = 3
	elif zoom < 0.7:
		step = 2
	var count := 0
	for k in range(0, a.active.size(), step):
		var id: int = a.active[k]
		if a.alive[id] == 0:
			continue
		var fx := float(a.x[id])
		var fy := float(a.y[id])
		if a.moved[id] == 1:
			fx = lerpf(float(a.prev_x[id]), fx, interp)
			fy = lerpf(float(a.prev_y[id]), fy, interp)
		var wx := fx * PX + PX * 0.5
		var wy := fy * PX + PX * 0.5
		if not r.has_point(Vector2(wx, wy)):
			continue
		count += 1
		if count > 6000:
			break
		var kid := a.kid[id]
		var color := Color(0.72, 0.72, 0.74)
		if kid >= 0 and kid < sim.kingdoms.size():
			color = sim.kingdoms[kid].color
		if a.sid[id] < 0:
			color = Color(0.63, 0.60, 0.52)
		var child := a.age[id] < AgentPool.ADULT_AGE
		if zoom < 0.55:
			var dsize := 2.0
			draw_rect(Rect2(wx - 1, wy - 1, dsize, dsize), color, true)
			continue
		var bh := 3.0 if child else 4.0
		var bw := 3.0 if child else 4.0
		var bx := wx - bw * 0.5
		var by := wy - bh * 0.5 + (1.0 if child else 2.0)
		draw_rect(Rect2(bx, by, bw, bh), color, true)
		var skin := Color(0.92, 0.78, 0.62)
		if a.role[id] == Defs.Role.SOLDIER:
			skin = Color(0.80, 0.25, 0.22)
		draw_rect(Rect2(bx + 0.5, by - 2.0, bw - 1.0, 2.0), skin, true)
		if a.role[id] == Defs.Role.LEADER:
			draw_rect(Rect2(bx - 1, by - 4.0, bw + 2.0, 1.0), Color(1, 0.85, 0.3), true)
		if selected_agent == id:
			draw_arc(Vector2(wx, wy), 7.0, 0, TAU, 16, Color(1, 0.95, 0.6), 1.2)

func _draw_labels(view: Rect2) -> void:
	var zoom := 1.0
	if camera != null:
		zoom = camera.zoom.x
	if zoom < 0.55:
		return
	var fs := int(clampf(12.0 / zoom, 8.0, 30.0))
	for s in sim.settlements:
		if s.destroyed:
			continue
		var wx := s.cx * PX + PX * 0.5
		var wy := s.cy * PX + PX * 0.5
		if not view.grow(100).has_point(Vector2(wx, wy)):
			continue
		var label := s.name
		if s.pop >= 12:
			label += " " + str(s.pop)
		var color := Color(0.96, 0.94, 0.86, 0.92)
		if s.kingdom >= 0 and s.kingdom < sim.kingdoms.size():
			color = sim.kingdoms[s.kingdom].color.lightened(0.35)
		var width := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, Vector2(wx - width * 0.5, wy - 14.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.75))
		draw_string(_font, Vector2(wx - width * 0.5 + 1, wy - 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _draw_overlays(view: Rect2) -> void:
	if hover_tile >= 0:
		var tx := hover_tile % sim.world.w
		var ty := hover_tile / sim.world.w
		var radius := maxi(0, tool_radius)
		if radius > 0:
			for t in sim.world.ring(hover_tile, radius):
				var ox := t % sim.world.w
				var oy := t / sim.world.w
				draw_rect(Rect2(ox * PX, oy * PX, PX, PX), Color(1, 1, 1, 0.10), true)
		draw_rect(Rect2(tx * PX, ty * PX, PX, PX), Color(1, 0.95, 0.55, 0.9), false, 1.0)
	if selected_tile >= 0:
		var tx2 := selected_tile % sim.world.w
		var ty2 := selected_tile / sim.world.w
		draw_rect(Rect2(tx2 * PX - 1, ty2 * PX - 1, PX + 2, PX + 2), Color(0.6, 0.9, 1.0, 0.9), false, 1.5)
	if selected_settlement >= 0 and selected_settlement < sim.settlements.size():
		var s: Settlement = sim.settlements[selected_settlement]
		if not s.destroyed:
			draw_arc(Vector2(s.cx * PX + PX * 0.5, s.cy * PX + PX * 0.5), (s.radius + 0.6) * PX, 0, TAU, 40, Color(0.75, 0.95, 1.0, 0.55), 1.5)

func tile_from_world(pos: Vector2) -> int:
	if sim == null:
		return -1
	var tx := int(floor(pos.x / PX))
	var ty := int(floor(pos.y / PX))
	if not sim.world.in_bounds(tx, ty):
		return -1
	return ty * sim.world.w + tx

func minimap_texture() -> ImageTexture:
	if sim == null:
		return null
	if _minimap == null or _minimap_dirty:
		_rebuild_minimap()
		_minimap_dirty = false
	return _minimap_tex

func _rebuild_minimap() -> void:
	var w := sim.world.w
	var h := sim.world.h
	if _minimap == null:
		_minimap = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var t := y * w + x
			var c := PixelArt.terrain_color(int(sim.world.terrain[t]))
			var kid := sim.world.owner_kid[t]
			if kid >= 0 and kid < sim.kingdoms.size():
				c = c.lerp(sim.kingdoms[kid].color, 0.45)
			var shade := 0.85 + float(sim.world.elevation[t]) * 0.3
			_minimap.set_pixel(x, y, Color(c.r * shade, c.g * shade, c.b * shade, 1.0))
	for s in sim.settlements:
		if s.destroyed:
			continue
		var c2 := Color(1, 1, 1)
		if s.kingdom >= 0 and s.kingdom < sim.kingdoms.size():
			c2 = sim.kingdoms[s.kingdom].color.lightened(0.4)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var mx := s.cx + dx
				var my := s.cy + dy
				if mx >= 0 and my >= 0 and mx < w and my < h:
					_minimap.set_pixel(mx, my, c2)
	if _minimap_tex == null:
		_minimap_tex = ImageTexture.create_from_image(_minimap)
	else:
		_minimap_tex.update(_minimap)
