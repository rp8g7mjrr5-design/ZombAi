class_name ZombaiGear
extends RefCounted
## The gear that hangs off a Zombai (the sheath and the pouch on its belt, a hood) swings as it
## moves, on the same springs as a traveller's (AvatarAnimator.DANGLES): left behind when it
## lurches off, thrown on when it stops, swung out on a turn, bounced by the shamble's dip and
## knocked by the thigh beside it. A blow that jerks it (a flinch, a stagger) kicks the gear too.
##
## ZombaiFigures keeps one ZombaiGear per figure and calls `step` each frame before posing it.
##
## It also leans the whole body with its momentum, as AvatarAnimator does a traveller's: the
## sprinter banks into a bend and pitches into its rush, rocks back when it pulls up (`momentum`,
## off while it staggers, trips or grabs).

const KICK := 6.0 ## rad/s the gear is knocked back by a blow that makes the walker flinch
const TELEPORT := 3.0 ## m in one frame: a jump in the feed, not a move; the springs start over

var dangle := {} ## bone -> Vector2 (pitch, roll), what the last step wrote
var momentum := Vector2.ZERO ## the body's lean: x pitch (+ forward), y bank (+ to the left), rad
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
func step(pos: Vector3, yaw: float, pose: Dictionary, delta: float, lean := true) -> Dictionary:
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
		momentum = Vector2.ZERO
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
	_lean(a_fwd, a_left, lean, delta)
	if momentum != Vector2.ZERO:
		var r: Vector3 = pose.get("Root", Vector3.ZERO)
		pose["Root"] = Vector3(r.x + momentum.x, r.y, r.z - momentum.y)
		pose["Neck"] = (pose.get("Neck", Vector3.ZERO) as Vector3) - Vector3(momentum.x, 0.0, -momentum.y) * AvatarAnimator.MOMENTUM_HEAD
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


## The momentum lean (AvatarAnimator's constants, so the living and the dead lean alike).
func _lean(a_fwd: float, a_left: float, on: bool, delta: float) -> void:
	var want := Vector2.ZERO
	var a := Vector2(a_fwd, a_left)
	if on and a.length() > AvatarAnimator.MOMENTUM_DEAD:
		a *= 1.0 - AvatarAnimator.MOMENTUM_DEAD / a.length()
		want = Vector2(clampf(a.x * AvatarAnimator.MOMENTUM_LEAN, -AvatarAnimator.MOMENTUM_BACK, AvatarAnimator.MOMENTUM_FWD),
			clampf(a.y * AvatarAnimator.MOMENTUM_LEAN, -AvatarAnimator.MOMENTUM_BANK, AvatarAnimator.MOMENTUM_BANK))
	momentum = momentum.lerp(want, 1.0 - exp(-AvatarAnimator.MOMENTUM_RATE * delta))
	if momentum.length() < 0.0005:
		momentum = Vector2.ZERO


## A blow lands: the hanging gear is knocked back (it flies out from the jerk of the body).
func kick() -> void:
	for bone in AvatarAnimator.DANGLES:
		var vel: Vector2 = _vel.get(bone, Vector2.ZERO)
		_vel[bone] = vel + Vector2(KICK, 0.0)
