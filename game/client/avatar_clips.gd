class_name AvatarClips
## Every motion the traveller has, as pure functions of time that return a pose. No keyframe
## files and nothing imported (CLAUDE.md hard rule 3): the art is the maths below.
##
## A pose is a Dictionary: bone name (AvatarSkeleton.BONES) -> Vector3 Euler rotation (YXZ,
## Godot's default order), plus "root_pos" -> Vector3, the Root bone's offset from standing.
## A bone that is missing is at rest. AvatarAnimator picks, layers and blends these; tests and
## the frame-strip tool call them directly.
##
## How it is meant to feel (art bible, "grounded"; design bible, "Physical and grounded"):
## weight first. Feet plant and stay planted (the stride is solved with two-bone leg IK, so a
## foot on the ground moves back exactly as fast as the body moves forward); the hips drop into
## every heavy blow and every landing; wind-ups are slow and strikes are fast; nothing floats.
##
## Sign conventions are AvatarSkeleton's: on a hanging bone (arm, leg) +x swings it back, on an
## upright bone (spine, head) +x tilts it forward; +y on the spine turns the chest to its own
## left; z abducts an arm by side(): +z raises the left arm out, -z the right.

const SIDES := ["Left", "Right"]
const HIP := AvatarSkeleton.HIP_HEIGHT
const L1 := AvatarSkeleton.THIGH
const L2 := AvatarSkeleton.SHIN
const ANKLE := AvatarSkeleton.ANKLE_HEIGHT
const REACH := (L1 + L2) * 0.995 ## a leg never locks fully straight
const IDLE_SHIFT_PERIOD := 16.0 ## s for an idle traveller to stand on one leg, the other, and back
const IDLE_HIP_ROLL := 0.06 ## rad the hips tilt over the standing leg

## --- locomotion ---
const RUN_FROM := 2.6 ## m/s; at or below this the gait is a pure walk
const RUN_AT := 5.0   ## m/s; at or above this it is a pure run (the server moves at 6)
const CONTACT_WALK := 0.62 ## s a foot would like to stay planted per step at a walk
const CONTACT_RUN := 0.2   ## ... and at a run
const MIN_STANCE := 0.2 ## share of the cycle a foot is down, at least (a fast run)
const MAX_STANCE := 0.65 ## ... and at most (a stroll)
const LIFT_WALK := 0.1  ## m the swinging ankle clears the ground
const LIFT_RUN := 0.34
const DROP_WALK := 0.07 ## m the hips sit lower than standing, so the knees stay soft
const DROP_RUN := 0.16
const BOB_WALK := 0.022 ## m of rise and fall per step
const BOB_RUN := 0.03
const LEAN_WALK := 0.05 ## rad the hips and spine pitch forward
const LEAN_RUN := 0.17
const ARM_WALK := 0.42 ## rad each arm swings either way
const ARM_RUN := 0.75
const ELBOW_WALK := -0.32 ## rad of elbow bend
const ELBOW_RUN := -1.45


static func side(s: String) -> float:
	return 1.0 if s == "Left" else -1.0


static func rest() -> Dictionary:
	return {"root_pos": Vector3.ZERO}


## Steps (full left+right cycles) per second at `speed` m/s: about 0.85 at a stroll, 1.35 at
## the server's 6 m/s run, a little quicker beyond it.
static func cadence(speed: float) -> float:
	return clampf(0.75 + 0.125 * speed, 0.75, 1.7)


## How much of the gait is a run (0..1) at `speed`.
static func run_amount(speed: float) -> float:
	return smoothstep(RUN_FROM, RUN_AT, speed)


## Thigh and shin rotation.x (hanging-bone convention) that put the ankle at `ankle`, both
## (z, y) in the avatar's space, from a hip joint at `hip`. The knee bends forward. A target
## out of reach straightens the leg towards it. Pure.
static func leg_ik(hip: Vector2, ankle: Vector2) -> Vector2:
	var d := ankle - hip
	var dist := clampf(d.length(), 0.05, REACH)
	var phi := atan2(d.x, -d.y) # angle of the target from straight down, forward positive
	var alpha := acos(clampf((L1 * L1 + dist * dist - L2 * L2) / (2.0 * L1 * dist), -1.0, 1.0))
	var beta := acos(clampf((L1 * L1 + L2 * L2 - dist * dist) / (2.0 * L1 * L2), -1.0, 1.0))
	return Vector2(-(phi + alpha), PI - beta)


## Where the knee-to-ankle chain from `leg_ik` actually puts the ankle (for tests).
static func leg_fk(hip: Vector2, thigh: float, shin: float) -> Vector2:
	var knee := hip + Vector2(-sin(thigh), -cos(thigh)) * L1
	return knee + Vector2(-sin(thigh + shin), -cos(thigh + shin)) * L2


## Solve both legs onto ground targets and write them into `pose`. `feet` maps "Left"/"Right"
## to the ankle target (z, y) in the avatar's space; `toe` maps them to the foot's pitch
## against the ground (+ toe down). The hip joints follow the pose's root_pos and hips pitch.
static func plant_legs(pose: Dictionary, feet: Dictionary, toe: Dictionary = {}) -> void:
	var root: Vector3 = pose.get("root_pos", Vector3.ZERO)
	var hips: Vector3 = pose.get("Hips", Vector3.ZERO)
	var hip := Vector2(root.z, HIP + root.y)
	for s in SIDES:
		var target: Vector2 = feet.get(s, Vector2(0.0, ANKLE))
		var a := leg_ik(hip, target)
		var thigh := a.x - hips.x
		pose[s + "UpperLeg"] = Vector3(thigh, 0.0, side(s) * 0.02)
		pose[s + "LowerLeg"] = Vector3(a.y, 0.0, 0.0)
		pose[s + "Foot"] = Vector3(-(a.x + a.y) + float(toe.get(s, 0.0)), 0.0, 0.0)


## Standing legs: both feet planted at z `left_z` / `right_z` with the hips `crouch` m lower.
static func stand_legs(pose: Dictionary, crouch: float, left_z: float = 0.02, right_z: float = -0.02) -> void:
	var root: Vector3 = pose.get("root_pos", Vector3.ZERO)
	root.y -= crouch
	pose.root_pos = root
	plant_legs(pose, {"Left": Vector2(left_z, ANKLE), "Right": Vector2(right_z, ANKLE)})


## One leg's ankle target and toe pitch at gait phase `u` (0..1, 0 = the foot strikes the
## ground) with stance share `stance`, half stride `a`, swing lift `lift`. Pure.
static func foot_path(u: float, stance: float, a: float, lift: float, run: float) -> Dictionary:
	if u < stance:
		var k := u / stance
		return {"pos": Vector2(a * (1.0 - 2.0 * k), ANKLE), "toe": 0.0, "planted": true}
	var k := (u - stance) / (1.0 - stance)
	var z := -a + 2.0 * a * (1.0 - cos(PI * k)) * 0.5
	# A run kicks the heel up early in the swing; a walk just clears the turf.
	var arc := sin(PI * pow(k, lerpf(1.0, 0.65, run)))
	var toe := lerpf(0.45, -0.25, smoothstep(0.0, 0.85, k)) * minf(lift / LIFT_WALK, 1.0) * 0.8
	return {"pos": Vector2(z, ANKLE + lift * arc), "toe": toe, "planted": false}


## The walk-to-run gait at stride phase `phase` (0..1, the left foot strikes at 0) and
## `speed` m/s. At 0 m/s it is exactly the standing pose, so it can stay blended in.
static func gait(phase: float, speed: float) -> Dictionary:
	var run := run_amount(speed)
	var go := clampf(speed / 1.2, 0.0, 1.0) # how much of a stride there is at all
	var f := cadence(speed)
	var contact := lerpf(CONTACT_WALK, CONTACT_RUN, run)
	var drop := lerpf(DROP_WALK, DROP_RUN, run) * go
	var bob_amp := lerpf(BOB_WALK, -BOB_RUN, run) * go
	# The planted foot travels from +a to -a. A leg can only reach so far from hips this high,
	# so the stride is cut to fit and the foot stays down for exactly as long as the body takes
	# to pass over that much ground: no sliding (only past MIN_STANCE, in a flat-out run).
	var h := HIP - drop - absf(bob_amp) - ANKLE
	var a_max := sqrt(maxf(REACH * REACH - h * h, 0.0)) * 0.97
	var a := minf(speed * contact * 0.5, a_max)
	var stance := clampf(2.0 * a / speed * f, MIN_STANCE, MAX_STANCE) if speed > 0.01 else 0.5
	var lift := lerpf(LIFT_WALK, LIFT_RUN, run) * go
	var p := rest()
	var uL := fposmod(phase, 1.0)
	var uR := fposmod(phase + 0.5, 1.0)
	# Bob: a walk vaults over the planted leg (highest mid-stance); a run compresses into it.
	var mid := fposmod(uL - stance * 0.5, 0.5) * 2.0 # 0 at either foot's mid-stance
	var bob := cos(TAU * mid) * bob_amp
	p.root_pos = Vector3(0.0, -drop + bob, 0.0)
	var lean := lerpf(LEAN_WALK, LEAN_RUN, run) * go
	var fl := foot_path(uL, stance, a, lift, run)
	var fr := foot_path(uR, stance, a, lift, run)
	var swing_l: float = fl.pos.x / maxf(a, 0.001) * go # +1 left foot forward .. -1 back
	p["Hips"] = Vector3(lean * 0.6, -0.12 * swing_l * go, 0.035 * (1.0 if not fl.planted else -1.0) * go * (1.0 - run))
	p["Spine"] = Vector3(lean * 0.4, 0.1 * swing_l * go, 0.0)
	p["Chest"] = Vector3(lean * 0.25, 0.1 * swing_l * go, 0.0)
	p["Neck"] = Vector3(-lean * 0.6, -0.05 * swing_l * go, 0.0)
	p["Head"] = Vector3(-lean * 0.35, 0.0, 0.0)
	var arm := lerpf(ARM_WALK, ARM_RUN, run) * go
	var elbow := lerpf(-0.12, lerpf(ELBOW_WALK, ELBOW_RUN, run), go)
	for s in SIDES:
		var fwd := swing_l if s == "Left" else -swing_l
		# The arm swings against its own leg: left foot forward, left arm back.
		p[s + "UpperArm"] = Vector3(arm * fwd - 0.05 * run, 0.0, side(s) * lerpf(0.0, 0.07, run))
		p[s + "LowerArm"] = Vector3(elbow - 0.18 * maxf(-fwd, 0.0) * go, 0.0, 0.0)
		p[s + "Hand"] = Vector3(-0.1, 0.0, 0.0)
	plant_legs(p, {"Left": fl.pos, "Right": fr.pos}, {"Left": fl.toe, "Right": fr.toe})
	return p


## Standing still, at ease: slow breathing, the weight on one leg with the hips and shoulders
## tilted against each other, soft elbows, the head turned a little, and every eight seconds or so
## the weight shifts to the other leg (`idle_weight`). Never a soldier at attention.
static func idle(t: float, winded := 0.0, cold := 0.0, warm := 0.0) -> Dictionary:
	var p := rest()
	var breath := sin(t * 1.9) * (1.0 - 0.6 * winded)
	var w := idle_weight(t) # +1: the weight on the right leg, -1: on the left
	var roll := -IDLE_HIP_ROLL * w # the loaded hip rides up, the free one drops
	p.root_pos = Vector3(-0.03 * w, 0.004 * breath - 0.01, 0.0)
	p["Hips"] = Vector3(0.0, 0.06 * w + 0.02 * sin(t * 0.37), roll)
	# the shoulders tilt against the hips, and the head turns a little towards the free side
	p["Spine"] = Vector3(0.02 + 0.01 * breath, -0.025 * w, -roll * 0.55)
	p["Chest"] = Vector3(0.015 * breath, -0.03 * w, -roll * 0.45)
	p["Neck"] = Vector3(-0.01 * breath, 0.06 * sin(t * 0.23) + 0.05 * w, 0.0)
	p["Head"] = Vector3(0.03 + 0.02 * sin(t * 0.31), 0.04 * sin(t * 0.17) + 0.06 * w, 0.04 * w)
	var feet := {}
	var toe := {}
	for s in SIDES:
		var sg := side(s)
		var free := (1.0 + w * sg) * 0.5 # 1 on the unloaded side
		p[s + "UpperArm"] = Vector3(-0.08 - 0.05 * free + 0.02 * breath, 0.0, sg * (0.05 + 0.015 * breath + 0.05 * winded))
		p[s + "LowerArm"] = Vector3(-(0.26 + 0.12 * free), 0.1 * sg, 0.0)
		p[s + "Hand"] = Vector3(-0.18, -0.25 * sg, 0.1 * sg)
		feet[s] = Vector2(-0.02 + 0.07 * free, ANKLE) # the free foot rests a little forward, knee soft
		toe[s] = 0.1 * free
	plant_legs(p, feet, toe)
	for s in SIDES:
		var sg := side(s)
		var ul: Vector3 = p[s + "UpperLeg"]
		p[s + "UpperLeg"] = Vector3(ul.x, 0.05 * sg, sg * 0.05 - roll) # feet a little apart, legs plumb
		var ft: Vector3 = p[s + "Foot"]
		p[s + "Foot"] = Vector3(ft.x, 0.1 * sg, -sg * 0.05 + roll)
	if winded > 0.0:
		_winded(p, t, winded)
	if cold > 0.0:
		_cold(p, t, cold * (1.0 - smoothstep(0.2, 0.7, winded))) # a hard-blown body is warm enough
	if warm > 0.0:
		_warm(p, t, warm * (1.0 - smoothstep(0.2, 0.7, winded)))
	_fidget(p, t, (1.0 - smoothstep(0.0, 0.3, winded)) * (1.0 - smoothstep(0.0, 0.4, cold)) * (1.0 - warm))
	return p


## Standing at a fire (0..1, AvatarAnimator.warm): both hands held out to it, palms to the
## heat, the shoulders easing down; every WARM_RUB seconds or so the hands come together and
## rub, then go back out. `reach` (rad) lifts the arms further forward: sitting, over the knees.
const WARM_SIT_REACH := 0.45
const WARM_RUB := 6.5 ## seconds between rubs
const WARM_RUB_LEN := 1.6 ## seconds a rub lasts
const WARM_WRIST := -0.5 ## rad the wrists bend back, palms to the flames
static func _warm(p: Dictionary, t: float, w: float, reach := 0.0) -> void:
	var u := fposmod(t, WARM_RUB)
	var rub := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(WARM_RUB_LEN - 0.3, WARM_RUB_LEN, u)) if u < WARM_RUB_LEN else 0.0
	var scrub := sin(t * 14.0) * rub
	_add(p, "Spine", Vector3(0.05 * w, 0.0, 0.0)) # leaning in to it a little
	_add(p, "Head", Vector3(0.08 * w, 0.0, 0.0)) # looking down into the flames
	for s in SIDES:
		var sg := side(s)
		var ua: Vector3 = p[s + "UpperArm"]
		var la: Vector3 = p[s + "LowerArm"]
		var hd: Vector3 = p[s + "Hand"]
		var out := Vector3(-0.6 - reach, -sg * 0.3, sg * 0.06) # forward and a little apart
		var together := Vector3(-0.62 - reach, -sg * 0.55, -sg * 0.02) # turned in, hands meeting
		p[s + "UpperArm"] = ua.lerp(out.lerp(together, rub) + Vector3(sg * 0.04 * scrub, 0.0, 0.0), w)
		# elbows bent, forearms up in front of the chest
		p[s + "LowerArm"] = la.lerp(Vector3(-1.2 + 0.25 * rub, 0.0, 0.0), w)
		p[s + "Hand"] = hd.lerp(Vector3(WARM_WRIST * (1.0 - rub), 0.0, 0.0), w) # wrists back, palms to the flames


## Cold (0..1): soaked through on a night out (AvatarAnimator.cold), a traveller standing about
## hugs themselves: shoulders up, arms crossed over the chest, head down, and a shiver runs
## through the upper body in bursts. Two fast waves beat against each other, so the shiver
## comes and goes and never ticks like a clock.
const SHIVER := 0.022 ## rad of shiver at full cold
static func _cold(p: Dictionary, t: float, c: float) -> void:
	var burst := clampf(0.5 + 0.8 * sin(t * 0.9) * sin(t * 1.7 + 1.0), 0.0, 1.0)
	var sh := (sin(t * 41.0) * 0.6 + sin(t * 57.0) * 0.4) * SHIVER * burst * c
	_add(p, "Spine", Vector3(0.08 * c + sh * 0.5, 0.0, sh * 0.4))
	_add(p, "Chest", Vector3(0.05 * c, sh, 0.0))
	_add(p, "Neck", Vector3(0.06 * c, 0.0, 0.0))
	_add(p, "Head", Vector3(0.1 * c, 0.0, sh * 0.5))
	for s in SIDES:
		var sg := side(s)
		# arms across the chest: upper arm forward and in, the forearm folded over, hands tucked
		var ua: Vector3 = p[s + "UpperArm"]
		var la: Vector3 = p[s + "LowerArm"]
		var hd: Vector3 = p[s + "Hand"]
		# the upper arm hangs close and turns in, so the bent forearm lies across the chest
		p[s + "UpperArm"] = ua.lerp(Vector3(-0.35, -sg * (0.95 if s == "Left" else 0.85), sg * 0.1), c) + Vector3(sh, 0.0, sg * 0.04 * c) # shoulders up
		p[s + "LowerArm"] = la.lerp(Vector3(-1.75 if s == "Left" else -1.65, 0.0, 0.0), c)
		p[s + "Hand"] = hd.lerp(Vector3(0.15, 0.0, 0.0), c)


## Badly hurt (0..1, AvatarAnimator.wounded): the traveller hunches over the wound and
## holds their right side with the right hand, and on the move favours the right leg, dipping
## and leaning away from it each time it takes the weight. Laid over the move pose (walk,
## run or standing), so an action (a swing, a block) still takes the arms back.
const WOUND_HUNCH := 0.22 ## rad the back curls over the wound, at most
const WOUND_DIP := 0.035 ## m the body drops as the hurt leg takes the weight
const WOUND_LEAN := 0.07 ## rad the shoulders lean off the hurt leg as it does
static func wounded(p: Dictionary, phase: float, speed: float, w: float) -> void:
	if w <= 0.0:
		return
	var go := clampf(speed / 1.2, 0.0, 1.0)
	var run := run_amount(speed)
	# the right foot strikes at phase 0.5: its weight-bearing peaks just after
	var bear := maxf(-cos(TAU * (phase - 0.08)), 0.0) * go * w
	var rp: Vector3 = p.get("root_pos", Vector3.ZERO)
	p.root_pos = rp + Vector3(0.0, -WOUND_DIP * bear, 0.0)
	_add(p, "Spine", Vector3(WOUND_HUNCH * w, 0.0, -WOUND_LEAN * bear))
	_add(p, "Chest", Vector3(0.05 * w, -0.08 * w, -WOUND_LEAN * 0.5 * bear))
	_add(p, "Neck", Vector3(-0.1 * w, 0.0, WOUND_LEAN * 0.6 * bear)) # the eyes stay up and level
	_add(p, "Head", Vector3(0.04 * w, 0.0, 0.0))
	# the right hand on the right side, under the ribs: held tight walking, looser running
	var h := w * (1.0 - 0.5 * run)
	var ua: Vector3 = p.RightUpperArm
	var la: Vector3 = p.RightLowerArm
	var hd: Vector3 = p.RightHand
	p.RightUpperArm = ua.lerp(Vector3(0.35, 0.32, -0.2), h)
	p.RightLowerArm = la.lerp(Vector3(-1.85, 0.0, 0.0), h)
	p.RightHand = hd.lerp(Vector3(0.0, 0.0, 0.5), h)
	# the free arm swings short and held out a little, for balance
	var lu: Vector3 = p.LeftUpperArm
	p.LeftUpperArm = Vector3(lu.x * (1.0 - 0.4 * w), lu.y, lu.z + 0.08 * w)


## In water (`depth` m over the ground the feet are on, AvatarAnimator.wade): from the knees up
## the arms lift out to the sides with the hands held up off the surface, and on the move the
## body leans in and twists harder into each stride, shoving through it. Waist-deep the arms go
## higher still. Laid over the move pose, so a swing or a block still takes the arms.
const WADE_FROM := 0.25 ## m: ankle-deep is just wet feet
const WADE_FULL := 0.7 ## m: thigh-deep, the full wade
const WADE_DEEP := 1.05 ## m: waist-deep, arms up high
static func wade(p: Dictionary, speed: float, depth: float) -> void:
	var k := smoothstep(WADE_FROM, WADE_FULL, depth)
	if k <= 0.0:
		return
	var deep := smoothstep(WADE_FULL, WADE_DEEP, depth)
	var go := clampf(speed / 1.2, 0.0, 1.0)
	var hips: Vector3 = p.get("Hips", Vector3.ZERO)
	p["Hips"] = Vector3(hips.x, hips.y * (1.0 + 0.8 * k), hips.z)
	var chest: Vector3 = p.get("Chest", Vector3.ZERO)
	p["Chest"] = Vector3(chest.x, chest.y - hips.y * 0.5 * k, chest.z)
	_add(p, "Spine", Vector3(0.1 * k * go, 0.0, 0.0))
	for s in SIDES:
		var sg := side(s)
		var ua: Vector3 = p[s + "UpperArm"]
		# out to the side, swinging less: the water holds the arm back
		p[s + "UpperArm"] = Vector3(ua.x * (1.0 - 0.6 * k), ua.y, ua.z + sg * (0.3 * k + 0.35 * deep))
		var la: Vector3 = p[s + "LowerArm"]
		p[s + "LowerArm"] = la.lerp(Vector3(-0.65 - 0.3 * deep, 0.0, 0.0), k)
		var hd: Vector3 = p[s + "Hand"]
		p[s + "Hand"] = hd.lerp(Vector3(-0.15, 0.0, 0.0), k) # palms down, skimming


## Crouched (0..1, AvatarAnimator.crouch; Crouch, protocol v28): the hips drop CROUCH_DROP and
## sit back a little, the pelvis tips forward and the back curls over the knees, the head comes
## up to keep the eyes on what you are creeping up on, and the arms come in and forward, bent,
## ready. The feet stay exactly where the pose had them (planted or mid-stride): the legs are
## solved again from the lower hips (leg_ik), so a planted foot never slides and the stride
## still reads. `upper` (0..1) is how much of the back, head and arms the crouch takes: an
## action (a swing, a block) owns them, so the client passes 1 - its weight.
const CROUCH_DROP := 0.2 ## m the hips sink at the full crouch (0.92 to 0.72: knees well bent)
## A creep takes short quick steps: the stride is CROUCH_CADENCE times shorter and the animator
## steps CROUCH_CADENCE times quicker, so a planted foot still moves back exactly as fast as the
## body goes on (no slide), and the trailing knee never drops to the turf.
const CROUCH_CADENCE := 1.6
const CROUCH_HEEL := 1.0 ## m the heel rises per m a foot is behind the hips
const CROUCH_TOE := 2.2 ## rad the foot points down per m behind (on its toes)
const CROUCH_BACK := 0.04 ## m the hips sit back over the heels
const CROUCH_PELVIS := 0.32 ## rad the pelvis tips forward
const CROUCH_SPINE := 0.26
const CROUCH_CHEST := 0.1
static func crouch(p: Dictionary, k: float, upper: float = 1.0) -> void:
	k = clampf(k, 0.0, 1.0)
	if k <= 0.0:
		return
	var root: Vector3 = p.get("root_pos", Vector3.ZERO)
	var hips: Vector3 = p.get("Hips", Vector3.ZERO)
	var hip := Vector2(root.z, HIP + root.y)
	# Where each ankle is now, and the foot's pitch against the ground, as plant_legs set them.
	var ankles := {}
	var toes := {}
	for s in SIDES:
		var thigh := float((p.get(s + "UpperLeg", Vector3.ZERO) as Vector3).x) + hips.x
		var shin := float((p.get(s + "LowerLeg", Vector3.ZERO) as Vector3).x)
		var at := leg_fk(hip, thigh, shin)
		at.x = root.z + (at.x - root.z) / lerpf(1.0, CROUCH_CADENCE, k) # the short stride
		# A foot behind the hips pushes off the ball of the foot, heel up, so the trailing
		# knee stays off the turf.
		var behind := maxf(root.z - at.x, 0.0) * k
		at.y += behind * CROUCH_HEEL
		ankles[s] = at
		toes[s] = float((p.get(s + "Foot", Vector3.ZERO) as Vector3).x) + thigh + shin + behind * CROUCH_TOE
	root += Vector3(0.0, -CROUCH_DROP * k, -CROUCH_BACK * k)
	p.root_pos = root
	hips.x += CROUCH_PELVIS * k
	p["Hips"] = hips
	var low := Vector2(root.z, HIP + root.y)
	for s in SIDES:
		var a := leg_ik(low, ankles[s])
		var ul: Vector3 = p.get(s + "UpperLeg", Vector3.ZERO)
		p[s + "UpperLeg"] = Vector3(a.x - hips.x, ul.y, ul.z + side(s) * 0.05 * k) # knees out a touch
		p[s + "LowerLeg"] = Vector3(a.y, 0.0, 0.0)
		p[s + "Foot"] = Vector3(-(a.x + a.y) + float(toes[s]), 0.0, 0.0)
	# The pelvis's tip is taken back above it in the action's share, so a swing stays upright.
	var u := k * clampf(upper, 0.0, 1.0)
	var keep := CROUCH_PELVIS * k * (1.0 - clampf(upper, 0.0, 1.0))
	_add(p, "Spine", Vector3(CROUCH_SPINE * u - keep, 0.0, 0.0))
	_add(p, "Chest", Vector3(CROUCH_CHEST * u, 0.0, 0.0))
	_add(p, "Neck", Vector3(-0.22 * u, 0.0, 0.0)) # the eyes stay up and ahead
	_add(p, "Head", Vector3(-0.2 * u, 0.0, 0.0))
	for s in SIDES:
		var sg := side(s)
		var ua: Vector3 = p.get(s + "UpperArm", Vector3.ZERO)
		p[s + "UpperArm"] = Vector3(ua.x * (1.0 - 0.5 * u) - 0.3 * u, ua.y, ua.z + sg * 0.12 * u) # in front, swinging short
		_add(p, s + "LowerArm", Vector3(-0.55 * u, 0.0, 0.0))


## The head dipped `m` metres under a low beam (LowDoor, AvatarAnimator.duck): the knees give a
## little, the back rolls forward and the chin goes down, on top of whatever the body is doing.
## The feet stay where the pose had them, so the stride goes on under you.
const DUCK_DEEPEST := 0.3 ## m the full duck takes off the top of the head
const DUCK_DROP := 0.12 ## m of it from the hips
static func duck(p: Dictionary, m: float) -> void:
	var k := clampf(m / DUCK_DEEPEST, 0.0, 1.0)
	if k <= 0.0:
		return
	var root: Vector3 = p.get("root_pos", Vector3.ZERO)
	var tip := float((p.get("Hips", Vector3.ZERO) as Vector3).x)
	var hip := Vector2(root.z, HIP + root.y)
	var low := hip - Vector2(0.0, DUCK_DROP * k)
	for s in SIDES:
		var ul: Vector3 = p.get(s + "UpperLeg", Vector3.ZERO)
		var ll: Vector3 = p.get(s + "LowerLeg", Vector3.ZERO)
		var a := leg_ik(low, leg_fk(hip, ul.x + tip, ll.x))
		p[s + "UpperLeg"] = Vector3(a.x - tip, ul.y, ul.z)
		p[s + "LowerLeg"] = Vector3(a.y, ll.y, ll.z)
		_add(p, s + "Foot", Vector3(ul.x + tip + ll.x - a.x - a.y, 0.0, 0.0)) # the sole stays as it was
	p.root_pos = root - Vector3(0.0, DUCK_DROP * k, 0.0)
	# The bend's drop grows with its square, so the angles follow the root: half the duck is half the drop.
	var bend := sqrt(k)
	_add(p, "Spine", Vector3(0.42 * bend, 0.0, 0.0))
	_add(p, "Chest", Vector3(0.34 * bend, 0.0, 0.0))
	_add(p, "Neck", Vector3(0.3 * bend, 0.0, 0.0))
	_add(p, "Head", Vector3(-0.15 * bend, 0.0, 0.0)) # the eyes on the ground ahead, not your boots
	for s in SIDES:
		_add(p, s + "UpperArm", Vector3(-0.5 * bend, 0.0, 0.0)) # the arms hang, not swept back with the chest


## Out of the water (`s` seconds since the body came up out of a deep wade): the arms come
## up a little and the forearms flick the water off the hands, the wrists snapping, three or
## four quick shakes over SHAKE, the head down to look at them. Laid over the move pose, so a
## swing or a block still takes the arms.
const SHAKE := 0.9
const SHAKE_RATE := 24.0 ## rad/s: about four flicks a second
static func shake_off(p: Dictionary, s: float) -> void:
	if s < 0.0 or s >= SHAKE:
		return
	var k := smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.6, SHAKE, s))
	var f := sin(s * SHAKE_RATE)
	for sd in SIDES:
		var sg := side(sd)
		_add(p, sd + "UpperArm", Vector3(-0.3 * k, 0.0, sg * 0.22 * k))
		_add(p, sd + "LowerArm", Vector3((-0.55 - 0.3 * f) * k, 0.0, 0.0))
		_add(p, sd + "Hand", Vector3(0.6 * f * k, 0.0, 0.0)) # the wrists snap the water off
	_add(p, "Chest", Vector3(0.05 * k, 0.0, 0.0))
	_add(p, "Head", Vector3(0.18 * k, 0.0, 0.0)) # looking down at them


## Out of breath (0..1): after a long run or a fight a traveller stands hunched a little, arms
## loose and away from the body, the chest heaving fast and the head bobbing with it, until it
## eases off (AvatarAnimator.winded). A second, faster breath over the slow one, so the change
## never jumps the pose. The fidgets fade out while winded.
const WINDED_RATE := 4.8 ## rad/s: about 46 breaths a minute, hard
static func _winded(p: Dictionary, t: float, w: float) -> void:
	var hb := sin(t * WINDED_RATE)
	var heave := maxf(hb, 0.0) # the gasp in is sharp, the breath out slower
	_add(p, "Spine", Vector3(0.17 * w + 0.03 * heave * w, 0.0, 0.0))
	_add(p, "Chest", Vector3(0.11 * w - 0.06 * heave * w, 0.0, 0.0))
	_add(p, "Neck", Vector3(-0.12 * w + 0.04 * heave * w, 0.0, 0.0))
	_add(p, "Head", Vector3(-0.02 * w - 0.05 * hb * w, 0.0, 0.0))
	for s in SIDES:
		var sg := side(s)
		_add(p, s + "UpperArm", Vector3(-0.1 * w, 0.0, sg * (0.04 + 0.04 * heave) * w)) # the shoulders rise with each gasp
		_add(p, s + "LowerArm", Vector3(0.1 * w, 0.0, 0.0)) # the arms hang loose


## Walking it off: out of breath on the move at a walk (not a run: that's still running on
## nerve), the same hunch and heaving chest as standing winded, a little less, and the arms
## swinging shorter and looser. Nothing when still (the idle has its own) or running.
static func winded_walk(p: Dictionary, t: float, speed: float, w: float) -> void:
	var walk := clampf(speed / 0.8, 0.0, 1.0) * (1.0 - run_amount(speed))
	var k := w * walk
	if k <= 0.0:
		return
	_winded(p, t, k)
	_add(p, "Spine", Vector3(0.1 * k, 0.0, 0.0)) # bent further over on the move
	_add(p, "Head", Vector3(0.1 * k, 0.0, 0.0)) # the head hangs a little
	for s in SIDES:
		var ua: Vector3 = p[s + "UpperArm"]
		p[s + "UpperArm"] = Vector3(ua.x * (1.0 - 0.35 * k), ua.y, ua.z)


## Now and then a traveller standing about does something small with the upper body: glances
## back over a shoulder, rolls the shoulders loose, or stretches the neck. One every
## FIDGET_PERIOD seconds, at a varying moment, eased in and out over FIDGET seconds, so a
## crowd round a fire never moves as one and nobody stands frozen.
const FIDGET_PERIOD := 13.0
const FIDGET := 1.8
const FIDGETS := 3
static func fidget_at(t: float) -> Array:
	var n := floorf(t / FIDGET_PERIOD)
	var r := sin(n * 78.233 + 1.7) * 43758.5453
	r -= floorf(r)
	var start := n * FIDGET_PERIOD + 3.0 + r * (FIDGET_PERIOD - FIDGET - 4.0)
	var u := (t - start) / FIDGET
	if n < 1.0 or u < 0.0 or u > 1.0:
		return [-1, 0.0, 0.0] # none in the first period: a fresh idle settles first
	var env := smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.7, 1.0, u))
	return [int(floorf(r * 97.0)) % FIDGETS, env, u]


static func _fidget(p: Dictionary, t: float, k := 1.0) -> void:
	var f := fidget_at(t)
	var e: float = f[1] * k
	if int(f[0]) < 0 or e <= 0.0:
		return
	var u: float = f[2]
	match int(f[0]):
		0: # a glance back over one shoulder (which one alternates)
			var sg := 1.0 if int(floorf(t / FIDGET_PERIOD)) % 2 == 0 else -1.0
			_add(p, "Chest", Vector3(0.0, 0.14 * sg, 0.0) * e)
			_add(p, "Neck", Vector3(-0.02, 0.32 * sg, 0.0) * e)
			_add(p, "Head", Vector3(-0.04, 0.42 * sg, 0.02 * sg) * e)
		1: # the shoulders rolled loose: up, back and down
			var roll := sin(u * TAU) * e
			var lift := sin(u * PI) * e
			_add(p, "Chest", Vector3(-0.06 * roll, 0.0, 0.0))
			_add(p, "Neck", Vector3(0.05 * roll, 0.0, 0.0))
			for s in SIDES:
				_add(p, s + "UpperArm", Vector3(0.1 * roll, 0.0, side(s) * 0.06 * lift))
		2: # the neck stretched: the head tipped to one shoulder, then the other
			var sway := sin(u * TAU) * e
			_add(p, "Neck", Vector3(0.04 * e, 0.0, 0.2 * sway))
			_add(p, "Head", Vector3(0.06 * e, 0.0, 0.14 * sway))
			_add(p, "Chest", Vector3(0.0, 0.0, -0.03 * sway))


static func _add(p: Dictionary, k: String, v: Vector3) -> void:
	p[k] = (p.get(k, Vector3.ZERO) as Vector3) + v


## Which leg an idle traveller stands on at `t`: holds one side for several seconds, then shifts
## its weight across in about a second and a half. 0 at t = 0, so the idle starts square.
static func idle_weight(t: float) -> float:
	var u := sin(t * TAU / IDLE_SHIFT_PERIOD)
	return clampf(u * 2.2, -1.0, 1.0) * (1.0 - 0.15 * (1.0 - absf(u)))


## --- keyframe timelines ---

## The pose at `t` along `keys`, an Array of [time, pose, ease?]: between two keys the pose
## eases with the later key's curve ("smooth" by default; "in" accelerates into the key,
## "out" bursts out of the earlier one). Before the first key it is the first; after the last,
## the last.
static func timeline(keys: Array, t: float) -> Dictionary:
	if t <= float(keys[0][0]):
		return keys[0][1].duplicate()
	for i in range(1, keys.size()):
		var t1 := float(keys[i][0])
		if t <= t1:
			var t0 := float(keys[i - 1][0])
			var k := (t - t0) / maxf(t1 - t0, 0.0001)
			var e: String = keys[i][2] if keys[i].size() > 2 else "smooth"
			return blend(keys[i - 1][1], keys[i][1], ease_k(k, e))
	return keys[keys.size() - 1][1].duplicate()


static func ease_k(k: float, curve: String) -> float:
	match curve:
		"in":
			return k * k
		"out":
			return 1.0 - (1.0 - k) * (1.0 - k)
		"linear":
			return k
		"snap": # a blow: almost all of the travel in the first third
			return 1.0 - pow(1.0 - k, 3.0)
	return smoothstep(0.0, 1.0, k)


## `a` blended towards `b` by `w` (0..1): every bone, root_pos, and the float or Vector2
## extras actions carry (crouch, feet). Anything missing from one side counts as rest. If
## `only` is given, only those keys move and everything else keeps a's values (an upper-body
## layer over walking legs).
static func blend(a: Dictionary, b: Dictionary, w: float, only: Array = []) -> Dictionary:
	var out := a.duplicate()
	var keys: Array = only if not only.is_empty() else _union(a, b)
	for k in keys:
		var va = a.get(k)
		var vb = b.get(k)
		if va == null and vb == null:
			continue
		if va == null:
			va = _zero_like(vb)
		if vb == null:
			vb = _zero_like(va)
		if va is Vector3 and vb is Vector3:
			out[k] = (va as Vector3).lerp(vb, w)
		elif va is Vector2 and vb is Vector2:
			out[k] = (va as Vector2).lerp(vb, w)
		elif (va is float or va is int) and (vb is float or vb is int):
			out[k] = lerpf(float(va), float(vb), w)
	return out


static func _zero_like(v: Variant) -> Variant:
	if v is Vector3:
		return Vector3.ZERO
	if v is Vector2:
		return Vector2.ZERO
	return 0.0


static func _union(a: Dictionary, b: Dictionary) -> Array:
	var keys := a.keys()
	for k in b:
		if not k in a:
			keys.append(k)
	return keys


## A pose from a compact table: {bone: Vector3} plus "root": Vector3, with "arms"/"legs"
## entries {upper, lower, abduct} applied to both sides mirrored. Feet are set flat to the
## ground when "flat" is true (the knees and hips decide where they are).
static func make(spec: Dictionary) -> Dictionary:
	var p := rest()
	p.root_pos = spec.get("root", Vector3.ZERO)
	for k in spec:
		if spec[k] is Vector3 and k != "root":
			p[k] = spec[k]
	for s in SIDES:
		var arm: Dictionary = spec.get("arm" + s, spec.get("arms", {}))
		if not arm.is_empty():
			p[s + "UpperArm"] = Vector3(float(arm.get("x", 0.0)), float(arm.get("y", 0.0)) * side(s), float(arm.get("z", 0.0)) * side(s))
			p[s + "LowerArm"] = Vector3(float(arm.get("elbow", 0.0)), 0.0, 0.0)
			p[s + "Hand"] = Vector3(float(arm.get("hand", 0.0)), 0.0, 0.0)
		var leg: Dictionary = spec.get("leg" + s, spec.get("legs", {}))
		if not leg.is_empty():
			var thigh := float(leg.get("x", 0.0))
			var knee := float(leg.get("knee", 0.0))
			p[s + "UpperLeg"] = Vector3(thigh, 0.0, float(leg.get("z", 0.0)) * side(s))
			p[s + "LowerLeg"] = Vector3(knee, 0.0, 0.0)
			var hips: Vector3 = p.get("Hips", Vector3.ZERO)
			var foot := float(leg.get("foot", 0.0))
			if leg.get("flat", false):
				foot += -(hips.x + thigh + knee)
			p[s + "Foot"] = Vector3(foot, 0.0, 0.0)
	return p


## --- upper-body actions: gathering, crafting, swings ---
## These own AvatarSkeleton.UPPER. Each also returns "crouch" (m the hips sink) and
## "feet" (Vector2: left and right foot z) for when the legs are standing still; while
## walking the legs keep their gait.

## The gather loop for `style` ("chop", "mine", "collect") at stroke phase `p` (0..1).
## Chop and mine wind up slow over the right shoulder and bite down fast; mine is heavier,
## lower and leans deeper. Collect works low with both hands, scooping and lifting.
static func gather(style: String, p: float) -> Dictionary:
	if style == "collect":
		var dip := 0.5 - 0.5 * cos(TAU * p) # 0 up, 1 down in the sap
		var out := make({
			"Spine": Vector3(0.25 + 0.1 * dip, 0.0, 0.0),
			"Chest": Vector3(0.2 + 0.12 * dip, 0.0, 0.0),
			"Neck": Vector3(0.1, 0.0, 0.0),
			"Head": Vector3(0.12 + 0.05 * dip, 0.0, 0.0),
			"arms": {"x": lerpf(-1.05, -0.62, dip), "z": -0.12, "elbow": lerpf(-0.75, -0.35, dip), "hand": -0.3},
		})
		out.crouch = 0.2 + 0.08 * dip
		out.feet = Vector2(0.14, -0.12)
		return out
	var s := GatherSwing.stroke(style, p)
	var heavy := 1.0 if style == "mine" else 0.0
	var top: float = inverse_lerp(-0.55, -2.85, s.arm) if heavy > 0.0 else inverse_lerp(-0.75, -2.7, s.arm)
	top = clampf(top, 0.0, 1.0) # 1 at the top of the wind-up, 0 at the bite
	var bite := 1.0 - top
	var out := make({
		# Wound up over the right shoulder (chest turned right), driving down across to centre.
		"Spine": Vector3(lerpf(-0.08, 0.18 + 0.1 * heavy, bite), lerpf(-0.22, 0.06, bite), 0.0),
		"Chest": Vector3(lerpf(-0.1, 0.2 + 0.1 * heavy, bite), lerpf(-0.18, 0.05, bite), 0.0),
		"Neck": Vector3(lerpf(-0.05, 0.08, bite), lerpf(0.25, -0.05, bite), 0.0),
		"Head": Vector3(lerpf(-0.05, 0.15, bite), lerpf(0.1, 0.0, bite), 0.0),
		# Hands together on the haft: both arms swing in towards the middle.
		"armLeft": {"x": s.arm, "z": lerpf(-0.42, -0.3, bite), "elbow": lerpf(-1.05, -0.2, bite), "hand": lerpf(0.3, -0.2, bite)},
		"armRight": {"x": s.arm + 0.12 * top, "z": lerpf(-0.3, -0.22, bite), "elbow": lerpf(-0.85, -0.12, bite), "hand": lerpf(0.3, -0.2, bite)},
	})
	out.crouch = lerpf(0.03, 0.09 + 0.07 * heavy, bite)
	out.feet = Vector2(0.18, -0.14)
	return out


## Working at the bench for `t` seconds: the left hand steadies the piece, the right taps and
## shapes it in a beat about once a second, head down over the work.
static func craft(t: float) -> Dictionary:
	var beat := fposmod(t / 0.95, 1.0)
	var up := smoothstep(0.0, 0.7, beat) * (1.0 - smoothstep(0.72, 0.85, beat)) # slow lift, quick tap
	var out := make({
		"Spine": Vector3(0.18, 0.05, 0.0),
		"Chest": Vector3(0.14, 0.04, 0.0),
		"Neck": Vector3(0.12, -0.05, 0.0),
		"Head": Vector3(0.3, 0.0, 0.0),
		"armLeft": {"x": -0.75, "z": -0.2, "elbow": -1.0, "hand": -0.2},
		"armRight": {"x": lerpf(-0.7, -1.25, up), "z": -0.12, "elbow": lerpf(-0.9, -1.6, up), "hand": lerpf(-0.1, 0.35, up)},
	})
	out.crouch = 0.03 + 0.015 * (1.0 - up)
	out.feet = Vector2(0.08, -0.1)
	return out


## The fists-up guard every swing starts from and settles back to.
static func guard() -> Dictionary:
	var out := make({
		"Spine": Vector3(0.06, 0.08, 0.0),
		"Chest": Vector3(0.06, 0.06, 0.0),
		"Neck": Vector3(-0.05, -0.1, 0.0),
		"Head": Vector3(-0.04, -0.04, 0.0),
		"arms": {"x": -0.6, "z": 0.18, "elbow": -1.95, "hand": 0.0},
	})
	out.crouch = 0.06
	out.feet = Vector2(0.2, -0.15)
	return out


## The block (protocol v18, Guard): forearms up and across in front of the face, elbows in,
## chin tucked behind them, hips sunk and the lead foot forward, braced for a grab. `jolt`
## (1 the instant a blow lands on it, easing to 0) rocks the chest back and the forearms in.
static func block(jolt: float = 0.0, shove: float = 0.0) -> Dictionary:
	var j := clampf(jolt, 0.0, 1.0)
	# a parry's shove: the crossed forearms thrown out from the face, the chest
	# driving in behind them (the grab is thrown off, not just stopped)
	var s := clampf(shove, 0.0, 1.0)
	var out := make({
		"Spine": Vector3(0.14 - 0.12 * j + 0.1 * s, 0.04 - 0.06 * s, 0.0),
		"Chest": Vector3(0.12 - 0.1 * j + 0.08 * s, 0.03 - 0.08 * s, 0.0),
		"Neck": Vector3(0.12 - 0.06 * s, -0.04, 0.0),
		"Head": Vector3(0.16 + 0.06 * j - 0.08 * s, -0.02, 0.0),
		"armLeft": {"x": -1.15 + 0.2 * j - 0.15 * s, "z": 0.42 - 0.12 * s, "elbow": -2.05 - 0.1 * j + 0.9 * s, "hand": 0.25 - 0.2 * s},
		"armRight": {"x": -1.0 + 0.2 * j - 0.2 * s, "z": 0.36 - 0.1 * s, "elbow": -2.2 - 0.1 * j + 0.95 * s, "hand": 0.25 - 0.2 * s},
	})
	out.crouch = 0.1 + 0.04 * j + 0.03 * s
	out.feet = Vector2(0.24, -0.18)
	return out


## Which body clip a swing of `kind` with `weapon` plays (before client.swing_clip's "finish"):
## a spear thrusts ("thrust" on a tap, "lunge" on a hold), a bow shoots, everything else is
## swung as its kind says.
static func clip_for(kind: String, weapon: String) -> String:
	if Weapons.ranged(weapon):
		return "shoot"
	if weapon in SPEARS:
		return "lunge" if kind == "heavy" else "thrust"
	return kind


const SPEARS := ["wooden_spear", "stone_spear"]


## The spear's ready stance: side-on, the right hand back at the hip and the left forward
## under the shaft, the point level at the walker's chest.
static func spear_ready() -> Dictionary:
	var out := make({
		"Spine": Vector3(0.08, -0.3, 0.0), "Chest": Vector3(0.06, -0.2, 0.0),
		"Neck": Vector3(-0.04, 0.28, 0.0), "Head": Vector3(-0.02, 0.2, 0.0),
		"armLeft": {"x": -0.95, "z": -0.2, "elbow": -0.7, "hand": -0.2},
		"armRight": {"x": 0.15, "z": 0.2, "elbow": -1.3, "hand": 1.2},
	})
	out.crouch = 0.08
	out.feet = Vector2(0.24, -0.2)
	return out


## A spear's thrust (`heavy` false, a tap) or lunge (true, a hold) `t` seconds in. The right
## hand draws back past the hip in the windup, then drives the shaft out straight through the
## left hand, the right shoulder coming round behind it; the lunge sinks lower, steps the lead
## foot long and reaches as far as the arm goes.
static func spear(heavy: bool, t: float, windup: float, active: float, recovery: float) -> Dictionary:
	var ready := spear_ready()
	var d := 1.0 if heavy else 0.0
	var draw := make({
		"Spine": Vector3(0.06, -0.45 - 0.15 * d, 0.0), "Chest": Vector3(0.04, -0.32 - 0.1 * d, 0.0),
		"Neck": Vector3(-0.04, 0.42 + 0.12 * d, 0.0), "Head": Vector3(-0.02, 0.3 + 0.1 * d, 0.0),
		"armLeft": {"x": -0.9, "z": -0.22, "elbow": -0.8, "hand": -0.2},
		"armRight": {"x": 0.45 + 0.15 * d, "z": 0.25, "elbow": -1.55, "hand": 1.0 - 0.15 * d},
	})
	draw.crouch = 0.1 + 0.06 * d
	draw.feet = Vector2(0.26 + 0.04 * d, -0.22 - 0.04 * d)
	var drive := make({
		"Spine": Vector3(0.18 + 0.12 * d, 0.2 + 0.15 * d, 0.0), "Chest": Vector3(0.12 + 0.08 * d, 0.15 + 0.1 * d, 0.0),
		"Neck": Vector3(-0.12 - 0.08 * d, -0.2 - 0.15 * d, 0.0), "Head": Vector3(-0.08 - 0.06 * d, -0.14 - 0.1 * d, 0.0),
		"armLeft": {"x": -1.15 - 0.15 * d, "z": -0.25, "elbow": -0.35, "hand": -0.2},
		"armRight": {"x": -1.0 - 0.25 * d, "z": 0.1, "elbow": -0.35, "hand": 1.0},
	})
	drive.crouch = 0.1 + 0.12 * d
	drive.feet = Vector2(0.3 + 0.16 * d, -0.22 - 0.1 * d)
	var follow := blend(drive, ready, 0.3)
	var keys := [[0.0, ready], [windup, draw, "smooth"], [windup + active, drive, "snap"],
		[windup + active + recovery * 0.35, follow, "out"], [windup + active + recovery, ready, "smooth"]]
	return timeline(keys, t)


const FINISH_DROP := 0.22 ## how far the hips drop as the finishing chop lands (m)


## A swing of `kind` ("light", "heavy", "finish", "shoot", or a spear's "thrust" and "lunge") `t` seconds in, with the weapon's phase lengths
## (Weapons: windup, active, recovery). Bare-handed for now, like the server (PR 180):
## light is a quick left jab, heavy a loaded right haymaker that turns the whole body.
## "finish" is the heavy aimed at a Zombai down on the ground (client.swing_clip): the right
## arm goes up over the head and chops straight down as the body folds and drops onto it.
## "shoot" is the short bow (client.swing_clip): the bow arm comes up at the target, the other
## hand draws the string back to the cheek, holds through the windup and flies open as it looses.
static func swing(kind: String, t: float, windup: float, active: float, recovery: float) -> Dictionary:
	if kind == "thrust" or kind == "lunge":
		return spear(kind == "lunge", t, windup, active, recovery)
	var g := guard()
	var keys: Array
	if kind == "shoot":
		var nock := make({
			"Spine": Vector3(0.05, -0.3, 0.0), "Chest": Vector3(0.03, -0.2, 0.0),
			"Neck": Vector3(0.0, 0.25, 0.0), "Head": Vector3(0.0, 0.15, 0.0),
			"armLeft": {"x": -1.2, "y": 0.55, "elbow": -1.4},
			"armRight": {"x": -1.2, "z": 0.1, "elbow": -0.3},
		})
		nock.crouch = 0.05
		nock.feet = Vector2(0.26, -0.2)
		var drawn := make({
			"Spine": Vector3(0.02, -0.5, 0.0), "Chest": Vector3(0.0, -0.35, 0.0),
			"Neck": Vector3(-0.05, 0.45, 0.0), "Head": Vector3(0.0, 0.3, 0.0),
			"armLeft": {"x": -1.45, "y": 0.35, "z": 0.25, "elbow": -2.3},
			"armRight": {"x": -1.5, "z": 0.05, "elbow": -0.05},
		})
		drawn.crouch = 0.06
		drawn.feet = Vector2(0.3, -0.22)
		var loosed := make({
			"Spine": Vector3(0.02, -0.5, 0.0), "Chest": Vector3(0.0, -0.35, 0.0),
			"Neck": Vector3(-0.05, 0.45, 0.0), "Head": Vector3(0.0, 0.3, 0.0),
			"armLeft": {"x": -1.3, "y": 0.0, "z": 0.45, "elbow": -1.6, "hand": -0.3},
			"armRight": {"x": -1.5, "z": 0.05, "elbow": -0.05},
		})
		loosed.crouch = 0.06
		loosed.feet = Vector2(0.3, -0.22)
		keys = [[0.0, g], [windup * 0.35, nock, "smooth"], [windup, drawn, "smooth"], [windup + active, loosed, "snap"],
			[windup + active + recovery * 0.4, loosed, "out"], [windup + active + recovery, g, "smooth"]]
	elif kind == "finish":
		var raise := make({
			"Spine": Vector3(-0.12, 0.15, 0.0), "Chest": Vector3(-0.1, 0.1, 0.0),
			"Neck": Vector3(0.05, -0.1, 0.0), "Head": Vector3(0.12, 0.0, 0.0),
			"armLeft": {"x": -0.6, "z": 0.3, "elbow": -1.7},
			"armRight": {"x": -2.7, "z": 0.25, "elbow": -1.7, "hand": 0.3},
		})
		raise.crouch = 0.06
		raise.feet = Vector2(0.24, -0.2)
		var chop := make({
			"Spine": Vector3(0.45, -0.1, 0.0), "Chest": Vector3(0.3, -0.08, 0.0),
			"Neck": Vector3(0.1, 0.0, 0.0), "Head": Vector3(0.2, 0.0, 0.0),
			"armLeft": {"x": -0.4, "z": 0.3, "elbow": -1.5},
			"armRight": {"x": -0.75, "z": 0.15, "elbow": -0.15, "hand": -0.2},
		})
		chop.crouch = FINISH_DROP
		chop.feet = Vector2(0.3, -0.22)
		var follow := blend(chop, g, 0.35)
		follow.crouch = 0.15
		follow.feet = Vector2(0.27, -0.2)
		keys = [[0.0, g], [windup, raise, "smooth"], [windup + active, chop, "snap"],
			[windup + active + recovery * 0.35, follow, "out"], [windup + active + recovery, g, "smooth"]]
	elif kind == "heavy":
		var load := make({
			"Spine": Vector3(0.0, 0.45, 0.0), "Chest": Vector3(-0.05, 0.4, 0.0),
			"Neck": Vector3(-0.05, -0.45, 0.0), "Head": Vector3(0.0, -0.35, 0.0),
			"armLeft": {"x": -0.75, "z": 0.3, "elbow": -1.6},
			"armRight": {"x": 0.35, "z": 0.95, "elbow": -1.45, "hand": 0.2},
		})
		load.crouch = 0.13
		load.feet = Vector2(0.24, -0.2)
		var hit := make({
			"Spine": Vector3(0.22, -0.45, 0.0), "Chest": Vector3(0.18, -0.4, 0.0),
			"Neck": Vector3(-0.15, 0.4, 0.0), "Head": Vector3(-0.08, 0.3, 0.0),
			"armLeft": {"x": -0.35, "z": 0.25, "elbow": -1.9},
			"armRight": {"x": -1.35, "y": 0.5, "z": 0.55, "elbow": -0.55},
		})
		hit.crouch = 0.1
		hit.feet = Vector2(0.28, -0.2)
		var follow := blend(hit, g, 0.35)
		follow.crouch = 0.12
		follow.feet = Vector2(0.26, -0.18)
		keys = [[0.0, g], [windup, load, "smooth"], [windup + active, hit, "snap"],
			[windup + active + recovery * 0.35, follow, "out"], [windup + active + recovery, g, "smooth"]]
	else:
		var chamber := make({
			"Spine": Vector3(0.05, 0.16, 0.0), "Chest": Vector3(0.05, 0.12, 0.0),
			"Neck": Vector3(-0.05, -0.2, 0.0), "Head": Vector3(-0.04, -0.06, 0.0),
			"armLeft": {"x": -0.45, "z": 0.12, "elbow": -2.1},
			"armRight": {"x": -0.62, "z": 0.2, "elbow": -2.0},
		})
		chamber.crouch = 0.08
		chamber.feet = Vector2(0.2, -0.15)
		var jab := make({
			"Spine": Vector3(0.12, -0.25, 0.0), "Chest": Vector3(0.1, -0.22, 0.0),
			"Neck": Vector3(-0.1, 0.3, 0.0), "Head": Vector3(-0.08, 0.1, 0.0),
			"armLeft": {"x": -1.5, "y": -0.15, "z": -0.1, "elbow": -0.08},
			"armRight": {"x": -0.62, "z": 0.2, "elbow": -2.0},
		})
		jab.crouch = 0.07
		jab.feet = Vector2(0.26, -0.15)
		keys = [[0.0, g], [windup, chamber, "smooth"], [windup + active, jab, "snap"],
			[windup + active + recovery, g, "smooth"]]
	return timeline(keys, t)


## The draw (follow-up from #325, "the hand bar on screen"): a new thing coming into the hand
## off the bar (keys 1 to 4). The right hand drops back to the hip, takes hold and brings it
## forward, the chest turning a little after it and the eyes dropping to the belt for an
## instant. `DRAW` long. The hand is at the hip at `DRAW_SWAP`, so the old item goes and the new
## one comes there, never in mid-air (AvatarAnimator.swap_due). Only `DRAW_BONES` move: the left
## arm keeps its swing, and the legs keep walking or standing as they were.
const DRAW := 0.5
const DRAW_SWAP := 0.2
const DRAW_BONES := ["Spine", "Chest", "Neck", "Head", "RightUpperArm", "RightLowerArm", "RightHand"]
const DRAW_BACK_X := -2.3 ## the upper arm raised for an over-the-shoulder draw (a long weapon)
const DRAW_BACK_ELBOW := -2.25 ## ... the forearm folded back so the hand is behind the shoulder
static func draw(t: float, back := false) -> Dictionary:
	var hang := make({
		"armRight": {"x": 0.05, "z": 0.06, "elbow": -0.25, "hand": 0.0},
	})
	var reach := make({
		"Spine": Vector3(0.04, -0.1, 0.0),
		"Chest": Vector3(0.05, -0.12, 0.0),
		"Neck": Vector3(0.1, -0.12, 0.0),
		"Head": Vector3(0.14, -0.1, 0.0),
		"armRight": {"x": 0.5, "z": 0.24, "elbow": -0.8, "hand": -0.25},
	})
	if back:
		# a long weapon comes off the back: the hand goes up over the right shoulder for the
		# shaft, the chest turning into it and the head dipping away
		reach = make({
			"Spine": Vector3(-0.02, -0.12, 0.0),
			"Chest": Vector3(-0.04, -0.16, 0.06),
			"Neck": Vector3(0.08, 0.1, 0.0),
			"Head": Vector3(0.1, 0.12, 0.0),
			"armRight": {"x": DRAW_BACK_X, "z": 0.42, "elbow": DRAW_BACK_ELBOW, "hand": -0.35},
		})
	var grip := reach.duplicate()
	grip["RightHand"] = Vector3(0.1, 0.0, 0.0) # the wrist closes on it
	var present := make({
		"Spine": Vector3(0.02, 0.05, 0.0),
		"Chest": Vector3(0.02, 0.06, 0.0),
		"Neck": Vector3(0.0, 0.02, 0.0),
		"Head": Vector3(-0.02, 0.0, 0.0),
		"armRight": {"x": -0.38, "z": 0.12, "elbow": -0.8, "hand": 0.1},
	})
	var carry := make({
		"armRight": {"x": -0.2, "z": 0.08, "elbow": -0.7, "hand": 0.05},
	})
	var keys := [[0.0, hang], [0.16, reach, "out"], [DRAW_SWAP + 0.04, grip, "linear"],
		[0.4, present, "out"], [DRAW, carry, "smooth"]]
	var out := timeline(keys, t)
	out.crouch = 0.0
	out.feet = Vector2(0.02, -0.02)
	return out


## Putting a bandage on (H, follow-up from #282): the left forearm comes up across the body, the
## head drops to it, and the right hand winds the strip round it twice, then pulls it tight and
## tucks it. `BANDAGE` long. Upper body only: you can bind a cut while walking off.
const BANDAGE := 1.2
const BANDAGE_WINDS := 2.0 ## turns of the strip
static func bandage(t: float) -> Dictionary:
	var u := clampf(t / BANDAGE, 0.0, 1.0)
	var lift := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.85, 1.0, u)) # arms up, then down
	var wind := clampf((u - 0.15) / 0.55, 0.0, 1.0) # the winding share of the clip
	var over := sin(wind * TAU * BANDAGE_WINDS) # the right hand going over and under
	var tug := smoothstep(0.7, 0.78, u) * (1.0 - smoothstep(0.78, 0.86, u)) # the pull tight
	var out := make({
		"Spine": Vector3(0.12 * lift, 0.06 * lift, 0.0),
		"Chest": Vector3(0.1 * lift - 0.05 * tug, 0.05 * lift, 0.0),
		"Neck": Vector3(0.14 * lift, 0.05 * lift, 0.0),
		"Head": Vector3(0.3 * lift, 0.08 * lift, 0.0),
		"armLeft": {"x": -0.6 * lift, "y": -0.6 * lift, "elbow": lerpf(-0.1, -1.3, lift), "hand": 0.0},
		"armRight": {"x": (-0.5 + 0.14 * over - 0.08 * tug) * lift, "y": (-0.5 + 0.12 * over) * lift, "z": 0.06 * over * lift,
			"elbow": lerpf(-0.1, -1.2 - 0.25 * over + 0.3 * tug, lift), "hand": 0.3 * over * lift},
	})
	out.crouch = 0.02 * lift
	out.feet = Vector2(0.04, -0.06)
	return out


## Taking a bundle up off the ground (E at a stack someone dropped, GroundDropsView): a short
## stoop, the knees giving and the back bending to it, the right hand reaching down beside the
## right foot and closing, the left steadying above the knee, then back up with it. `STOOP`
## long, eased in and out, so a pickup reads as one quick movement, never a snap. Upper body
## and a crouch only: the legs keep their gait if you are already walking on.
const STOOP := 0.6
const STOOP_HOLD := 0.35 ## the share of the clip the hand is at the ground (u) where it closes
static func stoop(t: float) -> Dictionary:
	var u := clampf(t / STOOP, 0.0, 1.0)
	var down := smoothstep(0.0, STOOP_HOLD, u) * (1.0 - smoothstep(STOOP_HOLD + 0.12, 1.0, u))
	var out := make({
		"Spine": Vector3(0.6 * down, 0.08 * down, 0.0),
		"Chest": Vector3(0.4 * down, 0.06 * down, 0.0),
		"Neck": Vector3(-0.1 * down, 0.0, 0.0),
		"Head": Vector3(0.05 * down, 0.0, 0.0), # eyes on what it picks up
		# Arms held forward against the bend so they hang to the ground, not swing back.
		"armLeft": {"x": -0.55 * down, "z": -0.1 * down, "elbow": -0.6 * down, "hand": 0.0},
		"armRight": {"x": -0.85 * down, "z": 0.05 * down, "elbow": -0.1 * down, "hand": -0.35 * down},
	})
	out.crouch = 0.35 * down
	out.feet = Vector2(0.1 * down, -0.08 * down)
	return out


## --- full-body moves: jump, dodge, knockdown and getting up, sitting ---

## Jump take-off, `t` seconds after the press: a quick dip that loads the legs, arms drawn
## back, then the drive up. `TAKEOFF` long; the body leaves the ground at its end.
const TAKEOFF := 0.16
static func jump_takeoff(t: float) -> Dictionary:
	var dip := smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.09, TAKEOFF, t))
	var drive := smoothstep(0.09, TAKEOFF, t)
	var p := make({
		"Hips": Vector3(0.2 * dip, 0.0, 0.0),
		"Spine": Vector3(0.15 * dip - 0.05 * drive, 0.0, 0.0),
		"Chest": Vector3(0.1 * dip, 0.0, 0.0),
		"Head": Vector3(-0.15 * dip, 0.0, 0.0),
		"arms": {"x": lerpf(0.55 * dip, -1.1, drive), "z": 0.15, "elbow": -0.3},
	})
	p.root_pos = Vector3(0.0, -0.2 * dip, 0.0)
	plant_legs(p, {"Left": Vector2(0.06, ANKLE + 0.05 * drive), "Right": Vector2(-0.04, ANKLE + 0.05 * drive)}, {"Left": 0.5 * drive, "Right": 0.5 * drive})
	return p


## In the air, `t` seconds after leaving the ground, rising while `vy` > 0: knees tuck at the
## top, legs reach down for the ground on the way back.
static func jump_air(t: float, vy: float) -> Dictionary:
	var tuck := clampf(1.0 - absf(vy) / 4.0, 0.0, 1.0)
	var fall := clampf(-vy / 4.0, 0.0, 1.0)
	return make({
		"Hips": Vector3(0.05, 0.0, 0.0),
		"Spine": Vector3(0.05 + 0.08 * tuck, 0.0, 0.0),
		"Head": Vector3(-0.05, 0.0, 0.0),
		"armLeft": {"x": lerpf(-1.0, -0.5, fall), "z": lerpf(0.35, 0.6, fall), "elbow": -0.5},
		"armRight": {"x": lerpf(-0.6, -0.35, fall), "z": lerpf(0.3, 0.6, fall), "elbow": -0.6},
		"legLeft": {"x": lerpf(-0.4, -1.1, tuck) * (1.0 - fall) - 0.35 * fall, "knee": lerpf(0.6, 1.5, tuck) * (1.0 - fall) + 0.35 * fall, "foot": 0.25},
		"legRight": {"x": lerpf(0.1, -0.7, tuck) * (1.0 - fall) - 0.05 * fall, "knee": lerpf(0.9, 1.6, tuck) * (1.0 - fall) + 0.5 * fall, "foot": 0.3},
	})


## Landing, `t` seconds after touchdown: the knees soak it up and the hips sink, then rise.
const LAND := 0.32
static func jump_land(t: float, hard: float = 1.0) -> Dictionary:
	var k := clampf(t / LAND, 0.0, 1.0)
	var sink := (sin(PI * pow(k, 0.55))) * (0.12 + 0.12 * clampf(hard, 0.0, 1.0))
	var p := make({
		"Hips": Vector3(0.7 * sink, 0.0, 0.0),
		"Spine": Vector3(0.6 * sink, 0.0, 0.0),
		"Chest": Vector3(0.4 * sink, 0.0, 0.0),
		"Head": Vector3(-0.8 * sink, 0.0, 0.0),
		"arms": {"x": -1.2 * sink, "z": 0.3 + 1.0 * sink, "elbow": -0.4},
	})
	p.root_pos = Vector3(0.0, -sink * 1.6, 0.0)
	plant_legs(p, {"Left": Vector2(0.09, ANKLE), "Right": Vector2(-0.07, ANKLE)})
	return p


## The dodge (Dodge, protocol v16), `t` seconds after the press, dashing `rel` rad off where
## the body faces (0 ahead, +PI/2 to its own left, +-PI straight back: the usual step out of a
## grab). Your load picks the body (`kind`, Burden and Dodge.KINDS):
## - **light**, a tuck roll: drop, turn into the line and go over once along it as a ball (a
##   forward shoulder roll any way but straight back, a back roll straight back), and come up
##   out of it on bent knees, turning back to your facing.
## - **medium**, the same roll over a little more time (owner, 2026-12-16: the everyday dodge
##   should be a real roll, the way grounded third-person shooters do it, not a skimming dash).
## - **heavy**, a braced hop: a deep load, a short low hop, and a heavy landing that sinks the
##   hips and throws the arms out to keep the balance, then a slow straighten.
## The hop never turns the body; the roll turns only for its own length and comes back to
## where you were facing (the camera's aim) as you stand. dodge_length(kind) long,
## the dash and its recovery (Dodge), so you are standing just as the next one is allowed.
const DODGE := Dodge.DASH_SECONDS + Dodge.RECOVER_SECONDS
static func dodge_length(kind: String = "medium") -> float:
	var k := Dodge.kind_data(kind)
	return float(k.dash) + float(k.recover)


static func dodge(t: float, rel: float, kind: String = "medium") -> Dictionary:
	if kind == "heavy":
		return _dodge_hop(t, rel)
	return _dodge_roll(t, rel, "light" if kind == "light" else "medium")


## The heavy hop (see dodge): `t` seconds in, heading `rel`.
static func _dodge_hop(t: float, rel: float) -> Dictionary:
	var f := cos(rel)
	var s := sin(rel)
	var k := Dodge.kind_data("heavy")
	var dash := float(k.dash)
	var total := dodge_length("heavy")
	var stand := make({})
	stand_legs(stand, 0.0)
	var load := _dodge_pose(f, s, 0.3, 0.3, 0.0, 0.12)
	var hop := _dodge_pose(f, s, 0.06, 0.7, 0.13, 0.3)
	var thud := _dodge_pose(f, s, 0.38, 1.0, 0.0, 0.46)
	# Braced through the hop, the forearms up and in, holding the load to the body; on the
	# landing they fly out low for balance and the chest pitches over the knees.
	for side_name in SIDES:
		load[side_name + "UpperArm"] = Vector3(-0.55, 0.0, side(side_name) * 0.12)
		load[side_name + "LowerArm"] = Vector3(-2.0, 0.0, 0.0)
		hop[side_name + "UpperArm"] = Vector3(-0.7, 0.0, side(side_name) * 0.15)
		hop[side_name + "LowerArm"] = Vector3(-2.1, 0.0, 0.0)
		thud[side_name + "UpperArm"] = Vector3(-0.2, 0.0, side(side_name) * 0.95)
		thud[side_name + "LowerArm"] = Vector3(-0.35, 0.0, 0.0)
	thud["Spine"] = (thud.get("Spine", Vector3.ZERO) as Vector3) + Vector3(0.22, 0.0, 0.0)
	thud["Head"] = (thud.get("Head", Vector3.ZERO) as Vector3) + Vector3(-0.2, 0.0, 0.0)
	var settle := _dodge_pose(f, s, 0.16, 0.3, 0.0, 0.22)
	return timeline([[0.0, stand], [0.08, load, "out"], [dash * 0.6, hop, "out"],
		[dash + 0.02, thud, "in"], [dash + 0.16, settle, "smooth"], [total, stand, "smooth"]], t)


## The roll (see dodge), light or medium (`kind`'s dash and recovery time it): `t` seconds in, heading `rel`. The body curls into a ball about
## ROLL_RADIUS round and the hips turn one full circle about the axis across the line of
## travel (ahead or back: a somersault; to a side: a shoulder roll), so it goes over the ground
## the way a ball would. The turn is worked out here, not blended between keys, so it never
## unwinds; at the end it is a whole turn, which is the same as none.
const ROLL_RADIUS := 0.46 ## m: the hip joint's height while curled
const ROLL_MIDDLE := Vector3(0.0, 0.14, 0.18) ## the curled ball's middle from the hip joint (m, body space)
static func _dodge_roll(t: float, rel: float, kind: String = "light") -> Dictionary:
	# The body turns into the roll (owner, 2026-12-17: "as close to ARC Raiders as possible"):
	# ahead, to a side or on a slant it is always a forward shoulder roll the way you go, the
	# hips swung round onto the line in the dip and back to your facing as you come up. Only
	# straight back (ROLL_BACK_FROM) stays a back roll, still facing what you backed away from.
	var back := absf(wrapf(rel, -PI, PI)) > ROLL_BACK_FROM
	var face := wrapf(rel - PI, -PI, PI) if back else wrapf(rel, -PI, PI)
	var f := -1.0 if back else 1.0
	var s := 0.0
	var k := Dodge.kind_data(kind)
	var dash := float(k.dash)
	var total := dodge_length(kind)
	var stand := make({})
	stand_legs(stand, 0.0)
	var dip := _dodge_pose(f, s, 0.32, 1.0, 0.0, 0.3) # the long low step in, diving over the lead knee
	var ball := make({
		"root": Vector3(0.0, ROLL_RADIUS - HIP, 0.0),
		"Spine": Vector3(0.85, 0.0, 0.0), "Chest": Vector3(0.65, 0.0, 0.0),
		"Neck": Vector3(0.5, 0.0, 0.0), "Head": Vector3(0.45, 0.0, 0.0),
		"arms": {"x": -1.1, "z": 0.2, "elbow": -2.0},
		"legs": {"x": -2.15, "knee": 2.45, "foot": 0.5},
	})
	var kneel := make({ # coming up out of it, low on bent knees
		"root": Vector3(0.0, -0.34, 0.0),
		"Hips": Vector3(0.45, 0.0, 0.0), "Spine": Vector3(0.3, 0.0, 0.0), "Chest": Vector3(0.12, 0.0, 0.0),
		"Head": Vector3(-0.55, 0.0, 0.0),
		"arms": {"x": -0.55, "z": 0.3, "elbow": -1.1},
	})
	plant_legs(kneel, {"Left": Vector2(0.16, ANKLE), "Right": Vector2(-0.12, ANKLE)}, {"Left": 0.0, "Right": 0.5})
	var tuck_in := ROLL_DIVE
	var p: Dictionary
	var share := roll_turn(t, dash)
	if t < dash:
		p = timeline([[0.0, stand], [tuck_in * 0.6, dip, "out"], [tuck_in + 0.05, ball, "smooth"]], t)
		# The last part of the turn opens the ball: the legs come round under you and the chest
		# lifts, so you come out of it on your feet with the roll's speed instead of stalling
		# head-down in a tuck and popping up after it (owner, 2026-12-17: "still needs polish").
		p = blend(p, kneel, roll_open(share))
	else:
		# Holding a move key breaks off into the run before this ends (AvatarAnimator, DODGE_BREAK).
		# Up out of the crouch leaning into the line, still low (rise), then tall: a run broken
		# off from here goes into the stride from a low lean, not from standing bolt upright.
		var rise := _dodge_pose(f, s, 0.16, 0.8, 0.0, 0.26)
		p = timeline([[dash, kneel], [dash + float(k.recover) * 0.5, rise, "smooth"], [total, stand, "smooth"]], t)
	# One turn over the ground, following the ground the dash covers (Dodge.eased, softened at
	# the push so the body tips over instead of snapping): done as the dash ends.
	var spin := TAU * share if share < 1.0 else 0.0 # a whole turn is no turn: upright again
	var hips: Vector3 = p.get("Hips", Vector3.ZERO)
	# Swung onto the line as the body drops, back round as it comes up (the get-up's first part).
	# The turn goes with the dive (no snap round on the press) and starts back as the ball opens.
	var swing := smoothstep(0.0, tuck_in * 0.9, t) * (1.0 - smoothstep(dash - 0.05, dash + float(k.recover) * 0.6, t))
	var turn := Vector3(spin * f, face * swing, 0.0) # ahead: tip forward; back: over backwards
	p["Hips"] = hips + turn
	# Turn about the ball's middle, not the hip joint: the curled body sits ahead of and above
	# the hips, so the root moves to keep that middle where it was; then the whole body is
	# set on the turf (lowest_point), so the head never goes through it and nothing floats.
	# That holds until the feet are under you, then eases off into the plain crouch.
	var tucked := clampf((t - tuck_in * 0.6) / 0.06, 0.0, 1.0)
	var curl := tucked * (1.0 - roll_open(share))
	var mid := ROLL_MIDDLE * curl
	var root: Vector3 = (p.get("root_pos", Vector3.ZERO) as Vector3) + Basis.from_euler(Vector3(0.0, turn.y, 0.0)) * mid - Basis.from_euler(turn) * mid
	p["root_pos"] = root
	# From the press: through the dive the feet are on the turf anyway, and as the legs fold
	# under the falling body it is set down on what touches first instead of hanging in the air.
	var grounded := maxf(tucked, smoothstep(0.0, tuck_in * 0.6, t)) * (1.0 - clampf((t - dash) / 0.06, 0.0, 1.0))
	root.y -= lowest_point(p) * grounded
	p["root_pos"] = root
	return p


## The share (0..1) of its one turn a roll of `dash` seconds has gone over `t` seconds in:
## half the dash's own ease-out (Dodge.eased, so the ball turns as fast as it travels) and half
## a smoothstep (so it tips over from standing rather than snapping round). 1 from the dash's end.
static func roll_turn(t: float, dash: float) -> float:
	var u := clampf((t - 0.03) / maxf(dash - 0.03, 0.001), 0.0, 1.0)
	return 0.5 * Dodge.eased(u) + 0.5 * smoothstep(0.0, 1.0, u)


## How far the ball has opened toward the landing crouch `share` of the way round (roll_turn):
## shut until four fifths of the turn, the feet under you as it completes.
static func roll_open(share: float) -> float:
	return smoothstep(ROLL_OPEN_FROM, 1.0, share)
const ROLL_OPEN_FROM := 0.8
## Seconds from the press until the body is curled (owner, 2026-12-17: the roll "still feels
## off", match ARC Raiders): a low dive over the lead knee onto the shoulder, not a drop
## straight onto the head the frame you press (it was 0.07 s).
const ROLL_DIVE := 0.12
const ROLL_BACK_FROM := PI * 0.75 ## rad off your facing: from here round to straight back, a back roll


## Points on the body, as [bone, offset from that bone's joint in its own space, how far the
## body's surface stands out round it]: enough to find what touches the ground first.
const _HULL := [["Hips", Vector3(0, 0.0, 0), 0.14], ["Spine", Vector3(0, 0.1, 0), 0.15],
	["Chest", Vector3(0, 0.1, 0), 0.15], ["Head", Vector3(0, 0.12, 0), 0.13],
	["Chest", Vector3(0, 0.12, -0.22), 0.1], # the pack on the back
	["LeftLowerLeg", Vector3.ZERO, 0.07], ["RightLowerLeg", Vector3.ZERO, 0.07],
	["LeftFoot", Vector3.ZERO, 0.07], ["RightFoot", Vector3.ZERO, 0.07],
	["LeftLowerArm", Vector3.ZERO, 0.06], ["RightLowerArm", Vector3.ZERO, 0.06],
	["LeftHand", Vector3.ZERO, 0.05], ["RightHand", Vector3.ZERO, 0.05]]


## How far the lowest part of the body in pose `p` is above the soles' ground (m, negative
## below it), by forward kinematics over AvatarSkeleton.BONES. Pure.
static func lowest_point(p: Dictionary) -> float:
	var world := {}
	for b in AvatarSkeleton.BONES:
		var name: String = b[0]
		var parent: String = b[1]
		var offset: Vector3 = b[2]
		var rot := Basis.from_euler(p.get(name, Vector3.ZERO))
		if parent == "":
			world[name] = Transform3D(rot, offset + (p.get("root_pos", Vector3.ZERO) as Vector3))
		else:
			world[name] = (world[parent] as Transform3D) * Transform3D(rot, offset)
	var low := INF
	for h in _HULL:
		var at: Vector3 = (world[h[0]] as Transform3D) * (h[1] as Vector3)
		low = minf(low, at.y - float(h[2]))
	return low


## One beat of the dodge: hips `sink` m down, `lean` (0..1) into the line of travel (f ahead,
## s to the body's own left, both -1..1), the feet `lift` m off the turf and `reach` m apart
## along the line. Ahead the chest leans in; going back it braces a little forward instead of
## tipping over backwards; to a side the spine tilts over the leading leg.
static func _dodge_pose(f: float, s: float, sink: float, lean: float, lift: float, reach: float) -> Dictionary:
	var pitch := 0.35 * sink + lean * (0.2 * maxf(f, 0.0) + 0.1 * maxf(-f, 0.0))
	var roll := -0.22 * lean * s # +z tilts an upright bone to its own right
	var p := make({
		"Hips": Vector3(pitch * 0.8, 0.0, roll * 0.5),
		"Spine": Vector3(pitch * 0.6, 0.0, roll * 0.6),
		"Chest": Vector3(pitch * 0.3, 0.0, roll * 0.4),
		"Neck": Vector3(-pitch * 0.4, 0.0, -roll * 0.4),
		"Head": Vector3(-pitch * 0.6, 0.0, -roll * 0.6),
		"arms": {"x": -0.3 - 0.25 * lean, "z": 0.22 + 0.3 * lean, "elbow": -1.0 - 0.3 * lean},
	})
	p.root_pos = Vector3(0.0, -sink, 0.0)
	var lead := "Right" if s < -0.3 else "Left"
	var trail := "Left" if lead == "Right" else "Right"
	plant_legs(p, {
		lead: Vector2(reach * f * 0.55, ANKLE + lift),
		trail: Vector2(-reach * f * 0.45, ANKLE + lift * 0.4),
	}, {lead: -0.2 * lift / 0.09, trail: 0.35 * lift / 0.09})
	# To a side the legs part across the line instead: the leading one reaches out, the other
	# pushes off wide.
	var wide := absf(s) * reach / 0.3
	p[lead + "UpperLeg"] = (p[lead + "UpperLeg"] as Vector3) + Vector3(0.0, 0.0, side(lead) * 0.32 * wide)
	p[trail + "UpperLeg"] = (p[trail + "UpperLeg"] as Vector3) + Vector3(0.0, 0.0, side(trail) * 0.12 * wide)
	return p


## Knocked down, `t` seconds after the blow: a stagger back, the knees go, and the body hits
## the ground on its back with a small bounce. `KNOCKDOWN` long, then `lying()` holds.
const KNOCKDOWN := 1.05
static func knockdown(t: float) -> Dictionary:
	return timeline(_knockdown_keys(), t)


static func _knockdown_keys() -> Array:
	var stand := make({"legs": {"x": 0.0, "knee": 0.05, "flat": true}})
	var stagger := make({
		"root": Vector3(0.0, -0.06, -0.14),
		"Hips": Vector3(-0.12, 0.0, 0.05), "Spine": Vector3(-0.2, 0.1, 0.0), "Chest": Vector3(-0.22, 0.08, 0.0),
		"Neck": Vector3(-0.2, 0.0, 0.0), "Head": Vector3(-0.3, 0.15, 0.08),
		"armLeft": {"x": -0.7, "z": 0.95, "elbow": -0.5}, "armRight": {"x": -0.45, "z": 1.1, "elbow": -0.3},
		"legLeft": {"x": -0.35, "knee": 0.5, "flat": true}, "legRight": {"x": 0.25, "knee": 0.3, "flat": true},
	})
	var buckle := make({
		"root": Vector3(0.0, -0.48, -0.32),
		"Hips": Vector3(-0.65, 0.0, 0.1), "Spine": Vector3(0.15, 0.05, 0.0), "Chest": Vector3(0.15, 0.0, 0.0),
		"Neck": Vector3(0.1, 0.0, 0.0), "Head": Vector3(0.1, 0.1, 0.0),
		"armLeft": {"x": -1.4, "z": 0.65, "elbow": -0.4}, "armRight": {"x": -1.2, "z": 0.8, "elbow": -0.6},
		"legLeft": {"x": -0.55, "knee": 1.6, "foot": 0.3}, "legRight": {"x": -0.95, "knee": 1.75, "foot": 0.2},
	})
	var impact := _lying(0.0)
	impact.root_pos += Vector3(0.0, -0.02, 0.0)
	var bounce := _lying(0.0)
	bounce.root_pos += Vector3(0.0, 0.035, 0.0)
	bounce["Head"] = Vector3(0.25, 0.0, 0.0)
	return [[0.0, stand], [0.18, stagger, "out"], [0.5, buckle, "smooth"], [0.74, impact, "in"],
		[0.86, bounce, "out"], [KNOCKDOWN, _lying(0.0), "smooth"]]


## Lying on the back after a knockdown, `t` seconds in: breathing hard, then slower.
static func lying(t: float) -> Dictionary:
	return _lying(t)


static func _lying(t: float) -> Dictionary:
	var breath := sin(t * lerpf(4.0, 2.2, clampf(t / 3.0, 0.0, 1.0)))
	return make({
		"root": Vector3(0.0, -0.84, -0.62),
		"Hips": Vector3(-1.5, 0.0, 0.0), "Spine": Vector3(0.02 * breath, 0.0, 0.0),
		"Chest": Vector3(0.03 * breath, 0.0, 0.0), "Neck": Vector3(0.12, 0.0, 0.0), "Head": Vector3(0.05, 0.35, 0.0),
		"armLeft": {"x": 0.25, "z": 0.85, "elbow": -0.35}, "armRight": {"x": -0.1, "z": 0.45, "elbow": -0.6},
		"legLeft": {"x": -0.08, "knee": 0.15, "foot": -0.3}, "legRight": {"x": -0.45, "knee": 0.8, "foot": 0.1},
	})


## Getting up from lying on the back, `t` seconds in: sit up on an elbow, draw the knees in,
## roll onto one knee, push off it and stand. `GETUP` long.
const GETUP := 1.5
static func getup(t: float) -> Dictionary:
	var sit := make({
		"root": Vector3(0.0, -0.8, -0.52),
		"Hips": Vector3(-0.45, 0.0, 0.0), "Spine": Vector3(0.25, 0.0, 0.0), "Chest": Vector3(0.2, 0.0, 0.0),
		"Head": Vector3(0.1, 0.0, 0.0),
		"armLeft": {"x": -0.6, "z": 0.2, "elbow": -0.9}, "armRight": {"x": 0.75, "z": 0.25, "elbow": -0.15},
		"legLeft": {"x": -1.4, "knee": 2.05, "foot": -0.2}, "legRight": {"x": -0.9, "knee": 1.1, "foot": 0.0},
	})
	var kneel := make({
		"root": Vector3(0.0, -0.5, -0.28),
		"Hips": Vector3(0.3, 0.0, 0.0), "Spine": Vector3(0.2, 0.0, 0.0), "Chest": Vector3(0.12, 0.0, 0.0),
		"Head": Vector3(-0.25, 0.0, 0.0),
		"armLeft": {"x": -0.75, "z": 0.15, "elbow": -0.4}, "armRight": {"x": -0.25, "z": 0.2, "elbow": -0.5},
		"legLeft": {"x": -1.85, "knee": 1.55, "flat": true}, "legRight": {"x": -0.35, "knee": 1.8, "foot": 0.9},
	})
	var push := make({
		"root": Vector3(0.0, -0.2, -0.1),
		"Hips": Vector3(0.3, 0.0, 0.0), "Spine": Vector3(0.15, 0.0, 0.0), "Chest": Vector3(0.05, 0.0, 0.0),
		"Head": Vector3(-0.25, 0.0, 0.0),
		"armLeft": {"x": -0.55, "z": 0.15, "elbow": -0.6}, "armRight": {"x": -0.3, "z": 0.25, "elbow": -0.4},
		"legLeft": {"x": -1.25, "knee": 1.15, "flat": true}, "legRight": {"x": -0.2, "knee": 0.6, "flat": true},
	})
	var stand := idle(0.0)
	return timeline([[0.0, _lying(0.0)], [0.4, sit, "smooth"], [0.8, kneel, "smooth"],
		[1.15, push, "smooth"], [GETUP, stand, "out"]], t)


## Sitting down to rest, `t` seconds in: lower into a squat, a hand back to the ground, then
## settle onto the turf with the knees up and forearms on them. `SIT` long. Played backwards
## (`stand_up`) to get up again.
const SIT := 1.1
static func sit_down(t: float) -> Dictionary:
	return timeline(_sit_keys(), t)


static func stand_up(t: float) -> Dictionary:
	return timeline(_sit_keys(), SIT - t * (SIT / STAND))
const STAND := 0.85


static func _sit_keys() -> Array:
	var squat := make({
		"root": Vector3(0.0, -0.45, -0.05),
		"Hips": Vector3(0.35, 0.0, 0.0), "Spine": Vector3(0.12, 0.0, 0.0), "Chest": Vector3(0.05, 0.0, 0.0),
		"Head": Vector3(-0.3, 0.0, 0.0),
		"armLeft": {"x": -0.85, "z": 0.12, "elbow": -0.4}, "armRight": {"x": 0.3, "z": 0.3, "elbow": -0.1},
		"legs": {"x": -1.7, "knee": 1.9, "flat": true},
	})
	return [[0.0, idle(0.0)], [0.5, squat, "smooth"], [SIT, sitting(0.0), "smooth"]]


## Sitting on the ground at rest, `t` seconds in: knees up, forearms on them, a slow breath
## and a look around now and then. At a fire (`warm` 0..1) the hands go out over the knees to
## it instead (`_warm`).
static func sitting(t: float, warm := 0.0) -> Dictionary:
	var breath := sin(t * 1.6)
	var look := (sin(t * 0.21) * 0.5 + sin(t * 0.13) * 0.3) * (1.0 - warm) # at a fire, eyes on the flames
	var p := make({
		"root": Vector3(0.0, -0.82, -0.2),
		"Hips": Vector3(-0.2, 0.0, 0.0), "Spine": Vector3(0.3 + 0.015 * breath, 0.0, 0.0),
		"Chest": Vector3(0.22 + 0.02 * breath, 0.0, 0.0), "Neck": Vector3(-0.1, 0.2 * look, 0.0),
		"Head": Vector3(-0.25, 0.25 * look, 0.0),
		"arms": {"x": -0.95, "z": 0.12, "elbow": -0.55, "hand": 0.3},
		"legs": {"x": -2.3, "knee": 2.5, "z": 0.14, "flat": true},
	})
	if warm > 0.0:
		_warm(p, t, warm, WARM_SIT_REACH) # hands out over the knees to the fire
	return p
