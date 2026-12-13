extends TestCase
## Gameplay: the resource nodes you gather are solid (the last of the weekly review's "trees,
## boulders and wrecks": the scatter forest, the flora and the beach landmarks already were).
## The ash and pine you chop have a trunk, the stone outcrop you mine is a rock and the
## washed-up crate is a box: each stops a traveller, a walker and an arrow while it is live
## (MoveSolids.node_solids, from ResourceNodes.all(), the list the client draws). Emptied (a
## stump, rubble, loose planks) it is out of the way, and it is back in the way when it grows
## back. Scrub and the low pickings stay walk-over. Every node is still gathered from where its
## solid stops you. Puts the world back to Ashgrove.

## Islands to look over: the live v3 since the 3 December wipe, and v4 from 7 January.
const ISLANDS := [[1126, 3], [77, 4]]
const SOLID_KINDS := ["ash", "pine", "stone", "wreck_crate"]


## The first node of `kind` (and tier) on gentle ground with nothing else solid within `clear`
## metres, so a walk at it from -x meets it and nothing else.
func _lone(kind: String, tier: int = 1, clear: float = 6.0) -> Dictionary:
	for n in ResourceNodes.all():
		if str(n.kind) != kind or int(n.get("tier", 1)) != tier:
			continue
		var p: Vector3 = n.pos
		var c := Vector2(p.x, p.z)
		var lonely := true
		for s in MoveSolids.all():
			if s.get("node", -1) == int(n.id):
				continue
			if (s.c as Vector2).distance_to(c) < clear:
				lonely = false
				break
		if not lonely:
			continue
		var w := Terrain.height(p.x - 4.0, p.z)
		if absf(w - p.y) < 0.8 and absf(Terrain.height(p.x - 2.0, p.z) - p.y) < 0.5 and w > Terrain.water_level():
			return n
	return {}


func _walk_at(n: Dictionary, seconds: float = 3.0) -> Vector3:
	var b: Vector3 = n.pos
	var p := Vector3(b.x - 4.0, Terrain.height(b.x - 4.0, b.z), b.z)
	for i in int(seconds / GameConfig.TICK_DT):
		p = Movement.step(p, Vector2(1, 0), GameConfig.TICK_DT)
	return p


func test_trees_stones_and_crates_are_solid_and_the_rest_not() -> void:
	WorldGen.reset()
	MoveSolids.set_nodes_down([])
	var solid := 0
	for n in ResourceNodes.all():
		var box := MoveSolids.node_box(n)
		if str(n.kind) in SOLID_KINDS:
			solid += 1
			check(not box.is_empty(), "a %s is solid" % n.kind)
			check_eq(int(box.get("node", -1)), int(n.id), "and knows its node")
		else:
			check(box.is_empty(), "a %s is walked over" % n.kind)
	for k in ["scrub", "driftwood", "beach_stones", "kelp", "windfall"]:
		check(MoveSolids.node_box({"id": 0, "kind": k, "pos": Vector3.ZERO, "rot": 0.0, "scale": 1.0}).is_empty(), "%s is not solid" % k)
	check(solid > 50, "Ashgrove has trees and outcrops to gather (%d)" % solid)
	check_eq(MoveSolids.node_solids().size(), solid, "one solid each")
	var in_all := MoveSolids.all().filter(func(s): return s.has("node")).size()
	check_eq(in_all, solid, "and they are in the solids every body walks round")


## Each solid against the very parts NodeParts draws for a live node: a little inside what is
## drawn (you brush the bark or the rock, never stop short of it), and as tall.
func test_each_solid_is_as_big_as_drawn() -> void:
	var cases := [
		["ash", 1, "NodeTrunks"], ["pine", 1, "NodeTrunks"], ["ash", 2, "NodeTrunks"],
		["stone", 1, "NodeStones"], ["stone", 2, "NodeStones"], ["wreck_crate", 1, NodeParts.BOX_LAYER],
	]
	for c in cases:
		for rot in [0.0, 1.1]:
			var n := {"id": 3, "kind": c[0], "tier": c[1], "pos": Vector3(10, 2, 10), "rot": rot, "scale": 1.1}
			var box := MoveSolids.node_box(n)
			var part: Dictionary = {}
			for pp in NodeParts.parts(n):
				if str(pp.layer) == c[2]:
					part = pp
					break # the first is the trunk, the big stone, the crate's body
			check(not part.is_empty(), "%s tier %d draws a %s" % [c[0], c[1], c[2]])
			if part.is_empty() or box.is_empty():
				continue
			var xf: Transform3D = part.xform
			var ax: Vector2 = box.ax
			var across := Vector2(-ax.y, ax.x)
			var drawn := Vector2.ZERO # half the drawn part, along and across the solid's axes
			var top := -INF
			# NodeProps' meshes: the trunk a cylinder 0.36 round at its foot and 2.8 tall, the
			# stone a sphere 0.5 round, the crate a unit box. Sample the box round each.
			var m := Vector3(0.36, 1.4, 0.36) if c[2] == "NodeTrunks" else Vector3(0.5, 0.5, 0.5)
			for i in 8:
				var w := xf * ((Vector3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1)) * 2.0 - Vector3.ONE) * m)
				var rel := Vector2(w.x - 10.0, w.z - 10.0)
				drawn = Vector2(maxf(drawn.x, absf(rel.dot(ax))), maxf(drawn.y, absf(rel.dot(across))))
				top = maxf(top, w.y)
			if c[2] == "NodeStones": # a sphere: its outline is the ellipse, not the box round it
				var bt := xf.basis.transposed()
				drawn = Vector2((bt * Vector3(ax.x, 0, ax.y)).length(), (bt * Vector3(across.x, 0, across.y)).length()) * 0.5
			var half: Vector2 = box.half
			var tag := "%s tier %d turned %.1f" % [c[0], c[1], rot]
			# A crate's box is the ellipse inside its stretched, turned body: less of the turned
			# outline than a trunk's or a rock's of theirs.
			var least := 0.6 if c[2] == NodeParts.BOX_LAYER else 0.7
			check(half.x < drawn.x and half.x > drawn.x * least, "%s: inside the drawn width (%.2f vs %.2f)" % [tag, half.x, drawn.x])
			check(half.y < drawn.y and half.y > drawn.y * least, "%s: and depth (%.2f vs %.2f)" % [tag, half.y, drawn.y])
			check_near(float(box.y1), top, 0.06, "%s: its top is the drawn top" % tag)
			check(float(box.y1) - 2.0 > MoveSolids.RUIN_MIN_TALL, "%s: too tall to step over" % tag)


func test_you_stop_at_a_tree_node_and_walk_over_its_stump() -> void:
	WorldGen.reset()
	MoveSolids.set_nodes_down([])
	var n := _lone("ash")
	check(not n.is_empty(), "Ashgrove has a lone ash node on gentle ground")
	if n.is_empty():
		return
	var b: Vector3 = n.pos
	var box := MoveSolids.node_box(n)
	var p := _walk_at(n)
	check(p.x < b.x or absf(p.z - b.z) > 0.3, "you go round the trunk, not through it (%s vs %s)" % [p, b])
	check(not MoveSolids.overlaps(box, MoveSolids.push_out(b)), "a body in a trunk is put outside it")
	check(MoveSolids.near(b).has(box), "a body by the tree finds it in its cell")
	MoveSolids.set_node_down(int(n.id), true)
	check(MoveSolids.push_out(b).distance_to(b) < 0.001, "chopped down, its stump is stepped over")
	check(not MoveSolids.near(b).has(box), "and it is out of everybody's cells")
	var through := _walk_at(n, 1.5)
	check(through.x > b.x + 1.0, "you walk straight over the stump (%.2f past)" % (through.x - b.x))
	MoveSolids.set_node_down(int(n.id), false)
	var out := Movement.step(b, Vector2.ZERO, GameConfig.TICK_DT)
	check(not MoveSolids.overlaps(box, out), "grown back on you, you are stepped out of it")
	MoveSolids.set_nodes_down([int(n.id)])
	check(MoveSolids.push_out(b).distance_to(b) < 0.001, "the login list empties it too")
	MoveSolids.set_nodes_down([])
	check(MoveSolids.push_out(b).distance_to(b) > 0.1, "and refills it")


func test_an_outcrop_stops_you_until_it_is_mined_out() -> void:
	WorldGen.reset()
	MoveSolids.set_nodes_down([])
	var n := _lone("stone")
	check(not n.is_empty(), "Ashgrove has a lone outcrop")
	if n.is_empty():
		return
	var b: Vector3 = n.pos
	var box := MoveSolids.node_box(n)
	var p := _walk_at(n)
	check(not MoveSolids.overlaps(box, p), "walking at a rock you end outside it")
	check(p.x < b.x or absf(p.z - b.z) > 0.6, "round it, not through it")
	MoveSolids.set_node_down(int(n.id), true)
	var through := _walk_at(n, 1.5)
	check(through.x > b.x + 1.0, "mined out, you walk over the rubble (%.2f past)" % (through.x - b.x))
	MoveSolids.set_nodes_down([])


func test_an_arrow_stops_at_a_tree_node_but_not_its_stump() -> void:
	WorldGen.reset()
	MoveSolids.set_nodes_down([])
	var n := _lone("pine")
	check(not n.is_empty(), "Ashgrove has a lone pine node")
	if n.is_empty():
		return
	var b: Vector3 = n.pos
	var from := Vector3(b.x - 6.0, b.y, b.z) # an archer level with its foot
	var d := ArrowPath.stop(from, atan2(1.0, 0.0), 12.0)
	check(d < 6.0, "an arrow stops at the trunk (%.2f)" % d)
	MoveSolids.set_node_down(int(n.id), true)
	var d2 := ArrowPath.stop(from, atan2(1.0, 0.0), 12.0)
	check(d2 > 6.0, "chopped down, an arrow flies over the stump (%.2f)" % d2)
	MoveSolids.set_nodes_down([])


## Walking straight at any node stops you inside its gather reach, so walking up is enough; and
## no live node stands on a spawn or a landing beach.
func test_every_node_is_gathered_from_where_it_stops_you_and_spawns_stay_free() -> void:
	MoveSolids.set_nodes_down([])
	var worlds := [[]] + ISLANDS
	for spec in worlds:
		if spec.is_empty():
			WorldGen.reset()
		else:
			WorldGen.configure(int(spec[0]), 3000.0, int(spec[1]))
		var worst := 0.0
		var count := 0
		for n in ResourceNodes.all():
			var r := MoveSolids.node_reach(n)
			if r > 0.0:
				count += 1
			worst = maxf(worst, r)
		check(count > 20, "%s: solid nodes (%d)" % [spec, count])
		check(worst < ResourceNodes.GATHER_RANGE - 0.3, "%s: the widest stops you %.2f m out, inside the %.1f m reach" % [spec, worst, ResourceNodes.GATHER_RANGE])
		var nodes := MoveSolids.node_solids()
		var places: Array = [WorldGen.spawn_point()]
		if not spec.is_empty():
			for l in WorldGen.landings():
				places.append(Vector3(l.x, Terrain.height(l.x, l.y), l.y))
		for p in places:
			for s in nodes:
				check(not MoveSolids.overlaps(s, p), "%s: no node stands on a spawn or landing (%s)" % [spec, p])
	WorldGen.reset()
