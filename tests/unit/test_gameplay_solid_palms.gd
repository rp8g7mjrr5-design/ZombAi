extends TestCase
## Gameplay: beach palms are solid (follow-up from the boulders, #617). A palm's trunk curves
## out to sea, so its solid is a box round the foot's lowest pieces (MoveSolids.palm_box, from
## FloraSpots.palm_trunk, the very pieces FloraParts draws), not one upright box: a traveller,
## a walker and an arrow stop at it, and under the curve of the trunk higher up nothing is in
## the way. Puts the world back to Ashgrove.

const ISLAND := [1126, 3000.0, 3]


func _palm(rot: float = 0.0, scale: float = 1.0) -> Dictionary:
	return {"kind": "palm", "pos": Vector3(10, 2, 10), "rot": rot, "scale": scale, "tone": 0.4, "bloom": 0}


## The first island palm with `clear` metres free of every other solid, on dry gentle sand
## landward of it (a test walks at it from the land side).
func _lone_palm(clear: float = 4.0) -> Dictionary:
	var others := MoveSolids.all()
	for sp in FloraSpots.spots():
		if str(sp.kind) != "palm":
			continue
		var box := MoveSolids.palm_box(sp)
		var c: Vector2 = box.c
		var lonely := true
		for s in others:
			if s == box:
				continue
			if (s.c as Vector2).distance_to(c) < clear:
				lonely = false
				break
		if not lonely:
			continue
		var from := c - (box.ax as Vector2) * 3.0 # landward: the palm leans seaward along ax
		var y := Terrain.height(from.x, from.y)
		if y > Terrain.water_level() + 0.3 and absf(y - float(sp.pos.y)) < 0.6:
			return sp
	return {}


func test_the_draw_reads_the_shared_trunk() -> void:
	var sp := _palm(0.7, 1.1)
	var trunk := FloraSpots.palm_trunk(sp)
	check_eq(trunk.size(), FloraParts.PALM_SEGMENTS, "one shared piece per drawn trunk piece")
	var drawn: Array = []
	for part in FloraParts.parts(sp):
		if str(part.layer) == "PalmTrunks":
			drawn.append(part)
	check_eq(drawn.size(), trunk.size(), "the palm draws every shared piece")
	var turn := Basis(Vector3.UP, 0.7)
	for i in mini(drawn.size(), trunk.size()):
		var want: Vector3 = (sp.pos as Vector3) + turn * (trunk[i].mid as Vector3)
		check((drawn[i].xform as Transform3D).origin.distance_to(want) < 0.001, "piece %d is drawn where it stands" % i)
	check_eq(var_to_str(FloraParts._vary(sp)), var_to_str(FloraSpots.vary(sp)), "the look and the solid lean alike")


func test_a_palm_foot_is_solid_and_leans_to_sea() -> void:
	var sp := _palm()
	var box := MoveSolids.flora_box(sp)
	check(not box.is_empty(), "a palm is solid")
	check(bool(box.get("flora", false)) and bool(box.get("palm", false)), "as flora, marked a palm")
	var half: Vector2 = box.half
	var foot := FloraSpots.PALM_FOOT * 0.5
	check(half.y >= foot - 0.001 and half.y < foot + 0.05, "as wide as its flared foot (%.2f)" % half.y)
	check(half.x > half.y, "longer seaward than across, as the trunk leans (%.2f x %.2f)" % [half.x, half.y])
	var c: Vector2 = box.c
	check(c.x > 10.0, "its middle is seaward of the root (local +x, %.3f)" % c.x)
	check(c.x - half.x < 10.0 - foot + 0.01, "the box still holds the foot")
	var y1 := float(box.y1) - 2.0
	check(y1 > 1.9 and y1 < 2.4, "as tall as a body, not the whole palm (%.2f m)" % y1)
	check(y1 > MoveSolids.RUIN_MIN_TALL, "too tall to step over")
	var turned := MoveSolids.flora_box(_palm(1.2))
	var rx: Vector3 = Basis(Vector3.UP, 1.2) * Vector3.RIGHT
	check((turned.ax as Vector2).distance_to(Vector2(rx.x, rx.z)) < 0.001, "turned the way it is drawn")
	var big := MoveSolids.flora_box(_palm(0.0, 1.2))
	check((big.half as Vector2).y > half.y, "a bigger palm has a bigger foot")


func test_island_palms_are_in_the_solids() -> void:
	WorldGen.configure(ISLAND[0], ISLAND[1], ISLAND[2])
	var palms := 0
	for sp in FloraSpots.spots():
		if str(sp.kind) == "palm":
			palms += 1
	check(palms > 20, "the island has palm groves (%d)" % palms)
	var solid := 0
	for s in MoveSolids.flora_solids():
		if bool(s.get("palm", false)):
			solid += 1
	check_eq(solid, palms, "every island palm is among the flora's solids")
	var isp := WorldGen.spawn_point()
	check(MoveSolids.push_out(isp).distance_to(isp) < 0.01, "nothing solid at the island's spawn")
	for l in WorldGen.landings():
		var p := Vector3(l.x, Terrain.height(l.x, l.y), l.y)
		check(MoveSolids.push_out(p).distance_to(p) < 0.01, "nor on a landing beach (%s)" % l)
	WorldGen.reset()


func test_you_stop_at_a_palm_and_an_arrow_does_too() -> void:
	WorldGen.configure(ISLAND[0], ISLAND[1], ISLAND[2])
	var sp := _lone_palm()
	check(not sp.is_empty(), "the island has a lone palm on gentle sand")
	if not sp.is_empty():
		var box := MoveSolids.palm_box(sp)
		var c: Vector2 = box.c
		var ax: Vector2 = box.ax
		var start := c - ax * 3.0
		var p := Vector3(start.x, Terrain.height(start.x, start.y), start.y)
		var inside := 0
		for i in int(3.0 / GameConfig.TICK_DT):
			p = Movement.step(p, ax, GameConfig.TICK_DT)
			if MoveSolids.overlaps(box, p):
				inside += 1
		check_eq(inside, 0, "walking straight at a palm, you are never inside it")
		var past := Vector2(p.x, p.z) - c
		check(past.dot(ax) < 0.0 or absf(past.dot(Vector2(-ax.y, ax.x))) > (box.half as Vector2).y,
			"you go round it, not through it")
		var root: Vector3 = sp.pos
		var out := MoveSolids.push_out(root)
		check(not MoveSolids.overlaps(box, out), "a body at a palm's root is put outside it")
		var from := Vector3(start.x, Terrain.height(start.x, start.y), start.y)
		var d := ArrowPath.stop(from, atan2(ax.x, ax.y), 20.0)
		check(d < 3.5, "an arrow stops at the trunk, not past it (%.2f)" % d)
	WorldGen.reset()
