class_name MapPainter
extends RefCounted

var sim: Sim
var atlas: Image
var structure_atlas: Image
var show_borders := true
var show_territory_tint := true
var _tint_cache := {}

func _init(p_sim: Sim = null, p_atlas: Image = null) -> void:
	sim = p_sim
	atlas = p_atlas

func reset_cache() -> void:
	_tint_cache.clear()

func paint_tile(img: Image, t: int, ox: int, oy: int) -> void:
	var world := sim.world
	var variant := int(world.variant[t])
	if variant < 0 or variant >= PixelArt.TILE_VARIANTS:
		variant = 0
	var src := (int(world.terrain[t]) * PixelArt.TILE_VARIANTS + variant) * PixelArt.TILE
	img.blit_rect(atlas, Rect2i(src, 0, PixelArt.TILE, PixelArt.TILE), Vector2i(ox, oy))
	if world.road[t] > 0:
		var road_color := Color(0.44, 0.37, 0.27, 0.55)
		for i in range(2, 6):
			_put(img, ox + i, oy + 3, road_color)
			_put(img, ox + 3, oy + i, road_color)
	if show_borders:
		_paint_borders(img, t, ox, oy)

func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

func _fill(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in h:
		for xx in w:
			_put(img, x + xx, y + yy, c)

func _paint_borders(img: Image, t: int, ox: int, oy: int) -> void:
	var world := sim.world
	var kid := world.owner_kid[t]
	if kid < 0 or kid >= sim.kingdoms.size():
		return
	if sim.kingdoms[kid].collapsed:
		return
	if show_territory_tint:
		img.blend_rect(_tint_for(kid), Rect2i(0, 0, PixelArt.TILE, PixelArt.TILE), Vector2i(ox, oy))
	var color: Color = sim.kingdoms[kid].color
	color.a = 0.9
	var w := world.w
	var h := world.h
	var x := t % w
	var y := t / w
	if y == 0 or world.owner_kid[t - w] != kid:
		_fill(img, ox, oy, PixelArt.TILE, 2, color)
	if y == h - 1 or world.owner_kid[t + w] != kid:
		_fill(img, ox, oy + PixelArt.TILE - 2, PixelArt.TILE, 2, color)
	if x == 0 or world.owner_kid[t - 1] != kid:
		_fill(img, ox, oy, 2, PixelArt.TILE, color)
	if x == w - 1 or world.owner_kid[t + 1] != kid:
		_fill(img, ox + PixelArt.TILE - 2, oy, 2, PixelArt.TILE, color)

func _tint_for(kid: int) -> Image:
	if _tint_cache.has(kid):
		return _tint_cache[kid]
	var color: Color = sim.kingdoms[kid].color
	color.a = 0.10
	var tint := Image.create(PixelArt.TILE, PixelArt.TILE, false, Image.FORMAT_RGBA8)
	tint.fill(color)
	_tint_cache[kid] = tint
	return tint

func paint_world(with_structures: bool = true, with_agents: bool = true) -> Image:
	var world := sim.world
	var px := PixelArt.TILE
	var img := Image.create(world.w * px, world.h * px, false, Image.FORMAT_RGBA8)
	for t in world.w * world.h:
		paint_tile(img, t, (t % world.w) * px, (t / world.w) * px)
	if structure_atlas != null and with_structures:
		for s in sim.settlements:
			if s.destroyed:
				continue
			for tile in s.structures:
				var kind := int(world.structure[tile])
				if kind <= 0 or kind >= Defs.Struct.size():
					continue
				var sx := (tile % world.w) * px - (PixelArt.STRUCT_SIZE - px) / 2
				var sy := (tile / world.w) * px - (PixelArt.STRUCT_SIZE - px) / 2
				img.blend_rect(structure_atlas, Rect2i(kind * PixelArt.STRUCT_SIZE, 0, PixelArt.STRUCT_SIZE, PixelArt.STRUCT_SIZE), Vector2i(sx, sy))
	if with_agents:
		var a := sim.agents
		for id in a.active:
			if a.alive[id] == 0:
				continue
			var color := Color(0.72, 0.72, 0.74)
			if a.kid[id] >= 0 and a.kid[id] < sim.kingdoms.size():
				color = sim.kingdoms[a.kid[id]].color
			if a.sid[id] < 0:
				color = Color(0.63, 0.60, 0.52)
			var bx := a.x[id] * px + 2
			var by := a.y[id] * px + 3
			_fill(img, bx, by, 4, 4, color)
			_fill(img, bx, by - 3, 3, 3, Color(0.92, 0.78, 0.62))
	return img
