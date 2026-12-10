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
## that breaks snaps (Sfx.snap) where it stood. No numbers, no bars. A door or gate that opens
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
var _rings_key := ""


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
	_hp = hp
	_where = where
	_open = opens
	_rest = rests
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


func _process(delta: float) -> void:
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


func show_claims(pieces: Array, near: Vector3) -> int:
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
		if Vector2(pos.x, pos.z).distance_to(Vector2(near.x, near.z)) > CLAIM_RING_RANGE + BuildPieces.CLAIM_RADIUS:
			continue
		var side := 0 if bool(p.get("mine", false)) else 1
		claims[side].append(Vector2(pos.x, pos.z))
		key += "%d:%.1f:%.1f;" % [side, pos.x, pos.z]
	if key != _rings_key:
		_rings_key = key
		for side in 2:
			var xs: Array = []
			for at in claims[side]:
				xs.append_array(BuildPieceProps.claim_pegs(at))
			var mm: MultiMesh = _rings[side].multimesh
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i])
	var n := 0
	for r in _rings:
		r.visible = r.multimesh.instance_count > 0
		n += r.multimesh.instance_count
	return n


func hide_claims() -> void:
	for r in _rings:
		r.visible = false


func hide_ghost() -> void:
	if _ghost != null:
		_ghost.visible = false
	_ghost_key = ""


func ghost_visible() -> bool:
	return _ghost != null and _ghost.visible
