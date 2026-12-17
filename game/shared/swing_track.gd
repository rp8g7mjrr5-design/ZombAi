class_name SwingTrack
extends RefCounted
## A blow lands on the walker you swung at (owner, 2026-12-17: "combat in general sucks right
## now we need to make it more precise"). Pure, so both sides share it and it is unit tested
## (test_swing_track.gd). Two fixes, both about the gap between what you see and what the
## server checks:
##
## - **The blow follows the one you aimed at through its windup.** A swing's yaw was fixed at
##   the press, and the blow lands a windup later (a spear's heavy thrust 0.5 s, a club's 0.75 s):
##   a night walker (3.4 m/s) stepping sideways in that time walked out of a spear's 30 degree
##   line. Now a melee swing that settled on a walker (SwingAim.locked) turns after it until the
##   blow lands, at most TRACK_RATE and never more than TRACK_MAX off the press. The client
##   sends the turned yaw on c2s_input (as it already sent the held facing) and the server takes
##   it only within the same bound (`follow`), so nobody can spin a blow round. Only the one you
##   locked: a swing at the air still goes where it went, and you still commit to it. A bow
##   never tracks (aiming the shot is its whole game).
## - **The server checks a walker where you saw it.** You see the walkers a little in the past:
##   about 5 updates a second, a quarter-second blend between them (ZombaiView.BLEND) and half a
##   round trip on top, so a walker is drawn about 0.3 s behind where the server has it, a metre
##   at night. The client aims (and plays the smack, ImpactPrediction) at the drawn one; the
##   server checked the real one, so a blow that went clean through a walker on screen could do
##   nothing. Now the server remembers where it told everyone each target was, over the last
##   SEEN_SECONDS (`remember`), and a blow counts a target struck if it is in the swing where it
##   is now or anywhere along the path it was shown on in that time (`as_seen`). Only along
##   where it really walked, and only so far back, so a blow at empty ground still misses.

## Radians a 'locked' swing may turn after its walker, per second of windup ...
const TRACK_RATE := deg_to_rad(120.0)
## ... and at most this far from where it was pressed.
const TRACK_MAX := deg_to_rad(40.0)
## Seconds back a target's shown positions still count for a blow: the drawn lag (about 0.3 s on
## a 100 ms connection) with room for a slower one, and no more.
const SEEN_SECONDS := 0.5
## Points checked between two shown positions (besides the ends): a hound's 0.2 s stride is
## about 1.3 m, so the gaps stay well under a body's width.
const SEGMENT_STEPS := 3
## Metres between two shown positions past which it was a jump (a new rise, a reset), not a
## walk: the path stops there (a hound covers 1.3 m between sends).
const JUMP := 3.0


## Whether a swing with `weapon` follows the walker it settled on (melee only).
static func tracks(weapon: String) -> bool:
	return Weapons.exists(weapon) and not Weapons.ranged(weapon)


## The yaw a swing pressed facing `yaw0` at `started` may face at `now`, turning toward `want`:
## at most TRACK_RATE per second of windup so far (none after `lands_at`) and TRACK_MAX in all.
static func follow(yaw0: float, want: float, started: float, now: float, lands_at: float) -> float:
	if not is_finite(want):
		return yaw0
	var left := minf(TRACK_MAX, TRACK_RATE * maxf(0.0, minf(now, lands_at) - started))
	var d := clampf(wrapf(want - yaw0, -PI, PI), -left, left)
	return wrapf(yaw0 + d, -PI, PI)


## The yaw from `feet` to `pos` (avatar convention), or `fallback` when it is underfoot.
static func yaw_to(feet: Vector3, pos: Vector3, fallback: float) -> float:
	var d := Vector2(pos.x - feet.x, pos.z - feet.z)
	return atan2(d.x, d.y) if d.length() > 0.05 else fallback


## Note where every target in `targets` ({id, pos, radius}) was shown at `now` into `seen`
## (id -> Array of [time, pos]), dropping what is older than SEEN_SECONDS and targets gone.
static func remember(seen: Dictionary, targets: Array, now: float) -> void:
	var here := {}
	for t in targets:
		var k = t.id
		here[k] = true
		var list: Array = seen.get(k, [])
		list.append([now, t.pos])
		while not list.is_empty() and now - float(list[0][0]) > SEEN_SECONDS:
			list.pop_front()
		seen[k] = list
	for k in seen.keys():
		if not here.has(k):
			seen.erase(k)


## `targets` as a blow at `now` from `from` facing `yaw` sees them: each one in the swing where
## it is now is kept as is; one that isn't, but is in it at a point of the path it was shown on
## over the last SEEN_SECONDS (`seen`, from `remember`), takes that point as its pos (the latest
## such). The rest are kept as they are, so Weapons.targets_hit on the result misses them.
static func as_seen(from: Vector3, yaw: float, weapon: String, kind: String, targets: Array, seen: Dictionary, now: float) -> Array:
	var out: Array = []
	for t in targets:
		var r := float(t.get("radius", 0.0))
		var pos: Vector3 = t.pos
		if Weapons.in_swing(from, yaw, pos, r, weapon, kind):
			out.append(t)
			continue
		var p := _seen_in_swing(from, yaw, weapon, kind, r, pos, seen.get(t.id, []), now)
		if p.is_finite():
			var c: Dictionary = t.duplicate()
			c.pos = p
			c.seen = true
			out.append(c)
		else:
			out.append(t)
	return out


## The latest point on the path from `path`'s positions (oldest first) to `now_pos` that is in
## the swing, or Vector3.INF.
static func _seen_in_swing(from: Vector3, yaw: float, weapon: String, kind: String, r: float, now_pos: Vector3, path: Array, now: float) -> Vector3:
	var newer := now_pos
	for i in range(path.size() - 1, -1, -1):
		if now - float(path[i][0]) > SEEN_SECONDS:
			break
		var older: Vector3 = path[i][1]
		if Vector2(older.x - newer.x, older.z - newer.z).length() > JUMP:
			break
		for s in range(1, SEGMENT_STEPS + 2):
			var p := newer.lerp(older, float(s) / float(SEGMENT_STEPS + 1))
			if Weapons.in_swing(from, yaw, p, r, weapon, kind):
				return p
		newer = older
	return Vector3.INF
