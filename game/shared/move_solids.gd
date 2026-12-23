class_name MoveSolids
## Building 1: movement solids (base building plan, "Two gaps to close first": nothing blocked
## movement; `WorldSolids` is only the camera's). Bodies on foot, players and the Zombai alike,
## now walk round what stands in the world instead of through it: every workbench (the spawn
## one and each one a player set down, Benches.placed) and every piece built (Building 3,
## BuildPieces.placed). Foundations, floors and roofs are also tops: a body whose feet are
## within STEP_UP of one steps up and stands on it (`settle`), so you walk up onto your hut's
## floor; from lower down (a foundation's high side on a slope) it is a wall. A castle mound's
## timber stair is a top too, tread to tread, and stops nobody (`_stair_at`). And the ruins:
## every wall, post, crate and chimney of every ruin set piece and bridge parapet stands in the
## way (`ruin_solids`), worked out from the very parts the client draws (`RuinParts`), so a town
## you walk into has walls and you go in by its doors and gaps. And the forest: every ash, pine
## and drowned snag of the scatter forest (`ForestScatter`) has a trunk that stops you, a walker
## and an arrow (`tree_solids`), so a tree is cover, not scenery you ghost through. And the mossy
## boulders and lake-shore birches of the flora (`FloraSpots`, `flora_solids`): a boulder is a
## rock you put your back to. And the beach landmarks (`BeachLandmarks`, `beach_solids`): the
## wreck's planked side, her standing ribs, the beached boat's gunwales, the pier's piles, the
## whale's ribs and skull and the fishing shack's walls, so a wreck is a wall on an open beach and
## the shack is a room you go into by its door. And the resource nodes you gather
## (`ResourceNodes`, `node_solids`): the ash or pine you chop has a trunk, the stone outcrop
## you mine is a rock, the washed-up crate is a box, until you empty them (a stump, rubble and
## loose planks are stepped over: `set_node_down`), and back when they grow back.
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
const RUIN_CELL := 4.0 ## the ruins' grid cell: smaller, as a town's walls stand close together
const PASSES := 3 ## push-outs per query: enough for a corner between two boxes
const STEP_UP := 0.55 ## metres a body steps up onto a top without being stopped
## Ruin parts (RuinParts) that stand in the way: as tall as a knee or more at their middle over
## the ground under them (lower rubble, footings, a fallen door, a body under a cloak you step over),
## standing within RUIN_MAX_TILT of upright or lying square (a slumped roof or a fallen beam is
## drawn sloping, and a box round it would be an invisible wall), and thicker than a rope.
const RUIN_MIN_TALL := 0.65 ## metres over the ground under the part's middle
const RUIN_MAX_TILT := 0.42 ## radians (about 24 degrees) off upright, for one of the part's axes
const RUIN_MIN_HALF := 0.05 ## metres: half its width, the wider way across
## A ruin part whose underside is at least this high over the ground stops nobody: you duck your
## head under it. A log hut's lintel hangs at 1.66 m and a body is BODY_HEIGHT (1.8 m) tall, so
## every log hut's open doorway was shut by it. The wall under a wall's upper blocks still stops you.
const RUIN_DUCK := 1.55
## Ruin parts you get past although they are drawn: the plague hamlet's door boards are rotten
## and give as you shoulder in (a boarded cottage is the only way to the body inside).
## A stair's hand rope hangs slack: you step over it.
const RUIN_GIVES := ["door_board", "stair_rope"]
## Ruin parts that are only in the way while they lie level: a half-roofed townhouse's upper floor
## has slumped into the ground storey at 20 to 34 degrees, and a box round that slope filled the
## whole room to the walls, so the crate under it could only be searched through the wall
## (playtest, 2026-12-15: "I shouldn't be able to search for crates through walls"). You duck
## under the high end of it, as the drawing shows.
const RUIN_LEVEL_ONLY := ["townhouse_floor"]
const RUIN_LEVEL_TILT := 0.1 ## radians off level that still counts as lying level
## The scatter forest's trunks (WorldBuilder.scatter_parts draws them: a six-sided cylinder 2.4 m
## tall, 0.36 m round at its foot, scaled by the tree's scale; a snag's is 0.6 as thick and 1.5 as
## tall). A trunk's box is a little inside its six sides, so you brush the bark, never stop short
## of it. The scatter's rocks are knee-high or less (under RUIN_MIN_TALL) and stay stepped over.
const TRUNK_HALF := 0.30 ## metres, times the tree's scale
const TRUNK_TALL := 2.4 ## metres, times the tree's scale
const SNAG_THIN := 0.6
const SNAG_TALL := 1.5
const TREE_KINDS := ["ash", "pine", "snag"]
## The flora's mossy boulder (FloraParts.parts: a squashed sphere 1.9 x 1.2 x 1.6 times its
## scale, its middle 0.35 x scale up, so its top stands 0.95 x scale over the spot: 0.71 to
## 1.24 m, every one over RUIN_MIN_TALL). Seen from above it is an ellipse 0.95 by 0.8 half
## (times scale); its box is BOULDER_FILL of that, between the ellipse's inscribed square
## (0.71) and the box round it (1.0), so you brush the moss, never stop short of it. Its small
## companion rock (top 0.45 x scale) is knee-high and stepped over.
const BOULDER_HALF := Vector2(0.95, 0.8) ## metres, times the boulder's scale
const BOULDER_FILL := 0.85
const BOULDER_TOP := 0.95 ## metres, times scale
## A lake-shore birch's trunk (a tapered cylinder 0.20 x scale wide at the foot, 0.14 at the top,
## 4.2 x scale tall, leaning up to 0.1 rad): a box 0.09 x scale half, between the two.
const BIRCH_HALF := 0.09 ## metres, times scale
const BIRCH_TALL := 4.2 ## metres, times scale
## The beach landmarks (BeachLandmarks.parts) stand in the way by the ruins' rule
## (ruin_part_box: knee-high or more, near upright, thicker than a rope), except these layers,
## which are never in the way: the net's cords and small things (bits), sailcloth and heaps of
## net lying on the sand (cloth), tide pools and the far wreck out at sea.
const BEACH_NEVER := ["BeachBits", "BeachCloth", "BeachPools", "BeachFar"]
## Layers walked through on one landmark: the old pier's deck boards and stringers (you walk
## under and past the deck like a ruin jetty's planks; its piles stop you), and the shape under
## the sail in the fishing shack (a body you step over, and the loot you search).
const BEACH_WALK_THROUGH := {"old_pier": ["BeachPlanks"], "fishing_shack": ["BeachRocks"]}
## A rock-layer part (the whale's skull) is a squashed sphere: its box is this much of the box
## round it, as with a boulder (BOULDER_FILL), so you brush the bone, never stop short of it.
const BEACH_ROUND_FILL := 0.85
## The resource nodes (NodeParts draws them; tests/unit/test_gameplay_solid_nodes.gd holds these
## to the drawn parts). A tree node's trunk is a six-sided cylinder 0.36 round at its foot and
## 0.24 at its top, 2.8 tall, times the node's scale (the old ember ash's is NODE_OLD_ASH wider
## and taller); its box is as far inside as the scatter's trunks (TRUNK_HALF), so you brush the
## bark. The crowns and pine tiers overhead stop nothing. A stone outcrop's big stone is a
## squashed sphere stretched along the world's axes, whatever the node's turn (NodeParts'
## `put` scales after it turns: NODE_STONE is half its x and z and its top over the ground, by
## tier), boxed like a boulder (BOULDER_FILL). A washed-up crate is a turned box stretched the
## same way, 1.1 x 0.76 x 0.8: its box is BOULDER_FILL of the ellipse inside that stretch,
## which every turn of it holds, so you brush the planks.
## Scrub, driftwood, loose stones, kelp and windfalls are low and walked over. An emptied node
## (a stump, rubble, loose planks: all under RUIN_MIN_TALL) stands in nobody's way.
const NODE_TRUNK_HALF := 0.30 ## metres, times scale
const NODE_TRUNK_TALL := 2.8 ## metres, times scale
const NODE_OLD_ASH := Vector2(1.5, 1.25) ## the old ember ash's trunk against tier 1 (width, height)
const NODE_STONE := {1: [Vector2(1.1, 0.9), 1.5], 2: [Vector2(1.5, 1.2), 1.95]} ## tier -> [half, top]
const NODE_CRATE_HALF := Vector2(0.55, 0.4) ## metres, times scale
const NODE_CRATE_TOP := 0.76 ## metres, times scale
const NODE_TIER2_LOOKS := ["ash", "stone"] ## kinds with their own tier-2 look (NodeParts.tier_of)

static var _all: Array = []
static var _grid := {} ## Vector2i cell -> Array of solids reaching into it (benches and pieces)
static var _ruin_grid := {} ## the same for ruin_solids(), filed once a world
static var _from: Array = [] ## the Benches.placed list `_all` was built from (by identity)
static var _pieces_from: Array = [] ## and the BuildPieces.placed list
static var _for := {} ## and the WorldGen config (the spawn bench moves with the world)
static var _stairs: Array = [] ## each mound stair's RuinParts.stair_floor, for the world in `_stairs_for`
static var _stairs_for := {}
static var _ruins: Array = [] ## ruin_solids(), for the world in `_ruins_for`
static var _ruins_for := {}
static var _ruins_filed_for := {} ## the world _ruin_grid was filed for
static var _all_with_ruins: Array = [] ## all(): _all, then ruin_solids()
static var _all_from: Array = [] ## the _all it was made from (by identity)
static var _all_ruins_for := {}
static var _trees: Array = [] ## tree_solids(), for the world in `_trees_for`
static var _trees_for := {}
static var _flora: Array = [] ## flora_solids(), for the world in `_flora_for`
static var _flora_for := {}
static var _beach: Array = [] ## beach_solids(), for the world in `_beach_for`
static var _beach_for := {}
static var _nodes: Array = [] ## node_solids(), for the world in `_nodes_for`
static var _nodes_for := {}
static var _node_grid := {} ## the same for node_solids(), filed once a world (its own: see near)
static var _nodes_filed_for := {}
static var _nodes_down := {} ## node id -> true: emptied right now, so out of everybody's way
## The world's solids as the client's world file keeps them (`world_plan`, Basics 3): flat packed
## arrays and the two grids as sorted cells, so a return landing reads them in a few
## milliseconds instead of decoding and filing about 19,000 Dictionaries (about 0.12 s on a 3 km
## v4 island). A solid is made a Dictionary only when a query reaches its cell, or a whole list
## is asked for (ruin_solids() and the rest, all()). In force while `_pk_for` is the world.
const PK_KINDS := ["ruins", "trees", "flora", "beach", "nodes"] ## the plan's lists, in order
const _PK_STRIDE := 1 << 21 ## a grid cell's key: (x + _PK_OFF) * _PK_STRIDE + z + _PK_OFF
const _PK_OFF := 1 << 20
const _NONE: Array = [] ## an empty cell (read only: no reader changes what a cell gives)
static var _pk := {} ## the packed plan set_world_plan took, else {}
static var _pk_for := {}
static var _pk_made: Array = [] ## solid index -> its Dictionary, or null until a query makes it
static var _pk_start := PackedInt32Array() ## each list's first index in the plan (and the end)
static var _pk_lists := {} ## list name -> true while that whole list is still unmade


## Every solid in the world now: rebuilt only when the bench list or the world changes. Makes
## every solid of a packed plan (set_world_plan): the client's landing calls `ensure()` instead.
static func all() -> Array:
	_refresh()
	_refresh_ruins()
	_refresh_nodes()
	if _all_ruins_for != _ruins_filed_for or not is_same(_all_from, _all):
		_all_from = _all
		_all_ruins_for = _ruins_filed_for
		_all_with_ruins = _all + ruin_solids() + tree_solids() + flora_solids() + beach_solids() + node_solids()
	return _all_with_ruins


## The world's solids as one Dictionary of flat packed arrays, for the client's world file
## (WorldCache, Basics 3): the ruins' walls (about 0.4 s on a 3 km v4 island to work out, every
## part of every set piece and bridge walked through `ruin_part_box`), the forest's trunks, the
## flora's boulders, birches and palms, the beach landmarks and the resource nodes, with the
## grids queries read them by. Kept as Dictionaries this was about 40 ms of a return landing to
## decode and 85 ms more to work out the rest and file it all (MoveSolids.all); packed, the
## file reads it in a few milliseconds and a solid is made only when a body comes near it.
## Pure data from the world's roll, so the file's `solids_id` (whose reach takes in this script
## and everything it reads) keys it.
##   counts: PackedInt32Array, how many solids each of PK_KINDS has (in that order)
##   c, ax, half: PackedVector2Array, a solid each; y: PackedFloat64Array, its y0 and y1
##   palm: PackedByteArray, 1 for a beach palm's foot; node: PackedInt64Array, each node's id
##   ruin_cells, ruin_starts, ruin_ids: the ruins', trees', flora's and beach's grid (RUIN_CELL):
##     sorted cell keys, where each cell's solids start in ruin_ids, and their indices in filing order
##   node_cells, node_starts, node_ids: the resource nodes' grid, the same way
static func world_plan() -> Dictionary:
	if _pk_for == WorldGen.config() and not _pk.is_empty():
		return _pk # what the file gave, as it was
	var lists := [ruin_solids(), tree_solids(), flora_solids(), beach_solids(), node_solids()]
	var counts := PackedInt32Array()
	var c := PackedVector2Array()
	var ax := PackedVector2Array()
	var half := PackedVector2Array()
	var y := PackedFloat64Array()
	var palm := PackedByteArray()
	var node := PackedInt64Array()
	for k in lists.size():
		var list: Array = lists[k]
		counts.append(list.size())
		for s in list:
			c.append(s.c)
			ax.append(s.ax)
			half.append(s.half)
			y.append(float(s.y0))
			y.append(float(s.y1))
			palm.append(1 if s.has("palm") else 0)
			if k == 4:
				node.append(int(s.node))
	var walls := counts[0] + counts[1] + counts[2] + counts[3]
	var rg := _pk_grid(c, half, 0, walls)
	var ng := _pk_grid(c, half, walls, walls + counts[4])
	return {"counts": counts, "c": c, "ax": ax, "half": half, "y": y, "palm": palm, "node": node,
		"ruin_cells": rg[0], "ruin_starts": rg[1], "ruin_ids": rg[2],
		"node_cells": ng[0], "node_starts": ng[1], "node_ids": ng[2]}


## Whether `plan` is a world_plan() as this build packs it (an older file's isn't).
static func is_packed(plan: Variant) -> bool:
	return plan is Dictionary and (plan as Dictionary).get("counts") is PackedInt32Array


## Takes a `world_plan()` read back from the world file as the world in force's, so a return
## landing never walks the ruins, the forest or the grids again: nothing is made here, a solid
## is made when a query reaches its cell. False (and nothing changed) unless it is whole.
static func set_world_plan(plan: Variant) -> bool:
	if not _pk_fits(plan):
		return false
	var p: Dictionary = plan
	var cfg := WorldGen.config()
	_pk = p
	_pk_for = cfg
	_pk_start = PackedInt32Array([0])
	for n in p.counts:
		_pk_start.append(_pk_start[_pk_start.size() - 1] + n)
	_pk_made = []
	_pk_made.resize(_pk_start[_pk_start.size() - 1])
	_pk_lists = {}
	for k in PK_KINDS:
		_pk_lists[k] = true
	_ruins = []
	_trees = []
	_flora = []
	_beach = []
	_nodes = []
	_ruins_for = cfg
	_trees_for = cfg
	_flora_for = cfg
	_beach_for = cfg
	_nodes_for = cfg
	# The grids are read from the plan, cell by cell as bodies reach them (_ruin_cell, _node_cell).
	_ruin_grid = {}
	_node_grid = {}
	_ruins_filed_for = cfg
	_nodes_filed_for = cfg
	_all_ruins_for = {}
	return true


## Files every solid this world has where queries find it, making none it needn't: the
## client's landing (under the cover, so the first step never waits). all() would also make
## every solid of a packed plan.
static func ensure() -> void:
	_refresh()
	_refresh_ruins()
	_refresh_nodes()


## Forgets every world's solids (the client's world-file tests: the next query works them out,
## or takes them from `set_world_plan`, anew).
static func reset_world() -> void:
	_pk_drop()
	_stairs_for = {}
	_ruins_for = {}
	_trees_for = {}
	_flora_for = {}
	_beach_for = {}
	_nodes_for = {}
	_ruins_filed_for = {}
	_nodes_filed_for = {}
	_all_ruins_for = {}
	_for = {}


## `p` moved out of every solid it stands in, for a body `radius` round. Unchanged (and cheap:
## one grid cell's lookup) away from them.
static func push_out(p: Vector3, radius: float = BODY_RADIUS) -> Vector3:
	_refresh()
	_refresh_ruins()
	if not p.is_finite():
		return p
	_refresh_nodes()
	var near: Array = _grid.get(_cell(p.x, p.z), _NONE)
	var rk := _cell(p.x, p.z, RUIN_CELL)
	var walls: Array = _ruin_cell(rk) + _node_cell(rk)
	if near.is_empty():
		near = walls
	elif not walls.is_empty():
		near = near + walls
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


## The solids a body at `p` could touch (its grid cells; tests and bots): far cheaper than
## all() on an island, whose ruins stand thousands of walls. Live resource nodes too, unless
## `nodes` is false: a bot that only checks walls or landmarks never rolls the island's nodes
## (a second and a half on a starved runner, enough to time out a bot that hadn't already).
static func near(p: Vector3, nodes: bool = true) -> Array:
	_refresh()
	_refresh_ruins()
	var out: Array = _grid.get(_cell(p.x, p.z), _NONE) + _ruin_cell(_cell(p.x, p.z, RUIN_CELL))
	if nodes:
		_refresh_nodes()
		for s in _node_cell(_cell(p.x, p.z, RUIN_CELL)):
			if not is_down(s):
				out.append(s)
	return out


## A body's next place: `p` pushed out of every solid (judged at the height its feet were,
## `from_y`), kept inside the world, and standing on the ground or on the highest top under it
## it could step onto. Movement.step, Dodge.advance and the walkers all end here.
static func settle(p: Vector3, from_y: float, radius: float = BODY_RADIUS) -> Vector3:
	var q := Terrain.clamp_to_world(push_out(Vector3(p.x, from_y, p.z), radius))
	var top := floor_at(q, from_y)
	if top > q.y:
		q.y = top
	return q


## The highest top (a foundation, floor or roof, or a castle mound's timber stair) under the flat
## point of `p` that feet at `from_y` can step onto, or -INF.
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
	var stair := _stair_at(p.x, p.z)
	return stair if stair > best and stair <= from_y + STEP_UP else best


## The top of the mound stair under (x, z), or -INF off every stair: straight from one tread to
## the next, so you climb it smoothly, and leaning across with them.
static func _stair_at(x: float, z: float) -> float:
	if _stairs_for != _for: # floor_at has just refreshed it
		_stairs_for = _for
		_stairs = []
		for r in WorldGen.ruin_sites():
			if r.kind == "motte_bailey":
				for piece in RuinLayout.plan(r).pieces:
					if piece.piece == "mound_stair":
						_stairs.append(RuinParts.stair_floor(r, piece))
	for s in _stairs:
		var rel := Vector2(x, z) - (s.at as Vector2)
		var across := rel.dot(s.side)
		if absf(across) > RuinParts.STAIR_WALK:
			continue
		var row := (rel.dot(s.dir) - RuinParts.STAIR_FIRST) / RuinParts.STAIR_STEP
		var tops: PackedFloat64Array = s.tops
		if row < 0.0 or row > tops.size() - 1:
			continue
		var i := mini(int(row), tops.size() - 2)
		return lerpf(tops[i], tops[i + 1], row - i) + across * lerpf(s.leans[i], s.leans[i + 1], row - i)
	return -INF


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


## Solids whose box could meet a segment from `from` running `length` metres along the flat
## unit `dir` (an arrow's flight, ArrowPath): the grid cells it crosses, so a shot reads a few
## cells, not every wall on the island. A solid can come more than once.
static func along(from: Vector2, dir: Vector2, length: float) -> Array:
	_refresh()
	_refresh_ruins()
	_refresh_nodes()
	var out: Array = []
	var seen := {}
	var steps := maxi(1, ceili(length / (RUIN_CELL * 0.5)))
	for i in steps + 1:
		var at := from + dir * (length * float(i) / float(steps))
		for size in [CELL, RUIN_CELL]:
			var k := _cell(at.x, at.y, size)
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var kk := [size, k + Vector2i(dx, dz)]
					if seen.has(kk):
						continue
					seen[kk] = true
					out.append_array(_grid.get(kk[1], _NONE) if size == CELL else _ruin_cell(kk[1]))
					if size == RUIN_CELL:
						for s in _node_cell(kk[1]):
							if not is_down(s):
								out.append(s)
	return out


## Every ruin part that stands in the way, as a solid (see RUIN_MIN_TALL), for the world in
## force: none on Ashgrove. Built once a world from RuinParts (the same parts RuinKit draws).
static func ruin_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _ruins_for:
		_pk_drop()
		_ruins_for = cfg
		var kept: Variant = WorldKeep.fetch("ruin_solids", cfg)
		if kept is Array:
			_ruins = kept
			return _ruins
		_ruins = []
		for r in Ruins.all():
			if not RuinLayout.has_plan(str(r.kind)):
				continue
			for part in RuinParts.parts(r):
				var s := ruin_part_box(part)
				if not s.is_empty():
					_ruins.append(s)
		for b in WorldGen.bridges():
			for part in RuinParts.bridge_parts(b):
				var s := ruin_part_box(part)
				if not s.is_empty():
					_ruins.append(s)
		WorldKeep.store("ruin_solids", cfg, _ruins)
	elif _pk_lists.has("ruins"):
		_ruins = _pk_list(0)
	return _ruins


## The solid of one ruin part ({name, layer, xform}: a unit box or cylinder centred on its
## origin), or {} for one that doesn't stand in the way (see RUIN_MIN_TALL). The box stands
## along whichever of the part's axes is nearest upright, so a post, a wall block and a cask
## on its side are all boxes as wide as what is drawn.
static func ruin_part_box(part: Dictionary) -> Dictionary:
	if str(part.name) in RuinParts.FLAT_PARTS or str(part.name) in RUIN_GIVES or part.has("spin"):
		return {} # lying flat on the ground, a windmill's turning sails, rotten boards
	var xf: Transform3D = part.xform
	if str(part.name) in RUIN_LEVEL_ONLY and xf.basis.y.length() > 0.000001 \
			and absf(xf.basis.y.normalized().y) < cos(RUIN_LEVEL_TILT):
		return {} # slumped: a slope you duck under, not a wall
	var axes := [xf.basis.x, xf.basis.y, xf.basis.z]
	var up := -1
	var best := 0.0
	for i in 3:
		var a: Vector3 = axes[i]
		if a.length() > 0.000001 and absf(a.y) / a.length() > best:
			best = absf(a.y) / a.length()
			up = i
	if up < 0 or best < cos(RUIN_MAX_TILT):
		return {} # sloping: a slumped roof, a fallen beam, a leaning slab
	var h: Vector3 = axes[(up + 1) % 3]
	var ax := Vector2(h.x, h.z)
	if ax.length() < 0.000001:
		h = axes[(up + 2) % 3]
		ax = Vector2(h.x, h.z)
	if ax.length() < 0.000001:
		return {}
	ax = ax.normalized()
	var across := Vector2(-ax.y, ax.x)
	var o := Vector2(xf.origin.x, xf.origin.z)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var y0 := INF
	var y1 := -INF
	for i in 8:
		var w := xf * Vector3(float(i & 1) - 0.5, float((i >> 1) & 1) - 0.5, float((i >> 2) & 1) - 0.5)
		var rel := Vector2(w.x, w.z) - o
		var l := Vector2(rel.dot(ax), rel.dot(across))
		lo = Vector2(minf(lo.x, l.x), minf(lo.y, l.y))
		hi = Vector2(maxf(hi.x, l.x), maxf(hi.y, l.y))
		y0 = minf(y0, w.y)
		y1 = maxf(y1, w.y)
	var half := (hi - lo) * 0.5
	if maxf(half.x, half.y) < RUIN_MIN_HALF:
		return {} # a rope, a ladder's rail: you slip past
	var mid := (lo + hi) * 0.5
	var c := o + ax * mid.x + across * mid.y
	var ground := Terrain.height(c.x, c.y)
	var up_axis: Vector3 = axes[up]
	if xf.origin.y + absf(up_axis.y) * 0.5 - ground < RUIN_MIN_TALL:
		return {} # knee-high or less at its middle (a beam fallen with one end on a wall): stepped over
	if y0 >= ground + RUIN_DUCK:
		return {} # overhead (a door's lintel, a roof, an upper floor): you duck under it
	return {"c": c, "ax": ax, "half": half, "y0": y0, "y1": y1, "top": false, "ruin": true}


## Every tree trunk of the scatter forest, as a solid ({..., "tree": true}), for the world in
## force: worked out once a world from the same roll the client draws (ForestScatter.scatter).
static func tree_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _trees_for:
		_pk_drop()
		_trees_for = cfg
		var kept: Variant = WorldKeep.fetch("tree_solids", cfg)
		if kept is Array:
			_trees = kept
			return _trees
		_trees = []
		for it in ForestScatter.scatter():
			var s := tree_box(it)
			if not s.is_empty():
				_trees.append(s)
		WorldKeep.store("tree_solids", cfg, _trees)
	elif _pk_lists.has("trees"):
		_trees = _pk_list(1)
	return _trees


## The trunk of one scatter item ({pos, scale, kind, rot}), or {} for a rock (knee-high).
static func tree_box(it: Dictionary) -> Dictionary:
	var kind := str(it.kind)
	if not kind in TREE_KINDS:
		return {}
	var sc := float(it.scale)
	var pos: Vector3 = it.pos
	var half := TRUNK_HALF * sc * (SNAG_THIN if kind == "snag" else 1.0)
	var tall := TRUNK_TALL * sc * (SNAG_TALL if kind == "snag" else 1.0)
	var rot := float(it.rot)
	return {"c": Vector2(pos.x, pos.z), "ax": Vector2(cos(rot), -sin(rot)), "half": Vector2(half, half),
		"y0": pos.y - 0.2, "y1": pos.y + tall, "top": false, "tree": true}


## Every mossy boulder, lake-shore birch and beach palm's foot of the flora, as a solid ({..., "flora": true}), for
## the world in force: worked out once a world from the same roll the client draws
## (FloraSpots.spots). Flowers, reeds and lily pads are not solid.
static func flora_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _flora_for:
		_pk_drop()
		_flora_for = cfg
		var kept: Variant = WorldKeep.fetch("flora_solids", cfg)
		if kept is Array:
			_flora = kept
			return _flora
		_flora = []
		for sp in FloraSpots.spots():
			var s := flora_box(sp)
			if not s.is_empty():
				_flora.append(s)
		WorldKeep.store("flora_solids", cfg, _flora)
	elif _pk_lists.has("flora"):
		_flora = _pk_list(2)
	return _flora


## The solid of one flora spot ({kind, pos, rot, scale}), or {} for one you walk through.
static func flora_box(sp: Dictionary) -> Dictionary:
	var kind := str(sp.kind)
	var sc := float(sp.scale)
	var pos: Vector3 = sp.pos
	var rot := float(sp.rot)
	var ax := Vector2(cos(rot), -sin(rot)) # FloraParts.parts turns local x this way
	match kind:
		"palm": # its foot only: the trunk curves out to sea, so a box round its lowest pieces
			return palm_box(sp)
		"boulder":
			return {"c": Vector2(pos.x, pos.z), "ax": ax, "half": BOULDER_HALF * BOULDER_FILL * sc,
				"y0": pos.y - 0.2, "y1": pos.y + BOULDER_TOP * sc, "top": false, "flora": true}
		"birch":
			return {"c": Vector2(pos.x, pos.z), "ax": ax, "half": Vector2(BIRCH_HALF, BIRCH_HALF) * sc,
				"y0": pos.y - 0.2, "y1": pos.y + BIRCH_TALL * sc, "top": false, "flora": true}
	return {}


## Every beach landmark part that stands in the way, as a solid ({..., "beach": true}), for the
## world in force: none off an island. Worked out once a world from the very parts BeachProps
## draws (BeachLandmarks.parts).
static func beach_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _beach_for:
		_pk_drop()
		_beach_for = cfg
		_beach = []
		for b in BeachGen.all():
			for lm in b.landmarks:
				for part in BeachLandmarks.parts(lm, b):
					var s := beach_part_box(part)
					if not s.is_empty():
						_beach.append(s)
	elif _pk_lists.has("beach"):
		_beach = _pk_list(3)
	return _beach


## The solid of one beach landmark part ({name: its landmark's kind, layer, xform}), or {} for
## one you walk over, under or through (BEACH_NEVER, BEACH_WALK_THROUGH, and the ruins' rule).
static func beach_part_box(part: Dictionary) -> Dictionary:
	var layer := str(part.layer)
	if layer in BEACH_NEVER or layer in BEACH_WALK_THROUGH.get(str(part.name), []):
		return {}
	var s := ruin_part_box(part)
	if s.is_empty():
		return {}
	s.erase("ruin")
	s["beach"] = true
	if layer == "BeachRocks":
		s["half"] = (s.half as Vector2) * BEACH_ROUND_FILL
	return s


## Every resource node that stands in the way while it is live, as a solid ({..., "node": id}),
## for the world in force: worked out once a world from ResourceNodes.all(), the very list the
## client draws its node props from. Whether one is in the way right now is `is_down`.
static func node_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _nodes_for:
		_pk_drop()
		_nodes_for = cfg
		var kept: Variant = WorldKeep.fetch("node_solids", cfg)
		if kept is Array:
			_nodes = kept
			return _nodes
		_nodes = []
		for n in ResourceNodes.all():
			var s := node_box(n)
			if not s.is_empty():
				_nodes.append(s)
		WorldKeep.store("node_solids", cfg, _nodes)
	elif _pk_lists.has("nodes"):
		_nodes = _pk_list(4)
	return _nodes


## The solid of one live resource node ({id, kind, pos, rot, scale, tier}), or {} for one you
## walk over (scrub and the beach's and orchard's low pickings).
static func node_box(n: Dictionary) -> Dictionary:
	var kind := str(n.kind)
	var sc := float(n.scale)
	var pos: Vector3 = n.pos
	var rot := float(n.rot)
	var ax := Vector2(cos(rot), -sin(rot)) # NodeParts.parts turns local x this way (a trunk)
	var tier := 2 if int(n.get("tier", 1)) >= 2 and kind in NODE_TIER2_LOOKS else 1
	var half := Vector2.ZERO
	var top := 0.0
	match kind:
		"ash", "pine":
			var wide := NODE_OLD_ASH if tier == 2 else Vector2.ONE
			half = Vector2.ONE * NODE_TRUNK_HALF * wide.x
			top = NODE_TRUNK_TALL * wide.y
		"stone":
			ax = Vector2(1, 0) # stretched along the world's x and z (see NODE_STONE)
			half = (NODE_STONE[tier][0] as Vector2) * BOULDER_FILL
			top = float(NODE_STONE[tier][1])
		"wreck_crate":
			ax = Vector2(1, 0)
			half = NODE_CRATE_HALF * BOULDER_FILL
			top = NODE_CRATE_TOP
		_:
			return {}
	return {"c": Vector2(pos.x, pos.z), "ax": ax, "half": half * sc, "y0": pos.y - 0.2,
		"y1": pos.y + top * sc, "top": false, "node": int(n.id)}


## How far from a node's middle a body walking straight at it can be stopped (the corner of its
## solid plus a body), or 0 for a node you walk onto. Always inside ResourceNodes.GATHER_RANGE
## (a unit test holds every node on every world to that), so walking up to one is enough to
## gather it. Bots stop at it.
static func node_reach(n: Dictionary) -> float:
	var s := node_box(n)
	if s.is_empty():
		return 0.0
	return (s.half as Vector2).length() + maxf(BODY_RADIUS, WALKER_RADIUS) + 0.05


## Whether solid `s` is out of everybody's way right now: an emptied resource node.
static func is_down(s: Dictionary) -> bool:
	return s.has("node") and _nodes_down.has(int(s.node))


## Which resource nodes are empty right now (the server's Gathering state; the client and bots
## from s2c_nodes at login): an emptied node is a stump, rubble or loose planks you step over.
static func set_nodes_down(ids: Array) -> void:
	_nodes_down = {}
	for id in ids:
		_nodes_down[int(id)] = true


## One node emptied (`down`) or grown back (the server's _node_changed; s2c_node_state). A body
## standing where it grows back is stepped out of it on its next move (settle).
static func set_node_down(id: int, down: bool) -> void:
	if down:
		_nodes_down[id] = true
	else:
		_nodes_down.erase(id)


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
	if is_down(s):
		return Vector2.ZERO # an emptied node: a stump or rubble you step over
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


static func _cell(x: float, z: float, size: float = CELL) -> Vector2i:
	return Vector2i(floori(x / size), floori(z / size))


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
		if not s.has("ruin"):
			_file(_grid, s, CELL)


## Files the ruins', the trees', the flora's and the beach landmarks' solids for the world in force, once a world. Only what can meet a ruin wall
## asks (push_out, along, near, all): floor_at and off_ground, which every bot runs on every
## position, read the tops alone and never wait for an island's thousands of walls.
static func _refresh_ruins() -> void:
	if _ruins_filed_for == WorldGen.config():
		return
	_pk_drop() # another world: the plan in force was this one's
	_ruins_filed_for = WorldGen.config()
	var kept: Variant = WorldKeep.fetch("ruin_grid", _ruins_filed_for)
	if kept is Dictionary:
		_ruin_grid = kept
		return
	_ruin_grid = {}
	for s in ruin_solids():
		_file(_ruin_grid, s, RUIN_CELL)
	for s in tree_solids():
		_file(_ruin_grid, s, RUIN_CELL)
	for s in flora_solids():
		_file(_ruin_grid, s, RUIN_CELL)
	for s in beach_solids():
		_file(_ruin_grid, s, RUIN_CELL)
	WorldKeep.store("ruin_grid", _ruins_filed_for, _ruin_grid)


## Files the live resource nodes' solids for the world in force, once a world, in their own grid.
static func _refresh_nodes() -> void:
	if _nodes_filed_for == WorldGen.config():
		return
	_pk_drop()
	_nodes_filed_for = WorldGen.config()
	var kept: Variant = WorldKeep.fetch("node_grid", _nodes_filed_for)
	if kept is Dictionary:
		_node_grid = kept
		return
	_node_grid = {}
	for s in node_solids():
		_file(_node_grid, s, RUIN_CELL)
	WorldKeep.store("node_grid", _nodes_filed_for, _node_grid)


## Files solid `s` in `grid` (cells `size` metres) under every cell the box, grown by the widest body, reaches: a body
## touching it stands in one of them, so a query only reads its own cell.
static func _file(grid: Dictionary, s: Dictionary, size: float) -> void:
	var reach: float = (s.half as Vector2).length() + maxf(BODY_RADIUS, WALKER_RADIUS) + 0.01
	var c: Vector2 = s.c
	var lo := _cell(c.x - reach, c.y - reach, size)
	var hi := _cell(c.x + reach, c.y + reach, size)
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			var k := Vector2i(cx, cz)
			if not grid.has(k):
				grid[k] = []
			grid[k].append(s)


## The solid of one beach palm: one turned box round the lowest FloraSpots.PALM_SOLID_PIECES
## pieces of its shared trunk (FloraSpots.palm_trunk, the pieces FloraParts draws), as wide as
## the flared foot and as long, seaward, as those pieces lean. Above them the trunk has leaned
## out past a head and the fronds are over it, so nothing higher stops a body or an arrow.
static func palm_box(sp: Dictionary) -> Dictionary:
	var trunk := FloraSpots.palm_trunk(sp)
	var x0 := INF
	var x1 := -INF
	var half_z := 0.0
	var top := 0.0
	for i in mini(FloraSpots.PALM_SOLID_PIECES, trunk.size()):
		var piece: Dictionary = trunk[i]
		var r: float = float(piece.w) * 0.5
		var foot: Vector3 = piece.foot
		var tip: Vector3 = piece.top
		x0 = minf(x0, minf(foot.x, tip.x) - r)
		x1 = maxf(x1, maxf(foot.x, tip.x) + r)
		half_z = maxf(half_z, r)
		top = maxf(top, tip.y)
	var pos: Vector3 = sp.pos
	var rot := float(sp.rot)
	var ax := Vector2(cos(rot), -sin(rot)) # FloraParts.parts turns local x this way
	var c := Vector2(pos.x, pos.z) + ax * (x0 + x1) * 0.5
	return {"c": c, "ax": ax, "half": Vector2((x1 - x0) * 0.5, half_z),
		"y0": pos.y - 0.2, "y1": pos.y + top, "top": false, "flora": true, "palm": true}



## The ruins', trees', flora's and beach's solids filed in grid cell `k` (RUIN_CELL), in filing
## order: from the grid, or, under a packed plan, made from it the first time a body reaches it.
static func _ruin_cell(k: Vector2i) -> Array:
	var got: Variant = _ruin_grid.get(k)
	if got != null:
		return got
	if _pk.is_empty():
		return _NONE
	got = _pk_cell(k, _pk.ruin_cells, _pk.ruin_starts, _pk.ruin_ids)
	if not (got as Array).is_empty():
		_ruin_grid[k] = got
	return got


## The resource nodes' solids filed in grid cell `k`, the same way.
static func _node_cell(k: Vector2i) -> Array:
	var got: Variant = _node_grid.get(k)
	if got != null:
		return got
	if _pk.is_empty():
		return _NONE
	got = _pk_cell(k, _pk.node_cells, _pk.node_starts, _pk.node_ids)
	if not (got as Array).is_empty():
		_node_grid[k] = got
	return got


static func _pk_key(cx: int, cz: int) -> int:
	return (cx + _PK_OFF) * _PK_STRIDE + cz + _PK_OFF


static func _pk_cell(k: Vector2i, cells: PackedInt64Array, starts: PackedInt32Array, ids: PackedInt32Array) -> Array:
	var key := _pk_key(k.x, k.y)
	var j := cells.bsearch(key)
	if j >= cells.size() or cells[j] != key:
		return _NONE
	var out: Array = []
	for at in range(starts[j], starts[j + 1]):
		out.append(_pk_solid(ids[at]))
	return out


## Solid `i` of the packed plan, made the first time it is asked for and kept, so every cell
## and list that holds it holds the very same Dictionary (as filing an Array of them did).
static func _pk_solid(i: int) -> Dictionary:
	var made: Variant = _pk_made[i]
	if made != null:
		return made
	var s := {"c": _pk.c[i], "ax": _pk.ax[i], "half": _pk.half[i], "y0": _pk.y[i * 2], "y1": _pk.y[i * 2 + 1], "top": false}
	if i < _pk_start[1]:
		s["ruin"] = true
	elif i < _pk_start[2]:
		s["tree"] = true
	elif i < _pk_start[3]:
		s["flora"] = true
		if _pk.palm[i] == 1:
			s["palm"] = true
	elif i < _pk_start[4]:
		s["beach"] = true
	else:
		s["node"] = int(_pk.node[i - _pk_start[4]])
	_pk_made[i] = s
	return s


## The whole list `k` of PK_KINDS (making what no query has yet), once: then it is the list.
static func _pk_list(k: int) -> Array:
	_pk_lists.erase(PK_KINDS[k])
	var out: Array = []
	for i in range(_pk_start[k], _pk_start[k + 1]):
		out.append(_pk_solid(i))
	return out


## Drops the packed plan (another world, or reset_world). Lists still unmade from it are
## worked out again by whoever asks, as their world's no longer the one in force.
static func _pk_drop() -> void:
	if _pk.is_empty():
		return
	_pk = {}
	_pk_for = {}
	_pk_made = []
	_pk_lists = {}


## The grid of the plan's solids `from` to `to` (RUIN_CELL), as `_file` would fill it: [sorted
## cell keys, where each cell starts in the ids (and the end), the ids in filing order].
static func _pk_grid(c: PackedVector2Array, half: PackedVector2Array, from: int, to: int) -> Array:
	var cells := {}
	for i in range(from, to):
		var reach: float = half[i].length() + maxf(BODY_RADIUS, WALKER_RADIUS) + 0.01
		var at: Vector2 = c[i]
		var lo := _cell(at.x - reach, at.y - reach, RUIN_CELL)
		var hi := _cell(at.x + reach, at.y + reach, RUIN_CELL)
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var key := _pk_key(cx, cz)
				if not cells.has(key):
					cells[key] = []
				cells[key].append(i)
	var keys := PackedInt64Array(cells.keys())
	keys.sort()
	var starts := PackedInt32Array()
	var ids := PackedInt32Array()
	for key in keys:
		starts.append(ids.size())
		ids.append_array(PackedInt32Array(cells[key]))
	starts.append(ids.size())
	return [keys, starts, ids]


## Whether `plan` is a whole packed plan: every array there, of its type and length, the grids'
## cells sorted, their starts in order from 0 to the end, and every id inside its own lists.
static func _pk_fits(plan: Variant) -> bool:
	if not is_packed(plan):
		return false
	var p: Dictionary = plan
	var types := {"c": TYPE_PACKED_VECTOR2_ARRAY, "ax": TYPE_PACKED_VECTOR2_ARRAY, "half": TYPE_PACKED_VECTOR2_ARRAY,
		"y": TYPE_PACKED_FLOAT64_ARRAY, "palm": TYPE_PACKED_BYTE_ARRAY, "node": TYPE_PACKED_INT64_ARRAY,
		"ruin_cells": TYPE_PACKED_INT64_ARRAY, "ruin_starts": TYPE_PACKED_INT32_ARRAY, "ruin_ids": TYPE_PACKED_INT32_ARRAY,
		"node_cells": TYPE_PACKED_INT64_ARRAY, "node_starts": TYPE_PACKED_INT32_ARRAY, "node_ids": TYPE_PACKED_INT32_ARRAY}
	for k in types:
		if typeof(p.get(k)) != types[k]:
			return false
	var counts: PackedInt32Array = p.counts
	if counts.size() != PK_KINDS.size():
		return false
	var n := 0
	for k in counts:
		if k < 0:
			return false
		n += k
	if p.c.size() != n or p.ax.size() != n or p.half.size() != n or p.palm.size() != n \
			or p.y.size() != n * 2 or p.node.size() != counts[4]:
		return false
	var walls := n - counts[4]
	return _pk_grid_fits(p.ruin_cells, p.ruin_starts, p.ruin_ids, 0, walls) \
		and _pk_grid_fits(p.node_cells, p.node_starts, p.node_ids, walls, n)


static func _pk_grid_fits(cells: PackedInt64Array, starts: PackedInt32Array, ids: PackedInt32Array, lo: int, hi: int) -> bool:
	if starts.size() != cells.size() + 1 or starts[0] != 0 or starts[starts.size() - 1] != ids.size():
		return false
	var sorted_cells := cells.duplicate()
	sorted_cells.sort()
	var sorted_starts := starts.duplicate()
	sorted_starts.sort()
	if sorted_cells != cells or sorted_starts != starts:
		return false
	if ids.is_empty():
		return true
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	return sorted_ids[0] >= lo and sorted_ids[sorted_ids.size() - 1] < hi
