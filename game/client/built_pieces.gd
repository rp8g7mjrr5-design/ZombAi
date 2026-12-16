class_name BuiltPieces
extends Node3D
## The timber pieces players built (BuildPieces, s2c_pieces from protocol v24), drawn as one
## MultiMesh of boards and posts (BuildPieceProps): a whole camp is one draw call, and it is
## laid out again only when the list changes (someone built), never while playing (art bible
## section 7). The client keeps BuildPieces.placed in step, so MoveSolids stops you at a wall
## the moment it stands, as the server does.
##
## The build ghost (`show_ghost`) lives here too: the piece you are about to build, see-through,
## pale when it fits and smoulder red when it doesn't, at exactly the spot the server will use.
##
## The breaking look (Building 5): a piece that has taken blows is drawn darker, the more the
## nearer it is to giving (DAMAGE_DARKEN at its last hit point); each blow (its hp lower in a
## new list) shakes its boards for SHAKE_SECONDS and booms there (Sfx.board_thud), and a piece
## that breaks snaps (Sfx.snap) where it stood. Each blow also knocks a few splinters off it
## (`splinters`: SPLINTERS chips of its own colour, timber or stone, a short hop, gone in under
## a second; art bible section 10, a gather's size of effect). No numbers, no bars. A door or gate that opens
## or shuts in a new list creaks there (Sfx.door_swing), the shut one with its latch.

const NODE_NAME := "BuiltPieces"
const GHOST_ALPHA := 0.5
const DAMAGE_DARKEN := 0.45 ## how much darker a piece is drawn at its last hit point
const SHAKE_SECONDS := 0.3
const SHAKE_METRES := 0.05 ## the boards' jolt at the blow, dying away
const SOUND_RANGE := 40.0 ## metres a blow or a break is heard to

var _mmi: MultiMeshInstance3D
var _ghost: MultiMeshInstance3D
var _good: StandardMaterial3D
var _bad: StandardMaterial3D
var _ghost_key := ""
var _count := 0
var _hp := {} ## piece id -> its hp share in the last list
var _where := {} ## piece id -> its middle, for the sounds
var _ranges := {} ## piece id -> [first part, count] in the MultiMesh
var _xforms: Array = [] ## every part's resting transform
var _shakes := {} ## piece id -> seconds of shaking left
var _thud: AudioStream
var _snap: AudioStream
var _open := {} ## door or gate id -> whether it stood open in the last list
var _creaks := [] ## Sfx.door_swing: [door opening, shutting, gate opening, shutting], made on first use
var _drum: AudioStream
const DRUM_HEARD := 90.0 ## metres an alarm drum carries: further than a blow, it is meant to
var drums_beat := 0 ## alarm drums that started beating in the last list (tests)
var _rest := {} ## a chest, bedroll or brazier id -> the height it stood at in the last list
const LAND_DROP := 0.3 ## a loose piece this much lower in a new list fell (its floor went): a thud
var _rings: Array = [] ## [yours, others'] MultiMeshInstance3D: claimed land's edge in build mode
const SPLINTERS := 5 ## chips per blow
const BREAK_SPLINTERS := 14 ## chips when a piece gives way: the loud moment, still under a second
var _tint := {} ## piece id -> its boards' colour in the last list, for the chips when it breaks
const SPLINTER_POOL := 40 ## flying chips at once; the oldest slot is reused past this
var _chips: MultiMeshInstance3D
var _bits: Array = [] ## flying chips: NodeFx bit dicts plus "slot" and "age"
var _next_chip := 0
var _blows := 0 ## blows seen, so each burst flies differently
var _rings_key := ""
var _ward: MultiMeshInstance3D ## the hearth ward's warm band inside your pegs, in build mode
var _ward_key := ""
const WARD_ALPHA := 0.2 ## faint: a glow on the ground, never a painted line
## Your land grows (the claim grows as you build it up): when a new list has your stone's growth
## (its legs, BuildPieces.claim_radius_in) up on the last, the ring of pegs stands out round it
## for GROW_SHOW seconds, build mode or not, with a soft rising call (Sfx.land_grows).
const GROW_SHOW := 4.0
var _my_grow := -1.0 ## your stone's growth in the last list; -1 before the first or with no stone
var _grow_show := 0.0 ## seconds the grown ring has left on show
var _grow_sound: AudioStream
var grew := 0 ## times your land grew (tests)


func _init() -> void:
	name = NODE_NAME


func setup() -> void:
	var mesh := BuildPieceProps.mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "Timber"
	_mmi.multimesh = mm
	_mmi.material_override = Emberlight.material("solid")
	add_child(_mmi)
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	gm.mesh = mesh
	gm.instance_count = BuildPieceProps.MAX_PARTS
	gm.visible_instance_count = 0
	_ghost = MultiMeshInstance3D.new()
	_ghost.name = "Ghost"
	_ghost.multimesh = gm
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_good = PlaceGhost._material(PlaceGhost.tint(""))
	_bad = PlaceGhost._material(PlaceGhost.tint("taken"))
	_ghost.material_override = _good
	_ghost.visible = false
	add_child(_ghost)
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.use_colors = true
	cm.mesh = mesh
	cm.instance_count = SPLINTER_POOL
	for i in SPLINTER_POOL:
		cm.set_instance_transform(i, Transform3D(NodeProps.HIDDEN, Vector3.ZERO))
	_chips = MultiMeshInstance3D.new()
	_chips.name = "Splinters"
	_chips.multimesh = cm
	_chips.material_override = Emberlight.material("solid")
	_chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chips.visible = false # only while chips fly: a quiet camp stays one draw call
	add_child(_chips)


## Make the drawn pieces match `pieces` ([{id, kind, pos, turn, legs}], BuildPieces.from_wire)
## and publish them for MoveSolids. Returns how many boxes are drawn.
func sync(pieces: Array) -> int:
	if _mmi == null:
		setup()
	BuildPieces.publish(pieces)
	var xs: Array = []
	var hp := {}
	var where := {}
	var opens := {}
	var rests := {}
	var tints := {}
	landed = 0
	drums_beat = 0
	_ranges = {}
	for p in pieces:
		var id := int(p.get("id", -1))
		var parts := BuildPieceProps.parts(p)
		var share := clampf(float(p.get("hp", 1.0)), 0.0, 1.0)
		_ranges[id] = [xs.size(), parts.size()]
		for part in parts:
			part.color = damaged_colour(part.color, share)
		xs.append_array(parts)
		hp[id] = share
		where[id] = (p.pos as Vector3) + Vector3(0.0, 1.2, 0.0)
		if _hp.has(id) and share < float(_hp[id]) - 0.0001:
			_shakes[id] = SHAKE_SECONDS
			_sound(_thud_stream(), where[id])
			if str(p.get("kind", "")) == "barricade":
				# Only the dead beat on it, and each blow tears the one beating on the stakes
				# (BuildPieces.spike): a wet smack under the boards' thud says it bit back.
				bites += 1
				_sound(_bite_stream(), (p.pos as Vector3) + Vector3(0.0, 0.8, 0.0))
			if not parts.is_empty():
				_blows += 1
				_fly(splinters(p.pos as Vector3, parts[0].color as Color, id * 7919 + _blows * 104729))
		if not parts.is_empty():
			tints[id] = parts[0].color
		if str(p.get("kind", "")) in BuildPieces.LOOSE:
			var y := (p.pos as Vector3).y
			if _rest.has(id) and y < float(_rest[id]) - LAND_DROP:
				_sound(_thud_stream(), p.pos as Vector3) # it came down with its floor
				landed += 1
			rests[id] = y
		if str(p.get("kind", "")) in ["door", "gate"]:
			var now_open := bool(p.get("open", false))
			if _open.has(id) and bool(_open[id]) != now_open:
				_sound(_creak_stream(now_open, str(p.kind) == "gate"), where[id])
			opens[id] = now_open
		elif str(p.get("kind", "")) == "drum":
			var beating := bool(p.get("open", false))
			if beating and not bool(_open.get(id, false)):
				if _drum == null:
					_drum = Sfx.alarm_drum()
				_sound(_drum, where[id], DRUM_HEARD) # the dead are at someone's line
				drums_beat += 1
				MapWindow.heard_drum(id, p.pos as Vector3, bool(p.get("mine", false)), MapWindow.clock())
			opens[id] = beating
	for id in _hp:
		if not hp.has(id) and float(_hp[id]) < 0.999:
			_sound(_snap_stream(), _where.get(id, Vector3.ZERO)) # it gave under the blows
			if _tint.has(id):
				_blows += 1
				var foot: Vector3 = _where.get(id, Vector3.ZERO) - Vector3(0.0, 1.2, 0.0)
				_fly(splinters(foot, _tint[id] as Color, id * 7919 + _blows * 104729, BREAK_SPLINTERS))
	_hp = hp
	_where = where
	_open = opens
	_rest = rests
	var my_grow := -1.0
	var stone := Vector3.ZERO
	for p in pieces:
		if str(p.get("kind", "")) == "claim" and bool(p.get("mine", false)):
			my_grow = clampf(float(p.get("legs", 0.0)), 0.0, BuildPieces.CLAIM_GROW_MAX)
			stone = p.pos
	if _my_grow >= 0.0 and my_grow > _my_grow + 0.01:
		grew += 1
		_grow_show = GROW_SHOW
		show_claims(pieces, stone)
		if _grow_sound == null:
			_grow_sound = Sfx.land_grows()
		_sound(_grow_sound, stone + Vector3(0.0, 1.0, 0.0), BuildPieces.CLAIM_RADIUS + BuildPieces.CLAIM_GROW_MAX)
	_my_grow = my_grow
	_tint = tints
	var mm := _mmi.multimesh
	mm.instance_count = xs.size()
	_xforms = []
	for i in xs.size():
		mm.set_instance_transform(i, xs[i].xform)
		mm.set_instance_color(i, (xs[i].color as Color).srgb_to_linear())
		_xforms.append(xs[i].xform)
	_count = pieces.size()
	return xs.size()


## A board's colour on a piece at `share` of its hit points: darker the nearer it is to giving.
static func damaged_colour(c: Color, share: float) -> Color:
	return c.darkened((1.0 - clampf(share, 0.0, 1.0)) * DAMAGE_DARKEN)


## Pieces shaking from a blow (none most of the time: nothing is done then).
func shaking() -> int:
	return _shakes.size()


## The splinters a blow knocks off a piece standing at `at` whose boards are `colour`: SPLINTERS
## thin chips (or grit, for stone: the piece's own colour either way) from about waist height on
## the piece, hopping out and dropping to its foot within a second. NodeFx's bit dicts, so
## NodeFx.bit_xform flies them. Seeded, so tests see the same burst. A piece that breaks throws
## BREAK_SPLINTERS (`n`) instead.
static func splinters(at: Vector3, colour: Color, seed: int, n: int = SPLINTERS) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array = []
	for i in n:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		out.append({"p0": at + dir * rng.randf_range(0.1, 0.4) + Vector3.UP * rng.randf_range(0.5, 0.9),
			"v": dir * rng.randf_range(0.8, 1.6) + Vector3.UP * rng.randf_range(1.0, 2.0),
			"life": rng.randf_range(0.75, 0.95), "fall": "arc", "ground": at.y + 0.02,
			"size": Vector3(0.035, 0.025, rng.randf_range(0.1, 0.2)),
			"spin": Vector3(rng.randf_range(-1, 1), 1.0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(5.0, 10.0),
			"phase": 0.0, "glow": 0.0, "color": colour.lightened(rng.randf() * 0.12)})
	return out


## A walker went over at `at` (s2c_gloam's trip): if that is over a stake pit, the stakes take it
## with a crunch of splitting wood and a spray of splinters out of the pit, so a trap you dug
## says it worked from across the yard. Returns whether it was a pit.
const PIT_SPLINTERS := 9
var pits_sprung := 0 ## walkers seen fall on stakes (tests)


func pit_sprung(at: Vector3) -> bool:
	var pit := BuildPieces.pit_under(BuildPieces.placed, at)
	if pit.is_empty():
		return false
	var id := int(pit.id)
	var foot: Vector3 = pit.pos
	pits_sprung += 1
	_sound(_snap_stream(), foot + Vector3(0.0, 0.3, 0.0))
	_blows += 1
	var tint: Color = _tint.get(id, Color(0.45, 0.36, 0.26))
	_fly(splinters(foot, tint, id * 7919 + _blows * 104729, PIT_SPLINTERS))
	return true


## Whether the ring of pegs is showing (build mode, or your land just grew).
func claims_shown() -> bool:
	return _rings.any(func(r): return r.visible)


## Splinters in flight (tests).
func flying() -> int:
	return _bits.size()


func _fly(bits: Array) -> void:
	if _chips == null:
		return
	var mm := _chips.multimesh
	for b in bits:
		var slot := _next_chip
		_next_chip = (_next_chip + 1) % SPLINTER_POOL
		_bits = _bits.filter(func(o): return int(o.slot) != slot)
		b.slot = slot
		b.age = 0.0
		mm.set_instance_color(slot, (b.color as Color).srgb_to_linear())
		mm.set_instance_transform(slot, NodeFx.bit_xform(b, 0.0))
		_bits.append(b)
	_chips.visible = not _bits.is_empty()


func _process(delta: float) -> void:
	if not _bits.is_empty() and _chips != null:
		var cm := _chips.multimesh
		var alive: Array = []
		for b in _bits:
			b.age = float(b.age) + delta
			cm.set_instance_transform(int(b.slot), NodeFx.bit_xform(b, float(b.age)))
			if float(b.age) < float(b.life):
				alive.append(b)
		_bits = alive
		_chips.visible = not _bits.is_empty()
	if _grow_show > 0.0:
		_grow_show -= delta
		if _grow_show <= 0.0:
			hide_claims() # build mode shows them again next frame if it is up
	if _shakes.is_empty() or _mmi == null:
		return
	var mm := _mmi.multimesh
	for id in _shakes.keys():
		var left := float(_shakes[id]) - delta
		var r: Array = _ranges.get(id, [0, 0])
		var amp := SHAKE_METRES * maxf(left, 0.0) / SHAKE_SECONDS
		var jolt := Vector3(sin(left * 90.0), 0.0, cos(left * 70.0)) * amp
		for i in range(int(r[0]), mini(int(r[0]) + int(r[1]), _xforms.size())):
			var x: Transform3D = _xforms[i]
			mm.set_instance_transform(i, Transform3D(x.basis, x.origin + jolt))
		if left <= 0.0:
			_shakes.erase(id)
		else:
			_shakes[id] = left


var bites := 0 ## blows heard on a spiked barricade, each one biting the walker back (tests)
var _bite: AudioStream


func _bite_stream() -> AudioStream:
	if _bite == null:
		_bite = Sfx.thwack()
	return _bite


func _thud_stream() -> AudioStream:
	if _thud == null:
		_thud = Sfx.board_thud()
	return _thud


func _creak_stream(opening: bool, heavy: bool) -> AudioStream:
	if _creaks.is_empty():
		_creaks = [Sfx.door_swing(true), Sfx.door_swing(false), Sfx.door_swing(true, true), Sfx.door_swing(false, true)]
	return _creaks[(0 if opening else 1) + (2 if heavy else 0)]


## How many loose pieces came down with their floor in the last list (tests).
var landed := 0


## How many doors and gates the last list held, open or shut (tests).
func doors_heard() -> int:
	return _open.size()


func _snap_stream() -> AudioStream:
	if _snap == null:
		_snap = Sfx.snap()
	return _snap


## A one-shot 3D sound at `at` that frees itself.
func _sound(stream: AudioStream, at: Vector3, heard: float = SOUND_RANGE) -> void:
	if not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.max_distance = heard
	p.unit_size = 6.0
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


func count() -> int:
	return _count


## Show the piece `p` ({kind, pos, turn, legs}) you are about to build, tinted for `ok`.
func show_ghost(p: Dictionary, ok: bool) -> void:
	if _ghost == null:
		setup()
	var pos: Vector3 = p.pos
	var key := "%s:%.2f:%.2f:%.2f:%.3f" % [p.kind, pos.x, pos.y, pos.z, float(p.turn)]
	if key != _ghost_key:
		_ghost_key = key
		var xs := BuildPieceProps.parts(p)
		var mm := _ghost.multimesh
		var n := mini(xs.size(), mm.instance_count)
		for i in n:
			mm.set_instance_transform(i, xs[i].xform)
		mm.visible_instance_count = n
	_ghost.material_override = _good if ok else _bad
	_ghost.visible = true


## Build mode shows where claimed land ends (milestone 2): a ring of pale pegs round your own
## boundary stone, smoulder red round anyone else's within CLAIM_RING_RANGE of `near`, so you see
## where you may build before the ghost says no. Laid out again only when the claims change.
## Returns how many pegs stand.
const CLAIM_RING_RANGE := 120.0


func show_claims(pieces: Array, near: Vector3, wards: Array = []) -> int:
	if _rings.is_empty():
		for side in 2:
			var tint := PlaceGhost.tint("" if side == 0 else "taken")
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = BuildPieceProps.mesh()
			var r := MultiMeshInstance3D.new()
			r.name = "ClaimRingMine" if side == 0 else "ClaimRingTheirs"
			r.multimesh = mm
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r.material_override = PlaceGhost._material(tint)
			add_child(r)
			_rings.append(r)
	var claims: Array = [[], []]
	var key := ""
	for p in pieces:
		if str(p.get("kind", "")) != "claim":
			continue
		var pos: Vector3 = p.pos
		var radius := BuildPieces.claim_radius_in(p) # grown as its owner built it up
		if Vector2(pos.x, pos.z).distance_to(Vector2(near.x, near.z)) > CLAIM_RING_RANGE + radius:
			continue
		var side := 0 if bool(p.get("mine", false)) else 1
		claims[side].append([Vector2(pos.x, pos.z), radius])
		key += "%d:%.1f:%.1f:%.0f;" % [side, pos.x, pos.z, radius]
	if key != _rings_key:
		_rings_key = key
		for side in 2:
			var xs: Array = []
			for c in claims[side]:
				xs.append_array(BuildPieceProps.claim_pegs(c[0], c[1]))
			var mm: MultiMesh = _rings[side].multimesh
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i])
	_show_ward(wards)
	var n := 0
	for r in _rings:
		r.visible = r.multimesh.instance_count > 0
		n += r.multimesh.instance_count
	return n


## The hearth ward (follow-up from the hearth ward): a faint warm band just inside your pegs
## while a lit brazier of yours wards the claim (`wards`: BuildMode.lit_wards), so the brazier's
## promise is something you see. Laid out again only when the wards change.
func _show_ward(wards: Array) -> void:
	if _ward == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BoxMesh.new()
		_ward = MultiMeshInstance3D.new()
		_ward.name = "WardRing"
		_ward.multimesh = mm
		_ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ward.material_override = PlaceGhost._material(Color(Palette.EMBER, WARD_ALPHA))
		add_child(_ward)
	var key := ""
	for w in wards:
		key += "%.1f:%.1f:%.1f;" % [w.x, w.y, w.z]
	if key != _ward_key:
		_ward_key = key
		var xs: Array = []
		for w in wards:
			xs.append_array(BuildPieceProps.ward_band(Vector2(w.x, w.y), w.z))
		_ward.multimesh.instance_count = xs.size()
		for i in xs.size():
			_ward.multimesh.set_instance_transform(i, xs[i])
	_ward.visible = _ward.multimesh.instance_count > 0


## Whether the hearth ward's band shows (tests).
func ward_shown() -> bool:
	return _ward != null and _ward.visible


func hide_claims() -> void:
	for r in _rings:
		r.visible = false
	if _ward != null:
		_ward.visible = false


func hide_ghost() -> void:
	if _ghost != null:
		_ghost.visible = false
	_ghost_key = ""


func ghost_visible() -> bool:
	return _ghost != null and _ghost.visible
