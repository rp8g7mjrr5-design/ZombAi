class_name ArrowPath
## Arrows stop at walls (2026-12-09, follow-up from the short bow #421): a loosed arrow flies
## straight along the archer's heading, and the first solid it meets (MoveSolids: a workbench, a
## wall, a door, a chest, any built piece standing at the arrow's height) stops it, and so does
## the land where a rise comes up higher than the arrow (a hillside between you and the walker). Nothing past
## that is struck, and the arrow comes to rest at the foot of what stopped it, on the archer's
## side. So a hut is cover, from a walker's side and from a friend's stray shot alike.
##
## Shared and pure: the server cuts the targets with it (Server._land_swing) and the client cuts
## the arrow it draws (client._loose), over the same MoveSolids list, so what you see stop is
## what the server decided.

const CHEST := 1.35 ## m above the archer's feet where it leaves the bow (ArrowFlight.CHEST)
const DROP := 0.3 ## m it falls by the end of a full flight (ArrowFlight.DROP)
const GROUND_STEP := 0.5 ## m between the land's samples along a flight
## The land stops an arrow only where it rises past what an archer would aim over: the bow's
## chest height plus this much per metre out (about 8.5 degrees up). Gentle slopes and a walker
## up a hill are fair shots; a crest that hides the walker is not.
const AIM_RISE := 0.15


## The arrow's height above the archer's feet `d` metres out of a `length` metre flight: it
## leaves the bow at CHEST and falls DROP by the end (its shallow arc
## is left out: a few centimetres).
static func height_at(d: float, length: float) -> float:
	if length <= 0.0:
		return CHEST
	return CHEST - DROP * clampf(d / length, 0.0, 1.0)


## How far an arrow loosed from `from` (the archer's feet) heading `yaw` flies before a solid
## or the land stops it, at most `length`. `length` when nothing is in the way.
static func stop(from: Vector3, yaw: float, length: float) -> float:
	var dir := Vector2(sin(yaw), cos(yaw))
	var o := Vector2(from.x, from.z)
	var best := length
	for s in MoveSolids.along(o, dir, length):
		var d := _enter(s, o, dir, best)
		if d < best and _at_height(s, from.y + height_at(d, length)):
			best = d
	return minf(best, _ground(from, dir, best))


## How far along the flight the land itself rises past what the archer can aim over (a crest
## between you and what you aim at: CHEST plus AIM_RISE per metre), at most `limit`: sampled
## every GROUND_STEP metres.
static func _ground(from: Vector3, dir: Vector2, limit: float) -> float:
	var d := GROUND_STEP
	while d <= limit:
		var x := from.x + dir.x * d
		var z := from.z + dir.y * d
		if Terrain.height(x, z) > from.y + CHEST + AIM_RISE * d:
			return d
		d += GROUND_STEP
	return limit


## Whether something at `target` (flat distance from `from` along the flight) lies before the
## arrow's stop.
static func reaches(from: Vector3, target: Vector3, stop_at: float) -> bool:
	return Vector2(target.x - from.x, target.z - from.z).length() <= stop_at + 0.01


## Where the arrow lies after a flight cut short at `d` metres: just short of what stopped it.
static func rest_point(from: Vector3, yaw: float, d: float) -> Vector3:
	var back := maxf(0.0, d - 0.3)
	return Vector3(from.x + sin(yaw) * back, from.y, from.z + cos(yaw) * back)


static func _at_height(s: Dictionary, y: float) -> bool:
	return y >= float(s.y0) and y <= float(s.y1)


## Distance along the ray `o` + t `dir` at which it enters solid `s` (seen from above), or INF
## when it misses it within `limit`. A ray starting inside a box enters it at 0.
static func _enter(s: Dictionary, o: Vector2, dir: Vector2, limit: float) -> float:
	var ax: Vector2 = s.ax
	var across := Vector2(-ax.y, ax.x)
	var rel := o - (s.c as Vector2)
	var p := Vector2(rel.dot(ax), rel.dot(across))
	var v := Vector2(dir.dot(ax), dir.dot(across))
	var half: Vector2 = s.half
	var t0 := 0.0
	var t1 := limit
	for i in 2:
		if absf(v[i]) < 0.000001:
			if absf(p[i]) > half[i]:
				return INF
			continue
		var a := (-half[i] - p[i]) / v[i]
		var b := (half[i] - p[i]) / v[i]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
		if t0 > t1:
			return INF
	return t0
