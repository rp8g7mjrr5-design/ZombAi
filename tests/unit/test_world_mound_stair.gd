extends TestCase
## World stream: the timber stair from a v4 bailey's back gate up the mound to its motte's
## (RuinParts._mound_stair, IslandGen's clearing round it): it reaches both gates, lies in the
## slope, stays clear of the scenery, and you can walk it. Puts the world back to Ashgrove.


func _yards() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "motte_bailey")


## `p` in the yard's own frame.
func _local(y: Dictionary, p: Vector3) -> Vector2:
	return Vector2(p.x - y.pos.x, p.z - y.pos.z).rotated(float(y.rot))


## Whether `p` (in the yard's frame) is on the stair, `wide` metres either side of its middle.
func _on_stair(p: Vector2, wide: float) -> bool:
	return absf(p.x) < wide and p.y < -RuinLayout.BAILEY_RING and p.y > -RuinLayout.BAILEY_RING - RuinLayout.MOUND_STAIR


## The drawn ground at (x, z), from the client's own mesh of the 8 m round it.
func _drawn(x: float, z: float) -> float:
	var half := WorldGen.half_size()
	var c := TerrainMesh.CELL * 2.0 # an even cell, so the split of each square is the world's own
	var x0 := floorf((x + half) / c) * c - half
	var z0 := floorf((z + half) / c) * c - half
	var tris: PackedVector3Array = TerrainMesh.chunk_arrays(x0, z0, 2)[Mesh.ARRAY_VERTEX]
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, 500.0, z), Vector3.DOWN, tris[i], tris[i + 1], tris[i + 2])
		if hit != null:
			return hit.y
	return -INF


func test_gate_to_gate() -> void:
	check_eq(RuinParts.DRAWN_CELL, TerrainMesh.CELL, "the stair reads the grid the ground is drawn on")
	check_near(RuinLayout.BAILEY_RING + RuinLayout.MOUND_STAIR + RuinLayout.MOTTE_RING, IslandGen.BAILEY_OUT, 0.5, "it spans the two rings")
	for s in [1126, 7, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for y in _yards():
			var count := {}
			var highest := -INF
			var most := 0.0
			for p in RuinKit.parts(y):
				var at: Vector3 = p.xform.origin
				var l := _local(y, at)
				if not str(p.name).begins_with("stair_"):
					continue
				count[p.name] = count.get(p.name, 0) + 1
				check(p.color.s < 0.45 and p.color.v > 0.1, "the %s is a muted natural" % p.name)
				check(_on_stair(l, 1.6), "seed %d: the %s is on the way up (%s)" % [s, p.name, l])
				highest = maxf(highest, at.y - float(y.pos.y))
				if p.name == "stair_tread":
					var top := at.y + RuinParts.STAIR_THICK * 0.5
					var proud := top - Terrain.height(at.x, at.z)
					most = maxf(most, proud)
					check(proud > 0.05 and proud < 0.5, "seed %d: a tread lies in the slope (%.2f m proud)" % [s, proud])
					check(top > _drawn(at.x, at.z) + 0.04, "seed %d: and never under the ground you see" % s)
					check(MoveSolids.ruin_part_box(p).is_empty(), "a tread stops nobody")
				elif p.name == "stair_rope":
					check(MoveSolids.ruin_part_box(p).is_empty(), "nor does the slack rope")
				elif p.name == "stair_post":
					check(absf(l.x) > 1.2, "the posts leave the way open")
			check(int(count.get("stair_tread", 0)) >= 18, "seed %d: a flight of treads (%s)" % [s, count])
			check(int(count.get("stair_post", 0)) >= 12 and int(count.get("stair_rope", 0)) >= 8, "seed %d: posts and ropes (%s)" % [s, count])
			check(highest > 3.5, "seed %d: it climbs to the keep (%.1f m)" % [s, highest])
			print("[mound_stair] seed %d: treads up to %.2f m over the ground walked on" % [s, most])
	WorldGen.reset()


func test_you_can_walk_up_it() -> void:
	for s in [1126, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for y in _yards():
			var at := RuinLayout.to_world(y, Vector2(0.0, -RuinLayout.BAILEY_RING + 1.0))
			var up := RuinLayout.to_world(y, Vector2(0.0, -1.0)) - (y.pos as Vector3)
			up.y = 0.0
			for i in int((RuinLayout.MOUND_STAIR + 2.5) / 0.15):
				at += up.normalized() * 0.15
				at.y = Terrain.height(at.x, at.z)
				at = MoveSolids.push_out(at, MoveSolids.WALKER_RADIUS)
			var l := _local(y, at)
			check(l.y < -RuinLayout.BAILEY_RING - RuinLayout.MOUND_STAIR - 1.0, "seed %d: from the yard into the keep's ring (%s)" % [s, l])
	WorldGen.reset()


## Up the stair and down again on the server's own step (settle), `x` metres off its middle: the
## feet rest on every tread they cross, never in it, never over it, and never jolt.
func test_your_feet_are_on_the_treads() -> void:
	for s in [1126, 7, 42]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		for y in _yards():
			var treads := RuinKit.parts(y).filter(func(p): return p.name == "stair_tread")
			for x: float in [-0.7, 0.0, 0.7]:
				for way: float in [1.0, -1.0]:
					var from := -RuinLayout.BAILEY_RING + 1.0 if way > 0.0 else -RuinLayout.BAILEY_RING - RuinLayout.MOUND_STAIR - 1.0
					var at := RuinLayout.to_world(y, Vector2(x, from))
					var up := RuinLayout.to_world(y, Vector2(x, from - way)) - at
					up.y = 0.0
					var met := {}
					var jolt := 0.0
					var off := 0.0
					for i in int((RuinLayout.MOUND_STAIR + 2.0) / 0.1):
						var next := MoveSolids.settle(at + up * 0.1, at.y)
						jolt = maxf(jolt, absf(next.y - at.y))
						at = next
						off = maxf(off, absf(MoveSolids.off_ground(at)))
						for k in treads.size():
							var p: Transform3D = treads[k].xform
							var l := p.affine_inverse() * at # the tread's own frame, a unit box
							if absf(l.x) < 0.5 and absf(l.z) < 0.3:
								met[k] = true
								var deep := (0.5 - l.y) * RuinParts.STAIR_THICK
								check(absf(deep) < 0.09, "seed %d, %.1f m off the middle: feet on the tread, not %.2f m in it" % [s, x, deep])
					check(met.size() >= treads.size() - 1, "seed %d: it crossed the flight (%d of %d)" % [s, met.size(), treads.size()])
					check(jolt < 0.4, "seed %d: no jolt on the way (%.2f m)" % [s, jolt])
					check(off < 0.01, "seed %d: and nobody floats (%.2f m)" % [s, off])
	WorldGen.reset()


func test_you_can_step_on_and_off_its_side() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	for y in _yards():
		for z in range(2, 20, 3):
			var foot := RuinLayout.to_world(y, Vector2(1.2, -RuinLayout.BAILEY_RING - z))
			var on := RuinLayout.to_world(y, Vector2(0.9, -RuinLayout.BAILEY_RING - z))
			var top := MoveSolids.floor_at(on, foot.y)
			check(top > -INF, "a step up from the slope beside it, %d m up" % z)
			check_eq(MoveSolids.floor_at(foot, foot.y + 2.0), -INF, "and beside it you stand on the hill")
			check_eq(MoveSolids.floor_at(on, top - MoveSolids.STEP_UP - 0.1), -INF, "never lifted onto it from far below")
	WorldGen.reset()
	check_eq(MoveSolids.floor_at(Vector3(300.0, 90.0, 300.0), 90.0), -INF, "Ashgrove has none")


func test_nothing_grows_on_it() -> void:
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var yards := _yards()
		check_eq(WorldGen.clear_sites().size(), WorldGen.ruin_sites().size() + yards.size(), "a clearing for each stair")
		for y in yards:
			for z in range(1, 22):
				var w := RuinLayout.to_world(y, Vector2(0.0, -RuinLayout.BAILEY_RING - float(z)))
				check(RuinLayout.is_bare(w.x, w.z), "seed %d: no grass %d m up" % [s, z])
			var things := {"tree": ForestScatter.scatter(), "flora": FloraSpots.spots(), "node": ResourceNodes.all()}
			for what in things:
				for it in things[what]:
					if Vector2(it.pos.x - y.pos.x, it.pos.z - y.pos.z).length_squared() < 1600.0:
						check(not _on_stair(_local(y, it.pos), 2.2), "seed %d: no %s on the stair" % [s, what])
	WorldGen.reset()


func test_older_islands_have_no_clearings() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check_eq(WorldGen.clear_sites(), WorldGen.ruin_sites(), "version 3 is frozen")
	WorldGen.reset()
	check(WorldGen.clear_sites().is_empty(), "nor has Ashgrove")
