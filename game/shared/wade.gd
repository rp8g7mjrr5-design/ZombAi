class_name Wade
## Wading through marsh water (world's request "a slower wade through marsh water", from the
## marsh dressing in #316). On a version 3 island, where the ground lies under the water and
## the marsh weight (`WorldGen.marsh_at`) is the marsh's own (FloraParts.MARSH_MIN, 0.35), you
## wade: your walk is slower, so a marsh is a place you think twice about crossing with
## walkers behind you. It is part of `Movement.step`, which the server runs on every input and
## the client's prediction replays, so they always agree and nobody rubber-bands. Version 2
## islands, kingdoms and Ashgrove have no marsh (marsh_at is 0 there), so nothing changes on
## the live v2 island. The walkers and grazers are not slowed: the marsh is your risk, not theirs.
## A dodge is a burst and keeps its distance.

const SPEED := 0.6 ## share of the walk you keep at full wade depth (3.6 m/s: a jog at best)
const FULL_DEPTH := 0.25 ## metres of water over the ground where the wade is at its slowest
const MARSH_MIN := 0.35 ## the marsh weight from which it wades (the biome's, FloraParts.MARSH_MIN)
const MARSH_FULL := 0.45 ## from here on it is a full wade (a soft edge, never a snap)


## The share of the walk (SPEED..1) you keep at `pos` (pos.y is the ground there, as
## Movement.step and the server's positions keep it). Cheap away from water: the depth is read
## first, the marsh noise only for ground under the water.
static func factor(pos: Vector3) -> float:
	var depth := Terrain.water_level() - pos.y
	if depth <= 0.0 or not is_finite(depth):
		return 1.0
	var marsh := WorldGen.marsh_at(pos.x, pos.z)
	if marsh < MARSH_MIN:
		return 1.0
	var k := smoothstep(0.0, FULL_DEPTH, depth) * smoothstep(MARSH_MIN, MARSH_FULL, marsh)
	return lerpf(1.0, SPEED, k)


## True when someone at `pos` is wading (any slowdown at all): their footsteps slosh.
static func wading(pos: Vector3) -> bool:
	return factor(pos) < 0.999
