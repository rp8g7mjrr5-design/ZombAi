class_name MoveSolids
## Building 1: movement solids (base building plan, "Two gaps to close first": nothing blocked
## movement; `WorldSolids` is only the camera's). Bodies on foot, players and the Zombai alike,
## now walk round what stands in the world instead of through it: every workbench (the spawn
## one and each one a player set down, Benches.placed) and every piece built (Building 3,
## BuildPieces.placed). Foundations, floors and roofs are also tops: a body whose feet are
## within STEP_UP of one steps up and stands on it (`settle`), so you walk up onto your hut's
## floor; from lower down (a foundation's high side on a slope) it is a wall. And the ruins:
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
## Ruin parts you get past although they are drawn: the plague hamlet's door boards are rotten
## and give as you shoulder in (a boarded cottage is the only way to the body inside).
const RUIN_GIVES := ["door_board"]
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


## Every solid in the world now: rebuilt only when the bench list or the world changes.
static func all() -> Array:
	_refresh()
	_refresh_ruins()
	_refresh_nodes()
	if _all_ruins_for != _ruins_filed_for or not is_same(_all_from, _all):
		_all_from = _all
		_all_ruins_for = _ruins_filed_for
		_all_with_ruins = _all + ruin_solids() + tree_solids() + flora_solids() + beach_solids() + node_solids()
	return _all_with_ruins


## The world's slow solids as one Dictionary, for the client's world file (WorldCache, Basics 3):
## the ruins' walls (about 0.4 s on a 3 km v4 island, 0.15 s on v3: every part of every set
## piece and bridge walked through `ruin_part_box`) and the resource nodes' trunks and rocks
## (about 35 ms). The forest's, the flora's and the beach's are quick from their own cached
## rolls and stay worked out here. Pure data from the world's roll, so the file's `solids_id`
## (whose reach takes in this script and everything it reads) keys it.
static func world_plan() -> Dictionary:
	return {"ruins": ruin_solids(), "nodes": node_solids()}


## Takes a `world_plan()` read back from the world file as the world in force's, so a return
## landing never walks the ruins again. False (and nothing changed) unless it is whole.
static func set_world_plan(plan: Variant) -> bool:
	if not plan is Dictionary:
		return false
	var p: Dictionary = plan
	if not p.get("ruins") is Array or not p.get("nodes") is Array:
		return false
	var cfg := WorldGen.config()
	_ruins = p.ruins
	_ruins_for = cfg
	_nodes = p.nodes
	_nodes_for = cfg
	# Filed afresh from these lists on the next query, and `all()` joins them again.
	_ruins_filed_for = {}
	_nodes_filed_for = {}
	_all_ruins_for = {}
	return true


## Forgets every world's solids (the client's world-file tests: the next query works them out,
## or takes them from `set_world_plan`, anew).
static func reset_world() -> void:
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
	var near: Array = _grid.get(_cell(p.x, p.z), [])
	var walls: Array = _ruin_grid.get(_cell(p.x, p.z, RUIN_CELL), []) + _node_grid.get(_cell(p.x, p.z, RUIN_CELL), [])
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
	var out: Array = _grid.get(_cell(p.x, p.z), []) + _ruin_grid.get(_cell(p.x, p.z, RUIN_CELL), [])
	if nodes:
		_refresh_nodes()
		for s in _node_grid.get(_cell(p.x, p.z, RUIN_CELL), []):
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
					out.append_array((_grid if size == CELL else _ruin_grid).get(kk[1], []))
					if size == RUIN_CELL:
						for s in _node_grid.get(kk[1], []):
							if not is_down(s):
								out.append(s)
	return out


## Every ruin part that stands in the way, as a solid (see RUIN_MIN_TALL), for the world in
## force: none on Ashgrove. Built once a world from RuinParts (the same parts RuinKit draws).
static func ruin_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _ruins_for:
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
	if y0 > ground + BODY_HEIGHT + 1.0:
		return {} # high overhead (a roof, an upper floor): nothing a body on the ground meets
	return {"c": c, "ax": ax, "half": half, "y0": y0, "y1": y1, "top": false, "ruin": true}


## Every tree trunk of the scatter forest, as a solid ({..., "tree": true}), for the world in
## force: worked out once a world from the same roll the client draws (ForestScatter.scatter).
static func tree_solids() -> Array:
	var cfg := WorldGen.config()
	if cfg != _trees_for:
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
		_beach_for = cfg
		_beach = []
		for b in BeachGen.all():
			for lm in b.landmarks:
				for part in BeachLandmarks.parts(lm, b):
					var s := beach_part_box(part)
					if not s.is_empty():
						_beach.append(s)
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

