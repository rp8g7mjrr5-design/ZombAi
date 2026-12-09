extends TestCase
## The short bow (combat plan milestone 2, "Bring a bow"): made at the bench from ash and fibre,
## shot with the same clicks as a swing (light a snap shot, heavy a full draw that flies further
## and hits harder), each shot spending an arrow, hitting only the first thing down a narrow
## line, and the arrow lying where it ended for anyone to pick back up (GroundDrops) unless it
## splintered. No arrows: refused, nothing spent. Quieter than a blow.

const ServerScript := preload("res://server/server.gd")


func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x, z + 25):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _server(pos: Vector3, arrows: int) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = pos.x
	ch.y = pos.y
	ch.z = pos.z
	ch.inventory["short_bow"] = 1
	if arrows > 0:
		ch.inventory[Weapons.ARROW] = arrows
	ch.hands = "short_bow,,,|0"
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if str(m[1]) == method:
			out.append(m[2])
	return out


func _shoot(srv: Node, kind: String) -> Dictionary:
	var r: Dictionary = srv.attack_request(1, kind, 0.0)
	srv.test_now += Weapons.hit_at("short_bow", kind) + 0.01
	srv._tick_swings(srv.test_now)
	srv.test_now += Weapons.swing_seconds("short_bow", kind)
	srv._tick_swings(srv.test_now)
	return r


func test_the_numbers() -> void:
	check(Weapons.ranged("short_bow") and not Weapons.ranged("wooden_spear") and not Weapons.ranged(Weapons.FISTS), "only the bow shoots")
	check(Weapons.reach("short_bow", "light") > Weapons.reach("stone_spear", "heavy") * 4.0, "it reaches far past any spear")
	check(Weapons.reach("short_bow", "heavy") > Weapons.reach("short_bow", "light"), "a full draw flies further")
	check(Weapons.damage("short_bow", "heavy") > Weapons.damage("short_bow", "light") * 2.0, "and hits much harder")
	check(Weapons.hit_at("short_bow", "heavy") <= Weapons.MAX_WINDUP, "the draw is never a long lock")
	check(float(Weapons.data("short_bow").arc) < float(Weapons.data("stone_spear").arc), "a narrower line than a spear")
	check_eq(int(Weapons.data("short_bow").max_targets), 1, "the first thing in its way")
	check(not "short_bow" in Weapons.ORDER, "an old save's bar never picks it")
	check(HandBar.holdable("short_bow") and Wear.wears("short_bow"), "held on the bar, and it wears")
	check(not HandBar.holdable(Weapons.ARROW), "arrows are ammunition, not held")
	check(Weapons.refusal_text("arrows").contains("arrows"), "no arrows says what to make")
	check(Crafting.RECIPES.short_bow.bench and Crafting.RECIPES.short_bow.tool, "the bow at the bench, one only")
	check(not Crafting.RECIPES.arrow.bench and int(Crafting.RECIPES.arrow.makes) > 1, "a handful of arrows anywhere")
	check_eq(Crafting.WORDS.get("bow", ""), "short_bow", "/craft bow")
	check_eq(Crafting.plural("arrow"), "arrows")
	check_eq(Crafting.plural("torch"), "torches")
	check(Inventory.is_item("short_bow") and Inventory.is_item(Weapons.ARROW), "both are items")
	check("short_bow" in Inventory.ONE_ONLY and not Weapons.ARROW in Inventory.ONE_ONLY, "one bow, many arrows")
	check(PackGrid.SHAPES.has("short_bow") and PackGrid.SHAPES.has(Weapons.ARROW), "both fit the pack")


func test_no_arrows_no_shot() -> void:
	var srv := _server(_field(), 0)
	var stamina := float(srv.vitals_of(1).stamina)
	var r: Dictionary = srv.attack_request(1, "light", 0.0)
	check(not bool(r.ok), "refused")
	check_eq(str(r.reason), "arrows")
	check_eq(float(srv.vitals_of(1).stamina), stamina, "nothing spent")
	check(srv.sessions[1].get("swing", {}).is_empty(), "no swing")
	srv.free()


func test_a_shot_hits_the_first_in_line_far_off() -> void:
	var here := _field()
	var srv := _server(here, 3)
	srv.loot_rng.seed = 1
	var near := Gloam.rise(srv.gloam, here + Vector3(0, 0, 15), srv.test_now, 1)
	var far := Gloam.rise(srv.gloam, here + Vector3(0, 0, 19), srv.test_now, 1)
	var off := Gloam.rise(srv.gloam, here + Vector3(4, 0, 12), srv.test_now, 1)
	for w in [near, far, off]:
		w.state = "hunt" # they've seen you: no ambush (Gloam.AMBUSH)
	var r := _shoot(srv, "heavy")
	check(bool(r.ok), "loosed")
	check_eq(float(near.hp), Gloam.max_hp("walker") - Weapons.damage("short_bow", "heavy"), "the first in line takes it")
	check_eq(float(far.hp), Gloam.max_hp("walker"), "the one behind doesn't")
	check_eq(float(off.hp), Gloam.max_hp("walker"), "one off the line doesn't")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, Weapons.ARROW), 2, "one arrow spent")
	check_eq(int(srv.sessions[1].get("arrows_loosed", 0)), 1)
	var hits := _sent(srv, "s2c_gloam_hits")
	check(not hits.is_empty() and int(hits[0][2][0]) == int(near.id), "everyone hears which walker it struck")
	srv.free()


func test_out_of_range_misses_and_the_arrow_lands_at_the_end() -> void:
	var here := _field()
	var srv := _server(here, 5)
	var beyond := Gloam.rise(srv.gloam, here + Vector3(0, 0, Weapons.reach("short_bow", "light") + 3.0), srv.test_now, 1)
	_shoot(srv, "light")
	check_eq(float(beyond.hp), Gloam.max_hp("walker"), "past a snap shot's range")
	var at: Vector3 = srv.arrow_rest(here, 0.0, "light", [])
	check_near(Vector2(at.x - here.x, at.z - here.z).length(), Weapons.reach("short_bow", "light"), 0.01, "a miss lands at the end of its flight")
	check_near(at.y, Terrain.height(at.x, at.z), 0.001, "on the ground")
	srv.free()


func test_arrows_come_back_some_of_the_time() -> void:
	var here := _field()
	var srv := _server(here, 40)
	srv.loot_rng.seed = 7
	for i in 40:
		srv.vitals_of(1).stamina = Vitals.MAX_STAMINA
		_shoot(srv, "light")
	var lying := 0
	for d in GroundDrops.list(srv.drops):
		if str(d.item) == Weapons.ARROW:
			lying += int(d.n)
	check_eq(Inventory.count(srv.sessions[1].character.inventory, Weapons.ARROW), 0, "all 40 loosed")
	check(lying > 20 and lying < 40, "most misses can be picked back up, some splinter (%d of 40)" % lying)
	check(not _sent(srv, "s2c_drops").is_empty(), "everyone sees them lying there")
	srv.free()


func test_it_shows() -> void:
	check(ItemIcons.has_icon("short_bow") and ItemIcons.has_icon(Weapons.ARROW), "both have icons")
	check(HeldItems.has("short_bow"), "the bow is drawn in hand")
	check(HeldItems.triangles("short_bow") <= HeldItems.MAX_TRIS, "within the held budget")
	check(Sfx.HIT_SHAPES.has("short_bow"), "an arrow going in has its own sound")
	check_eq(HitSound.key("short_bow", Sfx.HIT_WALKER), "short_bow/walker")
	check(Sfx.twang(false).data.size() > 0 and Sfx.twang(true).data.size() > 0, "it twangs")
	# The draw: the string hand goes back by the cheek and flies open on the loose.
	var w := 0.9
	var drawn := AvatarClips.swing("shoot", w, w, 0.05, 0.4)
	var loosed := AvatarClips.swing("shoot", w + 0.05, w, 0.05, 0.4)
	check(float(drawn["LeftLowerArm"].x) < -2.0, "the string drawn back")
	check(float(loosed["LeftLowerArm"].x) > float(drawn["LeftLowerArm"].x) + 0.5, "and let go")
	check(float(drawn["RightUpperArm"].x) < -1.3, "the bow arm out at the target")
	# The arrow in the air: from the chest, along the facing, a shallow arc, stopping at its end.
	var start := Vector3(0, ArrowFlight.CHEST, 0)
	var mid := ArrowFlight.at(start, Vector3(0, 0, 1), 20.0, 10.0 / ArrowFlight.SPEED)
	check_near(mid.z, 10.0, 0.001, "halfway at half the time")
	check(mid.y > start.y - ArrowFlight.DROP, "it arcs")
	var end := ArrowFlight.at(start, Vector3(0, 0, 1), 20.0, 5.0)
	check_near(end.z, 20.0, 0.001, "it stops at its end")
	var f := ArrowFlight.new()
	f.launch(Vector3.ZERO, 0.0, 30.0)
	f.cut(12.0)
	check_near(f.distance, 12.0, 0.001, "a hit cuts it short")
	f.cut(40.0)
	check_near(f.distance, 12.0, 0.001, "never longer")
	f.free()


func test_the_client_draws_a_bow_as_a_shot() -> void:
	var Client := load("res://client/client.gd")
	var c: Node = Client.new()
	var world := Node3D.new()
	c.add_child(world)
	var body := Node3D.new()
	world.add_child(body)
	c.avatars[7] = {"node": body, "yaw": 0.0, "swing_token": 1}
	check_eq(c.swing_clip("light", 7, "short_bow"), "shoot")
	check_eq(c.swing_clip("heavy", 7, "short_bow"), "shoot")
	check_eq(c.swing_clip("light", 7, "wooden_club"), "light")
	c._loose(7, "short_bow", "heavy", 1)
	check_eq(int(c.arrows_loosed), 1, "an arrow flies")
	var f = c.arrows_in_flight.get(7)
	check(f is ArrowFlight and f.get_parent() == world, "in the world beside them")
	check_near(float(f.distance), Weapons.reach("short_bow", "heavy"), 0.001, "its full range")
	c._cut_arrow(7, Vector3(0, 0, 9))
	check_near(float(f.distance), 9.0 - 0.4, 0.05, "cut where it struck")
	c._loose(7, "short_bow", "heavy", 0)
	check_eq(int(c.arrows_loosed), 1, "a dodge cut that draw: nothing flies")
	c.free()
