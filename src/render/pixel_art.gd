class_name PixelArt
extends RefCounted

const TILE := 8
const TILE_VARIANTS := 3
const STRUCT_SIZE := 12
const ICON_SIZE := 16

const TERRAIN_COLORS := {
	Defs.Terrain.OCEAN: Color("#173a58"),
	Defs.Terrain.SHALLOW: Color("#2c6484"),
	Defs.Terrain.BEACH: Color("#ddc48f"),
	Defs.Terrain.GRASS: Color("#5a9a52"),
	Defs.Terrain.FOREST: Color("#4a8548"),
	Defs.Terrain.SWAMP: Color("#4a6b4f"),
	Defs.Terrain.DESERT: Color("#d8bc78"),
	Defs.Terrain.TUNDRA: Color("#8d9c87"),
	Defs.Terrain.MOUNTAIN: Color("#6f7480"),
	Defs.Terrain.SNOW: Color("#e6eef4"),
	Defs.Terrain.RIVER: Color("#3f7fb5"),
	Defs.Terrain.ROCK: Color("#8d8578"),
}

static func terrain_color(t: int) -> Color:
	return TERRAIN_COLORS.get(t, Color("#ff00ff"))

static func _fill(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for dy in h:
		for dx in w:
			if x + dx >= 0 and y + dy >= 0 and x + dx < img.get_width() and y + dy < img.get_height():
				img.set_pixel(x + dx, y + dy, c)

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

static func build_terrain_atlas() -> ImageTexture:
	var cols := Defs.TERRAIN_COUNT * TILE_VARIANTS
	var img := Image.create(cols * TILE, TILE, false, Image.FORMAT_RGBA8)
	var rng := SimRng.new(918273)
	for t in Defs.TERRAIN_COUNT:
		for v in TILE_VARIANTS:
			_draw_tile(img, t, v, (t * TILE_VARIANTS + v) * TILE, 0, rng)
	var tex := ImageTexture.create_from_image(img)
	return tex

static func _draw_tile(img: Image, t: int, v: int, ox: int, oy: int, rng: SimRng) -> void:
	var base := terrain_color(t)
	_fill(img, ox, oy, TILE, TILE, base)
	var dark := base.darkened(0.14)
	var light := base.lightened(0.12)
	match t:
		Defs.Terrain.OCEAN:
			_fill(img, ox, oy + 2, TILE, 1, base.darkened(0.18))
			_fill(img, ox, oy + 5, TILE, 1, base.darkened(0.12))
			for i in 3:
				var wx := ox + rng.range_int(0, 5)
				var wy := oy + rng.range_int(0, 6)
				_fill(img, wx, wy, 2, 1, light)
		Defs.Terrain.SHALLOW:
			_fill(img, ox, oy + 1, TILE, 1, light)
			_fill(img, ox, oy + 6, TILE, 1, base.darkened(0.10))
			_px(img, ox + rng.range_int(0, 7), oy + 4, Color("#7fc4d8"))
		Defs.Terrain.BEACH:
			for i in 5:
				_px(img, ox + rng.range_int(0, 7), oy + rng.range_int(0, 7), dark)
			_fill(img, ox, oy + 7, TILE, 1, Color("#c8b07a"))
		Defs.Terrain.GRASS:
			for i in 3:
				var gx := ox + rng.range_int(1, 5)
				var gy := oy + rng.range_int(1, 6)
				_fill(img, gx, gy - 1, 1, 2, light)
				_px(img, gx + 1, gy, dark)
		Defs.Terrain.FOREST:
			var tree_x := [ox + 1, ox + 5]
			for tx in tree_x:
				_fill(img, tx + 1, oy + 5, 1, 2, Color("#5b3f28"))
				_fill(img, tx, oy + 2, 4, 3, Color("#255c33"))
				_fill(img, tx + 1, oy + 1, 2, 1, Color("#2f7440"))
				_px(img, tx + 1, oy + 3, Color("#3f8a4c"))
		Defs.Terrain.SWAMP:
			_fill(img, ox + 1, oy + 4, 4, 2, Color("#33503a"))
			_fill(img, ox + 5, oy + 1, 2, 2, Color("#2e4735"))
			_fill(img, ox + 2, oy + 1, 1, 3, Color("#6b8a4f"))
			_fill(img, ox + 6, oy + 6, 1, 1, Color("#7fa05a"))
		Defs.Terrain.DESERT:
			_fill(img, ox, oy + 3, 3, 1, Color("#c8ab68"))
			_fill(img, ox + 4, oy + 5, 4, 1, Color("#c8ab68"))
			_px(img, ox + 1, oy + 6, dark)
		Defs.Terrain.TUNDRA:
			_fill(img, ox + 1, oy + 2, 2, 1, Color("#a8b6a0"))
			_fill(img, ox + 5, oy + 5, 2, 1, Color("#7d8c78"))
			_px(img, ox + 3, oy + 6, Color("#dde6e0"))
		Defs.Terrain.MOUNTAIN:
			_fill(img, ox, oy + 5, TILE, 3, Color("#5d6169"))
			_fill(img, ox + 2, oy + 2, 4, 4, Color("#8b8f9a"))
			_fill(img, ox + 3, oy + 1, 2, 2, Color("#9aa0ab"))
			_fill(img, ox + 3, oy + 1, 2, 1, Color("#eef4f8"))
			_px(img, ox + 2, oy + 5, Color("#4d5158"))
		Defs.Terrain.SNOW:
			_fill(img, ox, oy + 2, 3, 1, Color("#d3e0ea"))
			_fill(img, ox + 4, oy + 5, 3, 1, Color("#d3e0ea"))
			_px(img, ox + 6, oy + 2, Color("#b9cbd8"))
		Defs.Terrain.RIVER:
			_fill(img, ox, oy, 1, TILE, Color("#557f4a"))
			_fill(img, ox + 7, oy, 1, TILE, Color("#557f4a"))
			_fill(img, ox + 2, oy + 1, 5, 1, Color("#5a9fd0"))
			_fill(img, ox + 1, oy + 4, 4, 1, Color("#4f93c4"))
			_fill(img, ox + 4, oy + 6, 3, 1, Color("#5a9fd0"))
		Defs.Terrain.ROCK:
			_fill(img, ox + 1, oy + 2, 3, 2, Color("#a39a8a"))
			_fill(img, ox + 4, oy + 4, 3, 2, Color("#7a7266"))
			_px(img, ox + 2, oy + 6, Color("#69635a"))

static func structure_atlas() -> ImageTexture:
	var img := Image.create(STRUCT_SIZE * Defs.Struct.size(), STRUCT_SIZE, false, Image.FORMAT_RGBA8)
	for kind in range(1, Defs.Struct.size()):
		_draw_structure(img, kind, kind * STRUCT_SIZE)
	return ImageTexture.create_from_image(img)

static func _draw_structure(img: Image, kind: int, ox: int) -> void:
	var oy := 0
	match kind:
		Defs.Struct.HOUSE:
			_fill(img, ox + 3, oy + 6, 6, 5, Color("#b3835a"))
			_fill(img, ox + 2, oy + 5, 8, 1, Color("#8f3b3b"))
			_fill(img, ox + 3, oy + 4, 6, 1, Color("#a84545"))
			_fill(img, ox + 4, oy + 3, 4, 1, Color("#8f3b3b"))
			_fill(img, ox + 5, oy + 8, 2, 3, Color("#3f2a1c"))
			_px(img, ox + 7, oy + 7, Color("#f2d24b"))
		Defs.Struct.FARM:
			_fill(img, ox + 1, oy + 4, 10, 7, Color("#9a8a44"))
			for r in 3:
				_fill(img, ox + 1, oy + 5 + r * 2, 10, 1, Color("#c7b45c"))
			for i in 4:
				_px(img, ox + 2 + i * 2, oy + 6, Color("#6fae4f"))
				_px(img, ox + 3 + i * 2, oy + 8, Color("#6fae4f"))
		Defs.Struct.LUMBER_CAMP:
			_fill(img, ox + 2, oy + 8, 8, 2, Color("#8a5a3a"))
			_fill(img, ox + 3, oy + 6, 6, 2, Color("#a06a44"))
			_fill(img, ox + 2, oy + 4, 2, 2, Color("#7d4f33"))
			_fill(img, ox + 6, oy + 4, 2, 2, Color("#7d4f33"))
			_px(img, ox + 5, oy + 3, Color("#cfd6d8"))
		Defs.Struct.QUARRY:
			_fill(img, ox + 2, oy + 5, 8, 5, Color("#9a948a"))
			_fill(img, ox + 3, oy + 4, 3, 2, Color("#b5aea2"))
			_fill(img, ox + 7, oy + 6, 3, 3, Color("#7d776d"))
			_px(img, ox + 5, oy + 8, Color("#5f5a53"))
		Defs.Struct.MINE:
			_fill(img, ox + 2, oy + 4, 8, 6, Color("#6d6a63"))
			_fill(img, ox + 4, oy + 6, 4, 4, Color("#1c1b19"))
			_fill(img, ox + 3, oy + 5, 1, 5, Color("#8a5a3a"))
			_fill(img, ox + 8, oy + 5, 1, 5, Color("#8a5a3a"))
			_fill(img, ox + 3, oy + 4, 6, 1, Color("#8a5a3a"))
		Defs.Struct.MARKET:
			for i in 4:
				_fill(img, ox + 2 + i * 2, oy + 3, 2, 2, Color("#d9534f") if i % 2 == 0 else Color("#f0e0c0"))
			_fill(img, ox + 2, oy + 5, 8, 1, Color("#8a5a3a"))
			_fill(img, ox + 3, oy + 6, 2, 3, Color("#8a5a3a"))
			_fill(img, ox + 7, oy + 6, 2, 3, Color("#8a5a3a"))
			_fill(img, ox + 4, oy + 9, 4, 1, Color("#a06a44"))
		Defs.Struct.TEMPLE:
			_fill(img, ox + 2, oy + 4, 8, 2, Color("#e8e2d4"))
			_fill(img, ox + 1, oy + 3, 10, 1, Color("#d9b44a"))
			_fill(img, ox + 3, oy + 6, 1, 4, Color("#f4efe2"))
			_fill(img, ox + 5, oy + 6, 1, 4, Color("#f4efe2"))
			_fill(img, ox + 7, oy + 6, 1, 4, Color("#f4efe2"))
			_fill(img, ox + 2, oy + 10, 8, 1, Color("#c9c3b4"))
		Defs.Struct.BARRACKS:
			_fill(img, ox + 2, oy + 5, 8, 5, Color("#6b5a4a"))
			_fill(img, ox + 1, oy + 4, 10, 2, Color("#7d3a3a"))
			_fill(img, ox + 4, oy + 7, 3, 3, Color("#2f241b"))
			_fill(img, ox + 9, oy + 2, 1, 3, Color("#c9c3b4"))
			_fill(img, ox + 10, oy + 2, 2, 2, Color("#d9534f"))
		Defs.Struct.WALL:
			_fill(img, ox + 1, oy + 6, 10, 4, Color("#8d8578"))
			_fill(img, ox + 1, oy + 5, 2, 1, Color("#a39a8a"))
			_fill(img, ox + 5, oy + 5, 2, 1, Color("#a39a8a"))
			_fill(img, ox + 9, oy + 5, 2, 1, Color("#a39a8a"))
			_fill(img, ox + 3, oy + 7, 1, 2, Color("#6e675c"))
			_fill(img, ox + 7, oy + 8, 1, 2, Color("#6e675c"))
		Defs.Struct.GRANARY:
			_fill(img, ox + 3, oy + 5, 6, 5, Color("#c9a24a"))
			_fill(img, ox + 2, oy + 4, 8, 1, Color("#8f3b3b"))
			_fill(img, ox + 3, oy + 6, 1, 4, Color("#a88338"))
			_fill(img, ox + 8, oy + 6, 1, 4, Color("#a88338"))
			_px(img, ox + 5, oy + 8, Color("#f2e6c0"))
		Defs.Struct.WELL:
			_fill(img, ox + 3, oy + 6, 6, 4, Color("#9a948a"))
			_fill(img, ox + 4, oy + 7, 4, 2, Color("#3f7fb5"))
			_fill(img, ox + 3, oy + 3, 1, 3, Color("#8a5a3a"))
			_fill(img, ox + 8, oy + 3, 1, 3, Color("#8a5a3a"))
			_fill(img, ox + 3, oy + 2, 6, 1, Color("#a06a44"))
		Defs.Struct.MONUMENT:
			_fill(img, ox + 4, oy + 3, 4, 8, Color("#c9c3b4"))
			_fill(img, ox + 5, oy + 4, 2, 6, Color("#e8e2d4"))
			_fill(img, ox + 2, oy + 10, 8, 1, Color("#9a948a"))
			_px(img, ox + 6, oy + 2, Color("#f2d24b"))

static func agent_sprite() -> ImageTexture:
	var img := Image.create(6, 8, false, Image.FORMAT_RGBA8)
	_fill(img, 1, 2, 4, 4, Color.WHITE)
	_fill(img, 2, 1, 2, 1, Color.WHITE)
	_fill(img, 1, 6, 1, 2, Color.WHITE)
	_fill(img, 4, 6, 1, 2, Color.WHITE)
	return ImageTexture.create_from_image(img)

static func icon(kind: String) -> ImageTexture:
	var img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	match kind:
		"pause":
			_fill(img, 4, 3, 3, 10, Color("#e8e2d4"))
			_fill(img, 9, 3, 3, 10, Color("#e8e2d4"))
		"play":
			for i in 6:
				_fill(img, 5 + i, 3 + i, 2, 10 - i * 2, Color("#e8e2d4"))
		"fast":
			for i in 6:
				_fill(img, 2 + i, 3 + i, 2, 10 - i * 2, Color("#e8e2d4"))
				_fill(img, 7 + i, 3 + i, 2, 10 - i * 2, Color("#e8e2d4"))
		"faster":
			for i in 5:
				_fill(img, 1 + i, 4 + i, 2, 8 - i * 2, Color("#e8e2d4"))
				_fill(img, 6 + i, 4 + i, 2, 8 - i * 2, Color("#e8e2d4"))
				_fill(img, 11 + i, 4 + i, 2, 8 - i * 2, Color("#e8e2d4"))
		_:
			_fill(img, 3, 3, 10, 10, Color("#e8e2d4"))
	return ImageTexture.create_from_image(img)
