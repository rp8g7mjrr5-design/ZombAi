class_name Wear
## Wear and repair (Combat 4, owner-approved combat plan 2026-11-30, `docs/research/combat_plan.md`
## decision 4): weapons and tools wear with use and break; repair at a workbench for half their
## materials. Pure functions over a small Dictionary, shared by the server (the rule) and the
## client (the cracked mark, the crack and break sounds, the repair row at the bench).
##
## - **What wears:** everything you can hold on the hand bar (HandBar.holdable): the clubs,
##   spears and the maul, the axes and pickaxes. Bare hands never wear.
## - **What counts as a use:** a swing that landed on something (Server._land_swing: a miss
##   is free), and a finished gather with that tool (Server._finish_channel: the tool
##   Gathering.tool_for picked). So a break only ever comes after a blow or a stroke has
##   landed, never mid-swing (the plan's rule).
## - **How long:** LIFE uses for wood, LIFE_STONE for stone (the plan's "about 150 and 300").
## - **The warning:** at CRACKED_AT of its life left a thing is cracked: one crack sound when it
##   gets there and a cracked mark on its hand bar slot, so a break is never a surprise (vision:
##   "never a death the player couldn't have seen coming").
## - **Repair:** at any workbench, for half the raw materials of its recipe, rounded up, never
##   the wooden tool a stone recipe eats (repair_cost). Back to full. Sent as c2s_craft with the
##   id `repair_<item>` (repair_id), so no new request RPC.
##
## Stored per character as {item id: uses so far} (only items with some wear), saved as JSON
## text in characters.wear (migration 0013). An old save has "" and every item is at full
## condition (hard rule 6). The pack holds at most one of each tool and weapon
## (Inventory.ONE_ONLY), so one number per item id is the whole state: when the item leaves the
## pack (broken, dropped, crafted into its stone twin) its wear goes with it (forget).

const LIFE := 150 ## uses for a wooden tool or weapon
const LIFE_STONE := 300 ## uses for a stone one
const CRACKED_AT := 0.15 ## the fraction of life left at which it reads cracked
const REPAIR_PREFIX := "repair_"
## How finely the client is told: s2c_wear goes out when the tenth of life left changes
## (notch), when a thing cracks, breaks or is repaired; never on every blow.
const NOTCHES := 10


## Does `item` wear? Everything on the hand bar; never bare hands or a log.
static func wears(item: String) -> bool:
	return HandBar.holdable(item)


## Uses `item` lasts from new (0 for things that never wear).
static func life(item: String) -> int:
	if not wears(item):
		return 0
	return LIFE_STONE if item.begins_with("stone_") else LIFE


## A wear Dictionary from anything (saved JSON text, a Dictionary, junk): only items that
## wear, whole uses from 1 to life - 1 (0 is "no entry"; a full life would have broken it).
static func normalize(v: Variant) -> Dictionary:
	var src: Variant = v
	if typeof(src) == TYPE_STRING:
		var json := JSON.new()
		src = json.data if str(src) != "" and json.parse(str(src)) == OK else {}
	var out := {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k in src:
		var item := str(k)
		if not wears(item):
			continue
		var raw: Variant = src[k]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			continue
		var f := float(raw)
		if not is_finite(f):
			continue
		var used := clampi(int(f), 0, life(item) - 1)
		if used > 0:
			out[item] = used
	return out


## The saved form: JSON text, "" when nothing is worn (an old save's value).
static func to_save(w: Dictionary) -> String:
	var n := normalize(w)
	if n.is_empty():
		return ""
	var keys := n.keys()
	keys.sort()
	var ordered := {}
	for k in keys:
		ordered[k] = n[k]
	return JSON.stringify(ordered)


static func from_save(text: String) -> Dictionary:
	return normalize(text)


## Uses `item` has had (0 for new or anything that doesn't wear).
static func used(w: Dictionary, item: String) -> int:
	return int(w.get(item, 0))


## The fraction of life `item` has left, 1.0 new, near 0.0 about to break. 1.0 for anything
## that doesn't wear.
static func left(w: Dictionary, item: String) -> float:
	var l := life(item)
	if l <= 0:
		return 1.0
	return clampf(1.0 - float(used(w, item)) / float(l), 0.0, 1.0)


## Is `left_fraction` cracked (the warning: a crack sound once, a cracked mark)?
static func cracked(left_fraction: float) -> bool:
	return left_fraction <= CRACKED_AT


## The notch of `left_fraction` (NOTCHES at new, falling as it wears): when it changes, the
## client is told.
static func notch(left_fraction: float) -> int:
	return ceili(clampf(left_fraction, 0.0, 1.0) * NOTCHES)


## One use of `item` (a landed blow or a finished gather). Returns what the player should be
## told: "" (nothing new), "notch" (a tenth more worn), "cracked" (it just got to the warning),
## or "broke" (that was its last use: its entry is gone and the caller takes it from the pack).
## Anything that doesn't wear returns "".
static func use(w: Dictionary, item: String) -> String:
	if not wears(item):
		return ""
	var before := left(w, item)
	var n := used(w, item) + 1
	if n >= life(item):
		w.erase(item)
		return "broke"
	w[item] = n
	var after := left(w, item)
	if cracked(after) and not cracked(before):
		return "cracked"
	if notch(after) != notch(before):
		return "notch"
	return ""


## `item` left the pack: its wear goes with it, so the next one made starts new.
static func forget(w: Dictionary, item: String) -> bool:
	return w.erase(item)


## Back to full (a repair).
static func mend(w: Dictionary, item: String) -> void:
	w.erase(item)


## What the client is told (s2c_wear): {item: fraction left} for every worn item still in the
## pack `inv`. Items at full condition are left out (the client reads a missing one as 1.0).
static func to_wire(w: Dictionary, inv: Dictionary) -> Dictionary:
	var out := {}
	for item in w:
		if Inventory.count(inv, str(item)) > 0 and used(w, str(item)) > 0:
			out[str(item)] = snappedf(left(w, str(item)), 0.001)
	return out


## The client's copy from the wire: {item: fraction 0..1}, only items that wear.
static func from_wire(v: Variant) -> Dictionary:
	var out := {}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in v:
		var item := str(k)
		var raw: Variant = v[k]
		if not wears(item) or (typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT):
			continue
		var f := float(raw)
		if is_finite(f):
			out[item] = clampf(f, 0.0, 1.0)
	return out


# --- repair ---

## The c2s_craft id that repairs `item`: "repair_wooden_club".
static func repair_id(item: String) -> String:
	return REPAIR_PREFIX + item


## The item a c2s_craft id repairs, or "" when it is not a repair (an ordinary recipe).
static func repaired_item(id: String) -> String:
	if not id.begins_with(REPAIR_PREFIX):
		return ""
	var item := id.substr(REPAIR_PREFIX.length())
	return item if wears(item) and Crafting.is_recipe(item) else ""


## What repairing `item` costs: half of each raw material its recipe takes, rounded up. The
## tool a stone recipe eats (its `upgrades`, e.g. the wooden axe in a stone axe) is not asked
## for again: you mend the head and the lashing, not make a new one.
static func repair_cost(item: String) -> Dictionary:
	var r: Dictionary = Crafting.RECIPES.get(item, {})
	var out := {}
	var needs: Dictionary = r.get("needs", {})
	for part in needs:
		if str(part) == str(r.get("upgrades", "")) or wears(str(part)):
			continue
		out[str(part)] = ceili(int(needs[part]) / 2.0)
	return out


## Why `item` can't be repaired from pack `inv` with wear `w` by a player at `pos`, or "" when
## it can. Reasons in order: "unknown" (not something that wears), "none" (you don't carry
## one), "fine" (not worn at all), "bench" (no workbench in reach), "missing" (short of parts).
static func repair_check(w: Dictionary, inv: Dictionary, item: String, pos: Vector3) -> String:
	if not wears(item) or not Crafting.is_recipe(item):
		return "unknown"
	if Inventory.count(inv, item) <= 0:
		return "none"
	if used(w, item) <= 0:
		return "fine"
	if not Crafting.near_bench(pos):
		return "bench"
	var cost := repair_cost(item)
	for part in cost:
		if Inventory.count(inv, str(part)) < int(cost[part]):
			return "missing"
	return ""


## What is still short for a repair: item id -> how many more.
static func repair_missing(inv: Dictionary, item: String) -> Dictionary:
	var out := {}
	var cost := repair_cost(item)
	for part in cost:
		var short := int(cost[part]) - Inventory.count(inv, str(part))
		if short > 0:
			out[str(part)] = short
	return out


## The words for a repair's answer (the bench window's status line; nothing in a fight).
static func repair_text(why: String, inv: Dictionary, item: String) -> String:
	var label := str(Crafting.RECIPES.get(item, {}).get("label", item))
	match why:
		"":
			return "Repaired your %s. Good as new." % label
		"none":
			return "You don't carry a %s." % label
		"fine":
			return "Your %s is in good shape." % label
		"bench":
			return "Repairs need a workbench."
		"missing":
			return "To repair your %s you need %s more." % [label, Crafting.needs_text(repair_missing(inv, item))]
	return "That can't be repaired."
