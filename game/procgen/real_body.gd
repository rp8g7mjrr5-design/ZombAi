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
const MAX_TRIS := 30000 ## LOD 0 for any look, as drawn (shown_tris; tests; 26,000 until the owner asked for more detail, 2026-12-03)
const MAX_TRIS_FAR := 5000 ## LOD 1 for any look (tests)
const LOD_SCALE := [1.0, 2.2] ## how much coarser each LOD samples
const FINE := ["head", "hair", "beard", "hands", "fists", "belt"] ## parts sampled finer than the clothes (face, fingers, buckle)
const PALM_SCALE := 1.2 ## the near hands' palms (their fingers are tubes) against FINE_SCALE
const FINE_SCALE := 1.25 ## the fine parts, against the cells written in part() (the near face
## and a hood's thin cowl keep the cell written there)
const FAR_INSET := 0.006 ## metres the far body sits inside the near one (it casts both shadows)
const CLOTHES_SCALE := 1.8 ## everything else, coarser (folds read at a 3 cm cell; seams and stitches are painted)

## What a vertex is made of (the shader's UV.x): decides its dye, roughness and grain.
enum { SKIN, HAIR, TUNIC, TROUSERS, LEATHER, METAL, EYE, CLOTH, ZSKIN }
## Which garment a vertex belongs to (the shader's UV.y; the eyes keep it for "dead"): the
## shader draws that garment's seams, stitching, panels and weave per pixel from the rest
## position, detail a 2 cm vertex grid cannot hold (owner, 2026-12-03: "everything looks too
## smooth").
enum { R_NONE, R_SLEEVE, R_JERKIN, R_BELT, R_BOOT, R_PACK, R_HOOD, R_SHIRT, R_TROUSER, R_CAP, R_ZSHIRT, R_BRACER, R_WRAP, R_MANTLE, R_SATCHEL, R_HAND, R_FIST }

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
static var _state_materials := {} ## "look material id|wince|mud|blood" -> ShaderMaterial (state_material)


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
	var hw := int(st.get("headwear", 0))
	return {"build": build, "face": int(st.get("face", 0)), "hair": int(st.get("hair", 0)),
		"beard": int(st.get("beard", 0)), "headwear": hw, "zombai": z,
		"brute": bool(st.get("brute", false)) and z, # Carved.brute_style: limbs packed with muscle, not wasted
		"mantle": bool(st.get("mantle", false)) and hw != 1 and not z, # a hood has its own cowl
		"satchel": bool(st.get("satchel", false)) and not z,
		# a hood's cowl or a mantle's collar covers the throat
		"hood_dye": int(st.get("hood_dye", 0)) if hw == 1 and not z else 0,
		"scarf": int(st.get("scarf", -1)) if hw != 1 and not bool(st.get("mantle", false)) and not z else -1}


static func key_of(shape: Dictionary) -> String:
	return "%d.%d.%d.%d.%d.%d%s" % [shape.build, shape.face, shape.hair, shape.beard, shape.headwear, 1 if shape.zombai else 0,
		(".m" if shape.get("mantle", false) else "") + (".s" if shape.get("satchel", false) else "") + (".b" if shape.get("brute", false) else "")
		+ (".k%d" % int(shape.scarf) if int(shape.get("scarf", -1)) >= 0 else "")
		+ (".h%d" % int(shape.hood_dye) if int(shape.get("hood_dye", 0)) > 0 else "")]


const BRUTE_LIMB := 1.06 ## a brute's limb girth against a living traveller's 1.0 and a walker's wasted 0.86: corded arms and thighs, never puffed (more and the arms swell into the chest)

## Girth for a build index (Lean, Average, Sturdy, Broad).
static func girth(build: int) -> float:
	return [0.92, 1.0, 1.08, 1.16][clampi(build, 0, 3)]


## The parts a shape is made of: [part key, ...]. Each part depends only on what it needs.
static func parts_of(shape: Dictionary) -> Array:
	var z := "z" if shape.zombai else ""
	var zb := "zb" if shape.get("brute", false) else z # the brute's limbs and the rags over them
	var face: int = shape.face
	# (the head's second field: 1 stubble, painted; 2 a beard over the jaw, which the base
	# head's jaw tucks under, _tuck)
	var out := ["head:%d:%d:%s" % [face, 1 if shape.beard == 1 else (2 if shape.beard in [2, 3] else 0), z],
		"hands:%d" % shape.build,
		"shirt:%d:%s" % [shape.build, zb], "sleeves:%d:%s" % [shape.build, zb], "belt:%d" % shape.build,
		"trousers:%d:%s" % [shape.build, zb], "boots", "eyes:%s" % z]
	if not shape.zombai:
		out.append("fists:%d" % shape.build) # near body only (figure_arrays), shown by set_fist
		out.append("jerkin:%d" % shape.build)
		out.append(("satchel:%d" if shape.get("satchel", false) else "pack:%d") % shape.build)
		out.append("bracers:%d" % shape.build)
		out.append("wraps:%d" % shape.build)
	else:
		out.append("body:%d:%s" % [shape.build, zb] if shape.get("brute", false) else "body:%d" % shape.build)
	if shape.hair != 5:
		out.append("hair:%d:%d:%d:%s" % [shape.hair, face, shape.headwear, z])
	if shape.beard >= 2:
		out.append("beard:%d:%d" % [shape.beard, face])
	if shape.get("mantle", false):
		out.append("mantle:%d" % shape.build)
	if int(shape.get("scarf", -1)) >= 0:
		out.append("scarf:%d" % int(shape.scarf))
	if shape.headwear == 1:
		var hd := int(shape.get("hood_dye", 0))
		out.append("hood:%d" % face if hd <= 0 else "hood:%d:%d" % [face, hd])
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
## `digits` false leaves out the fingers and thumb (the near body draws them as tubes,
## _digits; the meshing grid broke them into stubs and webbing).
static func _hand(x: float, b: float, z := true, digits := true) -> Array:
	var wr := _m(WRIST, x)
	var o := [S.box(wr + Vector3(-0.004 * x, -0.052, 0.004), Vector3(0.0125, 0.046, 0.039), 0.012),
		S.rc(wr + Vector3(0, 0.02, 0), wr + Vector3(0, -0.01, 0.002), 0.026 * b, 0.024, S.UNION, 0.015),
		S.ell(wr + Vector3(-0.008 * x, -0.035, 0.03), Vector3(0.012, 0.03, 0.016), S.UNION, 0.01)]
	var ds := _digits(x, false)
	o.append_array(_digit_ops(ds if digits else [_thumb_root(ds)], 0.004))
	o.append(S.rc(_m(ELBOW, x), wr, 0.037 * b, 0.026 * b, S.UNION, 0.02))
	o.append(S.plane(Vector3.UP, 0.92 if z else 0.885, S.CLIP, 0.003)) # (inside a bracer from there)
	return o


## The joints of a hand's four fingers and thumb, open (relaxed, curled a little) or rolled
## into a fist: [{p: PackedVector3Array, r: PackedFloat32Array}], fingers first. A finger's
## first joint is its knuckle, buried in the palm; each joint is thinner than the last.
static func _digits(x: float, fist: bool) -> Array:
	var wr := _m(WRIST, x)
	var out := []
	var fz := [0.027, 0.009, -0.009, -0.026] if fist else [0.029, 0.01, -0.009, -0.027]
	var fl := ([[0.042, 0.026, 0.018], [0.045, 0.028, 0.019], [0.043, 0.026, 0.018], [0.034, 0.02, 0.016]] if fist
		else [[0.044, 0.026, 0.02], [0.048, 0.029, 0.021], [0.045, 0.027, 0.02], [0.035, 0.02, 0.018]])
	var fr := [0.0094, 0.0098, 0.0092, 0.0082] if fist else [0.0092, 0.0096, 0.009, 0.008]
	var curl := [1.5, 1.55, 1.25] if fist else [0.28, 0.5, 0.5]
	var taper := 0.9 if fist else 0.88
	for i in 4:
		var a: Vector3 = wr + Vector3(-0.002 * x, (-0.092 - (0.003 if i in [1, 2] else 0.0)) if fist else (-0.095 - (0.004 if i in [1, 2] else 0.0)), fz[i])
		var ang := 0.05 * i if fist else 0.15 + 0.05 * i
		var r: float = fr[i]
		var p := PackedVector3Array([a])
		var rr := PackedFloat32Array([r])
		for s in 3:
			ang += curl[s]
			var dv := Vector3(-sin(ang) * x, -cos(ang), (-0.004 if fist else -0.012) * (i - 1.5))
			a = a + dv.normalized() * fl[i][s]
			r *= taper
			p.append(a)
			rr.append(r)
		out.append({"p": p, "r": rr})
	var t := wr + Vector3(-0.006 * x, -0.03, 0.03)
	var tp := PackedVector3Array([t])
	var segs := ([[0.036, Vector3(-0.35 * x, -0.8, 0.35)], [0.03, Vector3(-0.55 * x, -0.45, -0.35)], [0.024, Vector3(-0.3 * x, -0.1, -0.95)]] if fist
		else [[0.04, Vector3(-0.25 * x, -0.65, 0.6)], [0.032, Vector3(-0.35 * x, -0.85, 0.3)], [0.026, Vector3(-0.45 * x, -0.85, 0.1)]])
	for seg in segs:
		t = t + (seg[1] as Vector3).normalized() * seg[0]
		tp.append(t)
	out.append({"p": tp, "r": PackedFloat32Array([0.0122, 0.0112, 0.0102, 0.0092])})
	return out


## The digits as round cones for the distance field (the far body; and every body's ambient
## occlusion, which probes the whole hand).
static func _digit_ops(ds: Array, k: float) -> Array:
	var o := []
	for d in ds:
		var p: PackedVector3Array = d.p
		var r: PackedFloat32Array = d.r
		for s in p.size() - 1:
			o.append(S.rc(p[s], p[s + 1], r[s], r[s + 1], S.UNION, k))
	return o


## The thumb's first bone, which lies inside the ball of the thumb: the palm keeps it (a tube
## there read as a long sausage off the wrist).
static func _thumb_root(ds: Array) -> Dictionary:
	var d: Dictionary = ds[4]
	return {"p": (d.p as PackedVector3Array).slice(0, 2), "r": (d.r as PackedFloat32Array).slice(0, 2)}


## The near body's fingers and thumb for both hands: smooth tubes, a little flatter than
## round, with a fingernail's paint (S.tube). The first joint sits 1 cm back inside the palm.
static func _digit_tubes() -> Dictionary:
	var g := {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "tris": PackedInt32Array(), "nail": PackedFloat32Array()}
	for x in [-1.0, 1.0]:
		var ds := _digits(x, false)
		for i in ds.size():
			var p: PackedVector3Array = (ds[i].p as PackedVector3Array).duplicate()
			var r: PackedFloat32Array = (ds[i].r as PackedFloat32Array).duplicate()
			if i == 4: # the thumb grows from its ball (_thumb_root)
				p = p.slice(1)
				r = r.slice(1)
			else: # the finger's middle joints a little proud of the bones between
				r[1] *= 1.05
				r[2] *= 1.06
			# buried: a finger 1 cm back into the palm, the thumb deeper and thinner into its ball
			p.insert(0, p[0] + (p[0] - p[1]).normalized() * (0.018 if i == 4 else 0.01))
			r.insert(0, r[0] * (0.8 if i == 4 else 1.05))
			g = S.merge(g, S.tube(p, r, Vector3(x, 0, 0), 0.84, 10, 2, true))
	return g


## A closed fist (owner, 2026-12-17: "when we block our hands should be in a fist"): the same
## palm and wrist as _hand, the four fingers rolled tight into the palm (knuckles out, the
## middle bones back along the palm, the tips tucked in) and the thumb laid across the front of
## the first two. Shown in place of the open hand while you guard or fight bare-handed
## (set_fist); near body only. Its fingers stay in the distance field: rolled tight, they
## press together as a real fist's do, where tubes folded into shards at the sharp curls.
static func _fist(x: float, b: float) -> Array:
	var wr := _m(WRIST, x)
	var o := [S.box(wr + Vector3(-0.004 * x, -0.052, 0.004), Vector3(0.0125, 0.046, 0.039), 0.012),
		S.rc(wr + Vector3(0, 0.02, 0), wr + Vector3(0, -0.01, 0.002), 0.026 * b, 0.024, S.UNION, 0.015),
		S.ell(wr + Vector3(-0.008 * x, -0.035, 0.03), Vector3(0.012, 0.03, 0.016), S.UNION, 0.01)]
	for d in _digits(x, true).slice(0, 4):
		var k0: Vector3 = (d.p as PackedVector3Array)[0]
		o.append(S.sphere(k0 + Vector3(0.003 * x, -0.004, 0), (d.r as PackedFloat32Array)[0] * 1.12, S.UNION, 0.004)) # the knuckle
	o.append_array(_digit_ops(_digits(x, true), 0.005))
	o.append(S.rc(_m(ELBOW, x), wr, 0.037 * b, 0.026 * b, S.UNION, 0.02))
	o.append(S.plane(Vector3.UP, 0.92, S.CLIP, 0.003)) # (inside a bracer from there)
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
	var brute := key.ends_with(":zb")
	var z := key.ends_with(":z") or brute
	var g := BRUTE_LIMB if brute else (0.86 if z else 1.0)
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
			var pl := _hand(1.0, b, true, false)
			var pr := _hand(-1.0, b, true, false)
			return {"fn": func(p: Vector3) -> float: return minf(S.eval(hl, p), S.eval(hr, p)),
				"palm": func(p: Vector3) -> float: return minf(S.eval(pl, p), S.eval(pr, p)),
				"lo": Vector3(-0.37, 0.6, -0.08), "hi": Vector3(0.37, 0.95, 0.1), "cell": 0.0095,
				"kind": SKIN, "zkind": ZSKIN, "region": R_HAND, "paint": func(p: Vector3) -> Color: return _paint_skin(p, false, false, false)}
		"fists":
			var fl := _fist(1.0, b)
			var fr := _fist(-1.0, b)
			return {"fn": func(p: Vector3) -> float: return minf(S.eval(fl, p), S.eval(fr, p)),
				"lo": Vector3(-0.37, 0.6, -0.08), "hi": Vector3(0.37, 0.95, 0.1), "cell": 0.0095,
				"kind": SKIN, "region": R_FIST, "paint": func(p: Vector3) -> Color: return _paint_skin(p, false, false, false)}
		"body":
			var gb := BRUTE_LIMB if brute else 0.86 # a walker wasted, a brute's limbs packed
			var t := _torso(b, 0.86)
			var limbs := []
			for x in [-1.0, 1.0]:
				limbs.append(S.group(_arm(x, b, gb), S.UNION, 0.025))
				limbs.append(S.group(_leg(x, b, gb), S.UNION, 0.04))
			var ops2: Array = t + limbs
			return {"fn": func(p: Vector3) -> float: return S.eval(ops2, p),
				"lo": Vector3(-0.36, 0.05, -0.2), "hi": Vector3(0.36, 1.5, 0.2), "cell": 0.026,
				"kind": ZSKIN, "paint": func(p: Vector3) -> Color: return _paint_skin(p, true, false, false)}
		"shirt":
			return _shirt(b, g, z)
		"sleeves":
			return _sleeves(b, g, z)
		"bracers":
			return _bracers(b)
		"wraps":
			return _wraps(b)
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
		"satchel":
			return _satchel(b)
		"hair":
			return _hair(int(a[1]), int(a[2]), int(a[3]), z)
		"beard":
			return _beard(int(a[1]), int(a[2]))
		"hood":
			return _hood(int(a[1]), int(a[2]) if a.size() > 2 else 0)
		"mantle":
			return _mantle(b)
		"scarf":
			return _scarf(int(a[1]))
		"cap":
			return _cap(int(a[1]))
	return {}


## The shirt-tunic's body. The sleeves are their own part (`_sleeves`), meshed apart from it,
## so an arm never webs to the side, the belt or the hip however close they hang (owner,
## 2026-12-03: "our arms look connected weird to our belt"). The torso grown 1 cm, a skirt
## that follows the hips under the jerkin and flares below its hem, the neck opening and the
## slit at the throat.
static func _shirt_ops(b: float, g: float) -> Array:
	return [S.group(_torso(b, g), S.UNION, 0.0, 0.01),
		S.ell(Vector3(0, 0.84, -0.02), Vector3(0.205 * b, 0.19, 0.138 * b), S.UNION, 0.03),
		S.plane(Vector3.DOWN, -0.79, S.CLIP, 0.004),
		S.ell(Vector3(0, 1.5, 0.015), Vector3(0.072, 0.06, 0.075), S.CUT, 0.008),
		S.box(Vector3(0, 1.44, 0.12), Vector3(0.006, 0.04, 0.05), 0.003, S.CUT, 0.004)]


static func _shirt(b: float, g: float, z: bool) -> Dictionary:
	var ops := _shirt_ops(b, g)
	var over: Array = [S.group(_belt_ring(b))] + _sleeve_ops(b, g)
	if not z:
		over.append(S.group(_jerkin_ops(b)))
		# under the jerkin only what shows is kept (the skirt, the shoulders, the armholes, the
		# neck and the lacing gap), so the triangles go where they are seen
		ops.append(S.group([S.plane(Vector3.UP, 0.985, S.MIN), S.plane(Vector3.DOWN, -1.42, S.MIN),
			S.ell(Vector3(0.215, 1.37, 0.0), Vector3(0.1, 0.15, 0.12), S.MIN),
			S.ell(Vector3(-0.215, 1.37, 0.0), Vector3(0.1, 0.15, 0.12), S.MIN),
			S.ell(Vector3(0, 1.47, 0.07), Vector3(0.08, 0.15, 0.11), S.MIN),
			S.box(Vector3(0, 1.17, 0.15 * b), Vector3(0.035, 0.26, 0.08), 0.0, S.MIN)], S.CLIP, 0.004))
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var y := p.y
		var w := _fbm(p, 16.0, 2, 3.0)
		# the skirt hangs in folds below the jerkin, flares a little, and ends in a turned hem
		var drape := _ss(0.95, 0.8, y)
		var ang := atan2(p.x, p.z + 0.01)
		d -= 0.022 * drape + 0.0018 * w + (sin(ang * 11.0 + 2.5 * w) * 0.0045) * drape
		d -= 0.003 * _ss(0.816, 0.797, y)
		# pull folds from the shoulder blades and the chest where the arms hang
		d -= 0.002 * sin(ang * 7.0 + y * 30.0 + 2.0 * w) * _ss(1.15, 1.3, y) * _ss(1.47, 1.38, y)
		if z:
			d = S.smax(d, (_fbm(p, 14.0, 2, 100.0) - 0.3) * 0.05, 0.003)
		return S.smax(d, 0.79 - y, 0.004) # the flare never drops the hem
	return {"fn": fn, "lo": Vector3(-0.29, 0.77, -0.19), "hi": Vector3(0.29, 1.57, 0.2), "cell": 0.019 * (1.2 if z else 1.0),
		"kind": CLOTH if z else TUNIC, "region": R_ZSHIRT if z else R_SHIRT, "occ": func(p: Vector3) -> float: return S.eval(over, p),
		"paint": func(p: Vector3) -> Color: return _paint_cloth(p, z, true, Vector2(100.0, 0.3))}


## The x of an arm's bone at height `y`, at rest (shoulder, elbow, wrist).
static func _arm_x(y: float) -> float:
	if y > ELBOW.y:
		return lerpf(ELBOW.x, SHOULDER.x, clampf((y - ELBOW.y) / (SHOULDER.y - ELBOW.y), 0.0, 1.0))
	return lerpf(ELBOW.x, WRIST.x, clampf((ELBOW.y - y) / (ELBOW.y - WRIST.y), 0.0, 1.0))


## Both sleeves: each arm grown 1.1 cm, ending in a cuff above the wrist and cut off inside the
## shoulder, where the shirt's body covers the seam.
static func _sleeve_ops(b: float, g: float) -> Array:
	var o := []
	for x in [-1.0, 1.0]:
		o.append(S.group([S.group(_arm(x, b, g), S.UNION, 0.0, 0.011),
			S.plane(Vector3.DOWN, -0.875, S.CLIP, 0.004),
			S.plane(Vector3(-x, 0, 0), -0.17, S.CLIP, 0.006)], S.MIN))
	return o


static func _sleeves(b: float, g: float, z: bool) -> Dictionary:
	var ops := _sleeve_ops(b, g)
	var body := _shirt_ops(b, g)
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var y := p.y
		var w := _fbm(p, 18.0, 2, 4.0)
		# cloth bunches in rings at the elbow and above the cuff
		var bunch := exp(-pow((y - 1.1) / 0.05, 2.0)) + 0.8 * exp(-pow((y - 0.93) / 0.04, 2.0))
		d -= 0.0015 * w + (0.0034 * sin(y * 130.0 + 4.0 * w) + 0.0012) * bunch
		# and twists in long diagonal folds down the upper arm and forearm
		var around := atan2(p.z, absf(p.x) - _arm_x(y))
		d -= 0.0018 * sin(around * 3.0 + y * 55.0 + 3.0 * w) * (1.0 - bunch * 0.5)
		d -= 0.003 * _ss(0.9, 0.882, y) # the cuff, turned back once
		if z:
			d = S.smax(d, (_fbm(p, 14.0, 2, 101.0) - 0.3) * 0.05, 0.003)
		return d
	return {"fn": fn, "lo": Vector3(-0.36, 0.85, -0.12), "hi": Vector3(0.36, 1.5, 0.12), "cell": 0.0165 * (1.2 if z else 1.0),
		"kind": CLOTH if z else TUNIC, "region": R_SLEEVE, "occ": func(p: Vector3) -> float: return S.eval(body, p),
		"paint": func(p: Vector3) -> Color: return _paint_cloth(p, z, true, Vector2(101.0, 0.3))}


## Leather bracers laced over the forearms, from above the wrist to below the elbow.
static func _bracers(b: float) -> Dictionary:
	var ops := []
	for x in [-1.0, 1.0]:
		var el := _m(ELBOW, x)
		var wr := _m(WRIST, x)
		ops.append(S.group([S.rc(el, wr, 0.037 * b, 0.026 * b),
			S.ell(_m(Vector3(0.268, 1.045, 0.006), x), Vector3(0.043, 0.085, 0.039) * b, S.UNION, 0.025),
			S.plane(Vector3.DOWN, -0.868, S.CLIP, 0.004), S.plane(Vector3.UP, 1.0, S.CLIP, 0.004)], S.MIN, 0.0, 0.021))
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.02:
			return d
		# a rolled edge top and bottom, and the leather creased round the wrist
		d -= 0.002 * (_ss(0.885, 0.87, p.y) + _ss(0.982, 0.998, p.y))
		return d - 0.0012 * _n(p, 40.0, 81.0) - 0.0012 * sin(p.y * 220.0 + 3.0 * _n(p, 20.0, 82.0)) * _ss(0.92, 0.88, p.y)
	return {"fn": fn, "lo": Vector3(-0.36, 0.84, -0.09), "hi": Vector3(0.36, 1.03, 0.09), "cell": 0.0105,
		"kind": LEATHER, "region": R_BRACER, "paint": func(p: Vector3) -> Color:
			var scuff := clampf(_fbm(p, 45.0, 2, 83.0) * 1.4, 0.0, 1.0)
			return Palette.LEATHER.darkened(0.3).lerp(Palette.LEATHER.lightened(0.1), 0.35 * scuff)}


## Linen wraps bound in a spiral round each shin, from inside the boot's cuff to mid-shin.
static func _wraps(b: float) -> Dictionary:
	var ops := []
	for x in [-1.0, 1.0]:
		var kn := _m(KNEE, x)
		var an := _m(ANKLE, x)
		ops.append(S.group([S.rc(kn, an, 0.047 * b, 0.03 * b),
			S.ell(_m(Vector3(0.095, 0.33, -0.028), x), Vector3(0.05, 0.11, 0.05) * b, S.UNION, 0.03),
			S.plane(Vector3.DOWN, -0.3, S.CLIP, 0.004), S.plane(Vector3.UP, 0.43, S.CLIP, 0.006)], S.MIN, 0.0, 0.024))
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.02:
			return d
		# (the turns themselves are drawn by the shader: a sawtooth here broke up at this cell)
		d -= 0.0012 * _n(p, 60.0, 84.0)
		return S.smax(d, p.y - 0.43, 0.004)
	return {"fn": fn, "lo": Vector3(-0.2, 0.27, -0.12), "hi": Vector3(0.2, 0.46, 0.12), "cell": 0.0125,
		"kind": CLOTH, "region": R_WRAP, "paint": func(p: Vector3) -> Color:
			var turn := floorf((p.y + _wrap_turn(p)) / WRAP_PITCH)
			var c := Palette.BEDROLL.darkened(0.12 + 0.07 * sin(turn * 2.3))
			var mud := clampf(_ss(0.46, 0.3, p.y) * (0.6 + 0.7 * _n(p, 18.0, 85.0)), 0.0, 1.0)
			return c.lerp(Palette.MUD, 0.55 * mud)}


const WRAP_PITCH := 0.034 ## metres a shin wrap climbs each turn


static func _wrap_turn(p: Vector3) -> float:
	var s := signf(p.x) if p.x != 0.0 else 1.0
	return atan2(p.z + 0.01, absf(p.x) - 0.095) * s / TAU * WRAP_PITCH



static func _jerkin_ops(b: float) -> Array:
	var ops := [S.group(_torso(b, 1.0), S.UNION, 0.0, 0.024),
		S.plane(Vector3.DOWN, -0.93, S.CLIP, 0.004), S.plane(Vector3.UP, 1.47, S.CLIP, 0.01)]
	for x in [-1.0, 1.0]:
		ops.append(S.ell(Vector3(0.215 * x, 1.39, 0.0), Vector3(0.07, 0.11, 0.09), S.CUT, 0.01))
	ops.append(S.ell(Vector3(0, 1.47, 0.07), Vector3(0.05, 0.12, 0.08), S.CUT, 0.006))
	ops.append(S.box(Vector3(0, 1.15, 0.15 * b), Vector3(0.009, 0.25, 0.06), 0.003, S.CUT, 0.003))
	return ops


static func _jerkin(b: float) -> Dictionary:
	var ops := _jerkin_ops(b)
	var over: Array = [S.group(_belt_ring(b))] + _sleeve_ops(b, 1.0)
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		d -= 0.0025 * _n(p, 22.0, 9.0)
		d -= 0.0025 * _ss(0.955, 0.934, p.y) # the hem, turned and stitched
		# the leather creases across the belly where it bends
		d -= 0.0016 * sin(p.y * 150.0 + 5.0 * _n(p, 9.0, 8.0)) * _ss(1.14, 1.04, p.y)
		return d
	return {"fn": fn, "lo": Vector3(-0.25, 0.9, -0.18), "hi": Vector3(0.25, 1.5, 0.21), "cell": 0.02,
		"kind": LEATHER, "region": R_JERKIN, "occ": func(p: Vector3) -> float: return S.eval(over, p),
		"paint": func(p: Vector3) -> Color:
			var scuff := clampf(_fbm(p, 50.0, 2, 36.0) * 1.4, 0.0, 1.0)
			var c := Palette.LEATHER.darkened(0.15).lerp(Palette.LEATHER.lightened(0.25), 0.3 * scuff)
			# worn paler at the hem and over the chest, where hands and weather rub it
			return c.lerp(Palette.LEATHER.lightened(0.18), 0.35 * _ss(0.99, 0.935, p.y) + 0.15 * _blob(p, Vector3(0, 1.3, 0.12), Vector3(0.12, 0.08, 0.05)))}


## The belt's band: 3.3 cm proud of the torso, over the jerkin. Solid, not a ring: its top
## and bottom lie inside the jerkin and the shirt, and a 1 cm ring vanished at the far cell.
static func _belt_ring(b: float) -> Array:
	var t := _torso(b, 1.0)
	return [S.group(t, S.UNION, 0.0, 0.033), S.plane(Vector3.UP, 1.016, S.CLIP, 0.002),
		S.plane(Vector3.DOWN, -0.974, S.CLIP, 0.002)]


static func _belt(b: float) -> Dictionary:
	var ops := [S.group(_belt_ring(b)),
		S.box(Vector3(0.0, 0.995, 0.142 * b), Vector3(0.026, 0.026, 0.006), 0.003, S.UNION, 0.002),
		S.box(Vector3(0.11 * b, 0.93, 0.118 * b), Vector3(0.04, 0.05, 0.022), 0.012, S.UNION, 0.004),
		# a knife in its sheath on the left hip, its grip up by the belt, where a hand finds it
		S.box(Vector3(-0.2 * b, 0.9, 0.13 * b), Vector3(0.016, 0.075, 0.008), 0.006, S.UNION, 0.004,
			Basis(Vector3.UP, -0.75) * Basis(Vector3.BACK, 0.15)),
		S.rc(Vector3(-0.197 * b, 0.97, 0.133 * b), Vector3(-0.19 * b, 1.055, 0.137 * b), 0.0105, 0.0095, S.MIN),
		S.sphere(Vector3(-0.189 * b, 1.062, 0.137 * b), 0.013, S.UNION, 0.003),
		S.box(Vector3(-0.196 * b, 0.973, 0.133 * b), Vector3(0.022, 0.005, 0.012), 0.002, S.UNION, 0.002,
			Basis(Vector3.UP, -0.75)),
		# and a second, smaller pouch round the back on the right
		S.box(Vector3(0.14 * b, 0.925, -0.115 * b), Vector3(0.034, 0.042, 0.018), 0.01, S.UNION, 0.004, Basis(Vector3.UP, 0.75))]
	var buckle := [S.box(Vector3(0.0, 0.995, 0.15 * b), Vector3(0.024, 0.024, 0.004), 0.002),
		S.box(Vector3(0.0, 0.995, 0.15 * b), Vector3(0.015, 0.015, 0.01), 0.001, S.CUT, 0.0),
		S.sphere(Vector3(-0.189 * b, 1.062, 0.137 * b), 0.014),
		S.box(Vector3(-0.196 * b, 0.973, 0.133 * b), Vector3(0.023, 0.006, 0.013), 0.002, S.UNION, 0.0, Basis(Vector3.UP, -0.75))]
	var grip := [S.rc(Vector3(-0.197 * b, 0.978, 0.133 * b), Vector3(-0.19 * b, 1.05, 0.137 * b), 0.0115, 0.0105)]
	# the pouch's flap: a lip over its top third
	var flap := S.box(Vector3(0.11 * b, 0.955, 0.142 * b), Vector3(0.042, 0.022, 0.004), 0.003)
	ops.append(S.group([flap], S.UNION, 0.003))
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p),
		"lo": Vector3(-0.25, 0.8, -0.2), "hi": Vector3(0.25, 1.08, 0.2), "cell": 0.014,
		"kind": LEATHER, "region": R_BELT, "paint": func(p: Vector3) -> Color:
			if S.eval(buckle, p) < 0.003:
				return Palette.IRON
			if S.eval(grip, p) < 0.003: # a wooden grip bound in cord
				return Palette.WORKED_WOOD.darkened(0.2 + 0.25 * (0.5 + 0.5 * sin(p.y * 520.0)))
			return Palette.LEATHER_DARK.lightened(0.05 * _n(p, 25.0, 4.0)),
		"metal": buckle}


static func _trousers(b: float, g: float, z: bool) -> Dictionary:
	var legs := []
	for x in [-1.0, 1.0]:
		legs.append(S.group(_leg(x, b, g), S.UNION, 0.02, 0.013))
	var ops: Array = legs + [S.ell(Vector3(0, 0.95, -0.01), Vector3(0.168 * b, 0.11, 0.108 * b), S.UNION, 0.03)]
	for x in [-1.0, 1.0]:
		ops.append(S.ell(Vector3(0.075 * x, 0.89, -0.06), Vector3(0.088 * b, 0.092, 0.078 * b), S.UNION, 0.03))
	ops.append(S.plane(Vector3.UP, 0.9, S.CLIP, 0.004)) # under the shirt's skirt from there up
	ops.append(S.plane(Vector3.DOWN, -0.2 if z else -0.36, S.CLIP, 0.004)) # (the living wrap their shins)
	var over: Array = [S.group(_shirt_ops(b, g)), S.group(_boot_ops())]
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		# drawn in under the shirt's skirt, so a hip never shows through it
		d += 0.03 * _ss(0.78, 0.88, p.y)
		# folds behind and over the knee, and wool bunched where it drops into the boots
		var knee := exp(-pow((p.y - 0.47) / 0.07, 2.0)) + exp(-pow((p.y - 0.3) / 0.06, 2.0)) * 0.8
		d -= (0.002 + 0.004 * knee) * _fbm(p, 30.0, 2, 5.0)
		# long pull folds down the thighs from the seat and the crotch
		var leg := atan2(p.z, absf(p.x) - 0.1)
		d -= 0.0022 * sin(leg * 4.0 + p.y * 22.0 + 3.0 * _n(p, 10.0, 7.0)) * _ss(0.5, 0.6, p.y) * _ss(0.88, 0.78, p.y)
		var top := exp(-pow((p.y - 0.33) / 0.035, 2.0))
		d -= (0.0025 * sin(p.y * 120.0 + 5.0 * _n(p, 12.0, 6.0)) + 0.002) * top
		if z:
			d = S.smax(d, (_fbm(p, 14.0, 2, 102.0) - 0.35) * 0.05, 0.003)
		return d
	return {"fn": fn, "lo": Vector3(-0.24, 0.17 if z else 0.33, -0.21), "hi": Vector3(0.24, 0.96, 0.17), "cell": 0.019 * (1.2 if z else 1.0),
		"kind": CLOTH if z else TROUSERS, "region": R_TROUSER, "occ": func(p: Vector3) -> float: return S.eval(over, p),
		"paint": func(p: Vector3) -> Color: return _paint_cloth(p, z, false, Vector2(102.0, 0.35))}


static func _boot_ops() -> Array:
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
	return ops


static func _boots() -> Dictionary:
	var ops := _boot_ops()
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.02:
			return d
		# creases across the instep and the ankle, where the leather bends with every step
		var bend := _ss(0.05, 0.08, p.y) * _ss(0.16, 0.11, p.y)
		return d - 0.0015 * _n(p, 40.0, 7.0) - 0.0018 * sin(p.y * 260.0 + 3.0 * _n(p, 30.0, 8.0)) * bend
	return {"fn": fn, "lo": Vector3(-0.17, -0.01, -0.12), "hi": Vector3(0.17, 0.34, 0.23), "cell": 0.016,
		"kind": LEATHER, "region": R_BOOT, "paint": func(p: Vector3) -> Color:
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
		# over the shoulders; down the front they are painted flat on the jerkin (a 1.6 cm cord
		# there broke into floating sticks at this cell)
		ops.append(S.rc(Vector3(0.085 * x, 1.33, back - 0.01), Vector3(0.1 * x, 1.48, -0.03), 0.008, 0.008, S.MIN))
	var roll := [S.rc(Vector3(-0.17, 1.39, back - 0.075), Vector3(0.17, 1.39, back - 0.075), 0.048, 0.048)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.0015 * _n(p, 35.0, 12.0),
		"lo": Vector3(-0.23, 1.0, -0.32 * b), "hi": Vector3(0.23, 1.5, 0.0), "cell": 0.018,
		"kind": LEATHER, "region": R_PACK, "paint": func(p: Vector3) -> Color:
			if S.eval(roll, p) < 0.004:
				return Palette.BEDROLL.darkened(0.1 * (0.5 + 0.5 * sin(atan2(p.y - 1.39, p.z - back + 0.075) * 3.0 + p.x * 40.0)))
			if p.z > back - 0.005:
				return Palette.LEATHER_DARK
			return Palette.BEDROLL.darkened(0.22 + 0.06 * _n(p, 20.0, 13.0))}


## A leather satchel at the left hip instead of the pack (a gear set: Carved.style's
## "satchel"), its flap buckled down, on a strap from the right shoulder (the strap itself is
## painted on the shirt and jerkin: the shader's `sash`, set by `carry` on the look).
static func _satchel(b: float) -> Dictionary:
	var c := Vector3(0.236 * b, 0.89, -0.015)
	var ops := [S.box(c, Vector3(0.034, 0.1, 0.12), 0.028),
		S.box(c + Vector3(0.012, 0.05, 0.0), Vector3(0.03, 0.06, 0.123), 0.022, S.UNION, 0.006), # the flap
		S.box(c + Vector3(0.04, -0.01, 0.0), Vector3(0.006, 0.016, 0.014), 0.003, S.UNION, 0.003), # the buckle
		# the strap's ends, sewn to the satchel's top and running up into the belt line
		S.rc(c + Vector3(-0.005, 0.1, 0.07), c + Vector3(-0.02, 0.15, 0.09), 0.006, 0.006, S.UNION, 0.006),
		S.rc(c + Vector3(-0.005, 0.1, -0.07), c + Vector3(-0.02, 0.15, -0.09), 0.006, 0.006, S.UNION, 0.006)]
	var flap := [S.box(c + Vector3(0.012, 0.05, 0.0), Vector3(0.031, 0.06, 0.124), 0.022)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.0012 * _n(p, 40.0, 14.0),
		"lo": Vector3(0.14 * b, 0.75, -0.17), "hi": Vector3(0.32 * b, 1.08, 0.14), "cell": 0.016,
		"kind": LEATHER, "region": R_SATCHEL, "paint": func(p: Vector3) -> Color:
			var scuff := clampf(_fbm(p, 50.0, 2, 37.0) * 1.4, 0.0, 1.0)
			var base := Palette.LEATHER.darkened(0.12) if S.eval(flap, p) < 0.003 else Palette.LEATHER.darkened(0.02)
			return base.lerp(Palette.LEATHER.lightened(0.2), 0.3 * scuff)}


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
			d = S.smax(d, p.y - 1.735, 0.004) # (and never through its crown)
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
static func _hood(face: int, dye := 0) -> Dictionary:
	# the cowl is a short cape: the shoulders grown 3 cm, ending in a hem over the collarbones
	# and the shoulder blades, so it sits on the body instead of floating round the neck
	var cape := [S.group(_torso(1.0, 1.0), S.UNION, 0.0, 0.042),
		S.rc(Vector3(0, 1.42, -0.012), Vector3(0, 1.6, -0.005), 0.095, 0.085, S.UNION, 0.04),
		S.plane(Vector3.DOWN, -1.34, S.CLIP, 0.008),
		S.ell(Vector3(0, 1.46, -0.01), Vector3(0.215, 0.2, 0.175), S.CLIP, 0.01)]
	var ops := [S.group(_skull(), S.UNION, 0.0, 0.036),
		S.group(cape, S.UNION, 0.04),
		S.ell(Vector3(0, 1.64, 0.13), Vector3(0.062, 0.095, 0.09), S.CUT, 0.01),
		# hollow only at the front, round the face and below the brow: behind and above it the
		# wool is solid, so a thin shell never opens holes at the crown, its top never breaks
		# through over the brow, and no triangles go to an inside nobody sees
		S.group([S.group(_skull(), S.UNION, 0.0, 0.005), S.plane(Vector3(0, 0, -1), -0.03, S.CLIP, 0.01),
			S.plane(Vector3.UP, 1.7, S.CLIP, 0.01)], S.CUT, 0.004)]
	var opening := S.ell(Vector3(0, 1.64, 0.13), Vector3(0.062, 0.095, 0.09))
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var w := _fbm(p, 18.0, 2, 70.0)
		d -= 0.002 * w
		# the cowl falls in folds over the shoulders, the hood in a few soft ones over the crown
		var ang := atan2(p.x, p.z)
		var cowl := _ss(1.56, 1.36, p.y)
		d -= 0.0035 * (1.0 + sin(ang * 9.0 + 3.0 * w)) * cowl
		# and the hood itself hangs in a few long folds down the back of the head
		d -= 0.0025 * sin(p.x * 55.0 + 2.0 * w) * _ss(0.0, -0.06, p.z) * _ss(1.52, 1.6, p.y) * _ss(1.78, 1.7, p.y)
		# a rolled edge round the face
		var e := S.prim(opening, p)
		d -= 0.004 * exp(-pow((e - 0.012) / 0.012, 2.0))
		return d
	return {"fn": fn,
		"lo": Vector3(-0.25, 1.3, -0.2), "hi": Vector3(0.25, 1.86, 0.18), "cell": 0.0215,
		"kind": CLOTH, "region": R_HOOD, "paint": func(p: Vector3) -> Color:
			if dye <= 0:
				return Palette.WOOL.darkened(0.18 + 0.05 * _n(p, 20.0, 71.0)) # the old undyed grey, exactly
			return (Palette.HOOD_WOOLS[dye % Palette.HOOD_WOOLS.size()] as Color).darkened(0.05 * _n(p, 20.0, 71.0))}


const MANTLE_WOOL := Palette.MANTLE_WOOL ## a dark, oiled wool: reads apart from the linen tunic
## A wool mantle over the shoulders (a gear set: Carved.style's "mantle"), for a traveller
## without a hood: the shoulders grown 4 cm and cut off at the chest and shoulder blades, its
## sides stopping where the arms swing, open down the front and pinned at the throat, and a
## hem falling in folds.
static func _mantle(b: float) -> Dictionary:
	var ops := [S.group(_torso(b, 1.0), S.UNION, 0.0, 0.034),
		S.plane(Vector3.DOWN, -1.285, S.CLIP, 0.008),
		S.ell(Vector3(0, 1.44, -0.01), Vector3(0.232 * b, 0.21, 0.19 * b), S.CLIP, 0.012),
		S.rc(Vector3(0, 1.38, -0.012), Vector3(0, 1.62, -0.005), 0.074, 0.066, S.CUT, 0.008),
		# open down the front, pinned at the throat
		S.box(Vector3(0, 1.3, 0.16 * b), Vector3(0.012, 0.1, 0.08), 0.004, S.CUT, 0.006,
			Basis(Vector3.BACK, 0.0)),
		S.sphere(Vector3(0.0, 1.415, 0.118 * b), 0.011, S.UNION, 0.004)]
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var w := _fbm(p, 18.0, 2, 74.0)
		d -= 0.002 * w
		var ang := atan2(p.x, p.z)
		d -= 0.0035 * (1.0 + sin(ang * 8.0 + 3.0 * w)) * _ss(1.4, 1.3, p.y) # folds down to the hem
		d -= 0.003 * _ss(1.3, 1.29, p.y) # a turned hem
		return d
	return {"fn": fn, "lo": Vector3(-0.27, 1.25, -0.2), "hi": Vector3(0.27, 1.53, 0.19), "cell": 0.019,
		"kind": CLOTH, "region": R_MANTLE,
		"paint": func(p: Vector3) -> Color:
			# a dark, oiled wool against the linen, the pin at the throat dull bronze
			if Vector3(p.x, p.y - 1.415, p.z - 0.118 * b).length() < 0.016:
				return Palette.IRON.lerp(Palette.LEATHER, 0.35)
			return MANTLE_WOOL.darkened(0.06 * _n(p, 20.0, 75.0))}


## A neckerchief (a gear set: Carved.scarf_of): a cloth wound round the base of the neck over
## the shirt's collar, high at the nape and dropping into the shirt's opening, knotted at the throat.
const SCARF_DROP := 0.33 ## rad the band tips forward: high at the nape, low at the throat
static func _scarf(dye: int) -> Dictionary:
	# the band rides on the collar at the back and drops into the shirt's opening at the front
	var tilt := Vector3(0.0, cos(SCARF_DROP), sin(SCARF_DROP))
	var back := -0.07
	var ops := [S.rc(Vector3(0, 1.4, -0.006), Vector3(0, 1.57, -0.01), 0.098, 0.066),
		S.plane(tilt, tilt.y * 1.525 + tilt.z * back, S.CLIP, 0.01),
		S.plane(-tilt, -(tilt.y * 1.475 + tilt.z * back), S.CLIP, 0.01),
		S.ell(Vector3(0.008, 1.44, 0.092), Vector3(0.017, 0.016, 0.013), S.UNION, 0.008)] # the knot
	var fn := func(p: Vector3) -> float:
		var d := S.eval(ops, p)
		if d > 0.03:
			return d
		var w := _fbm(p, 22.0, 2, 81.0)
		var ang := atan2(p.x, p.z)
		d -= 0.0016 * w + 0.0022 * sin(ang * 5.0 + p.y * 120.0 + 2.5 * w) # wound, twisted folds
		return d
	var col: Color = Palette.SCARF_DYES[posmod(dye, Palette.SCARF_DYES.size())]
	return {"fn": fn, "lo": Vector3(-0.1, 1.39, -0.11), "hi": Vector3(0.1, 1.55, 0.11), "cell": 0.011,
		"kind": CLOTH, "region": R_NONE,
		"paint": func(p: Vector3) -> Color: return col.darkened(0.08 * _n(p, 24.0, 83.0))}


## A felt cap on the crown with a rolled brim.
static func _cap(face: int) -> Dictionary:
	var ops := [S.ell(Vector3(0, 1.74, -0.014), Vector3(0.083, 0.06, 0.104)),
		S.plane(Vector3.DOWN, -1.712, S.CLIP, 0.003),
		S.group([S.group(_skull(), S.UNION, 0.0, 0.016), S.plane(Vector3.UP, 1.732, S.CLIP, 0.003),
			S.plane(Vector3.DOWN, -1.708, S.CLIP, 0.003)], S.UNION, 0.004)]
	return {"fn": func(p: Vector3) -> float: return S.eval(ops, p) - 0.001 * _n(p, 50.0, 72.0),
		"lo": Vector3(-0.11, 1.68, -0.14), "hi": Vector3(0.11, 1.82, 0.11), "cell": 0.011,
		"kind": CLOTH, "region": R_CAP, "paint": func(p: Vector3) -> Color: return Palette.WOOL.darkened(0.3 + 0.04 * _n(p, 30.0, 73.0))}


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


## Rags bleached pale (the sprinter's, a style's `rag_bleach`): the shader greys a Zombai's CLOTH
## colour by RAG_GREY and lifts it RAG_LIFT times in linear light. `bleach` is the same sum on
## the CPU, so a carved far figure can wear exactly the colour the near body shows.
const RAG_LIFT := 2.3
const RAG_GREY := 0.4
const NIGHT_RIM := 0.14 ## how bright the moonlit edge on a figure is at full night (art bible section 5: restrained)
const SHEEN_WOOL := 0.45 ## how much a wool garment's edges lift (the nap catching light), against its face
const SHEEN_LINEN := 0.25 ## the same for linen (tunics, a Zombai's rags)
const TEAR_BAND := 0.2 ## how far (in the holes' noise) a Zombai's torn cloth darkens before the hole
const TEAR_DARK := 0.85 ## how dark that frayed, grimy edge goes
const ROT_VEIN := 0.75 ## how dark the veins marbling a Zombai's skin are, up close (0 none)
const WINCE_SQUINT := 0.55 ## how far a full wince narrows the eyes
const PANT_STEPS := 3 ## how far a winded mouth hangs open (0, half, full): a material each, near face only
const WINCE_STEPS := 3 ## wince levels a face can show (0, half, full): a material each, swapped on the near body
const MUD_STEPS := 4 ## levels of mud a traveller shows (clean, splashed, caked, to the knees)
const BLOOD_STEPS := 3 ## levels of blood (none, spattered, soaked)
const WET_STEPS := 4 ## levels of wet (dry, damp boots, to the knees, to the waist)
const WET_HEIGHT := 1.0 ## m up the body the wet reaches at its worst (waded to the waist)
const MUD_HEIGHT := 0.55 ## m up the legs the mud reaches at its worst
const BLINK_GAP := 4.0 ## seconds: a living face blinks about this often, at a varying moment in each gap


static func bleach(c: Color, amount: float) -> Color:
	var lin := Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))
	var l := lin.dot(Vector3(0.2126, 0.7152, 0.0722))
	var b := Vector3(l, l, l).lerp(lin, 1.0 - RAG_GREY) * RAG_LIFT
	lin = lin.lerp(b, clampf(amount, 0.0, 1.0))
	return Color(pow(lin.x, 1.0 / 2.2), pow(lin.y, 1.0 / 2.2), pow(lin.z, 1.0 / 2.2), c.a)


## Cloth: a multiplier pattern on the dye (0.5 = the dye), or for a Zombai its final colour.
## `tear` is a Zombai garment's holes (the noise seed and level its shape cuts at, see the
## garment's `fn`): the cloth darkens and frays toward a hole's edge, so a tear reads as torn.
static func _paint_cloth(p: Vector3, z: bool, shirt: bool, tear := Vector2.ZERO) -> Color:
	var w := _fbm(p, 12.0, 2, 31.0)
	if z:
		var base := Palette.WOOL.darkened(0.1) if shirt else Palette.TROUSERS.lightened(0.1)
		var c := base * (1.0 + 0.1 * w)
		c = c.lerp(Palette.GRIME, 0.6 * clampf(_fbm(p, 6.0, 2, 34.0) * 1.5 + 0.2, 0.0, 1.0))
		if shirt:
			var blood := clampf(_blob(p, Vector3(-0.06, 1.42, 0.06), Vector3(0.07, 0.12, 0.08)) * (1.3 + _n(p, 30.0, 35.0)), 0.0, 1.0)
			c = c.lerp(Palette.BLOOD_DRY, 0.85 * blood)
		if tear.x > 0.0:
			var fray := _ss(tear.y - TEAR_BAND, tear.y, _fbm(p, 14.0, 2, tear.x))
			c = c.lerp(Palette.GRIME.darkened(0.35), TEAR_DARK * fray * (0.7 + 0.3 * _n(p, 90.0, tear.x)))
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
static func _weights(p: Vector3, limb: String, hang: Array = []) -> Array:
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
	if not hang.is_empty() and float(hang[1]) > 0.0:
		# gear that hangs (the pack, a sheath, a pouch, the back of the hood) rides its own
		# bone, which AvatarAnimator swings, blended into the body it hangs from
		var hw := float(hang[1])
		for k in w:
			w[k] = float(w[k]) * (1.0 - hw)
		w[hang[0]] = float(w.get(hang[0], 0.0)) + hw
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


## The bone that swings gear at `p` on part `name` of a body `b` wide, and how much of the
## vertex rides it: [bone, weight], or [] for none. The pack hangs from its shoulder straps
## (their tops stay on the chest), the back of a hood from the crown (round the face it stays
## on the head), and the knife's sheath and the small pouch from the belt (the belt's own band
## stays on the hips, so only what hangs below or stands above it swings).
static func _hang(name: String, p: Vector3, b: float) -> Array:
	match name:
		"pack":
			return ["Pack", _ss(1.47, 1.4, p.y)]
		"hood":
			return ["Hood", 0.7 * _ss(-0.02, -0.08, p.z) * _ss(1.5, 1.6, p.y)]
		"belt":
			var band := 1.0 - _ss(0.948, 0.962, p.y) * _ss(1.042, 1.028, p.y)
			var ds := Vector2(p.x + 0.197 * b, p.z - 0.133 * b).length()
			if ds < 0.06:
				return ["Sheath", _ss(0.055, 0.04, ds) * band]
			var dp := Vector2(p.x - 0.14 * b, p.z + 0.115 * b).length()
			if dp < 0.065:
				return ["Pouch", _ss(0.06, 0.045, dp) * _ss(0.966, 0.952, p.y)]
	return []


static func _limb_of(name: String, p: Vector3, lo: Dictionary) -> String:
	if name in ["head", "hair", "beard", "hood", "cap", "eyes"]:
		return "head" if p.y > 1.5 or name in ["head", "eyes", "beard", "cap"] else "torso"
	if name in ["pack", "mantle", "satchel", "scarf"]:
		return "torso"
	if name in ["hands", "fists", "sleeves", "bracers"]:
		return "Left" if p.x > 0.0 else "Right"
	var best := "torso"
	var bd := S.eval(lo.torso, p)
	# only the shoulders of the shirt and jerkin may ride an arm: lower down, a hip or a belt
	# that rode the nearest arm swung out with it, and read as an arm joined to the belt
	if name == "body" or (name in ["shirt", "jerkin"] and p.y > 1.28):
		for s in ["Left", "Right"]:
			var d := S.eval(lo[s], p)
			if d < bd:
				bd = d
				best = s
	if name in ["trousers", "boots", "body", "wraps"]:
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
	var z := key.ends_with(":z") or key.ends_with(":zb")
	var bi := 1
	var a := key.split(":")
	if a.size() > 1 and a[1].is_valid_int() and name in ["hands", "fists", "shirt", "sleeves", "belt", "trousers", "jerkin", "pack", "body", "bracers", "wraps"]:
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
		var shape_fn: Callable = pdef.fn
		if lod == 1:
			# the far body also casts the near body's shadow, so it sits a few mm inside it:
			# where its coarser surface bulged out, it shadowed the near body in dark spots
			shape_fn = func(p: Vector3) -> float: return pdef.fn.call(p) + FAR_INSET
		var bm := _base_part(key) if lod == 0 else {}
		if not bm.is_empty():
			# the near head and hands: the base body's (owner direction, 2026-12-24)
			geo = _tuck(bm, pdef.fn, a.size() > 2 and a[2] == "2") if name == "head" else bm
		elif lod == 0 and pdef.has("palm"):
			# the near hands: the palm from the grid, the fingers and thumb as smooth tubes
			# (the palm a little coarser than the fingers were: it is a smooth shape, and the
			# tubes cost what the grid's fingers did and more)
			geo = S.merge(S.mesh(pdef.palm, pdef.lo, pdef.hi, cell * PALM_SCALE), _digit_tubes())
		else:
			geo = S.mesh(shape_fn, pdef.lo, pdef.hi, cell)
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
	var over: Callable = pdef.get("occ", Callable()) # the layers over or beside this one
	var region: int = pdef.get("region", R_NONE)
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
			if geo.has("nail") and geo.nail[i] > 0.0:
				# a fingernail: paler and pinker than the skin round it (a Zombai's yellowed and dark-rimmed)
				var nl: float = geo.nail[i]
				c = c.lerp(Palette.REAL_NAIL_DEAD if z else c.lightened(0.18) * Palette.REAL_NAIL_TINT, 0.75 * nl)
			# ambient occlusion: how buried the vertex is, two probes along the normal
			var nn: Vector3 = geo.normals[i]
			# (and the layers over it: a shirt darkens under the jerkin's hem and the belt, a
			# wrist under its cuff, so each layer reads as its own)
			var occ := 0.0
			for h in [0.012, 0.035]:
				var q: Vector3 = p + nn * h
				var dq: float = fn.call(q)
				if over.is_valid():
					dq = minf(dq, over.call(q))
				occ += (h - clampf(dq, 0.0, h)) / h
			c.a = clampf(1.0 - 0.3 * occ, 0.35, 1.0)
			uvs[i] = Vector2(k, region)
		colors[i] = c
		var bw := _weights(p, _limb_of(name, p, lops), _hang(name, p, b))
		for j in 4:
			bones[i * 4 + j] = bw[0][j]
			weights[i * 4 + j] = bw[1][j]
	var out := {"verts": geo.verts, "normals": geo.normals, "colors": colors, "uvs": uvs, "uv2": uv2,
		"bones": bones, "weights": weights, "tris": geo.tris}
	_mutex.lock()
	_mesh_cache[ck] = out
	_mutex.unlock()
	return out


# ------------------------------------------------------------------ the base body

## The near body's skin that shows, from a free human base model (owner direction,
## 2026-12-24: "Free human base model, our clothes"; the MakeHuman base mesh, CC0 1.0, shaped,
## posed and fitted to AvatarSkeleton offline by tools/base_body/build_base_body.py): the head
## and neck for each face shape, living and dead, and the hands open and closed. Clothes, hair,
## eyes and every colour are still made here in code. Its file holds plain arrays.
const BASE_BODY := "res://assets/base_body/base_body.bin"
static var _base := {} ## name -> {verts, normals, tris}; empty until loaded
static var _base_loaded := false


## The base body's mesh for part `key` ({verts, normals, tris} like RealSculpt.mesh), or {}
## for a part it doesn't make (or with its file missing: the sculpted part stands in).
static func _base_part(key: String) -> Dictionary:
	var a := key.split(":")
	var name := a[0]
	var want := ""
	if name == "head":
		want = ("zhead%d" if key.ends_with(":z") or key.ends_with(":zb") else "head%d") % clampi(int(a[1]), 0, 3)
	elif name == "hands" or name == "fists":
		want = name
	else:
		return {}
	_mutex.lock()
	if not _base_loaded:
		_base = _load_base(BASE_BODY)
		_base_loaded = true
	var out: Dictionary = _base.get(want, {})
	_mutex.unlock()
	return out


## The base head with its scalp, jaw and neck tucked a millimetre inside the sculpted head's
## surface (`sculpt`) wherever they stood out past it: the hair, beard, cap and hood were made
## over the sculpted skull, and the base head's showed through them in patches. The jaw and the
## neck only under a `beard`: bare, they keep the base body's line. The face's
## features (eyes, nose, lips, cheeks) and the ears keep the base body's shape; the tuck fades
## in around them, so it leaves no crease. A vertex moves at most TUCK_MAX.
const TUCK_MAX := 0.015
static func _tuck(g: Dictionary, sculpt: Callable, beard: bool) -> Dictionary:
	var verts: PackedVector3Array = (g.verts as PackedVector3Array).duplicate()
	var nn: PackedVector3Array = g.normals
	for i in verts.size():
		var p: Vector3 = verts[i]
		# how much of the face (0) or the scalp and jaw (1) a vertex is
		# (the lips' half as wide as the eyes' and nose's, so a beard covers the cheeks round them)
		var hw := lerpf(0.026, 0.045, _ss(1.595, 1.615, p.y))
		var front := _ss(hw + 0.012, hw, absf(p.x)) * _ss(0.02, 0.04, p.z) * _ss(1.568, 1.578, p.y) * _ss(1.725, 1.71, p.y)
		var face := 1.0 - front
		if not beard:
			face *= _ss(1.635, 1.655, p.y) # the scalp only
		var ear := _ss(0.062, 0.07, absf(p.x)) * _ss(1.625, 1.64, p.y) * _ss(1.715, 1.70, p.y) * _ss(0.035, 0.02, p.z) * _ss(-0.045, -0.03, p.z)
		var w := face * (1.0 - ear)
		if w <= 0.0:
			continue
		var d: float = sculpt.call(p)
		if d > -0.001:
			verts[i] = p - nn[i] * minf(d + 0.001, TUCK_MAX) * w
	var tris: PackedInt32Array = g.tris
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, tris.size(), 3):
		var a: Vector3 = verts[tris[i]]
		# (wound clockwise seen from outside, so this cross points in)
		var fn := (verts[tris[i + 2]] - a).cross(verts[tris[i + 1]] - a)
		for k in 3:
			normals[tris[i + k]] += fn
	for i in normals.size():
		normals[i] = normals[i].normalized()
	return {"verts": verts, "normals": normals, "tris": tris}


## Reads the base body's file: "ZBB1", a count, then per mesh its name, vertex and index
## counts, float32 positions and uint32 triangle indices (little-endian, wound counter-clockwise
## seen from outside). Normals are made here, smooth, weighted by each triangle's area.
static func _load_base(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "ZBB1":
		return out
	var n := f.get_32()
	for m in n:
		var name := f.get_buffer(f.get_32()).get_string_from_utf8()
		var nv := f.get_32()
		var ni := f.get_32()
		var fv := f.get_buffer(nv * 12).to_float32_array()
		var verts := PackedVector3Array()
		verts.resize(nv)
		for i in nv:
			verts[i] = Vector3(fv[i * 3], fv[i * 3 + 1], fv[i * 3 + 2])
		var ti := f.get_buffer(ni * 4).to_int32_array()
		var normals := PackedVector3Array()
		normals.resize(nv)
		var tris := PackedInt32Array()
		tris.resize(ni)
		for i in range(0, ni, 3):
			var a: Vector3 = verts[ti[i]]
			var fn := (verts[ti[i + 1]] - a).cross(verts[ti[i + 2]] - a)
			for k in 3:
				normals[ti[i + k]] += fn
		for i in range(0, ni, 3):
			# the file winds counter-clockwise seen from outside (as the normals above were
			# summed); RealSculpt.mesh and Godot wind clockwise
			tris[i] = ti[i]
			tris[i + 1] = ti[i + 2]
			tris[i + 2] = ti[i + 1]
		for i in nv:
			normals[i] = normals[i].normalized()
		out[name] = {"verts": verts, "normals": normals, "tris": tris}
	return out


## Every part of `shape` merged into one set of arrays.
static func figure_arrays(shape: Dictionary, lod: int) -> Dictionary:
	var out := {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(),
		"uvs": PackedVector2Array(), "uv2": PackedVector2Array(), "bones": PackedInt32Array(),
		"weights": PackedFloat32Array(), "tris": PackedInt32Array()}
	for key in parts_of(shape):
		if _stop:
			break
		if lod == 1 and (key.begins_with("eyes") or key.begins_with("fists")):
			continue # too small to see past 12 m (a far body's hands stay open)
		var a := part_arrays(key, lod)
		var base: int = out.verts.size()
		for f in ["verts", "normals", "colors", "uvs", "uv2", "bones", "weights"]:
			out[f].append_array(a[f])
		var t: PackedInt32Array = a.tris.duplicate()
		for i in t.size():
			t[i] += base
		out.tris.append_array(t)
	return out


## Triangles of `a` (figure_arrays) drawn at once: the fists and the open hands are both
## carried on a near body but only one pair ever shows (set_fist), so the fists don't count;
## they are never more than the open hands they stand in for (tests).
static func shown_tris(a: Dictionary) -> int:
	var tris: PackedInt32Array = a.tris
	var uvs: PackedVector2Array = a.uvs
	var n := 0
	for i in range(0, tris.size(), 3):
		if int(uvs[tris[i]].y + 0.5) != R_FIST:
			n += 1
	return n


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
	_apply_state(sk)
	if old != null:
		old.visibility_range_begin = ranges[1]
		old.visibility_range_begin_margin = 0.0


static func _set_dyes(sk: Skeleton3D, st: Dictionary) -> void:
	sk.set_meta("real_material", look_material(st))
	_apply_state(sk)


## Shows `amount` (0..1) of a wince on `sk`'s near face: straining in a heavy swing, or hurt.
## Like the wear (set_wear), it picks one of a few copies of the look's material (no per-figure
## uniforms: the Compatibility renderer has none), so it costs nothing while the level holds.
## Returns the level shown (0..WINCE_STEPS - 1).
## Shows `amount` (0..1) of a winded traveller's open, gasping mouth on `sk`'s near face
## (AvatarAnimator.pant): the lips part and the dark of the mouth shows between them.
static func set_pant(sk: Skeleton3D, amount: float) -> int:
	var lvl := _step(amount, PANT_STEPS)
	if int(sk.get_meta("pant_step", 0)) != lvl:
		sk.set_meta("pant_step", lvl)
		_apply_state(sk)
	return lvl


## Closes `sk`'s hands into fists (`on`) or opens them, on the near body (the far one's hands
## stay open: a fist is a few centimetres past 12 m). Like the wince, a material swap only when
## it changes. Returns whether the fists show.
static func set_fist(sk: Skeleton3D, on: bool) -> bool:
	if bool(sk.get_meta("fist", false)) != on:
		sk.set_meta("fist", on)
		_apply_state(sk)
	return on


static func set_wince(sk: Skeleton3D, amount: float) -> int:
	var lvl := _step(amount, WINCE_STEPS)
	if int(sk.get_meta("wince_step", 0)) != lvl:
		sk.set_meta("wince_step", lvl)
		_apply_state(sk)
	return lvl


## Shows how muddy (`mud`, 0..1: from the boots up) and bloodied (`blood`, 0..1: spattered on
## the hands, forearms and chest) `sk` is, on the near and far bodies (Grime keeps the amounts).
## `wet` (0..1) darkens the clothes from the feet up to WET_HEIGHT times it, drying from the top.
static func set_wear(sk: Skeleton3D, mud: float, blood: float, wet := 0.0) -> void:
	var m := _step(mud, MUD_STEPS)
	var b := _step(blood, BLOOD_STEPS)
	var wt := _step(wet, WET_STEPS)
	if int(sk.get_meta("mud_step", 0)) != m or int(sk.get_meta("blood_step", 0)) != b or int(sk.get_meta("wet_step", 0)) != wt:
		sk.set_meta("mud_step", m)
		sk.set_meta("blood_step", b)
		sk.set_meta("wet_step", wt)
		_apply_state(sk)


static func _step(amount: float, steps: int) -> int:
	return clampi(roundi(clampf(amount, 0.0, 1.0) * float(steps - 1)), 0, steps - 1)


## Puts the material for sk's look, wince and wear on its bodies: the near one shows the face,
## the far one only the wear, the shadow caster the plain look.
static func _apply_state(sk: Skeleton3D) -> void:
	if not sk.has_meta("real_material"):
		return
	var base: ShaderMaterial = sk.get_meta("real_material")
	var w := int(sk.get_meta("wince_step", 0))
	var m := int(sk.get_meta("mud_step", 0))
	var b := int(sk.get_meta("blood_step", 0))
	var wt := int(sk.get_meta("wet_step", 0))
	var pa := int(sk.get_meta("pant_step", 0))
	var fi := 1 if bool(sk.get_meta("fist", false)) else 0
	var want := {"Real0": state_material(base, w, m, b, wt, pa, fi), "Real1": state_material(base, 0, m, b, wt), "RealShadow": base}
	for n in want:
		var mi := sk.get_node_or_null(n) as MeshInstance3D
		if mi != null:
			mi.material_override = want[n]


## `base` (a look's material) at wince level `w`, mud level `m` and blood level `b`: the same
## material when all are 0, else a copy, shared by everyone wearing that look in that state.
static func state_material(base: ShaderMaterial, w: int, m: int, b: int, wt := 0, pa := 0, fi := 0) -> ShaderMaterial:
	if w <= 0 and m <= 0 and b <= 0 and wt <= 0 and pa <= 0 and fi <= 0:
		return base
	var key := "%d|%d|%d|%d|%d|%d|%d" % [base.get_instance_id(), w, m, b, wt, pa, fi]
	if not _state_materials.has(key):
		var mat := base.duplicate() as ShaderMaterial
		mat.set_shader_parameter("wince", float(w) / float(WINCE_STEPS - 1))
		mat.set_shader_parameter("mud", float(m) / float(MUD_STEPS - 1))
		mat.set_shader_parameter("blood", float(b) / float(BLOOD_STEPS - 1))
		mat.set_shader_parameter("wet", float(wt) / float(WET_STEPS - 1))
		mat.set_shader_parameter("pant", float(pa) / float(PANT_STEPS - 1))
		mat.set_shader_parameter("fist", 1.0 if fi > 0 else 0.0)
		_state_materials[key] = mat
	return _state_materials[key]


## How shut a living eye is at time `t` (0 open, 1 shut): the shader's `blink`, mirrored for tests.
static func blink_at(t: float) -> float:
	var n := floorf(t / BLINK_GAP)
	var r := sin(n * 12.9898 + 4.1) * 43758.5453
	var at := n * BLINK_GAP + (0.15 + 0.6 * (r - floorf(r))) * BLINK_GAP
	var d := t - at
	if d < 0.0:
		return 0.0
	return d / 0.06 if d < 0.06 else 1.0 - smoothstep(0.06, 0.17, d)


## 0..1: where in its rhythm a look's face blinks, so a crowd never blinks together (a
## material per look, not per figure: the Compatibility renderer has no instance uniforms).
static func blink_seed(key: String) -> float:
	return float(absi(hash(key)) % 1000) / 1000.0


## The material for `st`'s dyes (skin, hair, tunic, trousers): the shared shader with the dyes
## set, one per set of dyes and shared by everyone wearing them. Not instance uniforms, which
## the Compatibility renderer (older GPUs, and the smoke test) does not have.
## A style's `rag_bleach` (0 to 1, default 0) bleaches a Zombai's rags (the CLOTH kind) pale.
static func look_material(st: Dictionary) -> ShaderMaterial:
	var d := {"skin_dye": st.get("skin", Palette.skin_tone(3)), "hair_dye": st.get("hair_col", Palette.HAIR[1]),
		"tunic_dye": st.get("tunic", Palette.CLOTH[0]), "trousers_dye": st.get("trousers", Palette.TROUSERS),
		"rag_bleach": clampf(float(st.get("rag_bleach", 0.0)), 0.0, 1.0),
		"leather_tint": st.get("leather_tint", Palette.LEATHER_TINTS[0]),
		"carry": 1.0 if bool(st.get("satchel", false)) and not bool(st.get("zombai", false)) else 0.0}
	var key := "%s %s %s %s %.3f %s" % [(d.skin_dye as Color).to_html(), (d.hair_dye as Color).to_html(),
		(d.tunic_dye as Color).to_html(), (d.trousers_dye as Color).to_html(), d.rag_bleach, str(d.leather_tint) + ("s" if d.carry > 0.0 else "")] # str: a tint can pass 1.0, which to_html clamps
	if not _look_materials.has(key):
		var m := material().duplicate() as ShaderMaterial
		for k in d:
			m.set_shader_parameter(k, d[k])
		var lt: Color = d.leather_tint
		m.set_shader_parameter("leather_tint", Vector3(lt.r, lt.g, lt.b))
		m.set_shader_parameter("blink_seed", blink_seed(key))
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
uniform float rag_bleach = 0.0;
uniform float carry = 0.0; // 0: the pack's two straps down the front; 1: the satchel's sash (RealBody.look_material)
uniform vec3 leather_tint = vec3(1.0); // how this traveller's leathers were tanned (Carved.leather_tint)
uniform float blink_seed = 0.0; // a look's own blink rhythm (RealBody.look_material)
uniform float pant = 0.0; // 0..1: a winded mouth hanging open (RealBody.set_pant)
uniform float fist = 0.0; // 1: the hands closed (RealBody.set_fist), 0: open
uniform float wince = 0.0; // 0..1: the face screwed up, straining or hurt (RealBody.set_wince)
uniform float mud = 0.0; // 0..1: mud from the boots up (RealBody.set_wear)
uniform float wet = 0.0; // 0..1: soaked from the feet up to WET_HEIGHT times it (RealBody.set_wear)
uniform float blood = 0.0; // 0..1: blood spattered on the hands, forearms and chest
global uniform float ember_night;
const float RAG_LIFT = %RAG_LIFT%;
const float RAG_GREY = %RAG_GREY%;
const float NIGHT_RIM = %NIGHT_RIM%;
const float SHEEN_WOOL = %SHEEN_WOOL%;
const float SHEEN_LINEN = %SHEEN_LINEN%;
const float BLINK_GAP = %BLINK_GAP%;
const float ROT_VEIN = %ROT_VEIN%;
const float WINCE_SQUINT = %WINCE_SQUINT%;
const float MUD_HEIGHT = %MUD_HEIGHT%;
const float WET_HEIGHT = %WET_HEIGHT%;
const vec3 MUD_COL = vec3(%MUD_COL%);
const vec3 BLOOD_COL = vec3(%BLOOD_COL%);
varying vec3 lp;
varying vec3 ln;
varying flat int kind;
varying flat int region;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float height(vec3 p, int k) {
	if (k == 0) return vn(p * 900.0) * 0.6 + vn(p * 2070.0) * 0.4; // pores
	if (k == 8) { // dead skin: pores, and fine cracks where it has dried
		float dry = smoothstep(0.45, 0.7, vn(p * 22.0 + vec3(9.0)) * 0.7 + vn(p * 55.0) * 0.3);
		float crack = 1.0 - pow(1.0 - abs(vn(p * 420.0) * 2.0 - 1.0), 6.0);
		return vn(p * 900.0) * 0.5 + 0.9 * dry * crack;
	}
	if (k == 1) return vn(p * vec3(2400.0, 500.0, 260.0)); // strands
	if (k == 4) return vn(p * 260.0) * 0.6 + vn(p * 600.0) * 0.4; // grain
	if (k == 5) return vn(p * 500.0);
	if (k == 3) return vn(p * vec3(260.0, 900.0, 260.0)) * 0.5 + vn(p * 700.0) * 0.5; // wool
	return vn(p * vec3(900.0, 240.0, 900.0)) * 0.5 + vn(p * vec3(240.0, 900.0, 240.0)) * 0.5; // linen slubs
}

// --- garment detail, per pixel from the rest position (RealBody's R_* regions): seams, rows of
// stitches, patches, laces and eyelets. Each comes back as a weight; `near` fades them out
// before they could shimmer (a 1 mm line is under a pixel past about 10 m).
// how shut a living eye is at time t: a blink every BLINK_GAP seconds or so, never on a beat
// (each gap's blink lands somewhere in it), down in 0.06 s and up again in 0.11 s
float blink(float t) {
	float n = floor(t / BLINK_GAP);
	float at = n * BLINK_GAP + (0.15 + 0.6 * fract(sin(n * 12.9898 + 4.1) * 43758.5453)) * BLINK_GAP;
	float d = t - at;
	return d < 0.0 ? 0.0 : (d < 0.06 ? d / 0.06 : 1.0 - smoothstep(0.06, 0.17, d));
}
float line1(float d, float w) { return 1.0 - smoothstep(0.0, w, abs(d)); }
float stitches(float d, float along) {
	float f = fract(along / 0.0065);
	return line1(d, 0.0011) * smoothstep(0.1, 0.25, f) * smoothstep(0.8, 0.65, f);
}
// the x of an arm's bone at height y (AvatarSkeleton at rest: shoulder, elbow, wrist)
float arm_x(float y) {
	return y > 1.1113 ? mix(0.2629, 0.235, clamp((y - 1.1113) / 0.3087, 0.0, 1.0))
		: mix(0.2629, 0.2872, clamp((1.1113 - y) / 0.2689, 0.0, 1.0));
}
// the pack's straps down the front, painted flat on the shirt and jerkin; or, carrying a
// satchel, its strap from the right shoulder across the chest and back to the left hip
float strap(vec3 p) {
	if (carry > 0.5) {
		vec2 n = normalize(vec2(0.49, 0.33));
		float sd = abs(dot(p.xy - vec2(-0.11, 1.47), n));
		return (1.0 - smoothstep(0.011, 0.014, sd)) * step(0.96, p.y) * step(p.y, 1.56);
	}
	float sx = abs(abs(p.x) - 0.1);
	return (1.0 - smoothstep(0.013, 0.016, sx)) * step(-0.03, p.z) * step(1.2, p.y) * step(p.y, 1.56);
}
// x: seam grooves, y: stitches, z: a patch or panel, w: laces (dark holes on leather)
vec4 marks(vec3 p, int r) {
	vec4 m = vec4(0.0);
	float ax = abs(p.x);
	float th = atan(p.x, p.z + 0.01);
	float rr = length(p.xz);
	if (r == 7 || r == 10) { // the shirt's body: side seams, shoulder seams, the hem, the neck's binding, laces
		m.x += line1((abs(th) - 1.5708) * rr, 0.0024);
		if (p.y > 1.4) m.x += line1(p.z + 0.012, 0.002) * step(0.06, ax);
		m.y += stitches(p.y - 0.807, th * rr);
		float e = length((p - vec3(0.0, 1.5, 0.015)) / vec3(0.072, 0.06, 0.075));
		float nb = step(1.36, p.y);
		m.z += smoothstep(1.34, 1.27, e) * nb;
		m.y += stitches((e - 1.3) * 0.07, th * rr) * nb;
		if (r == 7 && ax < 0.016 && p.z > 0.06 && p.y > 0.94 && p.y < 1.395) {
			float t = abs(fract(p.y / 0.03) * 2.0 - 1.0) * 2.0 - 1.0;
			m.w = max(line1(p.x - 0.011 * t, 0.0019), line1(p.x + 0.011 * t, 0.0019));
		}
	}
	else if (r == 1) { // sleeves: a seam down the back of the arm, the cuff, a darned elbow
		float bx = ax - arm_x(p.y);
		m.x += line1(bx, 0.0022) * step(p.z, 0.0);
		m.y += stitches(p.y - 0.894, atan(p.z, bx) * 0.04);
		if (p.x > 0.0 && p.z < -0.012) {
			vec2 u = vec2(bx / 0.028, (p.y - 1.095) / 0.036);
			float q = max(abs(u.x), abs(u.y));
			m.z += smoothstep(1.0, 0.94, q);
			m.y += stitches((q - 0.88) * 0.03, (u.x + u.y) * 0.03);
		}
	}
	else if (r == 2) { // the jerkin: front panels and a back seam, a yoke, the hem, eyelets
		if (p.z > 0.02) {
			m.x += line1(ax - 0.088, 0.0026);
			m.y += stitches(ax - 0.094, p.y) + stitches(ax - 0.082, p.y);
			m.z += step(0.088, ax);
		}
		if (p.z < -0.03) {
			m.x += line1(p.x, 0.0026) + line1(p.y - 1.33, 0.0026);
			m.y += stitches(p.y - 1.337, p.x) * step(0.012, ax);
			m.z += step(p.y, 1.33);
		}
		m.y += stitches(p.y - 0.946, th * rr);
		if (p.z > 0.06 && p.y > 0.955 && p.y < 1.385) {
			float cy = (fract(p.y / 0.03 + 0.5) - 0.5) * 0.03;
			m.w = 1.0 - smoothstep(0.0017, 0.0027, length(vec2(ax - 0.019, cy)));
		}
	}
	else if (r == 3) { // the belt: a row of stitches along each edge
		m.y += stitches(p.y - 0.98, th * rr) + stitches(p.y - 1.01, th * rr);
	}
	else if (r == 4) { // boots: the welt, a seam up the front, the turned cuff
		float bx = ax - 0.095;
		m.y += stitches(p.y - 0.03, th * 0.15 + p.z);
		if (p.z > 0.02 && p.y > 0.09 && p.y < 0.255) {
			m.x += line1(bx, 0.002);
			m.y += stitches(bx - 0.0045, p.y) + stitches(bx + 0.0045, p.y);
		}
		m.y += stitches(p.y - 0.272, atan(p.z, bx) * 0.05);
	}
	else if (r == 5) { // the pack: two straps down its face, the flap's edge
		float face = step(p.z, -0.2);
		float sx = ax - 0.065;
		m.w = (1.0 - smoothstep(0.007, 0.009, abs(sx))) * face * step(1.06, p.y);
		m.y += (stitches(sx - 0.0055, p.y) + stitches(sx + 0.0055, p.y)) * face;
		m.x += line1(p.y - 1.268, 0.003) * face;
		m.y += stitches(p.y - 1.276, p.x) * face;
	}
	else if (r == 6) { // the hood: a seam over the crown, stitched round the face and the cowl
		if (p.y > 1.68 && p.z < 0.08) { m.x += line1(p.x, 0.0026); m.y += stitches(ax - 0.006, p.y + p.z); }
		float e = length((p - vec3(0.0, 1.64, 0.13)) / vec3(0.062, 0.095, 0.09));
		m.y += stitches((e - 1.22) * 0.07, p.y + p.x) * step(1.45, p.y);
		m.y += stitches(p.y - 1.352, th * rr);
	}
	else if (r == 13) { // the mantle: a stitched hem
		m.y += stitches(p.y - 1.3, th * rr);
	}
	else if (r == 11) { // bracers: laced up the inside of the forearm, stitched edges
		float bx = ax - arm_x(p.y);
		float along = atan(p.z, bx) * 0.05;
		m.y += stitches(p.y - 0.879, along) + stitches(p.y - 0.989, along);
		if (bx < -0.015) {
			float t = abs(fract(p.y / 0.024) * 2.0 - 1.0) * 2.0 - 1.0;
			m.w = max(line1(p.z - 0.009 * t, 0.0018), line1(p.z + 0.009 * t, 0.0018)) * step(0.885, p.y) * step(p.y, 0.98);
			m.x += line1(p.z, 0.003) * 0.6;
		}
	}
	else if (r == 12) { // shin wraps: the edge of each turn, a cord tied below the knee
		float sg = p.x < 0.0 ? -1.0 : 1.0;
		float u = fract((p.y + atan(p.z + 0.01, ax - 0.095) * sg / 6.2831853 * 0.034) / 0.034);
		m.x += (1.0 - smoothstep(0.0, 0.1, u)) * step(0.31, p.y);
		m.w = line1(p.y - 0.418, 0.0035);
	}
	else if (r == 8) { // trousers: an outer seam down each leg, a patched knee
		if (ax > 0.1) m.x += line1(p.z + 0.004, 0.0024) * step(0.3, p.y);
		if (p.x < 0.0 && p.z > 0.02) {
			vec2 u = vec2((p.x + 0.098) / 0.05, (p.y - 0.47) / 0.062);
			float q = max(abs(u.x), abs(u.y));
			m.z += smoothstep(1.0, 0.95, q);
			m.y += stitches((q - 0.9) * 0.05, (u.x + u.y) * 0.05);
		}
	}
	return m;
}
// the surface's relief from those marks, in metres: seams sunk, stitches and laces proud
float relief(vec3 p, int r, float near) {
	vec4 m = marks(p, r);
	float st = (r == 2 || r == 7) ? strap(p) : 0.0;
	return near * (-0.0007 * min(m.x, 1.0) + 0.00035 * min(m.y, 1.0) + 0.0003 * m.z + 0.0007 * m.w * (r == 7 || r == 5 || r == 11 || r == 12 ? 1.0 : -1.0) + 0.0012 * st);
}
void vertex() {
	lp = CUSTOM0.xyz;
	ln = NORMAL;
	kind = int(UV.x + 0.5);
	region = int(UV.y + 0.5);
	// the near body carries both an open hand and a fist: the one not shown folds to a point,
	// so its triangles draw nothing (RealBody.set_fist)
	if ((region == %R_HAND% && fist > 0.5) || (region == %R_FIST% && fist < 0.5)) {
		VERTEX = vec3(0.0);
	}
}
void fragment() {
	int k = kind;
	float fres = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0); // the smooth surface's, so no speckle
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
			// (a wince draws them down and the inner ends together)
			vec3 q = vec3(abs(lp.x) + 0.003 * wince, lp.y + 0.0022 * wince, lp.z) - vec3(0.029, 1.6955, 0.09);
			q = vec3(q.x * cos(0.45) + q.z * sin(0.45), q.y, -q.x * sin(0.45) + q.z * cos(0.45));
			float tw = 0.06 - 0.32 * wince;
			q = vec3(q.x * cos(tw) - q.y * sin(tw), q.x * sin(tw) + q.y * cos(tw), q.z);
			float h = 0.0042 - 0.0016 * clamp(q.x / 0.02, 0.0, 1.0);
			float e = exp(-(pow(q.x / 0.021, 4.0) + pow((q.y - 0.001) / h, 2.0) + pow(q.z / 0.02, 2.0)));
			float streak = 0.55 + 0.45 * vn(lp * vec3(150.0, 500.0, 500.0));
			c = mix(c, mix(hair_dye.rgb, c * 0.35, 0.45), clamp(e * streak * 0.9, 0.0, 1.0));
			// a wince's creases: two short furrows between the brows
			float fur = exp(-pow((abs(lp.x) - 0.006) / 0.0012, 2.0) - pow((lp.y - 1.693) / 0.006, 2.0)) * step(0.08, lp.z);
			c *= 1.0 - 0.3 * wince * fur;
			// lips
			vec3 u = (lp - vec3(0.0, 1.598, 0.088)) / vec3(0.024, 0.0055, 0.012);
			vec3 l = (lp - vec3(0.0, 1.587 - 0.0035 * pant, 0.086)) / vec3(0.021, 0.0065, 0.012); // the jaw drops when winded
			float lip = max(exp(-dot(u, u)), exp(-dot(l, l)));
			c = mix(c, c * lip_tint.rgb, 0.85 * lip * (1.0 - 0.4 * wince)); // pressed thin in a wince
			rough = mix(rough, 0.4, lip);
			// winded: the lips part on the dark of the mouth, wider at the middle
			float gy = (lp.y - 1.5925 + 0.0017 * pant) / (0.0006 + 0.0034 * pant);
			float gap = pant * exp(-pow(lp.x / 0.0155, 4.0) - gy * gy) * step(0.08, lp.z);
			c = mix(c, c * 0.1, clamp(gap * 1.3, 0.0, 1.0));
			rough = mix(rough, 0.25, gap);
		}
	}
	else if (k == 1) {
		float s = vn(lp * vec3(1800.0, 420.0, 200.0)) * 0.6 + vn(lp * vec3(700.0, 160.0, 90.0)) * 0.4;
		c = hair_dye.rgb * pat * 2.0 * (0.7 + 0.6 * s); rough = 0.55; spec = 0.45; amp = 0.00012;
	}
	else if (k == 2) { c = tunic_dye.rgb * pat * 2.0; rough = 0.95; amp = 0.00024; }
	else if (k == 3) { c = trousers_dye.rgb * pat * 2.0; rough = 0.97; spec = 0.25; amp = 0.00018; }
	else if (k == 4) {
		// leather: dull and dry in the creases, burnished where hands and straps rub it
		c = pow(pat, vec3(2.2)) * leather_tint; amp = 0.0003;
		float rub = smoothstep(0.55, 0.95, ao) * (0.55 + 0.45 * vn(lp * 16.0 + vec3(5.0)));
		c *= mix(0.88, 1.1, rub);
		rough = mix(0.74, 0.36, rub); spec = mix(0.32, 0.55, rub);
	}
	else if (k == 5) {
		// iron: bright where it is worked, a dark bloom of rust and soot in the hollows
		c = pow(pat, vec3(2.2)); amp = 0.0002;
		float rust = smoothstep(0.45, 0.8, vn(lp * 140.0) * 0.6 + vn(lp * 420.0) * 0.4 + (1.0 - ao) * 0.5);
		c = mix(c, c * vec3(0.55, 0.38, 0.27), rust * 0.75);
		rough = mix(0.3, 0.72, rust); metal = mix(1.0, 0.35, rust);
	}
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
		float shut = UV.y > 0.5 ? 0.0 : blink(TIME + blink_seed * 17.0); // the dead never blink
		float open = UV.y > 0.5 ? 0.27 : 0.35 * (1.0 - 0.95 * shut) * (1.0 - WINCE_SQUINT * wince);
		float rr = (a < 1.3) ? pow(ex / 0.9, 2.0) + pow((ey + 0.03) / open, 2.0) : 9.0;
		c *= mix(1.0, 0.55, smoothstep(0.35, 1.0, rr) * step(0.0, ey));
		float lid = max(smoothstep(0.96, 1.04, rr), smoothstep(0.8, 1.0, shut)); // shut, no slit left
		vec3 lc = (UV.y > 0.5 ? dead_lid.rgb : skin_dye.rgb) * 0.82;
		lc = mix(lc, lc * 0.25, smoothstep(1.35, 1.0, rr) * step(0.0, ey));
		c = mix(c, lc, lid);
		c = mix(c, lc * 0.3, smoothstep(0.7, 1.0, shut) * (1.0 - smoothstep(0.0, 0.06, abs(ey + 0.03))) * step(a, 1.3)); // the lashes meet
		rough = mix(rough, 0.6, lid); spec = mix(spec, 0.4, lid);
		CLEARCOAT = 1.0 - lid; CLEARCOAT_ROUGHNESS = 0.02;
	}
	else if (k == 8) {
		// dead skin, up close: a fine marbling of veins under it, dry and cracked in patches,
		// tight and waxy over the bone between them; the colour still all from the vertices
		c = pow(pat, vec3(2.2)); amp = 0.00022;
		float vein = pow(1.0 - abs(vn(lp * 70.0 + vec3(2.0)) * 2.0 - 1.0), 10.0) * (0.5 + 0.5 * vn(lp * 9.0));
		vein = max(vein, 0.6 * pow(1.0 - abs(vn(lp * 160.0 + vec3(7.0)) * 2.0 - 1.0), 14.0));
		c = mix(c, c * vec3(0.55, 0.5, 0.62), vein * ROT_VEIN);
		float dry = smoothstep(0.45, 0.7, vn(lp * 22.0 + vec3(9.0)) * 0.7 + vn(lp * 55.0) * 0.3);
		c *= 1.0 + 0.08 * dry;
		rough = mix(0.5, 0.86, dry); spec = mix(0.45, 0.3, dry);
	}
	else {
		c = pow(pat, vec3(2.2)); rough = 0.95; amp = 0.00022;
		if (k == 7 && rag_bleach > 0.0) { // a Zombai's rags bleached pale (RealBody.bleach mirrors this)
			float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
			c = mix(c, mix(vec3(l), c, 1.0 - RAG_GREY) * RAG_LIFT, rag_bleach);
		}
	}
	c *= 0.96 + 0.08 * vn(lp * 60.0);
	// the soft sheen of wool and linen: their fibres catch light where the cloth turns away
	// from you, wool's nap more than linen; leather a touch where it is burnished
	if (k == 2 || k == 3 || k == 7) c *= 1.0 + (k == 3 ? SHEEN_WOOL : SHEEN_LINEN) * pow(fres, 2.5);
	int r = k == 6 ? 0 : region;
	float near = 1.0 - smoothstep(5.0, 11.0, -VERTEX.z);
	if (r > 0 && k != 5) {
		vec4 m = marks(lp, r) * near;
		bool hide = k == 4;
		// cloth and leather wear unevenly: uneven dye in hand-sized blotches, darker in the folds
		// of use, paler where it rubs, grimy toward every hem, cuff and the boots
		c *= 0.86 + 0.28 * (vn(lp * 7.0 + vec3(11.0)) * 0.65 + vn(lp * 19.0 + vec3(3.1)) * 0.35);
		float grime = 0.0;
		if (r == 7 || r == 10) grime = smoothstep(0.87, 0.79, lp.y) + 0.6 * smoothstep(1.42, 1.5, lp.y);
		else if (r == 1) grime = smoothstep(0.95, 0.875, lp.y);
		else if (r == 8) grime = 0.8 * smoothstep(0.6, 0.36, lp.y);
		else if (r == 6) grime = 0.7 * smoothstep(1.4, 1.34, lp.y);
		c *= 1.0 - 0.22 * grime * (0.6 + 0.8 * vn(lp * 30.0));
		if (r == 8) c *= 1.0 + 0.16 * exp(-pow((lp.y - 0.47) / 0.05, 2.0)) * step(0.0, lp.z); // knees rubbed pale
		c *= 1.0 - 0.32 * min(m.x, 1.0); // dirt in the seams
		if (hide) {
			c = mix(c, vec3(0.36, 0.3, 0.22), 0.45 * min(m.y, 1.0)); // waxed linen thread
			c *= 1.0 - 0.1 * m.z; // a second hide on the side and lower back panels
			c = r == 5 ? mix(c, vec3(0.1, 0.075, 0.055), m.w) : c * (1.0 - 0.8 * m.w); // straps, eyelets
			rough = mix(rough, 0.75, 0.6 * m.z);
		} else {
			c *= 1.0 - 0.22 * min(m.y, 1.0);
			c = mix(c, c * vec3(0.74, 0.7, 0.64), m.z); // a patch, a darn, the neck's binding
			c = mix(c, vec3(0.1, 0.07, 0.05), 0.9 * m.w); // leather laces
			rough = mix(rough, 0.6, m.w);
		}
		if (r == 2 || r == 7) {
			float sp = strap(lp);
			c = mix(c, vec3(0.13, 0.09, 0.06), sp); // the pack's straps
			rough = mix(rough, 0.85, sp);
		}
	}
	if (wet > 0.0 && (k == 2 || k == 3 || k == 4 || k == 7)) {
		// soaked: cloth and leather go dark and lose their dry nap up to a soft, uneven line
		float wl = WET_HEIGHT * wet * (0.94 + 0.12 * vn(lp * vec3(9.0, 1.0, 9.0)));
		float soak = smoothstep(wl, wl - 0.05, lp.y);
		c *= mix(1.0, k == 4 ? 0.6 : 0.42, soak);
		rough = mix(rough, rough * (k == 4 ? 0.6 : 0.8), soak);
	}
	if (k != 6 && mud > 0.0) {
		// mud: caked to a ragged line that climbs with it, spattered a hand's width above
		float line = MUD_HEIGHT * mud * (0.7 + 0.6 * vn(lp * vec3(14.0, 2.0, 14.0)));
		float caked = smoothstep(line, line - 0.03, lp.y);
		float spat = smoothstep(0.78 - 0.12 * mud, 0.8 - 0.12 * mud, vn(lp * 90.0) * 0.7 + vn(lp * 230.0) * 0.3)
			* smoothstep(line + 0.22, line, lp.y);
		float mm = max(caked, spat * 0.85);
		c = mix(c, MUD_COL * (0.75 + 0.5 * vn(lp * 35.0)), mm * 0.92);
		rough = mix(rough, 0.97, mm);
	}
	if (k != 6 && k != 1 && blood > 0.0) {
		// blood: spots and smears on the hands and forearms and down the chest, drying dark
		float arms = smoothstep(0.2, 0.26, abs(lp.x)) * smoothstep(1.08, 0.98, lp.y); // hands and forearms
		float chest = step(0.06, lp.z) * smoothstep(0.14, 0.06, abs(lp.x)) * smoothstep(1.05, 1.12, lp.y) * smoothstep(1.42, 1.32, lp.y);
		float n = vn(lp * 55.0) * 0.65 + vn(lp * 170.0) * 0.35;
		float bs = smoothstep(0.8 - 0.12 * blood, 0.82 - 0.12 * blood, n) * max(arms, chest * 0.8);
		c = mix(c, BLOOD_COL, bs * 0.9);
		rough = mix(rough, 0.5, bs);
	}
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
		g *= amp;
		if (r > 0 && k != 5 && near > 0.0) {
			float r0 = relief(lp, r, near);
			g += vec3(relief(lp + vec3(e,0,0), r, near) - r0, relief(lp + vec3(0,e,0), r, near) - r0, relief(lp + vec3(0,0,e), r, near) - r0) / e;
		}
		vec3 n = normalize(ln);
		vec3 nb = normalize(n - (g - dot(g, n) * n));
		vec3 nv = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(nb, 0.0))).xyz);
		NORMAL = nv;
	}
	if (k == 2 || k == 3 || k == 7) {
		ROUGHNESS = mix(ROUGHNESS, 1.0, pow(fres, 4.0) * 0.7);
	}
	// a restrained moonlit edge at night, so a figure reads against the dark (never a glow)
	if (k != 6) {
		EMISSION = vec3(0.3, 0.36, 0.5) * pow(fres, 3.0) * ember_night * NIGHT_RIM;
	}
}
"""


## A colour as linear-light GLSL vec3 components ("r, g, b"): the shader mixes in linear light.
static func _lin(c: Color) -> String:
	return "%.4f, %.4f, %.4f" % [pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)]


## Drops every built body and the material (tests, so nothing outlives them).
static func forget() -> void:
	_mutex.lock()
	_mesh_cache.clear()
	_figure_cache.clear()
	_built.clear()
	_mutex.unlock()
	forget_materials()


## Drops the materials only, keeping the built bodies (tests that check fresh materials).
static func forget_materials() -> void:
	_material = null
	_look_materials.clear()
	_state_materials.clear()


## The base material: every look's material is a copy with its dyes (look_material).
static func material() -> ShaderMaterial:
	if _material == null:
		var sh := Shader.new()
		Emberlight.ensure_globals() # ember_night, the moonlit edge
		sh.code = SHADER.replace("%RAG_LIFT%", "%.4f" % RAG_LIFT).replace("%RAG_GREY%", "%.4f" % RAG_GREY) \
				.replace("%NIGHT_RIM%", "%.4f" % NIGHT_RIM).replace("%SHEEN_WOOL%", "%.4f" % SHEEN_WOOL) \
				.replace("%SHEEN_LINEN%", "%.4f" % SHEEN_LINEN) \
				.replace("%BLINK_GAP%", "%.4f" % BLINK_GAP) \
				.replace("%ROT_VEIN%", "%.4f" % ROT_VEIN) \
				.replace("%WINCE_SQUINT%", "%.4f" % WINCE_SQUINT) \
				.replace("%MUD_HEIGHT%", "%.4f" % MUD_HEIGHT).replace("%WET_HEIGHT%", "%.4f" % WET_HEIGHT).replace("%MUD_COL%", _lin(Palette.MUD.darkened(0.5))) \
				.replace("%BLOOD_COL%", _lin(Palette.BLOOD_DRY)) \
				.replace("%R_HAND%", str(R_HAND)).replace("%R_FIST%", str(R_FIST))
		_material = ShaderMaterial.new()
		_material.shader = sh
		_material.set_shader_parameter("eye_white", Palette.REAL_EYE_WHITE)
		_material.set_shader_parameter("iris", Palette.REAL_IRIS)
		_material.set_shader_parameter("dead_eye", Palette.REAL_DEAD_EYE)
		_material.set_shader_parameter("lip_tint", Palette.REAL_LIP_TINT)
		_material.set_shader_parameter("dead_lid", ZombaiBody.flesh(1).darkened(0.2))
	return _material
