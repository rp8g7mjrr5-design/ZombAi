class_name Loot
## What you find when you search a ruin's crates, chests, sacks and bodies (RuinLayout's loot
## spots), and what a washed-up crate holds besides its wood. Step 2 of the owner's survival
## plan (2026-11-27: "study project zomboid and put that system into our game ... make sure
## every item has a purpose"): a ruin is worth the walk, and the riskier the ruin the better
## the haul (vision, "Ruins ... graded by how much it can kill you").
##
## Our take (design bible, "Take the best, then beat it"): searching is short and physical,
## never a menu you dig through. Walk up, hold the key for SEARCH_SECONDS while the bar fills,
## and what you found pops up as haul toasts. A searched spot stays empty for REFILL seconds
## (one in-game day), so a ruin you cleared is worth coming back to tomorrow.
##
## Loot only ever holds items another system already uses (owner, 2026-11-27: every item has a
## purpose): food for hunger, bandages and torches, fibre for crafting, and at higher grades
## the tools and weapons that save you a trip to the bench. A new item joins a table only with
## the system that needs it.
##
## Pure and deterministic for a given RandomNumberGenerator, so the tables are unit tested.

## How long a search takes, in seconds (a scrub gather is 1.6).
const SEARCH_SECONDS := 1.8
## How close you stand to a loot spot to search it (flat metres).
const REACH := 2.5
## Walking further than this from where the search started stops it.
const MOVE_TOLERANCE := 0.5
## Seconds a searched spot stays empty: one in-game day (WorldClock's 40-minute day). Not
## saved: a restart refills every spot, which only ever helps players.
const REFILL := 2400.0
## How far a search carries for the Gloam (Gloam.NOISE_RADIUS is a gather's): rummaging is
## quieter than chopping, but not silent.
const NOISE := 15.0

## Loot by ruin grade (Ruins.GRADE_NAMES: 1 Quiet .. 4 Deadly). Each entry is
## [item, min, max, weight]. An item id of "" is "nothing in this draw".
const TABLES := {
	1: [
		["plant_fibre", 2, 4, 30],
		["berries", 2, 4, 22],
		["bandage", 1, 1, 14],
		["torch", 1, 1, 12],
		["hide", 1, 1, 8],
		["cooked_meat", 1, 1, 8],
		["wooden_club", 1, 1, 3],
		["wooden_spear", 1, 1, 3],
	],
	2: [
		["plant_fibre", 3, 5, 20],
		["berries", 3, 5, 16],
		["bandage", 1, 2, 18],
		["torch", 1, 2, 14],
		["hide", 1, 2, 10],
		["cooked_meat", 1, 2, 10],
		["stone_axe", 1, 1, 4],
		["stone_pickaxe", 1, 1, 4],
		["wooden_spear", 1, 1, 4],
	],
	3: [
		["bandage", 2, 3, 22],
		["torch", 1, 2, 14],
		["cooked_meat", 1, 2, 14],
		["hide", 2, 3, 12],
		["stone_axe", 1, 1, 8],
		["stone_pickaxe", 1, 1, 8],
		["stone_spear", 1, 1, 7],
		["stone_maul", 1, 1, 7],
	],
	4: [
		["bandage", 2, 4, 24],
		["cooked_meat", 2, 3, 16],
		["torch", 2, 3, 12],
		["stone_spear", 1, 1, 12],
		["stone_maul", 1, 1, 12],
		["stone_axe", 1, 1, 8],
		["stone_pickaxe", 1, 1, 8],
	],
}
## What a place adds to its grade's table, by ruin kind (Ruins.LABELS), so the place tells you
## what you'll find there: a hunter's blind has hides and a spear, the old mine stone and a
## pickaxe, the abbey and the barber-surgeon's house bandages, the battlefield and the fort
## weapons. Same [item, min, max, weight] entries, drawn from together with the grade's; a
## place not listed keeps its grade's table alone.
const PLACES := {
	"burned_farmstead": [["cooked_meat", 1, 2, 8], ["plant_fibre", 2, 4, 8]],
	"woodcutters_hut": [["ash_wood", 3, 6, 18], ["stone_axe", 1, 1, 6], ["wooden_club", 1, 1, 4]],
	"abandoned_village": [["cloth", 1, 2, 8], ["cooked_meat", 1, 2, 6]],
	"watchtower": [["torch", 1, 2, 10], ["wooden_spear", 1, 1, 6], ["stone_spear", 1, 1, 3], ["arrow", 2, 5, 10]],
	"old_mine": [["stone", 3, 6, 22], ["stone_pickaxe", 1, 1, 8], ["torch", 1, 2, 10]],
	"walled_abbey": [["bandage", 1, 2, 14], ["cloth_bandage", 1, 1, 10], ["cloth", 1, 2, 8]],
	"fallen_castle": [["stone_maul", 1, 1, 6], ["stone_spear", 1, 1, 6], ["cloth_bandage", 1, 1, 6]],
	"toll_bridge": [["torch", 1, 1, 6], ["cloth", 1, 1, 6]],
	"market_town": [["cloth", 1, 3, 12], ["waterskin", 1, 1, 6], ["cooked_meat", 1, 2, 8]],
	"garrison_fort": [["stone_spear", 1, 1, 10], ["stone_maul", 1, 1, 8], ["bandage", 1, 2, 8]],
	"barber_surgeon": [["bandage", 2, 3, 18], ["cloth_bandage", 1, 2, 12], ["cloth", 1, 2, 6]],
	"watermill": [["plant_fibre", 3, 5, 10], ["pine_wood", 2, 4, 8]],
	"shepherds_fold": [["hide", 1, 2, 12], ["cloth", 1, 1, 8], ["raw_meat", 1, 2, 6]],
	"fishers_hut": [["plant_fibre", 2, 4, 10], ["cooked_meat", 1, 2, 8]],
	"hunters_blind": [["hide", 1, 2, 24], ["raw_meat", 1, 2, 8], ["wooden_spear", 1, 1, 6], ["arrow", 2, 5, 8]],
	"charcoal_camp": [["torch", 1, 3, 16], ["ash_wood", 2, 4, 8]],
	"windmill": [["plant_fibre", 3, 5, 12], ["cloth", 1, 1, 6]],
	"beacon_tower": [["torch", 2, 3, 16], ["pine_wood", 2, 4, 8]],
	"old_orchard": [["apples", 3, 6, 18], ["berries", 3, 5, 10]],
	"quarry": [["stone", 4, 8, 22], ["stone_pickaxe", 1, 1, 8], ["stone_maul", 1, 1, 4]],
	"deserters_camp": [["wooden_spear", 1, 1, 8], ["stone_spear", 1, 1, 6], ["cooked_meat", 1, 2, 8], ["arrow", 2, 5, 10]],
	"travellers_rest": [["cooked_meat", 1, 2, 8], ["waterskin", 1, 1, 6]],
	"manor_house": [["cloth", 1, 3, 12], ["waterskin", 1, 1, 8], ["stone_maul", 1, 1, 6], ["cooked_meat", 1, 2, 8]],
	"fishing_village": [["plant_fibre", 2, 4, 12], ["cooked_meat", 1, 3, 12], ["wooden_spear", 1, 1, 4]],
	"barrow_tomb": [["stone_maul", 1, 1, 8], ["cloth", 1, 2, 10], ["torch", 1, 1, 8]],
	"old_gallows": [["plant_fibre", 2, 3, 12], ["cloth", 1, 1, 8], ["wooden_club", 1, 1, 4]],
	"burning_ground": [["torch", 1, 2, 14], ["cloth", 1, 3, 12], ["bandage", 1, 2, 8], ["waterskin", 1, 1, 4]],
	"hermitage": [["berries", 2, 4, 12], ["plant_fibre", 2, 3, 10], ["bandage", 1, 2, 8], ["cloth", 1, 1, 6]],
	"stone_circle": [["torch", 1, 2, 12], ["cloth", 1, 2, 10], ["stone_maul", 1, 1, 6], ["berries", 1, 3, 6]],
	"roadside_shrine": [["bandage", 1, 1, 8], ["cloth", 1, 2, 8], ["torch", 1, 1, 6]],
	"wrecked_cart": [["plant_fibre", 2, 4, 10], ["cooked_meat", 1, 2, 8], ["cloth", 1, 2, 6], ["waterskin", 1, 1, 4]],
	"old_meadow": [["berries", 2, 4, 12], ["plant_fibre", 2, 3, 8]],
	"lone_grave": [["cloth", 1, 2, 10], ["torch", 1, 1, 4]],
	"cairn_cache": [["torch", 1, 2, 10], ["waterskin", 1, 1, 8], ["bandage", 1, 1, 6], ["arrow", 2, 4, 6]],
	"plague_hamlet": [["bandage", 2, 3, 16], ["cloth_bandage", 1, 2, 12], ["cloth", 1, 3, 10], ["cooked_meat", 1, 2, 6]],
	"wayside_smithy": [["stone_pickaxe", 1, 1, 10], ["stone_axe", 1, 1, 10], ["stone_maul", 1, 1, 6], ["stone_spear", 1, 1, 6], ["torch", 1, 1, 6]],
	"drowned_chapel": [["bandage", 1, 2, 12], ["cloth", 1, 2, 10], ["torch", 1, 2, 10], ["waterskin", 1, 1, 4]],
	"coaching_inn": [["cooked_meat", 1, 3, 12], ["waterskin", 1, 1, 8], ["torch", 1, 2, 8], ["stone_maul", 1, 1, 4]],
	"shipwreck": [["cloth", 1, 3, 12], ["plant_fibre", 2, 4, 10], ["waterskin", 1, 1, 8], ["torch", 1, 1, 6], ["stone_maul", 1, 1, 4]],
	"tithe_barn": [["plant_fibre", 3, 5, 14], ["apples", 2, 4, 10], ["berries", 2, 4, 8], ["cloth", 1, 2, 8], ["stone_axe", 1, 1, 3]],
	"old_motte": [["stone_spear", 1, 1, 10], ["wooden_spear", 1, 1, 6], ["arrow", 2, 5, 10], ["torch", 1, 2, 8], ["cloth", 1, 2, 6], ["stone_maul", 1, 1, 4]],
	"motte_bailey": [["cooked_meat", 1, 3, 12], ["wooden_spear", 1, 1, 8], ["arrow", 2, 4, 8], ["cloth", 1, 2, 8], ["torch", 1, 2, 6], ["waterskin", 1, 1, 6]],
	"tannery": [["hide", 1, 3, 14], ["cloth", 1, 2, 8], ["plant_fibre", 2, 4, 8], ["waterskin", 1, 1, 6], ["stone_axe", 1, 1, 3]],
	"peat_cutting": [["torch", 1, 2, 12], ["plant_fibre", 2, 4, 10], ["cooked_meat", 1, 2, 8], ["waterskin", 1, 1, 6], ["cloth", 1, 1, 5]],
	"salt_pans": [["cooked_meat", 2, 4, 14], ["cloth", 1, 2, 8], ["waterskin", 1, 1, 8], ["plant_fibre", 1, 3, 6], ["torch", 1, 1, 4]],
	"potters_yard": [["waterskin", 1, 1, 10], ["cloth", 1, 2, 8], ["plant_fibre", 2, 4, 8], ["torch", 1, 2, 6], ["cooked_meat", 1, 2, 6]],
	"smugglers_cache": [["cloth", 2, 3, 10], ["torch", 1, 2, 8], ["stone_spear", 1, 1, 6], ["cloth_bandage", 1, 2, 6], ["cooked_meat", 1, 3, 6]],
	"ice_house": [["cooked_meat", 2, 4, 12], ["cloth", 1, 2, 8], ["stone_maul", 1, 1, 4], ["cloth_bandage", 1, 2, 6], ["torch", 1, 2, 6]],
	"fish_weir": [["cooked_meat", 1, 3, 12], ["plant_fibre", 2, 4, 8], ["waterskin", 1, 1, 6], ["wooden_spear", 1, 1, 6], ["cloth", 1, 2, 4]],
	"tar_kiln": [["torch", 2, 3, 14], ["pine_wood", 2, 4, 10], ["plant_fibre", 2, 3, 6], ["cloth", 1, 2, 6], ["stone_axe", 1, 1, 4]],
	"tree_lookout": [["arrow", 3, 6, 12], ["torch", 1, 2, 8], ["wooden_spear", 1, 1, 6], ["cooked_meat", 1, 2, 6], ["cloth", 1, 2, 4]],
	"bell_pits": [["stone_pickaxe", 1, 1, 10], ["torch", 1, 3, 10], ["stone", 2, 4, 8], ["cloth", 1, 2, 4], ["waterskin", 1, 1, 4]],
	"hay_meadow": [["apples", 2, 4, 10], ["plant_fibre", 2, 5, 10], ["waterskin", 1, 1, 6], ["cooked_meat", 1, 2, 6], ["cloth", 1, 2, 4]],
	"sawpit": [["stone_axe", 1, 1, 8], ["plant_fibre", 2, 4, 10], ["wooden_spear", 1, 1, 6], ["cloth", 1, 2, 6], ["torch", 1, 2, 6]],
	"ford": [["cooked_meat", 1, 3, 10], ["cloth", 1, 2, 8], ["waterskin", 1, 1, 8], ["wooden_spear", 1, 1, 6], ["bandage", 1, 2, 6]],
	"lime_kiln": [["stone_pickaxe", 1, 1, 8], ["torch", 1, 2, 10], ["cloth", 1, 2, 8], ["plant_fibre", 2, 3, 8], ["waterskin", 1, 1, 6]],
	"apiary": [["berries", 2, 4, 12], ["apples", 1, 3, 10], ["cloth", 1, 2, 8], ["plant_fibre", 2, 3, 8], ["torch", 1, 2, 6]],
	"mountain_refuge": [["cloth", 1, 3, 12], ["torch", 1, 2, 10], ["hide", 1, 2, 8], ["waterskin", 1, 1, 8], ["bandage", 1, 2, 6], ["stone_pickaxe", 1, 1, 4]],
	"holy_well": [["waterskin", 1, 1, 14], ["bandage", 1, 2, 12], ["cloth", 1, 2, 10], ["cloth_bandage", 1, 1, 4], ["torch", 1, 1, 4]],
	"roadblock": [["wooden_spear", 1, 1, 10], ["stone_spear", 1, 1, 6], ["arrow", 2, 5, 10], ["bandage", 1, 2, 8], ["torch", 1, 2, 8], ["cooked_meat", 1, 2, 6]],
	"lake_landing": [["cooked_meat", 1, 3, 12], ["plant_fibre", 2, 4, 10], ["wooden_spear", 1, 1, 6], ["waterskin", 1, 1, 6], ["torch", 1, 1, 4]],
	"old_battlefield": [["stone_spear", 1, 1, 10], ["wooden_spear", 1, 1, 8], ["stone_maul", 1, 1, 5], ["bandage", 1, 2, 10], ["cloth_bandage", 1, 1, 5], ["arrow", 2, 4, 8]],
}

## What a landing beach's landmarks add to grade 1 (BeachGen.LOOT, the first spots a new
## player searches), keyed "beach_" + the landmark's kind: the stranded ship's sea chest and
## its drowned sailor hold sailcloth, rope and a sailor's waterskin; the fishing shack nets
## (fibre), a sack of dried catch and a fish spear by the door. Small on purpose: the beach is
## the quietest rung, so nothing here beats a grade 2 ruin, only tells you where you are.
const BEACH_PLACES := {
	"beach_shipwreck": [["cloth", 1, 2, 10], ["plant_fibre", 2, 3, 8], ["waterskin", 1, 1, 5], ["torch", 1, 1, 4]],
	"beach_fishing_shack": [["plant_fibre", 2, 4, 10], ["cooked_meat", 1, 2, 8], ["wooden_spear", 1, 1, 4], ["cloth", 1, 1, 4]],
}

## A washed-up crate (ResourceNodes "wreck_crate") gives its pine wood and one draw from here.
const BEACH_CRATE := [
	["", 0, 0, 30],
	["plant_fibre", 2, 3, 26],
	["berries", 2, 3, 14],
	["torch", 1, 1, 14],
	["bandage", 1, 1, 10],
	["hide", 1, 1, 6],
]
## How many draws each kind of spot gets: [min, max].
const DRAWS := {"sack": [1, 2], "crate": [2, 2], "chest": [2, 3], "body": [1, 2]}
## Each kind leans toward what you'd expect in it (weight multipliers): a traveller's body
## carried bandages and a torch, a sack holds food and fibre, a chest the good stuff.
const BIAS := {
	"body": {"bandage": 2.0, "torch": 2.0},
	"sack": {"berries": 2.0, "plant_fibre": 1.5, "cooked_meat": 1.5},
	"chest": {"wooden_club": 3.0, "wooden_spear": 3.0, "stone_axe": 2.0, "stone_pickaxe": 2.0, "stone_spear": 2.0, "stone_maul": 2.0},
	"crate": {},
}
## What players read for each kind ("the chest").
## Items read as "some" when there is one ("some cooked meat", not "a cooked meat").
## Items that take an "s" when more than one turns up ("4 arrows").
const PLURAL := {"arrow": "arrows"}
const MASS := ["plant_fibre", "berries", "cooked_meat", "raw_meat", "hide", "stone"]
## "dropped" is your own sack from a knock-down (Sacks.KIND): only you see it.
const NAMES := {"crate": "crate", "chest": "chest", "sack": "sack", "body": "body", "dropped": "sack you dropped"}

const TEXTS := {
	"begin": "Searching the %s...",
	"found": "You search the %s and find %s.",
	"nothing": "You search the %s. Someone got here first: there's nothing left.",
	"empty": "You've searched this %s already. Come back tomorrow.",
	"none": "There's nothing to search here.",
	"busy": "You're busy.",
	"moved": "",
	"dead": "",
}


static func kind_name(kind: String) -> String:
	return str(NAMES.get(kind, "pile"))


## The table for a ruin grade (clamped to 1..4).
static func table_for(grade: int, place: String = "") -> Array:
	var base: Array = TABLES[clampi(grade, 1, 4)]
	if PLACES.has(place):
		return base + (PLACES[place] as Array)
	if BEACH_PLACES.has(place):
		return base + (BEACH_PLACES[place] as Array)
	return base


## A spot's key in the searched-state Dictionary: "<ruin_id>:<index>".
static func key(spot: Dictionary) -> String:
	return "%d:%d" % [int(spot.get("ruin_id", -1)), int(spot.get("index", -1))]


## One weighted draw from `table`, with `bias` multipliers: [item, qty] (item "" = nothing).
static func draw(table: Array, rng: RandomNumberGenerator, bias: Dictionary = {}) -> Array:
	var total := 0.0
	for e in table:
		total += float(e[3]) * float(bias.get(str(e[0]), 1.0))
	if total <= 0.0:
		return ["", 0]
	var pick := rng.randf() * total
	for e in table:
		pick -= float(e[3]) * float(bias.get(str(e[0]), 1.0))
		if pick < 0.0:
			if str(e[0]) == "":
				return ["", 0]
			return [str(e[0]), rng.randi_range(int(e[1]), int(e[2]))]
	var last: Array = table[table.size() - 1]
	return [str(last[0]), int(last[1])]


## What one search of a `kind` spot in a grade-`grade` ruin finds: {item: qty}, merged.
## `place` is the ruin's kind (place_of), for what that place adds (PLACES).
static func roll(grade: int, kind: String, rng: RandomNumberGenerator, place: String = "") -> Dictionary:
	var out := {}
	var d: Array = DRAWS.get(kind, [1, 1])
	var n := rng.randi_range(int(d[0]), int(d[1]))
	var bias: Dictionary = BIAS.get(kind, {})
	for i in n:
		var got := draw(table_for(grade, place), rng, bias)
		if str(got[0]) != "":
			out[got[0]] = int(out.get(got[0], 0)) + int(got[1])
	return out


## The extra a washed-up crate gives besides its wood: {item: qty}, often empty.
static func roll_beach(rng: RandomNumberGenerator) -> Dictionary:
	var got := draw(BEACH_CRATE, rng)
	return {} if str(got[0]) == "" else {got[0]: int(got[1])}


## --- Which spots are searched (server state, not saved) ---

static func new_state() -> Dictionary:
	return {}


## Whether the spot `k` was searched less than REFILL seconds ago.
static func is_empty(state: Dictionary, k: String, now: float) -> bool:
	return state.has(k) and now - float(state[k]) < REFILL


static func mark_searched(state: Dictionary, k: String, now: float) -> void:
	state[k] = now


## Seconds until spot `k` is full again (0 when it already is).
static func refill_in(state: Dictionary, k: String, now: float) -> float:
	if not state.has(k):
		return 0.0
	return maxf(REFILL - (now - float(state[k])), 0.0)


## --- Finding a spot ---

## The nearest of `spots` (RuinLayout.loot_spots entries) within REACH of `pos`, or {}. With
## `sight` (the default) only a spot with no wall between it and you (ReachSight) counts, so a
## crate behind a wall is never offered or searched, and a reachable one behind you still is.
static func nearest(spots: Array, pos: Vector3, reach: float = REACH, sight: bool = true) -> Dictionary:
	var near: Array = []
	for sp in spots:
		var p: Vector3 = sp.pos
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d <= reach:
			near.append([d, near.size(), sp])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for n in near:
		if not sight or ReachSight.clear(pos, (n[2] as Dictionary).pos):
			return n[2]
	return {}


## The kind of ruin a spot is in ("old_mine"), "beach_" + the landmark for a landing beach's
## spot (BeachGen.loot_spots: "beach_shipwreck"), or "" for one outside any ruin.
static func place_of(spot: Dictionary, ruins: Array) -> String:
	if str(spot.get("landmark", "")) != "":
		return "beach_" + str(spot.landmark)
	for r in ruins:
		if int(r.id) == int(spot.get("ruin_id", -1)):
			return str(r.get("kind", ""))
	return ""


## The grade of the ruin a spot belongs to (1 when the ruin is unknown).
static func grade_of(spot: Dictionary, ruins: Array) -> int:
	for r in ruins:
		if int(r.id) == int(spot.get("ruin_id", -1)):
			return int(r.grade)
	return 1


## --- Lines ---

## "2 berries and a bandage" for a find of {berries: 2, bandage: 1}, in Inventory.ITEM_ORDER.
static func list_text(found: Dictionary) -> String:
	var bits: Array = []
	for item in Inventory.ITEM_ORDER:
		if int(found.get(item, 0)) > 0:
			var n := int(found[item])
			if n > 1:
				bits.append("%d %s" % [n, str(PLURAL.get(item, Inventory.label(item)))])
			else:
				bits.append(("some %s" if item in MASS else "a %s") % Inventory.label(item))
	if bits.is_empty():
		return ""
	if bits.size() == 1:
		return str(bits[0])
	return "%s and %s" % [", ".join(bits.slice(0, bits.size() - 1)), bits[bits.size() - 1]]


static func found_text(kind: String, found: Dictionary) -> String:
	var list := list_text(found)
	if kind == Sacks.KIND:
		return "You take back %s." % list if list != "" else "Your pack has no room for what's in the sack."
	if list == "":
		return str(TEXTS.nothing) % kind_name(kind)
	return str(TEXTS.found) % [kind_name(kind), list]


static func text(reason: String, kind: String = "") -> String:
	var t := str(TEXTS.get(reason, ""))
	return t % kind_name(kind) if t.contains("%s") else t


## The prompt the client shows at a spot: "[E] Search the chest".
static func prompt(kind: String, key_label: String = "E") -> String:
	return "[%s] Search the %s" % [key_label, kind_name(kind)]
