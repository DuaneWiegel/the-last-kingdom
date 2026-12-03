class_name Chronicle
extends RefCounted

const MAX_ENTRIES := 4000
const MAX_STATS := 3000

var entries: Array[Dictionary] = []
var stats: Array[Dictionary] = []
var counter: int = 0

func add(tick: int, kind: int, text: String, importance: int = 1, px: int = -1, py: int = -1, sid: int = -1, kid: int = -1) -> Dictionary:
	counter += 1
	var e := {
		"n": counter,
		"t": tick,
		"k": kind,
		"m": text,
		"i": importance,
		"x": px,
		"y": py,
		"s": sid,
		"g": kid,
	}
	entries.append(e)
	if entries.size() > MAX_ENTRIES:
		entries = entries.slice(entries.size() - MAX_ENTRIES + 500)
	return e

func add_stats(sample: Dictionary) -> void:
	stats.append(sample)
	if stats.size() > MAX_STATS:
		stats = stats.slice(stats.size() - MAX_STATS + 300)

func recent(count: int, min_importance: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		if int(e["i"]) < min_importance:
			continue
		out.append(e)
		if out.size() >= count:
			break
	return out

func filter(kind: int, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		if kind >= 0 and int(e["k"]) != kind:
			continue
		out.append(e)
		if out.size() >= count:
			break
	return out

func for_entity(sid: int, kid: int, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		if (sid >= 0 and int(e["s"]) == sid) or (kid >= 0 and int(e["g"]) == kid):
			out.append(e)
			if out.size() >= count:
				break
	return out

func to_dict() -> Dictionary:
	return {"entries": entries, "stats": stats, "counter": counter}

static func from_dict(d: Dictionary) -> Chronicle:
	var c := Chronicle.new()
	c.counter = int(d.get("counter", 0))
	for e in d.get("entries", []):
		c.entries.append(e)
	for s in d.get("stats", []):
		c.stats.append(s)
	return c
