extends TestCase
## Your blow lands on the frame it connects (ImpactPrediction): the client feels a blow on a
## walker it surely hits as your weapon reaches it, s2c_gloam_hits only confirms it (nothing
## plays twice), and a blow it isn't sure of is left to the server.


func _wire(list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for e in list:
		out.append_array(PackedFloat32Array([float(e[0]), float(e[1]), float(e[2]), float(e[3]),
			float(Gloam.STATES.find(str(e[4]))), 0.0, 0.0]))
	return out


func _w(id: int, x: float, z: float, r: float = 0.45) -> Dictionary:
	return {"id": id, "pos": Vector3(x, 0.0, z), "radius": r}


func test_a_walker_square_in_front_is_hit() -> void:
	# Facing +z (yaw 0): a walker 1.5 m ahead, in a club's reach.
	var hits := ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "wooden_club", "light", [_w(3, 0.0, 1.5)])
	check_eq(hits, [3], "in reach, dead ahead")


func test_behind_or_out_of_reach_is_left_to_the_server() -> void:
	check_eq(ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "wooden_club", "light", [_w(3, 0.0, -1.5)]), [], "behind you")
	check_eq(ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "wooden_club", "light", [_w(3, 0.0, 4.0)]), [], "out of reach")


## Everything the client is sure of, the server's own check hits too: a felt blow is never a
## smack on a walker that took nothing (only where the two see the walker in the same place).
func test_sure_hits_are_a_subset_of_the_servers() -> void:
	for weapon in Weapons.ORDER + Weapons.TOOLS + [Weapons.FISTS]:
		for kind in Weapons.ATTACKS:
			for i in 400:
				var a := float(i) * 0.37
				var d := 0.2 + fmod(float(i) * 0.137, 4.0)
				var w := _w(1, sin(a) * d, cos(a) * d)
				var sure := ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, weapon, kind, [w])
				if sure.is_empty():
					continue
				var server := Weapons.targets_hit(Vector3.ZERO, 0.0, weapon, kind, [{"id": "w1", "pos": w.pos, "radius": w.radius}])
				check(not server.is_empty(), "%s %s: the client is sure at %.2f m, %.2f rad but the server misses" % [weapon, kind, d, a])


## And it is not so cautious that an ordinary blow is left to the server: a walker in the
## middle of the swing, well inside reach, is felt at once for every melee weapon.
func test_ordinary_blows_are_felt_at_once() -> void:
	for weapon in Weapons.ORDER + Weapons.TOOLS + [Weapons.FISTS]:
		for kind in Weapons.ATTACKS:
			var d := Weapons.reach(weapon, kind) * 0.6
			check_eq(ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, weapon, kind, [_w(1, 0.0, d)]), [1], "%s %s" % [weapon, kind])


func test_a_spear_stops_at_the_first_and_a_maul_sweeps() -> void:
	var line := [_w(2, 0.0, 2.2), _w(1, 0.0, 1.2)]
	check_eq(ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "stone_spear", "light", line), [1], "the spear: nearest only")
	var row := [_w(1, -0.5, 1.3), _w(2, 0.0, 1.4), _w(3, 0.5, 1.3)]
	check_eq((ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "stone_maul", "light", row) as Array).size(), 3, "the maul: all three")


func test_a_bow_is_left_to_the_server() -> void:
	check_eq(ImpactPrediction.sure_hits(Vector3.ZERO, 0.0, "short_bow", "light", [_w(1, 0.0, 5.0)]), [], "the arrow is still in the air")


func test_the_server_confirms_without_a_second_smack() -> void:
	var p := ImpactPrediction.new()
	check(p.confirm(1.0).is_empty(), "nothing felt: the server's blow plays as before")
	p.feel([4], "light", 2.0)
	var was := p.confirm(2.15)
	check_eq(was.get("walkers", []), [4], "answers the blow felt")
	check(p.confirm(2.2).is_empty(), "only once")
	check_eq(p.confirmed, 1)


func test_an_unanswered_blow_is_forgotten() -> void:
	var p := ImpactPrediction.new()
	p.feel([4], "light", 2.0)
	check(p.confirm(2.0 + ImpactPrediction.CONFIRM_SECONDS + 0.1).is_empty(), "a late hit is a new one")
	check_eq(p.unanswered, 1)


func test_the_walker_jerks_once_not_twice() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[5, 0.0, 1.5, 0.0, "hunt"]]), 0.0)
	var stop := HitFeel.stop_seconds("light")
	v.pre_struck([5], 1.0, stop)
	check(v.held(5, 1.0), "held in your hit-stop the frame the blow lands")
	check_near(v.since_flinch(5, 1.0 + stop + 0.05), 0.05, 0.001, "then jerks")
	# The server's word a round trip later: the jerk already played, it doesn't start again.
	v.struck("light", [5], [], 1.12, 0.0, [5])
	check_near(v.since_flinch(5, 1.2), 1.2 - 1.0 - stop, 0.001, "the first jerk stands")
	# A heavy one still reels when the server says so.
	v.pre_struck([5], 3.0, stop)
	v.struck("heavy", [5], [], 3.1, 0.0, [5])
	check_eq(v.state(5), "stagger", "the reel comes with the server's word")
	# And a walker the client didn't feel still jerks when the server's blow lands.
	v.feed(_wire([[5, 0.0, 1.5, 0.0, "hunt"], [6, 1.0, 1.5, 0.0, "hunt"]]), 5.0)
	v.struck("light", [6], [], 6.0, 0.0, [5])
	check_near(v.since_flinch(6, 6.1), 0.1, 0.001, "not felt: jerks on the server's word")


func test_a_kill_still_goes_over() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[5, 0.0, 1.5, 0.0, "hunt"]]), 0.0)
	v.pre_struck([5], 1.0, 0.04)
	v.struck("light", [5], [5], 1.1, 0.0, [5])
	check_eq(v.state(5), "down", "the server's kill puts it down")
