class_name Sacks
## Basics 2: a knock-down costs something (weekly review 2026-11-27; roadmap Phase 2, "death
## drops a couple of items"). Before this, a knock-down put you back full with your pack
## untouched, so a walker was never a real risk. Now you drop a couple of things in a sack
## where you fell, come to a short walk away, and walk back for it.
##
## The rules, all here so they are unit tested:
## - What drops (pick): half (rounded up) of your two biggest stacks. Never a tool or weapon
##   (Inventory.ONE_ONLY) and never a workbench: what you fight and work with stays in your
##   hands. It all came out of your pack, so you can always carry it back.
## - The sack is yours alone and waits for you: it is saved on your character (characters.sack,
##   migration 0010), survives a restart and a logout, and only you see it (s2c_sack goes to
##   you alone). Fall again before you fetched it and the old sack's things go into the new
##   one where you fell this time, so nothing is ever lost, only further to walk.
## - Opening it is a search (c2s_place("search"), Loot.SEARCH_SECONDS with the same bar). What
##   your pack has room for comes back; the rest stays in the sack for another trip.
## - Where you come to (come_to_spot): on an island, the nearest beach landing if it is a short
##   walk away (COME_TO_LANDING), otherwise COME_TO_DISTANCE from where you fell on dry ground
##   outside any ruin: far enough that the walker that put you down has lost you
##   (Gloam.LOSE_RADIUS), near enough to walk back in well under a minute. Fall deep in a big
##   ruin (a market town is 70 m across the middle, a castle 60) and that ring is all ruin, so
##   wider rings are tried, COME_TO_STEP further each, out to COME_TO_FARTHEST: you wake just
##   outside its walls, never back on the spawn beach half the island away. Ashgrove keeps its
##   meadow (the server's unstuck_spot).
## - A wipe empties it with the pack (WorldWipe): it lay on the old island.
##
## Our take (design bible, "Take the best, then beat it"): survival games either take the whole
## pack or nothing. Taking a part keeps the night tense without making one bad grab cost an
## evening; and your tools are never in the sack, so the walk back is never bare-handed.
##
## Pure and deterministic, no randomness: you can learn exactly what a fall costs.

## How many different stacks one knock-down drops from.
const DROP_KINDS := 2
## The Loot spot kind the client and server use for your sack (Loot.NAMES, Loot.prompt).
const KIND := "dropped"
## The Loot spot key of your sack (a ruin spot's key is "<ruin_id>:<index>", never this).
const SPOT_KEY := "own:sack"
## On an island, a landing this close to where you fell is where you come to (m).
const COME_TO_LANDING := 220.0
## Otherwise you come to this far from where you fell (m): past Gloam.LOSE_RADIUS, about
## 12 s back on foot.
const COME_TO_DISTANCE := 60.0
## How many directions come_to_spot tries round the fall.
const COME_TO_TRIES := 16
## When nothing fits at COME_TO_DISTANCE (deep in a market town or a castle), the next ring is
## this much further out (m)...
const COME_TO_STEP := 30.0
## ...out to this far (m): past the biggest ruin's edge from its middle (Ruins: a market town's
## radius is 70), and still under half a minute's walk back.
const COME_TO_FARTHEST := 150.0


## Whether `item` can be dropped in a sack: never a tool, a weapon or a workbench.
static func droppable(item: String) -> bool:
	return Inventory.is_item(item) and not (item in Inventory.ONE_ONLY) and item != "workbench"


## What a knock-down drops from `inv` ({item: qty}): half (rounded up) of the DROP_KINDS
## biggest droppable stacks, ties going to the earlier item in Inventory.ITEM_ORDER.
## Returns {item: qty}; empty when nothing can drop. Doesn't change `inv`.
static func pick(inv: Dictionary) -> Dictionary:
	var stacks: Array = []
	var order := 0
	for item in Inventory.held(inv):
		if droppable(item):
			stacks.append([item, Inventory.count(inv, item), order])
		order += 1
	stacks.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[2] < b[2]))
	var out := {}
	for i in mini(DROP_KINDS, stacks.size()):
		var n := int(stacks[i][1])
		out[stacks[i][0]] = ceili(n / 2.0)
	return out


## `a` and `b` ({item: qty}) added together; zero and bad entries are left out.
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for d in [a, b]:
		for item in d:
			var n := int(d[item])
			if n > 0:
				out[str(item)] = mini(int(out.get(str(item), 0)) + n, Inventory.MAX_STACK)
	return out


## How many things a sack holds in all.
static func total(sack: Dictionary) -> int:
	var n := 0
	var items: Dictionary = sack.get("items", {})
	for item in items:
		n += maxi(int(items[item]), 0)
	return n


static func is_empty(sack: Dictionary) -> bool:
	return sack.is_empty() or total(sack) <= 0


## The saved form (characters.sack): JSON {"x","y","z","items"}, or "" for no sack.
static func to_save(sack: Dictionary) -> String:
	if is_empty(sack):
		return ""
	var p: Vector3 = sack.pos
	return JSON.stringify({"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "z": snappedf(p.z, 0.01),
		"items": merge(sack.items, {})})


## A saved sack back: {pos: Vector3, items: {item: qty}}, or {} for none or anything broken
## (an older save has "" here). Unknown item ids are kept, like Inventory.normalize does.
static func from_save(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {}
	var json := JSON.new() # not JSON.parse_string: a broken save shouldn't log an engine error
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = json.data
	var x := float(d.get("x", NAN))
	var y := float(d.get("y", NAN))
	var z := float(d.get("z", NAN))
	if not (is_finite(x) and is_finite(y) and is_finite(z)) or typeof(d.get("items")) != TYPE_DICTIONARY:
		return {}
	var items := merge(d.items, {})
	if items.is_empty():
		return {}
	return {"pos": Vector3(x, y, z), "items": items}


## The sack as a Loot spot (Loot.nearest, Loot.prompt), so finding it and the search bar are
## the ruin crates' own. {} for no sack.
static func spot(sack: Dictionary) -> Dictionary:
	if is_empty(sack):
		return {}
	return spot_at(sack.pos)


## A Loot spot for a sack lying at `pos`.
static func spot_at(pos: Vector3) -> Dictionary:
	return {"kind": KIND, "pos": pos, "ruin_id": -2, "index": 0, "rot": 0.0}


## s2c_sack's payload: [x, y, z, things in it], or empty for no sack.
static func to_wire(sack: Dictionary) -> PackedFloat32Array:
	if is_empty(sack):
		return PackedFloat32Array()
	var p: Vector3 = sack.pos
	return PackedFloat32Array([p.x, p.y, p.z, float(total(sack))])


## The client's side of to_wire: {pos, count}, or {} for no sack (or a bad payload).
static func from_wire(entries: PackedFloat32Array) -> Dictionary:
	if entries.size() < 4:
		return {}
	var p := Vector3(entries[0], entries[1], entries[2])
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or int(entries[3]) <= 0:
		return {}
	return {"pos": p, "count": int(entries[3])}


## Where you come to after falling at `fall`. `landings` are WorldGen.landings() (Vector2 x, z;
## empty on Ashgrove), `ok` a Callable(Vector3) -> bool for a spot fit to wake on (dry,
## inside the world, outside any ruin), `height` a Callable(x, z) -> float. The nearest landing
## within COME_TO_LANDING wins; otherwise the first good spot COME_TO_DISTANCE away, trying
## first toward the nearest landing (the coast is where you'd crawl to), then the same on rings
## COME_TO_STEP further out, up to COME_TO_FARTHEST. Returns Vector3.INF
## when nothing fits, and the caller falls back to the world's spawn.
static func come_to_spot(fall: Vector3, landings: Array, ok: Callable, height: Callable) -> Vector3:
	var flat := Vector2(fall.x, fall.z)
	var near := Vector2.INF
	for l in landings:
		var q: Vector2 = l
		if near == Vector2.INF or flat.distance_to(q) < flat.distance_to(near):
			near = q
	if near != Vector2.INF and flat.distance_to(near) <= COME_TO_LANDING:
		var at := Vector3(near.x, float(height.call(near.x, near.y)), near.y)
		if ok.call(at):
			return at
	var base := 0.0
	if near != Vector2.INF and near != flat:
		base = (near - flat).angle()
	var r := COME_TO_DISTANCE
	while r <= COME_TO_FARTHEST + 0.001:
		for i in COME_TO_TRIES:
			# 0, +1, -1, +2, -2 ... steps round the circle, starting toward the coast.
			var step := ceili(i / 2.0) * (1 if i % 2 == 1 else -1)
			var a := base + TAU * float(step) / COME_TO_TRIES
			var p := flat + Vector2(cos(a), sin(a)) * r
			var at := Vector3(p.x, float(height.call(p.x, p.y)), p.y)
			if ok.call(at):
				return at
		r += COME_TO_STEP
	return Vector3.INF
