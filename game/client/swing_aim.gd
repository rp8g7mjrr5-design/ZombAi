class_name SwingAim
extends RefCounted
## Where your swing goes (owner, 2026-12-17: "The combat still feels really janky. I would like
## it more precise"). Pure, so it is unit tested (test_client_swing_aim.gd).
##
## Until now a swing went along the camera's flat heading from your feet. The camera hangs
## ActionCamera.SHOULDER (0.6 m) out over your shoulder, so that line runs 0.6 m beside the
## reticle: a walker square under the reticle sat off to one side of the blow. Close in that is
## 15 to 25 degrees, the whole of a spear's arc, so a thrust you aimed dead on could miss while
## one at the air beside it hit. Two fixes, both only in which yaw the client sends with
## c2s_attack (the server still checks every blow, and a yaw is all it ever trusted from us):
##
## - **The blow goes where the reticle points.** The swing turns from your feet to the point on
##   the reticle ray AIM_MIN out, or the attack's reach if longer (a bow: BOW_AIM_RANGE), so the
##   blow crosses the reticle's line, from either shoulder.
## - **It settles on the one you are looking at.** A walker or grazer you can reach whose body
##   is within LOCK_CONE of the reticle (BOW_LOCK_CONE for a bow) takes the blow square in its
##   middle: the nearest to the reticle wins. A small cone, so it reads as "the blow found him"
##   and never as the game picking a fight for you; past it you aim as before.

## Radians off the reticle ray a target's middle may sit and still draw the blow onto it, plus
## its own width (a wide brute draws from a little further out).
const LOCK_CONE := deg_to_rad(9.0)
## A bow's is far narrower: aiming a shot is the bow's whole game.
const BOW_LOCK_CONE := deg_to_rad(2.0)
## Metres past the attack's reach a target may stand and still draw the blow: a walker stepping
## in as you swing is where the blow lands, not where it stood at the press.
const LOCK_SLACK := 0.5
## Metres out from your feet a swing at nothing in particular crosses the reticle ray, at least:
## a jab's 1.4 m would twist the body a quarter turn toward the shoulder line on every swing at
## the air. A walker close in under the reticle is settled on (LOCK_CONE) instead.
const AIM_MIN := 3.0
## Metres down the reticle ray a bow's shot is aimed when nothing is locked: about where a
## shot is taken, so the arrow crosses the reticle where you are most likely looking.
const BOW_AIM_RANGE := 14.0
## Metres above a target's feet the eye aims at: about the chest (a hound or a crawler is lower,
## but the cone is measured to its body's width as well).
const CHEST := 1.0


## The yaw (avatar convention: forward is Vector3(sin(yaw), 0, cos(yaw))) a `kind` swing with
## `weapon` from `feet` takes, aimed along the reticle ray from `eye` along `look`. `targets` is
## an Array of {id, pos: Vector3, radius} (walkers and grazers you see). `fallback` is the
## yaw used when the ray gives nothing better (looking straight down at your own feet).
static func yaw_for(feet: Vector3, eye: Vector3, look: Vector3, weapon: String, kind: String, targets: Array, fallback: float) -> float:
	var t := locked(feet, eye, look, weapon, kind, targets)
	if not t.is_empty():
		var p: Vector3 = t.pos
		var d := Vector2(p.x - feet.x, p.z - feet.z)
		if d.length() > 0.05:
			return atan2(d.x, d.y)
	var at := aim_point(feet, eye, look, aim_range(weapon, kind))
	if not at.is_finite():
		return fallback
	var a := Vector2(at.x - feet.x, at.z - feet.z)
	return atan2(a.x, a.y) if a.length() > 0.05 else fallback


## Metres from your feet a `kind` swing with `weapon` crosses the reticle ray when nothing is
## settled on.
static func aim_range(weapon: String, kind: String) -> float:
	return BOW_AIM_RANGE if Weapons.ranged(weapon) else maxf(AIM_MIN, Weapons.reach(weapon, kind))


## The point on the reticle ray (from `eye` along `look`) whose flat distance from `feet` is
## `reach`, ahead of the eye; Vector3.INF when the ray never gets that far from your feet in
## front of the camera (looking straight down).
static func aim_point(feet: Vector3, eye: Vector3, look: Vector3, reach: float) -> Vector3:
	var o := Vector2(eye.x - feet.x, eye.z - feet.z)
	var d := Vector2(look.x, look.z)
	var dd := d.length_squared()
	if dd < 1e-6 or reach <= 0.0:
		return Vector3.INF
	# |o + d t| = reach, the far root (the eye sits behind you, inside the circle)
	var b := o.dot(d)
	var c := o.length_squared() - reach * reach
	var disc := b * b - dd * c
	if disc < 0.0:
		return Vector3.INF
	var t := (-b + sqrt(disc)) / dd
	if t <= 0.0:
		return Vector3.INF
	return eye + look * t


## The target of `targets` the reticle is on, within the attack's reach plus LOCK_SLACK, or {}.
static func locked(feet: Vector3, eye: Vector3, look: Vector3, weapon: String, kind: String, targets: Array) -> Dictionary:
	if Weapons.attack(weapon, kind).is_empty() or look.length_squared() < 1e-6:
		return {}
	var dir := look.normalized()
	var reach := Weapons.reach(weapon, kind) + LOCK_SLACK
	var cone := BOW_LOCK_CONE if Weapons.ranged(weapon) else LOCK_CONE
	var best := {}
	var best_off := INF
	for t in targets:
		var p: Vector3 = t.pos
		var r := maxf(float(t.get("radius", 0.0)), 0.0)
		if Vector2(p.x - feet.x, p.z - feet.z).length() - r > reach:
			continue
		var to := p + Vector3.UP * CHEST - eye
		var dist := to.length()
		if dist < 0.01 or to.dot(dir) <= 0.0:
			continue
		var off := dir.angle_to(to) - atan2(r, dist)
		if off <= cone and off < best_off:
			best_off = off
			best = t
	return best
