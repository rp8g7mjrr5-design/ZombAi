extends SceneTree
## The market town, photographed (not a test: it never fails, it only draws). Finds the first
## market town on the island and shoots it from a hill outside, down a street, in the market
## place and from 400 m, plus the first abandoned village from beside its well, at noon,
## golden hour and night (`--view=` and `--time=` pick one):
##
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --path game \
##     -s tests/client_smoke/town_shots.gd -- --out=/abs/dir [--seed=1126] [--tag=after] [--time=noon]

const W := 1600
const H := 900
const TIMES := {"noon": 0.5, "golden": 0.74, "night": 0.0}

var out := ""
var seed_v := 1126
var tag := "shot"
var only_time := ""
var only_view := ""
var views_file := "" ## --views=: read the views from this JSON instead (a build without the town: "before" shots)
var dump_file := "" ## --dump-views=: write the views here too


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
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


func _views(r: Dictionary) -> Dictionary:
	var p := RuinLayout.town(int(r.layout_seed), r.pos)
	var sq: Vector2 = p.square
	var st: Dictionary = p.streets[0]
	var d := Vector2.from_angle(float(st.a))
	var ch: Dictionary = p.church
	var to_church := ((ch.pos as Vector2) - sq).normalized()
	var v := {}
	# From outside, up a little, looking across the roofs to the church tower.
	var wide_from := sq - to_church * 95.0 + to_church.orthogonal() * 30.0
	v["wide"] = [_at(r, wide_from, 14.0), _at(r, sq + to_church * 8.0, 2.0)]
	# Down a street at eye height, from its far end toward the square.
	v["street"] = [_at(r, sq + d * (float(st.length) - 3.0), 1.7), _at(r, sq, 2.4)]
	# In the market place, looking at the hall.
	var hall: Dictionary = p.pieces.filter(func(x): return x.piece == "hall")[0]
	var to_hall := ((hall.pos as Vector2) - sq).normalized()
	v["square"] = [_at(r, sq - to_hall * 6.0 + to_hall.orthogonal() * 3.0, 1.8), _at(r, hall.pos, 2.4)]
	# From 400 m: the roofline and the tower over the land.
	# From about 400 m, on the side with the clearest line of sight over the land.
	var best_far := Vector2.ZERO
	var best_clear := -INF
	for k in 24:
		var dir := Vector2.from_angle(TAU * k / 24.0)
		var eye := _at(r, sq + dir * 400.0, 6.0)
		var target := _at(r, sq, 8.0)
		if eye.y < 1.5:
			continue # in the sea
		var clear := INF
		for i in range(1, 20):
			var q := eye.lerp(target, i / 20.0)
			clear = minf(clear, q.y - Terrain.height(q.x, q.z))
		if clear > best_clear:
			best_clear = clear
			best_far = dir
	v["far"] = [_at(r, sq + best_far * 400.0, 6.0), _at(r, sq, 8.0)]
	# The first abandoned village too, from beside its well (to compare a ruin that is already live).
	var vil := Ruins.all().filter(func(x): return x.kind == "abandoned_village")
	if not vil.is_empty():
		var vr: Dictionary = vil[0]
		var vp := RuinLayout.village(int(vr.layout_seed), vr.pos)
		var well: Vector2 = vp.pieces[0].pos
		v["village"] = [_at(vr, well + Vector2(4.0, 3.0), 1.8), _at(vr, well + Vector2(-14.0, -10.0), 2.0)]
	return v


func _run() -> void:
	WorldGen.configure(seed_v, 3000.0, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	var towns := Ruins.all().filter(func(x): return x.kind == "market_town")
	if towns.is_empty():
		print("[town_shots] no market town on seed ", seed_v)
		quit(0)
		return
	var r: Dictionary = towns[0]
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
			print("[town_shots] saved ", tag, "-", name, "-", t)
	quit(0)
