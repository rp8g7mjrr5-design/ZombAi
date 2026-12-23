extends TestCase
## Phase 1's "five seeds in CI" (roadmap Phase 1 done-when; qa backlog, weekly review
## 2026-12-18). CI's bot test plays seed 1126 only, so a generator change that leaves some
## other island unplayable would go unseen. Here five v4 islands (1126 and four more) at 1.5 km,
## the cheapest size a server can run (about 0.4 s each): every one has sea and a river, every
## node kind, king's roads and tracks, ruins of every grade with loot worth the walk, beach
## landings on dry ground with something to gather, a ruin and a herd within reach, and scrub
## for the basics run's bow. *Fun: every island players wash up on is a good one, not just the
## one we test.*

const Basics := preload("res://tests/bot_test/behaviours/qa_basics_run.gd")

const LootWalk := preload("res://tests/unit/loot_walk.gd")

const SEEDS := [1126, 7, 42, 2026, 31337]
const SIZE := 1500.0
const CAMP_REACH := 220.0 ## from a landing to its nearest ruin (seen: 94 to 171 m)
const NODES_MIN := 30 ## of each kind on a 1.5 km island (seen: 47 scrub at the least)
const RUINS_MIN := 40 ## (seen: 54 to 58)
const ROLLS := 6 ## loot rolls a spot gets to show something


func test_five_islands_are_playable() -> void:
	for s in SEEDS:
		WorldGen.configure(s, SIZE, WorldGen.ISLAND_FINDS)
		var tag := "seed %d (v4, 1.5 km)" % s
		_check_water(tag)
		_check_nodes(tag)
		_check_roads(tag)
		_check_ruins_and_loot(tag, s)
		_check_landings(tag)
		if s != 1126: # test_gameplay_ruin_walls walks that one, at full size
			var bad := LootWalk.unreachable(Ruins.all())
			check(bad.is_empty(), tag + ": every crate, chest and body can be walked to: %s" % str(bad))
	WorldGen.reset()


func _check_water(tag: String) -> void:
	var wl := Terrain.water_level()
	var half := WorldGen.half_size()
	var dry := 0
	for k in 24:
		var t := -half + (k + 0.5) * SIZE / 24.0
		for q in [Vector2(t, -half + 2), Vector2(t, half - 2), Vector2(-half + 2, t), Vector2(half - 2, t)]:
			if Terrain.height(q.x, q.y) >= wl:
				dry += 1
	check_eq(dry, 0, tag + ": sea all round the border")
	check(WorldGen.rivers().size() >= 1, tag + ": a river to drink from (%d)" % WorldGen.rivers().size())


func _check_nodes(tag: String) -> void:
	var kinds := {}
	var wet := 0
	for n in WorldGen.node_spots():
		kinds[n.kind] = kinds.get(n.kind, 0) + 1
		if n.pos.y <= Terrain.water_level() + 0.9:
			wet += 1
	check_eq(wet, 0, tag + ": every node on dry land")
	for k in WorldGen.NODE_KINDS:
		check(kinds.get(k, 0) >= NODES_MIN, tag + ": plenty of %s (%d)" % [k, kinds.get(k, 0)])


func _check_roads(tag: String) -> void:
	check(WorldGen.roads().size() >= 4, tag + ": roads to follow (%d)" % WorldGen.roads().size())
	check_eq(WorldGen.roads().size(), WorldGen.road_kinds().size(), tag + ": a kind per road")
	check(WorldGen.road_kinds().has("king") and WorldGen.road_kinds().has("track"), tag + ": king's roads and tracks")


func _check_ruins_and_loot(tag: String, s: int) -> void:
	var all := Ruins.all()
	check(all.size() >= RUINS_MIN, tag + ": places to find (%d)" % all.size())
	var grades := {}
	var dry := true
	for r in all:
		grades[int(r.grade)] = grades.get(int(r.grade), 0) + 1
		if r.pos.y <= Terrain.water_level() + 1.0:
			dry = false
	check(dry, tag + ": every ruin on dry land")
	for g in [1, 2, 3, 4]:
		check(grades.get(g, 0) >= 1, tag + ": a grade %d place (%s)" % [g, grades])
	# Loot worth the walk: every grade has spots, and each spot's roll finds something.
	var spots := RuinLayout.all_loot_spots()
	var by_grade := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var empty := 0
	for spot in spots:
		var g: int = Loot.grade_of(spot, all)
		by_grade[g] = by_grade.get(g, 0) + 1
		var place: String = Loot.place_of(spot, all)
		var found := false
		for i in ROLLS:
			if not Loot.roll(maxi(1, g), str(spot.kind), rng, place).is_empty():
				found = true
				break
		if not found:
			empty += 1
	check(spots.size() >= all.size(), tag + ": a loot spot a ruin, at least (%d for %d)" % [spots.size(), all.size()])
	for g in [1, 2, 3, 4]:
		check(by_grade.get(g, 0) >= 1, tag + ": loot in a grade %d place (%s)" % [g, by_grade])
	check_eq(empty, 0, tag + ": every loot spot finds something in %d searches" % ROLLS)


func _check_landings(tag: String) -> void:
	var wl := Terrain.water_level()
	var landings := WorldGen.landings()
	check(landings.size() >= 3, tag + ": beaches to wash up on (%d)" % landings.size())
	var herds := Basics.herd_homes(Wildlife.spawns())
	check(herds.size() >= 4, tag + ": herds to hunt (%d)" % herds.size())
	for l in landings:
		var at := "%s landing (%.0f, %.0f)" % [tag, l.x, l.y]
		var h: float = Terrain.height(l.x, l.y)
		check(h > wl + 1.0 and h < 6.0, at + ": dry, low ground (%.1f)" % h)
		var sea := false
		for k in 16:
			var p: Vector2 = l + Vector2.from_angle(TAU * k / 16.0) * 90.0
			if Terrain.height(p.x, p.y) < wl:
				sea = true
		check(sea, at + ": by the water")
		var start := 0
		for n in WorldGen.node_spots():
			if n.starter and Vector2(n.pos.x, n.pos.z).distance_to(l) < 80.0:
				start += 1
		check(start >= 4, at + ": something to gather in the first minute (%d)" % start)
		var camp: Dictionary = Ruins.nearest(Vector3(l.x, 0.0, l.y))
		check(not camp.is_empty(), at + ": a ruin to walk to")
		if camp.is_empty():
			continue
		var walk: float = l.distance_to(Vector2(camp.pos.x, camp.pos.z))
		check(walk <= CAMP_REACH, at + ": the nearest ruin within %.0f m (%.0f m)" % [CAMP_REACH, walk])
		# v4's promise (Wildlife._add_landing_herds): a herd within LANDING_HERD_REACH of every landing.
		var herd: float = Basics.nearest_herd_m(Vector3(l.x, 0.0, l.y), herds)
		check(herd <= Wildlife.LANDING_HERD_REACH, at + ": a herd within %.0f m (%.0f m)" % [Wildlife.LANDING_HERD_REACH, herd])
		var scrub := 0
		var reach: float = Basics.SEARCH_RADII[Basics.SEARCH_RADII.size() - 1]
		for n in ResourceNodes.near(camp.pos, reach):
			if str(n.kind) == "scrub" and Basics._dry(n.pos):
				scrub += 1
		check(scrub >= 4, at + ": dry scrub for the bow within %.0f m of its camp (%d)" % [reach, scrub])
