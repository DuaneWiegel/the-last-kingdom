class_name SimRng
extends RefCounted

var s: int = 1

func _init(p_seed: int = 1) -> void:
	seed_with(p_seed)

func seed_with(p_seed: int) -> void:
	s = p_seed & 0xFFFFFFFF
	if s == 0:
		s = 0x9E3779B9
	for i in 8:
		next_u32()

func next_u32() -> int:
	var x := s
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	s = x & 0xFFFFFFFF
	return s

func next_float() -> float:
	return float(next_u32()) / 4294967296.0

func range_float(a: float, b: float) -> float:
	return a + (b - a) * next_float()

func signed_float() -> float:
	return next_float() * 2.0 - 1.0

func range_int(a: int, b: int) -> int:
	if b <= a:
		return a
	return a + int(next_u32() % int(b - a + 1))

func chance(p: float) -> bool:
	return next_float() < p

func pick(arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[range_int(0, arr.size() - 1)]

func roll(count: int, sides: int) -> int:
	var total := 0
	for i in count:
		total += range_int(1, sides)
	return total

func gauss() -> float:
	return (next_float() + next_float() + next_float() - 1.5) * 0.9

func get_state() -> int:
	return s

func set_state(v: int) -> void:
	s = v & 0xFFFFFFFF
	if s == 0:
		s = 1
