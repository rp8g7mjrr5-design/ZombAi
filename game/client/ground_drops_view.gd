class_name GroundDropsView
extends Node3D
## Stacks dropped from packs, lying on the ground for anyone (GroundDrops, s2c_drops from
## protocol v22). Each one is a small tied bundle of the sack's own hessian (DroppedSack,
## Palette.BEDROLL), smaller and lying lower than a knock-down sack, so you can tell "someone
## put this down" from "I fell here". No glow and no floating marker (art bible sections 7 and
## 11): the bundle sits on the ground, and standing at it says what it is ("[E] Pick up ...").
##
## All bundles share one MultiMesh, rebuilt whenever the list changes (a handful at most).
##
## Dropping reads in sound and motion, not only in the toast: a bundle that appears while you
## are in the world (a new id in s2c_drops) falls the last SETTLE_DROP metres over
## SETTLE_SECONDS, squashes a little as it lands, and makes a soft cloth flump there
## (Sfx.bundle, heard within SOUND_RANGE). The list a login brings is already lying there:
## after reset() the first sync is silent and still.

const NODE_NAME := "GroundDrops"
## The bundle's size against the knock-down sack (DroppedSack.build).
const SCALE := 0.55
## A new bundle falls this far (m) onto its spot ...
const SETTLE_DROP := 0.35
## ... over this long (s), then squashes by SETTLE_SQUASH and comes back as it lands.
const SETTLE_SECONDS := 0.2
const SETTLE_SQUASH := 0.25
const SQUASH_SECONDS := 0.12
## How far off (m) a bundle landing is heard: a step or two round a camp, not across it.
const SOUND_RANGE := 18.0

var drops: Array = [] ## GroundDrops.from_wire: [{id, item, n, pos}]
var _mmi: MultiMeshInstance3D
var _known := {} ## ids drawn at the last sync
var _primed := false ## false until the first sync after reset(): that one is already lying there
var _settling := {} ## id -> seconds since it appeared
var _flump: AudioStream


func _init() -> void:
	name = NODE_NAME
	set_process(false)


## Show the drops `entries` (s2c_drops) describes; an empty list clears them all.
## Returns the drops that just landed (new since the last sync, never on the first sync after
## reset()), which settle and make their sound.
func sync(entries: PackedFloat32Array) -> Array:
	drops = GroundDrops.from_wire(entries)
	var landed := []
	var now := {}
	for d in drops:
		now[int(d.id)] = true
		if _primed and not _known.has(int(d.id)):
			landed.append(d)
			_settling[int(d.id)] = 0.0
	for id in _settling.keys():
		if not now.has(id):
			_settling.erase(id)
	_known = now
	_primed = true
	_rebuild()
	for d in landed:
		_sound(d.pos)
	set_process(not _settling.is_empty())
	return landed


## Seconds since the drop `id` appeared while it is still settling, INF once at rest.
func age_of(id: int) -> float:
	return float(_settling.get(id, INF))


## A login or a reconnect: the next sync is what is already lying there, so it lands silently.
func reset() -> void:
	_known = {}
	_primed = false
	_settling = {}
	sync(PackedFloat32Array())
	_primed = false


func _process(delta: float) -> void:
	for id in _settling.keys():
		_settling[id] = float(_settling[id]) + delta
		if float(_settling[id]) >= SETTLE_SECONDS + SQUASH_SECONDS:
			_settling.erase(id)
	_rebuild()
	set_process(not _settling.is_empty())


## Where a bundle `age` seconds after it appeared sits against its spot, and how squashed:
## [height above the spot (m), vertical scale]. Falls with gravity's ease-in, squashes on
## touching down, and is at rest (0, 1) from SETTLE_SECONDS + SQUASH_SECONDS on.
static func settle(age: float) -> Vector2:
	if age < SETTLE_SECONDS:
		var f := age / SETTLE_SECONDS
		return Vector2(SETTLE_DROP * (1.0 - f * f), 1.0)
	var s := clampf((age - SETTLE_SECONDS) / SQUASH_SECONDS, 0.0, 1.0)
	return Vector2(0.0, 1.0 - SETTLE_SQUASH * sin(PI * s))


## The nearest drop within GroundDrops.REACH of `pos`, or {}.
func nearest(pos: Vector3) -> Dictionary:
	return GroundDrops.nearest(drops, pos)


## Each bundle's parts: [Transform3D, Color] at the drop, turned by its id so a row of them
## doesn't look stamped out.
## `age` is seconds since it appeared (settle); INF, the default, is at rest.
static func parts_for(drop: Dictionary, age: float = INF) -> Array:
	var colour := Palette.BEDROLL.darkened(0.06)
	var fall := settle(age)
	var turn := Basis(Vector3.UP, fmod(float(drop.id) * 2.39996, TAU)) # the golden angle
	var lean := Basis.from_scale(Vector3(1.0 / sqrt(fall.y), fall.y, 1.0 / sqrt(fall.y))) * turn * Basis(Vector3.FORWARD, 1.25) # lying on its side
	var at: Vector3 = drop.pos + Vector3(0.0, fall.x, 0.0)
	var s := SCALE
	return [
		[Transform3D(lean * Basis.from_scale(Vector3(0.5, 0.62, 0.5) * s), at + Vector3(0.0, 0.2 * s * fall.y, 0.0)), colour],
		[Transform3D(lean * Basis.from_scale(Vector3(0.2, 0.14, 0.2) * s), at + turn * Vector3(0.36 * s, 0.2 * s * fall.y, 0.0)), colour.darkened(0.1)],
		[Transform3D(lean * Basis.from_scale(Vector3(0.23, 0.04, 0.23) * s), at + turn * Vector3(0.3 * s, 0.2 * s * fall.y, 0.0)), colour.darkened(0.32)],
	]


func _rebuild() -> void:
	var parts: Array = []
	for d in drops:
		parts.append_array(parts_for(d, age_of(int(d.id))))
	if parts.is_empty():
		if _mmi != null:
			_mmi.visible = false
		return
	if _mmi == null:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.5
		cyl.height = 1.0
		cyl.radial_segments = 8
		cyl.rings = 1
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Emberlight.bake(cyl, 0.25)
		_mmi = MultiMeshInstance3D.new()
		_mmi.name = "Bundles"
		_mmi.multimesh = mm
		_mmi.material_override = Emberlight.material("solid")
		add_child(_mmi)
	var m := _mmi.multimesh
	m.instance_count = parts.size()
	for i in parts.size():
		m.set_instance_transform(i, parts[i][0])
		m.set_instance_color(i, (parts[i][1] as Color).srgb_to_linear())
	_mmi.visible = true


## A one-shot cloth flump at `at` that frees itself (Sfx.bundle).
func _sound(at: Vector3) -> void:
	if not is_inside_tree():
		return
	if _flump == null:
		_flump = Sfx.bundle(false)
	var p := AudioStreamPlayer3D.new()
	p.stream = _flump
	p.max_distance = SOUND_RANGE
	p.unit_size = 4.0
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
