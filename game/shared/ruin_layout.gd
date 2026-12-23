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
##           "logpile"|"stumps"|"cottage"|"chapel"|"townhouse"|"hall"|"stall"|"barricade"|"plot"|"street"|"watchtower"|"fold"|"wheel"|"millstones"|"trestle"|"boat"|"rack"|"tent"|"firering"|"tollgate"|"adit"|"rails"|"orecart", pos: Vector2, rot: float,
##           size: Vector2 (house, barn), seed: int, ...piece-specific}
##   loot:  {kind: "crate"|"chest"|"sack"|"body", pos: Vector2, rot: float}
##
## The burned farmstead, the roadside shrine and the woodcutter's hut (all grade 1) and the
## abandoned village (grade 2: houses round the well and a chapel) and the market town (grade 3:
## streets of houses round a market place, a hall, a church) have plans; other kinds
## return an empty plan.
## Pure and deterministic: safe on the server, in bots and in unit tests.

const KINDS := ["burned_farmstead", "roadside_shrine", "woodcutters_hut", "abandoned_village", "market_town",
	"wrecked_cart", "watchtower", "shepherds_fold", "barber_surgeon", "watermill",
	"fishers_hut", "old_meadow", "toll_bridge", "old_mine", "walled_abbey", "garrison_fort", "fallen_castle",
	"travellers_rest", "lone_grave", "cairn_cache", "hunters_blind", "charcoal_camp", "barrow_tomb", "windmill", "beacon_tower", "old_orchard", "quarry", "deserters_camp", "old_battlefield", "manor_house", "fishing_village", "coaching_inn", "drowned_chapel", "old_gallows", "plague_hamlet", "wayside_smithy", "burning_ground", "hermitage", "stone_circle", "shipwreck", "tithe_barn", "old_motte", "mountain_refuge", "holy_well", "roadblock", "tannery", "lake_landing", "apiary", "lime_kiln", "ford", "sawpit", "salt_pans", "peat_cutting", "hay_meadow", "bell_pits", "tree_lookout", "tar_kiln", "fish_weir", "ice_house", "smugglers_cache", "potters_yard", "motte_bailey"] ## ruin kinds with a set piece
const LOOT_KINDS := ["crate", "chest", "sack", "body"]
const FARM_YARD := 19.0 ## metres: everything in a farmstead stands inside this radius (pad is 22)
const SHRINE_YARD := 7.5 ## metres: everything at a roadside shrine stands inside this radius (pad is 9)
const HUT_YARD := 10.5 ## metres: everything at a woodcutter's hut stands inside this radius (pad is 12)
const VILLAGE_YARD := 26.0 ## metres: the village's houses, well and their loot stand inside this (pad is 42)
const VILLAGE_GAP := 0.65 ## radians either side of the plan's `gap` angle that no house takes (the landmark's side)
const VILLAGE_CHAPEL_YARD := 35.0 ## metres: the chapel and its tower, at `gap`, stand inside this (pad is 42)
const CHAPEL_WALL := 0.7 ## metres: the chapel's wall thickness
const HERMIT_YARD := 9.5 ## metres: everything at a hermitage stands inside this radius (pad is 11)
const GALLOWS_YARD := 8.5 ## metres: everything at an old gallows stands inside this radius (pad is 10)
const CART_YARD := 5.5 ## metres: a wrecked cart's spill stays inside this radius (pad is 6)
const TOWER_YARD := 12.5 ## metres: a watchtower and its yard (pad is 14)
const FOLD_YARD := 18.5 ## metres: a shepherd's fold, its pen and bothy (pad is 20)
const SURGEON_YARD := 12.5 ## metres: the barber-surgeon's house and yard (pad is 14)
const MILL_YARD := 16.5 ## metres: the watermill, its wheel and yard (pad is 18)
const FISHER_YARD := 8.8 ## metres: a fisher's hut and its yard (pad is 10)
const MEADOW_YARD := 22.0 ## metres: the camp in the old meadow (pad is 30)
const TOLL_YARD := 14.5 ## metres: the toll house and its gate (pad is 16)
const MINE_YARD := 23.5 ## metres: the old mine's hill, spoil and yard (pad is 26)
const ABBEY_YARD := 34.0 ## metres: the abbey's precinct wall and all inside it (pad is 38)
const FORT_YARD := 40.0 ## metres: the fort's walls, towers and the ground before its gate (pad is 45)
const CASTLE_YARD := 55.0 ## metres: the castle's curtain, towers, keep and gate (pad is 60)
const INN_YARD := 20.0 ## metres: everything at a coaching inn stands inside this radius (pad is 22)
const FISHING_YARD := 21.5 ## metres: everything in a fishing village stands inside this radius (pad is 24)
const PLAGUE_YARD := 24.0 ## metres: everything at a plague hamlet stands inside this radius (pad is 26)
const PLAGUE_CORDON := 15.5 ## metres: the radius of the cordon of stakes round the hamlet
const SMITHY_YARD := 11.5 ## metres: everything at a wayside smithy stands inside this radius (pad is 13)
const BURNING_YARD := 16.0 ## metres: everything at a burning ground stands inside this radius (pad is 18)
const CIRCLE_YARD := 11.5 ## metres: everything at a stone circle stands inside this radius (pad is 13)
const WRECK_YARD := 14.0 ## metres: everything at a shipwreck stands inside this radius (pad is 16)
const TITHE_YARD := 18.0 ## metres: everything at a tithe barn stands inside this radius (pad is 20)
const DROWNED_YARD := 14.5 ## metres: everything at a drowned chapel stands inside this radius (pad is 16)
const FIND_YARD := 4.5 ## metres: a small find and its loot (pad is 5)
const TOWER_SIZE := 4.6 ## metres: a watchtower's square footprint
const TOWN_YARD := 63.0 ## metres: everything in a market town stands inside this radius (pad is 70)
const TOWN_SQUARE := 11.0 ## metres: the market place's radius round its middle
const TOWN_STREET := 3.2 ## metres: half a street's width, house front to house front
const TOWN_HOUSE_GAP := 0.8 ## metres: the least room between two buildings' walls (an alley)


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
		"market_town":
			return town(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"wrecked_cart":
			return wrecked_cart(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"watchtower":
			return watchtower(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"shepherds_fold":
			return fold(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"barber_surgeon":
			return surgeon(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"fishers_hut":
			return fisher(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"old_meadow":
			return meadow_camp(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"toll_bridge":
			return toll_house(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO), _river_side(r))
		"old_mine":
			return mine(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"walled_abbey":
			return abbey(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"garrison_fort":
			return fort(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"fallen_castle":
			return castle(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"travellers_rest":
			return travellers_rest(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"barrow_tomb":
			return barrow_tomb(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"lone_grave":
			return lone_grave(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"cairn_cache":
			return cairn_cache(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"deserters_camp":
			return deserters_camp(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"quarry":
			return quarry(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"fishing_village":
			return fishing_village(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"manor_house":
			return manor(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"plague_hamlet":
			return plague_hamlet(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"wayside_smithy":
			return smithy(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"burning_ground":
			return burning_ground(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"hermitage":
			return hermitage(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"stone_circle":
			return stone_circle(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"old_motte":
			return motte(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"tannery":
			return tannery(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"apiary":
			return apiary(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"peat_cutting":
			return peat_cutting(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"salt_pans":
			return salt_pans(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"sawpit":
			return sawpit(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"ford":
			return ford(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"lime_kiln":
			return lime_kiln(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"motte_bailey":
			return bailey(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"potters_yard":
			return potters_yard(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"smugglers_cache":
			return smugglers_cache(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"ice_house":
			return ice_house(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"fish_weir":
			return fish_weir(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"tar_kiln":
			return tar_kiln(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"tree_lookout":
			return tree_lookout(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"bell_pits":
			return bell_pits(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"hay_meadow":
			return hay_meadow(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"mountain_refuge":
			return refuge(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"holy_well":
			return holy_well(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"roadblock":
			return roadblock(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"lake_landing":
			return lake_landing(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"shipwreck":
			return shipwreck(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"tithe_barn":
			return tithe_barn(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"drowned_chapel":
			return drowned_chapel(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"coaching_inn":
			return coaching_inn(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"old_gallows":
			return old_gallows(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"old_battlefield":
			return battlefield(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"old_orchard":
			return orchard(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"beacon_tower":
			return beacon_tower(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"windmill":
			return windmill(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"hunters_blind":
			return hunters_blind(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"charcoal_camp":
			return charcoal_camp(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO))
		"watermill":
			return watermill(int(r.get("layout_seed", 0)), r.get("pos", Vector3.ZERO), _river_side(r))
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


## The market town (grade 3, the island's one town): a market place with its well, a timber
## market hall on stone pillars and a few stalls whose awnings sagged, three or four streets
## running out of it lined with two-storey townhouses (stone below, timber and plaster above)
## and cottages, burned-out plots between them, and on the widest side of the square the
## town church, its bell tower 15-17 m tall: the far landmark, over a roofline that still
## stands on a third of the houses. Down one street the townsfolk barricaded themselves in
## with crates and stakes; it didn't hold. Loot, the biggest haul on the island: the town's
## strongbox under the hall, a sack or crate at each stall, a chest in some townhouses that
## still have their roofs and a crate in many others,
## bodies in the streets, a crate and a body at the barricade, and the church's chest and
## body. Per seed the streets' number, angles and lengths, every house, the hall, the stalls,
## the barricade's street and the church all change.
##
## Plan keys besides pieces and loot: `square` (the market place's middle), `streets`
## ([{a: angle, length}] from the square) and `church` (the chapel piece), for tests and art.
static func town(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	var pieces: Array = []
	var loot: Array = []
	var taken: Array = [] # footprints: [{pos, rot, half}]

	# The market place, a little off the pad's middle, and its well.
	var sq := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
	var well_pos := sq + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 3.0)
	pieces.append({"piece": "well", "pos": well_pos, "rot": rng.randf() * TAU, "seed": rng.randi()})
	taken.append({"pos": well_pos, "rot": 0.0, "half": Vector2(1.4, 1.4)})

	# The streets, spread round the square.
	var n := rng.randi_range(3, 4)
	var a0 := rng.randf() * TAU
	var streets: Array = []
	for i in n:
		streets.append({"a": a0 + TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3), "length": rng.randf_range(46.0, 56.0)})
	# The church takes the widest gap between two streets, the hall the next widest.
	var gaps: Array = [] # [width, middle angle]
	for i in n:
		var a: float = streets[i].a
		var b: float = streets[(i + 1) % n].a + (TAU if i == n - 1 else 0.0)
		gaps.append([b - a, (a + b) * 0.5])
	gaps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var a_church: float = gaps[0][1] + rng.randf_range(-0.08, 0.08)
	var a_hall: float = gaps[1][1] + rng.randf_range(-0.1, 0.1)

	# The market hall on the square's edge, its long side to the well.
	var hall_size := Vector2(rng.randf_range(9.0, 11.0), rng.randf_range(5.4, 6.2))
	var hall_pos := sq + Vector2.from_angle(a_hall) * (TOWN_SQUARE - 1.0)
	var hall_rot := _facing(hall_pos, sq) + rng.randf_range(-0.08, 0.08)
	var fallen_end := 0.0 if rng.randf() < 0.5 else (-1.0 if rng.randf() < 0.5 else 1.0)
	pieces.append({"piece": "hall", "pos": hall_pos, "rot": hall_rot, "size": hall_size, "fallen_end": fallen_end, "seed": rng.randi()})
	taken.append({"pos": hall_pos, "rot": hall_rot, "half": hall_size * 0.5})
	# The town's strongbox, under the hall at the end that still stands.
	var box_x := (-fallen_end if fallen_end != 0.0 else (-1.0 if rng.randf() < 0.5 else 1.0)) * rng.randf_range(1.0, hall_size.x * 0.5 - 1.4)
	loot.append({"kind": "chest", "pos": _hut_at(hall_pos, hall_rot, Vector2(box_x, rng.randf_range(-0.8, 0.4))), "rot": hall_rot + rng.randf_range(-0.3, 0.3)})

	# The church across the gap, its door to the square, the tower behind.
	var ch_size := Vector2(rng.randf_range(7.0, 7.8), rng.randf_range(12.5, 14.0))
	var tower := rng.randf_range(4.2, 4.8)
	var ch_len := ch_size.y + tower - CHAPEL_WALL
	var ch_pos := sq + Vector2.from_angle(a_church) * (TOWN_SQUARE + 3.0 + ch_size.y * 0.5)
	var ch_rot := _facing(ch_pos, sq) + rng.randf_range(-0.06, 0.06)
	var church := {"piece": "chapel", "pos": ch_pos, "rot": ch_rot, "size": ch_size, "tower": tower,
		"tower_h": rng.randf_range(15.0, 17.0), "broken": rng.randi_range(0, 3), "chest_side": -1.0 if rng.randf() < 0.5 else 1.0,
		"seed": rng.randi()}
	pieces.append(church)
	taken.append({"pos": ch_pos + _house_side(Vector2(0.0, ch_size.y * 0.5 - ch_len * 0.5), ch_rot), "rot": ch_rot,
		"half": Vector2(ch_size.x * 0.5, ch_len * 0.5)})

	# Market stalls round the square, their counters to the well; kept out of the streets' mouths.
	var stalls: Array = []
	var want_stalls := rng.randi_range(3, 5)
	for _try in 40:
		if stalls.size() >= want_stalls:
			break
		var a := rng.randf() * TAU
		var clear := absf(angle_difference(a, a_hall)) > 0.6 and absf(angle_difference(a, a_church)) > 0.5
		for st in streets:
			clear = clear and absf(angle_difference(a, float(st.a))) > 0.42
		if not clear:
			continue
		var spos := sq + Vector2.from_angle(a) * rng.randf_range(6.5, 8.5)
		var srot := _facing(spos, sq) + rng.randf_range(-0.2, 0.2)
		var ssize := Vector2(rng.randf_range(2.6, 3.2), 1.6)
		var fp := {"pos": spos, "rot": srot, "half": ssize * 0.5 + Vector2(0.2, 0.6)}
		if _fits(fp, taken, 1.0, TOWN_YARD):
			taken.append(fp)
			var stall := {"piece": "stall", "pos": spos, "rot": srot, "size": ssize, "toppled": rng.randf() < 0.3,
				"cloth": rng.randi() % 8, "seed": rng.randi()}
			stalls.append(stall)
			pieces.append(stall)
	for i in stalls.size():
		var st: Dictionary = stalls[i]
		var behind := _hut_at(st.pos, st.rot, Vector2(rng.randf_range(-0.6, 0.6), -1.4))
		loot.append({"kind": "sack" if i % 2 == 0 else "crate", "pos": behind, "rot": rng.randf() * TAU})

	# The houses down both sides of every street, fronts to the street; some plots burned out.
	var houses: Array = []
	var plots: Array = []
	for st in streets:
		var d := Vector2.from_angle(float(st.a))
		var nrm := d.orthogonal()
		for side in [-1.0, 1.0]:
			var t := TOWN_SQUARE + 1.0 + rng.randf_range(0.0, 2.0)
			while t < float(st.length):
				var w := rng.randf_range(5.4, 7.4)
				var depth := rng.randf_range(4.6, 5.6)
				var hpos: Vector2 = sq + d * (t + w * 0.5) + nrm * side * (TOWN_STREET + 0.3 + depth * 0.5)
				var hrot := _facing(hpos, hpos - nrm * side)
				var fp := {"pos": hpos, "rot": hrot, "half": Vector2(w, depth) * 0.5}
				if not _fits(fp, taken, TOWN_HOUSE_GAP, TOWN_YARD):
					t += 1.5
					continue
				taken.append(fp)
				t += w + rng.randf_range(0.6, 2.6)
				if rng.randf() < 0.13:
					plots.append({"piece": "plot", "pos": hpos, "rot": hrot, "size": Vector2(w, depth), "seed": rng.randi()})
					continue
				var town_house := rng.randf() < 0.65
				var roll := rng.randf()
				var hx := w * 0.5
				houses.append({"piece": "townhouse" if town_house else "cottage", "pos": hpos, "rot": hrot, "size": Vector2(w, depth),
					"roof": "whole" if roll < 0.45 else ("half" if roll < 0.78 else "gone"),
					"door_x": rng.randf_range(-0.4, 0.4) * (hx - 1.2), "table_side": -1.0 if rng.randf() < 0.5 else 1.0,
					"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "seed": rng.randi()})
	if not houses.is_empty() and not houses.any(func(h): return h.roof == "whole"):
		houses[rng.randi() % houses.size()].roof = "whole"
	for h in houses:
		pieces.append(h)
		var hx: float = h.size.x * 0.5
		var back: float = -h.size.y * 0.5 + 0.55 + 0.5 # off the back wall's inner face
		# The best houses keep a chest; most of the rest a crate, but looters had the others.
		if h.roof == "whole" and h.piece == "townhouse" and rng.randf() < 0.4:
			var cx := -float(h.table_side) * rng.randf_range(0.2, hx - 0.55 - 0.7)
			loot.append({"kind": "chest", "pos": _hut_at(h.pos, h.rot, Vector2(cx, back)), "rot": float(h.rot) + rng.randf_range(-0.15, 0.15)})
		elif rng.randf() < {"whole": 0.8, "half": 0.5, "gone": 0.3}[h.roof]:
			var cx := rng.randf_range(-hx + 0.55 + 0.7, hx - 0.55 - 0.7)
			loot.append({"kind": "crate", "pos": _hut_at(h.pos, h.rot, Vector2(cx, back)), "rot": float(h.rot) + rng.randf_range(-0.3, 0.3)})
	pieces.append_array(plots)

	# The barricade across one street, a little way out of the square: crates, a cart's bed and
	# stakes pointing out of town. Its defenders lie behind it; their spare crate too.
	var bst: Dictionary = streets[rng.randi() % n]
	var bd := Vector2.from_angle(float(bst.a))
	var bt := rng.randf_range(0.45, 0.6) * float(bst.length) + TOWN_SQUARE * 0.5
	var bpos: Vector2 = sq + bd * bt
	var brot := _facing(bpos, bpos + bd) + rng.randf_range(-0.12, 0.12) # its front (+z) faces out of town
	pieces.append({"piece": "barricade", "pos": bpos, "rot": brot, "width": TOWN_STREET * 2.0 - 0.6, "seed": rng.randi()})
	var across := bd.orthogonal()
	var crate_off := rng.randf_range(-1.6, 1.6)
	loot.append({"kind": "crate", "pos": bpos - bd * 1.6 + across * crate_off, "rot": brot + rng.randf_range(-0.4, 0.4)})
	var bbody := bpos - bd * rng.randf_range(3.2, 3.8) - across * signf(crate_off + 0.001) * rng.randf_range(0.6, 1.8)
	loot.append({"kind": "body", "pos": bbody, "rot": rng.randf() * TAU})

	# Townsfolk who didn't get away, in the streets and the market place.
	var bodies := 0
	for _try in 60:
		if bodies >= 5:
			break
		var p: Vector2
		if rng.randf() < 0.3:
			p = sq + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.5, TOWN_SQUARE - 2.0)
		else:
			var st: Dictionary = streets[rng.randi() % n]
			var d := Vector2.from_angle(float(st.a))
			p = sq + d * rng.randf_range(TOWN_SQUARE + 2.0, float(st.length) - 2.0) + d.orthogonal() * rng.randf_range(-TOWN_STREET + 1.0, TOWN_STREET - 1.0)
		var ok := p.length() < TOWN_YARD - 3.0 and p.distance_to(bpos) > 2.5
		for l in loot:
			ok = ok and p.distance_to(l.pos) > 2.5
		for fp in taken:
			ok = ok and not _in_rect(fp, p, 0.6)
		if ok:
			loot.append({"kind": "body", "pos": p, "rot": rng.randf() * TAU})
			bodies += 1

	# Stones fallen from the broken houses, outside their walls.
	var stones: Array = []
	for h in houses:
		if h.roof == "whole":
			continue
		var hs: Vector2 = h.size * 0.5
		for i in rng.randi_range(1, 3):
			var local := Vector2(rng.randf_range(-hs.x, hs.x), -(hs.y + rng.randf_range(0.4, 1.0)))
			stones.append({"pos": _hut_at(h.pos, h.rot, local), "size": rng.randf_range(0.3, 0.6), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": sq, "rot": 0.0, "stones": stones, "seed": rng.randi()})

	# The church's chest beside the altar and one who sheltered in the aisle, last.
	var chx := ch_size.x * 0.5 - CHAPEL_WALL
	var chz := ch_size.y * 0.5 - CHAPEL_WALL
	loot.append({"kind": "chest", "pos": _hut_at(ch_pos, ch_rot, Vector2(float(church.chest_side) * rng.randf_range(1.2, chx - 0.6), -chz + 1.4)),
		"rot": ch_rot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "body", "pos": _hut_at(ch_pos, ch_rot, Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, chz - 1.6))),
		"rot": ch_rot + rng.randf_range(-0.25, 0.25)})
	# The trodden streets and the market place under it all (no rng: drawn from what is above).
	var bare: Array = [] # footprints where nothing grows: [{pos, rot, half}]
	for st in streets:
		var d := Vector2.from_angle(float(st.a))
		var from := TOWN_SQUARE - 2.0
		var mid: Vector2 = sq + d * (from + float(st.length)) * 0.5
		var fp := {"pos": mid, "rot": _facing(mid, mid + d), "half": Vector2(TOWN_STREET - 0.2, (float(st.length) - from) * 0.5)}
		bare.append(fp)
		pieces.push_front({"piece": "street", "pos": fp.pos, "rot": fp.rot, "size": fp.half * 2.0})
	for k in 2:
		var fp := {"pos": sq, "rot": float(k) * PI * 0.25, "half": Vector2(TOWN_SQUARE, TOWN_SQUARE) * 0.83}
		bare.append(fp)
		pieces.push_front({"piece": "street", "pos": fp.pos, "rot": fp.rot, "size": fp.half * 2.0, "square": true})
	for b in taken:
		bare.append(b)
	return {"pieces": pieces, "loot": loot, "square": sq, "streets": streets, "church": church, "bare": bare}


## Pieces with walls round a floor: grass doesn't grow inside them (is_bare).
const BAILEY_RING := 12.8 ## metres: the stakes round a bailey's yard, inside its 15 m pad
const MOUND_STAIR := 22.0 ## metres: the stair from a bailey's back gate to its motte's, along the ground plan (IslandGen.BAILEY_OUT less the two rings)
const MOTTE_RING := 11.0 ## metres: the stakes round the motte's top, inside its 13 m pad
const HOLY_WELL_APRON := 2.1 ## metres: half the flagged apron round the holy well, kept bare
const ROADBLOCK_ROAD := 3.5 ## metres: half the road through a roadblock (its local x axis); the camp keeps off it
const TAN_PIT_GAP := 2.2 ## metres between the tannery's pits, centre to centre (each is 1.7 m across)
const JETTY_LENGTH := 32.0 ## metres: the landing's jetty runs this far along +z from its foot on the shore
const PEAT_BANK := 13.0 ## metres: the cut bank's length along x
const PEAT_FLOOR := 1.8 ## metres: the wet floor in front of the bank, where the cutters stood
const SALT_PAN := Vector2(2.6, 2.0) ## metres: one pan's outer size (x along the row, z toward the sea)
const SALT_PAN_GAP := 0.5 ## metres of clay walk between two pans
const SAW_PIT := Vector2(5.0, 1.4) ## metres: the sawpit's length and width
const CLAY_PIT := Vector2(3.4, 2.4) ## metres: a potter's clay pit, along and across
const ICE_MOUND := 4.2 ## metres: an ice house mound's radius at its foot; its passage runs out past it toward +z
const FORD_PATH_BACK := 8.0 ## metres of worn path behind a ford's site, down to the first stone
const TAR_PIT := 2.6 ## metres: a tar kiln's funnel pit, its radius to the ring of stones
const BELL_PIT := 1.6 ## metres: a bell pit's spoil ring, its radius (the shaft is about half that)
const FLOORED := ["house", "barn", "cottage", "chapel", "hut"]
const FLOOR_INSET := 0.35 ## metres in from a piece's outer size, so the grass still meets its walls outside


## The floors inside a plan's walled pieces, as bare footprints [{pos, rot, half}] in the plan's
## own frame: a roofless cottage reads as a house, not a hedge. Looks only (the grass), so it
## holds on every generator.
static func floors(p: Dictionary) -> Array:
	var out: Array = []
	for piece in p.get("pieces", []):
		if not str(piece.get("piece", "")) in FLOORED or not piece.has("size"):
			continue
		var half: Vector2 = (piece.size as Vector2) * 0.5 - Vector2(FLOOR_INSET, FLOOR_INSET)
		if half.x > 0.2 and half.y > 0.2:
			out.append({"pos": piece.pos, "rot": float(piece.get("rot", 0.0)), "half": half})
	return out


static var _bare_key := Vector3i(-1, -1, -1)
static var _bare_sites: Array = [] ## [Vector3(x, z, radius)] per ruin with bare ground
static var _bare_rects: Array = [] ## per site: [[centre: Vector2, x axis: Vector2, half: Vector2], ...] in world x, z


## True where a set piece keeps the ground bare (a town's streets, market place and floors):
## grass doesn't grow there. Cheap for points off every such pad (one circle test per site).
## Worked out once per world config.
static func is_bare(x: float, z: float) -> bool:
	var key := Vector3i(WorldGen._seed, int(WorldGen._size), WorldGen._gen)
	if key != _bare_key:
		# Built in locals and swapped in whole, key last: a grass thread that asks meanwhile
		# works it out itself rather than reading half a list.
		var sites: Array = []
		var all_rects: Array = []
		for r in Ruins.all():
			var p := plan(r)
			var fps: Array = (p.get("bare", []) as Array) + floors(p)
			if fps.is_empty():
				continue
			var yaw := float(r.get("rot", 0.0))
			var rects: Array = []
			for fp in fps:
				var c: Vector2 = (fp.pos as Vector2).rotated(-yaw) + Vector2(r.pos.x, r.pos.z)
				rects.append([c, Vector2(1.0, 0.0).rotated(-yaw - float(fp.rot)), fp.half])
			sites.append(Vector3(r.pos.x, r.pos.z, float(p.get("reach", r.radius)))) # `reach`: a path that runs on past the pad
			all_rects.append(rects)
		_bare_sites = sites
		_bare_rects = all_rects
		_bare_key = key
	var sites_now := _bare_sites
	var rects_now := _bare_rects
	for i in sites_now.size():
		var s: Vector3 = sites_now[i]
		if (x - s.x) * (x - s.x) + (z - s.y) * (z - s.y) > s.z * s.z:
			continue
		for rc in rects_now[i]:
			var d := Vector2(x, z) - (rc[0] as Vector2)
			var ax: Vector2 = rc[1]
			var half: Vector2 = rc[2]
			if absf(d.dot(ax)) < half.x and absf(d.dot(ax.orthogonal())) < half.y:
				return true
	return false


## Where a thing meant for `p` on a barn's floor lies (the barn's own frame): with one of its two
## bays down (`standing` 1) the +x half is under the fallen roof, where nobody could see or
## reach it, so it lies in the half still standing.
static func _barn_floor(p: Vector2, standing: int) -> Vector2:
	return p if standing > 1 else Vector2(-maxf(absf(p.x), 0.9), p.y)


static func _seeded(layout_seed: int, site_pos: Vector3) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed if layout_seed != 0 else hash(Vector2i(int(site_pos.x), int(site_pos.z)))
	return rng


## A wrecked cart on the road (grade 1): a traveller's cart on its side, its load spilled, the
## carter beside it. Loot: the sack it lost, the carter, and a crate thrown clear.
static func wrecked_cart(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	pieces.append({"piece": "cart", "pos": Vector2.ZERO, "rot": rot, "seed": rng.randi()})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	loot.append({"kind": "sack", "pos": _house_side(Vector2(side * 1.6, rng.randf_range(-0.8, 0.4)), rot), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": _house_side(Vector2(-side * rng.randf_range(1.9, 2.4), rng.randf_range(0.6, 1.6)), rot), "rot": rng.randf() * TAU})
	loot.append({"kind": "crate", "pos": _house_side(Vector2(side * rng.randf_range(0.6, 1.2), -rng.randf_range(2.3, 2.9)), rot),
		"rot": rot + rng.randf_range(-0.8, 0.8)})
	var stones: Array = []
	for i in rng.randi_range(2, 4):
		stones.append({"pos": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.5, 4.5), "size": rng.randf_range(0.25, 0.45), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": Vector2.ZERO, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The watchtower (grade 2): a square stone tower about 10-12 m tall on a rise, its timber
## parapet burned off and one corner broken down, the door at its foot and a ladder lying in
## the grass. Seen from far off (its walls are drawn far). Loot: a chest inside at its foot,
## a watchman fallen from the top, and a crate by the woodpile under its wall.
static func watchtower(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var pos := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	pieces.append({"piece": "watchtower", "pos": pos, "rot": rot, "height": rng.randf_range(10.0, 12.0),
		"broken": rng.randi_range(0, 3), "seed": rng.randi()})
	var inner := TOWER_SIZE * 0.5 - 0.7
	loot.append({"kind": "chest", "pos": _hut_at(pos, rot, Vector2(rng.randf_range(-0.4, 0.4), -inner + 0.45)), "rot": rot + rng.randf_range(-0.2, 0.2)})
	var fall := rng.randi_range(0, 3) # the side he fell from
	var out_dir := Vector2.from_angle(float(fall) * PI * 0.5)
	loot.append({"kind": "body", "pos": pos + _house_side(out_dir * (TOWER_SIZE * 0.5 + rng.randf_range(1.6, 2.6)), rot), "rot": rng.randf() * TAU})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pile := _hut_at(pos, rot, Vector2(side * (TOWER_SIZE * 0.5 + 1.0), -0.6))
	pieces.append({"piece": "logpile", "pos": pile, "rot": rot + side * PI * 0.5, "length": 2.2, "rows": 3, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(side * (TOWER_SIZE * 0.5 + 1.1), 1.6)), "rot": rot + rng.randf_range(-0.4, 0.4)})
	var stones: Array = []
	var b := Vector2.from_angle(float(pieces[0].broken) * PI * 0.5)
	for i in rng.randi_range(6, 9):
		var p := b * (TOWER_SIZE * 0.5 + rng.randf_range(0.6, 3.2)) + b.orthogonal() * rng.randf_range(-2.0, 2.0)
		stones.append({"pos": pos + _house_side(p, rot), "size": rng.randf_range(0.35, 0.7), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": pos, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The shepherd's fold (grade 2, on the moor): a ring of dry-stone wall with a gate gap, a
## stone bothy with half its roof against the wall outside, and the shepherd and his sack.
## Loot: a crate in the bothy, the shepherd by the gate, a sack in the pen.
static func fold(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var c := Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
	var radius := rng.randf_range(8.0, 9.5)
	var gate := rng.randf() * TAU
	pieces.append({"piece": "fold", "pos": c, "rot": 0.0, "radius": radius, "gate": gate, "seed": rng.randi()})
	# The bothy outside the wall, opposite the gate side a little, its door away from the pen.
	var a_b := gate + PI + rng.randf_range(-0.7, 0.7)
	var size := Vector2(rng.randf_range(4.6, 5.4), rng.randf_range(3.8, 4.2))
	var bpos := c + Vector2.from_angle(a_b) * (radius + 0.6 + size.y * 0.5 + 1.0)
	var brot := _facing(bpos, bpos + Vector2.from_angle(a_b))
	pieces.append({"piece": "cottage", "pos": bpos, "rot": brot, "size": size, "roof": "half",
		"door_x": rng.randf_range(-0.4, 0.4), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(bpos, brot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 1.05)), "rot": brot + rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "body", "pos": c + Vector2.from_angle(gate + rng.randf_range(-0.15, 0.15)) * (radius + rng.randf_range(1.6, 2.4)), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, radius - 3.0), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The barber-surgeon's house (grade 2): a lone townhouse still under its roof where the
## surgeon worked, his bench out front with a basin, a cart that brought the last of the sick,
## and one of them who never got in. Loot: the surgeon's chest inside, a crate by the bench,
## the body at the door, a sack off the cart.
static func surgeon(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var pos := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	var size := Vector2(rng.randf_range(6.2, 7.2), rng.randf_range(4.8, 5.4))
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.3, 0.3) * (hx - 1.2)
	var ts := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "townhouse", "pos": pos, "rot": rot, "size": size, "roof": "whole", "door_x": door_x,
		"table_side": ts, "chimney_end": -ts, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(pos, rot, Vector2(-ts * rng.randf_range(0.4, hx - 1.3), -hz + 1.05)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	var bench := _hut_at(pos, rot, Vector2(-ts * rng.randf_range(1.8, hx - 0.6), hz + 2.0))
	pieces.append({"piece": "trestle", "pos": bench, "rot": rot + rng.randf_range(-0.2, 0.2), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": bench + _house_side(Vector2(-ts * 1.6, 0.0), rot), "rot": rot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "body", "pos": _hut_at(pos, rot, Vector2(door_x + rng.randf_range(-0.4, 0.4), hz + rng.randf_range(1.4, 1.8))), "rot": rot + rng.randf_range(-0.5, 0.5)})
	var cart := _hut_at(pos, rot, Vector2(ts * (hx + rng.randf_range(2.0, 2.8)), hz + rng.randf_range(2.6, 3.6)))
	var cart_rot := rng.randf() * TAU
	pieces.append({"piece": "cart", "pos": cart, "rot": cart_rot, "seed": rng.randi()})
	var away := (cart - pos).normalized()
	loot.append({"kind": "sack", "pos": cart + away * 1.8, "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The watermill (grade 2, by a river): a stone mill house under its roof with its great wheel
## on the river side, millstones leaning against the wall and grain sacks the miller never
## shipped. Loot: a crate inside, two sacks, the miller. `river` is the pad direction toward the
## water (RuinLayout._river_side), so the wheel faces it; a zero vector rolls one.
static func watermill(layout_seed: int, site_pos: Vector3 = Vector3.ZERO, river: Vector2 = Vector2.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var to_water := river.normalized() if river.length() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	# The mill's long side (+x end) to the water: x along to_water, front (+z) across it.
	var front := to_water.orthogonal() * (-1.0 if rng.randf() < 0.5 else 1.0)
	var rot := _facing(Vector2.ZERO, front)
	var size := Vector2(rng.randf_range(7.0, 8.0), rng.randf_range(5.2, 5.8))
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	# Make local +x point to the water whichever way the front fell.
	var water_end := 1.0 if _house_side(Vector2(1.0, 0.0), rot).dot(to_water) > 0.0 else -1.0
	var pos := -to_water * 1.5
	var door_x := -water_end * rng.randf_range(0.4, hx - 1.6)
	pieces.append({"piece": "cottage", "pos": pos, "rot": rot, "size": size, "roof": "whole", "door_x": door_x,
		"table_side": -water_end, "seed": rng.randi()})
	pieces.append({"piece": "wheel", "pos": _hut_at(pos, rot, Vector2(water_end * (hx + 0.7), 0.0)), "rot": rot,
		"radius": rng.randf_range(2.4, 2.8), "broken": rng.randi_range(0, 3), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(water_end * rng.randf_range(0.6, hx - 1.4), -hz + 1.05)), "rot": rot + rng.randf_range(-0.3, 0.3)})
	# Millstones against the front wall, away from the door; sacks stacked by the door.
	var ms := _hut_at(pos, rot, Vector2(water_end * (hx - 1.2), hz + 0.55))
	pieces.append({"piece": "millstones", "pos": ms, "rot": rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": _hut_at(pos, rot, Vector2(door_x - water_end * 1.6, hz + 1.2)), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": _hut_at(pos, rot, Vector2(door_x - water_end * 1.2, hz + 3.0)), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": _hut_at(pos, rot, Vector2(-water_end * (hx + rng.randf_range(1.8, 2.6)), rng.randf_range(-1.0, 1.5))), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The fisher's hut by the shore (grade 1): a small log hut, a drying rack for nets, a rowing
## boat turned over on trestles for tarring. Loot: a crate inside, the fisher by his boat, a sack
## of salt fish by the rack.
static func fisher(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var pos := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)) + _house_side(Vector2(0.0, -1.6), rot)
	var size := Vector2(rng.randf_range(3.6, 4.0), rng.randf_range(2.9, 3.2))
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.0)
	pieces.append({"piece": "hut", "pos": pos, "rot": rot, "size": size, "door_x": door_x,
		"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "caved": rng.randf() < 0.4, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)), "rot": rot + rng.randf_range(-0.25, 0.25)})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var boat := _hut_at(pos, rot, Vector2(side * rng.randf_range(1.6, 2.4), hz + 3.2))
	var boat_rot := rot + PI * 0.5 + rng.randf_range(-0.3, 0.3)
	pieces.append({"piece": "boat", "pos": boat, "rot": boat_rot, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": boat + _house_side(Vector2(0.0, -1.7), boat_rot), "rot": rng.randf() * TAU})
	var rack := _hut_at(pos, rot, Vector2(-side * (hx + 2.0), rng.randf_range(-0.2, 1.4)))
	var rack_rot := rot + PI * 0.5 + rng.randf_range(-0.2, 0.2)
	pieces.append({"piece": "rack", "pos": rack, "rot": rack_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": rack + _house_side(Vector2(rng.randf_range(-0.6, 0.6), 1.3), rack_rot), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The old meadow (grade 1): where people camped when the dead came, and left in a hurry. Three
## to five tents round a cold fire ring, some fallen in, bedrolls and a handcart. Loot: a sack in
## each tent that stands, a crate by the cart, someone by the fire.
static func meadow_camp(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var fire := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
	pieces.append({"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var n := rng.randi_range(3, 5)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + TAU * float(i) / float(n) + rng.randf_range(-0.25, 0.25)
		var tpos := fire + Vector2.from_angle(a) * rng.randf_range(6.5, 8.5)
		var trot := _facing(tpos, fire)
		var fallen := rng.randf() < 0.35
		pieces.append({"piece": "tent", "pos": tpos, "rot": trot, "fallen": fallen, "cloth": rng.randi() % 8, "seed": rng.randi()})
		if not fallen:
			loot.append({"kind": "sack", "pos": _hut_at(tpos, trot, Vector2(rng.randf_range(-0.3, 0.3), -0.2)), "rot": rng.randf() * TAU})
	if loot.is_empty():
		var t: Dictionary = pieces[1]
		t.fallen = false
		loot.append({"kind": "sack", "pos": _hut_at(t.pos, t.rot, Vector2(0.0, -0.2)), "rot": rng.randf() * TAU})
	var a_cart := a0 + TAU * (0.5 / float(n)) + rng.randf_range(-0.1, 0.1) # between the first two tents
	var cart := fire + Vector2.from_angle(a_cart) * rng.randf_range(10.5, 12.0)
	pieces.append({"piece": "cart", "pos": cart, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": cart + Vector2.from_angle(a_cart) * 2.2, "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": fire + Vector2.from_angle(a_cart + PI + rng.randf_range(-0.4, 0.4)) * rng.randf_range(2.2, 3.0), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The toll house by the river road (grade 2): a roofed stone house where the toll keeper lived,
## a gate pole across the way past it, and the toll box. Loot: the toll chest inside, a crate by
## the gate, the keeper. `river` (pad direction to the water) puts the gate on that side.
static func toll_house(layout_seed: int, site_pos: Vector3 = Vector3.ZERO, river: Vector2 = Vector2.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var to_water := river.normalized() if river.length() > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	var pos := -to_water * 3.0
	var rot := _facing(pos, pos + to_water) # front to the water and the road
	var size := Vector2(rng.randf_range(5.6, 6.4), rng.randf_range(4.4, 4.8))
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.2)
	var ts := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "cottage", "pos": pos, "rot": rot, "size": size, "roof": "whole", "door_x": door_x, "table_side": ts, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(pos, rot, Vector2(-ts * rng.randf_range(0.2, hx - 1.3), -hz + 1.05)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	var gate := _hut_at(pos, rot, Vector2(0.0, hz + 5.0))
	pieces.append({"piece": "tollgate", "pos": gate, "rot": rot, "raised": rng.randf() < 0.4, "seed": rng.randi()})
	var gs := -1.0 if rng.randf() < 0.5 else 1.0
	loot.append({"kind": "crate", "pos": gate + _house_side(Vector2(gs * 3.4, -0.9), rot), "rot": rot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "body", "pos": _hut_at(pos, rot, Vector2(door_x + rng.randf_range(-0.5, 0.5), hz + rng.randf_range(1.6, 2.4))), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## The old mine (grade 3, in the stone hills): a timbered adit cut into a rocky knoll, rails
## running out of it to a tipped ore cart, spoil heaps, a winch hut gone to ruin and the
## miners' store. Loot: the paymaster's chest in the store, ore crates by the rails, a sack, and
## two miners who came out of the dark too late.
static func mine(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU # the adit's mouth faces +z
	var mouth := _house_side(Vector2(0.0, -4.0), rot) + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	pieces.append({"piece": "adit", "pos": mouth, "rot": rot, "seed": rng.randi()})
	var run := rng.randf_range(10.0, 12.0)
	pieces.append({"piece": "rails", "pos": _hut_at(mouth, rot, Vector2(0.0, 1.0 + run * 0.5)), "rot": rot, "length": run, "seed": rng.randi()})
	var cart := _hut_at(mouth, rot, Vector2(rng.randf_range(-0.6, 0.6), 1.0 + run + 1.2))
	pieces.append({"piece": "orecart", "pos": cart, "rot": rot + rng.randf_range(-0.6, 0.6), "seed": rng.randi()})
	for side in [-1.0, 1.0]:
		loot.append({"kind": "crate", "pos": _hut_at(mouth, rot, Vector2(side * rng.randf_range(2.0, 2.6), rng.randf_range(3.0, 6.0))), "rot": rot + rng.randf_range(-0.5, 0.5)})
	# The store and the paymaster's chest, off to one side of the rails.
	var ss := -1.0 if rng.randf() < 0.5 else 1.0
	var store := _hut_at(mouth, rot, Vector2(ss * rng.randf_range(9.0, 10.5), rng.randf_range(7.0, 9.0)))
	var srot := _facing(store, _hut_at(mouth, rot, Vector2(0.0, 7.0)))
	var size := Vector2(rng.randf_range(4.8, 5.6), rng.randf_range(4.0, 4.4))
	pieces.append({"piece": "cottage", "pos": store, "rot": srot, "size": size, "roof": "half", "door_x": rng.randf_range(-0.5, 0.5),
		"table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(store, srot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 1.05)), "rot": srot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "sack", "pos": _hut_at(store, srot, Vector2(-size.x * 0.5 - 1.0, size.y * 0.5 + 0.8)), "rot": rng.randf() * TAU})
	# Two miners: one at the mouth, one along the rails.
	loot.append({"kind": "body", "pos": _hut_at(mouth, rot, Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(1.8, 2.4))), "rot": rot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "body", "pos": _hut_at(mouth, rot, Vector2(-ss * rng.randf_range(1.8, 2.4), 1.0 + run * rng.randf_range(0.6, 0.8))), "rot": rng.randf() * TAU})
	# Spoil heaps tipped out on the far side from the store.
	var stones: Array = []
	for i in rng.randi_range(14, 20):
		var p := _hut_at(mouth, rot, Vector2(-ss * rng.randf_range(5.0, 11.0), rng.randf_range(4.0, 14.0)))
		stones.append({"pos": p, "size": rng.randf_range(0.5, 1.1), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": mouth, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## The walled abbey (grade 3): a precinct wall of dressed stone round the abbey church (a big
## nave, its bell tower 15-17 m: the far landmark), a cloister of broken arcades round a well,
## the monks' dormitory, a cart in the gate yard and the graveyard, where some graves were
## opened from below. The wall has its gate on the precinct's front (+z of the frame) and a
## stretch or two fallen. Loot: the abbey's chest at the altar and a monk in the aisle, a crate
## and a sack in the dormitory, one who died in the cloister walk, a crate and a sack by the cart,
## one more by the open graves. Plan keys besides pieces and loot: `frame` (the precinct's yaw),
## `half` (its half size).
static func abbey(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var half := Vector2(rng.randf_range(19.0, 21.0), rng.randf_range(15.5, 17.0))
	var at := func(f: Vector2) -> Vector2: return _house_side(f, rot)
	var corners: Array = []
	for f in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		corners.append(at.call(f))
	var breach_edge: int = [0, 1, 3][rng.randi_range(0, 2)]
	pieces.append({"piece": "curtain", "pos": Vector2.ZERO, "rot": 0.0, "points": corners, "height": rng.randf_range(3.2, 3.8),
		"wall": 0.9, "merlons": false, "dressed": true, "gate": 2, "gate_w": 3.4,
		"breaches": [{"edge": breach_edge, "at": rng.randf_range(0.3, 0.7), "width": rng.randf_range(4.0, 6.0)}], "seed": rng.randi()})
	# The church along the back of the precinct, its door to the gate yard, the tower behind.
	var cw := rng.randf_range(8.0, 8.6)
	var cl := rng.randf_range(15.0, 17.0)
	var tw := rng.randf_range(4.2, 4.6)
	var church := Vector2(-half.x + 2.2 + cw * 0.5, -half.y + 1.6 + tw + cl * 0.5)
	var chest_side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "chapel", "pos": at.call(church), "rot": rot, "size": Vector2(cw, cl), "tower": tw,
		"tower_h": rng.randf_range(15.0, 17.0), "broken": rng.randi_range(0, 3), "chest_side": chest_side, "seed": rng.randi()})
	var chx := cw * 0.5 - CHAPEL_WALL
	var chz := cl * 0.5 - CHAPEL_WALL
	loot.append({"kind": "chest", "pos": at.call(church + Vector2(chest_side * rng.randf_range(1.4, chx - 0.6), -chz + 1.4)), "rot": rot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "body", "pos": at.call(church + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, chz - 2.0))), "rot": rot + rng.randf_range(-0.25, 0.25)})
	# The cloister beside it, back to back with the church's end, the well in its garth.
	var cs := rng.randf_range(5.6, 6.2)
	var cloister := Vector2(church.x + cw * 0.5 + 1.2 + cs, church.y - cl * 0.5 + cs)
	pieces.append({"piece": "cloister", "pos": at.call(cloister), "rot": rot, "half": cs, "seed": rng.randi()})
	pieces.append({"piece": "well", "pos": at.call(cloister + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var walk := cs - 1.1 # the walk between the arcade and the garth's edge
	loot.append({"kind": "body", "pos": at.call(cloister + Vector2(walk * (-1.0 if rng.randf() < 0.5 else 1.0), rng.randf_range(-cs * 0.5, cs * 0.5))), "rot": rng.randf() * TAU})
	# The dormitory on the cloister's gate side, its roof half gone.
	var dsize := Vector2(cs * 2.0 + 1.0, rng.randf_range(5.0, 5.6))
	var dorm := Vector2(cloister.x, cloister.y + cs + 1.4 + dsize.y * 0.5)
	pieces.append({"piece": "cottage", "pos": at.call(dorm), "rot": rot, "size": dsize, "roof": "half" if rng.randf() < 0.6 else "gone",
		"door_x": rng.randf_range(-1.5, 1.5), "table_side": 1.0, "seed": rng.randi()})
	var dx := dsize.x * 0.5 - 1.2
	var dz := dsize.y * 0.5
	loot.append({"kind": "crate", "pos": at.call(dorm + Vector2(-dx * rng.randf_range(0.4, 1.0), -dz + 1.05)), "rot": rot + rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "sack", "pos": at.call(dorm + Vector2(dx * rng.randf_range(0.4, 1.0), -dz + 1.1)), "rot": rng.randf() * TAU})
	# The graveyard in the corner behind the cloister: rows of stones, some graves open.
	var cols := rng.randi_range(4, 5)
	var rows := rng.randi_range(3, 4)
	var gsize := Vector2(float(cols) * 1.7, float(rows) * 2.7)
	var gy := Vector2(half.x - 1.8 - gsize.x * 0.5, -half.y + 1.8 + gsize.y * 0.5)
	var graves_seed := rng.randi()
	pieces.append({"piece": "graves", "pos": at.call(gy), "rot": rot, "cols": cols, "rows": rows, "seed": graves_seed})
	loot.append({"kind": "body", "pos": at.call(gy + Vector2(-gsize.x * 0.5 - 1.4, rng.randf_range(-gsize.y * 0.3, gsize.y * 0.3))), "rot": rng.randf() * TAU})
	# A cart in the gate yard, its load spilt.
	var cart := Vector2(rng.randf_range(4.0, 9.0) * (-1.0 if rng.randf() < 0.5 else 1.0), half.y - rng.randf_range(5.0, 6.5))
	if cart.x < 0.0 and cart.x > -half.x + 2.2 + cw + 1.5:
		cart.x = -cart.x # keep it off the church's front
	pieces.append({"piece": "cart", "pos": at.call(cart), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var away := Vector2(signf(cart.x), 0.0)
	loot.append({"kind": "crate", "pos": at.call(cart + away * 2.2), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": at.call(cart + Vector2(0.0, 2.0)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot, "frame": rot, "half": half}


## The garrison fort (grade 3): a square curtain wall about 6 m high with battlements, a tower
## at each corner and two at the gate, a long barracks along the back wall and a shorter one by
## a side wall, the armoury under its roof, a well, and inside the gate the barricade the last of
## the garrison held, and didn't. One stretch of wall has come down. Loot: the armoury chest,
## a crate in each barracks and a sack in the long one, a crate and two soldiers at the
## barricade, a sack by the well and one more soldier outside the breach.
static func fort(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var half := rng.randf_range(15.0, 17.0)
	var at := func(f: Vector2) -> Vector2: return _house_side(f, rot)
	var frame := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	var corners: Array = []
	for f in frame:
		corners.append(at.call(f))
	var h := rng.randf_range(5.5, 6.5)
	var breach_edge: int = [0, 1, 3][rng.randi_range(0, 2)]
	var breach_at := rng.randf_range(0.3, 0.7)
	pieces.append({"piece": "curtain", "pos": Vector2.ZERO, "rot": 0.0, "points": corners, "height": h, "wall": 1.2,
		"merlons": true, "gate": 2, "gate_w": 3.6,
		"breaches": [{"edge": breach_edge, "at": breach_at, "width": rng.randf_range(4.5, 6.5)}], "seed": rng.randi()})
	var ts := 5.0
	for f in frame:
		pieces.append({"piece": "watchtower", "pos": at.call(f), "rot": rot + _facing(f, Vector2.ZERO), "size": ts, "wall": 0.9,
			"height": h + rng.randf_range(2.5, 4.0), "broken": rng.randi_range(0, 3), "ladder": false, "seed": rng.randi()})
	for side in [-1.0, 1.0]:
		var g := Vector2(side * (1.8 + ts * 0.5), half)
		pieces.append({"piece": "watchtower", "pos": at.call(g), "rot": rot + PI, "size": ts - 0.6, "wall": 0.9,
			"height": h + rng.randf_range(2.0, 3.0), "broken": rng.randi_range(0, 3), "ladder": false, "seed": rng.randi()})
	# The long barracks against the back wall.
	var bsize := Vector2(rng.randf_range(12.0, 14.0), rng.randf_range(5.2, 5.8))
	var barracks := Vector2(rng.randf_range(-1.5, 1.5), -half + 0.6 + 1.0 + bsize.y * 0.5)
	pieces.append({"piece": "cottage", "pos": at.call(barracks), "rot": rot, "size": bsize, "roof": "half",
		"door_x": rng.randf_range(-2.0, 2.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(barracks + Vector2(-bsize.x * 0.5 + rng.randf_range(1.4, 3.0), -bsize.y * 0.5 + 1.05)), "rot": rot + rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "sack", "pos": at.call(barracks + Vector2(bsize.x * 0.5 - rng.randf_range(1.4, 3.0), -bsize.y * 0.5 + 1.1)), "rot": rng.randf() * TAU})
	# The armoury and the short barracks against the side walls, facing in.
	var arm_side := -1.0 if rng.randf() < 0.5 else 1.0
	var asize := Vector2(rng.randf_range(6.0, 6.8), rng.randf_range(4.6, 5.0))
	var armoury := Vector2(arm_side * (half - 0.6 - 1.0 - asize.y * 0.5), rng.randf_range(-1.5, 1.5))
	var arot := rot + _facing(armoury, Vector2(0.0, armoury.y))
	pieces.append({"piece": "cottage", "pos": at.call(armoury), "rot": arot, "size": asize, "roof": "whole",
		"door_x": rng.randf_range(-0.6, 0.6), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": at.call(armoury) + _house_side(Vector2(rng.randf_range(-1.2, 1.2), -asize.y * 0.5 + 1.05), arot), "rot": arot + rng.randf_range(-0.15, 0.15)})
	var ssize := Vector2(rng.randf_range(9.0, 10.0), rng.randf_range(5.0, 5.4))
	var short := Vector2(-arm_side * (half - 0.6 - 1.0 - ssize.y * 0.5), rng.randf_range(-0.5, 2.0))
	var srot := rot + _facing(short, Vector2(0.0, short.y))
	pieces.append({"piece": "cottage", "pos": at.call(short), "rot": srot, "size": ssize, "roof": "gone" if rng.randf() < 0.6 else "half",
		"door_x": rng.randf_range(-1.0, 1.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(short) + _house_side(Vector2(rng.randf_range(-2.5, 2.5), -ssize.y * 0.5 + 1.05), srot), "rot": srot + rng.randf_range(-0.3, 0.3)})
	# The well in the yard, and the barricade across the gate passage.
	var well := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-1.0, 2.0))
	pieces.append({"piece": "well", "pos": at.call(well), "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": at.call(well + Vector2.from_angle(rng.randf() * TAU) * 2.0), "rot": rng.randf() * TAU})
	var bar := Vector2(rng.randf_range(-0.8, 0.8), half - rng.randf_range(4.5, 5.5))
	pieces.append({"piece": "barricade", "pos": at.call(bar), "rot": rot, "width": rng.randf_range(6.5, 7.5), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(bar + Vector2(rng.randf_range(-2.0, 2.0), -1.9)), "rot": rot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "body", "pos": at.call(bar + Vector2(rng.randf_range(-2.5, -0.8), -3.8)), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": at.call(bar + Vector2(rng.randf_range(0.8, 2.5), -4.1)), "rot": rng.randf() * TAU})
	# The breach: a soldier fallen in the stones just outside it.
	var a: Vector2 = frame[breach_edge]
	var b: Vector2 = frame[(breach_edge + 1) % 4]
	var gap := a.lerp(b, breach_at)
	var inward := -gap.normalized() if gap.length() > 0.1 else Vector2.UP
	inward = Vector2(signf(inward.x) if absf(inward.x) > absf(inward.y) else 0.0, signf(inward.y) if absf(inward.y) >= absf(inward.x) else 0.0)
	loot.append({"kind": "body", "pos": at.call(gap - inward * rng.randf_range(2.4, 3.0)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot, "frame": rot, "half": Vector2(half, half)}


## The fallen castle (grade 4, the island's heart): a curtain wall of six to eight sides about
## 7-8 m high, a tower at each corner and a gatehouse of two, a great keep 16-18 m tall (the far
## landmark, seen across the island) with one face broken open, the great hall with its roof
## gone, the castle chapel, the stables, a well, and a barricade inside the gate. A long stretch
## of the curtain has fallen. Loot, the richest on the island: two chests in the keep and a
## knight at its door, the lord's chest, a crate and a body in the hall, the chapel's chest and
## its body, a crate and a sack in the stables, a crate and two at the barricade, a sack by the
## well. Plan keys besides pieces and loot: `frame` (the castle's yaw: the gate on its +z) and
## `keep` (the keep piece).
static func castle(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var at := func(f: Vector2) -> Vector2: return _house_side(f, rot)
	var n := rng.randi_range(6, 8)
	var big := rng.randf_range(31.0, 33.0)
	var frame: Array = []
	for k in n:
		var a := PI * 0.5 + TAU * (float(k) + 0.5) / float(n)
		frame.append(Vector2.from_angle(a) * (big + rng.randf_range(-1.2, 1.2)))
	var corners: Array = []
	for f in frame:
		corners.append(at.call(f))
	var h := rng.randf_range(7.0, 8.0)
	var breach_edge := rng.randi_range(1, n - 3) # never the gate's edge or its neighbours
	pieces.append({"piece": "curtain", "pos": Vector2.ZERO, "rot": 0.0, "points": corners, "height": h, "wall": 1.4,
		"merlons": true, "gate": n - 1, "gate_w": 4.0,
		"breaches": [{"edge": breach_edge, "at": rng.randf_range(0.35, 0.65), "width": rng.randf_range(7.0, 10.0)}], "seed": rng.randi()})
	for f in frame:
		pieces.append({"piece": "watchtower", "pos": at.call(f), "rot": rot + _facing(f, Vector2.ZERO), "size": 6.0, "wall": 1.0,
			"height": h + rng.randf_range(3.0, 4.5), "broken": rng.randi_range(0, 3), "ladder": false, "seed": rng.randi()})
	var gate_mid: Vector2 = (frame[n - 1] + frame[0]) * 0.5
	var gdir: Vector2 = ((frame[0] as Vector2) - (frame[n - 1] as Vector2)).normalized()
	for side in [-1.0, 1.0]:
		var g: Vector2 = gate_mid + gdir * side * (2.0 + 2.8)
		pieces.append({"piece": "watchtower", "pos": at.call(g), "rot": rot + _facing(g, g - gate_mid.normalized()), "size": 5.4, "wall": 1.0,
			"height": h + rng.randf_range(4.0, 5.0), "broken": rng.randi_range(0, 3), "ladder": false, "seed": rng.randi()})
	# The keep, at the back of the bailey, its door to the gate.
	var ks := rng.randf_range(11.0, 12.0)
	var kt := 1.3
	var keep := Vector2(rng.randf_range(-2.0, 2.0), -big * 0.36)
	var keep_piece := {"piece": "watchtower", "pos": at.call(keep), "rot": rot, "size": ks, "wall": kt,
		"height": rng.randf_range(16.0, 18.0), "broken": [0, 2, 3][rng.randi_range(0, 2)], "ladder": false, "seed": rng.randi()}
	pieces.append(keep_piece)
	var inner := ks * 0.5 - kt
	loot.append({"kind": "chest", "pos": at.call(keep + Vector2(-rng.randf_range(1.6, inner - 0.8), -inner + 0.6)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "chest", "pos": at.call(keep + Vector2(rng.randf_range(1.6, inner - 0.8), -inner + 0.6)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "body", "pos": at.call(keep + Vector2(rng.randf_range(-0.6, 0.6), ks * 0.5 + rng.randf_range(1.6, 2.4))), "rot": rot + rng.randf_range(-0.5, 0.5)})
	# The great hall on one side of the bailey, the chapel on the other, both facing the middle.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var hsize := Vector2(rng.randf_range(13.0, 15.0), rng.randf_range(7.0, 7.6))
	var hall := Vector2(side * big * 0.47, rng.randf_range(-3.0, 0.0))
	var hrot := rot + _facing(hall, Vector2(0.0, hall.y))
	pieces.append({"piece": "cottage", "pos": at.call(hall), "rot": hrot, "size": hsize, "roof": "gone",
		"door_x": rng.randf_range(-2.0, 2.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": at.call(hall) + _house_side(Vector2(-hsize.x * 0.5 + rng.randf_range(1.5, 3.0), -hsize.y * 0.5 + 1.05), hrot), "rot": hrot + rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "crate", "pos": at.call(hall) + _house_side(Vector2(hsize.x * 0.5 - rng.randf_range(1.5, 3.0), -hsize.y * 0.5 + 1.05), hrot), "rot": hrot + rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "body", "pos": at.call(hall) + _house_side(Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-0.5, 1.0)), hrot), "rot": rng.randf() * TAU})
	var cw := rng.randf_range(6.0, 6.6)
	var cl := rng.randf_range(10.0, 11.0)
	var ctw := rng.randf_range(3.6, 4.0)
	var chapel := Vector2(-side * big * 0.42, rng.randf_range(1.0, 3.0))
	var chest_side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "chapel", "pos": at.call(chapel), "rot": rot, "size": Vector2(cw, cl), "tower": ctw,
		"tower_h": rng.randf_range(12.0, 13.5), "broken": rng.randi_range(0, 3), "chest_side": chest_side, "seed": rng.randi()})
	var chx := cw * 0.5 - CHAPEL_WALL
	var chz := cl * 0.5 - CHAPEL_WALL
	loot.append({"kind": "chest", "pos": at.call(chapel + Vector2(chest_side * rng.randf_range(1.2, chx - 0.6), -chz + 1.4)), "rot": rot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "body", "pos": at.call(chapel + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, chz - 1.6))), "rot": rot + rng.randf_range(-0.25, 0.25)})
	# The stables by the gate on the hall's side.
	var ssize := Vector2(rng.randf_range(8.5, 9.5), rng.randf_range(4.4, 4.8))
	var stables := Vector2(side * big * 0.4, big * 0.5)
	var strot := rot + _facing(stables, Vector2(0.0, stables.y))
	pieces.append({"piece": "cottage", "pos": at.call(stables), "rot": strot, "size": ssize, "roof": "half",
		"door_x": rng.randf_range(-1.0, 1.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(stables) + _house_side(Vector2(rng.randf_range(-2.5, -0.8), -ssize.y * 0.5 + 1.05), strot), "rot": strot + rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "sack", "pos": at.call(stables) + _house_side(Vector2(rng.randf_range(0.8, 2.5), -ssize.y * 0.5 + 1.1), strot), "rot": rng.randf() * TAU})
	# The barricade inside the gate passage.
	var bar := gate_mid * 0.72
	pieces.append({"piece": "barricade", "pos": at.call(bar), "rot": rot, "width": rng.randf_range(7.0, 8.0), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(bar + Vector2(rng.randf_range(-2.2, 2.2), -2.0)), "rot": rot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "body", "pos": at.call(bar + Vector2(rng.randf_range(-2.8, -1.0), -3.6)), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": at.call(bar + Vector2(rng.randf_range(1.0, 2.8), -3.9)), "rot": rng.randf() * TAU})
	# The well in the bailey.
	var well := Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(4.0, 8.0))
	pieces.append({"piece": "well", "pos": at.call(well), "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": at.call(well + Vector2.from_angle(rng.randf() * TAU) * 2.0), "rot": rng.randf() * TAU})
	# Stones from the fallen stretch, spread into the bailey.
	var a: Vector2 = frame[breach_edge]
	var b: Vector2 = frame[(breach_edge + 1) % n]
	var mid := (a + b) * 0.5
	var stones: Array = []
	for i in rng.randi_range(12, 18):
		var p := mid + (b - a).normalized() * rng.randf_range(-4.0, 4.0) - mid.normalized() * rng.randf_range(1.5, 6.0)
		stones.append({"pos": at.call(p), "size": rng.randf_range(0.5, 1.2), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": Vector2.ZERO, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "frame": rot, "keep": keep_piece}


## A traveller's rest (a small find, v4): someone stopped for the night out in the open and
## never went on. A cold fire, a bedroll, their pack. Loot: the traveller and the pack.
static func travellers_rest(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var fire := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
	var pieces: Array = [{"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()}]
	var roll := _hut_at(fire, rot, Vector2(rng.randf_range(-0.4, 0.4), 1.9))
	pieces.append({"piece": "bedroll", "pos": roll, "rot": rot + PI * 0.5 + rng.randf_range(-0.3, 0.3), "seed": rng.randi()})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var loot: Array = [
		{"kind": "body", "pos": _hut_at(fire, rot, Vector2(side * rng.randf_range(1.8, 2.3), rng.randf_range(-1.0, 0.3))), "rot": rng.randf() * TAU},
		{"kind": "sack", "pos": _hut_at(fire, rot, Vector2(-side * rng.randf_range(1.6, 2.0), rng.randf_range(0.6, 1.4))), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot)}


## A barrow (a small find, v4): a long burial mound of the old kings' people, grassed over and
## gone to heath, its stone doorway at one end, the blocking slab pulled down and lying in the
## grass. Someone broke in. Loot: the grave goods' chest dragged out to the doorway, and the
## robber who didn't get far, by the mound's side.
static func barrow_tomb(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var length := rng.randf_range(6.2, 7.0)
	var pieces: Array = [{"piece": "barrow_mound", "pos": Vector2(-0.4, 0.0), "rot": rot, "length": length, "seed": rng.randi()}]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var mouth := length * 0.5 - 0.4 + 0.5 # the doorway's face, from the pad's middle
	var loot: Array = [
		{"kind": "chest", "pos": _hut_at(Vector2.ZERO, rot, Vector2(minf(mouth + 0.6, 4.0), rng.randf_range(-0.3, 0.3))), "rot": rot + PI * 0.5 + rng.randf_range(-0.3, 0.3)},
		{"kind": "body", "pos": _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(0.0, 1.8), side * rng.randf_range(2.6, 3.0))), "rot": rng.randf() * TAU},
	]
	# `mouth`: where a risen dead stands in the doorway (one barrow in three, at night:
	# Gloam.haunted), and `mouth_dir`, the way it faces, out of the mound (both on the pad).
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot) + [{"pos": _hut_at(Vector2.ZERO, rot, Vector2(mouth + 0.8, 0.0)), "rot": rot, "half": Vector2(1.4, 1.6)}],
		"mouth": _hut_at(Vector2.ZERO, rot, Vector2(mouth + 0.3, 0.0)), "mouth_dir": _house_side(Vector2(1.0, 0.0), rot)}


## A lone grave (a small find, v4): one grave out on its own, dug open from below, the spade
## still stuck in the earth, and the one who was burying them. Loot: the gravedigger and the
## coffer left at the head of the grave.
static func lone_grave(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var pieces: Array = [{"piece": "graves", "pos": Vector2.ZERO, "rot": rot, "cols": 1, "rows": 1, "full": true, "open": true, "seed": rng.randi()}]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "spade", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-side * 1.3, rng.randf_range(0.6, 1.2))), "rot": rot + rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	var loot: Array = [
		{"kind": "body", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * rng.randf_range(1.9, 2.3), rng.randf_range(-0.4, 0.8))), "rot": rng.randf() * TAU},
		{"kind": "crate", "pos": _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(-0.3, 0.3), -1.75)), "rot": rot + rng.randf_range(-0.3, 0.3)},
	]
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot)}


## A cairn (a small find, v4): a heap of stones raised on a rise to mark something, and someone
## tucked a crate in its lee. Loot: the crate and a sack dropped by it.
static func cairn_cache(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var pieces: Array = [{"piece": "cairn", "pos": Vector2.ZERO, "rot": rot, "height": rng.randf_range(1.6, 2.2), "seed": rng.randi()}]
	var loot: Array = [
		{"kind": "crate", "pos": _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(-0.3, 0.3), 1.5)), "rot": rot + rng.randf_range(-0.3, 0.3)},
		{"kind": "sack", "pos": _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(1.6, 2.0) * (-1.0 if rng.randf() < 0.5 else 1.0), rng.randf_range(1.6, 2.4))), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot)}


## An old orchard (grade 1, v4): rows of gnarled fruit trees gone wild, a few fallen to stumps
## and a few dead, round the cider press shed at one end, a ladder left against a tree and the
## picking baskets in the grass. Loot: a crate in the shed, a sack of windfalls under the trees,
## and the picker under the ladder.
static func orchard(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var pieces: Array = []
	var cols := 6
	var rows := 5
	var gap := 5.2
	var trees: Array = []
	for i in cols:
		for j in rows:
			var local := Vector2((float(i) - (cols - 1) * 0.5) * gap, (float(j) - (rows - 1) * 0.5) * gap - 2.0) + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
			var roll := rng.randf()
			var state := "stump" if roll < 0.12 else ("dead" if roll < 0.25 else "live")
			var p := _house_side(local, rot)
			pieces.append({"piece": "fruit_tree", "pos": p, "rot": rng.randf() * TAU, "state": state,
				"size": rng.randf_range(0.85, 1.2), "seed": rng.randi()})
			if state == "live":
				trees.append(p)
	# The press shed past the last row.
	var shed := _house_side(Vector2(rng.randf_range(-4.0, 4.0), (rows - 1) * 0.5 * gap + 4.0), rot)
	var shed_rot := rot + PI
	var size := Vector2(rng.randf_range(4.2, 4.8), rng.randf_range(3.0, 3.4))
	pieces.append({"piece": "hut", "pos": shed, "rot": shed_rot, "size": size, "door_x": 0.0,
		"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "caved": rng.randf() < 0.5, "seed": rng.randi()})
	var ladder_tree: Vector2 = trees[rng.randi() % trees.size()] if not trees.is_empty() else Vector2(gap, 0.0)
	var lean_dir := rng.randf() * TAU
	pieces.append({"piece": "orchard_ladder", "pos": ladder_tree + Vector2.from_angle(lean_dir) * 1.1, "rot": PI * 0.5 - lean_dir, "seed": rng.randi()})
	var loot: Array = [
		{"kind": "crate", "pos": _hut_at(shed, shed_rot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 0.6)), "rot": shed_rot + rng.randf_range(-0.25, 0.25)},
		{"kind": "body", "pos": ladder_tree + Vector2.from_angle(lean_dir + rng.randf_range(-0.6, 0.6)) * 2.6, "rot": rng.randf() * TAU},
	]
	var under: Vector2 = trees[rng.randi() % trees.size()] if trees.size() > 1 else Vector2(-gap, 0.0)
	if under.distance_to(ladder_tree) < 3.0:
		under = _house_side(Vector2(-gap * 1.5, gap * 0.5), rot)
	loot.append({"kind": "sack", "pos": under + Vector2.from_angle(rng.randf() * TAU) * 1.4, "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A deserters' camp (grade 2, v4), hidden in the woods away from the roads: a ring of
## sharpened stakes with a gap for a gate and a few stakes down, a lookout platform inside the
## gate, three tents round a cold fire, a rack of spears, and the plunder piled by the biggest
## tent. Loot: the plunder (a chest, a crate and a sack), the lookout at the foot of his ladder,
## and one of them by the fire.
static func deserters_camp(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var gate := rng.randf() * TAU # pad direction of the gap in the stakes
	var ring := rng.randf_range(10.5, 11.5)
	var pieces: Array = [{"piece": "palisade", "pos": Vector2.ZERO, "rot": 0.0, "radius": ring, "gate": gate, "seed": rng.randi()}]
	pieces.append({"piece": "firering", "pos": Vector2.ZERO, "rot": rng.randf() * TAU, "seed": rng.randi()})
	# The lookout just inside the gate, its ladder toward the fire.
	var look := Vector2.from_angle(gate + rng.randf_range(0.35, 0.55)) * (ring - 2.6)
	var look_rot := _facing(look, Vector2.ZERO) + PI
	pieces.append({"piece": "blind", "pos": look, "rot": look_rot, "height": rng.randf_range(2.6, 3.0), "seed": rng.randi()})
	var tents: Array = []
	for k in 3:
		var a := gate + PI + (float(k) - 1.0) * rng.randf_range(0.85, 1.05)
		var tp := Vector2.from_angle(a) * rng.randf_range(5.2, 6.2)
		tents.append(tp)
		pieces.append({"piece": "tent", "pos": tp, "rot": _facing(tp, Vector2.ZERO) + PI * 0.5, "fallen": k == 2 and rng.randf() < 0.4,
			"cloth": rng.randi() % 8, "seed": rng.randi()})
	var rack := Vector2.from_angle(gate - rng.randf_range(0.5, 0.8)) * rng.randf_range(4.0, 5.0)
	pieces.append({"piece": "spear_rack", "pos": rack, "rot": _facing(rack, Vector2.ZERO), "seed": rng.randi()})
	# The plunder by the middle tent, on the far side from the fire.
	var hoard: Vector2 = (tents[1] as Vector2) * 1.45
	var across := (tents[1] as Vector2).normalized().orthogonal()
	var loot: Array = [
		{"kind": "chest", "pos": hoard, "rot": _facing(hoard, Vector2.ZERO) + rng.randf_range(-0.2, 0.2)},
		{"kind": "crate", "pos": hoard + across * 1.3, "rot": rng.randf() * TAU},
		{"kind": "sack", "pos": hoard - across * 1.2, "rot": rng.randf() * TAU},
		{"kind": "body", "pos": look + Vector2.from_angle(look_rot - PI * 0.5).rotated(rng.randf_range(-0.4, 0.4)) * 2.3, "rot": rng.randf() * TAU},
		{"kind": "body", "pos": Vector2.from_angle(gate + rng.randf_range(-0.6, 0.6)) * rng.randf_range(2.0, 2.6), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot}


## An old stone quarry (grade 2, v4), cut into a hillside: the worked face in pale stone steps
## at the back (+z, into the hill: IslandGen turns the site so), the masons' treadwheel crane
## over the floor with a block still hanging from its jib, cut blocks stacked by the way out
## (-z), a sledge with a block on it, and the masons' lodge to one side. Loot: a crate of tools
## in the lodge, a sack by the stacks, and a mason under the block that came off the face.
static func quarry(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pieces: Array = [{"piece": "quarry_face", "pos": Vector2(0.0, 7.0), "rot": 0.0, "tiers": 3, "seed": rng.randi()}]
	var crane := Vector2(side * rng.randf_range(2.0, 3.5), rng.randf_range(-0.5, 1.0))
	pieces.append({"piece": "treadwheel", "pos": crane, "rot": rng.randf_range(-0.35, 0.35), "seed": rng.randi()})
	var stacks: Array = []
	for k in 3:
		var at := Vector2(-side * rng.randf_range(4.5, 8.5) + float(k) * side * 1.2, rng.randf_range(-11.0, -4.0) + float(k) * 3.4)
		stacks.append(at)
		pieces.append({"piece": "block_stack", "pos": at, "rot": rng.randf_range(-0.4, 0.4), "rows": rng.randi_range(1, 3), "seed": rng.randi()})
	var sledge := Vector2(side * rng.randf_range(3.0, 6.0), rng.randf_range(-9.0, -6.5))
	pieces.append({"piece": "stone_sledge", "pos": sledge, "rot": rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	# The block that came off the face, where it landed.
	var fell := Vector2(-side * rng.randf_range(1.0, 3.0), rng.randf_range(3.2, 4.2))
	pieces.append({"piece": "block_stack", "pos": fell, "rot": rng.randf() * TAU, "rows": 0, "seed": rng.randi()})
	var lodge := Vector2(side * rng.randf_range(10.0, 11.5), rng.randf_range(-11.5, -9.0))
	var lodge_rot := side * PI * 0.5 + rng.randf_range(-0.2, 0.2)
	var size := Vector2(rng.randf_range(4.0, 4.6), rng.randf_range(3.0, 3.4))
	pieces.append({"piece": "hut", "pos": lodge, "rot": lodge_rot, "size": size, "door_x": 0.0,
		"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "caved": rng.randf() < 0.6, "seed": rng.randi()})
	var stack: Vector2 = stacks[rng.randi() % stacks.size()]
	var loot: Array = [
		{"kind": "crate", "pos": _hut_at(lodge, lodge_rot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 0.6)), "rot": lodge_rot + rng.randf_range(-0.25, 0.25)},
		{"kind": "body", "pos": fell + Vector2(side * rng.randf_range(1.3, 1.7), rng.randf_range(-1.6, -1.0)), "rot": rng.randf() * TAU},
		{"kind": "sack", "pos": stack + Vector2(side * 1.6, rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot}


## The old battlefield (grade 2, v4): where the kingdom's last field army stood and broke. Its
## line ran across the pad (local x), facing the way the dead came (+z): a low bank of turned
## earth in three runs with gaps where it gave, shields lying and leaning along it, spears and
## pikes still stuck in the ground. Behind it (-z): a tattered banner on a leaning pole, the
## army's trebuchet with its counterweight fallen off, the camp's tents (one down), the supply
## wagon, and a row of hasty graves, one of them open from below. Loot: a chest in the
## captain's tent, a crate at the wagon, and two of the fallen on the line.
static func battlefield(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pieces: Array = []
	var line_z := rng.randf_range(5.5, 7.5)
	var runs := [Vector2(-15.0, -6.5), Vector2(-4.0, 4.0), Vector2(6.5, 15.0)]
	var line_at: Array = []
	for run in runs:
		var x0: float = run.x + rng.randf_range(-0.8, 0.8)
		var x1: float = run.y + rng.randf_range(-0.8, 0.8)
		var c := Vector2((x0 + x1) * 0.5, line_z + rng.randf_range(-1.0, 1.0))
		line_at.append(c)
		pieces.append({"piece": "shield_line", "pos": c, "rot": rng.randf_range(-0.12, 0.12), "width": x1 - x0, "seed": rng.randi()})
	var engine := Vector2(-side * rng.randf_range(4.0, 7.0), -rng.randf_range(7.5, 10.0))
	pieces.append({"piece": "trebuchet", "pos": engine, "rot": rng.randf_range(-0.3, 0.3), "seed": rng.randi()})
	var banner := Vector2(side * rng.randf_range(1.0, 3.5), line_z - rng.randf_range(2.5, 3.5))
	pieces.append({"piece": "war_banner", "pos": banner, "rot": rng.randf() * TAU, "cloth": rng.randi() % 8, "seed": rng.randi()})
	var tent := Vector2(side * rng.randf_range(9.0, 12.0), -rng.randf_range(8.0, 11.0))
	var tent_rot := rng.randf_range(-0.3, 0.3)
	var cloth := rng.randi() % 8
	pieces.append({"piece": "tent", "pos": tent, "rot": tent_rot, "cloth": cloth, "fallen": false, "seed": rng.randi()})
	pieces.append({"piece": "tent", "pos": tent + Vector2(-side * 3.8, rng.randf_range(-1.0, 1.0)), "rot": tent_rot + rng.randf_range(-0.3, 0.3),
		"cloth": cloth, "fallen": true, "seed": rng.randi()})
	var wagon := Vector2(side * rng.randf_range(2.0, 5.0), -rng.randf_range(14.0, 16.5))
	var wagon_rot := PI * 0.5 + rng.randf_range(-0.4, 0.4)
	pieces.append({"piece": "cart", "pos": wagon, "rot": wagon_rot, "seed": rng.randi()})
	var graves := Vector2(-side * rng.randf_range(9.0, 12.0), -rng.randf_range(15.0, 17.5))
	pieces.append({"piece": "war_graves", "pos": graves, "rot": rng.randf_range(-0.2, 0.2), "count": rng.randi_range(5, 7), "seed": rng.randi()})
	var loot: Array = [
		{"kind": "chest", "pos": _hut_at(tent, tent_rot, Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.4, 0.2))), "rot": tent_rot + PI * 0.5},
		{"kind": "crate", "pos": wagon + _house_side(Vector2(rng.randf_range(-0.4, 0.4), 2.0), wagon_rot), "rot": wagon_rot + rng.randf_range(-0.3, 0.3)},
	]
	var first := rng.randi() % line_at.size()
	for k in 2:
		var c: Vector2 = line_at[(first + k) % line_at.size()]
		loot.append({"kind": "body", "pos": c + Vector2(rng.randf_range(-2.0, 2.0), -rng.randf_range(1.4, 2.2)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A beacon tower on the cliffs (grade 2, v4): a round stone tower that once held a fire to
## warn ships, its top broken and black from the last fire, the iron fire basket thrown down
## beside it. The keeper's hut and his firewood on the inland side (+z, where the door is), a
## spill of fallen stone toward the sea. Loot: a crate in the hut, a sack at the woodpile, the
## keeper at the tower door.
static func beacon_tower(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = [{"piece": "beacon", "pos": Vector2(0.0, -1.5), "rot": 0.0, "height": rng.randf_range(9.0, 11.0), "seed": rng.randi()}]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "brazier", "pos": Vector2(-side * rng.randf_range(3.8, 4.6), rng.randf_range(-3.5, -1.0)), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var hut := Vector2(side * 5.4, 5.2)
	var hut_rot := -side * rng.randf_range(0.3, 0.6)
	var size := Vector2(rng.randf_range(3.4, 3.8), rng.randf_range(2.8, 3.1))
	pieces.append({"piece": "hut", "pos": hut, "rot": hut_rot, "size": size, "door_x": 0.0,
		"chimney_end": -side, "caved": rng.randf() < 0.5, "seed": rng.randi()})
	var pile := Vector2(-side * 3.6, 6.0)
	pieces.append({"piece": "logpile", "pos": pile, "rot": PI * 0.5 + rng.randf_range(-0.2, 0.2), "length": 2.0, "rows": 3, "seed": rng.randi()})
	var stones: Array = []
	for i in rng.randi_range(8, 12):
		var p := Vector2(rng.randf_range(-3.5, 3.5), -rng.randf_range(4.8, 8.5))
		stones.append({"pos": p, "size": rng.randf_range(0.5, 1.0), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": Vector2.ZERO, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	var loot: Array = [
		{"kind": "crate", "pos": _hut_at(hut, hut_rot, Vector2(rng.randf_range(-0.6, 0.6), -size.y * 0.5 + 0.6)), "rot": hut_rot + rng.randf_range(-0.25, 0.25)},
		{"kind": "sack", "pos": pile + Vector2(rng.randf_range(-0.6, 0.6), 1.2), "rot": rng.randf() * TAU},
		{"kind": "body", "pos": Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(2.4, 3.2)), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot}


## A windmill on a rise (grade 2, v4): an old post mill, its wooden body on one great post
## over a ring of low stone wall, three sails left and the fourth fallen in the grass, a ladder
## up the back. Millstones dumped by the roundhouse. Loot: a crate in the roundhouse, sacks of
## grain by the ladder, and the miller by the fallen sail.
static func windmill(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var lost := rng.randi_range(0, 3) # the sail that fell
	var spin := rng.randf_range(0.0, PI * 0.5)
	var pieces: Array = [{"piece": "windmill", "pos": Vector2.ZERO, "rot": rot, "lost": lost, "spin": spin, "lean": rng.randf_range(-0.06, 0.06), "seed": rng.randi()}]
	# The fallen sail lies off the mill's breast (-z), where it dropped.
	var fall := Vector2(rng.randf_range(-2.5, 2.5), -rng.randf_range(6.5, 8.0))
	pieces.append({"piece": "fallen_sail", "pos": _hut_at(Vector2.ZERO, rot, fall), "rot": rot + rng.randf_range(-0.8, 0.8), "seed": rng.randi()})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "millstones", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * 4.6, rng.randf_range(-1.0, 1.0))), "rot": rot + side * PI * 0.5, "seed": rng.randi()})
	var loot: Array = [
		{"kind": "crate", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-side * 1.4, rng.randf_range(-1.0, 0.4))), "rot": rot + rng.randf_range(-0.3, 0.3)},
		{"kind": "sack", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * rng.randf_range(1.3, 1.9), rng.randf_range(5.0, 5.8))), "rot": rng.randf() * TAU},
		{"kind": "body", "pos": _hut_at(Vector2.ZERO, rot, fall + Vector2(side * rng.randf_range(2.0, 2.6), rng.randf_range(-0.5, 1.0))), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot}


## A hunter's blind (a small find, v4): a stand of poles with a plank floor head high, a
## ladder up, where someone waited for deer and something came for them instead. Loot: the
## hunter, fallen from the stand, and their game bag at the ladder's foot.
static func hunters_blind(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var pieces: Array = [{"piece": "blind", "pos": Vector2.ZERO, "rot": rot, "height": rng.randf_range(2.2, 2.7), "seed": rng.randi()}]
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var loot: Array = [
		{"kind": "body", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * rng.randf_range(1.9, 2.4), rng.randf_range(-0.8, 0.6))), "rot": rng.randf() * TAU},
		{"kind": "sack", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-side * rng.randf_range(0.5, 0.9), 1.9)), "rot": rng.randf() * TAU},
	]
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot)}


## A charcoal burner's camp (a small find, v4): the earth-covered clamp still breathing a
## little smoke-black, the cord of wood waiting to go in, the burner's cold fire. Loot: the
## burner and the crate they kept their pay and tools in.
static func charcoal_camp(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var rot := rng.randf() * TAU
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pieces: Array = [{"piece": "clamp", "pos": Vector2(0.0, -0.6), "rot": rot, "radius": rng.randf_range(1.4, 1.8), "seed": rng.randi()}]
	pieces.append({"piece": "logpile", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * 2.6, 0.4)), "rot": rot + PI * 0.5 + rng.randf_range(-0.2, 0.2),
		"length": 1.8, "rows": 3, "seed": rng.randi()})
	pieces.append({"piece": "spade", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-side * 1.9, -1.2)), "rot": rot + rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	var loot: Array = [
		{"kind": "body", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-side * rng.randf_range(1.6, 2.2), rng.randf_range(1.0, 1.8))), "rot": rng.randf() * TAU},
		{"kind": "crate", "pos": _hut_at(Vector2.ZERO, rot, Vector2(side * rng.randf_range(0.4, 0.9), 2.1)), "rot": rot + rng.randf_range(-0.3, 0.3)},
	]
	return {"pieces": pieces, "loot": loot, "bare": _find_clearing(rot)}

## The trodden patch round a small find, kept clear of grass (is_bare) so you can spot it.
static func _find_clearing(rot: float) -> Array:
	return [{"pos": Vector2.ZERO, "rot": rot, "half": Vector2(3.0, 3.0)}]

## For a site by a river: the pad direction (before the site's rot) toward the nearest water,
## from the river distance field round it. Zero off a kingdom or with no river in reach.
static func _river_side(r: Dictionary) -> Vector2:
	if not WorldGen.is_kingdom():
		return Vector2.ZERO
	var p: Vector3 = r.get("pos", Vector3.ZERO)
	var e := 6.0
	var g := Vector2(WorldGen.river_distance(p.x + e, p.z) - WorldGen.river_distance(p.x - e, p.z),
		WorldGen.river_distance(p.x, p.z + e) - WorldGen.river_distance(p.x, p.z - e))
	if g.length() < 0.01:
		return Vector2.ZERO
	return (-g).normalized().rotated(float(r.get("rot", 0.0))) # world to pad: undo to_world's turn


## The yaw that turns a piece at `from` so its front (+z) faces `to`.
static func _facing(from: Vector2, to: Vector2) -> float:
	return PI * 0.5 - (to - from).angle()


## True if the footprint `fp` ({pos, rot, half}) lies inside `yard` of the pad's middle and
## stands at least `margin` from every footprint in `taken`.
static func _fits(fp: Dictionary, taken: Array, margin: float, yard: float) -> bool:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if ((fp.pos as Vector2) + _house_side(Vector2(sx * fp.half.x, sz * fp.half.y), fp.rot)).length() > yard:
				return false
	for o in taken:
		if rects_overlap(fp.pos, fp.rot, fp.half, o.pos, o.rot, o.half, margin):
			return false
	return true


## True if `p` is inside the footprint `fp`, grown by `margin`.
static func _in_rect(fp: Dictionary, p: Vector2, margin: float) -> bool:
	var l := (p - (fp.pos as Vector2)).rotated(float(fp.rot))
	return absf(l.x) < fp.half.x + margin and absf(l.y) < fp.half.y + margin


## True if two rectangles (pad position, yaw, half size) come within `margin` of each other
## (separating axes; a piece's local x is `Vector2(1, 0).rotated(-rot)`).
static func rects_overlap(a_pos: Vector2, a_rot: float, a_half: Vector2, b_pos: Vector2, b_rot: float, b_half: Vector2, margin: float) -> bool:
	var axes := [Vector2(1, 0).rotated(-a_rot), Vector2(0, 1).rotated(-a_rot), Vector2(1, 0).rotated(-b_rot), Vector2(0, 1).rotated(-b_rot)]
	var d := b_pos - a_pos
	for ax in axes:
		var ra := absf(a_half.x * (axes[0] as Vector2).dot(ax)) + absf(a_half.y * (axes[1] as Vector2).dot(ax))
		var rb := absf(b_half.x * (axes[2] as Vector2).dot(ax)) + absf(b_half.y * (axes[3] as Vector2).dot(ax))
		if absf(d.dot(ax)) > ra + rb + margin:
			return false
	return true


## A point in the hut's frame (x along its length, z out of its door) on the pad.
static func _hut_at(hut_pos: Vector2, hut_rot: float, local: Vector2) -> Vector2:
	return hut_pos + _house_side(local, hut_rot)


## A point in a piece's own frame (x along its length, z out of its front) moved to the pad.
static func _house_side(local: Vector2, piece_rot: float) -> Vector2:
	return local.rotated(-piece_rot)


## A fishing village (grade 2, v4): the coast's town, facing the sea (+z). Four to five fishers'
## huts and one cottage in a loose arc across the landward side, their doors to the water; the
## well in the middle; the drying racks below them and three boats drawn up at the front. Loot:
## the chest in the cottage if its roof still stands (a crate if not), a crate in two of the
## huts, a sack under two racks, and two of the fishers by their boats.
static func fishing_village(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var n := rng.randi_range(5, 6)
	var cottage_at := rng.randi_range(1, n - 2)
	var crates := 0
	for i in n:
		var t := (float(i) / float(n - 1)) * 2.0 - 1.0 # -1..1 across the arc
		var pos := Vector2(t * 15.0 + rng.randf_range(-1.2, 1.2), -9.0 - (1.0 - t * t) * 4.0 + rng.randf_range(-1.0, 1.0))
		var rot := _facing(pos, Vector2(pos.x * 0.4, 14.0)) + rng.randf_range(-0.15, 0.15)
		if i == cottage_at:
			var size := Vector2(rng.randf_range(5.6, 6.4), rng.randf_range(4.2, 4.6))
			var roof := "whole" if rng.randf() < 0.6 else "half"
			var table_side := -1.0 if rng.randf() < 0.5 else 1.0
			pieces.append({"piece": "cottage", "pos": pos, "rot": rot, "size": size, "roof": roof,
				"door_x": rng.randf_range(-0.4, 0.4), "table_side": table_side, "seed": rng.randi()})
			var back := -size.y * 0.5 + 1.05
			if roof == "whole":
				loot.append({"kind": "chest", "pos": _hut_at(pos, rot, Vector2(-table_side * rng.randf_range(0.6, 1.4), back)), "rot": rot + rng.randf_range(-0.15, 0.15)})
			else:
				loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(rng.randf_range(-1.0, 1.0), back)), "rot": rot + rng.randf_range(-0.3, 0.3)})
			continue
		var size := Vector2(rng.randf_range(3.6, 4.0), rng.randf_range(2.9, 3.2))
		pieces.append({"piece": "hut", "pos": pos, "rot": rot, "size": size, "door_x": rng.randf_range(-0.4, 0.4) * (size.x * 0.5 - 1.0),
			"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "caved": rng.randf() < 0.4, "seed": rng.randi()})
		if crates < 2 and (i % 2 == 0 or n - i <= 2 - crates):
			crates += 1
			loot.append({"kind": "crate", "pos": _hut_at(pos, rot, Vector2(rng.randf_range(-0.9, 0.9), -size.y * 0.5 + 0.6)), "rot": rot + rng.randf_range(-0.25, 0.25)})
	pieces.append({"piece": "well", "pos": Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 1.0)), "rot": rng.randf() * TAU, "seed": rng.randi()})
	for k in 3: # the racks, between the houses and the boats
		var rp := Vector2((float(k) - 1.0) * 9.0 + rng.randf_range(-1.5, 1.5), rng.randf_range(4.0, 6.5))
		var rr := rng.randf_range(-0.25, 0.25)
		pieces.append({"piece": "rack", "pos": rp, "rot": rr, "seed": rng.randi()})
		if k != 1:
			loot.append({"kind": "sack", "pos": rp + _house_side(Vector2(rng.randf_range(-0.6, 0.6), 1.3), rr), "rot": rng.randf() * TAU})
	for k in 3: # the boats drawn up at the front
		var bp := Vector2((float(k) - 1.0) * 7.0 + rng.randf_range(-1.5, 1.5), rng.randf_range(13.5, 16.0))
		var br := PI * 0.5 + rng.randf_range(-0.35, 0.35)
		pieces.append({"piece": "boat", "pos": bp, "rot": br, "seed": rng.randi()})
		if k != 1:
			loot.append({"kind": "body", "pos": bp + _house_side(Vector2(0.0, -1.7), br), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A manor house (grade 3, v4): the seat of one of the old kingdom's lords. A low dressed-stone
## wall round a yard, the gate in the front (+z) and one stretch fallen. The house across the
## back, two storeys of stone and timber; the kitchen wing on one side, the stable along the
## other wall, the round stone dovecote in a front corner, the well in the yard and a cart left
## by the gate. Loot: the lord's chest and a second chest in the house, a crate in the kitchen,
## a crate and a sack at the stable, a sack by the cart, the steward at the house door and a
## guard outside the gate.
static func manor(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var half := Vector2(rng.randf_range(17.0, 18.5), rng.randf_range(14.0, 15.5))
	var at := func(f: Vector2) -> Vector2: return _house_side(f, rot)
	var corners: Array = []
	for f in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		corners.append(at.call(f))
	var side := -1.0 if rng.randf() < 0.5 else 1.0 # the kitchen's side; the stable takes the other
	var breach_edge: int = 1 if side > 0.0 else 3 # the wall behind the kitchen came down
	pieces.append({"piece": "curtain", "pos": Vector2.ZERO, "rot": 0.0, "points": corners, "height": rng.randf_range(1.8, 2.1),
		"wall": 0.7, "merlons": false, "dressed": true, "gate": 2, "gate_w": 3.2,
		"breaches": [{"edge": breach_edge, "at": rng.randf_range(0.55, 0.8), "width": rng.randf_range(3.5, 5.0)}], "seed": rng.randi()})
	# The house across the back, its door to the yard.
	var hsize := Vector2(rng.randf_range(13.0, 14.5), rng.randf_range(7.0, 7.8))
	var house := Vector2(rng.randf_range(-1.0, 1.0), -half.y + 1.8 + hsize.y * 0.5)
	var hx := hsize.x * 0.5
	var hz := hsize.y * 0.5
	var door_x := rng.randf_range(-0.2, 0.2) * hx
	var ts := -side
	pieces.append({"piece": "townhouse", "pos": at.call(house), "rot": rot, "size": hsize, "roof": "whole" if rng.randf() < 0.6 else "half",
		"door_x": door_x, "table_side": ts, "chimney_end": side, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": at.call(house + Vector2(ts * rng.randf_range(1.5, hx - 1.4), -hz + 1.05)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "chest", "pos": at.call(house + Vector2(-ts * rng.randf_range(2.0, hx - 1.4), -hz + 1.05)), "rot": rot + rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "body", "pos": at.call(house + Vector2(door_x + rng.randf_range(-0.5, 0.5), hz + rng.randf_range(1.3, 1.8))), "rot": rng.randf() * TAU})
	# The kitchen wing along one side wall, in front of the house, door to the yard.
	var ksize := Vector2(rng.randf_range(7.5, 8.5), rng.randf_range(5.0, 5.6))
	var kitchen := Vector2(side * (half.x - 1.4 - ksize.y * 0.5), -half.y + 1.8 + hsize.y + 1.2 + ksize.x * 0.5)
	var krot := rot - side * PI * 0.5 # its front (+z) toward the yard's middle
	pieces.append({"piece": "cottage", "pos": at.call(kitchen), "rot": krot, "size": ksize, "roof": "half" if rng.randf() < 0.6 else "gone",
		"door_x": rng.randf_range(-1.0, 1.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": at.call(kitchen) + _house_side(Vector2(rng.randf_range(-2.0, 2.0), -ksize.y * 0.5 + 1.05), krot), "rot": krot + rng.randf_range(-0.3, 0.3)})
	# The stable along the other wall.
	var ssize := Vector2(rng.randf_range(9.0, 10.5), rng.randf_range(4.6, 5.2))
	var stable := Vector2(-side * (half.x - 1.4 - ssize.y * 0.5), rng.randf_range(0.0, 2.0))
	var srot := rot + side * PI * 0.5
	pieces.append({"piece": "barn", "pos": at.call(stable), "rot": srot, "size": ssize, "standing": rng.randi_range(1, 2), "seed": rng.randi()})
	var stood: int = pieces.back().standing
	loot.append({"kind": "crate", "pos": at.call(stable) + _house_side(Vector2(rng.randf_range(-2.5, 2.5), ssize.y * 0.5 + 1.0), srot), "rot": srot + rng.randf_range(-0.4, 0.4)})
	loot.append({"kind": "sack", "pos": at.call(stable) + _house_side(_barn_floor(Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-0.8, 0.8)), stood), srot), "rot": rng.randf() * TAU})
	# The dovecote in the front corner on the kitchen's side, the well in the yard.
	var dove := Vector2(side * (half.x - 3.2), half.y - 3.2)
	pieces.append({"piece": "dovecote", "pos": at.call(dove), "rot": rot + PI * 0.25 * side, "seed": rng.randi()})
	var well := Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(2.0, 4.5))
	pieces.append({"piece": "well", "pos": at.call(well), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var cart := Vector2(-side * rng.randf_range(3.5, 6.0), half.y - rng.randf_range(4.0, 5.0))
	var cart_rot := rng.randf() * TAU
	pieces.append({"piece": "cart", "pos": at.call(cart), "rot": cart_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": at.call(cart) + Vector2(0.0, -2.2).rotated(-cart_rot), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": at.call(Vector2(rng.randf_range(-1.0, 1.0), half.y + rng.randf_range(1.5, 2.5))), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A coaching inn (grade 2, v4): a hamlet on the king's road, which runs along local x through
## the middle. On one side (-z) the inn, a two-storey townhouse with its door to the road, and
## its stable; on the other (+z) the smithy with the smith's bench out front, and a cottage;
## the well at one end and a cart left on the verge. Loot: the innkeeper's chest and the inn's
## last guest at its door, a sack in the stable, a crate in the smithy and in the cottage, a
## sack in the cart and someone who fell on the road.
static func coaching_inn(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var flip := -1.0 if rng.randf() < 0.5 else 1.0 # which way along the road the inn sits
	# The inn, back from the road, its door to it.
	var isize := Vector2(rng.randf_range(11.5, 12.5), rng.randf_range(6.8, 7.4))
	var inn := Vector2(-4.0 * flip, -6.6 - isize.y * 0.5)
	var ihx := isize.x * 0.5
	var ihz := isize.y * 0.5
	var door_x := rng.randf_range(-0.2, 0.2) * ihx
	var ts := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "townhouse", "pos": inn, "rot": 0.0, "size": isize, "roof": "whole" if rng.randf() < 0.7 else "half",
		"door_x": door_x, "table_side": ts, "chimney_end": -ts, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(inn, 0.0, Vector2(-ts * rng.randf_range(1.5, ihx - 1.4), -ihz + 1.05)), "rot": rng.randf_range(-0.15, 0.15)})
	loot.append({"kind": "body", "pos": _hut_at(inn, 0.0, Vector2(door_x + rng.randf_range(-0.5, 0.5), ihz + rng.randf_range(1.2, 1.6))), "rot": rng.randf() * TAU})
	# Its stable alongside.
	var ssize := Vector2(rng.randf_range(8.5, 9.5), rng.randf_range(4.6, 5.0))
	var stable := Vector2(8.5 * flip, -6.6 - ssize.y * 0.5)
	pieces.append({"piece": "barn", "pos": stable, "rot": 0.0, "size": ssize, "standing": rng.randi_range(1, 2), "seed": rng.randi()})
	var stood: int = pieces.back().standing
	loot.append({"kind": "sack", "pos": stable + _barn_floor(Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-0.8, 0.6)), stood), "rot": rng.randf() * TAU})
	# Across the road: the smithy with its bench out front, and a cottage.
	var msize := Vector2(rng.randf_range(4.2, 4.6), rng.randf_range(3.2, 3.5))
	var smithy := Vector2(-9.0 * flip, 6.6 + msize.y * 0.5)
	pieces.append({"piece": "hut", "pos": smithy, "rot": PI, "size": msize, "door_x": rng.randf_range(-0.4, 0.4),
		"chimney_end": -1.0 if rng.randf() < 0.5 else 1.0, "caved": rng.randf() < 0.3, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(smithy, PI, Vector2(rng.randf_range(-0.9, 0.9), -msize.y * 0.5 + 0.6)), "rot": PI + rng.randf_range(-0.25, 0.25)})
	pieces.append({"piece": "trestle", "pos": smithy + Vector2(rng.randf_range(-0.6, 0.6) + 3.0 * flip, -msize.y * 0.5 - 0.4), "rot": rng.randf_range(-0.2, 0.2), "seed": rng.randi()})
	var csize := Vector2(rng.randf_range(5.6, 6.2), rng.randf_range(4.2, 4.5))
	var cottage := Vector2(3.0 * flip, 6.6 + csize.y * 0.5)
	pieces.append({"piece": "cottage", "pos": cottage, "rot": PI, "size": csize, "roof": "half" if rng.randf() < 0.5 else "gone",
		"door_x": rng.randf_range(-0.4, 0.4), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(cottage, PI, Vector2(rng.randf_range(-1.0, 1.0), -csize.y * 0.5 + 1.05)), "rot": PI + rng.randf_range(-0.3, 0.3)})
	pieces.append({"piece": "well", "pos": Vector2(12.5 * flip, rng.randf_range(6.0, 7.5)), "rot": rng.randf() * TAU, "seed": rng.randi()})
	# A cart left on the verge, and someone who fell on the road.
	var cart := Vector2(-15.0 * flip + rng.randf_range(-1.0, 1.0), -4.6)
	var cart_rot := PI * 0.5 + rng.randf_range(-0.2, 0.2)
	pieces.append({"piece": "cart", "pos": cart, "rot": cart_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": cart + Vector2(rng.randf_range(-0.5, 0.5), 2.0), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-1.2, 1.2)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A drowned chapel (grade 2, v4): a marsh parish's church the water came up round. The nave
## and its bell tower (the chapel piece, its tower drawn far) in the middle, door to the front
## (+z); the churchyard to one side, a boardwalk of old planks on stakes running out from the
## door across the wet ground. Loot: the parish chest by the altar, one who sheltered in the
## aisle, someone who fell on the boardwalk, a sack by the graves and a crate by the porch.
static func drowned_chapel(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var ch_size := Vector2(rng.randf_range(5.8, 6.4), rng.randf_range(9.5, 10.5))
	var ch_pos := Vector2(0.0, -2.5).rotated(-rot)
	var chx := ch_size.x * 0.5 - CHAPEL_WALL
	var chz := ch_size.y * 0.5 - CHAPEL_WALL
	var chest_side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "chapel", "pos": ch_pos, "rot": rot, "size": ch_size, "tower": rng.randf_range(3.4, 3.8),
		"tower_h": rng.randf_range(11.0, 12.5), "broken": rng.randi_range(0, 3), "chest_side": chest_side, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(ch_pos, rot, Vector2(chest_side * rng.randf_range(1.2, chx - 0.6), -chz + 1.4)), "rot": rot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "body", "pos": _hut_at(ch_pos, rot, Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, chz - 1.6))), "rot": rot + rng.randf_range(-0.25, 0.25)})
	# The churchyard beside the nave.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var gy := _hut_at(ch_pos, rot, Vector2(side * (ch_size.x * 0.5 + 4.0), rng.randf_range(-1.0, 1.0)))
	pieces.append({"piece": "graves", "pos": gy, "rot": rot, "cols": 2, "rows": 3, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": gy + _house_side(Vector2(side * 2.6, rng.randf_range(-1.5, 1.5)), rot), "rot": rng.randf() * TAU})
	# The boardwalk from the door out across the wet ground.
	var door := _hut_at(ch_pos, rot, Vector2(0.0, ch_size.y * 0.5 + 0.6))
	var length := rng.randf_range(7.5, 8.5)
	pieces.append({"piece": "boardwalk", "pos": door, "rot": rot + rng.randf_range(-0.15, 0.15), "length": length, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": door + _house_side(Vector2(1.5 * (1.0 if rng.randf() < 0.5 else -1.0), length * rng.randf_range(0.45, 0.75)), rot), "rot": rng.randf() * TAU}) # fell off the boards
	loot.append({"kind": "crate", "pos": _hut_at(ch_pos, rot, Vector2(-side * (ch_size.x * 0.5 + 1.0), ch_size.y * 0.5 - 0.8)), "rot": rot + rng.randf_range(-0.3, 0.3)})
	# Standing water and reeds all round, the water the chapel drowned in.
	pieces.append({"piece": "marsh_pools", "pos": Vector2.ZERO, "rot": rot, "avoid_side": side, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## An old gallows (grade 1, v4): the hundred's hanging place beside a road (the road runs past
## its +z side). A gallows on a timber stage facing the road, cut ropes still on the beam; a
## gibbet post to one side with its iron cage; and behind them, outside any churchyard, the
## graves of the hanged, dug up from below. Bodies under the stage and the cage, a sack by
## the graves.
static func old_gallows(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var g := Vector2(-side * rng.randf_range(0.8, 1.4), rng.randf_range(1.0, 2.0))
	pieces.append({"piece": "gallows", "pos": g, "rot": rng.randf_range(-0.1, 0.1), "ropes": rng.randi_range(2, 3), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": g + Vector2(rng.randf_range(-1.0, 1.0), 2.0), "rot": rng.randf() * TAU}) # cut down, left where it fell
	var gb := Vector2(side * rng.randf_range(4.6, 5.4), rng.randf_range(0.5, 2.0))
	pieces.append({"piece": "gibbet", "pos": gb, "rot": PI * 0.5 * side + rng.randf_range(-0.3, 0.3), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": gb + Vector2(side * 1.4, rng.randf_range(0.8, 1.4)), "rot": rng.randf() * TAU})
	var gy := Vector2(rng.randf_range(-1.0, 1.0), -rng.randf_range(4.8, 5.4))
	pieces.append({"piece": "graves", "pos": gy, "rot": rng.randf_range(-0.2, 0.2), "cols": 3, "rows": 1, "open": rng.randf() < 0.5, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": gy + Vector2(side * rng.randf_range(3.0, 3.6), rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A plague hamlet (grade 3, v4): the first hamlet the sickness took, which the kingdom shut in
## rather than help. A cordon of sharpened stakes and rope all round (PLAGUE_CORDON), one gap
## barricaded with a cart and crates, a warning post outside it. Inside, three or four
## cottages round the well, doors boarded shut from outside, the dead cart in the middle.
## Outside the cordon by the gate, the graves dug for them, opened from below. Rich, and
## full of the dead: grade 3. Loot: a chest in each cottage that kept its roof, bodies at the
## cart and the barricade, sacks and a crate.
static func plague_hamlet(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var gate := rng.randf() * TAU
	var gate_dir := Vector2.from_angle(gate)
	pieces.append({"piece": "cordon", "pos": Vector2.ZERO, "rot": 0.0, "radius": PLAGUE_CORDON, "gate": gate, "seed": rng.randi()})
	var bpos := gate_dir * PLAGUE_CORDON
	var brot := _facing(bpos, bpos + gate_dir) # the barricade's front faces out
	pieces.append({"piece": "barricade", "pos": bpos, "rot": brot, "width": 5.6, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": gate_dir * (PLAGUE_CORDON - 1.6) + gate_dir.orthogonal() * rng.randf_range(-1.5, 1.5), "rot": rng.randf() * TAU})
	var post := gate_dir * (PLAGUE_CORDON + 3.5) + gate_dir.orthogonal() * (3.2 if rng.randf() < 0.5 else -3.2)
	pieces.append({"piece": "warning_post", "pos": post, "rot": _facing(post, post + gate_dir), "seed": rng.randi()})
	var gy := gate_dir.rotated(rng.randf_range(0.55, 0.75) * (1.0 if rng.randf() < 0.5 else -1.0)) * (PLAGUE_CORDON + 4.5)
	pieces.append({"piece": "graves", "pos": gy, "rot": _facing(gy, Vector2.ZERO), "cols": 3, "rows": 2, "open": true, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": gy * 1.25, "rot": rng.randf() * TAU})
	# The well in the middle, the dead cart beside it.
	pieces.append({"piece": "well", "pos": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var cart := gate_dir * rng.randf_range(3.5, 4.5) + gate_dir.orthogonal() * rng.randf_range(-1.0, 1.0)
	pieces.append({"piece": "cart", "pos": cart, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": cart + gate_dir.orthogonal() * 1.6, "rot": rng.randf() * TAU})
	# The cottages round the well, away from the gate, doors in, boarded from outside.
	var n := rng.randi_range(3, 4)
	var chests := 0
	for k in n:
		var a := gate + PI + (float(k) - float(n - 1) * 0.5) * (TAU * 0.62 / float(n)) + rng.randf_range(-0.1, 0.1)
		var size := Vector2(rng.randf_range(4.6, 5.4), rng.randf_range(3.8, 4.2))
		var hpos := Vector2.from_angle(a) * rng.randf_range(9.5, 10.5)
		var hrot := _facing(hpos, Vector2.ZERO)
		var roof := "whole" if (k == 0 or rng.randf() < 0.4) else ("half" if rng.randf() < 0.6 else "gone")
		var door_x := rng.randf_range(-0.4, 0.4)
		pieces.append({"piece": "cottage", "pos": hpos, "rot": hrot, "size": size, "roof": roof,
			"door_x": door_x, "table_side": 1.0, "seed": rng.randi()})
		if roof != "gone":
			pieces.append({"piece": "door_boards", "pos": _hut_at(hpos, hrot, Vector2(door_x, size.y * 0.5 + 0.12)), "rot": hrot, "seed": rng.randi()})
		if roof == "whole":
			chests += 1
			loot.append({"kind": "chest", "pos": _hut_at(hpos, hrot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 1.05)), "rot": hrot + rng.randf_range(-0.2, 0.2)})
		else:
			loot.append({"kind": "body", "pos": _hut_at(hpos, hrot, Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.5, 0.5))), "rot": rng.randf() * TAU})
	loot.append({"kind": "crate", "pos": cart + gate_dir * 1.4, "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": Vector2.from_angle(gate + PI * 0.5) * rng.randf_range(5.0, 6.0), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A wayside smithy (grade 2, v4): the smith who shod the king's road horses. The road runs
## past its +z side. An open forge under a lean-to facing the road: the hearth and its tall
## stack, bellows, the anvil on its stump, the quench trough. The smith's cottage behind to
## one side, his fuel stacked on the other. Loot: his chest in the cottage, a crate of iron
## by the anvil, a body at the forge, a sack by the woodpile.
static func smithy(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var f := Vector2(-side * rng.randf_range(0.5, 1.5), rng.randf_range(2.0, 3.0))
	pieces.append({"piece": "forge", "pos": f, "rot": rng.randf_range(-0.08, 0.08), "fallen": rng.randf() < 0.4, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": f + Vector2(-1.6, -1.2), "rot": rng.randf_range(-0.3, 0.3)})
	loot.append({"kind": "body", "pos": f + Vector2(rng.randf_range(-1.5, 1.5), 3.2), "rot": rng.randf() * TAU})
	var size := Vector2(rng.randf_range(4.8, 5.4), rng.randf_range(3.8, 4.2))
	var hpos := Vector2(side * rng.randf_range(6.2, 6.8), -rng.randf_range(3.6, 4.4))
	var hrot := _facing(hpos, hpos + Vector2(0.0, 1.0))
	pieces.append({"piece": "cottage", "pos": hpos, "rot": hrot, "size": size, "roof": "half" if rng.randf() < 0.6 else "whole",
		"door_x": rng.randf_range(-0.4, 0.4), "table_side": -side, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(hpos, hrot, Vector2(rng.randf_range(-0.8, 0.8), -size.y * 0.5 + 1.05)), "rot": hrot + rng.randf_range(-0.2, 0.2)})
	var pile := Vector2(-side * rng.randf_range(6.0, 7.0), -rng.randf_range(2.5, 3.5))
	pieces.append({"piece": "logpile", "pos": pile, "rot": PI * 0.5 * side, "length": 2.4, "rows": 3, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": pile + Vector2(side * 1.4, rng.randf_range(1.0, 1.8)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A burning ground (grade 2, v4): where the dead were burned and limed in the first days of the
## Dimming. The pyre in the middle, burned down to a charred stack in a ring of ash; the lime pit
## beside it with its spoil heap and a spade left standing; the death cart that brought them;
## and the cleansers' tent at the edge, one of them fallen in. Loot: the cleansers' chest in the
## standing tent, a crate of their stores by it, a sack on the cart, and two who did not get
## away: one at the pit's edge, one by the pyre.
static func burning_ground(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var pyre := Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
	pieces.append({"piece": "pyre", "pos": pyre, "rot": rot, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": pyre + _house_side(Vector2(rng.randf_range(-1.0, 1.0), 4.2), rot), "rot": rng.randf() * TAU})
	var pit := pyre + _house_side(Vector2(-7.5, rng.randf_range(-1.5, 1.5)), rot)
	pieces.append({"piece": "lime_pit", "pos": pit, "rot": rot, "seed": rng.randi()})
	pieces.append({"piece": "spade", "pos": pit + _house_side(Vector2(2.8, 2.2), rot), "rot": rot + rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": pit + _house_side(Vector2(rng.randf_range(-1.5, 1.5), -2.9), rot), "rot": rng.randf() * TAU})
	var cart := pyre + _house_side(Vector2(7.0, rng.randf_range(-3.0, -1.0)), rot)
	var cart_rot := rot + PI * 0.5 + rng.randf_range(-0.4, 0.4)
	pieces.append({"piece": "cart", "pos": cart, "rot": cart_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": cart + _house_side(Vector2(0.0, -2.2), cart_rot), "rot": rng.randf() * TAU})
	var tent := pyre + _house_side(Vector2(rng.randf_range(-2.0, 2.0), -9.5), rot)
	var trot := _facing(tent, pyre) + PI * 0.5
	pieces.append({"piece": "tent", "pos": tent, "rot": trot, "fallen": false, "cloth": rng.randi() % 8, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": _hut_at(tent, trot, Vector2(rng.randf_range(-0.3, 0.3), -0.2)), "rot": trot + rng.randf_range(-0.2, 0.2)})
	loot.append({"kind": "crate", "pos": _hut_at(tent, trot, Vector2(rng.randf_range(-0.4, 0.4), 2.4)), "rot": trot + rng.randf_range(-0.3, 0.3)})
	var tent2 := pyre + _house_side(Vector2(rng.randf_range(5.0, 7.0), 8.5), rot)
	pieces.append({"piece": "tent", "pos": tent2, "rot": _facing(tent2, pyre) + PI * 0.5, "fallen": true, "cloth": rng.randi() % 8, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": pyre, "rot": rot, "half": Vector2(5.5, 5.5)}, {"pos": pit, "rot": rot, "half": Vector2(3.5, 3.0)}]}


## A hermitage (grade 1, v4): where a holy hermit lived apart in the hills. The stone cell, small
## enough to touch both walls, its door to the cross; the wayside cross they knelt at every
## dawn; the graves of the hermits before them; a garden of a few posts and stones; a bench by
## the door. Loot: the hermit's chest in the cell (a crate if its roof is gone), the hermit
## themself before the cross, and a sack by the garden.
static func hermitage(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0

	# The cell at the back, its door (+z) to the open ground and the cross.
	var size := Vector2(rng.randf_range(4.4, 5.0), rng.randf_range(3.8, 4.2))
	var cell := Vector2(rng.randf_range(-0.6, 0.6), -rng.randf_range(3.2, 3.8))
	var cell_rot := rng.randf_range(-0.15, 0.15)
	var roll := rng.randf()
	var roof := "whole" if roll < 0.3 else ("half" if roll < 0.7 else "gone")
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.3, 0.3) * (hx - 1.2)
	pieces.append({"piece": "cottage", "pos": cell, "rot": cell_rot, "size": size, "roof": roof,
		"door_x": door_x, "table_side": side, "seed": rng.randi()})
	var back := -hz + 0.55 + 0.5
	var cx := -side * rng.randf_range(0.2, hx - 0.55 - 0.7)
	loot.append({"kind": "chest" if roof == "whole" else "crate", "pos": _hut_at(cell, cell_rot, Vector2(cx, back)),
		"rot": cell_rot + rng.randf_range(-0.15, 0.15)})

	# The cross out front, facing the cell's door; the hermit fell before it.
	var cross := Vector2(side * rng.randf_range(1.0, 2.0), rng.randf_range(3.6, 4.4))
	var cross_rot := _facing(cross, cell) + PI # its front (+z) away from the cell, to whoever comes
	pieces.append({"piece": "shrine", "pos": cross, "rot": cross_rot, "lean": rng.randf_range(-0.08, 0.08),
		"roof_fallen": rng.randf() < 0.4, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": cross + _house_side(Vector2(rng.randf_range(-0.3, 0.3), 1.5), cross_rot),
		"rot": rng.randf() * TAU})

	# The bench by the cell door.
	var bench := _hut_at(cell, cell_rot, Vector2(door_x + side * 1.6, hz + 1.1))
	pieces.append({"piece": "bench", "pos": bench, "rot": cell_rot, "toppled": rng.randf() < 0.3, "seed": rng.randi()})

	# The graves of the ones before, on the far side from the cross.
	var gy := Vector2(-side * rng.randf_range(4.6, 5.4), rng.randf_range(0.0, 1.5))
	pieces.append({"piece": "graves", "pos": gy, "rot": rng.randf_range(-0.2, 0.2), "cols": rng.randi_range(1, 2), "rows": 1,
		"full": true, "seed": rng.randi()})

	# The garden: a short run of posts on the cross's side, some down, and a sack by it.
	var g0 := Vector2(side * rng.randf_range(4.2, 4.8), rng.randf_range(-3.0, -2.0))
	var posts: Array = []
	for i in 5:
		var gone := rng.randf() < 0.2
		posts.append({"pos": g0 + Vector2(0.0, float(i) * 1.6), "standing": not gone,
			"lean": rng.randf_range(-0.25, 0.25) if rng.randf() < 0.35 else 0.0})
	pieces.append({"piece": "fence", "pos": g0 + Vector2(0.0, 3.2), "rot": 0.0, "posts": posts, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": g0 + Vector2(-side * 1.2, rng.randf_range(0.8, 2.4)), "rot": rng.randf() * TAU})

	# Stones fallen from the cell, behind it.
	var stones: Array = []
	if roof != "whole":
		for i in rng.randi_range(2, 4):
			var local := Vector2(rng.randf_range(-hx, hx), -(hz + rng.randf_range(0.4, 1.0)))
			stones.append({"pos": _hut_at(cell, cell_rot, local), "size": rng.randf_range(0.3, 0.55), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": cell, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## An old motte (grade 2, v4): the kingdom's first castles were earth. A steep mound (the pad,
## lifted; IslandGen.MOTTE_LIFT) with a ring of stakes round its flat top, the gate to +z, and a
## squat stone keep in the middle where the timber one burned. The last of the garrison by the gate.
static func motte(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var ring := MOTTE_RING + rng.randf_range(-0.4, 0.3)
	pieces.append({"piece": "palisade", "pos": Vector2.ZERO, "rot": 0.0, "radius": ring, "gate": PI * 0.5, "seed": rng.randi()})
	# The keep, a little back from the centre, its door to the gate.
	var keep := Vector2(rng.randf_range(-1.0, 1.0), -rng.randf_range(1.5, 2.5))
	var size := 5.2
	pieces.append({"piece": "watchtower", "pos": keep, "rot": rng.randf_range(-0.15, 0.15), "size": size, "wall": 0.8,
		"height": rng.randf_range(7.5, 9.0), "broken": rng.randi_range(0, 3), "seed": rng.randi()})
	var inner := size * 0.5 - 0.8
	loot.append({"kind": "chest", "pos": keep + Vector2(rng.randf_range(-0.6, 0.6), -inner + 0.5), "rot": rng.randf_range(-0.2, 0.2)})
	# The last of the garrison, just inside the gate.
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-1.5, 1.5), ring - rng.randf_range(1.6, 2.4)), "rot": rng.randf() * TAU})
	# Stores against the stakes on either side of the keep.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	loot.append({"kind": "crate", "pos": Vector2(side * rng.randf_range(6.0, 7.0), rng.randf_range(-2.0, 2.0)), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": Vector2(-side * rng.randf_range(5.5, 6.5), rng.randf_range(-1.0, 3.0)), "rot": rng.randf() * TAU})
	# A cold fire by the gate where the watch sat.
	pieces.append({"piece": "firering", "pos": Vector2(side * rng.randf_range(2.6, 3.4), ring - rng.randf_range(3.2, 4.0)),
		"rot": rng.randf() * TAU, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## A motte's bailey (grade 1, v4): the lower yard at the mound's foot, where the garrison ate,
## slept and kept its horses. A ring of stakes with two gates, one to the mound (-z) and one to
## the fields (+z), a trodden way between them; the hall down one side, the stable down the other,
## the well, a cold fire and the watch's spears by the outer gate. Loot: the hall's chest, a sack
## in the stable, a crate at its front, and the one who held the outer gate. A timber stair runs
## from the back gate up the mound to the motte's own, off this pad (its `reach`).
static func bailey(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	pieces.append({"piece": "palisade", "pos": Vector2.ZERO, "rot": 0.0, "radius": BAILEY_RING, "gate": PI * 0.5,
		"back_gate": -PI * 0.5, "seed": rng.randi()})
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	# The hall, its door to the yard.
	var hsize := Vector2(rng.randf_range(8.6, 9.6), rng.randf_range(4.8, 5.2))
	var hall := Vector2(side * rng.randf_range(6.9, 7.2), rng.randf_range(-0.8, 0.4))
	var hrot := -side * PI * 0.5
	pieces.append({"piece": "cottage", "pos": hall, "rot": hrot, "size": hsize, "roof": "half" if rng.randf() < 0.6 else "gone",
		"door_x": rng.randf_range(-1.0, 1.0), "table_side": 1.0, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": hall + _house_side(Vector2(rng.randf_range(-2.2, 2.2), -hsize.y * 0.5 + 1.05), hrot),
		"rot": hrot + rng.randf_range(-0.15, 0.15)})
	# The stable across the yard from it.
	var ssize := Vector2(rng.randf_range(7.4, 8.4), rng.randf_range(4.0, 4.4))
	var stable := Vector2(-side * rng.randf_range(7.2, 7.5), rng.randf_range(-0.6, 0.6))
	var srot := side * PI * 0.5
	var standing := rng.randi_range(1, 2)
	pieces.append({"piece": "barn", "pos": stable, "rot": srot, "size": ssize, "standing": standing, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": stable + _house_side(_barn_floor(Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-0.6, 0.6)), standing), srot),
		"rot": rng.randf() * TAU})
	loot.append({"kind": "crate", "pos": stable + _house_side(Vector2(rng.randf_range(-2.0, 2.0), ssize.y * 0.5 + 1.0), srot),
		"rot": srot + rng.randf_range(-0.4, 0.4)})
	# The well at the mound's end, off the way through; the watch's fire and spears at the other.
	var well := Vector2(-side * rng.randf_range(3.2, 3.8), -rng.randf_range(7.4, 8.2))
	pieces.append({"piece": "well", "pos": well, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var fire := Vector2(side * rng.randf_range(2.6, 3.2), rng.randf_range(7.2, 7.8))
	pieces.append({"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var rack := Vector2(-side * rng.randf_range(4.2, 4.8), rng.randf_range(8.0, 8.6))
	pieces.append({"piece": "spear_rack", "pos": rack, "rot": _facing(rack, Vector2.ZERO), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-0.8, 0.8), BAILEY_RING - rng.randf_range(1.4, 2.2)), "rot": rng.randf() * TAU})
	pieces.append({"piece": "mound_stair", "pos": Vector2(0.0, -BAILEY_RING), "rot": PI, "length": MOUND_STAIR, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "reach": BAILEY_RING + MOUND_STAIR, "bare": [
		{"pos": Vector2(0.0, -BAILEY_RING - MOUND_STAIR * 0.5), "rot": 0.0, "half": Vector2(1.45, MOUND_STAIR * 0.5)},
		{"pos": Vector2.ZERO, "rot": 0.0, "half": Vector2(1.5, BAILEY_RING)},
		{"pos": Vector2.ZERO, "rot": 0.0, "half": Vector2(3.4, 3.0)},
		{"pos": fire, "rot": 0.0, "half": Vector2(1.5, 1.5)}]}


## A holy well (grade 1, v4): a spring under a little roof where pilgrims came off the road for
## water and a blessing. A rag tree beside it, hung with the strips they tied on for the sick;
## a wayside shrine behind; the last pilgrim lies by the wellhead. The flagged apron stays bare.
static func holy_well(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0

	# The wellhead at the heart, its roof's ridge across the path in (+z).
	var well := Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.6, 0.0))
	var well_rot := rng.randf_range(-0.2, 0.2)
	var roll := rng.randf()
	var roof := "whole" if roll < 0.35 else ("slumped" if roll < 0.75 else "gone")
	pieces.append({"piece": "wellhead", "pos": well, "rot": well_rot, "roof": roof, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": well + _house_side(Vector2(rng.randf_range(-0.6, 0.6), 2.0), well_rot),
		"rot": rng.randf() * TAU})

	# The rag tree to one side, a little back.
	var tree := Vector2(side * rng.randf_range(3.6, 4.4), rng.randf_range(-2.8, -1.6))
	pieces.append({"piece": "rag_tree", "pos": tree, "rot": rng.randf() * TAU, "rags": rng.randi_range(12, 18),
		"seed": rng.randi()})
	loot.append({"kind": "sack", "pos": tree + Vector2(-side * 1.1, rng.randf_range(0.9, 1.5)), "rot": rng.randf() * TAU})

	# The shrine on the other side, facing the path in; the alms box at its foot.
	var shrine := Vector2(-side * rng.randf_range(3.4, 4.0), rng.randf_range(-3.4, -2.6))
	var shrine_rot := rng.randf_range(-0.25, 0.25)
	pieces.append({"piece": "shrine", "pos": shrine, "rot": shrine_rot, "lean": rng.randf_range(-0.06, 0.06),
		"roof_fallen": rng.randf() < 0.3, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": shrine + _house_side(Vector2(side * 1.2, 1.1), shrine_rot),
		"rot": shrine_rot + rng.randf_range(-0.3, 0.3)})

	# A bench for the waiting, out front on the tree's side.
	var bench := Vector2(side * rng.randf_range(1.8, 2.6), rng.randf_range(2.6, 3.4))
	pieces.append({"piece": "bench", "pos": bench, "rot": rng.randf_range(-0.3, 0.3), "toppled": rng.randf() < 0.35,
		"seed": rng.randi()})

	# Stones fallen from the wellhead's roof wall, if it came down.
	var stones: Array = []
	if roof != "whole":
		for i in rng.randi_range(2, 4):
			var a := rng.randf() * TAU
			stones.append({"pos": well + Vector2.from_angle(a) * rng.randf_range(2.0, 2.8), "size": rng.randf_range(0.25, 0.45),
				"rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": well, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	var bare: Array = [{"pos": well, "rot": well_rot, "half": Vector2(HOLY_WELL_APRON, HOLY_WELL_APRON)}]
	return {"pieces": pieces, "loot": loot, "bare": bare}

## A mountain refuge (grade 1, v4): the last shelter below the snow. A low stone hut, its door
## (+z) down the slope toward the way up; a waymark cairn beside it; a bench by the door where
## the climber who didn't come down sat for the last time. Stores inside, a pack by the door.
static func refuge(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var size := Vector2(rng.randf_range(4.0, 4.6), rng.randf_range(3.4, 3.8))
	var hut := Vector2(rng.randf_range(-0.5, 0.5), -rng.randf_range(1.2, 1.8))
	var hut_rot := rng.randf_range(-0.12, 0.12)
	var roof := "whole" if rng.randf() < 0.55 else "half"
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.3, 0.3) * (hx - 1.2)
	pieces.append({"piece": "cottage", "pos": hut, "rot": hut_rot, "size": size, "roof": roof,
		"door_x": door_x, "table_side": side, "seed": rng.randi()})
	loot.append({"kind": "chest" if roof == "whole" else "crate",
		"pos": _hut_at(hut, hut_rot, Vector2(-side * rng.randf_range(0.2, hx - 1.3), -hz + 1.05)), "rot": hut_rot + rng.randf_range(-0.15, 0.15)})
	# The waymark cairn on the far side from the table, out front.
	var cairn := Vector2(-side * rng.randf_range(3.6, 4.4), rng.randf_range(2.6, 3.4))
	pieces.append({"piece": "cairn", "pos": cairn, "rot": rng.randf() * TAU, "height": rng.randf_range(1.6, 2.1), "seed": rng.randi()})
	# The bench by the door, and the climber in front of it.
	var bench := _hut_at(hut, hut_rot, Vector2(door_x + side * 1.5, hz + 1.0))
	pieces.append({"piece": "bench", "pos": bench, "rot": hut_rot, "toppled": false, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": bench + Vector2(rng.randf_range(-0.4, 0.4), 1.1), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": _hut_at(hut, hut_rot, Vector2(door_x - side * 1.3, hz + 0.7)), "rot": rng.randf() * TAU})
	# Stones fallen from the hut's back wall where the frost got in.
	var stones: Array = []
	for i in rng.randi_range(2, 4):
		var local := Vector2(rng.randf_range(-hx, hx), -(hz + rng.randf_range(0.4, 1.0)))
		stones.append({"pos": _hut_at(hut, hut_rot, local), "size": rng.randf_range(0.3, 0.5), "rot": rng.randf() * TAU})
	pieces.append({"piece": "rubble", "pos": hut, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## A roadblock (grade 2, v4): somebody held this road. A barricade of crates and stakes thrown
## across it, two carts dragged over and overturned, the guards' tent, fire and spear rack on the
## -z verge. The road runs through along local x; the stakes face the way the dead came from (-x).
static func roadblock(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var bx := rng.randf_range(-0.6, 0.6)
	# The barricade across the road and its verges: its own x along the site's z, stakes to -x.
	pieces.append({"piece": "barricade", "pos": Vector2(bx, rng.randf_range(-0.4, 0.4)), "rot": -PI * 0.5 + rng.randf_range(-0.12, 0.12),
		"width": ROADBLOCK_ROAD * 2.0 + 2.4, "seed": rng.randi()})
	# Two carts dragged across behind it, one each side of the road's line.
	for k in 2:
		var sz := -1.0 if k == 0 else 1.0
		var c := Vector2(bx + rng.randf_range(2.4, 4.2), sz * rng.randf_range(1.2, 2.4))
		pieces.append({"piece": "cart", "pos": c, "rot": PI * 0.5 + rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	# The guards' camp off the road, behind the line (+x), on the -z verge.
	var camp := Vector2(bx + rng.randf_range(3.4, 4.4), -(ROADBLOCK_ROAD + rng.randf_range(2.8, 3.4)))
	var fallen := rng.randf() < 0.4
	var tent := camp + Vector2(rng.randf_range(-0.8, 0.8), -rng.randf_range(1.9, 2.3))
	pieces.append({"piece": "tent", "pos": tent, "rot": rng.randf_range(-0.3, 0.3), "fallen": fallen, "cloth": rng.randi() % 8,
		"seed": rng.randi()})
	pieces.append({"piece": "firering", "pos": camp + Vector2(rng.randf_range(-2.6, -2.0), rng.randf_range(0.4, 1.0)), "rot": rng.randf() * TAU,
		"seed": rng.randi()})
	pieces.append({"piece": "spear_rack", "pos": camp + Vector2(rng.randf_range(1.8, 2.6), rng.randf_range(0.4, 1.0)), "rot": rng.randf_range(-0.3, 0.3),
		"seed": rng.randi()})
	loot.append({"kind": "crate" if fallen else "chest", "pos": tent + Vector2(rng.randf_range(-0.4, 0.4), 0.0), "rot": rng.randf_range(-0.3, 0.3)})
	# One who held the line, at the barricade's foot behind it; one who didn't make it, out front.
	loot.append({"kind": "body", "pos": Vector2(bx + 1.4, rng.randf_range(-ROADBLOCK_ROAD + 0.8, ROADBLOCK_ROAD - 0.8)), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(bx - rng.randf_range(3.0, 5.0), rng.randf_range(-2.5, 2.5)), "rot": rng.randf() * TAU})
	# The guards' food sack by the fire.
	loot.append({"kind": "sack", "pos": camp + Vector2(rng.randf_range(-1.2, -0.6), rng.randf_range(1.6, 2.2)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}
## A tannery (grade 1, v4): where hides were cured, by a river and away from everyone. A
## log shed at the back, four plank-lined pits of dark liquor in front of it toward the water
## (+z), a hide or two still draped over a rim, and stretching frames to one side. Loot: the
## tanner's stores in the shed, the tanner by the pits, a bundle of hides by the frames.
static func tannery(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var size := Vector2(rng.randf_range(4.2, 4.8), rng.randf_range(3.2, 3.6))
	var hut := Vector2(-side * rng.randf_range(1.6, 2.4), -rng.randf_range(4.6, 5.4))
	var hut_rot := rng.randf_range(-0.12, 0.12)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.0)
	pieces.append({"piece": "hut", "pos": hut, "rot": hut_rot, "size": size, "door_x": door_x,
		"chimney_end": side, "caved": rng.randf() < 0.4, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(hut, hut_rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)), "rot": hut_rot + rng.randf_range(-0.2, 0.2)})
	# The pits: two by two, toward the water.
	var yard_rot := rng.randf_range(-0.1, 0.1)
	var draped := rng.randi() % 4
	for i in 4:
		var at := Vector2(-side * 1.2 + (float(i % 2) - 0.5) * TAN_PIT_GAP, 1.0 + float(i / 2) * TAN_PIT_GAP)
		pieces.append({"piece": "tan_pit", "pos": at.rotated(-yard_rot), "rot": yard_rot + rng.randf_range(-0.06, 0.06),
			"hide": i == draped or rng.randf() < 0.25, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(-side * 1.2 + side * rng.randf_range(2.0, 2.6), rng.randf_range(1.2, 3.0)), "rot": rng.randf() * TAU})
	# The stretching frames, side by side on the other flank.
	for k in 2:
		var at := Vector2(side * rng.randf_range(5.6, 6.4), -1.8 + float(k) * 2.8 + rng.randf_range(-0.3, 0.3))
		pieces.append({"piece": "hide_frame", "pos": at, "rot": PI * 0.5 + rng.randf_range(-0.25, 0.25),
			"bare": rng.randf() < 0.3, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": Vector2(side * rng.randf_range(4.0, 4.6), rng.randf_range(2.6, 3.6)), "rot": rng.randf() * TAU})
	# The pit yard is trodden bare: no grass hides the pits.
	var yard := Vector2(-side * 1.2, 1.0 + TAN_PIT_GAP * 0.5).rotated(-yard_rot)
	var half := TAN_PIT_GAP * 0.5 + 1.3
	pieces.append({"piece": "trodden_earth", "pos": yard, "rot": yard_rot, "half": Vector2(half, half) - Vector2(0.2, 0.2), "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": yard, "rot": yard_rot, "half": Vector2(half, half)}]}


## A lake landing (grade 1, v4): where a fisher kept a boat on one of the island's lakes. A log
## boathouse on the shore, the jetty from its front (+z) out over the water, an upturned boat
## on trestles being tarred, a net rack. Loot: stores in the boathouse, the fisher at the jetty's
## foot, a sack of salt fish by the rack.
static func lake_landing(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var size := Vector2(rng.randf_range(3.8, 4.2), rng.randf_range(3.0, 3.4))
	var hut := Vector2(-side * rng.randf_range(2.6, 3.2), -rng.randf_range(2.6, 3.2))
	var hut_rot := rng.randf_range(-0.15, 0.15)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.0)
	pieces.append({"piece": "hut", "pos": hut, "rot": hut_rot, "size": size, "door_x": door_x,
		"chimney_end": -side, "caved": rng.randf() < 0.35, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(hut, hut_rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)), "rot": hut_rot + rng.randf_range(-0.25, 0.25)})
	# The jetty from the shore straight out toward the lake.
	var foot := Vector2(side * rng.randf_range(0.8, 1.6), rng.randf_range(2.0, 3.0))
	pieces.append({"piece": "jetty", "pos": foot, "rot": rng.randf_range(-0.08, 0.08), "length": JETTY_LENGTH, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": foot + Vector2(-side * 1.4, rng.randf_range(0.6, 1.6)), "rot": rng.randf() * TAU})
	# The boat on its trestles and the net rack, on the far side of the jetty from the boathouse.
	var boat := Vector2(side * rng.randf_range(4.6, 5.4), rng.randf_range(-1.0, 0.6))
	pieces.append({"piece": "boat", "pos": boat, "rot": rng.randf_range(-0.3, 0.3), "seed": rng.randi()})
	var rack := Vector2(side * rng.randf_range(3.6, 4.6), -rng.randf_range(3.6, 4.6))
	var rack_rot := PI * 0.5 + rng.randf_range(-0.2, 0.2)
	pieces.append({"piece": "rack", "pos": rack, "rot": rack_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": rack + Vector2(-side * 1.3, rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## An apiary (grade 1, v4): where a beekeeper kept skeps at a field's edge. A small log hut, two
## plank benches on stone legs set at an angle, each with a row of straw skeps; one skep knocked
## off and lying on its side. Loot: stores in the hut, the beekeeper by the benches, a sack.
static func apiary(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var size := Vector2(rng.randf_range(3.4, 3.8), rng.randf_range(2.8, 3.2))
	var hut := Vector2(side * rng.randf_range(3.2, 3.8), -rng.randf_range(3.2, 3.8))
	var hut_rot := rng.randf_range(-0.2, 0.2)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.0)
	pieces.append({"piece": "hut", "pos": hut, "rot": hut_rot, "size": size, "door_x": door_x,
		"chimney_end": -side, "caved": rng.randf() < 0.3, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(hut, hut_rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)), "rot": hut_rot + rng.randf_range(-0.2, 0.2)})
	# The benches: an open V facing south-ish (+z), out of the wind.
	var knocked := rng.randi() % 2
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var at := Vector2(-side * 1.0 + s * 1.9, rng.randf_range(0.6, 1.4))
		pieces.append({"piece": "skep_bench", "pos": at, "rot": s * rng.randf_range(0.25, 0.45),
			"skeps": rng.randi_range(3, 4), "fallen": k == knocked, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(-side * 1.0 + rng.randf_range(-1.0, 1.0), rng.randf_range(2.8, 3.6)), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": _hut_at(hut, hut_rot, Vector2(door_x + side * 1.2, hz + 0.7)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A peat cutting (grade 1, v4): a long bank cut into the moor, its dark face toward +z and the
## wet cut floor in front; the turves stacked in small ricks to dry beyond it, a spade left in
## the bank, a cutter's tent off to one side. Loot: the cutter on the floor, a sack by the ricks,
## a crate at the tent.
static func peat_cutting(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var bank_z := -rng.randf_range(2.6, 3.4)
	var bank_rot := rng.randf_range(-0.08, 0.08)
	pieces.append({"piece": "peat_bank", "pos": Vector2(0.0, bank_z), "rot": bank_rot, "length": PEAT_BANK, "seed": rng.randi()})
	pieces.append({"piece": "spade", "pos": Vector2(rng.randf_range(-4.0, 4.0), bank_z - 0.5).rotated(-bank_rot), "rot": bank_rot + rng.randf_range(-0.4, 0.4), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-4.5, 4.5), bank_z + PEAT_FLOOR * 0.5).rotated(-bank_rot), "rot": rng.randf() * TAU})
	# The ricks: a row of small stacks on the dry ground beyond the floor.
	var n := rng.randi_range(3, 4)
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * rng.randf_range(2.4, 2.9)
		pieces.append({"piece": "turf_stack", "pos": Vector2(x, rng.randf_range(1.2, 2.4)), "rot": rng.randf_range(-0.4, 0.4),
			"layers": rng.randi_range(4, 5), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": Vector2(side * rng.randf_range(5.6, 6.4), rng.randf_range(1.4, 2.4)), "rot": rng.randf() * TAU})
	# The cutter's tent, off past the end of the ricks.
	var tent := Vector2(-side * rng.randf_range(6.6, 7.4), rng.randf_range(4.0, 5.0))
	pieces.append({"piece": "tent", "pos": tent, "rot": rng.randf_range(-0.4, 0.4), "fallen": rng.randf() < 0.35, "cloth": rng.randi() % 8, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": tent + Vector2(side * 1.6, rng.randf_range(-0.4, 0.4)), "rot": rng.randf() * TAU})
	# The cut floor is bare, wet peat: no grass grows on it.
	var floor_c := Vector2(0.0, bank_z + PEAT_FLOOR * 0.5).rotated(-bank_rot)
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": floor_c, "rot": bank_rot, "half": Vector2(PEAT_BANK * 0.5, PEAT_FLOOR * 0.5 + 0.2)}]}


## Salt pans (grade 1, v4): a grid of shallow clay pans toward the sea (+z), some still holding
## brine, some dried to a white crust, and a boiling hut behind them with a heap of salt by its
## door. Loot: stores in the hut, the salter on the pans' walk, a sack by the heap.
static func salt_pans(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var cols := 3
	var rows := 2
	var grid_rot := rng.randf_range(-0.06, 0.06)
	var step := SALT_PAN + Vector2(SALT_PAN_GAP, SALT_PAN_GAP)
	for a in cols:
		for b in rows:
			var at := Vector2((float(a) - float(cols - 1) * 0.5) * step.x, 2.2 + float(b) * step.y)
			pieces.append({"piece": "salt_pan", "pos": at.rotated(-grid_rot), "rot": grid_rot, "dry": rng.randf() < 0.45, "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(side * step.x * 0.5, 2.2 + step.y * 0.5).rotated(-grid_rot), "rot": rng.randf() * TAU})
	# The boiling hut behind the pans, its chimney on the sea side.
	var size := Vector2(rng.randf_range(3.8, 4.2), rng.randf_range(3.0, 3.4))
	var hut := Vector2(-side * rng.randf_range(2.6, 3.4), -rng.randf_range(3.8, 4.6))
	var hut_rot := rng.randf_range(-0.12, 0.12)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x := rng.randf_range(-0.4, 0.4) * (hx - 1.0)
	pieces.append({"piece": "hut", "pos": hut, "rot": hut_rot, "size": size, "door_x": door_x,
		"chimney_end": side, "caved": rng.randf() < 0.35, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": _hut_at(hut, hut_rot, Vector2(rng.randf_range(-hx + 0.8, hx - 0.8), -hz + 0.6)), "rot": hut_rot + rng.randf_range(-0.2, 0.2)})
	var heap := Vector2(side * rng.randf_range(3.0, 3.8), -rng.randf_range(2.2, 3.0))
	pieces.append({"piece": "salt_heap", "pos": heap, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": heap + Vector2(-side * 1.4, rng.randf_range(-0.5, 0.5)), "rot": rng.randf() * TAU})
	# The pans' floor and walks are bare clay.
	var c := Vector2(0.0, 2.2 + step.y * 0.5).rotated(-grid_rot)
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": c, "rot": grid_rot, "half": Vector2(step.x * 1.5 + 0.3, step.y + 0.3)}]}


## A sawpit (grade 1, v4): where planks were sawn by hand in a woodland clearing. A plank-lined
## pit with a log on cross-beams over it, the long saw still standing in the cut; a stack of
## sawn boards on one side, a pile of logs waiting on the other, stumps round the clearing and
## one felled trunk. Loot: the top sawyer by the pit, a sack by the boards, a crate by the logs.
static func sawpit(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pit_rot := rng.randf_range(-0.15, 0.15)
	pieces.append({"piece": "saw_pit", "pos": Vector2.ZERO, "rot": pit_rot, "sawn": rng.randf_range(0.3, 0.7), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-1.5, 1.5), side * 1.8).rotated(-pit_rot), "rot": rng.randf() * TAU})
	var boards := Vector2(rng.randf_range(-1.0, 1.0), -side * rng.randf_range(3.4, 4.0)).rotated(-pit_rot)
	pieces.append({"piece": "plank_stack", "pos": boards, "rot": pit_rot + rng.randf_range(-0.15, 0.15), "rows": rng.randi_range(4, 6), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": boards + Vector2(side * 2.2, 0.0).rotated(-pit_rot), "rot": rng.randf() * TAU})
	var pile := Vector2(rng.randf_range(-1.0, 1.0), side * rng.randf_range(4.0, 4.6)).rotated(-pit_rot)
	pieces.append({"piece": "logpile", "pos": pile, "rot": pit_rot, "length": rng.randf_range(3.0, 3.6), "rows": rng.randi_range(3, 4), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": pile + Vector2(-2.6, 0.0).rotated(-pit_rot), "rot": rng.randf() * TAU})
	# The clearing: stumps round the edge, kept off the pit, the stacks and the loot.
	var keep := [Vector2.ZERO, boards, pile]
	for l in loot:
		keep.append(l.pos)
	var stumps: Array = []
	for i in rng.randi_range(4, 6):
		for _try in 10:
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 9.0)
			var ok := true
			for c in keep:
				ok = ok and p.distance_to(c) > 2.6
			if ok:
				stumps.append({"pos": p, "size": rng.randf_range(0.45, 0.7), "h": rng.randf_range(0.3, 0.55), "rot": rng.randf() * TAU})
				keep.append(p)
				break
	var a_log := rng.randf() * TAU
	pieces.append({"piece": "stumps", "pos": Vector2.ZERO, "rot": 0.0, "stumps": stumps,
		"felled": {"pos": Vector2.from_angle(a_log) * rng.randf_range(7.0, 8.0), "rot": -a_log + PI * 0.5 + rng.randf_range(-0.3, 0.3), "length": rng.randf_range(3.4, 4.2)},
		"seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": Vector2.ZERO, "rot": pit_rot, "half": SAW_PIT * 0.5 + Vector2(1.0, 1.0)}]}


## A ford (grade 1, v4): stepping stones across a river where no bridge was built, from this
## bank (+z toward the water) to the far one; a waymark cairn where the crossing starts, a cart
## that stuck going over, abandoned on the bank. Loot: one who didn't make it across on the bank,
## the carter's sack by the wheel, a crate on the cart.
static func ford(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "ford_stones", "pos": Vector2.ZERO, "rot": 0.0, "seed": rng.randi()})
	pieces.append({"piece": "cairn", "pos": Vector2(side * 1.6, 6.0), "rot": rng.randf() * TAU, "height": rng.randf_range(1.3, 1.7), "seed": rng.randi()})
	var cart := Vector2(-side * rng.randf_range(3.6, 4.4), rng.randf_range(-2.0, 0.5))
	var cart_rot := rng.randf_range(-0.5, 0.5)
	pieces.append({"piece": "cart", "pos": cart, "rot": cart_rot, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": cart + Vector2(0.0, 0.2), "rot": cart_rot})
	loot.append({"kind": "sack", "pos": cart + Vector2(side * 1.6, rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(side * rng.randf_range(2.6, 3.4), rng.randf_range(6.4, 7.4)), "rot": rng.randf() * TAU})
	# No grass on the worn path down to the first stone (the kit lays it; the site stands dry).
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": Vector2(0.0, -FORD_PATH_BACK * 0.5 + 0.5), "rot": 0.0, "half": Vector2(0.9, FORD_PATH_BACK * 0.5 + 0.5)}]}


## A lime kiln (grade 1, v4): a squat round kiln of dry stone, its draw arch toward +z, the
## burned lime raked out into a pit in front; limestone blocks stacked to one side, a woodpile of
## fuel to the other, a sledge for hauling. Loot: the burner by the arch, a sack by the stacks,
## a crate by the woodpile.
static func lime_kiln(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var kiln := Vector2(rng.randf_range(-0.6, 0.6), -rng.randf_range(2.2, 2.8))
	pieces.append({"piece": "lime_kiln", "pos": kiln, "rot": rng.randf_range(-0.12, 0.12), "courses": rng.randi_range(4, 6), "seed": rng.randi()})
	pieces.append({"piece": "lime_pit", "pos": kiln + Vector2(rng.randf_range(-0.4, 0.4), 4.4), "rot": rng.randf_range(-0.1, 0.1), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": kiln + Vector2(side * 1.8, 2.4), "rot": rng.randf() * TAU})
	for k in 2:
		var at := Vector2(side * rng.randf_range(4.8, 5.6), -1.6 + float(k) * 2.4)
		pieces.append({"piece": "block_stack", "pos": at, "rot": rng.randf_range(-0.4, 0.4), "rows": rng.randi_range(1, 3), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": Vector2(side * rng.randf_range(3.6, 4.2), rng.randf_range(2.2, 3.0)), "rot": rng.randf() * TAU})
	var pile := Vector2(-side * rng.randf_range(4.6, 5.4), rng.randf_range(-1.6, -0.6))
	pieces.append({"piece": "logpile", "pos": pile, "rot": PI * 0.5 + rng.randf_range(-0.2, 0.2), "length": rng.randf_range(2.2, 2.8), "rows": rng.randi_range(3, 4), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": pile + Vector2(0.0, 1.8), "rot": rng.randf() * TAU})
	pieces.append({"piece": "stone_sledge", "pos": Vector2(side * rng.randf_range(2.6, 3.4), rng.randf_range(4.2, 5.2)), "rot": rng.randf_range(-0.5, 0.5), "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## A potter's yard (grade 1, v4): by a river, where the clay is. A clay pit dug toward the
## water (+z) with a spade left in it; the squat round kiln at the back with its dark firing
## mouth toward the yard; a board of pots set out to dry and a kick wheel under the open sky;
## the heap of broken wasters to one side. Loot: the potter by the kiln, a sack by the board,
## a crate by the wheel.
static func potters_yard(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pit := Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(4.5, 5.5))
	var pit_rot := rng.randf_range(-0.25, 0.25)
	pieces.append({"piece": "clay_pit", "pos": pit, "rot": pit_rot, "seed": rng.randi()})
	pieces.append({"piece": "spade", "pos": pit + Vector2(side * 2.3, -0.6), "rot": rng.randf() * TAU, "seed": rng.randi()})
	var kiln := Vector2(side * rng.randf_range(2.5, 3.5), rng.randf_range(-5.0, -4.2))
	pieces.append({"piece": "pottery_kiln", "pos": kiln, "rot": rng.randf_range(-0.3, 0.3), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": kiln + Vector2(rng.randf_range(-0.6, 0.6), 2.4), "rot": rng.randf() * TAU})
	var board := Vector2(-side * rng.randf_range(3.0, 4.0), rng.randf_range(-3.6, -2.6))
	var board_rot := rng.randf_range(-0.3, 0.3)
	pieces.append({"piece": "ware_board", "pos": board, "rot": board_rot, "pots": rng.randi_range(5, 7), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": board + Vector2(-side * 2.0, 0.8), "rot": rng.randf() * TAU})
	var wheel := Vector2(-side * rng.randf_range(0.2, 0.9), rng.randf_range(-0.6, 0.6))
	pieces.append({"piece": "potters_wheel", "pos": wheel, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": wheel + Vector2(-side * 1.6, 1.4), "rot": rng.randf() * TAU})
	var heap := Vector2(side * rng.randf_range(6.0, 7.0), rng.randf_range(-0.5, 1.5))
	pieces.append({"piece": "waster_heap", "pos": heap, "rot": rng.randf() * TAU, "shards": rng.randi_range(12, 16), "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "bare": [
		{"pos": pit, "rot": pit_rot, "half": CLAY_PIT * 0.5 + Vector2(0.6, 0.6)},
		{"pos": kiln, "rot": 0.0, "half": Vector2(2.2, 2.6)},
		{"pos": heap, "rot": 0.0, "half": Vector2(1.6, 1.6)}]}


## A smugglers' cache (grade 2, v4): a hidden landing at the back of a beach, the sea at +z.
## A boat drawn up and turned over, kegs stacked under a weighted tarp, a cold fire, and a
## post for the signal lantern facing the water. Loot: a chest under the tarp, the lookout by
## the boat, a sack by the fire.
static func smugglers_cache(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var boat := Vector2(side * rng.randf_range(2.8, 3.6), rng.randf_range(3.2, 4.4))
	pieces.append({"piece": "boat", "pos": boat, "rot": PI * 0.5 + rng.randf_range(-0.35, 0.35), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": boat + Vector2(-side * 2.0, rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU})
	var kegs := Vector2(-side * rng.randf_range(2.2, 3.0), rng.randf_range(-3.2, -2.2))
	var kegs_rot := rng.randf_range(-0.3, 0.3)
	pieces.append({"piece": "contraband", "pos": kegs, "rot": kegs_rot, "kegs": rng.randi_range(5, 7), "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": kegs + Vector2(side * 1.9, 0.4).rotated(-kegs_rot), "rot": kegs_rot})
	var fire := Vector2(side * rng.randf_range(1.6, 2.6), rng.randf_range(-3.6, -2.6))
	pieces.append({"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": fire + Vector2(side * 1.6, -0.6), "rot": rng.randf() * TAU})
	pieces.append({"piece": "lantern_post", "pos": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(6.0, 7.0)), "rot": rng.randf_range(-0.2, 0.2), "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": kegs, "rot": kegs_rot, "half": Vector2(2.0, 1.4)}]}


## An ice house (grade 2, v4): a great house's ice store, long forgotten in the trees. A round
## turfed mound with a stone-lined passage running into it from the front (+z), the door torn
## off and lying in the grass; straw bales for packing the ice by the entrance. Loot: a chest
## left in the passage, the last keeper outside, a sack by the bales.
static func ice_house(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var mound := Vector2(0.0, -2.0)
	pieces.append({"piece": "ice_mound", "pos": mound, "rot": 0.0, "door_side": side, "seed": rng.randi()})
	loot.append({"kind": "chest", "pos": mound + Vector2(0.0, ICE_MOUND + 0.4), "rot": 0.0})
	var bales := Vector2(-side * rng.randf_range(3.0, 3.6), rng.randf_range(4.2, 5.0))
	pieces.append({"piece": "straw_bales", "pos": bales, "rot": rng.randf_range(-0.5, 0.5), "bales": rng.randi_range(3, 5), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": bales + Vector2(-side * 1.6, 0.4), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(side * rng.randf_range(3.4, 4.0), rng.randf_range(5.6, 6.6)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": mound + Vector2(0.0, ICE_MOUND + 0.6), "rot": 0.0, "half": Vector2(1.2, 1.4)}]}


## A fish weir (grade 1, v4): on a river bank, the water at +z. The weir itself, a V of
## stakes and wattle out into the stream with wicker traps at its point; on the bank a drying
## rack, spare traps piled by a cold fire. Loot: the fisher on the bank, a sack by the rack, a
## crate by the traps.
static func fish_weir(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "weir", "pos": Vector2.ZERO, "rot": 0.0, "seed": rng.randi()})
	var rack := Vector2(side * rng.randf_range(2.8, 3.6), rng.randf_range(-2.6, -1.4))
	var rack_rot := rng.randf_range(-0.4, 0.4)
	pieces.append({"piece": "rack", "pos": rack, "rot": rack_rot, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": rack + Vector2(0.0, -1.3), "rot": rng.randf() * TAU})
	var fire := Vector2(-side * rng.randf_range(2.4, 3.2), rng.randf_range(-4.2, -3.0))
	pieces.append({"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var traps := fire + Vector2(-side * 2.0, rng.randf_range(0.6, 1.4))
	pieces.append({"piece": "trap_pile", "pos": traps, "rot": rng.randf() * TAU, "traps": rng.randi_range(3, 4), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": traps + Vector2(side * 0.4, -1.5), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(1.2, 2.2)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A tar kiln (grade 1, v4): where pine was burned down for tar. A round funnel pit ringed with
## stones, black inside, split stumps still stacked in it; a plank channel running out of it to
## +z and a barrel under its end, more barrels stood by; a pile of pine stumps waiting. Loot: the
## burner by the channel, a sack by the barrels, a crate by the stumps.
static func tar_kiln(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var pit := Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-2.6, -1.6))
	pieces.append({"piece": "tar_pit", "pos": pit, "rot": rng.randf_range(-0.2, 0.2), "seed": rng.randi()})
	var barrels := pit + Vector2(side * rng.randf_range(2.6, 3.4), TAR_PIT + 3.6)
	pieces.append({"piece": "tar_barrels", "pos": barrels, "rot": rng.randf() * TAU, "barrels": rng.randi_range(3, 5), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": barrels + Vector2(side * 1.6, 0.6), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": pit + Vector2(-side * 1.6, TAR_PIT + 2.4), "rot": rng.randf() * TAU})
	var pile := Vector2(-side * rng.randf_range(5.0, 5.8), rng.randf_range(-3.0, -1.0))
	pieces.append({"piece": "stumps", "pos": Vector2.ZERO, "rot": 0.0, "stumps": [
		{"pos": pile, "size": 0.6, "h": 0.45, "rot": rng.randf() * TAU},
		{"pos": pile + Vector2(0.9, 0.5), "size": 0.55, "h": 0.4, "rot": rng.randf() * TAU},
		{"pos": pile + Vector2(-0.5, 0.9), "size": 0.5, "h": 0.35, "rot": rng.randf() * TAU},
		{"pos": pile + Vector2(0.4, -0.8), "size": 0.65, "h": 0.5, "rot": rng.randf() * TAU}],
		"felled": {"pos": pile + Vector2(side * 0.5, 2.2), "rot": rng.randf_range(-0.4, 0.4), "length": rng.randf_range(3.0, 3.6)},
		"seed": rng.randi()})
	loot.append({"kind": "crate", "pos": pile + Vector2(side * 1.8, -0.6), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot, "bare": [{"pos": pit, "rot": 0.0, "half": Vector2(TAR_PIT + 0.6, TAR_PIT + 0.6)},
		{"pos": pit + Vector2(0.0, TAR_PIT + 1.6), "rot": 0.0, "half": Vector2(0.6, 1.6)}]}


## A tree lookout (grade 1, v4): a sentry's platform built up a dead tree in the woods, a ladder
## of rungs up its trunk on the +z side, and a cold camp at its foot. Loot: the lookout who fell,
## a sack by the bedroll, a crate at the foot of the ladder.
static func tree_lookout(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	pieces.append({"piece": "lookout_tree", "pos": Vector2.ZERO, "rot": 0.0, "height": rng.randf_range(4.2, 5.0), "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": Vector2(side * 1.3, 1.6), "rot": rng.randf() * TAU})
	loot.append({"kind": "body", "pos": Vector2(-side * rng.randf_range(1.8, 2.6), rng.randf_range(-2.2, -1.2)), "rot": rng.randf() * TAU})
	var fire := Vector2(side * rng.randf_range(3.6, 4.4), rng.randf_range(-3.2, -2.2))
	pieces.append({"piece": "firering", "pos": fire, "rot": rng.randf() * TAU, "seed": rng.randi()})
	var bed := fire + Vector2(side * 1.6, 1.4)
	pieces.append({"piece": "bedroll", "pos": bed, "rot": rng.randf_range(-0.6, 0.6), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": bed + Vector2(0.0, 1.3), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## Bell pits (grade 1, v4): shallow shafts sunk into the moor and left, each a dark hole in a
## ring of spoil. The newest still has its windlass over it with the rope down the shaft and a
## basket by the rim; the older ones have slumped into grassy hollows. Loot: the miner by the
## windlass, a sack and a crate among the pits.
static func bell_pits(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var pits: Array = [Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))]
	pieces.append({"piece": "bell_pit", "pos": pits[0], "rot": rng.randf() * TAU, "windlass": true, "age": 0.0, "seed": rng.randi()})
	var n := rng.randi_range(3, 5)
	for i in n:
		for _try in 20:
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.5, 8.0)
			var ok := true
			for q in pits:
				ok = ok and p.distance_to(q) > BELL_PIT * 2.0 + 1.2
			if ok:
				pits.append(p)
				pieces.append({"piece": "bell_pit", "pos": p, "rot": rng.randf() * TAU, "windlass": false, "age": rng.randf_range(0.4, 1.0), "seed": rng.randi()})
				break
	var a := rng.randf() * TAU
	loot.append({"kind": "body", "pos": pits[0] + Vector2.from_angle(a) * (BELL_PIT + 0.9), "rot": rng.randf() * TAU})
	var keep: Array = pits.duplicate()
	keep.append(loot[0].pos)
	for kind in ["sack", "crate"]:
		for _try in 30:
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.5, 8.5)
			var ok := true
			for q in keep:
				ok = ok and p.distance_to(q) > BELL_PIT + 1.0
			if ok:
				loot.append({"kind": kind, "pos": p, "rot": rng.randf() * TAU})
				keep.append(p)
				break
	var bare: Array = []
	for p in pits:
		bare.append({"pos": p, "rot": 0.0, "half": Vector2(BELL_PIT * 0.5, BELL_PIT * 0.5)})
	return {"pieces": pieces, "loot": loot, "bare": bare}


## A hay meadow (grade 1, v4): a field left at haymaking. A row of round haystacks across the
## back, rows of stooks drying in the stubble in front, the hay wain half loaded and a scythe
## dropped where the mowing stopped. Loot: the mower in the stubble, a sack by the stacks, a
## crate on the wain.
static func hay_meadow(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var stacks := rng.randi_range(3, 4)
	for k in stacks:
		var x := -6.0 + 12.0 * (float(k) + 0.5) / float(stacks) + rng.randf_range(-0.6, 0.6)
		pieces.append({"piece": "haystack", "pos": Vector2(x, -6.0 + rng.randf_range(-0.8, 0.8)), "rot": rng.randf() * TAU,
			"height": rng.randf_range(2.4, 3.2), "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": Vector2(side * rng.randf_range(1.0, 3.0), -3.6), "rot": rng.randf() * TAU})
	for row in 2:
		pieces.append({"piece": "stook_row", "pos": Vector2(rng.randf_range(-1.0, 1.0), -0.8 + float(row) * 3.2), "rot": rng.randf_range(-0.12, 0.12),
			"stooks": rng.randi_range(5, 7), "seed": rng.randi()})
	var wain := Vector2(-side * rng.randf_range(5.6, 6.6), rng.randf_range(4.6, 5.8))
	var wain_rot := rng.randf_range(-0.6, 0.6)
	pieces.append({"piece": "cart", "pos": wain, "rot": wain_rot, "seed": rng.randi()})
	pieces.append({"piece": "hay_load", "pos": wain, "rot": wain_rot, "seed": rng.randi()})
	loot.append({"kind": "crate", "pos": wain + Vector2(0.0, 0.2), "rot": wain_rot})
	var mower := Vector2(side * rng.randf_range(4.0, 6.0), rng.randf_range(5.0, 6.6))
	loot.append({"kind": "body", "pos": mower, "rot": rng.randf() * TAU})
	pieces.append({"piece": "scythe", "pos": mower + Vector2(-side * 1.3, rng.randf_range(-0.5, 0.5)), "rot": rng.randf() * TAU, "seed": rng.randi()})
	return {"pieces": pieces, "loot": loot}


## A stone circle (grade 1, v4): a ring of standing stones raised before the kingdom, on a rise.
## Two tall portal stones mark the entrance on the +z side; the rest stand round, some leaning,
## some fallen flat in the turf; a flat altar stone lies in the middle. Loot: one who came to
## the altar and stayed, a crate hidden in the lee of a fallen stone, a sack by the entrance.
static func stone_circle(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var ring := rng.randf_range(8.0, 9.2)
	var n := rng.randi_range(11, 14)
	var stones: Array = [] # [{pos, rot, h, w, d, lean, fallen, portal}]
	var gate := PI * 0.5 # local +z, where the portal stones stand (Vector2.from_angle(PI/2) = +y = +z)
	var fallen_at: Array = []
	for i in n:
		var a := gate + TAU * float(i) / float(n) + rng.randf_range(-0.06, 0.06)
		var portal := i == 0 or i == n - 1
		if portal:
			a = gate + (0.22 if i == 0 else -0.22)
		var at := Vector2.from_angle(a) * (ring + rng.randf_range(-0.3, 0.3))
		var fallen := not portal and rng.randf() < 0.25
		var st := {"pos": at, "rot": -a + PI * 0.5, "h": rng.randf_range(3.2, 3.6) if portal else rng.randf_range(1.8, 2.9),
			"w": rng.randf_range(0.9, 1.3), "d": rng.randf_range(0.45, 0.7), "lean": rng.randf_range(-0.12, 0.12) if rng.randf() < 0.4 else 0.0,
			"fallen": fallen, "portal": portal}
		stones.append(st)
		if fallen:
			fallen_at.append(at)
	pieces.append({"piece": "stone_ring", "pos": Vector2.ZERO, "rot": 0.0, "stones": stones, "seed": rng.randi()})
	var altar_rot := rng.randf_range(-0.2, 0.2)
	pieces.append({"piece": "altar_stone", "pos": Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), "rot": altar_rot, "seed": rng.randi()})
	# The one who came to the altar, on the far side from the entrance.
	loot.append({"kind": "body", "pos": Vector2(rng.randf_range(-0.8, 0.8), -rng.randf_range(2.0, 2.6)), "rot": rng.randf() * TAU})
	# A crate in the lee of a fallen stone (outside the ring), or of the stone opposite the gate.
	var lee: Vector2 = fallen_at[rng.randi() % fallen_at.size()] if not fallen_at.is_empty() else Vector2.from_angle(gate + PI) * ring
	loot.append({"kind": "crate", "pos": lee + lee.normalized() * 1.4, "rot": rng.randf() * TAU})
	# A sack dropped by the entrance.
	loot.append({"kind": "sack", "pos": Vector2(rng.randf_range(-1.2, 1.2), ring - rng.randf_range(1.6, 2.4)), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}


## A shipwreck (grade 2, v4): a merchantman driven ashore and left. The hull lies along the
## beach (local x), heeled over toward the sea so the land side shows its bilge, its ribs
## bare where the planking went; the mast snapped off and lies on the sand inland of it with its
## sail; cargo strewn up the beach. Loot: the master's chest in the sand by the stern, two
## crates washed up the beach, a sack under the sail, and one of the crew at the waterline.
static func shipwreck(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var length := rng.randf_range(14.0, 16.5)
	var stern := -1.0 if rng.randf() < 0.5 else 1.0 # which end (local x) is the stern
	var hull := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(0.5, 1.5))
	var hull_rot := rng.randf_range(-0.2, 0.2)
	pieces.append({"piece": "wreck_hull", "pos": hull, "rot": hull_rot, "length": length, "stern": stern,
		"heel": rng.randf_range(0.35, 0.55), "seed": rng.randi()})
	# The mast, snapped, lying up the beach (-z) from the hull, and its sail.
	var mast := _hut_at(hull, hull_rot, Vector2(rng.randf_range(-2.0, 2.0), -rng.randf_range(5.0, 6.0)))
	var mast_rot := hull_rot + rng.randf_range(-0.35, 0.35)
	pieces.append({"piece": "wreck_mast", "pos": mast, "rot": mast_rot, "length": rng.randf_range(8.0, 9.5), "seed": rng.randi()})
	var sail := _hut_at(hull, hull_rot, Vector2(-stern * rng.randf_range(3.0, 4.5), -rng.randf_range(7.5, 9.0)))
	pieces.append({"piece": "fallen_sail", "pos": sail, "rot": rng.randf() * TAU, "seed": rng.randi()})
	loot.append({"kind": "sack", "pos": sail + Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6)), "rot": rng.randf() * TAU})
	# The master's chest half in the sand by the stern, on the land side.
	loot.append({"kind": "chest", "pos": _hut_at(hull, hull_rot, Vector2(stern * (length * 0.5 - 1.5), -3.2)),
		"rot": hull_rot + rng.randf_range(-0.6, 0.6)})
	# Two crates washed up the beach.
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at := _hut_at(hull, hull_rot, Vector2(side * rng.randf_range(2.0, 5.5), -rng.randf_range(9.5, 11.0)))
		loot.append({"kind": "crate", "pos": at, "rot": rng.randf() * TAU})
	# One of the crew, at the waterline seaward of the bow.
	loot.append({"kind": "body", "pos": _hut_at(hull, hull_rot, Vector2(-stern * rng.randf_range(3.0, 5.0), rng.randf_range(4.0, 5.0))),
		"rot": rng.randf() * TAU})
	# The sand the hull scoured and the tide keeps bare: no marram under it or in its lee.
	var bare: Array = [{"pos": hull, "rot": hull_rot, "half": Vector2(length * 0.5 + 1.5, 4.0)},
		{"pos": _hut_at(hull, hull_rot, Vector2(0.0, -6.5)), "rot": hull_rot, "half": Vector2(length * 0.35, 3.0)}]
	return {"pieces": pieces, "loot": loot, "bare": bare}


## A tithe barn (grade 2, v4): the abbey's great stone barn, where a tenth of every harvest
## was carried. Long buttressed walls with a tall cart door in each side, the gables still
## up, half the roof fallen in on its trusses. Inside, the threshing floor between the doors
## and the last tithe heaped rotting at the ends. A wagon outside one door. Loot: sacks of
## old grain, a crate, a chest in the steward's corner, a body by the wagon.
static func tithe_barn(layout_seed: int, site_pos: Vector3 = Vector3.ZERO) -> Dictionary:
	var rng := _seeded(layout_seed, site_pos)
	var pieces: Array = []
	var loot: Array = []
	var rot := rng.randf() * TAU
	var size := Vector2(rng.randf_range(20.0, 23.0), rng.randf_range(8.6, 9.4)) # x along the barn
	var fallen := rng.randf_range(0.35, 0.6) # share of the roof down
	pieces.append({"piece": "great_barn", "pos": Vector2.ZERO, "rot": rot, "size": size, "fallen": fallen, "seed": rng.randi()})
	var hx := size.x * 0.5 - 1.6
	var hz := size.y * 0.5 - 1.4
	loot.append({"kind": "sack", "pos": _hut_at(Vector2.ZERO, rot, Vector2(-hx + rng.randf_range(0.0, 1.5), rng.randf_range(-hz, hz))), "rot": rng.randf() * TAU})
	loot.append({"kind": "sack", "pos": _hut_at(Vector2.ZERO, rot, Vector2(hx - rng.randf_range(0.0, 1.5), rng.randf_range(-hz, hz))), "rot": rng.randf() * TAU})
	loot.append({"kind": "crate", "pos": _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(-2.0, 2.0), -hz + 0.4)), "rot": rot + rng.randf_range(-0.3, 0.3)})
	var corner := 1.0 if rng.randf() < 0.5 else -1.0
	loot.append({"kind": "chest", "pos": _hut_at(Vector2.ZERO, rot, Vector2(corner * (hx + 0.6), hz - 0.2)), "rot": rot + rng.randf_range(-0.2, 0.2)})
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var wagon := _hut_at(Vector2.ZERO, rot, Vector2(rng.randf_range(-2.0, 2.0), side * (size.y * 0.5 + 4.0)))
	pieces.append({"piece": "cart", "pos": wagon, "rot": rot + rng.randf_range(-0.4, 0.4), "seed": rng.randi()})
	loot.append({"kind": "body", "pos": wagon + _house_side(Vector2(rng.randf_range(1.8, 2.6), side * 1.2), rot), "rot": rng.randf() * TAU})
	return {"pieces": pieces, "loot": loot}
