class_name ZombaiGear
extends RefCounted
## The gear that hangs off a Zombai (the sheath and the pouch on its belt, a hood) swings as it
## moves, on the same springs as a traveller's (AvatarAnimator.DANGLES): left behind when it
## lurches off, thrown on when it stops, swung out on a turn, bounced by the shamble's dip and
## knocked by the thigh beside it. A blow that jerks it (a flinch, a stagger) kicks the gear too.
##
## ZombaiFigures keeps one ZombaiGear per figure and calls `step` each frame before posing it.

const KICK := 6.0 ## rad/s the gear is knocked back by a blow that makes the walker flinch
const TELEPORT := 3.0 ## m in one frame: a jump in the feed, not a move; the springs start over

var dangle := {} ## bone -> Vector2 (pitch, roll), what the last step wrote
var _vel := {} ## bone -> Vector2, the springs' speeds
var _last := Vector3.ZERO
var _has_last := false
var _v := Vector2.ZERO
var _accel := Vector2.ZERO
var _last_yaw := 0.0
var _yaw_rate := 0.0
var _last_bob := 0.0
var _bob_v := 0.0
var _bob_a := 0.0


## One frame: `pos` and `yaw` where the figure is drawn, `pose` the pose it is about to be given
## (its root bob and thighs push the gear). Writes the hanging bones into `pose` and returns it.
func step(pos: Vector3, yaw: float, pose: Dictionary, delta: float) -> Dictionary:
	if delta <= 0.0:
		return pose
	var moved := Vector2(pos.x - _last.x, pos.z - _last.z)
	if not _has_last or moved.length() > TELEPORT:
		_has_last = true
		_last = pos
		_last_yaw = yaw
		_v = Vector2.ZERO
		_accel = Vector2.ZERO
		_yaw_rate = 0.0
		_vel.clear()
		moved = Vector2.ZERO
	_last = pos
	var was := _v
	_v = _v.lerp(moved / delta, 1.0 - exp(-12.0 * delta))
	_accel = _accel.lerp(((_v - was) / delta).limit_length(40.0), 1.0 - exp(-20.0 * delta))
	var rate := wrapf(yaw - _last_yaw, -PI, PI) / delta
	_last_yaw = yaw
	_yaw_rate = lerpf(_yaw_rate, clampf(rate, -12.0, 12.0), 1.0 - exp(-15.0 * delta))
	var bob: float = (pose.get("root_pos", Vector3.ZERO) as Vector3).y
	var bv := (bob - _last_bob) / delta
	_last_bob = bob
	_bob_a = lerpf(_bob_a, clampf((bv - _bob_v) / delta, -30.0, 30.0), 1.0 - exp(-25.0 * delta))
	_bob_v = bv
	var fwd := Vector2(sin(yaw), cos(yaw))
	var left := Vector2(cos(yaw), -sin(yaw))
	var a_fwd := _accel.dot(fwd)
	var a_left := _accel.dot(left)
	var steps := maxi(1, ceili(minf(delta, 0.1) / AvatarAnimator.DANGLE_DT))
	var h := minf(delta, 0.1) / float(steps)
	for bone in AvatarAnimator.DANGLES:
		var d: Dictionary = AvatarAnimator.DANGLES[bone]
		var rest := Vector2(a_fwd * float(d.lean) - _bob_a * float(d.bob), -a_left * float(d.lean) - _yaw_rate * float(d.turn))
		if d.thigh != "":
			rest.x += (pose.get(d.thigh, Vector3.ZERO) as Vector3).x * float(d.knock)
		var lo_p: float = d.pitch[0]
		var hi_p: float = d.pitch[1]
		var lo_r: float = d.roll[0]
		var hi_r: float = d.roll[1]
		var ang: Vector2 = dangle.get(bone, Vector2.ZERO)
		var vel: Vector2 = _vel.get(bone, Vector2.ZERO)
		for i in steps:
			vel += ((rest - ang) * float(d.k) - vel * float(d.c)) * h
			ang += vel * h
			if ang.x < lo_p or ang.x > hi_p:
				ang.x = clampf(ang.x, lo_p, hi_p)
				vel.x *= -0.2 # it meets the body (or the end of its strap) and stops
			if ang.y < lo_r or ang.y > hi_r:
				ang.y = clampf(ang.y, lo_r, hi_r)
				vel.y *= -0.2
		dangle[bone] = ang
		_vel[bone] = vel
		pose[bone] = Vector3(ang.x, 0.0, ang.y)
	return pose


## A blow lands: the hanging gear is knocked back (it flies out from the jerk of the body).
func kick() -> void:
	for bone in AvatarAnimator.DANGLES:
		var vel: Vector2 = _vel.get(bone, Vector2.ZERO)
		_vel[bone] = vel + Vector2(KICK, 0.0)
