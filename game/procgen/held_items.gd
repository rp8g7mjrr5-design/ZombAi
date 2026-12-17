class_name HeldItems
## What you hold: carved meshes for every tool, weapon and the torch, sized to the carved hand
## (Carved, art bible section 3), for the client to hang on a figure's "RightHand" bone.
##
## The same shapes as the pack icons (ItemIcons), so the thing in your hand is the thing in
## your pack: the wooden axe and pickaxe are the stone ones' shapes carved from one piece of
## wood, the stone tier has a grey knapped head lashed on with plant fibre, the club swells into
## a knotted head, the maul is a squared stone block, the spears are long pine shafts (one
## fire-hardened, one with a stone point), and the torch has a wrapped, charred head. About 1.2x
## real size so they read in hand (art bible section 3). Grounded kit, no magic (design bible
## direction 11): the only glow is the torch's flame.
##
## A few low-poly solids per item, one colour per part, all colours worked out from Palette.
## Each part is one material kind (`K_WOOD`, `K_STONE`, `K_FIBRE`, `K_HIDE`, `K_RAG`), carried to the
## shader in the vertex UV, so the kit in your hand matches the realistic figure holding it
## (owner direction 2026-11-30): wood is smooth-shaded with a grain along the haft and a grip
## darkened and polished by the hand, knapped stone keeps its flat facets with a speckle and
## pale flake scars, lashing shows its twisted strands, the rag its weave (`material`).
## Every item is ONE mesh and one draw call (the torch adds a second surface for its flame on
## the Emberlight "glow" material). A few hundred triangles each.
##
## Item space (the grip): the hand closes round the origin; the haft runs along +Y away from
## the little finger toward the head; +Z is the striking side (the axe's edge, the pick's long
## prong, the maul's face); left is +X. `GRIP` turns item space into the hand bone's space:
## with the arm hanging at rest the haft points forward and the edge down, so with the arm
## raised forward (an overhead chop) the haft points up and the edge faces the swing.
##
## `geometry(id)` is pure (no renderer), for tests and headless runs; `mesh`, `node` and
## `attach` make the resources and nodes.

const MAX_TRIS := 400
const NODE_NAME := "HeldItem" ## the BoneAttachment3D `attach` adds under a figure's skeleton
const BONE := "RightHand"
## The hand bone's space from item space: haft (item +Y) along the hand's +Z, the striking side
## (item +Z) down the hand (-Y), the grip in the curled palm (Carved's palm box is 0.045 to 0.11
## m below the wrist).
const GRIP := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.078, 0.012))
const FROM_BACK := ["wooden_spear", "stone_spear"] ## carried across the back, drawn over the shoulder
## Hands free (no swing, chop, guard or draw), an axe, pickaxe, club or maul hangs at your side,
## head down by the knee and swung a little out from the thigh, the way a tool is carried. In
## the work grip (`GRIP`) the haft points ahead of the hand, straight away from the camera over
## your shoulder, so the body hid it and players saw an empty hand (owner playtest 2026-12-17).
## Spears keep the work grip (hung down they would trail in the dirt), the torch stays up so its
## flame burns upright, and the bow is held as it is.
const CARRY_DOWN := ["wooden_axe", "wooden_pickaxe", "wooden_club", "stone_axe", "stone_pickaxe", "stone_maul"]
const CARRY_PITCH := 1.9 ## rad the haft turns down from the work grip, round the hand's side axis
const CARRY_OUT := 0.35 ## rad it swings out from the thigh, so it shows beside the leg from behind


## The held item's transform in the hand bone's space: the work grip (`GRIP`) at `carry` 0,
## hanging at your side (CARRY_DOWN items only) at 1, turned about the grip in the palm so the
## hand never lets go of it. Pure, for tests.
static func grip(id: String, carry: float) -> Transform3D:
	var c := clampf(carry, 0.0, 1.0) if CARRY_DOWN.has(id) else 0.0
	if c <= 0.0:
		return GRIP
	var r := Basis(Vector3.FORWARD, CARRY_OUT * c) * Basis(Vector3.RIGHT, CARRY_PITCH * c)
	var p := GRIP.origin
	return Transform3D(r, p - r * p) * GRIP


## How far the held item hangs at your side (0 work grip, 1 carried) for an AvatarAnimator's
## `action_weight`: the item comes up into the work grip in the first half of the arms going to
## a swing, chop, guard or draw, so it is in place before the blow, and hangs again as they settle.
static func carry_for(action_weight: float) -> float:
	return 1.0 - smoothstep(0.0, 0.5, clampf(action_weight, 0.0, 1.0))


## Sets the held item on `skeleton` to `grip(id, carry)` (nothing when the hand is empty).
## Call it every frame after `attach`.
static func set_carry(skeleton: Skeleton3D, carry: float) -> void:
	var ba := skeleton.get_node_or_null(NODE_NAME)
	if ba == null or ba.get_child_count() == 0:
		return
	(ba.get_child(0) as Node3D).transform = grip(str(ba.get_meta("item", "")), carry)


## Whether `id` is drawn from the back (over the shoulder) rather than the hip.
static func drawn_from_back(id: String) -> bool:
	return FROM_BACK.has(id)


## Everything that can be held, in the pack's order (Crafting.RECIPE_ORDER).
const IDS := ["wooden_axe", "wooden_pickaxe", "wooden_club", "wooden_spear", "torch",
	"stone_axe", "stone_pickaxe", "stone_maul", "stone_spear", "short_bow"]

## Colours, all from Palette (no literals here; art bible section 8).
static var HANDLE := Palette.WORKED_WOOD.lerp(Palette.DRIFTWOOD, 0.35) ## a pale ash handle, worn by the hand
static var GRIP_WRAP := Palette.LEATHER_DARK ## the grip of a club or maul, a strip of old hide
static var CARVED_HEAD := Palette.WORKED_WOOD.darkened(0.06) ## a carved wooden head, darker than the handle
static var PEG := Palette.WORKED_WOOD.darkened(0.35)
static var HARDENED := Palette.FIRE_LOG ## a fire-hardened point: bark going to char
static var STONE := Palette.ROCK.lightened(0.04) ## a knapped stone head
static var STONE_DARK := Palette.ROCK.darkened(0.18)
static var STONE_EDGE := Palette.ROCK.lightened(0.3) ## a fresh-knapped edge: paler where the flakes came off
static var LASHING := Palette.FIBRE.darkened(0.35) ## plant-fibre lashing, the stone tier's binding
static var WRAP := Palette.LINEN.darkened(0.3) ## a torch's rag wrap, grubby with pitch
static var CHAR := Palette.FIRE_CHAR ## the burned top of the wrap
static var FLAME := Palette.EMBER ## the torch's flame: fire, the one thing that glows


const BOW_HALF := 0.55 ## m from the grip to each tip of the short bow
const BOW_SWEEP := 0.12 ## m the tips sit back from the grip: the brace height of its string
## Material kinds (vertex UV.x): what the held material paints a part as.
enum { K_WOOD, K_STONE, K_FIBRE, K_HIDE, K_RAG }
const SMOOTH := [K_WOOD, K_FIBRE, K_HIDE, K_RAG] ## kinds shaded round; knapped stone keeps its facets


static func has(id: String) -> bool:
	return id in IDS


# ------------------------------------------------------------------ parts
# A part: [arrays (PrimitiveMesh.get_mesh_arrays), colour, Transform3D in item space, glow, kind].

static var _prims := {}
static var _k := K_WOOD ## the kind the helpers below give the parts they add (parts() sets it)


static func _prim(key: String, m: PrimitiveMesh) -> Array:
	if not _prims.has(key):
		_prims[key] = m.get_mesh_arrays()
	return _prims[key]


## A basis whose Y runs along `up`.
static func _along(up: Vector3) -> Basis:
	var y := up.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	return Basis(x, y, x.cross(y).normalized())


static func _box(out: Array, pos: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO) -> void:
	out.append([_prim("box", BoxMesh.new()), c, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos), false, _k])


## A faceted ball of half widths `r`.
static func _ball(out: Array, pos: Vector3, r: Vector3, c: Color, seg := 6, rings := 4) -> void:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = seg
	m.rings = rings
	out.append([_prim("ball%d/%d" % [seg, rings], m), c, Transform3D(Basis.from_scale(r), pos), false, _k])


## A tapered prism from a (radius r1) to b (radius r2), `sides` sides, squashed across by
## `width` (item X) and `depth` (the other way); a cone when r2 is 0.
static func _seg(out: Array, a: Vector3, b: Vector3, r1: float, r2: float, c: Color, sides := 6,
		width := 1.0, depth := 1.0, glow := false) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r2
	m.bottom_radius = r1
	m.height = 1.0
	m.radial_segments = sides
	m.rings = 0
	var bs := _along(b - a)
	# Keep "width" on item X where the segment allows it, so flat blades lie the right way.
	if absf((b - a).normalized().dot(Vector3.RIGHT)) < 0.9:
		var y := (b - a).normalized()
		var z := Vector3.RIGHT.cross(y).normalized()
		bs = Basis(y.cross(z).normalized(), y, z)
	var xf := Transform3D(bs * Basis.from_scale(Vector3(width, a.distance_to(b), depth)), (a + b) * 0.5)
	out.append([_prim("seg%d/%.4f/%.4f" % [sides, r1, r2], m), c, xf, glow, _k])


## A haft from the butt (below the hand) to `top`, slightly thicker at the hand.
static func _haft(out: Array, butt: float, top: float, r: float) -> void:
	_k = K_WOOD
	_seg(out, Vector3(0, -butt, 0), Vector3(0, top, 0), r * 1.08, r * 0.92, HANDLE, 6)
	_seg(out, Vector3(0, -butt - 0.012, 0), Vector3(0, -butt, 0), r * 0.9, r * 1.08, HANDLE.darkened(0.1), 6) # the worn butt


## Two turns of lashing round the haft at height y.
static func _lash(out: Array, y: float, r: float, c: Color) -> void:
	var was := _k
	_k = K_FIBRE
	for i in 2:
		_seg(out, Vector3(0, y + i * 0.022 - 0.011, 0), Vector3(0, y + i * 0.022 + 0.007, 0), r * 1.28, r * 1.28, c.darkened(0.06 * i), 6)
	_k = was


## Every part of the item `id` (one of IDS; [] for anything else, e.g. "fists").
static func parts(id: String) -> Array:
	var out: Array = []
	_k = K_WOOD
	match id:
		"wooden_axe", "stone_axe":
			var stone := id == "stone_axe"
			_haft(out, 0.09, 0.53, 0.022)
			var head := STONE if stone else CARVED_HEAD
			_k = K_STONE if stone else K_WOOD
			# The wedge: thick where it meets the haft, thin at the edge (+Z), taller than wide.
			_seg(out, Vector3(0, 0.45, -0.035), Vector3(0, 0.44, 0.16), 0.05, 0.016, head, 4, 0.62, 1.55)
			if stone:
				_seg(out, Vector3(0, 0.44, 0.15), Vector3(0, 0.44, 0.172), 0.02, 0.006, STONE_EDGE, 4, 0.5, 1.7)
				_lash(out, 0.405, 0.022, LASHING)
				_lash(out, 0.5, 0.022, LASHING)
			else:
				_k = K_WOOD
				_box(out, Vector3(0, 0.455, 0.0), Vector3(0.062, 0.018, 0.018), PEG) # the peg through the haft
		"wooden_pickaxe", "stone_pickaxe":
			var stone := id == "stone_pickaxe"
			_haft(out, 0.1, 0.6, 0.022)
			var head := STONE if stone else CARVED_HEAD
			_k = K_STONE if stone else K_WOOD
			# Two prongs from a collar at the top: the long one forward (+Z), a short one back.
			_seg(out, Vector3(0, 0.575, 0.0), Vector3(0, 0.52, 0.24), 0.034, 0.007, head, 5, 0.85, 1.0)
			_seg(out, Vector3(0, 0.575, 0.0), Vector3(0, 0.535, -0.17), 0.032, 0.009, head, 5, 0.85, 1.0)
			_seg(out, Vector3(0, 0.545, 0), Vector3(0, 0.61, 0), 0.034, 0.03, head.darkened(0.06), 5)
			if stone:
				_k = K_FIBRE
				_box(out, Vector3(0, 0.575, 0), Vector3(0.056, 0.05, 0.05), LASHING, Vector3(0.6, 0, 0))
				_lash(out, 0.52, 0.022, LASHING)
		"wooden_club":
			# A heavy ash club: a grip that swells into a knotted head.
			_k = K_WOOD
			_seg(out, Vector3(0, -0.09, 0), Vector3(0, 0.26, 0), 0.024, 0.03, HANDLE, 6)
			_seg(out, Vector3(0, 0.26, 0), Vector3(0, 0.6, 0), 0.03, 0.058, CARVED_HEAD, 7)
			_seg(out, Vector3(0, 0.6, 0), Vector3(0, 0.67, 0), 0.058, 0.03, CARVED_HEAD.darkened(0.08), 7)
			_ball(out, Vector3(0.042, 0.5, 0.02), Vector3(0.022, 0.03, 0.022), CARVED_HEAD.darkened(0.14))
			_ball(out, Vector3(-0.03, 0.43, -0.03), Vector3(0.018, 0.026, 0.018), CARVED_HEAD.darkened(0.14))
			_ball(out, Vector3(-0.01, 0.58, 0.05), Vector3(0.02, 0.026, 0.02), CARVED_HEAD.darkened(0.14))
			_k = K_HIDE
			_seg(out, Vector3(0, -0.06, 0), Vector3(0, 0.07, 0), 0.028, 0.028, GRIP_WRAP, 6)
		"stone_maul":
			# A short handle and a big squared stone head, lashed on crosswise.
			_haft(out, 0.1, 0.62, 0.026)
			_k = K_STONE
			_box(out, Vector3(0, 0.6, 0.02), Vector3(0.12, 0.13, 0.28), STONE)
			_box(out, Vector3(0, 0.6, 0.162), Vector3(0.1, 0.11, 0.014), STONE_EDGE) # the striking face, worn pale
			_box(out, Vector3(0, 0.6, -0.122), Vector3(0.1, 0.11, 0.012), STONE_DARK)
			_k = K_FIBRE
			_box(out, Vector3(0, 0.6, 0.02), Vector3(0.128, 0.026, 0.06), LASHING, Vector3(0, 0, 0.0))
			_box(out, Vector3(0, 0.6, 0.02), Vector3(0.06, 0.138, 0.04), LASHING.darkened(0.06))
			_k = K_HIDE
			_seg(out, Vector3(0, -0.07, 0), Vector3(0, 0.07, 0), 0.03, 0.03, GRIP_WRAP, 6)
		"wooden_spear", "stone_spear":
			# A long pine shaft held a third of the way up: 1.9 m with its point.
			_haft(out, 0.72, 1.06, 0.019)
			if id == "wooden_spear":
				_seg(out, Vector3(0, 1.06, 0), Vector3(0, 1.2, 0), 0.0175, 0.0, HARDENED, 6)
			else:
				_k = K_STONE
				_seg(out, Vector3(0, 1.03, 0), Vector3(0, 1.1, 0), 0.006, 0.042, STONE, 4, 1.0, 0.45)
				_seg(out, Vector3(0, 1.1, 0), Vector3(0, 1.24, 0), 0.042, 0.0, STONE, 4, 1.0, 0.45)
				_seg(out, Vector3(0, 1.1, 0), Vector3(0, 1.23, 0), 0.016, 0.0, STONE_EDGE, 4, 1.0, 0.7)
				_lash(out, 1.04, 0.019, LASHING)
			_lash(out, -0.05, 0.019, LASHING.darkened(0.1))
		"short_bow":
			# A bent ash stave about 1.1 m tip to tip, held at the middle: the limbs sweep back
			# toward the archer (-Z) and the fibre string runs straight between the tips, a hand's
			# width behind the grip. With the arm out at the target the stave stands upright.
			_k = K_WOOD
			var prev := Vector3(0, -BOW_HALF, -BOW_SWEEP)
			for i in range(1, 9):
				var y := lerpf(-BOW_HALF, BOW_HALF, float(i) / 8.0)
				var p := Vector3(0, y, -BOW_SWEEP * pow(y / BOW_HALF, 2.0))
				var thick := lerpf(0.02, 0.011, absf(y) / BOW_HALF)
				_seg(out, prev, p, thick, thick, HANDLE, 5, 0.75, 1.0)
				prev = p
			_k = K_FIBRE
			_seg(out, Vector3(0, -BOW_HALF, -BOW_SWEEP - 0.004), Vector3(0, BOW_HALF, -BOW_SWEEP - 0.004), 0.003, 0.003, LASHING.lightened(0.25), 3)
			_k = K_HIDE
			_seg(out, Vector3(0, -0.06, 0), Vector3(0, 0.06, 0), 0.024, 0.024, GRIP_WRAP, 6)
		"torch":
			# A stick with a rag wrapped round the top, charred where it burns, and the flame.
			_k = K_WOOD
			_seg(out, Vector3(0, -0.13, 0), Vector3(0, 0.4, 0), 0.02, 0.024, HANDLE.darkened(0.08), 6)
			_k = K_RAG
			_seg(out, Vector3(0, 0.36, 0), Vector3(0, 0.47, 0), 0.036, 0.04, WRAP, 6)
			_seg(out, Vector3(0, 0.47, 0), Vector3(0, 0.51, 0), 0.04, 0.03, CHAR, 6)
			_lash(out, 0.37, 0.026, LASHING)
			# Three tongues of flame, translucent ember (art bible section 10), not a ball.
			_seg(out, Vector3(0, 0.49, 0), Vector3(0.006, 0.68, 0.01), 0.034, 0.0, FLAME, 5, 1.0, 1.0, true)
			_seg(out, Vector3(0.018, 0.49, -0.01), Vector3(0.03, 0.61, -0.02), 0.02, 0.0, FLAME, 5, 1.0, 1.0, true)
			_seg(out, Vector3(-0.016, 0.49, 0.012), Vector3(-0.026, 0.59, 0.024), 0.018, 0.0, FLAME, 5, 1.0, 1.0, true)
	return out


## The item's triangles: {"solid": {verts, normals, colors, uvs}, "glow": {...}} (glow is empty
## for everything but the torch). Stone and the flame are flat-shaded facets; wood, lashing,
## hide and rag are shaded round (SMOOTH). uvs.x is the part's kind. Pure, for tests.
static func geometry(id: String) -> Dictionary:
	var out := {"solid": _empty(), "glow": _empty()}
	for p in parts(id):
		var a: Array = p[0]
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var xf: Transform3D = p[2]
		var nb := xf.basis.inverse().transposed()
		var glow: bool = p[3]
		var kind: int = p[4]
		var smooth := not glow and SMOOTH.has(kind)
		var uv := Vector2(float(kind), 0.0)
		# The glow variant reads vertex alpha below 1 as ember (Emberlight): 0 = all flame.
		var lin := (p[1] as Color).srgb_to_linear()
		var col := Color(lin.r, lin.g, lin.b, 0.0 if glow else 1.0)
		var g: Dictionary = out.glow if glow else out.solid
		for t in range(0, idx.size(), 3):
			var v0 := xf * pv[idx[t]]
			var v1 := xf * pv[idx[t + 1]]
			var v2 := xf * pv[idx[t + 2]]
			var fn := (v1 - v0).cross(v2 - v0)
			if fn.length_squared() < 1e-14:
				continue # a pole's sliver
			fn = fn.normalized()
			if fn.dot(nb * (pn[idx[t]] + pn[idx[t + 1]] + pn[idx[t + 2]])) < 0.0:
				fn = -fn
			for j in 3:
				g.verts.append([v0, v1, v2][j])
				var vn := fn
				if smooth:
					vn = (nb * pn[idx[t + j]]).normalized()
					if vn.dot(fn) < 0.3:
						vn = fn # a cap's rim: keep the end crisp
				g.normals.append(vn)
				g.colors.append(col)
				g.uvs.append(uv)
	return out


static func _empty() -> Dictionary:
	return {"verts": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(),
		"uvs": PackedVector2Array()}


static func triangles(id: String) -> int:
	var g := geometry(id)
	return ((g.solid.verts as PackedVector3Array).size() + (g.glow.verts as PackedVector3Array).size()) / 3


# ------------------------------------------------------------------ the material

## How strongly each kind's painted detail shows (art bible: restrained, real materials).
const GRAIN := 0.32 ## wood grain streaks along the haft
const GRIP_POLISH := 0.55 ## how much the hand has darkened and smoothed the grip (0 = none)
const SPECKLE := 0.3 ## knapped stone's speckle and flake scars

static var _material: ShaderMaterial


## The one material every held item's solid surface shares: the part's colour (vertex COLOR,
## linear) painted with its kind's detail (vertex UV.x) in item space, so the grain runs along
## the haft whichever way the hand turns it. A restrained moonlit edge at night like the
## figures' (RealBody, Emberlight's ember_night), so a raised spear reads against the dark.
static func material() -> ShaderMaterial:
	if _material == null:
		Emberlight.ensure_globals()
		var sh := Shader.new()
		sh.code = SHADER.replace("%GRAIN%", "%.3f" % GRAIN).replace("%GRIP_POLISH%", "%.3f" % GRIP_POLISH) \
				.replace("%SPECKLE%", "%.3f" % SPECKLE).replace("%NIGHT_RIM%", "%.3f" % RealBody.NIGHT_RIM)
		_material = ShaderMaterial.new()
		_material.shader = sh
		_material.resource_name = "Held items"
	return _material


const SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
global uniform float ember_night;
const float GRAIN = %GRAIN%;
const float GRIP_POLISH = %GRIP_POLISH%;
const float SPECKLE = %SPECKLE%;
const float NIGHT_RIM = %NIGHT_RIM%;
varying vec3 ip;
varying flat int kind;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	ip = VERTEX;
	kind = int(UV.x + 0.5);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float rough = 0.8;
	float spec = 0.3;
	if (kind == 0) {
		// wood: long streaks of grain along the haft (item Y), a few darker late-wood lines
		float g = vn(ip * vec3(140.0, 6.0, 140.0)) * 0.6 + vn(ip * vec3(420.0, 18.0, 420.0)) * 0.4;
		float line = smoothstep(0.62, 0.7, vn(ip * vec3(260.0, 3.0, 260.0) + vec3(3.0)));
		c *= 1.0 + GRAIN * (g - 0.5) - 0.22 * line;
		// the grip, where the hand closes: darkened with sweat and polished smooth
		float grip = (1.0 - smoothstep(0.07, 0.12, abs(ip.y))) * step(length(ip.xz), 0.04);
		c *= 1.0 - 0.3 * GRIP_POLISH * grip;
		rough = mix(0.72, 0.42, grip * GRIP_POLISH);
		spec = mix(0.3, 0.45, grip);
	} else if (kind == 1) {
		// knapped stone: a speckle of grains and pale scars where the flakes came off
		float sp = vn(ip * 520.0);
		float scar = smoothstep(0.6, 0.75, vn(ip * 70.0 + vec3(7.0)));
		c *= 1.0 + SPECKLE * (sp - 0.5);
		c = mix(c, c * 1.25, scar * 0.5);
		rough = mix(0.85, 0.6, scar);
		spec = 0.35;
	} else if (kind == 2) {
		// plant-fibre lashing: twisted strands round the haft
		float a = atan(ip.z, ip.x);
		float strand = 0.5 + 0.5 * sin(ip.y * 900.0 + a * 3.0);
		c *= 0.72 + 0.4 * strand * (0.7 + 0.3 * vn(ip * 600.0));
		rough = 0.95; spec = 0.2;
	} else if (kind == 3) {
		// a hide grip wrap: a spiral of overlapping turns, worn shiny
		float a = atan(ip.z, ip.x);
		float turn = fract(ip.y * 38.0 + a / 6.2832);
		c *= 0.82 + 0.25 * smoothstep(0.0, 0.85, turn) + 0.12 * (vn(ip * 400.0) - 0.5);
		rough = 0.55; spec = 0.4;
	} else {
		// a rag wrap: the weave, grubby with pitch
		float a = atan(ip.z, ip.x);
		float weave = 0.5 + 0.25 * sin(ip.y * 1400.0) + 0.25 * sin(a * 60.0);
		c *= 0.8 + 0.3 * weave * vn(ip * 300.0 + vec3(2.0));
		rough = 0.97; spec = 0.15;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = vec3(0.3, 0.36, 0.5) * pow(fres, 3.0) * ember_night * NIGHT_RIM;
}
"""


# ------------------------------------------------------------------ resources and nodes

static var _meshes := {}


## The item as one ArrayMesh with its materials set (cached; null for anything not in IDS).
## `flame` false leaves the torch's flame off: in a hand it is its own node (`flame_mesh`), so
## it can gutter (`animate_flame`).
static func mesh(id: String, flame := true) -> ArrayMesh:
	if not has(id):
		return null
	var key := id if flame else id + "/bare"
	if _meshes.has(key):
		return _meshes[key]
	var g := geometry(id)
	var m := ArrayMesh.new()
	for layer in (["solid", "glow"] if flame else ["solid"]):
		_add_layer(m, g[layer], layer, Vector3.ZERO)
	m.resource_name = "Held " + key
	_meshes[key] = m
	return m


## The torch's flame alone, its base (FLAME_BASE in item space) at the origin (cached).
static func flame_mesh() -> ArrayMesh:
	if _meshes.has("torch/flame"):
		return _meshes["torch/flame"]
	var m := ArrayMesh.new()
	_add_layer(m, geometry("torch").glow, "glow", -FLAME_BASE)
	m.resource_name = "Held torch flame"
	_meshes["torch/flame"] = m
	return m


static func _add_layer(m: ArrayMesh, d: Dictionary, layer: String, offset: Vector3) -> void:
	if (d.verts as PackedVector3Array).is_empty():
		return
	var verts := PackedVector3Array()
	for v in d.verts:
		verts.append(v + offset)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = d.normals
	arr[Mesh.ARRAY_COLOR] = d.colors
	arr[Mesh.ARRAY_TEX_UV] = d.uvs
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(m.get_surface_count() - 1, material() if layer == "solid" else Emberlight.material("glow"))


## A MeshInstance3D of the item in item space (null for anything not in IDS).
static func node(id: String) -> MeshInstance3D:
	var m := mesh(id)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = m
	return mi


## Put `id` in the right hand of `skeleton` (an AvatarSkeleton, e.g. Carved.skinned's), replacing
## whatever it held; "" (or "fists", or anything not in IDS) empties the hand. Returns the
## BoneAttachment3D, or null when the hand is empty. Calling it again with the same id keeps the
## node as it is, so the client can call it every frame.
static func attach(skeleton: Skeleton3D, id: String) -> BoneAttachment3D:
	var held := skeleton.get_node_or_null(NODE_NAME) as BoneAttachment3D
	if held != null and held.get_meta("item", "") == id and has(id):
		return held
	if held != null:
		skeleton.remove_child(held)
		held.queue_free()
	if not has(id):
		return null
	var ba := BoneAttachment3D.new()
	ba.name = NODE_NAME
	ba.bone_name = BONE
	ba.set_meta("item", id)
	skeleton.add_child(ba)
	var mi := node(id)
	mi.transform = GRIP
	ba.add_child(mi)
	if id == "torch":
		mi.mesh = mesh(id, false)
		var fl := MeshInstance3D.new()
		fl.name = FLAME_NODE
		fl.mesh = flame_mesh()
		fl.position = FLAME_BASE
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(fl)
	return ba


## A torch's flame in a hand gutters: it stretches and shrinks, narrows as it leaps and leans
## in the draught, each torch on its own rhythm. Call it every frame (nothing for other items).
const FLAME_NODE := "TorchFlame"
const FLAME_BASE := Vector3(0.0, 0.49, 0.0) ## item space: where the flame sits on the wrap
const FLAME_LEAP := 0.22 ## height swings +- this share
const FLAME_LEAN := 0.12 ## rad
static func animate_flame(skeleton: Skeleton3D, seconds: float) -> Node3D:
	var ba := skeleton.get_node_or_null(NODE_NAME)
	if ba == null or ba.get_child_count() == 0:
		return null
	var fl := (ba.get_child(0) as Node).get_node_or_null(FLAME_NODE) as Node3D
	if fl == null:
		return null
	var o := float(skeleton.get_instance_id() % 997) * 0.37
	var u := flame_leap(seconds + o)
	fl.scale = Vector3(1.0 - 0.45 * u, 1.0 + u, 1.0 - 0.45 * u)
	fl.rotation = Vector3(FLAME_LEAN * sin(seconds * 3.1 + o), 0.0, FLAME_LEAN * sin(seconds * 2.3 + o * 1.7))
	return fl


## The flame's leap at `seconds`: -FLAME_LEAP..FLAME_LEAP, three quick waves never in step.
static func flame_leap(seconds: float) -> float:
	return FLAME_LEAP * (0.5 * sin(seconds * 11.0) + 0.3 * sin(seconds * 17.3 + 1.3) + 0.2 * sin(seconds * 26.9 + 2.9))


## Your own torch lights the ground round you: a warm, flickering, unshadowed light at its
## flame, faint by day and full at night, so the dark pulls back as far as you can throw it
## (art bible section 7: every light but the sun unshadowed, and few of them, so only your own
## torch carries one; everyone else's glows by its flame alone).
const TORCH_LIGHT := "TorchLight"
const TORCH_FLAME_AT := Vector3(0.0, 0.58, 0.0) ## item space, in the flame
const TORCH_DAY := 0.25
const TORCH_NIGHT := 1.9
const TORCH_RANGE := 8.5
const TORCH_ATTENUATION := 1.6
const TORCH_FLICKER := 2.2 ## a torch gutters deeper than a lantern (Lamps.flicker's depth times this)
const TORCH_INDEX := 97 ## Lamps.flicker offset: clear of the lanterns, bench, seeps and fires


## Lights or puts out the torch light on `skeleton`'s held item: on only when `lit` and it holds
## the torch. `glow` is Lamps.night_glow (0 day, 1 night), `seconds` the world clock for the
## flicker. Call it every frame; returns the light, or null when there is none.
static func light_torch(skeleton: Skeleton3D, lit: bool, seconds: float, glow: float) -> OmniLight3D:
	var ba := skeleton.get_node_or_null(NODE_NAME) as BoneAttachment3D
	var mi: Node3D = null if ba == null or ba.get_child_count() == 0 else ba.get_child(0) as Node3D
	var omni: OmniLight3D = null if mi == null else mi.get_node_or_null(TORCH_LIGHT) as OmniLight3D
	if not (lit and held(skeleton) == "torch" and mi != null):
		if omni != null:
			omni.queue_free()
			omni.name = TORCH_LIGHT + "Out"
		return null
	if omni == null:
		omni = OmniLight3D.new()
		omni.name = TORCH_LIGHT
		omni.position = TORCH_FLAME_AT
		omni.light_color = Lamps.FLAME
		omni.omni_range = TORCH_RANGE
		omni.omni_attenuation = TORCH_ATTENUATION
		omni.shadow_enabled = false
		mi.add_child(omni)
	omni.light_energy = torch_energy(seconds, glow)
	return omni


## The torch light's energy now (pure, for tests).
static func torch_energy(seconds: float, glow: float) -> float:
	var f := 1.0 + (Lamps.flicker(seconds, TORCH_INDEX) - 1.0) * TORCH_FLICKER
	return lerpf(TORCH_DAY, TORCH_NIGHT, clampf(glow, 0.0, 1.0)) * maxf(f, 0.2)


## Which item `skeleton` holds now ("" for an empty hand).
static func held(skeleton: Skeleton3D) -> String:
	var ba := skeleton.get_node_or_null(NODE_NAME)
	return "" if ba == null else str(ba.get_meta("item", ""))
