extends TestCase
## World stream: generator v4's beacon tower on a cliff headland (IslandGen.BEACON,
## RuinLayout.beacon_tower, RuinKit._beacon): grade 2, on the map, near a cliff coast, its
## door turned inland, tall enough to see along the shore; version 3 has none. Puts the world
## back to Ashgrove.


func _beacons() -> Array:
	return Ruins.all().filter(func(r): return r.kind == "beacon_tower")


func test_version_three_has_no_beacon() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(_beacons().is_empty(), "the live island has no beacon tower")
	WorldGen.reset()


func test_version_four_puts_a_beacon_over_the_cliffs() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		Terrain.height(0.0, 0.0) # build the island
		var L: Dictionary = WorldGen._L
		var bs := _beacons()
		check_eq(bs.size(), 1, "seed %d has a beacon tower" % s)
		for b in bs:
			check_eq(int(b.grade), 2, "a beacon tower is grade 2")
			var p := Vector2(b.pos.x, b.pos.z)
			var sh := IslandGen.shape(L, p.x, p.y)
			check(sh >= 0.93 and sh <= 0.975, "seed %d: it stands near the coast (shape %.3f)" % [s, sh])
			check(IslandGen.cliff(L, p.x, p.y) >= 0.55, "seed %d: on a cliff coast, not a beach" % s)
			# It stands on a knoll over the shore: well above the land round its foot, the sea close.
			var out := (p - (L.center as Vector2)).normalized()
			var foot := p + out * 45.0
			check(float(b.pos.y) - Terrain.height(foot.x, foot.y) > 5.0, "seed %d: on a knoll (%.1f m over its foot)" % [s, float(b.pos.y) - Terrain.height(foot.x, foot.y)])
			check(absf(Terrain.height(p.x, p.y) - float(b.pos.y)) < 0.3, "seed %d: the tower's pad is the knoll's top" % s)
			var sea := INF
			for k in 40:
				var q := p + out * float(k * 5)
				if Terrain.height(q.x, q.y) < WorldGen.KINGDOM_WATER:
					sea = k * 5.0
					break
			check(sea < 130.0, "seed %d: the sea is close below (%.0f m)" % [s, sea])
			# The door (the pad's +z) points inland.
			var door := Vector2(sin(float(b.rot)), cos(float(b.rot)))
			check(door.dot(((L.center as Vector2) - p).normalized()) > 0.99, "seed %d: its door faces inland" % s)
	WorldGen.reset()


func test_a_beacon_is_tall_muted_and_looted() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var b: Dictionary = _beacons()[0]
	var ps := RuinKit.parts(b)
	var top := -INF
	for p in ps:
		var o: Vector3 = p.xform.origin
		top = maxf(top, o.y - b.pos.y)
		check(p.color.s < 0.45 and p.color.v > 0.12, "the beacon's %s is a muted natural" % p.name)
		check(Vector2(o.x - b.pos.x, o.z - b.pos.z).length() < float(b.radius), "the beacon's %s stays on its pad" % p.name)
	check(top > 9.0, "the tower stands tall (%.1f m)" % top)
	check(ps.filter(func(p): return p.far).size() >= 6, "its shaft and crown are drawn far off")
	var loot := RuinLayout.loot_spots(b).map(func(l): return l.kind)
	loot.sort()
	check_eq(loot, ["body", "crate", "sack"], "a beacon tower's loot")
	WorldGen.reset()
