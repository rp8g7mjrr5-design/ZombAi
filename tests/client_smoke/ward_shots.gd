extends SceneTree
## The hearth ward seen in build mode, photographed (not a test: it never fails, it only
## draws). A boundary stone and a lit brazier on Ashgrove, the claim's pegs shown as build
## mode shows them, with the ward's warm band (after) or without it (before):
##
##   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
##     -s tests/client_smoke/ward_shots.gd -- --out=/abs/dir [--tag=after] [--no-ward]

const Claim := preload("res://tests/unit/test_gameplay_build_claim.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")
const W := 1600
const H := 900
const TIMES := {"noon": 0.5, "golden": 0.74, "night": 0.0}

var out := ""
var tag := "shot"
var ward_on := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--tag="):
			tag = a.substr(6)
		elif a == "--no-ward":
			ward_on = false
	DisplayServer.window_set_size(Vector2i(W, H))
	root.size = Vector2i(W, H)
	_run.call_deferred()


func _run() -> void:
	WorldGen.reset()
	DayNight.pinned_fraction = 0.5
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var stone := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), 0.0, bench))
	BuildPieces.publish(BuildPieces.list(st))
	var b := {}
	for i in 60:
		var q := at + Vector2(cos(i * 0.9), sin(i * 0.9)) * (5.0 + float(i % 6) * 3.0)
		if BuildPieces.plan(st, "Fern", "brazier", q, 0.0, bench).ok:
			b = BuildPieces.add(st, BuildPieces.plan(st, "Fern", "brazier", q, 0.0, bench))
			break
	var pieces := BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern"))
	var fires := [{"id": 1, "pos": BuildPieces.brazier_fire(b), "left": 600.0}]
	var world := WorldBuilder.build()
	root.add_child(world)
	var bp := BuiltPieces.new()
	bp.setup()
	world.add_child(bp)
	bp.sync(pieces)
	CampfireProps.sync(world.get_node_or_null(CampfireProps.NODE_NAME), fires, BuildPieces.brazier_fire(b))
	var wards := BuildMode.lit_wards(BuildPieces.mine_state(pieces), fires) if ward_on else []
	var s: Vector2 = stone.at
	var r := BuildPieces.claim_radius(st, stone)
	print("[ward_shots] stone ", s, " radius ", r, " wards ", wards)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 800.0
	root.add_child(cam)
	cam.make_current()
	var dn: DayNight = world.get_node("DayNight")
	var views := {
		"edge": [Vector2(s.x + r + 6.0, s.y + 4.0), 2.0, Vector2(s.x, s.y)],
		"over": [Vector2(s.x - r - 4.0, s.y - r - 4.0), 9.0, Vector2(s.x, s.y)],
	}
	for name in views:
		var e: Vector2 = views[name][0]
		var from := Vector3(e.x, Terrain.height(e.x, e.y) + float(views[name][1]), e.y)
		var to2: Vector2 = views[name][2]
		cam.look_at_from_position(from, Vector3(to2.x, Terrain.height(to2.x, to2.y), to2.y), Vector3.UP)
		bp.show_claims(pieces, from, wards)
		for t in TIMES:
			DayNight.pinned_fraction = TIMES[t]
			dn.apply(TIMES[t])
			for i in 30:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(out)
			img.save_png(out.path_join("%s-%s-%s.png" % [tag, name, t]))
			print("[ward_shots] saved ", tag, "-", name, "-", t)
	quit(0)
