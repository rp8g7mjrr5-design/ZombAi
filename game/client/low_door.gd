class_name LowDoor
## How low your head has to be here: a log hut's lintel hangs at 1.66 m and a traveller stands
## 1.8 m tall. The walk lets you through (MoveSolids.RUIN_DUCK); this is what makes the drawn
## body dip its head under it (AvatarAnimator.duck, AvatarClips.duck). Looks only.
##
## It reads the camera's solids (WorldSolids), which hold every ruin and beach part as drawn, so
## the head clears what you see. It never builds them: until the world has (a login screen, a
## bot, most tests) nothing hangs low.

const HEAD_UP := 1.8 ## m from the soles to the top of a standing traveller's head or hood
const ROOM := 0.06 ## m kept between the head and the beam
const DEEPEST := 0.3 ## m the head dips at most; MoveSolids stops you at anything much lower
## A part whose underside is at least this high hangs over your head; one that starts lower and
## stands taller than your knee is a wall, and nobody ducks at a wall.
const OVERHEAD := 1.45
const KNEE := 0.65
const HEAD_RADIUS := 0.12 ## m round the head's middle that has to clear
const LEAD := 0.3 ## seconds ahead along your way that you see the beam coming
const STEP := 0.2 ## m between the places looked at along the way
const FAR := 1.6 ## m ahead at most
const REREAD := 1.0 ## m walked before a body looks round itself again


var _parts: Array = [] ## what near_low() found round `_at`
var _at := Vector3.INF
var _built_for := {} ## and the world it was read from


## How many metres the head must dip for a body with its soles at `feet`, going `vel` (x, z m/s):
## 0 in the open. The way ahead is read as far as the first wall. One LowDoor a body: it looks
## round itself again only every REREAD m, so a crowd in the open costs next to nothing.
func dip(feet: Vector3, vel: Vector2 = Vector2.ZERO) -> float:
	if not WorldSolids.is_built():
		_at = Vector3.INF # the world is being changed
		return 0.0
	if not (_at.distance_to(feet) < REREAD) or _built_for != WorldGen.config():
		_at = feet
		_built_for = WorldGen.config()
		_parts = near_low(feet, FAR + HEAD_RADIUS + REREAD)
	return dip_under(_parts, feet, vel)


## The ruin and beach parts within `radius` of `feet`, or none at all if nothing among them hangs
## low enough to duck under (nearly everywhere).
static func near_low(feet: Vector3, radius: float) -> Array:
	var parts: Array = []
	var low := false
	for s in WorldSolids.near(feet, radius):
		if not s.source in ["ruin", "beach"]:
			continue
		parts.append(s)
		if not low:
			var up: float = (s.pos as Vector3).y - feet.y
			for c in s.columns:
				var y0: float = up + float(c[1])
				if y0 > OVERHEAD - REREAD and y0 < HEAD_UP + ROOM + REREAD: # the ground may rise or fall that much
					low = true
					break
	return parts if low else []


## dip() against `parts` (WorldSolids solids). Pure.
static func dip_under(parts: Array, feet: Vector3, vel: Vector2 = Vector2.ZERO) -> float:
	if parts.is_empty():
		return 0.0
	var ahead := minf(vel.length() * LEAD, FAR)
	var way := vel.normalized()
	var steps := ceili(ahead / STEP)
	var most := 0.0
	if steps > 0: # not up before the back of your head is out
		var past := _underside(parts, Vector2(feet.x, feet.z) - way * STEP, feet.y)
		if past > 0.0:
			most = HEAD_UP + ROOM - past
	for i in steps + 1:
		var at := Vector2(feet.x, feet.z) + way * minf(i * STEP, ahead)
		var under := _underside(parts, at, feet.y)
		if under < 0.0:
			break # a wall: you stop here, or never get here
		most = maxf(most, HEAD_UP + ROOM - under)
	return clampf(most, 0.0, DEEPEST)


## Metres over `ground` of the lowest thing over the head at `at` (INF for the open sky), or -1
## if a wall stands there.
static func _underside(parts: Array, at: Vector2, ground: float) -> float:
	var low := INF
	for s in parts:
		var o: Vector3 = s.pos
		var up := o.y - ground
		var rel := at - Vector2(o.x, o.z)
		if rel.length() > float(s.reach) + HEAD_RADIUS:
			continue
		for c in s.columns:
			var reach: float = float(c[0]) + HEAD_RADIUS
			if (rel - Vector2(c[3], c[4])).length_squared() >= reach * reach:
				continue
			var y0: float = up + float(c[1])
			if y0 >= OVERHEAD:
				low = minf(low, y0)
			elif up + float(c[2]) > KNEE:
				return -1.0
	return low
