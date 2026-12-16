class_name BuildMode
extends RefCounted
## Build mode's small rules on the client (Building 3): which piece the wheel or B goes to
## next, where you aim (a few metres ahead, the way you face), the ghost's piece and the line
## under the reticle. Static and pure, so they are unit tested without a client.
##
## You enter build mode with B once nothing else in your pack can be set down (a workbench or
## a campfire come first), if a hammer is in your pack. There is no held hammer yet; holding
## it to build is the plan once held tools grow (devlog, Building 3).

## Metres ahead of you that each kind aims at: a foundation a whole cell ahead (so it never
## lands on you), the rest about half a cell, so the edge or the cell you look at is the one.
const AIM := {"foundation": 3.2, "wall": 1.7, "doorway": 1.7, "floor": 1.7, "roof": 1.7, "door": 1.7, "chest": 1.5, "claim": 2.0, "palisade": 2.2, "gate": 2.2, "brazier": 2.0, "bedroll": 1.6, "barricade": 2.0, "pit": 2.2, "drum": 2.0}


static func has_hammer(pack: Dictionary) -> bool:
	return int(pack.get(BuildPieces.HAMMER, 0)) > 0


## The order the wheel and B go through the pieces: the way a hut goes up.
const WHEEL := ["foundation", "wall", "doorway", "door", "floor", "roof", "chest", "claim", "palisade", "gate", "brazier", "bedroll", "barricade", "pit", "drum"]


## The piece build mode opens on: a foundation.
static func first_kind(_state: Dictionary) -> String:
	return WHEEL[0]


## The kind `dir` steps (1 next, -1 back) from `kind`, wrapping round.
static func step(kind: String, dir: int) -> String:
	var n := WHEEL.size()
	var i := WHEEL.find(kind)
	return WHEEL[posmod(i + dir, n)]


## The flat point you aim `kind` at, standing at `pos` facing `yaw`.
static func aim(pos: Vector3, yaw: float, kind: String) -> Vector2:
	var d := float(AIM.get(kind, 2.0))
	return Vector2(pos.x + sin(yaw) * d, pos.z + cos(yaw) * d)


## The standing bench nearest `aim` within reach to build ({} for none): the client's stand-in
## for "your own" when it doesn't know which is yours.
static func nearest_bench(benches: Array, at: Vector2) -> Dictionary:
	var best := {}
	var best_d := BuildPieces.BUILD_RANGE
	for b in benches:
		var p: Vector3 = b.pos
		var d := Vector2(p.x, p.z).distance_to(at)
		if d <= best_d:
			best_d = d
			best = b
	return best


## The piece the ghost shows for `plan` (BuildPieces.plan, with `aim` and `yaw` added): where
## it would stand, or, when it can't, as near that as the rules let us say (on your grid if you
## have one, on the ground at the aim if not). {kind, pos, turn, legs}.
static func ghost_piece(plan: Dictionary, kind: String, state: Dictionary) -> Dictionary:
	if plan.ok:
		var base: Dictionary = plan.base
		var at := BuildPieces.centre(base, plan.piece)
		return {"kind": kind, "pos": Vector3(at.x, float(plan.piece.y), at.y), "turn": BuildPieces.turn_of(base, plan.piece),
			"legs": float(plan.piece.legs)}
	var aimed: Vector2 = plan.aim
	if BuildPieces.is_free(kind):
		return {"kind": kind, "pos": Vector3(aimed.x, Terrain.height(aimed.x, aimed.y), aimed.y), "turn": float(plan.yaw), "legs": 0.0}
	var base := BuildPieces.base_of(state, "me")
	if base.is_empty():
		base = {"origin": aimed, "turn": float(plan.yaw)}
	var piece := {"kind": kind, "cell": BuildPieces.cell_at(base, aimed), "side": 0}
	if BuildPieces.is_edge(kind):
		var e := BuildPieces.edge_at(base, aimed)
		var ce := BuildPieces.canonical_edge(e[0], int(e[1]))
		piece.cell = ce[0]
		piece.side = int(ce[1])
	elif kind == "roof":
		piece.side = BuildPieces.side_for_yaw(base, float(plan.yaw))
	var at := BuildPieces.centre(base, piece)
	var y := Terrain.height(at.x, at.y) + (BuildPieces.LIFT if kind == "foundation" else 0.0)
	if BuildPieces.is_lid(kind):
		y += BuildPieces.WALL_H
	return {"kind": kind, "pos": Vector3(at.x, y, at.y), "turn": BuildPieces.turn_of(base, piece), "legs": BuildPieces.LIFT}


## The line under the reticle in build mode: what you hold up, what it costs, and why not when
## it can't go there (`why` a BuildPieces.REFUSALS key, "" when it fits).
static func hint_text(kind: String, why: String) -> String:
	var cost := PackedStringArray()
	var need: Dictionary = BuildPieces.COST.get(kind, {})
	for item in need:
		cost.append("%d %s" % [int(need[item]), Inventory.label(item)])
	var head := "%s (%s)" % [str(BuildPieces.LABELS.get(kind, kind)).capitalize(), ", ".join(cost)]
	if why != "":
		return "%s  ·  %s" % [head, BuildPieces.refusal_text(why)]
	return "%s  ·  Left click: build  ·  Wheel: next piece  ·  Right click: put the hammer away" % head


## The line that says what E takes down in build mode ("" when nothing of yours is there).
static func take_down_text(target: Dictionary, key: String = "E") -> String:
	if target.is_empty():
		return ""
	return "[%s] Take down the %s" % [key, str(BuildPieces.LABELS.get(str(target.kind), target.kind))]


## The line that says R mends the piece you aim at, and what it costs ("" when it is whole).
## Once it is whole, R builds a timber piece up in stone instead (milestone 2), and the line says so.
static func mend_text(target: Dictionary, key: String = "R") -> String:
	var label := str(BuildPieces.LABELS.get(str(target.get("kind", "")), target.get("kind", "")))
	if BuildPieces.needs_mending(target):
		return "[%s] Mend the %s (%s)" % [key, label, _cost_text(BuildPieces.repair_cost(str(target.kind), int(target.get("tier", 0))))]
	if BuildPieces.can_upgrade(target):
		return "[%s] Build the %s up in stone (%s)" % [key, label, _cost_text(BuildPieces.STONE_COST[str(target.kind)])]
	return ""


## What R does to `target` on the wire: "repair", "upgrade", or "" for nothing.
static func r_word(target: Dictionary) -> String:
	if BuildPieces.needs_mending(target):
		return "repair"
	return "upgrade" if BuildPieces.can_upgrade(target) else ""


static func _cost_text(need: Dictionary) -> String:
	var cost := PackedStringArray()
	for item in need:
		cost.append("%d %s" % [int(need[item]), Inventory.label(item)])
	return ", ".join(cost)


## The prompt by one of your chests ("" when none is in reach).
static func chest_text(chest: Dictionary, key: String = "E") -> String:
	if chest.is_empty():
		return ""
	return "[%s] Open your chest" % key


## The prompt by one of your braziers ("" when none is in reach).
static func brazier_text(brazier: Dictionary, key: String = "E") -> String:
	if brazier.is_empty():
		return ""
	return "[%s] Feed the brazier (%s)" % [key, _cost_text(BuildPieces.BRAZIER_FEED)]


## The prompt by one of your alarm drums ("" when none is in reach): E beats it.
static func drum_text(drum: Dictionary, key: String = "E") -> String:
	if drum.is_empty():
		return ""
	return "[%s] Beat the drum" % key


## The prompt by one of your doors ("" when none is in reach).
static func door_text(door: Dictionary, key: String = "E") -> String:
	if door.is_empty():
		return ""
	return "[%s] %s the %s" % [key, "Shut" if bool(door.get("open", false)) else "Open", "gate" if str(door.get("kind", "")) == "gate" else "door"]


## The hearth ward as the client sees it: the claims a lit brazier of yours wards, by the
## server's own rule (BuildPieces.ward_centres) on `mine` (BuildPieces.mine_state) with each
## brazier lit when one of `fires` (PlaceGhost.fires_from_wire: {id, pos, left}) burns in its
## basin. [Vector3(x, z, the claim's radius)].
const LIT_NEAR := 0.6 ## metres between a fire and a basin's top that make it that brazier's


static func lit_wards(mine: Dictionary, fires: Array) -> Array:
	if fires.is_empty():
		return []
	var lit: Array = []
	for id in mine.get("pieces", {}):
		var p: Dictionary = mine.pieces[id]
		if str(p.kind) != "brazier":
			continue
		var top := BuildPieces.brazier_fire(p)
		for f in fires:
			if (f.pos as Vector3).distance_to(top) <= LIT_NEAR:
				lit.append(id)
				break
	return BuildPieces.ward_centres(mine, lit) if not lit.is_empty() else []
