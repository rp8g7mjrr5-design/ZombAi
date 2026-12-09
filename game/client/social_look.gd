class_name SocialLook
## Travellers standing about with no Zombai near look at each other now and then: a glance at
## whoever is close (you too), held a few seconds, then away, each on their own rhythm, so a
## camp reads as people together rather than statues facing the same way (client.gd's
## `_look_for`). Pure, for tests.

const PERIOD := 9.0 ## s: one look and one look away
const ON := 0.45 ## share of the period spent looking


## Whether traveller `id` is in a looking spell at `now` (s).
static func looking(id: int, now: float) -> bool:
	var o := fposmod(float(id) * 0.6180339, 1.0) * PERIOD
	return fposmod(now + o, PERIOD) < PERIOD * ON


## The look from `pos` (facing `facing`) at someone at `other`: {yaw, pitch} in rad off the
## facing, eyes to eyes; {} when they're behind (past `behind` rad) or on top of you.
static func at(pos: Vector3, facing: float, other: Vector3, behind: float) -> Dictionary:
	var d := Vector2(other.x - pos.x, other.z - pos.z)
	if d.length() < 0.3:
		return {}
	var yaw := wrapf(atan2(d.x, d.y) - facing, -PI, PI)
	if absf(yaw) >= behind:
		return {}
	return {"yaw": yaw, "pitch": clampf(-atan2(other.y - pos.y, d.length()), -0.4, 0.4)}
