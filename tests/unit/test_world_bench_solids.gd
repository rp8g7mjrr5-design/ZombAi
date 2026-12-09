extends TestCase
## World stream: camera solids for the workbenches players set down (Benches.placed,
## WorldSolids.bench_solids), so the action camera never ends inside your own camp's bench.
## Renderer-free. Leaves Benches.placed empty.

const Cam := preload("res://client/action_camera.gd")


func _bench(id: int, dx: float, dz: float, rot: float) -> Dictionary:
	var sp := WorldGen.spawn_point()
	var x := sp.x + dx
	var z := sp.z + dz
	return {"id": id, "pos": Vector3(x, Terrain.height(x, z), z), "rot": rot}


func test_a_placed_bench_has_a_solid_holding_every_vertex() -> void:
	var b := _bench(7, 30.0, 18.0, 0.7)
	Benches.publish([b])
	var near := WorldSolids.near(b.pos, 3.0).filter(func(s): return s.source == "workbench" and s.pos == b.pos)
	check_eq(near.size(), 1, "near() finds the placed bench")
	var solid: Dictionary = near[0]
	var outside := 0
	var checked := 0
	for p in Workbench.parts({"pos": b.pos, "rot": b.rot}):
		var mesh: Mesh = Workbench._meshes()[p.layer]
		for v in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			checked += 1
			if not WorldSolids.inside(p.xform * v, solid, 0.005):
				outside += 1
	check(checked > 100, "checked %d vertices" % checked)
	check_eq(outside, 0, "every vertex of the placed bench is inside its solid")
	check(solid.reach < Workbench.FOOTPRINT + 0.3, "the solid hugs the bench (reach %.2f)" % solid.reach)
	Benches.publish([])


func test_solids_follow_the_benches() -> void:
	var a := _bench(1, 30.0, 18.0, 0.0)
	var b := _bench(2, -26.0, 40.0, 1.9)
	Benches.publish([a, b])
	check_eq(WorldSolids.bench_solids().size(), 2, "one solid per placed bench")
	var moved := _bench(1, 50.0, -20.0, 0.0)
	Benches.publish([moved, b])
	var solids := WorldSolids.bench_solids()
	check_eq(solids.size(), 2, "still two after one moved")
	check(solids.any(func(s): return s.pos == moved.pos), "the moved bench's solid is where it stands now")
	check(not solids.any(func(s): return s.pos == a.pos), "and none is left where it stood")
	Benches.publish([])
	check(WorldSolids.bench_solids().is_empty(), "no benches, no solids")
	check(WorldSolids.near(a.pos, 3.0).filter(func(s): return s.source == "workbench" and s.pos == moved.pos).is_empty(), "near() forgets them too")


func test_the_camera_keeps_out_of_a_placed_bench() -> void:
	var b := _bench(3, 30.0, 18.0, 0.4)
	Benches.publish([b])
	var tested := 0
	for i in 16:
		var a := TAU * i / 16.0
		var feet: Vector3 = b.pos + Vector3(cos(a), 0.0, sin(a)) * 2.4
		feet.y = Terrain.height(feet.x, feet.z)
		var props := Cam.camera_solids(feet)
		for j in 8:
			var yaw := TAU * j / 8.0
			var shoulder := Cam.shoulder_point(feet, yaw, 1.0)
			var arm := Cam.clear_arm(shoulder, yaw, Cam.PITCH_DEFAULT, Cam.DIST_DEFAULT, Callable(Terrain, "height"), props)
			var cam := Cam.camera_point(shoulder, yaw, Cam.PITCH_DEFAULT, arm)
			tested += 1
			for s in props:
				if s.source == "workbench" and s.pos == b.pos and WorldSolids.inside(cam, s):
					check(false, "camera at %s ends inside the placed bench" % cam)
					Benches.publish([])
					return
	check_eq(tested, 128, "tested every look around the bench")
	Benches.publish([])
