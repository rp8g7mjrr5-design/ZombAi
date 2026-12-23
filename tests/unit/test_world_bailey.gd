extends TestCase
## World stream: generator v4's bailey (IslandGen.BAILEY, RuinLayout.bailey): the staked yard at an
## old motte's foot. Both gates open, the motte's own gate facing it, and nothing else on the
## island moved for it. Puts the world back to Ashgrove.

const SEEDS := [1126, 7, 42, 2026, 31337] ## the islands CI checks


func _of(kind: String) -> Array:
	return Ruins.all().filter(func(r): return r.kind == kind)


func test_version_three_has_none() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_of("motte_bailey").is_empty(), "version 3 is frozen")
	WorldGen.reset()


func test_a_yard_at_the_mounds_foot() -> void:
	for s in SEEDS:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0)
		var mottes := _of("old_motte")
		var yards := _of("motte_bailey")
		check_eq(yards.size(), mottes.size(), "seed %d: every motte has its bailey" % s)
		var all := Ruins.all()
		for i in yards.size():
			var y: Dictionary = yards[i]
			var m: Dictionary = mottes[i]
			check_eq(int(y.grade), 1, "the yard is the easy half")
			check(int(y.id) >= all.size() - yards.size(), "seed %d: placed last, so no other site moved" % s)
			var c := Vector2(m.pos.x, m.pos.z)
			var p := Vector2(y.pos.x, y.pos.z)
			check_near(p.distance_to(c), IslandGen.BAILEY_OUT, 0.01, "seed %d: at the mound's foot" % s)
			check(float(m.pos.y) - float(y.pos.y) > 2.5, "seed %d: the keep looks down on it (%.1f m)" % [s, float(m.pos.y) - float(y.pos.y)])
			# The yard is flat, and the mound's top is still whole.
			for k in 12:
				var u := Vector2.from_angle(TAU * k / 12.0)
				var q := p + u * RuinLayout.BAILEY_RING
				check_near(Terrain.height(q.x, q.y), float(y.pos.y), 0.05, "seed %d: the yard is level" % s)
				var t := c + u * RuinLayout.MOTTE_RING
				check_near(Terrain.height(t.x, t.y), float(m.pos.y), 0.05, "seed %d: the mound's top is untouched" % s)
			# The two gates face each other.
			var up := RuinLayout.to_world(m, Vector2(0.0, 1.0)) - Vector3(m.pos)
			var back := RuinLayout.to_world(y, Vector2(0.0, -1.0)) - Vector3(y.pos)
			var to_yard := (p - c).normalized()
			check(Vector2(up.x, up.z).normalized().dot(to_yard) > 0.99, "seed %d: the motte's gate faces the yard" % s)
			check(Vector2(back.x, back.z).normalized().dot(-to_yard) > 0.99, "seed %d: the yard's back gate faces the mound" % s)
			# The way up from the yard is a climb, not a wall.
			var steepest := 0.0
			for d in range(12, 32):
				var a := c + to_yard * float(d)
				var b := c + to_yard * float(d + 1)
				steepest = maxf(steepest, absf(Terrain.height(a.x, a.y) - Terrain.height(b.x, b.y)))
			check(steepest < 1.0, "seed %d: walkable up to the keep (%.2f m a metre)" % [s, steepest])
			check(WorldGen.road_distance(p.x, p.y) > float(y.radius), "seed %d: no road through it" % s)
	WorldGen.reset()


func test_stakes_two_gates_and_its_loot() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	for y in _of("motte_bailey"):
		var kinds := []
		for l in RuinLayout.loot_spots(y):
			kinds.append(l.kind)
			check(Vector2(l.pos.x - y.pos.x, l.pos.z - y.pos.z).length() < RuinLayout.BAILEY_RING, "%s inside the stakes" % l.kind)
		kinds.sort()
		check_eq(kinds, ["body", "chest", "crate", "sack"], "the hall's chest, the stable's stores, the gate's last guard")
		var posts := 0
		for p in RuinKit.parts(y):
			check(p.color.s < 0.45 and p.color.v > 0.1, "the bailey's %s is a muted natural" % p.name)
			var local := Vector2(p.xform.origin.x - y.pos.x, p.xform.origin.z - y.pos.z).rotated(float(y.rot))
			if p.name == "gate_post":
				posts += 1
			elif p.name == "stake" or p.name == "palisade_rail":
				check(absf(local.x) > 1.3, "nothing across either gate (%s at %s)" % [p.name, local])
		check_eq(posts, 4, "two gates, two posts each")
	WorldGen.reset()


func test_nothing_stands_in_anything_else() -> void:
	for s in 60:
		var plan := RuinLayout.bailey(s + 1)
		var fps := []
		for p in plan.pieces:
			if p.has("size"):
				var fp := {"pos": p.pos, "rot": p.rot, "half": (p.size as Vector2) * 0.5}
				check(RuinLayout._fits(fp, fps, 1.0, RuinLayout.BAILEY_RING - 0.6), "layout %d: the %s has its room" % [s, p.piece])
				fps.append(fp)
		for p in plan.pieces:
			if p.piece in ["well", "firering", "spear_rack"]:
				for fp in fps:
					check(not RuinLayout._in_rect(fp, p.pos, 1.0), "layout %d: the %s stands clear" % [s, p.piece])
				check(absf(p.pos.x) > 2.0, "layout %d: the %s is off the way through" % [s, p.piece])


func test_same_seed_same_bailey() -> void:
	check_eq(RuinLayout.bailey(42), RuinLayout.bailey(42), "deterministic")
	check(str(RuinLayout.bailey(42)) != str(RuinLayout.bailey(43)), "another seed lays it out differently")
	for item in range(20):
		var rng := RandomNumberGenerator.new()
		rng.seed = item
		check(not Loot.roll(1, "crate", rng, "motte_bailey").is_empty(), "its crates hold something")
