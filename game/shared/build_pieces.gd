class_name BuildPieces
## Building 3 (docs/research/base_building_plan.md): the timber pieces you build a hut from,
## and every rule about where one may go. Pure functions over a small Dictionary, so they are
## unit tested without a server, and the client's ghost asks the very same questions the
## server answers (the server still decides).
##
## The grid: 3 m cells, set by your first foundation (its position and turn are free); every
## later piece snaps to it. You build within BUILD_RANGE of your own workbench (milestone 2's
## claim marker replaces that), at most MAX_PIECES pieces.
##
## Pieces (timber tier, costs straight from the pack, no piece items):
## - foundation: one cell, sitting level at the highest ground under it plus LIFT; timber legs
##   reach the ground, at most LEGS_MAX ("Too steep here." past that). Next to another of
##   yours it takes that one's height if it can (within NEIGHBOUR_STEP), so floors join flat.
## - wall and doorway: on a cell's edge, standing on a foundation on either side.
## - floor: a flat lid over a cell, WALL_H up, held by a wall or doorway on one of its edges or
##   by a floor next to it.
## - roof: a sloped lid, held the same way, falling towards the side you face as you set it.
## Doors, chests and taking pieces down are Building 4; stone and iron tiers come later.
##
## A state is {pieces: {id: piece}, bases: {owner: {origin: Vector2, turn: float}}, next_id}.
## A piece is {id, owner, kind, cell: Vector2i, side: int, y: float, legs: float}: `side` is the
## edge (walls, doorways: 0 +u, 1 +v, 2 -u, 3 -v, kept as 0 or 1 on the lower cell) or the way
## a roof falls; `y` the height it stands at (a foundation's top, a wall's foot, a lid's top);
## `legs` how far a foundation's legs reach down. Where it is in the world comes from its
## owner's base (`centre`, `turn_of`).
##
## `placed` is the list the running side last knew (server state, or the client's last
## s2c_pieces): [{id, kind, pos, turn, y, legs}] with pos the piece's centre at `y`. MoveSolids
## reads it, so walls stop you on both sides alike.

const CELL := 3.0
const WALL_H := 3.0 ## a storey
const WALL_T := 0.24 ## a wall's thickness
const DOOR_W := 1.3 ## a doorway's opening
const DOOR_H := 2.3
const LIFT := 0.25 ## a foundation's top above the highest ground under it
const LEGS_MAX := 2.5
const NEIGHBOUR_STEP := 1.0
const LID_T := 0.2 ## a floor's or roof's thickness
const ROOF_RISE := 1.4 ## how much higher a sloped roof's high edge is than its low one
const BUILD_RANGE := 20.0 ## metres from your own workbench
const MAX_PIECES := 400
const DRY_ABOVE_WATER := 0.3
const NODE_CLEARANCE := 1.0 ## metres a resource node keeps clear of a foundation's edge
const HP := 400 ## timber
const KINDS := ["foundation", "wall", "doorway", "floor", "roof"]
const COST := {
	"foundation": {"pine_wood": 4, "stone": 2},
	"wall": {"pine_wood": 4},
	"doorway": {"pine_wood": 3},
	"floor": {"pine_wood": 3},
	"roof": {"pine_wood": 3, "plant_fibre": 2},
}
const LABELS := {"foundation": "foundation", "wall": "wall", "doorway": "doorway", "floor": "floor", "roof": "roof"}
const HAMMER := "hammer" ## the item build mode opens with
const REFUSALS := {
	"no_hammer": "You need a hammer to build.",
	"no_bench": "Set your workbench down first: you build near it.",
	"far": "Too far from your workbench to build.",
	"full": "Your camp has as many pieces as it can hold.",
	"taken": "Something is already built there.",
	"water": "Too wet to build here.",
	"steep": "Too steep here.",
	"node": "Too close to something you can gather.",
	"ruin": "Not on the old ruins.",
	"bench": "Too close to a workbench.",
	"no_support": "Nothing to hold it up.",
	"cost": "You don't have the materials.",
	"kind": "You can't build that.",
	"down": "Not while you're down.",
	"reach": "Too far away to build there.",
}

static var placed: Array = []


static func new_state() -> Dictionary:
	return {"pieces": {}, "bases": {}, "next_id": 1}


static func refusal_text(reason: String) -> String:
	return str(REFUSALS.get(reason, "You can't build there."))


static func is_kind(kind: String) -> bool:
	return kind in KINDS


static func is_edge(kind: String) -> bool:
	return kind == "wall" or kind == "doorway"


static func is_lid(kind: String) -> bool:
	return kind == "floor" or kind == "roof"


# ------------------------------------------------------------------ the grid

## The grid axes of a base turned `turn`: u along its rows, v across (the same as a turned
## Basis' x and z, seen from above).
static func axes(turn: float) -> Array:
	return [Vector2(cos(turn), -sin(turn)), Vector2(sin(turn), cos(turn))]


## The base `owner` builds on, or {} before their first foundation.
static func base_of(state: Dictionary, owner: String) -> Dictionary:
	return state.bases.get(owner.to_lower(), {})


## The centre of cell `cell` of `base`, on the flat.
static func cell_centre(base: Dictionary, cell: Vector2i) -> Vector2:
	var ax := axes(float(base.turn))
	return (base.origin as Vector2) + ax[0] * (cell.x * CELL) + ax[1] * (cell.y * CELL)


## The cell of `base` under the flat point `p`.
static func cell_at(base: Dictionary, p: Vector2) -> Vector2i:
	var ax := axes(float(base.turn))
	var rel := p - (base.origin as Vector2)
	return Vector2i(roundi(rel.dot(ax[0]) / CELL), roundi(rel.dot(ax[1]) / CELL))


## The edge of a cell nearest the flat point `p`: [cell, side], side 0..3.
static func edge_at(base: Dictionary, p: Vector2) -> Array:
	var ax := axes(float(base.turn))
	var rel := p - (base.origin as Vector2)
	var fu := rel.dot(ax[0]) / CELL
	var fv := rel.dot(ax[1]) / CELL
	var cell := Vector2i(roundi(fu), roundi(fv))
	var du := fu - cell.x
	var dv := fv - cell.y
	var side := (0 if du >= 0.0 else 2) if absf(du) >= absf(dv) else (1 if dv >= 0.0 else 3)
	return [cell, side]


## The same edge named from the cell on its lower side, so both cells name it alike.
static func canonical_edge(cell: Vector2i, side: int) -> Array:
	match side:
		2:
			return [cell + Vector2i(-1, 0), 0]
		3:
			return [cell + Vector2i(0, -1), 1]
	return [cell, side]


## The two cells either side of an edge.
static func edge_cells(cell: Vector2i, side: int) -> Array:
	var e := canonical_edge(cell, side)
	var c: Vector2i = e[0]
	return [c, c + (Vector2i(1, 0) if int(e[1]) == 0 else Vector2i(0, 1))]


## The way a roof set by someone facing `yaw` falls, as a side of the grid (0..3).
static func side_for_yaw(base: Dictionary, yaw: float) -> int:
	var ax := axes(float(base.turn))
	var f := Vector2(sin(yaw), cos(yaw))
	var du := f.dot(ax[0])
	var dv := f.dot(ax[1])
	return (0 if du >= 0.0 else 2) if absf(du) >= absf(dv) else (1 if dv >= 0.0 else 3)


## The key a piece holds its place by: one piece per spot.
static func key_of(kind: String, cell: Vector2i, side: int) -> String:
	if is_edge(kind):
		var e := canonical_edge(cell, side)
		var c: Vector2i = e[0]
		return "e:%d:%d:%d" % [c.x, c.y, int(e[1])]
	if is_lid(kind):
		return "l:%d:%d" % [cell.x, cell.y]
	return "f:%d:%d" % [cell.x, cell.y]


# ------------------------------------------------------------------ where a piece goes

## What setting `kind` down would be for `owner` aiming at the flat point `aim` while facing
## `yaw`: {ok, reason, piece}. `benches` the standing workbenches (Benches.list form, so
## owners are needed: [{pos, owner}]); `own_bench` the owner's own (or {}). Changes nothing.
static func plan(state: Dictionary, owner: String, kind: String, aim: Vector2, yaw: float, own_bench: Dictionary,
		benches: Array = []) -> Dictionary:
	var who := owner.to_lower()
	if not is_kind(kind):
		return _no("kind")
	if own_bench.is_empty():
		return _no("no_bench")
	var base := base_of(state, who)
	if base.is_empty():
		if kind != "foundation":
			return _no("no_support")
		base = {"origin": aim, "turn": wrapf(yaw, -PI, PI)}
	var piece := {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": 0.0, "legs": 0.0}
	if is_edge(kind):
		var e := canonical_edge(edge_at(base, aim)[0], int(edge_at(base, aim)[1]))
		piece.cell = e[0]
		piece.side = int(e[1])
	else:
		piece.cell = cell_at(base, aim)
		piece.side = side_for_yaw(base, yaw) if kind == "roof" else 0
	var at := centre(base, piece)
	if at.distance_to(_flat((own_bench.pos as Vector3))) > BUILD_RANGE:
		return _no("far")
	if count_of(state, who) >= MAX_PIECES:
		return _no("full")
	if _taken(state, who, key_of(kind, piece.cell, piece.side)):
		return _no("taken")
	var why := ""
	match kind:
		"foundation":
			why = _foundation(state, who, base, piece, benches)
		"wall", "doorway":
			why = _on_foundation(state, who, piece)
		"floor", "roof":
			why = _held_lid(state, who, piece)
	if why != "":
		return _no(why)
	return {"ok": true, "reason": "", "piece": piece, "base": base}


## Sets down what `plan` said yes to. Returns the piece (with its id).
static func add(state: Dictionary, planned: Dictionary) -> Dictionary:
	var piece: Dictionary = planned.piece.duplicate()
	var who: String = piece.owner
	if not state.bases.has(who):
		state.bases[who] = planned.base
	piece.id = int(state.next_id)
	state.next_id = int(state.next_id) + 1
	state.pieces[piece.id] = piece
	return piece


## Puts a saved piece back (a world_structures row: kind, owner, pos, turn). The first
## foundation of an owner seen sets their base again; every piece snaps back to its cell. {}
## if it doesn't fit any more (its spot taken twice over).
static func restore(state: Dictionary, owner: String, kind: String, pos: Vector3, turn: float, legs: float = 0.0) -> Dictionary:
	var who := owner.to_lower()
	if not is_kind(kind):
		return {}
	var base := base_of(state, who)
	if base.is_empty():
		if kind != "foundation":
			return {}
		base = {"origin": _flat(pos), "turn": wrapf(turn, -PI, PI)}
		state.bases[who] = base
	var piece := {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": pos.y, "legs": legs}
	if is_edge(kind):
		var e := canonical_edge(edge_at(base, _flat(pos))[0], int(edge_at(base, _flat(pos))[1]))
		piece.cell = e[0]
		piece.side = int(e[1])
	else:
		piece.cell = cell_at(base, _flat(pos))
		piece.side = _roof_side(base, turn) if kind == "roof" else 0
	if _taken(state, who, key_of(kind, piece.cell, piece.side)):
		return {}
	return add(state, {"piece": piece, "base": base})


## How far a foundation standing at `pos` (its top's centre) turned `turn` reaches down to the
## lowest ground under it: its legs, for a saved foundation coming back (the table keeps no legs).
static func legs_at(pos: Vector3, turn: float) -> float:
	var ax := axes(turn)
	var lo := INF
	for su in [-0.5, 0.0, 0.5]:
		for sv in [-0.5, 0.0, 0.5]:
			var q: Vector2 = Vector2(pos.x, pos.z) + ax[0] * (su * CELL) + ax[1] * (sv * CELL)
			lo = minf(lo, Terrain.height(q.x, q.y))
	return maxf(0.0, pos.y - lo)


## The piece's centre on the flat.
static func centre(base: Dictionary, piece: Dictionary) -> Vector2:
	var c := cell_centre(base, piece.cell)
	if is_edge(str(piece.kind)):
		var ax := axes(float(base.turn))
		c += (ax[0] if int(piece.side) == 0 else ax[1]) * (CELL * 0.5)
	return c


## The way the piece faces, as a yaw (a wall runs along its edge; a roof falls towards `side`).
static func turn_of(base: Dictionary, piece: Dictionary) -> float:
	var t := float(base.turn)
	match str(piece.kind):
		"wall", "doorway":
			return t + (PI * 0.5 if int(piece.side) == 0 else 0.0)
		"roof":
			return t + [PI * 0.5, 0.0, -PI * 0.5, PI][int(piece.side) % 4]
	return t


## Where every piece stands, for the wire and the solids: [{id, kind, pos, turn, y, legs}].
static func list(state: Dictionary) -> Array:
	var out: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		var base := base_of(state, str(p.owner))
		var c := centre(base, p)
		out.append({"id": int(p.id), "kind": str(p.kind), "pos": Vector3(c.x, float(p.y), c.y), "turn": turn_of(base, p),
			"legs": float(p.legs), "owner": str(p.owner)})
	out.sort_custom(func(a, b): return a.id < b.id)
	return out


static func count_of(state: Dictionary, owner: String) -> int:
	var who := owner.to_lower()
	var n := 0
	for id in state.pieces:
		if str(state.pieces[id].owner) == who:
			n += 1
	return n


## s2c_pieces' payload for the player named `viewer`: [id, kind index, x, y, z, turn, legs,
## mine (1 or 0)] per piece, by id. `mine` lets the client's build ghost snap to its own grid.
static func to_wire(state: Dictionary, viewer: String = "") -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var who := viewer.to_lower()
	for p in list(state):
		var pos: Vector3 = p.pos
		out.append_array([float(p.id), float(KINDS.find(p.kind)), pos.x, pos.y, pos.z, float(p.turn), float(p.legs),
			1.0 if who != "" and str(p.owner) == who else 0.0])
	return out


## s2c_pieces' payload back to [{id, kind, pos, turn, legs, mine}]; unknown kinds are skipped.
static func from_wire(data: PackedFloat32Array) -> Array:
	var out: Array = []
	for i in range(0, data.size() - 7, 8):
		var k := int(data[i + 1])
		if k < 0 or k >= KINDS.size():
			continue
		out.append({"id": int(data[i]), "kind": KINDS[k], "pos": Vector3(data[i + 2], data[i + 3], data[i + 4]),
			"turn": data[i + 5], "legs": data[i + 6], "mine": data[i + 7] > 0.5})
	return out


## The viewer's own pieces from a from_wire list, as a state owned by "me": what the client's
## build ghost plans against (the server plans against the real one).
static func mine_state(pieces: Array) -> Dictionary:
	var st := new_state()
	for p in pieces:
		if bool(p.get("mine", false)) and str(p.kind) == "foundation":
			restore(st, "me", str(p.kind), p.pos, float(p.turn), float(p.legs))
	for p in pieces:
		if bool(p.get("mine", false)) and str(p.kind) != "foundation":
			restore(st, "me", str(p.kind), p.pos, float(p.turn), float(p.legs))
	return st


## Makes `pieces` (list or from_wire form) the list MoveSolids and the client read.
static func publish(pieces: Array) -> void:
	placed = pieces.duplicate()


## Can `inv` pay for `kind`?
static func can_pay(inv: Dictionary, kind: String) -> bool:
	var need: Dictionary = COST.get(kind, {})
	for item in need:
		if int(inv.get(item, 0)) < int(need[item]):
			return false
	return not need.is_empty()


# ------------------------------------------------------------------ the shapes

## The boxes a piece is solid as, for MoveSolids: [{c, ax, half, y0, y1, top}] where `top`
## is true for a surface you can stand on (a foundation, a floor, a roof).
static func boxes(p: Dictionary) -> Array:
	var pos: Vector3 = p.pos
	var c := Vector2(pos.x, pos.z)
	var t := float(p.turn)
	var ax := Vector2(cos(t), -sin(t))
	var y := float(pos.y)
	match str(p.kind):
		"foundation":
			return [_box(c, ax, Vector2(CELL, CELL) * 0.5, y - float(p.legs) - 0.2, y, true)]
		"wall":
			return [_box(c, ax, Vector2(CELL * 0.5, WALL_T * 0.5), y, y + WALL_H, false)]
		"doorway":
			var post := (CELL - DOOR_W) * 0.5
			var off := (DOOR_W + post) * 0.5
			return [
				_box(c - ax * off, ax, Vector2(post * 0.5, WALL_T * 0.5), y, y + WALL_H, false),
				_box(c + ax * off, ax, Vector2(post * 0.5, WALL_T * 0.5), y, y + WALL_H, false),
				_box(c, ax, Vector2(DOOR_W * 0.5, WALL_T * 0.5), y + DOOR_H, y + WALL_H, false),
			]
		"floor", "roof":
			return [_box(c, ax, Vector2(CELL, CELL) * 0.5, y - LID_T, y, true)]
	return []


static func _box(c: Vector2, ax: Vector2, half: Vector2, y0: float, y1: float, top: bool) -> Dictionary:
	return {"c": c, "ax": ax, "half": half, "y0": y0, "y1": y1, "top": top}


# ------------------------------------------------------------------ the rules

static func _foundation(state: Dictionary, who: String, base: Dictionary, piece: Dictionary, benches: Array) -> String:
	var c := cell_centre(base, piece.cell)
	var ax := axes(float(base.turn))
	var hi := -INF
	var lo := INF
	for su in [-0.5, 0.0, 0.5]:
		for sv in [-0.5, 0.0, 0.5]:
			var q: Vector2 = c + ax[0] * (su * CELL) + ax[1] * (sv * CELL)
			var h := Terrain.height(q.x, q.y)
			if h < Terrain.water_level() + DRY_ABOVE_WATER:
				return "water"
			hi = maxf(hi, h)
			lo = minf(lo, h)
	var top := hi + LIFT
	for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var other := _piece_at(state, who, key_of("foundation", piece.cell + n, 0))
		if not other.is_empty() and absf(float(other.y) - top) <= NEIGHBOUR_STEP and float(other.y) >= hi + 0.05:
			top = float(other.y) # level with the one beside it, so the floor joins flat
			break
	if top - lo > LEGS_MAX:
		return "steep"
	var reach := CELL * 0.71 # the cell's half-diagonal
	if not ResourceNodes.near(Vector3(c.x, top, c.y), reach + NODE_CLEARANCE).is_empty():
		return "node"
	for r in Ruins.all():
		if c.distance_to(_flat(r.pos)) < float(r.radius) + reach:
			return "ruin"
	var spots: Array = [{"pos": Crafting.workbench_pos()}]
	spots.append_array(benches)
	for b in spots:
		if c.distance_to(_flat(b.pos)) < reach + 1.2:
			return "bench"
	piece.y = top
	piece.legs = top - lo
	return ""


static func _on_foundation(state: Dictionary, who: String, piece: Dictionary) -> String:
	var y := -INF
	for c in edge_cells(piece.cell, piece.side):
		var f := _piece_at(state, who, key_of("foundation", c, 0))
		if not f.is_empty():
			y = maxf(y, float(f.y))
	if y == -INF:
		return "no_support"
	piece.y = y
	return ""


static func _held_lid(state: Dictionary, who: String, piece: Dictionary) -> String:
	var c: Vector2i = piece.cell
	var y := -INF
	for side in 4:
		var w := _piece_at(state, who, key_of("wall", c, side))
		if not w.is_empty():
			y = maxf(y, float(w.y) + WALL_H)
	if y == -INF:
		for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var lid := _piece_at(state, who, key_of("floor", c + n, 0))
			if not lid.is_empty() and str(lid.kind) == "floor":
				y = maxf(y, float(lid.y))
	if y == -INF:
		return "no_support"
	piece.y = y
	return ""


static func _taken(state: Dictionary, who: String, key: String) -> bool:
	return not _piece_at(state, who, key).is_empty()


## `who`'s piece holding `key`, or {}.
static func _piece_at(state: Dictionary, who: String, key: String) -> Dictionary:
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) == who and key_of(str(p.kind), p.cell, int(p.side)) == key:
			return p
	return {}


static func _roof_side(base: Dictionary, turn: float) -> int:
	var d := wrapf(turn - float(base.turn), -PI, PI)
	var best := 0
	var best_d := INF
	for side in 4:
		var want: float = [PI * 0.5, 0.0, -PI * 0.5, PI][side]
		var diff := absf(wrapf(d - want, -PI, PI))
		if diff < best_d:
			best_d = diff
			best = side
	return best


static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "piece": {}}


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
