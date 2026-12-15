class_name HandBar
## The hand bar (Combat 3, owner-approved combat plan 2026-11-30, `docs/research/combat_plan.md`):
## four slots on keys 1 to 4, and you fight with what you hold. It replaces "you swing the best
## weapon in your pack" (the old Server.weapon_of): a spear or a club is now your choice per
## fight, and an axe or pickaxe in hand hits too, weaker than a weapon of its tier (Weapons.TOOLS).
##
## A slot names an item, it doesn't hold it: the item stays in the pack (Inventory counts and
## PackGrid places are untouched), so nothing can be lost or duplicated through the bar. A slot
## whose item is no longer in the pack (dropped, crafted into its stone twin, lost in a sack)
## holds nothing until the item comes back, and is the first slot a new tool or weapon takes.
##
## The bar is {slots: [4 item ids, "" for empty], held: 0..3, or EMPTY_HANDS for bare hands}.
## Saved as one short string (to_save: "stone_spear,wooden_axe,,|0") in characters.hand_bar
## (migration 0012). An old save has none: default_for() fills it from the pack, best weapon
## first and held, so a returning player swings exactly what they swung before.
##
## Pure and deterministic, shared by the server (the rule) and the client (prediction and the
## hand on the body).

const SLOTS := 4
const EMPTY_HANDS := -1


## Can `item` go on the bar? Weapons and tools: everything Weapons can swing but bare hands.
static func holdable(item: String) -> bool:
	return item != Weapons.FISTS and Weapons.exists(item)


## An empty bar, bare hands.
static func empty() -> Dictionary:
	var slots: Array = []
	slots.resize(SLOTS)
	slots.fill("")
	return {"slots": slots, "held": EMPTY_HANDS}


## The bar an old save (no hand bar yet) starts with: weapons best first, then tools best
## first, up to SLOTS, holding the first. So the weapon in hand is the one Server.weapon_of
## used to pick, and nobody logs in to a different swing.
static func default_for(inv: Dictionary) -> Dictionary:
	var bar := empty()
	var i := 0
	var picks: Array = []
	for k in range(Weapons.ORDER.size() - 1, -1, -1):
		picks.append(Weapons.ORDER[k])
	for k in range(Weapons.TOOLS.size() - 1, -1, -1):
		picks.append(Weapons.TOOLS[k])
	for item in picks:
		if i >= SLOTS:
			break
		if Inventory.count(inv, str(item)) > 0:
			bar.slots[i] = str(item)
			i += 1
	bar.held = 0 if i > 0 else EMPTY_HANDS
	return bar


## A bar from anything (a saved string, a dictionary off the wire, junk): always SLOTS slots of
## holdable ids or "", each id at most once, and held in range.
static func normalize(v: Variant) -> Dictionary:
	var bar := empty()
	if typeof(v) != TYPE_DICTIONARY:
		return bar
	var src: Variant = v.get("slots", [])
	if src is Array or src is PackedStringArray:
		var seen := {}
		for i in mini(SLOTS, src.size()):
			var item := str(src[i]).left(32)
			if holdable(item) and not seen.has(item):
				bar.slots[i] = item
				seen[item] = true
	var held := int(v.get("held", EMPTY_HANDS)) if typeof(v.get("held", EMPTY_HANDS)) in [TYPE_INT, TYPE_FLOAT] else EMPTY_HANDS
	bar.held = held if held >= 0 and held < SLOTS else EMPTY_HANDS
	return bar


## "a,b,c,d|held" (see the header). Short on purpose: it is one text column.
static func to_save(bar: Dictionary) -> String:
	var b := normalize(bar)
	return "%s|%d" % [",".join(PackedStringArray(b.slots)), int(b.held)]


## The bar saved as `text`; "" (a save from before the hand bar) or junk is default_for(inv).
static func from_save(text: String, inv: Dictionary) -> Dictionary:
	var parts := text.split("|")
	if text == "" or parts.size() != 2 or not parts[1].is_valid_int():
		return default_for(inv)
	return normalize({"slots": Array(parts[0].split(",")), "held": parts[1].to_int()})


## The item in the held slot, if you still own it; "" for bare hands.
static func held_item(bar: Dictionary, inv: Dictionary) -> String:
	var held := int(bar.get("held", EMPTY_HANDS))
	if held < 0 or held >= SLOTS:
		return ""
	var item := str(bar.slots[held])
	return item if item != "" and Inventory.count(inv, item) > 0 else ""


## What you swing: the held item (a weapon, or a tool as a weak one), else bare hands.
static func weapon_for(bar: Dictionary, inv: Dictionary) -> String:
	var item := held_item(bar, inv)
	return item if holdable(item) else Weapons.FISTS


## Key 1 to 4 (slot 0 to 3): take that slot in hand; pressing the slot already in hand puts it
## away (bare hands). EMPTY_HANDS puts away whatever is held. Anything else changes nothing.
## Returns whether the bar changed. Mutates `bar`.
static func select(bar: Dictionary, slot: int) -> bool:
	if slot == EMPTY_HANDS:
		var was := int(bar.held)
		bar.held = EMPTY_HANDS
		return was != EMPTY_HANDS
	if slot < 0 or slot >= SLOTS:
		return false
	bar.held = EMPTY_HANDS if int(bar.held) == slot else slot
	return true


## Puts `item` on slot `slot` ("" clears it). The item must be holdable and in the pack; if it
## sits on another slot already, the two slots swap, so an id is never on the bar twice.
## Returns "" when done, else why not ("slot", "item", "missing"). Mutates `bar`.
static func assign(bar: Dictionary, slot: int, item: String, inv: Dictionary) -> String:
	if slot < 0 or slot >= SLOTS:
		return "slot"
	if item != "" and not holdable(item):
		return "item"
	if item != "" and Inventory.count(inv, item) <= 0:
		return "missing"
	var other: int = bar.slots.find(item) if item != "" else -1
	if other >= 0:
		bar.slots[other] = bar.slots[slot]
	bar.slots[slot] = item
	return ""


## The slot a weapon or tool right-clicked in the pack goes to (owner, 2026-12-15): the one it
## is on already, else the first that is empty or names something no longer carried, else the
## one in hand (else slot 0). The client then assigns and takes it in hand. Pure.
static func slot_for_use(bar: Dictionary, item: String, inv: Dictionary) -> int:
	var slots: Array = bar.get("slots", [])
	var on := slots.find(item)
	if on >= 0:
		return on
	for i in slots.size():
		if str(slots[i]) == "" or Inventory.count(inv, str(slots[i])) <= 0:
			return i
	var held := int(bar.get("held", EMPTY_HANDS))
	return held if held >= 0 and held < SLOTS else 0


## A weapon or tool just came into the pack (crafted, looted, picked back up): put it on the bar
## if it isn't there, on the first slot whose item you no longer own (so a stone axe made from
## the wooden one takes its place, held if that was held), else the first empty slot. With
## nothing in hand, the new item is taken in hand: the club you just made is the club you hold.
## A full bar changes nothing. Returns whether the bar changed. Mutates `bar`.
static func gained(bar: Dictionary, item: String, inv: Dictionary) -> bool:
	if not holdable(item) or Inventory.count(inv, item) <= 0 or item in bar.slots:
		return false
	var at := -1
	for i in SLOTS:
		var s := str(bar.slots[i])
		if s != "" and Inventory.count(inv, s) <= 0:
			at = i
			break
	if at < 0:
		at = bar.slots.find("")
	if at < 0:
		return false
	bar.slots[at] = item
	if held_item(bar, inv) == "":
		bar.held = at
	return true


## On the wire (s2c_hands): the four slots and the held slot.
static func to_wire(bar: Dictionary) -> Array:
	return [PackedStringArray(bar.slots), int(bar.held)]
