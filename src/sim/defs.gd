class_name Defs
extends RefCounted

enum Terrain { OCEAN, SHALLOW, BEACH, GRASS, FOREST, SWAMP, DESERT, TUNDRA, MOUNTAIN, SNOW, RIVER, ROCK }
enum Res { FOOD, WOOD, STONE, IRON }
enum Role { NONE, CHILD, IDLE, FARMER, WOODCUTTER, QUARRYMAN, MINER, BUILDER, SOLDIER, LEADER, SCHOLAR }
enum St { Idle, Travel, Work, Rest, Eat, Fight, Flee, Migrate, Social }
enum Struct { NONE, HOUSE, FARM, LUMBER_CAMP, QUARRY, MINE, MARKET, TEMPLE, BARRACKS, WALL, GRANARY, WELL, MONUMENT }
enum Ev { WORLD, SETTLEMENT, KINGDOM, WAR, PEACE, BATTLE, DISASTER, MIGRATION, DEATH, BIRTH, TECH, ALLIANCE, COLLAPSE, CULTURE }

const TICKS_PER_YEAR := 24
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const TERRAIN_COUNT := 12
const RES_COUNT := 4

const TERRAIN_NAMES := [
	"Ocean", "Shallows", "Beach", "Grassland", "Forest", "Swamp",
	"Desert", "Tundra", "Mountain", "Snow", "River", "Rocky Hills",
]

const TERRAIN_WALKABLE := [false, false, true, true, true, true, true, true, true, true, true, true]
const TERRAIN_MOVE_COST := [1.0, 1.0, 1.0, 1.0, 1.4, 1.8, 1.3, 1.5, 2.4, 3.0, 1.2, 1.8]

const RES_NAMES := ["Food", "Wood", "Stone", "Iron"]

const ROLE_NAMES := [
	"Wanderer", "Child", "Idle", "Farmer", "Woodcutter", "Quarryman", "Miner",
	"Builder", "Soldier", "Sovereign", "Scholar",
]

const STATE_NAMES := [
	"Idle", "Travelling", "Working", "Resting", "Eating", "Fighting", "Fleeing", "Migrating", "Socialising",
]

const STRUCT_NAMES := [
	"None", "House", "Farm", "Lumber Camp", "Quarry", "Mine",
	"Market", "Temple", "Barracks", "Wall", "Granary", "Well", "Monument",
]

const STRUCT_WOOD := [0, 10, 8, 10, 12, 16, 20, 30, 18, 0, 20, 6, 40]
const STRUCT_STONE := [0, 0, 0, 0, 4, 8, 8, 16, 10, 12, 4, 4, 24]
const STRUCT_LABOR := [0, 40, 50, 55, 70, 90, 110, 170, 120, 90, 100, 40, 240]

const STRUCT_HOUSING := [0, 4, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0]
const STRUCT_HAPPINESS := [0, 1, 0, 0, 0, 0, 2, 5, -1, 0, 1, 2, 3]
const STRUCT_DEFENSE := [0, 0, 0, 0, 0, 0, 0, 0, 1, 4, 0, 0, 0]

const BUILD_ORDER := [
	Struct.HOUSE, Struct.FARM, Struct.HOUSE, Struct.GRANARY, Struct.FARM,
	Struct.LUMBER_CAMP, Struct.WELL, Struct.HOUSE, Struct.FARM, Struct.BARRACKS,
	Struct.QUARRY, Struct.MARKET, Struct.MINE, Struct.TEMPLE, Struct.WALL,
	Struct.HOUSE, Struct.FARM, Struct.MONUMENT,
]

const TECHS := [
	{"id": "agriculture", "name": "Agriculture", "cost": 120, "desc": "Farm yields +25%"},
	{"id": "masonry", "name": "Masonry", "cost": 160, "desc": "Construction speed +30%, stronger walls"},
	{"id": "bronze", "name": "Bronze Working", "cost": 200, "desc": "Soldiers +30% strength"},
	{"id": "writing", "name": "Writing", "cost": 240, "desc": "Culture growth +50%"},
	{"id": "trade", "name": "Trade", "cost": 220, "desc": "Markets generate wealth, relations improve"},
	{"id": "medicine", "name": "Medicine", "cost": 280, "desc": "Plague death chance halved, health +"},
	{"id": "siege", "name": "Siegecraft", "cost": 320, "desc": "Conquest pressure +40%"},
	{"id": "irrigation", "name": "Irrigation", "cost": 360, "desc": "Food output +20%"},
]

const KINGDOM_COLORS := [
	Color(0.87, 0.36, 0.35), Color(0.35, 0.58, 0.87), Color(0.45, 0.76, 0.42),
	Color(0.89, 0.72, 0.32), Color(0.68, 0.44, 0.83), Color(0.36, 0.78, 0.77),
	Color(0.90, 0.53, 0.28), Color(0.74, 0.35, 0.58), Color(0.56, 0.66, 0.32),
	Color(0.78, 0.78, 0.80), Color(0.32, 0.47, 0.68), Color(0.86, 0.63, 0.55),
]

const KINGDOM_NAMES := [
	"Valmora", "Ostrane", "Kheled", "Tirvane", "Ashkar", "Brammoth", "Caldreth",
	"Sorvane", "Itheria", "Nagroth", "Pelhame", "Rhunmark", "Orindal", "Vaskar",
	"Ythmere", "Dunholt", "Qaruna", "Eldwyn", "Morrane", "Zelphar", "Halvane",
	"Sunmere", "Thornwald", "Vireth", "Kaldrun", "Emberfall", "Nymgard", "Orvath",
]

const SETTLEMENT_PREFIX := [
	"Ash", "Bell", "Crag", "Dun", "Elm", "Fen", "Glen", "Har", "Iron", "Keld",
	"Lark", "Mire", "North", "Oak", "Pine", "Raven", "Stone", "Thorn", "Vale",
	"Wolf", "Bright", "Cold", "Deep", "Ember", "Gold", "High", "Rill", "Salt",
]

const SETTLEMENT_SUFFIX := [
	"ford", "hollow", "gate", "keep", "mere", "moor", "reach", "rest", "shire",
	"stead", "stone", "vale", "watch", "wick", "burg", "haven", "crag", "field",
]

const GIVEN_NAMES := [
	"Alder", "Bera", "Corin", "Dara", "Edda", "Fen", "Garet", "Hild", "Ivar",
	"Jori", "Kestrel", "Lior", "Mira", "Nero", "Orla", "Perrin", "Quill", "Rhea",
	"Sable", "Torin", "Una", "Varin", "Wren", "Yara", "Zeph", "Brann", "Calla",
	"Dain", "Elowen", "Falk", "Gilda", "Hakon", "Isolde", "Jarek", "Kira",
	"Leif", "Maelis", "Nadia", "Osric", "Petra", "Ronan", "Sigrid", "Tamsin",
	"Ulric", "Vesna", "Willa", "Yorick", "Zora",
]

const FAMILY_NAMES := [
	"Ashdown", "Blackwater", "Cinder", "Dunmore", "Elderwood", "Farrow", "Greyfen",
	"Hollow", "Ironhand", "Kestrel", "Longvale", "Moss", "Northwind", "Oakheart",
	"Pike", "Quarry", "Redstone", "Storm", "Thistle", "Underhill", "Vale", "Wolfe",
]

const DISASTER_NAMES := {
	"meteor": "Meteor Strike",
	"plague": "Plague",
	"drought": "Drought",
	"flood": "Flood",
	"fire": "Wildfire",
	"bounty": "Bounty",
	"quake": "Earthquake",
}

static func terrain_name(t: int) -> String:
	return TERRAIN_NAMES[t] if t >= 0 and t < TERRAIN_NAMES.size() else "Void"

static func is_walkable_terrain(t: int) -> bool:
	return t >= 0 and t < TERRAIN_WALKABLE.size() and TERRAIN_WALKABLE[t]

static func res_name(r: int) -> String:
	return RES_NAMES[r] if r >= 0 and r < RES_NAMES.size() else "?"

static func role_name(r: int) -> String:
	return ROLE_NAMES[r] if r >= 0 and r < ROLE_NAMES.size() else "?"

static func struct_name(s: int) -> String:
	return STRUCT_NAMES[s] if s >= 0 and s < STRUCT_NAMES.size() else "?"

static func state_name(s: int) -> String:
	return STATE_NAMES[s] if s >= 0 and s < STATE_NAMES.size() else "?"

static func year_of(tick: int) -> int:
	return tick / TICKS_PER_YEAR + 1

static func day_of_year(tick: int) -> int:
	return tick % TICKS_PER_YEAR + 1

static func season_of(tick: int) -> String:
	return SEASONS[(tick % TICKS_PER_YEAR) / 6]

static func is_winter(tick: int) -> bool:
	return (tick % TICKS_PER_YEAR) >= 18

static func kingdom_color(id: int) -> Color:
	return KINGDOM_COLORS[abs(id) % KINGDOM_COLORS.size()]
