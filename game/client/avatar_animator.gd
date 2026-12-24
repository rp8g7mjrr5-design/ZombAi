class_name AvatarAnimator
extends RefCounted
## One avatar's animation state machine, on the traveller's skeleton (AvatarSkeleton). It
## replaces WalkAnim and GatherSwing once the skinned traveller lands; until then it runs on
## the preview mannequin and in tests. Everything it shows comes from what the client already
## knows (rendered position, the gather and swing events) plus the events the server will send
## for jumping, knock-downs and resting (docs/workstreams/gameplay.d/from-client-animation-events.md).
##
## Two layers:
## - The BODY state owns the whole skeleton:
##     move      idle / walk / run, blended by the avatar's rendered speed (AvatarClips.gait)
##     takeoff   the dip before a jump leaves the ground
##     air       off the ground (height above the turf > AIR_HEIGHT)
##     land      soaking up the landing
##     dodge     the roll, dash or hop out of a grab (AvatarClips.dodge, by load), then back to move
##     down      knocked down: the fall, then lying there
##     getup     getting back up
##     sit       sitting down, sitting, then standing up again (stand)
##   Every change of body state cross-fades from the pose that was showing, so nothing snaps.
## - The ACTION layer (gather, craft, swing) owns the upper body (AvatarSkeleton.UPPER) on top of
##   move, with its own weight that eases in and out. Standing still, its stance (crouch and
##   foot placement) also takes the legs; walking, the legs keep their stride. Down, getting up
##   and sitting suppress it.
##
## Usage, every frame:
##   anim.step(delta, {pos, yaw, gather = {kind, pos} or {}, height = metres above the turf})
##   anim.apply(skeleton)
## and on events: anim.jump(), anim.dodge(rel), anim.swing(kind, windup, active, recovery), anim.craft(),
## anim.knock_down(), anim.get_up(), anim.sit(), anim.stand().
##
## On top of the clips, three things make the body sit in the world (all in `_settle`):
## - Hanging gear swings: the pack, the back of the hood, the knife's sheath and the pouch each
##   ride a bone of their own (AvatarSkeleton "Pack", "Hood", "Sheath", "Pouch") on a damped
##   spring, kicked by the body speeding up, slowing, turning and bobbing, and the sheath and
##   pouch by the thigh that swings past them. Each only swings away from the body.
## - Feet meet the ground: given ctx.ground (a Callable(x, z) -> height), each foot is lifted or
##   dropped to the turf under it and tilted to its slope, and the hips sink so the lower foot
##   still reaches. On flat ground nothing changes.
## - Standing still and turning (to a node, or a body that turned on the spot), the feet stay
##   planted while the hips twist, then step round to catch up, one foot and then the other.
## - The head looks: ctx.look is where to look, in radians off the facing (the camera's
##   heading for your own traveller, a Zombai nearby for the others), ctx.look_pitch up/down.
##   Neck and head turn together, never past LOOK_MAX, and let go of anything behind.
##
## Footsteps keep WalkAnim's interface (stepped, foot, footsteps), so Footsteps plays in time
## with the new legs too.

const TELEPORT_DIST := 3.0 ## metres in one frame that count as a snap, not a walk
const MAX_SPEED := 9.0 ## m/s the measured speed is clamped to
const SPEED_EASE := 10.0 ## 1/s
const AIR_HEIGHT := 0.08 ## metres above the turf that count as off the ground
const FOOTSTEP_MIN := 0.6 ## m/s; slower than this a foot coming down is not a step
const ACTION_IN := 12.0 ## 1/s
const ACTION_OUT := 6.0 ## 1/s
const TURN_RATE := 9.0 ## 1/s, the body turning to face the node being gathered
const MIN_FACE_DIST := 0.15
const XFADE := {"dodge": 0.04, "move": 0.25, "takeoff": 0.08, "air": 0.12, "land": 0.06, "down": 0.08, "getup": 0.15, "sit": 0.2, "stand": 0.1}
const CRAFT_SECONDS := 1.9 ## a craft plays two beats at the bench
## Moving any way but ahead: the legs turn to the line of travel (up to STRIDE_TURN_MAX rad)
## and the chest turns back against them, so a strafe is a sidestep, not a forward stride
## sliding sideways; moving back, the stride runs backwards (a backpedal, never a moonwalk).
const STRIDE_TURN_MAX := 1.2
const STRIDE_TURN_RATE := 8.0 ## 1/s
const CHEST_KEEP := 0.75 ## share of the legs' turn the spine and chest undo
const BACK_FROM := 1.9 ## rad off your facing past which a move is a backpedal (about 110 deg)
const GETUP_BREAK := 1.2 ## m/s: walking off while getting up cuts it short (after GETUP_MIN)
const GETUP_MIN := 0.45
## A dodge's recovery (coming up out of the roll, or straightening after the hop) is broken off
## into the run once its dash is over and you are already moving off at DODGE_BREAK m/s: you
## roll out into your stride instead of gliding along half-crouched while the clip finishes
## (owner, 2026-12-17: "the dodge roll still needs polish").
const DODGE_BREAK := 1.2
## s after the dash ends: the feet are under you, and the dash's own speed has faded from
## `speed` (a roll now lands still moving, Dodge.EXIT_SPEED, so this is a little longer than 0.1)
const DODGE_BREAK_AFTER := 0.15
## The cross-fade from a broken-off dodge into the run: quicker than an ordinary one (XFADE.move),
## so you come up out of the low crouch (AvatarClips, the roll's rise) already striding, the way
## a combat roll ends in a run, instead of standing up straight first (owner, 2026-12-17: the
## roll "still feels off").
const DODGE_BREAK_FADE := 0.16
const JOLT_EASE := 5.0 ## 1/s: a blow on the guard settles in a fifth of a second
const SHOVE_SECONDS := 0.32 ## a parry's shove: the forearms thrown out and back to the guard
const SHOVE_OUT := 0.25 ## the share of it spent throwing them out (fast), the rest easing back
const RECOIL := 0.4 ## seconds a hit knocks the body back (recoil), in fast and out slow
const WINCE_HURT := 0.6 ## seconds a face stays screwed up after a hurt, easing off
const WINCE_HEAVY := 0.7 ## how hard a face strains winding up a heavy blow (1 as it lands)
const WINCE_LIGHT := 0.35 ## ... and as a light blow lands
## Momentum: the whole body tilts about the feet against how it is speeding up, slowing down
## and turning, as a runner leans into a bend, drives off forward and sits back to stop.
const MOMENTUM_LEAN := 0.011 ## rad per m/s^2 of the body's ground acceleration
const MOMENTUM_DEAD := 1.5 ## m/s^2 below which nothing leans (net jitter, a walk's own sway)
const MOMENTUM_FWD := 0.14 ## rad: driving off, at most
const MOMENTUM_BACK := 0.12 ## rad: sitting back into a hard stop, at most
const MOMENTUM_BANK := 0.16 ## rad: leaning into a bend, at most
const MOMENTUM_RATE := 7.0 ## 1/s the lean follows
## Out of breath: a long run or a fight winds a traveller, who stands breathing hard after it
## (AvatarClips.idle's `winded`) until it eases off.
const WIND_SPEED := 4.0 ## m/s on the feet that winds you
const WIND_UP := 25.0 ## seconds of running to be fully winded
const WIND_SWING := 0.08 ## each swing's share
const WIND_DOWN := 7.0 ## seconds standing still to get it all back (walking: twice as long)
const MOMENTUM_HEAD := 0.55 ## share of the lean the neck takes back, so the eyes stay level
## Hanging gear: per bone, the spring (stiffness k 1/s^2, damping c 1/s), how far a push of
## 1 m/s^2 leans it (lean rad, sideways and fore-aft; bob for the steps' rise and fall), how far
## it may swing [min, max] on each axis (pitch: + bottom swings back; roll: + bottom swings to
## +X, the left), and the thigh that knocks it (and by how much of the thigh's swing).
const DANGLES := {
	"Pack": {"k": 110.0, "c": 9.0, "lean": 0.007, "bob": 0.009, "turn": 0.03,
		"pitch": [-0.015, 0.13], "roll": [-0.07, 0.07], "thigh": "", "knock": 0.0},
	"Hood": {"k": 140.0, "c": 11.0, "lean": 0.002, "bob": 0.002, "turn": 0.045,
		"pitch": [-0.04, 0.05], "roll": [-0.05, 0.05], "thigh": "", "knock": 0.0},
	"Sheath": {"k": 60.0, "c": 5.0, "lean": 0.012, "bob": 0.0, "turn": 0.05,
		"pitch": [-0.22, 0.22], "roll": [-0.24, 0.02], "thigh": "RightUpperLeg", "knock": 0.35},
	"Pouch": {"k": 70.0, "c": 5.5, "lean": 0.01, "bob": 0.004, "turn": 0.05,
		"pitch": [-0.02, 0.22], "roll": [-0.02, 0.22], "thigh": "LeftUpperLeg", "knock": 0.3},
}
const DANGLE_DT := 1.0 / 120.0 ## the springs' own step, so a slow frame never blows them up
const GROUND_MAX := 0.3 ## m a foot is lifted or dropped to meet the ground, at most
const SINK_MAX := 0.22 ## m the hips sink so the lower foot reaches
const FOOT_TILT_MAX := 0.35 ## rad a foot tilts to the slope
const ON_TURF := 0.12 ## m: further than this above or below the turf, the body stands on something else
const PLANT_RATE := 8.0 ## 1/s the feet ease onto the ground (and off it, airborne or down)
## Turning on the spot: the hips twist this far before the feet step round (TURN_STEP s, one
## foot lifted TURN_LIFT m and then the other); never further than TWIST_MAX.
const TWIST_STEP_AT := 0.55
const TWIST_MAX := 1.3
const TURN_STEP := 0.42
const TURN_LIFT := 0.07
## Looking: the most the neck and head turn off the chest (rad), share the neck takes, how
## fast it follows (1/s), and past what angle a look is behind you and let go.
const LOOK_MAX := 0.85
const LOOK_PITCH_MAX := 0.4
const LOOK_SPINE := 0.12
const LOOK_CHEST := 0.18
const LOOK_NECK := 0.4
const LOOK_RATE := 6.0
const LOOK_BEHIND := 1.9
const CROUCH_RATE := 12.0 ## 1/s the body sinks into a crouch and rises out of it (about 0.25 s)

const DUCK_RATE := 14.0 ## 1/s the head dips under a low beam (LowDoor), quick enough at a run
const DUCK_RISE := 7.0 ## 1/s it comes back up, once you are through
const RUN_LOW := 0.1 ## m lower a run already carries the head than a walk

# Footsteps (WalkAnim's interface)
var footsteps := 0
var stepped := false
var foot := 0 ## 0 left, 1 right

var speed := 0.0
## The body's legs against AvatarSkeleton's (1 for every body today). The gait is
## drawn at speed / leg_scale, so short legs take quicker steps and a planted foot still holds
## still, and the pose's root offset is scaled by it in `apply`.
var leg_scale := 1.0
var phase := 0.0 ## stride phase 0..1, the left foot strikes at 0
var clock := 0.0 ## seconds alive, for idle breathing
var body := "move"
var body_t := 0.0 ## seconds in the current body state
var action := "" ## "", "gather", "craft", "swing", "block", "draw", "bandage", "stoop"
var action_t := 0.0
var action_weight := 0.0
var action_args := {}
var gather_style := "chop"
var turn := 0.0 ## the body's yaw relative to the avatar root
var vy := 0.0 ## vertical speed while airborne, m/s
var height := 0.0
var land_hard := 0.0
var travel := 0.0 ## the line of travel against the facing, rad (0 ahead, +-PI straight back)
var backward := false ## the stride runs backwards (a backpedal)
var stride_turn := 0.0 ## the legs' current turn towards the line of travel, rad
var _vel := Vector2.ZERO ## smoothed ground velocity (x, z), m/s

var _last := Vector3.ZERO
var _has_last := false
var _from := {} ## the pose showing when the body state last changed
var _xfade := 0.0 ## seconds of cross-fade left
var _xfade_len := 0.0
var _pose := {}
var _raw := {} ## the clips' pose before _settle (what a cross-fade starts from)
var _sit_hold := false
var hold := 0.0 ## seconds a connecting blow still holds the swing (hit_stop)
var jolt := 0.0 ## 1 when a blow lands on a raised guard, easing to 0 (block_hit)
var shove_t := INF ## seconds since a parry threw the grab off (parry), INF when none
var hurt_t := INF ## seconds since this body was hurt (hurt), INF when never
var dodge_rel := 0.0 ## the dash's heading against the body's facing, rad (0 ahead, +-PI back)
var dodge_kind := "medium" ## the load's dodge (Burden): "light" and "medium" roll, "heavy" hops
static var _hips_y := AvatarSkeleton.world_rest("Hips").y ## the hips bone's joint at rest
var dangle := {} ## bone -> Vector2(pitch, roll), the hanging gear's swing now
var _dangle_v := {} ## bone -> Vector2, how fast it swings
var _accel := Vector2.ZERO ## the body's ground acceleration (x, z), m/s^2, smoothed
const PANT_FROM := 0.15 ## how winded before the mouth starts to open (pant)
var winded := 0.0 ## 0..1: how out of breath (WIND_UP)
var cold := 0.0
var wade := 0.0 ## m of water over the ground under the feet (AvatarClips.wade), set by the client
var shake_t := INF ## seconds since the body came up out of deep water (AvatarClips.shake_off)
var _soaked := false ## waded in deep enough to shake off on the way out
var warm := 0.0 ## 0..1: standing at a fire, facing it (AvatarClips._warm), set by the client
var crouched := false ## held low (Crouch, protocol v28): set by the client from the key or s2c_crouch
var crouch := 0.0 ## 0..1: how far down the crouch is now, easing to `crouched` (CROUCH_RATE)
var duck := 0.0 ## m the head is dipped under a low beam now, easing to what LowDoor asks
var _low_door := LowDoor.new()
var wounded := 0.0 ## 0..1: how badly hurt this body is (AvatarClips.wounded), set by the client ## 0..1: how chilled (soaked at night: client.gd sets it); standing, they hug themselves (AvatarClips.idle)
var momentum := Vector2.ZERO ## the momentum lean: x pitch (+ forward), y bank (+ to the left), rad
var _yaw_rate := 0.0 ## rad/s the body turns, smoothed
var _bob_v := 0.0 ## m/s the hips rise and fall in the clip
var _bob_a := 0.0 ## m/s^2
var _last_bob := 0.0
var _last_total_yaw := 0.0
var _total_yaw := 0.0 ## where the body faces in the world: the root's yaw and the turn
var _ground: Callable ## ctx.ground, kept for this frame
var _pos := Vector3.ZERO
var plant := 0.0 ## how much the feet follow the ground (0 in the air, down, sitting)
var feet_yaw := 0.0 ## the world yaw the planted feet face
var twist := 0.0 ## the hips' turn against the facing while the feet stay put, rad
var _turn_t := -1.0 ## seconds into a turning step, or -1
var _turn_side := 0 ## the foot that leads it, 0 left, 1 right
var look := 0.0 ## the neck and head's turn now, rad
var look_pitch := 0.0
var _look_want := 0.0
var _look_pitch_want := 0.0
var ground_offsets := {"Left": 0.0, "Right": 0.0} ## m each foot was moved to meet the ground


## Walking amount 0..1, as WalkAnim had it (for anything that keys off "is it walking").
func amount() -> float:
	return clampf(speed / GameConfig.WALK_SPEED, 0.0, 1.0)


func jump() -> void:
	if body in ["move", "land"]:
		_go("takeoff")


func knock_down() -> void:
	if body != "down":
		action = ""
		_go("down")


func get_up() -> void:
	if body == "down":
		_go("getup")


## Straight to lying on the ground, no fall (you come to after a knock-down: the screen was
## dark while you fell). Then get_up().
func lie_down() -> void:
	action = ""
	action_weight = 0.0
	_go("down")
	body_t = AvatarClips.KNOCKDOWN
	_xfade = 0.0


func sit() -> void:
	if body in ["move", "land"]:
		_sit_hold = true
		action = ""
		_go("sit")


func stand() -> void:
	_sit_hold = false
	if body == "sit":
		_go("stand")


func swing(kind: String, windup: float, active: float, recovery: float) -> void:
	if not body in ["down", "getup", "sit", "stand"]:
		action = "swing"
		action_t = 0.0
		hold = 0.0
		action_args = {"kind": kind, "windup": windup, "active": active, "recovery": recovery}
		winded = minf(winded + WIND_SWING, 1.0)


## A blow that connected (HitFeel): the swing holds where it is for `seconds`, then carries on
## from the same pose, so the impact is felt. Only a swing holds; a longer stop wins.
func hit_stop(seconds: float) -> void:
	if action == "swing":
		hold = maxf(hold, seconds)


## A dodge (protocol v16) cuts the swing short: the arms ease back out of it, nothing snaps.
func cancel_swing() -> void:
	if action == "swing":
		action = ""
		hold = 0.0


## The guard (protocol v18): up holds the block pose on the upper body until it goes down.
## It takes over a gather; a swing or a dodge drops it, as they do on the server.
func block(up: bool) -> void:
	if up:
		if body in ["down", "getup", "sit", "stand"] or action == "swing":
			return
		if action != "block":
			action = "block"
			action_t = 0.0
	elif action == "block":
		action = ""


## Whether the hands are closed into fists (RealBody.set_fist; owner, 2026-12-17): while the
## guard is up, and through a swing with nothing in hand (`holding` is what the hand holds, ""
## for bare hands). Otherwise they hang open.
func fists(holding: String) -> bool:
	return action == "block" or (action == "swing" and holding == "")


## A blow landed on the raised guard: the chest rocks back and the forearms take it.
func block_hit() -> void:
	if action == "block":
		jolt = 1.0


## The guard raised in the last instant threw a grab off (s2c_block reason "parry"): the
## forearms shove out from the face and come back to the guard.
func parry() -> void:
	if action == "block":
		shove_t = 0.0


## How far out a parry's shove is right now, 0..1: out fast, back easier.
func shove() -> float:
	if shove_t >= SHOVE_SECONDS:
		return 0.0
	var u := shove_t / SHOVE_SECONDS
	return u / SHOVE_OUT if u < SHOVE_OUT else 1.0 - smoothstep(SHOVE_OUT, 1.0, u)


## A hit lands on the body (hurt): the chest is knocked back, the shoulders hunch up round the
## neck and the knees give a little, in 0.06 s and easing out over RECOIL. Over every body state
## but lying down, so it reads in a run, a swing or a block.
func recoil() -> float:
	if hurt_t >= RECOIL or body == "down":
		return 0.0
	return smoothstep(0.0, 0.06, hurt_t) * (1.0 - smoothstep(0.1, RECOIL, hurt_t))


func _recoil(p: Dictionary) -> void:
	var k := recoil()
	if k <= 0.0:
		return
	p.root_pos = (p.get("root_pos", Vector3.ZERO) as Vector3) + Vector3(0.0, -0.035 * k, -0.02 * k)
	p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) + Vector3(-0.16 * k, 0.0, 0.0)
	p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(-0.1 * k, 0.0, 0.0)
	p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(0.12 * k, 0.0, 0.0) # the head lags, chin tucked
	for s in ["Left", "Right"]:
		var sg := AvatarClips.side(s)
		p[s + "UpperArm"] = (p.get(s + "UpperArm", Vector3.ZERO) as Vector3) + Vector3(0.0, 0.0, sg * 0.12 * k)


## This body was hurt (a grab, a blow): the face screws up for WINCE_HURT seconds.
func hurt() -> void:
	hurt_t = 0.0


## How far the mouth hangs open right now, 0..1 (RealBody.set_pant shows it): a winded
## traveller gasps through an open mouth, closing it as the breath comes back.
func pant() -> float:
	return smoothstep(PANT_FROM, 1.0, winded)


## How screwed up the face is right now, 0..1 (RealBody.set_wince shows it): straining through
## a heavy blow's windup to its landing, a little on a light one, a knock on the guard, hurt.
func wince() -> float:
	var w := 0.0
	if hurt_t < WINCE_HURT:
		w = 1.0 - smoothstep(WINCE_HURT * 0.4, WINCE_HURT, hurt_t)
	if action == "swing":
		var a := action_args
		var wu := float(a.get("windup", 0.3))
		var land := wu + float(a.get("active", 0.1))
		var heavy := str(a.get("kind", "")) in ["heavy", "lunge"] # a spear's lunge strains like a haymaker
		if action_t < wu:
			w = maxf(w, WINCE_HEAVY * (action_t / maxf(wu, 0.01)) if heavy else 0.0)
		elif action_t < land:
			w = maxf(w, 1.0 if heavy else WINCE_LIGHT)
		else:
			var fade := 1.0 - clampf((action_t - land) / maxf(float(a.get("recovery", 0.3)), 0.01), 0.0, 1.0)
			w = maxf(w, (1.0 if heavy else WINCE_LIGHT) * fade)
	return maxf(w, jolt * 0.8)


## A bandage going on (AvatarClips.bandage): over an idle upper body or a draw, standing or
## walking; never over a swing, a gather, a block or the bench, nor lying, sitting or mid-dodge.
## Returns whether it plays.
func bandage() -> bool:
	if not body in ["move", "land"] or not action in ["", "draw"]:
		return false
	action = "bandage"
	action_t = 0.0
	return true


## Taking something up off the ground (AvatarClips.stoop): only over an idle upper body or a
## draw, never over a swing, a gather, a guard or the bench, and not lying, sitting or
## mid-dodge. Returns whether it plays.
func stoop() -> bool:
	if not body in ["move", "land"] or not action in ["", "draw"]:
		return false
	action = "stoop"
	action_t = 0.0
	return true


func craft() -> void:
	if body == "move":
		action = "craft"
		action_t = 0.0


## A new thing comes into the hand off the bar (AvatarClips.draw; `from_back` for a long weapon,
## drawn over the shoulder, HeldItems.drawn_from_back): only over an idle upper body
## or another draw (which starts again), never over a swing, a gather, a block or the bench, and
## not lying, sitting or mid-dodge. Returns whether it plays; when it doesn't, the hand simply
## changes (swap_due is true).
func draw(from_back := false) -> bool:
	if not body in ["move", "land"] or not action in ["", "draw"]:
		return false
	action = "draw"
	action_t = 0.0
	action_args = {"back": from_back}
	return true


## Whether the hand may show its new item now: false only in the first part of a draw, while
## the hand travels to the hip (AvatarClips.DRAW_SWAP).
func swap_due() -> bool:
	return action != "draw" or action_t >= AvatarClips.DRAW_SWAP


## A dodge heading `rel` rad off where the body faces (protocol v16). Any swing or gather is
## cut (the server cuts them too); the arms are taken by the dodge, nothing snaps. Lying down
## or getting up, there is no dodge to show. `kind` is the dodger's load (Burden.class_of).
func dodge(rel: float, kind: String = "medium") -> void:
	if body in ["down", "getup"]:
		return
	_sit_hold = false
	action = ""
	dodge_rel = wrapf(rel, -PI, PI)
	dodge_kind = kind if Dodge.KINDS.has(kind) else "medium"
	_go("dodge")
	body_t = 0.0 # a second dodge straight after the first starts its own


func busy() -> bool:
	return body != "move" or action != ""


## Advance one frame. ctx: pos (rendered position), yaw (root yaw), gather ({kind, pos} or
## empty), height (metres above the turf; 0 if not given).
func step(delta: float, ctx: Dictionary) -> void:
	stepped = false
	if delta <= 0.0:
		return
	clock += delta
	body_t += delta
	_measure(ctx.get("pos", Vector3.ZERO), delta)
	_travel(float(ctx.get("yaw", 0.0)), delta)
	_air(float(ctx.get("height", 0.0)), delta)
	_body_transitions()
	_actions(delta, ctx)
	_ground = ctx.get("ground", Callable())
	_pos = ctx.get("pos", Vector3.ZERO)
	_total_yaw = wrapf(float(ctx.get("yaw", 0.0)) + turn, -PI, PI)
	_turning(delta)
	_momentum(delta)
	_breath(delta)
	crouch = lerpf(crouch, 1.0 if crouched and body == "move" else 0.0, 1.0 - exp(-CROUCH_RATE * delta))
	if absf(crouch - (1.0 if crouched and body == "move" else 0.0)) < 0.002:
		crouch = 1.0 if crouched and body == "move" else 0.0
	_ducking(delta)
	_looking(delta, ctx)
	# Stride phase: advance with cadence, and only count footsteps while really moving.
	var before := phase
	var f := AvatarClips.cadence(speed / leg_scale) if speed > 0.05 else 0.0
	if body == "move":
		f *= lerpf(1.0, AvatarClips.CROUCH_CADENCE, crouch) # a creep's short quick steps (AvatarClips.crouch)
	phase = fposmod(phase + delta * f * (-1.0 if backward else 1.0), 1.0)
	if body == "move" and speed >= FOOTSTEP_MIN:
		if backward:
			# Backwards the cycle runs 1 -> 0: the left foot lands where the phase wraps up.
			if phase > before:
				_step_foot(0)
			elif before >= 0.5 and phase < 0.5:
				_step_foot(1)
		elif phase < before:
			_step_foot(0)
		elif before < 0.5 and phase >= 0.5:
			_step_foot(1)
	if _xfade > 0.0:
		_xfade = maxf(_xfade - delta, 0.0)
	var on_feet := body in ["move", "land"]
	plant = lerpf(plant, 1.0 if on_feet else 0.0, 1.0 - exp(-PLANT_RATE * delta))
	_raw = _compose()
	_pose = _raw.duplicate()
	_swing_gear(delta)
	_settle(_pose)


func _step_foot(which: int) -> void:
	stepped = true
	foot = which
	footsteps += 1


func _measure(pos: Vector3, delta: float) -> void:
	var measured := 0.0
	if _has_last:
		var d := Vector2(pos.x - _last.x, pos.z - _last.z).length()
		measured = 0.0 if d > TELEPORT_DIST else d / delta
	var v := Vector2.ZERO
	if _has_last and measured > 0.0:
		v = Vector2(pos.x - _last.x, pos.z - _last.z) / delta
	if _has_last and Vector2(pos.x - _last.x, pos.z - _last.z).length() > TELEPORT_DIST:
		_reset_settle()
	_last = pos
	_has_last = true
	speed = lerpf(speed, minf(measured, MAX_SPEED), 1.0 - exp(-SPEED_EASE * delta))
	var was := _vel
	_vel = _vel.lerp(v.limit_length(MAX_SPEED), 1.0 - exp(-SPEED_EASE * delta))
	_accel = _accel.lerp(((_vel - was) / delta).limit_length(40.0), 1.0 - exp(-20.0 * delta))
	if speed < 0.05:
		speed = 0.0


## Which way the body is travelling against where it faces (`yaw`: facing (sin, cos)), and
## from that the stride's direction and the legs' turn. Hysteresis on BACK_FROM so a move
## near the line doesn't flip the stride back and forth.
func _travel(yaw: float, delta: float) -> void:
	var want := 0.0
	if _vel.length() > 0.6 and body == "move":
		var dir := atan2(_vel.x, _vel.y)
		travel = wrapf(dir - yaw, -PI, PI)
		var back_line := BACK_FROM - (0.15 if backward else -0.15)
		backward = absf(travel) > back_line
		# Ahead the legs turn towards the travel; backing off they turn towards its reverse.
		var leg := wrapf(travel - PI, -PI, PI) if backward else travel
		want = clampf(leg, -STRIDE_TURN_MAX, STRIDE_TURN_MAX)
	elif speed < 0.3:
		backward = false
	stride_turn = lerp_angle(stride_turn, want, 1.0 - exp(-STRIDE_TURN_RATE * delta))


func _air(h: float, delta: float) -> void:
	var was := height
	height = maxf(h, 0.0)
	vy = (height - was) / delta
	if height > AIR_HEIGHT and body in ["move", "takeoff", "land"]:
		_go("air")
	elif body == "air" and height <= AIR_HEIGHT * 0.5:
		land_hard = clampf(-vy / 6.0, 0.3, 1.0)
		_go("land")


func _body_transitions() -> void:
	match body:
		"takeoff":
			# Without a server jump (or before its first lifted snapshot) the dip settles back.
			if body_t > AvatarClips.TAKEOFF + 0.35:
				_go("move")
		"land":
			if body_t >= AvatarClips.LAND:
				_go("move")
		"dodge":
			if body_t >= AvatarClips.dodge_length(dodge_kind) \
					or (speed > DODGE_BREAK and body_t >= float(Dodge.kind_data(dodge_kind).dash) + DODGE_BREAK_AFTER):
				var broke := body_t < AvatarClips.dodge_length(dodge_kind)
				_go("move")
				if broke:
					_xfade_len = DODGE_BREAK_FADE
					_xfade = DODGE_BREAK_FADE
		"getup":
			# Walking off cuts getting up short (the cross-fade carries it), so you never
			# glide across the grass half-crouched.
			if body_t >= AvatarClips.GETUP or (speed > GETUP_BREAK and body_t >= GETUP_MIN):
				_go("move")
		"stand":
			if body_t >= AvatarClips.STAND:
				_go("move")
		"sit":
			if not _sit_hold or speed > 1.0:
				_sit_hold = false
				_go("stand")


func _actions(delta: float, ctx: Dictionary) -> void:
	var node: Dictionary = ctx.get("gather", {})
	jolt = maxf(jolt - delta * JOLT_EASE, 0.0)
	shove_t += delta
	hurt_t += delta
	shake_t += delta
	if wade >= AvatarClips.WADE_FULL:
		_soaked = true
	elif wade < AvatarClips.WADE_FROM and _soaked:
		_soaked = false
		shake_t = 0.0 # out of the water: shake it off the hands
	if not node.is_empty() and action in ["", "gather", "draw"] and body == "move":
		var st := GatherSwing.style_for(str(node.get("kind", "")))
		if action == "" or st != gather_style:
			gather_style = st
			if action_weight < 0.05:
				action_t = 0.0 # start a fresh swing from the bottom, winding up
		action = "gather"
	elif action == "gather" and node.is_empty():
		action = ""
	if action != "":
		var run := delta
		if hold > 0.0:
			var held := minf(hold, delta)
			hold -= held
			run -= held
		action_t += run
		if action == "swing":
			var a := action_args
			if action_t >= float(a.windup) + float(a.active) + float(a.recovery):
				action = ""
		elif action == "craft" and action_t >= CRAFT_SECONDS:
			action = ""
		elif action == "draw" and action_t >= AvatarClips.DRAW:
			action = ""
		elif action == "bandage" and action_t >= AvatarClips.BANDAGE:
			action = ""
		elif action == "stoop" and action_t >= AvatarClips.STOOP:
			action = ""
	var suppressed := body in ["down", "getup", "sit", "stand", "dodge"]
	var want := 0.0 if action == "" or suppressed else 1.0
	var rate := ACTION_IN if want > action_weight else ACTION_OUT
	action_weight = lerpf(action_weight, want, 1.0 - exp(-rate * delta))
	if action_weight < 0.002:
		action_weight = 0.0
	# Face the node being gathered, as GatherSwing did; ease back otherwise.
	var turn_to := 0.0
	if action == "gather":
		var root_pos: Vector3 = ctx.get("pos", Vector3.ZERO)
		var p: Vector3 = node.get("pos", root_pos)
		if Vector2(p.x - root_pos.x, p.z - root_pos.z).length() > MIN_FACE_DIST:
			turn_to = wrapf(GatherSwing.face_yaw(root_pos, p) - float(ctx.get("yaw", 0.0)), -PI, PI)
		else:
			turn_to = turn
	turn = wrapf(lerp_angle(turn, turn_to, 1.0 - exp(-TURN_RATE * delta)), -PI, PI)


func _go(state: String) -> void:
	if state == body:
		return
	_from = _raw.duplicate() if not _raw.is_empty() else AvatarClips.rest()
	_xfade_len = float(XFADE.get(state, 0.15))
	_xfade = _xfade_len
	body = state
	body_t = 0.0


## The body state's own pose this frame (before the action layer and the cross-fade).
func body_pose() -> Dictionary:
	match body:
		"takeoff":
			return AvatarClips.jump_takeoff(body_t)
		"air":
			return AvatarClips.jump_air(body_t, vy)
		"land":
			return AvatarClips.jump_land(body_t, land_hard)
		"dodge":
			return AvatarClips.dodge(body_t, dodge_rel, dodge_kind)
		"down":
			if body_t < AvatarClips.KNOCKDOWN:
				return AvatarClips.knockdown(body_t)
			return AvatarClips.lying(body_t - AvatarClips.KNOCKDOWN)
		"getup":
			return AvatarClips.getup(body_t)
		"sit":
			if body_t < AvatarClips.SIT:
				return AvatarClips.sit_down(body_t)
			return AvatarClips.sitting(body_t - AvatarClips.SIT, warm)
		"stand":
			return AvatarClips.stand_up(body_t)
	# move: idle blended into the gait as speed picks up.
	var g := AvatarClips.gait(phase, speed / leg_scale)
	var still := 1.0 - clampf(speed / 0.8, 0.0, 1.0)
	if still > 0.0:
		g = AvatarClips.blend(g, AvatarClips.idle(clock, winded, cold * (1.0 - warm), warm), still)
	AvatarClips.wounded(g, phase, speed / leg_scale, wounded)
	AvatarClips.winded_walk(g, clock, speed / leg_scale, winded)
	AvatarClips.wade(g, speed / leg_scale, wade)
	AvatarClips.shake_off(g, shake_t)
	return g


## The action layer's pose this frame, or {} when there is none.
func action_pose() -> Dictionary:
	match action:
		"gather":
			var period: float = GatherSwing.STYLES.get(gather_style, GatherSwing.STYLES.chop).period
			return AvatarClips.gather(gather_style, fposmod(action_t / period, 1.0))
		"craft":
			return AvatarClips.craft(action_t)
		"block":
			return AvatarClips.block(jolt, shove())
		"draw":
			return AvatarClips.draw(action_t, bool(action_args.get("back", false)))
		"bandage":
			return AvatarClips.bandage(action_t)
		"stoop":
			return AvatarClips.stoop(action_t)
		"swing":
			var a := action_args
			return AvatarClips.swing(str(a.kind), action_t, float(a.windup), float(a.active), float(a.recovery))
	return {}


func _compose() -> Dictionary:
	var p := body_pose()
	if action_weight > 0.0:
		var act := action_pose()
		if not act.is_empty():
			# The draw is one arm's business: the other arm and the stance stay as they were.
			var drawing := action == "draw"
			p = AvatarClips.blend(p, act, action_weight, AvatarClips.DRAW_BONES if drawing else AvatarSkeleton.UPPER)
			# Standing still, the action's stance takes the legs too: feet set, hips sunk.
			var planted := action_weight * (1.0 - clampf(speed / 1.5, 0.0, 1.0))
			if planted > 0.0 and body == "move" and not drawing:
				var legs := p.duplicate()
				var feet: Vector2 = act.get("feet", Vector2(0.02, -0.02))
				legs.root_pos = p.root_pos * 0.3
				AvatarClips.stand_legs(legs, float(act.get("crouch", 0.0)), feet.x, feet.y)
				p = AvatarClips.blend(p, legs, planted, AvatarSkeleton.LEGS + ["root_pos"])
	if crouch > 0.0 and body == "move":
		# Low over whatever the legs are doing; an action keeps its own back and arms.
		AvatarClips.crouch(p, crouch, 1.0 - action_weight)
	if duck > 0.0 and body == "move":
		AvatarClips.duck(p, duck)
	if _xfade > 0.0 and not _from.is_empty():
		var k := smoothstep(0.0, 1.0, 1.0 - _xfade / maxf(_xfade_len, 0.0001))
		p = AvatarClips.blend(_from, p, k)
	if absf(stride_turn) > 0.001:
		# The hips (and legs) turn to the line of travel; the spine and chest turn back so the
		# shoulders stay square to where you face.
		var stride := clampf(speed / 1.0, 0.0, 1.0)
		var yaw := stride_turn * stride
		p["Hips"] = (p.get("Hips", Vector3.ZERO) as Vector3) + Vector3(0.0, yaw, 0.0)
		p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) - Vector3(0.0, yaw * CHEST_KEEP * 0.6, 0.0)
		p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) - Vector3(0.0, yaw * CHEST_KEEP * 0.4, 0.0)
	_recoil(p)
	# The momentum lean tilts the whole body about the feet (Root sits on the ground); the neck
	# takes some of it back so the head stays level, as a runner's does.
	p["Root"] = Vector3(momentum.x, turn, -momentum.y)
	if momentum != Vector2.ZERO:
		p["Neck"] = (p.get("Neck", Vector3.ZERO) as Vector3) - Vector3(momentum.x, 0.0, -momentum.y) * MOMENTUM_HEAD
	return p


# ------------------------------------------------------------------ settling into the world

## A snap (teleport, respawn): the gear hangs still and the feet start square.
func _reset_settle() -> void:
	dangle.clear()
	_dangle_v.clear()
	_accel = Vector2.ZERO
	momentum = Vector2.ZERO
	_yaw_rate = 0.0
	twist = 0.0
	_turn_t = -1.0


## Standing still while the facing turns, the feet stay where they were and the hips twist;
## past TWIST_STEP_AT the feet step round to catch up. Moving, the stride turns the legs
## (stride_turn) and the feet simply follow the facing.
func _turning(delta: float) -> void:
	var rate := wrapf(_total_yaw - _last_total_yaw, -PI, PI) / delta
	_last_total_yaw = _total_yaw
	_yaw_rate = lerpf(_yaw_rate, clampf(rate, -12.0, 12.0), 1.0 - exp(-15.0 * delta))
	var still := body == "move" and speed < 0.3 and not (action == "swing" or action == "block")
	if not still:
		feet_yaw = _total_yaw
		twist = 0.0
		_turn_t = -1.0
		return
	twist = wrapf(_total_yaw - feet_yaw, -PI, PI)
	if absf(twist) > TWIST_MAX:
		# turned faster than any step: the feet are dragged round to the limit
		feet_yaw = wrapf(_total_yaw - signf(twist) * TWIST_MAX, -PI, PI)
		twist = signf(twist) * TWIST_MAX
	if _turn_t < 0.0 and absf(twist) > TWIST_STEP_AT:
		_turn_t = 0.0
		# turning left (+yaw) the left foot leads, opening the way
		_turn_side = 0 if twist > 0.0 else 1
	if _turn_t >= 0.0:
		_turn_t += delta
		var k := clampf(_turn_t / TURN_STEP, 0.0, 1.0)
		# the feet come round with the body, eased; what is left of the twist shrinks to nothing
		var was := _turn_t - delta
		var e0 := smoothstep(0.0, 1.0, clampf(was / TURN_STEP, 0.0, 1.0))
		var e1 := smoothstep(0.0, 1.0, k)
		feet_yaw = lerp_angle(feet_yaw, _total_yaw, (e1 - e0) / maxf(1.0 - e0, 0.0001))
		twist = wrapf(_total_yaw - feet_yaw, -PI, PI)
		for i in 2:
			var at := 0.25 if i == 0 else 0.75 # each foot comes down here, a footstep
			if was / TURN_STEP < at and k >= at:
				_step_foot(_turn_side if i == 0 else 1 - _turn_side)
		if k >= 1.0:
			_turn_t = -1.0
			feet_yaw = _total_yaw
			twist = 0.0


## The head dips for a low beam over you or just ahead (LowDoor), and comes up past it. A
## crouch or a run is already that much lower, so it only dips for what is left. Only on real ground
## (ctx.ground, as the client gives it).
func _ducking(delta: float) -> void:
	var want := 0.0
	if body == "move" and _ground.is_valid():
		want = _low_door.dip(_pos - Vector3(0.0, height, 0.0), _vel if speed > 0.3 else Vector2.ZERO)
		var already := AvatarClips.CROUCH_DROP * crouch + RUN_LOW * AvatarClips.run_amount(speed)
		want = maxf(want - already, 0.0)
	duck = lerpf(duck, want, 1.0 - exp(-(DUCK_RATE if want > duck else DUCK_RISE) * delta))
	if absf(duck - want) < 0.002:
		duck = want


## How out of breath, one step: running winds you, a swing a little more, standing gets it back.
func _breath(delta: float) -> void:
	if body == "move" and speed >= WIND_SPEED:
		winded = minf(winded + delta / WIND_UP, 1.0)
	elif body in ["move", "sit", "down"]:
		winded = maxf(winded - delta / WIND_DOWN * (1.0 if speed < 0.8 else 0.5), 0.0)


## The momentum lean, one step: toward the body's acceleration, in the facing's frame. Only on
## the feet and moving under its own steam: a swing, a guard, a dodge or the air set their own
## balance, so the lean eases out under them.
func _momentum(delta: float) -> void:
	var want := Vector2.ZERO
	var free := body == "move" and not (action in ["swing", "block"] and action_weight > 0.0)
	if free and _accel.length() > MOMENTUM_DEAD:
		var a := _accel * (1.0 - MOMENTUM_DEAD / _accel.length())
		var fwd := Vector2(sin(_total_yaw), cos(_total_yaw))
		var left := Vector2(cos(_total_yaw), -sin(_total_yaw))
		want = Vector2(clampf(a.dot(fwd) * MOMENTUM_LEAN, -MOMENTUM_BACK, MOMENTUM_FWD),
			clampf(a.dot(left) * MOMENTUM_LEAN, -MOMENTUM_BANK, MOMENTUM_BANK))
	momentum = momentum.lerp(want, 1.0 - exp(-MOMENTUM_RATE * delta))
	if momentum.length() < 0.0005:
		momentum = Vector2.ZERO


## How high each foot is lifted for the turning step now (m).
func _turn_lift(s: String) -> float:
	if _turn_t < 0.0:
		return 0.0
	var k := clampf(_turn_t / TURN_STEP, 0.0, 1.0)
	var lead := (s == "Left") == (_turn_side == 0)
	var u := (k / 0.55) if lead else ((k - 0.45) / 0.55)
	return TURN_LIFT * sin(PI * clampf(u, 0.0, 1.0))


## Where the neck and head want to look, from ctx.look (rad off the facing) and look_pitch.
## A swing aims the whole body, so it takes the head back; lying, sitting or dodging too.
func _looking(delta: float, ctx: Dictionary) -> void:
	var want := 0.0
	var want_p := 0.0
	if ctx.has("look") and body in ["move", "land"] and action != "swing":
		var l := wrapf(float(ctx.look), -PI, PI)
		if absf(l) < LOOK_BEHIND:
			want = clampf(l, -LOOK_MAX, LOOK_MAX)
			want_p = clampf(float(ctx.get("look_pitch", 0.0)), -LOOK_PITCH_MAX, LOOK_PITCH_MAX)
	_look_want = want
	_look_pitch_want = want_p
	var k := 1.0 - exp(-LOOK_RATE * delta)
	look = lerpf(look, _look_want, k)
	look_pitch = lerpf(look_pitch, _look_pitch_want, k)


## The hanging gear's springs, one step of the frame. Each swings about where it hangs from:
## left behind when the body speeds up, thrown on when it stops, swung out on a turn, bounced
## by the stride and knocked by the thigh beside it. It only swings away from the body.
func _swing_gear(delta: float) -> void:
	var fwd := Vector2(sin(_total_yaw), cos(_total_yaw))
	var left := Vector2(cos(_total_yaw), -sin(_total_yaw))
	var a_fwd := _accel.dot(fwd)
	var a_left := _accel.dot(left)
	var bob: float = (_pose.get("root_pos", Vector3.ZERO) as Vector3).y
	var bv := (bob - _last_bob) / delta
	_last_bob = bob
	_bob_a = lerpf(_bob_a, clampf((bv - _bob_v) / delta, -30.0, 30.0), 1.0 - exp(-25.0 * delta))
	_bob_v = bv
	var steps := maxi(1, ceili(minf(delta, 0.1) / DANGLE_DT))
	var h := minf(delta, 0.1) / float(steps)
	for bone in DANGLES:
		var d: Dictionary = DANGLES[bone]
		var k: float = d.k
		var c: float = d.c
		# where the spring would rest under this push: leaning against the acceleration
		var rest := Vector2(a_fwd * float(d.lean) - _bob_a * float(d.bob), -a_left * float(d.lean) - _yaw_rate * float(d.turn))
		if d.thigh != "":
			var th: Vector3 = _pose.get(d.thigh, Vector3.ZERO)
			rest.x += th.x * float(d.knock)
		var th_p: Array = d.pitch
		var th_r: Array = d.roll
		var ang: Vector2 = dangle.get(bone, Vector2.ZERO)
		var vel: Vector2 = _dangle_v.get(bone, Vector2.ZERO)
		for i in steps:
			var acc := (rest - ang) * k - vel * c
			vel += acc * h
			ang += vel * h
			if ang.x < float(th_p[0]) or ang.x > float(th_p[1]):
				ang.x = clampf(ang.x, float(th_p[0]), float(th_p[1]))
				vel.x *= -0.2 # it meets the body (or the end of its strap) and stops
			if ang.y < float(th_r[0]) or ang.y > float(th_r[1]):
				ang.y = clampf(ang.y, float(th_r[0]), float(th_r[1]))
				vel.y *= -0.2
		dangle[bone] = ang
		_dangle_v[bone] = vel
	for bone in dangle:
		var g: Vector2 = dangle[bone]
		# pitch about X (+ swings the bottom back), roll about Z (+ swings the bottom to +X)
		_pose[bone] = Vector3(g.x, 0.0, g.y)


## The feet onto the ground, the hips' twist, and the look, written into pose `p` (the last
## layer, after the clips and cross-fades).
func _settle(p: Dictionary) -> void:
	if absf(twist) > 0.0005:
		# the legs stay facing where the feet are; the spine and chest turn the body back
		p["Hips"] = (p.get("Hips", Vector3.ZERO) as Vector3) - Vector3(0.0, twist, 0.0)
		p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) + Vector3(0.0, twist * 0.6, 0.0)
		p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(0.0, twist * 0.4, 0.0)
	if absf(look) > 0.0005 or absf(look_pitch) > 0.0005:
		# the shoulders take a little of a look, so the head never wrings round inside the hood
		p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) + Vector3(0.0, look * LOOK_SPINE, 0.0)
		p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(0.0, look * LOOK_CHEST, 0.0)
		p["Neck"] = (p.get("Neck", Vector3.ZERO) as Vector3) + Vector3(look_pitch * 0.35, look * LOOK_NECK, 0.0)
		p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(look_pitch * 0.65, look * (1.0 - LOOK_NECK - LOOK_SPINE - LOOK_CHEST), 0.0)
	_plant_feet(p)


## Each foot to the ground under it (ctx.ground), tilted to its slope; the hips sink so the
## lower one reaches. Without a ground (tests, previews) only the turning step's lift shows.
func _plant_feet(p: Dictionary) -> void:
	var lift := {"Left": _turn_lift("Left"), "Right": _turn_lift("Right")}
	var gr := _ground if _ground.is_valid() and plant > 0.01 else Callable()
	ground_offsets = ground_feet(p, _pos, _total_yaw, gr, leg_scale, plant, lift)


## The feet of pose `p` onto `ground` (a Callable(x, z) -> height; invalid for none) for a body
## standing at `pos` facing `yaw`: each foot lifted or dropped to the turf under it (at most
## GROUND_MAX), tilted to its slope, the hips sunk so the lower one reaches. `leg_scale` is the
## figure's leg length against the traveller's, `plant` how much the feet follow (0..1), `lift`
## any extra lift per side ("Left"/"Right", a turning step). Standing on something that isn't
## the turf (further than ON_TURF from it) the feet stay as they are. Writes `p`; returns the
## offsets used per side. Used by travellers and the Zombai (ZombaiFigures) alike.
static func ground_feet(p: Dictionary, pos: Vector3, yaw: float, ground: Callable, leg_scale := 1.0,
		plant := 1.0, lift := {}) -> Dictionary:
	var g := {"Left": 0.0, "Right": 0.0}
	var tilt := {"Left": 0.0, "Right": 0.0}
	var up := {"Left": float(lift.get("Left", 0.0)), "Right": float(lift.get("Right", 0.0))}
	var root: Vector3 = p.get("root_pos", Vector3.ZERO)
	var hips: Vector3 = p.get("Hips", Vector3.ZERO)
	var hip := Vector2(root.z, AvatarClips.HIP + root.y)
	var ankles := {}
	for s in AvatarClips.SIDES:
		var ul: Vector3 = p.get(s + "UpperLeg", Vector3.ZERO)
		var ll: Vector3 = p.get(s + "LowerLeg", Vector3.ZERO)
		ankles[s] = AvatarClips.leg_fk(hip, ul.x + hips.x, ll.x)
	var here := float(ground.call(pos.x, pos.z)) if ground.is_valid() else INF
	# standing on something that isn't the turf (a floor, a raft): the feet stay as they are
	if absf(pos.y - here) < ON_TURF:
		var yaw_b := Basis(Vector3.UP, yaw)
		var fwd := yaw_b * Vector3(0, 0, 1)
		for s in AvatarClips.SIDES:
			var w := pos + yaw_b * (_ankle_at(p, s) * leg_scale)
			var gy := float(ground.call(w.x, w.z)) - here
			g[s] = clampf(gy, -GROUND_MAX, GROUND_MAX) * plant / leg_scale
			var ahead := w + fwd * 0.12
			var rise := float(ground.call(ahead.x, ahead.z)) - (here + gy)
			tilt[s] = clampf(-atan2(rise, 0.12), -FOOT_TILT_MAX, FOOT_TILT_MAX) * plant
	var lowest := minf(float(g.Left), float(g.Right))
	var sink := clampf(-lowest, 0.0, SINK_MAX)
	if sink == 0.0 and absf(float(g.Left)) < 0.0005 and absf(float(g.Right)) < 0.0005 \
			and up.Left == 0.0 and up.Right == 0.0:
		return g
	root.y -= sink
	p["root_pos"] = root
	var hip2 := Vector2(root.z, AvatarClips.HIP + root.y)
	for s in AvatarClips.SIDES:
		var an: Vector2 = ankles[s]
		var target := an + Vector2(0.0, float(g[s]) + float(up[s]))
		var ul: Vector3 = p.get(s + "UpperLeg", Vector3.ZERO)
		var ll: Vector3 = p.get(s + "LowerLeg", Vector3.ZERO)
		var ft: Vector3 = p.get(s + "Foot", Vector3.ZERO)
		var a := AvatarClips.leg_ik(hip2, target)
		var old_sum := ul.x + hips.x + ll.x
		p[s + "UpperLeg"] = Vector3(a.x - hips.x, ul.y, ul.z)
		p[s + "LowerLeg"] = Vector3(a.y, ll.y, ll.z)
		# the foot keeps its angle to the world, then lies along the slope
		p[s + "Foot"] = Vector3(ft.x + old_sum - (a.x + a.y) + float(tilt[s]), ft.y, ft.z)
	return g


## Where foot `s`'s ankle is in pose `p`, in the body's own space (the root's turn left out):
## the hips, thigh and shin chained as the skeleton does, so the feet's spread, a hip's roll
## and the stride's turn all count.
static func _ankle_at(p: Dictionary, s: String) -> Vector3:
	var hips_b := Basis.from_euler(p.get("Hips", Vector3.ZERO))
	var hips := (p.get("root_pos", Vector3.ZERO) as Vector3) + Vector3(0.0, _hips_y, 0.0)
	var up_b := hips_b * Basis.from_euler(p.get(s + "UpperLeg", Vector3.ZERO))
	var hip := hips + hips_b * Vector3(AvatarClips.side(s) * AvatarSkeleton.HIP_HALF_WIDTH, AvatarSkeleton.HIP_HEIGHT - _hips_y, 0.0)
	var knee := hip + up_b * Vector3(0.0, -AvatarSkeleton.THIGH, 0.0)
	var low_b := up_b * Basis.from_euler(p.get(s + "LowerLeg", Vector3.ZERO))
	return knee + low_b * Vector3(0.0, -AvatarSkeleton.SHIN, 0.0)


## The pose last composed by step().
func pose() -> Dictionary:
	return _pose if not _pose.is_empty() else AvatarClips.rest()


## Put the current pose on `sk` (a skeleton built by AvatarSkeleton).
func apply(sk: Skeleton3D) -> void:
	apply_pose(sk, pose(), leg_scale)


## Puts pose `p` on `sk`. `root_scale` scales the root's offset for legs of another length
## (leg_scale): a crouch or a fall is the same share of the hip height.
static func apply_pose(sk: Skeleton3D, p: Dictionary, root_scale: float = 1.0) -> void:
	for i in sk.get_bone_count():
		var bone := sk.get_bone_name(i)
		var e: Vector3 = p.get(bone, Vector3.ZERO)
		sk.set_bone_pose_rotation(i, Quaternion.from_euler(e))
		var rest_pos := sk.get_bone_rest(i).origin
		if bone == "Root":
			sk.set_bone_pose_position(i, rest_pos + (p.get("root_pos", Vector3.ZERO) as Vector3) * root_scale)
		else:
			sk.set_bone_pose_position(i, rest_pos)
