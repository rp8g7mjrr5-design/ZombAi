class_name GroundDropsView
extends Node3D
## Stacks dropped from packs, lying on the ground for anyone (GroundDrops, s2c_drops from
## protocol v22). Each one is a small tied bundle of the sack's own hessian (DroppedSack,
## Palette.BEDROLL), smaller and lying lower than a knock-down sack, so you can tell "someone
## put this down" from "I fell here". No glow and no floating marker (art bible sections 7 and
## 11): the bundle sits on the ground, and standing at it says what it is ("[E] Pick up ...").
##
## All bundles share one MultiMesh, rebuilt whenever the list changes (a handful at most).

const NODE_NAME := "GroundDrops"
## The bundle's size against the knock-down sack (DroppedSack.build).
const SCALE := 0.55

var drops: Array = [] ## GroundDrops.from_wire: [{id, item, n, pos}]
var _mmi: MultiMeshInstance3D


func _init() -> void:
	name = NODE_NAME


## Show the drops `entries` (s2c_drops) describes; an empty list clears them all.
func sync(entries: PackedFloat32Array) -> void:
	drops = GroundDrops.from_wire(entries)
	_rebuild()


## The nearest drop within GroundDrops.REACH of `pos`, or {}.
func nearest(pos: Vector3) -> Dictionary:
	return GroundDrops.nearest(drops, pos)


## Each bundle's parts: [Transform3D, Color] at the drop, turned by its id so a row of them
## doesn't look stamped out.
static func parts_for(drop: Dictionary) -> Array:
	var colour := Palette.BEDROLL.darkened(0.06)
	var turn := Basis(Vector3.UP, fmod(float(drop.id) * 2.39996, TAU)) # the golden angle
	var lean := turn * Basis(Vector3.FORWARD, 1.25) # lying on its side
	var at: Vector3 = drop.pos
	var s := SCALE
	return [
		[Transform3D(lean * Basis.from_scale(Vector3(0.5, 0.62, 0.5) * s), at + Vector3(0.0, 0.2 * s, 0.0)), colour],
		[Transform3D(lean * Basis.from_scale(Vector3(0.2, 0.14, 0.2) * s), at + turn * Vector3(0.36 * s, 0.2 * s, 0.0)), colour.darkened(0.1)],
		[Transform3D(lean * Basis.from_scale(Vector3(0.23, 0.04, 0.23) * s), at + turn * Vector3(0.3 * s, 0.2 * s, 0.0)), colour.darkened(0.32)],
	]


func _rebuild() -> void:
	var parts: Array = []
	for d in drops:
		parts.append_array(parts_for(d))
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
