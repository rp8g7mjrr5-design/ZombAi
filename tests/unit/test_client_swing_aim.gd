extends TestCase
## Where your swing goes (SwingAim, owner 2026-12-17: "more precise"): the blow goes where the
## reticle points, not along a line a shoulder's width beside it, and it settles on the walker
## the reticle is on. The server holds your facing until the blow lands.

const ServerScript := preload("res://server/server.gd")


## The camera behind `feet` facing avatar yaw `yaw`, over the right shoulder, level: [eye, look].
func _camera(feet: Vector3, yaw: float, pitch := ActionCamera.PITCH_DEFAULT, side := 1.0) -> Array:
	var cam_yaw := wrapf(yaw + PI, -PI, PI)
	var shoulder := ActionCamera.shoulder_point(feet, cam_yaw, side)
	var eye := ActionCamera.camera_point(shoulder, cam_yaw, pitch, ActionCamera.DIST_DEFAULT)
	return [eye, ActionCamera.look_dir(cam_yaw, pitch)]


## The look direction from `eye` to the chest of a target at `pos`.
func _look_at(eye: Vector3, pos: Vector3) -> Vector3:
	return (pos + Vector3.UP * SwingAim.CHEST - eye).normalized()


func _w(id: int, pos: Vector3, r := 0.45) -> Dictionary:
	return {"id": id, "pos": pos, "radius": r}


func test_the_old_heading_runs_a_shoulder_beside_the_reticle() -> void:
	# Why this exists: the camera's flat heading from your feet misses a walker square under
	# the reticle with a spear, close in.
	var c := _camera(Vector3.ZERO, 0.0)
	var walker := Vector3(-0.6, 0.0, 1.0) # on the reticle's line (right shoulder: x -0.6), 1 m ahead
	var look := _look_at(c[0], walker)
	var old := Weapons.in_swing(Vector3.ZERO, 0.0, walker, 0.3, "stone_spear", "light")
	var yaw := SwingAim.yaw_for(Vector3.ZERO, c[0], look, "stone_spear", "light", [], 0.0)
	check(not old, "the old line misses a narrow body right under the reticle")
	check(Weapons.in_swing(Vector3.ZERO, yaw, walker, 0.3, "stone_spear", "light"), "the aimed blow hits it")


func test_with_nothing_near_the_blow_crosses_the_reticle_out_front() -> void:
	for side in [1.0, -1.0]:
		for yaw in [0.0, 1.0, -2.5]:
			var c := _camera(Vector3(5, 2, -3), yaw, ActionCamera.PITCH_DEFAULT, side)
			for weapon in ["fists", "wooden_spear", "stone_maul"]:
				var got := SwingAim.yaw_for(Vector3(5, 2, -3), c[0], c[1], weapon, "light", [], 9.0)
				var reach := SwingAim.aim_range(weapon, "light")
				var at := SwingAim.aim_point(Vector3(5, 2, -3), c[0], c[1], reach)
				check(at.is_finite(), "the reticle ray reaches %s's reach" % weapon)
				check_near(Vector2(at.x - 5, at.z + 3).length(), reach, 0.001, "at the reach")
				var tip := Vector3(5, 2, -3) + Vector3(sin(got), 0, cos(got)) * reach
				check_near(Vector2(tip.x, tip.z).distance_to(Vector2(at.x, at.z)), 0.0, 0.001, "the swing's line crosses it")
				# and it turns only a little off your heading, toward the reticle's side
				var off := angle_difference(yaw, got)
				check(absf(off) < deg_to_rad(15.0), "a small turn (%s, %.2f)" % [weapon, off])
				check(signf(off) == -side * 1.0 or absf(off) < 0.001, "toward the shoulder the camera is over")


func test_looking_straight_down_keeps_the_fallback() -> void:
	check_near(SwingAim.yaw_for(Vector3.ZERO, Vector3(0, 3, 0), Vector3.DOWN, "fists", "light", [], 1.25), 1.25, 0.0001)


func test_the_blow_settles_on_the_walker_the_reticle_is_on() -> void:
	var c := _camera(Vector3.ZERO, 0.0)
	var walker := _w(4, Vector3(-0.3, 0.0, 1.8))
	# the reticle a few degrees to its right: close enough to settle on it
	var look: Vector3 = _look_at(c[0], walker.pos).rotated(Vector3.UP, deg_to_rad(-5.0))
	var yaw := SwingAim.yaw_for(Vector3.ZERO, c[0], look, "wooden_club", "light", [walker], 0.0)
	check_near(yaw, atan2(-0.3, 1.8), 0.0001, "square on its middle")
	check_eq(Weapons.targets_hit(Vector3.ZERO, yaw, "wooden_spear", "light", [{"id": "w4", "pos": walker.pos, "radius": 0.45}]), ["w4"], "a spear finds it")


func test_the_nearest_to_the_reticle_wins_and_far_ones_never_draw_it() -> void:
	var c := _camera(Vector3.ZERO, 0.0)
	var a := _w(1, Vector3(0.9, 0.0, 1.6))
	var b := _w(2, Vector3(-0.2, 0.0, 1.7))
	var look := _look_at(c[0], b.pos)
	check_eq(int(SwingAim.locked(Vector3.ZERO, c[0], look, "stone_maul", "light", [a, b]).get("id", -1)), 2, "the one under the reticle")
	var far := _w(3, Vector3(0.0, 0.0, 6.0))
	check(SwingAim.locked(Vector3.ZERO, c[0], _look_at(c[0], far.pos), "stone_maul", "light", [far]).is_empty(), "out of reach: aim as normal")
	var wide := _w(5, Vector3(1.6, 0.0, 1.6))
	check(SwingAim.locked(Vector3.ZERO, c[0], _look_at(c[0], b.pos), "stone_maul", "light", [wide]).is_empty(), "well off the reticle: no pull")


func test_a_bow_needs_a_true_aim() -> void:
	var c := _camera(Vector3.ZERO, 0.0)
	var w := _w(7, Vector3(0.0, 0.0, 12.0), 0.4)
	var dead_on := _look_at(c[0], w.pos)
	check_eq(int(SwingAim.locked(Vector3.ZERO, c[0], dead_on, "short_bow", "light", [w]).get("id", -1)), 7, "on it")
	var off := dead_on.rotated(Vector3.UP, deg_to_rad(6.0))
	check(SwingAim.locked(Vector3.ZERO, c[0], off, "short_bow", "light", [w]).is_empty(), "six degrees off is a miss to aim again")
	# with nothing locked the arrow still crosses the reticle down range
	var yaw := SwingAim.yaw_for(Vector3.ZERO, c[0], c[1], "short_bow", "light", [], 0.0)
	var at := SwingAim.aim_point(Vector3.ZERO, c[0], c[1], SwingAim.BOW_AIM_RANGE)
	check_near(angle_difference(yaw, atan2(at.x, at.z)), 0.0, 0.0001, "down range")


func test_the_server_holds_your_facing_until_the_blow_lands() -> void:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	check(bool(srv.attack_request(1, "heavy", 0.5).ok), "a heavy swing")
	srv._on_input(1, 1, Vector2(0, 1), 2.0)
	check_near(float(srv.sessions[1].yaw), 0.5, 0.0001, "the body stays on the blow in its windup")
	srv.test_now += Weapons.hit_at(Weapons.FISTS, "heavy") + 0.01
	srv._tick_swings(srv.test_now)
	srv._on_input(1, 2, Vector2(0, 1), 2.0)
	check_near(float(srv.sessions[1].yaw), 2.0, 0.0001, "landed: you turn freely again")
	srv.free()
