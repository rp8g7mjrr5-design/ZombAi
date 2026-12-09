class_name SprinterBody
## The Zombai sprinter's figure, all procedural (CLAUDE.md hard rule 3): gameplay's Combat 5
## ("the sprinter": fast, fragile, night only) needs a shape you know before it moves. It is a
## walker's kind, the kingdom's dead, so it is built the walker's way (Carved far figure,
## RealBody near, the traveller's skeleton and poses), with a proportions preset on top:
##
## - Lean: the Lean build (Carved.BUILDS[0]), no hat, cropped or no hair, no beard.
## - Longer-limbed: its skeleton's rest is stretched (`stretch`). Arms ARM_STRETCH longer, legs
##   LEG_STRETCH, a longer neck; the hips ride up by what the legs gained, so its soles still
##   meet the ground and every AvatarClips/ZombaiBody pose plays on it unchanged. The meshes are
##   bound to the traveller's own rest (AvatarSkeleton.skin), so the shared walker meshes stretch
##   at the joints: nothing new is sculpted and no new mesh is built for the shape.
## - Hunched forward (`stance`): head pushed out, back bowed, knees bent, the long arms hanging
##   ahead of it. The client's quick gait goes on top of this (client's "the sprinter on screen").
## - Bleached, torn clothes: near, it wears the realistic Zombai's torn wool rags (skin showing
##   through the holes) bleached pale by its style's `rag_bleach` (RealBody's shader); its carved
##   far figure wears the same bleached colour (`rag`, through `RealBody.bleach`), so a sprinter
##   reads as a pale, thin shape at any range and nothing changes colour as it closes past 32 m.
##
## Grounded, not a monster (art bible sections 3 and 11): real anatomy pulled long and thin,
## never claws, spikes or a glow. Inside the walker's budget: the near and far bodies are the
## same Lean Zombai shapes RealBody already builds (one draw call, about 17 to 25k triangles
## near, 4k far), and the carved figure past 32 m is its own (`far_mesh`).
##
## Conventions: avatar space (+Z forward, +X the figure's left, feet at y = 0), metres.

const VARIANTS := 2 ## distinct sprinter bodies; a sprinter's id picks one (`variant_of`)
const ARM_STRETCH := 1.12 ## upper arm and forearm, against the traveller's
const LEG_STRETCH := 1.06 ## thigh and shin
const NECK_STRETCH := 1.35 ## the neck bone (the head's offset): a thin, craned neck
const HUNCH := 0.62 ## rad the spine and chest bow forward between them at rest (the walker: 0.32)
const BLEACH := 1.0 ## how far its rags are bleached (RealBody's `rag_bleach`; the walker's are 0)


## Sprinter body `variant`'s style (Carved.style's format, `zombai` on): a lean dead traveller in
## bleached rags. RealBody shapes it by build, face and hair only, so it shares the Lean Zombai meshes.
static func style(variant: int) -> Dictionary:
	var v := posmod(variant, VARIANTS)
	var st := Carved.style({}, 31337 + v * 7919)
	st.zombai = true
	st.bulk = Carved.BUILDS[0] # Lean
	st.headwear = 0
	st.hair = [5, 0][v] # bare scalp, or cropped close
	st.beard = 0
	st.skin = ZombaiBody.flesh(v * 2 + 1).lerp(Palette.BONE, 0.1) # paler, the skin stretched thin
	st.tunic = rag(true)
	st.trousers = rag(false)
	st.hair_col = ZombaiBody.drained(st.hair_col)
	st.hood_col = rag(true)
	st.rag_bleach = BLEACH
	return st


## A sprinter's rags for its carved figure, the shirt or the trousers: the realistic Zombai's
## grimed wool (RealBody's Zombai cloth) bleached as its near body's shader bleaches it, so the
## far figure matches the near one. Paler than a walker's, still muted (art bible: naturals
## under 0.45 saturation, never white).
static func rag(shirt: bool) -> Color:
	var base := Palette.WOOL.darkened(0.1) if shirt else Palette.TROUSERS.lightened(0.1)
	return RealBody.bleach(base.lerp(Palette.GRIME, 0.3), BLEACH)


## Which body a sprinter wears, from its id: steady for as long as it's in view.
static func variant_of(id: int) -> int:
	return posmod(id * 5 + 1, VARIANTS)


## The carved figure for `variant` (the far LOD past RealBody.RANGES[1], and the stand-in until
## the realistic body is built).
static func far_mesh(variant: int) -> ArrayMesh:
	return Carved.mesh_from(Carved.geometry(style(variant)))


## How far the hips ride up so the stretched legs still stand on their soles.
static func leg_gain() -> float:
	return (AvatarSkeleton.THIGH + AvatarSkeleton.SHIN) * (LEG_STRETCH - 1.0)


## A bone's rest offset from its parent on the sprinter's skeleton (AvatarSkeleton.BONES' `offset`).
static func rest_offset(bone: String, offset: Vector3) -> Vector3:
	if bone == "Hips":
		return offset + Vector3(0.0, leg_gain(), 0.0)
	if bone.ends_with("LowerArm") or bone.ends_with("Hand"):
		return offset * ARM_STRETCH # the upper arm's and the forearm's length
	if bone.ends_with("LowerLeg") or bone.ends_with("Foot"):
		return offset * LEG_STRETCH # the thigh's and the shin's
	if bone == "Head":
		return offset * NECK_STRETCH
	return offset


## Stretches a traveller's skeleton (AvatarSkeleton.build / Carved.rig) to the sprinter's
## proportions. Its skin keeps the traveller's bind poses, so the meshes follow; AvatarAnimator
## poses each bone from its rest, so every clip plays on the longer limbs.
static func stretch(sk: Skeleton3D) -> void:
	for b in AvatarSkeleton.bones():
		var i := sk.find_bone(b.name)
		if i >= 0:
			sk.set_bone_rest(i, Transform3D(Basis(), rest_offset(b.name, b.offset)))
	sk.reset_bone_poses()


## Every joint of the sprinter's skeleton at rest, in avatar space: {bone name: position}
## (AvatarSkeleton.bones()' `world`, stretched). Pure, for tests and the server's reach.
static func world_rest() -> Dictionary:
	var out := {}
	for b in AvatarSkeleton.bones():
		var off := rest_offset(b.name, b.offset)
		out[b.name] = off if b.parent < 0 else (out[AvatarSkeleton.bones()[b.parent].name] as Vector3) + off
	return out


## A posable sprinter (a Carved rig, "Skeleton" with its "Mesh"), stretched and dressed: the
## realistic body goes on as soon as RealBody's thread has built it.
static func rig(variant: int, sync := false) -> Skeleton3D:
	var sk := Carved.rig(far_mesh(variant))
	stretch(sk)
	RealBody.dress(sk, style(variant), sync)
	return sk


## Starts building every sprinter body in the background (call once, like ZombaiFigures does
## for the walkers), so the first one at the treeline already has its near body.
static func prepare() -> void:
	for v in VARIANTS:
		RealBody.prepare(style(v))


## --- the stance ---

## Standing hunched and ready, `t` seconds alive, `sd` the side its head cocks to (+1 or -1):
## back bowed forward, the head pushed out and up to look ahead, knees bent with the weight on
## the balls of the feet, the long arms hanging in front of it with the fingers curled. A quick,
## shallow breath and a twitch now and then: never quite still.
static func stance(t: float, sd: float = 1.0) -> Dictionary:
	var breath := sin(t * 3.1)
	var twitch := maxf(0.0, sin(t * 0.9 + 1.3)) ** 8 # a sharp jerk of the head a few times a minute
	var p := AvatarClips.make({
		"root": Vector3(0.0, -0.07 + 0.006 * breath, 0.04),
		"Hips": Vector3(0.18, 0.0, 0.0),
		"Spine": Vector3(HUNCH * 0.5, 0.0, -0.03 * sd),
		"Chest": Vector3(HUNCH * 0.5 + 0.03 * breath, 0.0, 0.0),
		"Neck": Vector3(-0.32, 0.0, 0.0),
		"Head": Vector3(-0.38 + 0.08 * twitch, 0.12 * sd * twitch, 0.1 * sd),
		"arms": {"x": -0.42 - 0.03 * breath, "z": 0.1, "elbow": -0.38, "hand": -0.3},
		"legs": {"x": -0.52, "knee": 0.78, "flat": true},
	})
	return p


## --- its motion (client's "the sprinter on screen") ---

const LOPE_FROM := 1.2 ## m/s: below this it stands hunched (`stance`), above it lopes
const SWIPE_COCK := 0.6 ## share of the windup spent cocking the arm back: the tell
const SWIPE_HEAR := 70.0 ## m: its cry carries further than a walker's groan (45), so you hear it first
## How much faster a sprinter's stagger and fall play than a walker's: a fragile, light thing
## jolts back and goes over quick, not with a walker's heavy sag.
const QUICK := 1.6


## Stride cycles per metre at ground speed `speed`, so a planted foot holds still: the
## traveller's cadence over the speed, and fewer strides for legs LEG_STRETCH longer.
static func strides_per_metre(speed: float) -> float:
	var s := maxf(speed, 0.3)
	return AvatarClips.cadence(s) / s / LEG_STRETCH


## The lope at stride `phase` (0..1) and ground speed `speed` m/s, `t` seconds alive, `sd` its
## side: the traveller's own run in the legs (feet planted, no skating), and above the hips the
## hunch held low: back bowed, head pushed out and up to keep its eyes on you, the long arms
## swinging loose and low ahead of it with the elbows half open, never a sprinter's pumping
## fists. Standing still, it is its hunched `stance`.
static func lope(phase: float, speed: float, t: float, sd: float = 1.0) -> Dictionary:
	var go := smoothstep(0.0, LOPE_FROM, speed)
	var still := stance(t, sd)
	if go <= 0.0:
		return still
	var p := AvatarClips.gait(phase, speed)
	var sway := sin(TAU * phase) # +1 as the left foot comes through
	var run := AvatarClips.run_amount(speed)
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, -0.05, 0.0)
	p["Hips"] = (p.get("Hips", Vector3.ZERO) as Vector3) + Vector3(0.14, 0.0, 0.0)
	p["Spine"] = Vector3(HUNCH * 0.55, 0.12 * sway, -0.03 * sd)
	p["Chest"] = Vector3(HUNCH * 0.45, 0.1 * sway, 0.0)
	p["Neck"] = Vector3(-0.3, -0.06 * sway, 0.0)
	p["Head"] = Vector3(-0.34 - 0.05 * run, 0.05 * sd, 0.08 * sd)
	for s in AvatarClips.SIDES:
		var fwd := sway if s == "Right" else -sway # against its own leg, like the traveller
		p[s + "UpperArm"] = Vector3(-0.5 + lerpf(0.35, 0.6, run) * fwd, 0.0, AvatarClips.side(s) * 0.12)
		p[s + "LowerArm"] = Vector3(-0.45 - 0.2 * maxf(fwd, 0.0), 0.0, 0.0)
		p[s + "Hand"] = Vector3(-0.35, 0.0, 0.0) # fingers curled
	return AvatarClips.blend(still, p, go)


## The swipe's windup, `k` 0..1 (0: it just started, 1: the blow lands), `sd` its side. Short
## and readable: its reaching arm (the walker's, by side) cocks back and up over the first
## SWIPE_COCK, the shoulders coil away and it drops low on bent knees; then the arm rakes across
## and down in front of it as the body unwinds and lunges. At k 1 the arm is through, ahead and
## low: the follow-through it holds while it recovers.
static func swipe(k: float, sd: float = 1.0) -> Dictionary:
	var cock := smoothstep(0.0, SWIPE_COCK, k)
	var rake := smoothstep(SWIPE_COCK, 1.0, k)
	var arm := "Left" if sd > 0.0 else "Right"
	var other := "Right" if sd > 0.0 else "Left"
	var coil := 0.3 * cock * (1.0 - rake) - 0.3 * rake # shoulders turn away, then through
	var p := AvatarClips.make({
		"root": Vector3(0.0, -0.08 - 0.05 * cock + 0.02 * rake, 0.05 + 0.3 * rake),
		"Hips": Vector3(0.28 + 0.06 * rake, coil * 0.3 * sd, 0.0),
		"Spine": Vector3(HUNCH * 0.55 + 0.1 * cock + 0.1 * rake, coil * 0.5 * sd, -0.04 * sd),
		"Chest": Vector3(HUNCH * 0.5 + 0.06 * cock + 0.06 * rake, coil * 0.5 * sd, 0.0),
		"Neck": Vector3(-0.3, -coil * 0.4 * sd, 0.0),
		"Head": Vector3(-0.36, -coil * 0.4 * sd, 0.05 * sd),
		"legLeft": {"x": -0.55 - 0.15 * rake, "knee": 0.8 + 0.1 * cock, "flat": true},
		"legRight": {"x": -0.3 + 0.25 * rake, "knee": 0.7, "flat": true},
	})
	var side := AvatarClips.side(arm)
	# Cocked: the upper arm up and back past the head, the elbow bent hard. Raked: forward,
	# across the body and low, the arm nearly straight.
	p[arm + "UpperArm"] = Vector3(lerpf(lerpf(-0.45, -2.3, cock), -0.7, rake), 0.0,
		side * lerpf(lerpf(0.12, 0.55, cock), -0.25, rake))
	p[arm + "LowerArm"] = Vector3(lerpf(lerpf(-0.4, -1.5, cock), -0.2, rake), 0.0, 0.0)
	p[arm + "Hand"] = Vector3(-0.4, 0.0, 0.0)
	# The other arm hangs forward for balance.
	p[other + "UpperArm"] = Vector3(-0.55 + 0.2 * rake, 0.0, AvatarClips.side(other) * 0.15)
	p[other + "LowerArm"] = Vector3(-0.5, 0.0, 0.0)
	p[other + "Hand"] = Vector3(-0.3, 0.0, 0.0)
	return p
