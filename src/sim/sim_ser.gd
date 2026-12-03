class_name SimSer
extends RefCounted

static func enc(v: Variant) -> String:
	if v is PackedByteArray and v.is_empty():
		return ""
	if v is PackedInt32Array and v.is_empty():
		return ""
	if v is PackedFloat32Array and v.is_empty():
		return ""
	if v is PackedByteArray:
		return Marshalls.raw_to_base64(v)
	if v is PackedInt32Array:
		return Marshalls.raw_to_base64(v.to_byte_array())
	if v is PackedFloat32Array:
		return Marshalls.raw_to_base64(v.to_byte_array())
	return ""

static func i32(s: Variant, size: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if s is String and not s.is_empty():
		out = Marshalls.base64_to_raw(s).to_int32_array()
	if size > 0 and out.size() != size:
		out.resize(size)
	return out

static func f32(s: Variant, size: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if s is String and not s.is_empty():
		out = Marshalls.base64_to_raw(s).to_float32_array()
	if size > 0 and out.size() != size:
		out.resize(size)
	return out

static func u8(s: Variant, size: int) -> PackedByteArray:
	var out := PackedByteArray()
	if s is String and not s.is_empty():
		out = Marshalls.base64_to_raw(s)
	if size > 0 and out.size() != size:
		out.resize(size)
	return out
