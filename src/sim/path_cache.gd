class_name PathCache
extends RefCounted

const MAX_FIELDS := 128

var world: World
var fields := {}
var stamps := {}
var clock: int = 0
var builds: int = 0

func _init(p_world: World) -> void:
	world = p_world

func field_toward(goal: int) -> PackedInt32Array:
	if not world.walkable(goal):
		return PackedInt32Array()
	clock += 1
	if fields.has(goal):
		stamps[goal] = clock
		return fields[goal]
	var field := _build(goal)
	builds += 1
	fields[goal] = field
	stamps[goal] = clock
	if fields.size() > MAX_FIELDS:
		_evict()
	return field

func invalidate(goal: int) -> void:
	fields.erase(goal)
	stamps.erase(goal)

func clear() -> void:
	fields.clear()
	stamps.clear()

func _evict() -> void:
	var oldest_key := -1
	var oldest := 0x7FFFFFFF
	for k in stamps.keys():
		if stamps[k] < oldest:
			oldest = stamps[k]
			oldest_key = k
	if oldest_key >= 0:
		fields.erase(oldest_key)
		stamps.erase(oldest_key)

func _build(goal: int) -> PackedInt32Array:
	var n := world.w * world.h
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var terrain := world.terrain
	var walkable := Defs.TERRAIN_WALKABLE
	var queue := PackedInt32Array()
	queue.resize(n)
	var head := 0
	var tail := 1
	queue[0] = goal
	dist[goal] = 0
	var w := world.w
	var h := world.h
	while head < tail:
		var cur := queue[head]
		head += 1
		var cd := dist[cur] + 1
		var cx := cur % w
		var cy := cur / w
		for dy in range(-1, 2):
			var ny := cy + dy
			if ny < 0 or ny >= h:
				continue
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx := cx + dx
				if nx < 0 or nx >= w:
					continue
				var ni := ny * w + nx
				if dist[ni] != -1 or not walkable[terrain[ni]]:
					continue
				if dx != 0 and dy != 0:
					if not walkable[terrain[cy * w + nx]] or not walkable[terrain[ny * w + cx]]:
						continue
				dist[ni] = cd
				queue[tail] = ni
				tail += 1
	return dist

func next_step(field: PackedInt32Array, from: int) -> int:
	if field.is_empty():
		return -1
	var w := world.w
	var h := world.h
	var best := from
	var best_d := field[from] if field[from] >= 0 else 0x7FFFFFFF
	var terrain := world.terrain
	var walkable := Defs.TERRAIN_WALKABLE
	var cx := from % w
	var cy := from / w
	for dy in range(-1, 2):
		var ny := cy + dy
		if ny < 0 or ny >= h:
			continue
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := cx + dx
			if nx < 0 or nx >= w:
				continue
			var ni := ny * w + nx
			if not walkable[terrain[ni]]:
				continue
			if dx != 0 and dy != 0:
				if not walkable[terrain[cy * w + nx]] or not walkable[terrain[ny * w + cx]]:
					continue
			var d := field[ni]
			if d >= 0 and d < best_d:
				best_d = d
				best = ni
	return best

func distance_to(field: PackedInt32Array, from: int) -> int:
	if field.is_empty() or from < 0 or from >= field.size():
		return -1
	return field[from]
