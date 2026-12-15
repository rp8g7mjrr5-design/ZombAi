extends TestCase
## Basics 3, the rest of the draw in about a second: drawing the ruins on a returning player's
## landing laid every set piece out part by part again (RuinParts, about 0.25 s of a 3 km v4
## island), because the island's file kept their solids but not their draw. Now RuinKit draws
## from a plan (`RuinKit.world_plan`: each ruin's and bridge's instance buffers) that WorldCache
## keeps in the island's file. The plan must draw exactly what the old build drew, a plan that
## doesn't fit must never be drawn from, and the file must give it back whole.

const DIR := "user://test_ruin_plan"


func test_the_plan_draws_what_the_old_build_drew() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var root := RuinKit.build()
	check_eq(String(root.name), RuinKit.NODE_NAME, "the same root node")
	var ruins := 0
	var drawn := 0
	var parts := 0
	for r in Ruins.all():
		var node := root.get_node_or_null("Ruin%d" % int(r.id))
		if not RuinLayout.has_plan(str(r.kind)):
			check(node == null, "%s has no set piece, so nothing is drawn" % r.kind)
			continue
		ruins += 1
		check(node != null, "ruin %d (%s) is drawn" % [r.id, r.kind])
		if node == null:
			continue
		check_eq(str(node.get_meta("kind")), str(r.kind), "ruin %d keeps its kind" % r.id)
		var lay := RuinKit.layout(r) # the old build's instances, by layer
		var spins := RuinKit.spin_layout(r)
		check_eq(node.get_child_count(), lay.size() + spins.size(), "ruin %d: one node a layer and one a set of sails, as before" % r.id)
		for key in lay:
			var mmi := node.get_node_or_null(NodePath(key)) as MultiMeshInstance3D
			check(mmi != null, "ruin %d %s: drawn" % [r.id, key])
			if mmi == null:
				continue
			check(mmi.multimesh.buffer == Chunks.instance_buffer(lay[key]), "ruin %d %s: the same parts in the same slots" % [r.id, key])
			check_eq(mmi.visibility_range_end, RuinKit.FAR_RANGE if key.ends_with("Far") else RuinKit.NEAR_RANGE, "ruin %d %s: drawn as far as before" % [r.id, key])
			check(mmi.multimesh.mesh != null, "ruin %d %s: on a kit mesh" % [r.id, key])
			drawn += mmi.multimesh.instance_count
		var sails := node.get_children().filter(func(c): return c is MillSails)
		check_eq(sails.size(), spins.size(), "ruin %d: as many turning sails as before" % r.id)
		for i in mini(sails.size(), spins.size()):
			var s: MillSails = sails[i]
			check(s.position == spins[i].pivot, "ruin %d: the sails turn about the same point" % r.id)
			check(is_equal_approx(s.phase, float(int(spins[i].seed) % 997) * 0.37), "ruin %d: and start at the same turn" % r.id)
			for key in spins[i].layers:
				var mmi := s.get_node_or_null(NodePath(key)) as MultiMeshInstance3D
				check(mmi != null and mmi.multimesh.buffer == Chunks.instance_buffer(spins[i].layers[key]), "ruin %d sails %s: the same parts" % [r.id, key])
				if mmi != null:
					drawn += mmi.multimesh.instance_count
		parts += RuinKit.parts(r).size()
	check(ruins > 3, "this island has set pieces to draw (%d)" % ruins)
	check_eq(drawn, parts, "every part of every set piece is drawn once")
	var bridges := WorldGen.bridges()
	var bnode := root.get_node_or_null("Bridges")
	check_eq(bnode != null, not bridges.is_empty(), "a Bridges node exactly when the island has bridges")
	if bnode != null:
		check_eq(bnode.get_child_count(), bridges.size(), "one node a bridge")
		for i in bridges.size():
			var count := 0
			for c in bnode.get_child(i).get_children():
				count += (c as MultiMeshInstance3D).multimesh.instance_count
			check_eq(count, RuinKit.bridge_parts(bridges[i]).size(), "bridge %d: every part drawn" % i)
	root.free()
	check(is_same(RuinKit.world_plan(), RuinKit.world_plan()), "planned once a world")
	_end()


func test_one_ruin_alone_still_builds() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	for r in Ruins.all():
		var n := RuinKit.build_ruin(r)
		if not RuinLayout.has_plan(str(r.kind)):
			check(n == null, "%s: no set piece, no node" % r.kind)
			continue
		check(n != null and String(n.name) == "Ruin%d" % int(r.id), "ruin %d builds on its own" % r.id)
		n.free()
	_end()


func test_a_plan_that_does_not_fit_is_never_drawn_from() -> void:
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget()
	var good := RuinKit.world_plan()
	check(RuinKit.plan_fits(good), "a fresh plan fits")
	var a_layer: String = (good.ruins[0].layers as Dictionary).keys()[0]
	for case in ["a ruin short", "a ruin swapped", "a part short", "a stranger layer", "no bridges", "a bridge too many", "not a plan"]:
		var bad: Variant = good.duplicate(true)
		match case:
			"a ruin short":
				(bad.ruins as Array).pop_back()
			"a ruin swapped":
				bad.ruins[0].id = int(bad.ruins[0].id) + 1000
			"a part short":
				var buf: PackedFloat32Array = bad.ruins[0].layers[a_layer]
				buf.resize(buf.size() - 3)
				bad.ruins[0].layers[a_layer] = buf
			"a stranger layer":
				bad.ruins[0].layers["RuinGlass"] = bad.ruins[0].layers[a_layer]
			"no bridges":
				bad.erase("bridges")
			"a bridge too many":
				(bad.bridges as Array).append({})
			"not a plan":
				bad = [1, 2, 3]
		check(not RuinKit.set_world_plan(bad), "%s: not taken" % case)
		check(is_same(RuinKit.world_plan(), good), "%s: the good plan stays" % case)
	WorldGen.configure(8, 1050.0, WorldGen.ISLAND_FINDS)
	check(not RuinKit.set_world_plan(good), "another island's ruins are never drawn here")
	check(RuinKit.set_world_plan(RuinKit.plan()), "but its own plan fits")
	_end()


func test_the_ruins_come_back_from_the_file() -> void:
	_wipe_dir()
	WorldCache.dir = DIR
	WorldCache.force_enabled = true
	WorldGen.configure(7, 1050.0, WorldGen.ISLAND_FINDS)
	_forget_all()
	check_eq(WorldCache.warm(), "rolled", "first landing rolls the island")
	var planned := RuinKit.world_plan().duplicate(true)
	check(not (planned.ruins as Array).is_empty(), "(this island has ruins)")
	_forget_all()
	check_eq(WorldCache.warm(), "file", "second landing reads the file")
	check(WorldCache.ruins_read, "and the ruins came with it")
	check(RuinKit.world_plan() == planned, "exactly as planned")
	var root := RuinKit.build()
	check(RuinParts._parts.is_empty(), "drawing them laid out no ruin again")
	root.free()
	check(RuinKit.plan() == planned, "and the very plan a fresh roll gives")
	# A file from before the ruins were kept still gives the island; they're planned once and
	# written back.
	var data: Dictionary = WorldCache.read_data(WorldCache.path())
	data.erase("ruin_plan")
	check(WorldCache.write_data(WorldCache.path(), data), "the edited file is written")
	_forget_all()
	check_eq(WorldCache.warm(), "file", "an older file: the island is still read from it")
	check(WorldCache.country_read, "the country dressing still came from it")
	check(not WorldCache.ruins_read, "but there were no ruins in it")
	check(RuinKit.world_plan() == planned, "so they are planned fresh, the same")
	var back: Dictionary = WorldCache.read_data(WorldCache.path())
	check(back.get("ruin_plan") == planned, "and written back, so the next landing reads them")
	WorldCache.force_enabled = false
	WorldCache.dir = WorldCache.DIR
	_wipe_dir()
	_forget_all()
	_end()


func _forget() -> void:
	RuinKit.reset_world_plan()
	RuinParts._parts = {}
	RuinParts._parts_for = {}


## Drops every cache WorldCache fills, so the next warm() has to roll or read.
func _forget_all() -> void:
	BeachGen.reset()
	ResourceNodes.reset()
	ForestScatter._cache_key = []
	FloraSpots._built_for = {}
	CoastDress._built_for = {}
	NodeParts._world_for = {}
	FloraParts._ranked_for = {}
	WorldSolids.reset()
	NodeProps.reset_world_plan()
	Flora.reset_world_plan()
	WorldBuilder.reset_scatter_world_plan()
	RoadRuts.reset_world_plan()
	FieldWalls.reset_world_plan()
	FieldWalls._cache_key = ""
	CountryDressing.reset_world_plan()
	CountryDressing._cache_key = ""
	_forget()
	var cfg := WorldGen.config()
	WorldGen.configure(int(cfg.seed), float(cfg.size_m), int(cfg.gen_version))


func _wipe_dir() -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for n in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, n])
	DirAccess.remove_absolute(DIR)


func _end() -> void:
	_forget()
	WorldGen.reset()
