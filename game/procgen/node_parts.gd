class_name NodeParts
## The pure half of NodeProps: `parts()` and `layout()`, every resource node's live and
## depleted look as plain data (no renderer, no NodeFx, Lamps or Motes). Split out so
## `WorldCache` can hash this script alone and keep the island's layout in its file without
## pulling client code into the key. NodeProps keeps the same names as aliases.

const LAYERS := ["NodeTrunks", "NodeAshCrowns", "NodePineTiers", "NodeStones", "NodeSapPools", "NodeStumps", "NodeDetail", "NodeVeins", "NodeBoxes"]
## Planks and boards (the beach's washed-up crates, 2026-11-26): a box mesh on the bark
## material that casts a shadow and is seen as far as the stones (the detail layer is neither).
const BOX_LAYER := "NodeBoxes"
const GLOW_LAYER := "NodeSapPools" ## drawn with a warm emissive material
## Small boxes that only matter up close, behind the action camera's shoulder: root flares
## and bark ridges on trees and stumps, quartz studs along the outcrop's seam. Shadowless.
const DETAIL_LAYER := "NodeDetail"
## Ember veins (docs/art_bible.md, "Signature motifs"): thin glowing cracks through the bark,
## along the outcrop's seam and across the seep's rim stones, the art bible's "if it glows
## ember, you can use it". Live look only, so an emptied node goes dark. Each crack is a few
## thin boxes on the Emberlight glow material, marked as vein by instance alpha 0, so they
## beat with the valley's heartbeat. Richer tiers (node "tier", default 1) get more cracks.
const VEIN_LAYER := "NodeVeins"
const VEIN := Color(0.95, 0.65, 0.26, 0.0) ## alpha 0: all vein (Emberlight glow reads 1 - alpha)
const VEIN_CRACKS := {"ash": 3, "pine": 2, "stone": 2, "scrub": 0} ## at tier 1; scrub is plain growth
const MAX_VEIN_PARTS := 10 ## NodeFx's glow shell holds 10 parts per layer

## Seep light (retired with the seeps, 2026-11-26: the scrub that replaced them throws no
## light, so SEEP_LIGHTS is built empty; kept so Lamps and old callers find the node). It was:
## each live ember-sap seep threw a small warm pool on its rim stones and the
## ground round it at night, like a banked fire, so it reads as a light in the dark and not
## only a glowing sticker. One shadowless OmniLight per seep (no draw call in Forward+);
## `Lamps.apply_glow` sets its energy from the night glow and `Lamps.flicker_lights` swells it
## with the heartbeat. Far seeps fade out (distance fade) so they cost nothing off in the hills.
const SEEP_LIGHTS := "SeepLights"

## Colours. Live nodes are lifted above the decoration palette so they stand out.
const ASH_NODE_LEAF := Color(0.70, 0.36, 0.18) ## a touch hotter than the scatter ash, so a gatherable reads
const PINE_NODE := Color(0.17, 0.31, 0.23)
const STONE_NODE := Color(0.54, 0.52, 0.49)
const STONE_VEIN := Color(0.80, 0.76, 0.66) ## a pale quartz seam: "this rock is worth hitting"
const SAP_GLOW := Color(1.0, 0.55, 0.18)
const STUMP_CUT := Color(0.74, 0.60, 0.42) ## the pale cut face on top of a stump
const SEAM_STUD := Color(0.84, 0.80, 0.70) ## quartz studs along the outcrop's seam

## Tier 2 (node "tier" 2, gated by tools: an axe or a pickaxe). Each is
## built to be a landmark seen from the meadow: an old ember ash is taller and wider than any
## tree around it, gnarled boughs, a brighter gold crown and glowing ember pods hanging under
## it (the sap glow, so it shines at night and beats with the heartbeat); a rich stone seam is
## a wide, deep plum-grey outcrop flecked with bright gold, with ember crystals breaking out
## of its top. Both keep the tier-1 layers and materials (no new material, art bible 7).
const OLD_ASH_LEAF := Palette.OLD_ASH_LEAF
const OLD_ASH_BARK := Palette.OLD_ASH_BARK
const RICH_STONE := Palette.RICH_STONE
const RICH_FLECK := Palette.RICH_FLECK
const OLD_ASH_TRUNK := Vector2(1.5, 1.25) ## trunk mesh scale (width, height) against tier 1
## The big stone of each outcrop: world-axis ellipsoid half sizes and centre height. Veins
## and seam studs sit on its surface.
const STONE_HALF := {1: Vector3(1.1, 0.9, 0.9), 2: Vector3(1.5, 1.15, 1.2)}
const STONE_CENTRE_Y := {1: 0.6, 2: 0.8}

## The solid shape of each kind of prop, as vertical columns [radius, bottom, top] in metres
## at scale 1, relative to the node's ground position (multiply by the node's scale; see
## solid_columns()). Every part of both looks (live and depleted) fits inside them, which a
## unit test checks vertex by vertex, so a camera kept outside them never sees inside a mesh.
const SOLID_COLUMNS := {
	"ash": [[0.8, 0.0, 0.4], [0.42, 0.0, 2.0], [1.45, 2.0, 2.5], [1.92, 2.5, 5.0], [1.6, 5.0, 5.55]],
	"pine": [[0.8, 0.0, 0.4], [0.42, 0.0, 1.15], [1.62, 1.15, 2.2], [1.3, 2.2, 3.25], [0.98, 3.25, 4.3], [0.66, 4.3, 6.8]],
	"stone": [[1.95, 0.0, 0.85], [1.15, 0.85, 1.56]],
	"scrub": [[1.35, 0.0, 1.15]],
	"ash:2": [[1.15, 0.0, 0.25], [0.62, 0.0, 2.65], [3.05, 2.65, 5.1], [1.8, 5.1, 6.2], [1.25, 6.2, 7.1]],
	"stone:2": [[2.4, 0.0, 0.9], [1.65, 0.9, 1.75], [0.8, 1.75, 2.9]],
	# The starting beaches' pickings (BeachGen), low things on the sand.
	"driftwood": [[1.75, 0.0, 0.62]],
	"beach_stones": [[0.95, 0.0, 0.45]],
	"kelp": [[1.25, 0.0, 0.42]],
	"wreck_crate": [[1.05, 0.0, 1.0]],
	# The old orchards' windfalls (v4): apples in the grass.
	"windfall": [[0.9, 0.0, 0.25]],
}


## Every part of one node's prop, in world space, as an Array of
## {layer: String, xform: Transform3D, color: Color}. Pure and deterministic: the same node
## always gives the same parts (small variations are seeded from the node id).
static func parts(node: Dictionary, depleted: bool = false) -> Array:
	var out: Array = []
	var s: float = node.scale
	var origin: Vector3 = node.pos
	var turn := Basis(Vector3.UP, node.rot)
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldDefaults.WORLD_SEED + 211 + int(node.id) * 7919
	var put := func(layer: String, local_pos: Vector3, size: Vector3, color: Color, spin: float = 0.0) -> void:
		var b := (turn * Basis(Vector3.UP, spin)).scaled(size * s)
		out.append({"layer": layer, "xform": Transform3D(b, origin + turn * (local_pos * s)), "color": color})
	# Close-up detail. Added after every older part (and with its own rng) so the older parts,
	# their order and their colours are exactly as before.
	var put_detail := func(local_basis: Basis, local_pos: Vector3, size: Vector3, color: Color) -> void:
		var b := turn * local_basis * Basis.from_scale(size * s)
		out.append({"layer": DETAIL_LAYER, "xform": Transform3D(b, origin + turn * (local_pos * s)), "color": color})
	var drng := RandomNumberGenerator.new()
	drng.seed = WorldDefaults.WORLD_SEED + 227 + int(node.id) * 7919
	var rim_angles: Array = []
	var look_tier := tier_of(node)
	if look_tier >= 2:
		# Tier 2 has its own looks; tier 1 below is untouched, part for part.
		var put_b := func(layer: String, local_basis: Basis, local_pos: Vector3, size: Vector3, color: Color) -> void:
			var b := turn * local_basis * Basis.from_scale(size * s)
			out.append({"layer": layer, "xform": Transform3D(b, origin + turn * (local_pos * s)), "color": color})
		match node.kind:
			"ash":
				_old_ash(put, put_b, put_detail, rng, drng, depleted)
			"stone":
				_rich_seam(put, put_b, put_detail, rng, drng, node.rot, depleted)
	match "" if look_tier >= 2 else node.kind:
		"ash":
			if depleted:
				_stump(put, Palette.TRUNK)
			else:
				put.call("NodeTrunks", Vector3(0, 1.4, 0), Vector3.ONE, Palette.TRUNK)
				put.call("NodeAshCrowns", Vector3(0, 3.5, 0), Vector3.ONE, ASH_NODE_LEAF)
				put.call("NodeAshCrowns", Vector3(0.35, 4.6, -0.2), Vector3.ONE * 0.62, ASH_NODE_LEAF.lightened(0.10 + rng.randf() * 0.08))
		"pine":
			if depleted:
				_stump(put, Palette.TRUNK.darkened(0.2))
			else:
				put.call("NodeTrunks", Vector3(0, 1.4, 0), Vector3.ONE, Palette.TRUNK.darkened(0.2))
				for tier in 4:
					var w := 1.0 - tier * 0.2
					put.call("NodePineTiers", Vector3(0, 2.4 + tier * 1.05, 0), Vector3(w, 1.0, w), PINE_NODE.lightened(tier * 0.05))
		"stone":
			if depleted:
				for i in 3: # low scattered rubble where the outcrop was
					var a := TAU * i / 3.0 + rng.randf() * 0.6
					put.call("NodeStones", Vector3(cos(a) * 0.9, 0.08, sin(a) * 0.9), Vector3(0.85, 0.32, 0.7), STONE_NODE.darkened(0.25), a)
			else:
				put.call("NodeStones", Vector3(0, 0.6, 0), Vector3(2.2, 1.8, 1.8), STONE_NODE)
				put.call("NodeStones", Vector3(1.2, 0.3, 0.5), Vector3(1.2, 1.0, 1.0), STONE_NODE.darkened(0.08), 0.9)
				put.call("NodeStones", Vector3(-1.0, 0.25, 0.7), Vector3(0.95, 0.8, 0.9), STONE_NODE.darkened(0.04 + rng.randf() * 0.06), 2.1)
				put.call("NodeStones", Vector3(0.2, 1.35, -0.3), Vector3(1.0, 0.35, 0.6), STONE_VEIN, 0.4)
		"scrub":
			# A low patch of scrub (nettle, flax and bramble gone wild): three squat olive
			# mounds and a stand of stems, some dead and tawny. Picked over: flattened dry
			# stalks and a few stubs.
			if depleted:
				put.call("NodeStumps", Vector3(0, 0.05, 0), Vector3(2.4, 0.1, 2.4), Palette.SCRUB_DRY.darkened(0.15))
			else:
				for i in 3:
					var a := TAU * i / 3.0 + rng.randf() * 0.7
					var w := 0.40 + rng.randf() * 0.10
					var h := 0.30 + rng.randf() * 0.08
					put.call("NodePineTiers", Vector3(cos(a) * 0.42, h * 1.25, sin(a) * 0.42), Vector3(w, h, w),
						Palette.SCRUB_LEAF.lightened(rng.randf() * 0.08), a)
	match "" if look_tier >= 2 else node.kind:
		"driftwood", "beach_stones", "kelp", "wreck_crate":
			var put_any := func(layer: String, local_basis: Basis, local_pos: Vector3, size: Vector3, color: Color) -> void:
				var b := turn * local_basis * Basis.from_scale(size * s)
				out.append({"layer": layer, "xform": Transform3D(b, origin + turn * (local_pos * s)), "color": color})
			_beach_pickings(put, put_any, put_detail, rng, str(node.kind), depleted)
		"windfall":
			_windfalls(put, put_detail, rng, depleted)
	match "" if look_tier >= 2 else node.kind:
		"ash", "pine":
			var bark: Color = Palette.TRUNK if node.kind == "ash" else Palette.TRUNK.darkened(0.2)
			_roots(put_detail, drng, bark)
			if not depleted:
				_bark_ridges(put_detail, drng, bark, node.kind == "ash")
		"scrub":
			_scrub_stems(put_detail, drng, depleted)
		"stone":
			if not depleted:
				_seam_studs(put_detail, drng, node.rot)
	if not depleted:
		# Veins last, with their own rng, so every older part is exactly as before.
		var vrng := RandomNumberGenerator.new()
		vrng.seed = WorldDefaults.WORLD_SEED + 239 + int(node.id) * 7919
		var put_vein := func(local_basis: Basis, local_pos: Vector3, size: Vector3) -> void:
			var b := turn * local_basis * Basis.from_scale(size * s)
			out.append({"layer": VEIN_LAYER, "xform": Transform3D(b, origin + turn * (local_pos * s)), "color": VEIN})
		_veins(put_vein, vrng, str(node.kind), node.rot, vein_cracks(str(node.kind), int(node.get("tier", 1))), rim_angles, look_tier)
	return out


## The stems of a scrub patch: upright fibre stalks leaning out from the middle, a third of
## them dead and tawny; picked over, a few short stubs.
static func _scrub_stems(put_detail: Callable, drng: RandomNumberGenerator, depleted: bool) -> void:
	var n := 3 if depleted else 6
	for i in n:
		var a := TAU * i / float(n) + drng.randf_range(-0.3, 0.3)
		var r := drng.randf_range(0.1, 0.75)
		var tall := drng.randf_range(0.12, 0.2) if depleted else drng.randf_range(0.55, 0.95)
		var lean := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, drng.randf_range(0.05, 0.3))
		var col: Color = Palette.SCRUB_DRY if (depleted or i % 3 == 0) else Palette.FIBRE.darkened(0.1)
		put_detail.call(lean, Vector3(cos(a) * r, tall * 0.5, sin(a) * r), Vector3(0.045, tall, 0.045), col)


## The starting beaches' pickings (BeachGen), low and readable on the sand from the landing:
## a bleached driftwood log with a forked branch, a little heap of sea-rounded stones, a dark
## tangle of kelp, a washed-up crate with a broken lid. Picked over: a splinter or two, a dent
## in the sand, a wet stain, the crate's smashed boards.
static func _beach_pickings(put: Callable, put_b: Callable, put_detail: Callable, rng: RandomNumberGenerator, kind: String, depleted: bool) -> void:
	var lay_down := Basis(Vector3.BACK, PI * 0.5) # a trunk mesh on its side, along local X
	match kind:
		"driftwood":
			if depleted:
				for i in 3:
					var a := rng.randf() * TAU
					put_detail.call(Basis(Vector3.UP, a), Vector3(cos(a) * 0.6, 0.03, sin(a) * 0.6), Vector3(0.5, 0.05, 0.06), Palette.DRIFTWOOD.darkened(0.1))
			else:
				var bend := rng.randf_range(-0.25, 0.25)
				put_b.call("NodeTrunks", lay_down, Vector3(0, 0.26, 0), Vector3(0.62, 1.05, 0.62), Palette.DRIFTWOOD)
				put_b.call("NodeTrunks", Basis(Vector3.UP, 0.9 + bend) * lay_down, Vector3(0.5, 0.2, 0.35), Vector3(0.34, 0.45, 0.34), Palette.DRIFTWOOD.darkened(0.06))
				put_detail.call(Basis(Vector3.UP, 0.3), Vector3(-1.3, 0.24, 0.05), Vector3(0.12, 0.2, 0.12), Palette.DRIFTWOOD.lightened(0.05))
		"beach_stones":
			var n := 2 if depleted else 5
			for i in n:
				var a := TAU * i / float(n) + rng.randf() * 0.8
				var r := 0.0 if i == 0 else rng.randf_range(0.35, 0.6)
				var w := rng.randf_range(0.42, 0.62) * (0.6 if depleted else 1.0)
				put.call("NodeStones", Vector3(cos(a) * r, w * 0.3, sin(a) * r), Vector3(w, w * 0.62, w * 0.85),
					Palette.PEBBLE.lightened(rng.randf() * 0.12) if i % 2 == 0 else Palette.PEBBLE.darkened(rng.randf() * 0.12), a)
		"kelp":
			if depleted:
				put.call("NodeStumps", Vector3(0, 0.01, 0), Vector3(2.2, 0.02, 1.6), Palette.WET_SAND.darkened(0.12))
			else:
				for i in 3:
					var a := TAU * i / 3.0 + rng.randf() * 0.9
					var w := rng.randf_range(0.8, 1.1)
					put.call("NodeStones", Vector3(cos(a) * 0.45, 0.1, sin(a) * 0.45), Vector3(w * 1.3, 0.34, w * 0.8),
						Palette.KELP.lightened(rng.randf() * 0.06), a)
				for i in 5:
					var a := rng.randf() * TAU
					put_detail.call(Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, 0.15), Vector3(cos(a) * 0.7, 0.1, sin(a) * 0.7), Vector3(0.9, 0.04, 0.1), Palette.KELP.darkened(0.15))
		"wreck_crate":
			if depleted:
				for i in 4:
					var a := rng.randf() * TAU
					var r := rng.randf_range(0.15, 0.5)
					put.call(BOX_LAYER, Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(0.9, 0.05, 0.22), Palette.PLANK.darkened(rng.randf() * 0.15), a)
			else:
				var tilt := rng.randf_range(-0.08, 0.08)
				put.call(BOX_LAYER, Vector3(0, 0.38, 0), Vector3(1.1, 0.76, 0.8), Palette.PLANK, tilt)
				# Plank seams and corner battens, darker; the lid half stove in.
				for y in [0.2, 0.55]:
					put.call(BOX_LAYER, Vector3(0, y, 0), Vector3(1.14, 0.05, 0.84), Palette.PLANK.darkened(0.22), tilt)
				put.call(BOX_LAYER, Vector3(0.18, 0.8, 0.1), Vector3(0.75, 0.06, 0.35), Palette.PLANK.lightened(0.04), tilt + 0.25)
				put_detail.call(Basis(Vector3.UP, tilt), Vector3(-0.5, 0.4, 0.38), Vector3(0.04, 0.6, 0.04), Palette.IRON_RUST)
				put_detail.call(Basis(Vector3.UP, tilt), Vector3(0.5, 0.4, 0.38), Vector3(0.04, 0.6, 0.04), Palette.IRON_RUST)
				# A tail of rope out of the broken lid.
				put_detail.call(Basis(Vector3.UP, 0.6) * Basis(Vector3.FORWARD, 0.5), Vector3(-0.25, 0.82, -0.1), Vector3(0.5, 0.05, 0.05), Palette.ROPE)


## A node's tier: 1 unless its data says more. Only ash and stone have a tier-2 look so far
## (gameplay's tier-2 nodes); any other kind draws its tier-1 look with the extra veins.
static func tier_of(node: Dictionary) -> int:
	var t := int(node.get("tier", 1))
	if t >= 2 and not SOLID_COLUMNS.has("%s:2" % node.get("kind", "")):
		return 1
	return clampi(t, 1, 2)


## The old ember ash: a thick grey trunk, two gnarled boughs, a big bright crown with two
## side crowns and a top knot, ember pods hanging under the crown. Depleted: a wide stump.
static func _old_ash(put: Callable, put_b: Callable, put_detail: Callable, rng: RandomNumberGenerator, drng: RandomNumberGenerator, depleted: bool) -> void:
	var tw := OLD_ASH_TRUNK.x
	var th := OLD_ASH_TRUNK.y
	if depleted:
		put.call("NodeStumps", Vector3(0, 0.3, 0), Vector3(1.6, 1.2, 1.6), OLD_ASH_BARK)
		put.call("NodeStumps", Vector3(0, 0.61, 0), Vector3(1.36, 0.04, 1.36), STUMP_CUT.lightened(0.05))
	else:
		put.call("NodeTrunks", Vector3(0, 1.4 * th, 0), Vector3(tw, th, tw), OLD_ASH_BARK)
		put.call("NodeAshCrowns", Vector3(0, 4.6, 0), Vector3.ONE * 1.3, OLD_ASH_LEAF)
		var bough_a := rng.randf() * TAU
		for i in 2:
			# A bough leaning out of the trunk at about 40 degrees, a side crown at its end.
			var a := bough_a + PI * i + rng.randf_range(-0.4, 0.4)
			var out_dir := Vector3(cos(a), 0.0, -sin(a))
			var lean := Basis(Vector3.UP, a) * Basis(Vector3.BACK, -0.7)
			put_b.call("NodeTrunks", lean, Vector3(0, 2.9, 0) + out_dir * 0.5, Vector3(0.7, 0.55, 0.7), OLD_ASH_BARK.darkened(0.05))
			put.call("NodeAshCrowns", out_dir * 1.55 + Vector3(0, 3.9, 0), Vector3.ONE * 0.75, OLD_ASH_LEAF.lightened(0.06 + rng.randf() * 0.06))
		put.call("NodeAshCrowns", Vector3(0.35, 6.15, -0.25), Vector3.ONE * 0.6, OLD_ASH_LEAF.lightened(0.14))
		var pod_a := rng.randf() * TAU
		for i in 5:
			# Ember pods: glowing seed husks hanging just under the crown's rim.
			var a := pod_a + TAU * i / 5.0 + rng.randf_range(-0.25, 0.25)
			var r := rng.randf_range(1.75, 2.1)
			put.call("NodeSapPools", Vector3(cos(a) * r, rng.randf_range(3.05, 3.35), -sin(a) * r), Vector3(0.24, 0.42, 0.24), SAP_GLOW.lightened(0.1))
	# Close up: five long root flares (stump too) and five bark fissures.
	var start := drng.randf() * TAU
	for i in 5:
		var a := start + TAU * i / 5.0 + drng.randf_range(-0.3, 0.3)
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var b := Basis(Vector3.UP, atan2(out_dir.x, out_dir.z)) * Basis(Vector3.RIGHT, deg_to_rad(22.0))
		put_detail.call(b, out_dir * 0.62 + Vector3(0, 0.12, 0), Vector3(0.3, 0.28, drng.randf_range(0.75, 0.9)), OLD_ASH_BARK.darkened(0.1))
	if not depleted:
		var ridge_start := drng.randf() * TAU
		for i in 5:
			var a := ridge_start + TAU * i / 5.0 + drng.randf_range(-0.25, 0.25)
			var y := 0.7 + (i % 3) * 0.8 + drng.randf_range(-0.15, 0.15)
			var r := trunk_radius(y, 2)
			put_detail.call(Basis(Vector3.UP, a + PI * 0.5), Vector3(cos(a), 0.0, -sin(a)) * (r - 0.005) + Vector3(0, y, 0), Vector3(0.08, drng.randf_range(0.8, 1.1), 0.12), OLD_ASH_BARK.darkened(0.32))


## The rich stone seam: a wide plum-grey outcrop of four stones, gold flecks over the big one,
## three ember crystals breaking out of its top. Depleted: a wide ring of dark rubble.
static func _rich_seam(put: Callable, put_b: Callable, put_detail: Callable, rng: RandomNumberGenerator, drng: RandomNumberGenerator, rot: float, depleted: bool) -> void:
	var half: Vector3 = STONE_HALF[2]
	var cy: float = STONE_CENTRE_Y[2]
	if depleted:
		for i in 5:
			var a := TAU * i / 5.0 + rng.randf() * 0.5
			put.call("NodeStones", Vector3(cos(a) * 1.3, 0.1, sin(a) * 1.3), Vector3(1.0, 0.38, 0.85), RICH_STONE.darkened(0.3), a)
		return
	put.call("NodeStones", Vector3(0, cy, 0), half * 2.0, RICH_STONE)
	put.call("NodeStones", Vector3(1.5, 0.45, 0.6), Vector3(1.7, 1.4, 1.4), RICH_STONE.darkened(0.08), 0.9)
	put.call("NodeStones", Vector3(-1.4, 0.38, 0.75), Vector3(1.4, 1.1, 1.2), RICH_STONE.darkened(0.04 + rng.randf() * 0.06), 2.1)
	put.call("NodeStones", Vector3(0.2, 0.3, -1.3), Vector3(1.1, 0.8, 1.0), RICH_STONE.darkened(0.12), 3.7)
	# Ember crystals: long thin glowing shards leaning out of the top of the big stone.
	var unturn := Basis(Vector3.UP, -rot)
	var ca := rng.randf() * TAU
	for i in 3:
		var a := ca + TAU * i / 3.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(sin(a) * 0.35, 0.94, cos(a) * 0.35).normalized()
		var surf := Vector3(half.x * d.x, half.y * d.y, half.z * d.z)
		var tall := 0.9 + rng.randf() * 0.4
		var tilt := Basis(Vector3(cos(a), 0.0, -sin(a)), rng.randf_range(0.2, 0.4))
		put_b.call(GLOW_LAYER, unturn * tilt, unturn * surf + Vector3(0, cy + tall * 0.25, 0), Vector3(0.2, tall, 0.2), SAP_GLOW.lightened(0.2))
	# Close up: ten gold flecks scattered over the big stone's upper faces.
	for k in 10:
		var phi := drng.randf() * TAU
		var theta := drng.randf_range(0.0, 0.75)
		var d := Vector3(sin(phi) * cos(theta), sin(theta), cos(phi) * cos(theta))
		var surf := Vector3(half.x * d.x, half.y * d.y, half.z * d.z)
		var normal := Vector3(d.x / half.x, d.y / half.y, d.z / half.z).normalized()
		var tangent := Vector3.UP.cross(normal)
		tangent = Vector3.RIGHT if tangent.length() < 0.01 else tangent.normalized()
		var b := unturn * Basis(tangent, normal, tangent.cross(normal)) * Basis(Vector3.UP, drng.randf() * TAU)
		var c := drng.randf_range(0.1, 0.16)
		put_detail.call(b, unturn * (surf - normal * 0.012) + Vector3(0, cy, 0), Vector3(c, 0.045, c * 0.7), RICH_FLECK.darkened(drng.randf() * 0.1))


## The radius of a node tree's trunk `y` metres up (at scale 1): tier 1's trunk, or the old
## ember ash's wider, taller one.
static func trunk_radius(y: float, tier: int = 1) -> float:
	if tier >= 2:
		return OLD_ASH_TRUNK.x * (0.36 - 0.12 * y / (2.8 * OLD_ASH_TRUNK.y))
	return 0.36 - 0.12 * y / 2.8


## How many ember cracks a live node of `kind` and `tier` shows: richer tiers glow more.
static func vein_cracks(kind: String, tier: int = 1) -> int:
	if int(VEIN_CRACKS.get(kind, 0)) <= 0:
		return 0 # plain growth (scrub) never glows, at any tier
	return VEIN_CRACKS.get(kind, 0) + maxi(tier - 1, 0)


static func _veins(put_vein: Callable, rng: RandomNumberGenerator, kind: String, rot: float, cracks: int, rim_angles: Array, tier: int = 1) -> void:
	var budget := MAX_VEIN_PARTS
	match kind:
		"ash", "pine":
			# Zig-zag cracks running up the trunk between the root flares and the crown.
			var top := 1.8 if kind == "ash" else 1.05
			if tier >= 2:
				top = 2.5 # the old ash's taller trunk, below its boughs
			var start := rng.randf() * TAU
			for c in cracks:
				if budget < 2:
					break
				var a := start + TAU * c / float(cracks) + rng.randf_range(-0.3, 0.3)
				var y0 := rng.randf_range(0.25, 0.45)
				var y2 := rng.randf_range(top - 0.35, top)
				var y1 := lerpf(y0, y2, rng.randf_range(0.4, 0.6))
				var pts: Array = []
				for k in 3:
					var y: float = [y0, y1, y2][k]
					var ak: float = a + [0.0, rng.randf_range(0.12, 0.22) * (1 if c % 2 == 0 else -1), rng.randf_range(-0.05, 0.05)][k]
					var r := trunk_radius(y, tier)
					var out_dir := Vector3(cos(ak), 0.0, -sin(ak))
					pts.append([out_dir * r + Vector3(0, y, 0), (out_dir + Vector3(0, 0.043, 0)).normalized()])
				budget -= _crack(put_vein, pts, 0.045, 0.03)
		"stone":
			# Ember lines along the big stone (world-axis ellipsoid, half sizes (1.1, 0.9, 0.9)
			# round local (0, 0.6, 0)), on the faces the quartz seam leaves free.
			var half: Vector3 = STONE_HALF[tier]
			var cy: float = STONE_CENTRE_Y[tier]
			var unturn := Basis(Vector3.UP, -rot)
			var start := rng.randf() * TAU
			for c in cracks:
				if budget < 2:
					break
				var phi := start + TAU * c / float(cracks) + rng.randf_range(-0.3, 0.3)
				var pts: Array = []
				for k in 3:
					var ph := phi + lerpf(-0.35, 0.35, k / 2.0) + rng.randf_range(-0.08, 0.08)
					var th := lerpf(0.75, 0.1, k / 2.0) + rng.randf_range(-0.06, 0.06)
					var d := Vector3(sin(ph) * cos(th), sin(th), cos(ph) * cos(th))
					var surf := Vector3(half.x * d.x, half.y * d.y, half.z * d.z)
					var normal := Vector3(d.x / half.x, d.y / half.y, d.z / half.z).normalized()
					pts.append([unturn * surf + Vector3(0, cy, 0), unturn * normal])
				budget -= _crack(put_vein, pts, 0.06, 0.035)


## One crack: a thin box between each pair of neighbouring surface points ([point, normal],
## node-local at scale 1), its flat face along the surface. Returns how many boxes it drew.
static func _crack(put_vein: Callable, pts: Array, width: float, depth: float) -> int:
	for k in pts.size() - 1:
		var p0: Vector3 = pts[k][0]
		var p1: Vector3 = pts[k + 1][0]
		var n: Vector3 = ((pts[k][1] as Vector3) + (pts[k + 1][1] as Vector3)).normalized()
		var along := p1 - p0
		var length := along.length() + width # overlap at the joints so the crack is unbroken
		var y := along.normalized()
		var z := (n - y * n.dot(y)).normalized()
		var x := y.cross(z)
		put_vein.call(Basis(x, y, z), (p0 + p1) * 0.5 + z * (depth * 0.15), Vector3(width, length, depth))
	return pts.size() - 1


## Three root flares where the trunk meets the ground, so a tree (or its stump) grows out of
## the slope instead of standing on it like a post.
static func _roots(put_detail: Callable, rng: RandomNumberGenerator, bark: Color) -> void:
	var start := rng.randf() * TAU
	for i in 3:
		var a := start + TAU * i / 3.0 + rng.randf_range(-0.35, 0.35)
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var b := Basis(Vector3.UP, atan2(out_dir.x, out_dir.z)) * Basis(Vector3.RIGHT, deg_to_rad(24.0))
		var length := rng.randf_range(0.5, 0.62)
		put_detail.call(b, out_dir * 0.42 + Vector3(0, 0.1, 0), Vector3(0.2, 0.2, length), bark.darkened(0.08))


## Bark ridges on the trunk: dark fissures on the pale-barked ash, lighter reddish plates on
## the pine. They break up the flat six-sided trunk the camera sees from 3 m.
static func _bark_ridges(put_detail: Callable, rng: RandomNumberGenerator, bark: Color, ash: bool) -> void:
	var color := bark.darkened(0.3) if ash else bark.lightened(0.12).lerp(Color(0.55, 0.30, 0.20), 0.25)
	var start := rng.randf() * TAU
	for i in 4:
		var a := start + TAU * i / 4.0 + rng.randf_range(-0.3, 0.3)
		var y := 0.65 + (i % 2) * 0.85 + rng.randf_range(-0.15, 0.15)
		var r := 0.36 - 0.12 * y / 2.8 # the trunk's radius at this height
		var b := Basis(Vector3.UP, a + PI * 0.5)
		put_detail.call(b, Vector3(cos(a), 0.0, -sin(a)) * (r - 0.005) + Vector3(0, y, 0), Vector3(0.06, rng.randf_range(0.7, 1.0), 0.1), color)


## Pale quartz studs set along a rising seam across the outcrop's big stone, the close-up
## version of "this rock is worth hitting". The big stone is an ellipsoid with world-axis
## half sizes (1.1, 0.9, 0.9) round local (0, 0.6, 0) (see parts()), so each stud sits on
## its surface with its flat face along the surface normal.
static func _seam_studs(put_detail: Callable, rng: RandomNumberGenerator, rot: float) -> void:
	var half := Vector3(1.1, 0.9, 0.9)
	var unturn := Basis(Vector3.UP, -rot) # the stone is drawn in world axes; studs go in node axes
	var face := rng.randf() * TAU
	for k in 6:
		var phi := face + lerpf(-0.75, 0.75, k / 5.0)
		var theta := lerpf(0.05, 0.55, k / 5.0) + rng.randf_range(-0.05, 0.05)
		var d := Vector3(sin(phi) * cos(theta), sin(theta), cos(phi) * cos(theta))
		var surf := Vector3(half.x * d.x, half.y * d.y, half.z * d.z)
		var normal := Vector3(d.x / half.x, d.y / half.y, d.z / half.z).normalized()
		var tangent := Vector3.UP.cross(normal).normalized()
		var b := unturn * Basis(tangent, normal, tangent.cross(normal))
		var size := Vector3(rng.randf_range(0.26, 0.32), 0.045, rng.randf_range(0.07, 0.09)) # long along the seam
		put_detail.call(b, unturn * (surf - normal * 0.012) + Vector3(0, 0.6, 0), size, SEAM_STUD.darkened(rng.randf() * 0.08))


## The solid columns of `kind` at `scale`: [[radius, bottom, top], ...] relative to the
## node's ground position. Covers the live and the depleted look.
static func solid_columns(kind: String, scale: float = 1.0, tier: int = 1) -> Array:
	var out: Array = []
	var key := "%s:%d" % [kind, tier] if tier >= 2 else kind
	for c in SOLID_COLUMNS.get(key, SOLID_COLUMNS.get(kind, [])):
		out.append([c[0] * scale, c[1] * scale, c[2] * scale])
	return out


static func _stump(put: Callable, bark: Color) -> void:
	put.call("NodeStumps", Vector3(0, 0.25, 0), Vector3.ONE, bark)
	put.call("NodeStumps", Vector3(0, 0.51, 0), Vector3(0.85, 0.04, 0.85), STUMP_CUT)


## Both looks of every node, ready for MultiMeshes:
## {layers: {layer: Array of [Transform3D, Color]}, slots: {id: {live: [[layer, index]...],
## depleted: [[layer, index]...], kind, pos, scale, tier}}}. Every node starts live, so its depleted parts begin
## hidden (their transforms are kept in `layers`; build() hides them).
static func layout(nodes: Array) -> Dictionary:
	var layers := {}
	for l in LAYERS:
		layers[l] = []
	var slots := {}
	for n in nodes:
		var slot := {"live": [], "depleted": [], "kind": n.kind, "pos": n.pos, "scale": n.scale, "tier": tier_of(n)}
		for look in ["live", "depleted"]:
			for p in parts(n, look == "depleted"):
				slot[look].append([p.layer, layers[p.layer].size()])
				layers[p.layer].append([p.xform, p.color])
		slots[n.id] = slot
	return {"layers": layers, "slots": slots}


static var _world: Dictionary = {}
static var _world_for: Dictionary = {} ## the WorldGen config `_world` was laid out for


## `layout()` of every resource node in the world in force (`ResourceNodes.all()`), kept until
## the world changes. `WorldCache` keeps it in the island's file, so a big island's draw skips
## laying out its trees and stones again on every join. Read it, never change it.
static func world_layout() -> Dictionary:
	if _world.is_empty() or _world_for != WorldGen.config():
		_world = layout(ResourceNodes.all())
		_world_for = WorldGen.config()
	return _world


## Puts a layout rolled earlier (WorldCache's file) in place for the world in force now.
static func set_world_layout(lay: Dictionary) -> void:
	_world = lay
	_world_for = WorldGen.config()


## The windfalls under an old orchard tree: a scatter of small apples in the grass, russet and
## yellowing green, one bruised dark, with a few fallen leaves. Picked over: a couple of brown
## cores left to rot.
static func _windfalls(put: Callable, put_detail: Callable, rng: RandomNumberGenerator, depleted: bool) -> void:
	if depleted:
		for i in 2:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.1, 0.5)
			put.call("NodeStones", Vector3(cos(a) * r, 0.03, sin(a) * r), Vector3(0.07, 0.06, 0.06), Palette.APPLE.darkened(0.5), a)
		return
	for i in 10:
		var a := TAU * i / 10.0 + rng.randf_range(-0.4, 0.4)
		var r := rng.randf_range(0.05, 0.7)
		var w := rng.randf_range(0.12, 0.16) # a touch big, so they read above the grass
		var col: Color = Palette.APPLE if i % 3 != 1 else Palette.APPLE_GREEN
		if i == 5:
			col = Palette.APPLE.darkened(0.4) # bruised and going soft
		put.call("NodeStones", Vector3(cos(a) * r, w * 0.42, sin(a) * r), Vector3(w, w * 0.88, w), col.lightened(rng.randf() * 0.06), rng.randf() * TAU)
	for i in 4:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.2, 0.8)
		put_detail.call(Basis(Vector3.UP, a), Vector3(cos(a) * r, 0.012, sin(a) * r), Vector3(0.09, 0.012, 0.05), Palette.SCRUB_LEAF.darkened(0.15 + rng.randf() * 0.1))
