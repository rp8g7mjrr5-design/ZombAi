extends SceneTree
## The render budget all over an island. It prints and writes numbers and never fails itself: CI
## runs it on a few of the heaviest views (tests/client_smoke/island_run.sh) and render_budget.py
## judges them. The client smoke test only measures Ashgrove's spawn; this stands at every beach landing
## and just outside the first site of every ruin kind on a generated island, at noon and night,
## and says what a frame there costs against the art bible's ceilings (section 7):
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path game \
##     -s tests/client_smoke/island_budget.gd -- --out=/abs/file.json [--seed=1126] [--gen=4] \
##     [--view=fallen_castle,windmill] [--parts[=Flora]] [--shots=/abs/dir] [--shard=0/4]
##
## A whole seed takes software GL a few minutes in one go: --shard=I/N does every Nth view, so
## a few can run side by side. A view's draw calls can differ by up to about 8 with which views
## were measured before it, so compare runs of the same list.
##
## It draws the world the way the client does on Medium, without players, walkers or UI: your own
## figure is about 29k triangles more (render_baseline.json, 2026-11-30). The window is small on
## purpose: what is counted does not depend on its size, only on its shape. --parts hides each part of
## the world in turn and prints what it adds to the frame, --parts=Flora each layer of that part
## instead; --shots saves a picture of each view.

const RenderStats := preload("res://tests/client_smoke/render_stats.gd")
const TIMES := {"noon": 0.5, "night": 0.0}
const SETTLE := 5 ## frames after a move before counting: grass and chunks follow the camera
const SIZE := Vector2i(640, 360)

var out := ""
var seed_v := 1126
var gen_v := WorldGen.LATEST
var only_view := ""
var parts := false
var parts_of := "" ## the part whose own layers --parts hides in turn ("" = the whole world's parts)
var shots := ""
var shard := Vector2i(0, 1) ## which views: every y-th from the x-th


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--seed="):
			seed_v = a.substr(7).to_int()
		elif a.begins_with("--gen="):
			gen_v = a.substr(6).to_int()
		elif a.begins_with("--view="):
			only_view = a.substr(7)
		elif a == "--parts" or a.begins_with("--parts="):
			parts = true
			parts_of = a.trim_prefix("--parts").trim_prefix("=")
		elif a.begins_with("--shots="):
			shots = a.substr(8)
		elif a.begins_with("--shard="):
			var p := a.substr(8).split("/")
			shard = Vector2i(p[0].to_int(), maxi(1, p[1].to_int()))
	DisplayServer.window_set_size(SIZE)
	root.size = SIZE
	_run.call_deferred()


## Where to stand and what to look at: name -> [eye, target]. Landings look inland, ruins from
## just past their pad on its most level side.
static func views() -> Dictionary:
	var v := {}
	var all := WorldGen.landings()
	for i in all.size():
		var p := Vector2(all[i].x, all[i].y)
		var inland := (-BeachGen.seaward(p)).normalized()
		v["landing-%d" % i] = _look(p - inland * 3.0, p + inland * 20.0)
	var seen := {}
	for r in Ruins.all():
		if seen.has(r.kind):
			continue
		seen[r.kind] = true
		var c := Vector2(r.pos.x, r.pos.z)
		var best := Vector2.RIGHT
		var low := INF
		for k in 16:
			var d := Vector2.from_angle(TAU * k / 16.0)
			var e := c + d * (float(r.radius) + 7.0)
			var h := Terrain.height(e.x, e.y)
			if h > Terrain.water_level() + 0.5 and absf(h - r.pos.y) < low:
				low = absf(h - r.pos.y)
				best = d
		v[str(r.kind)] = _look(c + best * (float(r.radius) + 7.0), c)
	return v


static func _look(from: Vector2, to: Vector2) -> Array:
	return [Vector3(from.x, Terrain.height(from.x, from.y) + 2.2, from.y), Vector3(to.x, Terrain.height(to.x, to.y) + 1.6, to.y)]


func _run() -> void:
	WorldGen.configure(seed_v, 3000.0, gen_v)
	Quality.use(Quality.MEDIUM)
	Quality.apply_renderer(Quality.MEDIUM)
	DayNight.pinned_fraction = 0.5
	var world := WorldBuilder.build()
	world.add_child(RuinKit.build())
	root.add_child(world)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 600.0
	root.add_child(cam)
	cam.make_current()
	var dn: DayNight = world.get_node("DayNight")
	var stream: TerrainStream = world.get_node("Terrain")
	var rows := []
	print("[island] built after %d ms" % Time.get_ticks_msec())
	var at := views()
	var names := at.keys()
	for i in names.size():
		var name: String = names[i]
		if i % shard.y != shard.x:
			continue
		if only_view != "" and not name in only_view.split(","):
			continue
		var from: Vector3 = at[name][0]
		cam.look_at_from_position(from, at[name][1], Vector3.UP)
		stream.rethink(from)
		stream.fill(from, TerrainStream.RANGE)
		# The meadow fills a few ms a frame as you walk: after a jump across the island it was still
		# up to 26k triangles short when counted. This has it fill in one frame, as on landing.
		world.get_node("Grass").set("filled", false)
		for t in TIMES:
			DayNight.pinned_fraction = TIMES[t]
			dn.apply(TIMES[t])
			var s := await _count()
			rows.append({"seed": seed_v, "view": name, "time": t, "draw_calls": s.draw_calls, "primitives": s.primitives})
			print("[island] seed %d %-20s %-5s %4d draw calls %7d triangles" % [seed_v, name, t, s.draw_calls, s.primitives])
			if shots != "":
				DirAccess.make_dir_recursive_absolute(shots)
				root.get_texture().get_image().save_png(shots.path_join("%d-%s-%s.png" % [seed_v, name, t]))
			if parts:
				await _by_part(world if parts_of == "" else world.get_node(parts_of), s)
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(rows, " "))
	quit(0)


func _count() -> Dictionary:
	for i in SETTLE:
		await process_frame
	await RenderingServer.frame_post_draw
	return RenderStats.sample()


func _by_part(world: Node, whole: Dictionary) -> void:
	for n in world.get_children():
		if not n is VisualInstance3D and not n is Node3D or not n.visible:
			continue
		n.visible = false
		var s := await _count()
		n.visible = true
		if s.draw_calls != whole.draw_calls:
			print("[island]    %-24s %4d draw calls %7d triangles" % [n.name, whole.draw_calls - s.draw_calls, whole.primitives - s.primitives])
