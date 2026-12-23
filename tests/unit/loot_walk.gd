extends RefCounted
## Can you really get to it on foot? For a ruin's loot spots: is there somewhere you can stand
## and search it (in Loot.REACH, no wall between: ReachSight) that a body can walk to from
## outside the ruin, through its doors and gaps? Tests only.
##
## Walked from the spot outwards, the way out first, so an open crate costs a few steps and only
## a closed room is searched whole. A step is a STEP metre grid cell whose point is moved clear
## of the walls the way your own body is (MoveSolids.push_out, at most SNAP), so a doorway a few
## centimetres wider than you opens whatever its angle to the grid. No step can pass a wall:
## the two sides of one are at least two body radii (0.7 m) apart, and the longest step
## (a diagonal and two snaps) is shorter.

const STEP := 0.15
const SNAP := 0.12
const REACH_MARGIN := 0.1 ## metres inside Loot.REACH you stand, so a hair's rounding never decides
const LANE := 0.5 ## metres: how finely the way out is ranked
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const NOWHERE := Vector3(INF, INF, INF)

static var _ring: Array = []

var centre: Vector3
var out_at: float ## metres from the centre that count as outside
var stands := {} ## Vector2i cell -> where a body stands there, or NOWHERE
var known := {} ## Vector2i cell -> true: joined to the outside


func _init(middle: Vector3, outside: float) -> void:
	centre = middle
	out_at = outside


## How far from ruin `r`'s middle nothing of it stands any more: its furthest wall, post or
## loot spot, and a body's room past it.
static func outside_of(r: Dictionary) -> float:
	var c: Vector3 = r.pos
	var far := 0.0
	for part in RuinParts.parts(r):
		var s := MoveSolids.ruin_part_box(part)
		if not s.is_empty():
			far = maxf(far, (s.c as Vector2).distance_to(Vector2(c.x, c.z)) + (s.half as Vector2).length())
	for sp in RuinLayout.loot_spots(r):
		far = maxf(far, Vector2(sp.pos.x - c.x, sp.pos.z - c.z).length() + Loot.REACH)
	return far + 1.0


## Every loot spot of `ruins` nobody can walk to, as lines to print.
static func unreachable(ruins: Array) -> Array:
	var bad: Array = []
	for r in ruins:
		var spots := RuinLayout.loot_spots(r)
		if spots.is_empty():
			continue
		var walk := new(r.pos, outside_of(r))
		for s in spots:
			if not walk.can_reach(s.pos):
				bad.append("%s %s at %s" % [r.kind, s.kind, str(s.pos)])
	return bad


## Where a body stands at cell `k`, or NOWHERE.
func stand(k: Vector2i) -> Vector3:
	if stands.has(k):
		return stands[k]
	var x := centre.x + float(k.x) * STEP
	var z := centre.z + float(k.y) * STEP
	var p := Vector3(x, Terrain.height(x, z), z)
	var q := MoveSolids.push_out(p)
	if q != p:
		# Clear of one wall can still be inside the next: only a place that stays put counts.
		if q.distance_to(p) > SNAP or MoveSolids.push_out(q).distance_to(q) > 0.001:
			q = NOWHERE
	stands[k] = q
	return q


## Whether the loot at `spot` can be searched by someone who walked in from outside.
func can_reach(spot: Vector3) -> bool:
	var reach := Loot.REACH - REACH_MARGIN
	var sk := Vector2i(roundi((spot.x - centre.x) / STEP), roundi((spot.z - centre.z) / STEP))
	var seen := {} # each closed room is walked only once
	for d in _nearest_first(ceili(reach / STEP)):
		var k: Vector2i = sk + d
		if seen.has(k):
			continue
		var p := stand(k)
		if p == NOWHERE or Vector2(p.x - spot.x, p.z - spot.z).length() > reach:
			continue
		if ReachSight.clear(p, spot) and _gets_out(k, seen):
			return true
	return false


## Whether a body at cell `start` can walk outside. Adds every cell it walked to `seen`.
func _gets_out(start: Vector2i, seen: Dictionary) -> bool:
	var lanes: Array = [] # cells still to walk from, by metres left to the outside
	for i in ceili(out_at / LANE) + 2:
		lanes.append([])
	var walked: Array = [start]
	seen[start] = true
	lanes[_lane(start)].append(start)
	var i := 0
	while i < lanes.size():
		if lanes[i].is_empty():
			i += 1
			continue
		var k: Vector2i = lanes[i].pop_back()
		if i == 0 or known.has(k):
			for w in walked:
				known[w] = true
			return true
		for d in DIRS:
			var m: Vector2i = k + d
			if seen.has(m) or stand(m) == NOWHERE:
				continue
			seen[m] = true
			walked.append(m)
			var l := _lane(m)
			lanes[l].append(m)
			i = mini(i, l)
	return false


## The cells within `cells` of a spot, nearest first (sorted once: every spot asks for the same).
static func _nearest_first(cells: int) -> Array:
	if _ring.is_empty():
		for dx in range(-cells, cells + 1):
			for dz in range(-cells, cells + 1):
				_ring.append(Vector2i(dx, dz))
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	return _ring


func _lane(k: Vector2i) -> int:
	return maxi(0, ceili((out_at - Vector2(k).length() * STEP) / LANE))
