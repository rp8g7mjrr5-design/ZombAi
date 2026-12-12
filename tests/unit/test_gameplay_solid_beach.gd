extends TestCase
## Gameplay: the beach landmarks are solid (part 3 of the weekly review's "trees, boulders and
## the beach landmarks are solid"). The wreck's planked side, her standing ribs, the beached
## boat's sides, the old pier's piles, the whale's ribs and skull and the fishing shack's walls
## stop a traveller, a walker and an arrow (MoveSolids.beach_solids, from the shared
## BeachLandmarks parts the client draws). Nets, sailcloth, the pier's deck and the shape under
## the shack's sail stay walk-through, every loot spot is still reached from the open beach, and
## nothing solid stands on a landing or a beach picking. Puts the world back to Ashgrove.

## Islands to look over: the live v2, v3 since the 3 December wipe, and v4 from 7 January.
const ISLANDS := [[1126, 2], [1126, 3], [77, 4], [5, 4], [31, 3]]
const STEP := 0.25 ## metres: the reach check's grid
const AROUND := 15.0 ## metres round a landmark the reach check walks


func _island(spec: Array) -> void:
	WorldGen.configure(int(spec[0]), 3000.0, int(spec[1]))


## [lm, beach] of every landmark on the island.
func _landmarks() -> Array:
	var out: Array = []
	for b in BeachGen.all():
		for lm in b.landmarks:
			out.append([lm, b])
	return out


## The solids of one landmark (the parts' own boxes, as beach_solids() makes them).
func _solids_of(lm: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for part in BeachLandmarks.parts(lm, b):
		var s := MoveSolids.beach_part_box(part)
		if not s.is_empty():
			out.append(s)
	return out


## Half a solid's length, the long way (ruin_part_box lays `ax` along either side).
func _long_half(s: Dictionary) -> float:
	return maxf((s.half as Vector2).x, (s.half as Vector2).y)


## Whether a body standing on the ground at flat point `q` is clear of every solid in `solids`.
## A body farther from a box's middle than its corner plus the body's radius can't touch it at
## any height, so the ground is only read where a box is near (the reach check's grid is mostly
## open beach: this took the file from about 47 s to a fraction of that).
func _free(q: Vector2, solids: Array) -> bool:
	var p := Vector3.INF
	for s in solids:
		if q.distance_to(s.c as Vector2) > (s.half as Vector2).length() + MoveSolids.BODY_RADIUS + 0.01:
			continue
		if p == Vector3.INF:
			p = Vector3(q.x, Terrain.height(q.x, q.y), q.y)
		if MoveSolids.overlaps(s, p):
			return false
	return true


func test_beach_props_draws_the_shared_parts() -> void:
	_island(ISLANDS[1])
	var n := 0
	for pair in _landmarks():
		var drawn := BeachProps.landmark_parts(pair[0], pair[1])
		var shared := BeachLandmarks.parts(pair[0], pair[1])
		check_eq(drawn.size(), shared.size(), "%s: as many parts drawn as laid out" % pair[0].kind)
		for i in mini(drawn.size(), shared.size()):
			if drawn[i].xform != shared[i].xform or drawn[i].layer != shared[i].layer:
				check(false, "%s part %d is where it is laid out" % [pair[0].kind, i])
				break
		n += drawn.size()
	check(n > 100, "the island's landmarks have parts (%d)" % n)
	check(BeachLandmarks.coloured, "the client hands its palette over")
	var c: Color = BeachProps.landmark_parts(_landmarks()[0][0], _landmarks()[0][1])[0].color
	check(c != BeachLandmarks.GREY, "and draws in it, not in the server's grey")
	WorldGen.reset()


func test_every_landmark_kind_stands_in_the_way() -> void:
	var kinds := {}
	for spec in ISLANDS:
		_island(spec)
		var all := MoveSolids.beach_solids()
		var total := 0
		for pair in _landmarks():
			var lm: Dictionary = pair[0]
			var solids := _solids_of(lm, pair[1])
			total += solids.size()
			var k := str(lm.kind)
			kinds[k] = int(kinds.get(k, 0)) + 1
			check(solids.size() >= 2, "%s %s has solids (%d)" % [spec, k, solids.size()])
			var longest := 0.0
			for s in solids:
				check(bool(s.get("beach", false)) and not s.has("ruin"), "a beach solid is marked as one")
				longest = maxf(longest, _long_half(s) * 2.0)
			match k:
				"shipwreck":
					check(longest > 6.0, "%s: her planked side is a long wall (%.1f m)" % [spec, longest])
				"fishing_shack":
					check(solids.size() >= 8, "%s: the shack has walls and posts (%d)" % [spec, solids.size()])
		check_eq(all.size(), total, "%s: beach_solids() is every landmark's solids" % [spec])
		if spec == ISLANDS[0]: # how all() joins them is the same on every island; it rolls the whole forest
			check(MoveSolids.all().size() >= total + MoveSolids.tree_solids().size(), "and they are in the solids every body walks round")
	for k in BeachGen.LANDMARK_ORDER:
		check(int(kinds.get(k, 0)) > 0, "the islands looked at have a %s" % k)
	WorldGen.reset()


func test_nets_sails_the_deck_and_the_shroud_are_walked_through() -> void:
	_island(ISLANDS[1])
	for pair in _landmarks():
		var lm: Dictionary = pair[0]
		for part in BeachLandmarks.parts(lm, pair[1]):
			var layer := str(part.layer)
			var never := layer in MoveSolids.BEACH_NEVER
			var through := str(lm.kind) == "old_pier" and layer == "BeachPlanks"
			var shroud := str(lm.kind) == "fishing_shack" and layer == "BeachRocks"
			if never or through or shroud:
				check(MoveSolids.beach_part_box(part).is_empty(), "%s %s is not in the way" % [lm.kind, layer])
	check(MoveSolids.beach_part_box({"name": "shipwreck", "layer": "BeachBits",
		"xform": Transform3D(Basis.from_scale(Vector3(2, 2, 2)), Vector3(0, 1, 0))}).is_empty(), "small bits never are")
	WorldGen.reset()


func test_every_loot_spot_is_reached_from_the_open_beach() -> void:
	for spec in ISLANDS:
		_island(spec)
		var spots := BeachGen.loot_spots()
		for b in BeachGen.all():
			for slot in b.landmarks.size():
				var lm: Dictionary = b.landmarks[slot]
				var mine := spots.filter(func(sp): return int(sp.ruin_id) == BeachGen.LOOT_ID_BASE + int(b.index) * 10 + slot)
				if mine.is_empty():
					continue
				var o: Vector3 = lm.pos
				var solids := _solids_of(lm, b)
				var reached := _flood(Vector2(o.x, o.z), solids)
				check(not reached.is_empty(), "%s %s: there is open beach round it" % [spec, lm.kind])
				for sp in mine:
					var at := Vector2(sp.pos.x, sp.pos.z)
					var ok := false
					for cell in reached:
						if (reached[cell] as Vector2).distance_to(at) < Loot.REACH - 0.4:
							ok = true
							break
					check(ok, "%s %s: its %s is in reach from the open beach" % [spec, lm.kind, sp.kind])
	WorldGen.reset()


## Every free grid cell within AROUND of `c` that a body walks to from the edge of that square
## (the open beach), without ever standing in a solid: Vector2i -> its flat point.
func _flood(c: Vector2, solids: Array) -> Dictionary:
	var n := int(AROUND / STEP)
	var free := {}
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var q := c + Vector2(i, j) * STEP
			if _free(q, solids):
				free[Vector2i(i, j)] = q
	var seen := {}
	var todo: Array = []
	for k in free:
		if absi(k.x) == n or absi(k.y) == n:
			seen[k] = free[k]
			todo.append(k)
	while not todo.is_empty():
		var k: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var kk: Vector2i = k + d
			if free.has(kk) and not seen.has(kk):
				seen[kk] = free[kk]
				todo.append(kk)
	return seen


func test_landings_and_pickings_stay_free() -> void:
	for spec in ISLANDS:
		_island(spec)
		var solids := MoveSolids.beach_solids()
		for l in WorldGen.landings():
			check(_free(l, solids), "%s: nothing solid on a landing (%s)" % [spec, l])
		for nd in BeachGen.nodes():
			var p: Vector3 = nd.pos
			var ok := false
			for a in 12:
				var q := Vector2(p.x, p.z) + Vector2(1.2, 0).rotated(TAU * a / 12.0)
				if _free(q, solids):
					ok = true
					break
			check(ok, "%s: a %s on the beach has somewhere to stand by it" % [spec, nd.kind])
	WorldGen.reset()


func test_the_wreck_is_a_wall_you_stop_at_and_arrows_hit() -> void:
	var wall := {}
	var lm := {}
	for spec in ISLANDS:
		_island(spec)
		for pair in _landmarks():
			if str(pair[0].kind) != "shipwreck":
				continue
			for s in _solids_of(pair[0], pair[1]):
				if _long_half(s) > 2.5 and (wall.is_empty() or _long_half(s) > _long_half(wall)):
					wall = s
					lm = pair[0]
			if not wall.is_empty():
				break
		if not wall.is_empty():
			break
	check(not wall.is_empty(), "an island has a wreck with a planked side")
	if wall.is_empty():
		return
	var c: Vector2 = wall.c
	var ax: Vector2 = wall.ax
	var across := Vector2(-ax.y, ax.x) # straight through the wall, its thin way
	var thin := (wall.half as Vector2).y
	if (wall.half as Vector2).y > (wall.half as Vector2).x:
		across = ax
		thin = (wall.half as Vector2).x
	var centre := Vector2((lm.pos as Vector3).x, (lm.pos as Vector3).z)
	if (c - centre).dot(across) < 0.0:
		across = -across # start on the outside of the hull and walk in at her side
	var from2 := c + across * (thin + 3.0)
	var p := Vector3(from2.x, Terrain.height(from2.x, from2.y), from2.y)
	var inside := 0
	for i in int(3.0 / GameConfig.TICK_DT):
		p = Movement.step(p, -across, GameConfig.TICK_DT)
		if MoveSolids.overlaps(wall, p):
			inside += 1
	check_eq(inside, 0, "walking straight at her side, you are never inside it")
	var past := (Vector2(p.x, p.z) - c).dot(across)
	check(past > 0.0, "you stay outside her hull (%.2f m out)" % past)
	var out := MoveSolids.push_out(Vector3(c.x, Terrain.height(c.x, c.y), c.y))
	check(not MoveSolids.overlaps(wall, out), "a body inside the hull's side is put outside it")
	check(MoveSolids.near(Vector3(c.x, 0, c.y)).has(wall), "a body by the hull finds it in its cell")
	var shot_from := Vector3(from2.x, Terrain.height(from2.x, from2.y), from2.y)
	var chest := shot_from.y + ArrowPath.CHEST
	if chest > float(wall.y0) and chest < float(wall.y1):
		var d := ArrowPath.stop(shot_from, atan2(-across.x, -across.y), 20.0)
		check(d < 3.0 + thin + 0.5, "an arrow stops at her side (%.2f m)" % d)
	WorldGen.reset()


func test_none_off_an_island() -> void:
	WorldGen.reset()
	check(MoveSolids.beach_solids().is_empty(), "Ashgrove has no beach landmarks to stand in the way")
