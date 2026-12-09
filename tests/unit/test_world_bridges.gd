extends TestCase
## World stream: generator v4's stone bridges where the roads cross the rivers
## (IslandGen._place_bridges, RuinKit.bridge_parts): a dry deck over the water you walk across,
## parapets and walls the camera keeps out of, while version 3 has none. Puts the world back to
## Ashgrove.


func test_version_three_has_no_bridges() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	check(WorldGen.bridges().is_empty(), "the live island has no bridges")
	WorldGen.reset()


func test_version_four_bridges_every_river_road() -> void:
	for s in [1126, 7]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var brs := WorldGen.bridges()
		check(brs.size() >= 1, "seed %d has a bridge (%d)" % [s, brs.size()])
		for br in brs:
			var a: Vector2 = br.a
			var b: Vector2 = br.b
			var length := a.distance_to(b)
			check(length > 2.0 and length < IslandGen.BRIDGE_MAX + 2.0 * (IslandGen.BRIDGE_REACH + 15.0), "a bridge's length is a river's width (%.1f m)" % length)
			var lowest := INF
			for k in range(1, 10):
				var p := a.lerp(b, k / 10.0)
				lowest = minf(lowest, Terrain.height(p.x, p.y))
			check(lowest >= WorldGen.KINGDOM_WATER + 0.5, "seed %d: the deck stands clear of the water (%.2f m)" % [s, lowest - WorldGen.KINGDOM_WATER])
	WorldGen.reset()


func test_bridge_parts_are_muted_stone_on_the_deck() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var br: Dictionary = WorldGen.bridges()[0]
	var parts := RuinKit.bridge_parts(br)
	var names := {}
	var mid: Vector2 = ((br.a as Vector2) + (br.b as Vector2)) * 0.5
	var reach := (br.a as Vector2).distance_to(br.b) * 0.5 + 4.0
	for p in parts:
		names[str(p.name)] = true
		check(p.color.s < 0.45 and p.color.v > 0.12, "the bridge's %s is a muted stone" % p.name)
		var o: Vector3 = p.xform.origin
		check(Vector2(o.x, o.z).distance_to(mid) < reach, "the %s is on the bridge" % p.name)
		if str(p.name) == "bridge_deck":
			var top := o.y + 0.15
			check(absf(top - Terrain.height(o.x, o.z)) < 0.2, "the deck's top is the ground you walk on (%.2f)" % (top - Terrain.height(o.x, o.z)))
	for want in ["bridge_deck", "bridge_parapet", "bridge_wall"]:
		check(names.has(want), "a bridge has its %s" % want)
	WorldGen.reset()


func test_the_camera_keeps_out_of_the_parapets() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_FINDS)
	var br: Dictionary = WorldGen.bridges()[0]
	var mid: Vector2 = ((br.a as Vector2) + (br.b as Vector2)) * 0.5
	var y := Terrain.height(mid.x, mid.y)
	var found := 0
	for s in WorldSolids.landmark_solids():
		var c: Vector3 = s.get("pos", Vector3.INF)
		if c != Vector3.INF and Vector2(c.x, c.z).distance_to(mid) < 30.0:
			found += 1
	check(found > 0, "the camera solids hold the bridge near (%.0f, %.1f, %.0f)" % [mid.x, y, mid.y])
	WorldGen.reset()
