class_name RuinLayout
## Where things stand in a ruin set piece, as plain data (Basics 4, landmarks with loot).
##
## Each set piece is laid out from its site alone (`Ruins.all()`: pos, rot, layout_seed), so
## the same island gives the same farmstead on every machine and a new island (a wipe) lays it
## out differently. Art (`RuinKit`) builds its meshes from this plan, and gameplay fills the
## loot spots from it, so what you see and what you can search can never drift apart.
##
## A plan is {pieces: Array, loot: Array}. Positions are local metres on the pad (x, z) before
## the site's `rot`; `to_world()` turns them into ground points.
##   piece: {piece: "house"|"barn"|"well"|"cart"|"fence"|"rubble"|"shrine"|"bench"|"hut"|"block"|
##           "logpile"|"stumps"|"cottage"|"chapel", pos: Vector2, rot: float,
##           size: Vector2 (house, barn), seed: int, ...piece-specific}
##   loot:  {kind: "crate"|"chest"|"sack"|"body", pos: Vector2, rot: float}
##
## The burned farmstead, the roadside shrine and the woodcutter's hut (all grade 1) and the
## abandoned village (grade 2: houses round the well and a chapel) have plans; other kinds
## return an empty plan.
## Pure and deterministic: safe on the server, in bots and in unit tests.

const KINDS := ["burned_farmstead", "roadside_shrine", "woodcutters_hut", "abandoned_village"] ## ruin kinds with a set piece
const LOOT_KINDS := ["crate", "chest", "sack", "body"]
const FARM_YARD := 19.0 ## metres: everything in a farmstead stands inside this radius (pad is 22)
const SHRINE_YARD := 7.5 ## metres: everything at a roadside shrine stands inside this radius (pad is 9)
const HUT_YARD := 10.5 ## metres: everything at a woodcutter's hut stands inside this radius (pad is 12)
const VILLAGE_YARD := 26.0 ## metres: the village's houses, well and their loot stand inside this (pad is 42)
const VILLAGE_GAP := 0.65 ## radians either side of the plan's `gap` angle that no house takes (the landmark's side)
const VILLAGE_CHAPEL_YARD := 35.0 ## metres: the chapel and its tower, at `gap`, stand inside this (pad is 42)
const CHAPEL_WALL := 0.7 ## metres: the chapel's wall thickness


## True if `kind` has a set piece.
static func has_plan(kind: String) -> bool:
	return kind in KINDS


## The plan for one ruin from `Ruins.all()`. Empty pieces and loot for kinds without one.
static func plan(r: Dictionary) -> Dictionary:
	match str(r.get("kind", "")):
		"burned_farmstead":
			return farmstead(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"roadside_shrine":
			return shrine(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"woodcutters_hut":
			return woodcutter(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"abandoned_village":
			return village(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
	return {"pieces": [], "loot": []}


## A local pad point (before the site's rot) as a world point on the ground.
static func to_world(r: Dictionary, local: Vector2) -> Vector3:
	var o: Vector3 = r.pos
	var w := local.rotated(-float(r.get("rot", 0.0))) # Basis(UP, rot) * (x, 0, z), in 2D
	var x := o.x + w.x
	var z := o.z + w.y
	return Vector3(x, Terrain.height(x, z), z)


## Every loot spot of one ruin in world space:
## [{ruin_id, index, kind, pos: Vector3 on the ground, rot: world yaw}], in plan order.
static func loot_spots(r: Dictionary) -> Array:
	var out: Array = []
	var p := plan(r)
	for i in p.loot.size():
		var l: Dictionary = p.loot[i]
		out.append({"ruin_id": int(r.id), "index": i, "kind": str(l.kind),
			"pos": to_world(r, l.pos), "rot": float(r.get("rot", 0.0)) + float(l.rot)})
	return out


## Every loot spot in the world, ruin by ruin in `Ruins.all()` order, then the beach
## landmarks' (BeachGen.loot_spots: the shipwreck and the fishing shack). Empty on Ashgrove.
static func all_loot_spots() -> Array:
	var out: Array = []
	for r in Ruins.all():
		out.append_array(loot_spots(r))
	out.append_array(BeachGen.loot_spots())
	return out


## The burned farmstead: a burned stone farmhouse whose chimney still stands (the far
## landmark), a half-fallen timber barn, a well, a cart wreck, a broken fence run and rubble.
## The barn's side, the well, the cart and the fence move round the house per seed, and the
## house's size and which end keeps its chimney change too.
static func farmstead(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# Version 1 kingdoms have no layout_seed (0): fall back to the site's position so two
	# farmsteads on one map still differ. Deterministic either way.
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	var pieces: Array = []
	var loot: Array = []

	# The house sits near the middle of the yard, its front (+z) facing the open side.
	var house_size := Vector2(rng.randf_range(7.4, 9.0), rng.randf_range(5.0, 6.0))
	var house_rot := rng.randf_range(-0.25, 0.25)
	var house_pos := Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
	var chimney_end := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "house", "pos": house_pos, "rot": house_rot, "size": house_size,
		"chimney_end": chimney_end, "seed": rng.randi()})
	# The chest lies inside by the hearth, under the chimney: worth stepping into the ashes for.
	var hearth_local := Vector2(chimney_end * (house_size.x * 0.5 - 1.3), rng.randf_range(-0.8, 0.8))
	loot.append({"kind": "chest", "pos": house_pos + hearth_local.rotated(-house_rot), "rot": house_rot + chimney_end * PI * 0.5})

	# The barn on one side, the well across the yard from it, the cart between.
	var a_barn := rng.randf() * TAU
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var barn_size := Vector2(rng.randf_range(6.0, 7.2), rng.randf_range(4.4, 5.2))
	var barn_pos := Vector2.from_angle(a_barn) * rng.randf_range(11.0, 12.0)
	var barn_rot := -a_barn - PI * 0.5 + rng.randf_range(-0.2, 0.2) # its front (+z) faces the house
	pieces.append({"piece": "barn", "pos": barn_pos, "rot": barn_rot, "size": barn_size,
		"standing": rng.randi_range(1, 2), "seed": rng.randi()})
	# A crate against the barn's house-facing wall.
	var crate_local := Vector2(rng.randf_range(-1.5, 1.5), barn_size.y * 0.5 + 0.9)
	loot.append({"kind": "crate", "pos": barn_pos + _house_side(crate_local, barn_rot), "rot": barn_rot + rng.randf_range(-0.4, 0.4)})

	var a_well := a_barn + PI + rng.randf_range(-0.6, 0.6)
	var well_pos := Vector2.from_angle(a_well) * rng.randf_range(8.8, 10.0)
	pieces.append({"piece": "well", "pos": well_pos, "rot": rng.randf() * TAU, "seed": rng.randi()})
	# Someone who didn't make it out, by the well.
	var body_off := Vector2.from_angle(a_well + side * 0.5) * 2.0
	loot.append({"kind": "body", "pos": well_pos + body_off, "rot": rng.randf() * TAU})

	var a_cart := a_barn + side * PI * 0.5 + rng.randf_range(-0.3, 0.3)
	var cart_pos := Vector2.from_angle(a_cart) * rng.randf_range(11.5, 13.5)
	var cart_rot := rng.randf() * TAU
	pieces.append({"piece": "cart", "pos": cart_pos, "rot": cart_rot, "seed": rng.randi()})
	# A sack fallen off the back of the cart.
	loot.append({"kind": "sack", "pos": cart_pos + Vector2(0.0, -2.2).rotated(-cart_rot), "rot": rng.randf() * TAU})

	# A fence run along the far side from the cart: posts every couple of metres, some gone.
	var a_fence := a_cart + PI + rng.randf_range(-0.4, 0.4)
	var fence_r := rng.randf_range(16.0, 17.5)
	var span := rng.randf_range(1.2, 1.7)
	var posts: Array = [] # [Vector2 local, standing: bool, lean: float]
	var n := int(span * fence_r / 2.3)
	for i in n + 1:
		var a := a_fence - span * 0.5 + span * float(i) / float(n)
		var gone := rng.randf() < 0.15
		posts.append({"pos": Vector2.from_angle(a) * fence_r, "standing": not gone,
			"lean": rng.randf_range(-0.25, 0.25) if rng.randf() < 0.3 else 0.0})
	pieces.append({"piece": "fence", "pos": Vector2.from_angle(a_fence) * fence_r, "rot": 0.0, "posts": posts, "seed": rng.randi()})

	# Rubble: stones fallen from the house walls, mostly round the house.
	var stones: Array = []
	for i in rng.randi_range(9, 13):
		var a := rng.randf() * TAU
		var d := Vector2(absf(cos(a)) * house_size.x, absf(sin(a)) * house_size.y).length() * 0.5 + rng.randf_range(0.3, 2.2)
		stones.append({"pos": house_pos + Vector2.from_angle(a) * d, "size": rng.randf_range(0.3, 0.7), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": house_pos, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The roadside shrine: a small stone wayside shrine (a stepped plinth, a pillar, a niche under
## a little stone roof, about 3.6 m tall) where travellers stopped on the king's road. An alms
## box at its foot, a kneeling bench in front with a pilgrim who never got up, and a handcart
## behind it that lost a sack. Per seed the shrine leans a little or a lot, sometimes its roof
## has fallen into the grass, and the bench, the pilgrim and the cart move round it.
static func shrine(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	var pieces: Array = []
	var loot: Array = []

	# The shrine near the middle of the pad, its front (+z) toward the road side.
	var rot := rng.randf() * TAU
	var pos := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
	var lean := rng.randf_range(0.02, 0.09) * (-1.0 if rng.randf() < 0.5 else 1.0)
	var roof_fallen := rng.randf() < 0.3
	pieces.append({"piece": "shrine", "pos": pos, "rot": rot, "lean": lean, "roof_fallen": roof_fallen, "seed": rng.randi()})
	# The alms box at the plinth's front: the reason to stop.
	loot.append({"kind": "chest", "pos": pos + _house_side(Vector2(rng.randf_range(-0.25, 0.25), 1.3), rot),
		"rot": rot + rng.randf_range(-0.2, 0.2)})

	# The kneeling bench in front, a little askew, and the pilgrim beside it.
	var bench_rot := rot + rng.randf_range(-0.35, 0.35)
	var bench_pos := pos + _house_side(Vector2(rng.randf_range(-0.3, 0.3), 2.9), rot)
	pieces.append({"piece": "bench", "pos": bench_pos, "rot": bench_rot, "toppled": rng.randf() < 0.35, "seed": rng.randi()})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	loot.append({"kind": "body", "pos": pos + _house_side(Vector2(side * rng.randf_range(1.9, 2.2), rng.randf_range(2.6, 3.2)), rot),
		"rot": rot + side * rng.randf_range(0.9, 1.4)})

	# The handcart behind the shrine, and the sack it lost.
	var front := _house_side(Vector2(0.0, 1.0), rot)
	var a_cart := front.angle() + PI + rng.randf_range(-1.0, 1.0)
	var cart_pos := pos + Vector2.from_angle(a_cart) * rng.randf_range(4.3, 4.7)
	var cart_rot := rng.randf() * TAU
	pieces.append({"piece": "cart", "pos": cart_pos, "rot": cart_rot, "seed": rng.randi()})
	# The sack falls on the far side of the cart from the shrine.
	var away := (cart_pos - pos).normalized()
	loot.append({"kind": "sack", "pos": cart_pos + away * 1.3 + away.orthogonal() * rng.randf_range(-0.4, 0.4), "rot": rng.randf() * TAU})

	# Stones knocked off the plinth.
	var stones: Array = []
	for i in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		stones.append({"pos": pos + Vector2.from_angle(a) * rng.randf_range(1.2, 2.0), "size": rng.randf_range(0.25, 0.45), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": pos, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The woodcutter's hut: a small log hut in a forest clearing with a stone chimney on one gable
## end (about 4.6 m, the far landmark), its door off and lying in the grass. A chopping block
## out front with the woodcutter who never finished the pile, a stack of split logs against one
## side wall, a sack left behind it, and the stumps and one felled trunk of the trees he cut.
## Loot: a tool crate inside against the back wall, the body by the block, the sack. Per seed
## the hut's size, door, chimney end and log-pile side change, and about a third have the back
## of the roof fallen in.
static func woodcutter(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	var pieces: Array = []
	var loot: Array = []

	# The hut near the middle, its door on the front (+z) long side.
	var rot := rng.randf() * TAU
	var pos := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	var size := Vector2(rng.randf_range(3.8, 4.4), rng.randf_range(3.0, 3.4))
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.5, 0.5) * (hx - 1.0)
	var chimney_end := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "hut", "pos": pos, "rot": rot, "size": size, "door_x": door_x,
		"chimney_end": chimney_end, "caved": rng.randf() < 0.35, "seed": rng.randi()})
	# The tool crate inside, against the back wall: step in through the open door for it.
	loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)),
		"rot": rot + rng.randf_range(-0.25, 0.25)})

	# The chopping block out front, and the woodcutter beside it.
	var block_local := Vector2(door_x + rng.randf_range(-0.8, 0.8), hz + rng.randf_range(2.6, 3.3))
	pieces.append({"piece": "block", "pos": _hut_at(pos, rot, block_local), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var bside := -1.0 if rng.randf() < 0.5 else 1.0
	loot.append({"kind": "body", "pos": _hut_at(pos, rot, block_local + Vector2(bside * rng.randf_range(1.6, 1.9), rng.randf_range(-0.3, 0.6))),
		"rot": rot + rng.randf_range(-PI, PI)})

	# Split logs stacked against one side wall, ends out; the sack past the pile's back end.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pile_local := Vector2(side * (hx + 0.7), rng.randf_range(-0.3, 0.3))
	pieces.append({"piece": "logpile", "pos": _hut_at(pos, rot, pile_local), "rot": rot + side * PI * 0.5,
		"length": rng.randf_range(2.0, 2.6), "rows": rng.randi_range(3, 4), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": _hut_at(pos, rot, Vector2(side * (hx + rng.randf_range(0.7, 1.1)), -hz - rng.randf_range(1.5, 1.9))),
		"rot": rng.randf() * TAU})

	# The clearing: stumps of the trees he felled, and one trunk he never got to.
	var keep_clear: Array = [pos]
	for piece in pieces:
		keep_clear.append(piece.pos)
	for l in loot:
		keep_clear.append(l.pos)
	var stumps: Array = []
	for i in rng.randi_range(3, 5):
		for _try in 8:
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.5, 9.0)
			var ok := p.distance_to(pos) > hx + 3.0
			for c in keep_clear:
				ok = ok and p.distance_to(c) > 2.0
			if ok:
				stumps.append({"pos": p, "size": rng.randf_range(0.4, 0.65), "h": rng.randf_range(0.3, 0.55), "rot": rng.randf() * TAU})
				keep_clear.append(p)
				break
	var a_log := (_hut_at(pos, rot, Vector2(0.0, -1.0)) - pos).angle() + rng.randf_range(-0.9, 0.9) # behind the hut
	var log_pos := pos + Vector2.from_angle(a_log) * rng.randf_range(6.5, 7.5)
	pieces.append({"piece": "stumps", "pos": pos, "rot": 0.0, "stumps": stumps,
		"felled": {"pos": log_pos, "rot": -a_log + rng.randf_range(-0.4, 0.4), "length": rng.randf_range(3.2, 4.0)},
		"seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The abandoned village (grade 2): four or five stone cottages round a green with a well,
## each facing the well, left when the dead came. One still has its whole thatched roof (the
## best of the haul, a chest, waits inside it); the rest have lost half their roof or all of
## it. A cart stands in the lane between two houses with a sack fallen off it, and two
## villagers lie on the green. Loot: the chest, a crate inside each other house, two bodies
## and the sack: seven or eight spots to the grade 1 ruins' three or four, and a grade 2 table.
## The houses keep out of one side (`gap`, +-VILLAGE_GAP): the village's tall far landmark, a
## broken chapel with a bell tower, stands there 18-21 m from the well. It is drawn last from
## the rng and its two spots (a chest by the altar, a body in the nave) come last in `loot`,
## so the houses and their spots never moved when it landed. Per seed the green, the houses'
## number, size, angle and roofs, the doors, the cart and the chapel all change.
static func village(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	var pieces: Array = []
	var loot: Array = []

	# The green, with its well a little off the middle.
	var well_pos := Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0))
	pieces.append({"piece": "well", "pos": well_pos, "rot": rng.randf() * TAU, "seed": rng.randi()})

	# The houses round the green, each with its front (+z) to the well, kept out of the gap.
	var gap := rng.randf() * TAU
	var n := rng.randi_range(4, 5)
	var roofed := rng.randi_range(0, n - 1)
	var span := TAU - 2.0 * VILLAGE_GAP
	var angles: Array = []
	for i in n:
		var a := gap + VILLAGE_GAP + span * (float(i) + 0.5) / float(n) + rng.randf_range(-0.1, 0.1)
		angles.append(a)
		var size := Vector2(rng.randf_range(5.6, 7.0), rng.randf_range(4.2, 5.0))
		var hpos := well_pos + Vector2.from_angle(a) * rng.randf_range(13.0, 16.0)
		var hrot := -a - PI * 0.5 + rng.randf_range(-0.15, 0.15)
		var roof := "whole" if i == roofed else ("half" if rng.randf() < 0.4 else "gone")
		var hx := size.x * 0.5
		var hz := size.y * 0.5
		var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.2)
		# The whole house keeps its table at one end: the chest stands at the other.
		var table_side := -1.0 if rng.randf() < 0.5 else 1.0
		pieces.append({"piece": "cottage", "pos": hpos, "rot": hrot, "size": size, "roof": roof,
			"door_x": door_x, "table_side": table_side, "seed": rng.randi()})
		var back := -hz + 0.55 + 0.5 # off the back wall's inner face
		if roof == "whole":
			var cx := -table_side * rng.randf_range(0.2, hx - 0.55 - 0.7)
			loot.append({"kind": "chest", "pos": _hut_at(hpos, hrot, Vector2(cx, back)), "rot": hrot + rng.randf_range(-0.15, 0.15)})
		else:
			var cx := rng.randf_range(-hx + 0.55 + 0.7, hx - 0.55 - 0.7)
			loot.append({"kind": "crate", "pos": _hut_at(hpos, hrot, Vector2(cx, back)), "rot": hrot + rng.randf_range(-0.3, 0.3)})

	# Two who didn't get away, on the green between the well and the doors.
	var bodies := 0
	for _try in 20:
		if bodies == 2:
			break
		var p := well_pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.4, 5.5)
		var ok := true
		for l in loot:
			ok = ok and p.distance_to(l.pos) > 2.0
		if ok:
			loot.append({"kind": "body", "pos": p, "rot": rng.randf() * TAU})
			bodies += 1

	# A cart in the lane between two neighbouring houses (never across the gap), its sack fallen.
	var k := rng.randi_range(0, n - 2)
	var a_cart := (float(angles[k]) + float(angles[k + 1])) * 0.5
	var cart_pos := well_pos + Vector2.from_angle(a_cart) * rng.randf_range(8.5, 10.0)
	pieces.append({"piece": "cart", "pos": cart_pos, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var away := (cart_pos - well_pos).normalized()
	loot.append({"kind": "sack", "pos": cart_pos + away * 1.5 + away.orthogonal() * rng.randf_range(-0.4, 0.4), "rot": rng.randf() * TAU})

	# Stones fallen from the roofless houses' walls, outside them.
	var stones: Array = []
	for piece in pieces:
		if piece.piece != "cottage" or piece.roof == "whole":
			continue
		var hs: Vector2 = piece.size * 0.5
		for i in rng.randi_range(2, 4):
			var local := Vector2(rng.randf_range(-hs.x, hs.x), (hs.y + rng.randf_range(0.5, 1.4)) * (-1.0 if rng.randf() < 0.6 else 1.0))
			if absf(local.x - float(piece.door_x)) < 1.0:
				local.x += 1.6 # keep the doorway clear
			stones.append({"pos": _hut_at(piece.pos, piece.rot, local), "size": rng.randf_range(0.3, 0.6), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": well_pos, "rot": 0.0, "stones": stones, "seed": rng.randi()})

	# The chapel, the village's far landmark, on the side the houses left open: a stone nave
	# with its roof fallen in, the door to the green, and a square bell tower at the far end,
	# broken at the top. Drawn from the rng after everything above and its loot appended last,
	# so no house, loot spot or searched-spot index moved when it landed on live islands.
	var ch_size := Vector2(rng.randf_range(5.8, 6.6), rng.randf_range(9.5, 11.0)) # width (x), length (z)
	var ch_pos := well_pos + Vector2.from_angle(gap + rng.randf_range(-0.1, 0.1)) * rng.randf_range(18.0, 21.0)
	var ch_rot := -gap - PI * 0.5 + rng.randf_range(-0.12, 0.12) # front (+z, the door) to the green
	var tower := rng.randf_range(3.6, 4.0)
	var chx := ch_size.x * 0.5 - CHAPEL_WALL
	var chz := ch_size.y * 0.5 - CHAPEL_WALL
	var chest_side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "chapel", "pos": ch_pos, "rot": ch_rot, "size": ch_size, "tower": tower,
		"tower_h": rng.randf_range(12.5, 14.0), "broken": rng.randi_range(0, 3), "chest_side": chest_side,
		"seed": rng.randi()})
	# The parish chest beside the altar at the far end, and one who sheltered there, in the aisle.
	loot.append({"kind": "chest", "pos": _hut_at(ch_pos, ch_rot, Vector2(chest_side * rng.randf_range(1.2, chx - 0.6), -chz + 1.4)),
		"rot": ch_rot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "body", "pos": _hut_at(ch_pos, ch_rot, Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, chz - 1.6))),
		"rot": ch_rot + rng.randf_range(-0.25, 0.25)}) # face down in the aisle
	return {"pieces": pieces, "loot": loot, "gap": gap}


## A point in the hut's frame (x along its length, z out of its door) on the pad.
static func _hut_at(hut_pos: Vector2, hut_rot: float, local: Vector2) -> Vector2:
	return hut_pos + _house_side(local, hut_rot)


## A point in a piece's own frame (x along its length, z out of its front) moved to the pad.
static func _house_side(local: Vector2, piece_rot: float) -> Vector2:
	return local.rotated(-piece_rot)
