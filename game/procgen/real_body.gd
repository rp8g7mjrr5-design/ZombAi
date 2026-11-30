class_name RealBody
extends RefCounted
## The realistic survivors and Zombai (owner direction, 2026-11-30: "Realistic, slimmed to run
## well", after the realistic experiment in the project files' art-direction/realistic/).
## Art bible section 3, "Characters".
##
## One continuous sculpted body per figure: anatomy and every layer of clothing are signed
## distance fields (RealSculpt), meshed with surface nets and skinned smoothly to the
## traveller's own AvatarSkeleton, so every AvatarClips and ZombaiBody pose plays on it as is.
## Colour is painted into the vertices (no texture files): a pattern per vertex (flush on the
## cheeks, stubble, mud, ambient occlusion) that multiplies the look's dyes; brows, lips and
## eyelids are painted per pixel by the shader. The dyes live on a copy of one shared shader's
## material, one per set of dyes (`look_material`). A figure is one mesh, one material, one draw
## call per LOD, and every look that shares a shape shares its meshes.
##
## Budget (art bible section 3): about 17 to 25k triangles near (LOD 0, no shadow), about 4k
## far (LOD 1, which casts the shadow for both), and the carved figure itself past `ranges[1]`.
## Building a shape costs a few seconds of GDScript, so it never happens on the main thread:
## `dress()` hands a carved figure (Carved) the realistic body when it is ready, built on one
## worker thread and kept for the rest of the session. Parts are shared between looks (a
## build's clothes, a face's head, a hairstyle on that face), so a server full of travellers
## builds a few dozen parts, not one body each.
##
## Conventions: avatar space (+Z forward, +X the figure's left, feet at y = 0), metres.

const S = preload("res://procgen/real_sculpt.gd")
const VERSION := 1
const RANGES := [12.0, 32.0] ## metres: LOD 0 inside the first, LOD 1 to the second, the carved figure past it
const MAX_TRIS := 26000 ## LOD 0 for any look (tests)
const MAX_TRIS_FAR := 5000 ## LOD 1 for any look (tests)
const LOD_SCALE := [1.0, 2.1] ## how much coarser each LOD samples
const FINE := ["head", "hair", "beard", "hands", "belt"] ## parts sampled finer than the clothes (face, fingers, buckle)
const FINE_SCALE := 1.25 ## the fine parts, against the cells written in part() (the near face
## and a hood's thin cowl keep the cell written there)
const CLOTHES_SCALE := 1.7 ## everything else, coarser: folds read at a 2 cm cell

## What a vertex is made of (the shader's UV.x): decides its dye, roughness and grain.
enum { SKIN, HAIR, TUNIC, TROUSERS, LEATHER, METAL, EYE, CLOTH, ZSKIN }

## Joints at rest (AvatarSkeleton).
const SHOULDER := Vector3(0.235, 1.42, 0.0)
const ELBOW := Vector3(0.2629, 1.1113, 0.0)
const WRIST := Vector3(0.2872, 0.8424, 0.0)
const HIP := Vector3(0.095, 0.92, 0.0)
const KNEE := Vector3(0.095, 0.46, 0.0)
const ANKLE := Vector3(0.095, 0.06, 0.0)
const EYE_C := Vector3(0.032, 1.668, 0.0705) ## the left eyeball's centre
const EYE_R := 0.012

static var _noise := _make_noise() ## built up front: the builds run on a worker thread
static var _bone_index := _bone_indices() ## bone name -> index, read by the builder thread
static var _mesh_cache := {} ## "part|lod" -> arrays
static var _figure_cache := {} ## figure key -> [ArrayMesh lod0, ArrayMesh lod1]
static var _pending := {} ## figure key -> [Skeleton3D, ...] waiting for it
static var _mutex := Mutex.new()
static var _queue := [] ## shapes waiting for the one builder thread, the most wanted first
static var _busy := false ## the builder thread is running
static var _thread: Thread ## its own thread (not the WorkerThreadPool, whose few low-priority
## slots the world map's painter needs), joined before the next starts and at exit
static var _stop := false ## finish() asks the builder thread to stop between parts
## Metres where LOD 0 ends and LOD 1 ends (past it the carved figure stands in). Quality.use
## sets them for the Graphics level; figures dressed later take the new value.
static var ranges := RANGES.duplicate()
static var _material: ShaderMaterial
static var _look_materials := {} ## dye key -> ShaderMaterial (main thread only)


static func _bone_indices() -> Dictionary:
	var out := {}
	var ns := AvatarSkeleton.names()
	for i in ns.size():
		out[ns[i]] = i
	return out


static func _make_noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n


static func _n(p: Vector3, freq: float, seed_offset: float = 0.0) -> float:
	return _noise.get_noise_3dv(p * freq + Vector3(seed_offset * 17.31, seed_offset * 5.7, seed_offset * 11.1))


static func _fbm(p: Vector3, freq: float, octaves: int, seed_offset: float) -> float:
	var s := 0.0
	var a := 1.0
	var tot := 0.0
	for o in octaves:
		s += a * _n(p, freq * pow(2.0, o), seed_offset + o * 3.0)
		tot += a
		a *= 0.5
	return s / tot


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x) if a < b else 1.0 - smoothstep(b, a, x)


static func _m(p: Vector3, x: float) -> Vector3:
	return Vector3(p.x * x, p.y, p.z)


# ------------------------------------------------------------------ the shape a look asks for

## The shape parameters of a carved style (Carved.style / Carved.zombai_style): only what
## changes the geometry. Colours stay out, so looks that differ only in dye share a mesh.
static func shape_of(st: Dictionary) -> Dictionary:
	var z: bool = st.get("zombai", false)
	var build := maxi(0, Carved.BUILDS.find(float(st.get("bulk", 1.0))))
	return {"build": build, "face": int(st.get("face", 0)), "hair": int(st.get("hair", 0)),
		"beard": int(st.get("beard", 0)), "headwear": int(st.get("headwear", 0)), "zombai": z}


static func key_of(shape: Dictionary) -> String:
	return "%d.%d.%d.%d.%d.%d" % [shape.build, shape.face, shape.hair, shape.beard, shape.headwear, 1 if shape.zombai else 0]


## Girth for a build index (Lean, Average, Sturdy, Broad).
static func girth(build: int) -> float:
	return [0.92, 1.0, 1.08, 1.16][clampi(build, 0, 3)]


## The parts a shape is made of: [part key, ...]. Each part depends only on what it needs.
static func parts_of(shape: Dictionary) -> Array:
	var z := "z" if shape.zombai else ""
	var face: int = shape.face
	var out := ["head:%d:%d:%s" % [face, 1 if shape.beard == 1 else 0, z],
		"hands:%d" % shape.build,
		"shirt:%d:%s" % [shape.build, z], "belt:%d" % shape.build,
		"trousers:%d:%s" % [shape.build, z], "boots", "eyes:%s" % z]
	if not shape.zombai:
		out.append("jerkin:%d" % shape.build)
		out.append("pack:%d" % shape.build)
	else:
		out.append("body:%d" % shape.build)
	if shape.hair != 5:
		out.append("hair:%d:%d:%d:%s" % [shape.hair, face, shape.headwear, z])
	if shape.beard >= 2:
		out.append("beard:%d:%d" % [shape.beard, face])
	if shape.headwear == 1:
		out.append("hood:%d" % face)
	elif shape.headwear == 2:
		out.append("cap:%d" % face)
	return out


# ------------------------------------------------------------------ anatomy (op lists)

static func _torso(b: float, g: float) -> Array:
	var o := [S.ell(Vector3(0, 0.95, -0.01), Vector3(0.165 * b, 0.11, 0.105 * b)),
		S.ell(Vector3(0, 1.07, 0.0), Vector3(0.14 * g * b, 0.12, 0.098 * g * b), S.UNION, 0.05),
		S.ell(Vector3(0, 1.25, -0.005), Vector3(0.155 * b, 0.17, 0.108 * b * (0.95 + 0.05 * g)), S.UNION, 0.05)]
	for x in [-1.0, 1.0]:
		o.append(S.ell(Vector3(0.068 * x, 1.31, 0.062), Vector3(0.075 * g * b, 0.055, 0.04 * g * b), S.UNION, 0.03))
		o.append(S.rc(Vector3(0.04 * x, 1.49, -0.025), Vector3(0.17 * x, 1.435, -0.02), 0.05 * b, 0.035 * b, S.UNION, 0.04))
		o.append(S.ell(Vector3(0.2 * x, 1.405, 0.0), Vector3(0.05 * g * b, 0.068, 0.055 * g * b), S.UNION, 0.035))
		o.append(S.ell(Vector3(0.075 * x, 0.89, -0.058), Vector3(0.085 * b, 0.09, 0.075 * g * b), S.UNION, 0.04))
		o.append(S.rc(Vector3(0.02 * x, 1.455, 0.055), Vector3(0.165 * x, 1.47, 0.0), 0.013, 0.013, S.UNION, 0.02))
	o.append(S.ell(Vector3(0, 1.24, -0.045), Vector3(0.165 * g * b, 0.15, 0.085 * b), S.UNION, 0.05))
	return o


static func _neck(g: float) -> Array:
	var o := [S.rc(Vector3(0, 1.43, -0.012), Vector3(0, 1.60, -0.005), 0.06 * (0.9 + 0.1 * g), 0.052)]
	for x in [-1.0, 1.0]:
		o.append(S.rc(Vector3(0.012 * x, 1.465, 0.05), Vector3(0.058 * x, 1.585, -0.01), 0.011, 0.012, S.UNION, 0.012))
	o.append(S.ell(Vector3(0, 1.515, 0.052), Vector3(0.011, 0.016, 0.01), S.UNION, 0.01))
	return o


## Face shapes (Appearance "face": Narrow, Square, Round, Strong brow): [face width, jaw
## width, cheek fullness, brow ridge].
const FACES := [[0.066, 0.052, 0.95, 1.0], [0.071, 0.06, 1.0, 1.0], [0.074, 0.056, 1.15, 0.9], [0.07, 0.057, 1.0, 1.35]]


static func _head(face: int, z: bool) -> Array:
	var f: Array = FACES[clampi(face, 0, 3)]
	var fw: float = f[0]
	var jw: float = f[1]
	var ch: float = f[2] * (0.8 if z else 1.0)
	var br: float = f[3]
	var jo := Vector3(0, -0.011 if z else 0.0, 0)
	var o := [S.ell(Vector3(0, 1.695, -0.015), Vector3(0.075, 0.088, 0.1)),
		S.ell(Vector3(0, 1.65, 0.016), Vector3(fw, 0.075, 0.07), S.UNION, 0.035)]
	for x in [-1.0, 1.0]:
		o.append(S.rc(Vector3(0.056 * x, 1.622, -0.018), Vector3(jw * x, 1.586, -0.002) + jo * 0.5, 0.012, 0.014, S.UNION, 0.026))
		o.append(S.rc(Vector3(jw * x, 1.586, -0.002) + jo * 0.5, Vector3(0.02 * x, 1.553, 0.066) + jo, 0.014, 0.013, S.UNION, 0.02))
	o.append(S.ell(Vector3(0, 1.59, 0.02) + jo * 0.5, Vector3(0.05, 0.035, 0.045), S.UNION, 0.02))
	o.append(S.ell(Vector3(0, 1.556, 0.073) + jo, Vector3(0.022, 0.02, 0.019), S.UNION, 0.014))
	o.append(S.ell(Vector3(0, 1.604, 0.069), Vector3(0.031, 0.026, 0.026), S.UNION, 0.012))
	for x in [-1.0, 1.0]:
		o.append(S.ell(Vector3(0.051 * x, 1.652, 0.052), Vector3(0.022, 0.014, 0.02), S.UNION, 0.014))
		o.append(S.ell(Vector3(0.04 * x, 1.619, 0.048), Vector3(0.025, 0.025, 0.024) * ch, S.UNION, 0.016))
		o.append(S.rc(Vector3(0.011 * x, 1.6955, 0.0845), Vector3(0.05 * x, 1.6985, 0.069), 0.0085 * br, 0.007 * br, S.UNION, 0.016))
		if z:
			o.append(S.ell(Vector3(0.058 * x, 1.618, 0.05), Vector3(0.016, 0.022, 0.022), S.CUT, 0.01))
	for x in [-1.0, 1.0]:
		o.append(S.ell(_m(Vector3(0.032, 1.668, 0.083), x), Vector3(0.0175, 0.0125, 0.011) * (1.15 if z else 1.0), S.CUT, 0.005))
		o.append(S.group(_lids(x, z), S.UNION, 0.0025))
	o.append(S.rc(Vector3(0, 1.674, 0.085), Vector3(0, 1.633, 0.107), 0.0072, 0.0092, S.UNION, 0.007))
	o.append(S.sphere(Vector3(0, 1.626, 0.107), 0.0102, S.UNION, 0.005))
	for x in [-1.0, 1.0]:
		o.append(S.sphere(Vector3(0.0118 * x, 1.6225, 0.0968), 0.0069, S.UNION, 0.006))
		o.append(S.ell(Vector3(0.0072 * x, 1.6155, 0.1035), Vector3(0.0038, 0.0024, 0.0055), S.CUT, 0.0018))
	o.append(S.ell(Vector3(0, 1.5985, 0.0885), Vector3(0.0225, 0.0056, 0.0085), S.UNION, 0.0045))
	o.append(S.ell(Vector3(0, 1.5868, 0.0865) + jo, Vector3(0.0195, 0.006, 0.0085), S.UNION, 0.0045))
	if z:
		o.append(S.ell(Vector3(0, 1.587, 0.092), Vector3(0.0175, 0.0065, 0.03), S.CUT, 0.003))
	else:
		o.append(S.ell(Vector3(0, 1.5927, 0.096), Vector3(0.0225, 0.0012, 0.011), S.CUT, 0.0015))
	o.append(S.ell(Vector3(0, 1.607, 0.095), Vector3(0.0032, 0.0055, 0.0022), S.CUT, 0.0018))
	o.append(S.ell(Vector3(0, 1.5735, 0.0905) + jo, Vector3(0.014, 0.003, 0.0035), S.CUT, 0.004))
	for x in [-1.0, 1.0]:
		var rb := Basis(Vector3.UP, -0.35 * x) * Basis(Vector3.RIGHT, -0.12)
		o.append(S.group([S.ell(Vector3(0.074 * x, 1.664, -0.01), Vector3(0.0105, 0.03, 0.019), S.UNION, 0.0, rb),
			S.ell(Vector3(0.0835 * x, 1.66, -0.006), Vector3(0.0055, 0.014, 0.0085), S.CUT, 0.003)], S.UNION, 0.006))
	o.append(S.group(_neck(0.86 if z else 1.0), S.UNION, 0.03))
	return o


static func _lids(x: float, z: bool) -> Array:
	var c := _m(EYE_C, x)
	var ap := 0.0034 if z else 0.0041
	var opening := S.ell(c + Vector3(0.0006 * x, 0.0002, 0.012), Vector3(0.0122, ap, 0.014), S.CUT, 0.0012,
		Basis(Vector3.BACK, 0.07 * x))
	return [S.shell(c, EYE_R + 0.0009, 0.0012), opening,
		S.plane(Vector3(0, 0, -1), c.z + 0.001, S.CLIP, 0.003),
		S.group([S.ell(c + Vector3(0, 0.0072, 0.0065), Vector3(0.0135, 0.0038, 0.0072)), opening], S.UNION, 0.0025)]


static func _arm(x: float, b: float, g: float) -> Array:
	var sh := _m(SHOULDER, x)
	var el := _m(ELBOW, x)
	var wr := _m(WRIST, x)
	return [S.rc(sh + Vector3(-0.012 * x, -0.02, 0), el, 0.047 * g * b, 0.036 * b),
		S.ell(_m(Vector3(0.246, 1.25, 0.022), x), Vector3(0.04, 0.085, 0.043) * g * b, S.UNION, 0.025),
		S.ell(_m(Vector3(0.252, 1.27, -0.026), x), Vector3(0.043, 0.095, 0.04) * g * b, S.UNION, 0.025),
		S.rc(el, wr, 0.037 * b, 0.026 * b, S.UNION, 0.02),
		S.ell(_m(Vector3(0.268, 1.045, 0.006), x), Vector3(0.043, 0.085, 0.039) * g * b, S.UNION, 0.025)]


## A relaxed hand: palm toward the thigh, fingers down and curled a little, thumb forward.
static func _hand(x: float, b: float) -> Array:
	var wr := _m(WRIST, x)
	var o := [S.box(wr + Vector3(-0.004 * x, -0.052, 0.004), Vector3(0.0125, 0.046, 0.039), 0.012),
		S.rc(wr + Vector3(0, 0.02, 0), wr + Vector3(0, -0.01, 0.002), 0.026 * b, 0.024, S.UNION, 0.015),
		S.ell(wr + Vector3(-0.008 * x, -0.035, 0.03), Vector3(0.012, 0.03, 0.016), S.UNION, 0.01)]
	var fz := [0.029, 0.01, -0.009, -0.027]
	var fl := [[0.044, 0.026, 0.02], [0.048, 0.029, 0.021], [0.045, 0.027, 0.02], [0.035, 0.02, 0.018]]
	var fr := [0.0092, 0.0096, 0.009, 0.008]
	var curl := [0.25, 0.4, 0.45]
	for i in 4:
		var a: Vector3 = wr + Vector3(-0.002 * x, -0.095 - (0.004 if i in [1, 2] else 0.0), fz[i])
		var ang := 0.15 + 0.05 * i
		var r: float = fr[i]
		for s in 3:
			ang += curl[s]
			var dv := Vector3(-sin(ang) * x, -cos(ang), -0.012 * (i - 1.5))
			var e: Vector3 = a + dv.normalized() * fl[i][s]
			o.append(S.rc(a, e, r, r * 0.88, S.UNION, 0.004))
			a = e
			r *= 0.88
	var t := wr + Vector3(-0.006 * x, -0.03, 0.03)
	for seg in [[0.04, Vector3(-0.25 * x, -0.65, 0.6)], [0.032, Vector3(-0.35 * x, -0.85, 0.3)], [0.026, Vector3(-0.45 * x, -0.85, 0.1)]]:
		var e2: Vector3 = t + (seg[1] as Vector3).normalized() * seg[0]
		o.append(S.rc(t, e2, 0.0115, 0.0105, S.UNION, 0.006))
		t = e2
	o.append(S.rc(_m(ELBOW, x), wr, 0.037 * b, 0.026 * b, S.UNION, 0.02))
	o.append(S.plane(Vector3.UP, 0.92, S.CLIP, 0.003))
	return o


static func _leg(x: float, b: float, g: float) -> Array:
	var hp := _m(HIP, x)
	var kn := _m(KNEE, x)
	var an := _m(ANKLE, x)
	return [S.rc(hp, kn, 0.085 * g * b, 0.05 * b),
		S.ell(_m(Vector3(0.1, 0.71, 0.025), x), Vector3(0.072, 0.17, 0.07) * g * b, S.UNION, 0.04),
		S.ell(_m(Vector3(0.12, 0.78, -0.02), x), Vector3(0.06, 0.13, 0.065) * g * b, S.UNION, 0.04),
		S.sphere(kn + Vector3(0, 0, 0.012), 0.047 * b, S.UNION, 0.02),
		S.rc(kn, an, 0.047 * b, 0.03 * b, S.UNION, 0.02),
		S.ell(_m(Vector3(0.095, 0.33, -0.028), x), Vector3(0.05, 0.11, 0.05) * g * b, S.UNION, 0.03),
		S.rc(an + Vector3(0, -0.02, -0.035), an + Vector3(0, -0.035, 0.12), 0.035, 0.03, S.UNION, 0.02)]


# ------------------------------------------------------------------ parts: shape, colour, cell

## A part's distance function, box, cell (LOD 0), kind and paint: {fn, lo, hi, cell, kind, paint}.
static func part(key: String) -> Dictionary:
	var a := key.split(":")
	var name := a[0]
	var bi := int(a[1]) if a.size() > 1 and a[1].is_valid_int() else 1
	var b := girth(bi)
	var z := key.ends_with(":z")
	var g := 0.86 if z else 1.0
	match name:
		"head":
			var ops := _head(int(a[1]), z)
			var stub := a[2] == "1"
			return {"fn": func(p: Vector3) -> float: return S.eval(ops, p),
				"lo": Vector3(-0.1, 1.44, -0.125), "hi": Vector3(0.1, 1.80, 0.135), "cell": 0.0085,
				"kind": ZSKIN if z else SKIN, "paint": func(p: Vector3) -> Color: return _paint_skin(p, z, stub, true)}
		"hands":
			var hl := _hand(1.0, b)
			var hr := _hand(-1.0, b)
			return {"fn": func(p: Vector3) -> float: return minf(S.eval(hl, p), S.eval(hr, p)),
				"lo": Vector3(-0.37, 0.6, -0.08), "hi": Vector3(0.37, 0.95, 0.1), "cell": 0.0095,
				"kind": SKIN, "zkind": ZSKIN, "paint": func(p: Vector3) -> Color: return _paint_skin(p, false, false, false)}
		"body":
			var t := _torso(b, 0.86)
			var limbs := []
			for x in [-1.0, 1.0]:
				limbs.append(S.group(_arm(x, b, 0.86), S.UNION, 0.025))
				limbs.append(S.group(_leg(x, b, 0.86), S.UNION, 0.04))
			var ops2: Array = t + limbs
			return {"fn": func(p: Vector3) -> float: return S.eval(ops2, p),
				"lo": Vector3(-0.36, 0.05, -0.2), "hi": Vector3(0.36, 1.5, 0.2), "cell": 0.026,
				"kind": ZSKIN, "paint": func(p: Vector3) -> Color: return _paint_skin(p, true, false, false)}
		"shirt":
			return _shirt(b, g, z)
		"jerkin":
			return _jerkin(b)
		"belt":
			return _belt(b)
		"trousers":
			return _trousers(b, g, z)
		"boots":
			return _boots()
		"pack":
			return _pack(b)
		"hair":
			return _hair(int(a[1]), int(a[2]), int(a[3]), z)
		"beard":
			return _beard(int(a[1]), int(a[2]))
		"hood":
			return _hood(int(a[1]))
		"cap":
			return _cap(int(a[1]))
	return {}


static func _shirt(b: float, g: float, z: bool) -> Dictionary:
	var arms := []
	for x in [-1.0, 1.0]:
		arms.append(S.group(_arm(x, b, g) + [S.plane(Vector3.DOWN, -0.875, S.CLIP, 0.004)], S.MIN, 0.0, 0.013))
	var ops := [S.group(_torso(b, g), S.UNION, 0.0, 0.01),
		S.rc(Vector3(0, 1.0, -0.005), Vector3(0, 0.79, -0.01), 0.16 * b, 0.172 * b, S.UNION, 0.03),
		S.plane(Vector3.DOWN, -0.79, S.CLIP, 0.004),
		S.group(arms, S.UNION, 0.02),
		S.ell(Vector3(0, 1.5, 0.015), Vector3(0.072, 0.06, 0.075), S.CUT, 0.008),
		S.box(Vector3(0, 1.44, 0.12), Vector3(0.006, 0.04, 0.05), 0.003, S.CUT, 0.004)]
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var w := _fbm(p, 16.0, 2, 3.0)
		var bunch := 0.0
		if absf(p.x) > 0.19:
			bunch = exp(-pow((p.y - 1.11) / 0.06, 2.0)) + exp(-pow((p.y - 0.9) / 0.035, 2.0))
		var drape := 0.0
		if absf(p.x) < 0.2:
			drape = clampf((1.0 - p.y) / 0.2, 0.0, 1.0)
		d -= (0.0016 + 0.0045 * bunch) * w + sin(atan2(p.x, p.z + 0.01) * 9.0 + 2.0 * w) * 0.004 * drape
		if z:
			d = S.smax(d, (_fbm(p, 14.0, 2, 100.0) - 0.3) * 0.05, 0.003)
		return d
	return {"fn": fn, "lo": Vector3(-0.37, 0.77, -0.19), "hi": Vector3(0.37, 1.57, 0.2), "cell": 0.022,
		"kind": CLOTH if z else TUNIC, "paint": func(p: Vector3) -> Color: return _paint_cloth(p, z, true)}


static func _jerkin(b: float) -> Dictionary:
	var ops := [S.group(_torso(b, 1.0), S.UNION, 0.0, 0.024),
		S.plane(Vector3.DOWN, -0.93, S.CLIP, 0.004), S.plane(Vector3.UP, 1.47, S.CLIP, 0.01)]
	for x in [-1.0, 1.0]:
		ops.append(S.ell(Vector3(0.215 * x, 1.39, 0.0), Vector3(0.07, 0.11, 0.09), S.CUT, 0.01))
	ops.append(S.ell(Vector3(0, 1.47, 0.07), Vector3(0.05, 0.12, 0.08), S.CUT, 0.006))
	ops.append(S.box(Vector3(0, 1.15, 0.15 * b), Vector3(0.009, 0.25, 0.06), 0.003, S.CUT, 0.003))
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.0025 * _n(p, 22.0, 9.0),
		"lo": Vector3(-0.25, 0.9, -0.18), "hi": Vector3(0.25, 1.5, 0.21), "cell": 0.02,
		"kind": LEATHER, "paint": func(p: Vector3) -> Color:
			var scuff := clampf(_fbm(p, 50.0, 2, 36.0) * 1.4, 0.0, 1.0)
			return Palette.LEATHER.darkened(0.15).lerp(Palette.LEATHER.lightened(0.25), 0.3 * scuff)}


static func _belt(b: float) -> Dictionary:
	var t := _torso(b, 1.0)
	var ring := [S.group(t, S.UNION, 0.0, 0.033), S.plane(Vector3.UP, 1.016, S.CLIP, 0.002),
		S.plane(Vector3.DOWN, -0.974, S.CLIP, 0.002), S.group(t, S.CUT, 0.002, 0.022)]
	var ops := [S.group(ring),
		S.box(Vector3(0.0, 0.995, 0.142 * b), Vector3(0.026, 0.026, 0.006), 0.003, S.UNION, 0.002),
		S.box(Vector3(0.11 * b, 0.93, 0.118 * b), Vector3(0.04, 0.05, 0.022), 0.012, S.UNION, 0.004),
		S.box(Vector3(-0.135 * b, 0.9, -0.08), Vector3(0.012, 0.09, 0.022), 0.008, S.UNION, 0.004, Basis(Vector3.BACK, 0.12))]
	var buckle := [S.box(Vector3(0.0, 0.995, 0.15 * b), Vector3(0.024, 0.024, 0.004), 0.002),
		S.box(Vector3(0.0, 0.995, 0.15 * b), Vector3(0.015, 0.015, 0.01), 0.001, S.CUT, 0.0)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p),
		"lo": Vector3(-0.24, 0.8, -0.2), "hi": Vector3(0.24, 1.04, 0.2), "cell": 0.013,
		"kind": LEATHER, "paint": func(p: Vector3) -> Color:
			return Palette.IRON if S.eval(buckle, p) < 0.003 else Palette.LEATHER_DARK.lightened(0.05 * _n(p, 25.0, 4.0)),
		"metal": buckle}


static func _trousers(b: float, g: float, z: bool) -> Dictionary:
	var legs := []
	for x in [-1.0, 1.0]:
		legs.append(S.group(_leg(x, b, g), S.UNION, 0.02, 0.013))
	var ops: Array = legs + [S.ell(Vector3(0, 0.95, -0.01), Vector3(0.168 * b, 0.11, 0.108 * b), S.UNION, 0.03)]
	for x in [-1.0, 1.0]:
		ops.append(S.ell(Vector3(0.075 * x, 0.89, -0.06), Vector3(0.088 * b, 0.092, 0.078 * b), S.UNION, 0.03))
	ops.append(S.plane(Vector3.UP, 1.02, S.CLIP, 0.004))
	ops.append(S.plane(Vector3.DOWN, -0.2, S.CLIP, 0.004))
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var knee := exp(-pow((p.y - 0.47) / 0.07, 2.0)) + exp(-pow((p.y - 0.3) / 0.06, 2.0)) * 0.8
		d -= (0.002 + 0.004 * knee) * _fbm(p, 30.0, 2, 5.0)
		if z:
			d = S.smax(d, (_fbm(p, 14.0, 2, 102.0) - 0.35) * 0.05, 0.003)
		return d
	return {"fn": fn, "lo": Vector3(-0.24, 0.17, -0.21), "hi": Vector3(0.24, 1.04, 0.17), "cell": 0.021,
		"kind": CLOTH if z else TROUSERS, "paint": func(p: Vector3) -> Color: return _paint_cloth(p, z, false)}


static func _boots() -> Dictionary:
	var ops := []
	for x in [-1.0, 1.0]:
		var an := _m(ANKLE, x)
		var kn := _m(KNEE, x)
		var shin := [S.rc(kn + Vector3(0, -0.1, 0), an, 0.052, 0.04),
			S.ell(_m(Vector3(0.095, 0.3, -0.028), x), Vector3(0.055, 0.08, 0.055), S.UNION, 0.03)]
		var foot := [S.rc(an + Vector3(0, -0.012, -0.04), an + Vector3(0, -0.025, 0.135), 0.046, 0.04),
			S.plane(Vector3.DOWN, 0.0, S.CLIP, 0.004)]
		ops.append(S.group([S.group(shin), S.group(foot, S.UNION, 0.035), S.plane(Vector3.UP, 0.3, S.CLIP, 0.004),
			S.group([S.group(shin, S.UNION, 0.0, 0.009), S.plane(Vector3.UP, 0.32, S.CLIP, 0.004), S.plane(Vector3.DOWN, -0.26, S.CLIP, 0.004)], S.UNION, 0.003)], S.MIN))
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.0015 * _n(p, 40.0, 7.0),
		"lo": Vector3(-0.17, -0.01, -0.12), "hi": Vector3(0.17, 0.34, 0.23), "cell": 0.017,
		"kind": LEATHER, "paint": func(p: Vector3) -> Color:
			if p.y < 0.016:
				return Palette.SOLE
			var mud := clampf(_ss(0.12, 0.0, p.y) * (0.7 + 0.6 * _n(p, 25.0, 38.0)), 0.0, 1.0)
			return Palette.LEATHER_DARK.lightened(0.08).lerp(Palette.MUD, 0.6 * mud)}


## A canvas pack on the back with a rolled blanket over it and straps over the shoulders.
static func _pack(b: float) -> Dictionary:
	var back := -0.115 * b
	var ops := [S.box(Vector3(0, 1.2, back - 0.075), Vector3(0.125, 0.15, 0.065), 0.035),
		S.box(Vector3(0, 1.31, back - 0.07), Vector3(0.12, 0.05, 0.075), 0.03, S.UNION, 0.01),
		S.rc(Vector3(-0.17, 1.39, back - 0.075), Vector3(0.17, 1.39, back - 0.075), 0.048, 0.048, S.MIN)]
	for x in [-1.0, 1.0]:
		ops.append(S.rc(Vector3(0.085 * x, 1.33, back - 0.01), Vector3(0.1 * x, 1.48, -0.03), 0.008, 0.008, S.MIN))
		ops.append(S.rc(Vector3(0.1 * x, 1.48, -0.03), Vector3(0.105 * x, 1.4, 0.1 * b), 0.008, 0.008, S.UNION, 0.01))
		ops.append(S.rc(Vector3(0.105 * x, 1.4, 0.1 * b), Vector3(0.1 * x, 1.2, 0.125 * b), 0.008, 0.008, S.UNION, 0.01))
	var roll := [S.rc(Vector3(-0.17, 1.39, back - 0.075), Vector3(0.17, 1.39, back - 0.075), 0.048, 0.048)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.0015 * _n(p, 35.0, 12.0),
		"lo": Vector3(-0.23, 1.0, -0.32 * b), "hi": Vector3(0.23, 1.5, 0.16 * b), "cell": 0.018,
		"kind": LEATHER, "paint": func(p: Vector3) -> Color:
			if S.eval(roll, p) < 0.004:
				return Palette.BEDROLL.darkened(0.1 * (0.5 + 0.5 * sin(atan2(p.y - 1.39, p.z - back + 0.075) * 3.0 + p.x * 40.0)))
			if p.z > back - 0.005:
				return Palette.LEATHER_DARK
			return Palette.BEDROLL.darkened(0.22 + 0.06 * _n(p, 20.0, 13.0))}


# ------------------------------------------------------------------ hair, beards, headwear

static func _skull() -> Array:
	return [S.ell(Vector3(0, 1.695, -0.015), Vector3(0.075, 0.088, 0.1)),
		S.ell(Vector3(0, 1.65, 0.016), Vector3(0.07, 0.075, 0.07), S.UNION, 0.035)]


## Positive where hair grows on the scalp.
static func _hairline(p: Vector3) -> float:
	var ax := absf(p.x)
	var front := 1.722 + 0.014 * pow(ax / 0.05, 2.0) + 0.004 * _n(p, 120.0, 61.0)
	var h := front if p.z > 0.03 else 1.585 + (front - 1.585) * clampf((p.z + 0.09) / 0.12, 0.0, 1.0)
	if ax > 0.058:
		h += exp(-pow((p.z + 0.008) / 0.028, 2.0)) * 0.055 - exp(-pow((p.z - 0.022) / 0.011, 2.0)) * 0.06
	return p.y - h


## Hairstyles (Appearance "hair"): Cropped, Shaved, Tied back, Shoulder length, Braid (Bald has
## no hair part). Under a hood or cap only what shows is kept.
static func _hair(style: int, face: int, headwear: int, z: bool) -> Dictionary:
	var skull := _skull()
	var extra := []
	match style:
		2: # tied back: a tail at the nape
			extra = [S.rc(Vector3(0, 1.66, -0.1), Vector3(0, 1.5, -0.125), 0.02, 0.012),
				S.sphere(Vector3(0, 1.655, -0.105), 0.019, S.UNION, 0.01)]
		3: # shoulder length: falls past the ears to the shoulders
			extra = [S.rc(Vector3(0, 1.68, -0.08), Vector3(0, 1.5, -0.1), 0.07, 0.06)]
			for x in [-1.0, 1.0]:
				extra.append(S.rc(Vector3(0.068 * x, 1.69, -0.03), Vector3(0.085 * x, 1.5, -0.045), 0.026, 0.02, S.UNION, 0.03))
		4: # braid down the back
			for i in 7:
				extra.append(S.sphere(Vector3(0.006 * (1 if i % 2 == 0 else -1), 1.64 - i * 0.032, -0.11 - i * 0.006), 0.017 - i * 0.0012, S.UNION, 0.006))
	var fn := func(p: Vector3) -> float:
		var y := p.y
		var vol: float
		match style:
			1:
				vol = 0.0045
			3:
				vol = 0.012 + 0.008 * clampf((y - 1.67) / 0.08, 0.0, 1.0)
			_:
				vol = 0.009 + 0.014 * clampf((y - 1.67) / 0.08, 0.0, 1.0) + 0.004 * clampf(-p.z / 0.08, 0.0, 1.0)
		if style == 2 or style == 4:
			vol *= 0.7
		if z:
			vol = 0.006 + 0.008 * clampf((y - 1.66) / 0.08, 0.0, 1.0)
		var d := S.eval(skull, p) - vol
		d = S.smax(d, -_hairline(p), 0.005)
		if style != 1:
			var clump := sin(p.x * 170.0 + 5.0 * _n(p * Vector3(1, 1, 0.3), 30.0, 41.0)) * 0.0022
			d -= clump * clampf((y - 1.66) / 0.05, 0.0, 1.0) + 0.0016 * _n(p * Vector3(1, 1, 0.25), 140.0, 43.0)
		if not extra.is_empty():
			var e := S.eval(extra, p) - 0.002 * _n(p * Vector3(1, 0.3, 1), 120.0, 44.0)
			d = S.smin(d, e, 0.015)
		if z:
			d = S.smax(d, (_fbm(p, 22.0, 2, 77.0) - 0.3) * 0.05, 0.003)
		if headwear == 1:
			d = S.smax(d, -(p.z - 0.03) * 4.0, 0.004) # only the fringe shows inside a hood
		elif headwear == 2:
			d = S.smax(d, p.y - 1.716, 0.004) # under a cap only what shows below the brim
		return d
	return {"fn": fn, "lo": Vector3(-0.12, 1.38, -0.17), "hi": Vector3(0.12, 1.81, 0.12), "cell": 0.0105,
		"kind": HAIR, "paint": func(p: Vector3) -> Color:
			var v := 0.5 + 0.08 * _n(p * Vector3(1, 1, 0.3), 120.0, 33.0)
			return Color(v, v, v)}


## Beards (Appearance "beard"): 2 short beard, 3 full beard, 4 moustache (stubble is painted).
static func _beard(style: int, face: int) -> Dictionary:
	var head := _head(face, false)
	var mo_ell := S.ell(Vector3(0, 1.6048, 0.095), Vector3(0.026, 0.0056, 0.02))
	var lip_ell := S.ell(Vector3(0, 1.5925, 0.092), Vector3(0.0235, 0.0072, 0.02))
	var chin_ell := S.ell(Vector3(0, 1.545, 0.075), Vector3(0.035, 0.035, 0.025))
	var fn := func(p: Vector3) -> float:
		var y := p.y
		var top := 1.632 - 0.42 * clampf(p.z + 0.01, 0.0, 0.09)
		var region := minf(top - y, p.z + 0.012)
		var mo := -S.prim(mo_ell, p)
		if style == 4:
			region = mo
		else:
			region = maxf(region, mo)
		var full := 1.0 if style != 3 else 1.9
		var thick := 0.0036 * full * clampf(region / 0.008, 0.15, 1.0) + 0.001 * _n(p, 220.0, 51.0)
		var d := S.eval(head, p) - thick
		d = S.smax(d, -region, 0.002)
		d = S.smax(d, -S.prim(lip_ell, p), 0.002)
		var bottom := 1.53 if style != 3 else 1.5
		d = S.smax(d, bottom - y + (0.035 if p.z < 0.03 else 0.0), 0.006)
		if style == 3: # a fuller chin
			d = S.smin(d, S.prim(chin_ell, p) - 0.001 * _n(p, 150.0, 52.0), 0.012)
		return d
	return {"fn": fn, "lo": Vector3(-0.1, 1.48, -0.06), "hi": Vector3(0.1, 1.66, 0.13), "cell": 0.0085,
		"kind": HAIR, "paint": func(p: Vector3) -> Color:
			var v := 0.48 + 0.08 * _n(p, 160.0, 34.0)
			return Color(v, v, v)}


## A wool hood up over the head, open at the face, its cowl over the shoulders.
static func _hood(face: int) -> Dictionary:
	var ops := [S.group(_skull(), S.UNION, 0.0, 0.036),
		S.ell(Vector3(0, 1.48, -0.01), Vector3(0.2, 0.09, 0.15), S.UNION, 0.05),
		S.ell(Vector3(0, 1.64, 0.13), Vector3(0.062, 0.095, 0.09), S.CUT, 0.01),
		S.plane(Vector3.DOWN, -1.4, S.CLIP, 0.01),
		S.group([S.group(_skull(), S.UNION, 0.0, 0.012), S.ell(Vector3(0, 1.48, -0.01), Vector3(0.17, 0.07, 0.12), S.UNION, 0.05)], S.CUT, 0.004)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.003 * _fbm(p, 18.0, 2, 70.0),
		"lo": Vector3(-0.24, 1.36, -0.18), "hi": Vector3(0.24, 1.86, 0.16), "cell": 0.015,
		"kind": CLOTH, "paint": func(p: Vector3) -> Color: return Palette.WOOL.darkened(0.18 + 0.05 * _n(p, 20.0, 71.0))}


## A felt cap on the crown with a rolled brim.
static func _cap(face: int) -> Dictionary:
	var ops := [S.ell(Vector3(0, 1.74, -0.014), Vector3(0.083, 0.06, 0.104)),
		S.plane(Vector3.DOWN, -1.712, S.CLIP, 0.003),
		S.group([S.group(_skull(), S.UNION, 0.0, 0.016), S.plane(Vector3.UP, 1.732, S.CLIP, 0.003),
			S.plane(Vector3.DOWN, -1.708, S.CLIP, 0.003)], S.UNION, 0.004)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.001 * _n(p, 50.0, 72.0),
		"lo": Vector3(-0.11, 1.68, -0.14), "hi": Vector3(0.11, 1.82, 0.11), "cell": 0.011,
		"kind": CLOTH, "paint": func(p: Vector3) -> Color: return Palette.WOOL.darkened(0.3 + 0.04 * _n(p, 30.0, 73.0))}


# ------------------------------------------------------------------ paint

static func _blob(p: Vector3, c: Vector3, r: Vector3) -> float:
	var q := (p - c) / r
	return exp(-q.dot(q))


## Skin as a multiplier pattern on the look's tone (0.5 = the tone itself; the shader doubles
## it), or for a Zombai its final colour.
static func _paint_skin(p: Vector3, z: bool, stubble: bool, face: bool) -> Color:
	if z:
		var base := ZombaiBody.flesh(1)
		var c := base * (1.0 + 0.22 * _fbm(p, 30.0, 2, 11.0))
		var grime := clampf(_fbm(p, 14.0, 2, 15.0) * 2.0 + 0.2, 0.0, 1.0)
		c = c.lerp(Palette.GRIME, 0.5 * grime)
		var bruise := clampf(_fbm(p, 9.0, 2, 12.0) * 2.2 - 0.6, 0.0, 1.0)
		c = c.lerp(Palette.BRUISE, bruise)
		c = c.lerp(Palette.VEIN, clampf(1.0 - absf(_n(p, 45.0, 13.0)) * 18.0, 0.0, 1.0) * 0.3)
		if face:
			for x in [-1.0, 1.0]:
				c = c.lerp(Palette.EYE, 0.55 * _blob(p, _m(Vector3(0.032, 1.668, 0.08), x), Vector3(0.028, 0.022, 0.03)))
			c = c.lerp(Palette.MOUTH.darkened(0.3), 0.7 * _blob(p, Vector3(0, 1.588, 0.085), Vector3(0.028, 0.014, 0.02)))
			if ((p - Vector3(0, 1.587, 0.09)) / Vector3(0.022, 0.009, 0.03)).length() < 1.0:
				c = Palette.MOUTH.darkened(0.6)
			var wound := clampf(_blob(p, Vector3(-0.045, 1.5, 0.035), Vector3(0.03, 0.035, 0.03)) * (1.4 + 0.6 * _n(p, 60.0, 14.0)), 0.0, 1.0)
			c = c.lerp(Palette.BLOOD_DRY, wound)
			if p.z > 0.05:
				var drip := exp(-pow((p.x - 0.012) / 0.006, 2.0)) * _ss(1.585, 1.55, p.y) * _ss(1.52, 1.55, p.y)
				c = c.lerp(Palette.BLOOD_DRY, 0.8 * drip)
		return c
	var m := Palette.NO_TINT * (1.0 + 0.06 * _fbm(p, 40.0, 2, 21.0))
	if face:
		for x in [-1.0, 1.0]:
			m = m.lerp(m * Palette.REAL_FLUSH_TINT, 0.45 * _blob(p, _m(Vector3(0.045, 1.635, 0.07), x), Vector3(0.025, 0.02, 0.03)))
			m = m.lerp(m * Palette.REAL_FLUSH_TINT, 0.5 * _blob(p, _m(Vector3(0.08, 1.665, -0.005), x), Vector3(0.015, 0.03, 0.025)))
			m = m.lerp(m * Palette.REAL_LID_TINT, 0.35 * _blob(p, _m(Vector3(0.032, 1.678, 0.083), x), Vector3(0.016, 0.008, 0.01)))
			m = m.lerp(m * Palette.REAL_LID_TINT, 0.3 * _blob(p, _m(Vector3(0.032, 1.656, 0.08), x), Vector3(0.016, 0.007, 0.012)))
		m = m.lerp(m * Palette.REAL_FLUSH_TINT, 0.5 * _blob(p, Vector3(0, 1.627, 0.106), Vector3(0.016, 0.015, 0.015)))
		# brows, lips and lids are painted per pixel by the shader (a vertex is ~1 cm apart)
		if stubble and p.y < 1.645 and p.y > 1.53 and p.z > -0.01:
			var mouth := _blob(p, Vector3(0, 1.593, 0.09), Vector3(0.024, 0.009, 0.02))
			m = m.lerp(m * Palette.REAL_STUBBLE_TINT, clampf((1.645 - p.y) / 0.02, 0.0, 1.0) * (1.0 - mouth))
		if p.y < 1.6 and p.z < 0.06:
			m *= 1.0 - 0.08 * _ss(1.6, 1.5, p.y)
	else:
		for x in [-1.0, 1.0]:
			for fz in [0.029, 0.01, -0.009, -0.027]:
				m = m.lerp(m * Palette.REAL_FLUSH_TINT, 0.35 * _blob(p, _m(WRIST, x) + Vector3(0.006 * x, -0.1, fz), Vector3(0.012, 0.012, 0.01)))
	return Color(m.r * 0.5, m.g * 0.5, m.b * 0.5)


## Cloth: a multiplier pattern on the dye (0.5 = the dye), or for a Zombai its final colour.
static func _paint_cloth(p: Vector3, z: bool, shirt: bool) -> Color:
	var w := _fbm(p, 12.0, 2, 31.0)
	if z:
		var base := Palette.WOOL.darkened(0.1) if shirt else Palette.TROUSERS.lightened(0.1)
		var c := base * (1.0 + 0.1 * w)
		c = c.lerp(Palette.GRIME, 0.6 * clampf(_fbm(p, 6.0, 2, 34.0) * 1.5 + 0.2, 0.0, 1.0))
		if shirt:
			var blood := clampf(_blob(p, Vector3(-0.06, 1.42, 0.06), Vector3(0.07, 0.12, 0.08)) * (1.3 + _n(p, 30.0, 35.0)), 0.0, 1.0)
			c = c.lerp(Palette.BLOOD_DRY, 0.85 * blood)
		return c
	var m := 0.5 * (1.0 + 0.08 * w)
	var c2 := Color(m, m, m)
	if not shirt:
		var mud := clampf(_ss(0.45, 0.2, p.y) * (0.6 + 0.6 * _n(p, 20.0, 37.0)), 0.0, 1.0)
		c2 = c2.lerp(Color(m, m, m) * Palette.MUD * 2.0, 0.35 * mud)
	return c2


# ------------------------------------------------------------------ eyes

static func _eyes(z: bool) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var tris := PackedInt32Array()
	const SEG := 14
	const RINGS := 9
	for x in [-1.0, 1.0]:
		var c := _m(EYE_C, x)
		var base := verts.size()
		var turn := Basis(Vector3.UP, -0.06 * x)
		for r in RINGS + 1:
			var th := PI * r / RINGS # 0 at the front
			for s in SEG + 1:
				var ph := TAU * s / SEG
				var d := turn * Vector3(sin(th) * cos(ph), sin(th) * sin(ph), cos(th))
				verts.append(c + d * EYE_R)
				normals.append(d)
				uv2.append(Vector2(th, ph))
		for r in RINGS:
			for s in SEG:
				var i := base + r * (SEG + 1) + s
				tris.append_array([i, i + 1, i + SEG + 1, i + 1, i + SEG + 2, i + SEG + 1])
	return {"verts": verts, "normals": normals, "tris": tris, "uv2": uv2}


# ------------------------------------------------------------------ skinning

## Bone weights for a vertex at rest: up to 4 [bone index] and [weight], by which limb holds it.
static func _weights(p: Vector3, limb: String) -> Array:
	var w := {}
	var y := p.y
	const B := 0.035
	match limb:
		"head":
			w["Head"] = _ss(1.53, 1.6, y)
			w["Neck"] = 1.0 - w["Head"]
		"torso":
			var chain := [["Hips", 1.07], ["Spine", 1.27], ["Chest", 1.48], ["Neck", 1.565], ["Head", 9.0]]
			var prev := 0.0
			for c in chain:
				var top: float = c[1]
				var up := _ss(top - B, top + B, y) if top < 9.0 else 0.0
				var v := clampf((1.0 - up) - prev, 0.0, 1.0)
				if v > 0.0:
					w[c[0]] = v
				prev += v
		"Left", "Right":
			var hand := _ss(WRIST.y + 0.015, WRIST.y - 0.015, y)
			var low := _ss(ELBOW.y + B, ELBOW.y - B, y) - hand
			var up := 1.0 - hand - low
			var chest := _ss(1.36, 1.44, y)
			w[limb + "Hand"] = hand
			w[limb + "LowerArm"] = low
			w[limb + "UpperArm"] = up * (1.0 - 0.6 * chest)
			w["Chest"] = up * 0.6 * chest
		"LeftLeg", "RightLeg":
			var s := limb.trim_suffix("Leg")
			var foot := _ss(0.075, 0.045, y)
			var low2 := _ss(0.5, 0.42, y) - foot
			var up2 := 1.0 - foot - low2
			var hip := _ss(0.86, 0.97, y)
			w[s + "Foot"] = foot
			w[s + "LowerLeg"] = low2
			w[s + "UpperLeg"] = up2 * (1.0 - hip)
			w["Hips"] = up2 * hip
	var pairs := []
	for k in w:
		if w[k] > 0.001:
			pairs.append([w[k], _bone_index[k]])
	pairs.sort_custom(func(a, b): return a[0] > b[0])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([0, 0, 0, 0])
	var tot := 0.0
	for i in mini(4, pairs.size()):
		tot += pairs[i][0]
	for i in mini(4, pairs.size()):
		bones[i] = pairs[i][1]
		weights[i] = pairs[i][0] / tot
	return [bones, weights]


static func _limb_ops(b: float) -> Dictionary:
	return {"torso": _torso(b, 1.0), "Left": _arm(1.0, b, 1.0), "Right": _arm(-1.0, b, 1.0),
		"LeftLeg": _leg(1.0, b, 1.0), "RightLeg": _leg(-1.0, b, 1.0)}


static func _limb_of(name: String, p: Vector3, lo: Dictionary) -> String:
	if name in ["head", "hair", "beard", "hood", "cap", "eyes"]:
		return "head" if p.y > 1.5 or name in ["head", "eyes", "beard", "cap"] else "torso"
	if name == "pack":
		return "torso"
	if name == "hands":
		return "Left" if p.x > 0.0 else "Right"
	var best := "torso"
	var bd := S.eval(lo.torso, p)
	if name in ["shirt", "body", "jerkin", "belt"]:
		for s in ["Left", "Right"]:
			var d := S.eval(lo[s], p)
			if d < bd:
				bd = d
				best = s
	if name in ["trousers", "boots", "body"]:
		for s in ["LeftLeg", "RightLeg"]:
			var d2 := S.eval(lo[s], p)
			if d2 < bd:
				bd = d2
				best = s
	return best


# ------------------------------------------------------------------ building

## The arrays of one part at `lod` (0 near, 1 far): {verts, normals, colors, uvs, uv2, bones,
## weights, tris}. Pure; cached for the session.
static func part_arrays(key: String, lod: int) -> Dictionary:
	var ck := "%s|%d" % [key, lod]
	_mutex.lock()
	var hit: Dictionary = _mesh_cache.get(ck, {})
	_mutex.unlock()
	if not hit.is_empty():
		return hit
	var name := key.split(":")[0]
	var z := key.ends_with(":z")
	var bi := 1
	var a := key.split(":")
	if a.size() > 1 and a[1].is_valid_int() and name in ["hands", "shirt", "belt", "trousers", "jerkin", "pack", "body"]:
		bi = int(a[1])
	var b := girth(bi)
	var geo: Dictionary
	var kind: int
	var paint: Callable
	var pdef := {}
	if name == "eyes":
		geo = _eyes(z)
		kind = EYE
	else:
		pdef = part(key)
		var cell: float = pdef.cell * LOD_SCALE[lod] * (1.0 if name == "hood" or (name == "head" and lod == 0) else FINE_SCALE if name in FINE else CLOTHES_SCALE)
		geo = S.mesh(pdef.fn, pdef.lo, pdef.hi, cell)
		kind = pdef.kind
		if z and pdef.has("zkind"):
			kind = pdef.zkind
		paint = pdef.paint
	var n: int = geo.verts.size()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	colors.resize(n)
	uvs.resize(n)
	uv2.resize(n)
	bones.resize(n * 4)
	weights.resize(n * 4)
	var fn: Callable = pdef.get("fn", Callable())
	var lops := _limb_ops(b)
	for i in n:
		var p: Vector3 = geo.verts[i]
		var k := kind
		var c := Palette.NO_TINT
		if name == "eyes":
			uv2[i] = geo.uv2[i]
			uvs[i] = Vector2(EYE, 1.0 if z else 0.0)
		else:
			c = paint.call(p)
			if name == "belt" and S.eval(pdef.metal, p) < 0.003:
				k = METAL
			if name == "hands" and z:
				c = _paint_skin(p, true, false, false)
			# ambient occlusion: how buried the vertex is, two probes along the normal
			var nn: Vector3 = geo.normals[i]
			var occ := 0.0
			for h in [0.012, 0.035]:
				occ += (h - minf(fn.call(p + nn * h), h)) / h
			c.a = clampf(1.0 - 0.3 * occ, 0.35, 1.0)
			uvs[i] = Vector2(k, 0.0)
		colors[i] = c
		var bw := _weights(p, _limb_of(name, p, lops))
		for j in 4:
			bones[i * 4 + j] = bw[0][j]
			weights[i * 4 + j] = bw[1][j]
	var out := {"verts": geo.verts, "normals": geo.normals, "colors": colors, "uvs": uvs, "uv2": uv2,
		"bones": bones, "weights": weights, "tris": geo.tris}
	_mutex.lock()
	_mesh_cache[ck] = out
	_mutex.unlock()
	return out


## Every part of `shape` merged into one set of arrays.
static func figure_arrays(shape: Dictionary, lod: int) -> Dictionary:
	var out := {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(),
		"uvs": PackedVector2Array(), "uv2": PackedVector2Array(), "bones": PackedInt32Array(),
		"weights": PackedFloat32Array(), "tris": PackedInt32Array()}
	for key in parts_of(shape):
		if _stop:
			break
		if lod == 1 and key.begins_with("eyes"):
			continue # too small to see past 12 m
		var a := part_arrays(key, lod)
		var base: int = out.verts.size()
		for f in ["verts", "normals", "colors", "uvs", "uv2", "bones", "weights"]:
			out[f].append_array(a[f])
		var t: PackedInt32Array = a.tris.duplicate()
		for i in t.size():
			t[i] += base
		out.tris.append_array(t)
	return out


static func mesh_from(a: Dictionary) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.verts
	arr[Mesh.ARRAY_NORMAL] = a.normals
	arr[Mesh.ARRAY_COLOR] = a.colors
	arr[Mesh.ARRAY_TEX_UV] = a.uvs
	arr[Mesh.ARRAY_TEX_UV2] = a.uv2
	arr[Mesh.ARRAY_BONES] = a.bones
	arr[Mesh.ARRAY_WEIGHTS] = a.weights
	arr[Mesh.ARRAY_INDEX] = a.tris
	# the rest position, so paint and grain stay put on a moving body (the shader's CUSTOM0)
	var rest := PackedFloat32Array()
	rest.resize(a.verts.size() * 3)
	var i := 0
	for v in a.verts:
		rest[i] = v.x
		rest[i + 1] = v.y
		rest[i + 2] = v.z
		i += 3
	arr[Mesh.ARRAY_CUSTOM0] = rest
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.surface_set_material(0, material())
	return m


static func _all_arrays(shape: Dictionary) -> Array:
	return [figure_arrays(shape, 0), figure_arrays(shape, 1)]


## The LOD meshes of a shape, built now on this thread (tests, previews).
static func meshes_now(shape: Dictionary) -> Array:
	var key := key_of(shape)
	_mutex.lock()
	var hit: Array = _figure_cache.get(key, [])
	_mutex.unlock()
	if not hit.is_empty():
		return hit
	var ms := []
	for a in _all_arrays(shape):
		ms.append(mesh_from(a))
	_mutex.lock()
	_figure_cache[key] = ms
	_mutex.unlock()
	return ms


# ------------------------------------------------------------------ dressing a carved figure

## Gives `sk` (a Carved rig: AvatarSkeleton with a "Mesh" child) the realistic body for `st`
## (Carved.style / zombai_style) as soon as it is built, off the main thread. Until then the
## carved figure stands in. `sync` builds it now instead (tests, previews).
static func dress(sk: Skeleton3D, st: Dictionary, sync := false) -> void:
	if not sync and not wanted():
		return
	var shape := shape_of(st)
	var key := key_of(shape)
	_set_dyes(sk, st)
	_mutex.lock()
	var ready: Array = _figure_cache.get(key, [])
	_mutex.unlock()
	if not ready.is_empty() or sync:
		_wear(sk, meshes_now(shape))
		return
	_mutex.lock()
	if not _pending.has(key):
		_pending[key] = []
	(_pending[key] as Array).append(weakref(sk))
	_mutex.unlock()
	_enqueue(shape, true) # a figure on screen goes before a walker that might show


## Starts building `st`'s body now (Zombai variants at setup), so it is ready when one shows.
static func prepare(st: Dictionary) -> void:
	if not wanted():
		return
	var shape := shape_of(st)
	_mutex.lock()
	var known := _built.has(key_of(shape)) or _figure_cache.has(key_of(shape))
	_mutex.unlock()
	if not known:
		_enqueue(shape, false)


## Queues `shape` for the one builder thread (one core, so the game never stalls), at the
## front when `first`. A shape already queued only moves up.
static func _enqueue(shape: Dictionary, first: bool) -> void:
	var key := key_of(shape)
	_mutex.lock()
	var at := -1
	for i in _queue.size():
		if key_of(_queue[i]) == key:
			at = i
	if at >= 0 and first:
		_queue.remove_at(at)
		at = -1
	if at < 0:
		if first:
			_queue.push_front(shape)
		else:
			_queue.append(shape)
	var start := not _busy and not _stop
	if start:
		_busy = true
	_mutex.unlock()
	if start:
		if _thread != null:
			_thread.wait_to_finish() # already done (it cleared _busy on its way out)
		_thread = Thread.new()
		_thread.start(_drain, Thread.PRIORITY_LOW)


## True where a realistic body is worth building: anywhere with a screen. The headless server,
## bots and tests keep the carved figures (and start no thread).
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless"


## Stops the builder thread and waits for it (the client calls it on the way out, so quitting
## never leaves it building).
static func finish() -> void:
	_mutex.lock()
	_stop = true
	_queue.clear()
	_mutex.unlock()
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


static var _built := {} ## keys the builder thread has done (their meshes may still be on the way)


static func _drain() -> void:
	while true:
		_mutex.lock()
		if _queue.is_empty():
			_busy = false
			_mutex.unlock()
			return
		var shape: Dictionary = _queue.pop_front()
		var key := key_of(shape)
		var done := _built.has(key)
		_built[key] = true
		_mutex.unlock()
		if not done:
			var arrays := _all_arrays(shape)
			if _stop:
				_mutex.lock()
				_busy = false
				_mutex.unlock()
				return
			_finish.bind(shape, arrays).call_deferred()


static func _finish(shape: Dictionary, arrays: Array) -> void:
	var key := key_of(shape)
	var ms := []
	for a in arrays:
		ms.append(mesh_from(a))
	_mutex.lock()
	_figure_cache[key] = ms
	var waiting: Array = _pending.get(key, [])
	_pending.erase(key)
	_mutex.unlock()
	for w in waiting:
		var sk = (w as WeakRef).get_ref()
		if sk != null and is_instance_valid(sk):
			_wear(sk, ms)


## The realistic body for `st` if it is built, else [] (ZombaiFigures).
static func ready_meshes(st: Dictionary) -> Array:
	_mutex.lock()
	var hit: Array = _figure_cache.get(key_of(shape_of(st)), [])
	_mutex.unlock()
	return hit


## True once the realistic body is on `sk`.
static func is_dressed(sk: Skeleton3D) -> bool:
	return sk.get_node_or_null("Real0") != null


## Puts the LOD meshes on `sk`; its carved "Mesh" stays on as the far LOD (past 32 m). LOD 0
## casts no shadow: a LOD 1 stand-in casts it, so the sun's cascades never draw the full body.
static func _wear(sk: Skeleton3D, ms: Array) -> void:
	if is_dressed(sk):
		return
	var old := sk.get_node_or_null("Mesh") as MeshInstance3D
	var spec := [["Real0", 0, 0.0, ranges[0], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF],
		["RealShadow", 1, 0.0, ranges[0], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY],
		["Real1", 1, ranges[0], ranges[1], GeometryInstance3D.SHADOW_CASTING_SETTING_ON]]
	for s in spec:
		var mi := MeshInstance3D.new()
		mi.name = s[0]
		mi.mesh = ms[s[1]]
		mi.skin = AvatarSkeleton.skin()
		mi.cast_shadow = s[4]
		mi.visibility_range_begin = s[2]
		mi.visibility_range_end = s[3]
		mi.visibility_range_begin_margin = 0.0
		mi.visibility_range_end_margin = 0.0
		mi.material_override = sk.get_meta("real_material", material())
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
	if old != null:
		old.visibility_range_begin = ranges[1]
		old.visibility_range_begin_margin = 0.0


static func _set_dyes(sk: Skeleton3D, st: Dictionary) -> void:
	var m := look_material(st)
	sk.set_meta("real_material", m)
	for n in ["Real0", "RealShadow", "Real1"]:
		var mi := sk.get_node_or_null(n) as MeshInstance3D
		if mi != null:
			mi.material_override = m


## The material for `st`'s dyes (skin, hair, tunic, trousers): the shared shader with the dyes
## set, one per set of dyes and shared by everyone wearing them. Not instance uniforms, which
## the Compatibility renderer (older GPUs, and the smoke test) does not have.
static func look_material(st: Dictionary) -> ShaderMaterial:
	var d := {"skin_dye": st.get("skin", Palette.skin_tone(3)), "hair_dye": st.get("hair_col", Palette.HAIR[1]),
		"tunic_dye": st.get("tunic", Palette.CLOTH[0]), "trousers_dye": st.get("trousers", Palette.TROUSERS)}
	var key := "%s %s %s %s" % [(d.skin_dye as Color).to_html(), (d.hair_dye as Color).to_html(),
		(d.tunic_dye as Color).to_html(), (d.trousers_dye as Color).to_html()]
	if not _look_materials.has(key):
		var m := material().duplicate() as ShaderMaterial
		for k in d:
			m.set_shader_parameter(k, d[k])
		_look_materials[key] = m
	return _look_materials[key]


# ------------------------------------------------------------------ the material

const SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 skin_dye : source_color = vec4(0.7, 0.5, 0.4, 1.0);
uniform vec4 hair_dye : source_color = vec4(0.2, 0.14, 0.1, 1.0);
uniform vec4 tunic_dye : source_color = vec4(0.5, 0.45, 0.35, 1.0);
uniform vec4 trousers_dye : source_color = vec4(0.27, 0.25, 0.22, 1.0);
uniform vec4 eye_white : source_color;
uniform vec4 iris : source_color;
uniform vec4 dead_eye : source_color;
uniform vec4 lip_tint : source_color;
uniform vec4 dead_lid : source_color;
varying vec3 lp;
varying vec3 ln;
varying flat int kind;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float height(vec3 p, int k) {
	if (k == 0 || k == 8) return vn(p * 900.0) * 0.6 + vn(p * 2070.0) * 0.4; // pores
	if (k == 1) return vn(p * vec3(2400.0, 500.0, 260.0)); // strands
	if (k == 4) return vn(p * 260.0) * 0.6 + vn(p * 600.0) * 0.4; // grain
	if (k == 5) return vn(p * 500.0);
	return vn(p * 300.0); // cloth
}
void vertex() {
	lp = CUSTOM0.xyz;
	ln = NORMAL;
	kind = int(UV.x + 0.5);
}
void fragment() {
	int k = kind;
	vec3 pat = COLOR.rgb;
	float ao = COLOR.a;
	vec3 c;
	float rough = 0.9;
	float spec = 0.3;
	float metal = 0.0;
	float amp = 0.00008;
	if (k == 0) {
		c = skin_dye.rgb * pat * 2.0; rough = 0.56; spec = 0.45; amp = 0.00022;
		if (lp.y > 1.55 && lp.z > 0.05) {
			// brows the colour of the hair, thinning toward the temple
			vec3 q = vec3(abs(lp.x), lp.y, lp.z) - vec3(0.029, 1.6955, 0.09);
			q = vec3(q.x * cos(0.45) + q.z * sin(0.45), q.y, -q.x * sin(0.45) + q.z * cos(0.45));
			q = vec3(q.x * cos(0.06) - q.y * sin(0.06), q.x * sin(0.06) + q.y * cos(0.06), q.z);
			float h = 0.0042 - 0.0016 * clamp(q.x / 0.02, 0.0, 1.0);
			float e = exp(-(pow(q.x / 0.021, 4.0) + pow((q.y - 0.001) / h, 2.0) + pow(q.z / 0.02, 2.0)));
			float streak = 0.55 + 0.45 * vn(lp * vec3(150.0, 500.0, 500.0));
			c = mix(c, mix(hair_dye.rgb, c * 0.35, 0.45), clamp(e * streak * 0.9, 0.0, 1.0));
			// lips
			vec3 u = (lp - vec3(0.0, 1.598, 0.088)) / vec3(0.024, 0.0055, 0.012);
			vec3 l = (lp - vec3(0.0, 1.587, 0.086)) / vec3(0.021, 0.0065, 0.012);
			float lip = max(exp(-dot(u, u)), exp(-dot(l, l)));
			c = mix(c, c * lip_tint.rgb, 0.85 * lip);
			rough = mix(rough, 0.4, lip);
		}
	}
	else if (k == 1) {
		float s = vn(lp * vec3(1800.0, 420.0, 200.0)) * 0.6 + vn(lp * vec3(700.0, 160.0, 90.0)) * 0.4;
		c = hair_dye.rgb * pat * 2.0 * (0.7 + 0.6 * s); rough = 0.55; spec = 0.45; amp = 0.00012;
	}
	else if (k == 2) { c = tunic_dye.rgb * pat * 2.0; rough = 0.95; }
	else if (k == 3) { c = trousers_dye.rgb * pat * 2.0; rough = 0.97; spec = 0.25; amp = 0.0001; }
	else if (k == 4) { c = pow(pat, vec3(2.2)); rough = 0.55; spec = 0.4; amp = 0.0003; }
	else if (k == 5) { c = pow(pat, vec3(2.2)); rough = 0.38; metal = 1.0; amp = 0.0002; }
	else if (k == 6) {
		float a = UV2.x; float ang = UV2.y;
		float ir = 0.5; float pr = 0.2;
		vec3 sclera = eye_white.rgb * (1.0 - 0.25 * smoothstep(0.9, 1.6, a));
		float fib = 0.75 + 0.25 * sin(ang * 60.0);
		vec3 ic = iris.rgb * fib * mix(1.4, 0.6, smoothstep(pr, ir, a));
		ic = mix(ic, vec3(0.02), smoothstep(ir - 0.06, ir, a) * 0.7);
		c = mix(ic, sclera, smoothstep(ir - 0.02, ir + 0.03, a));
		c = mix(vec3(0.005), c, smoothstep(pr - 0.02, pr + 0.01, a));
		if (UV.y > 0.5) { c = mix(c, dead_eye.rgb, 0.7); }
		rough = 0.04 + 0.25 * UV.y; spec = 0.8; amp = 0.0;
		// the lids: an almond opening, a dark lash line on top, the lid's shadow on the eye
		float ex = sin(a) * cos(ang);
		float ey = sin(a) * sin(ang);
		float open = UV.y > 0.5 ? 0.27 : 0.35;
		float rr = (a < 1.3) ? pow(ex / 0.9, 2.0) + pow((ey + 0.03) / open, 2.0) : 9.0;
		c *= mix(1.0, 0.55, smoothstep(0.35, 1.0, rr) * step(0.0, ey));
		float lid = smoothstep(0.96, 1.04, rr);
		vec3 lc = (UV.y > 0.5 ? dead_lid.rgb : skin_dye.rgb) * 0.82;
		lc = mix(lc, lc * 0.25, smoothstep(1.35, 1.0, rr) * step(0.0, ey));
		c = mix(c, lc, lid);
		rough = mix(rough, 0.6, lid); spec = mix(spec, 0.4, lid);
		CLEARCOAT = 1.0 - lid; CLEARCOAT_ROUGHNESS = 0.02;
	}
	else if (k == 8) { c = pow(pat, vec3(2.2)); rough = 0.62; spec = 0.4; amp = 0.00022; }
	else { c = pow(pat, vec3(2.2)); rough = 0.95; }
	c *= 0.96 + 0.08 * vn(lp * 60.0);
	ALBEDO = c * mix(1.0, ao, k == 0 ? 0.35 : 0.6);
	AO = ao;
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = clamp(rough + 0.12 * (vn(lp * 90.0) - 0.5), 0.03, 1.0);
	SPECULAR = spec;
	METALLIC = metal;
	if (amp > 0.0) {
		float e = 0.00035;
		float h0 = height(lp, k);
		vec3 g = vec3(height(lp + vec3(e,0,0), k) - h0, height(lp + vec3(0,e,0), k) - h0, height(lp + vec3(0,0,e), k) - h0) / e;
		vec3 n = normalize(ln);
		vec3 nb = normalize(n - amp * (g - dot(g, n) * n));
		vec3 nv = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(nb, 0.0))).xyz);
		NORMAL = nv;
	}
	if (k == 2 || k == 3 || k == 7) {
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		ROUGHNESS = mix(ROUGHNESS, 1.0, f * 0.7); // the soft sheen of wool and linen
	}
}
"""


## Drops every built body and the material (tests, so nothing outlives them).
static func forget() -> void:
	_mutex.lock()
	_mesh_cache.clear()
	_figure_cache.clear()
	_built.clear()
	_mutex.unlock()
	_material = null
	_look_materials.clear()


## The base material: every look's material is a copy with its dyes (look_material).
static func material() -> ShaderMaterial:
	if _material == null:
		var sh := Shader.new()
		sh.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = sh
		_material.set_shader_parameter("eye_white", Palette.REAL_EYE_WHITE)
		_material.set_shader_parameter("iris", Palette.REAL_IRIS)
		_material.set_shader_parameter("dead_eye", Palette.REAL_DEAD_EYE)
		_material.set_shader_parameter("lip_tint", Palette.REAL_LIP_TINT)
		_material.set_shader_parameter("dead_lid", ZombaiBody.flesh(1).darkened(0.2))
	return _material
