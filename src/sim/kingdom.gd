class_name Kingdom
extends RefCounted

var id: int = -1
var name := ""
var color := Color.WHITE
var capital := -1
var leader := -1
var founded_tick := 0
var collapsed := false
var settlements := PackedInt32Array()
var relations := {}
var wars := {}
var allies := {}
var aggression := 0.5
var expansionism := 0.5
var culture := 0.0
var treasury := 0.0
var prestige := 0.0
var techs := {}
var war_exhaustion := 0.0
var last_war_tick := -999
var sigil := 0
var name_index := 0
var peak_pop := 0
var conquests := 0
var capital_name := ""

func _init(p_id: int = -1) -> void:
	id = p_id

func at_war_with(kid: int) -> bool:
	return wars.has(kid)

func allied_with(kid: int) -> bool:
	return allies.has(kid)

func relation_to(kid: int) -> int:
	return int(relations.get(kid, 0))

func set_relation(kid: int, value: int) -> void:
	relations[kid] = int(clampf(float(value), -100.0, 100.0))

func add_relation(kid: int, delta: int) -> void:
	set_relation(kid, relation_to(kid) + delta)

func has_tech(tid: String) -> bool:
	return techs.has(tid)

func add_settlement(sid: int) -> void:
	if not settlements.has(sid):
		settlements.append(sid)
		settlements.sort()

func remove_settlement(sid: int) -> void:
	var idx := settlements.find(sid)
	if idx >= 0:
		settlements.remove_at(idx)
	if capital == sid:
		capital = -1

func to_dict() -> Dictionary:
	var rel := []
	for k in relations.keys():
		rel.append({"k": int(k), "v": int(relations[k])})
	var war_list := []
	for k in wars.keys():
		var w: Dictionary = wars[k]
		war_list.append({
			"k": int(k),
			"start": int(w.get("start", 0)),
			"score": float(w.get("score", 0.0)),
			"our_losses": int(w.get("our_losses", 0)),
			"their_losses": int(w.get("their_losses", 0)),
			"battles": int(w.get("battles", 0)),
		})
	return {
		"id": id,
		"name": name,
		"color": color.to_html(),
		"capital": capital,
		"leader": leader,
		"founded_tick": founded_tick,
		"collapsed": collapsed,
		"settlements": SimSer.enc(settlements),
		"relations": rel,
		"wars": war_list,
		"allies": allies.keys(),
		"aggression": aggression,
		"expansionism": expansionism,
		"culture": culture,
		"treasury": treasury,
		"prestige": prestige,
		"techs": techs.keys(),
		"war_exhaustion": war_exhaustion,
		"last_war_tick": last_war_tick,
		"sigil": sigil,
		"name_index": name_index,
		"peak_pop": peak_pop,
		"conquests": conquests,
		"capital_name": capital_name,
	}

static func from_dict(d: Dictionary) -> Kingdom:
	var k := Kingdom.new(int(d.get("id", -1)))
	k.name = String(d.get("name", ""))
	k.color = Color.from_string(String(d.get("color", "#ffffff")), Color.WHITE)
	k.capital = int(d.get("capital", -1))
	k.leader = int(d.get("leader", -1))
	k.founded_tick = int(d.get("founded_tick", 0))
	k.collapsed = bool(d.get("collapsed", false))
	k.settlements = SimSer.i32(d.get("settlements", ""), 0)
	for item in d.get("relations", []):
		k.relations[int(item.get("k", -1))] = int(item.get("v", 0))
	for item in d.get("wars", []):
		k.wars[int(item.get("k", -1))] = {
			"start": int(item.get("start", 0)),
			"score": float(item.get("score", 0.0)),
			"our_losses": int(item.get("our_losses", 0)),
			"their_losses": int(item.get("their_losses", 0)),
			"battles": int(item.get("battles", 0)),
		}
	for a in d.get("allies", []):
		k.allies[int(a)] = true
	k.aggression = float(d.get("aggression", 0.5))
	k.expansionism = float(d.get("expansionism", 0.5))
	k.culture = float(d.get("culture", 0.0))
	k.treasury = float(d.get("treasury", 0.0))
	k.prestige = float(d.get("prestige", 0.0))
	for tid in d.get("techs", []):
		k.techs[String(tid)] = true
	k.war_exhaustion = float(d.get("war_exhaustion", 0.0))
	k.last_war_tick = int(d.get("last_war_tick", -999))
	k.sigil = int(d.get("sigil", 0))
	k.name_index = int(d.get("name_index", 0))
	k.peak_pop = int(d.get("peak_pop", 0))
	k.conquests = int(d.get("conquests", 0))
	k.capital_name = String(d.get("capital_name", ""))
	return k
