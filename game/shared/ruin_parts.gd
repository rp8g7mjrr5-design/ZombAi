class_name RuinParts
## The ruin kit's parts as plain data: every wall, timber, roof and crate of every ruin set
## piece and bridge, in world space (moved here from RuinKit, which still draws them). Pure and
## deterministic, so the server makes the ruins' walls solid (MoveSolids) from the very parts
## the client draws: what you see is what stops you, on both sides, and they can't drift apart.
##
## Built from `RuinLayout.plan()` alone, so every island lays its set pieces out differently
## and gameplay's loot spots sit exactly on the crate, chest, sack and body drawn here.
##
## A part is {name, layer, xform, color, far} (and `spin` for a windmill's sails). Box layers use
## a unit cube; "RuinRound" a unit cylinder standing on its axis, both centred on the origin.
##
## Colours: the parts carry the colours RuinKit draws them in (`use_colours`, from the
## palette). The server never draws, so there every colour is a plain grey; geometry never
## depends on a colour, so both sides lay out the very same walls. A piece that needs another
## palette colour adds it to `Pal` here and to RuinKit._sync's list.
##
## A new set piece goes here, like every other: MoveSolids.ruin_part_box decides from its parts
## alone which of them stand in the way, so its walls stop you with no more work.

const FLAT_PARTS := ["street", "bridge_deck", "boardwalk_plank", "marsh_pool", "forge_floor", "trough_water", "ash_ring", "pit_dark", "pit_lime", "threshing_floor", "well_flag", "sawpit_floor", "shaft_dark", "tar_floor", "ice_floor", "pit_liquor", "bank_floor", "pan_floor", "clay_floor", "trodden_earth", "ford_path", "stair_tread"] ## parts that lie flat on the ground: no camera solid (WorldSolids), nothing to stop a body (MoveSolids)
const STAIR_STEP := 0.46 ## metres between a mound stair's treads, along the ground plan
const STAIR_FIRST := 0.6 ## metres from its foot to its first tread
const STAIR_THICK := 0.34 ## metres: its logs and earth, mostly sunk
const DRAWN_CELL := 4.0 ## metres: TerrainMesh.CELL, the drawn ground's grid
const STAIR_PROUD := 0.08 ## metres: a tread's top over the ground it is laid on
const STAIR_EARTH := 0.02 ## metres: the trodden earth's top over it
const STAIR_WALK := 1.05 ## metres either side of its middle that you walk on the stair: the narrowest tread's half, about
const STAIR_POSTS := 2.05 ## metres between its hand rope's posts
const STAIR_FROM := 0.09 ## radians: gentler than this the way is only trodden earth
const CHIMNEY_HEIGHT := 7.2 ## metres above the ground: the tallest thing on a farmstead
const HUT_CHIMNEY_HEIGHT := 4.6 ## metres: the woodcutter's chimney, the hut's far landmark
const CHAPEL_WALL_HEIGHT := 4.2 ## metres: the chapel's nave walls where they still stand full
const HUT_LOG := 0.26 ## metres: the hut's wall logs (diameter); a course is a little less, they sit notched
const RAG_TWIG_UP := Vector2(0.35, 0.6) ## how much a rag tree's twigs climb as they reach out (0 flat, 1 straight up)
const JETTY_LIFT := 0.35 ## metres: the jetty's deck over the ground where it starts on the shore
const JETTY_FREEBOARD := 0.5 ## metres: its deck over the water past the shore
const FORD_STEP := 0.85 ## metres between a ford's stepping stones, a comfortable stride
const FORD_FREEBOARD := 0.22 ## metres a stepping stone's top stands over the water
const FORD_PATH_FAR := 5.0 ## metres of worn path up the far bank past the last stone
const KILN_RADIUS := 1.9 ## metres: the lime kiln's outer radius at its foot; each course steps in a little
const POT_KILN_RADIUS := 1.35 ## metres: a potter's kiln at its foot; the dome draws in above
const WEIR_ARM := 4.2 ## metres: how far each arm of a fish weir runs along the bank, either side of its point
const WEIR_REACH := 3.4 ## metres: how far the weir's point stands out past the water's edge
const KILN_COURSE := 0.55 ## metres: one course of the kiln's dry stone
const SHRINE_PILLAR_BASE := 0.65 ## metres: where the shrine's pillar stands on its plinth (it leans from here)
static var AWNING_FADE := 0.45 ## how far a stall's dyed awning has faded toward undyed wool

const GREY := Color(0.5, 0.5, 0.5) ## every colour on the server, which never draws

## The kit's own colours, as RuinKit draws them (use_colours); a plain grey until then.
static var STONE := GREY
static var STONE_DARK := GREY
static var STONE_SOOT := GREY
static var CHAR := GREY
static var CHAR_BROWN := GREY
static var OLD_PLANK := GREY
static var OLD_TIMBER := GREY
static var THATCH_ROT := GREY
static var THATCH_BURNT := GREY
static var CRATE := GREY
static var CHEST := GREY
static var IRON := GREY
static var SACK := GREY
static var CLOAK := GREY
static var BOOT := GREY
static var ROPE := GREY
static var CLAY := GREY
static var WAX := GREY
static var MOSS := GREY
static var HUT_LOGS := GREY
static var SHAKES := GREY
static var FRESH_CUT := GREY
static var LIME := GREY
static var DRESSED := GREY
static var PLASTER := GREY
static var SOOT_PLASTER := GREY
static var FRAME := GREY
static var STREET_EARTH := GREY
static var STREET_COBBLE := GREY
static var BELL := GREY
static var QUARRY_STONE := GREY
static var coloured := false ## true once RuinKit has handed over the real colours


## The palette colours the parts read (RuinKit hands over palette.gd's): grey until then.
class Pal:
	static var BARE_EARTH := GREY
	static var BEDROLL := GREY
	static var BONE := GREY
	static var CLOTH: Array = [GREY]
	static var COAT := GREY
	static var DRIFTWOOD := GREY
	static var DRY_GRASS := GREY
	static var FIBRE := GREY
	static var FIRE_ASH := GREY
	static var FIRE_CHAR := GREY
	static var FIRE_LOG := GREY
	static var FIRE_STONE := GREY
	static var FIRE_STONE_SOOT := GREY
	static var GRASS := GREY
	static var HIDE_FLESH := GREY
	static var HIDE_FUR := GREY
	static var HULL_WOOD := GREY
	static var IRON := GREY
	static var IRON_RUST := GREY
	static var LAKEBED := GREY
	static var LEATHER := GREY
	static var LEATHER_DARK := GREY
	static var LINEN := GREY
	static var MAP_HEATH := GREY
	static var MARSH := GREY
	static var MOSS := GREY
	static var MUD := GREY
	static var OLD_ASH_BARK := GREY
	static var PALM_FROND := GREY
	static var PEAT := GREY
	static var REED := GREY
	static var REED_DRY := GREY
	static var RICH_STONE := GREY
	static var ROCK := GREY
	static var ROPE := GREY
	static var SAILCLOTH := GREY
	static var SCRUB_DRY := GREY
	static var SCRUB_LEAF := GREY
	static var SOOT := GREY
	static var TRUNK := GREY
	static var WATER := GREY
	static var WOOL := GREY
	static var WORKED_WOOD := GREY


## Every part of one ruin in world space: Array of {name, layer, xform, color, far}.
static var _parts := {} ## [ruin, WorldGen.config()] -> parts(), so a ruin is laid out once a landing
static var _parts_for := {} ## the WorldGen.config() _parts was filled for


## The client's colours (RuinKit): `colours` by the names above, `palette` by Pal's names.
## Forgets the kept parts, so the next ask lays them out again in these colours.
static func use_colours(colours: Dictionary, palette: Dictionary) -> void:
	STONE = colours.STONE
	STONE_DARK = colours.STONE_DARK
	STONE_SOOT = colours.STONE_SOOT
	CHAR = colours.CHAR
	CHAR_BROWN = colours.CHAR_BROWN
	OLD_PLANK = colours.OLD_PLANK
	OLD_TIMBER = colours.OLD_TIMBER
	THATCH_ROT = colours.THATCH_ROT
	THATCH_BURNT = colours.THATCH_BURNT
	CRATE = colours.CRATE
	CHEST = colours.CHEST
	IRON = colours.IRON
	SACK = colours.SACK
	CLOAK = colours.CLOAK
	BOOT = colours.BOOT
	ROPE = colours.ROPE
	CLAY = colours.CLAY
	WAX = colours.WAX
	MOSS = colours.MOSS
	HUT_LOGS = colours.HUT_LOGS
	SHAKES = colours.SHAKES
	FRESH_CUT = colours.FRESH_CUT
	LIME = colours.LIME
	DRESSED = colours.DRESSED
	PLASTER = colours.PLASTER
	SOOT_PLASTER = colours.SOOT_PLASTER
	FRAME = colours.FRAME
	STREET_EARTH = colours.STREET_EARTH
	STREET_COBBLE = colours.STREET_COBBLE
	BELL = colours.BELL
	QUARRY_STONE = colours.QUARRY_STONE
	Pal.BARE_EARTH = palette.BARE_EARTH
	Pal.BEDROLL = palette.BEDROLL
	Pal.BONE = palette.BONE
	Pal.CLOTH = palette.CLOTH
	Pal.COAT = palette.COAT
	Pal.DRIFTWOOD = palette.DRIFTWOOD
	Pal.DRY_GRASS = palette.DRY_GRASS
	Pal.FIBRE = palette.FIBRE
	Pal.FIRE_ASH = palette.FIRE_ASH
	Pal.FIRE_CHAR = palette.FIRE_CHAR
	Pal.FIRE_LOG = palette.FIRE_LOG
	Pal.FIRE_STONE = palette.FIRE_STONE
	Pal.FIRE_STONE_SOOT = palette.FIRE_STONE_SOOT
	Pal.GRASS = palette.GRASS
	Pal.HIDE_FLESH = palette.HIDE_FLESH
	Pal.HIDE_FUR = palette.HIDE_FUR
	Pal.HULL_WOOD = palette.HULL_WOOD
	Pal.IRON = palette.IRON
	Pal.IRON_RUST = palette.IRON_RUST
	Pal.LAKEBED = palette.LAKEBED
	Pal.LEATHER = palette.LEATHER
	Pal.LEATHER_DARK = palette.LEATHER_DARK
	Pal.LINEN = palette.LINEN
	Pal.MAP_HEATH = palette.MAP_HEATH
	Pal.MARSH = palette.MARSH
	Pal.MOSS = palette.MOSS
	Pal.MUD = palette.MUD
	Pal.OLD_ASH_BARK = palette.OLD_ASH_BARK
	Pal.PALM_FROND = palette.PALM_FROND
	Pal.PEAT = palette.PEAT
	Pal.REED = palette.REED
	Pal.REED_DRY = palette.REED_DRY
	Pal.RICH_STONE = palette.RICH_STONE
	Pal.ROCK = palette.ROCK
	Pal.ROPE = palette.ROPE
	Pal.SAILCLOTH = palette.SAILCLOTH
	Pal.SCRUB_DRY = palette.SCRUB_DRY
	Pal.SCRUB_LEAF = palette.SCRUB_LEAF
	Pal.SOOT = palette.SOOT
	Pal.TRUNK = palette.TRUNK
	Pal.WATER = palette.WATER
	Pal.WOOL = palette.WOOL
	Pal.WORKED_WOOD = palette.WORKED_WOOD
	coloured = true
	_parts = {}
	_parts_for = {}


## A ruin's parts. The client asks for them four times a landing (layout, spin_layout,
## WorldSolids and MoveSolids) and the server once (MoveSolids), and they cost about a second
## over a whole island, so each ruin's list is kept until the world changes. Shared: read it,
## never change it.
static func parts(r: Dictionary) -> Array:
	var cfg := WorldGen.config()
	if cfg != _parts_for:
		_parts = {}
		_parts_for = cfg
	var key := [r, cfg]
	if not _parts.has(key):
		_parts[key] = _roll_parts(r)
	return _parts[key]


static func _roll_parts(r: Dictionary) -> Array:
	var out: Array = []
	var p := RuinLayout.plan(r)
	for piece in p.pieces:
		match str(piece.piece):
			"house": _house(out, r, piece)
			"barn": _barn(out, r, piece)
			"well": _well(out, r, piece)
			"jetty": _jetty(out, r, piece)
			"cart": _cart(out, r, piece)
			"fence": _fence(out, r, piece)
			"rubble": _rubble(out, r, piece)
			"shrine": _shrine(out, r, piece)
			"bench": _bench(out, r, piece)
			"hut": _hut(out, r, piece)
			"block": _block(out, r, piece)
			"logpile": _logpile(out, r, piece)
			"stumps": _stumps(out, r, piece)
			"cottage": _cottage(out, r, piece)
			"chapel": _chapel(out, r, piece)
			"townhouse": _townhouse(out, r, piece)
			"hall": _hall(out, r, piece)
			"stall": _stall(out, r, piece)
			"barricade": _barricade(out, r, piece)
			"plot": _plot(out, r, piece)
			"street": _street(out, r, piece)
			"watchtower": _watchtower(out, r, piece)
			"fold": _fold(out, r, piece)
			"wheel": _wheel(out, r, piece)
			"millstones": _millstones(out, r, piece)
			"trestle": _trestle(out, r, piece)
			"boat": _boat(out, r, piece)
			"rack": _rack(out, r, piece)
			"tent": _tent(out, r, piece)
			"firering": _firering(out, r, piece)
			"tollgate": _tollgate(out, r, piece)
			"adit": _adit(out, r, piece)
			"rails": _rails(out, r, piece)
			"orecart": _orecart(out, r, piece)
			"curtain": _curtain(out, r, piece)
			"cloister": _cloister(out, r, piece)
			"graves": _graves(out, r, piece)
			"boardwalk": _boardwalk(out, r, piece)
			"marsh_pools": _marsh_pools(out, r, piece)
			"bedroll": _bedroll(out, r, piece)
			"spade": _spade(out, r, piece)
			"cairn": _cairn(out, r, piece)
			"barrow_mound": _barrow_mound(out, r, piece)
			"blind": _blind(out, r, piece)
			"quarry_face": _quarry_face(out, r, piece)
			"palisade": _palisade(out, r, piece)
			"mound_stair": _mound_stair(out, r, piece)
			"spear_rack": _spear_rack(out, r, piece)
			"treadwheel": _treadwheel(out, r, piece)
			"block_stack": _block_stack(out, r, piece)
			"stone_sledge": _stone_sledge(out, r, piece)
			"windmill": _windmill(out, r, piece)
			"beacon": _beacon(out, r, piece)
			"fruit_tree": _fruit_tree(out, r, piece)
			"orchard_ladder": _orchard_ladder(out, r, piece)
			"brazier": _brazier(out, r, piece)
			"fallen_sail": _fallen_sail(out, r, piece)
			"clamp": _clamp(out, r, piece)
			"shield_line": _shield_line(out, r, piece)
			"trebuchet": _trebuchet(out, r, piece)
			"war_banner": _war_banner(out, r, piece)
			"war_graves": _war_graves(out, r, piece)
			"dovecote": _dovecote(out, r, piece)
			"gallows": _gallows(out, r, piece)
			"gibbet": _gibbet(out, r, piece)
			"cordon": _cordon(out, r, piece)
			"warning_post": _warning_post(out, r, piece)
			"door_boards": _door_boards(out, r, piece)
			"wellhead": _wellhead(out, r, piece)
			"rag_tree": _rag_tree(out, r, piece)
			"haystack": _haystack(out, r, piece)
			"stook_row": _stook_row(out, r, piece)
			"hay_load": _hay_load(out, r, piece)
			"scythe": _scythe(out, r, piece)
			"bell_pit": _bell_pit(out, r, piece)
			"lookout_tree": _lookout_tree(out, r, piece)
			"tar_pit": _tar_pit(out, r, piece)
			"tar_barrels": _tar_barrels(out, r, piece)
			"weir": _weir(out, r, piece)
			"trap_pile": _trap_pile(out, r, piece)
			"ice_mound": _ice_mound(out, r, piece)
			"straw_bales": _straw_bales(out, r, piece)
			"contraband": _contraband(out, r, piece)
			"lantern_post": _lantern_post(out, r, piece)
			"clay_pit": _clay_pit(out, r, piece)
			"pottery_kiln": _pottery_kiln(out, r, piece)
			"ware_board": _ware_board(out, r, piece)
			"potters_wheel": _potters_wheel(out, r, piece)
			"waster_heap": _waster_heap(out, r, piece)
			"lime_kiln": _lime_kiln(out, r, piece)
			"ford_stones": _ford_stones(out, r, piece)
			"saw_pit": _saw_pit(out, r, piece)
			"plank_stack": _plank_stack(out, r, piece)
			"salt_pan": _salt_pan(out, r, piece)
			"salt_heap": _salt_heap(out, r, piece)
			"trodden_earth": _trodden_earth(out, r, piece)
			"peat_bank": _peat_bank(out, r, piece)
			"turf_stack": _turf_stack(out, r, piece)
			"tan_pit": _tan_pit(out, r, piece)
			"hide_frame": _hide_frame(out, r, piece)
			"skep_bench": _skep_bench(out, r, piece)
			"great_barn": _great_barn(out, r, piece)
			"wreck_hull": _wreck_hull(out, r, piece)
			"wreck_mast": _wreck_mast(out, r, piece)
			"stone_ring": _stone_ring(out, r, piece)
			"altar_stone": _altar_stone(out, r, piece)
			"pyre": _pyre(out, r, piece)
			"lime_pit": _lime_pit(out, r, piece)
			"forge": _forge(out, r, piece)
	for l in p.loot:
		_loot(out, r, l)
	return out


## One stone bridge (WorldGen.bridges(): {a, b, ha, hb}) as parts in world space, like parts():
## a cobbled deck on the risen ground, low parapets with a few stones gone, side walls down into
## the river with dark arches where the water runs under, and rough stones piled at its feet.
static func bridge_parts(b: Dictionary) -> Array:
	var out: Array = []
	var a: Vector2 = b.a
	var e: Vector2 = b.b
	var length := a.distance_to(e)
	var dir := (e - a) / length
	var side := Vector2(-dir.y, dir.x)
	var yaw := Basis(Vector3.UP, -dir.angle())
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(a.x * 10.0), int(a.y * 10.0)))
	var half := IslandGen.BRIDGE_HALF
	var water := WorldGen.KINGDOM_WATER
	var n := maxi(2, int(ceil(length / 2.0)))
	var seg := length / float(n)
	var put := func(nm: String, layer: String, at: Vector2, y: float, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		out.append({"name": nm, "layer": layer, "color": c, "far": true,
			"xform": Transform3D(yaw * tilt * Basis.from_scale(sz), Vector3(at.x, y, at.y))})
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var m := a + dir * (seg * (float(i) + 0.5))
		var deck := Terrain.height(m.x, m.y)
		put.call("bridge_deck", "RuinStone", m, deck - 0.12, Vector3(seg + 0.04, 0.3, half * 2.0), STREET_COBBLE.darkened(rng.randf_range(0.0, 0.08)))
		var over_water := t > 0.18 and t < 0.82
		for sgn in [-1.0, 1.0]:
			var edge: Vector2 = m + side * sgn * (half - 0.2)
			if rng.randf() > 0.12:
				put.call("bridge_parapet", "RuinStone", edge, deck + 0.4, Vector3(seg + 0.04, 0.8, 0.36), DRESSED.darkened(rng.randf_range(0.02, 0.12)))
			var bed := WorldGen.RIVER_BED - 0.2
			var wall: Vector2 = m + side * sgn * (half - 0.15)
			put.call("bridge_wall", "RuinStone", wall, (bed + deck) * 0.5, Vector3(seg + 0.04, deck - bed, 0.5), DRESSED.lerp(MOSS, 0.15).darkened(rng.randf_range(0.04, 0.14)))
			if over_water and i % 3 == 1:
				var face: Vector2 = m + side * sgn * (half + 0.12)
				var top := deck - 0.75
				if top > water + 0.2:
					put.call("bridge_arch", "RuinStone", face, (water - 0.3 + top) * 0.5, Vector3(seg * 1.4, top - water + 0.3, 0.06), STONE_SOOT)
			if over_water:
				for k in rng.randi_range(1, 2):
					var st: Vector2 = m + dir * rng.randf_range(-seg * 0.5, seg * 0.5) + side * sgn * (half + rng.randf_range(0.5, 1.8))
					var sz := rng.randf_range(0.6, 1.1)
					put.call("rubble", "RuinStone", st, water + sz * 0.1, Vector3(sz, sz * 0.6, sz * 0.8), STONE.lerp(MOSS, 0.2).darkened(rng.randf_range(0.0, 0.15)),
						Basis(Vector3.UP, rng.randf() * TAU))
	return out


## Adds one part. `origin` and `rot` are the piece's pad point and yaw (before the site's rot);
## `local` is in the piece's frame, its y in metres above the ground under the part's centre.
static func _put(out: Array, r: Dictionary, origin: Vector2, rot: float, part_name: String, layer: String,
		local: Vector3, size: Vector3, color: Color, tilt: Basis = Basis.IDENTITY, far: bool = false) -> void:
	var pad := origin + Vector2(local.x, local.z).rotated(-rot)
	var g := RuinLayout.to_world(r, pad)
	var turn := Basis(Vector3.UP, float(r.rot) + rot)
	out.append({"name": part_name, "layer": layer, "color": color, "far": far,
		"xform": Transform3D(turn * tilt * Basis.from_scale(size), Vector3(g.x, g.y + local.y, g.z))})


static func _rng(piece: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(piece.get("seed", 0))
	return rng


## The burned farmhouse: low broken stone walls with a door gap, one gable end still standing
## with its chimney, charred posts at the other end, fallen roof beams and burned thatch inside,
## and the hearth under the chimney.
static func _house(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var ce: float = piece.chimney_end
	var t := 0.55 # wall thickness
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)

	# Long walls (front +z with a door gap, back -z), broken into blocks of varied height.
	for sz_side in [-1.0, 1.0]:
		var x := -hx + t
		while x < hx - t - 0.1:
			var w := minf(rng.randf_range(0.9, 1.5), hx - t - x)
			var cx := x + w * 0.5
			x += w
			var door: bool = sz_side > 0.0 and absf(cx + ce * 0.8) < 0.7
			if door or rng.randf() < 0.12:
				continue # the doorway, and a few blocks fallen out
			# Walls stand taller toward the chimney end, where the fire burned least.
			var toward := clampf(0.5 + 0.5 * ce * cx / hx, 0.0, 1.0)
			var h := rng.randf_range(0.5, 1.2) + toward * rng.randf_range(0.6, 1.6)
			put.call("wall", "RuinStone", Vector3(cx, h * 0.5 - 0.05, sz_side * (hz - t * 0.5)), Vector3(w - 0.04, h, t),
				STONE.darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)))
			if h > 1.2: # a darker footing course, so the base reads damp and old
				put.call("footing", "RuinStone", Vector3(cx, 0.25, sz_side * (hz - t * 0.5)), Vector3(w, 0.5, t + 0.06), STONE_DARK)
	# The cold end wall: low and broken.
	var z := -hz
	while z < hz - 0.1:
		var w := minf(rng.randf_range(1.0, 1.6), hz - z)
		var cz := z + w * 0.5
		z += w
		if rng.randf() < 0.2:
			continue
		var h := rng.randf_range(0.4, 1.1)
		put.call("wall", "RuinStone", Vector3(-ce * (hx - t * 0.5), h * 0.5 - 0.05, cz), Vector3(t, h, w - 0.04), STONE.darkened(rng.randf_range(0.04, 0.14)))
	# The gable end that still stands: a full-height wall, then a stepped, broken gable.
	var gx := ce * (hx - t * 0.5)
	var wall_h := 3.0
	put.call("gable_wall", "RuinStone", Vector3(gx, wall_h * 0.5 - 0.05, 0.0), Vector3(t, wall_h, size.y), STONE, Basis.IDENTITY, true)
	var steps := 4
	for i in steps:
		var frac := 1.0 - float(i + 1) / float(steps + 1)
		var sw := size.y * frac
		if i == steps - 1 or rng.randf() < 0.15:
			sw *= rng.randf_range(0.5, 0.8) # the top courses are broken off
		var off := rng.randf_range(-0.3, 0.3) * (1.0 - frac)
		put.call("gable_step", "RuinStone", Vector3(gx, wall_h + 0.42 * i + 0.2, off), Vector3(t, 0.42, sw),
			STONE.darkened(0.03 * i), Basis.IDENTITY, true)
	# The chimney stack on the outside of the gable: wide at the foot, sooted at the top.
	var cx_out := ce * (hx + 0.35)
	put.call("chimney_base", "RuinStone", Vector3(cx_out, 1.3, 0.0), Vector3(1.0, 2.6, 1.5), STONE_DARK, Basis.IDENTITY, true)
	put.call("chimney", "RuinStone", Vector3(cx_out, 2.6 + (CHIMNEY_HEIGHT - 3.4) * 0.5, 0.0), Vector3(0.78, CHIMNEY_HEIGHT - 3.4, 1.0),
		STONE, Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), true)
	put.call("chimney_top", "RuinStone", Vector3(cx_out, CHIMNEY_HEIGHT - 0.4, 0.0), Vector3(0.86, 0.8, 1.08), STONE_SOOT, Basis.IDENTITY, true)
	# The hearth inside, under the chimney: a sooted stone floor and a lintel.
	var hearth_x := ce * (hx - t - 0.45)
	put.call("hearth", "RuinStone", Vector3(hearth_x, 0.06, 0.0), Vector3(0.9, 0.12, 1.6), STONE_SOOT)
	put.call("lintel", "RuinWood", Vector3(ce * (hx - t - 0.05), 1.25, 0.0), Vector3(0.22, 0.22, 1.5), CHAR)
	# Charred corner posts at the burned end, one leaning.
	for sz_side in [-1.0, 1.0]:
		var h := rng.randf_range(1.2, 2.8)
		var lean := Basis(Vector3.FORWARD, rng.randf_range(-0.3, 0.3)) if rng.randf() < 0.5 else Basis.IDENTITY
		put.call("post", "RuinWood", Vector3(-ce * (hx - 0.3), h * 0.5, sz_side * (hz - 0.3)), Vector3(0.24, h, 0.24), CHAR, lean)
	# Roof beams fallen into the house: long charred timbers, one end on the floor, one on a wall.
	for i in rng.randi_range(2, 3):
		var bx := rng.randf_range(-hx * 0.6, hx * 0.6)
		var length := size.y * rng.randf_range(0.8, 1.15)
		var tilt := Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(0.12, 0.3))
		put.call("beam", "RuinWood", Vector3(bx, 0.45, rng.randf_range(-0.4, 0.4)), Vector3(0.22, 0.2, length),
			CHAR if i % 2 == 0 else CHAR_BROWN, tilt)
	# The thatch came down burning: dark slumped heaps on the floor and against the walls.
	for i in rng.randi_range(3, 4):
		var tx := rng.randf_range(-hx * 0.7, hx * 0.5) * -ce
		var tz := rng.randf_range(-hz * 0.5, hz * 0.5)
		var w := rng.randf_range(1.6, 2.6)
		var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.35))
		put.call("thatch", "RuinThatch", Vector3(tx, 0.18, tz), Vector3(w, 0.28, w * rng.randf_range(0.6, 0.9)),
			THATCH_BURNT.lightened(rng.randf_range(0.0, 0.08)), tilt)


## The barn: an old timber frame, part still standing with its roof on, the rest fallen in.
static func _barn(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var standing: int = piece.standing # bays (of 2) still standing
	var post_h := 3.0
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var xs := [-hx, 0.0, hx]
	# Posts on both long sides; the ones past the standing bays are broken stumps.
	for i in xs.size():
		for sz_side in [-1.0, 1.0]:
			var up := i <= standing
			var h := post_h if up else rng.randf_range(0.6, 1.4)
			put.call("barn_post", "RuinWood", Vector3(xs[i], h * 0.5, sz_side * hz), Vector3(0.26, h, 0.26),
				OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1)), Basis.IDENTITY, up)
	# Wall plates and tie beams over the standing bays.
	var stand_x0: float = xs[0]
	var stand_x1: float = xs[standing]
	var stand_w := stand_x1 - stand_x0
	var stand_c := (stand_x0 + stand_x1) * 0.5
	for sz_side in [-1.0, 1.0]:
		put.call("plate", "RuinWood", Vector3(stand_c, post_h + 0.1, sz_side * hz), Vector3(stand_w + 0.3, 0.22, 0.24), OLD_TIMBER, Basis.IDENTITY, true)
	for i in standing + 1:
		put.call("tie", "RuinWood", Vector3(xs[i], post_h + 0.1, 0.0), Vector3(0.22, 0.2, size.y), OLD_TIMBER.darkened(0.05))
	# The roof over the standing bays: two thatched slopes meeting at a ridge.
	var pitch := 0.62
	var slope := hz / cos(pitch) + 0.4
	for sz_side in [-1.0, 1.0]:
		var tilt := Basis(Vector3.RIGHT, sz_side * pitch) # slopes down to the eaves
		put.call("roof", "RuinThatch", Vector3(stand_c, post_h + 0.25 + hz * tan(pitch) * 0.5, sz_side * hz * 0.5),
			Vector3(stand_w + 0.6, 0.3, slope), THATCH_ROT.darkened(rng.randf_range(0.0, 0.06)), tilt, true)
	put.call("ridge", "RuinWood", Vector3(stand_c, post_h + 0.3 + hz * tan(pitch), 0.0), Vector3(stand_w + 0.7, 0.2, 0.2), OLD_TIMBER.darkened(0.1), Basis.IDENTITY, true)
	# Planks on the back wall of the standing part, a few missing.
	var px := stand_x0 + 0.15
	while px < stand_x1 - 0.1:
		if rng.randf() > 0.2:
			var h := post_h * rng.randf_range(0.75, 1.0)
			put.call("plank", "RuinWood", Vector3(px + 0.15, h * 0.5, -hz - 0.05), Vector3(0.28, h, 0.06), OLD_PLANK.darkened(rng.randf_range(0.0, 0.12)))
		px += 0.3
	# The fallen part: a roof slope slumped to the ground and loose rafters.
	if standing < 2:
		var fx: float = (xs[standing] + xs[2]) * 0.5
		var fw: float = xs[2] - xs[standing]
		put.call("fallen_roof", "RuinThatch", Vector3(fx + 0.3, 0.75, rng.randf_range(-0.5, 0.5)), Vector3(fw + 0.4, 0.3, size.y * 0.8),
			THATCH_ROT.darkened(0.08), Basis(Vector3.FORWARD, rng.randf_range(0.2, 0.32)) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)))
		for i in 3:
			put.call("rafter", "RuinWood", Vector3(fx + rng.randf_range(-1.0, 1.0), 0.2, rng.randf_range(-hz, hz)), Vector3(0.14, 0.12, 3.0),
				OLD_TIMBER.darkened(0.08), Basis(Vector3.UP, rng.randf_range(-0.8, 0.8)) * Basis(Vector3.RIGHT, rng.randf_range(0.0, 0.2)))


## The well: a ring of stone, two posts and a cross beam, a rope and a bucket left on the edge.
static func _well(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var ring := 9
	for i in ring:
		var a := TAU * float(i) / float(ring)
		var h := 0.78 if rng.randf() > 0.15 else 0.45
		put.call("well_stone", "RuinStone", Vector3(cos(a) * 0.85, h * 0.5, sin(a) * 0.85), Vector3(0.62, h, 0.34),
			STONE.darkened(rng.randf_range(0.0, 0.14)), Basis(Vector3.UP, -a + PI * 0.5))
	put.call("well_dark", "RuinStone", Vector3(0.0, 0.02, 0.0), Vector3(1.2, 0.04, 1.2), STONE_SOOT.darkened(0.2))
	for sx in [-1.0, 1.0]:
		put.call("well_post", "RuinWood", Vector3(sx * 1.0, 1.05, 0.0), Vector3(0.16, 2.1, 0.16), OLD_TIMBER)
	put.call("well_beam", "RuinWood", Vector3(0.0, 2.05, 0.0), Vector3(2.3, 0.14, 0.14), OLD_TIMBER.darkened(0.08))
	put.call("rope", "RuinWood", Vector3(0.2, 1.55, 0.0), Vector3(0.03, 1.0, 0.03), ROPE)
	put.call("bucket", "RuinRound", Vector3(1.05, 0.17, 0.55), Vector3(0.34, 0.34, 0.34), OLD_PLANK.darkened(0.1),
		Basis(Vector3.FORWARD, 1.4))
	put.call("bucket_hoop", "RuinRound", Vector3(1.05, 0.17, 0.55), Vector3(0.36, 0.05, 0.36), IRON, Basis(Vector3.FORWARD, 1.4))


## A fisher's jetty from its foot on the shore along +z, out over the water: grey planks laid
## crosswise on two stringers, a pair of posts every few metres down into the water or the
## ground. The deck stays just over the ground on land and just over the water past the shore,
## whatever the bank does (heights from the world, since it reaches past the pad). A few planks
## gone near the end.
static func _jetty(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.get("length", 20.0)
	var water := WorldGen.water_level()
	var deck_at := func(z: float) -> float: # the deck's height above the ground under z
		var g := RuinLayout.to_world(r, o + Vector2(0.0, z).rotated(-rot)).y
		return maxf(g + JETTY_LIFT, water + JETTY_FREEBOARD) - g
	var step := 0.47
	var z := 0.3
	while z < length:
		var lift: float = deck_at.call(z)
		var gone := z > length * 0.7 and rng.randf() < 0.18
		if not gone:
			_put(out, r, o, rot, "jetty_plank", "RuinWood", Vector3(rng.randf_range(-0.04, 0.04), lift, z), Vector3(1.8, 0.07, 0.42),
				OLD_PLANK.darkened(rng.randf_range(0.0, 0.14)), Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)))
		z += step
	var p := 0.6
	while p < length:
		var lift: float = deck_at.call(p)
		for sx in [-0.8, 0.8]:
			var h := lift + 0.6 # from just over the deck down to the ground or the lake bed
			_put(out, r, o, rot, "jetty_post", "RuinWood", Vector3(sx, lift + 0.3 - h * 0.5, p), Vector3(0.16, h, 0.16), OLD_TIMBER.darkened(0.05))
		for sx in [-0.55, 0.55]:
			_put(out, r, o, rot, "jetty_stringer", "RuinWood", Vector3(sx, lift - 0.08, p + 1.6), Vector3(0.12, 0.12, 3.3), OLD_TIMBER)
		p += 3.2


## The cart wreck: a tilted bed missing a wheel, the wheel lying beside it, the shafts down.
static func _cart(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var roll := Basis(Vector3.BACK, 0.22) # down on the side that lost its wheel
	put.call("cart_bed", "RuinWood", Vector3(0.0, 0.55, 0.0), Vector3(1.3, 0.1, 2.3), OLD_PLANK.darkened(0.05), roll)
	for sx in [-1.0, 1.0]:
		put.call("cart_side", "RuinWood", Vector3(sx * 0.62, 0.72 + sx * 0.14, 0.0), Vector3(0.06, 0.35, 2.3), OLD_TIMBER, roll)
	put.call("cart_back", "RuinWood", Vector3(0.0, 0.72, -1.12), Vector3(1.2, 0.35, 0.06), OLD_TIMBER.darkened(0.06), roll)
	# The wheel that held: upright on the high side.
	var wheel := Basis(Vector3.FORWARD, PI * 0.5)
	put.call("wheel", "RuinRound", Vector3(0.75, 0.55, 0.1), Vector3(1.1, 0.08, 1.1), OLD_TIMBER.darkened(0.12), wheel)
	put.call("hub", "RuinRound", Vector3(0.8, 0.55, 0.1), Vector3(0.22, 0.14, 0.22), IRON, wheel)
	# The one that broke off, flat in the grass.
	put.call("wheel", "RuinRound", Vector3(-1.5, 0.04, rng.randf_range(-0.6, 0.6)), Vector3(1.1, 0.08, 1.1), OLD_TIMBER.darkened(0.16))
	for sx in [-1.0, 1.0]:
		put.call("shaft", "RuinWood", Vector3(sx * 0.4, 0.15, 2.0), Vector3(0.09, 0.09, 2.0), OLD_TIMBER,
			Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, sx * 0.08))


## The fence run: posts with two rails between standing neighbours, a few leaning or gone.
static func _fence(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var posts: Array = piece.posts
	var put := func(n: String, layer: String, at: Vector2, yaw: float, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, at, yaw, n, layer, local, sz, c, tilt)
	for i in posts.size():
		var p: Dictionary = posts[i]
		if not p.standing:
			continue
		put.call("fence_post", "RuinWood", p.pos, 0.0, Vector3(0.0, 0.6, 0.0), Vector3(0.14, 1.2, 0.14),
			OLD_TIMBER.darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.FORWARD, p.lean))
		if i + 1 < posts.size() and posts[i + 1].standing:
			var a: Vector2 = p.pos
			var b: Vector2 = posts[i + 1].pos
			var mid := (a + b) * 0.5
			var d := b - a
			var yaw := atan2(d.x, d.y) # the rail's local z runs from a to b (see RuinLayout.to_world)
			for h in [0.45, 0.95]:
				if rng.randf() < 0.12:
					continue
				put.call("fence_rail", "RuinWood", mid, yaw, Vector3(0.0, h, 0.0), Vector3(0.07, 0.1, d.length() + 0.1), OLD_PLANK)
		elif i + 1 < posts.size():
			# The rail that came down with the missing post.
			put.call("fence_rail", "RuinWood", (p.pos as Vector2) + Vector2(0.3, 0.3), rng.randf() * TAU, Vector3(0.0, 0.05, 0.0),
				Vector3(0.07, 0.1, 2.2), OLD_PLANK.darkened(0.08))


## The wayside shrine: a two-step stone plinth, a pillar, a niche under a little gabled stone
## roof (about 3.6 m, the shrine's landmark, drawn far), offering pots and burned-out candles on
## the step. The pillar leans by `lean` from its foot; a `roof_fallen` shrine's roof lies in the
## grass beside it.
static func _shrine(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var lean: float = piece.get("lean", 0.0)
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	# A leaning part: rotated about the pillar's foot, so the pillar, niche and roof lean as one.
	var leaning := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		var up := local.y - SHRINE_PILLAR_BASE
		var moved := Vector3(local.x + sin(lean) * up, SHRINE_PILLAR_BASE + cos(lean) * up, local.z)
		_put(out, r, o, rot, n, layer, moved, sz, c, Basis(Vector3.BACK, -lean) * tilt, far)
	put.call("shrine_step", "RuinStone", Vector3(0.0, 0.17, 0.0), Vector3(1.6, 0.34, 1.6), STONE_DARK)
	put.call("shrine_moss", "RuinStone", Vector3(rng.randf_range(-0.3, 0.3), 0.345, 0.62), Vector3(0.7, 0.02, 0.3), MOSS)
	put.call("shrine_step", "RuinStone", Vector3(0.0, 0.49, 0.0), Vector3(1.15, 0.3, 1.15), STONE.darkened(0.05))
	leaning.call("shrine_pillar", "RuinStone", Vector3(0.0, 1.74, 0.0), Vector3(0.42, 2.2, 0.42), STONE, Basis.IDENTITY, true)
	leaning.call("shrine_niche", "RuinStone", Vector3(0.0, 3.17, 0.0), Vector3(0.72, 0.66, 0.56), STONE.lightened(0.03), Basis.IDENTITY, true)
	leaning.call("shrine_recess", "RuinStone", Vector3(0.0, 3.15, 0.27), Vector3(0.44, 0.42, 0.04), STONE_SOOT)
	var roof_far := not bool(piece.get("roof_fallen", false))
	for sx in [-1.0, 1.0]:
		if roof_far:
			leaning.call("shrine_roof", "RuinStone", Vector3(sx * 0.21, 3.62, 0.0), Vector3(0.52, 0.08, 0.82), STONE_DARK,
				Basis(Vector3.BACK, -sx * 0.62), true)
		else:
			# Slid off and broken in the grass at the shrine's side.
			put.call("shrine_roof", "RuinStone", Vector3(sx * 0.35 + 1.25, 0.05, rng.randf_range(-0.4, 0.4)), Vector3(0.52, 0.08, 0.82),
				STONE_DARK.darkened(0.05), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)))
	# Offerings on the upper step: clay pots (one knocked over) and candle stubs, cold.
	for i in 3:
		var at := Vector3((float(i) - 1.0) * 0.38 + rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(0.38, 0.47))
		if i == 2:
			put.call("offering_pot", "RuinRound", at + Vector3(0.0, 0.72, 0.0), Vector3(0.16, 0.2, 0.16), CLAY.darkened(0.08), Basis(Vector3.FORWARD, PI * 0.5))
		else:
			put.call("offering_pot", "RuinRound", at + Vector3(0.0, 0.75, 0.0), Vector3(0.16, 0.2, 0.16), CLAY.darkened(rng.randf_range(0.0, 0.1)))
	for i in rng.randi_range(2, 4):
		var h := rng.randf_range(0.04, 0.1)
		var x := rng.randf_range(0.2, 0.5) * (-1.0 if i % 2 == 0 else 1.0)
		put.call("candle", "RuinRound", Vector3(x, 0.64 + h * 0.5, rng.randf_range(0.24, 0.3)), Vector3(0.05, h, 0.05), WAX)


## The kneeling bench in front of the shrine: a plank on two blocks, sometimes knocked over.
static func _bench(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var wood := OLD_PLANK.darkened(rng.randf_range(0.0, 0.1))
	if bool(piece.get("toppled", false)):
		put.call("bench_seat", "RuinWood", Vector3(0.0, 0.17, 0.05), Vector3(1.4, 0.07, 0.32), wood, Basis(Vector3.RIGHT, 1.45))
		for sx in [-1.0, 1.0]:
			put.call("bench_leg", "RuinWood", Vector3(sx * 0.55, 0.07, -0.18), Vector3(0.12, 0.28, 0.3), OLD_TIMBER, Basis(Vector3.RIGHT, PI * 0.5))
	else:
		put.call("bench_seat", "RuinWood", Vector3(0.0, 0.31, 0.0), Vector3(1.4, 0.07, 0.32), wood)
		for sx in [-1.0, 1.0]:
			put.call("bench_leg", "RuinWood", Vector3(sx * 0.55, 0.14, 0.0), Vector3(0.12, 0.28, 0.3), OLD_TIMBER)


## The woodcutter's log hut: walls of notched logs (the side walls half a course up, so the
## corners interlock and stick out), a door gap in the front with its door lying in the grass,
## log gables, a split-shake roof and a stone chimney on one gable end, the tallest thing in
## the clearing (drawn far, with the roof). A `caved` hut has lost the back of its roof: that
## slope lies slumped inside and the ridge has dropped at one end.
static func _hut(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var door_x: float = piece.door_x
	var cend: float = piece.chimney_end
	var caved := bool(piece.get("caved", false))
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var along_x := Basis(Vector3.FORWARD, PI * 0.5) # a cylinder lying along the hut's length
	var along_z := Basis(Vector3.RIGHT, PI * 0.5) # ... and across it
	var course := HUT_LOG * 0.92
	var courses := 8
	var top := course * float(courses) + 0.05 # the wall plate height, about 2 m
	for i in courses:
		var y := course * (float(i) + 0.5)
		var c := HUT_LOGS.darkened(rng.randf_range(0.0, 0.1) + (0.08 if i == 0 else 0.0)) # damp bottom course
		# Back wall, whole.
		put.call("hut_log", "RuinRound", Vector3(0.0, y, -hz), Vector3(HUT_LOG, size.x + 0.5, HUT_LOG), c, along_x)
		# Front wall: split by the door below the lintel course.
		if i < courses - 1:
			var l0 := -hx - 0.25
			var l1 := door_x - 0.45
			var r0 := door_x + 0.45
			var r1 := hx + 0.25
			put.call("hut_log", "RuinRound", Vector3((l0 + l1) * 0.5, y, hz), Vector3(HUT_LOG, l1 - l0, HUT_LOG), c, along_x)
			put.call("hut_log", "RuinRound", Vector3((r0 + r1) * 0.5, y, hz), Vector3(HUT_LOG, r1 - r0, HUT_LOG), c, along_x)
		else:
			put.call("hut_log", "RuinRound", Vector3(0.0, y, hz), Vector3(HUT_LOG, size.x + 0.5, HUT_LOG), c.darkened(0.04), along_x)
		# Side walls, half a course up so the corners interlock.
		for sx in [-1.0, 1.0]:
			put.call("hut_log", "RuinRound", Vector3(sx * hx, y + course * 0.5, 0.0), Vector3(HUT_LOG, size.y + 0.5, HUT_LOG),
				HUT_LOGS.darkened(rng.randf_range(0.0, 0.1)), along_z)
	# Door posts either side of the gap.
	for dx in [-0.47, 0.47]:
		put.call("door_post", "RuinWood", Vector3(door_x + dx, top * 0.45, hz + 0.02), Vector3(0.1, top * 0.9, 0.18), OLD_TIMBER)
	# The door, off its hinges and face down in the grass by the step.
	put.call("hut_door", "RuinWood", Vector3(door_x + rng.randf_range(0.6, 1.0), 0.04, hz + rng.randf_range(0.8, 1.1)),
		Vector3(0.85, 1.7, 0.06), OLD_PLANK.darkened(0.06), Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5))
	# Log gables at both ends, shortening toward the ridge.
	var pitch := 0.62
	var rise := hz * tan(pitch)
	var gable_courses := int(rise / course)
	for sx in [-1.0, 1.0]:
		for j in gable_courses:
			var y := top + course * (float(j) + 0.5)
			var w := size.y * (1.0 - (float(j) + 0.8) / float(gable_courses + 1))
			put.call("gable_log", "RuinRound", Vector3(sx * hx, y, 0.0), Vector3(HUT_LOG * 0.9, w, HUT_LOG * 0.9),
				HUT_LOGS.darkened(rng.randf_range(0.02, 0.12)), along_z)
	# The roof: two shake slopes on the eaves, a ridge pole. A caved hut keeps only the front one up.
	var slope := hz / cos(pitch) + 0.45
	var ridge_y := top + rise + 0.12
	for sz_side in [1.0, -1.0]:
		var c := SHAKES.darkened(rng.randf_range(0.0, 0.06))
		if caved and sz_side < 0.0:
			put.call("roof_fallen", "RuinWood", Vector3(rng.randf_range(-0.3, 0.3), top * 0.45, -hz * 0.35), Vector3(size.x * 0.85, 0.1, slope * 0.95),
				c.darkened(0.06), Basis(Vector3.RIGHT, -1.05) * Basis(Vector3.FORWARD, rng.randf_range(-0.15, 0.15)))
			continue
		put.call("roof", "RuinWood", Vector3(0.0, top + rise * 0.5 + 0.1, sz_side * hz * 0.5),
			Vector3(size.x + 0.8, 0.1, slope), c, Basis(Vector3.RIGHT, sz_side * pitch), true)
	if caved:
		# Snapped at one end: the ridge pole sags into the hut.
		put.call("ridge", "RuinRound", Vector3(0.0, ridge_y - 0.45, -0.1), Vector3(0.18, size.x + 0.4, 0.18), OLD_TIMBER.darkened(0.1),
			Basis(Vector3.BACK, 0.26) * along_x)
	else:
		put.call("ridge", "RuinRound", Vector3(0.0, ridge_y, 0.0), Vector3(0.18, size.x + 0.9, 0.18), OLD_TIMBER.darkened(0.1), along_x, true)
	# The stone chimney outside one gable end: rubble stone, sooty at the top.
	var cx := cend * (hx + 0.45)
	var cz := rng.randf_range(-0.3, 0.3)
	# A broad firebox to the eaves, then a narrower stack: the shape a real one has.
	var stack_h := HUT_CHIMNEY_HEIGHT - 0.3 - 2.0
	put.call("hut_chimney_base", "RuinStone", Vector3(cx, 1.0, cz), Vector3(0.8, 2.0, 1.05), STONE_DARK.lightened(0.04), Basis.IDENTITY, true)
	put.call("hut_chimney", "RuinStone", Vector3(cx - cend * 0.08, 2.0 + stack_h * 0.5, cz), Vector3(0.58, stack_h, 0.72), STONE.darkened(0.1), Basis.IDENTITY, true)
	put.call("hut_chimney_top", "RuinStone", Vector3(cx - cend * 0.08, HUT_CHIMNEY_HEIGHT - 0.15, cz), Vector3(0.66, 0.3, 0.8), STONE_SOOT, Basis.IDENTITY, true)
	put.call("hut_hearth", "RuinStone", Vector3(cx - cend * 0.55, 0.05, cz), Vector3(0.3, 0.1, 1.1), STONE_DARK)
	# Inside: a plank cot along the chimney wall.
	put.call("cot", "RuinWood", Vector3(cend * (hx - 0.7), 0.35, hz * 0.2), Vector3(0.7, 0.1, size.y * 0.45), OLD_PLANK.darkened(0.12))


## A village cottage: rubble-stone walls (limewashed in patches) with a door gap in the front
## (+z) and stepped stone gables. `roof` is "whole" (a thatched roof on a ridge pole, its door
## hanging open, a table and stool inside: drawn far with its gables, the village's roofline
## seen from a distance), "half" (the front slope still up, the back one fallen in, the back
## wall broken down) or "gone" (walls broken to different heights, a few stones missing,
## rotten thatch and fallen rafters on the floor, the door in the grass). Not burned: the
## village was left, not fired.
static func _cottage(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var roof: String = piece.roof
	var door_x: float = piece.door_x
	var t := 0.5 # wall thickness
	var wall_h := 2.4
	var whole := roof == "whole"
	var keeps_gables := roof != "gone"
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wall_colour := func() -> Color:
		return (LIME if rng.randf() < 0.45 else STONE).darkened(rng.randf_range(0.0, 0.1))
	# One run of wall from a to b along x (z fixed) or along z (x fixed), in blocks.
	var run := func(a: float, b: float, fixed: float, along_x: bool, lo: float, hi: float, gone: float) -> void:
		var at := a
		while at < b - 0.1:
			var w := minf(rng.randf_range(0.9, 1.5), b - at)
			var c := at + w * 0.5
			at += w
			if rng.randf() < gone:
				continue
			var h := rng.randf_range(lo, hi)
			var local := Vector3(c, h * 0.5 - 0.05, fixed) if along_x else Vector3(fixed, h * 0.5 - 0.05, c)
			var sz := Vector3(w - 0.03, h, t) if along_x else Vector3(t, h, w - 0.03)
			put.call("cottage_wall", "RuinStone", local, sz, wall_colour.call(), Basis.IDENTITY, whole)
	var x0 := -hx + t
	var x1 := hx - t
	# Front wall either side of the door, a timber lintel over it on houses that still stand.
	var front_lo := wall_h if roof != "gone" else 0.6
	var front_hi := wall_h if roof != "gone" else 2.0
	var front_gone := 0.0 if roof != "gone" else 0.12
	run.call(x0, door_x - 0.55, hz - t * 0.5, true, front_lo, front_hi, front_gone)
	run.call(door_x + 0.55, x1, hz - t * 0.5, true, front_lo, front_hi, front_gone)
	if roof != "gone":
		put.call("lintel", "RuinWood", Vector3(door_x, 2.1, hz - t * 0.5), Vector3(1.4, 0.2, t + 0.04), OLD_TIMBER)
		put.call("cottage_wall", "RuinStone", Vector3(door_x, 2.3, hz - t * 0.5), Vector3(1.1, 0.2, t), wall_colour.call(), Basis.IDENTITY, whole)
	# Back wall: whole on the roofed house, broken where the back slope came down.
	match roof:
		"whole": run.call(x0, x1, -hz + t * 0.5, true, wall_h, wall_h, 0.0)
		"half": run.call(x0, x1, -hz + t * 0.5, true, 1.2, 2.2, 0.1)
		_: run.call(x0, x1, -hz + t * 0.5, true, 0.5, 1.8, 0.15)
	# End walls, full depth, with stepped gables on the houses that keep them.
	var pitch := 0.62
	var rise := hz * tan(pitch)
	for sx in [-1.0, 1.0]:
		var gx: float = sx * (hx - t * 0.5)
		if keeps_gables:
			put.call("cottage_end", "RuinStone", Vector3(gx, wall_h * 0.5 - 0.05, 0.0), Vector3(t, wall_h, size.y), wall_colour.call(), Basis.IDENTITY, true)
			# Each step as wide as the roof is at its top, so none pokes through the thatch.
			for i in 4:
				var frac := 1.0 - (float(i) + 1.0) / 4.0
				put.call("cottage_gable", "RuinStone", Vector3(gx, wall_h + rise / 4.0 * (float(i) + 0.5), 0.0),
					Vector3(t, rise / 4.0, size.y * frac + 0.35), STONE.darkened(0.03 * float(i)), Basis.IDENTITY, true)
		else:
			run.call(-hz, hz, gx, false, 0.6, 2.2, 0.15)
	# The roof.
	var slope := hz / cos(pitch) + 0.45
	var ridge_y := wall_h + rise + 0.15
	if roof == "whole" or roof == "half":
		for sz_side in [1.0, -1.0]:
			if roof == "half" and sz_side < 0.0:
				# The back slope slumped inside, its low edge on the floor.
				put.call("cottage_roof_fallen", "RuinThatch", Vector3(rng.randf_range(-0.3, 0.3), 1.0, -hz * 0.3),
					Vector3(size.x * 0.85, 0.3, slope * 0.9), THATCH_ROT.darkened(0.08),
					Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)))
				continue
			put.call("cottage_roof", "RuinThatch", Vector3(0.0, wall_h + 0.15 + rise * 0.5, sz_side * hz * 0.5),
				Vector3(size.x + 0.7, 0.3, slope), THATCH_ROT.darkened(rng.randf_range(0.0, 0.06)), Basis(Vector3.RIGHT, sz_side * pitch), true)
		if whole:
			put.call("cottage_ridge", "RuinWood", Vector3(0.0, ridge_y, 0.0), Vector3(size.x + 0.8, 0.2, 0.2), OLD_TIMBER.darkened(0.1), Basis.IDENTITY, true)
		else:
			put.call("cottage_ridge", "RuinWood", Vector3(0.0, ridge_y - 0.35, -0.15), Vector3(size.x + 0.4, 0.18, 0.18), OLD_TIMBER.darkened(0.1),
				Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)))
	else:
		# Roof gone: rotten thatch heaps and a couple of rafters on the floor.
		for i in rng.randi_range(2, 3):
			var w := rng.randf_range(1.4, 2.2)
			put.call("cottage_thatch", "RuinThatch", Vector3(rng.randf_range(-hx * 0.6, hx * 0.6), 0.15, rng.randf_range(-hz * 0.4, hz * 0.2)),
				Vector3(w, 0.26, w * rng.randf_range(0.6, 0.9)), THATCH_ROT.darkened(rng.randf_range(0.04, 0.12)),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.25)))
		for i in 2:
			put.call("rafter", "RuinWood", Vector3(rng.randf_range(-hx * 0.5, hx * 0.5), 0.35, rng.randf_range(-0.6, 0.6)),
				Vector3(0.14, 0.12, size.y * 0.8), OLD_TIMBER.darkened(0.08),
				Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.25)))
	# The door: hanging open on the house that stands, face down in the grass on the rest.
	if whole:
		var swing := rng.randf_range(0.9, 1.3)
		var hinge := Vector3(door_x - 0.5, 1.0, hz - t)
		put.call("cottage_door", "RuinWood", hinge + Vector3(cos(swing) * 0.45, 0.0, -sin(swing) * 0.45), Vector3(0.9, 1.9, 0.06),
			OLD_PLANK.darkened(0.05), Basis(Vector3.UP, swing))
		# A table and a stool inside, at the end away from the chest.
		var ts: float = piece.get("table_side", 1.0)
		var tx := ts * (hx - t - 0.75)
		put.call("table_top", "RuinWood", Vector3(tx, 0.74, 0.0), Vector3(0.8, 0.07, 1.5), OLD_PLANK.darkened(0.08))
		for dz in [-0.55, 0.55]:
			put.call("table_leg", "RuinWood", Vector3(tx, 0.36, dz), Vector3(0.6, 0.72, 0.08), OLD_TIMBER)
		put.call("stool", "RuinRound", Vector3(tx - ts * 0.75, 0.22, rng.randf_range(-0.4, 0.4)), Vector3(0.32, 0.44, 0.32), OLD_PLANK.darkened(0.12),
			Basis(Vector3.FORWARD, PI * 0.5) if rng.randf() < 0.4 else Basis.IDENTITY)
	else:
		put.call("cottage_door", "RuinWood", Vector3(door_x + rng.randf_range(-0.6, 0.6), 0.04, hz + rng.randf_range(0.9, 1.3)),
			Vector3(0.9, 1.9, 0.06), OLD_PLANK.darkened(0.08), Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, PI * 0.5))


## The village chapel, its far landmark: a dressed-stone nave whose roof has fallen in, the
## door in the front gable (+z, to the green) and three tall window gaps a side, two or three
## rafter couples still standing against the sky, the rest of the roof's slates heaped on the
## floor among tipped pews, a stone altar at the far end. Behind the altar the square bell
## tower stands about 12-14 m, twice the gable, with its belfry open on every side, one face broken down at the
## top; its bell lies cracked in the grass below. The tower, the gable and the walls are drawn
## far (900 m): the tower is what you see from across the island.
static func _chapel(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var t := RuinLayout.CHAPEL_WALL
	var wall_h := CHAPEL_WALL_HEIGHT
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var stone := func() -> Color:
		return DRESSED.darkened(rng.randf_range(0.0, 0.12))
	# A block of wall from y0 to y1, centred at (x, z), w long along x or z.
	var block := func(n: String, x: float, z: float, w: float, along_x: bool, y0: float, y1: float) -> void:
		var sz := Vector3(w, y1 - y0, t) if along_x else Vector3(t, y1 - y0, w)
		put.call(n, "RuinStone", Vector3(x, (y0 + y1) * 0.5 - 0.05, z), sz, stone.call(), Basis.IDENTITY, true)

	# Side walls: three bays a side, each a tall window gap between two piers. A bay's top is
	# broken somewhere between 2.6 m and the full height; the lowest lose the stone over the window.
	var bay := (size.y - 2.0 * t) / 3.0
	var win := 0.7
	var sill := 1.3
	var head := 3.3
	for sx in [-1.0, 1.0]:
		var wx: float = sx * (hx - t * 0.5)
		for i in 3:
			var c := -hz + t + bay * (float(i) + 0.5)
			var top := wall_h if rng.randf() < 0.45 else rng.randf_range(2.6, wall_h - 0.2)
			var pier := (bay - win) * 0.5
			for side in [-1.0, 1.0]:
				var ptop := top if rng.randf() > 0.2 else rng.randf_range(2.0, top)
				block.call("chapel_wall", wx, c + side * (win + pier) * 0.5, pier, false, 0.0, ptop)
			block.call("chapel_wall", wx, c, win, false, 0.0, sill)
			if top > head + 0.4:
				block.call("chapel_wall", wx, c, win + 0.1, false, head, top)
	# The front gable with its door gap and a stone lintel, the gable stepped up to the ridge.
	var fz := hz - t * 0.5
	var door := 1.6
	var fw := (size.x - door) * 0.5
	for side in [-1.0, 1.0]:
		block.call("chapel_front", side * (door + fw) * 0.5, fz, fw, true, 0.0, wall_h)
	block.call("chapel_front", 0.0, fz, door + 0.2, true, 2.9, wall_h)
	_chapel_front_dress(out, r, piece, fz, door, wall_h)
	# Eight thin courses so it reads as a gable, not a stepped heap; its top course or two fell.
	var pitch := 0.7
	var rise := hx * tan(pitch)
	var courses := 8 - rng.randi_range(1, 2)
	for i in courses:
		var frac := 1.0 - (float(i) + 1.0) / 8.0
		put.call("chapel_gable", "RuinStone", Vector3(rng.randf_range(-0.05, 0.05), wall_h + rise / 8.0 * (float(i) + 0.5), fz),
			Vector3(size.x * frac + 0.3, rise / 8.0, t), DRESSED.darkened(0.02 * float(i) + rng.randf_range(0.0, 0.04)), Basis.IDENTITY, true)
	# The back wall either side of the tower (whose own face closes the middle), broken lower.
	var tw: float = piece.tower
	var bw := hx - tw * 0.5
	for side in [-1.0, 1.0]:
		block.call("chapel_back", side * (tw * 0.5 + bw * 0.5), -hz + t * 0.5, bw, true, 0.0, rng.randf_range(3.2, wall_h))
	# Rafter couples still standing, the ridge long gone.
	var slope := hx / cos(pitch) + 0.2
	var couples := rng.randi_range(2, 3)
	for i in couples:
		var z := rng.randf_range(-hz + t + 0.6, hz - t - 0.6) if couples == 2 else -hz + t + bay * (float(i) + 0.5)
		for sx in [-1.0, 1.0]:
			put.call("chapel_rafter", "RuinWood", Vector3(sx * hx * 0.5, wall_h + rise * 0.5, z), Vector3(slope, 0.2, 0.2),
				OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.BACK, -sx * pitch), true)
	# Inside: the fallen roof's slates and rafters, pews tipped every way, the altar at the far end.
	for i in rng.randi_range(3, 4):
		var w := rng.randf_range(1.0, 1.8)
		put.call("chapel_slates", "RuinStone", Vector3(rng.randf_range(-hx + 1.2, hx - 1.2), 0.12, rng.randf_range(-hz + 2.0, hz - 2.0)),
			Vector3(w, 0.24, w * rng.randf_range(0.6, 0.9)), STONE_DARK.darkened(rng.randf_range(0.0, 0.1)),
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.2)))
	for i in 2:
		put.call("rafter", "RuinWood", Vector3(rng.randf_range(-hx * 0.4, hx * 0.4), 0.3, rng.randf_range(-hz * 0.5, hz * 0.5)),
			Vector3(0.18, 0.16, size.x * 0.75), OLD_TIMBER.darkened(0.08),
			Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.25)))
	var row := 0.0
	while row < hz * 2.0 - 5.0:
		var pz := hz - t - 1.6 - row
		row += 1.3
		for sx in [-1.0, 1.0]:
			if rng.randf() < 0.3:
				continue # gone for firewood
			var px: float = sx * (hx - t - 0.95)
			if rng.randf() < 0.35:
				put.call("pew", "RuinWood", Vector3(px, 0.2, pz), Vector3(1.6, 0.08, 0.4), OLD_PLANK.darkened(0.1),
					Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5)) # tipped on its back
			else:
				put.call("pew", "RuinWood", Vector3(px, 0.44, pz), Vector3(1.6, 0.07, 0.4), OLD_PLANK.darkened(rng.randf_range(0.0, 0.08)))
				put.call("pew_back", "RuinWood", Vector3(px, 0.7, pz - 0.2), Vector3(1.6, 0.5, 0.06), OLD_PLANK.darkened(0.1))
	put.call("altar", "RuinStone", Vector3(0.0, 0.45, -hz + t + 0.55), Vector3(1.7, 0.9, 0.8), DRESSED.darkened(0.06))
	put.call("altar_top", "RuinStone", Vector3(0.0, 0.95, -hz + t + 0.55), Vector3(1.9, 0.1, 0.95), DRESSED.darkened(0.02))

	# The tower behind the back wall: a square shaft up to the belfry, a pier at each corner of
	# the belfry, one face broken down. Its front face shares the nave's back wall.
	var th: float = piece.tower_h
	var tz := -hz - tw * 0.5 + t
	var belfry := th - 2.6
	var broken: int = piece.broken
	for f in 4:
		var n := Vector2.from_angle(float(f) * PI * 0.5) # the face's outward normal in (x, z)
		var along_x := absf(n.y) > 0.5
		var cx := n.x * (tw - t) * 0.5
		var cz := tz + n.y * (tw - t) * 0.5
		var w := tw if along_x else tw - 2.0 * t
		var shaft_top := belfry if f != broken else belfry - rng.randf_range(0.6, 1.8)
		block.call("tower_wall", cx, cz, w, along_x, 0.0, shaft_top) # face 1 is the nave's back wall
		if f == broken:
			# Its belfry fell: one jagged pier left on one corner.
			var off := (w - 0.9) * 0.5 * (-1.0 if rng.randf() < 0.5 else 1.0)
			block.call("tower_pier", cx + (off if along_x else 0.0), cz + (0.0 if along_x else off), 0.9, along_x, shaft_top, th - rng.randf_range(0.8, 1.6))
			continue
		for side in [-1.0, 1.0]:
			var off2: float = side * (w - 0.9) * 0.5
			block.call("tower_pier", cx + (off2 if along_x else 0.0), cz + (0.0 if along_x else off2), 0.9, along_x, belfry, th - rng.randf_range(0.0, 0.4))
	# The belfry's floor beam, and the bell that fell through it into the grass below.
	put.call("bell_beam", "RuinWood", Vector3(0.0, belfry + 0.3, tz), Vector3(tw - 0.4, 0.24, 0.24), OLD_TIMBER.darkened(0.12), Basis.IDENTITY, true)
	var bs := -1.0 if rng.randf() < 0.5 else 1.0
	var bell_at := Vector3(bs * (tw * 0.5 + 1.4), 0.42, tz - rng.randf_range(0.2, 1.0))
	var lying := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5 - 0.25)
	put.call("bell", "RuinRound", bell_at, Vector3(0.85, 0.8, 0.85), BELL, lying)
	put.call("bell_lip", "RuinRound", bell_at + lying * Vector3(0.0, -0.38, 0.0), Vector3(1.0, 0.1, 1.0), BELL.darkened(0.12), lying)
	# Stones from the broken face at the tower's foot.
	for i in rng.randi_range(3, 5):
		var a := rng.randf_range(PI - 0.3, TAU + 0.3) # behind and beside the tower, never in the nave
		var d := tw * 0.5 + rng.randf_range(0.6, 2.4)
		var sz := rng.randf_range(0.4, 0.75)
		put.call("rubble", "RuinStone", Vector3(cos(a) * d, sz * 0.25, tz + sin(a) * d), Vector3(sz, sz * 0.6, sz * 0.8),
			DRESSED.darkened(rng.randf_range(0.05, 0.18)), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))


## A townhouse on a market street: a stone ground storey with a door to the street, and above
## it a timber-framed upper storey of dark oak and grey plaster, jutting out over the street a
## little (the jetty), under a steep roof of wooden shakes with a stone chimney at one end.
## `roof` "whole": it all stands (a third of the town; drawn far, so the roofline shows from
## across the island). "half": the fire took the roof and gutted the upper storey, leaving
## charred posts, a few plaster panels and a pair of rafters against the sky. "gone": only the
## ground storey's broken walls. Shares the cottage's ground-storey walls and door.
static func _townhouse(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var roof: String = piece.roof
	var door_x: float = piece.door_x
	var t := 0.5
	var g_h := 2.6 # the stone storey
	var u_h := 2.3 # the timber storey
	var jetty := 0.4
	var whole := roof == "whole"
	var gutted := roof == "half"
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wall_colour := func() -> Color:
		return (STONE if rng.randf() < 0.6 else STONE_DARK).darkened(rng.randf_range(0.0, 0.1))
	var run := func(a: float, b: float, fixed: float, along_x: bool, lo: float, hi: float, gone: float) -> void:
		var at := a
		while at < b - 0.1:
			var w := minf(rng.randf_range(0.9, 1.5), b - at)
			var c := at + w * 0.5
			at += w
			if rng.randf() < gone:
				continue
			var h := rng.randf_range(lo, hi)
			var local := Vector3(c, h * 0.5 - 0.05, fixed) if along_x else Vector3(fixed, h * 0.5 - 0.05, c)
			var sz := Vector3(w - 0.03, h, t) if along_x else Vector3(t, h, w - 0.03)
			put.call("townhouse_wall", "RuinStone", local, sz, wall_colour.call(), Basis.IDENTITY, whole)
	var x0 := -hx + t
	var x1 := hx - t
	# The stone storey: whole on the houses that stand, broken lower on the shells.
	var lo := g_h if roof != "gone" else 0.7
	var hi := g_h if roof != "gone" else 2.2
	var gone := 0.0 if roof != "gone" else 0.15
	run.call(x0, door_x - 0.55, hz - t * 0.5, true, lo, hi, gone)
	run.call(door_x + 0.55, x1, hz - t * 0.5, true, lo, hi, gone)
	run.call(x0, x1, -hz + t * 0.5, true, lo, hi, gone)
	for sx in [-1.0, 1.0]:
		if roof == "gone":
			run.call(-hz, hz, sx * (hx - t * 0.5), false, 0.7, 2.2, 0.15)
		else:
			put.call("townhouse_end", "RuinStone", Vector3(sx * (hx - t * 0.5), g_h * 0.5 - 0.05, 0.0), Vector3(t, g_h, size.y), wall_colour.call(), Basis.IDENTITY, whole)
	if roof != "gone":
		put.call("lintel", "RuinWood", Vector3(door_x, 2.1, hz - t * 0.5), Vector3(1.4, 0.2, t + 0.04), FRAME)
		put.call("townhouse_wall", "RuinStone", Vector3(door_x, 2.35, hz - t * 0.5), Vector3(1.1, 0.4, t), wall_colour.call(), Basis.IDENTITY, whole)

	if roof != "gone":
		# The upper storey's floor: a sill beam on every wall and the jetty's joist ends at the front.
		var fz0 := -hz
		var fz1 := hz + jetty
		var mid_z := (fz0 + fz1) * 0.5
		var depth := fz1 - fz0
		var timber := FRAME if whole else CHAR_BROWN
		put.call("sill", "RuinWood", Vector3(0.0, g_h + 0.1, fz1 - 0.1), Vector3(size.x + 0.1, 0.22, 0.24), timber, Basis.IDENTITY, whole)
		put.call("sill", "RuinWood", Vector3(0.0, g_h + 0.1, fz0 + 0.1), Vector3(size.x + 0.1, 0.22, 0.24), timber, Basis.IDENTITY, whole)
		var jx := -hx + 0.3
		while jx < hx - 0.2:
			put.call("joist", "RuinWood", Vector3(jx, g_h - 0.06, hz + jetty * 0.5 - 0.1), Vector3(0.16, 0.16, jetty + 0.3), timber.darkened(0.06))
			jx += 0.7
		if whole:
			put.call("townhouse_floor", "RuinWood", Vector3(0.0, g_h - 0.02, mid_z - 0.1), Vector3(size.x - 0.1, 0.12, depth - 0.3), OLD_PLANK.darkened(0.2))
		else:
			# Half the floor came down: boards slumped into the ground storey.
			put.call("townhouse_floor", "RuinWood", Vector3(rng.randf_range(-0.5, 0.5), 1.1, mid_z - 0.3), Vector3(size.x * 0.6, 0.1, depth * 0.6),
				CHAR_BROWN.darkened(0.1), Basis(Vector3.FORWARD, rng.randf_range(0.35, 0.6) * (-1.0 if rng.randf() < 0.5 else 1.0)))
		# The frame: corner posts, a top plate, studs every bay with grey plaster between.
		var y0 := g_h + 0.21
		var top := y0 + u_h
		var panel_gone := 0.0 if whole else 0.6
		var post_gone := 0.0 if whole else 0.35
		for cx in [-hx + 0.11, hx - 0.11]:
			for cz in [fz0 + 0.11, fz1 - 0.11]:
				var ph := u_h if whole or rng.randf() > post_gone else rng.randf_range(0.6, u_h - 0.4)
				put.call("frame_post", "RuinWood", Vector3(cx, y0 + ph * 0.5, cz), Vector3(0.22, ph, 0.22), timber, Basis.IDENTITY, whole)
		if whole:
			for cz in [fz0 + 0.11, fz1 - 0.11]:
				put.call("frame_plate", "RuinWood", Vector3(0.0, top + 0.08, cz), Vector3(size.x, 0.18, 0.22), timber, Basis.IDENTITY, true)
		# Long walls (front at fz1, back at fz0) in bays; ends in two bays. A window in some front bays.
		var bays := maxi(3, int(round(size.x / 1.2)))
		var bw := (size.x - 0.22) / float(bays)
		for wall in [[fz1 - 0.11, true], [fz0 + 0.11, false]]:
			var z: float = wall[0]
			for i in bays:
				var cx := -hx + 0.11 + bw * (float(i) + 0.5)
				if i > 0 and (whole or rng.randf() > post_gone):
					var sh := u_h if whole else rng.randf_range(0.5, u_h)
					put.call("frame_stud", "RuinWood", Vector3(-hx + 0.11 + bw * float(i), y0 + sh * 0.5, z), Vector3(0.14, sh, 0.16), timber, Basis.IDENTITY, whole)
				if rng.randf() < panel_gone:
					continue
				var plaster := PLASTER.darkened(rng.randf_range(0.0, 0.08)) if whole else SOOT_PLASTER.darkened(rng.randf_range(0.0, 0.1))
				var window: bool = wall[1] and whole and i % 2 == 1 and i < bays - 1
				if window:
					# A window: plaster under the sill and over the head, a shutter hanging open.
					put.call("frame_panel", "RuinStone", Vector3(cx, y0 + 0.45, z), Vector3(bw - 0.14, 0.9, 0.1), plaster, Basis.IDENTITY, true)
					put.call("frame_panel", "RuinStone", Vector3(cx, top - 0.3, z), Vector3(bw - 0.14, 0.6, 0.1), plaster, Basis.IDENTITY, true)
					put.call("frame_rail", "RuinWood", Vector3(cx, y0 + 0.92, z), Vector3(bw, 0.1, 0.18), timber)
					put.call("shutter", "RuinWood", Vector3(cx + bw * 0.5 + 0.05, y0 + 1.35, z + 0.25), Vector3(0.06, 0.8, bw * 0.45), OLD_PLANK.darkened(0.1),
						Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
				else:
					var ph := u_h if whole else rng.randf_range(0.6, u_h * 0.8)
					put.call("frame_panel", "RuinStone", Vector3(cx, y0 + ph * 0.5, z), Vector3(bw - 0.14, ph, 0.1), plaster, Basis.IDENTITY, whole)
					if whole and rng.randf() < 0.5:
						put.call("frame_brace", "RuinWood", Vector3(cx, y0 + u_h * 0.5, z + (0.04 if wall[1] else -0.04)), Vector3(0.12, u_h * 1.1, 0.06), timber,
							Basis(Vector3.BACK, 0.62 * (-1.0 if i % 2 == 0 else 1.0)))
		for sx in [-1.0, 1.0]:
			var x: float = sx * (hx - 0.11)
			for k in 2:
				if rng.randf() < panel_gone:
					continue
				var cz := fz0 + 0.22 + (depth - 0.44) * (float(k) + 0.5) / 2.0
				var ph := u_h if whole else rng.randf_range(0.6, u_h * 0.8)
				put.call("frame_panel", "RuinStone", Vector3(x, y0 + ph * 0.5, cz), Vector3(0.1, ph, (depth - 0.44) * 0.5 - 0.1),
					PLASTER.darkened(rng.randf_range(0.0, 0.08)) if whole else SOOT_PLASTER, Basis.IDENTITY, whole)
		# The roof.
		var pitch := 0.82
		var rise := depth * 0.5 * tan(pitch)
		var slope := depth * 0.5 / cos(pitch) + 0.45
		var chim_x: float = float(piece.get("chimney_end", 1.0)) * (hx - 0.55)
		if whole:
			var shakes := SHAKES.darkened(rng.randf_range(0.0, 0.08))
			for sz_side in [1.0, -1.0]:
				put.call("townhouse_roof", "RuinWood", Vector3(0.0, top + 0.18 + rise * 0.5, mid_z + sz_side * depth * 0.25),
					Vector3(size.x + 0.6, 0.22, slope), shakes, Basis(Vector3.RIGHT, sz_side * pitch), true)
			put.call("townhouse_ridge", "RuinWood", Vector3(0.0, top + 0.2 + rise, mid_z), Vector3(size.x + 0.7, 0.2, 0.24), FRAME.darkened(0.1), Basis.IDENTITY, true)
			# The gable ends in plaster under the eaves, in steps.
			for sx in [-1.0, 1.0]:
				for i in 4:
					var frac := 1.0 - (float(i) + 1.0) / 4.0
					put.call("townhouse_gable", "RuinStone", Vector3(sx * (hx - 0.11), top + 0.1 + rise / 4.0 * (float(i) + 0.5), mid_z),
						Vector3(0.12, rise / 4.0, depth * frac + 0.2), PLASTER.darkened(0.04 + 0.02 * float(i)), Basis.IDENTITY, true)
			put.call("chimney", "RuinStone", Vector3(chim_x, (top + rise + 1.0) * 0.5, mid_z - 0.6), Vector3(0.8, top + rise + 1.0, 0.8),
				STONE_SOOT.lerp(STONE, 0.4), Basis.IDENTITY, true)
			put.call("chimney_cap", "RuinStone", Vector3(chim_x, top + rise + 1.05, mid_z - 0.6), Vector3(0.95, 0.14, 0.95), STONE_SOOT, Basis.IDENTITY, true)
		else:
			# Burned: one or two rafter couples left black against the sky, the chimney standing.
			for i in rng.randi_range(1, 2):
				var x := rng.randf_range(-hx + 0.6, hx - 0.6)
				for sz_side in [1.0, -1.0]:
					if rng.randf() < 0.25:
						continue
					put.call("rafter", "RuinWood", Vector3(x, top + rise * 0.5, mid_z + sz_side * depth * 0.25), Vector3(0.16, 0.16, slope),
						CHAR, Basis(Vector3.RIGHT, sz_side * pitch))
			put.call("chimney", "RuinStone", Vector3(chim_x, (top + rise * 0.6) * 0.5, mid_z - 0.6), Vector3(0.8, top + rise * 0.6, 0.8), STONE_SOOT.lerp(STONE, 0.25))
			for i in rng.randi_range(2, 3):
				var w := rng.randf_range(1.2, 2.0)
				put.call("townhouse_debris", "RuinThatch", Vector3(rng.randf_range(-hx * 0.6, hx * 0.6), 0.15, rng.randf_range(-hz * 0.5, hz * 0.3)),
					Vector3(w, 0.26, w * rng.randf_range(0.6, 0.9)), THATCH_BURNT.darkened(rng.randf_range(0.0, 0.08)),
					Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.2)))
	else:
		for i in 2:
			put.call("rafter", "RuinWood", Vector3(rng.randf_range(-hx * 0.5, hx * 0.5), 0.3, rng.randf_range(-0.6, 0.6)),
				Vector3(0.16, 0.14, size.y * 0.8), CHAR, Basis(Vector3.UP, rng.randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, rng.randf_range(0.1, 0.25)))
	# The door: open on the standing house, in the street on the rest.
	if whole:
		var swing := rng.randf_range(0.9, 1.3)
		var hinge := Vector3(door_x - 0.5, 1.0, hz - t)
		put.call("townhouse_door", "RuinWood", hinge + Vector3(cos(swing) * 0.45, 0.0, -sin(swing) * 0.45), Vector3(0.9, 1.9, 0.06),
			OLD_PLANK.darkened(0.05), Basis(Vector3.UP, swing))
		var ts: float = piece.get("table_side", 1.0)
		var tx := ts * (hx - t - 0.75)
		put.call("table_top", "RuinWood", Vector3(tx, 0.74, 0.0), Vector3(0.8, 0.07, 1.5), OLD_PLANK.darkened(0.08))
		for dz in [-0.55, 0.55]:
			put.call("table_leg", "RuinWood", Vector3(tx, 0.36, dz), Vector3(0.6, 0.72, 0.08), OLD_TIMBER)
	else:
		put.call("townhouse_door", "RuinWood", Vector3(door_x + rng.randf_range(-0.6, 0.6), 0.04, hz + rng.randf_range(0.9, 1.3)),
			Vector3(0.9, 1.9, 0.06), OLD_PLANK.darkened(0.08), Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, PI * 0.5))


## The market hall: an open ground floor on two rows of stone pillars where the market sheltered
## from rain, a timber-framed room over it and a steep shake roof. On half the towns one end
## gave way: its pillars broke and that end of the floor and roof hang down to the ground.
static func _hall(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var fallen: float = piece.fallen_end
	var g_h := 2.8
	var u_h := 2.2
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	# Where the standing part ends along x (the fallen end's last bay is down).
	var cols := 4
	var step := (size.x - 0.6) / float(cols - 1)
	var stand0 := -hx
	var stand1 := hx
	if fallen > 0.0:
		stand1 = hx - step
	elif fallen < 0.0:
		stand0 = -hx + step
	for i in cols:
		var x := -hx + 0.3 + step * float(i)
		var down := (fallen > 0.0 and i == cols - 1) or (fallen < 0.0 and i == 0)
		for z in [-hz + 0.3, hz - 0.3]:
			var h := g_h if not down else rng.randf_range(0.6, 1.3)
			put.call("hall_pillar", "RuinStone", Vector3(x, h * 0.5 - 0.05, z), Vector3(0.5, h, 0.5), DRESSED.darkened(rng.randf_range(0.0, 0.1)), Basis.IDENTITY, true)
			put.call("hall_pillar_base", "RuinStone", Vector3(x, 0.12, z), Vector3(0.7, 0.24, 0.7), STONE_DARK)
	var w := stand1 - stand0
	var cx := (stand0 + stand1) * 0.5
	var y0 := g_h + 0.1
	put.call("hall_floor", "RuinWood", Vector3(cx, g_h, 0.0), Vector3(w, 0.2, size.y), FRAME.darkened(0.08), Basis.IDENTITY, true)
	# The room upstairs: plaster between posts, all round the standing part.
	var bays := maxi(3, int(round(w / 1.3)))
	var bw := w / float(bays)
	for z in [-hz + 0.08, hz - 0.08]:
		for i in bays + 1:
			put.call("frame_stud", "RuinWood", Vector3(stand0 + bw * float(i), y0 + u_h * 0.5, z), Vector3(0.18, u_h, 0.18), FRAME, Basis.IDENTITY, true)
		for i in bays:
			if rng.randf() < 0.12:
				continue # a panel fell out
			put.call("frame_panel", "RuinStone", Vector3(stand0 + bw * (float(i) + 0.5), y0 + u_h * 0.5, z), Vector3(bw - 0.16, u_h, 0.1),
				PLASTER.darkened(rng.randf_range(0.0, 0.08)), Basis.IDENTITY, true)
	for x in [stand0 + 0.08, stand1 - 0.08]:
		put.call("frame_panel", "RuinStone", Vector3(x, y0 + u_h * 0.5, 0.0), Vector3(0.1, u_h, size.y - 0.2), PLASTER.darkened(0.06), Basis.IDENTITY, true)
	var top := y0 + u_h
	for z in [-hz + 0.08, hz - 0.08]:
		put.call("frame_plate", "RuinWood", Vector3(cx, top + 0.08, z), Vector3(w + 0.1, 0.18, 0.22), FRAME, Basis.IDENTITY, true)
	var pitch := 0.8
	var rise := hz * tan(pitch)
	var slope := hz / cos(pitch) + 0.5
	for sz_side in [1.0, -1.0]:
		put.call("hall_roof", "RuinWood", Vector3(cx, top + 0.18 + rise * 0.5, sz_side * hz * 0.5), Vector3(w + 0.6, 0.22, slope),
			SHAKES.darkened(rng.randf_range(0.0, 0.06)), Basis(Vector3.RIGHT, sz_side * pitch), true)
	put.call("hall_ridge", "RuinWood", Vector3(cx, top + 0.2 + rise, 0.0), Vector3(w + 0.7, 0.2, 0.24), FRAME.darkened(0.1), Basis.IDENTITY, true)
	for sx in [-1.0, 1.0]:
		for i in 4:
			var frac := 1.0 - (float(i) + 1.0) / 4.0
			put.call("hall_gable", "RuinStone", Vector3(cx + sx * (w * 0.5 - 0.08), top + 0.1 + rise / 4.0 * (float(i) + 0.5), 0.0),
				Vector3(0.12, rise / 4.0, size.y * frac + 0.2), PLASTER.darkened(0.04 + 0.02 * float(i)), Basis.IDENTITY, true)
	if fallen != 0.0:
		# The fallen bay: its floor and roof slid down to the ground, broken plaster below.
		var fx := fallen * (hx - step * 0.5)
		var lean := Basis(Vector3.BACK, fallen * 0.55)
		put.call("hall_floor", "RuinWood", Vector3(fx, g_h * 0.5, 0.0), Vector3(step + 0.4, 0.2, size.y * 0.9), CHAR_BROWN, lean)
		for sz_side in [1.0, -1.0]:
			put.call("hall_roof", "RuinWood", Vector3(fx + fallen * 0.3, g_h * 0.5 + 0.9, sz_side * hz * 0.45), Vector3(step + 0.4, 0.22, slope * 0.9),
				SHAKES.darkened(0.1), lean * Basis(Vector3.RIGHT, sz_side * pitch * 0.6))
		for i in rng.randi_range(3, 5):
			var sz := rng.randf_range(0.4, 0.8)
			put.call("rubble", "RuinStone", Vector3(fx + fallen * rng.randf_range(0.0, 1.6), sz * 0.25, rng.randf_range(-hz, hz)),
				Vector3(sz, sz * 0.5, sz * 0.8), PLASTER.darkened(rng.randf_range(0.05, 0.15)), Basis(Vector3.UP, rng.randf() * TAU))
	# Under the hall: a trestle and a couple of tipped baskets.
	put.call("table_top", "RuinWood", Vector3(cx + rng.randf_range(-1.0, 1.0), 0.8, rng.randf_range(-0.6, 0.6)), Vector3(2.2, 0.07, 0.8), OLD_PLANK.darkened(0.1),
		Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)))
	for i in 2:
		put.call("basket", "RuinRound", Vector3(cx + rng.randf_range(-w * 0.4, w * 0.4), 0.22, rng.randf_range(-hz + 0.8, hz - 0.8)), Vector3(0.5, 0.4, 0.5),
			ROPE.darkened(0.15), Basis(Vector3.FORWARD, PI * 0.5) if rng.randf() < 0.5 else Basis.IDENTITY)


## A market stall: four posts, a plank counter at the front and a cloth awning, its dye long
## faded toward plain wool, sagging off the back posts; a third of them blew over. Clay pots
## and a basket on the counter.
static func _stall(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var dye: Color = Pal.CLOTH[int(piece.cloth) % Pal.CLOTH.size()]
	var cloth := dye.lerp(Pal.CLOTH[0], AWNING_FADE).darkened(0.05)
	if piece.toppled:
		# Blown over: the frame on its side, the awning in the dirt.
		var fall := Basis(Vector3.RIGHT, -PI * 0.5 + 0.1)
		for x in [-hx + 0.08, hx - 0.08]:
			put.call("stall_post", "RuinWood", Vector3(x, 0.1, -hz - 0.9), Vector3(0.1, 0.1, 2.0), OLD_TIMBER, Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)))
		put.call("stall_counter", "RuinWood", Vector3(0.0, 0.3, 0.2), Vector3(size.x, 0.08, 0.5), OLD_PLANK.darkened(0.06), fall)
		put.call("awning", "RuinThatch", Vector3(rng.randf_range(-0.2, 0.2), 0.05, -hz - 0.6), Vector3(size.x + 0.2, 0.05, 2.0), cloth,
			Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
	else:
		for x in [-hx + 0.08, hx - 0.08]:
			put.call("stall_post", "RuinWood", Vector3(x, 1.05, hz - 0.08), Vector3(0.1, 2.1, 0.1), OLD_TIMBER)
			put.call("stall_post", "RuinWood", Vector3(x, 0.85, -hz + 0.08), Vector3(0.1, 1.7, 0.1), OLD_TIMBER)
		put.call("stall_counter", "RuinWood", Vector3(0.0, 0.9, hz - 0.25), Vector3(size.x, 0.08, 0.5), OLD_PLANK.darkened(0.06))
		put.call("stall_counter", "RuinWood", Vector3(0.0, 0.45, hz - 0.08), Vector3(size.x - 0.2, 0.8, 0.05), OLD_PLANK.darkened(0.14))
		# The awning, from the front posts' tops sagging past the back.
		var drop := 0.5 + rng.randf_range(0.0, 0.35)
		put.call("awning", "RuinThatch", Vector3(0.0, 2.1 - drop * 0.5, 0.0), Vector3(size.x + 0.3, 0.05, size.y + 0.4), cloth,
			Basis(Vector3.RIGHT, -atan2(drop, size.y)) * Basis(Vector3.FORWARD, rng.randf_range(-0.06, 0.06)))
		for i in rng.randi_range(1, 3):
			put.call("pot", "RuinRound", Vector3(rng.randf_range(-hx + 0.3, hx - 0.3), 1.07, hz - 0.25 + rng.randf_range(-0.1, 0.1)), Vector3(0.24, 0.3, 0.24), CLAY.darkened(rng.randf_range(0.0, 0.1)))
	put.call("basket", "RuinRound", Vector3(rng.randf_range(-hx, hx), 0.18, hz + 0.5), Vector3(0.45, 0.36, 0.45), ROPE.darkened(0.12),
		Basis(Vector3.FORWARD, PI * 0.5) if rng.randf() < 0.5 else Basis.IDENTITY)


## The barricade across a street: crates stacked two high, a cart bed on its side, planks, and
## sharpened stakes leaning out of town (+z). It didn't hold.
static func _barricade(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var w: float = piece.width
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	# The cart bed on its side, one end of the line.
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	put.call("barricade_cart", "RuinWood", Vector3(side * (w * 0.5 - 1.2), 0.65, 0.0), Vector3(2.4, 1.3, 0.12), OLD_PLANK.darkened(0.1),
		Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)))
	put.call("barricade_wheel", "RuinRound", Vector3(side * (w * 0.5 - 0.4), 0.55, -0.35), Vector3(1.1, 0.1, 1.1), OLD_TIMBER, Basis(Vector3.RIGHT, PI * 0.5))
	# Crates along the rest, some on top of others, a gap where it was broken through.
	var x := -side * (w * 0.5 - 0.4)
	var broke := rng.randi_range(1, 2)
	var i := 0
	while absf(x) < w * 0.5 and side * x < w * 0.5 - 2.5:
		if i != broke:
			var c := CRATE.darkened(rng.randf_range(0.0, 0.15))
			put.call("barricade_crate", "RuinWood", Vector3(x, 0.36, rng.randf_range(-0.15, 0.15)), Vector3(0.78, 0.72, 0.7), c, Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
			if rng.randf() < 0.5:
				put.call("barricade_crate", "RuinWood", Vector3(x, 1.08, rng.randf_range(-0.1, 0.1)), Vector3(0.74, 0.7, 0.66), c.darkened(0.05), Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)))
		else:
			put.call("barricade_crate", "RuinWood", Vector3(x, 0.3, -rng.randf_range(1.2, 1.8)), Vector3(0.78, 0.6, 0.7), CRATE.darkened(0.12),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.3))
		x += side * 0.85
		i += 1
	# Planks nailed across, and stakes leaning out of town.
	for k in 2:
		put.call("barricade_plank", "RuinWood", Vector3(rng.randf_range(-0.4, 0.4), 0.5 + 0.45 * float(k), 0.42), Vector3(w * 0.7, 0.18, 0.05), OLD_PLANK,
			Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)))
	var sx := -w * 0.5 + 0.3
	while sx < w * 0.5:
		if rng.randf() > 0.2:
			put.call("stake", "RuinWood", Vector3(sx, 0.55, 0.8), Vector3(0.1, 1.5, 0.1), OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1)),
				Basis(Vector3.RIGHT, 0.75 + rng.randf_range(-0.15, 0.15)))
		sx += rng.randf_range(0.5, 0.8)


## A town street or its market place: trodden earth, a hand's breadth proud of the turf, the
## square a little stonier where the cobbles still show.
static func _street(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var size: Vector2 = piece.size
	var c := STREET_COBBLE if piece.get("square", false) else STREET_EARTH
	_put(out, r, piece.pos, piece.rot, "street", "RuinStone", Vector3(0.0, 0.0, 0.0), Vector3(size.x, 0.08, size.y), c)


## The watchtower: a square shaft of field stone, a door at its foot (+z), arrow slits, the
## stubs of its burned timber parapet at the top and one face broken down from the top. Walls
## drawn far: it is a landmark. A ladder lies in the grass.
static func _watchtower(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var w: float = piece.get("size", RuinLayout.TOWER_SIZE)
	var t: float = piece.get("wall", 0.7)
	var h: float = piece.height
	var broken: int = piece.broken
	for f in 4:
		var n := Vector2.from_angle(float(f) * PI * 0.5)
		var along_x := absf(n.y) > 0.5
		var cx := n.x * (w - t) * 0.5
		var cz := n.y * (w - t) * 0.5
		var span := w if along_x else w - 2.0 * t
		var top := h if f != broken else h - rng.randf_range(2.5, 4.0)
		# Built in courses of slightly different stone, so it reads as masonry, not a slab.
		var y := 0.0
		var course := 0
		while y < top - 0.05:
			var ch := minf(rng.randf_range(1.0, 1.6), top - y)
			var gap_door := f == 1 and y < 2.2 # the front face (+z): the door
			var c := STONE.lerp(STONE_DARK, 0.5 - 0.5 * y / h).darkened(rng.randf_range(0.0, 0.08))
			if gap_door:
				var pw := (span - 1.1) * 0.5
				for side in [-1.0, 1.0]:
					var px: float = side * (1.1 + pw) * 0.5
					put.call("tower_wall", "RuinStone", Vector3(px, y + ch * 0.5 - 0.05, cz), Vector3(pw, ch, t), c, Basis.IDENTITY, true)
			else:
				var sz := Vector3(span, ch, t) if along_x else Vector3(t, ch, span)
				put.call("tower_wall", "RuinStone", Vector3(cx, y + ch * 0.5 - 0.05, cz), sz, c, Basis.IDENTITY, true)
			y += ch
			course += 1
		if f == broken:
			# A jagged stub left at one corner of the fallen face.
			var off := (span - 0.9) * 0.5 * (-1.0 if rng.randf() < 0.5 else 1.0)
			var sh := rng.randf_range(1.2, 2.4)
			put.call("tower_wall", "RuinStone", Vector3(cx + (off if along_x else 0.0), top + sh * 0.5, cz + (0.0 if along_x else off)),
				Vector3(0.9, sh, t) if along_x else Vector3(t, sh, 0.9), STONE.darkened(0.06), Basis.IDENTITY, true)
		else:
			# A slit high up, a dark stone set proud, and the parapet's charred post stubs.
			put.call("tower_slit", "RuinStone", Vector3(cx + n.x * 0.04, h * 0.62, cz + n.y * 0.04),
				Vector3(0.18, 0.9, t) if along_x else Vector3(t, 0.9, 0.18), STONE_SOOT)
			for k in [-1.0, 1.0]:
				if rng.randf() < 0.3:
					continue
				var px: float = k * (span * 0.5 - 0.3)
				var ph := rng.randf_range(0.6, 1.3)
				put.call("parapet_post", "RuinWood", Vector3(cx + (px if along_x else n.x * 0.1), h + ph * 0.5, cz + (n.y * 0.1 if along_x else px)),
					Vector3(0.18, ph, 0.18), CHAR, Basis.IDENTITY, true)
	put.call("lintel", "RuinWood", Vector3(0.0, 2.25, (w - t) * 0.5), Vector3(1.5, 0.2, t + 0.04), OLD_TIMBER)
	if not piece.get("ladder", true):
		return # a wall tower or a keep: no ladder lying out from the door
	# The ladder he never pulled up, lying out from the door.
	var lrot := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
	for sx in [-1.0, 1.0]:
		put.call("ladder_rail", "RuinWood", Vector3(sx * 0.25, 0.05, w * 0.5 + 2.4) , Vector3(0.08, 0.08, 3.6), OLD_TIMBER, lrot)
	for k in 7:
		put.call("ladder_rung", "RuinWood", Vector3(0.0, 0.05, w * 0.5 + 0.9 + 0.5 * float(k)), Vector3(0.5, 0.05, 0.06), OLD_TIMBER.darkened(0.06), lrot)


## A shepherd's fold: a ring of dry-stone wall about 1.2 m high, a gap for the gate with its
## hurdle fallen, a stretch of wall tumbled into a heap.
static func _fold(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var c: Vector2 = piece.pos
	var radius: float = piece.radius
	var gate: float = piece.gate
	var n := int(TAU * radius / 1.1)
	var tumbled := gate + PI + rng.randf_range(-1.2, 1.2)
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		if absf(angle_difference(a, gate)) < 0.16:
			continue
		var down := absf(angle_difference(a, tumbled)) < 0.3
		var h := rng.randf_range(0.3, 0.6) if down else rng.randf_range(1.0, 1.3)
		var p := c + Vector2.from_angle(a) * radius
		var yaw := RuinLayout._facing(p, c)
		_put(out, r, p, yaw, "fold_wall", "RuinStone", Vector3(0.0, h * 0.5 - 0.05, 0.0), Vector3(TAU * radius / float(n) + 0.06, h, 0.7),
			STONE.lerp(MOSS, rng.randf_range(0.0, 0.2)).darkened(rng.randf_range(0.0, 0.12)))
		if down:
			_put(out, r, p + Vector2.from_angle(a) * rng.randf_range(0.8, 1.4), rng.randf() * TAU, "rubble", "RuinStone",
				Vector3(0.0, 0.15, 0.0), Vector3(0.6, 0.35, 0.5), STONE.darkened(rng.randf_range(0.0, 0.15)))
	# The gate hurdle, flat in the grass inside the gap.
	var gp := c + Vector2.from_angle(gate) * (radius - 1.3)
	_put(out, r, gp, RuinLayout._facing(gp, c) + rng.randf_range(-0.4, 0.4), "hurdle", "RuinWood", Vector3(0.0, 0.05, 0.0), Vector3(1.8, 0.08, 1.0),
		OLD_PLANK.darkened(0.1))


## The mill wheel: an undershot wheel standing in its race against the mill's water end, its
## two rims and paddles of old wet timber, a few paddles gone, the axle into the wall.
static func _wheel(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var rad: float = piece.radius
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wet := OLD_TIMBER.darkened(0.18)
	var cy := rad - 0.1 # its hub; the bottom rim just touches the bed of the race
	var axis := Basis(Vector3.FORWARD, PI * 0.5) # a cylinder on its side, axle along x
	put.call("axle", "RuinRound", Vector3(-0.3, cy, 0.0), Vector3(0.3, 1.6, 0.3), wet, axis)
	var spokes := 8
	var paddles := 16
	for side in [-0.45, 0.45]:
		for k in spokes:
			var a := TAU * float(k) / float(spokes)
			put.call("wheel_spoke", "RuinWood", Vector3(side, cy + sin(a) * rad * 0.5, cos(a) * rad * 0.5), Vector3(0.1, 0.12, rad),
				wet, Basis(Vector3.RIGHT, -a), true)
		for k in paddles:
			var a := TAU * (float(k) + 0.5) / float(paddles)
			put.call("wheel_rim", "RuinWood", Vector3(side, cy + sin(a) * rad, cos(a) * rad), Vector3(0.12, 0.14, TAU * rad / float(paddles) + 0.05),
				wet, Basis(Vector3.RIGHT, -a + PI * 0.5), true)
	var broken: int = piece.broken
	for k in paddles:
		if k % 4 == broken and rng.randf() < 0.8:
			continue
		var a := TAU * (float(k) + 0.5) / float(paddles)
		put.call("wheel_paddle", "RuinWood", Vector3(0.0, cy + sin(a) * (rad - 0.2), cos(a) * (rad - 0.2)), Vector3(1.0, 0.06, 0.45),
			OLD_PLANK.darkened(0.15), Basis(Vector3.RIGHT, -a))


## Millstones: two round stones leaning on the wall, a third flat in the grass.
static func _millstones(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for i in 2:
		_put(out, r, o, rot, "millstone", "RuinRound", Vector3(float(i) * 0.5 - 0.25, 0.62, 0.05 + float(i) * 0.12), Vector3(1.2, 0.26, 1.2),
			STONE.lerp(Pal.LINEN, 0.15).darkened(rng.randf_range(0.0, 0.08)), Basis(Vector3.RIGHT, PI * 0.5 - 0.15))
	_put(out, r, o, rot, "millstone", "RuinRound", Vector3(rng.randf_range(-0.6, 0.6), 0.13, 1.6), Vector3(1.2, 0.26, 1.2), STONE.darkened(0.06))


## The barber-surgeon's trestle: a scrubbed board on two trestles with a clay basin and a jug.
static func _trestle(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	_put(out, r, o, rot, "table_top", "RuinWood", Vector3(0.0, 0.8, 0.0), Vector3(2.0, 0.07, 0.75), OLD_PLANK.lightened(0.05))
	for sx in [-0.75, 0.75]:
		_put(out, r, o, rot, "table_leg", "RuinWood", Vector3(sx, 0.38, 0.0), Vector3(0.08, 0.76, 0.6), OLD_TIMBER)
	_put(out, r, o, rot, "basin", "RuinRound", Vector3(rng.randf_range(-0.6, 0.0), 0.9, 0.0), Vector3(0.5, 0.14, 0.5), CLAY)
	_put(out, r, o, rot, "jug", "RuinRound", Vector3(rng.randf_range(0.3, 0.7), 0.97, 0.1), Vector3(0.18, 0.3, 0.18), CLAY.darkened(0.1))


## A rowing boat turned over on two trestles, its tarred hull up, a hole stove in one side.
static func _boat(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var hull := Pal.HULL_WOOD.lerp(Pal.ROCK, 0.15)
	for x in [-1.2, 1.2]:
		_put(out, r, o, rot, "boat_trestle", "RuinWood", Vector3(x, 0.35, 0.0), Vector3(0.12, 0.7, 1.3), OLD_TIMBER)
	_put(out, r, o, rot, "boat_keel", "RuinWood", Vector3(0.0, 1.12, 0.0), Vector3(4.0, 0.14, 0.14), hull.darkened(0.1))
	var hole := rng.randi_range(0, 5)
	for side in [-1.0, 1.0]:
		for k in 3:
			if k == hole % 3 and side > 0.0 and hole < 3:
				continue # stove in
			var z: float = side * (0.18 + 0.2 * float(k))
			_put(out, r, o, rot, "boat_strake", "RuinWood", Vector3(0.0, 1.05 - 0.13 * float(k), z), Vector3(3.9 - 0.4 * float(k), 0.08, 0.26), hull.darkened(0.03 * float(k)),
				Basis(Vector3.RIGHT, side * (0.35 + 0.3 * float(k))))
	for x in [-2.0, 2.0]:
		_put(out, r, o, rot, "boat_end", "RuinWood", Vector3(x * 0.98, 0.9, 0.0), Vector3(0.1, 0.45, 0.9), hull.darkened(0.06))
	_put(out, r, o, rot, "oar", "RuinWood", Vector3(rng.randf_range(-0.8, 0.8), 0.04, -1.2), Vector3(2.6, 0.06, 0.12), OLD_PLANK, Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))


## A drying rack: three posts and two rails with a net slung over, sagging, frayed.
static func _rack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for x in [-1.6, 0.0, 1.6]:
		_put(out, r, o, rot, "rack_post", "RuinWood", Vector3(x, 0.9, 0.0), Vector3(0.1, 1.8, 0.1), Pal.DRIFTWOOD.darkened(0.15),
			Basis(Vector3.FORWARD, rng.randf_range(-0.06, 0.06)))
	_put(out, r, o, rot, "rack_rail", "RuinWood", Vector3(0.0, 1.7, 0.0), Vector3(3.4, 0.07, 0.07), Pal.DRIFTWOOD.darkened(0.1))
	for side in [-1.0, 1.0]:
		_put(out, r, o, rot, "net", "RuinThatch", Vector3(0.0, 1.15, side * 0.22), Vector3(3.2, 1.1, 0.03), ROPE.darkened(0.2),
			Basis(Vector3.RIGHT, side * 0.25))


## A canvas tent on a ridge pole: an A of grey-buff sailcloth, faded dye on the flap. A fallen
## one lies flat with its pole snapped.
static func _tent(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var canvas := Pal.SAILCLOTH.lerp(Pal.CLOTH[int(piece.cloth) % Pal.CLOTH.size()], 0.25).darkened(rng.randf_range(0.04, 0.12))
	var length := 2.4
	if piece.fallen:
		_put(out, r, o, rot, "tent_canvas", "RuinThatch", Vector3(0.0, 0.08, 0.0), Vector3(2.4, 0.08, length + 0.2), canvas,
			Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)))
		_put(out, r, o, rot, "tent_pole", "RuinWood", Vector3(rng.randf_range(-0.4, 0.4), 0.12, 0.0), Vector3(0.07, 0.07, length), OLD_TIMBER)
		return
	var h := 1.5
	var half := 1.15
	var slope := sqrt(h * h + half * half)
	var a := atan2(h, half)
	for sx in [-1.0, 1.0]:
		_put(out, r, o, rot, "tent_canvas", "RuinThatch", Vector3(sx * half * 0.5, h * 0.5, 0.0), Vector3(slope, 0.04, length), canvas,
			Basis(Vector3.BACK, sx * a))
	_put(out, r, o, rot, "tent_pole", "RuinWood", Vector3(0.0, h, 0.0), Vector3(0.07, 0.07, length + 0.3), OLD_TIMBER)
	for z in [-length * 0.5 - 0.1, length * 0.5 + 0.1]:
		_put(out, r, o, rot, "tent_pole", "RuinWood", Vector3(0.0, h * 0.5, z), Vector3(0.07, h, 0.07), OLD_TIMBER)
	_put(out, r, o, rot, "bedroll", "RuinRound", Vector3(rng.randf_range(-0.3, 0.3), 0.12, length * 0.5 + 0.6), Vector3(0.24, 0.8, 0.24), Pal.BEDROLL.darkened(0.1),
		Basis(Vector3.FORWARD, PI * 0.5))


## A cold fire ring: blackened stones round a bed of ash, two half-burned logs, a tipped pot.
static func _firering(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for k in 9:
		var a := TAU * float(k) / 9.0
		_put(out, r, o, rot, "fire_stone", "RuinStone", Vector3(cos(a) * 0.8, 0.12, sin(a) * 0.8), Vector3(0.32, 0.26, 0.26),
			STONE_SOOT.lerp(STONE, rng.randf_range(0.1, 0.5)), Basis(Vector3.UP, -a))
	_put(out, r, o, rot, "fire_ash", "RuinThatch", Vector3(0.0, 0.03, 0.0), Vector3(1.2, 0.06, 1.2), Pal.FIRE_ASH.darkened(0.12))
	for i in 2:
		_put(out, r, o, rot, "fire_log", "RuinRound", Vector3(rng.randf_range(-0.3, 0.3), 0.1, rng.randf_range(-0.3, 0.3)), Vector3(0.16, 0.9, 0.16), CHAR,
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5))
	_put(out, r, o, rot, "pot", "RuinRound", Vector3(1.4, 0.18, rng.randf_range(-0.4, 0.4)), Vector3(0.36, 0.3, 0.36), IRON, Basis(Vector3.FORWARD, PI * 0.5 - 0.2))


## The toll gate: two stout posts and a long pole across the road, down or swung up.
static func _tollgate(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for x in [-2.6, 2.6]:
		_put(out, r, o, rot, "gate_post", "RuinWood", Vector3(x, 0.65, 0.0), Vector3(0.28, 1.3, 0.28), OLD_TIMBER)
	if piece.raised:
		_put(out, r, o, rot, "gate_pole", "RuinWood", Vector3(-2.6 + 1.7, 1.3 + 1.6, 0.0), Vector3(4.8, 0.16, 0.16), OLD_PLANK.darkened(0.1), Basis(Vector3.BACK, 0.75))
	else:
		_put(out, r, o, rot, "gate_pole", "RuinWood", Vector3(0.0, 1.15, 0.0), Vector3(5.8, 0.16, 0.16), OLD_PLANK.darkened(0.1))
	_put(out, r, o, rot, "gate_weight", "RuinStone", Vector3(-2.6 - 0.4, 0.95, 0.0), Vector3(0.4, 0.4, 0.3), STONE_DARK)


## The mine's adit: a knoll of grey rock, a dark mouth framed by props and a lintel beam.
static func _adit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	# The knoll: big boulders heaped behind and round the mouth, highest at the back.
	for i in 18:
		var a := rng.randf_range(PI * 0.15, PI * 0.85) + PI # behind (-z), spread round
		var d := rng.randf_range(1.5, 6.5)
		var sz := rng.randf_range(2.2, 4.2) * (1.0 - d / 10.0)
		var p := Vector3(cos(a) * d, sz * 0.4, sin(a) * d - 0.5)
		put.call("knoll", "RuinStone", p, Vector3(sz * 1.3, sz, sz * 1.1), Pal.ROCK.darkened(rng.randf_range(0.02, 0.15)),
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), true)
	for sx in [-1.2, 1.2]:
		put.call("knoll", "RuinStone", Vector3(sx * 1.6, 1.2, -0.2), Vector3(1.6, 2.4, 2.0), Pal.ROCK.darkened(0.08), Basis.IDENTITY, true)
	put.call("adit_dark", "RuinStone", Vector3(0.0, 1.05, -0.6), Vector3(1.8, 2.1, 0.4), STONE_SOOT)
	for sx in [-1.0, 1.0]:
		put.call("adit_prop", "RuinWood", Vector3(sx * 1.0, 1.1, 0.2), Vector3(0.24, 2.2, 0.24), OLD_TIMBER.darkened(0.1), Basis(Vector3.BACK, sx * 0.05))
	put.call("adit_lintel", "RuinWood", Vector3(0.0, 2.3, 0.2), Vector3(2.6, 0.26, 0.3), OLD_TIMBER.darkened(0.12))
	put.call("adit_sign", "RuinWood", Vector3(rng.randf_range(-0.4, 0.4), 2.7, 0.35), Vector3(0.9, 0.4, 0.05), OLD_PLANK.darkened(0.15), Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)))


## A curtain wall round a polygon of pad points (`points`, closed): stone in short lengths that
## each sit on their own ground, `height` high and `wall` thick, battlements along the top when
## `merlons`, a gate gap `gate_w` wide in the middle of edge `gate`, and `breaches`
## ([{edge, at (0-1 along it), width}]) where it has come down to a low, ragged stump with its
## stones spilled both sides. Dressed (paler) stone when `dressed`. Drawn far: the walls are
## what you see of a fort or castle from across the land.
static func _curtain(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var pts: Array = piece.points
	var h: float = piece.height
	var t: float = piece.get("wall", 1.1)
	var merlons: bool = piece.get("merlons", true)
	var gate: int = piece.get("gate", -1)
	var gate_w: float = piece.get("gate_w", 3.6)
	var breaches: Array = piece.get("breaches", [])
	var base: Color = DRESSED if piece.get("dressed", false) else STONE
	var centre := Vector2.ZERO
	for p in pts:
		centre += p
	centre /= float(pts.size())
	for e in pts.size():
		var a: Vector2 = pts[e]
		var b: Vector2 = pts[(e + 1) % pts.size()]
		var length := a.distance_to(b)
		var n := maxi(1, int(ceil(length / 2.4)))
		var seg := length / float(n)
		var dir := (b - a) / length
		var yaw := RuinLayout._facing(Vector2.ZERO, dir.orthogonal()) # x along the edge
		var mid_e := (a + b) * 0.5
		var out_z := 1.0 if (mid_e - centre).dot(dir.orthogonal()) > 0.0 else -1.0 # local z out of the bailey
		for i in n:
			var s := seg * (float(i) + 0.5)
			if e == gate and absf(s - length * 0.5) < gate_w * 0.5:
				continue
			var p := a + dir * s
			var down := false
			for br in breaches:
				if int(br.edge) == e and absf(s - length * float(br.at)) < float(br.width) * 0.5:
					down = true
			var c := base.lerp(MOSS, rng.randf_range(0.0, 0.12)).darkened(rng.randf_range(0.0, 0.1))
			var top := h - rng.randf_range(0.0, 0.35)
			if down:
				top = rng.randf_range(0.5, 1.6)
			elif rng.randf() < 0.08:
				top = h * rng.randf_range(0.6, 0.85) # crumbled a little from the top
			_put(out, r, p, yaw, "curtain_wall", "RuinStone", Vector3(0.0, (top - 0.6) * 0.5, 0.0), Vector3(seg + 0.08, top + 0.6, t), c, Basis.IDENTITY, true)
			if down:
				for k in rng.randi_range(2, 3):
					var side := -1.0 if k % 2 == 0 else 1.0
					var sz := rng.randf_range(0.5, 1.0)
					_put(out, r, p, yaw + rng.randf_range(-0.6, 0.6), "rubble", "RuinStone",
						Vector3(rng.randf_range(-seg * 0.5, seg * 0.5), sz * 0.25, side * (t * 0.5 + rng.randf_range(0.6, 2.2))),
						Vector3(sz, sz * 0.6, sz * 0.8), STONE.darkened(rng.randf_range(0.0, 0.16)))
			elif merlons and top > h - 0.5:
				for k in [-1.0, 1.0]:
					if rng.randf() < 0.15:
						continue # a merlon knocked off
					_put(out, r, p, yaw, "merlon", "RuinStone", Vector3(k * seg * 0.25, top + 0.35, out_z * t * 0.25),
						Vector3(seg * 0.3, 0.8, t * 0.5), c.darkened(0.04), Basis.IDENTITY, true)


## A cloister round a square garth `half` metres to each side: a ring of round stone columns
## carrying an arcade, a low sill wall between them, a good few fallen in drums on the walk.
static func _cloister(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var s: float = piece.half
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var per := maxi(3, int(round(2.0 * s / 2.4)))
	var step := 2.0 * s / float(per)
	# The ring of columns, corner to corner round the garth, each side's last column the next's first.
	var ring: Array = [] # [point, stands]
	for f in 4:
		var nrm := Vector2.from_angle(float(f) * PI * 0.5)
		var along := nrm.orthogonal()
		for i in per:
			ring.append([nrm * s + along * (-s + step * float(i)), rng.randf() > 0.25])
	for k in ring.size():
		var q: Vector2 = ring[k][0]
		var nxt: Array = ring[(k + 1) % ring.size()]
		if ring[k][1]:
			put.call("column", "RuinRound", Vector3(q.x, 1.25, q.y), Vector3(0.42, 2.6, 0.42), DRESSED.darkened(rng.randf_range(0.0, 0.1)))
		else:
			put.call("column", "RuinRound", Vector3(q.x, 0.25, q.y), Vector3(0.44, 0.6, 0.44), DRESSED.darkened(0.08))
			var d := q * (1.0 - rng.randf_range(0.8, 1.4) / s) + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			put.call("column_drum", "RuinRound", Vector3(d.x, 0.2, d.y), Vector3(0.4, 0.8, 0.4), DRESSED.darkened(0.1),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5))
		var m: Vector2 = (q + nxt[0]) * 0.5
		var yaw := Basis(Vector3.UP, -((nxt[0] as Vector2) - q).angle())
		put.call("cloister_sill", "RuinStone", Vector3(m.x, 0.25, m.y), Vector3(step - 0.42, 0.6, 0.35), DRESSED.darkened(rng.randf_range(0.04, 0.14)), yaw)
		if ring[k][1] and nxt[1] and rng.randf() > 0.2:
			put.call("arcade", "RuinStone", Vector3(m.x, 2.75, m.y), Vector3(step + 0.4, 0.45, 0.45), DRESSED.darkened(rng.randf_range(0.0, 0.08)), yaw)


## A marsh boardwalk along the piece's +z: pairs of grey planks laid crosswise on stringers just
## off the wet ground, a stake at every other span, some planks gone or sunk askew.
static func _boardwalk(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	var wood := OLD_PLANK.lerp(Pal.ROCK, 0.25)
	var n := int(length / 0.45)
	for k in n:
		var z := 0.2 + float(k) * 0.45
		if rng.randf() < 0.1:
			continue # a plank gone
		var sunk := rng.randf() < 0.12
		_put(out, r, o, rot, "boardwalk_plank", "RuinWood", Vector3(rng.randf_range(-0.05, 0.05), 0.02 if sunk else 0.16, z), Vector3(1.4, 0.06, 0.38),
			wood.darkened(rng.randf_range(0.0, 0.12) + (0.1 if sunk else 0.0)), Basis(Vector3.UP, rng.randf_range(-0.06, 0.06) + (0.4 if sunk else 0.0)))
	for sx in [-0.55, 0.55]:
		_put(out, r, o, rot, "boardwalk_stringer", "RuinWood", Vector3(sx, 0.08, length * 0.5), Vector3(0.12, 0.1, length), OLD_TIMBER)
	for k in int(length / 2.0) + 1:
		for sx in [-0.8, 0.8]:
			if rng.randf() < 0.3:
				continue
			_put(out, r, o, rot, "boardwalk_stake", "RuinRound", Vector3(sx, 0.3, float(k) * 2.0 + 0.3), Vector3(0.1, 0.6, 0.1), OLD_TIMBER.darkened(0.1),
				Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)))


## The standing water round a drowned chapel: dark, still pools of peaty water on the pad (flat
## parts, no solid) with clumps of reed at their edges, kept off the nave, the boardwalk (+z)
## and the churchyard's side (`avoid_side`).
static func _marsh_pools(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var avoid: float = piece.avoid_side
	var pool := Pal.MARSH.lerp(Color(Pal.WATER.r, Pal.WATER.g, Pal.WATER.b), 0.5).darkened(0.25)
	var placed := 0
	for attempt in 40:
		if placed >= 7:
			break
		var a := rng.randf() * TAU
		var d := rng.randf_range(7.5, 12.5)
		var at := Vector2(cos(a), sin(a)) * d
		if at.y > 3.0 and absf(at.x) < 3.5:
			continue # the boardwalk
		if at.x * avoid > 3.0 and absf(at.y) < 7.0:
			continue # the churchyard
		var w := rng.randf_range(2.2, 4.2)
		_put(out, r, o, rot, "marsh_pool", "RuinRound", Vector3(at.x, 0.03, at.y), Vector3(w, 0.03, w * rng.randf_range(0.6, 1.0)),
			pool.darkened(rng.randf_range(0.0, 0.06)), Basis(Vector3.UP, rng.randf() * TAU))
		for k in rng.randi_range(2, 4): # reeds round its edge
			var e := at + Vector2.from_angle(rng.randf() * TAU) * w * 0.5
			for j in 3:
				var tall := rng.randf_range(0.9, 1.5)
				var c := Pal.REED.lerp(Pal.REED_DRY, rng.randf_range(0.0, 0.7))
				_put(out, r, o, rot, "reed", "RuinThatch", Vector3(e.x + rng.randf_range(-0.2, 0.2), tall * 0.5, e.y + rng.randf_range(-0.2, 0.2)), Vector3(0.05, tall, 0.05), c,
					Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)))
		placed += 1


## A graveyard of `rows` by `cols` plots: headstones (some leaning, some fallen flat) on low
## mounds, and graves opened from below: a dark hole and the earth thrown up beside it.
static func _graves(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var cols: int = piece.cols
	var rows: int = piece.rows
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var earth := Pal.BARE_EARTH.lerp(Pal.ROCK, 0.2)
	var opened := 0
	for i in rows:
		for j in cols:
			if rng.randf() < 0.12 and not piece.get("full", false):
				continue # an empty plot
			var x := (float(j) - float(cols - 1) * 0.5) * 1.7 + rng.randf_range(-0.15, 0.15)
			var z := (float(i) - float(rows - 1) * 0.5) * 2.7 + rng.randf_range(-0.15, 0.15)
			var stone := STONE.lerp(MOSS, rng.randf_range(0.05, 0.3)).darkened(rng.randf_range(0.0, 0.12))
			var roll := rng.randf()
			if roll < 0.25 or piece.get("open", false) or (opened == 0 and i == rows - 1 and j == cols - 1):
				opened += 1
				put.call("grave_hole", "RuinStone", Vector3(x, 0.02, z + 0.3), Vector3(0.75, 0.06, 1.6), earth.darkened(0.45))
				put.call("grave_earth", "RuinThatch", Vector3(x + 0.85, 0.15, z + 0.3), Vector3(0.6, 0.4, 1.4), earth, Basis(Vector3.BACK, 0.2))
				put.call("headstone", "RuinStone", Vector3(x, 0.3, z - 0.7), Vector3(0.5, 0.75, 0.14), stone, Basis(Vector3.RIGHT, rng.randf_range(0.25, 0.5)))
			elif roll < 0.4:
				put.call("headstone", "RuinStone", Vector3(x, 0.08, z - 0.2), Vector3(0.5, 0.75, 0.14), stone, Basis(Vector3.RIGHT, PI * 0.5 - 0.05))
				put.call("grave_mound", "RuinThatch", Vector3(x, 0.06, z + 0.4), Vector3(0.8, 0.2, 1.6), earth.lerp(MOSS, 0.4))
			else:
				put.call("headstone", "RuinStone", Vector3(x, 0.38, z - 0.7), Vector3(0.5, 0.85, 0.14), stone, Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15)))
				put.call("grave_mound", "RuinThatch", Vector3(x, 0.06, z + 0.2), Vector3(0.8, 0.2, 1.6), earth.lerp(MOSS, 0.4))


## A gallows on its stage: a timber platform with the drop's dark trap, two posts and the
## beam across them braced at the corners, the cut ropes still hanging, and steps up the back.
## The posts and beam are the far landmark: a square frame against the sky beside the road.
static func _gallows(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wood := OLD_TIMBER.darkened(rng.randf_range(0.0, 0.08))
	var stage := 0.9
	put.call("gallows_stage", "RuinWood", Vector3(0.0, stage * 0.5, 0.0), Vector3(4.4, stage, 2.6), OLD_PLANK.darkened(0.1))
	put.call("gallows_trap", "RuinWood", Vector3(0.0, stage + 0.01, 0.2), Vector3(1.6, 0.04, 1.0), CHAR.lerp(OLD_PLANK, 0.3))
	var top := stage + 3.4
	for x in [-1.8, 1.8]:
		put.call("gallows_post", "RuinWood", Vector3(x, stage + 1.7, 0.2), Vector3(0.28, 3.4, 0.28), wood, Basis.IDENTITY, true)
		put.call("gallows_brace", "RuinWood", Vector3(x * 0.78, top - 0.45, 0.2), Vector3(0.14, 1.0, 0.14), wood.darkened(0.05),
			Basis(Vector3.BACK, 0.75 * signf(x)))
	put.call("gallows_beam", "RuinWood", Vector3(0.0, top, 0.2), Vector3(4.2, 0.3, 0.3), wood, Basis.IDENTITY, true)
	var ropes: int = piece.ropes
	for k in ropes:
		var x := (float(k) - float(ropes - 1) * 0.5) * 1.1 + rng.randf_range(-0.15, 0.15)
		var length := rng.randf_range(0.5, 1.4) # cut, every one
		put.call("gallows_rope", "RuinWood", Vector3(x, top - 0.15 - length * 0.5, 0.2), Vector3(0.05, length, 0.05), ROPE.darkened(0.25),
			Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)))
	for k in 3: # steps up the back of the stage
		var h := stage * float(k + 1) / 4.0
		put.call("gallows_step", "RuinWood", Vector3(1.4, h * 0.5, -1.3 - 0.45 * float(3 - k)), Vector3(1.0, h, 0.45), OLD_PLANK.darkened(0.15))
	if rng.randf() < 0.7: # the hangman's ladder, fallen against the stage
		put.call("gallows_ladder", "RuinWood", Vector3(-2.6, 0.9, 0.6), Vector3(0.5, 2.6, 0.08), OLD_PLANK.darkened(0.2),
			Basis(Vector3.BACK, -0.5) * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))


## A gibbet: a tall post with an arm out from its top, and the iron cage hanging off the arm on
## a short chain, empty and tipped, the bars rusted dull. The cage is a box of bars and bands.
static func _gibbet(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wood := OLD_TIMBER.darkened(rng.randf_range(0.02, 0.1))
	var h := rng.randf_range(4.6, 5.2)
	put.call("gibbet_post", "RuinWood", Vector3(0.0, h * 0.5, 0.0), Vector3(0.3, h, 0.3), wood, Basis.IDENTITY, true)
	put.call("gibbet_arm", "RuinWood", Vector3(0.75, h - 0.2, 0.0), Vector3(1.6, 0.22, 0.22), wood, Basis.IDENTITY, true)
	put.call("gibbet_strut", "RuinWood", Vector3(0.38, h - 0.7, 0.0), Vector3(0.12, 0.9, 0.12), wood.darkened(0.05), Basis(Vector3.BACK, -0.8))
	put.call("gibbet_chain", "RuinWood", Vector3(1.4, h - 0.6, 0.0), Vector3(0.06, 0.6, 0.06), IRON)
	var cage_h := 1.5
	var cy := h - 0.9 - cage_h * 0.5
	var tip := Basis(Vector3.BACK, rng.randf_range(-0.18, 0.18)) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
	var c := Vector3(1.4, cy, 0.0)
	var bar := IRON.lerp(Pal.BARE_EARTH, 0.25)
	for k in 4:
		var a := TAU * (float(k) + 0.5) / 4.0
		var off := tip * Vector3(cos(a) * 0.28, 0.0, sin(a) * 0.28)
		put.call("gibbet_bar", "RuinWood", c + off, Vector3(0.05, cage_h, 0.05), bar, tip)
	for y in [-cage_h * 0.5, 0.0, cage_h * 0.5]:
		put.call("gibbet_band", "RuinWood", c + tip * Vector3(0.0, y, 0.0), Vector3(0.62, 0.05, 0.62), bar.darkened(0.08), tip)
	put.call("gibbet_foot", "RuinStone", Vector3(0.0, 0.15, 0.0), Vector3(0.9, 0.35, 0.9), STONE.lerp(MOSS, 0.2).darkened(0.08))


## The cordon round a plague hamlet: sharpened stakes driven in a ring of `radius`, leaning
## outward, a rope (or a rail where the rope rotted) strung between them, and a gap at `gate`
## (the barricade fills it). Some stakes are down. The ring is what you see from outside.
static func _cordon(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var rad: float = piece.radius
	var gate: float = piece.gate
	var n := int(TAU * rad / 1.6)
	var prev := Vector2.INF
	for k in n:
		var a := TAU * float(k) / float(n)
		if absf(angle_difference(a, gate)) < 3.0 / rad:
			prev = Vector2.INF
			continue # the gate gap, barricaded
		var q := Vector2.from_angle(a) * rad
		var yaw := -a # local +x points out of the ring
		var wood := OLD_TIMBER.darkened(rng.randf_range(0.0, 0.12))
		if rng.randf() < 0.12: # pulled down, lying in the grass
			_put(out, r, q, yaw, "cordon_stake", "RuinWood", Vector3(0.6, 0.1, 0.0), Vector3(1.8, 0.14, 0.14), wood.darkened(0.06),
				Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
			prev = Vector2.INF
			continue
		var h := rng.randf_range(1.7, 2.1)
		_put(out, r, q, yaw, "cordon_stake", "RuinWood", Vector3(0.0, h * 0.5 - 0.1, 0.0), Vector3(0.16, h, 0.16), wood,
			Basis(Vector3.BACK, -0.28)) # leaning outward
		if prev != Vector2.INF:
			var m := (prev + q) * 0.5
			var line := Basis(Vector3.UP, -(q - prev).angle())
			_put(out, r, m, 0.0, "cordon_rope", "RuinWood", Vector3(0.0, 1.05, 0.0), Vector3(prev.distance_to(q), 0.05, 0.05), ROPE.darkened(0.3), line)
		prev = q


## The warning post outside the gate: a tall post with a board nailed across the top, an old
## rag of cloth knotted round it, and a skull-sized stone set on the cap. Words are left off
## (no text in the world); the board and the rag say it.
static func _warning_post(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var lean := Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08))
	_put(out, r, o, rot, "warning_post", "RuinWood", lean * Vector3(0.0, 1.6, 0.0), Vector3(0.18, 3.2, 0.18), OLD_TIMBER, lean, true)
	_put(out, r, o, rot, "warning_board", "RuinWood", lean * Vector3(0.0, 2.6, 0.12), Vector3(1.1, 0.55, 0.05), OLD_PLANK.lerp(CHAR, 0.25), lean * Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)))
	_put(out, r, o, rot, "warning_rag", "RuinThatch", lean * Vector3(0.0, 2.0, 0.0), Vector3(0.3, 0.6, 0.26), Pal.LINEN.lerp(Pal.ROCK, 0.45).darkened(0.12), lean)


## Planks nailed across a cottage door from outside: two crossed and one straight.
static func _door_boards(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for k in 3:
		var y := 0.6 + 0.55 * float(k)
		var tilt := Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35) if k != 1 else rng.randf_range(-0.06, 0.06))
		_put(out, r, o, rot, "door_board", "RuinWood", Vector3(0.0, y, 0.0), Vector3(1.4, 0.18, 0.05), OLD_PLANK.darkened(rng.randf_range(0.0, 0.12)), tilt)


## The smithy's forge, open to the road (+z): a trodden, sooty floor under a lean-to of
## shakes on four posts (sometimes half fallen in), the stone hearth at the back with its hood
## and tall stack (the far landmark), bellows beside it, the anvil on its stump with the
## smith's hammer and tongs, and the quench trough of black water.
static func _forge(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var soot := STREET_EARTH.lerp(CHAR, 0.35)
	put.call("forge_floor", "RuinStone", Vector3(0.0, 0.02, 0.0), Vector3(6.4, 0.05, 4.6), soot)
	var wood := OLD_TIMBER.darkened(rng.randf_range(0.0, 0.08))
	var fallen: bool = piece.fallen
	for x in [-2.9, 2.9]:
		for z in [-2.0, 2.0]:
			var h := 2.9 if z < 0.0 else 2.4 # the roof falls toward the road
			if fallen and x > 0.0 and z > 0.0:
				put.call("forge_post", "RuinWood", Vector3(x - 0.9, 0.15, z + 0.4), Vector3(0.22, h, 0.22), wood.darkened(0.05),
					Basis(Vector3.BACK, PI * 0.5 - 0.1))
				continue
			put.call("forge_post", "RuinWood", Vector3(x, h * 0.5, z), Vector3(0.22, h, 0.22), wood)
	var slope := atan2(0.5, 4.0)
	if fallen: # the roof down at one front corner
		put.call("forge_roof", "RuinThatch", Vector3(0.0, 2.2, 0.0), Vector3(6.6, 0.12, 4.9), SHAKES,
			Basis(Vector3.RIGHT, slope) * Basis(Vector3.BACK, -0.32))
	else:
		put.call("forge_roof", "RuinThatch", Vector3(0.0, 2.75, 0.0), Vector3(6.6, 0.12, 4.9), SHAKES, Basis(Vector3.RIGHT, slope))
	# The hearth: a waist-high stone block, its hood, and the stack up through the roof.
	put.call("forge_hearth", "RuinStone", Vector3(0.0, 0.45, -1.55), Vector3(1.9, 0.9, 1.2), STONE_DARK)
	put.call("forge_coals", "RuinStone", Vector3(0.0, 0.92, -1.45), Vector3(1.0, 0.06, 0.6), STONE_SOOT)
	put.call("forge_hood", "RuinStone", Vector3(0.0, 1.95, -1.75), Vector3(1.5, 1.2, 0.8), STONE_SOOT.lerp(STONE, 0.3))
	put.call("forge_stack", "RuinStone", Vector3(0.0, 3.6, -1.85), Vector3(0.75, 2.6, 0.7), STONE.darkened(0.08), Basis.IDENTITY, true)
	put.call("forge_stack_top", "RuinStone", Vector3(0.0, 4.95, -1.85), Vector3(0.85, 0.2, 0.8), STONE_SOOT, Basis.IDENTITY, true)
	# The bellows beside the hearth: two boards and the leather between, on a frame.
	var leather := Pal.LEATHER.lerp(Pal.ROCK, 0.3).darkened(0.1)
	put.call("bellows", "RuinThatch", Vector3(1.55, 0.95, -1.5), Vector3(0.6, 0.25, 1.0), leather, Basis(Vector3.RIGHT, 0.15))
	put.call("bellows_frame", "RuinWood", Vector3(1.55, 0.4, -1.5), Vector3(0.5, 0.8, 0.8), wood.darkened(0.05))
	# The anvil on its stump, hammer and tongs left on it.
	var ax := rng.randf_range(-0.3, 0.3)
	put.call("anvil_stump", "RuinRound", Vector3(ax, 0.3, 0.2), Vector3(0.65, 0.6, 0.65), HUT_LOGS.darkened(0.1))
	put.call("anvil", "RuinStone", Vector3(ax, 0.75, 0.2), Vector3(0.7, 0.3, 0.26), IRON)
	put.call("anvil_horn", "RuinStone", Vector3(ax + 0.45, 0.8, 0.2), Vector3(0.3, 0.14, 0.14), IRON)
	put.call("smith_hammer", "RuinWood", Vector3(ax - 0.1, 0.94, 0.25), Vector3(0.4, 0.04, 0.05), OLD_TIMBER, Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
	put.call("smith_tongs", "RuinWood", Vector3(ax + 0.15, 0.92, 0.12), Vector3(0.45, 0.03, 0.04), IRON.darkened(0.1), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))
	# The quench trough: a plank box of black, still water.
	put.call("trough", "RuinWood", Vector3(-1.9, 0.3, 0.3), Vector3(0.6, 0.6, 1.5), OLD_PLANK.darkened(0.15))
	put.call("trough_water", "RuinStone", Vector3(-1.9, 0.56, 0.3), Vector3(0.45, 0.04, 1.35), CHAR.lerp(STONE_DARK, 0.4))
	# Iron stock and a cartwheel rim waiting for a tyre, leaned on the back post.
	put.call("wheel_rim", "RuinRound", Vector3(2.75, 0.6, -1.7), Vector3(1.1, 0.06, 1.1), IRON.lerp(Pal.BARE_EARTH, 0.2),
		Basis(Vector3.BACK, PI * 0.5 - 0.25))


## A burning ground's pyre: a low square stack of logs laid in crossed courses, burned down to
## char on top and scorched brown at the foot, in a wide ring of grey ash, a few half-burned
## logs rolled off it and the dark heaps of what was burned.
static func _pyre(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var ash := Pal.BARE_EARTH.lerp(Pal.SOOT, 0.45) # burned earth and ash trodden in, not a grey plate
	put.call("ash_ring", "RuinRound", Vector3(0.0, 0.02, 0.0), Vector3(7.0, 0.04, 6.2), ash.lerp(Pal.BARE_EARTH, 0.3), Basis(Vector3.UP, rng.randf() * TAU))
	put.call("ash_ring", "RuinRound", Vector3(0.3, 0.03, -0.2), Vector3(5.4, 0.04, 6.0), ash, Basis(Vector3.UP, rng.randf() * TAU))
	put.call("ash_ring", "RuinRound", Vector3(0.0, 0.05, 0.0), Vector3(3.8, 0.04, 3.8), ash.darkened(0.15))
	for course in 4:
		var y := 0.16 + float(course) * 0.3
		var along_x := course % 2 == 0
		var c := CHAR_BROWN.lerp(CHAR, clampf(float(course) / 3.0, 0.0, 1.0))
		for k in 5:
			if course == 3 and rng.randf() < 0.4:
				continue # burned through on top
			var off := (float(k) - 2.0) * 0.62
			var at := Vector3(0.0, y, off) if along_x else Vector3(off, y, 0.0)
			var tilt := Basis(Vector3.BACK, PI * 0.5) if along_x else Basis(Vector3.RIGHT, PI * 0.5)
			put.call("pyre_log", "RuinRound", at, Vector3(0.3, rng.randf_range(2.6, 3.2), 0.3), c.darkened(rng.randf_range(0.0, 0.08)), tilt, course < 2)
	for k in 3: # logs rolled off the pile
		var a := rng.randf() * TAU
		put.call("pyre_log_fallen", "RuinRound", Vector3(cos(a) * 2.4, 0.14, sin(a) * 2.4), Vector3(0.28, rng.randf_range(1.6, 2.4), 0.28), CHAR,
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5))
	for k in rng.randi_range(2, 3): # what was burned: dark, shapeless heaps on the stack
		put.call("pyre_remains", "RuinStone", Vector3(rng.randf_range(-0.8, 0.8), 1.32, rng.randf_range(-0.8, 0.8)), Vector3(0.9, 0.26, 0.42), Pal.SOOT.lerp(CHAR_BROWN, 0.3),
			Basis(Vector3.UP, rng.randf() * TAU))


## A lime pit: a long dark grave-pit, its rim crusted pale with lime, the spoil heaped on one
## side and a plank laid across it.
static func _lime_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var lime := Pal.BONE.lerp(Pal.ROCK, 0.5).darkened(0.1)
	put.call("pit_lime", "RuinStone", Vector3(0.0, 0.03, 0.0), Vector3(4.6, 0.06, 2.8), lime)
	put.call("pit_dark", "RuinStone", Vector3(0.0, 0.07, 0.0), Vector3(3.8, 0.04, 2.0), Pal.SOOT.lerp(Pal.BARE_EARTH, 0.25))
	for k in 3: # the spoil heap along one side
		put.call("pit_spoil", "RuinRound", Vector3(-1.2 + float(k) * 1.2, 0.18, 2.1 + rng.randf_range(-0.1, 0.2)), Vector3(1.6, 0.4, 1.2), Pal.BARE_EARTH.lerp(lime, 0.25).darkened(rng.randf_range(0.0, 0.1)))
	put.call("pit_plank", "RuinWood", Vector3(rng.randf_range(-1.0, 1.0), 0.14, 0.0), Vector3(0.34, 0.06, 3.2), OLD_PLANK, Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)))
	for k in 2: # lime sacks slumped by the rim
		put.call("pit_sack", "RuinRound", Vector3(2.7, 0.24, -0.6 + float(k) * 0.8), Vector3(0.6, 0.48, 0.5), lime.lerp(Pal.BEDROLL, 0.4), Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)))


## A stone circle's ring: each standing stone a rough slab, thicker at the foot, lichened low,
## facing the middle; leaning ones lean outward; fallen ones lie flat in the turf, half sunk.
## The standing stones are seen from afar: the circle on its rise is the moor's landmark.
static func _stone_ring(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for st in piece.stones:
		var at: Vector2 = o + (st.pos as Vector2).rotated(-rot)
		var srot := rot + float(st.rot)
		var h: float = st.h
		var w: float = st.w
		var d: float = st.d
		var c := STONE.lerp(Pal.ROCK.darkened(0.15), rng.randf_range(0.2, 0.6))
		var lichen := c.lerp(MOSS, 0.35)
		var turn := Basis(Vector3.UP, rng.randf_range(-0.15, 0.15))
		if bool(st.fallen):
			var lie := turn * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.05, 0.05))
			_put(out, r, at, srot, "circle_stone_fallen", "RuinStone", Vector3(0.0, d * 0.3, -h * 0.35), Vector3(w, h, d), lichen, lie)
			continue
		var tilt := turn * Basis(Vector3.RIGHT, -float(st.lean))
		_put(out, r, at, srot, "circle_stone", "RuinStone", tilt * Vector3(0.0, h * 0.4, 0.0) + Vector3(0.0, -0.15, 0.0), Vector3(w, h * 0.8 + 0.3, d), c, tilt, true)
		_put(out, r, at, srot, "circle_stone_top", "RuinStone", tilt * Vector3(0.0, h * 0.88, 0.0), Vector3(w * 0.78, h * 0.24, d * 0.85), c.lightened(0.03),
			tilt * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), true)
		_put(out, r, at, srot, "circle_lichen", "RuinStone", Vector3(0.0, 0.25, 0.0), Vector3(w * 1.04, 0.5, d * 1.06), lichen, turn)


## A stone circle's altar: a long flat slab on two squat stones, worn smooth on top.
static func _altar_stone(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var c := STONE.darkened(rng.randf_range(0.02, 0.08))
	for x in [-0.75, 0.75]:
		_put(out, r, o, rot, "altar_foot", "RuinStone", Vector3(x, 0.25, 0.0), Vector3(0.5, 0.5, 0.8), c.lerp(MOSS, 0.3))
	_put(out, r, o, rot, "altar_slab", "RuinStone", Vector3(0.0, 0.6, 0.0), Vector3(2.3, 0.28, 1.2), c.lightened(0.04), Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04)))


## A wrecked ship's hull lying along the beach (local x), heeled `heel` toward the sea (+z):
## a keel, stem and sternpost, ribs every metre and the strakes over them, most of the land
## side's planking gone so the ribs stand bare against the sky, the sea side half buried. The
## mast's stump at the step. Built in the hull's own frame, then rolled and sunk into the sand.
static func _wreck_hull(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	var stern: float = piece.stern
	var roll := Basis(Vector3.RIGHT, float(piece.heel))
	var sink := Vector3(0.0, -0.35, 0.0)
	var wood := Pal.HULL_WOOD.lerp(Pal.ROCK, 0.25)
	var rib_c := Pal.HULL_WOOD.lerp(Pal.DRIFTWOOD, 0.3)
	var half := length * 0.5
	# A box from a to b (in the hull's frame), `w` across (x) and `t` thick.
	var beam_box := func(n: String, a: Vector3, b: Vector3, w: float, t: float, c: Color, far: bool) -> void:
		var d := b - a
		var y := d.normalized()
		var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
		var z := x.cross(y).normalized()
		x = y.cross(z).normalized()
		_put(out, r, o, rot, n, "RuinWood", roll * ((a + b) * 0.5) + sink, Vector3(w, d.length(), t), c, roll * Basis(x, y, z), far)
	var beam_at := func(x: float) -> float:
		return 2.5 * pow(maxf(0.0, 1.0 - pow(2.0 * x / length, 2.0)), 0.55)
	var depth_at := func(x: float) -> float:
		return 2.9 + 0.7 * pow(2.0 * x / length, 2.0)
	# Keel, stem and sternpost.
	beam_box.call("wreck_keel", Vector3(-half + 0.6, 0.25, 0.0), Vector3(half - 0.6, 0.25, 0.0), 0.4, 0.35, wood.darkened(0.1), true)
	beam_box.call("wreck_stem", Vector3(-stern * (half - 0.8), 0.25, 0.0), Vector3(-stern * (half + 0.4), 3.9, 0.0), 0.3, 0.3, wood, true)
	beam_box.call("wreck_sternpost", Vector3(stern * (half - 0.7), 0.25, 0.0), Vector3(stern * (half - 0.2), 3.7, 0.0), 0.32, 0.32, wood, true)
	# Ribs: a floor from the keel to the bilge, a futtock up to the gunwale. Some broken short.
	var xs: Array = []
	var x0 := -half + 1.4
	while x0 <= half - 1.4:
		xs.append(x0)
		x0 += 1.05
	for x in xs:
		var b: float = beam_at.call(x)
		var top: float = depth_at.call(x)
		for side in [-1.0, 1.0]:
			var bilge := Vector3(x, 0.9, side * b * 0.95)
			beam_box.call("wreck_rib", Vector3(x, 0.35, 0.0), bilge, 0.18, 0.2, rib_c, false)
			var reach := 1.0 if rng.randf() < 0.7 else rng.randf_range(0.35, 0.7)
			var gun := Vector3(x, top, side * b * 0.88)
			beam_box.call("wreck_rib", bilge, bilge.lerp(gun, reach), 0.18, 0.2, rib_c, true)
	# Strakes over the ribs, two ribs to a run: the sea side mostly whole, the land side holed.
	for side in [-1.0, 1.0]:
		for k in 6:
			var f := (float(k) + 0.5) / 6.0
			var keep := 0.85 if side > 0.0 else (0.75 if k < 2 else 0.35)
			for i in range(0, xs.size() - 1, 2):
				if rng.randf() > keep:
					continue
				var xa: float = xs[i]
				var xb: float = xs[mini(i + 2, xs.size() - 1)]
				var pa := _hull_point(xa, f, side, beam_at.call(xa), depth_at.call(xa))
				var pb := _hull_point(xb, f, side, beam_at.call(xb), depth_at.call(xb))
				var lift := Vector3(0.0, 0.0, side * 0.12)
				beam_box.call("wreck_strake", pa + lift, pb + lift, 0.55, 0.08, wood.darkened(rng.randf_range(0.0, 0.08)), false)
	# A few deck beams across, and the mast's stump at its step.
	for x in xs:
		if rng.randf() < 0.55:
			continue
		var b: float = beam_at.call(x)
		var top: float = depth_at.call(x) - 0.3
		beam_box.call("wreck_deck_beam", Vector3(x, top, -b * 0.85), Vector3(x, top, b * 0.85), 0.2, 0.2, wood.darkened(0.05), false)
	beam_box.call("wreck_mast_stump", Vector3(0.0, 0.5, 0.0), Vector3(0.0, depth_at.call(0.0) + rng.randf_range(1.0, 1.8), 0.0), 0.42, 0.42, wood.darkened(0.12), true)


## A point on the hull's skin at rib `x`: `f` 0 at the keel to 1 at the gunwale, through the bilge.
static func _hull_point(x: float, f: float, side: float, b: float, top: float) -> Vector3:
	var keel := Vector3(x, 0.35, 0.0)
	var bilge := Vector3(x, 0.9, side * b * 0.95)
	var gun := Vector3(x, top, side * b * 0.88)
	if f < 0.35:
		return keel.lerp(bilge, f / 0.35)
	return bilge.lerp(gun, (f - 0.35) / 0.65)


## The ship's mast, snapped off and lying on the sand along local x: the spar, its broken end
## splintered, the yard still lashed across it, and a tangle of rigging.
static func _wreck_mast(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	var wood := Pal.HULL_WOOD.lerp(Pal.DRIFTWOOD, 0.35)
	_put(out, r, o, rot, "wreck_mast", "RuinWood", Vector3(0.0, 0.2, 0.0), Vector3(length, 0.38, 0.38), wood)
	for k in 3:
		_put(out, r, o, rot, "wreck_splinter", "RuinWood", Vector3(-length * 0.5 - 0.25, 0.22, (float(k) - 1.0) * 0.1),
			Vector3(0.6 - 0.15 * float(k), 0.08, 0.08), wood.lightened(0.06), Basis(Vector3.UP, (float(k) - 1.0) * 0.3))
	var yx := rng.randf_range(0.5, length * 0.35)
	_put(out, r, o, rot, "wreck_yard", "RuinWood", Vector3(yx, 0.45, 0.0), Vector3(0.22, 0.22, rng.randf_range(5.5, 6.5)), wood.darkened(0.06),
		Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
	for k in 3:
		_put(out, r, o, rot, "wreck_rigging", "RuinWood", Vector3(rng.randf_range(-length * 0.3, length * 0.4), 0.06, rng.randf_range(-1.6, 1.6)),
			Vector3(rng.randf_range(2.0, 3.5), 0.05, 0.05), ROPE.darkened(0.25), Basis(Vector3.UP, rng.randf() * TAU))


## The tithe barn: long walls of dressed stone with stepped buttresses, a tall cart door in
## the middle of each long side, both gable ends standing to their peak (the far landmark),
## roof trusses across, the near part still thatched over its rafters and the rest fallen in
## (`fallen` of the length), the threshing floor between the doors, rotting tithe heaped at
## the ends and fallen rafters on the floor.
static func _great_barn(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var t := 0.8
	var wall_h := 4.6
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var stone := func() -> Color:
		return DRESSED.darkened(rng.randf_range(0.02, 0.12)).lerp(MOSS, rng.randf_range(0.0, 0.12))
	# The long walls, in bays between buttresses, a cart door in the middle bay of each.
	var bays := 5
	var bay := size.x / float(bays)
	for zs in [-1.0, 1.0]:
		for b in bays:
			var x0 := -hx + bay * float(b)
			var cx := x0 + bay * 0.5
			var h := wall_h - (rng.randf_range(0.0, 1.6) if rng.randf() < 0.35 else 0.0)
			if b == 2: # the middle of five
				# The cart door: tall jambs either side and the lintel over.
				for jx in [-1.0, 1.0]:
					put.call("barn_wall", "RuinStone", Vector3(cx + jx * (bay * 0.5 - 0.55), wall_h * 0.5, zs * (hz - t * 0.5)), Vector3(1.1, wall_h, t), stone.call(), Basis.IDENTITY, true)
				put.call("barn_lintel", "RuinWood", Vector3(cx, wall_h - 0.3, zs * (hz - t * 0.5)), Vector3(bay - 1.8, 0.5, t + 0.1), OLD_TIMBER)
				continue
			put.call("barn_wall", "RuinStone", Vector3(cx, h * 0.5, zs * (hz - t * 0.5)), Vector3(bay + 0.02, h, t), stone.call(), Basis.IDENTITY, true)
		for b in bays + 1: # stepped buttresses at every bay line
			var x := -hx + bay * float(b)
			put.call("buttress", "RuinStone", Vector3(x, 1.4, zs * (hz + 0.45)), Vector3(0.9, 2.8, 0.9), stone.call())
			put.call("buttress", "RuinStone", Vector3(x, 3.1, zs * (hz + 0.2)), Vector3(0.75, 1.0, 0.5), stone.call())
	# The gable ends to their peak in courses: the barn's far silhouette.
	var peak := 4.2
	for xs in [-1.0, 1.0]:
		put.call("barn_wall", "RuinStone", Vector3(xs * (hx - t * 0.5), wall_h * 0.5, 0.0), Vector3(t, wall_h, size.y), stone.call(), Basis.IDENTITY, true)
		var courses := 12 # fine steps, so the gable reads as a slope and not a stair
		for c in courses:
			var w := size.y * (1.0 - (float(c) + 0.5) / float(courses))
			put.call("barn_gable", "RuinStone", Vector3(xs * (hx - t * 0.5), wall_h + peak * (float(c) + 0.5) / float(courses), 0.0),
				Vector3(t, peak / float(courses) + 0.02, w), stone.call(), Basis.IDENTITY, true)
	# Trusses across; the thatch over the standing part, the rest open to the sky.
	var pitch := atan2(peak, hz)
	var slope := Vector2(hz, peak).length()
	var standing := size.x * (1.0 - float(piece.fallen))
	var x_end := -hx + standing
	var trusses := int(size.x / 2.4)
	for k in trusses:
		var x := -hx + 1.2 + float(k) * (size.x - 2.4) / float(trusses - 1)
		if x > x_end and rng.randf() < 0.6:
			continue # gone with the roof
		put.call("barn_tie", "RuinWood", Vector3(x, wall_h + 0.1, 0.0), Vector3(0.28, 0.28, size.y - 0.6), OLD_TIMBER)
		for zs in [-1.0, 1.0]:
			put.call("barn_rafter", "RuinWood", Vector3(x, wall_h + peak * 0.5, zs * hz * 0.5), Vector3(0.22, 0.22, slope), OLD_TIMBER.darkened(0.05),
				Basis(Vector3.RIGHT, zs * pitch))
	for zs in [-1.0, 1.0]:
		put.call("barn_thatch", "RuinThatch", Vector3((-hx + x_end) * 0.5, wall_h + peak * 0.5 + 0.2, zs * hz * 0.5), Vector3(standing, 0.35, slope + 0.6),
			THATCH_ROT, Basis(Vector3.RIGHT, zs * pitch), true)
	# The threshing floor between the doors, the tithe heaped rotting at both ends.
	put.call("threshing_floor", "RuinStone", Vector3(0.0, 0.03, 0.0), Vector3(bay - 1.6, 0.06, size.y - 2.0), STREET_COBBLE)
	for xs in [-1.0, 1.0]:
		for k in 3:
			put.call("tithe_heap", "RuinThatch", Vector3(xs * (hx - 2.5 - float(k) * 1.4), 0.4 - float(k) * 0.08, rng.randf_range(-2.0, 2.0)),
				Vector3(rng.randf_range(2.0, 2.6), 0.8 - float(k) * 0.15, rng.randf_range(2.0, 3.0)), THATCH_ROT.darkened(rng.randf_range(0.05, 0.15)),
				Basis(Vector3.UP, rng.randf() * TAU))
	for k in 3: # rafters that came down with the roof
		var x := rng.randf_range(x_end, hx - 1.5)
		put.call("fallen_rafter", "RuinWood", Vector3(x, 0.5, rng.randf_range(-2.0, 2.0)), Vector3(0.22, 0.22, slope),
			OLD_TIMBER.darkened(0.1), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, rng.randf_range(0.2, 0.5)))


## The holy well's head: a low dressed-stone ring over dark water on a flagged apron, under a
## little shingled roof on four posts (whole, slumped onto one side, or gone to its stumps).
## The ridge and posts are drawn far, so the roof marks the spring from the road.
static func _wellhead(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var roof: String = piece.get("roof", "whole")
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	# The apron: worn flags in two rings, a few lifted or gone.
	for ring in [[1.55, 10], [2.0, 13]]:
		var d: float = ring[0]
		var n: int = ring[1]
		for i in n:
			if rng.randf() < 0.12:
				continue
			var a := TAU * (float(i) + rng.randf_range(-0.15, 0.15)) / float(n)
			put.call("well_flag", "RuinStone", Vector3(cos(a) * d, 0.03, sin(a) * d), Vector3(0.62, 0.06, 0.46),
				DRESSED.darkened(rng.randf_range(0.04, 0.16)), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)))
	# The ring: dressed stones, a little taller than a farm well's, mossed at the foot.
	var ring_n := 11
	for i in ring_n:
		var a := TAU * float(i) / float(ring_n)
		var h := 0.7 if rng.randf() > 0.12 else 0.45
		put.call("well_stone", "RuinStone", Vector3(cos(a) * 0.95, h * 0.5, sin(a) * 0.95), Vector3(0.6, h, 0.32),
			DRESSED.darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.UP, -a + PI * 0.5))
		put.call("well_moss", "RuinStone", Vector3(cos(a) * 1.0, 0.06, sin(a) * 1.0), Vector3(0.62, 0.12, 0.36),
			MOSS.darkened(rng.randf_range(0.1, 0.25)), Basis(Vector3.UP, -a + PI * 0.5))
	put.call("well_dark", "RuinStone", Vector3(0.0, 0.04, 0.0), Vector3(1.5, 0.04, 1.5), STONE_SOOT.darkened(0.25))
	# The roof's posts at the corners; the slumped roof lost the two on -x.
	var hx := 1.25
	var hz := 1.05
	var post_h := 2.2
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var h := post_h
			if roof == "gone" or (roof == "slumped" and sx < 0.0):
				h = rng.randf_range(0.4, 0.9)
			put.call("well_post", "RuinWood", Vector3(sx * hx, h * 0.5, sz * hz), Vector3(0.16, h, 0.16), OLD_TIMBER, Basis.IDENTITY, h > 1.5)
	if roof == "gone":
		# The roof's boards in the grass behind.
		for i in 3:
			put.call("well_board", "RuinWood", Vector3(rng.randf_range(-1.5, 1.5), 0.05, -rng.randf_range(2.4, 3.2)),
				Vector3(1.6, 0.05, 0.28), OLD_PLANK.darkened(rng.randf_range(0.05, 0.15)), Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)))
		return
	# A gable roof, its ridge along x; slumped, the whole roof drops onto the -x posts' stumps.
	var drop := Basis.IDENTITY
	var piv := Vector3(hx, post_h, 0.0) # it falls about the standing posts' tops
	if roof == "slumped":
		drop = Basis(Vector3.BACK, 0.55)
	var pitch := 0.55
	var slope := hz / cos(pitch) + 0.35
	var ridge_y := post_h + hz * tan(pitch)
	put.call("well_ridge", "RuinWood", piv + drop * (Vector3(0.0, ridge_y, 0.0) - piv), Vector3(hx * 2.0 + 0.5, 0.14, 0.14),
		OLD_TIMBER.darkened(0.06), drop, true)
	for sz in [-1.0, 1.0]:
		var c := Vector3(0.0, post_h + hz * 0.5 * tan(pitch), sz * hz * 0.5)
		put.call("well_roof", "RuinWood", piv + drop * (c - piv), Vector3(hx * 2.0 + 0.6, 0.08, slope),
			OLD_PLANK.darkened(rng.randf_range(0.08, 0.16)), drop * Basis(Vector3.RIGHT, sz * pitch), true)
	if roof == "whole":
		put.call("rope", "RuinWood", Vector3(0.15, post_h - 0.3, 0.0), Vector3(0.03, 1.2, 0.03), ROPE)
		put.call("bucket", "RuinRound", Vector3(0.15, post_h - 1.05, 0.0), Vector3(0.32, 0.3, 0.32), OLD_PLANK.darkened(0.1))


## The rag tree: an old, crooked thorn, long dead, its low limbs hung with the faded strips of
## cloth pilgrims tied on for the sick, each hanging down from where it was knotted.
static func _rag_tree(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var bark := Pal.OLD_ASH_BARK.lerp(Pal.TRUNK, rng.randf_range(0.1, 0.4)).darkened(0.08)
	var lean := Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)) * Basis(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
	var trunk_h := 1.6
	_put(out, r, o, rot, "tree_trunk", "RuinRound", lean * Vector3(0.0, trunk_h * 0.5, 0.0), Vector3(0.36, trunk_h, 0.36), bark, lean, true)
	var fork := lean * Vector3(0.0, trunk_h, 0.0)
	var limbs: Array = [] # [base, dir, length]
	for i in 5:
		var a := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / 5.0
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var limb_len := rng.randf_range(1.4, 2.0)
		var up := rng.randf_range(0.15, 0.4) # a thorn spreads low
		var dir := (out_dir * (1.0 - up) + Vector3.UP * up).normalized()
		var tilt := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -acos(clampf(dir.y, -1.0, 1.0)))
		_put(out, r, o, rot, "tree_limb", "RuinRound", fork + dir * limb_len * 0.5, Vector3(0.16, limb_len, 0.16), bark.darkened(0.04), tilt, true)
		limbs.append([fork, dir, limb_len])
		# Two twigs fork off each limb's tip, on outward and up, so the crown spreads like a thorn's.
		var tip := fork + dir * limb_len
		for side in [-1.0, 1.0]:
			var ta: float = a + side * rng.randf_range(0.3, 0.6)
			var t_up := rng.randf_range(RAG_TWIG_UP.x, RAG_TWIG_UP.y)
			var tdir := (Vector3(cos(ta), 0.0, sin(ta)) * (1.0 - t_up) + Vector3.UP * t_up).normalized()
			var t_len := rng.randf_range(0.55, 0.85)
			var t_tilt := Basis(Vector3.UP, -ta) * Basis(Vector3.BACK, -acos(clampf(tdir.y, -1.0, 1.0)))
			_put(out, r, o, rot, "tree_twig", "RuinRound", tip + tdir * t_len * 0.5, Vector3(0.07, t_len, 0.07), bark, t_tilt)
	# The rags: knotted along the limbs, hanging straight down, faded.
	for i in int(piece.get("rags", 10)):
		var limb: Array = limbs[i % limbs.size()]
		var at: Vector3 = limb[0] + limb[1] * limb[2] * rng.randf_range(0.35, 0.95)
		var hang := rng.randf_range(0.45, 0.75)
		var dye: Color = Pal.CLOTH[rng.randi() % Pal.CLOTH.size()]
		var faded := dye.lerp(Pal.LINEN, rng.randf_range(0.15, 0.45)).darkened(rng.randf_range(0.0, 0.12))
		faded.s = minf(faded.s, 0.4) # sun-faded, never a bright flag
		_put(out, r, o, rot, "rag", "RuinWood", at - Vector3(0.0, hang * 0.5 + 0.06, 0.0), Vector3(0.16, hang, 0.03), faded,
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)))

## A tanning pit: a square hole lined and rimmed with planks, full to near the top with dark
## bark liquor; sometimes a hide still hangs half in over the rim.
static func _tan_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var liquor := Pal.PEAT.lerp(Pal.SOOT, 0.35)
	_put(out, r, o, rot, "pit_liquor", "RuinStone", Vector3(0.0, 0.08, 0.0), Vector3(1.5, 0.04, 1.5), liquor)
	for k in 4:
		var a := float(k) * PI * 0.5
		var at := Vector3(sin(a), 0.0, cos(a)) * 0.78
		_put(out, r, o, rot, "pit_rim", "RuinWood", at + Vector3(0.0, 0.12, 0.0), Vector3(1.72, 0.24, 0.16),
			OLD_PLANK.darkened(rng.randf_range(0.08, 0.2)), Basis(Vector3.UP, a + rng.randf_range(-0.03, 0.03)))
	if piece.get("hide", false):
		var hide := Pal.HIDE_FLESH.lerp(Pal.LEATHER, 0.5).darkened(rng.randf_range(0.05, 0.15))
		_put(out, r, o, rot, "pit_hide", "RuinThatch", Vector3(0.2, 0.18, 0.62), Vector3(1.1, 0.04, 0.8), hide,
			Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.RIGHT, -0.35))


## A hide stretching frame: two posts and two rails, a hide laced taut between them (or gone,
## the bare frame left).
static func _hide_frame(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var wood := OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1))
	var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
	for x in [-0.95, 0.95]:
		_put(out, r, o, rot, "frame_post", "RuinWood", lean * Vector3(x, 1.0, 0.0), Vector3(0.12, 2.0, 0.12), wood, lean)
	for y in [0.45, 1.85]:
		_put(out, r, o, rot, "frame_rail", "RuinWood", lean * Vector3(0.0, y, 0.0), Vector3(2.0, 0.09, 0.09), wood, lean)
	if not piece.get("bare", false):
		var hide := Pal.HIDE_FLESH.lerp(Pal.LEATHER, rng.randf_range(0.3, 0.6)).darkened(rng.randf_range(0.0, 0.12))
		_put(out, r, o, rot, "frame_hide", "RuinThatch", lean * Vector3(0.0, 1.15, 0.0), Vector3(1.5, 1.2, 0.04), hide, lean)
## A bench of straw skeps: a plank on two stone legs, a row of coiled straw domes on it (three
## stacked rounds, each narrower), each with its dark entrance at the foot. If fallen, the last
## skep lies on its side in the grass in front.
static func _skep_bench(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length := 2.6
	for x in [-1.0, 1.0]:
		_put(out, r, o, rot, "bench_leg", "RuinStone", Vector3(x, 0.22, 0.0), Vector3(0.36, 0.44, 0.42), STONE.darkened(rng.randf_range(0.0, 0.1)))
	_put(out, r, o, rot, "bench_plank", "RuinWood", Vector3(0.0, 0.48, 0.0), Vector3(length, 0.08, 0.52), OLD_PLANK.darkened(rng.randf_range(0.0, 0.1)),
		Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)))
	var n: int = piece.get("skeps", 3)
	var fallen: bool = piece.get("fallen", false)
	var straw := Pal.SCRUB_DRY.darkened(0.08)
	for i in n:
		var x := (float(i) - float(n - 1) * 0.5) * (length - 0.5) / maxf(1.0, float(n - 1))
		var c := straw.darkened(rng.randf_range(0.0, 0.14))
		if fallen and i == n - 1:
			# Knocked off: on its side in front of the bench, mouth to the grass.
			var at := Vector3(x + rng.randf_range(-0.3, 0.3), 0.24, 0.85)
			_put(out, r, o, rot, "skep", "RuinRound", at, Vector3(0.5, 0.52, 0.5), c, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5))
			continue
		var y := 0.52
		for k in 4: # coiled straw: four rounds, each narrower, so the dome tapers to its top
			var w: float = [0.52, 0.46, 0.37, 0.22][k]
			var h: float = [0.16, 0.15, 0.13, 0.09][k]
			_put(out, r, o, rot, "skep", "RuinRound", Vector3(x, y + h * 0.5, 0.0), Vector3(w, h, w), c.darkened(0.03 * k))
			y += h
		_put(out, r, o, rot, "skep_door", "RuinStone", Vector3(x, 0.56, 0.24), Vector3(0.12, 0.07, 0.04), Pal.SOOT.lerp(straw, 0.3))


const PEAT_BACK_RUN := 1.1 ## how far the bank's turfed back slopes down behind it

## A peat bank: the moor's edge where it was cut, in two-metre spits of uneven height; the dark
## face of the cut toward +z, its top still heather, and the wet black floor in front with a few
## turves left lying where they were thrown.
static func _peat_bank(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.get("length", 12.0)
	var turf := Pal.DRY_GRASS.lerp(Pal.PEAT, 0.35).darkened(0.08)
	var face := Pal.PEAT.darkened(0.12)
	var wet := Pal.PEAT.lerp(Pal.SOOT, 0.3)
	var spits := int(round(length / 2.0))
	for i in spits:
		var x := -length * 0.5 + (float(i) + 0.5) * length / float(spits)
		var h := rng.randf_range(0.5, 0.8)
		_put(out, r, o, rot, "bank_turf", "RuinThatch", Vector3(x, h * 0.5, -0.8), Vector3(length / float(spits) + 0.04, h, 1.6), turf.darkened(rng.randf_range(0.0, 0.08)))
		_put(out, r, o, rot, "bank_face", "RuinStone", Vector3(x, h * 0.5, 0.01), Vector3(length / float(spits) + 0.04, h, 0.04), face.darkened(rng.randf_range(0.0, 0.08)))
		# The back of the bank runs down to the moor in a turfed slope, not a sheer wall.
		var tilt := atan2(h, PEAT_BACK_RUN)
		_put(out, r, o, rot, "bank_back", "RuinThatch", Vector3(x, h * 0.5 - 0.12, -1.6 - PEAT_BACK_RUN * 0.5),
			Vector3(length / float(spits) + 0.04, 0.24, sqrt(h * h + PEAT_BACK_RUN * PEAT_BACK_RUN) + 0.1), turf.darkened(rng.randf_range(0.02, 0.1)), Basis(Vector3.RIGHT, -tilt))
	_put(out, r, o, rot, "bank_floor", "RuinStone", Vector3(0.0, 0.03, 0.95), Vector3(length, 0.05, 1.8), wet)
	for k in rng.randi_range(3, 5):
		_put(out, r, o, rot, "loose_turf", "RuinStone", Vector3(rng.randf_range(-length * 0.45, length * 0.45), 0.1, rng.randf_range(0.4, 1.6)),
			Vector3(0.36, 0.14, 0.22), face.lightened(0.05), Basis(Vector3.UP, rng.randf() * TAU))


## A rick of turves stacked to dry: courses of cut blocks, each course turned across the one
## under it and a little smaller, the top ones dried paler.
static func _turf_stack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var layers: int = piece.get("layers", 3)
	for k in layers:
		var n: int = [3, 3, 2, 2, 1][mini(k, 4)]
		var dry := Pal.PEAT.lerp(Pal.BARE_EARTH, 0.15 + 0.2 * float(k) / maxf(1.0, float(layers - 1)))
		var turn := Basis(Vector3.UP, (PI * 0.5 if k % 2 == 1 else 0.0) + rng.randf_range(-0.08, 0.08))
		for a in n:
			for b in n:
				var at := turn * Vector3((float(a) - float(n - 1) * 0.5) * 0.4, 0.08 + float(k) * 0.15, (float(b) - float(n - 1) * 0.5) * 0.26)
				_put(out, r, o, rot, "turf", "RuinStone", at, Vector3(0.38, 0.14, 0.24), dry.darkened(rng.randf_range(0.0, 0.1)), turn)


## A salt pan: a low clay rim round a shallow floor, either still holding grey brine or dried
## to a cracked white crust.
static func _salt_pan(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var sz := RuinLayout.SALT_PAN
	var clay := Pal.MUD.lerp(Pal.BARE_EARTH, 0.4).darkened(rng.randf_range(0.0, 0.08))
	var crust := Pal.BONE.lerp(Pal.ROCK, 0.3)
	var brine := Pal.ROCK.lerp(Pal.LAKEBED, 0.4).darkened(0.25) ## grey standing brine
	var dry: bool = piece.get("dry", false)
	_put(out, r, o, rot, "pan_floor", "RuinStone", Vector3(0.0, 0.04, 0.0), Vector3(sz.x - 0.2, 0.04, sz.y - 0.2),
		crust.darkened(rng.randf_range(0.0, 0.08)) if dry else brine.darkened(rng.randf_range(0.0, 0.06)))
	for k in 4:
		var along_x := k < 2
		var s := -1.0 if k % 2 == 0 else 1.0
		var at := Vector3(0.0, 0.08, s * (sz.y * 0.5 - 0.06)) if along_x else Vector3(s * (sz.x * 0.5 - 0.06), 0.08, 0.0)
		var size := Vector3(sz.x, 0.16, 0.14) if along_x else Vector3(0.14, 0.16, sz.y)
		_put(out, r, o, rot, "pan_rim", "RuinStone", at, size, clay)
	if dry:
		for k in rng.randi_range(2, 4): # raked crust in little ridges
			_put(out, r, o, rot, "pan_crust", "RuinStone", Vector3(rng.randf_range(-0.9, 0.9), 0.08, rng.randf_range(-0.6, 0.6)),
				Vector3(rng.randf_range(0.5, 0.9), 0.05, 0.12), crust.lightened(0.04), Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))


## A heap of salt raked up by the boiling hut: three flattened rounds, each smaller, greyed by
## the weather, a wooden rake left leaning in it.
static func _salt_heap(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var salt := Pal.BONE.lerp(Pal.ROCK, 0.35)
	var y := 0.0
	for k in 3:
		var w: float = [1.6, 1.1, 0.6][k]
		var h: float = [0.3, 0.26, 0.2][k]
		_put(out, r, o, rot, "salt", "RuinRound", Vector3(rng.randf_range(-0.05, 0.05), y + h * 0.5, 0.0), Vector3(w, h, w * 0.9), salt.darkened(0.04 * k + rng.randf_range(0.0, 0.04)))
		y += h
	var lean := Basis(Vector3.BACK, 0.55) * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3))
	_put(out, r, o, rot, "rake_haft", "RuinWood", Vector3(0.55, 0.6, 0.1), Vector3(0.05, 1.5, 0.05), OLD_TIMBER, lean)


## Trodden earth: a yard worn bare and dark by feet and spilled liquor, a flat patch with a few
## darker wet stains on it.
static func _trodden_earth(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var half: Vector2 = piece.get("half", Vector2(2.0, 2.0))
	var earth := Pal.BARE_EARTH.lerp(Pal.MUD, 0.35)
	_put(out, r, o, rot, "trodden_earth", "RuinStone", Vector3(0.0, 0.015, 0.0), Vector3(half.x * 2.0, 0.02, half.y * 2.0), earth)
	for k in rng.randi_range(2, 4):
		_put(out, r, o, rot, "trodden_earth", "RuinStone", Vector3(rng.randf_range(-half.x, half.x) * 0.7, 0.025, rng.randf_range(-half.y, half.y) * 0.7),
			Vector3(rng.randf_range(0.8, 1.6), 0.02, rng.randf_range(0.6, 1.2)), earth.darkened(rng.randf_range(0.12, 0.22)), Basis(Vector3.UP, rng.randf() * TAU))


## A sawpit: a dark pit lined with boards along its long sides, spoil banked beyond them, two
## cross-beams over it carrying a squared log along x; part of the log already sawn into boards
## that lie on top, the long pit saw standing upright in the cut.
static func _saw_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var sz := RuinLayout.SAW_PIT
	_put(out, r, o, rot, "sawpit_floor", "RuinStone", Vector3(0.0, 0.02, 0.0), Vector3(sz.x, 0.04, sz.y), Pal.SOOT.lerp(Pal.BARE_EARTH, 0.35))
	for s in [-1.0, 1.0]:
		_put(out, r, o, rot, "pit_lining", "RuinWood", Vector3(0.0, 0.12, s * (sz.y * 0.5 + 0.04)), Vector3(sz.x + 0.2, 0.24, 0.08), OLD_PLANK.darkened(0.12))
		for k in 3: # spoil banked along the side
			_put(out, r, o, rot, "pit_spoil", "RuinRound", Vector3(-sz.x * 0.33 + float(k) * sz.x * 0.33, 0.15, s * (sz.y * 0.5 + 0.7)),
				Vector3(1.8, 0.3, 0.9), Pal.BARE_EARTH.darkened(rng.randf_range(0.04, 0.14)))
	for x in [-1.7, 1.7]:
		_put(out, r, o, rot, "pit_beam", "RuinWood", Vector3(x, 0.32, 0.0), Vector3(0.18, 0.18, sz.y + 1.0), OLD_TIMBER)
	var log_c := Pal.TRUNK.darkened(0.05)
	var cut := FRESH_CUT.darkened(0.2)
	var length := sz.x - 0.2
	var sawn: float = piece.get("sawn", 0.5)
	_put(out, r, o, rot, "saw_log", "RuinWood", Vector3(0.0, 0.66, 0.0), Vector3(length, 0.48, 0.48), log_c)
	_put(out, r, o, rot, "saw_log_end", "RuinWood", Vector3(length * 0.5 + 0.01, 0.66, 0.0), Vector3(0.02, 0.46, 0.46), cut)
	# Boards already sawn off the near end, laid back on top of the log.
	var bl := length * sawn
	for k in 2:
		_put(out, r, o, rot, "sawn_board", "RuinWood", Vector3(-length * 0.5 + bl * 0.5, 0.92 + float(k) * 0.05, rng.randf_range(-0.06, 0.06)),
			Vector3(bl, 0.04, 0.42), cut.darkened(0.05 * k), Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)))
	# The pit saw standing in the cut where they stopped.
	var sx := -length * 0.5 + bl
	_put(out, r, o, rot, "pit_saw", "RuinWood", Vector3(sx, 0.75, 0.0), Vector3(0.03, 1.9, 0.22), IRON)
	_put(out, r, o, rot, "pit_saw_handle", "RuinWood", Vector3(sx, 1.72, 0.0), Vector3(0.06, 0.06, 0.5), OLD_TIMBER)


## A stack of sawn boards drying: courses of boards along x with cross-sticks between them so
## the air gets through, the top course a little askew.
static func _plank_stack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var rows: int = piece.get("rows", 5)
	var board := FRESH_CUT.darkened(0.25).lerp(OLD_PLANK, 0.4)
	var y := 0.0
	for k in rows:
		_put(out, r, o, rot, "stack_stick", "RuinWood", Vector3(-1.1, y + 0.03, 0.0), Vector3(0.06, 0.06, 1.2), OLD_TIMBER)
		_put(out, r, o, rot, "stack_stick", "RuinWood", Vector3(1.1, y + 0.03, 0.0), Vector3(0.06, 0.06, 1.2), OLD_TIMBER)
		y += 0.06
		var skew := rng.randf_range(-0.08, 0.08) if k == rows - 1 else rng.randf_range(-0.015, 0.015)
		for b in 4:
			_put(out, r, o, rot, "stack_board", "RuinWood", Vector3(rng.randf_range(-0.05, 0.05), y + 0.025, -0.45 + float(b) * 0.3),
				Vector3(3.0, 0.05, 0.26), board.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.UP, skew))
		y += 0.05


## Stepping stones: big flat-topped stones every FORD_STEP along +z across the river, each
## standing from the river bed to just over the water (or just over the bank where the ground is
## dry), a little off the line and turned as they were rolled in; the wet ones darker.
static func _ford_stones(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var water := WorldGen.water_level()
	# Walk out along +z to where the ground drops under the water and comes up the far side.
	var z_in := -1.0
	var z_out := -1.0
	var w := 0.0
	while w < IslandGen.FORD_SPAN:
		var h := RuinLayout.to_world(r, o + Vector2(0.0, w).rotated(-rot)).y
		if z_in < 0.0 and h < water:
			z_in = w
		elif z_in >= 0.0 and h > water + 0.2:
			z_out = w
			break
		w += 0.5
	if z_in < 0.0 or z_out < 0.0:
		return
	# The path worn down to the water by everyone who crossed here, and up out of it on the far
	# side: a strip of trodden earth, wandering a little, that stops where the stones begin.
	var drift := 0.0
	var pz := -RuinLayout.FORD_PATH_BACK
	while pz < z_in - 1.6:
		drift = clampf(drift + rng.randf_range(-0.12, 0.12), -0.4, 0.4)
		_put(out, r, o, rot, "ford_path", "RuinStone", Vector3(drift, 0.025, pz + 0.5), Vector3(rng.randf_range(1.0, 1.3), 0.03, 1.1), STREET_EARTH.darkened(rng.randf_range(0.0, 0.06)))
		pz += 1.0
	pz = z_out + 1.6
	drift = 0.0
	while pz < z_out + 1.6 + FORD_PATH_FAR:
		drift = clampf(drift + rng.randf_range(-0.12, 0.12), -0.4, 0.4)
		_put(out, r, o, rot, "ford_path", "RuinStone", Vector3(drift, 0.025, pz + 0.5), Vector3(rng.randf_range(1.0, 1.3), 0.03, 1.1), STREET_EARTH.darkened(rng.randf_range(0.0, 0.06)))
		pz += 1.0
	var z := z_in - 1.5
	var to := z_out + 1.5
	while z <= to:
		var local := Vector2(rng.randf_range(-0.18, 0.18), z)
		var g := RuinLayout.to_world(r, o + local.rotated(-rot)).y
		var top := maxf(g + 0.18, water + FORD_FREEBOARD) - g # above the ground under it
		var h := top + 0.5 # down into the bed
		var sw := rng.randf_range(0.6, 0.8)
		var wet := g < water
		var c := (STONE_DARK if wet else STONE).darkened(rng.randf_range(0.0, 0.1))
		_put(out, r, o, rot, "ford_stone", "RuinStone", Vector3(local.x, top - h * 0.5, local.y), Vector3(sw, h, sw * rng.randf_range(0.75, 0.95)), c,
			Basis(Vector3.UP, rng.randf() * TAU))
		z += FORD_STEP


## A lime kiln: courses of dry stone in a ring, each stepped in a little, a draw arch through
## the lower courses toward +z with the dark eye of the kiln inside, the pot at the top black
## with old burning; a few stones fallen from the rim.
static func _lime_kiln(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var courses: int = piece.get("courses", 5)
	var n := 12
	for c in courses:
		var rad := KILN_RADIUS - 0.09 * float(c)
		var y := KILN_COURSE * (float(c) + 0.5)
		var twist := (PI / float(n)) * float(c % 2)
		for k in n:
			var a := TAU * float(k) / float(n) + twist
			# The draw arch: the front stones of the lower courses are left out.
			if c < 2 and absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.4:
				continue
			if c == courses - 1 and rng.randf() < 0.25:
				continue # gaps in the rim where stones have fallen
			var at := Vector3(cos(a) * rad, y, sin(a) * rad)
			var tone := STONE.darkened(rng.randf_range(0.02, 0.14)) if c > 0 else STONE_DARK
			_put(out, r, o, rot, "kiln_stone", "RuinStone", at, Vector3(0.62, KILN_COURSE - 0.04, rad * TAU / float(n) + 0.06), tone,
				Basis(Vector3.UP, -a))
	# The lintel over the arch, and the dark eye of the kiln behind it.
	_put(out, r, o, rot, "kiln_lintel", "RuinStone", Vector3(0.0, KILN_COURSE * 2.0 + 0.12, KILN_RADIUS - 0.1), Vector3(1.4, 0.24, 0.6), STONE_DARK)
	_put(out, r, o, rot, "kiln_eye", "RuinStone", Vector3(0.0, KILN_COURSE, KILN_RADIUS - 0.75), Vector3(0.9, KILN_COURSE * 2.0, 0.08), Pal.SOOT.lerp(STONE_SOOT, 0.4))
	# The pot: the burned top, black and pale with lime.
	var top := KILN_COURSE * float(courses)
	_put(out, r, o, rot, "kiln_pot", "RuinRound", Vector3(0.0, top - 0.1, 0.0), Vector3((KILN_RADIUS - 0.09 * float(courses)) * 1.4, 0.08, (KILN_RADIUS - 0.09 * float(courses)) * 1.4), STONE_SOOT)
	for k in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		_put(out, r, o, rot, "kiln_fallen", "RuinStone", Vector3(cos(a), 0.0, sin(a)) * (KILN_RADIUS + rng.randf_range(0.5, 1.4)) + Vector3(0.0, 0.18, 0.0),
			Vector3(0.6, 0.36, 0.42), STONE.darkened(rng.randf_range(0.04, 0.16)), Basis(Vector3.UP, rng.randf() * TAU))


## A clay pit: a shallow dug hollow of wet grey clay, the spoil banked round three sides and a
## few cut lumps left lying.
static func _clay_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var sz := RuinLayout.CLAY_PIT
	var clay := Pal.MUD.lerp(Pal.ROCK, 0.45)
	_put(out, r, o, rot, "clay_floor", "RuinStone", Vector3(0.0, 0.02, 0.0), Vector3(sz.x, 0.04, sz.y), clay.darkened(0.12))
	for k in 3:
		_put(out, r, o, rot, "clay_spoil", "RuinRound", Vector3(-sz.x * 0.33 + float(k) * sz.x * 0.33, 0.14, -sz.y * 0.5 - 0.6),
			Vector3(1.6, 0.28, 0.9), Pal.BARE_EARTH.lerp(clay, 0.3).darkened(rng.randf_range(0.02, 0.12)))
	for s in [-1.0, 1.0]:
		_put(out, r, o, rot, "clay_spoil", "RuinRound", Vector3(s * (sz.x * 0.5 + 0.6), 0.12, 0.0), Vector3(0.9, 0.24, 1.6), Pal.BARE_EARTH.lerp(clay, 0.3).darkened(rng.randf_range(0.02, 0.12)))
	for k in rng.randi_range(3, 5):
		_put(out, r, o, rot, "clay_lump", "RuinStone", Vector3(rng.randf_range(-sz.x * 0.4, sz.x * 0.4), 0.09, rng.randf_range(-sz.y * 0.4, sz.y * 0.4)),
			Vector3(0.32, 0.14, 0.24), clay.lightened(0.04), Basis(Vector3.UP, rng.randf() * TAU))


## A potter's kiln: a squat round kiln of clay-daubed stone, its dome drawing in course by
## course to a smoke hole, the dark firing mouth low on its front (+z) and a few fired bricks
## fallen from the top. The body is seen from far off.
static func _pottery_kiln(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var daub := CLAY.darkened(0.1)
	var y := 0.0
	var rads := [1.0, 0.97, 0.88, 0.72, 0.5]
	var hs := [0.5, 0.42, 0.36, 0.3, 0.24]
	for k in rads.size():
		var rad: float = POT_KILN_RADIUS * float(rads[k])
		var h: float = hs[k]
		_put(out, r, o, rot, "pot_kiln", "RuinRound", Vector3(0.0, y + h * 0.5, 0.0), Vector3(rad * 2.0, h, rad * 2.0),
			(STONE_DARK if k == 0 else daub).darkened(rng.randf_range(0.0, 0.06)), Basis.IDENTITY, true)
		y += h
	_put(out, r, o, rot, "pot_kiln_vent", "RuinRound", Vector3(0.0, y + 0.02, 0.0), Vector3(0.36, 0.04, 0.36), STONE_SOOT)
	_put(out, r, o, rot, "pot_kiln_mouth", "RuinStone", Vector3(0.0, 0.3, POT_KILN_RADIUS - 0.05), Vector3(0.55, 0.55, 0.2), STONE_SOOT)
	_put(out, r, o, rot, "pot_kiln_ash", "RuinStone", Vector3(0.0, 0.02, POT_KILN_RADIUS + 0.4), Vector3(0.8, 0.04, 0.6), Pal.FIRE_CHAR.lerp(Pal.ROCK, 0.5))
	for k in rng.randi_range(2, 4):
		var a := rng.randf_range(-PI, PI)
		var d := POT_KILN_RADIUS + rng.randf_range(0.3, 0.9)
		_put(out, r, o, rot, "kiln_brick", "RuinStone", Vector3(cos(a) * d, 0.06, sin(a) * d), Vector3(0.24, 0.1, 0.12), daub.lightened(0.05),
			Basis(Vector3.UP, rng.randf() * TAU))


## A drying board: a long plank on two stone blocks, pots of a few sizes stood along it to dry,
## one or two knocked off and lying in the grass.
static func _ware_board(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	for x in [-1.1, 1.1]:
		_put(out, r, o, rot, "board_block", "RuinStone", Vector3(x, 0.2, 0.0), Vector3(0.35, 0.4, 0.45), STONE)
	_put(out, r, o, rot, "ware_plank", "RuinWood", Vector3(0.0, 0.43, 0.0), Vector3(2.9, 0.06, 0.4), OLD_PLANK)
	var n: int = piece.get("pots", 6)
	var fallen := rng.randi_range(1, 2)
	for k in n:
		var w := rng.randf_range(0.2, 0.32)
		var h := rng.randf_range(0.24, 0.42)
		var c := CLAY.darkened(rng.randf_range(0.0, 0.12))
		if k < fallen:
			_put(out, r, o, rot, "ware_pot", "RuinRound", Vector3(rng.randf_range(-1.4, 1.4), w * 0.5, rng.randf_range(0.5, 0.9)), Vector3(w, h, w), c,
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5))
		else:
			_put(out, r, o, rot, "ware_pot", "RuinRound", Vector3(-1.25 + 2.5 * (float(k - fallen) + 0.5) / float(n - fallen), 0.46 + h * 0.5, 0.0), Vector3(w, h, w), c)


## A kick wheel: a heavy stone flywheel low down turned by the foot, an axle up to the small
## wooden wheelhead with a half-thrown pot slumped on it, and a block to sit on.
static func _potters_wheel(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	_put(out, r, o, rot, "kick_wheel", "RuinRound", Vector3(0.0, 0.12, 0.0), Vector3(0.8, 0.14, 0.8), STONE_DARK)
	_put(out, r, o, rot, "wheel_axle", "RuinWood", Vector3(0.0, 0.42, 0.0), Vector3(0.07, 0.6, 0.07), OLD_TIMBER)
	_put(out, r, o, rot, "wheelhead", "RuinRound", Vector3(0.0, 0.74, 0.0), Vector3(0.44, 0.05, 0.44), OLD_PLANK)
	_put(out, r, o, rot, "slumped_pot", "RuinRound", Vector3(0.03, 0.82, 0.0), Vector3(0.22, 0.12, 0.2), Pal.MUD.lerp(Pal.ROCK, 0.45),
		Basis(Vector3.BACK, rng.randf_range(-0.25, 0.25)))
	_put(out, r, o, rot, "wheel_seat", "RuinWood", Vector3(0.0, 0.25, -0.75), Vector3(0.45, 0.5, 0.35), OLD_TIMBER.darkened(0.05))


## A waster heap: the broken and misfired pots thrown out of the kiln over the years, a low
## mound of earth and sherds with curved pieces lying loose round its foot.
static func _waster_heap(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	_put(out, r, o, rot, "waster_mound", "RuinRound", Vector3(0.0, 0.18, 0.0), Vector3(2.4, 0.36, 2.0), Pal.BARE_EARTH.lerp(CLAY, 0.5).darkened(0.08))
	_put(out, r, o, rot, "waster_mound", "RuinRound", Vector3(0.1, 0.44, -0.05), Vector3(1.3, 0.2, 1.1), Pal.BARE_EARTH.lerp(CLAY, 0.6).darkened(0.04))
	for k in int(piece.get("shards", 14)):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 1.5)
		var up := 0.5 - d * 0.35 if d < 1.0 else 0.04
		_put(out, r, o, rot, "waster_shard", "RuinStone", Vector3(cos(a) * d, maxf(0.04, up), sin(a) * d * 0.85),
			Vector3(rng.randf_range(0.14, 0.26), 0.04, rng.randf_range(0.1, 0.18)), CLAY.darkened(rng.randf_range(0.0, 0.2)),
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)))


## Contraband: kegs stood and stacked under an oiled tarp, the tarp pulled down over them and
## weighted at its edges with beach stones, one corner turned back to show the kegs.
static func _contraband(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var stave := Pal.WORKED_WOOD.lerp(Pal.ROCK, 0.3).darkened(0.12)
	var n: int = piece.get("kegs", 6)
	var low := mini(n, 4)
	for k in low: # the bottom row, standing
		var x := -1.05 + 2.1 * (float(k) + 0.5) / float(low)
		var c := stave.darkened(rng.randf_range(0.0, 0.1))
		_put(out, r, o, rot, "keg", "RuinRound", Vector3(x, 0.36, rng.randf_range(-0.08, 0.08)), Vector3(0.5, 0.72, 0.5), c)
		for y in [0.14, 0.58]:
			_put(out, r, o, rot, "keg_hoop", "RuinRound", Vector3(x, y, 0.0), Vector3(0.53, 0.04, 0.53), IRON)
	for k in n - low: # the rest lying on top, across the row
		var x := -0.6 + 1.2 * (float(k) + 0.5) / float(maxi(1, n - low))
		_put(out, r, o, rot, "keg", "RuinRound", Vector3(x, 0.98, 0.0), Vector3(0.46, 0.66, 0.46), stave.darkened(rng.randf_range(0.0, 0.1)),
			Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU))
	var tarp := Pal.COAT.lerp(Pal.ROCK, 0.25)
	var top := 1.3 if n > low else 0.78
	_put(out, r, o, rot, "tarp", "RuinThatch", Vector3(0.0, top, -0.05), Vector3(2.5, 0.04, 1.0), tarp)
	for s in [-1.0, 1.0]:
		var drop := Basis(Vector3.RIGHT, s * 1.05)
		_put(out, r, o, rot, "tarp", "RuinThatch", Vector3(0.0, top * 0.5, s * 0.62) + Vector3(0.0, 0.0, -0.05), Vector3(2.5, 0.04, top * 0.95), tarp.darkened(0.06), drop)
	for k in rng.randi_range(4, 6):
		var x := rng.randf_range(-1.2, 1.2)
		var z := (0.95 if k % 2 == 0 else -1.05) + rng.randf_range(-0.05, 0.05)
		_put(out, r, o, rot, "tarp_stone", "RuinStone", Vector3(x, 0.1, z), Vector3(0.3, 0.2, 0.26), Pal.ROCK.darkened(rng.randf_range(0.0, 0.15)),
			Basis(Vector3.UP, rng.randf() * TAU))


## A signal post: a pole with a short arm reaching toward the sea (+z), the lantern hanging from
## it long since dark, a coil of rope at the foot.
static func _lantern_post(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
	_put(out, r, o, rot, "signal_post", "RuinWood", Vector3(0.0, 1.5, 0.0), Vector3(0.14, 3.0, 0.14), OLD_TIMBER, lean)
	_put(out, r, o, rot, "signal_arm", "RuinWood", Vector3(0.0, 2.85, 0.35), Vector3(0.08, 0.08, 0.8), OLD_TIMBER, lean)
	_put(out, r, o, rot, "signal_lantern", "RuinWood", Vector3(0.0, 2.5, 0.68), Vector3(0.22, 0.32, 0.22), IRON)
	_put(out, r, o, rot, "signal_glass", "RuinStone", Vector3(0.0, 2.5, 0.68), Vector3(0.18, 0.2, 0.24), Pal.ROCK.darkened(0.3))
	_put(out, r, o, rot, "rope_coil", "RuinRound", Vector3(0.35, 0.06, -0.25), Vector3(0.5, 0.1, 0.5), ROPE.darkened(0.1))


## An ice house: a round mound of earth and turf drawn in to a rounded top, a passage of dressed
## stone running out of its front (+z) with a slab roof over the inner half, the dark doorway
## at its back, and the torn-off door lying in the grass. The mound is seen from far off.
static func _ice_mound(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var R := RuinLayout.ICE_MOUND
	var turf := Pal.DRY_GRASS.lerp(Pal.GRASS, 0.3).lerp(Pal.MOSS, 0.25).darkened(0.12)
	var rads := [1.0, 0.88, 0.7, 0.45]
	var hs := [0.9, 0.8, 0.6, 0.4]
	var y := 0.0
	for k in rads.size():
		var h: float = hs[k]
		_put(out, r, o, rot, "ice_mound", "RuinRound", Vector3(0.0, y + h * 0.5 - 0.1, 0.0), Vector3(R * 2.0 * float(rads[k]), h + 0.1, R * 2.0 * float(rads[k])),
			turf.darkened(rng.randf_range(0.0, 0.06)), Basis.IDENTITY, true)
		y += h
	# The passage: two stone walls out from the mound's face, the inner half roofed with slabs.
	var z0 := R - 1.2
	var z1 := R + 1.0
	for s in [-1.0, 1.0]:
		_put(out, r, o, rot, "ice_passage", "RuinStone", Vector3(s * 0.85, 0.8, (z0 + z1) * 0.5), Vector3(0.4, 1.6, z1 - z0), STONE.darkened(rng.randf_range(0.0, 0.08)))
	_put(out, r, o, rot, "ice_lintel", "RuinStone", Vector3(0.0, 1.7, z0 + 0.7), Vector3(2.1, 0.22, 1.4), STONE_DARK)
	_put(out, r, o, rot, "ice_doorway", "RuinStone", Vector3(0.0, 0.7, z0 - 0.02), Vector3(1.0, 1.4, 0.1), STONE_SOOT)
	_put(out, r, o, rot, "ice_floor", "RuinStone", Vector3(0.0, 0.03, (z0 + z1) * 0.5), Vector3(1.3, 0.05, z1 - z0), STONE_DARK.darkened(0.1))
	_put(out, r, o, rot, "ice_door", "RuinWood", Vector3(float(piece.get("door_side", 1.0)) * rng.randf_range(1.6, 2.0), 0.06, z1 + 0.7), Vector3(0.9, 0.08, 1.4), OLD_PLANK.darkened(0.08),
		Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)))


## Straw bales for packing the ice: square bales stacked two high, one fallen and burst.
static func _straw_bales(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var straw := Pal.SCRUB_DRY.lerp(Pal.ROCK, 0.2)
	var n: int = piece.get("bales", 4)
	for k in n:
		var top := k >= 3
		var x := (float(k % 3) - 1.0) * 0.95 if not top else (float(k - 3) - 0.5) * 0.95
		_put(out, r, o, rot, "straw_bale", "RuinThatch", Vector3(x + rng.randf_range(-0.05, 0.05), 0.25 + (0.5 if top else 0.0), rng.randf_range(-0.06, 0.06)), Vector3(0.9, 0.48, 0.55),
			straw.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)))
	_put(out, r, o, rot, "loose_straw", "RuinThatch", Vector3(rng.randf_range(-0.6, 0.6), 0.05, 0.9), Vector3(1.2, 0.1, 0.8), straw.darkened(0.08), Basis(Vector3.UP, rng.randf() * TAU))


## A fish weir: from the water's edge (found by walking out along +z) two lines of stakes run
## out into the river and meet in a point downstream of the bank, wattle woven between them at the
## water line, and two wicker traps lashed at the point. Stakes on dry ground are left out.
static func _weir(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var water := WorldGen.water_level()
	var z_in := -1.0
	var w := 0.0
	while w < IslandGen.WEIR_BANK.y + 2.0:
		if RuinLayout.to_world(r, o + Vector2(0.0, w).rotated(-rot)).y < water:
			z_in = w
			break
		w += 0.25
	if z_in < 0.0:
		return
	var tip := Vector2(0.0, z_in + WEIR_REACH)
	var wattle := OLD_PLANK.lerp(Pal.SCRUB_DRY, 0.35).darkened(0.08)
	for s in [-1.0, 1.0]:
		var start := Vector2(s * WEIR_ARM, z_in - 0.3)
		var arm := tip - start
		var n := int(ceil(arm.length() / 0.55))
		var prev := Vector3.INF
		for k in n + 1:
			var at := start + arm * float(k) / float(n)
			var g := RuinLayout.to_world(r, o + at.rotated(-rot)).y
			if g > water + 0.15:
				continue
			var top := water + rng.randf_range(0.45, 0.7) - g
			_put(out, r, o, rot, "weir_stake", "RuinWood", Vector3(at.x, top * 0.5 - 0.2, at.y), Vector3(0.09, top + 0.4, 0.09), OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1)),
				Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06)))
			var here := Vector3(at.x, water - g + 0.12, at.y)
			if prev != Vector3.INF:
				var mid := (prev + here) * 0.5
				var span := Vector2(here.x - prev.x, here.z - prev.z)
				_put(out, r, o, rot, "weir_wattle", "RuinWood", Vector3(mid.x, here.y, mid.z), Vector3(0.06, 0.34, span.length() + 0.04), wattle.darkened(rng.randf_range(0.0, 0.08)),
					Basis(Vector3.UP, atan2(span.x, span.y)))
			prev = here
	# The traps at the point, long wicker cones lying in the stream, mouths to the weir.
	for k in 2:
		var at := tip + Vector2((float(k) - 0.5) * 0.5, 0.9)
		var g := RuinLayout.to_world(r, o + at.rotated(-rot)).y
		_put(out, r, o, rot, "weir_trap", "RuinRound", Vector3(at.x, water - g + 0.05, at.y), Vector3(0.42, 1.3, 0.42), wattle.lightened(0.04),
			Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, rng.randf() * TAU))


## Spare fish traps piled on the bank: long wicker cones lying every which way, one stood on end.
static func _trap_pile(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var wattle := OLD_PLANK.lerp(Pal.SCRUB_DRY, 0.35).darkened(0.04)
	var n: int = piece.get("traps", 3)
	for k in n:
		var c := wattle.darkened(rng.randf_range(0.0, 0.1))
		if k == n - 1:
			_put(out, r, o, rot, "spare_trap", "RuinRound", Vector3(0.8, 0.6, 0.4), Vector3(0.4, 1.2, 0.4), c)
		else:
			_put(out, r, o, rot, "spare_trap", "RuinRound", Vector3(rng.randf_range(-0.5, 0.3), 0.2 + 0.3 * float(k >> 1), float(k) * 0.42 - 0.4), Vector3(0.4, 1.2, 0.4), c,
				Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.FORWARD, PI * 0.5))


## A tar kiln's funnel pit: a ring of stones round a black, tar-soaked hollow, a few split pine
## stumps still stacked in the middle half burned, and a plank channel leading out of the ring to
## +z where the tar ran down into a barrel.
static func _tar_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var R := RuinLayout.TAR_PIT
	var tar := Pal.SOOT.lerp(Pal.ROCK, 0.15)
	_put(out, r, o, rot, "tar_floor", "RuinRound", Vector3(0.0, 0.02, 0.0), Vector3(R * 2.0, 0.04, R * 2.0), tar)
	var n := 14
	for k in n:
		var a := TAU * (float(k) + rng.randf_range(-0.15, 0.15)) / float(n)
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.22:
			continue # the gap where the channel leaves the ring
		var sh := rng.randf_range(0.28, 0.5)
		_put(out, r, o, rot, "tar_ring", "RuinStone", Vector3(cos(a) * R, sh * 0.5, sin(a) * R), Vector3(rng.randf_range(0.45, 0.75), sh, rng.randf_range(0.4, 0.6)), STONE_DARK.darkened(rng.randf_range(0.1, 0.25)),
			Basis(Vector3.UP, -a + rng.randf_range(-0.2, 0.2)))
	for k in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, R * 0.5)
		_put(out, r, o, rot, "tar_wood", "RuinWood", Vector3(cos(a) * d, 0.18 + 0.12 * float(k % 2), sin(a) * d), Vector3(0.22, 0.2, 0.9),
			CHAR_BROWN.darkened(rng.randf_range(0.0, 0.15)), Basis(Vector3.UP, rng.randf() * TAU))
	# The channel: two planks in a V down to the barrel.
	var run := 2.6
	for s in [-1.0, 1.0]:
		_put(out, r, o, rot, "tar_channel", "RuinWood", Vector3(s * 0.1, 0.12, R + run * 0.5), Vector3(0.04, 0.2, run), OLD_PLANK.darkened(0.2),
			Basis(Vector3.BACK, s * 0.6))
	_put(out, r, o, rot, "tar_run", "RuinStone", Vector3(0.0, 0.05, R + run * 0.5), Vector3(0.12, 0.03, run), tar)
	_put(out, r, o, rot, "tar_catch", "RuinRound", Vector3(0.0, 0.3, R + run + 0.3), Vector3(0.55, 0.6, 0.55), Pal.WORKED_WOOD.lerp(Pal.ROCK, 0.3).darkened(0.15))
	_put(out, r, o, rot, "tar_catch_top", "RuinRound", Vector3(0.0, 0.61, R + run + 0.3), Vector3(0.5, 0.02, 0.5), tar)


## Barrels of tar stood together, hooped, their tops black; one tipped over and leaking.
static func _tar_barrels(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var stave := Pal.WORKED_WOOD.lerp(Pal.ROCK, 0.3).darkened(0.15)
	var tar := Pal.SOOT.lerp(Pal.ROCK, 0.3)
	var n: int = piece.get("barrels", 4)
	for k in n:
		var a := TAU * float(k) / float(n)
		var at := Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45) if n > 1 else Vector3.ZERO
		if k == n - 1:
			at = Vector3(1.4, 0.0, 0.3)
			var lie := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5)
			_put(out, r, o, rot, "tar_barrel", "RuinRound", at + Vector3(0.0, 0.3, 0.0), Vector3(0.6, 0.8, 0.6), stave.darkened(rng.randf_range(0.0, 0.08)), lie)
			_put(out, r, o, rot, "tar_spill", "RuinRound", at + Vector3(0.5, 0.02, 0.2), Vector3(1.0, 0.03, 0.8), tar)
			continue
		_put(out, r, o, rot, "tar_barrel", "RuinRound", at + Vector3(0.0, 0.4, 0.0), Vector3(0.6, 0.8, 0.6), stave.darkened(rng.randf_range(0.0, 0.08)))
		_put(out, r, o, rot, "tar_barrel_top", "RuinRound", at + Vector3(0.0, 0.81, 0.0), Vector3(0.54, 0.02, 0.54), tar)
		for y in [0.15, 0.65]:
			_put(out, r, o, rot, "barrel_hoop", "RuinRound", at + Vector3(0.0, y, 0.0), Vector3(0.63, 0.04, 0.63), IRON)


## A lookout tree: a tall dead trunk, its crown lopped, a few broken stubs of branch; a square
## platform of planks round it at `height` on four braces, a rail along two sides, rungs nailed
## up the trunk's +z side to a gap in the boards, and a rope hanging from the platform's edge.
## Trunk and platform are seen from far off.
static func _lookout_tree(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var h: float = piece.get("height", 4.6)
	var bark := Pal.OLD_ASH_BARK.lerp(Pal.ROCK, 0.3).darkened(0.1)
	var top := h + rng.randf_range(2.2, 3.0)
	_put(out, r, o, rot, "lookout_trunk", "RuinRound", Vector3(0.0, top * 0.5, 0.0), Vector3(0.7, top, 0.7), bark, Basis.IDENTITY, true)
	_put(out, r, o, rot, "lookout_root", "RuinRound", Vector3(0.0, 0.2, 0.0), Vector3(1.2, 0.4, 1.2), bark.darkened(0.06))
	for k in rng.randi_range(2, 3):
		var a := rng.randf() * TAU
		var y := h + rng.randf_range(0.8, top - h - 0.3)
		var tilt := Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, -0.9)
		_put(out, r, o, rot, "lookout_stub", "RuinRound", Vector3(cos(a) * 0.45, y, -sin(a) * 0.45), Vector3(0.16, 0.9, 0.16), bark.darkened(0.04), tilt)
	var deck := OLD_PLANK.darkened(0.05)
	for k in 5:
		var z := -1.1 + 0.55 * float(k)
		if k == 4:
			# the hatch: the boards stop short on the ladder side
			_put(out, r, o, rot, "lookout_deck", "RuinWood", Vector3(-0.75, h, z), Vector3(1.0, 0.07, 0.5), deck.darkened(rng.randf_range(0.0, 0.08)), Basis.IDENTITY, true)
			_put(out, r, o, rot, "lookout_deck", "RuinWood", Vector3(0.75, h, z), Vector3(1.0, 0.07, 0.5), deck.darkened(rng.randf_range(0.0, 0.08)), Basis.IDENTITY, true)
			continue
		_put(out, r, o, rot, "lookout_deck", "RuinWood", Vector3(0.0, h, z), Vector3(2.5, 0.07, 0.5), deck.darkened(rng.randf_range(0.0, 0.08)), Basis.IDENTITY, true)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var brace := Basis(Vector3.UP, atan2(sx, sz)) * Basis(Vector3.RIGHT, 0.7)
			_put(out, r, o, rot, "lookout_brace", "RuinWood", Vector3(sx * 0.55, h - 0.75, sz * 0.55), Vector3(0.08, 1.6, 0.08), OLD_TIMBER, brace)
	for sx in [-1.0, 1.0]:
		_put(out, r, o, rot, "lookout_rail", "RuinWood", Vector3(sx * 1.2, h + 0.55, 0.0), Vector3(0.06, 0.06, 2.5), OLD_TIMBER)
		for z in [-1.2, 0.0, 1.2]:
			_put(out, r, o, rot, "lookout_post", "RuinWood", Vector3(sx * 1.2, h + 0.3, z), Vector3(0.07, 0.6, 0.07), OLD_TIMBER)
	var rungs := int(floor((h - 0.55) / 0.4)) + 1 # the top rung just under the deck
	for k in rungs:
		_put(out, r, o, rot, "lookout_rung", "RuinWood", Vector3(0.0, 0.35 + 0.4 * float(k), 0.4), Vector3(0.5, 0.06, 0.06), OLD_TIMBER.darkened(rng.randf_range(0.0, 0.1)))
	_put(out, r, o, rot, "lookout_rope", "RuinWood", Vector3(-1.15, h * 0.5, -1.1), Vector3(0.04, h - 0.4, 0.04), ROPE.darkened(0.1))


## A bell pit: a dark shaft in a ring of spoil heaped round it. A fresh one (age 0) has a raw
## earth ring and a windlass over the hole, its rope going down, a basket by the rim; an old one
## (age toward 1) has slumped, its ring low and grassed over and the hole half filled.
static func _bell_pit(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var R := RuinLayout.BELL_PIT
	var age: float = piece.get("age", 0.0)
	var raw := Pal.BARE_EARTH.lerp(Pal.ROCK, 0.35).darkened(0.08)
	var grassed := Pal.DRY_GRASS.lerp(Pal.BARE_EARTH, 0.35).darkened(0.1)
	var spoil := raw.lerp(grassed, age)
	var h := lerpf(0.55, 0.25, age)
	var n := 8
	for k in n:
		var a := TAU * (float(k) + rng.randf_range(-0.2, 0.2)) / float(n)
		_put(out, r, o, rot, "pit_spoil", "RuinRound", Vector3(cos(a) * R, h * 0.5, sin(a) * R), Vector3(1.5, h, 1.1), spoil.darkened(rng.randf_range(0.0, 0.08)),
			Basis(Vector3.UP, -a))
	var hole := lerpf(R * 1.0, R * 0.6, age)
	_put(out, r, o, rot, "shaft_dark", "RuinRound", Vector3(0.0, 0.02, 0.0), Vector3(hole, 0.03, hole), Pal.SOOT.lerp(Pal.ROCK, 0.15).lerp(spoil, age * 0.5))
	if not bool(piece.get("windlass", false)):
		return
	# The windlass: two A-frame legs either side of the hole, the roller across them with its
	# crank, the rope hanging down the shaft.
	for s in [-1.0, 1.0]:
		for d in [-1.0, 1.0]:
			_put(out, r, o, rot, "windlass_leg", "RuinWood", Vector3(s * 1.05, 0.55, d * 0.28), Vector3(0.09, 1.2, 0.09), OLD_TIMBER, Basis(Vector3.RIGHT, d * 0.25))
	_put(out, r, o, rot, "windlass_roller", "RuinRound", Vector3(0.0, 1.1, 0.0), Vector3(0.18, 2.3, 0.18), OLD_TIMBER.darkened(0.05), Basis(Vector3.FORWARD, PI * 0.5))
	_put(out, r, o, rot, "windlass_crank", "RuinWood", Vector3(1.25, 0.95, 0.0), Vector3(0.05, 0.35, 0.05), OLD_TIMBER)
	_put(out, r, o, rot, "windlass_rope", "RuinWood", Vector3(0.1, 0.5, 0.0), Vector3(0.04, 1.2, 0.04), ROPE.darkened(0.1))
	_put(out, r, o, rot, "pit_basket", "RuinRound", Vector3(R + 0.5, 0.2, rng.randf_range(-0.6, 0.6)), Vector3(0.5, 0.4, 0.5), OLD_PLANK.lerp(Pal.SCRUB_DRY, 0.35))


## A haystack: a round stack of hay built up on a base of brushwood, bellied out then drawn in
## to a rounded top, the upper courses greyed by the weather. Seen far off.
static func _haystack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var hay := Pal.SCRUB_DRY.lerp(Pal.ROCK, 0.15)
	var tall: float = piece.get("height", 2.8)
	var widths := [2.2, 2.5, 2.4, 2.0, 1.4, 0.7]
	var dh := tall / float(widths.size())
	for k in widths.size():
		var w: float = float(widths[k]) * rng.randf_range(0.95, 1.05)
		_put(out, r, o, rot, "haystack", "RuinRound", Vector3(rng.randf_range(-0.04, 0.04), dh * (float(k) + 0.5), rng.randf_range(-0.04, 0.04)), Vector3(w, dh + 0.04, w),
			hay.darkened(0.04 * float(k) + rng.randf_range(0.0, 0.05)), Basis.IDENTITY, true)


## A row of stooks: sheaves stood up in pairs leaning together to dry, a little ragged, one or two
## knocked over in the stubble.
static func _stook_row(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var straw := Pal.SCRUB_DRY.lerp(Pal.BONE, 0.15).darkened(0.05)
	var n: int = piece.get("stooks", 6)
	for k in n:
		var x := -5.0 + 10.0 * (float(k) + 0.5) / float(n) + rng.randf_range(-0.3, 0.3)
		var z := rng.randf_range(-0.25, 0.25)
		if rng.randf() < 0.15:
			_put(out, r, o, rot, "sheaf", "RuinRound", Vector3(x, 0.16, z), Vector3(0.3, 0.95, 0.3), straw.darkened(0.1),
				Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5))
			continue
		var turn := rng.randf() * PI
		for s in [-1.0, 1.0]:
			var lean := Basis(Vector3.UP, turn) * Basis(Vector3.FORWARD, s * 0.28)
			_put(out, r, o, rot, "sheaf", "RuinRound", Vector3(x, 0.45, z) + Basis(Vector3.UP, turn) * Vector3(s * 0.14, 0.0, 0.0), Vector3(0.3, 0.95, 0.3),
				straw.darkened(rng.randf_range(0.0, 0.08)), lean)


## The hay on the wain: a loose heaped load over the cart's bed, higher in the middle.
static func _hay_load(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var hay := Pal.SCRUB_DRY.lerp(Pal.ROCK, 0.15)
	var roll := Basis(Vector3.BACK, 0.22) # the wain lists the way _cart leaves it
	_put(out, r, o, rot, "hay_load", "RuinThatch", Vector3(0.0, 0.85, 0.0), Vector3(1.3, 0.5, 2.1), hay.darkened(rng.randf_range(0.0, 0.06)), roll)
	_put(out, r, o, rot, "hay_load", "RuinThatch", Vector3(rng.randf_range(-0.1, 0.1), 1.18, rng.randf_range(-0.3, 0.3)), Vector3(0.9, 0.3, 1.3), hay.darkened(0.04), roll)


## A scythe dropped in the stubble: the long curved snath lying flat, its two hand grips sticking
## up, the blade across the end.
static func _scythe(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	_put(out, r, o, rot, "scythe_snath", "RuinWood", Vector3(0.0, 0.05, 0.0), Vector3(0.06, 0.06, 1.6), OLD_TIMBER, Basis(Vector3.UP, 0.08))
	for z in [-0.1, 0.35]:
		_put(out, r, o, rot, "scythe_grip", "RuinWood", Vector3(0.0, 0.14, z), Vector3(0.04, 0.2, 0.04), OLD_TIMBER)
	_put(out, r, o, rot, "scythe_blade", "RuinWood", Vector3(0.32, 0.03, -0.78), Vector3(0.7, 0.02, 0.08), IRON, Basis(Vector3.UP, 0.25))


## A bedroll: a blanket rolled out flat and the roll of it at the head end.
static func _bedroll(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var wool := Pal.BEDROLL.lerp(Pal.ROCK, 0.25).darkened(rng.randf_range(0.05, 0.15))
	_put(out, r, o, rot, "bedroll", "RuinThatch", Vector3(0.0, 0.04, 0.0), Vector3(1.8, 0.08, 0.75), wool, Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)))
	_put(out, r, o, rot, "bedroll_roll", "RuinRound", Vector3(0.95, 0.14, 0.0), Vector3(0.28, 0.75, 0.28), wool.darkened(0.08), Basis(Vector3.RIGHT, PI * 0.5))


## A spade stuck in the earth, leaning.
static func _spade(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var lean := Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
	_put(out, r, piece.pos, piece.rot, "spade_haft", "RuinWood", Vector3(0.0, 0.7, 0.0), Vector3(0.06, 1.2, 0.06), OLD_TIMBER, lean)
	_put(out, r, piece.pos, piece.rot, "spade_blade", "RuinWood", Vector3(0.0, 0.08, 0.0), Vector3(0.24, 0.3, 0.03), IRON, lean)


## A cairn: field stones heaped in courses, each smaller than the one under it, moss on the
## lower stones, a long stone stood on top.
static func _cairn(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var h: float = piece.height
	var y := 0.0
	var radius := 0.85
	while y < h - 0.3:
		var n := maxi(1, int(round(radius * 5.0)))
		var sz := clampf(radius * 0.7, 0.28, 0.6)
		for k in n:
			var a := TAU * (float(k) + rng.randf_range(-0.2, 0.2)) / float(n)
			var d := radius * 0.55 if n > 1 else 0.0
			_put(out, r, o, rot, "cairn_stone", "RuinStone", Vector3(cos(a) * d, y + sz * 0.35, sin(a) * d), Vector3(sz, sz * 0.7, sz * 0.85),
				STONE.lerp(MOSS, clampf(0.3 - y * 0.2, 0.0, 0.3)).darkened(rng.randf_range(0.0, 0.14)), Basis(Vector3.UP, rng.randf() * TAU))
		y += sz * 0.6
		radius *= 0.72
	_put(out, r, o, rot, "cairn_top", "RuinStone", Vector3(0.0, y + 0.3, 0.0), Vector3(0.22, 0.6, 0.18), STONE.darkened(0.05), Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)))


## A barrow's mound: a long low hump of turf gone to heath along the piece's x, its doorway
## at the +x end: two stone jambs, a lintel and the dark passage behind, the blocking slab
## pulled down and lying in front. The mound and doorway are seen from far off.
static func _barrow_mound(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var turf := Pal.DRY_GRASS.lerp(Pal.GRASS, 0.3).lerp(Pal.MAP_HEATH, rng.randf_range(0.2, 0.35)).darkened(rng.randf_range(0.04, 0.1))
	var side := Basis(Vector3.BACK, PI * 0.5) # a cylinder laid along x
	# Three laid cylinders, each shorter and higher, so it humps up from a wide low skirt.
	put.call("barrow_mound", "RuinRound", Vector3(0.0, 0.0, 0.0), Vector3(1.6, length, 4.2), turf.darkened(0.04), side, true)
	put.call("barrow_mound", "RuinRound", Vector3(-0.3, 0.0, 0.0), Vector3(2.6, length * 0.78, 3.2), turf, side, true)
	put.call("barrow_mound", "RuinRound", Vector3(-0.6, 0.3, 0.0), Vector3(2.0, length * 0.48, 2.3), turf.lightened(0.03), side, true)
	for k in 3: # heather clumps on its back
		put.call("barrow_heath", "RuinRound", Vector3(rng.randf_range(-length * 0.25, length * 0.15), 1.3, rng.randf_range(-0.6, 0.6)), Vector3(0.6, 0.3, 0.6), Pal.MAP_HEATH.darkened(0.15))
	var stone := STONE.lerp(MOSS, rng.randf_range(0.1, 0.3)).darkened(rng.randf_range(0.0, 0.08))
	var x := length * 0.5 + 0.1
	put.call("barrow_passage", "RuinStone", Vector3(x - 0.15, 0.5, 0.0), Vector3(0.1, 1.0, 0.8), STONE_SOOT.darkened(0.3))
	for sz in [-1.0, 1.0]:
		put.call("barrow_jamb", "RuinStone", Vector3(x, 0.6, sz * 0.6), Vector3(0.45, 1.3, 0.35), stone, Basis.IDENTITY, true)
	put.call("barrow_lintel", "RuinStone", Vector3(x, 1.35, 0.0), Vector3(0.55, 0.3, 1.75), stone.darkened(0.06), Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06)), true)
	put.call("barrow_slab", "RuinStone", Vector3(x + 0.9, 0.1, rng.randf_range(0.8, 1.2) * (-1.0 if rng.randf() < 0.5 else 1.0)), Vector3(1.1, 0.2, 0.9), stone.darkened(0.04), Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.BACK, 0.08))


## An old fruit tree: a short leaning trunk forking into three limbs under a low, wide crown of
## dull leaf blocks ("live"); the same limbs bare and grey ("dead"); or a low stump ("stump").
## Crowns and trunks are drawn far, so the rows read across a field.
static func _fruit_tree(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var k: float = piece.size
	var state: String = piece.state
	var bark := Pal.TRUNK.lerp(Pal.OLD_ASH_BARK, rng.randf_range(0.2, 0.7)) if state == "live" else Pal.OLD_ASH_BARK.lerp(Pal.ROCK, 0.3)
	if state == "stump":
		_put(out, r, o, rot, "tree_stump", "RuinRound", Vector3(0.0, 0.25, 0.0), Vector3(0.45 * k, 0.5, 0.45 * k), bark.darkened(0.1))
		return
	var lean := Basis(Vector3.BACK, rng.randf_range(-0.18, 0.18)) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
	var trunk_h := 1.5 * k
	_put(out, r, o, rot, "tree_trunk", "RuinRound", lean * Vector3(0.0, trunk_h * 0.5, 0.0), Vector3(0.34 * k, trunk_h, 0.34 * k), bark, lean, true)
	var fork := lean * Vector3(0.0, trunk_h, 0.0)
	var tips: Array = []
	for i in 3:
		var a := TAU * (float(i) + rng.randf_range(-0.2, 0.2)) / 3.0
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		var limb_len := rng.randf_range(1.3, 1.9) * k
		var up := rng.randf_range(0.5, 0.8)
		var dir := (out_dir * (1.0 - up) + Vector3.UP * up).normalized()
		var tilt := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -acos(clampf(dir.y, -1.0, 1.0)))
		_put(out, r, o, rot, "tree_limb", "RuinRound", fork + dir * limb_len * 0.5, Vector3(0.18 * k, limb_len, 0.18 * k), bark.darkened(0.04), tilt, true)
		tips.append(fork + dir * limb_len)
	if state == "dead":
		for t in tips:
			_put(out, r, o, rot, "tree_twig", "RuinRound", t + Vector3(0.0, 0.35 * k, 0.0), Vector3(0.08, 0.8 * k, 0.08), bark, Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5)))
		return
	var leaf := Pal.SCRUB_LEAF.lerp(Pal.PALM_FROND, rng.randf_range(0.0, 0.6)).darkened(rng.randf_range(0.0, 0.1))
	var centre := fork + Vector3(0.0, 1.2 * k, 0.0)
	# Leaf blocks turned up on their corners, so the crown is a faceted clump, not a box.
	var facet := func() -> Basis:
		return Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.55, 0.75)) * Basis(Vector3.BACK, rng.randf_range(0.55, 0.75))
	_put(out, r, o, rot, "tree_crown", "RuinThatch", centre, Vector3(2.5, 2.0, 2.5) * k, leaf, facet.call(), true)
	for t in tips:
		var c: Vector3 = (t as Vector3).lerp(centre, 0.25) + Vector3(0.0, 0.2 * k, 0.0)
		_put(out, r, o, rot, "tree_crown", "RuinThatch", c, Vector3(1.6, 1.3, 1.6) * k * rng.randf_range(0.85, 1.1),
			leaf.darkened(rng.randf_range(0.0, 0.08)), facet.call(), true)


## A picking ladder leaning on a tree, its foot here, leaning toward -z.
static func _orchard_ladder(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var len := 3.0
	var tilt := Basis(Vector3.RIGHT, -0.35)
	var mid := tilt * Vector3(0.0, len * 0.5, 0.0)
	for sx in [-0.25, 0.25]:
		_put(out, r, o, rot, "ladder_rail", "RuinWood", mid + Vector3(sx, 0.0, 0.0), Vector3(0.06, len, 0.06), OLD_TIMBER, tilt)
	for i in range(1, 7):
		if rng.randf() < 0.12:
			continue
		var c := tilt * Vector3(0.0, len * float(i) / 7.0, 0.0)
		_put(out, r, o, rot, "ladder_rung", "RuinWood", c, Vector3(0.5, 0.04, 0.05), OLD_PLANK, tilt)


## A beacon tower: a round tower of field stone, a dark doorway on the inland side (+z), arrow
## slits up its sides, smoke-blackened under a broken crown of wall stubs where the beacon
## fire burned. Body and crown drawn out to FAR_RANGE.
static func _beacon(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var h: float = piece.height
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var rad := 2.8
	# The shaft in courses, each a touch narrower, weathering paler toward the top.
	var courses := 4
	var ch := h / float(courses)
	for k in courses:
		var w := (rad - 0.06 * k) * 2.0
		put.call("beacon_wall", "RuinRound", Vector3(0.0, ch * (k + 0.5), 0.0), Vector3(w, ch + 0.02, w),
			STONE.lerp(MOSS, 0.18 if k == 0 else 0.0).darkened(rng.randf_range(0.02, 0.1)), Basis(Vector3.UP, rng.randf() * TAU), true)
	var top_r := rad - 0.06 * (courses - 1)
	put.call("beacon_soot", "RuinRound", Vector3(0.0, h - 0.4, 0.0), Vector3(top_r * 2.0 + 0.04, 0.8, top_r * 2.0 + 0.04), STONE_SOOT, Basis.IDENTITY, true)
	# The broken crown: stubs of the parapet round the rim, some gone, the rest at odd heights.
	var n := 10
	for i in n:
		if rng.randf() < 0.3:
			continue
		var a := TAU * (float(i) + 0.5) / float(n)
		var tall := rng.randf_range(0.4, 1.8)
		put.call("beacon_crown", "RuinStone", Vector3(cos(a) * (top_r - 0.3), h + tall * 0.5, sin(a) * (top_r - 0.3)), Vector3(1.5, tall, 0.55),
			STONE.lerp(STONE_SOOT, rng.randf_range(0.3, 0.6)), Basis(Vector3.UP, -a + PI * 0.5), true)
	# The doorway, inland.
	put.call("beacon_door", "RuinStone", Vector3(0.0, 1.05, rad - 0.02), Vector3(1.1, 2.1, 0.1), STONE_SOOT.darkened(0.3))
	put.call("beacon_lintel", "RuinStone", Vector3(0.0, 2.25, rad + 0.04), Vector3(1.6, 0.3, 0.3), DRESSED)
	# Arrow slits.
	for i in rng.randi_range(3, 5):
		var a := rng.randf() * TAU
		var y := rng.randf_range(3.0, h - 1.5)
		var rr := rad - 0.06 * float(int(y / ch))
		put.call("beacon_slit", "RuinStone", Vector3(cos(a) * rr, y, sin(a) * rr), Vector3(0.18, 0.9, 0.1), STONE_SOOT.darkened(0.35), Basis(Vector3.UP, -a + PI * 0.5))


## The beacon's iron fire basket, thrown down: a tipped iron drum on its side, charcoal spilled.
## The deserters' palisade: a ring of sharpened stakes leaning a little outward, of uneven
## height, bound by a rail on the inside; a gap where the gate was (`gate`, pad direction) with
## two taller posts, and here and there a stake fallen or gone. Stakes are drawn far.
static func _palisade(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rad: float = piece.radius
	var gates: Array = [float(piece.gate)]
	if piece.has("back_gate"): # a second way through, opposite or anywhere else
		gates.append(float(piece.back_gate))
	var off_gate := func(a: float) -> float: # radians from the nearest gate's middle
		return gates.reduce(func(least: float, g: float) -> float: return minf(least, absf(wrapf(a - g, -PI, PI))), INF)
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, 0.0, n, layer, local, sz, c, tilt, far)
	var bark := Pal.TRUNK.lerp(OLD_TIMBER, 0.45)
	var step := 0.42
	var n := int(TAU * rad / step)
	var gap := 1.6 / rad # half the gate's width, in radians
	var run_start := -1
	for i in n:
		var a := TAU * float(i) / float(n)
		if off_gate.call(a) < gap:
			continue
		var at := Vector2.from_angle(a) * rad
		var out_dir := Vector3(cos(a), 0.0, sin(a))
		if rng.randf() < 0.06:
			continue # a stake gone
		if rng.randf() < 0.05:
			put.call("stake_down", "RuinRound", Vector3(at.x, 0.12, at.y) + out_dir * 1.0, Vector3(0.16, 2.2, 0.16), bark.darkened(0.1),
				_along(out_dir.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) + Vector3(0.0, 0.08, 0.0)))
			continue
		var tall := rng.randf_range(2.0, 2.6)
		var lean := _along(Vector3(0.0, 1.0, 0.0) + out_dir * rng.randf_range(0.08, 0.18))
		put.call("stake", "RuinRound", Vector3(at.x, 0.0, at.y) + lean * Vector3(0.0, tall * 0.5, 0.0), Vector3(0.18, tall, 0.18), bark.darkened(rng.randf_range(0.0, 0.12)), lean, true)
		# The axe-cut point: a block turned on its edge, half sunk in the top, so it rises to a
		# ridge like a chisel; the cut wood paler than the bark.
		var top := Vector3(at.x, 0.0, at.y) + lean * Vector3(0.0, tall, 0.0)
		put.call("stake_tip", "RuinWood", top, Vector3(0.14, 0.14, 0.17), FRESH_CUT.darkened(0.3),
			lean * Basis(Vector3.UP, rng.randf() * PI) * Basis(Vector3.BACK, PI * 0.25))
	# The binding rail, inside, in segments.
	var segs := 18
	for k in segs:
		var a := TAU * (float(k) + 0.5) / float(segs)
		if off_gate.call(a) < gap + PI / float(segs):
			continue
		var at := Vector2.from_angle(a) * (rad - 0.22)
		put.call("palisade_rail", "RuinWood", Vector3(at.x, 1.25, at.y), Vector3(TAU * rad / float(segs) + 0.1, 0.12, 0.1), OLD_TIMBER,
			Basis(Vector3.UP, -a + PI * 0.5))
	for gate in gates:
		for sgn in [-1.0, 1.0]:
			var a: float = gate + sgn * (gap + 0.03)
			var at := Vector2.from_angle(a) * rad
			put.call("gate_post", "RuinRound", Vector3(at.x, 1.6, at.y), Vector3(0.28, 3.2, 0.28), bark.darkened(0.08), Basis.IDENTITY, true)


## The timber stair up a castle mound, from its foot along +z: a trodden way, split logs set across
## it wherever the ground climbs, and a row of posts with a slack hand rope down either side. Every
## part follows the ground under it, so the treads lie nearly flush in the slope; you walk on them
## (`stair_floor`). A few treads have rotted out and a few posts are gone, their ropes with them. The
## posts are drawn far: the way up reads from the fields.
static func _mound_stair(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	var corners := {}
	# One part laid across the way at z with its top `proud` of the ground, leaning with the hill
	# both ways, `share` of the climb. Thick enough to reach the ground where the drawn one sags.
	var lay := func(n: String, layer: String, x: float, z: float, wide: float, deep: float, proud: float, share: float, turn: float, c: Color) -> void:
		var lie := _stair_lie(r, piece, x, z, wide, corners)
		var y := lie.x + proud - STAIR_THICK * 0.5
		var tilt := Basis(Vector3.BACK, atan(lie.y)) * Basis(Vector3.RIGHT, -lie.z * share) * Basis(Vector3.UP, turn)
		var under := RuinLayout.to_world(r, o + Vector2(x, z).rotated(-rot)).y # _put counts from the ground walked on
		_put(out, r, o, rot, n, layer, Vector3(x, y - under, z), Vector3(wide, STAIR_THICK, deep / cos(lie.z * share)), c, tilt)
	var earth := Pal.BARE_EARTH.lerp(Pal.MUD, 0.35)
	var z := 0.5
	while z < length:
		lay.call("trodden_earth", "RuinStone", rng.randf_range(-0.08, 0.08), z, rng.randf_range(1.8, 2.0), 1.04, STAIR_EARTH, 1.0, 0.0, earth.darkened(rng.randf_range(0.0, 0.08)))
		z += 1.0
	z = STAIR_FIRST
	while z < length - 0.3:
		if _stair_climb(r, piece, 0.0, z, corners) > STAIR_FROM and rng.randf() > 0.07:
			# Laid at half the slope: level enough to read as a step, flush enough for the feet.
			lay.call("stair_tread", "RuinWood", rng.randf_range(-0.05, 0.05), z, rng.randf_range(2.05, 2.3), 0.3, STAIR_PROUD, 0.5, rng.randf_range(-0.04, 0.04),
				OLD_PLANK.darkened(rng.randf_range(0.0, 0.16)))
		z += STAIR_STEP
	var bark := Pal.TRUNK.lerp(OLD_TIMBER, 0.45)
	for sx: float in [-1.0, 1.0]:
		var last := Vector3.INF # the top of the post before, or INF where it is gone
		z = 0.9
		while z < length - 0.6:
			var x := sx * 1.35
			if rng.randf() < 0.12:
				last = Vector3.INF
				z += STAIR_POSTS
				continue
			var tall := rng.randf_range(1.15, 1.35)
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.07, 0.07)) * Basis(Vector3.RIGHT, rng.randf_range(-0.06, 0.06))
			_put(out, r, o, rot, "stair_post", "RuinRound", Vector3(x, tall * 0.5 - 0.2, z), Vector3(0.15, tall + 0.4, 0.15), bark.darkened(rng.randf_range(0.0, 0.12)), lean, true)
			var top := Vector3(x, RuinLayout.to_world(r, o + Vector2(x, z).rotated(-rot)).y + tall - 0.18, z)
			if last != Vector3.INF:
				# Two straight lengths meeting low in the middle: the sag.
				var low := (last + top) * 0.5 - Vector3(0.0, rng.randf_range(0.1, 0.2), 0.0)
				for ends in [[last, low], [low, top]]:
					var d: Vector3 = ends[1] - ends[0]
					var m: Vector3 = (ends[0] + ends[1]) * 0.5
					_put(out, r, o, rot, "stair_rope", "RuinRound", Vector3(m.x, m.y - RuinLayout.to_world(r, o + Vector2(m.x, m.z).rotated(-rot)).y, m.z), Vector3(0.045, d.length() + 0.02, 0.045), OLD_PLANK.darkened(0.1), _along(d))
			last = top
			z += STAIR_POSTS


## The ground a mound stair lies on at its own (x, z): the higher of the ground walked on and the
## one drawn, so no tread is buried in the slope you see.
static func _stair_ground(r: Dictionary, piece: Dictionary, x: float, z: float, corners: Dictionary) -> float:
	var g := RuinLayout.to_world(r, (piece.pos as Vector2) + Vector2(x, z).rotated(-float(piece.rot)))
	return maxf(g.y, _drawn_ground(g.x, g.z, corners))


## How steeply a mound stair climbs at its own (x, z), in radians.
static func _stair_climb(r: Dictionary, piece: Dictionary, x: float, z: float, corners: Dictionary) -> float:
	return atan2(_stair_ground(r, piece, x, z + 0.4, corners) - _stair_ground(r, piece, x, z - 0.4, corners), 0.8)


## How a part `wide` across lies on a mound stair's ground at its own (x, z): x the height its
## middle rests at (in the world), y its rise a metre toward +x, z the climb there in radians.
static func _stair_lie(r: Dictionary, piece: Dictionary, x: float, z: float, wide: float, corners: Dictionary) -> Vector3:
	var lo := _stair_ground(r, piece, x - wide * 0.45, z, corners)
	var hi := _stair_ground(r, piece, x + wide * 0.45, z, corners)
	return Vector3(maxf((lo + hi) * 0.5, _stair_ground(r, piece, x, z, corners)), (hi - lo) / (wide * 0.9), _stair_climb(r, piece, x, z, corners))


## What you walk on up a mound stair (MoveSolids.floor_at): a way from tread to tread, its top at
## each tread's own, one row every STAIR_STEP from z = 0.6. {at: Vector2 (its foot in the world,
## x z), dir, side: Vector2 (its +z and +x there), tops: each row's height at its middle, leans:
## each row's rise a metre toward `side`}. Where the climb is too gentle for treads it is the
## trodden earth; a rotted-out tread is walked over.
static func stair_floor(r: Dictionary, piece: Dictionary) -> Dictionary:
	var corners := {}
	var tops := PackedFloat64Array()
	var leans := PackedFloat64Array()
	var z := STAIR_FIRST
	while z < float(piece.length) - 0.3:
		var lie := _stair_lie(r, piece, 0.0, z, STAIR_WALK * 2.0, corners)
		tops.append(lie.x + (STAIR_PROUD if lie.z > STAIR_FROM else STAIR_EARTH))
		leans.append(lie.y)
		z += STAIR_STEP
	var o: Vector2 = piece.pos
	var foot := RuinLayout.to_world(r, o)
	var on := RuinLayout.to_world(r, o + Vector2(0.0, 1.0).rotated(-float(piece.rot)))
	var across := RuinLayout.to_world(r, o + Vector2(1.0, 0.0).rotated(-float(piece.rot)))
	return {"at": Vector2(foot.x, foot.z), "dir": Vector2(on.x - foot.x, on.z - foot.z), "side": Vector2(across.x - foot.x, across.z - foot.z),
		"tops": tops, "leans": leans}


## The ground as the client draws it at (x, z): flat triangles between corners DRAWN_CELL apart
## (TerrainMesh.CELL, from the world's own corner), which on a round slope lie up to a third of a
## metre off the smooth ground under your feet. The higher of the cell's two ways to split, so
## nothing laid on it is buried. `corners` keeps the heights read, by grid point.
static func _drawn_ground(x: float, z: float, corners: Dictionary) -> float:
	var half := WorldGen.half_size()
	var gx := (x + half) / DRAWN_CELL
	var gz := (z + half) / DRAWN_CELL
	var i := Vector2i(int(floor(gx)), int(floor(gz)))
	var h: Array[float] = []
	for k in 4:
		var q := i + Vector2i(k & 1, k >> 1)
		if not corners.has(q):
			corners[q] = Terrain.height(q.x * DRAWN_CELL - half, q.y * DRAWN_CELL - half)
		h.append(corners[q])
	var u := gx - i.x
	var v := gz - i.y
	var one := h[0] + (h[1] - h[0]) * u + (h[2] - h[0]) * v if u + v < 1.0 else h[3] + (h[2] - h[3]) * (1.0 - u) + (h[1] - h[3]) * (1.0 - v)
	var other := h[0] + (h[1] - h[0]) * u + (h[3] - h[1]) * v if u > v else h[0] + (h[2] - h[0]) * v + (h[3] - h[2]) * u
	return maxf(one, other)


## A rack of spears: an A-frame of two crossed poles a side and a bar, three or four spears
## leaning on it, iron heads up, and one dropped in the dirt.
static func _spear_rack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	for sx in [-0.9, 0.9]:
		for sz in [-1.0, 1.0]:
			put.call("rack_leg", "RuinWood", Vector3(sx, 0.6, sz * 0.22), Vector3(0.08, 1.3, 0.08), OLD_TIMBER, Basis(Vector3.RIGHT, sz * 0.35))
	put.call("rack_bar", "RuinWood", Vector3(0.0, 1.18, 0.0), Vector3(2.0, 0.08, 0.08), OLD_TIMBER)
	var shaft := OLD_PLANK.darkened(0.08)
	var head := IRON.darkened(0.05)
	var count := rng.randi_range(3, 4)
	for k in count:
		var x := -0.7 + 1.4 * float(k) / float(maxi(1, count - 1)) + rng.randf_range(-0.08, 0.08)
		var lean := Basis(Vector3.RIGHT, -0.32) * Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
		put.call("spear", "RuinRound", Vector3(x, 1.05, -0.35), Vector3(0.05, 2.3, 0.05), shaft, lean)
		put.call("spear_head", "RuinRound", Vector3(x, 1.05, -0.35) + lean * Vector3(0.0, 1.25, 0.0), Vector3(0.07, 0.26, 0.04), head, lean)
	put.call("spear", "RuinRound", Vector3(rng.randf_range(-0.6, 0.6), 0.04, 0.9), Vector3(0.05, 2.3, 0.05), shaft,
		Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5))


## A basis that stands a part's y axis along `d` (a pole from one point to another).
static func _along(d: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, d.normalized()))


## The quarry's worked face: tiers of pale cut stone stepping up and back in a horseshoe round
## the floor (the piece's +z is into the hill), each tier a course of big blocks, some cut out,
## some cut low where work stopped, with damp moss on the lowest; spoil chips at the foot.
## Drawn far: from across the hills it is a pale scar in the green.
static func _quarry_face(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var put := func(n: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, float(piece.rot), n, "RuinStone", local, sz, c, tilt, far)
	var centre := Vector2(0.0, -4.0)
	var depth := 2.6
	var lift := 2.3
	for t in int(piece.tiers):
		var rad := 7.0 + float(t) * depth
		var top := lift * float(t + 1)
		var arc := PI * (0.82 - 0.06 * float(t))
		var n := maxi(5, int(round(rad * arc / 2.4)))
		var w := rad * arc / float(n)
		for i in n:
			var a := PI * 0.5 - arc * 0.5 + arc * (float(i) + 0.5) / float(n)
			# The face is cut into a slope: full height at the back, falling away to the mouth.
			var tall := top * lerpf(0.3, 1.0, sin(a))
			var roll := rng.randf()
			if roll < 0.08 and t > 0:
				continue # a block cut out and carted away
			if roll < 0.3:
				tall -= minf(tall * 0.4, rng.randf_range(0.5, 1.2)) # cut low where the work stopped
			var at := centre + Vector2(cos(a), sin(a)) * (rad + depth * 0.5)
			var c := QUARRY_STONE.darkened(rng.randf_range(0.0, 0.1))
			if t == 0:
				c = c.lerp(MOSS, rng.randf_range(0.12, 0.3))
			# Two courses, the upper set back a hand and a shade apart, so the face reads as
			# worked beds of stone and not one slab.
			var low := tall * rng.randf_range(0.45, 0.6)
			var turn := Basis(Vector3.UP, PI * 0.5 - a)
			put.call("quarry_tier", Vector3(at.x, low * 0.5, at.y), Vector3(w + 0.06, low, depth + 0.1), c, turn, true)
			var back := at + Vector2(cos(a), sin(a)) * 0.12
			put.call("quarry_tier", Vector3(back.x, low + (tall - low) * 0.5, back.y), Vector3(w - 0.04, tall - low, depth - 0.14),
				c.darkened(rng.randf_range(-0.04, 0.06)), turn * Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)), true)
	# Spoil at the foot of the face: chips and broken blocks.
	for k in 14:
		var a := rng.randf_range(PI * 0.15, PI * 0.85)
		var at := centre + Vector2(cos(a), sin(a)) * rng.randf_range(4.0, 6.6)
		var e := rng.randf_range(0.25, 0.7)
		put.call("quarry_spoil", Vector3(at.x, e * 0.3, at.y), Vector3(e * rng.randf_range(0.9, 1.6), e * 0.7, e), QUARRY_STONE.darkened(rng.randf_range(0.05, 0.18)),
			Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))


## The masons' treadwheel crane: a man-high wheel of planks on its axle between two trestles,
## and a two-legged jib leaning out over the floor toward the face (+z) with a block still on
## its rope. The wheel and jib are drawn far.
static func _treadwheel(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var wood := OLD_TIMBER
	var rad := 2.2
	var hub := Vector3(0.0, rad + 0.35, -1.2)
	var width := 1.2
	# The treads: boards across between the rims, a couple gone.
	var treads := 18
	var chord := TAU * rad / float(treads)
	for i in treads:
		var a := TAU * float(i) / float(treads)
		if rng.randf() < 0.1:
			continue
		var at := hub + Vector3(0.0, cos(a) * rad, sin(a) * rad)
		put.call("wheel_tread", "RuinWood", at, Vector3(width, 0.08, chord * 0.92), OLD_PLANK.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.RIGHT, a), true)
	for sx in [-1.0, 1.0]:
		for i in treads:
			var a := TAU * (float(i) + 0.5) / float(treads)
			var at := hub + Vector3(sx * width * 0.5, cos(a) * (rad + 0.08), sin(a) * (rad + 0.08))
			put.call("wheel_rim", "RuinWood", at, Vector3(0.1, 0.16, chord + 0.04), wood, Basis(Vector3.RIGHT, a), true)
		for k in 3:
			put.call("wheel_spoke", "RuinWood", hub + Vector3(sx * width * 0.5, 0.0, 0.0), Vector3(0.1, rad * 2.0, 0.12), wood, Basis(Vector3.RIGHT, PI * float(k) / 3.0 + 0.2))
	put.call("wheel_axle", "RuinRound", hub, Vector3(0.24, width + 1.6, 0.24), wood, Basis(Vector3.BACK, PI * 0.5))
	# Trestles each side: two legs splayed fore and aft up to the axle, a foot beam.
	for sx in [-1.0, 1.0]:
		var x: float = sx * (width * 0.5 + 0.45)
		for sz in [-1.0, 1.0]:
			var foot := Vector3(x, 0.0, hub.z + sz * 1.3)
			var d := Vector3(x, hub.y, hub.z) - foot
			put.call("crane_leg", "RuinWood", foot + d * 0.5, Vector3(0.2, d.length() + 0.2, 0.2), wood, _along(d))
		put.call("crane_sill", "RuinWood", Vector3(x, 0.1, hub.z), Vector3(0.24, 0.2, 3.2), wood.darkened(0.05))
	# The jib: two poles from the frame's front foot out and up over the floor, lashed at the top.
	var head := Vector3(0.0, 7.6, 4.6)
	for sx in [-1.0, 1.0]:
		var foot := Vector3(sx * 1.3, 0.0, 0.3)
		var d := head - foot
		put.call("crane_jib", "RuinWood", foot + d * 0.5, Vector3(0.24, d.length(), 0.24), wood, _along(d), true)
	put.call("crane_head", "RuinWood", head + Vector3(0.0, 0.1, 0.0), Vector3(0.9, 0.3, 0.3), wood, Basis.IDENTITY, true)
	# Back stay to the ground behind, and the hoist rope from the head to the axle.
	var stay_foot := Vector3(rng.randf_range(-0.4, 0.4), 0.0, -5.0)
	var sd := head - stay_foot
	put.call("crane_stay", "RuinWood", stay_foot + sd * 0.5, Vector3(0.05, sd.length(), 0.05), ROPE, _along(sd))
	var hd := head - hub
	put.call("crane_rope", "RuinWood", hub + hd * 0.5, Vector3(0.05, hd.length(), 0.05), ROPE, _along(hd))
	# The block left hanging, a little turned on its rope.
	var hang := rng.randf_range(2.6, 3.6)
	var drop := head.y - hang - 0.35
	put.call("crane_rope", "RuinWood", Vector3(head.x, head.y - drop * 0.5, head.z), Vector3(0.05, drop, 0.05), ROPE)
	put.call("crane_block", "RuinStone", Vector3(head.x, hang, head.z), Vector3(1.0, 0.7, 0.75), QUARRY_STONE.darkened(0.05),
		Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), true)


## Cut blocks stacked on skids for the carts, `rows` courses high; rows 0 is one block that
## came off the face, half sunk and tilted where it landed.
static func _block_stack(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var rows := int(piece.rows)
	if rows == 0:
		put.call("fallen_block", "RuinStone", Vector3(0.0, 0.35, 0.0), Vector3(1.5, 0.95, 1.1), QUARRY_STONE.darkened(rng.randf_range(0.02, 0.1)),
			Basis(Vector3.BACK, rng.randf_range(0.15, 0.3)) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)))
		return
	for sx in [-0.7, 0.7]:
		put.call("stack_skid", "RuinWood", Vector3(sx, 0.07, 0.0), Vector3(0.18, 0.14, 2.6), OLD_TIMBER.darkened(0.1))
	var bh := 0.62
	for row in rows:
		var n := 3 - (row % 2)
		for i in n:
			if row == rows - 1 and rng.randf() < 0.3:
				continue
			var z := (float(i) - float(n - 1) * 0.5) * 0.82
			put.call("stack_block", "RuinStone", Vector3(rng.randf_range(-0.05, 0.05), 0.14 + bh * (float(row) + 0.5), z),
				Vector3(1.7, bh - 0.02, 0.78), QUARRY_STONE.darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)))


## A stone sledge: two runners turned up at the front, cross bars, one block roped on, and its
## hauling rope trailing in the dirt.
static func _stone_sledge(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	for sx in [-0.5, 0.5]:
		put.call("sledge_runner", "RuinWood", Vector3(sx, 0.09, 0.0), Vector3(0.16, 0.18, 2.4), OLD_TIMBER)
		put.call("sledge_nose", "RuinWood", Vector3(sx, 0.24, -1.4), Vector3(0.16, 0.16, 0.6), OLD_TIMBER, Basis(Vector3.RIGHT, 0.55))
	for z in [-0.8, 0.0, 0.8]:
		put.call("sledge_bar", "RuinWood", Vector3(0.0, 0.22, z), Vector3(1.2, 0.08, 0.16), OLD_PLANK)
	put.call("sledge_block", "RuinStone", Vector3(0.0, 0.62, 0.1), Vector3(0.95, 0.72, 1.4), QUARRY_STONE.darkened(rng.randf_range(0.0, 0.08)),
		Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)))
	put.call("sledge_rope", "RuinWood", Vector3(rng.randf_range(-0.3, 0.3), 0.03, -2.4), Vector3(0.05, 0.05, 1.8), ROPE, Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)))


static func _brazier(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var tip := Basis(Vector3.FORWARD, PI * 0.5 + rng.randf_range(-0.2, 0.2))
	_put(out, r, o, rot, "brazier", "RuinRound", Vector3(0.0, 0.5, 0.0), Vector3(1.1, 1.0, 1.1), IRON.darkened(0.1), tip)
	for i in 3:
		_put(out, r, o, rot, "brazier_hoop", "RuinRound", Vector3(-0.45 + 0.45 * i, 0.5, 0.0), Vector3(1.18, 0.06, 1.18), IRON.darkened(0.25), tip)
	for i in rng.randi_range(4, 7):
		_put(out, r, o, rot, "brazier_char", "RuinStone", Vector3(rng.randf_range(0.6, 1.8), 0.06, rng.randf_range(-0.8, 0.8)), Vector3(0.3, 0.12, 0.25),
			STONE_SOOT.darkened(0.2), Basis(Vector3.UP, rng.randf() * TAU))


## A post mill: a ring of low stone wall (the roundhouse) round the crosstrees and the great
## post, the boarded body on top with its pitched roof, the windshaft out of its breast (-z)
## and the sails on it, all but piece.lost; a tail pole and a ladder down the back (+z). About
## 12 m to the top sail's tip, drawn out to FAR_RANGE so you steer by it.
static func _windmill(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	# The roundhouse: a ring of stone wall, a gap for the door at the back, a few stones down.
	var ring := 2.9
	var segs := 14
	for i in segs:
		var a := TAU * (float(i) + 0.5) / float(segs)
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.3:
			continue # the door, at the back (+z)
		var tall := rng.randf_range(0.9, 1.7) if rng.randf() > 0.15 else rng.randf_range(0.3, 0.6)
		put.call("mill_round", "RuinStone", Vector3(cos(a) * ring, tall * 0.5, sin(a) * ring), Vector3(1.4, tall, 0.5),
			STONE.lerp(MOSS, rng.randf_range(0.05, 0.25)).darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.UP, -a + PI * 0.5))
	# Crosstrees, quarter bars and the great post.
	var wood := OLD_TIMBER.darkened(0.05)
	for k in 2:
		put.call("mill_crosstree", "RuinWood", Vector3(0.0, 0.35, 0.0), Vector3(5.2, 0.3, 0.3), wood, Basis(Vector3.UP, PI * 0.5 * k))
	for k in 4:
		var a := PI * 0.5 * k
		var d := Vector3(cos(a), 0.0, sin(a))
		put.call("mill_quarter", "RuinWood", d * 1.2 + Vector3(0.0, 1.5, 0.0), Vector3(0.18, 2.9, 0.18), wood,
			Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.72))
	var post_top := 5.0
	put.call("mill_post", "RuinRound", Vector3(0.0, post_top * 0.5, 0.0), Vector3(0.55, post_top, 0.55), wood, Basis.IDENTITY, true)
	# The body: boarded, leaning a little on its post, and the roof over it.
	var lean := Basis(Vector3.BACK, float(piece.lean))
	var bw := 3.2
	var bh := 4.2
	var bd := 3.8
	var by := post_top + bh * 0.5
	var boards := OLD_PLANK.darkened(rng.randf_range(0.0, 0.08))
	put.call("mill_body", "RuinWood", lean * Vector3(0.0, by, 0.0), Vector3(bw, bh, bd), boards, lean, true)
	var pitch := 0.6
	var slope := (bw * 0.5 + 0.25) / cos(pitch)
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * (bw * 0.25 + 0.06), post_top + bh + tan(pitch) * bw * 0.25 + 0.05, 0.0)
		put.call("mill_roof", "RuinWood", lean * c, Vector3(slope, 0.12, bd + 0.4), OLD_TIMBER.darkened(0.12), lean * Basis(Vector3.BACK, -sx * pitch), true)
	# Windshaft and hub out of the breast.
	var hub := lean * Vector3(0.0, post_top + bh * 0.72, -bd * 0.5 - 0.7)
	put.call("mill_shaft", "RuinRound", lean * Vector3(0.0, post_top + bh * 0.72, -bd * 0.5 - 0.3), Vector3(0.4, 1.0, 0.4), wood, lean * Basis(Vector3.RIGHT, PI * 0.5), true)
	var spin: float = piece.spin
	var lost := int(piece.lost)
	var first_sail := out.size()
	for k in 4:
		if k == lost:
			continue
		var phi := spin + PI * 0.5 * k
		var dir := Vector3(cos(phi), sin(phi), 0.0)
		var along := Basis(Vector3.BACK, phi - PI * 0.5) # the part's y axis along the sail
		var reach := 6.2
		put.call("mill_stock", "RuinWood", hub + dir * reach * 0.5, Vector3(0.2, reach, 0.2), wood, along, true)
		# The lattice: two rails and cross bars, to one side of the stock, a few bars gone.
		var across := Vector3(-sin(phi), cos(phi), 0.0)
		for w in [0.25, 1.55]:
			put.call("mill_rail", "RuinWood", hub + dir * (reach * 0.5 + 0.6) + across * w, Vector3(0.08, reach - 1.6, 0.08), OLD_PLANK, along)
		var bars := 7
		for b in bars:
			if rng.randf() < 0.18:
				continue
			var t := 1.6 + (reach - 1.8) * float(b) / float(bars - 1)
			put.call("mill_bar", "RuinWood", hub + dir * t + across * 0.9, Vector3(0.06, 1.4, 0.06), OLD_PLANK.darkened(0.04), Basis(Vector3.BACK, phi))
	# The sails still creak round in the wind: tag them to turn about the windshaft (build_ruin
	# hangs them on a MillSails node; WorldSolids leaves them out).
	var pad := o + Vector2(hub.x, hub.z).rotated(-rot)
	var g := RuinLayout.to_world(r, pad)
	var axis := Basis(Vector3.UP, float(r.rot) + rot) * Vector3.BACK
	for i in range(first_sail, out.size()):
		out[i].spin = {"pivot": Vector3(g.x, g.y + hub.y, g.z), "axis": axis, "seed": int(piece.get("seed", 0))}
	# The tail pole down the back to the ground, and the ladder beside it.
	var foot := 5.6
	var top := Vector3(0.0, post_top + 0.4, bd * 0.5)
	var tail_len := Vector2(foot - top.z, top.y - 0.3).length()
	var tail_tilt := Basis(Vector3.RIGHT, atan2(foot - top.z, top.y - 0.3))
	put.call("mill_tail", "RuinWood", Vector3(0.7, (top.y + 0.3) * 0.5, (top.z + foot) * 0.5), Vector3(0.22, tail_len, 0.22), wood, tail_tilt)
	var steps_tilt := Basis(Vector3.RIGHT, atan2(foot - 0.6 - top.z, top.y))
	var steps_len := Vector2(foot - 0.6 - top.z, top.y).length()
	for sx in [-0.45, 0.45]:
		put.call("mill_ladder", "RuinWood", Vector3(sx - 0.2, top.y * 0.5, (top.z + foot - 0.6) * 0.5), Vector3(0.1, steps_len, 0.14), OLD_TIMBER, steps_tilt)
	var n := int(steps_len / 0.45)
	for i in range(1, n):
		if rng.randf() < 0.12:
			continue
		var t := float(i) / float(n)
		var c := Vector3(-0.2, top.y * (1.0 - t), top.z + (foot - 0.6 - top.z) * t)
		put.call("mill_step", "RuinWood", c, Vector3(0.9, 0.05, 0.22), OLD_PLANK)


## The sail that fell: its stock and lattice flat in the grass, a few bars snapped off.
static func _fallen_sail(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var flat := Basis(Vector3.RIGHT, PI * 0.5) # y along local z, lying down
	_put(out, r, o, rot, "fallen_stock", "RuinWood", Vector3(0.0, 0.1, 0.0), Vector3(0.2, 6.0, 0.2), OLD_TIMBER, Basis(Vector3.UP, 0.04) * flat)
	for w in [0.25, 1.55]:
		_put(out, r, o, rot, "fallen_rail", "RuinWood", Vector3(w, 0.06, 0.4), Vector3(0.08, 4.4, 0.08), OLD_PLANK.darkened(0.06), flat)
	for b in 6:
		if rng.randf() < 0.3:
			continue
		_put(out, r, o, rot, "fallen_bar", "RuinWood", Vector3(0.9, 0.05, -1.6 + 0.75 * b), Vector3(1.4, 0.06, 0.06), OLD_PLANK.darkened(0.08), Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)))


## A hunter's blind: four poles, a plank floor at `height`, a low rail on three sides, a
## ladder up the open side (+z), a few planks gone.
static func _blind(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var h: float = piece.height
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var half := 0.8
	for sx in [-half, half]:
		for sz in [-half, half]:
			put.call("blind_pole", "RuinRound", Vector3(sx, (h + 1.0) * 0.5, sz), Vector3(0.14, h + 1.0, 0.14),
				Pal.TRUNK.lerp(OLD_TIMBER, 0.5).darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04)))
	var plank := 0.27
	var z := -half
	while z < half - 0.05:
		if rng.randf() > 0.15:
			put.call("blind_floor", "RuinWood", Vector3(0.0, h, z + plank * 0.5), Vector3(half * 2.0 + 0.2, 0.06, plank - 0.03), OLD_TIMBER.darkened(rng.randf_range(0.0, 0.12)))
		z += plank
	for sx in [-half, half]:
		put.call("blind_rail", "RuinWood", Vector3(sx, h + 0.7, 0.0), Vector3(0.07, 0.07, half * 2.0), OLD_TIMBER.darkened(0.08))
	if rng.randf() > 0.3:
		put.call("blind_rail", "RuinWood", Vector3(0.0, h + 0.7, -half), Vector3(half * 2.0, 0.07, 0.07), OLD_TIMBER.darkened(0.08))
	# The ladder, leaning from the ground up to the open side.
	var foot := 1.6
	var lean := atan2(foot - half, h)
	var length := sqrt(h * h + (foot - half) * (foot - half))
	var tilt := Basis(Vector3.RIGHT, lean)
	var mid := Vector3(0.0, h * 0.5, (foot + half) * 0.5)
	for sx in [-0.25, 0.25]:
		put.call("blind_ladder", "RuinWood", mid + Vector3(sx, 0.0, 0.0), Vector3(0.06, length, 0.06), OLD_TIMBER, tilt)
	var steps := int(length / 0.4)
	for i in range(1, steps):
		var t := float(i) / float(steps) - 0.5
		put.call("blind_rung", "RuinWood", mid + tilt * Vector3(0.0, t * length, 0.0), Vector3(0.5, 0.04, 0.05), OLD_TIMBER.darkened(0.05), tilt)


## A charcoal burner's clamp: a low dome of earth and turf over stacked wood, black where it
## has burned through, and a ring of sods round its foot.
static func _clamp(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var radius: float = piece.radius
	var earth := Pal.BARE_EARTH.darkened(0.15)
	var char_black := Pal.BARE_EARTH.lerp(Pal.ROCK, 0.5).darkened(0.55)
	var y := 0.0
	var rr := radius
	for k in 7:
		var hk := 0.2
		_put(out, r, o, rot, "clamp_earth", "RuinRound", Vector3(0.0, y + hk * 0.5, 0.0), Vector3(rr * 2.0, hk, rr * 2.0),
			earth.lerp(char_black, 0.07 * k).darkened(rng.randf_range(0.0, 0.04)))
		y += hk * 0.8
		rr *= 0.86 - 0.03 * k # a dome: steep sides, round top
	# Burn-through patches where the earth has slipped: charcoal showing.
	for i in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var d := radius * rng.randf_range(0.45, 0.7)
		_put(out, r, o, rot, "clamp_char", "RuinThatch", Vector3(cos(a) * d, 0.42, sin(a) * d), Vector3(0.55, 0.12, 0.45),
			char_black.darkened(rng.randf_range(0.0, 0.1)), Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, 0.4))
	# Sods stacked round the foot, a few gone.
	var n := int(TAU * (radius + 0.3) / 0.6)
	for i in n:
		if rng.randf() < 0.2:
			continue
		var a := TAU * float(i) / float(n)
		_put(out, r, o, rot, "clamp_sod", "RuinThatch", Vector3(cos(a) * (radius + 0.3), 0.1, sin(a) * (radius + 0.3)), Vector3(0.5, 0.2, 0.3),
			earth.lerp(MOSS, rng.randf_range(0.3, 0.6)), Basis(Vector3.UP, -a + PI * 0.5))


## The chapel's front, dressed so it reads as laid stone, not one slab each side of the door:
## a plinth course along its foot, quoins up both corners, a jamb either side of the door and
## a proud lintel over it, and a few darker courses across the wall. All a hand's width proud
## of the wall's face. Its own rng (the piece's seed + 1), so the rest of the chapel is drawn
## exactly as before.
static func _chapel_front_dress(out: Array, r: Dictionary, piece: Dictionary, fz: float, door: float, wall_h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(piece.get("seed", 0)) + 1
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var t := RuinLayout.CHAPEL_WALL
	var face := fz + t * 0.5 # the front face, outward is +z
	var proud := 0.07
	var put := func(n: String, local: Vector3, sz: Vector3, c: Color) -> void:
		_put(out, r, o, rot, n, "RuinStone", local, sz, c, Basis.IDENTITY, false)
	# The plinth, either side of the door.
	var fw := (size.x - door) * 0.5
	for side in [-1.0, 1.0]:
		put.call("chapel_plinth", Vector3(side * (door + fw) * 0.5, 0.2, face + proud * 0.5), Vector3(fw, 0.45, proud * 2.0), DRESSED.lerp(MOSS, 0.25).darkened(0.12))
	# Quoins: long and short stones turn by turn up each corner.
	for side in [-1.0, 1.0]:
		var y := 0.45
		var k := 0
		while y < wall_h - 0.3:
			var hgt := rng.randf_range(0.42, 0.55)
			var long := 0.75 if k % 2 == 0 else 0.45
			put.call("chapel_quoin", Vector3(side * (hx - long * 0.5), y + hgt * 0.5, face + proud * 0.5), Vector3(long, hgt - 0.03, proud * 2.0),
				DRESSED.lightened(0.04).darkened(rng.randf_range(0.0, 0.1)))
			y += hgt
			k += 1
	# The door: a jamb of dressed blocks either side and a proud lintel over.
	for side in [-1.0, 1.0]:
		var y := 0.0
		while y < 2.8:
			var hgt := minf(rng.randf_range(0.5, 0.7), 2.9 - y)
			put.call("chapel_jamb", Vector3(side * (door * 0.5 + 0.14), y + hgt * 0.5, face + proud * 0.5), Vector3(0.3, hgt - 0.03, proud * 2.0 + 0.04),
				DRESSED.lightened(0.06).darkened(rng.randf_range(0.0, 0.08)))
			y += hgt
	put.call("chapel_door_lintel", Vector3(0.0, 3.08, face + proud * 0.5), Vector3(door + 0.8, 0.36, proud * 2.0 + 0.06), DRESSED.lightened(0.05))
	# A few courses across the wall, a shade darker, broken off where the stones are gone.
	for side in [-1.0, 1.0]:
		var y := rng.randf_range(0.9, 1.2)
		while y < wall_h - 0.6:
			if rng.randf() > 0.25:
				var w := maxf(0.6, (fw - 1.0) * rng.randf_range(0.5, 0.95))
				var start := door * 0.5 + 0.35 + rng.randf_range(0.0, maxf(0.0, fw - 1.0 - w))
				var cx: float = side * (start + w * 0.5)
				put.call("chapel_course", Vector3(cx, y, face + 0.02), Vector3(w, 0.07, 0.06), DRESSED.darkened(0.22))
			y += rng.randf_range(0.8, 1.1)


## Rails out of the mine: two iron rails on sleepers, along z.
static func _rails(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var length: float = piece.length
	for sx in [-0.45, 0.45]:
		_put(out, r, o, rot, "rail", "RuinWood", Vector3(sx, 0.12, 0.0), Vector3(0.07, 0.08, length), IRON.darkened(0.05))
	var z := -length * 0.5 + 0.3
	while z < length * 0.5:
		if rng.randf() > 0.12:
			_put(out, r, o, rot, "sleeper", "RuinWood", Vector3(0.0, 0.04, z), Vector3(1.3, 0.08, 0.2), OLD_TIMBER.darkened(0.15), Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)))
		z += 0.7


## The ore cart, off the end of the rails and tipped on its side, its ore spilled.
static func _orecart(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var tip := Basis(Vector3.FORWARD, 1.3)
	_put(out, r, o, rot, "orecart", "RuinWood", Vector3(0.0, 0.55, 0.0), Vector3(1.0, 0.8, 1.4), IRON.lerp(OLD_TIMBER, 0.4), tip)
	for z in [-0.45, 0.45]:
		_put(out, r, o, rot, "orecart_wheel", "RuinRound", Vector3(0.55, 0.5, z), Vector3(0.45, 0.08, 0.45), IRON, tip)
	for i in rng.randi_range(5, 8):
		_put(out, r, o, rot, "ore", "RuinStone", Vector3(-rng.randf_range(0.7, 1.8), 0.12, rng.randf_range(-0.8, 0.8)), Vector3(0.3, 0.22, 0.26),
			Pal.RICH_STONE.darkened(rng.randf_range(0.0, 0.12)), Basis(Vector3.UP, rng.randf() * TAU))


## A burned-out plot between houses: the stone footings, black beams and a heap of ash.
static func _plot(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var size: Vector2 = piece.size
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	for e in [[Vector3(0.0, 0.0, hz - 0.25), true], [Vector3(0.0, 0.0, -hz + 0.25), true], [Vector3(-hx + 0.25, 0.0, 0.0), false], [Vector3(hx - 0.25, 0.0, 0.0), false]]:
		var along: bool = e[1]
		var length := size.x if along else size.y
		var at := -length * 0.5
		while at < length * 0.5 - 0.2:
			var bw := minf(rng.randf_range(0.8, 1.6), length * 0.5 - at)
			var c := at + bw * 0.5
			at += bw
			if rng.randf() < 0.25:
				continue
			var h := rng.randf_range(0.2, 0.7)
			var p: Vector3 = e[0] + (Vector3(c, h * 0.5 - 0.05, 0.0) if along else Vector3(0.0, h * 0.5 - 0.05, c))
			put.call("plot_footing", "RuinStone", p, Vector3(bw - 0.04, h, 0.45) if along else Vector3(0.45, h, bw - 0.04), STONE_SOOT.lerp(STONE, rng.randf_range(0.2, 0.6)))
	for i in rng.randi_range(2, 3):
		put.call("plot_beam", "RuinWood", Vector3(rng.randf_range(-hx * 0.6, hx * 0.6), 0.2, rng.randf_range(-hz * 0.5, hz * 0.5)), Vector3(0.2, 0.18, size.y * 0.8),
			CHAR, Basis(Vector3.UP, rng.randf_range(-1.2, 1.2)) * Basis(Vector3.RIGHT, rng.randf_range(0.05, 0.3)))
	var w := rng.randf_range(2.0, 3.0)
	put.call("plot_ash", "RuinThatch", Vector3(rng.randf_range(-0.6, 0.6), 0.1, rng.randf_range(-0.5, 0.5)), Vector3(w, 0.2, w * 0.7), Pal.FIRE_ASH.darkened(0.15),
		Basis(Vector3.UP, rng.randf() * TAU))


## The chopping block: a broad stump of a round, a half-split billet still on it, split pieces
## and chips round its foot.
static func _block(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	put.call("chop_block", "RuinRound", Vector3(0.0, 0.27, 0.0), Vector3(0.62, 0.54, 0.62), Pal.TRUNK.darkened(0.05))
	put.call("chop_top", "RuinRound", Vector3(0.0, 0.545, 0.0), Vector3(0.56, 0.02, 0.56), FRESH_CUT.darkened(0.12))
	put.call("billet", "RuinWood", Vector3(0.08, 0.72, 0.0), Vector3(0.14, 0.34, 0.2), FRESH_CUT, Basis(Vector3.BACK, 0.12))
	for i in rng.randi_range(4, 6):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.55, 1.1)
		put.call("billet", "RuinWood", Vector3(cos(a) * d, 0.06, sin(a) * d), Vector3(0.13, 0.12, 0.42),
			FRESH_CUT.darkened(rng.randf_range(0.0, 0.15)), Basis(Vector3.UP, rng.randf() * TAU))
	for i in rng.randi_range(3, 5):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.4, 0.9)
		put.call("chips", "RuinWood", Vector3(cos(a) * d, 0.01, sin(a) * d), Vector3(0.25, 0.02, 0.18),
			FRESH_CUT.darkened(0.05), Basis(Vector3.UP, rng.randf() * TAU))


## The log pile against a side wall: rows of split logs, ends out, each row a log shorter, held
## by a stake at each end. Its local x runs along the wall, z out from it.
static func _logpile(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var length: float = piece.length
	var rows: int = piece.rows
	var d := 0.24
	var lying := Basis(Vector3.RIGHT, PI * 0.5) # ends out from the wall
	for row in rows:
		var n := int(length / d) - row
		var w := float(n) * d
		for i in n:
			if row == rows - 1 and rng.randf() < 0.25:
				continue # a few gone from the top
			put.call("pile_log", "RuinRound", Vector3(-w * 0.5 + d * (float(i) + 0.5), d * 0.5 + float(row) * d * 0.85, rng.randf_range(-0.05, 0.05)),
				Vector3(d, rng.randf_range(0.8, 0.95), d), Pal.FIRE_LOG.lerp(Pal.TRUNK, rng.randf_range(0.4, 1.0)).darkened(rng.randf_range(0.0, 0.08)), lying)
	for sx in [-1.0, 1.0]:
		put.call("pile_stake", "RuinWood", Vector3(sx * (length * 0.5 + 0.08), 0.5, 0.0), Vector3(0.08, 1.0, 0.08), OLD_TIMBER)


## The clearing: low stumps of the felled trees, and one trunk lying where it fell, never cut up.
static func _stumps(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	for s in piece.stumps:
		var sz: float = s.size
		var h: float = s.h
		_put(out, r, s.pos, s.rot, "stump", "RuinRound", Vector3(0.0, h * 0.5 - 0.05, 0.0), Vector3(sz, h + 0.1, sz),
			Pal.TRUNK.darkened(rng.randf_range(0.0, 0.1)))
		_put(out, r, s.pos, s.rot, "stump_top", "RuinRound", Vector3(0.0, h, 0.0), Vector3(sz * 0.9, 0.02, sz * 0.9), FRESH_CUT.darkened(0.2))
	var f: Dictionary = piece.felled
	var len_f: float = f.length
	_put(out, r, f.pos, f.rot, "felled_log", "RuinRound", Vector3(0.0, 0.2, 0.0), Vector3(0.4, len_f, 0.4),
		Pal.TRUNK.darkened(0.06), Basis(Vector3.FORWARD, PI * 0.5))
	_put(out, r, f.pos, f.rot, "felled_end", "RuinRound", Vector3(len_f * 0.5, 0.2, 0.0), Vector3(0.38, 0.02, 0.38),
		FRESH_CUT.darkened(0.15), Basis(Vector3.FORWARD, PI * 0.5))


## Stones fallen from the house walls.
static func _rubble(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	for s in piece.stones:
		var sz: float = s.size
		_put(out, r, s.pos, s.rot, "rubble", "RuinStone", Vector3(0.0, sz * 0.25, 0.0), Vector3(sz, sz * 0.6, sz * 0.8),
			STONE.darkened(rng.randf_range(0.0, 0.16)), Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))


## What you can search: drawn on the very spots gameplay fills.
static func _loot(out: Array, r: Dictionary, l: Dictionary) -> void:
	var o: Vector2 = l.pos
	var rot: float = l.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	match str(l.kind):
		"crate":
			put.call("crate", "RuinWood", Vector3(0.0, 0.36, 0.0), Vector3(0.78, 0.72, 0.66), CRATE)
			for y in [0.12, 0.6]:
				put.call("crate_slat", "RuinWood", Vector3(0.0, y, 0.0), Vector3(0.82, 0.08, 0.7), CRATE.darkened(0.18))
		"chest":
			put.call("chest", "RuinWood", Vector3(0.0, 0.26, 0.0), Vector3(0.95, 0.5, 0.56), CHEST)
			put.call("chest_lid", "RuinWood", Vector3(0.0, 0.55, 0.0), Vector3(0.98, 0.1, 0.6), CHEST.darkened(0.08))
			for x in [-0.32, 0.32]:
				put.call("chest_band", "RuinWood", Vector3(x, 0.3, 0.0), Vector3(0.06, 0.6, 0.6), IRON)
			put.call("chest_lock", "RuinWood", Vector3(0.0, 0.45, 0.3), Vector3(0.12, 0.14, 0.04), IRON.darkened(0.1))
		"sack":
			put.call("sack", "RuinRound", Vector3(0.0, 0.22, 0.0), Vector3(0.55, 0.44, 0.45), SACK, Basis(Vector3.FORWARD, 0.25))
			put.call("sack_neck", "RuinRound", Vector3(0.28, 0.36, 0.0), Vector3(0.18, 0.2, 0.18), SACK.darkened(0.08), Basis(Vector3.FORWARD, 1.1))
		"body":
			# Face down under a cloak: a long low shape, a hood, and the boots showing.
			put.call("body_cloak", "RuinThatch", Vector3(0.0, 0.14, 0.0), Vector3(0.55, 0.26, 1.15), CLOAK)
			put.call("body_hood", "RuinRound", Vector3(0.0, 0.13, 0.72), Vector3(0.3, 0.24, 0.32), CLOAK.darkened(0.06), Basis(Vector3.RIGHT, PI * 0.5))
			for sx in [-0.12, 0.12]:
				put.call("body_boot", "RuinThatch", Vector3(sx, 0.07, -0.72), Vector3(0.12, 0.14, 0.3), BOOT)


# --- build --------------------------------------------------------------------------------

## A run of the battle line, `width` long across the piece's x, facing +z: a low bank of turned
## earth, round shields of faded painted boards dropped along it (some flat, some leaning on the
## bank, one split), spears and pikes still stuck in the ground at angles, arrows in the turf in
## front and in the shields, a dented helm.
static func _shield_line(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var w: float = piece.width
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var earth := Pal.BARE_EARTH.lerp(Pal.ROCK, 0.15)
	# The bank, in two or three lumps so it isn't one box.
	var lumps := maxi(2, int(w / 3.5))
	for i in lumps:
		var x := (float(i) + 0.5) / lumps * w - w * 0.5
		# A round log of a mesh on its side, half sunk: a rounded bank, not a plank deck.
		put.call("line_bank", "RuinRound", Vector3(x, 0.02, 0.7), Vector3(0.9, w / lumps + 0.4, 1.8), earth.darkened(rng.randf_range(0.0, 0.08)),
			Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)) * Basis(Vector3.BACK, PI * 0.5), true)
	var n := int(w / 1.3)
	for i in n:
		var x := (float(i) + 0.5) / n * w - w * 0.5 + rng.randf_range(-0.3, 0.3)
		var roll := rng.randf()
		var paint: Color = Pal.CLOTH[rng.randi() % Pal.CLOTH.size()].lerp(OLD_PLANK, rng.randf_range(0.6, 0.8))
		paint.s = minf(paint.s, 0.4) # the brightest cloth stays muted too
		if roll < 0.6:
			# A shield propped on the front of the bank where it was set down, face out to where
			# they came from, leaning back on the earth.
			var lean := rng.randf_range(0.15, 0.4)
			var face := Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.RIGHT, PI * 0.5 - lean)
			var at := Vector3(x, 0.5, 1.75)
			put.call("shield", "RuinRound", at, Vector3(0.9, 0.05, 0.9), paint, face, true)
			put.call("shield_boss", "RuinRound", at + face * Vector3(0.0, 0.05, 0.0), Vector3(0.18, 0.08, 0.18), Pal.IRON_RUST, face)
		elif roll < 0.82:
			# Dropped flat in the grass behind the line.
			var at := Vector3(x, 0.03, rng.randf_range(-1.6, -0.4))
			put.call("shield", "RuinRound", at, Vector3(0.82, 0.05, 0.82), paint.darkened(0.06), Basis(Vector3.RIGHT, rng.randf_range(-0.08, 0.08)))
			put.call("shield_boss", "RuinRound", at + Vector3(0.0, 0.04, 0.0), Vector3(0.18, 0.06, 0.18), Pal.IRON_RUST)
		elif roll < 0.9:
			# Split down the boards: two halves apart.
			for k in 2:
				var a := rng.randf() * TAU
				put.call("shield_half", "RuinWood", Vector3(x + cos(a) * 0.3, 0.03, -0.8 + sin(a) * 0.3), Vector3(0.38, 0.04, 0.78), paint.darkened(0.1), Basis(Vector3.UP, a))
		# A spear or a pike stuck in the ground, leaning, by most of them.
		if rng.randf() < 0.7:
			var long := rng.randf() < 0.35
			var length := rng.randf_range(3.6, 4.4) if long else rng.randf_range(2.0, 2.5)
			var d := Vector3(rng.randf_range(-0.35, 0.35), 1.0, rng.randf_range(0.15, 0.6)).normalized()
			var foot := Vector3(x + rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.4))
			put.call("pike" if long else "spear", "RuinWood", foot + d * length * 0.5, Vector3(0.05, length, 0.05), OLD_TIMBER.lightened(0.04), _along(d), long)
			put.call("spear_tip", "RuinWood", foot + d * (length + 0.14), Vector3(0.07, 0.3, 0.03), Pal.IRON, _along(d))
	# Arrows: in the turf in front of the line, flights up.
	for i in int(w * 0.9):
		var d := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.7, -0.3)).normalized() # they came down from +z
		var foot := Vector3(rng.randf_range(-w * 0.5, w * 0.5), 0.0, rng.randf_range(1.6, 5.0))
		put.call("arrow", "RuinWood", foot + d * 0.3, Vector3(0.02, 0.6, 0.02), OLD_PLANK, _along(d))
		put.call("arrow_flight", "RuinThatch", foot + d * 0.56, Vector3(0.05, 0.12, 0.01), Pal.WOOL.lightened(0.1), _along(d))
	put.call("helm", "RuinRound", Vector3(rng.randf_range(-w * 0.4, w * 0.4), 0.12, rng.randf_range(-1.8, -0.8)), Vector3(0.3, 0.22, 0.3), Pal.IRON.darkened(0.1),
		Basis(Vector3.BACK, rng.randf_range(0.3, 1.2)))


## The army's trebuchet, broken where it stood: two A-frames of heavy timber on their sill beams
## (along z), braced across, the axle at their peaks and the long throwing arm canted with its
## end and sling on the ground behind (-z); the counterweight box has torn loose and lies split
## beside the frame, its stones spilled. One leg is snapped. The frame and arm are seen far off.
static func _trebuchet(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var beam := func(n: String, a: Vector3, b: Vector3, thick: float, c: Color, far := false) -> void:
		_put(out, r, o, rot, n, "RuinWood", (a + b) * 0.5, Vector3(thick, a.distance_to(b), thick), c, _along(b - a), far)
	var wood := OLD_TIMBER.darkened(0.08)
	var apex_y := 5.4
	var half_x := 1.1
	var sill := 2.8
	var broke := -1.0 if rng.randf() < 0.5 else 1.0 # which side's front leg snapped
	for sx in [-1.0, 1.0]:
		var x: float = sx * half_x
		beam.call("treb_sill", Vector3(x, 0.15, -sill), Vector3(x, 0.15, sill), 0.32, wood, true)
		var apex := Vector3(x, apex_y, 0.0)
		beam.call("treb_leg", Vector3(x, 0.2, -sill + 0.3), apex, 0.28, wood, true)
		if sx == broke:
			# The front leg snapped a third of the way up; the top half hangs from the apex.
			var foot := Vector3(x, 0.2, sill - 0.3)
			var snap := foot.lerp(apex, 0.33)
			beam.call("treb_leg", foot, snap, 0.28, wood.darkened(0.05), true)
			beam.call("treb_leg_broken", apex, Vector3(x + sx * 0.4, 1.0, sill * 0.55), 0.26, wood.darkened(0.05), true)
		else:
			beam.call("treb_leg", Vector3(x, 0.2, sill - 0.3), apex, 0.28, wood, true)
		beam.call("treb_brace", Vector3(x, 1.6, -sill * 0.62), Vector3(x, 1.6, sill * 0.62), 0.18, wood.lightened(0.03))
	for z in [-sill + 0.2, sill - 0.2]:
		beam.call("treb_cross", Vector3(-half_x - 0.2, 0.2, z), Vector3(half_x + 0.2, 0.2, z), 0.26, wood, true)
	var axle := Vector3(0.0, apex_y - 0.1, 0.0)
	beam.call("treb_axle", Vector3(-half_x - 0.3, axle.y, 0.0), Vector3(half_x + 0.3, axle.y, 0.0), 0.24, Pal.IRON_RUST.lerp(wood, 0.5))
	# The arm: its long end down on the ground behind, the short end up in the air in front.
	var tip := Vector3(rng.randf_range(-0.4, 0.4), 0.3, -rng.randf_range(6.2, 7.0))
	var d := (tip - axle).normalized()
	var short_end := axle - d * 2.4
	beam.call("treb_arm", short_end, tip, 0.34, wood.lightened(0.05), true)
	# The sling: a rope off the tip, its pouch in the grass.
	var pouch := tip + Vector3(rng.randf_range(-0.6, 0.6), -0.25, -rng.randf_range(1.6, 2.2))
	beam.call("treb_sling", tip, pouch + Vector3(0.0, 0.06, 0.0), 0.04, Pal.ROPE)
	put.call("treb_pouch", "RuinThatch", pouch + Vector3(0.0, 0.08, 0.0), Vector3(0.5, 0.16, 0.4), Pal.HIDE_FUR.lerp(OLD_PLANK, 0.5).darkened(0.15))
	# The counterweight box, torn off and split on the ground in front, stones spilled.
	var box := Vector3(rng.randf_range(-0.8, 0.8), 0.6, sill + 1.2)
	var box_tilt := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, rng.randf_range(0.15, 0.3))
	put.call("treb_weight", "RuinWood", box, Vector3(1.7, 1.2, 1.4), OLD_PLANK.darkened(0.12), box_tilt, true)
	for y in [-0.35, 0.35]:
		put.call("treb_band", "RuinWood", box + box_tilt * Vector3(0.0, y, 0.0), Vector3(1.74, 0.08, 1.44), Pal.IRON_RUST, box_tilt)
	for i in rng.randi_range(5, 8):
		var a := rng.randf_range(-1.2, 1.2) + PI * 0.5
		var rr := rng.randf_range(1.0, 2.0)
		var sz := rng.randf_range(0.3, 0.5)
		put.call("treb_stone", "RuinStone", box + Vector3(cos(a) * rr, -0.6 + sz * 0.35, sin(a) * rr), Vector3(sz, sz * 0.7, sz * 0.9), STONE.darkened(rng.randf_range(0.0, 0.12)),
			Basis(Vector3.UP, rng.randf() * TAU))


## A war banner on a long pole driven in at a lean, a crossbar at the top and the cloth hanging
## from it in faded dye, torn into ragged tails at the bottom. Seen from far off.
static func _war_banner(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var lean := Basis(Vector3.BACK, rng.randf_range(0.12, 0.22))
	var length := rng.randf_range(5.2, 6.0)
	put.call("banner_pole", "RuinWood", lean * Vector3(0.0, length * 0.5, 0.0), Vector3(0.08, length, 0.08), OLD_TIMBER, lean, true)
	var top := lean * Vector3(0.0, length - 0.2, 0.0)
	put.call("banner_bar", "RuinWood", top, Vector3(1.3, 0.06, 0.06), OLD_TIMBER, lean, true)
	var cloth: Color = Pal.CLOTH[int(piece.get("cloth", 1)) % Pal.CLOTH.size()].lerp(Pal.SAILCLOTH, 0.3).darkened(0.08)
	var drop := 1.3
	put.call("banner_cloth", "RuinThatch", top + lean * Vector3(0.0, -drop * 0.5 - 0.05, 0.0), Vector3(1.2, drop, 0.03), cloth, lean * Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), true)
	# Ragged tails, different lengths.
	for k in 3:
		var x := (float(k) - 1.0) * 0.4
		var tail := rng.randf_range(0.2, 0.7)
		put.call("banner_tail", "RuinThatch", top + lean * Vector3(x, -drop - 0.05 - tail * 0.5, 0.0), Vector3(0.32, tail, 0.03), cloth.darkened(0.06), lean * Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)))


## A row of `count` hasty graves for the fallen, dug side by side along x: long low barrows of
## turned earth, each marked at its head (-z) with a spear driven in or two planks lashed into a
## cross. One is open from below: a dark hole and the earth heaped up beside it.
static func _war_graves(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt)
	var earth := Pal.BARE_EARTH.lerp(Pal.ROCK, 0.2)
	var count := int(piece.get("count", 6))
	var opened := rng.randi() % count
	for i in count:
		var x := (float(i) - float(count - 1) * 0.5) * 1.6 + rng.randf_range(-0.12, 0.12)
		var z := rng.randf_range(-0.2, 0.2)
		if i == opened:
			put.call("grave_hole", "RuinStone", Vector3(x, 0.02, z), Vector3(0.75, 0.06, 1.7), earth.darkened(0.45))
			put.call("grave_earth", "RuinThatch", Vector3(x + 0.7, 0.15, z + 0.2), Vector3(0.55, 0.4, 1.5), earth, Basis(Vector3.BACK, 0.25))
		else:
			put.call("barrow", "RuinThatch", Vector3(x, 0.08, z), Vector3(0.85, 0.3, 1.9), earth.darkened(rng.randf_range(0.0, 0.1)))
		if rng.randf() < 0.5:
			var d := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.1, 0.1)).normalized()
			var foot := Vector3(x, 0.0, z - 1.15)
			put.call("grave_spear", "RuinWood", foot + d * 0.9, Vector3(0.05, 1.8, 0.05), OLD_TIMBER, _along(d))
			put.call("spear_tip", "RuinWood", foot + d * 1.9, Vector3(0.07, 0.26, 0.03), Pal.IRON, _along(d))
		else:
			var tilt := Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2))
			put.call("grave_cross", "RuinWood", Vector3(x, 0.5, z - 1.15), Vector3(0.08, 1.0, 0.05), OLD_PLANK, tilt)
			put.call("grave_cross", "RuinWood", Vector3(x, 0.0, z - 1.15) + tilt * Vector3(0.0, 0.72, 0.0), Vector3(0.5, 0.07, 0.05), OLD_PLANK, tilt)


## A manor's dovecote: a round tower of field stone with a dressed string course, rows of dark
## nesting holes round its upper half, a low door on its front (+z) and a stepped conical roof
## of dark shakes with a small open lantern on top for the birds; a stretch of the roof has
## fallen in. Body and roof are seen from far off.
static func _dovecote(out: Array, r: Dictionary, piece: Dictionary) -> void:
	var rng := _rng(piece)
	var o: Vector2 = piece.pos
	var rot: float = piece.rot
	var put := func(n: String, layer: String, local: Vector3, sz: Vector3, c: Color, tilt := Basis.IDENTITY, far := false) -> void:
		_put(out, r, o, rot, n, layer, local, sz, c, tilt, far)
	var rad := 1.7
	var h := rng.randf_range(4.6, 5.2)
	put.call("dove_body", "RuinRound", Vector3(0.0, h * 0.5 - 0.2, 0.0), Vector3(rad * 2.0, h + 0.4, rad * 2.0), STONE.darkened(rng.randf_range(0.0, 0.06)), Basis.IDENTITY, true)
	put.call("dove_plinth", "RuinRound", Vector3(0.0, 0.25, 0.0), Vector3(rad * 2.0 + 0.3, 0.7, rad * 2.0 + 0.3), STONE_DARK, Basis.IDENTITY, true)
	put.call("dove_course", "RuinRound", Vector3(0.0, h * 0.55, 0.0), Vector3(rad * 2.0 + 0.16, 0.16, rad * 2.0 + 0.16), DRESSED)
	# Nesting holes: three staggered rows round the upper half (a gap over the door).
	for row in 3:
		var y := h * 0.62 + float(row) * 0.42
		var n := 14
		for i in n:
			var a := TAU * (float(i) + 0.5 * float(row % 2)) / n
			if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.35 and row == 0:
				continue # over the door
			var at := Vector3(cos(a) * rad, y, sin(a) * rad)
			put.call("dove_hole", "RuinStone", at, Vector3(0.18, 0.2, 0.08), STONE_SOOT.darkened(0.2), Basis(Vector3.UP, PI * 0.5 - a))
	# The door on the front, low, and its dark opening.
	put.call("dove_door", "RuinWood", Vector3(0.0, 0.85, rad + 0.02), Vector3(0.8, 1.5, 0.08), OLD_PLANK.darkened(0.2))
	put.call("dove_lintel", "RuinStone", Vector3(0.0, 1.7, rad + 0.04), Vector3(1.1, 0.2, 0.14), DRESSED)
	# The roof: stepped rings of shakes up to a small lantern; one side of the lowest ring gone.
	var fallen := rng.randf() < 0.6
	var tiers := [[rad * 2.0 + 0.5, 0.45], [rad * 1.55, 0.45], [rad * 1.05, 0.45], [rad * 0.55, 0.4]]
	var y0 := h
	for k in tiers.size():
		var t: Array = tiers[k]
		var w: float = t[0]
		var th: float = t[1]
		if fallen and k == 0:
			# Half the eaves ring fell in: two short arcs of it left, the rafters bare between.
			for sx in [-1.0, 1.0]:
				put.call("dove_roof", "RuinWood", Vector3(sx * w * 0.28, y0 + th * 0.5, -w * 0.16), Vector3(w * 0.42, th, w * 0.62), SHAKES, Basis(Vector3.UP, sx * 0.35), true)
			for i in 4:
				var a := PI * 0.5 + (float(i) - 1.5) * 0.35
				var foot := Vector3(cos(a) * w * 0.5, y0, sin(a) * w * 0.5)
				var top := Vector3(0.0, y0 + th * 2.5, 0.0)
				put.call("dove_rafter", "RuinWood", (foot + top) * 0.5, Vector3(0.07, foot.distance_to(top), 0.07), OLD_TIMBER.darkened(0.1), _along(top - foot))
		else:
			put.call("dove_roof", "RuinRound", Vector3(0.0, y0 + th * 0.5, 0.0), Vector3(w, th, w), SHAKES.lightened(0.02 * k), Basis.IDENTITY, true)
		y0 += th
	# The lantern: four posts and a little cap, the birds' way in.
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		put.call("dove_lantern_post", "RuinWood", Vector3(cos(a) * 0.3, y0 + 0.25, sin(a) * 0.3), Vector3(0.06, 0.5, 0.06), OLD_TIMBER)
	put.call("dove_lantern_cap", "RuinRound", Vector3(0.0, y0 + 0.56, 0.0), Vector3(0.9, 0.14, 0.9), SHAKES, Basis.IDENTITY, true)
