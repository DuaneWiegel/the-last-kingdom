class_name WorldCamera
extends Camera2D

const MIN_ZOOM := 0.30
const MAX_ZOOM := 4.0

var view: WorldView
var pan_speed := 620.0

func setup(world_view: WorldView) -> void:
	view = world_view
	position = view.world_size_px() * 0.5
	zoom = Vector2(1.15, 1.15)
	enabled = true
	make_current()
	_clamp()

func pan_pixels(delta: Vector2) -> void:
	position += delta / zoom.x
	_clamp()

func move_axis(dir: Vector2, delta_time: float) -> void:
	if dir.length_squared() <= 0.001:
		return
	position += dir.normalized() * pan_speed * delta_time / zoom.x
	_clamp()

func zoom_at(screen_pos: Vector2, factor: float) -> void:
	var before := get_canvas_transform().affine_inverse() * screen_pos
	var z := clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(z, z)
	var after := get_canvas_transform().affine_inverse() * screen_pos
	position += before - after
	_clamp()

func focus_tile(tile: int) -> void:
	if view == null or view.sim == null or tile < 0:
		return
	var tx := tile % view.sim.world.w
	var ty := tile / view.sim.world.w
	position = Vector2(tx * PixelArt.TILE + PixelArt.TILE * 0.5, ty * PixelArt.TILE + PixelArt.TILE * 0.5)
	_clamp()

func zoom_to_show(rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var viewport := get_viewport_rect().size
	var z := minf(viewport.x / rect.size.x, viewport.y / rect.size.y) * 0.9
	z = clampf(z, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(z, z)
	position = rect.position + rect.size * 0.5
	_clamp()

func fit_world() -> void:
	zoom_to_show(Rect2(Vector2.ZERO, view.world_size_px()))

func _clamp() -> void:
	if view == null or view.sim == null:
		return
	var size := view.world_size_px()
	var half := get_viewport_rect().size / zoom.x * 0.5
	if size.x <= half.x * 2.0:
		position.x = size.x * 0.5
	else:
		position.x = clampf(position.x, half.x, size.x - half.x)
	if size.y <= half.y * 2.0:
		position.y = size.y * 0.5
	else:
		position.y = clampf(position.y, half.y, size.y - half.y)
