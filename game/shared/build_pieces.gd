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
## - door (Building 4): hangs in one of your doorways; you open and shut it with E, and only you
##   can (factions come later). Shut it is solid; open it swings in against the frame.
## Taking a piece down (Building 4, `can_remove`, `refund`): your own, and only once nothing
## else of yours leans on it; everything back within REFUND_FULL_SECONDS of building it, half
## after. Stone and iron tiers come later.
## - chest (Building 4b): set down freely (not on the grid) where you aim, on the ground or on
##   your floor, turned your way; CHEST_SLOTS stacks, opened with E by its builder only, its
##   `items` saved with it. It comes down only when empty.
## Bashing and mending (Building 5): every grid piece has hit points (`max_hp`: HP for timber,
##   DOOR_HP for a door), kept as `hp` on the piece and saved in world_structures.hp. A walker
##   that pushes at one and gets nowhere (Gloam, `blocking`), or has you behind one (`between`),
##   beats on it, BASH_DAMAGE a blow; at nothing it breaks (`damage`) and everything of its
##   owner's it held up falls with it. The hammer mends a piece you aim at back to whole for
##   half its cost (`repair_cost`, R in build mode). Chests are walked round, never bashed.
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
const DOOR_HP := 250 ## a door gives first (the plan: "doors and timber first")
## A walker's blow on a piece in its way (Gloam.bash_damage): a timber wall falls to one
## walker in about 40 s, a door in about 26 s (a blow every Gloam windup plus recover, 2.1 s).
const BASH_DAMAGE := 20.0
## The stone tier (milestone 2): a timber piece built up in stone with the hammer has STONE_HP;
## walkers, sprinters, crawlers and hounds can't hurt it at all, only a brute (BRUTE_BASH a
## blow, about 50 s for one brute on a stone wall). What building up costs, by kind:
const STONE_HP := 1500
const BRUTE_BASH := 60.0
const STONE_COST := {
	"foundation": {"stone": 8},
	"wall": {"stone": 8},
	"doorway": {"stone": 6},
	"floor": {"stone": 6},
	"roof": {"stone": 6},
}
const WIRE_STRIDE := 10 ## floats per piece in s2c_pieces (protocol v26: hp joined; v27: tier)
const BASH_REACH := 0.15 ## metres past a walker's side that it beats on what stands there
## Ids on the wire are indexes here, so new kinds only ever go on the end (an older client
## skips a kind it doesn't know).
const KINDS := ["foundation", "wall", "doorway", "floor", "roof", "door", "chest", "claim", "palisade", "gate", "brazier", "bedroll", "barricade", "pit", "drum"]
const COST := {
	"foundation": {"pine_wood": 4, "stone": 2},
	"wall": {"pine_wood": 4},
	"doorway": {"pine_wood": 3},
	"floor": {"pine_wood": 3},
	"roof": {"pine_wood": 3, "plant_fibre": 2},
	"door": {"ash_wood": 2, "plant_fibre": 2},
	"chest": {"ash_wood": 4},
	"claim": {"stone": 6, "pine_wood": 2, "plant_fibre": 2},
	"palisade": {"pine_wood": 4, "plant_fibre": 1},
	"gate": {"pine_wood": 3, "ash_wood": 2, "plant_fibre": 2},
	"brazier": {"stone": 6, "pine_wood": 1},
	"bedroll": {"hide": 2, "plant_fibre": 3},
	"barricade": {"pine_wood": 3, "plant_fibre": 1},
	"pit": {"pine_wood": 2, "stone": 2},
	"drum": {"ash_wood": 3, "pine_wood": 2, "plant_fibre": 2},
}
const LABELS := {"foundation": "foundation", "wall": "wall", "doorway": "doorway", "floor": "floor", "roof": "roof", "door": "door", "chest": "chest", "claim": "boundary stone", "palisade": "palisade", "gate": "palisade gate", "brazier": "brazier", "bedroll": "bedroll", "barricade": "spiked barricade", "pit": "stake pit", "drum": "alarm drum"}
## Claimed land (milestone 2, "Stake your land"; vision "Claimed land"): a boundary stone you set
## down near your workbench claims the ground within CLAIM_RADIUS of it. You build anywhere on
## it (not only within BUILD_RANGE of your bench), and nobody else may build, set a chest or a
## workbench down on it. One each; never within CLAIM_GAP of another's stone, nor over anyone
## else's building, a ruin's pad, a king's road or Spawn Meadow.
## The claim grows as you build it up (roadmap Phase 3, "a claim marker that stakes your land and
## grows as you build it up"): a metre of radius for every CLAIM_GROW_EVERY pieces you have
## standing past the stone itself, up to CLAIM_GROW_MAX, so two claims at their fullest just meet
## across CLAIM_GAP. `claim_radius` (state form) and `claim_radius_in` (list form: a stone's
## "legs" carries its growth on the list and the wire) give the radius; CLAIM_RADIUS is the
## new stone's.
const CLAIM_RADIUS := 30.0
const CLAIM_GROW_EVERY := 6
const CLAIM_GROW_MAX := 5.0
const CLAIM_GAP := 70.0 ## metres between two boundary stones: two claims and a strip between
const CLAIM_SPAWN := 32.0 ## metres a boundary stone keeps from the spawn point: no claim covers it
const CLAIM_HALF := Vector2(0.45, 0.25) ## the stone and its post, seen from above
const CLAIM_H := 1.3 ## the stone's height (the post with its strip of cloth stands taller)
## The palisade (milestone 2): a 3 m run of sharpened pine stakes driven into the ground on
## your own claimed land, no foundation needed, so you can ring your land and make the walkers
## beat their way in. It stands across where you look; aimed near the end of one of yours, the
## next runs on from that end towards your aim, so a ring goes up a run at a time. Timber hit
## points, bashed like a wall; not built up in stone.
const PALISADE_HALF := Vector2(1.5, 0.16) ## a run, seen from above: half its length, half its depth
const PALISADE_H := 2.4 ## the stakes' height above the highest ground under the run
const PALISADE_SPREAD := 1.2 ## metres of ground rise along a run past which it's too steep
const PALISADE_SNAP := 2.5 ## metres from the aim that the end of one of yours pulls the next run to
## A palisade gate: a run like the rest, laid and joined the same way, with a gate of stakes
## GATE_W wide hung in its middle that opens for its builder only (E, like a door) and gives
## first under the walkers' blows (DOOR_HP). On the wire its legs value carries the open flag
## as GATE_OPEN added to its rise.
const GATE_W := 1.6
const GATE_OPEN := 100.0
## A brazier (milestone 2, "threat at your walls"): a squat stone plinth on your own land with
## a fire basin on top. Feed it pine wood (E) and it burns as a campfire up there
## (Campfires; s2c_campfires draws it, the walkers keep Gloam.FIRE_KEEPAWAY from it, and it
## warms you), BRAZIER_BURN real seconds a feed, never more than BRAZIER_MAX ahead.
## A bedroll (the roadmap's "bedroll respawn"): a hide roll laid on the ground or your floor
## where you build. One each; knocked down, you come to on it instead of a walk from the coast.
const BEDROLL_HALF := Vector2(0.4, 0.95)
const BEDROLL_H := 0.2 ## a hide roll on a bed of pine boughs
## A spiked barricade (vision, "Defences": spiked barricades): 2 m of crossed, sharpened stakes
## on your own land. Walkers beat on it like a wall, and every blow they land drives them onto
## the points (SPIKE_DAMAGE to the walker: a plain Zombai dies on it after about six).
const BARRICADE_HALF := Vector2(1.0, 0.45)
const BARRICADE_H := 1.1
const BARRICADE_HP := 300
const SPIKE_DAMAGE := 5.0
## A stake pit (vision, "Defences": pit traps): a square pit dug on your own land with stakes
## in its floor. You see it and step over its edge; a Zombai walks straight in, goes over
## (Gloam.stumble, a full trip) and takes PIT_DAMAGE from the stakes, a down for your swing.
## One at a time: while one lies in it (Gloam.TRIP_SECONDS) the next walks over its back.
const PIT_HALF := Vector2(0.8, 0.8)
const PIT_DAMAGE := 10.0
const PIT_SPREAD := 0.4 ## the most the ground may fall across a pit (it's dug on the level)
const BRAZIER_HALF := Vector2(0.8, 0.8)
const BRAZIER_H := 1.0 ## the basin's top, where the fire sits
## The alarm drum (the roadmap's warning bell; there is no metal yet): a hollowed ash log hung
## in a pine frame on your land, with a tripline strung out round it. A walker that blunders
## into the line within DRUM_RANGE beats it for DRUM_RING seconds, and everyone in earshot hears
## the dead are at your camp; then it hangs quiet for DRUM_GAP while the line settles.
const DRUM_HALF := Vector2(0.6, 0.45)
const DRUM_H := 1.9
const DRUM_RANGE := 18.0
const DRUM_RING := 2.5
const DRUM_GAP := 12.0
const BRAZIER_DECK_ABOVE := 0.1 ## boards this far over the ground under the aim carry a brazier
const BRAZIER_FEED := {"pine_wood": 2}
const BRAZIER_BURN := 600.0
const BRAZIER_MAX := 1800.0
const BRAZIER_REACH := 2.4 ## metres from its middle you feed it from
const CHEST_HALF := Vector2(0.5, 0.32) ## a chest's footprint, half length and half depth
const CHEST_H := 0.62
const CHEST_SLOTS := 20 ## stacks (PackGrid.stack_size each) a chest holds
const CHEST_REACH := 2.2 ## metres from a chest's middle you open it from
const MAX_CHESTS := 6 ## each
const DOOR_T := 0.08 ## a door's thickness
const DOOR_REACH := 2.5 ## metres from a door's middle you open it from
## How far a door or chest's foot may be above or below your feet for E to reach it: a
## foundation's full legs and lift up a slope (LEGS_MAX + LIFT), never a storey (WALL_H).
const NEAR_RISE := 2.9
const REFUND_FULL_SECONDS := 60.0 ## a piece taken down this soon gives everything back; later, half
const TARGET_REACH := 2.6 ## metres ahead of you that taking down reaches
const EYE := 1.2 ## metres above your feet that taking down looks from first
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
	"no_doorway": "A door hangs in a doorway.",
	"nothing": "Nothing of yours to take down there.",
	"holds": "Something stands on it: take that down first.",
	"no_door": "No door of yours to open here.",
	"no_chest": "No chest of yours here.",
	"chest_full": "Your chest is full.",
	"not_empty": "Empty the chest first.",
	"keep": "Tools and weapons stay in your pack.",
	"chests": "You have as many chests as you can keep.",
	"whole": "It needs no mending.",
	"claimed": "This land is claimed by someone else.",
	"no_stone": "That can't be built up in stone.",
	"mend_first": "Mend it before you build it up.",
	"stone_cost": "You don't have the stone.",
	"claims": "You already have a claim: take its boundary stone down to move it.",
	"claim_near": "Too close to someone else's land.",
	"no_claim": "That goes on your own land: set your boundary stone down first.",
	"no_brazier": "No brazier of yours here.",
	"bedrolls": "You have a bedroll already: take it down to move it.",
	"feed_cost": "You need 2 pine wood to feed it.",
	"burning": "It's stoked as high as it goes.",
	"fires": "Too many fires are burning in the world.",
	"road": "Not on the king's road.",
	"spawn": "Too close to Spawn Meadow.",
	"mend_cost": "You don't have the materials to mend it.",
}

static var placed: Array = []
## The hearth ward (roadmap Phase 3, "an ember hearth that stops the Zombai rising inside"):
## the claims whose brazier burns, as their stones' ground spots (Vector2). Nothing rises
## inside one (Gloam.may_rise_at asks `warded`); they still walk in from outside. The server
## sets it each gloam tick (`ward_centres`); tests set and clear it.
static var wards: Array = []
## A base is only attacked while one of its owners is online (vision, "Surviving"): the server
## turns this on and keeps `awake` (the online owners, lower case) up to date; off (tests, the
## client) every piece takes its blows.
static var guard_offline := false
static var awake: Dictionary = {}


## Whether `owner`'s pieces are out of the walkers' reach: they are offline and the rule is on.
static func asleep(owner: String) -> bool:
	return guard_offline and not awake.has(owner.to_lower())


static func new_state() -> Dictionary:
	return {"pieces": {}, "bases": {}, "next_id": 1}


static func refusal_text(reason: String) -> String:
	return str(REFUSALS.get(reason, "You can't build there."))


static func is_kind(kind: String) -> bool:
	return kind in KINDS


static func is_edge(kind: String) -> bool:
	return kind == "wall" or kind == "doorway" or kind == "door"


static func is_lid(kind: String) -> bool:
	return kind == "floor" or kind == "roof"


## Set down freely, off the grid (a chest, a boundary stone, a palisade).
static func is_free(kind: String) -> bool:
	return kind in ["chest", "claim", "brazier", "bedroll", "barricade", "pit", "drum"] or is_run(kind)


## A palisade run or a gate: laid and joined end to end on your land.
static func is_run(kind: String) -> bool:
	return kind == "palisade" or kind == "gate"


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
	if is_free(kind):
		return "free:" + kind # off the grid: never in a grid piece's way (a chest or a stone at cell 0)
	if kind == "door":
		var d := canonical_edge(cell, side)
		var dc: Vector2i = d[0]
		return "d:%d:%d:%d" % [dc.x, dc.y, int(d[1])]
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
		benches: Array = [], feet_y: float = NAN) -> Dictionary:
	var who := owner.to_lower()
	if not is_kind(kind):
		return _no("kind")
	if own_bench.is_empty():
		return _no("no_bench")
	var other := claim_owner_at(state, aim)
	if other != "" and other != who:
		return _no("claimed")
	if kind == "claim":
		return _plan_claim(state, who, aim, yaw, own_bench, benches)
	if is_run(kind):
		return _plan_palisade(state, who, aim, yaw, kind)
	if kind == "brazier" or kind == "drum":
		return _plan_brazier(state, who, aim, yaw, feet_y, kind)
	if kind == "bedroll":
		return _plan_bedroll(state, who, aim, yaw, own_bench, feet_y)
	if kind == "barricade" or kind == "pit":
		return _plan_barricade(state, who, aim, yaw, kind)
	if is_free(kind):
		return _plan_chest(state, who, aim, yaw, own_bench, feet_y)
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
	if not in_reach(state, who, at, own_bench):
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
		"door":
			why = _in_doorway(state, who, piece)
		"floor", "roof":
			why = _held_lid(state, who, piece)
	if why != "":
		return _no(why)
	return {"ok": true, "reason": "", "piece": piece, "base": base}


## A chest at `aim`, turned to face whoever set it down: on the highest of the ground and your
## floors under it that feet at `feet_y` reach (the ground when NAN).
static func _plan_chest(state: Dictionary, who: String, aim: Vector2, yaw: float, own_bench: Dictionary, feet_y: float) -> Dictionary:
	if not in_reach(state, who, aim, own_bench):
		return _no("far")
	var mine := 0
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) != "chest":
			continue
		if str(p.owner) == who:
			mine += 1
		if (p.at as Vector2).distance_to(aim) < CHEST_HALF.x * 2.0:
			return _no("taken")
	if mine >= MAX_CHESTS:
		return _no("chests")
	var ground := Terrain.height(aim.x, aim.y)
	var y := ground
	if not is_nan(feet_y):
		y = maxf(ground, MoveSolids.floor_at(Vector3(aim.x, feet_y, aim.y), feet_y))
	if y < Terrain.water_level() + DRY_ABOVE_WATER:
		return _no("water")
	var at := Vector3(aim.x, y + 0.05, aim.y)
	if MoveSolids.push_out(at, CHEST_HALF.x).distance_to(at) > 0.01:
		return _no("taken") # in a wall, a bench or another chest
	var piece := {"owner": who, "kind": "chest", "cell": Vector2i.ZERO, "side": 0, "y": y, "legs": 0.0,
		"at": aim, "rot": wrapf(yaw, -PI, PI), "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## Whether `who` may build at the flat point `at`: within BUILD_RANGE of their workbench, or on
## their own claimed land.
static func in_reach(state: Dictionary, who: String, at: Vector2, own_bench: Dictionary) -> bool:
	if not own_bench.is_empty() and at.distance_to(_flat((own_bench.pos as Vector3))) <= BUILD_RANGE:
		return true
	var mine := claim_of(state, who)
	return not mine.is_empty() and at.distance_to(mine.at as Vector2) <= claim_radius(state, mine)


## How many metres a claim has grown past CLAIM_RADIUS when its owner has `pieces` standing,
## the stone among them.
static func claim_grow(pieces: int) -> float:
	return minf(CLAIM_GROW_MAX, floorf(float(maxi(pieces - 1, 0)) / float(CLAIM_GROW_EVERY)))


## How far boundary stone `stone` of `state` claims: CLAIM_RADIUS and what its owner's building
## has grown it.
static func claim_radius(state: Dictionary, stone: Dictionary) -> float:
	return CLAIM_RADIUS + claim_grow(count_of(state, str(stone.owner)))


## The same for a stone in list or from_wire form: its "legs" is its growth.
static func claim_radius_in(stone: Dictionary) -> float:
	return CLAIM_RADIUS + clampf(float(stone.get("legs", 0.0)), 0.0, CLAIM_GROW_MAX)


## `owner`'s boundary stone, or {}.
static func claim_of(state: Dictionary, owner: String) -> Dictionary:
	var who := owner.to_lower()
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) == "claim" and str(p.owner) == who:
			return p
	return {}


## Whose claimed land the flat point `at` is on ("" for nobody's).
static func claim_owner_at(state: Dictionary, at: Vector2) -> String:
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) == "claim" and (p.at as Vector2).distance_to(at) <= claim_radius(state, p):
			return str(p.owner)
	return ""


## Whose claimed land the flat point `at` is on, from a `placed` list (the client's and the
## server's published list: [{kind, pos, owner}]); "" for nobody's. The client has no owners
## but its own ("mine"), so there it says "me" or "other".
static func claim_owner_in(list_form: Array, at: Vector2) -> String:
	for p in list_form:
		if str(p.kind) == "claim" and Vector2((p.pos as Vector3).x, (p.pos as Vector3).z).distance_to(at) <= claim_radius_in(p):
			if p.has("owner"):
				return str(p.owner)
			return "me" if bool(p.get("mine", false)) else "other"
	return ""


## What the client's ghost can tell from the whole list (from_wire form) that its own state
## (mine_state) can't: someone else's claimed land under `aim`, and for a boundary stone,
## someone else's stone or building too near. "" when nothing; the server still decides.
static func others_refusal(list_form: Array, kind: String, aim: Vector2) -> String:
	if claim_owner_in(list_form, aim) == "other":
		return "claimed"
	if kind != "claim":
		return ""
	for p in list_form:
		if bool(p.get("mine", false)):
			continue
		var d := Vector2((p.pos as Vector3).x, (p.pos as Vector3).z).distance_to(aim)
		if d <= CLAIM_RADIUS or (str(p.kind) == "claim" and d < CLAIM_GAP):
			return "claim_near"
	return ""


static func _plan_claim(state: Dictionary, who: String, aim: Vector2, yaw: float, own_bench: Dictionary, benches: Array) -> Dictionary:
	if aim.distance_to(_flat((own_bench.pos as Vector3))) > BUILD_RANGE:
		return _no("far")
	if not claim_of(state, who).is_empty():
		return _no("claims")
	if aim.distance_to(_flat(WorldGen.spawn_point())) < CLAIM_SPAWN:
		return _no("spawn")
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) == who:
			continue
		var at: Vector2 = p.at if is_free(str(p.kind)) else centre(base_of(state, str(p.owner)), p)
		if str(p.kind) == "claim" and at.distance_to(aim) < CLAIM_GAP:
			return _no("claim_near")
		if at.distance_to(aim) <= CLAIM_RADIUS:
			return _no("claim_near") # over someone else's building
	for b in benches: # someone else's workbench (yours is the one you build from)
		var mine_bench := str(b.get("owner", "")) == who or _flat(b.pos).distance_to(_flat(own_bench.pos as Vector3)) < 0.01
		if not mine_bench and aim.distance_to(_flat(b.pos)) <= CLAIM_RADIUS:
			return _no("claim_near")
	if WorldGen.is_kingdom() and WorldGen.road_distance(aim.x, aim.y) < WorldGen.ROAD_HALF_WIDTH + 1.0:
		return _no("road")
	for r in Ruins.all():
		if aim.distance_to(_flat(r.pos)) < float(r.radius) + 2.0:
			return _no("ruin")
	var y := Terrain.height(aim.x, aim.y)
	if y < Terrain.water_level() + DRY_ABOVE_WATER:
		return _no("water")
	var at3 := Vector3(aim.x, y + 0.05, aim.y)
	if MoveSolids.push_out(at3, CLAIM_HALF.x).distance_to(at3) > 0.01:
		return _no("taken")
	var piece := {"owner": who, "kind": "claim", "cell": Vector2i.ZERO, "side": 0, "y": y, "legs": 0.0,
		"at": aim, "rot": wrapf(yaw, -PI, PI), "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## A palisade aimed at `aim` facing `yaw`: across your view, or on from the nearest free end of
## one of yours within PALISADE_SNAP towards the aim. Only on your own claimed land.
static func _plan_palisade(state: Dictionary, who: String, aim: Vector2, yaw: float, kind: String = "palisade") -> Dictionary:
	var mine := claim_of(state, who)
	if mine.is_empty():
		return _no("no_claim")
	var rot := wrapf(yaw, -PI, PI)
	var at := aim
	var end := palisade_end_near(state, who, aim)
	if not is_nan(end.x):
		var dir := aim - end
		if dir.length() < 0.3:
			dir = Vector2(cos(rot), -sin(rot))
		dir = dir.normalized()
		at = end + dir * PALISADE_HALF.x
		rot = atan2(-dir.y, dir.x)
	if at.distance_to(mine.at as Vector2) > claim_radius(state, mine):
		return _no("far")
	if count_of(state, who) >= MAX_PIECES:
		return _no("full")
	var span := palisade_ground(at, rot)
	if span.is_empty():
		return _no("water")
	if float(span[1]) - float(span[0]) > PALISADE_SPREAD:
		return _no("steep")
	if WorldGen.is_kingdom() and WorldGen.road_distance(at.x, at.y) < WorldGen.ROAD_HALF_WIDTH + PALISADE_HALF.x:
		return _no("road")
	for r in Ruins.all():
		if at.distance_to(_flat(r.pos)) < float(r.radius) + PALISADE_HALF.x:
			return _no("ruin")
	if not ResourceNodes.near(Vector3(at.x, float(span[0]), at.y), PALISADE_HALF.x + 0.5).is_empty():
		return _no("node")
	var ax := Vector2(cos(rot), -sin(rot))
	for s in [-1.1, -0.55, 0.0, 0.55, 1.1]: # short of the ends, where the next run meets this one
		var q: Vector2 = at + ax * float(s)
		var ground := Terrain.height(q.x, q.y)
		var feet := Vector3(q.x, ground + 0.3, q.y)
		if MoveSolids.push_out(feet, PALISADE_HALF.y).distance_to(feet) > 0.01:
			return _no("taken") # in a wall, a stone, a bench or another run
		if MoveSolids.floor_at(Vector3(q.x, ground + 6.0, q.y), ground + 6.0) > ground + 0.05:
			return _no("taken") # under a foundation, a floor or a chest
	var piece := {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": float(span[0]),
		"legs": float(span[1]) - float(span[0]), "at": at, "rot": rot, "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## A brazier (or an alarm drum, `kind`) at `aim`: on the ground of your own land, clear of
## everything.
static func _plan_brazier(state: Dictionary, who: String, aim: Vector2, yaw: float, feet_y: float = NAN, kind: String = "brazier") -> Dictionary:
	var size := DRUM_HALF if kind == "drum" else BRAZIER_HALF
	var mine := claim_of(state, who)
	if mine.is_empty():
		return _no("no_claim")
	if aim.distance_to(mine.at as Vector2) > claim_radius(state, mine):
		return _no("far")
	if count_of(state, who) >= MAX_PIECES:
		return _no("full")
	var ax := Vector2(cos(yaw), -sin(yaw))
	var corners := [aim, aim + ax * size.x, aim - ax * size.x, aim + Vector2(-ax.y, ax.x) * size.y, aim - Vector2(-ax.y, ax.x) * size.y]
	var lo := INF
	var hi := -INF
	# On a foundation or floor your feet reach (a raised deck by the gate, a fire on the walk):
	# it stands on the boards, all of it on them.
	var deck := MoveSolids.floor_at(Vector3(aim.x, feet_y, aim.y), feet_y) if not is_nan(feet_y) else -INF
	if deck > Terrain.height(aim.x, aim.y) + BRAZIER_DECK_ABOVE:
		for q in corners:
			if absf(MoveSolids.floor_at(Vector3(q.x, deck + 0.3, q.y), deck + 0.3) - deck) > 0.05:
				return _no("steep") # half off the edge
		lo = deck
		hi = deck
	else:
		for q in corners:
			var h := Terrain.height(q.x, q.y)
			if h < Terrain.water_level() + DRY_ABOVE_WATER:
				return _no("water")
			lo = minf(lo, h)
			hi = maxf(hi, h)
		if hi - lo > 0.8:
			return _no("steep")
	if WorldGen.is_kingdom() and WorldGen.road_distance(aim.x, aim.y) < WorldGen.ROAD_HALF_WIDTH + 1.0:
		return _no("road")
	for r in Ruins.all():
		if aim.distance_to(_flat(r.pos)) < float(r.radius) + 1.0:
			return _no("ruin")
	if not ResourceNodes.near(Vector3(aim.x, lo, aim.y), size.x + 0.8).is_empty():
		return _no("node")
	var feet := Vector3(aim.x, lo + 0.3, aim.y)
	if MoveSolids.push_out(feet, size.x).distance_to(feet) > 0.01:
		return _no("taken")
	if MoveSolids.floor_at(Vector3(aim.x, hi + 6.0, aim.y), hi + 6.0) > hi + 0.05:
		return _no("taken")
	var piece := {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": lo, "legs": 0.0,
		"at": aim, "rot": wrapf(yaw, -PI, PI), "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## A bedroll at `aim`, lying along where you face: on the highest of the ground and your floors
## under it that feet at `feet_y` reach, where you may build. One each.
static func _plan_bedroll(state: Dictionary, who: String, aim: Vector2, yaw: float, own_bench: Dictionary, feet_y: float) -> Dictionary:
	if not in_reach(state, who, aim, own_bench):
		return _no("far")
	if not bedroll_of(state, who).is_empty():
		return _no("bedrolls")
	var ground := Terrain.height(aim.x, aim.y)
	var y := ground
	if not is_nan(feet_y):
		y = maxf(ground, MoveSolids.floor_at(Vector3(aim.x, feet_y, aim.y), feet_y))
	if y < Terrain.water_level() + DRY_ABOVE_WATER:
		return _no("water")
	var rot := wrapf(yaw + PI * 0.5, -PI, PI) # its length (local z) runs the way you face
	var ax := Vector2(cos(rot), -sin(rot))
	var along := Vector2(-ax.y, ax.x)
	for q in [aim, aim + along * (BEDROLL_HALF.y - 0.2), aim - along * (BEDROLL_HALF.y - 0.2)]:
		var feet := Vector3(q.x, y + 0.3, q.y)
		if MoveSolids.push_out(feet, BEDROLL_HALF.x * 0.8).distance_to(feet) > 0.01:
			return _no("taken")
	var piece := {"owner": who, "kind": "bedroll", "cell": Vector2i.ZERO, "side": 0, "y": y, "legs": 0.0,
		"at": aim, "rot": rot, "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## A spiked barricade at `aim`, across where you look: on your own land, the ground under it
## rising no more than PALISADE_SPREAD, clear of everything.
static func _plan_barricade(state: Dictionary, who: String, aim: Vector2, yaw: float, kind: String = "barricade") -> Dictionary:
	var mine := claim_of(state, who)
	if mine.is_empty():
		return _no("no_claim")
	if aim.distance_to(mine.at as Vector2) > claim_radius(state, mine):
		return _no("far")
	if count_of(state, who) >= MAX_PIECES:
		return _no("full")
	var half := PIT_HALF if kind == "pit" else BARRICADE_HALF
	var rot := wrapf(yaw, -PI, PI)
	if kind == "barricade": # on from the end of one of yours near the aim, as a palisade runs
		var end := barricade_end_near(state, who, aim)
		if not is_nan(end.x):
			var dir := aim - end
			if dir.length() < 0.3:
				dir = Vector2(cos(rot), -sin(rot))
			dir = dir.normalized()
			aim = end + dir * half.x
			rot = atan2(-dir.y, dir.x)
			if aim.distance_to(mine.at as Vector2) > claim_radius(state, mine):
				return _no("far")
	var ax := Vector2(cos(rot), -sin(rot))
	var lo := INF
	var hi := -INF
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q: Vector2 = aim + ax * (float(k) * half.x)
		var h := Terrain.height(q.x, q.y)
		if h < Terrain.water_level() + DRY_ABOVE_WATER:
			return _no("water")
		lo = minf(lo, h)
		hi = maxf(hi, h)
		var feet := Vector3(q.x, h + 0.3, q.y)
		if absf(float(k)) < 1.0 and MoveSolids.push_out(feet, half.y).distance_to(feet) > 0.01:
			return _no("taken")
		if MoveSolids.floor_at(Vector3(q.x, h + 6.0, q.y), h + 6.0) > h + 0.05:
			return _no("taken")
	if hi - lo > (PIT_SPREAD if kind == "pit" else PALISADE_SPREAD):
		return _no("steep")
	if WorldGen.is_kingdom() and WorldGen.road_distance(aim.x, aim.y) < WorldGen.ROAD_HALF_WIDTH + half.x:
		return _no("road")
	for r in Ruins.all():
		if aim.distance_to(_flat(r.pos)) < float(r.radius) + half.x:
			return _no("ruin")
	if not ResourceNodes.near(Vector3(aim.x, lo, aim.y), half.x + 0.5).is_empty():
		return _no("node")
	var flat := kind == "pit" # dug in, level with the ground about it
	var piece := {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": (lo + hi) * 0.5 if flat else lo, "legs": 0.0 if flat else hi - lo,
		"at": aim, "rot": rot, "items": {}}
	return {"ok": true, "reason": "", "piece": piece, "base": {}}


## A walker that bashes a spiked barricade tears itself on the stakes: SPIKE_DAMAGE off its
## hp (or `damage`). True if that put it down (it's taken out of the gloam like any other down).
static func spike(gloam: Dictionary, walker: int, now: float, damage: float = SPIKE_DAMAGE) -> bool:
	var w := Gloam.get_by_id(gloam, walker)
	if w.is_empty():
		return false
	w.hp = maxf(float(w.hp) - damage, 0.0)
	if float(w.hp) > 0.0:
		return false
	gloam.walkers.erase(w)
	gloam.downs = int(gloam.get("downs", 0)) + 1
	if not gloam.has("bodies"):
		gloam.bodies = []
	gloam.bodies.append({"pos": w.pos, "at": now})
	return true


## Whether ground spot `spot` is over a stake pit dug at `at`, turned `rot` (PIT_HALF each way).
static func over_pit(at: Vector2, rot: float, spot: Vector2) -> bool:
	var ax := Vector2(cos(rot), -sin(rot))
	var rel := spot - at
	return absf(rel.dot(ax)) <= PIT_HALF.x and absf(rel.dot(Vector2(-ax.y, ax.x))) <= PIT_HALF.y


## The stake pit in a list (`pieces`, list()'s shape) under world spot `at`, or {} (the client:
## a walker that went over there fell on the stakes).
static func pit_under(pieces: Array, at: Vector3) -> Dictionary:
	for p in pieces:
		if str(p.get("kind", "")) == "pit":
			var c: Vector3 = p.pos
			if over_pit(Vector2(c.x, c.z), float(p.turn), Vector2(at.x, at.z)) and absf(at.y - c.y) < 1.5:
				return p
	return {}


## The stake pits spring: each pit of `state` (not one whose owner is asleep) with no walker
## lying in it since `busy` (pit id -> when it is free again) takes the first walker on its feet
## whose feet are over it: it goes over (Gloam.stumble) and the stakes take PIT_DAMAGE.
## Returns [{pit, walker, down}] (down: the stakes killed it).
static func spring_pits(state: Dictionary, gloam: Dictionary, now: float, busy: Dictionary) -> Array:
	var out: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) != "pit" or now < float(busy.get(int(id), -INF)) or asleep(str(p.owner)):
			continue
		for w in gloam.walkers.duplicate():
			if not over_pit(p.at as Vector2, float(p.rot), Vector2(w.pos.x, w.pos.z)):
				continue
			if not Gloam.stumble(gloam, w, now, true):
				continue
			busy[int(id)] = now + Gloam.TRIP_SECONDS
			out.append({"pit": int(id), "walker": int(w.id), "down": spike(gloam, int(w.id), now, PIT_DAMAGE)})
			break
	return out


## Base threat (vision, "Base threat (size, noise, light, stored wealth)"; the plan's "threat and
## night rounds at your walls"): how much `owner`'s camp draws the dead. A point a standing
## piece, THREAT_LIGHT a lit brazier of theirs (`lit`: lit brazier ids), a point for every
## THREAT_WEALTH items in their chests, and a point for each hammer blow (building, mending,
## building up in stone) in the last THREAT_NOISE_SECONDS, up to THREAT_NOISE_CAP: hammer on
## your walls at dusk and the dead hear it.
const THREAT_LIGHT := 6
const THREAT_WEALTH := 10
const THREAT_NOISE_SECONDS := 120.0
const THREAT_NOISE_CAP := 10
## Recent hammer blows by owner (lower case) -> their times in seconds; the server fills it.
static var din := {}


## Note a hammer blow on `owner`'s camp at `now` seconds, dropping blows too old to count.
static func hammered(owner: String, now: float) -> void:
	var who := owner.to_lower()
	var kept: Array = []
	for t in din.get(who, []):
		if now - float(t) <= THREAT_NOISE_SECONDS:
			kept.append(t)
	kept.append(now)
	din[who] = kept


## How many threat points `owner`'s recent hammering is worth at `now` seconds.
static func din_points(owner: String, now: float) -> int:
	var n := 0
	for t in din.get(owner.to_lower(), []):
		if now - float(t) <= THREAT_NOISE_SECONDS and now >= float(t):
			n += 1
	return mini(n, THREAT_NOISE_CAP)
## The scores at which a wave sends one, two, three more Zombai at your walls.
const THREAT_STEPS := [12, 30, 60]


## The Tolling (vision, "the Tolling: triggered by threat, a bell the evening before, more
## rounds"; a first cut): at dusk, a camp scoring TOLLING_THREAT or more whose owner is home
## may hear a far bell (TOLLING_CHANCE). That night every wave sends twice its threat's
## Zombai and one more at those walls, all from the side the bell tolled from.
const TOLLING_THREAT := 30
const TOLLING_CHANCE := 0.35


## Whether a camp scoring `score` hears the bell tonight, for a roll in [0, 1).
static func tolls(score: int, roll: float) -> bool:
	return score >= TOLLING_THREAT and roll < TOLLING_CHANCE


## How many more Zombai a wave sends at a camp of threat tier `tier` on a Tolling night.
static func tolling_tier(tier: int) -> int:
	return tier * 2 + 1


static func threat(state: Dictionary, owner: String, lit: Array = [], now: float = -1.0) -> int:
	var who := owner.to_lower()
	var score := din_points(who, now) if now >= 0.0 else 0
	var stored := 0
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) != who:
			continue
		score += 1
		if str(p.kind) == "brazier" and lit.has(int(id)):
			score += THREAT_LIGHT
		for item in p.get("items", {}):
			stored += int(p.items[item])
	return score + stored / THREAT_WEALTH


## How many more Zombai a wave sends at a camp scoring `score` (THREAT_STEPS).
static func threat_tier(score: int) -> int:
	var n := 0
	for step in THREAT_STEPS:
		if score >= int(step):
			n += 1
	return n


## The highest ground under a barricade's rail at `at` facing `rot`.
static func barricade_top(at: Vector2, rot: float) -> float:
	var ax := Vector2(cos(rot), -sin(rot))
	var hi := -INF
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q: Vector2 = at + ax * (float(k) * BARRICADE_HALF.x)
		hi = maxf(hi, Terrain.height(q.x, q.y))
	return hi


## `owner`'s bedroll (state form), or {}.
static func bedroll_of(state: Dictionary, owner: String) -> Dictionary:
	var who := owner.to_lower()
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) == "bedroll" and str(p.owner) == who:
			return p
	return {}


## Where `owner` comes to when knocked down: on their bedroll (Vector3.INF for none).
static func bedroll_spot(state: Dictionary, owner: String) -> Vector3:
	var b := bedroll_of(state, owner)
	if b.is_empty():
		return Vector3.INF
	return Vector3((b.at as Vector2).x, float(b.y) + BEDROLL_H, (b.at as Vector2).y)


## Where a brazier's fire burns: the top of its basin.
static func brazier_fire(p: Dictionary) -> Vector3:
	return Vector3((p.at as Vector2).x, float(p.y) + BRAZIER_H, (p.at as Vector2).y)


## `owner`'s brazier nearest `pos` within BRAZIER_REACH of its middle, or {}.
static func brazier_near(state: Dictionary, owner: String, pos: Vector3) -> Dictionary:
	return _near(state, owner, pos, "brazier", BRAZIER_REACH)


## The lowest and highest ground along a palisade run centred at `at` turned `rot`: [lo, hi],
## or [] when any of it is under water.
static func palisade_ground(at: Vector2, rot: float) -> Array:
	var ax := Vector2(cos(rot), -sin(rot))
	var lo := INF
	var hi := -INF
	for s in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q: Vector2 = at + ax * (float(s) * PALISADE_HALF.x)
		var h := Terrain.height(q.x, q.y)
		if h < Terrain.water_level() + DRY_ABOVE_WATER:
			return []
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return [lo, hi]


## The two ends of palisade `p` (state form), on the flat.
static func palisade_ends(p: Dictionary) -> Array:
	var ax := Vector2(cos(float(p.rot)), -sin(float(p.rot))) * PALISADE_HALF.x
	return [(p.at as Vector2) - ax, (p.at as Vector2) + ax]


## The end of one of `who`'s palisades nearest `aim` within PALISADE_SNAP that no other run of
## theirs already carries on from; Vector2(NAN, NAN) for none.
static func palisade_end_near(state: Dictionary, who: String, aim: Vector2) -> Vector2:
	var ends: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) == who and is_run(str(p.kind)):
			ends.append_array(palisade_ends(p))
	var best := Vector2(NAN, NAN)
	var best_d := PALISADE_SNAP
	for e in ends:
		var shared := 0
		for o in ends:
			if (o as Vector2).distance_to(e) < 0.05:
				shared += 1
		if shared > 1:
			continue # two runs meet here already
		var d := (e as Vector2).distance_to(aim)
		if d <= best_d:
			best_d = d
			best = e
	return best


## Within this of the aim, a new barricade carries on from the free end of one of yours.
const BARRICADE_SNAP := 1.6


## The two ends of barricade `p` (flat points).
static func barricade_ends(p: Dictionary) -> Array:
	var rot := float(p.rot)
	var ax := Vector2(cos(rot), -sin(rot)) * BARRICADE_HALF.x
	return [(p.at as Vector2) + ax, (p.at as Vector2) - ax]


## The free end of one of `who`'s barricades nearest `aim` within BARRICADE_SNAP (an end two
## barricades already share is not free), or (NAN, NAN).
static func barricade_end_near(state: Dictionary, who: String, aim: Vector2) -> Vector2:
	var ends: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) == who and str(p.kind) == "barricade":
			ends.append_array(barricade_ends(p))
	var best := Vector2(NAN, NAN)
	var best_d := BARRICADE_SNAP
	for e in ends:
		if ends.filter(func(o): return (o as Vector2).distance_to(e) < 0.05).size() > 1:
			continue
		var d := (e as Vector2).distance_to(aim)
		if d <= best_d:
			best_d = d
			best = e
	return best


## Seconds between two beats of a drum by hand (E): a call home, not a din.
const DRUM_HAND_GAP := 4.0


## `owner`'s alarm drum nearest `pos` within BRAZIER_REACH of its middle, or {}.
static func drum_near(state: Dictionary, owner: String, pos: Vector3) -> Dictionary:
	return _near(state, owner, pos, "drum", BRAZIER_REACH)


## Beat drum `p` by hand at `now` (calling your friends home): it sounds for DRUM_RING unless
## it already is or was beaten by hand under DRUM_HAND_GAP ago. True if it sounds.
static func beat_drum(p: Dictionary, now: float) -> bool:
	if p.is_empty() or str(p.kind) != "drum" or bool(p.get("open", false)) or now < float(p.get("hand_at", -INF)) + DRUM_HAND_GAP:
		return false
	p.open = true
	p.ring_until = now + DRUM_RING
	p.hand_at = now
	return true


## The alarm drums a walker in `gloam` has blundered into the tripline of at `now`: each within
## DRUM_RANGE of a walker and quiet (DRUM_GAP since it last sounded) starts sounding ("open")
## for DRUM_RING. Drums whose time is up fall quiet. Returns [sounded, fell quiet] pieces.
static func beat_drums(state: Dictionary, gloam: Dictionary, now: float) -> Array:
	var sounded: Array = []
	var quiet: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) != "drum":
			continue
		if bool(p.get("open", false)):
			if now >= float(p.get("ring_until", 0.0)):
				p.open = false
				quiet.append(p)
			continue
		if now < float(p.get("quiet_until", -INF)):
			continue
		var at: Vector2 = p.at
		for w in gloam.get("walkers", []):
			var wp: Vector3 = w.pos
			if Vector2(wp.x, wp.z).distance_to(at) <= DRUM_RANGE:
				p.open = true
				p.ring_until = now + DRUM_RING
				p.quiet_until = now + DRUM_GAP
				sounded.append(p)
				break
	return [sounded, quiet]


## Sets down what `plan` said yes to. Returns the piece (with its id).
static func add(state: Dictionary, planned: Dictionary) -> Dictionary:
	var piece: Dictionary = planned.piece.duplicate()
	var who: String = piece.owner
	if not state.bases.has(who) and not (planned.base as Dictionary).is_empty():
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
	if is_free(kind):
		var span := palisade_ground(_flat(pos), turn) if is_run(kind) else []
		var rise := maxf(0.0, float(span[1]) - pos.y) if span.size() == 2 else 0.0
		if kind == "barricade":
			rise = maxf(0.0, barricade_top(_flat(pos), turn) - pos.y)
		return add(state, {"piece": {"owner": who, "kind": kind, "cell": Vector2i.ZERO, "side": 0, "y": pos.y, "legs": rise,
			"at": _flat(pos), "rot": wrapf(turn, -PI, PI), "items": {}}, "base": {}})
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


# ------------------------------------------------------------------ taking down, doors

## The middle of a piece, in the world: where taking it down aims at.
static func middle(state: Dictionary, p: Dictionary) -> Vector3:
	var c := centre(base_of(state, str(p.owner)), p)
	var y := float(p.y)
	match str(p.kind):
		"wall", "doorway":
			y += WALL_H * 0.5
		"door":
			y += DOOR_H * 0.5
		"chest":
			y += CHEST_H * 0.5
		"claim":
			y += CLAIM_H * 0.5
		"palisade", "gate":
			y += (float(p.legs) + PALISADE_H) * 0.5
		"brazier":
			y += BRAZIER_H * 0.5
		"drum":
			y += DRUM_H * 0.5
		"bedroll":
			y += BEDROLL_H * 0.5
		"barricade":
			y += BARRICADE_H * 0.5
		"pit":
			y += 0.05
	return Vector3(c.x, y, c.y)


## `owner`'s piece you look at standing at `from` facing `yaw`: the first one a line from
## your eye straight ahead (or a little up), then looking further up (as high as a
## foundation's legs lift a hut on a slope; never a foundation or a lid in these two passes) meets within TARGET_REACH (each of its solid boxes, a little
## wider; not a foundation, whose raised side on a slope stands in front of its own doorway),
## then the same at your knees (a chest, a foundation's edge), then over your head (a floor or
## roof above you). What E takes down in build mode. {} for none.
static func target(state: Dictionary, owner: String, from: Vector3, yaw: float) -> Dictionary:
	var who := owner.to_lower()
	var mine: Array = []
	for p in list(state):
		if str(p.owner) == who:
			mine.append(p)
	if mine.is_empty():
		return {}
	var dir := Vector2(sin(yaw), cos(yaw))
	for pass_heights in [[EYE, EYE + 0.6, EYE + 1.2], [EYE + 1.8, EYE + 2.4], [0.3], [WALL_H - 0.1]]:
		var eye: bool = float(pass_heights[0]) >= EYE
		var d := 0.0
		while d <= TARGET_REACH:
			var at := Vector2(from.x, from.z) + dir * d
			for h in pass_heights:
				var y := from.y + float(h)
				for p in mine:
					if eye and (str(p.kind) == "foundation" or is_lid(str(p.kind))):
						continue # a foundation's raised side on a slope (the knee pass finds it), a lid overhead (the last pass)
					for b in boxes(p):
						if _inside(b, at, y, 0.12):
							return state.pieces.get(int(p.id), {})
			d += 0.1
	return {}


static func _inside(b: Dictionary, at: Vector2, y: float, margin: float) -> bool:
	if y < float(b.y0) - margin or y > float(b.y1) + margin:
		return false
	var ax: Vector2 = b.ax
	var rel := at - (b.c as Vector2)
	var half: Vector2 = b.half
	return absf(rel.dot(ax)) <= half.x + margin and absf(rel.dot(Vector2(-ax.y, ax.x))) <= half.y + margin


## Whether taking piece `id` down leaves everything else of its owner's standing: walls on a
## foundation, doors in a doorway, lids held by a wall or by a held floor beside them.
static func can_remove(state: Dictionary, id: int) -> bool:
	if not state.pieces.has(id):
		return false
	var who := str(state.pieces[id].owner)
	var rest := {"pieces": {}, "bases": state.bases, "next_id": state.next_id}
	for pid in state.pieces:
		if pid != id and str(state.pieces[pid].owner) == who:
			rest.pieces[pid] = state.pieces[pid]
	return _unsupported(rest, who).is_empty()


## `who`'s pieces in `state` that nothing holds up any more (see can_remove).
static func _unsupported(state: Dictionary, who: String) -> Array:
	var out: Array = []
	var lids: Array = []
	for pid in state.pieces:
		var p: Dictionary = state.pieces[pid]
		if str(p.owner) != who:
			continue
		match str(p.kind):
			"wall", "doorway":
				if _on_foundation(state, who, p.duplicate()) != "":
					out.append(p)
			"door":
				if _in_doorway(state, who, p.duplicate()) != "":
					out.append(p)
			"floor", "roof":
				lids.append(p)
	# Lids: held straight by a wall, or through a chain of floors back to one.
	var held := {}
	for p in lids:
		for side in 4:
			if not _piece_at(state, who, key_of("wall", p.cell, side)).is_empty():
				held[p.id] = true
				break
	var grew := true
	while grew:
		grew = false
		for p in lids:
			if held.has(p.id):
				continue
			for n in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var lid := _piece_at(state, who, key_of("floor", p.cell + n, 0))
				if not lid.is_empty() and str(lid.kind) == "floor" and held.has(lid.id):
					held[p.id] = true
					grew = true
					break
	for p in lids:
		if not held.has(p.id):
			out.append(p)
	return out


# ------------------------------------------------------------------ bashing and mending (Building 5)

## A piece's hit points when whole (the plan's timber tier: 400; a door gives first; built up
## in stone, STONE_HP).
static func max_hp(kind: String, tier: int = 0) -> int:
	if tier >= 1:
		return STONE_HP
	if kind == "barricade":
		return BARRICADE_HP
	return DOOR_HP if kind == "door" or kind == "gate" else HP


## Piece `p`'s hit points when whole, at its tier.
static func full_hp(p: Dictionary) -> int:
	return max_hp(str(p.kind), int(p.get("tier", 0)))


## Piece `p`'s hit points now (whole when it never took a blow).
static func hp_of(p: Dictionary) -> float:
	return clampf(float(p.get("hp", full_hp(p))), 0.0, float(full_hp(p)))


## Piece `p`'s hit points as a share of whole, 0 to 1 (the wire's ninth value).
static func hp_share(p: Dictionary) -> float:
	return hp_of(p) / float(full_hp(p))


# ------------------------------------------------------------------ the stone tier (milestone 2)

## Whether piece `p` can be built up in stone: a timber foundation, wall, doorway, floor or roof.
static func can_upgrade(p: Dictionary) -> bool:
	return not p.is_empty() and STONE_COST.has(str(p.kind)) and int(p.get("tier", 0)) == 0


## What a blow from a walker of `walker_kind` (Gloam.KINDS) takes off piece `p` (list or state
## form): timber gives to everything; stone only to a brute; nothing while its owner is offline.
static func bash_damage(walker_kind: String, p: Dictionary) -> float:
	if p.is_empty() or asleep(str(p.get("owner", ""))):
		return 0.0 # nobody home: the walkers leave it be
	var brute := walker_kind == "brute"
	if int(p.get("tier", 0)) >= 1 and not brute:
		return 0.0
	return BRUTE_BASH if brute else BASH_DAMAGE


## The piece with id `id` in `placed`, or {}.
static func placed_piece(id: int) -> Dictionary:
	for p in placed:
		if int(p.id) == id:
			return p
	return {}


## Whether a walker beats on a piece of `kind` in its way: the grid pieces and a palisade; a
## chest or a boundary stone it walks round.
static func bashable(kind: String) -> bool:
	return is_kind(kind) and (not is_free(kind) or is_run(kind) or kind == "barricade")


## The piece in `placed` (list form) right in front of a body at `from` (feet) heading `dir`
## (flat, unit): what a walker that can't get on beats on. Its id, or -1.
static func blocking(from: Vector3, dir: Vector2, radius: float) -> int:
	if placed.is_empty() or dir == Vector2.ZERO:
		return -1
	var d := dir.normalized()
	for p in placed:
		if not bashable(str(p.kind)) or _far(p, Vector2(from.x, from.z), radius + BASH_REACH):
			continue
		var bs := boxes(p)
		var r := 0.0
		while r <= radius + BASH_REACH:
			var at := Vector2(from.x, from.z) + d * r
			for h in [0.5, 1.2]:
				for b in bs:
					if _inside(b, at, from.y + float(h), 0.0):
						return int(p.id)
			r += 0.05
	return -1


## The first piece in `placed` that stands between a walker at `from` (feet) and someone at
## `to`: its blow can't reach through a wall, so it beats on that instead. Its id, or -1.
static func between(from: Vector3, to: Vector3) -> int:
	if placed.is_empty():
		return -1
	var a := Vector2(from.x, from.z)
	var line := Vector2(to.x, to.z) - a
	var steps := maxi(1, ceili(line.length() / 0.15))
	for p in placed:
		if not bashable(str(p.kind)) or _far(p, a + line * 0.5, line.length() * 0.5):
			continue
		var bs := boxes(p)
		for i in range(1, steps):
			var at := a + line * (float(i) / steps)
			for h in [0.5, 1.2]:
				for b in bs:
					if _inside(b, at, from.y + float(h), 0.0):
						return int(p.id)
	return -1


## Whether piece `p` (list form) is too far from the flat point `at` for anything within
## `reach` of it to touch: a quick skip before the box tests.
static func _far(p: Dictionary, at: Vector2, reach: float) -> bool:
	var pos: Vector3 = p.pos
	return Vector2(pos.x, pos.z).distance_to(at) > CELL * 0.75 + reach


## Takes `amount` hit points off piece `id`. When it reaches nothing it breaks: it goes, and so
## does everything of its owner's it held up (a wall's door, the roof on it). Returns
## {hp, broken: bool, gone: [pieces taken out, the broken one first]}; {} for no such piece.
static func damage(state: Dictionary, id: int, amount: float) -> Dictionary:
	if not state.pieces.has(id):
		return {}
	var p: Dictionary = state.pieces[id]
	p.hp = maxf(0.0, hp_of(p) - maxf(0.0, amount))
	if float(p.hp) > 0.0:
		return {"hp": float(p.hp), "broken": false, "gone": []}
	var who := str(p.owner)
	var gone: Array = [p]
	state.pieces.erase(id)
	var fell := _unsupported(state, who)
	while not fell.is_empty():
		for f in fell:
			state.pieces.erase(int(f.id))
			gone.append(f)
		fell = _unsupported(state, who)
	if count_of(state, who) == 0:
		state.bases.erase(who)
	return {"hp": 0.0, "broken": true, "gone": gone}


## The pieces that stand on boards rather than in the ground: when the floor under one goes,
## it drops to whatever is under it now (`settle_loose`).
const LOOSE := ["chest", "bedroll", "brazier", "drum"]


## Drop every LOOSE piece near `near` (flat points; [] for all) to what is under it now, the
## highest of the ground and the tops of standing pieces (BuildPieces.placed, published first).
## Nothing in it is lost: a chest keeps its stack. Returns the pieces that dropped.
static func settle_loose(state: Dictionary, near: Array = []) -> Array:
	var out: Array = []
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.kind) not in LOOSE:
			continue
		var at: Vector2 = p.at
		if not near.is_empty() and not near.any(func(q): return at.distance_to(q as Vector2) <= CELL * 1.5):
			continue
		var y := float(p.y)
		# Its own top is above `y`, so only what is under it counts (STEP_UP is floor_at's give).
		var under := maxf(Terrain.height(at.x, at.y), MoveSolids.floor_at(Vector3(at.x, y, at.y), y + 0.02 - MoveSolids.STEP_UP))
		if under < y - 0.05:
			p.y = under
			out.append(p)
	return out


## What mending a piece of `kind` costs: half of building it (in stone, of building it up), each
## item rounded up.
static func repair_cost(kind: String, tier: int = 0) -> Dictionary:
	var out := {}
	var need: Dictionary = STONE_COST.get(kind, {}) if tier >= 1 else COST.get(kind, {})
	for item in need:
		out[item] = (int(need[item]) + 1) >> 1
	return out


## Whether piece `p` has taken a blow worth mending.
static func needs_mending(p: Dictionary) -> bool:
	return not p.is_empty() and hp_of(p) < float(full_hp(p))


## What taking `kind` down gives back: all of COST within REFUND_FULL_SECONDS of building it
## (`age` seconds ago), half of each (rounded down) after. A piece from before a restart has
## no age (INF): half.
static func refund(kind: String, age: float, tier: int = 0) -> Dictionary:
	var out := {}
	var need: Dictionary = COST.get(kind, {})
	for item in need:
		var n := int(need[item]) if age <= REFUND_FULL_SECONDS else int(need[item]) >> 1
		if n > 0:
			out[item] = n
	if tier >= 1: # and half the stone it was built up with
		var stone: Dictionary = STONE_COST.get(kind, {})
		for item in stone:
			var n := int(stone[item]) >> 1
			if n > 0:
				out[item] = int(out.get(item, 0)) + n
	return out


## Takes piece `id` out of the state (the caller checked can_remove). A base with no pieces
## left is forgotten, so the next first foundation sets a new grid.
static func remove(state: Dictionary, id: int) -> Dictionary:
	var p: Dictionary = state.pieces.get(id, {})
	state.pieces.erase(id)
	if not p.is_empty() and count_of(state, str(p.owner)) == 0:
		state.bases.erase(str(p.owner))
	return p


## `owner`'s door nearest `pos` within DOOR_REACH of its middle, or {}.
static func door_near(state: Dictionary, owner: String, pos: Vector3) -> Dictionary:
	var d := _near(state, owner, pos, "door", DOOR_REACH)
	var g := _near(state, owner, pos, "gate", DOOR_REACH)
	if g.is_empty():
		return d
	if d.is_empty():
		return g
	var md := middle(state, d)
	var mg := middle(state, g)
	return d if Vector2(md.x, md.z).distance_to(_flat(pos)) <= Vector2(mg.x, mg.z).distance_to(_flat(pos)) else g


## `owner`'s chest nearest `pos` within CHEST_REACH of its middle with no wall between
## (ReachSight: never opened through your hut's wall from outside), or {}.
static func chest_near(state: Dictionary, owner: String, pos: Vector3) -> Dictionary:
	return _near(state, owner, pos, "chest", CHEST_REACH, true)


## How many stacks `items` fill (PackGrid.stack_size each).
static func chest_slots(items: Dictionary) -> int:
	var n := 0
	for item in items:
		var q := int(items[item])
		if q > 0:
			n += ceili(float(q) / float(PackGrid.stack_size(str(item))))
	return n


## How many more of `item` fit in a chest holding `items`.
static func chest_room(items: Dictionary, item: String) -> int:
	var stack := PackGrid.stack_size(item)
	var have := int(items.get(item, 0))
	var others := chest_slots(items) - (ceili(float(have) / float(stack)) if have > 0 else 0)
	return maxi(0, (CHEST_SLOTS - others) * stack - have)


## Whether `item` may go in a chest: not tools or weapons (they keep their wear on you).
static func chest_takes(item: String) -> bool:
	return Inventory.is_item(item) and not Inventory.ONE_ONLY.has(item) and not Wear.wears(item)


## A chest's items as the store keeps them (JSON text), and back.
static func items_to_save(items: Dictionary) -> String:
	return JSON.stringify(Inventory.to_wire(items))


static func items_from_save(text: String) -> Dictionary:
	var json := JSON.new()
	if text == "" or json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var parsed: Dictionary = json.data
	var out := {}
	for item in parsed:
		var q := int(parsed[item]) if (parsed[item] is float or parsed[item] is int) else 0
		if q > 0 and Inventory.is_item(str(item)):
			out[str(item)] = q
	return out


static func _near(state: Dictionary, owner: String, pos: Vector3, kind: String, reach: float, sight: bool = false) -> Dictionary:
	var who := owner.to_lower()
	var best := {}
	var best_d := reach
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		if str(p.owner) != who or str(p.kind) != kind:
			continue
		var m := middle(state, p)
		var d := Vector2(m.x, m.z).distance_to(Vector2(pos.x, pos.z))
		if d < best_d and absf(pos.y - float(p.y)) < NEAR_RISE and (not sight or ReachSight.clear(pos, m)):
			best_d = d
			best = p
	return best


## The piece's centre on the flat.
static func centre(base: Dictionary, piece: Dictionary) -> Vector2:
	if is_free(str(piece.kind)):
		return piece.at
	var c := cell_centre(base, piece.cell)
	if is_edge(str(piece.kind)):
		var ax := axes(float(base.turn))
		c += (ax[0] if int(piece.side) == 0 else ax[1]) * (CELL * 0.5)
	return c


## The way the piece faces, as a yaw (a wall runs along its edge; a roof falls towards `side`).
static func turn_of(base: Dictionary, piece: Dictionary) -> float:
	if is_free(str(piece.kind)):
		return float(piece.rot)
	var t := float(base.turn)
	match str(piece.kind):
		"wall", "doorway", "door":
			return t + (PI * 0.5 if int(piece.side) == 0 else 0.0)
		"roof":
			return t + [PI * 0.5, 0.0, -PI * 0.5, PI][int(piece.side) % 4]
	return t


## Where every piece stands, for the wire and the solids: [{id, kind, pos, turn, legs, owner,
## open, hp}], hp the share of whole (hp_share).
static func list(state: Dictionary) -> Array:
	var out: Array = []
	var counts := {} # owner -> pieces standing, for a boundary stone's growth
	for id in state.pieces:
		var o := str(state.pieces[id].owner)
		counts[o] = int(counts.get(o, 0)) + 1
	for id in state.pieces:
		var p: Dictionary = state.pieces[id]
		var base := base_of(state, str(p.owner))
		var c := centre(base, p)
		var legs := claim_grow(int(counts.get(str(p.owner), 0))) if str(p.kind) == "claim" else float(p.legs)
		out.append({"id": int(p.id), "kind": str(p.kind), "pos": Vector3(c.x, float(p.y), c.y), "turn": turn_of(base, p),
			"legs": legs, "owner": str(p.owner), "open": bool(p.get("open", false)), "hp": hp_share(p),
			"tier": int(p.get("tier", 0))})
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
## mine (1 or 0), hp, tier] per piece (WIRE_STRIDE values), by id. `mine` lets the client's build
## ghost snap to its own grid. A door has no legs: that value is 1 when it stands open. `hp` is
## the share of whole, 0 to 1 (Building 5, protocol v26): the breaking look and mending.
static func to_wire(state: Dictionary, viewer: String = "") -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var who := viewer.to_lower()
	for p in list(state):
		var pos: Vector3 = p.pos
		var legs := (1.0 if bool(p.open) else 0.0) if str(p.kind) == "door" else float(p.legs)
		if str(p.kind) in ["gate", "drum"] and bool(p.open):
			legs += GATE_OPEN # a drum's "open": it is sounding
		out.append_array([float(p.id), float(KINDS.find(p.kind)), pos.x, pos.y, pos.z, float(p.turn), legs,
			1.0 if who != "" and str(p.owner) == who else 0.0, float(p.hp), float(p.tier)])
	return out


## s2c_pieces' payload back to [{id, kind, pos, turn, legs, mine, open, hp}]; unknown kinds are
## skipped.
static func from_wire(data: PackedFloat32Array) -> Array:
	var out: Array = []
	for i in range(0, data.size() - (WIRE_STRIDE - 1), WIRE_STRIDE):
		var k := int(data[i + 1])
		if k < 0 or k >= KINDS.size():
			continue
		var door: bool = KINDS[k] == "door"
		var gate_open: bool = KINDS[k] in ["gate", "drum"] and data[i + 6] >= GATE_OPEN * 0.5
		out.append({"id": int(data[i]), "kind": KINDS[k], "pos": Vector3(data[i + 2], data[i + 3], data[i + 4]),
			"turn": data[i + 5], "legs": 0.0 if door else data[i + 6] - (GATE_OPEN if gate_open else 0.0), "mine": data[i + 7] > 0.5,
			"open": (door and data[i + 6] > 0.5) or gate_open, "hp": clampf(data[i + 8], 0.0, 1.0), "tier": clampi(int(data[i + 9]), 0, 1)})
	return out


## The viewer's own pieces from a from_wire list, as a state owned by "me": what the client's
## build ghost plans against (the server plans against the real one).
static func mine_state(pieces: Array) -> Dictionary:
	var st := new_state()
	for p in pieces:
		if bool(p.get("mine", false)) and str(p.kind) == "foundation":
			var f := restore(st, "me", str(p.kind), p.pos, float(p.turn), float(p.legs))
			if not f.is_empty():
				f.tier = int(p.get("tier", 0))
				f.hp = float(p.get("hp", 1.0)) * full_hp(f)
	for p in pieces:
		if bool(p.get("mine", false)) and str(p.kind) != "foundation":
			var back := restore(st, "me", str(p.kind), p.pos, float(p.turn), float(p.legs))
			if not back.is_empty() and bool(p.get("open", false)):
				back.open = true
			if not back.is_empty():
				back.tier = int(p.get("tier", 0))
				back.hp = float(p.get("hp", 1.0)) * full_hp(back)
	return st


## Where `state`'s lit braziers ward (`lit`: the ids of braziers whose fire burns): the stone
## of each owner whose own claim a lit brazier of theirs stands on.
static func ward_centres(state: Dictionary, lit: Array) -> Array:
	var out: Array = []
	for id in lit:
		var b: Dictionary = state.pieces.get(int(id), {})
		if b.is_empty() or str(b.kind) != "brazier":
			continue
		var c := claim_of(state, str(b.owner))
		if c.is_empty() or (b.at as Vector2).distance_to(c.at as Vector2) > claim_radius(state, c):
			continue
		var w := Vector3((c.at as Vector2).x, (c.at as Vector2).y, claim_radius(state, c))
		if not out.has(w):
			out.append(w)
	return out


## Whether (x, z) lies inside a warded claim (`wards`).
static func warded(x: float, z: float) -> bool:
	for c in wards:
		if c is Vector3: # (x, z, the claim's radius), from ward_centres
			if Vector2(x, z).distance_to(Vector2(c.x, c.y)) <= c.z:
				return true
		elif Vector2(x, z).distance_to(c as Vector2) <= CLAIM_RADIUS:
			return true
	return false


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
		"chest":
			return [_box(c, ax, CHEST_HALF, y, y + CHEST_H, true)]
		"claim":
			return [_box(c, ax, CLAIM_HALF, y, y + CLAIM_H, false)]
		"palisade":
			return [_box(c, ax, PALISADE_HALF, y - 0.3, y + float(p.legs) + PALISADE_H, false)]
		"brazier":
			return [_box(c, ax, BRAZIER_HALF, y - 0.2, y + BRAZIER_H, true)]
		"drum":
			return [_box(c, ax, DRUM_HALF, y - 0.2, y + DRUM_H, false)]
		"bedroll":
			return [_box(c, ax, BEDROLL_HALF, y, y + BEDROLL_H, true)]
		"barricade":
			return [_box(c, ax, Vector2(BARRICADE_HALF.x, BARRICADE_HALF.y * 0.6), y - 0.2, y + float(p.legs) + BARRICADE_H, false)]
		"pit":
			return [_box(c, ax, PIT_HALF, y - 0.1, y + 0.05, true)] # you walk across its rim
		"gate":
			var top := y + float(p.legs) + PALISADE_H
			var side := (PALISADE_HALF.x * 2.0 - GATE_W) * 0.5
			var off := (GATE_W + side) * 0.5
			var out := [
				_box(c - ax * off, ax, Vector2(side * 0.5, PALISADE_HALF.y), y - 0.3, top, false),
				_box(c + ax * off, ax, Vector2(side * 0.5, PALISADE_HALF.y), y - 0.3, top, false),
			]
			if not bool(p.get("open", false)):
				out.append(_box(c, ax, Vector2(GATE_W * 0.5, DOOR_T), y - 0.3, top - 0.15, false))
			else: # swung in round its hinge (the -x side), lying along the run's normal
				var n := Vector2(-ax.y, ax.x)
				var hinge := c - ax * (GATE_W * 0.5)
				out.append(_box(hinge + n * (GATE_W * 0.5), n, Vector2(GATE_W * 0.5, DOOR_T), y - 0.3, top - 0.15, false))
			return out
		"door":
			if not bool(p.get("open", false)):
				return [_box(c, ax, Vector2(DOOR_W * 0.5, DOOR_T * 0.5), y, y + DOOR_H, false)]
			# Open, it swings in round its hinge (the frame's -x side) and lies along the wall's normal.
			var n := Vector2(-ax.y, ax.x)
			var hinge := c - ax * (DOOR_W * 0.5)
			return [_box(hinge + n * (DOOR_W * 0.5), n, Vector2(DOOR_W * 0.5, DOOR_T * 0.5), y, y + DOOR_H, false)]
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


static func _in_doorway(state: Dictionary, who: String, piece: Dictionary) -> String:
	var d := _piece_at(state, who, key_of("doorway", piece.cell, piece.side))
	if d.is_empty() or str(d.kind) != "doorway":
		return "no_doorway"
	piece.y = float(d.y)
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
