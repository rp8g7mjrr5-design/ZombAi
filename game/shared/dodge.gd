class_name Dodge
## The dodge (basics 2, protocol v16): a short, quick dash that is your way out of a grab you
## misread. Pure rules over the small state the server keeps per player, so they are unit
## tested without a server (tests/unit/test_gameplay_dodge.gd).
##
## Our take (design bible, "Take the best, then beat it"): action games give the dodge
## invincibility frames, which players have to learn by feel and which look like a cheat from
## the outside. Ours has none: it simply moves you DISTANCE metres in DASH_SECONDS, which is
## far enough that a Zombai's raised grab (Gloam.GRAB_START to start, Gloam.GRAB_REACH when it
## closes) closes on air, because a walker plants its feet while its arms are up. What you
## see is exactly what happened. It costs Vitals.COSTS.dodge stamina through Vitals.spend
## (any stamina left buys a last-gasp dodge; winded refuses it), and it cancels your own swing
## and any gather: dodging is a choice to stop what you were doing.
##
## Any direction works. A dodge is a burst, not running, so the no-backpedal rule
## (Movement.limit_for_facing) doesn't cap it; stepping back out of a grab is the point. It
## is capped by its cost and by RECOVER_SECONDS between dodges, so you can't skate on them.
##
## A dodge in flight is {yaw, started, done}: yaw is the heading of the dash (world x, z
## along (sin yaw, cos yaw), as c2s_input's facing), done is how much of DISTANCE is already
## applied (0..1).

const DISTANCE := 3.2 ## metres: from GRAB_START (1.5 m) to well past GRAB_REACH (2.0 m)
const DASH_SECONDS := 0.25 ## the dash itself (12.8 m/s, a burst)
const RECOVER_SECONDS := 0.25 ## after the dash before the next dodge can start
## What a dodger is told when it can't (s2c_dodge's reason): never shown as text in a fight
## (owner direction 10); the client answers with a winded breath or nothing.
const REASONS := ["unknown", "busy", "dead", "winded", "tired"]


## A new dodge heading `yaw`, started at `now`.
static func start(yaw: float, now: float) -> Dictionary:
	return {"yaw": wrapf(yaw, -PI, PI), "started": now, "done": 0.0}


## Whether `d` (a dodge in flight, or {}) still moves you at `now`.
static func is_dashing(d: Dictionary, now: float) -> bool:
	return not d.is_empty() and now < float(d.started) + DASH_SECONDS


## Whether a new dodge is refused as "busy" at `now`: the last one's dash and recovery aren't over.
static func is_busy(d: Dictionary, now: float) -> bool:
	return not d.is_empty() and now < float(d.started) + DASH_SECONDS + RECOVER_SECONDS


## Why a dodge heading `yaw` can't start now, or "": "unknown" (not a number), "busy", then
## Vitals.check's "dead", "winded", "tired". Spends nothing.
static func check(d: Dictionary, vitals: Dictionary, yaw: float, now: float) -> String:
	if not is_finite(yaw):
		return "unknown"
	if is_busy(d, now):
		return "busy"
	return Vitals.check(vitals, "dodge", now)


## The ground direction of a dash heading `yaw`.
static func direction(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## Moves `pos` along dodge `d` up to `now`: the share of DISTANCE that has passed since the
## last call (so ticks of any length add up to exactly DISTANCE), clamped to the world and
## put on the ground. Updates d.done. Returns the new position (pos unchanged once it's over).
static func advance(d: Dictionary, pos: Vector3, now: float) -> Vector3:
	if d.is_empty():
		return pos
	var share := clampf((now - float(d.started)) / DASH_SECONDS, 0.0, 1.0)
	var step := share - float(d.done)
	if step <= 0.0:
		return pos
	d.done = share
	var dir := direction(float(d.yaw)) * DISTANCE * step
	return Terrain.clamp_to_world(pos + Vector3(dir.x, 0.0, dir.y))


## The heading a dodge takes from what the player holds: `move` (world x, z, as c2s_input) if
## any, else straight back from `facing` (the classic step back out of reach).
static func heading(move: Vector2, facing: float) -> float:
	if move.length() > 0.1 and is_finite(move.x) and is_finite(move.y):
		return atan2(move.x, move.y)
	return wrapf(facing + PI, -PI, PI)
