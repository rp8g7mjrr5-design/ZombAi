extends TestCase
## World stream, basics 3 (fast to load): the roads' ruts and worn verges with fewer ground reads.
## A strip's halves take the heights already read at their ends, a verge patch's middle takes the
## height read at its centre when it falls exactly there, and every height is one IslandGen call.
## Not one strip may move by a bit: this holds RoadRuts.ruts() and verges() to a frozen copy of
## the old loops on two islands, and asks for fewer ground reads. Puts the world back to Ashgrove.

const CONFIGS := [[1126, 3000.0, WorldGen.ISLAND_FINDS], [5, 2000.0, WorldGen.ISLAND_HILLS]]


func test_same_strips_as_the_old_loops() -> void:
	for cfg in CONFIGS:
		WorldGen.configure(cfg[0], cfg[1], cfg[2])
		var label := "seed %d v%d" % [cfg[0], cfg[2]]
		check(RoadRuts.enabled(), "%s: the island has roads" % label)
		var want_ruts := _frozen_ruts()
		var want_verges := _frozen_verges()
		check(want_ruts.size() > 500 and want_verges.size() > 500, "%s: many strips compared (%d ruts, %d verges)" % [label, want_ruts.size(), want_verges.size()])
		check(var_to_bytes(RoadRuts.ruts()) == var_to_bytes(want_ruts), "%s: every rut bit for bit the old one" % label)
		check(var_to_bytes(RoadRuts.verges()) == var_to_bytes(want_verges), "%s: every verge patch bit for bit the old one" % label)
	WorldGen.reset()


func test_no_roads_no_strips() -> void:
	WorldGen.reset()
	check(RoadRuts.ruts().is_empty() and RoadRuts.verges().is_empty(), "Ashgrove has no roads, so no ruts or verges")


# ---- the old one-thread loops, frozen (road_ruts.gd before ws/builder/ruts-calls) ----

## Every cart rut. Deterministic per world.
static func _frozen_ruts() -> Array:
	var out: Array = []
	if not RoadRuts.enabled():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7393 + 61
	var ends: Array = []
	for b in WorldGen.bridges():
		ends.append(b.a)
		ends.append(b.b)
	var water := WorldGen.water_level()
	for road in WorldGen.roads():
		var line: PackedVector2Array = road
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var seg := a.distance_to(b)
			if seg < 0.01:
				continue
			var dir := (b - a) / seg
			var side := dir.orthogonal()
			var n := maxi(1, int(round(seg / RoadRuts.STEP)))
			for k in n:
				var keep := rng.randf() < RoadRuts.KEEP
				var c := RoadRuts.colour(rng)
				var jit := rng.randf_range(-0.06, 0.06)
				if not keep:
					continue
				var p0 := a.lerp(b, float(k) / float(n))
				var p1 := a.lerp(b, float(k + 1) / float(n))
				var mid := (p0 + p1) * 0.5
				if RoadRuts._near_any(mid, ends, RoadRuts.BRIDGE_CLEAR):
					continue
				for s in [-1.0, 1.0]:
					if rng.randf() > RoadRuts.KEEP_SIDE:
						continue # one rut filled in where the other still shows
					var off: Vector2 = side * (s * RoadRuts.GAUGE + jit)
					var cut := rng.randf_range(0.0, 0.25) # a ragged start, so the strips never meet end to end
					_frozen_strip(out, p0.lerp(p1, cut) + off, p1 + off, c, water, 0)
	return out


## Every verge patch, both sides of every road, off bridges and water, on its own rng so the
## ruts stay where they were. Deterministic per world.
static func _frozen_verges() -> Array:
	var out: Array = []
	if not RoadRuts.enabled():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7411 + 67
	var ends: Array = []
	for b in WorldGen.bridges():
		ends.append(b.a)
		ends.append(b.b)
	var water := WorldGen.water_level()
	var half := WorldGen.ROAD_HALF_WIDTH
	for road in WorldGen.roads():
		var line: PackedVector2Array = road
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var seg := a.distance_to(b)
			if seg < 0.01:
				continue
			var dir := (b - a) / seg
			var side := dir.orthogonal()
			var n := maxi(1, int(round(seg / RoadRuts.VERGE_STEP)))
			for k in n:
				for sd in [-1.0, 1.0]:
					var s: float = sd
					var keep := rng.randf() < RoadRuts.VERGE_KEEP
					var off := half + rng.randf_range(RoadRuts.VERGE_OFF.x, RoadRuts.VERGE_OFF.y)
					var wide := rng.randf_range(RoadRuts.VERGE_WIDE.x, RoadRuts.VERGE_WIDE.y)
					var long := rng.randf_range(RoadRuts.VERGE_LONG.x, RoadRuts.VERGE_LONG.y) * seg / float(n)
					var at := rng.randf_range(-0.3, 0.3)
					var wear := rng.randf_range(RoadRuts.VERGE_WEAR.x, RoadRuts.VERGE_WEAR.y)
					var lift := rng.randf_range(0.004, 0.014) # under the ruts; overlapping patches never tie
					if not keep:
						continue
					var mid := a.lerp(b, (float(k) + 0.5 + at) / float(n)) + side * (s * off)
					if RoadRuts._near_any(mid, ends, RoadRuts.BRIDGE_CLEAR) or WorldGen.road_distance(mid.x, mid.y) < half - 1.0:
						continue # on a bridge, or on the track where another road runs close
					var h := WorldGen.height(mid.x, mid.y)
					var c := RoadRuts.verge_colour(mid.x + side.x * s * wide, mid.y + side.y * s * wide, h, wear)
					_frozen_strip(out, mid - dir * long * 0.5, mid + dir * long * 0.5, c, water, 0, wide, lift)
	return out


## One rut strip from q0 to q1 on the ground; where the ground bends under it (a crest or a dip
## the straight strip would float over or sink into), split in two, RoadRuts.SPLIT_DEPTH times at most.
static func _frozen_strip(out: Array, q0: Vector2, q1: Vector2, c: Color, water: float, depth: int, width := RoadRuts.WIDTH, lift := RoadRuts.LIFT) -> void:
	var h0 := WorldGen.height(q0.x, q0.y)
	var h1 := WorldGen.height(q1.x, q1.y)
	if minf(h0, h1) < water + 0.3:
		return
	var m := (q0 + q1) * 0.5
	var bend := absf(WorldGen.height(m.x, m.y) - (h0 + h1) * 0.5)
	if bend > RoadRuts.BEND_MAX:
		if depth >= RoadRuts.SPLIT_DEPTH:
			return # too broken a bit of ground for a straight strip: the grass has it
		_frozen_strip(out, q0, m, c, water, depth + 1, width, lift)
		_frozen_strip(out, m, q1, c, water, depth + 1, width, lift)
		return
	var from := Vector3(q0.x, h0 + lift, q0.y)
	var to := Vector3(q1.x, h1 + lift, q1.y)
	var along := (to - from).normalized()
	var x := Vector3(along.z, 0.0, -along.x).normalized() # across the road, level
	var y := along.cross(x).normalized() # up off the ground
	var basis := Basis(x * width, y * 0.02, along * from.distance_to(to))
	out.append([Transform3D(basis, (from + to) * 0.5), c])


