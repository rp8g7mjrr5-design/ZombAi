class_name ArrowFlight
extends Node3D
## A loosed arrow in the air (Weapons.RANGED, the short bow): a thin ash shaft with a dark
## fire-hardened point and pale fibre fletching, flying from the archer's chest along their
## facing at SPEED, in a shallow arc, until it reaches `distance` (the shot's range, or where
## the server said it struck: `cut`). Then it is gone; an arrow that survived lies on the
## ground as a drop (GroundDrops) for anyone to pick up.
##
## Art bible: no trail, no glow, no streak. At 45 m/s it is on screen for half a second, so
## the shape and the twang are what sell it. `at` is pure, for tests.

const SPEED := 45.0 ## m/s: fast enough to read as a shot, slow enough to see
const LENGTH := 0.72 ## m, point to nock
const ARC := 0.025 ## the shallow arc's height as a share of its distance
const DROP := 0.3 ## m it falls from the chest to the end of a full shot (aims at a body's middle)
const CHEST := 1.35 ## m above the archer's feet where it leaves the bow

var from := Vector3.ZERO
var dir := Vector3.FORWARD
var distance := 0.0
var t := 0.0


## Where an arrow loosed at `start` heading `heading` (flat, unit) is `time` seconds later, on
## a flight `dist` metres long; past the end it stays at the end.
static func at(start: Vector3, heading: Vector3, dist: float, time: float) -> Vector3:
	var d := clampf(time * SPEED, 0.0, maxf(dist, 0.0))
	var u := d / dist if dist > 0.0 else 1.0
	var p := start + heading * d
	p.y += sin(PI * u) * ARC * dist - DROP * u
	return p


## True once it has flown its whole distance.
func done() -> bool:
	return t * SPEED >= distance


## Shorten the flight to `dist` (it struck something there).
func cut(dist: float) -> void:
	distance = clampf(dist, 0.0, distance)


func launch(feet: Vector3, yaw: float, dist: float) -> void:
	dir = Vector3(sin(yaw), 0.0, cos(yaw))
	from = feet + Vector3(0.0, CHEST, 0.0) + dir * 0.4
	distance = dist
	t = 0.0
	if get_child_count() == 0:
		add_child(_shaft())
	_place()


func _process(delta: float) -> void:
	t += delta
	_place()
	if done():
		queue_free()


func _place() -> void:
	var p := at(from, dir, distance, t)
	var ahead := at(from, dir, distance, t + 0.02)
	var b := basis
	if ahead.distance_to(p) > 0.001:
		b = Basis.looking_at(ahead - p, Vector3.UP)
	transform = Transform3D(b, p)


var _mesh: ArrayMesh ## held here so it outlives the MeshInstance3D child when both are freed


## The shaft along -Z (look_at's forward): point first.
func _shaft() -> MeshInstance3D:
	_mesh = arrow_mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The arrow's mesh: shaft, point and fletching, vertex coloured.
static func arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := Palette.WORKED_WOOD.lerp(Palette.DRIFTWOOD, 0.35)
	_bar(st, Vector3(0, 0, -LENGTH * 0.5), Vector3(0, 0, LENGTH * 0.5), 0.007, shaft)
	_bar(st, Vector3(0, 0, -LENGTH * 0.5 - 0.05), Vector3(0, 0, -LENGTH * 0.5), 0.009, Palette.FIRE_LOG)
	_vane(st, Vector3(0, 1, 0), Palette.LINEN.darkened(0.15))
	_vane(st, Vector3(1, 0, 0), Palette.LINEN.darkened(0.25))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	mesh.surface_set_material(0, m)
	return mesh


## A square bar from `a` to `b` along Z, `r` wide.
static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	var corners := [Vector3(-r, -r, 0), Vector3(r, -r, 0), Vector3(r, r, 0), Vector3(-r, r, 0)]
	for i in 4:
		var c0: Vector3 = corners[i]
		var c1: Vector3 = corners[(i + 1) % 4]
		for v in [a + c0, b + c0, b + c1, a + c0, b + c1, a + c1]:
			st.set_color(c)
			st.add_vertex(v)


## A fletching vane across the nock end, spread along `side`.
static func _vane(st: SurfaceTool, side: Vector3, c: Color) -> void:
	var back := LENGTH * 0.5
	var pts := [Vector3(0, 0, back - 0.13), Vector3(0, 0, back - 0.01), side * 0.022 + Vector3(0, 0, back),
		Vector3(0, 0, back - 0.13), side * 0.022 + Vector3(0, 0, back), side * 0.018 + Vector3(0, 0, back - 0.1),
		Vector3(0, 0, back - 0.13), Vector3(0, 0, back - 0.01), -side * 0.022 + Vector3(0, 0, back),
		Vector3(0, 0, back - 0.13), -side * 0.022 + Vector3(0, 0, back), -side * 0.018 + Vector3(0, 0, back - 0.1)]
	for v in pts:
		st.set_color(c)
		st.add_vertex(v)
