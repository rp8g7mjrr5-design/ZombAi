extends TestCase
## Others' landed blows are heard on their bodies (follow-up from #305): a friend's blow on a
## walker or a grazer plays the same per-weapon smack as yours (HitSound), from where they
## stand, with the weapon their last s2c_swing named.


func test_the_kit_remembers_their_weapon() -> void:
	var kit := HandKit.new()
	check_eq(kit.weapon_of(7), "", "nothing swung yet: bare hands")
	kit.swung(7, "stone_maul", 1.0, 0.8)
	check_eq(kit.weapon_of(7), "stone_maul", "the maul they swung")
	check_eq(HitSound.key(kit.weapon_of(7), Sfx.HIT_WALKER), "stone_maul/walker", "sounds like a maul on a walker")
	check_eq(HitSound.key(kit.weapon_of(9), Sfx.HIT_GRAZER), Weapons.FISTS + "/grazer", "a stranger's fist")


func test_a_friends_blow_plays_on_their_body() -> void:
	var Client := load("res://client/client.gd")
	var c: Node = Client.new()
	var body := Node3D.new()
	c.add_child(body)
	c.avatars[7] = {"node": body}
	c.hand_kit.swung(7, "wooden_club", 1.0, 0.8)
	c._play_hit_at(7, Sfx.HIT_WALKER)
	var p := body.get_node_or_null("HitSmack") as AudioStreamPlayer3D
	check(p != null, "a 3D smack on their body")
	if p != null:
		check(p.stream == c._hit_streams[HitSound.key("wooden_club", Sfx.HIT_WALKER)], "the club's smack")
		check(p.max_distance > 10.0, "heard across a camp")
	check_eq(int(c.hits_heard_from_others), 1, "counted")
	c._play_hit_at(99, Sfx.HIT_WALKER)
	check_eq(int(c.hits_heard_from_others), 1, "no one there: nothing")
	c.free()
