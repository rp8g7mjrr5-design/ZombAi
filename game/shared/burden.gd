class_name Burden
## What you carry weighs something, and you feel it when you dodge (owner, 2026-12-07: "base our
## dodge on our weight"). Every item has a weight in kilograms (KG); your load is the sum of
## everything in your pack, tools and weapons included. The load puts you in one of three
## classes, and the class picks your dodge (Dodge.KINDS):
## - **light** (up to LIGHT_MAX kg): a long, quick tuck roll that costs less stamina.
## - **medium** (up to MEDIUM_MAX kg): the low skimming dash the game always had.
## - **heavy** (more): a short, braced hop to the side that costs more and takes longer to
##   recover from. It still clears a raised grab (tested), so a full pack is a choice you pay
##   for, never a death you couldn't see coming.
##
## Our take (design bible, "Take the best, then beat it"): weight-class dodging is loved
## because it makes what you carry a real decision. Many games tie it to armour you pick once;
## ours ties it to your haul, so it changes through a trip: you set out light and nimble, and
## walking home with a pack of stone you feel every Zombai on the road. Drop the haul at camp
## and you roll again. Nothing is hidden: the pack window shows your load and its class.
##
## Pure and deterministic: the server and the client work it out from the same counts.

const LIGHT_MAX := 20.0 ## kg: at or under this you roll
const MEDIUM_MAX := 45.0 ## kg: at or under this you dash; over it you hop
const CLASSES := ["light", "medium", "heavy"]
## Kilograms per one of each item. Raw materials are light one by one and add up by the
## stack (a split log is 0.6 kg, a stone 0.8 kg); the bench and a stone maul are the heavy
## things you carry. An item not listed weighs DEFAULT_KG.
const KG := {
	"ash_wood": 0.6, "pine_wood": 0.6, "stone": 0.8, "plant_fibre": 0.05, "hide": 1.0,
	"raw_meat": 0.4, "cooked_meat": 0.3, "berries": 0.02, "apples": 0.03,
	"wooden_axe": 1.5, "wooden_pickaxe": 1.8, "stone_axe": 2.2, "stone_pickaxe": 2.6,
	"wooden_club": 1.8, "wooden_spear": 1.5, "stone_maul": 5.0, "stone_spear": 2.0,
	"bandage": 0.05, "cloth": 0.1, "cloth_bandage": 0.08, "torch": 0.5, "campfire": 4.0,
	"waterskin": 0.3, "full_waterskin": 1.3, "workbench": 12.0, "hammer": 1.2,
	"short_bow": 0.8, "arrow": 0.03,
}
const DEFAULT_KG := 0.5
## What the pack window calls each class.
const LABELS := {"light": "Light load", "medium": "Medium load", "heavy": "Heavy load"}


## One `item`'s weight in kg.
static func item_kg(item: String) -> float:
	return float(KG.get(item, DEFAULT_KG))


## Everything in `inv` (Inventory: item id -> count), in kg.
static func kg(inv: Dictionary) -> float:
	var total := 0.0
	for item in inv:
		var n := int(inv[item])
		if n > 0:
			total += item_kg(str(item)) * n
	return total


## The class a load of `load_kg` puts you in: "light", "medium" or "heavy".
static func class_of_kg(load_kg: float) -> String:
	if not is_finite(load_kg) or load_kg <= LIGHT_MAX:
		return "light"
	if load_kg <= MEDIUM_MAX:
		return "medium"
	return "heavy"


## The class of whoever carries `inv`.
static func class_of(inv: Dictionary) -> String:
	return class_of_kg(kg(inv))


## The pack window's line: "Light load · 12 kg" (whole kilograms, rounded).
static func describe(inv: Dictionary) -> String:
	var w := kg(inv)
	return "%s · %d kg" % [LABELS[class_of_kg(w)], roundi(w)]
