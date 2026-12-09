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
	out.append(_pc("body", "cyl", Vector3(0.025, 0.012, 0.42), COAT, Vector3(0, 0.66, -0.52), Vector3(-2.2, 0, 0), 0.6))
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
	return out


static func _pc(layer: String, shape: String, size: Vector3, color: Color, pos: Vector3, rot: Vector3, ao: float) -> Dictionary:
	return {"layer": layer, "shape": shape, "size": size, "color": color, "pos": pos, "rot": rot, "ao": ao}


static var _mesh_cache: Dictionary = {}


## The three baked meshes {body, head, leg}, built once and shared by every hound.
static func meshes() -> Dictionary:
	if _mesh_cache.is_empty():
		var by_layer := {"body": [], "head": [], "leg": []}
		for p in pieces():
			by_layer[p.layer].append(p)
		for l in by_layer:
			_mesh_cache[l] = Grazers._merge(by_layer[l])
	return _mesh_cache


## Triangles one hound draws (body, head, four legs).
static func triangles() -> int:
	var m := meshes()
	var t := 0
	for l in ["body", "head", "leg", "leg", "leg", "leg"]:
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
		leg.mesh = m.leg
		leg.material_override = mat
		leg.position = HIPS[i]
		body.add_child(leg)
	return root


## The pose for a hound in view state `st` (ZombaiView's states): `phase` 0..1 through its
## gallop, `speed` m/s it really moves, `t` seconds alive, `k` 0..1 through a bite's tell,
## `since_hit` seconds since a heavy blow (INF: none), `since_down` seconds since put down
## (INF: standing). Returns {lift, pitch, roll, head_pitch, head_reach, legs: [4 angles]}:
## the body's rise (m), pitch and roll (rad), the head's pitch, the bite's thrust (m), each leg's
## swing about its hip (rad, + forward).
static func pose(st: String, phase: float, speed: float, t: float, k: float = 0.0, since_hit: float = INF, since_down: float = INF) -> Dictionary:
	var p := {"lift": 0.0, "pitch": 0.0, "roll": 0.0, "head_pitch": 0.35, "head_reach": 0.0, "legs": [0.0, 0.0, 0.0, 0.0]}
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
	var swing := 0.75 * run + 0.12 * (1.0 - run) * sin(t * 1.3)
	p.legs = [swing * sin(a), swing * sin(a + 0.6), swing * sin(a + PI), swing * sin(a + PI + 0.6)]
	p.pitch = 0.08 * run * sin(a + 0.4)
	p.lift = 0.035 * run * absf(sin(a))
	p.head_pitch = lerpf(0.25, 0.5, run) + 0.06 * sin(a)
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
		head.rotation = Vector3(float(p.head_pitch), 0.0, 0.0)
	for i in 4:
		var leg := body.get_node_or_null("Leg%d" % i) as Node3D
		if leg != null:
			leg.rotation = Vector3(-float(p.legs[i]), 0.0, 0.0)
