class_name Benches
## Workbenches players build and set down (Basics 2, gameplay backlog "a workbench you build
## on the island"). On an island you wash up on a random beach, but the one built-in bench
## stands at the world's spawn point, so the stone tier could be a kilometre's walk away. Now
## a workbench is a hand recipe (Crafting "workbench"): carry it to where you want your camp
## and set it down with B, the way a campfire goes down (Campfires). Every placed bench works
## exactly like the spawn one for everybody (Crafting.near_bench).
##
## The rules only, as pure functions over a small Dictionary, so they are unit tested without
## a server. The server keeps one state for the world (Server.benches), sends it to everyone
## as s2c_benches (protocol v15, to_wire) and saves each bench on its owner's character
## (characters.bench, migration 0009; to_save/from_save), so a restart or an update never
## takes your bench away: it is back in the world as soon as you log in again (restore).
##
## One bench per player for now: setting a new one down takes your old one away (the new one
## is where your camp is). A refused placement costs nothing. A wipe clears it with the pack.
##
## A state is {benches: {owner: bench}, next_id}. A bench is {id, pos: Vector3, rot: yaw of
## its long side's face (Workbench.parts' "rot"), owner: lower-case character name}.
##
## `placed` is the list the running side last knew (the server's state, or the client's last
## s2c_benches), as [{id, pos, rot}]. Crafting.near_bench and Campfires read it, so the
## one shared rule for "at a workbench" holds on both sides without passing state around.

## The item a recipe makes and B sets down. Permanent like every item id.
const ITEM := "workbench"
## Metres in front of you the bench's centre goes (it is 1.8 m long and reaches
## Workbench.FOOTPRINT from its centre, so you are never standing inside it).
const PLACE_DISTANCE := 2.4
## No two benches' centres closer than this, metres (the spawn bench counts too).
const MIN_SPACING := 5.0
## Kept clear: metres from any resource node's centre and from any lit campfire.
const NODE_CLEARANCE := 2.5
const FIRE_CLEARANCE := 3.0
## Keep a bench this far inside the world's border, metres.
const EDGE_MARGIN := 4.0
## Ground under the bench must stand this far above the water, metres.
const DRY_ABOVE_WATER := 0.3
## The most benches standing in one world (one per player, so this is never reached on a
## server of 100; it only keeps a broken client from filling the wire).
const MAX_BENCHES := 128

const REFUSALS := {
	"no_item": "You have no workbench to set down. Make one in your hands from 4 ash wood, 4 pine wood and 2 stone.",
	"water": "The ground here is too wet for a workbench.",
	"edge": "Too close to the edge of the world for a workbench.",
	"crowded": "There is a workbench right here already. Use that one, or step further away.",
	"node": "Not on top of something you could gather. Step aside a little.",
	"fire": "Not on top of a campfire. Step aside a little.",
	"world_full": "There are too many workbenches in the world.",
	"down": "You can't set a workbench down right now.",
}

static var placed: Array = []


static func new_state() -> Dictionary:
	return {"benches": {}, "next_id": 1}


static func refusal_text(reason: String) -> String:
	return str(REFUSALS.get(reason, Campfires.refusal_text("unknown")))


## Where the bench's centre goes for someone at `pos` facing `yaw` (on the ground).
## Forward is (sin yaw, cos yaw), as for campfires.
static func spot_in_front(pos: Vector3, yaw: float) -> Vector3:
	var x := pos.x + sin(yaw) * PLACE_DISTANCE
	var z := pos.z + cos(yaw) * PLACE_DISTANCE
	return Vector3(x, Terrain.height(x, z), z)


## The bench turns its working side (Workbench local +Z) back to whoever set it down.
static func rot_for(yaw: float) -> float:
	return wrapf(yaw + PI, -PI, PI)


## Why a bench can't go at `at` for `owner`, or "" when it can. `fires` are lit campfire
## positions (Campfires.positions). Your own bench doesn't crowd you: it is the one that moves.
static func check_spot(state: Dictionary, owner: String, at: Vector3, fires: Array = []) -> String:
	var lim := WorldGen.half_size() - EDGE_MARGIN
	if absf(at.x) > lim or absf(at.z) > lim:
		return "edge"
	if Terrain.height(at.x, at.z) < Terrain.water_level() + DRY_ABOVE_WATER:
		return "water"
	var who := owner.to_lower()
	var benches: Dictionary = state.benches
	if benches.size() >= MAX_BENCHES and not benches.has(who):
		return "world_full"
	if Crafting.workbench_xz().distance_to(_flat(at)) < MIN_SPACING:
		return "crowded"
	for o in benches:
		if o != who and _flat(benches[o].pos).distance_to(_flat(at)) < MIN_SPACING:
			return "crowded"
	for f in fires:
		if _flat(f).distance_to(_flat(at)) < FIRE_CLEARANCE:
			return "fire"
	if not ResourceNodes.near(at, NODE_CLEARANCE).is_empty():
		return "node"
	return ""


## Sets a bench down for `owner` in front of `pos`/`yaw` if the spot is good. Returns
## {ok, reason, bench, moved}: `moved` is true when it took the owner's old bench away.
## A refusal changes nothing.
static func place(state: Dictionary, owner: String, pos: Vector3, yaw: float, fires: Array = []) -> Dictionary:
	var at := spot_in_front(pos, yaw)
	var why := check_spot(state, owner, at, fires)
	if why != "":
		return {"ok": false, "reason": why, "bench": {}, "moved": false}
	var who := owner.to_lower()
	var moved: bool = state.benches.has(who)
	var bench := _add(state, who, at, rot_for(yaw))
	return {"ok": true, "reason": "", "bench": bench, "moved": moved}


## Puts `owner`'s saved bench (from_save of characters.bench) back in the world at login.
## Only the ground rules are checked again (the world may have changed under it since);
## an owner whose bench already stands keeps that one. Returns the bench, or {} if none.
static func restore(state: Dictionary, owner: String, saved: String) -> Dictionary:
	var b := from_save(saved)
	if b.is_empty():
		return state.benches.get(owner.to_lower(), {})
	return restore_at(state, owner, b.pos, float(b.rot))


## Puts `owner`'s bench back at `at` turned `rot` (a world_structures row at server start, or
## restore's saved text), under the same ground rules as restore. Returns the bench, or {}.
static func restore_at(state: Dictionary, owner: String, at: Vector3, rot: float) -> Dictionary:
	var who := owner.to_lower()
	if state.benches.has(who):
		return state.benches[who]
	if state.benches.size() >= MAX_BENCHES or not at.is_finite() or not is_finite(rot):
		return {}
	var lim := WorldGen.half_size() - EDGE_MARGIN
	if absf(at.x) > lim or absf(at.z) > lim or Terrain.height(at.x, at.z) < Terrain.water_level() + DRY_ABOVE_WATER:
		return {}
	at.y = Terrain.height(at.x, at.z)
	return _add(state, who, at, rot)


static func _add(state: Dictionary, who: String, at: Vector3, rot: float) -> Dictionary:
	var id := int(state.next_id)
	state.next_id = id + 1
	var bench := {"id": id, "pos": at, "rot": rot, "owner": who}
	state.benches[who] = bench
	return bench


static func count(state: Dictionary) -> int:
	return state.benches.size()


static func owned_by(state: Dictionary, owner: String) -> Dictionary:
	return state.benches.get(owner.to_lower(), {})


## What characters.bench holds for a bench: "x,y,z,rot" ("" for none).
static func to_save(bench: Dictionary) -> String:
	if bench.is_empty():
		return ""
	var p: Vector3 = bench.pos
	return "%.3f,%.3f,%.3f,%.4f" % [p.x, p.y, p.z, float(bench.rot)]


## A saved bench back to {pos, rot}; {} for none or anything that doesn't read.
static func from_save(text: String) -> Dictionary:
	var parts := text.strip_edges().split(",")
	if parts.size() != 4:
		return {}
	var v: Array = []
	for s in parts:
		if not s.is_valid_float():
			return {}
		var f := s.to_float()
		if not is_finite(f):
			return {}
		v.append(f)
	return {"pos": Vector3(v[0], v[1], v[2]), "rot": float(v[3])}


## The placed benches as [{id, pos, rot}], by id.
static func list(state: Dictionary) -> Array:
	var out: Array = []
	for o in state.benches:
		var b: Dictionary = state.benches[o]
		out.append({"id": int(b.id), "pos": b.pos, "rot": float(b.rot)})
	out.sort_custom(func(a, b): return a.id < b.id)
	return out


## s2c_benches' payload: [id, x, y, z, rot] per bench, by id.
static func to_wire(state: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for b in list(state):
		out.append_array([float(b.id), b.pos.x, b.pos.y, b.pos.z, b.rot])
	return out


## s2c_benches' payload back to [{id, pos, rot}].
static func from_wire(data: PackedFloat32Array) -> Array:
	var out: Array = []
	for i in range(0, data.size() - 4, 5):
		out.append({"id": int(data[i]), "pos": Vector3(data[i + 1], data[i + 2], data[i + 3]), "rot": data[i + 4]})
	return out


## Makes `benches` ([{id, pos, rot}]) the list Crafting.near_bench and Campfires read.
static func publish(benches: Array) -> void:
	placed = benches.duplicate()


## The placed bench nearest `pos` within `radius` (flat), or {}.
static func nearest(pos: Vector3, radius: float, benches: Array = placed) -> Dictionary:
	var best := {}
	var best_d := radius
	for b in benches:
		var d := _flat(b.pos).distance_to(_flat(pos))
		if d <= best_d:
			best = b
			best_d = d
	return best


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
