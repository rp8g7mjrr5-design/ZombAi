extends TestCase
## The rescue (Gloam.strike): poise only guards a walker's grab on whoever is hitting it. A
## haymaker from someone else, even bare-handed, breaks a grab winding up on a friend, staggers
## it and turns it on the rescuer. Your own bare-handed haymaker still doesn't break a grab on
## you, and a brute shrugs off a rescue too.

const ME := 1
const FRIEND := 2


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _reaching_for(g: Dictionary, prey: int, kind := "walker") -> Dictionary:
	var w := Gloam.rise(g, _here(), 0.0, -1, kind)
	w.state = "grab"
	w.prey = prey
	w.grab_at = 0.9
	return w


func test_a_bare_haymaker_pulls_it_off_a_friend() -> void:
	var fists := Weapons.damage(Weapons.FISTS, "heavy")
	check(fists < Gloam.poise("walker"), "bare hands are under a walker's poise (else this is no rescue)")
	var g := Gloam.new_state()
	var w := _reaching_for(g, FRIEND)
	var r := Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 0.3, fists, true)
	check(bool(r.broke_grab), "the grab is broken")
	check_eq(int(r.rescued), FRIEND, "it names who was saved")
	check_eq(str(w.state), "stagger", "it reels")
	check_eq(int(w.prey), ME, "and turns on the rescuer")
	check_eq(int(g.get("rescues", 0)), 1, "counted")


func test_your_own_bare_haymaker_still_doesnt_break_it() -> void:
	var g := Gloam.new_state()
	var w := _reaching_for(g, ME)
	var r := Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 0.3, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(not bool(r.broke_grab), "poise holds against the one it's grabbing")
	check_eq(int(r.rescued), -1, "no rescue")
	check_eq(str(w.state), "grab", "the grab still comes")


func test_a_light_blow_rescues_nobody() -> void:
	var g := Gloam.new_state()
	var w := _reaching_for(g, FRIEND)
	var r := Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 0.3, Weapons.damage(Weapons.FISTS, "light"), false)
	check(not bool(r.broke_grab) and int(r.rescued) == -1, "a jab doesn't pull it off")
	check_eq(str(w.state), "grab", "the grab still comes")


func test_a_brute_shrugs_off_a_rescue() -> void:
	var g := Gloam.new_state()
	var b := _reaching_for(g, FRIEND, "brute")
	var r := Gloam.strike(g, int(b.id), ME, _here() + Vector3(1.3, 0, 0), 0.3, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check(not bool(r.broke_grab) and int(r.rescued) == -1, "no rescue from a brute")
	check_eq(int(g.get("rescues", 0)), 0, "nothing counted")


func test_after_the_windup_closed_there_is_nothing_to_rescue() -> void:
	var g := Gloam.new_state()
	var w := _reaching_for(g, FRIEND)
	w.state = "recover"
	w.until = 2.0
	var r := Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 1.0, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check_eq(int(r.rescued), -1, "too late: no rescue")


func test_a_blow_of_ours_first_turns_it_on_us_so_the_haymaker_meets_poise() -> void:
	# CI flake on main (2026-12-15): "a fists haymaker landed on walker 26 reaching for someone
	# else, but it never reeled (still recover)". Any blow from us before the haymaker turns the
	# walker on us, so its grab is on us and bare hands meet its poise: the bot counts that as
	# `meddled` instead of failing.
	var g := Gloam.new_state()
	var w := _reaching_for(g, FRIEND)
	Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 0.2, Weapons.damage(Weapons.FISTS, "light"), false)
	check_eq(int(w.prey), ME, "a jab turns it on us")
	var r := Gloam.strike(g, int(w.id), ME, _here() + Vector3(1.3, 0, 0), 0.4, Weapons.damage(Weapons.FISTS, "heavy"), true)
	check_eq(int(r.rescued), -1, "no rescue: the grab is on us now")
	check_eq(str(w.state), "grab", "poise holds")


func test_the_rescue_rig_leaves_time_for_a_haymaker() -> void:
	var Rescue: GDScript = load("res://tests/bot_test/behaviours/gameplay_rescue.gd")
	var Srv: GDScript = load("res://server/server.gd")
	var needs: float = Rescue.needs_for(Weapons.hit_at(Weapons.FISTS, "heavy"))
	check(needs > Weapons.hit_at(Weapons.FISTS, "heavy"), "the bot waits for more windup than its own")
	check(float(Srv.RESCUE_RIG_WINDUP) > needs * 2.0, "the rig's windup leaves room for a swing and a retry (%.2f s vs %.2f s)" % [Srv.RESCUE_RIG_WINDUP, needs])
