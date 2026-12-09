extends SceneTree
## Generator v4's stone bridges where roads cross rivers, photographed (not a test: it never
## fails, it only draws). The first bridges on the island, from the bank beside each (side)
## and from the road at eye height (road):
##
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
##     -s tests/client_smoke/bridge_shots.gd -- --out=/abs/dir [--seed=1126] [--gen=4] [--tag=after] [--time=noon] [--view=bridge0-side]

const W := 1600
const H := 900
const TIMES := {"noon": 0.5, "golden": 0.74, "night": 0.0}

var out := ""
var seed_v := 1126
var gen_v := WorldGen.LATEST ## --gen=: the generator version (the small finds are v4 only)
var tag := "shot"
var only_time := ""
var only_view := ""
var views_file := "" ## --views=: read the views from this JSON instead (a build without the town: "before" shots)
var dump_file := "" ## --dump-views=: write the views here too


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--gen="):
			gen_v = a.substr(6).to_int()
		elif a.begins_with("--seed="):
			seed_v = a.substr(7).to_int()
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a.begins_with("--time="):
			only_time = a.substr(7)
		elif a.begins_with("--view="):
			only_view = a.substr(7)
		elif a.begins_with("--views="):
			views_file = a.substr(8)
		elif a.begins_with("--dump-views="):
			dump_file = a.substr(13)

	DisplayServer.window_set_size(Vector2i(W, H))
	root.size = Vector2i(W, H)
	_run.call_deferred()


## Pad metres (before the site's rot) to a world point `up` metres over the ground.
func _at(r: Dictionary, local: Vector2, up: float) -> Vector3:
	var g := RuinLayout.to_world(r, local)
	return Vector3(g.x, maxf(g.y, 0.0) + up, g.z)


## Two views per bridge (the first two): from the bank downstream, side on, and from the road.
func _views(_r: Dictionary) -> Dictionary:
	var v := {}
	var i := 0
	for b in WorldGen.bridges():
		if i >= 2:
			break
		var a: Vector2 = b.a
		var e: Vector2 = b.b
		var mid := (a + e) * 0.5
		var dir := (e - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var c := Vector3(mid.x, Terrain.height(mid.x, mid.y) + 0.5, mid.y)
		var eye := mid + side * 22.0 + dir * 6.0
		v["bridge%d-side" % i] = [Vector3(eye.x, maxf(Terrain.height(eye.x, eye.y), 0.0) + 2.2, eye.y), c]
		var road := a - dir * 6.0
		v["bridge%d-road" % i] = [Vector3(road.x, Terrain.height(road.x, road.y) + 2.0, road.y), Vector3(e.x, Terrain.height(e.x, e.y) + 1.0, e.y)]
		i += 1
	return v


func _run() -> void:
	WorldGen.configure(seed_v, 3000.0, gen_v)
	ResourceNodes.reset()
	var r := {}
	var views := {}
	if views_file != "":
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(views_file))
		for k in raw:
			views[k] = [Vector3(raw[k][0], raw[k][1], raw[k][2]), Vector3(raw[k][3], raw[k][4], raw[k][5])]
	else:
		views = _views(r)
	if dump_file != "":
		var raw := {}
		for k in views:
			raw[k] = [views[k][0].x, views[k][0].y, views[k][0].z, views[k][1].x, views[k][1].y, views[k][1].z]
		FileAccess.open(dump_file, FileAccess.WRITE).store_string(JSON.stringify(raw))
	DayNight.pinned_fraction = 0.5
	var world := WorldBuilder.build()
	root.add_child(world)
	var ruins := RuinKit.build()
	world.add_child(ruins)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 1200.0
	root.add_child(cam)
	cam.make_current()
	var dn: DayNight = world.get_node("DayNight")
	for name in views:
		if only_view != "" and name != only_view:
			continue
		var from: Vector3 = views[name][0]
		var to: Vector3 = views[name][1]
		cam.look_at_from_position(from, to, Vector3.UP)
		for node in world.find_children("*", "", true, false):
			if not node is TerrainStream:
				continue
			var ts: TerrainStream = node
			ts.rethink(from)
			for c in ts.cells_within(from, 300.0):
				if not ts.is_built(c):
					ts._add(c, TerrainMesh.build_chunk(ts.corner(c).x, ts.corner(c).y))
		for t in TIMES:
			if only_time != "" and t != only_time:
				continue
			DayNight.pinned_fraction = TIMES[t]
			dn.apply(TIMES[t])
			for i in 60:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(out)
			img.save_png(out.path_join("%s-%s-%s.png" % [tag, name, t]))
			print("[bridge_shots] saved ", tag, "-", name, "-", t)
	quit(0)
