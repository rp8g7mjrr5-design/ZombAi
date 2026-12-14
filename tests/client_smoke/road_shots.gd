extends SceneTree
## The king's roads, photographed (not a test: it never fails, it only draws): the track, its
## ruts and its worn verge on the first two roads of the island, at noon, golden hour and night:
##
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
##     -s tests/client_smoke/road_shots.gd -- --out=/abs/dir [--seed=1126] [--gen=4] [--tag=after] [--time=noon] [--view=road0-along]

const W := 1600
const H := 900
const TIMES := {"noon": 0.5, "golden": 0.74, "night": 0.0}

var out := ""
var seed_v := 1126
var gen_v := WorldGen.LATEST ## --gen=: the generator version 
var tag := "shot"
var only_time := ""
var only_view := ""
var views_file := "" ## --views=: read the views from this JSON instead (the same spots for "before" and "after" shots)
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


## Three views of the king's roads, each on a straight, dry stretch well away from bridges and
## sites: along the road at eye height (along), across it from the verge (across), and from a
## rider's height 14 m up (above).
func _views(_r: Dictionary) -> Dictionary:
	var v := {}
	var found := 0
	for road in WorldGen.roads():
		var line: PackedVector2Array = road
		for i in range(1, line.size() - 1):
			var a := line[i - 1]
			var b := line[i + 1]
			if a.distance_to(b) < 40.0:
				continue
			var mid := line[i]
			if Terrain.height(mid.x, mid.y) < WorldGen.water_level() + 2.0:
				continue
			var dir := (b - a).normalized()
			var side := Vector2(-dir.y, dir.x)
			var h := func(p: Vector2) -> float: return maxf(Terrain.height(p.x, p.y), 0.0)
			var back := mid - dir * 12.0
			var ahead := mid + dir * 30.0
			v["road%d-along" % found] = [Vector3(back.x, h.call(back) + 1.7, back.y), Vector3(ahead.x, h.call(ahead) + 0.6, ahead.y)]
			var off := mid + side * 9.0
			v["road%d-across" % found] = [Vector3(off.x, h.call(off) + 1.7, off.y), Vector3(mid.x, h.call(mid), mid.y)]
			var up := mid - dir * 20.0 + side * 6.0
			v["road%d-above" % found] = [Vector3(up.x, h.call(up) + 14.0, up.y), Vector3(mid.x + dir.x * 25.0, h.call(mid), mid.y + dir.y * 25.0)]
			found += 1
			break
		if found >= 2:
			break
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
			print("[road_shots] saved ", tag, "-", name, "-", t)
	quit(0)
