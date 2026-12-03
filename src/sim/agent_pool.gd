class_name AgentPool
extends RefCounted

const MAX_AGENTS := 12000
const INITIAL_CAPACITY := 512
const ADULT_AGE := 14.0

var capacity: int = 0
var alive := PackedByteArray()
var active := PackedInt32Array()
var slot_of := PackedInt32Array()
var free_slots := PackedInt32Array()

var x := PackedInt32Array()
var y := PackedInt32Array()
var prev_x := PackedInt32Array()
var prev_y := PackedInt32Array()
var moved := PackedByteArray()
var goal := PackedInt32Array()
var sid := PackedInt32Array()
var kid := PackedInt32Array()
var role := PackedByteArray()
var state := PackedByteArray()
var work_tile := PackedInt32Array()
var age := PackedFloat32Array()
var health := PackedFloat32Array()
var hunger := PackedFloat32Array()
var energy := PackedFloat32Array()
var morale := PackedFloat32Array()
var prestige := PackedFloat32Array()
var trait_agg := PackedFloat32Array()
var trait_ind := PackedFloat32Array()
var trait_soc := PackedFloat32Array()
var trait_cur := PackedFloat32Array()
var cooldown := PackedInt32Array()
var stuck := PackedInt32Array()
var gender := PackedByteArray()
var name_id := PackedInt32Array()
var birth_tick := PackedInt32Array()
var rations := PackedFloat32Array()
var destination := PackedInt32Array()

func _init() -> void:
	_grow(INITIAL_CAPACITY)

func _grow(new_cap: int) -> void:
	var old := capacity
	capacity = new_cap
	alive.resize(new_cap)
	slot_of.resize(new_cap)
	x.resize(new_cap)
	y.resize(new_cap)
	prev_x.resize(new_cap)
	prev_y.resize(new_cap)
	moved.resize(new_cap)
	goal.resize(new_cap)
	sid.resize(new_cap)
	kid.resize(new_cap)
	role.resize(new_cap)
	state.resize(new_cap)
	work_tile.resize(new_cap)
	age.resize(new_cap)
	health.resize(new_cap)
	hunger.resize(new_cap)
	energy.resize(new_cap)
	morale.resize(new_cap)
	prestige.resize(new_cap)
	trait_agg.resize(new_cap)
	trait_ind.resize(new_cap)
	trait_soc.resize(new_cap)
	trait_cur.resize(new_cap)
	cooldown.resize(new_cap)
	stuck.resize(new_cap)
	gender.resize(new_cap)
	name_id.resize(new_cap)
	birth_tick.resize(new_cap)
	rations.resize(new_cap)
	destination.resize(new_cap)
	for i in range(old, new_cap):
		slot_of[i] = -1
		goal[i] = -1
		work_tile[i] = -1
		destination[i] = -1
		sid[i] = -1
		kid[i] = -1

func spawn(p_sid: int, p_kid: int, px: int, py: int, p_age: float, rng: SimRng, tick: int) -> int:
	var id := -1
	if not free_slots.is_empty():
		id = free_slots[free_slots.size() - 1]
		free_slots.resize(free_slots.size() - 1)
	else:
		if active.size() >= capacity:
			if capacity >= MAX_AGENTS:
				return -1
			_grow(mini(MAX_AGENTS, capacity * 2))
		id = active.size()
	alive[id] = 1
	x[id] = px
	y[id] = py
	prev_x[id] = px
	prev_y[id] = py
	moved[id] = 0
	goal[id] = -1
	work_tile[id] = -1
	destination[id] = -1
	sid[id] = p_sid
	kid[id] = p_kid
	age[id] = p_age
	health[id] = rng.range_float(72.0, 100.0)
	hunger[id] = rng.range_float(5.0, 30.0)
	energy[id] = rng.range_float(60.0, 100.0)
	morale[id] = rng.range_float(40.0, 70.0)
	prestige[id] = rng.range_float(0.0, 8.0)
	trait_agg[id] = clampf(rng.range_float(0.0, 1.0) * 0.7 + rng.range_float(0.0, 0.3), 0.0, 1.0)
	trait_ind[id] = clampf(rng.range_float(0.0, 1.0), 0.0, 1.0)
	trait_soc[id] = clampf(rng.range_float(0.0, 1.0), 0.0, 1.0)
	trait_cur[id] = clampf(rng.range_float(0.0, 1.0), 0.0, 1.0)
	cooldown[id] = rng.range_int(0, 4)
	stuck[id] = 0
	gender[id] = rng.range_int(0, 1)
	name_id[id] = rng.range_int(0, 0x7FFFFFFF)
	birth_tick[id] = tick - int(p_age * Defs.TICKS_PER_YEAR)
	rations[id] = 0.0
	if p_age < ADULT_AGE:
		role[id] = Defs.Role.CHILD
		state[id] = Defs.St.Idle
	else:
		role[id] = Defs.Role.NONE
		state[id] = Defs.St.Idle
	slot_of[id] = active.size()
	active.append(id)
	return id

func kill(id: int) -> void:
	if id < 0 or id >= capacity or alive[id] == 0:
		return
	alive[id] = 0
	goal[id] = -1
	work_tile[id] = -1

func compact() -> void:
	var k := 0
	while k < active.size():
		var id := active[k]
		if alive[id] == 0:
			var last: int = active[active.size() - 1]
			active[k] = last
			slot_of[last] = k
			active.resize(active.size() - 1)
			slot_of[id] = -1
			free_slots.append(id)
		else:
			k += 1

func is_alive(id: int) -> bool:
	return id >= 0 and id < capacity and alive[id] == 1

func is_adult(id: int) -> bool:
	return age[id] >= ADULT_AGE

func population() -> int:
	return active.size()

func name_of(id: int) -> String:
	if id < 0 or id >= capacity:
		return "Unknown"
	var given: String = Defs.GIVEN_NAMES[name_id[id] % Defs.GIVEN_NAMES.size()]
	var family: String = Defs.FAMILY_NAMES[(name_id[id] / 7 + id) % Defs.FAMILY_NAMES.size()]
	return given + " " + family

func lifespan(id: int) -> float:
	return 56.0 + (name_id[id] % 23) + health[id] * 0.06

func to_dict() -> Dictionary:
	return {
		"capacity": capacity,
		"alive": SimSer.enc(alive),
		"active": SimSer.enc(active),
		"free_slots": SimSer.enc(free_slots),
		"x": SimSer.enc(x),
		"y": SimSer.enc(y),
		"prev_x": SimSer.enc(prev_x),
		"prev_y": SimSer.enc(prev_y),
		"moved": SimSer.enc(moved),
		"goal": SimSer.enc(goal),
		"sid": SimSer.enc(sid),
		"kid": SimSer.enc(kid),
		"role": SimSer.enc(role),
		"state": SimSer.enc(state),
		"work_tile": SimSer.enc(work_tile),
		"age": SimSer.enc(age),
		"health": SimSer.enc(health),
		"hunger": SimSer.enc(hunger),
		"energy": SimSer.enc(energy),
		"morale": SimSer.enc(morale),
		"prestige": SimSer.enc(prestige),
		"trait_agg": SimSer.enc(trait_agg),
		"trait_ind": SimSer.enc(trait_ind),
		"trait_soc": SimSer.enc(trait_soc),
		"trait_cur": SimSer.enc(trait_cur),
		"cooldown": SimSer.enc(cooldown),
		"stuck": SimSer.enc(stuck),
		"gender": SimSer.enc(gender),
		"name_id": SimSer.enc(name_id),
		"birth_tick": SimSer.enc(birth_tick),
		"rations": SimSer.enc(rations),
		"destination": SimSer.enc(destination),
	}

static func from_dict(d: Dictionary) -> AgentPool:
	var pool := AgentPool.new()
	var cap := int(d.get("capacity", INITIAL_CAPACITY))
	if cap > pool.capacity:
		pool._grow(cap)
	pool.active = SimSer.i32(d.get("active", ""), 0)
	pool.free_slots = SimSer.i32(d.get("free_slots", ""), 0)
	var size := pool.capacity
	pool.alive = SimSer.u8(d.get("alive", ""), size)
	pool.slot_of.resize(size)
	pool.slot_of.fill(-1)
	for k in pool.active.size():
		pool.slot_of[pool.active[k]] = k
	pool.x = SimSer.i32(d.get("x", ""), size)
	pool.y = SimSer.i32(d.get("y", ""), size)
	pool.prev_x = SimSer.i32(d.get("prev_x", ""), size)
	pool.prev_y = SimSer.i32(d.get("prev_y", ""), size)
	pool.moved = SimSer.u8(d.get("moved", ""), size)
	pool.goal = SimSer.i32(d.get("goal", ""), size)
	pool.sid = SimSer.i32(d.get("sid", ""), size)
	pool.kid = SimSer.i32(d.get("kid", ""), size)
	pool.role = SimSer.u8(d.get("role", ""), size)
	pool.state = SimSer.u8(d.get("state", ""), size)
	pool.work_tile = SimSer.i32(d.get("work_tile", ""), size)
	pool.age = SimSer.f32(d.get("age", ""), size)
	pool.health = SimSer.f32(d.get("health", ""), size)
	pool.hunger = SimSer.f32(d.get("hunger", ""), size)
	pool.energy = SimSer.f32(d.get("energy", ""), size)
	pool.morale = SimSer.f32(d.get("morale", ""), size)
	pool.prestige = SimSer.f32(d.get("prestige", ""), size)
	pool.trait_agg = SimSer.f32(d.get("trait_agg", ""), size)
	pool.trait_ind = SimSer.f32(d.get("trait_ind", ""), size)
	pool.trait_soc = SimSer.f32(d.get("trait_soc", ""), size)
	pool.trait_cur = SimSer.f32(d.get("trait_cur", ""), size)
	pool.cooldown = SimSer.i32(d.get("cooldown", ""), size)
	pool.stuck = SimSer.i32(d.get("stuck", ""), size)
	pool.gender = SimSer.u8(d.get("gender", ""), size)
	pool.name_id = SimSer.i32(d.get("name_id", ""), size)
	pool.birth_tick = SimSer.i32(d.get("birth_tick", ""), size)
	pool.rations = SimSer.f32(d.get("rations", ""), size)
	pool.destination = SimSer.i32(d.get("destination", ""), size)
	return pool
