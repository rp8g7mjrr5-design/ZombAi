extends TestCase
## World stream, basics 3 (fast to load): v4's country dressing spots (`CountrySpots.make`, which
## the client's country dressing draws and the server's feeding grounds read) found with fewer
## calls: one ground read a look handed to the biome and the node check, and only the ruin sites
## and field walls whose keep-clear reach comes near a grid cell are measured for a spot in it
## (each spot used to measure every site and every one of the 300-odd wall runs). Not one spot may
## move by a bit: this holds make() and spots_of() to a frozen copy of the old walk on three v4
## islands. Puts the world back to Ashgrove.

const CONFIGS := [[1126, 3000.0], [7, 2000.0], [42, 1500.0]]


func test_same_spots_as_the_old_walk() -> void:
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], WorldGen.ISLAND_FINDS)
		var label := "seed %d %d m" % [cfg[0], cfg[1]]
		check(CountrySpots.enabled(), "%s: v4 has country spots" % label)
		var walls := FieldRuns.make()
		var want := _frozen_make(walls)
		check(want.size() > 100, "%s: many spots compared (%d)" % [label, want.size()])
		check(var_to_bytes(CountrySpots.make(walls)) == var_to_bytes(want), "%s: every spot bit for bit the old one" % label)
		var feed := _frozen_make(walls, "feeding_ground")
		check(var_to_bytes(CountrySpots.spots_of("feeding_ground", walls)) == var_to_bytes(feed), "%s: the feeding grounds the old ones (%d)" % [label, feed.size()])
	WorldGen.reset()


func test_the_near_lists_cover_every_kind() -> void:
	var most := 0.0
	for k in CountrySpots.REACH:
		most = maxf(most, float(CountrySpots.REACH[k]))
	check(CountrySpots.MAX_REACH >= most, "MAX_REACH (%.1f) covers the widest kind (%.1f)" % [CountrySpots.MAX_REACH, most])


func test_none_where_none_stand() -> void:
	WorldGen.configure(5, 2000.0, WorldGen.ISLAND_HILLS)
	check(CountrySpots.spots_of("feeding_ground", []).is_empty(), "a v3 island has no country spots")
	WorldGen.reset()
	check(CountrySpots.spots_of("feeding_ground", []).is_empty(), "Ashgrove has no country spots")


# ---- the old walk, frozen (game/shared/country_spots.gd before ws/builder/country-spots-calls) ----

static func _frozen_make(walls: Array, only: String = "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7019 + 43
	var half := WorldGen.half_size()
	var n := int(ceil(half * 2.0 / CountrySpots.CELL))
	var sites := WorldGen.ruin_sites()
	var sp := WorldGen.spawn_point()
	var out: Array = []
	for i in n:
		for j in n:
			# Every draw happens whether the cell is kept or not, so cells never shift each other.
			var p := Vector2(-half + (float(i) + rng.randf_range(0.15, 0.85)) * CountrySpots.CELL, -half + (float(j) + rng.randf_range(0.15, 0.85)) * CountrySpots.CELL)
			var keep := rng.randf() < CountrySpots.KEEP
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var seed := rng.randi()
			if not keep:
				continue
			var h := WorldGen.height(p.x, p.y)
			if h < WorldGen.water_level() + 1.0:
				continue
			var table: Array = CountrySpots.BY_BIOME.get(WorldGen.biome_at(p.x, p.y), [])
			if table.is_empty():
				continue
			var kind := _f_pick(table, roll)
			if only != "" and kind != only:
				continue
			if kind == "scree":
				yaw = _f_downhill_yaw(p, yaw) # the fan spills down the slope (+z downhill)
			if _f_ok(p, float(CountrySpots.REACH[kind]), sites, sp, walls):
				out.append({"kind": kind, "pos": p, "yaw": yaw, "seed": seed})
	return out


## The yaw that points a piece's +z down the slope at p; `fallback` where the ground is flat.
static func _f_downhill_yaw(p: Vector2, fallback: float) -> float:
	var gx := WorldGen.height(p.x + 2.0, p.y) - WorldGen.height(p.x - 2.0, p.y)
	var gz := WorldGen.height(p.x, p.y + 2.0) - WorldGen.height(p.x, p.y - 2.0)
	var down := -Vector2(gx, gz)
	if down.length() < 0.05:
		return fallback
	return atan2(down.x, down.y) # +z of Basis(UP, yaw) is (sin yaw, cos yaw)


static func _f_pick(table: Array, roll: float) -> String:
	var total := 0.0
	for e in table:
		total += float(e[1])
	var r := roll * total
	for e in table:
		r -= float(e[1])
		if r <= 0.0:
			return str(e[0])
	return str(table[table.size() - 1][0])


static func _f_ok(p: Vector2, reach: float, sites: Array, sp: Vector3, walls: Array) -> bool:
	if Vector2(p.x - sp.x, p.y - sp.z).length() < CountrySpots.SPAWN_CLEAR:
		return false
	# Cheapest first: the sites, then the walls, the roads and rivers, then the ground itself.
	for s in sites:
		if Vector2(p.x - s.pos.x, p.y - s.pos.z).length() < float(s.radius) + CountrySpots.SITE_CLEAR + reach:
			return false
	for w in walls:
		if _f_seg_dist(p, w.a, w.b) < CountrySpots.WALL_CLEAR + reach:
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


static func _f_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)
