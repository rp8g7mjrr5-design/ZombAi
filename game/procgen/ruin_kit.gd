class_name RuinKit
## The medieval ruin kit, the burned farmstead, the roadside shrine and the woodcutter's hut
## (Basics 4, grade 1) and the abandoned village's cottages (grade 2): weathered stone walls and rubble, charred and weathered timber frames,
## collapsed thatch, a well, a fence, a cart wreck, a wayside shrine and its kneeling bench, a
## log hut with a stone chimney, a chopping block, a log pile and stumps, and the loot you can
## search (a crate, a chest, a sack, a body under a cloak).
##
## Built from `RuinLayout.plan()` alone, so every island lays its farmsteads out differently
## and gameplay's loot spots sit exactly on the crate, chest, sack and body drawn here.
##
## The far landmark is the farmhouse's stone chimney and its gable end: they still stand when
## the roof and walls have burned, about 7 m tall, and are drawn out to FAR_RANGE so a player
## on the beach sees a dark stack against the sky and walks to it. Everything else fades in
## at NEAR_RANGE. Grounded: stone, char, old timber and rotten straw, no glow (only fire glows,
## and this fire went out long ago).
##
## Split like Workbench: the parts are pure data (`RuinParts`, in game/shared, so the server makes
## the walls solid from them); `build_ruin()` makes one ruin's node from shared materials and
## MultiMesh layers (one per layer and range), and the colours below are what they are drawn in.

const NODE_NAME := "Ruins"
const LAYERS := ["RuinStone", "RuinWood", "RuinThatch", "RuinRound"]
const FAR_RANGE := 900.0 ## metres: the chimney and gable are seen from across the island
const FLAT_PARTS := RuinParts.FLAT_PARTS
const NEAR_RANGE := 220.0 ## metres: walls, timbers, props (art bible section 7, props ~160 m; a ruin is bigger)
const CHIMNEY_HEIGHT := RuinParts.CHIMNEY_HEIGHT
const HUT_CHIMNEY_HEIGHT := RuinParts.HUT_CHIMNEY_HEIGHT
const CHAPEL_WALL_HEIGHT := RuinParts.CHAPEL_WALL_HEIGHT
const HUT_LOG := RuinParts.HUT_LOG
const RAG_TWIG_UP := RuinParts.RAG_TWIG_UP
const JETTY_LIFT := RuinParts.JETTY_LIFT
const JETTY_FREEBOARD := RuinParts.JETTY_FREEBOARD
const FORD_STEP := RuinParts.FORD_STEP
const FORD_FREEBOARD := RuinParts.FORD_FREEBOARD
const FORD_PATH_FAR := RuinParts.FORD_PATH_FAR
const KILN_RADIUS := RuinParts.KILN_RADIUS
const POT_KILN_RADIUS := RuinParts.POT_KILN_RADIUS
const WEIR_ARM := RuinParts.WEIR_ARM
const WEIR_REACH := RuinParts.WEIR_REACH
const KILN_COURSE := RuinParts.KILN_COURSE
const SHRINE_PILLAR_BASE := RuinParts.SHRINE_PILLAR_BASE

# Colours: muted naturals from palette.gd (art bible section 2), all under 0.45 saturation.
# Static vars because they are worked out from Palette, which a const can't call.
static var STONE := Palette.ROCK.lightened(0.02) ## field stone walls
static var STONE_DARK := Palette.FIRE_STONE.darkened(0.1) ## the lower courses, damp and old
static var STONE_SOOT := Palette.FIRE_STONE_SOOT ## smoke-blackened stone: the chimney top, the hearth
static var CHAR := Palette.FIRE_CHAR ## burned timber: near soot, never black
static var CHAR_BROWN := Palette.FIRE_LOG.lerp(Palette.FIRE_CHAR, 0.4) ## scorched, not burned through
static var OLD_PLANK := Palette.WORKED_WOOD.lerp(Palette.ROCK, 0.4) ## weathered planks, silvering
static var OLD_TIMBER := OLD_PLANK.darkened(0.15) ## the barn's frame, darker than its planks
static var THATCH_ROT := Palette.SCRUB_DRY.darkened(0.12) ## wet, rotting straw on the barn
static var THATCH_BURNT := Palette.SCRUB_DRY.lerp(Palette.FIRE_CHAR, 0.7) ## the house's fallen, burned thatch
static var CRATE := Palette.WORKED_WOOD.lerp(Palette.BEDROLL, 0.4) ## a nailed crate: weathered pine
static var CHEST := Palette.LEATHER.lerp(Palette.ROCK, 0.3) ## an old oak chest, darker than the crate
static var IRON := Palette.IRON.darkened(0.12) ## bands and hoops: dull, rusting iron
static var SACK := Palette.BEDROLL ## hessian sacking
static var CLOAK := Palette.COAT ## the cloak over the body: dark oiled wool
static var BOOT := Palette.LEATHER_DARK
static var ROPE := Palette.FIBRE
static var CLAY := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.3) ## unglazed offering pots
static var WAX := Palette.LINEN.darkened(0.25) ## old candle stubs, long burned out (no glow)
static var MOSS := Palette.MOSS ## moss on the shrine's damp lower step
static var HUT_LOGS := Palette.TRUNK.lerp(Palette.ROCK, 0.25) ## the hut's walls: bark gone grey with weather
static var SHAKES := Palette.OLD_ASH_BARK.darkened(0.2) ## split-wood roof shingles, dark and wet
static var FRESH_CUT := Palette.WORKED_WOOD.lerp(Palette.ROCK, 0.35) ## split faces and stump tops, greyed a little
static var LIME := STONE.lerp(Palette.LINEN, 0.35).darkened(0.08) ## old limewash on cottage walls, gone grey and patchy
static var DRESSED := STONE.lerp(Palette.LINEN, 0.15).darkened(0.04) ## the chapel's dressed stone: paler, squarer than the cottages'
static var PLASTER := Palette.LINEN.lerp(Palette.ROCK, 0.35).darkened(0.06) ## old lime plaster between a townhouse's timbers, gone grey
static var SOOT_PLASTER := PLASTER.lerp(Palette.FIRE_CHAR, 0.45) ## plaster the fire licked
static var FRAME := Palette.TRUNK.lerp(Palette.FIRE_CHAR, 0.25) ## a townhouse's oak frame: dark, old, not black
static var STREET_EARTH := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.3).darkened(0.12) ## a town street: trodden, damp earth
static var STREET_COBBLE := Palette.BARE_EARTH.lerp(Palette.ROCK, 0.6).darkened(0.08) ## the market place: earth and worn cobbles
static var BELL := Palette.IRON.lerp(Palette.MOSS, 0.4).darkened(0.1) ## the fallen bell: old bronze gone dull green-brown
static var QUARRY_STONE := STONE.lerp(Palette.LINEN, 0.22) ## the quarry's worked face: paler than field stone, the kingdom's walls


## Every part of one ruin in world space (RuinParts.parts), in the colours drawn here. Shared:
## read it, never change it.
static func parts(r: Dictionary) -> Array:
	_sync()
	return RuinParts.parts(r)


## One bridge's parts (RuinParts.bridge_parts), in the colours drawn here.
static func bridge_parts(b: Dictionary) -> Array:
	_sync()
	return RuinParts.bridge_parts(b)


## Hands RuinParts the colours the kit is drawn in (once: it lays its parts out in grey until then).
static func _sync() -> void:
	if RuinParts.coloured:
		return
	RuinParts.use_colours({
			"STONE": STONE, "STONE_DARK": STONE_DARK, "STONE_SOOT": STONE_SOOT, "CHAR": CHAR,
			"CHAR_BROWN": CHAR_BROWN, "OLD_PLANK": OLD_PLANK, "OLD_TIMBER": OLD_TIMBER,
			"THATCH_ROT": THATCH_ROT, "THATCH_BURNT": THATCH_BURNT, "CRATE": CRATE, "CHEST": CHEST,
			"IRON": IRON, "SACK": SACK, "CLOAK": CLOAK, "BOOT": BOOT, "ROPE": ROPE, "CLAY": CLAY,
			"WAX": WAX, "MOSS": MOSS, "HUT_LOGS": HUT_LOGS, "SHAKES": SHAKES, "FRESH_CUT": FRESH_CUT,
			"LIME": LIME, "DRESSED": DRESSED, "PLASTER": PLASTER, "SOOT_PLASTER": SOOT_PLASTER,
			"FRAME": FRAME, "STREET_EARTH": STREET_EARTH, "STREET_COBBLE": STREET_COBBLE, "BELL": BELL,
			"QUARRY_STONE": QUARRY_STONE}, {
			"BARE_EARTH": Palette.BARE_EARTH, "BEDROLL": Palette.BEDROLL, "BONE": Palette.BONE,
			"CLOTH": Palette.CLOTH, "COAT": Palette.COAT, "DRIFTWOOD": Palette.DRIFTWOOD,
			"DRY_GRASS": Palette.DRY_GRASS, "FIBRE": Palette.FIBRE, "FIRE_ASH": Palette.FIRE_ASH,
			"FIRE_CHAR": Palette.FIRE_CHAR, "FIRE_LOG": Palette.FIRE_LOG, "FIRE_STONE": Palette.FIRE_STONE,
			"FIRE_STONE_SOOT": Palette.FIRE_STONE_SOOT, "GRASS": Palette.GRASS,
			"HIDE_FLESH": Palette.HIDE_FLESH, "HIDE_FUR": Palette.HIDE_FUR, "HULL_WOOD": Palette.HULL_WOOD,
			"IRON": Palette.IRON, "IRON_RUST": Palette.IRON_RUST, "LAKEBED": Palette.LAKEBED,
			"LEATHER": Palette.LEATHER, "LEATHER_DARK": Palette.LEATHER_DARK, "LINEN": Palette.LINEN,
			"MAP_HEATH": Palette.MAP_HEATH, "MARSH": Palette.MARSH, "MOSS": Palette.MOSS,
			"MUD": Palette.MUD, "OLD_ASH_BARK": Palette.OLD_ASH_BARK, "PALM_FROND": Palette.PALM_FROND,
			"PEAT": Palette.PEAT, "REED": Palette.REED, "REED_DRY": Palette.REED_DRY,
			"RICH_STONE": Palette.RICH_STONE, "ROCK": Palette.ROCK, "ROPE": Palette.ROPE,
			"SAILCLOTH": Palette.SAILCLOTH, "SCRUB_DRY": Palette.SCRUB_DRY,
			"SCRUB_LEAF": Palette.SCRUB_LEAF, "SOOT": Palette.SOOT, "TRUNK": Palette.TRUNK,
			"WATER": Palette.WATER, "WOOL": Palette.WOOL, "WORKED_WOOD": Palette.WORKED_WOOD})


## Pieces of the kit the world's other dressing and the tests build with (RuinParts).
static func _along(d: Vector3) -> Basis:
	_sync()
	return RuinParts._along(d)


static func _roll_parts(r: Dictionary) -> Array:
	_sync()
	return RuinParts._roll_parts(r)


static func _wellhead(out: Array, r: Dictionary, piece: Dictionary) -> void:
	_sync()
	RuinParts._wellhead(out, r, piece)


## {"<layer>" or "<layer>Far": Array of [Transform3D, Color]}, only the ones with parts.
static func layout(r: Dictionary) -> Dictionary:
	var layers := {}
	for part in parts(r):
		if part.has("spin"):
			continue # drawn on its own turning node (spin_layout)
		var key: String = part.layer + ("Far" if part.far else "")
		if not layers.has(key):
			layers[key] = []
		layers[key].append([part.xform, part.color])
	return layers


## A ruin's turning parts (a windmill's sails), grouped by what they turn about: Array of
## {pivot, axis, seed, layers}, with each layer's [xform, color] relative to the pivot.
static func spin_layout(r: Dictionary) -> Array:
	var groups := {}
	for part in parts(r):
		if not part.has("spin"):
			continue
		var sp: Dictionary = part.spin
		var k := str(sp.pivot)
		if not groups.has(k):
			groups[k] = {"pivot": sp.pivot, "axis": sp.axis, "seed": int(sp.seed), "layers": {}}
		var key: String = part.layer + ("Far" if part.far else "")
		var layers: Dictionary = groups[k].layers
		if not layers.has(key):
			layers[key] = []
		var xf: Transform3D = part.xform
		layers[key].append([Transform3D(xf.basis, xf.origin - (sp.pivot as Vector3)), part.color])
	return groups.values()


## The "Ruins" node the client adds to the world: every set piece on the map (none on Ashgrove),
## and from generator v4 the bridges where roads cross rivers ("Bridges").
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = NODE_NAME
	for r in Ruins.all():
		var n := build_ruin(r)
		if n != null:
			root.add_child(n)
	# One node per bridge, like a ruin: visibility ranges count from each one's own bounds.
	var bridges := WorldGen.bridges()
	if not bridges.is_empty():
		var node := Node3D.new()
		node.name = "Bridges"
		var meshes := _meshes()
		for i in bridges.size():
			var layers := {}
			for part in bridge_parts(bridges[i]):
				if not layers.has(part.layer):
					layers[part.layer] = []
				layers[part.layer].append([part.xform, part.color])
			var one := Node3D.new()
			one.name = "Bridge%d" % i
			for key in layers:
				var mmi := _multimesh(key, meshes[key], layers[key])
				mmi.visibility_range_end = FAR_RANGE
				mmi.visibility_range_end_margin = 20.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				one.add_child(mmi)
			node.add_child(one)
		root.add_child(node)
	return root


## One ruin's node ("Ruin<id>"), or null for a kind without a set piece.
static func build_ruin(r: Dictionary) -> Node3D:
	if not RuinLayout.has_plan(str(r.kind)):
		return null
	var root := Node3D.new()
	root.name = "Ruin%d" % int(r.id)
	root.set_meta("kind", str(r.kind))
	var meshes := _meshes()
	var lay := layout(r)
	for key in lay:
		var layer: String = key.trim_suffix("Far")
		var mmi := _multimesh(key, meshes[layer], lay[key])
		mmi.visibility_range_end = FAR_RANGE if key.ends_with("Far") else NEAR_RANGE
		mmi.visibility_range_end_margin = 20.0
		# No fade: with FADE_SELF a layer vanished whenever the camera stood inside its bounds
		# (walk into a village and only its shadows stayed), so a ruin just pops at its range.
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		root.add_child(mmi)
	for group in spin_layout(r):
		var sails := MillSails.new()
		sails.name = "MillSails"
		sails.position = group.pivot
		sails.axis = (group.axis as Vector3).normalized()
		sails.phase = float(int(group.seed) % 997) * 0.37
		for key in group.layers:
			var layer: String = key.trim_suffix("Far")
			var mmi := _multimesh(key, meshes[layer], group.layers[key])
			mmi.visibility_range_end = FAR_RANGE if key.ends_with("Far") else NEAR_RANGE
			mmi.visibility_range_end_margin = 20.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			sails.add_child(mmi)
		root.add_child(sails)
	return root


# --- parts ------------------------------------------------------------------------------

static func _meshes() -> Dictionary:
	var box := BoxMesh.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	# Baked like the rest of the world: darker toward each part's foot (art bible section 2).
	return {"RuinStone": Emberlight.bake(box, 0.35, 1.4), "RuinWood": Emberlight.bake(box, 0.25),
		"RuinThatch": Emberlight.bake(box, 0.3), "RuinRound": Emberlight.bake(cyl, 0.25)}


static func _multimesh(node_name: String, mesh: Mesh, instances: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = instances.size()
	for i in instances.size():
		mm.set_instance_transform(i, instances[i][0])
		mm.set_instance_color(i, (instances[i][1] as Color).srgb_to_linear())
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = Emberlight.material("solid")
	return mmi


# --- the old battlefield (v4) ------------------------------------------------------------
