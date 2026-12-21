class_name RoadRuts
## The king's roads, worn: two cart ruts down every road, darker than the track, broken where
## the grass took them back, so you can follow a road home by eye at noon (world backlog, #382).
## Thin flat strips laid along each road's polyline a few metres at a time, tilted to the ground.
##
## Client only and pure (WorldGen and the roads alone): decoration, nothing the server needs,
## nothing saved. Every island with roads gets them (looks only, so v3 too); Ashgrove has none.
const STEP := 2.5 ## metres of road per rut strip
const GAUGE := 0.75 ## metres from the road's centre line to each rut
const WIDTH := 0.22 ## metres across a rut
const TAPER := 0.3 ## the strip runs full width from -TAPER to +TAPER of its length, then narrows to a point
const RUT_MUD := 0.65 ## how far a rut's colour goes from the track toward damp mud
const KEEP := 0.65 ## share of strips drawn: the rest are where the grass grew back
const LIFT := 0.02 ## metres above the ground, clear of the terrain's own facets
const KEEP_SIDE := 0.85 ## share of each kept strip's two ruts drawn
const BRIDGE_CLEAR := 6.0 ## metres round a bridge's ends kept clear (the deck has its own planks)
const LAYER := "RoadRuts"
## The worn verge: trodden patches along both edges of the track, where carts pulled aside and
## walkers stepped off. Each is the turf beside it gone halfway to the track's earth, laid over the
## track's edge so the ground's triangle steps there read as a frayed edge, not a staircase.
const VERGE_STEP := 3.5 ## metres of road per verge patch
const VERGE_KEEP := 0.7 ## share of patches drawn on each side
const VERGE_OFF := Vector2(-0.3, 1.2) ## metres past the road's edge a patch's centre lies
const VERGE_WIDE := Vector2(1.0, 1.7) ## metres across a patch
const VERGE_LONG := Vector2(1.2, 1.9) ## times VERGE_STEP along the road (they overlap a little)
const VERGE_WEAR := Vector2(0.45, 0.7) ## how far a patch goes from the turf toward the track
const BEND_MAX := 0.06 ## metres the ground may bow under a strip before it is split
const SPLIT_DEPTH := 2 ## a strip splits into quarters at most


static func enabled() -> bool:
	return WorldGen.is_island() and not WorldGen.roads().is_empty()


## The rut colour: the track's earth pressed down and damp, clearly darker than the road round
## it, so the strips read as grooves, not boards lying on the track (they read as pale planks at
## noon when they were only a little darker: the lit top of a flat strip shows lighter than the
## terrain's own shading). Muted (art bible).
static func colour(rng: RandomNumberGenerator) -> Color:
	return Palette.ROAD_TRACK.lerp(Palette.MUD, RUT_MUD).darkened(rng.randf_range(0.14, 0.24))


## The worn verge's colour at (x, z): the turf there (`Palette.ground_at` as if no road were
## near) pressed toward the track's earth by `wear`, a touch dusty. Muted (art bible).
static func verge_colour(x: float, z: float, h: float, wear: float) -> Color:
	var turf := Palette.ground_at(x, z, h, 0.1, 0.0)
	return turf.lerp(Palette.ROAD_TRACK, wear).lightened(0.03)


## Every strip, ruts and verge patches: Array of [Transform3D, Color], world space.
static func instances() -> Array:
	return ruts() + verges()


## Every cart rut. Deterministic per world.
static func ruts() -> Array:
	var out: Array = []
	if not enabled():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7393 + 61
	var ends: Array = []
	for b in WorldGen.bridges():
		ends.append(b.a)
		ends.append(b.b)
	var water := WorldGen.water_level()
	var L := _layout()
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
			var n := maxi(1, int(round(seg / STEP)))
			for k in n:
				var keep := rng.randf() < KEEP
				var c := colour(rng)
				var jit := rng.randf_range(-0.06, 0.06)
				if not keep:
					continue
				var p0 := a.lerp(b, float(k) / float(n))
				var p1 := a.lerp(b, float(k + 1) / float(n))
				var mid := (p0 + p1) * 0.5
				if _near_any(mid, ends, BRIDGE_CLEAR):
					continue
				for s in [-1.0, 1.0]:
					if rng.randf() > KEEP_SIDE:
						continue # one rut filled in where the other still shows
					var off: Vector2 = side * (s * GAUGE + jit)
					var cut := rng.randf_range(0.0, 0.25) # a ragged start, so the strips never meet end to end
					var q0 := p0.lerp(p1, cut) + off
					var q1 := p1 + off
					_strip(out, L, q0, q1, IslandGen.ground(L, q0.x, q0.y), IslandGen.ground(L, q1.x, q1.y), c, water, 0)
	return out


## Every verge patch, both sides of every road, off bridges and water, on its own rng so the
## ruts stay where they were. Deterministic per world.
static func verges() -> Array:
	var out: Array = []
	if not enabled():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) * 7411 + 67
	var ends: Array = []
	for b in WorldGen.bridges():
		ends.append(b.a)
		ends.append(b.b)
	var water := WorldGen.water_level()
	var L := _layout()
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
			var n := maxi(1, int(round(seg / VERGE_STEP)))
			for k in n:
				for sd in [-1.0, 1.0]:
					var s: float = sd
					var keep := rng.randf() < VERGE_KEEP
					var off := half + rng.randf_range(VERGE_OFF.x, VERGE_OFF.y)
					var wide := rng.randf_range(VERGE_WIDE.x, VERGE_WIDE.y)
					var long := rng.randf_range(VERGE_LONG.x, VERGE_LONG.y) * seg / float(n)
					var at := rng.randf_range(-0.3, 0.3)
					var wear := rng.randf_range(VERGE_WEAR.x, VERGE_WEAR.y)
					var lift := rng.randf_range(0.004, 0.014) # under the ruts; overlapping patches never tie
					if not keep:
						continue
					var mid := a.lerp(b, (float(k) + 0.5 + at) / float(n)) + side * (s * off)
					if _near_any(mid, ends, BRIDGE_CLEAR) or WorldGen.road_distance(mid.x, mid.y) < half - 1.0:
						continue # on a bridge, or on the track where another road runs close
					var h := IslandGen.ground(L, mid.x, mid.y)
					var c := verge_colour(mid.x + side.x * s * wide, mid.y + side.y * s * wide, h, wear)
					var q0 := mid - dir * long * 0.5
					var q1 := mid + dir * long * 0.5
					_strip(out, L, q0, q1, IslandGen.ground(L, q0.x, q0.y), IslandGen.ground(L, q1.x, q1.y), c, water, 0, wide, lift, mid, h)
	return out


## One rut strip from q0 to q1 on the ground, whose heights there are h0 and h1; where the ground
## bends under it (a crest or a dip the straight strip would float over or sink into), split in
## two, SPLIT_DEPTH times at most. The halves are handed the heights already read at their ends,
## and `known`'s height `known_h` is taken where the middle falls exactly on it (a verge patch's
## centre), so no point's ground is read twice: the same heights, fewer calls (Basics 3: the ruts
## and verges were about 0.45 s of a cold v4 first landing, most of it in reading the ground).
## `L` is WorldGen's built layout (`_layout`).
static func _strip(out: Array, L: Dictionary, q0: Vector2, q1: Vector2, h0: float, h1: float, c: Color, water: float, depth: int, width := WIDTH, lift := LIFT, known := Vector2.INF, known_h := 0.0) -> void:
	if minf(h0, h1) < water + 0.3:
		return
	var m := (q0 + q1) * 0.5
	var hm := known_h if m == known else IslandGen.ground(L, m.x, m.y)
	var bend := absf(hm - (h0 + h1) * 0.5)
	if bend > BEND_MAX:
		if depth >= SPLIT_DEPTH:
			return # too broken a bit of ground for a straight strip: the grass has it
		_strip(out, L, q0, m, h0, hm, c, water, depth + 1, width, lift)
		_strip(out, L, m, q1, hm, h1, c, water, depth + 1, width, lift)
		return
	var from := Vector3(q0.x, h0 + lift, q0.y)
	var to := Vector3(q1.x, h1 + lift, q1.y)
	var along := (to - from).normalized()
	var x := Vector3(along.z, 0.0, -along.x).normalized() # across the road, level
	var y := along.cross(x).normalized() # up off the ground
	var basis := Basis(x * width, y * 0.02, along * from.distance_to(to))
	out.append([Transform3D(basis, (from + to) * 0.5), c])


## WorldGen's built layout, read straight through IslandGen.ground (what WorldGen.height reads on
## every island, which is the only world with roads to wear), one call a height instead of two.
static func _layout() -> Dictionary:
	WorldGen._ensure()
	return WorldGen._L


static func _near_any(p: Vector2, pts: Array, r: float) -> bool:
	for q in pts:
		if (q as Vector2).distance_to(p) < r:
			return true
	return false


static func build() -> Node3D:
	if not enabled():
		var none := Node3D.new()
		none.name = LAYER
		return none
	return Chunks.build_planned(LAYER, mesh(), world_plan(), Emberlight.material("solid"))


## Every strip's chunks as plain data, ready to draw (`Chunks.plan`). Laying about 5,000 strips
## on the ground (a height lookup or three each) and filling their chunks' buffers was about
## 0.13 s of every landing on a 3 km island (Basics 3); a big island keeps this in WorldCache's
## file instead.
static func plan() -> Dictionary:
	return Chunks.plan(LAYER, instances())


static var _world_plan := {}
static var _world_plan_for: Variant = null ## the WorldGen.config() the plan was made for


## The plan of the world in force (`plan`), worked out once per world, or read back from
## WorldCache's file with `set_world_plan`. The ruts come from the world's config alone (its
## roads, bridges and ground), so a new config plans again.
static func world_plan() -> Dictionary:
	if _world_plan.is_empty() or _world_plan_for != WorldGen.config():
		_world_plan = plan()
		_world_plan_for = WorldGen.config()
	return _world_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and nothing
## changed) unless it is whole (`plan_fits`).
static func set_world_plan(p: Variant) -> bool:
	if not plan_fits(p):
		return false
	_world_plan = p
	_world_plan_for = WorldGen.config()
	return true


## Whether `p` is a whole rut plan for the world in force: every chunk's buffer whole, and ruts
## in it exactly when this world has roads (a cheap check, not a re-roll: the file's key already
## says the same code made it from the same world).
static func plan_fits(p: Variant) -> bool:
	if not Chunks.plan_ok(p):
		return false
	return (Chunks.plan_count(p) > 0) == enabled()


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_world_plan = {}
	_world_plan_for = null


## One rut: a flat, up-facing strip a unit long and wide that narrows to a point at each end, so
## a rut fades in and out of the track. A box read as a board laid on the road: its lit top and
## baked sides drew a rim round every strip.
static func mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0.0, 0.0, -0.5), Vector3(0.5, 0.0, -TAPER), Vector3(0.5, 0.0, TAPER), Vector3(0.0, 0.0, 0.5),
		Vector3(-0.5, 0.0, TAPER), Vector3(-0.5, 0.0, -TAPER)]
	for i in range(1, pts.size() - 1):
		for v in [pts[0], pts[i], pts[i + 1]]: # wound so the face looks up
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return Emberlight.bake(st.commit(), 0.0)
