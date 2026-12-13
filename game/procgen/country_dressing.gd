class_name CountryDressing
## Generator v4: things standing out in the open land between the places, so a walk across the
## fields and moor passes something every minute: haycocks and a scarecrow in the old fields, a
## plough left in a furrow, a bench of straw beehives; standing stones, the odd stone circle and
## a long barrow on the moor; dead trees and fallen logs. One chance per cell of a jittered grid,
## the kind by the ground it falls on. Never on a road, river, water, the spawn plot, a site's
## pad, a field wall or a resource node.
##
## Client only and pure (WorldGen alone): nothing to loot, nothing the server needs. Version 3
## and older have none.

const CELL := 66.0 ## metres: the grid one candidate is drawn from per cell
const KEEP := 0.6 ## share of cells that get one
const SPAWN_CLEAR := 50.0
const SITE_CLEAR := 8.0 ## metres past a site's pad
const WALL_CLEAR := 4.0 ## metres from a field wall or hedge
## What stands where, with weights, by biome. A biome not listed gets nothing.
const BY_BIOME := {
	"farmland": [["haycocks", 4.0], ["scarecrow", 2.0], ["plough", 1.0], ["skeps", 0.6], ["broken_fence", 1.5], ["wayside_cross", 1.2], ["dead_tree", 1.4]], # the tall ones read over the grass
	"moor": [["standing_stone", 3.0], ["barrow", 2.0], ["stone_circle", 0.7], ["boulders", 1.5], ["wayside_cross", 0.5], ["dead_tree", 2.0], ["peat_cuttings", 1.0]],
	"forest": [["fallen_log", 3.0], ["stumps", 2.0], ["dead_tree", 1.0], ["lean_to", 1.2], ["feeding_ground", 1.0]],
	"pine_hills": [["fallen_log", 2.0], ["stumps", 1.5], ["boulders", 1.0], ["standing_stone", 1.0], ["dead_tree", 1.0], ["lean_to", 0.8], ["rock_shelter", 0.6]],
	"stone_hills": [["boulders", 2.5], ["standing_stone", 1.5], ["dead_tree", 1.0], ["rock_shelter", 2.0], ["scree", 1.5]],
	"marsh": [["dead_tree", 2.0], ["fallen_log", 1.0], ["peat_cuttings", 2.5], ["sunk_cart", 1.0]],
}
const KINDS := ["haycocks", "scarecrow", "plough", "skeps", "standing_stone", "barrow", "stone_circle", "dead_tree", "fallen_log",
	"broken_fence", "stumps", "boulders", "wayside_cross", "peat_cuttings", "sunk_cart", "lean_to", "feeding_ground", "rock_shelter", "scree"]
## How far each kind reaches from its spot (metres), for the clearances.
const REACH := {"haycocks": 4.0, "scarecrow": 1.0, "plough": 2.0, "skeps": 1.5, "standing_stone": 1.5,
	"barrow": 6.0, "stone_circle": 9.0, "dead_tree": 2.5, "fallen_log": 4.0,
	"broken_fence": 3.8, "stumps": 4.0, "boulders": 4.0, "wayside_cross": 1.0,
	"peat_cuttings": 4.5, "sunk_cart": 3.0, "lean_to": 3.0, "feeding_ground": 3.5, "rock_shelter": 3.5, "scree": 4.5}

## The chunk layers a part can land in (its RuinKit layer, "Ruin" swapped for "Country").
const LAYERS := ["CountryCone", "CountryRound", "CountryStone", "CountryThatch", "CountryWood"]

static var _cache: Array = []
static var _cache_key := ""


static func enabled() -> bool:
	return WorldGen.is_island() and WorldGen.gen_version() >= WorldGen.ISLAND_FINDS


## Every spot: [{kind, pos: Vector2, yaw, seed}]. Cached per world.
static func spots() -> Array:
	if not enabled():
		return []
	var key := str(WorldGen.config())
	if key == _cache_key:
		return _cache
	_cache = _make_spots()
	_cache_key = key
	return _cache


static func _make_spots() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7019 + 43
	var half := WorldGen.half_size()
	var n := int(ceil(half * 2.0 / CELL))
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var walls := FieldWalls.runs()
	var out: Array = []
	for i in n:
		for j in n:
			# Every draw happens whether the cell is kept or not, so cells never shift each other.
			var p := Vector2(-half + (float(i) + rng.randf_range(0.15, 0.85)) * CELL, -half + (float(j) + rng.randf_range(0.15, 0.85)) * CELL)
			var keep := rng.randf() < KEEP
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var seed := rng.randi()
			if not keep:
				continue
			var h := WorldGen.height(p.x, p.y)
			if h < WorldGen.water_level() + 1.0:
				continue
			var table: Array = BY_BIOME.get(WorldGen.biome_at(p.x, p.y), [])
			if table.is_empty():
				continue
			var kind := _pick(table, roll)
			if kind == "scree":
				yaw = _downhill_yaw(p, yaw) # the fan spills down the slope (+z downhill)
			if _ok(p, float(REACH[kind]), sites, sp, walls):
				out.append({"kind": kind, "pos": p, "yaw": yaw, "seed": seed})
	return out


## The yaw that points a piece's +z down the slope at p; `fallback` where the ground is flat.
static func _downhill_yaw(p: Vector2, fallback: float) -> float:
	var gx := WorldGen.height(p.x + 2.0, p.y) - WorldGen.height(p.x - 2.0, p.y)
	var gz := WorldGen.height(p.x, p.y + 2.0) - WorldGen.height(p.x, p.y - 2.0)
	var down := -Vector2(gx, gz)
	if down.length() < 0.05:
		return fallback
	return atan2(down.x, down.y) # +z of Basis(UP, yaw) is (sin yaw, cos yaw)


static func _pick(table: Array, roll: float) -> String:
	var total := 0.0
	for e in table:
		total += float(e[1])
	var r := roll * total
	for e in table:
		r -= float(e[1])
		if r <= 0.0:
			return str(e[0])
	return str(table[table.size() - 1][0])


static func _ok(p: Vector2, reach: float, sites: Array, sp: Vector3, walls: Array) -> bool:
	if Vector2(p.x - sp.x, p.y - sp.z).length() < SPAWN_CLEAR:
		return false
	# Cheapest first: the sites, then the walls, the roads and rivers, then the ground itself.
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + SITE_CLEAR + reach:
			return false
	for w in walls:
		if _seg_dist(p, w.a, w.b) < WALL_CLEAR + reach:
			return false
	if WorldGen.road_distance(p.x, p.y) < WorldGen.ROAD_HALF_WIDTH + reach + 2.0:
		return false
	if WorldGen.river_distance(p.x, p.y) < WorldGen.RIVER_HALF_WIDTH + reach + 3.0:
		return false
	for k in 6: # the whole of it on dry land
		var q := p + Vector2.from_angle(TAU * k / 6.0) * reach
		if WorldGen.height(q.x, q.y) < WorldGen.water_level() + 0.6:
			return false
	var h := WorldGen.height(p.x, p.y)
	if not ResourceNodes.near(Vector3(p.x, h, p.y), reach + 2.5).is_empty():
		return false
	return true


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Every part of every spot: Array of {name, layer, xform, color}, in world space.
static func parts() -> Array:
	var out: Array = []
	for s in spots():
		dress(out, s)
	return out


static func dress(out: Array, s: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed)
	var o: Vector2 = s.pos
	var yaw: float = s.yaw
	var turn := Basis(Vector3.UP, yaw)
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		var w := Vector2(local.x, local.z).rotated(-yaw)
		var g := o + w
		out.append({"name": n, "layer": layer, "color": c,
			"xform": Transform3D(turn * tilt * Basis.from_scale(sz), Vector3(g.x, WorldGen.height(g.x, g.y) + local.y, g.y))})
	var beam := func(n: String, a: Vector3, b: Vector3, thick: float, c: Color) -> void:
		put.call(n, "RuinWood", (a + b) * 0.5, Vector3(thick, a.distance_to(b), thick), c, RuinKit._along(b - a))
	var hay := Palette.FIBRE.lerp(Palette.SCRUB_DRY, rng.randf_range(0.3, 0.7)).darkened(rng.randf_range(0.08, 0.18)) # old hay, grey-tawny
	var stone := RuinKit.STONE.lerp(RuinKit.MOSS, rng.randf_range(0.05, 0.25)).darkened(rng.randf_range(0.0, 0.1))
	var bark := Palette.OLD_ASH_BARK.lerp(Palette.ROCK, rng.randf_range(0.3, 0.6)) # dead wood, silvered
	match str(s.kind):
		"haycocks":
			# A row of hay stooks left to rot in the field: tied cones of old hay, one slumped.
			var count := rng.randi_range(3, 5)
			for k in count:
				var at := Vector3((float(k) - float(count - 1) * 0.5) * 2.4 + rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.8, 0.8))
				var slump := Basis(Vector3.BACK, rng.randf_range(0.25, 0.4)) if k == count - 1 and rng.randf() < 0.6 else Basis.IDENTITY
				var tall := rng.randf_range(1.6, 2.0)
				var c := hay.darkened(rng.randf_range(0.0, 0.08))
				put.call("haycock", "RuinCone", at + slump * Vector3(0.0, tall * 0.5 - 0.1, 0.0), Vector3(1.6, tall, 1.6), c, slump * Basis(Vector3.UP, rng.randf() * TAU))
				put.call("haycock_cap", "RuinCone", at + slump * Vector3(0.0, tall - 0.05, 0.0), Vector3(0.5, 0.45, 0.5), c.darkened(0.08), slump)
		"scarecrow":
			# A post and crossbar in a ragged coat, a sack head and a hat, leaning in the wind.
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)) * Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))
			var wood := RuinKit.OLD_TIMBER
			put.call("scarecrow_post", "RuinWood", lean * Vector3(0.0, 1.1, 0.0), Vector3(0.1, 2.2, 0.1), wood, lean)
			put.call("scarecrow_arms", "RuinWood", lean * Vector3(0.0, 1.65, 0.0), Vector3(1.6, 0.08, 0.08), wood, lean)
			var coat: Color = Palette.CLOTH[rng.randi() % Palette.CLOTH.size()].lerp(Palette.SAILCLOTH, 0.4).darkened(0.12)
			put.call("scarecrow_coat", "RuinThatch", lean * Vector3(0.0, 1.25, 0.0), Vector3(0.6, 0.85, 0.24), coat, lean)
			for sx in [-1.0, 1.0]:
				put.call("scarecrow_sleeve", "RuinThatch", lean * Vector3(sx * 0.55, 1.58, 0.0), Vector3(0.45, 0.22, 0.2), coat.darkened(0.05), lean * Basis(Vector3.BACK, sx * 0.15))
			put.call("scarecrow_head", "RuinRound", lean * Vector3(0.0, 1.98, 0.0), Vector3(0.32, 0.36, 0.32), Palette.BEDROLL.darkened(0.1), lean)
			put.call("scarecrow_hat", "RuinRound", lean * Vector3(0.0, 2.18, 0.0), Vector3(0.55, 0.05, 0.55), hay.darkened(0.2), lean)
			put.call("scarecrow_hat", "RuinRound", lean * Vector3(0.0, 2.27, 0.0), Vector3(0.3, 0.16, 0.3), hay.darkened(0.22), lean)
		"plough":
			# A wooden plough left where the team was cut loose: the beam and handles, the iron share
			# in the earth, the yoke dropped ahead of it.
			var wood := RuinKit.OLD_TIMBER.darkened(0.05)
			beam.call("plough_beam", Vector3(0.0, 0.15, -1.1), Vector3(0.0, 0.55, 1.2), 0.14, wood)
			for sx in [-1.0, 1.0]:
				beam.call("plough_handle", Vector3(sx * 0.1, 0.25, -0.9), Vector3(sx * 0.35, 1.0, -1.8), 0.07, wood)
			put.call("plough_share", "RuinWood", Vector3(0.0, 0.05, -1.15), Vector3(0.3, 0.12, 0.5), Palette.IRON_RUST, Basis(Vector3.RIGHT, 0.3))
			put.call("plough_yoke", "RuinWood", Vector3(rng.randf_range(-0.6, 0.6), 0.08, 2.4), Vector3(1.6, 0.12, 0.14), wood.darkened(0.05), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))
			put.call("furrow", "RuinThatch", Vector3(0.0, 0.02, -3.0), Vector3(0.5, 0.1, 3.5), Palette.BARE_EARTH.darkened(0.1))
		"skeps":
			# Straw beehives on a plank bench set on two stones, long empty; one knocked off.
			for sx in [-1.0, 1.0]:
				put.call("skep_stone", "RuinStone", Vector3(sx * 0.9, 0.2, 0.0), Vector3(0.4, 0.4, 0.4), stone)
			put.call("skep_bench", "RuinWood", Vector3(0.0, 0.43, 0.0), Vector3(2.3, 0.07, 0.5), RuinKit.OLD_PLANK)
			var fallen := rng.randi() % 3
			for k in 3:
				var x := (float(k) - 1.0) * 0.72
				if k == fallen:
					var tip := Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU)
					put.call("skep", "RuinRound", Vector3(x + 0.2, 0.26, 0.6), Vector3(0.52, 0.5, 0.52), hay.darkened(0.12), tip)
					continue
				put.call("skep", "RuinRound", Vector3(x, 0.6, 0.0), Vector3(0.55, 0.28, 0.55), hay)
				put.call("skep", "RuinRound", Vector3(x, 0.82, 0.0), Vector3(0.42, 0.2, 0.42), hay.lightened(0.03))
				put.call("skep_top", "RuinRound", Vector3(x, 0.97, 0.0), Vector3(0.24, 0.14, 0.24), hay.darkened(0.04))
		"standing_stone":
			# One tall rough slab, leaning, lichened at the foot; on some a second lies fallen.
			var tall := rng.randf_range(2.4, 3.4)
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08))
			put.call("standing_stone", "RuinStone", lean * Vector3(0.0, tall * 0.5 - 0.2, 0.0), Vector3(rng.randf_range(0.8, 1.1), tall, rng.randf_range(0.45, 0.6)), stone, lean)
			put.call("stone_moss", "RuinStone", Vector3(0.0, 0.15, 0.0), Vector3(1.2, 0.3, 0.8), RuinKit.MOSS.lerp(stone, 0.4), Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
			if rng.randf() < 0.4:
				put.call("fallen_stone", "RuinStone", Vector3(rng.randf_range(1.6, 2.2), 0.25, rng.randf_range(-0.6, 0.6)), Vector3(0.9, 0.5, 2.2), stone.darkened(0.08), Basis(Vector3.UP, rng.randf() * TAU))
		"stone_circle":
			# A ring of standing stones on the moor, some fallen, a flat stone in the middle.
			var ring := rng.randf_range(5.5, 7.5)
			var count := rng.randi_range(7, 9)
			for k in count:
				var a := TAU * float(k) / count + rng.randf_range(-0.12, 0.12)
				var at := Vector3(cos(a) * ring, 0.0, sin(a) * ring)
				var face := Basis(Vector3.UP, PI * 0.5 - a)
				var c := stone.darkened(rng.randf_range(0.0, 0.1))
				if rng.randf() < 0.3:
					put.call("circle_stone_fallen", "RuinStone", at + Vector3(0.0, 0.25, 0.0), Vector3(0.9, 0.5, rng.randf_range(1.6, 2.2)), c, face * Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
				else:
					var tall := rng.randf_range(1.3, 2.4)
					var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))
					put.call("circle_stone", "RuinStone", at + face * lean * Vector3(0.0, tall * 0.5 - 0.15, 0.0), Vector3(0.9, tall, 0.5), c, face * lean)
			put.call("altar_stone", "RuinStone", Vector3(0.0, 0.25, 0.0), Vector3(1.8, 0.45, 1.1), stone.darkened(0.06), Basis(Vector3.UP, rng.randf() * TAU))
		"barrow":
			# A long grassed-over burial mound, humped (three laid cylinders, each shorter and
			# higher, like the barrow find), its stone mouth at one end, still sealed.
			var mound := Palette.DRY_GRASS.lerp(Palette.GRASS, 0.3).lerp(Palette.MAP_HEATH, rng.randf_range(0.2, 0.35)).darkened(rng.randf_range(0.04, 0.1))
			var side := Basis(Vector3.BACK, PI * 0.5)
			put.call("barrow_mound", "RuinRound", Vector3(0.0, 0.0, 0.0), Vector3(1.8, 9.0, 4.6), mound.darkened(0.04), side)
			put.call("barrow_mound", "RuinRound", Vector3(-0.3, 0.0, 0.0), Vector3(2.8, 7.0, 3.4), mound, side)
			put.call("barrow_mound", "RuinRound", Vector3(-0.6, 0.35, 0.0), Vector3(2.2, 4.4, 2.5), mound.lightened(0.03), side)
			for sz in [-1.0, 1.0]:
				put.call("barrow_post", "RuinStone", Vector3(4.6, 0.55, sz * 0.55), Vector3(0.5, 1.3, 0.35), stone)
			put.call("barrow_lintel", "RuinStone", Vector3(4.6, 1.25, 0.0), Vector3(0.6, 0.3, 1.7), stone.darkened(0.06), Basis(Vector3.FORWARD, 0.06))
			put.call("barrow_seal", "RuinStone", Vector3(4.5, 0.5, 0.0), Vector3(0.25, 1.0, 0.85), stone.darkened(0.1)) # still sealed: only the find's barrow was broken into
		"dead_tree":
			# A tree long dead: a silvered trunk, two or three bare limbs, one snapped off below.
			var h := rng.randf_range(4.0, 6.0)
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12))
			put.call("dead_trunk", "RuinRound", lean * Vector3(0.0, h * 0.5, 0.0), Vector3(0.42, h, 0.42), bark, lean)
			var top := lean * Vector3(0.0, h * 0.8, 0.0)
			for k in rng.randi_range(2, 3):
				var a := rng.randf() * TAU
				var d := Vector3(cos(a), rng.randf_range(0.6, 1.1), sin(a)).normalized()
				var from := top - lean * Vector3(0.0, float(k) * 0.7, 0.0)
				var length := rng.randf_range(1.4, 2.4)
				put.call("dead_limb", "RuinRound", from + d * length * 0.5, Vector3(0.16, length, 0.16), bark.darkened(0.05), RuinKit._along(d))
			var a2 := rng.randf() * TAU
			put.call("dead_limb_fallen", "RuinRound", Vector3(cos(a2) * 1.8, 0.1, sin(a2) * 1.8), Vector3(0.18, 2.2, 0.18), bark.darkened(0.1),
				Basis(Vector3.UP, -a2) * Basis(Vector3.BACK, PI * 0.5))
		"fallen_log":
			# A big tree down: the trunk along the ground, its root plate torn up at one end, moss.
			var length := rng.randf_range(5.0, 7.5)
			put.call("log_trunk", "RuinRound", Vector3(0.0, 0.35, 0.0), Vector3(0.7, length, 0.7), bark.lerp(Palette.TRUNK, 0.4), Basis(Vector3.BACK, PI * 0.5))
			put.call("log_roots", "RuinRound", Vector3(-length * 0.5 - 0.1, 0.8, 0.0), Vector3(2.0, 0.35, 2.0), Palette.BARE_EARTH.darkened(0.15), Basis(Vector3.BACK, PI * 0.5))
			put.call("log_moss", "RuinRound", Vector3(rng.randf_range(-1.0, 1.0), 0.62, 0.0), Vector3(0.5, length * 0.45, 0.5), RuinKit.MOSS, Basis(Vector3.BACK, PI * 0.5))
			put.call("log_branch", "RuinRound", Vector3(length * 0.3, 0.6, 0.6), Vector3(0.14, 1.6, 0.14), bark, Basis(Vector3.RIGHT, 0.9))

		"broken_fence":
			# What's left of a post-and-rail fence round a field nobody works: a crooked run of
			# posts, some rails still up, some down in the grass, a gap where the gate was.
			var posts := rng.randi_range(4, 5)
			var gap := rng.randi_range(1, posts - 2)
			var wood := RuinKit.OLD_TIMBER.lerp(Palette.ROCK, rng.randf_range(0.15, 0.35))
			var prev := Vector3.INF
			for k in posts:
				var at := Vector3((float(k) - float(posts - 1) * 0.5) * 1.8, 0.0, rng.randf_range(-0.15, 0.15))
				if rng.randf() < 0.15 and k != gap:
					put.call("fence_post_down", "RuinWood", at + Vector3(0.4, 0.06, 0.3), Vector3(0.12, 1.2, 0.12), wood.darkened(0.08), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5))
					prev = Vector3.INF
					continue
				var lean := Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
				put.call("fence_post", "RuinWood", at + lean * Vector3(0.0, 0.55, 0.0), Vector3(0.13, 1.15, 0.13), wood, lean)
				var top := at + lean * Vector3(0.0, 0.95, 0.0)
				if prev != Vector3.INF and k != gap + 1:
					if rng.randf() < 0.6:
						beam.call("fence_rail", prev, top, 0.08, wood.lightened(0.04))
					else:
						var mid := (prev + top) * 0.5
						put.call("fence_rail_down", "RuinWood", Vector3(mid.x, 0.05, mid.z + rng.randf_range(0.2, 0.5)), Vector3(0.08, 2.0, 0.08), wood.darkened(0.05), Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, PI * 0.5))
				prev = top
		"stumps":
			# Where the woodcutters were working when they stopped: stumps, a pile of cut logs.
			for k in rng.randi_range(4, 6):
				var a := rng.randf() * TAU
				var d := rng.randf_range(0.8, 3.4)
				var tall := rng.randf_range(0.3, 0.7)
				put.call("stump", "RuinRound", Vector3(cos(a) * d, tall * 0.5, sin(a) * d), Vector3(rng.randf_range(0.5, 0.75), tall, rng.randf_range(0.5, 0.75)), Palette.TRUNK.lerp(Palette.ROCK, rng.randf_range(0.2, 0.4)))
				put.call("stump_top", "RuinRound", Vector3(cos(a) * d, tall + 0.01, sin(a) * d), Vector3(0.45, 0.03, 0.45), RuinKit.OLD_PLANK.darkened(0.12))
			for k in 3:
				var row := 2 - k # a little stack of cut lengths: 3, 2, 1
				for j in row + 1:
					var y := 0.2 + float(k) * 0.34
					put.call("cut_log", "RuinRound", Vector3(1.0 + float(j) * 0.38 - float(row) * 0.19, y, 2.6), Vector3(0.34, 1.4, 0.34), Palette.TRUNK.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.RIGHT, PI * 0.5))
		"boulders":
			# Glacial boulders dropped on the hillside: two to four big grey stones, half sunk.
			for k in rng.randi_range(2, 4):
				var a := rng.randf() * TAU
				var d := 0.0 if k == 0 else rng.randf_range(1.6, 3.2)
				var sz := Vector3(rng.randf_range(1.2, 2.4), rng.randf_range(0.9, 1.8), rng.randf_range(1.1, 2.2)) * (1.0 if k == 0 else 0.7)
				var c := Palette.ROCK.lerp(RuinKit.MOSS, rng.randf_range(0.0, 0.2)).darkened(rng.randf_range(0.02, 0.12))
				var spin := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
				var at := Vector3(cos(a) * d, sz.y * 0.32, sin(a) * d)
				# Two boxes crossed at 45 degrees and a smaller cap knock the corners off.
				put.call("boulder", "RuinStone", at, sz, c, spin)
				put.call("boulder", "RuinStone", at, Vector3(sz.x * 0.82, sz.y * 0.9, sz.z * 0.82), c.lightened(0.02), spin * Basis(Vector3.UP, PI * 0.25))
				put.call("boulder", "RuinStone", at + Vector3(0.0, sz.y * 0.3, 0.0), Vector3(sz.x * 0.7, sz.y * 0.5, sz.z * 0.7), c.lightened(0.04), spin * Basis(Vector3.UP, PI * 0.125))
		"wayside_cross":
			# A worn stone cross on a stepped base where a path once met the field.
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
			put.call("cross_step", "RuinStone", Vector3(0.0, 0.15, 0.0), Vector3(1.3, 0.3, 1.3), stone.darkened(0.06))
			put.call("cross_step", "RuinStone", Vector3(0.0, 0.42, 0.0), Vector3(0.8, 0.25, 0.8), stone.darkened(0.03))
			put.call("cross_shaft", "RuinStone", Vector3(0.0, 0.55, 0.0) + lean * Vector3(0.0, 0.9, 0.0), Vector3(0.24, 1.8, 0.2), stone, lean)
			if rng.randf() < 0.7:
				put.call("cross_arm", "RuinStone", Vector3(0.0, 0.55, 0.0) + lean * Vector3(0.0, 1.4, 0.0), Vector3(0.8, 0.22, 0.2), stone, lean)
			else: # the arms broken off, lying at the foot
				put.call("cross_arm_fallen", "RuinStone", Vector3(0.9, 0.1, 0.3), Vector3(0.8, 0.2, 0.22), stone.darkened(0.08), Basis(Vector3.UP, rng.randf() * TAU))
		"peat_cuttings":
			# Where the marsh folk cut their fuel: a straight dark bank cut down into the peat,
			# the turves stacked to dry in little open stooks beside it, the slane left stuck in.
			var peat := Palette.BARE_EARTH.lerp(Palette.FIRE_CHAR, 0.6).lerp(Palette.MOSS, 0.15) # black-brown, wet
			var cut := rng.randf_range(4.5, 6.0)
			put.call("peat_bank", "RuinStone", Vector3(0.0, 0.03, -1.0), Vector3(cut, 0.08, 1.1), peat.darkened(0.15))
			put.call("peat_face", "RuinStone", Vector3(0.0, 0.08, -0.4), Vector3(cut, 0.28, 0.5), peat.lightened(0.04), Basis(Vector3.RIGHT, -0.5))
			var stooks := rng.randi_range(3, 5)
			for k in stooks:
				var x := (float(k) - float(stooks - 1) * 0.5) * 1.1 + rng.randf_range(-0.15, 0.15)
				var z := rng.randf_range(0.8, 1.6)
				var c := peat.lightened(rng.randf_range(0.04, 0.12)) # dried paler on top
				for t in 3: # three turves leaned together, one laid across the top
					var a := TAU * float(t) / 3.0 + rng.randf() * 0.3
					put.call("peat_turf", "RuinStone", Vector3(x + cos(a) * 0.12, 0.2, z + sin(a) * 0.12), Vector3(0.12, 0.38, 0.22), c,
						Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.35))
				put.call("peat_turf", "RuinStone", Vector3(x, 0.42, z), Vector3(0.36, 0.1, 0.2), c.lightened(0.03), Basis(Vector3.UP, rng.randf() * TAU))
			if rng.randf() < 0.7:
				var lean := Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.RIGHT, 0.2)
				put.call("slane_haft", "RuinWood", Vector3(cut * 0.5 - 0.4, 0.75, -0.9), Vector3(0.06, 1.3, 0.06), RuinKit.OLD_TIMBER, lean)
				put.call("slane_blade", "RuinWood", Vector3(cut * 0.5 - 0.4, 0.1, -0.9), Vector3(0.2, 0.3, 0.03), RuinKit.IRON, lean)
		"sunk_cart":
			# A cart that went off the causeway and settled into the bog: tipped down at the
			# front, one wheel above the reeds, the other gone under; its load long since rotted.
			var wood := RuinKit.OLD_PLANK.lerp(Palette.MOSS, rng.randf_range(0.15, 0.35)).darkened(0.08)
			var tip := Basis(Vector3.BACK, rng.randf_range(0.18, 0.28)) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
			put.call("cart_bed", "RuinWood", Vector3(0.0, 0.2, 0.0), Vector3(2.6, 0.12, 1.4), wood, tip)
			put.call("cart_side", "RuinWood", Vector3(0.0, 0.42, 0.68), Vector3(2.6, 0.4, 0.08), wood.darkened(0.05), tip)
			if rng.randf() < 0.6:
				put.call("cart_side", "RuinWood", Vector3(0.0, 0.42, -0.68), Vector3(2.6, 0.4, 0.08), wood.darkened(0.08), tip)
			var wheel := Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.FORWARD, 0.15)
			put.call("cart_wheel", "RuinRound", Vector3(0.6, 0.4, 0.82), Vector3(0.95, 0.07, 0.95), wood.darkened(0.15), wheel)
			put.call("cart_hub", "RuinRound", Vector3(0.6, 0.4, 0.86), Vector3(0.22, 0.16, 0.22), RuinKit.IRON, wheel)
			put.call("cart_shaft", "RuinWood", Vector3(-1.9, 0.05, 0.35), Vector3(1.6, 0.08, 0.08), wood.darkened(0.1), Basis(Vector3.UP, 0.1) * Basis(Vector3.BACK, -0.08))
			put.call("bog_water", "RuinStone", Vector3(-0.4, 0.02, 0.0), Vector3(3.6, 0.03, 2.4), Palette.MARSH.lerp(Palette.BARE_EARTH, 0.3).darkened(0.3))
		"lean_to":
			# Someone sheltered here on the run: a ridge pole on two forked posts, branches laid
			# against it on the weather side, a bed of bracken under it, a cold ring of stones.
			var wood := bark.darkened(rng.randf_range(0.0, 0.1))
			for x in [-1.3, 1.3]:
				put.call("lean_fork", "RuinWood", Vector3(x, 0.65, 0.0), Vector3(0.1, 1.3, 0.1), wood)
			put.call("lean_ridge", "RuinWood", Vector3(0.0, 1.28, 0.0), Vector3(3.0, 0.1, 0.1), wood)
			for k in 7:
				var x := -1.3 + float(k) * (2.6 / 6.0) + rng.randf_range(-0.08, 0.08)
				put.call("lean_branch", "RuinWood", Vector3(x, 0.65, -0.7), Vector3(0.07, 1.6, 0.07), wood.darkened(rng.randf_range(0.0, 0.1)),
					Basis(Vector3.RIGHT, -0.85 + rng.randf_range(-0.08, 0.08)))
			put.call("lean_thatch", "RuinThatch", Vector3(0.0, 0.62, -0.6), Vector3(2.7, 0.06, 1.5), Palette.SCRUB_DRY.lerp(Palette.BARE_EARTH, 0.55).darkened(0.3), Basis(Vector3.RIGHT, -0.85)) # dead bracken
			put.call("lean_bed", "RuinThatch", Vector3(0.0, 0.05, -0.2), Vector3(1.9, 0.1, 0.8), Palette.SCRUB_DRY.lerp(Palette.BARE_EARTH, 0.4).darkened(0.1))
			for k in 6: # the fire ring out front, long cold
				var a := TAU * float(k) / 6.0
				put.call("lean_ring", "RuinStone", Vector3(cos(a) * 0.45, 0.08, 1.4 + sin(a) * 0.45), Vector3(0.22, 0.16, 0.2), stone, Basis(Vector3.UP, a))
			put.call("lean_ash", "RuinStone", Vector3(0.0, 0.02, 1.4), Vector3(0.6, 0.03, 0.6), RuinKit.STONE_SOOT)
		"rock_shelter":
			# A slab fallen across two boulders makes a low roof; someone wintered under it: the
			# ground beneath scuffed bare, the back blackened by their fire, a ring of stones, a
			# few bones of what they ate, a pile of kindling never burned.
			var rock := Palette.ROCK.lerp(RuinKit.MOSS, rng.randf_range(0.05, 0.2)).darkened(rng.randf_range(0.02, 0.12))
			for x in [-1.25, 1.25]:
				put.call("shelter_rock", "RuinStone", Vector3(x, 0.55, 0.0), Vector3(rng.randf_range(1.0, 1.3), 1.2, rng.randf_range(1.6, 2.0)), rock.darkened(rng.randf_range(0.0, 0.06)),
					Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)))
			put.call("shelter_slab", "RuinStone", Vector3(0.0, 1.3, -0.1), Vector3(3.4, 0.4, 2.2), rock.lightened(0.03), Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.14)))
			put.call("shelter_soot", "RuinStone", Vector3(0.0, 1.08, -0.1), Vector3(1.6, 0.04, 1.4), RuinKit.STONE_SOOT)
			put.call("shelter_floor", "RuinThatch", Vector3(0.0, 0.015, 0.1), Vector3(1.6, 0.02, 2.0), Palette.BARE_EARTH.lerp(Palette.ROCK, 0.5).darkened(0.3))
			for k in 5: # the fire ring under the lip, long cold
				var a := TAU * float(k) / 5.0
				put.call("shelter_ring", "RuinStone", Vector3(cos(a) * 0.35, 0.07, 0.6 + sin(a) * 0.35), Vector3(0.18, 0.14, 0.16), stone, Basis(Vector3.UP, a))
			put.call("shelter_ash", "RuinStone", Vector3(0.0, 0.02, 0.6), Vector3(0.45, 0.03, 0.45), RuinKit.STONE_SOOT)
			var bone := Palette.LINEN.lerp(Palette.ROCK, 0.5).darkened(0.2)
			for k in 3:
				put.call("shelter_bone", "RuinRound", Vector3(rng.randf_range(-0.6, 0.6), 0.03, rng.randf_range(-0.6, -0.1)), Vector3(0.04, 0.3, 0.04), bone,
					Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5))
			for k in 4: # kindling stacked against one rock
				put.call("shelter_kindling", "RuinWood", Vector3(-0.55, 0.3, -0.5 + float(k) * 0.08), Vector3(0.05, 0.6, 0.05), bark, Basis(Vector3.BACK, 0.35 + float(k) * 0.05))
		"scree":
			# A spill of broken stone down the hill: a fan of rubble widening downslope, a few
			# big blocks that rolled furthest, lichen on the old ones.
			var rock := Palette.ROCK.darkened(rng.randf_range(0.0, 0.1))
			for k in rng.randi_range(14, 20):
				var t := rng.randf()
				var at := Vector3(rng.randf_range(-0.6, 0.6) * (0.6 + t * 2.4), 0.0, -2.5 + t * 5.0)
				var sz := rng.randf_range(0.2, 0.45) * (1.0 + t * 0.8)
				put.call("scree_stone", "RuinStone", at + Vector3(0.0, sz * 0.3, 0.0), Vector3(sz, sz * 0.6, sz * 0.85),
					rock.lerp(RuinKit.MOSS, rng.randf_range(0.0, 0.25)).darkened(rng.randf_range(0.0, 0.08)), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))
			for k in 2:
				var s2 := rng.randf_range(0.5, 0.7)
				put.call("scree_block", "RuinStone", Vector3(rng.randf_range(-1.5, 1.5), s2 * 0.2, rng.randf_range(2.6, 3.6)), Vector3(s2, s2 * 0.6, s2 * 0.85),
					rock.lerp(RuinKit.MOSS, 0.15), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))
		"feeding_ground":
			# Where the dead fed: a deer pulled down and stripped, its ribs up out of the grass,
			# the long bones dragged about, the grass trampled flat and dark. A warning, not loot.
			var bone := Palette.LINEN.lerp(Palette.ROCK, 0.5).darkened(rng.randf_range(0.15, 0.25)) # old bone, weathered grey, never white
			for k in 3: # trampled flat in overlapping scuffs, not a clean patch
				var a := rng.randf() * TAU
				put.call("trampled", "RuinThatch", Vector3(cos(a) * 0.6, 0.015, sin(a) * 0.6), Vector3(rng.randf_range(1.2, 1.8), 0.02, rng.randf_range(0.9, 1.4)),
					Palette.BARE_EARTH.lerp(Palette.MOSS, 0.5).darkened(rng.randf_range(0.2, 0.3)), Basis(Vector3.UP, rng.randf() * TAU))
			put.call("spine", "RuinRound", Vector3(0.0, 0.08, 0.0), Vector3(0.1, 1.3, 0.1), bone, Basis(Vector3.BACK, PI * 0.5))
			for k in 6: # the ribs, curved up in pairs
				var x := -0.45 + floorf(float(k) / 2.0) * 0.3
				var side := 1.0 if k % 2 == 0 else -1.0
				put.call("rib", "RuinWood", Vector3(x, 0.22, side * 0.16), Vector3(0.04, 0.42, 0.05), bone, Basis(Vector3.RIGHT, side * 0.55))
			put.call("skull", "RuinStone", Vector3(0.85, 0.1, 0.05), Vector3(0.32, 0.16, 0.18), bone.darkened(0.05), Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
			for k in rng.randi_range(3, 5): # the legs, dragged off
				var a := rng.randf() * TAU
				var d := rng.randf_range(1.0, 2.6)
				put.call("long_bone", "RuinRound", Vector3(cos(a) * d, 0.04, sin(a) * d), Vector3(0.06, rng.randf_range(0.4, 0.6), 0.06), bone,
					Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5))


## A stook's cone: wide at the foot, near a point at the top, baked darker toward the ground.
static func cone_mesh() -> Mesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 7
	cone.rings = 1
	return Emberlight.bake(cone, 0.3)


## The "CountryDressing" node WorldBuilder adds: one chunked layer per mesh, from the world's
## plan (`world_plan`), so a return landing reads it from WorldCache's file.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "CountryDressing"
	if not enabled():
		return root
	var p := world_plan()
	var meshes := RuinKit._meshes()
	meshes["RuinCone"] = cone_mesh()
	var layers: Dictionary = p.layers
	var keys := layers.keys()
	keys.sort()
	for layer in keys:
		root.add_child(Chunks.build_planned(layer, meshes["Ruin" + str(layer).trim_prefix("Country")], layers[layer], Emberlight.material("solid")))
	return root


## Every part's [xform, color] by chunk layer ("CountryStone", "CountryRound"...), the instances
## the old build drew.
static func layout() -> Dictionary:
	var by_layer := {}
	for p in parts():
		var layer := "Country" + str(p.layer).trim_prefix("Ruin")
		if not by_layer.has(layer):
			by_layer[layer] = []
		by_layer[layer].append([p.xform, p.color])
	return by_layer


## The dressing as plain data, ready to draw: {"spots": `spots()`, "layers": {layer: its
## `Chunks.plan`}}. Rolling every cell over the ground (keeping clear of walls, roads, rivers and
## nodes), dressing each spot on the ground and filling the chunks' buffers was about a quarter
## of a second of every v4 landing (Basics 3); a big island keeps this in WorldCache's file
## instead. The spots ride along so anything reading them doesn't roll the cells again.
static func plan() -> Dictionary:
	var layers := {}
	var lay := layout()
	for layer in lay:
		layers[layer] = Chunks.plan(layer, lay[layer])
	return {"spots": spots(), "layers": layers}


static var _world_plan := {}
static var _world_plan_for: Variant = null ## the WorldGen.config() the plan was made for


## The plan of the world in force (`plan`), worked out once per world, or read back from
## WorldCache's file with `set_world_plan`. The dressing comes from the world's config alone
## (its ground, biomes, roads, sites, field walls and resource nodes), so a new config plans again.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or _world_plan_for != WorldGen.config():
		_world_plan = plan()
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now, and its spots with
## it. False (and nothing changed) unless it is whole (`plan_fits`).
static func set_world_plan(p: Variant) -> bool:
	if not plan_fits(p):
		return false
	_world_plan = p
	_world_plan_for = WorldGen.config()
	_cache = p.spots
	_cache_key = str(WorldGen.config())
	return true


## Whether `p` is a whole dressing plan for the world in force: every layer a dressing layer with
## its buffers whole, every spot a known kind at a point, and nothing at all on a world without
## the dressing or where no spot stands (a cheap check, not a re-roll: the file's key already says
## the same code made it from the same world).
static func plan_fits(p: Variant) -> bool:
	if not p is Dictionary or not p.get("spots") is Array or not p.get("layers") is Dictionary:
		return false
	for layer in p.layers:
		if not layer is String or not LAYERS.has(layer) or not Chunks.plan_ok(p.layers[layer]):
			return false
	for s in p.spots:
		if not s is Dictionary or not KINDS.has(s.get("kind")) or not s.get("pos") is Vector2 or not s.get("yaw") is float or not s.get("seed") is int:
			return false
	if not enabled() and not (p.spots as Array).is_empty():
		return false
	if (p.spots as Array).is_empty() and not (p.layers as Dictionary).is_empty():
		return false
	if not (p.spots as Array).is_empty() and (p.layers as Dictionary).is_empty():
		return false
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null
