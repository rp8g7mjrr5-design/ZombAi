class_name HitFeel
extends RefCounted
## The fight answers at once, part 2 (client backlog, "Basics 2: the fight answers at once"):
## a blow that lands is felt, not only heard, and so is a grab that lands on you. Motion and
## sound only, no words on screen in a fight (design bible, owner direction 10).
##
## - **Your blow lands** (s2c_swing_hits with creatures, s2c_gloam_hits with walkers): your
##   swing holds for a hair at the moment the server says it connected (`stop_seconds`: a
##   light blow 40 ms, a heavy one 65 ms, AvatarAnimator.hit_stop), and the camera dips a
##   touch towards the blow and settles (`kick_amount`, a fraction of a degree).
## - **A grab lands on you** (an s2c_vitals that took JOLT_MIN_LOST or more health at once): a
##   sharper jolt of the camera, pitch up and a little roll, and a restrained SMOULDER edge
##   round the screen that comes in at once and fades in half a second (art bible section 10:
##   short, translucent, the world always visible). Hunger and thirst wearing a point at a time
##   never trip it.
##
## The kick is added to the camera's transform after ActionCamera.step and never changes its
## yaw or pitch, so your aim doesn't drift. Times are the engine clock (client._now()).
## Static maths are unit tested (test_client_hit_feel.gd); the bot check runs the same object
## on real hits (client_hit_feel.gd).

## "over": your haymaker that puts a reeling walker over (Gloam.FOLLOW_UP), the combo's payoff:
## it catches a beat longer and dips a touch deeper (still restrained: art bible section 10).
const STOP := {"light": 0.04, "heavy": 0.065, "over": 0.095} ## seconds your swing holds when it connects
const KICK := {"light": 0.006, "heavy": 0.011, "over": 0.016} ## radians the camera dips at the peak
const KICK_LEN := 0.16 ## seconds for a blow's kick to settle
const JOLT_PITCH := 0.016 ## radians a grab throws the camera up
const JOLT_ROLL := 0.012 ## and rolls it, alternating sides grab to grab
const JOLT_LEN := 0.24
const JOLT_MIN_LOST := 3 ## health points lost in one s2c_vitals that count as a blow on you
const EDGE_PEAK := 0.24 ## the red edge's strongest opacity (restrained: section 10)
const EDGE_IN := 0.05 ## seconds to come in
const EDGE_LEN := 0.5 ## seconds from the grab until it is gone
const EDGE_COLOR := Palette.SMOULDER
## A close call (Dodge.CLOSE_CALL): you dodged just as a grab closed, and it closed on air. The
## camera eases back a hair and settles, slower than a blow's kick: a held breath, not a hit.
const CLOSE_PITCH := 0.009
const CLOSE_LEN := 0.34

var _stop_until := -INF
var _kick_at := -INF
var _kick_pitch := 0.0
var _kick_roll := 0.0
var _kick_len := KICK_LEN
var _edge_at := -INF
var _roll_side := 1.0
var blows := 0 ## blows felt since reset (the bot check counts them)
var jolts := 0
var close_calls := 0 ## close calls felt since reset (tests and the bot check)


## The feel of a connecting blow of `kind`: "over" for a haymaker that is a payoff (`payoff`:
## it puts a reeling one over, Gloam.FOLLOW_UP, or finishes one on the ground, GROUND_HEAVY),
## else `kind` itself. A jab never gets it.
static func feel_for(kind: String, payoff: bool) -> String:
	return "over" if payoff and kind == "heavy" else kind


## How long a connecting blow of `kind` ("light" or "heavy") holds your swing.
static func stop_seconds(kind: String) -> float:
	return float(STOP.get(kind, STOP.light))


## How far (rad) the camera dips at the peak of a connecting blow of `kind`.
static func kick_amount(kind: String) -> float:
	return float(KICK.get(kind, KICK.light))


## A kick's share left `t` seconds after it started over `length`: full at once, then a
## quick ease back with one small overshoot, and exactly 0 outside [0, length).
static func settle(t: float, length: float) -> float:
	if t < 0.0 or length <= 0.0 or t >= length:
		return 0.0
	var k := t / length
	return (1.0 - k) * (1.0 - k) * cos(k * 2.5)


## The red edge's opacity `t` seconds after a grab: up in EDGE_IN, then easing out by EDGE_LEN.
static func edge_alpha(t: float) -> float:
	if t < 0.0 or t >= EDGE_LEN:
		return 0.0
	if t < EDGE_IN:
		return EDGE_PEAK * t / EDGE_IN
	var k := (t - EDGE_IN) / (EDGE_LEN - EDGE_IN)
	return EDGE_PEAK * (1.0 - k * k * (3.0 - 2.0 * k))


## `xf` with the kick `tilt` (pitch, yaw, roll in rad, from camera_tilt) applied in the
## camera's own frame; the position never moves.
static func kicked(xf: Transform3D, tilt: Vector3) -> Transform3D:
	if tilt == Vector3.ZERO:
		return xf
	return Transform3D(xf.basis * Basis.from_euler(tilt), xf.origin)


func reset() -> void:
	_stop_until = -INF
	_kick_at = -INF
	_edge_at = -INF
	_kick_pitch = 0.0
	_kick_roll = 0.0


## Your own blow of `kind` connected at `now`. Returns the hit-stop to give the swing.
func blow_landed(kind: String, now: float) -> float:
	var stop := stop_seconds(kind)
	_stop_until = maxf(_stop_until, now + stop)
	# A grab's jolt still playing is the bigger moment: a blow doesn't cut it short.
	if _kick_left(now) < kick_amount(kind):
		_kick_at = now
		_kick_pitch = -kick_amount(kind) # dip towards the blow
		_kick_roll = 0.0
		_kick_len = KICK_LEN
	blows += 1
	return stop


## An s2c_vitals at `now` took `lost` health points. A blow on you (JOLT_MIN_LOST or more)
## jolts the camera and brings the red edge in; returns whether it did.
func hurt(lost: int, now: float) -> bool:
	if lost < JOLT_MIN_LOST:
		return false
	_kick_at = now
	_kick_pitch = JOLT_PITCH
	_roll_side = -_roll_side
	_kick_roll = JOLT_ROLL * _roll_side
	_kick_len = JOLT_LEN
	_edge_at = now
	jolts += 1
	return true


## A grab closed on air just behind your dodge at `now`: the camera eases back a hair (a held
## breath) unless a bigger kick is still playing.
func close_call(now: float) -> void:
	if _kick_left(now) < CLOSE_PITCH:
		_kick_at = now
		_kick_pitch = CLOSE_PITCH
		_kick_roll = 0.0
		_kick_len = CLOSE_LEN
	close_calls += 1


## Whether a connecting blow is holding the swing at `now`.
func holding(now: float) -> bool:
	return now < _stop_until


## The camera's kick at `now` as (pitch, yaw, roll) radians, for kicked().
func camera_tilt(now: float) -> Vector3:
	var s := settle(now - _kick_at, _kick_len)
	if s == 0.0:
		return Vector3.ZERO
	return Vector3(_kick_pitch * s, 0.0, _kick_roll * s)


## The red edge's opacity at `now`.
func edge(now: float) -> float:
	return edge_alpha(now - _edge_at)


func _kick_left(now: float) -> float:
	return absf(_kick_pitch) * absf(settle(now - _kick_at, _kick_len))
