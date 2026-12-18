extends TestCase
## Blows knock the dead the way the weapon was moving (Knockback, owner 2026-12-18: "if i hit the
## zombie on the left side of the head with a sledgehammer it should get knocked right"): a
## haymaker's sweep drives a walker across, a thrust straight back, a maul further than a club;
## the server's shove goes that way, a sideways shove still bowls over the one beside it, and the
## walker's reel and fall go with the blow on screen.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _run(g: Dictionary, players: Array, from: float, seconds: float) -> void:
	var t := from
	while t < from + seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, false)


## A walker hunting player 1, facing -z (toward `me`, 1.5 m in front of it).
func _hunting(g: Dictionary, at: Vector3, kind := "walker") -> Dictionary:
	var w := Gloam.rise(g, at, 0.0, 1, kind)
	w.state = "hunt"
	w.prey = 1
	w.yaw = PI
	return w


func test_a_haymaker_knocks_it_across_to_your_left() -> void:
	# You stand at the origin facing +z (yaw 0): your left is +x. It faces you (yaw PI).
	var p := Knockback.push(Vector3.ZERO, 0.0, "stone_maul", "heavy", Vector3(0, 0, 1.5))
	check(p.x > 0.0, "the sweep carries it to your left: %s" % p)
	check(p.y > 0.0, "and still away from you, never toward: %s" % p)
	check(p.x > p.y, "more across than back: %s" % p)
	var it := Knockback.local(p, PI)
	check(it.x < 0.0, "struck on the left side of its head, it goes to its right: %s" % it)
	check(it.y > 0.0, "and rocks back a little: %s" % it)
	# The same swing on one with its back to you: still your left, which is its left now.
	var behind := Knockback.local(p, 0.0)
	check(behind.x > 0.0 and behind.y < 0.0, "from behind: thrown to its left and forward: %s" % behind)


func test_a_thrust_drives_straight_back() -> void:
	for spec in [["fists", "light"], ["wooden_spear", "heavy"], ["stone_spear", "light"], ["short_bow", "heavy"], ["wooden_club", "light"]]:
		var p := Knockback.push(Vector3.ZERO, 0.0, str(spec[0]), str(spec[1]), Vector3(0, 0, 2.0))
		check(absf(p.x) < 0.001 and p.y > 0.0, "%s %s goes straight back: %s" % [spec[0], spec[1], p])
	# Off to one side of your facing: straight away from you along the line it was struck on.
	var side := Knockback.push(Vector3.ZERO, 0.0, "wooden_spear", "light", Vector3(1.0, 0, 1.0))
	check_near(side.angle(), Vector2(1, 1).angle(), 0.001, "along the line from you to it")


func test_a_maul_throws_it_further_than_a_club() -> void:
	var club := Knockback.push(Vector3.ZERO, 0.0, "wooden_club", "heavy", Vector3(0, 0, 1.5))
	var maul := Knockback.push(Vector3.ZERO, 0.0, "stone_maul", "heavy", Vector3(0, 0, 1.5))
	check_near(club.length(), 1.0, 0.001, "a club: the base shove")
	check(maul.length() > club.length() * 1.2, "the maul carries more weight: %.2f" % maul.length())
	check_near(club.normalized().angle(), maul.normalized().angle(), 0.001, "the same swing, the same way")
	for w in Weapons.ORDER + Weapons.TOOLS + ["fists", "short_bow"]:
		check(Knockback.heft(str(w)) >= 1.0, "%s never shoves less than it did" % w)


func test_the_server_shoves_it_the_way_the_blow_went() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g, _here())
	var me := _here() + Vector3(0, 0, -1.5) # in front of it, facing +z at it
	var knock := Knockback.push(me, 0.0, "stone_maul", "heavy", w.pos)
	var start: Vector3 = w.pos
	Gloam.strike(g, int(w.id), 1, me, 0.0, 6.0, true, knock)
	check_eq(str(w.state), "stagger", "it staggers")
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	var moved := Vector2(w.pos.x - start.x, w.pos.z - start.z)
	check(moved.x > 0.5, "knocked across to your left (+x): %s" % moved)
	check(moved.y > 0.0, "and never toward you: %s" % moved)
	check_near(moved.length(), Gloam.STAGGER_SHOVE * Knockback.heft("stone_maul"), 0.25, "a maul's shove, further than a club's")


func test_a_knock_drives_the_jabs_hitch_straight() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g, _here())
	var me := _here() + Vector3(0, 0, -1.5)
	var start: Vector3 = w.pos
	Gloam.strike(g, int(w.id), 1, me, 0.0, 4.0, false, Knockback.push(me, 0.0, "fists", "light", w.pos))
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	var moved := Vector2(w.pos.x - start.x, w.pos.z - start.z)
	check(absf(moved.x) < 0.05 and moved.y > Gloam.JAB_SHOVE * 0.6, "a jab's step straight back: %s" % moved)


func test_swept_into_the_one_beside_it_bowls_it_over() -> void:
	var g := Gloam.new_state()
	var w := _hunting(g, _here())
	# One standing just to your left of it: a straight shove would miss it, the sweep doesn't.
	var beside := Gloam.rise(g, _here() + Vector3(1.0, 0, 0.45), 0.0, 1)
	beside.state = "hunt"
	beside.prey = 1
	var me := _here() + Vector3(0, 0, -1.5)
	Gloam.strike(g, int(w.id), 1, me, 0.0, 6.0, true, Knockback.push(me, 0.0, "stone_maul", "heavy", w.pos))
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	check_eq(str(beside.state), "stumble", "the one beside it is knocked off balance")


func test_the_reel_goes_with_the_blow() -> void:
	var back := ZombaiBody.stagger(0.12, 1.0)
	var right := ZombaiBody.stagger(0.12, 1.0, Vector2(-0.88, 0.48))
	var left := ZombaiBody.stagger(0.12, 1.0, Vector2(0.88, 0.48))
	# Roll about z tips the top of a bone to its right; turn about y faces it to its left.
	check((right.Head as Vector3).z > 0.2, "knocked right: the head goes over to its right (%s)" % right.Head)
	check((right.Head as Vector3).y < -0.3, "and whips round to its right (%s)" % right.Head)
	check((left.Head as Vector3).z < -0.2 and (left.Head as Vector3).y > 0.3, "knocked left: the mirror (%s)" % left.Head)
	check((right.Spine as Vector3).z > 0.1, "the spine bends after it (%s)" % right.Spine)
	check((right.root_pos as Vector3).x < 0.0, "the body goes right (%s)" % right.root_pos)
	check(absf((right.RightUpperLeg as Vector3).z) > absf((right.LeftUpperLeg as Vector3).z), "the right leg steps out to catch it")
	check((back.Head as Vector3).is_equal_approx(ZombaiBody.stagger(0.12, 1.0, Vector2.ZERO).Head), "no knock: the old reel")
	var from_behind := ZombaiBody.stagger(0.12, 1.0, Vector2(0.0, -1.0))
	check((from_behind.Spine as Vector3).x > 0.0, "struck from behind: thrown forward, not back (%s)" % from_behind.Spine)
	var settled := ZombaiBody.stagger(ZombaiBody.STAGGER, 1.0, Vector2(-0.88, 0.48))
	check((settled.Head as Vector3).is_equal_approx(ZombaiBody.shamble(0.0, 0.0, ZombaiBody.STAGGER, 1.0).Head), "and it sags back into the hunch")


func test_the_view_reels_and_drops_it_the_way_it_was_knocked() -> void:
	var view := ZombaiView.new()
	view.feed(_wire([[7, 0.0, 0.0, PI, "hunt"], [8, 3.0, 0.0, PI, "hunt"]]), 0.0)
	check(view.has(7) and view.has(8), "both in view")
	var knock := Knockback.push(Vector3(0, 0, -1.5), 0.0, "stone_maul", "heavy", Vector3.ZERO)
	view.struck("heavy", [7], [], 1.0, 0.0, [], {7: knock})
	var p := view.push(7, 1.1)
	check(p.x < 0.0 and p.y > 0.0, "it reels to its right and back: %s" % p)
	check(view.push(7, 5.0) == Vector2.ZERO, "the reel's lean is gone once it is over")
	check(view.push(8, 1.1) == Vector2.ZERO, "one struck without a knock rocks straight back")
	view.struck("heavy", [8], [8], 2.0, 0.0, [], {8: knock})
	var start := view.facing(8, 2.0)
	var end := view.facing(8, 2.0 + ZombaiView.FALL_TURN)
	check_near(start, PI, 0.001, "it goes over from where it faced")
	var turned := absf(wrapf(end - start, -PI, PI))
	check(turned > 0.5 and turned <= ZombaiView.FALL_TURN_MAX + 0.001, "and turns into the blow as it falls: %.2f rad" % turned)
	var back_dir := -Vector2(sin(end), cos(end)) # it falls backwards: its back is the way it goes
	check(back_dir.dot(knock.normalized()) > 0.9, "so it falls the way it was knocked (%s vs %s)" % [back_dir, knock.normalized()])


## s2c_gloam entries, as test_client_zombai.gd writes them: [id, x, z, yaw, state].
func _wire(list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for e in list:
		out.append_array(PackedFloat32Array([float(e[0]), float(e[1]), float(e[2]), float(e[3]),
			float(Gloam.STATES.find(str(e[4]))), 0.0, float(Gloam.KIND_ORDER.find("walker"))]))
	return out
