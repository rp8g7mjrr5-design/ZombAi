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

const NODE_NAME := "BuiltPieces"
const GHOST_ALPHA := 0.5

var _mmi: MultiMeshInstance3D
var _ghost: MultiMeshInstance3D
var _good: StandardMaterial3D
var _bad: StandardMaterial3D
var _ghost_key := ""
var _count := 0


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
	for p in pieces:
		xs.append_array(BuildPieceProps.parts(p))
	var mm := _mmi.multimesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i].xform)
		mm.set_instance_color(i, (xs[i].color as Color).srgb_to_linear())
	_count = pieces.size()
	return xs.size()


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


func hide_ghost() -> void:
	if _ghost != null:
		_ghost.visible = false
	_ghost_key = ""


func ghost_visible() -> bool:
	return _ghost != null and _ghost.visible
