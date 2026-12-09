extends TestCase
## World stream: the holy well's rag tree (RuinKit._rag_tree) is a spreading thorn: each limb's
## tip forks into two twigs that reach on out and up, not straight up like candles. Puts the
## world back to Ashgrove.


func test_twigs_reach_out_and_up() -> void:
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var wells := Ruins.all().filter(func(r): return r.kind == "holy_well")
		check(not wells.is_empty(), "seed %d has a holy well" % s)
		for w in wells:
			var centre := Vector3.ZERO
			for p in RuinLayout.plan(w).pieces:
				if p.piece == "rag_tree":
					centre = RuinLayout.to_world(w, p.pos)
			var twigs := 0
			for part in RuinKit.parts(w):
				if part.name != "tree_twig":
					continue
				twigs += 1
				var xf: Transform3D = part.xform
				var up := xf.basis.y.normalized()
				var away := Vector2(xf.origin.x - centre.x, xf.origin.z - centre.z)
				check(up.y > 0.3 and up.y < 0.95, "seed %d: a twig climbs but leans (%.2f)" % [s, up.y])
				check(Vector2(up.x, up.z).dot(away) > 0.0, "seed %d: a twig reaches outward" % s)
			check_eq(twigs, 10, "two twigs on each of the five limbs")
	WorldGen.reset()
