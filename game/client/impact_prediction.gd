class_name ImpactPrediction
extends RefCounted
## Your blow lands on the frame it connects (owner, 2026-12-11: "the combat isn't really fun").
## Until now the smack, the hit-stop, the camera dip and the walker's jerk all waited for
## s2c_gloam_hits: the server lands the blow, then tells you, so on the live world everything
## that says "that hit" came a whole round trip after your weapon had already passed through
## the walker on screen. On a 100 ms connection the blow looked like a miss and the smack came
## late, which is most of why a fight felt like swinging at air.
##
## Now, on the frame your own predicted swing (SwingPrediction) reaches its blow, the client
## checks the walkers it draws against the same swing the server will check (Weapons.in_swing,
## from where you stand, facing where you swung) and, when one is surely in it, plays the
## smack, the hit-stop, the camera dip and the walker's jerk at once. s2c_gloam_hits then only
## confirms it: what the blow did (a stagger, a fall, a kill) still comes from the server, and
## nothing is played twice. A blow the client wasn't sure of is left to the server, as before.
##
## "Surely in it" is the server's check made a little stricter (REACH_MARGIN shorter, ARC_SHARE
## of the arc), so the rare guess the server disagrees with is a blow felt a round trip late,
## not a smack on a walker that took nothing. Pure over the clock and positions it is given, so
## it is unit tested (test_client_impact_prediction.gd).

## Metres the client's reach is shorter than the server's: you are predicted a little ahead of
## where the server has you, and the walker is drawn between two of the spots the server sent.
## Since the server checks a walker where you were shown it too (SwingTrack.as_seen, 2026-12-17)
## the two agree far more often, so the client trusts more of the swing than it did (0.25 m and
## 80% of the arc before).
const REACH_MARGIN := 0.15
## The share of the weapon's arc the client trusts, for the same reason.
const ARC_SHARE := 0.9
## Seconds after a felt blow within which s2c_gloam_hits counts as its answer (a round trip,
## generously).
const CONFIRM_SECONDS := 1.0

## The blow felt and not yet answered: {at, walkers: Array of ids, feel}, or {}.
var felt := {}
var predicted := 0 ## blows felt on the frame
var confirmed := 0 ## ... that s2c_gloam_hits then confirmed
var unanswered := 0 ## ... that the server never confirmed (it disagreed)


## Which of `walkers` ({id, pos: Vector3, radius}) a `kind` blow with `weapon` from `from`
## facing `yaw` surely hits, nearest first, at most the weapon's max_targets. A bow is left to
## the server (its arrow is in the air for a while), as is any weapon the rules don't know.
static func sure_hits(from: Vector3, yaw: float, weapon: String, kind: String, walkers: Array) -> Array:
	if Weapons.ranged(weapon) or Weapons.attack(weapon, kind).is_empty():
		return []
	var reach := Weapons.reach(weapon, kind) - REACH_MARGIN
	var half := deg_to_rad(float(Weapons.data(weapon).arc) * 0.5 * ARC_SHARE)
	var forward := Vector2(sin(yaw), cos(yaw))
	var inside := []
	for w in walkers:
		var pos: Vector3 = w.pos
		var r := maxf(float(w.get("radius", 0.0)), 0.0)
		var d := Vector2(pos.x - from.x, pos.z - from.z)
		var dist := d.length()
		if dist - r > reach:
			continue
		if dist >= 0.3 and absf(forward.angle_to(d)) > half + atan2(r, dist):
			continue
		inside.append([dist, int(w.id)])
	inside.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var hit := []
	for e in inside:
		if hit.size() >= int(Weapons.data(weapon).max_targets):
			break
		hit.append(e[1])
	return hit


## A blow felt at `now` on `ids`, with HitFeel `feel`.
func feel(ids: Array, feel_kind: String, now: float) -> void:
	expire(now)
	felt = {"at": now, "walkers": ids.duplicate(), "feel": feel_kind}
	predicted += 1


## s2c_gloam_hits for your own blow at `now`: the blow already felt that it answers (play what
## it did, not the smack and the hit-stop again: its `walkers` already jerked), else {}.
func confirm(now: float) -> Dictionary:
	expire(now)
	var was := felt
	if not was.is_empty():
		felt = {}
		confirmed += 1
	return was


## Forget a felt blow the server never answered within CONFIRM_SECONDS.
func expire(now: float) -> void:
	if not felt.is_empty() and now - float(felt.at) > CONFIRM_SECONDS:
		felt = {}
		unanswered += 1


func reset() -> void:
	felt = {}
