extends TestCase
## The finishing motion (follow-up from #404, "finish the fallen"): a haymaker at a Zombai down
## on the ground is drawn as a downward chop (AvatarClips "finish"): the arm goes up over the
## head and comes straight down as the hips drop, instead of the level haymaker that sails
## over its back.


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func test_the_chop_goes_up_then_down() -> void:
	var w := 0.4
	var a := 0.12
	var r := 0.4
	var raised := AvatarClips.swing("finish", w, w, a, r)
	var hay := AvatarClips.swing("heavy", w, w, a, r)
	check(float(raised["RightUpperArm"].x) < float(hay["RightUpperArm"].x) - 1.0, "the arm is up over the head, not drawn back")
	var landed := AvatarClips.swing("finish", w + a, w, a, r)
	check(float(landed["RightUpperArm"].x) > float(raised["RightUpperArm"].x) + 1.5, "it comes down")
	check(float(landed["Spine"].x) > 0.3, "the body folds over it")
	check_near(float(landed.crouch), AvatarClips.FINISH_DROP, 0.001, "the hips drop onto it")
	check(float(landed.crouch) > float(AvatarClips.swing("heavy", w + a, w, a, r).crouch), "lower than a haymaker")
	var done := AvatarClips.swing("finish", w + a + r, w, a, r)
	check_near(float(done["RightUpperArm"].x), float(AvatarClips.guard()["RightUpperArm"].x), 0.001, "back to the guard")


func test_a_haymaker_at_the_fallen_plays_the_chop() -> void:
	var g := Gloam.new_state()
	var here := _here()
	var c := Gloam.rise(g, here + Vector3(0, 0, 1.0), 0.0, -1, "crawler")
	var Client := load("res://client/client.gd")
	var cl: Node = cl_new(Client)
	var body := Node3D.new()
	cl.add_child(body)
	body.position = here
	cl.avatars[7] = {"node": body, "yaw": 0.0}
	var now: float = cl._now()
	cl.zombai.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), now)
	check_eq(cl.swing_clip("heavy", 7, Weapons.FISTS), "finish", "a crawler at your feet: chop down")
	check_eq(cl.swing_clip("light", 7, Weapons.FISTS), "light", "a jab stays a jab")
	cl.avatars[7].yaw = PI
	check_eq(cl.swing_clip("heavy", 7, Weapons.FISTS), "heavy", "facing away: a plain haymaker")
	cl.avatars[7].yaw = 0.0
	c.kind = "walker"
	c.state = "hunt"
	cl.zombai.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), now)
	check_eq(cl.swing_clip("heavy", 7, Weapons.FISTS), "heavy", "on its feet: a plain haymaker")
	check_eq(cl.swing_clip("heavy", 99, Weapons.FISTS), "heavy", "no one there: as swung")
	cl.free()


func test_the_view_finds_it_in_the_arc() -> void:
	var g := Gloam.new_state()
	var here := _here()
	var w := Gloam.rise(g, here + Vector3(0, 0, 2.2), 0.0)
	w.state = "hunt"
	Gloam.stumble(g, w, 0.0, true)
	var v := ZombaiView.new()
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 10.0)
	var lying := 10.0 + Gloam.TRIP_FALL + 0.3
	check(not v.grounded_in_swing(here, 0.0, Weapons.FISTS, lying), "out of a fist's reach")
	check(v.grounded_in_swing(here, 0.0, "wooden_spear", lying), "in a spear's")
	check(not v.grounded_in_swing(here, 0.0, "wooden_spear", 10.0), "still going over: not yet")


func cl_new(Client) -> Node:
	return Client.new()
