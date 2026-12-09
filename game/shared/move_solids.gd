class_name MoveSolids
## Building 1: movement solids (base building plan, "Two gaps to close first": nothing blocked
## movement; `WorldSolids` is only the camera's). Bodies on foot, players and the Zombai alike,
## now walk round what stands in the world instead of through it: every workbench (the spawn
## one and each one a player set down, Benches.placed) and every piece built (Building 3,
## BuildPieces.placed). Foundations, floors and roofs are also tops: a body whose feet are
## within STEP_UP of one steps up and stands on it (`settle`), so you walk up onto your hut's
## floor; from lower down (a foundation's high side on a slope) it is a wall.
##
## Shared and pure: the server runs it in every `Movement.step` and dodge, and so does the
## client's prediction, over the same list (Benches.placed is the server's state there and the
## last s2c_benches here), so what you predict is what the server decides. No visuals and no
## new wire: the solids are worked out from what both sides already know.
##
## A solid is a box standing on the ground, seen from above as a turned rectangle: {c: Vector2
## (centre, x z), ax: Vector2 (unit, along its length), half: Vector2 (half its length along ax,
## half its depth across), y0, y1 (its foot and top), top: bool (a surface to stand on)}. A body is an upright cylinder BODY_RADIUS
## round (WALKER_RADIUS for the Zombai) and BODY_HEIGHT tall, standing at its position. Pushing
## out moves the body the least way that clears every box it overlaps, so walking into one
## slides along its face.

const BODY_RADIUS := 0.35 ## a traveller, metres
const WALKER_RADIUS := 0.35 ## a walker or sprinter
const BODY_HEIGHT := 1.8
## The workbench's top (Workbench.TOP_LENGTH x TOP_DEPTH, its height TOP_HEIGHT): what you walk
## round. The chopping block and logs beside it stay walk-over clutter.
const BENCH_HALF := Vector2(0.9, 0.42)
const BENCH_TOP := 0.92
const CELL := 8.0 ## grid cell, metres: a query reads its own cell and the eight round it
const PASSES := 3 ## push-outs per query: enough for a corner between two boxes
const STEP_UP := 0.55 ## metres a body steps up onto a top without being stopped

static var _all: Array = []
static var _grid := {} ## Vector2i cell -> Array of solids reaching into it
static var _from: Array = [] ## the Benches.placed list `_all` was built from (by identity)
static var _pieces_from: Array = [] ## and the BuildPieces.placed list
static var _for := {} ## and the WorldGen config (the spawn bench moves with the world)


## Every solid in the world now: rebuilt only when the bench list or the world changes.
static func all() -> Array:
	_refresh()
	return _all


## `p` moved out of every solid it stands in, for a body `radius` round. Unchanged (and cheap:
## one grid cell's lookup) away from them.
static func push_out(p: Vector3, radius: float = BODY_RADIUS) -> Vector3:
	_refresh()
	if _all.is_empty() or not p.is_finite():
		return p
	var near: Array = _grid.get(_cell(p.x, p.z), [])
	if near.is_empty():
		return p
	var q := Vector2(p.x, p.z)
	for i in PASSES:
		var moved := false
		for s in near:
			var d := _push(s, q, p.y, radius)
			if d != Vector2.ZERO:
				q += d
				moved = true
		if not moved:
			break
	return Vector3(q.x, p.y, q.y)


## A body's next place: `p` pushed out of every solid (judged at the height its feet were,
## `from_y`), kept inside the world, and standing on the ground or on the highest top under it
## it could step onto. Movement.step, Dodge.advance and the walkers all end here.
static func settle(p: Vector3, from_y: float, radius: float = BODY_RADIUS) -> Vector3:
	var q := Terrain.clamp_to_world(push_out(Vector3(p.x, from_y, p.z), radius))
	var top := floor_at(q, from_y)
	if top > q.y:
		q.y = top
	return q


## The highest top (a foundation, floor or roof) under the flat point of `p` that feet at
## `from_y` can step onto, or -INF.
static func floor_at(p: Vector3, from_y: float) -> float:
	_refresh()
	var best := -INF
	for s in _grid.get(_cell(p.x, p.z), []):
		if not bool(s.get("top", false)) or float(s.y1) > from_y + STEP_UP or float(s.y1) <= best:
			continue
		var ax: Vector2 = s.ax
		var rel := Vector2(p.x, p.z) - (s.c as Vector2)
		var half: Vector2 = s.half
		if absf(rel.dot(ax)) <= half.x and absf(rel.dot(Vector2(-ax.y, ax.x))) <= half.y:
			best = float(s.y1)
	return best


## How far `p` is off what it should stand on: the ground, or the top of a foundation, floor,
## roof or chest under it (bots' and tests' "nobody floats" checks). 0 when standing right.
static func off_ground(p: Vector3) -> float:
	var off := p.y - Terrain.height(p.x, p.z)
	if absf(off) <= 0.01:
		return 0.0
	var top := floor_at(p, p.y + 0.05)
	if top > -INF and absf(p.y - top) < absf(off):
		return p.y - top
	return off


## Whether a body `radius` round at `p` overlaps solid `s` (tests and bots).
static func overlaps(s: Dictionary, p: Vector3, radius: float = BODY_RADIUS) -> bool:
	return _push(s, Vector2(p.x, p.z), p.y, radius - 0.001) != Vector2.ZERO


## The box of a workbench at `pos` turned `rot` (Workbench.parts' rot: its length along the
## turned x axis).
static func bench_box(pos: Vector3, rot: float) -> Dictionary:
	return {"c": Vector2(pos.x, pos.z), "ax": Vector2(cos(rot), -sin(rot)), "half": BENCH_HALF,
		"y0": pos.y - 0.2, "y1": pos.y + BENCH_TOP, "top": false}


## The spawn bench's turn: it faces the spawn point (Workbench.spot, worked out the same way).
static func spawn_bench_rot() -> float:
	var pos := Crafting.workbench_pos()
	var to_spawn := WorldGen.spawn_point() - pos
	return atan2(to_spawn.x, to_spawn.z) if Vector2(to_spawn.x, to_spawn.z).length() > 0.01 else 0.0


## How far to move a body at `q` (feet at height `y`) to clear solid `s`; zero if it is clear.
static func _push(s: Dictionary, q: Vector2, y: float, radius: float) -> Vector2:
	var over := float(s.y1) - (STEP_UP if bool(s.get("top", false)) else 0.0)
	if y >= over or y + BODY_HEIGHT <= float(s.y0):
		return Vector2.ZERO # stepping over it (or up onto it), or under it
	var ax: Vector2 = s.ax
	var across := Vector2(-ax.y, ax.x)
	var rel := q - (s.c as Vector2)
	var local := Vector2(rel.dot(ax), rel.dot(across))
	var half: Vector2 = s.half
	var near := Vector2(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y))
	var off := local - near
	var push := Vector2.ZERO
	if off != Vector2.ZERO:
		var d := off.length()
		if d >= radius:
			return Vector2.ZERO
		push = off / d * (radius - d)
	else:
		# The centre is inside the box: out through the nearest face.
		var gx := half.x - absf(local.x)
		var gz := half.y - absf(local.y)
		if gx < gz:
			push = Vector2((gx + radius) * (1.0 if local.x >= 0.0 else -1.0), 0.0)
		else:
			push = Vector2(0.0, (gz + radius) * (1.0 if local.y >= 0.0 else -1.0))
	return ax * push.x + across * push.y


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


static func _refresh() -> void:
	if is_same(_from, Benches.placed) and is_same(_pieces_from, BuildPieces.placed) and _for == WorldGen.config():
		return
	_from = Benches.placed
	_pieces_from = BuildPieces.placed
	_for = WorldGen.config()
	_all = [bench_box(Crafting.workbench_pos(), spawn_bench_rot())]
	for b in Benches.placed:
		_all.append(bench_box(b.pos, float(b.get("rot", 0.0))))
	for p in BuildPieces.placed:
		_all.append_array(BuildPieces.boxes(p))
	_grid = {}
	for s in _all:
		# Every cell the box, grown by the widest body, reaches: a body touching it stands in
		# one of them, so a query only reads its own cell.
		var reach: float = (s.half as Vector2).length() + maxf(BODY_RADIUS, WALKER_RADIUS) + 0.01
		var c: Vector2 = s.c
		var lo := _cell(c.x - reach, c.y - reach)
		var hi := _cell(c.x + reach, c.y + reach)
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var k := Vector2i(cx, cz)
				if not _grid.has(k):
					_grid[k] = []
				_grid[k].append(s)
