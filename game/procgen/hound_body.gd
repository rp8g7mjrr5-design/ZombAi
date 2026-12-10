class_name HoundBody
## The Zombai hound's figure and motion, all procedural (CLAUDE.md hard rule 3): gameplay's
## hound pack (Gloam.KINDS.hound, combat plan milestone 2). The kingdom's hunting dogs, dead
## with their masters: a lean, long-legged hound gone grey and hollow, the ribs showing through
## a drained coat, the head carried low. Grounded, not a hellhound: no glow, no spikes, real
## proportions (a big lurcher, about 0.7 m at the shoulder; art bible sections 0 and 11).
##
## How it draws: a few low-poly primitives merged into three meshes on the shared `solid`
## material (Grazers' way): the body, the head (its own node so the bite can thrust it), and
## one leg used four times. Per hound: six MeshInstance3D nodes, under 1k triangles in all.
##
## Motion (`pose`): pure maths, so tests check it headless. A loping gallop whose stride
## follows the ground it really covers (STRIDE metres a cycle), the body rocking with it; the
## head carried low and forward while it circles; the bite's tell (`k` 0..1): it crouches back
## on its haunches, head down, then springs, head thrust forward and up; a heavy blow rolls it;
## put down, it lies on its side.

const SHOULDER := 0.7
const HIPS := [Vector3(0.11, 0.62, 0.34), Vector3(-0.11, 0.62, 0.34),
	Vector3(0.10, 0.62, -0.34), Vector3(-0.10, 0.62, -0.34)] ## front left, front right, back left, back right
const LEG_LENGTH := 0.62
const NECK := Vector3(0.0, 0.72, 0.42) ## where the head node turns
const STRIDE := 1.9 ## metres per gallop cycle
const HIND_THIGH := 0.24 ## m hip to stifle, angled forward HIND_STIFLE
const HIND_SHIN := 0.24 ## m stifle to hock, angled back HIND_HOCK
const HIND_CANNON := 0.18 ## m hock to paw, near upright
const HIND_STIFLE := 0.35 ## rad the thigh reaches forward of straight down
const HIND_HOCK := 0.6 ## rad the shin runs back to the hock
const HIND_CANNON_TILT := 0.15 ## rad the hock bone leans forward to the paw
const TAIL_ROOT := Vector3(0, 0.7, -0.4) ## where the tail leaves the rump
const TAIL_LENGTH := 0.4 ## m, root to tip
const TAIL_BENDS := [0.55, 1.05, 1.35] ## each third's angle down from straight back (rad): it droops and hangs
const SNIFF_BOUT := 7.0 ## seconds: a standing hound's nose-down cast about, then a listen, then again
const SNIFF_PITCH := 1.05 ## rad the head drops to work the ground
const SNIFF_SWEEP := 0.45 ## rad the nose casts left and right
const LISTEN_PITCH := -0.15 ## rad: the head snapped up, listening
const PRICK_RANGE := 18.0 ## m: a traveller running nearer than this, an unaware hound hears
const PRICK_SPEED := 3.2 ## m/s on the feet that is loud enough (a run, not a walk)
const PRICK_IN := 6.0 ## 1/s: the head comes up fast
const PRICK_HOLD := 2.5 ## seconds it keeps listening after the noise stops
const PRICK_TURN := 0.9 ## rad its head turns towards the noise, at most
const COAT := Palette.HOUND_COAT
const DARK := Palette.HOUND_DARK
const BONE := Palette.HOUND_BONE


## Every piece as {layer, shape, size, color, pos, rot, ao}, in Grazers.pieces' shapes.
static func pieces() -> Array:
	var out: Array = []
	# Body: a deep chest tapering to a tucked waist, the ribs and spine ridge, a thin tail.
	out.append(_pc("body", "sphere", Vector3(0.15, 0.17, 0.26), COAT, Vector3(0, 0.66, 0.2), Vector3.ZERO, 0.6))
	out.append(_pc("body", "sphere", Vector3(0.11, 0.12, 0.24), COAT, Vector3(0, 0.66, -0.2), Vector3.ZERO, 0.6))
	out.append(_pc("body", "sphere", Vector3(0.12, 0.08, 0.16), DARK, Vector3(0, 0.6, -0.02), Vector3.ZERO, 0.4))
	for i in 4:
		var z := 0.3 - 0.08 * float(i)
		out.append(_pc("body", "box", Vector3(0.155, 0.012, 0.014), BONE, Vector3(0, 0.62, z), Vector3(0, 0, 0), 0.7))
	out.append(_pc("body", "box", Vector3(0.025, 0.02, 0.34), BONE, Vector3(0, 0.8, 0.0), Vector3(0.05, 0, 0), 0.7))
	# The tail: hung low and curving down off the rump, a dead dog's, not held out stiff.
	var a := TAIL_ROOT
	for i in TAIL_BENDS.size():
		var ang: float = TAIL_BENDS[i] # rad from straight back, toward straight down
		var seg := TAIL_LENGTH / float(TAIL_BENDS.size())
		var b := a + Vector3(0, -sin(ang), -cos(ang)) * seg
		var r0 := lerpf(0.026, 0.01, float(i) / TAIL_BENDS.size())
		var r1 := lerpf(0.026, 0.01, float(i + 1) / TAIL_BENDS.size())
		# a "cyl" runs along +Y: tip it over about X so +Y points from b back up to a
		out.append(_pc("body", "cyl", Vector3(r0, r1, seg + 0.01), COAT, (a + b) * 0.5, Vector3(PI * 0.5 - ang, 0, 0), 0.6))
		a = b
	# Neck (on the body), then the head on its own node: skull, long muzzle, ears laid back.
	out.append(_pc("body", "cyl", Vector3(0.07, 0.09, 0.3), COAT, Vector3(0, 0.74, 0.42), Vector3(1.0, 0, 0), 0.6))
	out.append(_pc("head", "sphere", Vector3(0.08, 0.08, 0.1), COAT, Vector3(0, 0.06, 0.1), Vector3.ZERO, 0.6))
	out.append(_pc("head", "box", Vector3(0.04, 0.04, 0.1), DARK, Vector3(0, 0.03, 0.24), Vector3(0.15, 0, 0), 0.5))
	out.append(_pc("head", "box", Vector3(0.03, 0.012, 0.08), BONE, Vector3(0, -0.01, 0.24), Vector3(0.1, 0, 0), 0.6))
	for sd in [-1.0, 1.0]:
		out.append(_pc("head", "cone", Vector3(0.035, 0.0, 0.09), DARK, Vector3(0.05 * sd, 0.12, 0.04), Vector3(-1.9, 0, 0.3 * sd), 0.5))
	# One leg: thigh, shin, paw, hanging down from its hip.
	out.append(_pc("leg", "cyl", Vector3(0.045, 0.03, 0.32), COAT, Vector3(0, -0.16, 0), Vector3.ZERO, 0.6))
	out.append(_pc("leg", "cyl", Vector3(0.025, 0.02, 0.3), COAT, Vector3(0, -0.45, -0.02), Vector3.ZERO, 0.6))
	out.append(_pc("leg", "sphere", Vector3(0.03, 0.025, 0.05), DARK, Vector3(0, -0.6, 0.02), Vector3.ZERO, 0.4))
	# A hind leg, a dog's and not a post: the thigh down and forward to the stifle, the shin
	# back to the hock, then the long hock bone near upright to the paw (HIND_* angles).
	var knee := Vector3(0, -HIND_THIGH * cos(HIND_STIFLE), HIND_THIGH * sin(HIND_STIFLE))
	var hock := knee + Vector3(0, -HIND_SHIN * cos(HIND_HOCK), -HIND_SHIN * sin(HIND_HOCK))
	var paw := hock + Vector3(0, -HIND_CANNON * cos(HIND_CANNON_TILT), HIND_CANNON * sin(HIND_CANNON_TILT))
	out.append(_pc("hind", "cyl", Vector3(0.055, 0.035, HIND_THIGH + 0.04), COAT, knee * 0.5, Vector3(-HIND_STIFLE, 0, 0), 0.6))
	out.append(_pc("hind", "cyl", Vector3(0.03, 0.022, HIND_SHIN), COAT, (knee + hock) * 0.5, Vector3(HIND_HOCK, 0, 0), 0.6))
	out.append(_pc("hind", "sphere", Vector3(0.026, 0.03, 0.03), BONE, hock, Vector3.ZERO, 0.7)) # the point of the hock, bare
	out.append(_pc("hind", "cyl", Vector3(0.02, 0.018, HIND_CANNON), COAT, (hock + paw) * 0.5, Vector3(-HIND_CANNON_TILT, 0, 0), 0.6))
	out.append(_pc("hind", "sphere", Vector3(0.03, 0.025, 0.05), DARK, paw + Vector3(0, -0.01, 0.02), Vector3.ZERO, 0.4))
	return out


static func _pc(layer: String, shape: String, size: Vector3, color: Color, pos: Vector3, rot: Vector3, ao: float) -> Dictionary:
	return {"layer": layer, "shape": shape, "size": size, "color": color, "pos": pos, "rot": rot, "ao": ao}


static var _mesh_cache: Dictionary = {}


## The baked meshes {body, head, leg, hind}, built once and shared by every hound.
static func meshes() -> Dictionary:
	if _mesh_cache.is_empty():
		var by_layer := {"body": [], "head": [], "leg": [], "hind": []}
		for p in pieces():
			by_layer[p.layer].append(p)
		for l in by_layer:
			_mesh_cache[l] = Grazers._merge(by_layer[l])
	return _mesh_cache


## Triangles one hound draws (body, head, four legs).
static func triangles() -> int:
	var m := meshes()
	var t := 0
	for l in ["body", "head", "leg", "leg", "hind", "hind"]:
		t += (m[l] as ArrayMesh).surface_get_array_index_len(0) / 3
	return t


## A hound's nodes: "Body" (holding "Head" at NECK) and four "Leg<i>" at HIPS, under one
## Node3D. Turn and place the returned node; `apply` poses its children.
static func build() -> Node3D:
	var m := meshes()
	var mat := Emberlight.material("solid")
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = m.body
	body.material_override = mat
	root.add_child(body)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = m.head
	head.material_override = mat
	head.position = NECK
	body.add_child(head)
	for i in HIPS.size():
		var leg := MeshInstance3D.new()
		leg.name = "Leg%d" % i
		leg.mesh = m.leg if i < 2 else m.hind # HIPS: fronts first
		leg.material_override = mat
		leg.position = HIPS[i]
		body.add_child(leg)
	return root


## The pose for a hound in view state `st` (ZombaiView's states): `phase` 0..1 through its
## gallop, `speed` m/s it really moves, `t` seconds alive, `k` 0..1 through a bite's tell,
## `since_hit` seconds since a heavy blow (INF: none), `since_down` seconds since put down
## (INF: standing). Returns {lift, pitch, roll, head_pitch, head_yaw, head_reach, legs: [4 angles]}:
## the body's rise (m), pitch and roll (rad), the head's pitch (+ nose down) and turn, the bite's
## thrust (m), each leg's swing about its hip (rad, + forward). Standing, it sniffs (`sniff`).
static func pose(st: String, phase: float, speed: float, t: float, k: float = 0.0, since_hit: float = INF, since_down: float = INF) -> Dictionary:
	var p := {"lift": 0.0, "pitch": 0.0, "roll": 0.0, "head_pitch": 0.35, "head_yaw": 0.0, "head_reach": 0.0, "legs": [0.0, 0.0, 0.0, 0.0]}
	if since_down < INF:
		var fall := smoothstep(0.0, 0.45, since_down)
		p.roll = 1.45 * fall
		p.lift = 0.1 * fall # rolled about its feet, the body comes down beside them
		p.head_pitch = 0.1
		p.legs = [0.3 * fall, 0.5 * fall, -0.2 * fall, 0.1 * fall]
		return p
	var run := clampf(speed / 4.0, 0.0, 1.0)
	var a := TAU * phase
	# A rotary gallop: fronts and backs each a pair a little out of step, backs half a cycle on.
	var still := 1.0 - smoothstep(0.2, 1.2, speed)
	var swing := 0.75 * run + 0.12 * (1.0 - run) * sin(t * 1.3) * (1.0 - still)
	p.legs = [swing * sin(a), swing * sin(a + 0.6), swing * sin(a + PI), swing * sin(a + PI + 0.6)]
	p.pitch = 0.08 * run * sin(a + 0.4)
	p.lift = 0.035 * run * absf(sin(a))
	p.head_pitch = lerpf(0.25, 0.5, run) + 0.06 * sin(a)
	if still > 0.0 and st in ["wander", "drawn"]: # unaware: a hunting hound keeps its eyes on you
		var sn := sniff(t)
		p.head_pitch = lerpf(float(p.head_pitch), float(sn.pitch), still)
		p.head_yaw = float(sn.yaw) * still
		p.pitch += float(sn.body) * still
	match st:
		"grab":
			var crouch := smoothstep(0.0, 0.7, k)
			var spring := smoothstep(0.75, 1.0, k)
			p.pitch = -0.22 * crouch * (1.0 - spring) + 0.12 * spring
			p.lift = -0.08 * crouch * (1.0 - spring) + 0.05 * spring
			p.head_pitch = 0.55 * (1.0 - spring) - 0.25 * spring
			p.head_reach = 0.22 * spring
			p.legs = [0.25 * crouch - 0.6 * spring, 0.25 * crouch - 0.6 * spring, 0.35 * crouch + 0.5 * spring, 0.35 * crouch + 0.5 * spring]
		"recover":
			p.head_pitch = -0.1
			p.head_reach = 0.12
	if since_hit < 0.5:
		var j := 1.0 - since_hit / 0.5
		p.roll = 0.5 * j
		p.pitch -= 0.15 * j
	return p


## Lays a hound's listen on `p` (`k` 0..1 how much, `rel` the noise's bearing off its facing):
## the head comes up and turns towards it, the chest lifts, and the legs stand still.
static func prick(p: Dictionary, k: float, rel: float) -> void:
	if k <= 0.0:
		return
	p.head_pitch = lerpf(float(p.head_pitch), LISTEN_PITCH - 0.1, k)
	p.head_yaw = lerpf(float(p.get("head_yaw", 0.0)), clampf(rel, -PRICK_TURN, PRICK_TURN), k)
	p.pitch = lerpf(float(p.pitch), -0.05, k)
	var legs: Array = p.legs
	for i in legs.size():
		legs[i] = lerpf(float(legs[i]), 0.0, k)


## A standing hound working the ground, at `t` seconds alive: for most of each SNIFF_BOUT the
## nose is down and casting side to side with quick snuffling dips, then the head snaps up and
## holds, turned, listening, and drops again. {pitch, yaw: the head's, body: its pitch added}.
static func sniff(t: float) -> Dictionary:
	var u := fposmod(t / SNIFF_BOUT, 1.0)
	var up := smoothstep(0.62, 0.68, u) * (1.0 - smoothstep(0.9, 1.0, u)) # the listen
	var down := 1.0 - up
	var snuffle := 0.05 * sin(t * 11.0) * maxf(sin(t * 2.3), 0.0)
	var cast := SNIFF_SWEEP * sin(t * 0.9)
	var turn := 0.35 * (1.0 if fposmod(floorf(t / SNIFF_BOUT), 2.0) < 1.0 else -1.0) # which way it listens
	return {
		"pitch": lerpf(LISTEN_PITCH, SNIFF_PITCH + snuffle, down),
		"yaw": lerpf(turn, cast, down),
		"body": 0.08 * down,
	}


## Poses `node` (from build) with `p` (from pose).
static func apply(node: Node3D, p: Dictionary) -> void:
	var body := node.get_node_or_null("Body") as Node3D
	if body == null:
		return
	# The bite's thrust carries the whole body forward (the head stays on its neck).
	body.position = Vector3(0.0, float(p.lift), float(p.head_reach))
	body.rotation = Vector3(float(p.pitch), 0.0, float(p.roll))
	var head := body.get_node_or_null("Head") as Node3D
	if head != null:
		head.rotation = Vector3(float(p.head_pitch), float(p.get("head_yaw", 0.0)), 0.0)
	for i in 4:
		var leg := body.get_node_or_null("Leg%d" % i) as Node3D
		if leg != null:
			leg.rotation = Vector3(-float(p.legs[i]), 0.0, 0.0)
