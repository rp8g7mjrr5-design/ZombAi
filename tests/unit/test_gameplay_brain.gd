extends TestCase
## Only the brain (owner, 2026-12-15): "zombai only die if you attack the brain. it would be
## cool if zombies arms and legs could come off and they crawl." Where a blow lands comes from
## the reticle (Gloam.zone_of: the camera's pitch and shoulder); only the head takes health,
## blows to an arm or a leg take it off, and a Zombai that loses a leg drags itself on as a
## crawler. The hounds are dogs: any blow still counts on them.

const ServerScript := preload("res://server/server.gd")
const DT := GameConfig.TICK_DT


func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


## A walker of `kind` `dist` m straight ahead of a swinger at `here` facing +z, `across` m to
## the swinger's right, on the swinger's own ground, facing the swinger.
func _ahead(g: Dictionary, here: Vector3, dist: float, across: float = 0.0, kind: String = "walker") -> Dictionary:
	var w := Gloam.rise(g, here, 0.0, -1, kind)
	w.pos = Vector3(here.x - across, here.y, here.z + dist) # yaw 0 looks along +z; its right is -x
	w.yaw = PI # looking back at us
	w.state = "hunt"
	return w


## The camera pitch that puts the reticle `h` m above the feet of something `dist` m ahead.
func _pitch_for(h: float, dist: float) -> float:
	return atan2(h - Gloam.AIM_PIVOT, dist)


func test_the_aim_matches_the_camera() -> void:
	check_eq(Gloam.AIM_PIVOT, ActionCamera.PIVOT_HEIGHT, "the line runs through the camera's pivot")
	check_eq(Gloam.AIM_SHOULDER, ActionCamera.SHOULDER, "out over the shoulder")
	check_eq(Gloam.AIM_PITCH_MIN, ActionCamera.PITCH_MIN, "as far down as the camera looks")
	check_eq(Gloam.AIM_PITCH_MAX, ActionCamera.PITCH_MAX, "and as far up")
	check(Gloam.HEAD_FROM > Gloam.LEGS_TO, "the head over the legs")
	check(Gloam.HEAD_MULT > 1.0, "a blow to the head lands harder")
	check(not "hound" in Gloam.BRAIN_KINDS, "the hounds are dogs")


func test_where_the_reticle_points_is_where_it_lands() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := _ahead(g, here, 1.6)
	check_eq(Gloam.zone_of(w, here, 0.0, _pitch_for(1.65, 1.6), 0.0, 0.0), "head", "at its face: the head")
	check_eq(Gloam.zone_of(w, here, 0.0, _pitch_for(2.1, 1.6), 0.0, 0.0), "head", "a little over it still counts")
	check_eq(Gloam.zone_of(w, here, 0.0, _pitch_for(1.1, 1.6), 0.0, 0.0), "chest", "the middle of its chest")
	check_eq(Gloam.zone_of(w, here, 0.0, ActionCamera.PITCH_DEFAULT, 0.0, 0.0), "chest", "the camera at rest aims at the chest: aim up for the head")
	var legs := Gloam.zone_of(w, here, 0.0, _pitch_for(0.4, 1.6), 0.0, 0.0)
	check(legs.begins_with("leg"), "at its knees: a leg (%s)" % legs)
	# Off to one side. It faces us, so our left is its right.
	var right := _ahead(g, here, 1.6, 0.3)
	check_eq(Gloam.zone_of(right, here, 0.0, _pitch_for(1.1, 1.6), 0.0, 0.0), "arm_r", "the line passes on our left of it: its right arm")
	check_eq(Gloam.zone_of(right, here, 0.0, _pitch_for(0.4, 1.6), 0.0, 0.0), "leg_r", "and its right leg")
	var left := _ahead(g, here, 1.6, -0.3)
	check_eq(Gloam.zone_of(left, here, 0.0, _pitch_for(1.1, 1.6), 0.0, 0.0), "arm_l", "the other way: its left")
	# The reticle sits over the right shoulder: a walker under it is centred on the line.
	var under := _ahead(g, here, 1.6, Gloam.AIM_SHOULDER)
	check_eq(Gloam.zone_of(under, here, 0.0, _pitch_for(1.1, 1.6), 1.0, 0.0), "chest", "under the reticle over the right shoulder")
	check_eq(Gloam.zone_of(under, here, 0.0, _pitch_for(1.1, 1.6), -1.0, 0.0), "arm_r", "over the left shoulder the same walker is off to the side")
	# A brute stands taller: its head is higher.
	var brute := _ahead(g, here, 1.6, 0.0, "brute")
	check_eq(Gloam.zone_of(brute, here, 0.0, _pitch_for(1.5, 1.6), 0.0, 0.0), "chest", "a brute's chest at a walker's head height")
	check_eq(Gloam.zone_of(brute, here, 0.0, _pitch_for(1.85, 1.6), 0.0, 0.0), "head", "its head higher up")


func test_one_on_the_ground_is_hit_from_above() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var c := _ahead(g, here, 1.4, 0.0, "crawler")
	check_eq(Gloam.zone_of(c, here, 0.0, _pitch_for(0.2, 1.4), 0.0, 0.0), "head", "a crawler: aim down at it")
	check_eq(Gloam.zone_of(c, here, 0.0, _pitch_for(1.5, 1.4), 0.0, 0.0), "back", "aimed over it: across its back")
	var w := _ahead(g, here, 1.4)
	w.state = "trip"
	w.tripped_at = 0.0
	w.until = Gloam.TRIP_SECONDS
	check_eq(Gloam.zone_of(w, here, 0.0, _pitch_for(0.2, 1.4), 0.0, Gloam.TRIP_FALL + 0.2), "head", "one face down: the same")


func test_only_the_head_puts_it_down() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := _ahead(g, here, 1.6)
	var club := Weapons.damage("stone_maul", "heavy")
	var t := 1.0
	for z in ["chest", "chest", "chest", "chest", "chest", "chest", "chest", "chest"]:
		t += 3.0
		var r := Gloam.strike(g, int(w.id), 1, here, t, club, true, z)
		check(not bool(r.get("down", false)), "a blow to the chest never puts it down")
	check_near(float(w.hp), Gloam.max_hp("walker"), 0.001, "and takes no health")
	check(Gloam.get_by_id(g, int(w.id)).size() > 0, "it's still up")
	var spear := Weapons.damage("wooden_spear", "light")
	t += 3.0
	Gloam.strike(g, int(w.id), 1, here, t, spear, false, "head")
	check_near(float(w.hp), Gloam.max_hp("walker") - spear * Gloam.HEAD_MULT, 0.001, "the head takes HEAD_MULT as much")
	t += 3.0
	var r2 := Gloam.strike(g, int(w.id), 1, here, t, club, true, "head")
	check(bool(r2.down), "a maul to the head ends it")
	check_eq(str(r2.zone), "head", "and says where it landed")
	check_eq(int(g.get("head_blows", 0)), 2, "counted")


func test_a_body_blow_still_breaks_a_grab() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := _ahead(g, here, 1.4)
	w.state = "grab"
	w.grab_at = 1.0
	var r := Gloam.strike(g, int(w.id), 1, here, 0.3, Weapons.damage("wooden_club", "heavy"), true, "chest")
	check(bool(r.broke_grab), "a club haymaker to the chest still breaks its grab")
	check_eq(str(w.state), "stagger", "and rocks it back")


func test_arms_come_off() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := _ahead(g, here, 1.6)
	var hit := Weapons.damage("wooden_spear", "light") # 8: an arm (12) takes two
	var r := Gloam.strike(g, int(w.id), 1, here, 1.0, hit, false, "arm_l")
	check_eq(str(r.severed), "", "one jab: still on")
	r = Gloam.strike(g, int(w.id), 1, here, 3.0, hit, false, "arm_l")
	check_eq(str(r.severed), "arm_l", "two: the left arm comes off")
	check(Gloam.has_lost(w, "arm_l") and not Gloam.has_lost(w, "arm_r"), "only that one")
	check_near(Gloam.blow_damage(w), Gloam.grab_damage("walker") * (1.0 - Gloam.ARM_LOST_BLOW), 0.001, "its grab hurts less")
	r = Gloam.strike(g, int(w.id), 1, here, 5.0, hit, false, "arm_l")
	check_eq(str(r.severed), "", "a gone arm doesn't come off twice")
	Gloam.strike(g, int(w.id), 1, here, 7.0, hit, false, "arm_r")
	Gloam.strike(g, int(w.id), 1, here, 9.0, hit, false, "arm_r")
	check_eq(Gloam.arms_lost(w), 2, "both gone")
	check(Gloam.blow_damage(w) < Gloam.grab_damage("walker") * 0.5, "with both gone it only bites")
	check(Gloam.blow_damage(w) > 0.0, "but it still bites")
	check_near(float(w.hp), Gloam.max_hp("walker"), 0.001, "and it is still standing, whole of health")
	check_eq(int(g.severed), 2, "counted")


func test_its_grab_lands_lighter_without_arms() -> void:
	var here := _field()
	var g := Gloam.new_state()
	g.clumsy = false
	var w := Gloam.summon(g, 1, here, 0.0, 0.0)
	w.limbs = Gloam.LIMB_BITS.arm_l
	var me := [{"id": 1, "pos": here}]
	var grabs: Array = []
	var t := 0.0
	while t < 20.0 and grabs.is_empty():
		t += DT
		grabs.append_array(Gloam.step(g, me, [], t, DT, false).grabs)
	check_eq(grabs.size(), 1, "it still reaches you")
	check_near(float(grabs[0].damage), Gloam.grab_damage("walker") * (1.0 - Gloam.ARM_LOST_BLOW), 0.001, "one-armed")


func test_a_leg_off_and_it_crawls() -> void:
	for kind in ["walker", "sprinter", "brute"]:
		var here := _field()
		var g := Gloam.new_state()
		g.clumsy = false
		var w := Gloam.summon(g, 1, here, 0.0, 0.0, kind)
		w.state = "hunt"
		var hp := float(w.hp)
		var hit := Gloam.limb_hp(kind, "leg_r") + 0.5
		var r := Gloam.strike(g, int(w.id), 1, here, 0.0, hit, false, "leg_r")
		check_eq(str(r.severed), "leg_r", "%s: the leg comes off" % kind)
		check(bool(r.felled), "%s: it goes over" % kind)
		check_eq(str(w.state), "trip", "%s: face down" % kind)
		var me := [{"id": 1, "pos": here}]
		var t := 0.0
		while t < Gloam.TRIP_FALL + Gloam.TRIP_LIE + 0.5:
			t += DT
			Gloam.step(g, me, [], t, DT, false)
		check_eq(str(w.kind), "crawler", "%s: it drags itself on" % kind)
		check_near(float(w.hp), hp, 0.001, "%s: its health carries over" % kind)
		check(Gloam.has_lost(w, "leg_r"), "%s: the leg stays gone" % kind)
		check_eq(Gloam.of_the_night(w), false, "%s: bound to a test, it stays" % kind)
		w.bound = -1
		check_eq(Gloam.of_the_night(w), kind != "walker", "%s: a crawling sprinter or brute still crumbles at dawn" % kind)


func test_the_hounds_and_the_old_swing_are_whole_body() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var h := _ahead(g, here, 1.6, 0.0, "hound")
	Gloam.strike(g, int(h.id), 1, here, 1.0, 5.0, false, "chest")
	check_near(float(h.hp), Gloam.max_hp("hound") - 5.0, 0.001, "a hound takes any blow")
	var w := _ahead(g, here, 1.6)
	Gloam.strike(g, int(w.id), 1, here, 1.0, 5.0, false)
	check_near(float(w.hp), Gloam.max_hp("walker") - 5.0, 0.001, "a swing with no aim strikes the whole body, as before")


func test_the_wire_carries_the_limbs() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0, "sprinter")
	w.limbs = Gloam.LIMB_BITS.arm_r | Gloam.LIMB_BITS.leg_l
	var wire := Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0)
	check_eq(wire.size(), Gloam.WIRE_STRIDE, "still seven values a walker")
	var back: Dictionary = Gloam.from_wire(wire)[0]
	check_eq(str(back.kind), "sprinter", "the kind comes through")
	check_eq(int(back.limbs), w.limbs, "and the limbs it lost")
	check_eq(Gloam.limbs_in(int(back.limbs)), ["arm_r", "leg_l"], "by name")
	check_eq(Gloam.zone_label("arm_r"), "right arm")


func test_the_view_sees_a_limb_come_off() -> void:
	var here := _field()
	var g := Gloam.new_state()
	var w := Gloam.summon(g, 1, here, 0.0, 0.0)
	var v := ZombaiView.new()
	v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.0)
	check_eq(v.limbs(int(w.id)), 0, "whole at first")
	w.limbs = Gloam.LIMB_BITS.arm_l
	var events := v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.2)
	var severs := events.filter(func(e): return str(e.event) == "sever")
	check_eq(severs.size(), 1, "one limb came off")
	check_eq(str(severs[0].limb), "arm_l", "the left arm")
	events = v.feed(Gloam.to_wire_near(g, here, GameConfig.VIEW_RANGE, 0.0), 1.4)
	check(events.filter(func(e): return str(e.event) == "sever").is_empty(), "only once")
	v.struck("heavy", [int(w.id)], [int(w.id)], 1.5)
	check_eq(v.limbs(int(w.id)), Gloam.LIMB_BITS.arm_l, "the body it leaves keeps its stump")


func test_the_figure_loses_the_limb() -> void:
	var f := {"sk": AvatarSkeleton.build()}
	check_eq(ZombaiFigures.show_limbs(f, Gloam.LIMB_BITS.arm_l | Gloam.LIMB_BITS.leg_r), 2, "two limbs off")
	var sk: Skeleton3D = f.sk
	check(sk.get_bone_pose_scale(sk.find_bone("LeftLowerArm")).x < 0.01, "the left forearm is gone")
	check(sk.get_bone_pose_scale(sk.find_bone("RightLowerLeg")).x < 0.01, "the right shin is gone")
	check_near(sk.get_bone_pose_scale(sk.find_bone("LeftUpperArm")).x, 1.0, 0.001, "a stump stays")
	check_near(sk.get_bone_pose_scale(sk.find_bone("RightLowerArm")).x, 1.0, 0.001, "the other arm is whole")
	check_eq(ZombaiFigures.show_limbs(f, Gloam.LIMB_BITS.arm_l | Gloam.LIMB_BITS.leg_r), 0, "nothing more the next frame")
	sk.free()
	var piece := Carved.piece_mesh(Carved.zombai_style(1), "LeftLowerArm")
	check(piece.get_surface_count() == 1, "the piece that flies is a mesh")
	var aabb := piece.get_aabb()
	check(aabb.size.y > 0.3 and aabb.size.y < 0.7, "a forearm and its hand (%.2f m)" % aabb.size.y)
	check(aabb.position.y < -0.3 and aabb.end.y < 0.15, "hanging from the elbow at its origin")
	check_eq(Carved.below("LeftLowerLeg"), ["LeftLowerLeg", "LeftFoot"], "a shin takes its foot")


func test_the_server_lands_an_aimed_blow() -> void:
	var here := _field()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var w := _ahead(srv.gloam, here, 1.2)
	# At its chest, many times: it never goes down.
	for i in 6:
		srv.test_now += 2.0
		srv.vitals_of(1).stamina = float(srv.vitals_of(1).max_stamina) # fresh for each
		check(bool(srv.attack_request(1, "heavy", 0.0, _pitch_for(1.1, 1.2), 0.0).ok), "swing %d" % i)
		srv.test_now += 1.0
		srv._tick_swings(srv.test_now)
		w.pos = Vector3(here.x, here.y, here.z + 1.2) # held in place in front of us
		w.state = "hunt"
	check(not Gloam.get_by_id(srv.gloam, int(w.id)).is_empty(), "six bare-handed haymakers to the chest: still up")
	check_near(float(w.hp), Gloam.max_hp("walker"), 0.001, "not a scratch on its health")
	# At its head.
	var downs := int(srv.gloam.downs)
	for i in 6:
		if Gloam.get_by_id(srv.gloam, int(w.id)).is_empty():
			break
		srv.test_now += 2.0
		srv.vitals_of(1).stamina = float(srv.vitals_of(1).max_stamina)
		srv.attack_request(1, "heavy", 0.0, _pitch_for(1.65, 1.2), 0.0)
		srv.test_now += 1.0
		srv._tick_swings(srv.test_now)
		w.pos = Vector3(here.x, here.y, here.z + 1.2)
		w.state = "hunt"
	check(Gloam.get_by_id(srv.gloam, int(w.id)).is_empty(), "to the head it goes down")
	check_eq(int(srv.gloam.downs), downs + 1, "once")
	check_eq(int(srv.sessions[1].get("head_downs", 0)), 1, "a kill by the head, counted")
	srv.free()
