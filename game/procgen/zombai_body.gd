class_name ZombaiBody
## The Zombai walker's body and its motion, all procedural (CLAUDE.md hard rule 3). The
## kingdom's dead were people, so a walker is built on the traveller's own body and skeleton
## (AvatarBuilder, AvatarSkeleton): the same real proportions, then drained. Ash-grey flesh,
## sunken dark eyes, the clothes they died in gone dull and colourless, and no pack: they carry
## nothing. Grounded, not a cartoon ghoul (art bible sections 0 and 11; vision, "readable": the
## Zombai grey and ash-cold, the living warm).
##
## The poses are AvatarClips poses (bone -> Euler, plus "root_pos"), pure functions of time,
## so tests check them headless:
## - shamble(phase, speed, t): the traveller's walk with the weight gone wrong. Hunched over,
##   head lolled to one side, one arm half reaching ahead and the other hanging dead, a hitch
##   in the step.
## - grab(k): the telegraph, `k` 0..1 through the windup. Both arms come up and forward to
##   reach for you, the body leans in; at the very end it lunges. This is the cue to step back
##   or hit first, so it reads from behind the player's shoulder at 15 m.
## - slam(k): the brute's blow, `k` 0..1 through its long windup: both arms high overhead,
##   then driven down into the ground as it pitches forward.
## - crawl(phase, speed, t) and ankle_grab(k): the crawler, a walker that lost its legs in a
##   fall, hauling itself on arm over arm and lunging for your ankles.
## - stagger(t): a heavy blow rocks it back on its heels and it sags forward again.
## - stumble(t): its feet go from under it and it catches itself: a lurch forward, arms flung
##   out, a hop on the bad leg, and it shambles on (Gloam.STUMBLE_SECONDS).
## - trip(t): it goes over face first (a foot catches, it pitches forward, arms out, hits the
##   ground and skids), lies a beat clawing at the dirt, then pushes up onto its knees, gets a
##   foot under it and stands (Gloam.TRIP_FALL, TRIP_LIE, TRIP_GETUP).
## - fall(t): put down for good. It folds and goes over (the traveller's knock-down, without
##   the breathing), then lies still.

const VARIANTS := 4 ## distinct bodies built once; walker id picks one
const HUNCH := 0.32 ## rad the spine and chest pitch forward between them
const LOLL := 0.28 ## rad the head hangs to one side
const LUMBER_SINK := 0.045 ## m the brute sinks onto each leg as its weight comes over it (lumber)
const LUMBER_ROLL := 0.12 ## rad its shoulders roll against the stride
const LUMBER_SWING := 0.3 ## rad its hanging arms swing with the step
const HEAVE_RATE := 1.8 ## rad/s: a standing brute's deep breath, one every 3.5 s or so
const HEAVE := 0.09 ## rad its chest swells and straightens on each, at most
const SPOT := 0.8 ## seconds a Zombai's jolt lasts when it first sees you (spot)
const TWITCH := 0.35 ## seconds a dead nerve's twitch lasts (twitch)
const TWITCH_EVERY := 3.5 ## seconds in each window that may hold one twitch
const TWITCH_CHANCE := 6 ## in 10: the share of windows that do
const STAGGER := 0.7 ## seconds a stagger plays (Gloam.STAGGER_SECONDS)
const FALL := AvatarClips.KNOCKDOWN ## seconds to go over


## The flesh tone of a walker: Palette.COLD_ASH pulled toward weathered stone, one of a few
## shades by variant, never green.
static func flesh(variant: int) -> Color:
	var base := Palette.COLD_ASH.lerp(Palette.ROCK, 0.45)
	return base.darkened(0.06 * float(variant % 3)).lerp(Palette.FIRE_ASH, 0.1 * float(variant % 2))


## What the dead wear: the living colour drained out and darkened, with a little cold ash in it.
static func drained(c: Color) -> Color:
	var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var grey := Color(lum, lum, lum)
	return c.lerp(grey, 0.65).darkened(0.28).lerp(Palette.COLD_ASH.darkened(0.45), 0.15)


## The parts of walker body `variant` (AvatarBuilder.parts' format, ready for
## AvatarSkeleton.skin_parts): a traveller's body, its skin turned to ash, its eyes dark
## hollows, its cloth drained, its pack and bedroll gone.
static func parts(variant: int) -> Array:
	var seed := 90210 + variant * 7919
	var src := AvatarBuilder.parts(seed)
	var skin: Color = src[1].color # index 1 is always the head
	var ash := flesh(variant)
	var out: Array = []
	for p in src:
		var q: Dictionary = p.duplicate()
		var c: Color = p.color
		if p.limb == "" and (p.pos as Vector3).z < AvatarSkeleton.BACK_FROM:
			continue # the pack and the bedroll: they carry nothing
		if _near(c, skin.darkened(0.5)):
			q.color = Palette.SOOT.lerp(Palette.SMOULDER, 0.08) # sunken eyes, the faintest ember of what's left
		elif _near(c, skin) or _near(c, skin.darkened(0.06)) or _near(c, skin.darkened(0.04)):
			q.color = ash if _near(c, skin) else ash.darkened(0.08)
		else:
			q.color = drained(c)
		out.append(q)
	return out


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.004


## The skinned mesh for body `variant` (AvatarSkeleton.rig_mesh turns it into a posable walker).
static func mesh(variant: int) -> ArrayMesh:
	return AvatarSkeleton.skin_parts(parts(variant), AvatarBuilder.LIMB_PIVOTS, AvatarBuilder.PART_AO)


## Which body a walker wears, and how tall it stands, from its id: steady for as long as it's in view.
static func variant_of(id: int) -> int:
	return posmod(id * 7 + 3, VARIANTS)


static func size_of(id: int) -> float:
	return 0.94 + 0.1 * fposmod(float(id) * 0.6180339, 1.0)


## Which side a walker's head lolls to and which arm reaches: +1 or -1 from its id.
static func lean_side(id: int) -> float:
	return 1.0 if id % 2 == 0 else -1.0


## --- poses ---

## The speed the shamble's legs are drawn at for ground speed `speed`: a dragging,
## short-stepped walk, never a run.
static func leg_speed(speed: float) -> float:
	return minf(speed, 2.2) * 0.8


## Stride cycles per metre walked at ground speed `speed`, so a planted foot holds still on the
## ground: the gait's own cadence over the leg speed. A faster walker takes quicker short steps
## instead of its feet skating back along the grass.
static func strides_per_metre(speed: float) -> float:
	var s := maxf(leg_speed(speed), 0.3)
	return AvatarClips.cadence(s) / s


## The shamble at stride `phase` (0..1) and ground speed `speed` m/s, `t` seconds alive.
static func shamble(phase: float, speed: float, t: float, sd: float = 1.0) -> Dictionary:
	# The traveller's own gait, slowed in the legs (a dragging, short-stepped walk) ...
	var p := AvatarClips.gait(phase, leg_speed(speed))
	var sway := sin(TAU * phase) # +1 as the left foot comes through
	var hitch := maxf(0.0, sin(TAU * phase + 0.6)) # the bad leg: a lurch once a stride
	var go := clampf(speed / 0.8, 0.0, 1.0)
	var breath := sin(t * 1.3)
	# ... and everything above the hips gone wrong.
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, -0.05 - 0.03 * hitch * go, 0.0)
	p["Hips"] = (p.get("Hips", Vector3.ZERO) as Vector3) + Vector3(0.08, 0.0, 0.06 * sway * go * sd)
	p["Spine"] = Vector3(HUNCH * 0.55 + 0.04 * hitch * go, 0.06 * sway * go, -0.05 * sd)
	p["Chest"] = Vector3(HUNCH * 0.45 + 0.02 * breath, 0.05 * sway * go, -0.04 * sd)
	p["Neck"] = Vector3(-0.1, 0.1 * sd, 0.0)
	p["Head"] = Vector3(-0.12 + 0.05 * sin(t * 0.7), 0.15 * sd, LOLL * sd + 0.05 * sway * go)
	# The reaching arm hangs half forward, swaying with the stride; the other hangs dead.
	var reach := "Left" if sd > 0.0 else "Right"
	var dead := "Right" if sd > 0.0 else "Left"
	p[reach + "UpperArm"] = Vector3(-0.75 + 0.12 * sway * go, 0.0, AvatarClips.side(reach) * 0.12)
	p[reach + "LowerArm"] = Vector3(-0.35 - 0.05 * breath, 0.0, 0.0)
	p[reach + "Hand"] = Vector3(-0.1, 0.0, 0.0)
	p[dead + "UpperArm"] = Vector3(0.05 - 0.18 * sway * go, 0.0, AvatarClips.side(dead) * 0.06)
	p[dead + "LowerArm"] = Vector3(-0.08, 0.0, 0.0)
	p[dead + "Hand"] = Vector3(0.1, 0.0, 0.0)
	return p


## The brute's heavy walk (Gloam's heavy kind): the shamble with the weight in it. It sinks onto
## each leg in turn, its shoulders roll and swing against the stride, and both arms hang forward
## and out from the bulk, swinging with the step: no reaching arm, nothing dead about the swing.
static func lumber(phase: float, speed: float, t: float, sd: float = 1.0) -> Dictionary:
	var p := shamble(phase, speed, t, sd)
	var sway := sin(TAU * phase)
	var go := clampf(speed / 0.8, 0.0, 1.0)
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, -LUMBER_SINK * (0.4 + absf(sway) * go), 0.0)
	var chest: Vector3 = p["Chest"]
	p["Chest"] = Vector3(chest.x, chest.y + LUMBER_ROLL * 0.8 * sway * go, chest.z - LUMBER_ROLL * sway * go)
	for arm in ["Left", "Right"]:
		var s := AvatarClips.side(arm)
		var swing := sway * s * go # back as its own side's foot comes through, forward as it trails
		p[arm + "UpperArm"] = Vector3(-0.28 + LUMBER_SWING * swing, 0.0, s * 0.26)
		p[arm + "LowerArm"] = Vector3(-0.42 - 0.08 * maxf(swing, 0.0), 0.0, 0.0)
		p[arm + "Hand"] = Vector3(-0.15, 0.0, 0.0)
	_heave(p, t, 1.0 - go)
	return p


## A standing brute breathes like a bellows (`still` 0..1, how stopped it is): each deep breath
## in straightens its back, swells the chest, spreads the shoulders and lifts the head; then it
## all sags out slower than it came in.
static func _heave(p: Dictionary, t: float, still: float) -> void:
	if still <= 0.0:
		return
	var br := sin(t * HEAVE_RATE)
	var inn := pow(maxf(br, 0.0), 0.7) * still # the gasp in is quick and full
	var out := maxf(-br, 0.0) * still
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, 0.012 * inn, 0.0)
	p["Spine"] = (p["Spine"] as Vector3) + Vector3(-HEAVE * 0.6 * inn + 0.03 * out, 0.0, 0.0)
	p["Chest"] = (p["Chest"] as Vector3) + Vector3(-HEAVE * inn + 0.04 * out, 0.0, 0.0)
	p["Head"] = (p["Head"] as Vector3) + Vector3(-0.12 * inn + 0.06 * out, 0.0, 0.0)
	for arm in ["Left", "Right"]:
		var s := AvatarClips.side(arm)
		p[arm + "UpperArm"] = (p[arm + "UpperArm"] as Vector3) + Vector3(0.0, 0.0, s * 0.07 * inn)


## The jolt of a Zombai that has just seen you (`s` seconds since, SPOT long): its head snaps
## up and round, its back rears and its arms fling up and out, then it drops back into the
## hunt. Laid over whatever it was doing; nothing after SPOT.
static func spot(p: Dictionary, s: float, sd: float = 1.0) -> void:
	if s < 0.0 or s >= SPOT:
		return
	var k := smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.25, SPOT, s))
	p.root_pos = (p.get("root_pos", Vector3.ZERO) as Vector3) + Vector3(0.0, 0.03 * k, 0.0)
	p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) + Vector3(-0.25 * k, 0.0, 0.0)
	p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(-0.15 * k, 0.0, 0.0)
	p["Neck"] = (p.get("Neck", Vector3.ZERO) as Vector3) + Vector3(-0.1 * k, 0.0, 0.0)
	p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(-0.35 * k, 0.0, -0.15 * sd * k) # the loll straightens
	for arm in ["Left", "Right"]:
		var a := AvatarClips.side(arm)
		p[arm + "UpperArm"] = (p.get(arm + "UpperArm", Vector3.ZERO) as Vector3) + Vector3(-0.4 * k, 0.0, a * 0.18 * k)
		p[arm + "LowerArm"] = (p.get(arm + "LowerArm", Vector3.ZERO) as Vector3) + Vector3(-0.3 * k, 0.0, 0.0)


## A dead nerve firing (`t` seconds alive, `id` the walker): now and then an unaware Zombai's
## head jerks round or a shoulder hitches up, sharp in and gone in TWITCH. Each TWITCH_EVERY
## window holds one twitch or none (TWITCH_CHANCE in 10), at a moment and on a side the walker's
## id and the window pick, so no two walkers twitch together. Laid over whatever it was doing.
static func twitch(p: Dictionary, t: float, id: int, sd: float = 1.0) -> void:
	var k := twitch_k(t, id)
	if k <= 0.0:
		return
	var h := _twitch_hash(id, floori(t / TWITCH_EVERY))
	var dir := 1.0 if (h >> 14) & 1 == 1 else -1.0
	if (h >> 15) & 1 == 1:
		# the head jerks round and down to one side, the neck with it
		p["Neck"] = (p.get("Neck", Vector3.ZERO) as Vector3) + Vector3(0.08 * k, 0.22 * dir * k, 0.0)
		p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(0.18 * k, 0.45 * dir * k, 0.3 * dir * k)
	else:
		# a shoulder hitches up, the arm on that side jerking out, the head ducking from it
		var arm := "Left" if dir > 0.0 else "Right"
		p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(0.0, 0.0, 0.15 * dir * k)
		p[arm + "UpperArm"] = (p.get(arm + "UpperArm", Vector3.ZERO) as Vector3) + Vector3(-0.2 * k, 0.0, AvatarClips.side(arm) * 0.45 * k)
		p[arm + "LowerArm"] = (p.get(arm + "LowerArm", Vector3.ZERO) as Vector3) + Vector3(-0.3 * k, 0.0, 0.0)
		p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(0.0, 0.0, -0.2 * dir * k)


## How far into a twitch walker `id` is at `t`: 0 with none, up to 1 at its sharpest.
static func twitch_k(t: float, id: int) -> float:
	var n := floori(t / TWITCH_EVERY)
	var h := _twitch_hash(id, n)
	if h % 10 >= TWITCH_CHANCE:
		return 0.0
	var at := float(n) * TWITCH_EVERY + float((h >> 4) % 1000) / 1000.0 * (TWITCH_EVERY - TWITCH)
	var s := t - at
	if s < 0.0 or s >= TWITCH:
		return 0.0
	return smoothstep(0.0, 0.04, s) * (1.0 - smoothstep(0.08, TWITCH, s))


static func _twitch_hash(id: int, n: int) -> int:
	return absi(hash(id * 7919 + n * 104729 + 17))


## The grab's windup, `k` 0..1 (0: it just started, 1: the grab closes). Both arms rise to
## reach straight at you by halfway, the body leans in, and the last fifth is the lunge.
static func grab(k: float, sd: float = 1.0) -> Dictionary:
	var up := smoothstep(0.0, 0.5, k)
	var lunge := smoothstep(0.8, 1.0, k)
	var p := AvatarClips.make({
		"root": Vector3(0.0, -0.08 - 0.06 * lunge, 0.22 * lunge),
		"Hips": Vector3(0.1 + 0.12 * lunge, 0.0, 0.0),
		"Spine": Vector3(HUNCH * 0.4 + 0.1 * lunge, 0.0, -0.03 * sd),
		"Chest": Vector3(HUNCH * 0.3 + 0.08 * lunge, 0.0, 0.0),
		"Neck": Vector3(-0.15 * up, 0.0, 0.0),
		"Head": Vector3(-0.2 * up, 0.05 * sd, LOLL * sd * (1.0 - 0.7 * up)),
		"arms": {"x": lerpf(-0.4, -1.5, up) - 0.1 * lunge, "z": lerpf(0.08, 0.14, up), "elbow": lerpf(-0.4, -0.15, up) + 0.1 * lunge, "hand": -0.2 * up},
		"legLeft": {"x": -0.25 - 0.2 * lunge, "knee": 0.35 + 0.15 * lunge, "flat": true},
		"legRight": {"x": 0.12, "knee": 0.2, "flat": true},
	})
	return p


## The brute's slam (Gloam.KINDS.brute), `k` 0..1 through its long windup: both arms climb
## high over its head as it rears back (SLAM_RAISE of the windup: the tell you read from across
## the clearing), hang there a beat, then come down together as it pitches forward over its
## front foot and drives them into the ground at the very end (SLAM_DROP on). slam(1.0) is
## where it ends, bent double: the long recovery you punish.
const SLAM_RAISE := 0.7
const SLAM_DROP := 0.86
static func slam(k: float, sd: float = 1.0) -> Dictionary:
	var up := smoothstep(0.0, SLAM_RAISE, k)
	var down := smoothstep(SLAM_DROP, 1.0, k)
	var rear := up * (1.0 - down)
	return AvatarClips.make({
		"root": Vector3(0.0, -0.06 - 0.16 * down, -0.06 * rear + 0.3 * down),
		"Hips": Vector3(0.06 - 0.12 * rear + 0.3 * down, 0.0, 0.0),
		"Spine": Vector3(HUNCH * 0.4 - 0.22 * rear + 0.42 * down, 0.0, -0.03 * sd),
		"Chest": Vector3(HUNCH * 0.3 - 0.14 * rear + 0.3 * down, 0.0, 0.0),
		"Neck": Vector3(-0.2 * rear + 0.1 * down, 0.0, 0.0),
		"Head": Vector3(-0.25 * rear - 0.1 * down, 0.04 * sd, LOLL * sd * (1.0 - 0.8 * up)),
		"arms": {"x": lerpf(lerpf(-0.35, -2.75, up), -0.55, down), "z": lerpf(0.1, 0.2, up) - 0.12 * down,
			"elbow": lerpf(lerpf(-0.35, -0.75, up), -0.12, down), "hand": -0.25 * up},
		"legLeft": {"x": -0.3 - 0.25 * down, "knee": 0.35 + 0.3 * down, "flat": true},
		"legRight": {"x": 0.18 + 0.08 * down, "knee": 0.25 + 0.1 * down, "flat": true},
	})


## The crawler (Gloam's "crawler": a walker whose legs went in a bad fall) dragging itself on,
## face down: arm over arm, each hand reaching out ahead and hauling the body after it, the
## head up and turned to you, the dead legs trailing. `phase` 0..1 is one full haul of both
## arms (CRAWL_PULLS_PER_METRE); `speed` m/s fades the haul to the prone claw at rest.
const CRAWL_PULLS_PER_METRE := 0.9
static func crawl(phase: float, speed: float, t: float, sd: float = 1.0) -> Dictionary:
	var p := prone(t, sd)
	var go := clampf(speed / 0.6, 0.0, 1.0)
	if go <= 0.0:
		return p
	for i in 2:
		var arm := "Left" if i == 0 else "Right"
		var s := sin(TAU * (phase + 0.5 * float(i)))
		var c := cos(TAU * (phase + 0.5 * float(i)))
		var reach := Vector3(-2.65 + 0.55 * (1.0 - s) * 0.5, 0.0, AvatarClips.side(arm) * (0.45 + 0.2 * maxf(c, 0.0)))
		var elbow := Vector3(-0.2 - 0.9 * (1.0 + s) * 0.25, 0.0, 0.0)
		p[arm + "UpperArm"] = (p[arm + "UpperArm"] as Vector3).lerp(reach, go)
		p[arm + "LowerArm"] = (p[arm + "LowerArm"] as Vector3).lerp(elbow, go)
	var heave := sin(TAU * phase * 2.0)
	p["Chest"] = (p["Chest"] as Vector3) + Vector3(0.0, 0.08 * heave * go, 0.05 * heave * go)
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, 0.03 * absf(heave) * go, 0.0)
	return p


## The crawler's lunge for your ankles, `k` 0..1 through its windup: it rears up on one
## arm, the other drawn back, then throws itself forward and claws low at the very end.
static func ankle_grab(k: float, sd: float = 1.0) -> Dictionary:
	var p := prone(0.0, sd)
	var rear := smoothstep(0.0, 0.6, k)
	var lunge := smoothstep(0.8, 1.0, k)
	var prop := "Right" if sd > 0.0 else "Left"
	var claw := "Left" if sd > 0.0 else "Right"
	p.root_pos = (p.root_pos as Vector3) + Vector3(0.0, 0.12 * rear * (1.0 - lunge), 0.25 * lunge)
	p["Spine"] = (p["Spine"] as Vector3) + Vector3(-0.3 * rear * (1.0 - lunge), 0.0, 0.0)
	p["Neck"] = (p["Neck"] as Vector3) + Vector3(-0.15 * rear, 0.0, 0.0)
	p[prop + "UpperArm"] = Vector3(-1.4, 0.0, AvatarClips.side(prop) * 0.35)
	p[prop + "LowerArm"] = Vector3(-0.6 * rear, 0.0, 0.0)
	p[claw + "UpperArm"] = Vector3(lerpf(lerpf(-2.4, -1.6, rear), -2.9, lunge), 0.0, AvatarClips.side(claw) * 0.5)
	p[claw + "LowerArm"] = Vector3(lerpf(-1.2 * rear, -0.1, lunge), 0.0, 0.0)
	return p


## Rocked back by a heavy blow, `t` seconds in (STAGGER long), then sagging back into the hunch.
## `push` (ZombaiView.push: the blow's way in its own frame, x to its left, y back; Knockback) says
## which way it was knocked: zero rocks it straight back with its own lean (`sd`), as before the
## knock; otherwise it goes with the blow (knocked).
static func stagger(t: float, sd: float = 1.0, push: Vector2 = Vector2.ZERO) -> Dictionary:
	if push.length() > 0.01:
		return knocked(t, push, sd)
	var rocked := AvatarClips.make({
		"root": Vector3(0.0, -0.06, -0.16),
		"Hips": Vector3(-0.15, 0.0, 0.06 * sd), "Spine": Vector3(-0.25, 0.12 * sd, 0.0), "Chest": Vector3(-0.2, 0.08 * sd, 0.0),
		"Neck": Vector3(-0.2, 0.0, 0.0), "Head": Vector3(-0.35, 0.2 * sd, 0.15 * sd),
		"armLeft": {"x": -0.3, "z": 0.7, "elbow": -0.4}, "armRight": {"x": -0.2, "z": 0.85, "elbow": -0.3},
		"legLeft": {"x": -0.3, "knee": 0.45, "flat": true}, "legRight": {"x": 0.2, "knee": 0.25, "flat": true},
	})
	var back := shamble(0.0, 0.0, t, sd)
	return AvatarClips.timeline([[0.0, back], [0.12, rocked, "out"], [STAGGER, back, "smooth"]], t)


## The most a heavy blow's heft (Knockback.HEFT) deepens the knocked reel.
const KNOCK_DEEPEST := 1.3


## Knocked by a blow along `push` (its own frame: x to its left, y back; its length the weapon's
## heft), `t` seconds in (STAGGER long), then sagging back into the hunch (owner, 2026-12-18: "if i
## hit the zombie on the left side of the head with a sledgehammer it should get knocked right").
## The head takes it first: it whips round and over the way it was knocked, the chest and spine
## follow and bend that way while the hips lag, the arm on that side flings out for balance and
## that leg steps out to catch it. Struck from in front it rocks back as well; from behind it is
## thrown forward instead. A maul's heft throws it further over.
static func knocked(t: float, push: Vector2, sd: float = 1.0) -> Dictionary:
	var d := push.normalized()
	var k := clampf(push.length(), 1.0, KNOCK_DEEPEST)
	var s := d.x * k # + to its left
	var b := d.y * k # + back
	var out := "Left" if s > 0.0 else "Right"
	var other := "Right" if s > 0.0 else "Left"
	var a := absf(s)
	# Roll about z tips the top of a bone to -x (its right), turn about y faces it +x (its left).
	var rocked := AvatarClips.make({
		"root": Vector3(0.12 * s, -0.06 - 0.03 * a, -0.16 * b),
		"Hips": Vector3(-0.15 * b, 0.1 * s, 0.06 * s), "Spine": Vector3(-0.25 * b, 0.2 * s, -0.24 * s),
		"Chest": Vector3(-0.2 * b, 0.16 * s, -0.18 * s), "Neck": Vector3(-0.2 * b, 0.22 * s, -0.2 * s),
		"Head": Vector3(-0.35 * b, 0.45 * s, -0.35 * s + 0.04 * sd),
		"arm" + out: {"x": -0.35, "z": 0.75 + 0.45 * a, "elbow": -0.3},
		"arm" + other: {"x": -0.25 - 0.25 * a, "z": maxf(0.85 - 0.6 * a, 0.2), "elbow": -0.6},
		"leg" + out: {"x": -0.3 * b, "z": 0.22 * a, "knee": 0.35, "flat": true},
		"leg" + other: {"x": 0.2 * b, "knee": 0.3, "flat": true},
	})
	var back := shamble(0.0, 0.0, t, sd)
	return AvatarClips.timeline([[0.0, back], [0.12, rocked, "out"], [STAGGER, back, "smooth"]], t)


## Put down: goes over like a knocked-down traveller, then lies still (no breath: it's dead).
static func fall(t: float) -> Dictionary:
	if t < FALL:
		return AvatarClips.knockdown(t)
	var still := AvatarClips.lying(0.0)
	still["Spine"] = Vector3.ZERO
	still["Chest"] = Vector3.ZERO
	return still


## Its feet go from under it, `t` seconds in (Gloam.STUMBLE_SECONDS long): the bad foot
## catches, it lurches forward with its arms flung out, hops to catch itself and sags back into
## the hunch.
static func stumble(t: float, sd: float = 1.0) -> Dictionary:
	var bad := "Left" if sd > 0.0 else "Right"
	var good := "Right" if sd > 0.0 else "Left"
	var lurch := AvatarClips.make({
		"root": Vector3(0.0, -0.16, 0.18),
		"Hips": Vector3(0.45, 0.0, 0.08 * sd), "Spine": Vector3(0.35, -0.1 * sd, -0.08 * sd), "Chest": Vector3(0.2, 0.0, 0.0),
		"Neck": Vector3(-0.25, 0.0, 0.0), "Head": Vector3(-0.35, 0.1 * sd, 0.2 * sd),
		"arm" + bad: {"x": -1.3, "z": 0.7, "elbow": -0.3}, "arm" + good: {"x": -0.9, "z": 0.95, "elbow": -0.5},
		"leg" + bad: {"x": 0.55, "knee": 0.7, "foot": 0.4}, "leg" + good: {"x": -0.85, "knee": 0.75, "flat": true},
	})
	var catch_ := AvatarClips.make({
		"root": Vector3(0.0, -0.22, 0.1),
		"Hips": Vector3(0.3, 0.0, 0.04 * sd), "Spine": Vector3(0.4, 0.05 * sd, -0.05 * sd), "Chest": Vector3(0.25, 0.0, 0.0),
		"Neck": Vector3(-0.15, 0.0, 0.0), "Head": Vector3(-0.2, 0.12 * sd, LOLL * sd),
		"arm" + bad: {"x": -0.9, "z": 0.45, "elbow": -0.4}, "arm" + good: {"x": -0.5, "z": 0.5, "elbow": -0.3},
		"leg" + bad: {"x": -0.7, "knee": 0.9, "flat": true}, "leg" + good: {"x": -0.2, "knee": 0.6, "flat": true},
	})
	var walk := shamble(0.0, 0.0, t, sd)
	return AvatarClips.timeline([[0.0, walk], [0.2, lurch, "out"], [0.45, catch_, "smooth"], [0.8, walk, "smooth"]], t)


## Over face first and back up, `t` seconds in (Gloam.TRIP_SECONDS long). Times come from
## Gloam so the fall lands where the server stops its slide and the get-up ends as it walks.
static func trip(t: float, sd: float = 1.0) -> Dictionary:
	var fall := Gloam.TRIP_FALL
	var up_at := Gloam.TRIP_FALL + Gloam.TRIP_LIE
	if t < up_at:
		if t < fall:
			return AvatarClips.timeline(_trip_keys(sd), t)
		return prone(t - fall, sd)
	return AvatarClips.timeline(_getup_keys(sd), t - up_at)


static func _trip_keys(sd: float) -> Array:
	var bad := "Left" if sd > 0.0 else "Right"
	var good := "Right" if sd > 0.0 else "Left"
	var caught := AvatarClips.make({
		"root": Vector3(0.0, -0.1, 0.15),
		"Hips": Vector3(0.4, 0.0, 0.05 * sd), "Spine": Vector3(0.3, 0.0, -0.05 * sd), "Chest": Vector3(0.2, 0.0, 0.0),
		"Neck": Vector3(-0.3, 0.0, 0.0), "Head": Vector3(-0.4, 0.1 * sd, 0.1 * sd),
		"arms": {"x": -1.25, "z": 0.55, "elbow": -0.25},
		"leg" + bad: {"x": 0.6, "knee": 0.9, "foot": 0.5}, "leg" + good: {"x": -0.55, "knee": 0.35, "flat": true},
	})
	var dive := AvatarClips.make({
		"root": Vector3(0.0, -0.45, 0.4),
		"Hips": Vector3(1.0, 0.0, 0.0), "Spine": Vector3(0.1, 0.0, 0.0), "Chest": Vector3(0.05, 0.0, 0.0),
		"Neck": Vector3(-0.4, 0.0, 0.0), "Head": Vector3(-0.45, 0.0, 0.0),
		"arms": {"x": -1.9, "z": 0.45, "elbow": -0.15, "hand": 0.3},
		"leg" + bad: {"x": -0.2, "knee": 1.1, "foot": 0.4}, "leg" + good: {"x": -0.8, "knee": 1.3, "foot": 0.3},
	})
	var impact := prone(0.0, sd)
	impact.root_pos = (impact.root_pos as Vector3) + Vector3(0.0, -0.03, 0.0)
	var bounce := prone(0.0, sd)
	bounce.root_pos = (bounce.root_pos as Vector3) + Vector3(0.0, 0.04, 0.0)
	bounce["Head"] = (bounce.get("Head", Vector3.ZERO) as Vector3) + Vector3(-0.25, 0.0, 0.0)
	var f := Gloam.TRIP_FALL
	return [[0.0, shamble(0.0, 0.0, 0.0, sd)], [f * 0.2, caught, "out"], [f * 0.55, dive, "in"],
		[f * 0.75, impact, "in"], [f * 0.88, bounce, "out"], [f, prone(0.0, sd), "smooth"]]


## Face down on the ground, `t` seconds after it landed: the head up off the dirt, the arms
## out ahead clawing slowly, one knee drawn up.
static func prone(t: float, sd: float = 1.0) -> Dictionary:
	var claw := sin(t * 5.0)
	var bad := "Left" if sd > 0.0 else "Right"
	var good := "Right" if sd > 0.0 else "Left"
	return AvatarClips.make({
		"root": Vector3(0.0, -0.84, 0.5),
		"Hips": Vector3(1.5, 0.0, 0.0), "Spine": Vector3(-0.05, 0.0, 0.05 * sd), "Chest": Vector3(-0.1, 0.0, 0.0),
		"Neck": Vector3(-0.35, 0.1 * sd, 0.0), "Head": Vector3(-0.45, 0.2 * sd, 0.1 * sd),
		"arm" + bad: {"x": -2.5 + 0.12 * claw, "z": 0.55, "elbow": -0.5 - 0.25 * claw, "hand": 0.4},
		"arm" + good: {"x": -2.2 - 0.1 * claw, "z": 0.75, "elbow": -0.8 + 0.2 * claw, "hand": 0.3},
		"leg" + bad: {"x": 0.05, "knee": 0.35, "foot": 0.6, "z": 0.1}, "leg" + good: {"x": -0.35, "knee": 0.6, "foot": 0.5, "z": 0.15},
	})


static func _getup_keys(sd: float) -> Array:
	var bad := "Left" if sd > 0.0 else "Right"
	var good := "Right" if sd > 0.0 else "Left"
	var push := AvatarClips.make({
		"root": Vector3(0.0, -0.6, 0.42),
		"Hips": Vector3(1.15, 0.0, 0.0), "Spine": Vector3(-0.3, 0.0, 0.0), "Chest": Vector3(-0.2, 0.0, 0.0),
		"Neck": Vector3(-0.2, 0.0, 0.0), "Head": Vector3(-0.25, 0.1 * sd, 0.1 * sd),
		"arms": {"x": -1.25, "z": 0.25, "elbow": -0.2, "hand": 1.0},
		"legs": {"x": -0.2, "knee": 0.5, "foot": 0.6},
	})
	var knees := AvatarClips.make({
		"root": Vector3(0.0, -0.55, 0.22),
		"Hips": Vector3(0.55, 0.0, 0.0), "Spine": Vector3(0.25, 0.0, 0.0), "Chest": Vector3(0.15, 0.0, 0.0),
		"Neck": Vector3(-0.2, 0.0, 0.0), "Head": Vector3(-0.2, 0.1 * sd, 0.15 * sd),
		"arms": {"x": -0.9, "z": 0.25, "elbow": -0.4, "hand": 0.6},
		"legs": {"x": -1.2, "knee": 1.95, "foot": 0.9},
	})
	var foot := AvatarClips.make({
		"root": Vector3(0.0, -0.45, 0.1),
		"Hips": Vector3(0.45, 0.0, 0.0), "Spine": Vector3(0.3, 0.0, -0.05 * sd), "Chest": Vector3(0.2, 0.0, 0.0),
		"Neck": Vector3(-0.15, 0.0, 0.0), "Head": Vector3(-0.15, 0.12 * sd, LOLL * sd),
		"arm" + good: {"x": -0.6, "z": 0.2, "elbow": -0.6, "hand": 0.2}, "arm" + bad: {"x": -0.35, "z": 0.3, "elbow": -0.3},
		"leg" + good: {"x": -1.85, "knee": 1.55, "flat": true}, "leg" + bad: {"x": -0.35, "knee": 1.8, "foot": 0.9},
	})
	var rise := AvatarClips.make({
		"root": Vector3(0.0, -0.18, 0.04),
		"Hips": Vector3(0.35, 0.0, 0.0), "Spine": Vector3(0.3, 0.0, -0.05 * sd), "Chest": Vector3(0.2, 0.0, 0.0),
		"Neck": Vector3(-0.1, 0.0, 0.0), "Head": Vector3(-0.12, 0.15 * sd, LOLL * sd),
		"arm" + good: {"x": -0.55, "z": 0.15, "elbow": -0.5}, "arm" + bad: {"x": 0.0, "z": 0.1, "elbow": -0.1},
		"leg" + good: {"x": -1.15, "knee": 1.05, "flat": true}, "leg" + bad: {"x": -0.2, "knee": 0.55, "flat": true},
	})
	var g := Gloam.TRIP_GETUP
	return [[0.0, prone(Gloam.TRIP_LIE, sd)], [g * 0.25, push, "smooth"], [g * 0.5, knees, "smooth"],
		[g * 0.7, foot, "smooth"], [g * 0.88, rise, "smooth"], [g, shamble(0.0, 0.0, 0.0, sd), "out"]]
