class_name GroundDrops
## Dropping puts the stack on the ground (follow-up from #250; protocol v22). Before this a
## stack dragged out of the pack was simply gone, so a full pack meant throwing a log away
## forever to make room for a spear. Now the stack lands at your feet as a small tied bundle that
## anyone can pick up with E for a few minutes: a full pack is a choice, not a loss, and a friend
## can hand you something by dropping it.
##
## The rules, all here so they are unit tested:
## - A drop lies LIFETIME seconds, then it is gone (the world doesn't fill up with litter).
## - At most MAX_DROPS lie in the world at once; a new one past that takes the oldest's place.
## - Anyone standing within REACH picks the nearest one up with c2s_place("pickup"): what their
##   pack has room for comes into it at once (no bar: it is your own bundle at your feet), the
##   rest stays on the ground. A tool or weapon you already carry one of stays down.
## - A worn tool or weapon keeps its wear on the ground (`used`, Wear), so dropping a cracked
##   spear and picking it up never mends it.
## - Drops live in the server's memory only. A restart or a wipe clears them, like a fire going
##   out: what you meant to keep belongs in your pack.
##
## Pure and deterministic: the server owns a state Dictionary and the client reads the wire form.

## Seconds a drop lies on the ground before it is gone.
const LIFETIME := 300.0
## Drops lying in the whole world at once; the oldest goes first past this.
const MAX_DROPS := 64
## How close (m, flat) you stand to pick one up: a step, like a ruin crate (Loot.REACH).
const REACH := 2.0
## How far in front of your feet a dropped stack lands (m).
const AHEAD := 0.7
## Floats per drop on the wire: id, x, y, z, item index (Inventory.ITEM_ORDER), count.
const WIRE_STRIDE := 6

const TEXTS := {
	"none": "Nothing here to pick up.",
	"full": "Your pack has no room for that.",
	"have": "You already carry one.",
	"dead": "",
}


static func new_state() -> Dictionary:
	return {"next_id": 1, "drops": {}}


## Where a stack dropped by someone standing at `pos` facing `yaw` lands (along (sin yaw,
## cos yaw), as c2s_input's facing), on the ground `height` (Callable(x, z) -> float) says,
## never below their feet's height minus a little (a ruin floor above the land keeps it).
static func spot_ahead(pos: Vector3, yaw: float, height: Callable) -> Vector3:
	var x := pos.x + sin(yaw) * AHEAD
	var z := pos.z + cos(yaw) * AHEAD
	var y := float(height.call(x, z))
	if not is_finite(y) or absf(y - pos.y) > 0.6:
		y = pos.y # a ledge or a floor: lay it at your feet's height
	return Vector3(x, y, z)


## Lays `n` of `item` on the ground at `pos` at time `now`, with `used` uses of wear (Wear) for a
## tool or weapon. Returns the new drop's id, or -1 when there was nothing to drop.
static func add(state: Dictionary, item: String, n: int, pos: Vector3, now: float, used: int = 0) -> int:
	if n <= 0 or not Inventory.is_item(item):
		return -1
	var drops: Dictionary = state.drops
	while drops.size() >= MAX_DROPS:
		drops.erase(oldest_id(state))
	var id := int(state.next_id)
	state.next_id = id + 1
	drops[id] = {"id": id, "item": item, "n": mini(n, Inventory.MAX_STACK), "pos": pos,
		"until": now + LIFETIME, "used": maxi(used, 0)}
	return id


## The id of the drop that goes soonest (-1 for none).
static func oldest_id(state: Dictionary) -> int:
	var best := -1
	var best_until := INF
	for id in state.drops:
		var u := float(state.drops[id].until)
		if u < best_until or (u == best_until and int(id) < best):
			best_until = u
			best = int(id)
	return best


## Removes every drop whose time is up. Returns whether any went.
static func expire(state: Dictionary, now: float) -> bool:
	var gone: Array = []
	for id in state.drops:
		if now >= float(state.drops[id].until):
			gone.append(id)
	for id in gone:
		state.drops.erase(id)
	return not gone.is_empty()


static func count(state: Dictionary) -> int:
	return (state.drops as Dictionary).size()


## The nearest drop within REACH (flat) of `pos`, or {}. Works on the server's state and on the
## client's from_wire list alike (both are Dictionaries with "pos").
static func nearest(drops: Array, pos: Vector3, reach: float = REACH) -> Dictionary:
	var best := {}
	var best_d := reach
	for d in drops:
		var p: Vector3 = d.pos
		var dist := Vector2(p.x - pos.x, p.z - pos.z).length()
		if dist <= best_d:
			best_d = dist
			best = d
	return best


## Every drop as a list, oldest id first.
static func list(state: Dictionary) -> Array:
	var ids: Array = state.drops.keys()
	ids.sort()
	var out: Array = []
	for id in ids:
		out.append(state.drops[id])
	return out


## Takes up to `room` from drop `id`. Returns how many were taken (0 if the drop is gone); the
## drop goes when it is empty.
static func take(state: Dictionary, id: int, room: int) -> int:
	if not state.drops.has(id) or room <= 0:
		return 0
	var d: Dictionary = state.drops[id]
	var n := mini(room, int(d.n))
	d.n = int(d.n) - n
	if int(d.n) <= 0:
		state.drops.erase(id)
	return n


## s2c_drops' payload: WIRE_STRIDE floats per drop (Inventory.ITEM_ORDER index; an item not in
## the order can't be told and is left out).
static func to_wire(state: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for d in list(state):
		var idx := Inventory.ITEM_ORDER.find(str(d.item))
		if idx < 0:
			continue
		var p: Vector3 = d.pos
		out.append_array([float(d.id), p.x, p.y, p.z, float(idx), float(d.n)])
	return out


## The client's side: [{id, item, n, pos}], skipping anything broken.
static func from_wire(entries: PackedFloat32Array) -> Array:
	var out: Array = []
	var i := 0
	while i + WIRE_STRIDE <= entries.size():
		var p := Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
		var idx := int(entries[i + 4])
		var n := int(entries[i + 5])
		if is_finite(p.x) and is_finite(p.y) and is_finite(p.z) and idx >= 0 and idx < Inventory.ITEM_ORDER.size() and n > 0:
			out.append({"id": int(entries[i]), "item": str(Inventory.ITEM_ORDER[idx]), "n": n, "pos": p})
		i += WIRE_STRIDE
	return out


## The prompt standing at a drop: "[E] Pick up 12 ash wood", "[E] Pick up the wooden spear".
static func prompt(item: String, n: int, key_label: String = "E") -> String:
	var name := Inventory.label(item)
	if n > 1:
		return "[%s] Pick up %d %s" % [key_label, n, name]
	return "[%s] Pick up the %s" % [key_label, name]


static func text(reason: String) -> String:
	return str(TEXTS.get(reason, ""))
