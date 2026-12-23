extends SceneTree
## The small landmarks (wrecked cart, watchtower, shepherd's fold, barber-surgeon, watermill),
## photographed (not a test: it never fails, it only draws). The first of each on the island,
## from just past its pad at eye height, and the watchtower from 120 m:
##
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
##     -s tests/client_smoke/landmark_shots.gd -- --out=/abs/dir [--seed=1126] [--gen=4] [--tag=after] [--time=noon] [--view=watchtower]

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


const KINDS := ["wrecked_cart", "watchtower", "shepherds_fold", "barber_surgeon", "watermill",
	"fishers_hut", "old_meadow", "toll_bridge", "old_mine", "walled_abbey", "garrison_fort", "fallen_castle",
	"travellers_rest", "lone_grave", "cairn_cache", "hunters_blind", "charcoal_camp", "barrow_tomb", "windmill", "beacon_tower", "old_orchard", "quarry", "deserters_camp", "old_battlefield", "manor_house", "fishing_village", "coaching_inn", "drowned_chapel", "old_gallows", "plague_hamlet", "wayside_smithy", "burning_ground", "hermitage", "stone_circle", "shipwreck", "tithe_barn", "old_motte", "motte_bailey", "mountain_refuge", "holy_well", "roadblock", "tannery", "lake_landing", "apiary", "lime_kiln", "ford", "sawpit", "hay_meadow", "bell_pits", "tree_lookout", "tar_kiln", "fish_weir", "ice_house", "smugglers_cache", "potters_yard", "salt_pans", "peat_cutting"]
const FAR := {"watchtower": [120.0, 6.0], "fallen_castle": [260.0, 10.0], "old_battlefield": [90.0, 3.0]} ## kind: [metres away, look-at height]


## One view per kind: the first site of it, from a little past its pad's edge, eye height, on
## the side with the most open ground; the watchtower and the castle also from afar (FAR).
func _views(_r: Dictionary) -> Dictionary:
	var v := {}
	for kind in KINDS:
		var sites := Ruins.all().filter(func(x): return x.kind == kind)
		if sites.is_empty():
			continue
		var r: Dictionary = sites[0]
		var c := Vector2(r.pos.x, r.pos.z)
		var best := Vector2.RIGHT
		var low := INF
		for k in 16:
			var d := Vector2.from_angle(TAU * k / 16.0)
			var e := c + d * (float(r.radius) + 7.0)
			var h := Terrain.height(e.x, e.y)
			if h > 0.5 and absf(h - r.pos.y) < low:
				low = absf(h - r.pos.y)
				best = d
		var eye := c + best * (float(r.radius) + 7.0)
		v[kind] = [Vector3(eye.x, Terrain.height(eye.x, eye.y) + 2.2, eye.y), Vector3(c.x, r.pos.y + 1.6, c.y)]
		if FAR.has(kind):
			var far := c + best * float(FAR[kind][0])
			v[kind + "-far"] = [Vector3(far.x, Terrain.height(far.x, far.y) + 2.2, far.y), Vector3(c.x, r.pos.y + float(FAR[kind][1]), c.y)]
	# The village chapel's front, from the path to its door (the dressed doorway).
	var villages := Ruins.all().filter(func(x): return x.kind == "abandoned_village")
	if not villages.is_empty():
		var vr: Dictionary = villages[0]
		for piece in RuinLayout.plan(vr).pieces:
			if str(piece.piece) != "chapel":
				continue
			var hz: float = (piece.size as Vector2).y * 0.5
			var at := RuinLayout.to_world(vr, (piece.pos as Vector2) + Vector2(0.0, hz + 7.0).rotated(-float(piece.rot)))
			var door := RuinLayout.to_world(vr, (piece.pos as Vector2) + Vector2(0.0, hz).rotated(-float(piece.rot)))
			v["chapel-door"] = [at + Vector3(0.0, 1.8, 0.0), door + Vector3(0.0, 2.6, 0.0)]
	# v4's road dressing: the first of each kind, from across the road.
	for dkind in RoadDressing.KINDS:
		var found := RoadDressing.spots().filter(func(x): return x.kind == dkind)
		if found.is_empty():
			continue
		var d: Dictionary = found[0]
		var at: Vector2 = d.pos
		var toward := Vector2(0.0, 1.0).rotated(-float(d.yaw)) # its front, toward the road
		var eye := at + toward * 9.0 + toward.orthogonal() * 3.0
		v["road-" + dkind] = [Vector3(eye.x, Terrain.height(eye.x, eye.y) + 1.9, eye.y), Vector3(at.x, Terrain.height(at.x, at.y) + 0.6, at.y)]
	# v4's field walls: from beside the longest run, looking along it and over the fields.
	var longest := {}
	for run in FieldWalls.runs():
		if longest.is_empty() or run.a.distance_to(run.b) > longest.a.distance_to(longest.b):
			longest = run
	if not longest.is_empty():
		var a: Vector2 = longest.a
		var b: Vector2 = longest.b
		var side := (b - a).normalized().orthogonal()
		var eye := a + (b - a) * 0.1 + side * 6.0
		var at := a + (b - a) * 0.6
		v["field-walls"] = [Vector3(eye.x, Terrain.height(eye.x, eye.y) + 2.2, eye.y), Vector3(at.x, Terrain.height(at.x, at.y) + 0.8, at.y)]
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
			print("[landmark_shots] saved ", tag, "-", name, "-", t)
	quit(0)
