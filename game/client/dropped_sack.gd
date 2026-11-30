class_name DroppedSack
extends Node3D
## The sack you dropped when knocked down (Sacks, s2c_sack from protocol v17), drawn where
## you fell: the ruins' own hessian sack (RuinKit's "sack" loot, Palette.BEDROLL), a little
## fuller and with its neck tied off, so it reads as a thing to pick up, not set dressing. Only
## you see your own. No glow and no marker floating over it (art bible sections 7 and 11): you
## know where you fell, and the sack sits on the ground like any other.
##
## The client's loot_spots() adds Sacks.spot() for it, so "[E] Search the sack you dropped"
## and the search bar are the ruin crates' own.

const NODE_NAME := "DroppedSack"

var sack := {} ## Sacks.from_wire: {pos, count}, or {} when none lies out


func _init() -> void:
	name = NODE_NAME
	visible = false


## Show the sack `entries` (s2c_sack) describes, or hide it when there is none.
func sync(entries: PackedFloat32Array) -> void:
	sack = Sacks.from_wire(entries)
	if sack.is_empty():
		visible = false
		return
	if get_child_count() == 0:
		add_child(build())
	position = sack.pos
	visible = true


## Your sack as a Loot spot (Sacks.spot), or {} when none lies out.
func spot() -> Dictionary:
	if sack.is_empty():
		return {}
	return Sacks.spot_at(sack.pos)


## The sack itself, at the origin: a squat body, its tied neck and the cord round it.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Sack"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	var colour := Palette.BEDROLL
	var lean := Basis(Vector3.FORWARD, 0.18)
	var parts := [
		[Transform3D(lean * Basis.from_scale(Vector3(0.6, 0.46, 0.5)), Vector3(0.0, 0.23, 0.0)), colour],
		[Transform3D(lean * Basis.from_scale(Vector3(0.22, 0.18, 0.22)), Vector3(-0.06, 0.52, 0.0)), colour.darkened(0.08)],
		[Transform3D(lean * Basis.from_scale(Vector3(0.25, 0.04, 0.25)), Vector3(-0.05, 0.45, 0.0)), colour.darkened(0.3)],
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Emberlight.bake(cyl, 0.25)
	mm.instance_count = parts.size()
	for i in parts.size():
		mm.set_instance_transform(i, parts[i][0])
		mm.set_instance_color(i, (parts[i][1] as Color).srgb_to_linear())
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "SackParts"
	mmi.multimesh = mm
	mmi.material_override = Emberlight.material("solid")
	root.add_child(mmi)
	return root
