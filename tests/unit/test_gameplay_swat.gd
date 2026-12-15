extends TestCase
## Swatted (Gloam.HOUND_SWAT): a blow of any weight on a hound darting in or winding up its bite
## turns it away: the bite is off, and it springs back out to its ring. A hound just circling
## isn't swatted; a walker's grab still needs a heavy over its poise.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _hound(g: Dictionary) -> Dictionary:
	var h := Gloam.rise(g, _here(), 0.0, 1, "hound")
	h.state = "hunt"
	h.prey = 1
	return h


func test_a_jab_turns_away_a_bite() -> void:
	var g := Gloam.new_state()
	var h := _hound(g)
	h.state = "grab"
	h.grab_at = 0.4
	var jab := Weapons.damage(Weapons.FISTS, "light")
	var r := Gloam.strike(g, int(h.id), 1, _here() + Vector3(0, 0, -1.4), 0.2, jab, false)
	check(bool(r.broke_grab), "the bite is off")
	check(bool(r.swatted), "it says so")
	check_eq(str(h.state), "recover", "it turns away")
	check(not bool(h.get("darting", false)), "no dart")
	check_eq(int(g.get("swats", 0)), 1, "counted")
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -1.4)}
	var t := 0.2
	var bites := 0
	while t < 0.2 + Gloam.HOUND_SWAT + 1.0:
		t += DT
		bites += (Gloam.step(g, [me], [], t, DT, true).grabs as Array).size()
	check_eq(bites, 0, "no bite came")
	check(Vector2(h.pos.x - me.pos.x, h.pos.z - me.pos.z).length() > Gloam.blow_start("hound"), "it went back out")


func test_a_jab_turns_away_a_dart() -> void:
	var g := Gloam.new_state()
	var h := _hound(g)
	h.darting = true
	Gloam.strike(g, int(h.id), 1, _here() + Vector3(0, 0, -2.0), 1.0, 4.0, false)
	check(not bool(h.darting), "the dart is off")
	check(float(h.dart_at) >= 1.0 + Gloam.HOUND_SWAT, "the next dart waits")


func test_a_circling_hound_is_not_swatted() -> void:
	var g := Gloam.new_state()
	var h := _hound(g)
	h.ringed = true
	Gloam.strike(g, int(h.id), 1, _here() + Vector3(0, 0, -5.0), 1.0, 4.0, false)
	check_eq(int(g.get("swats", 0)), 0, "nothing to swat")
	check_eq(str(h.state), "hunt", "it hunts on")


func test_a_walkers_grab_still_needs_a_heavy() -> void:
	var g := Gloam.new_state()
	var w := Gloam.rise(g, _here(), 0.0, 1, "walker")
	w.state = "grab"
	w.prey = 1
	w.grab_at = 0.9
	var r := Gloam.strike(g, int(w.id), 1, _here(), 0.3, 4.0, false)
	check(not bool(r.broke_grab), "a jab doesn't break a walker's grab")
	check(not bool(r.swatted), "only hounds are swatted")
	check_eq(str(w.state), "grab", "it still comes")


func _wire(id: int, state: String, left: float) -> PackedFloat32Array:
	return PackedFloat32Array([id, 0, 0, 0, Gloam.STATES.find(state), left, Gloam.KIND_ORDER.find("hound")])


func test_the_client_breaks_the_bite_off_on_the_frame() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(7, "grab", 0.3), 1.0)
	var events := v.struck("light", [7], [], 1.05)
	check_eq(str(events[0].event), "swatted", "a jab on a hound's bite reads as a swat")
	check_eq(v.state(7), "recover", "its bite is off at once")
	check_eq(v.swats, 1, "counted")
	check(v.since_stagger(7, 1.1) < 0.5, "it twists away (HoundBody's recoil)")
	v.feed(_wire(7, "grab", 0.1), 1.1)
	check_eq(v.state(7), "recover", "a late wire from before the jab doesn't raise the bite again")
	v.feed(_wire(7, "recover", 0.0), 1.3)
	check_eq(v.state(7), "recover", "the server agrees")


func test_a_fresh_bite_after_a_swat_shows_on_its_first_update() -> void:
	# The swat's hit-stop and a late reliable hits packet can put a new bite inside the hold:
	# its telegraph must still show on the update that brings it (a death you can see coming).
	var v := ZombaiView.new()
	v.feed(_wire(7, "grab", 0.3), 1.0)
	v.struck("light", [7], [], 1.05, 0.1)
	var before := v.windups
	var events := v.feed(_wire(7, "grab", Gloam.windup_seconds("hound") - 0.05), 1.35)
	check_eq(v.state(7), "grab", "a bite that started after the swat shows at once")
	check_eq(v.windups, before + 1, "counted as it arrives, not one update late")
	check(events.any(func(e): return str(e.event) == "windup"), "with its warning")
	check(v.windup(7, 1.35) > 0.0 and v.windup(7, 1.35) < 0.3, "timed from the new bite's start")


func test_a_late_bite_update_after_a_swat_still_holds() -> void:
	# The same moment, but the update is about the bite the swat broke off (sent before it).
	var v := ZombaiView.new()
	v.feed(_wire(7, "grab", 0.3), 1.0)
	v.struck("light", [7], [], 1.05, 0.1)
	v.feed(_wire(7, "grab", 0.2), 1.35)
	check_eq(v.state(7), "recover", "the broken bite doesn't flash back up")


func test_the_client_rocks_a_biting_hound_back_on_a_heavy() -> void:
	var v := ZombaiView.new()
	v.feed(_wire(7, "grab", 0.3), 1.0)
	var events := v.struck("heavy", [7], [], 1.05)
	check_eq(str(events[0].event), "struck", "a heavy is a plain hit")
	check_eq(v.state(7), "stagger", "a hound has no poise: it reels")


func test_the_client_leaves_a_walkers_grab_be() -> void:
	var v := ZombaiView.new()
	v.feed(PackedFloat32Array([8, 0, 0, 0, Gloam.STATES.find("grab"), 0.5, Gloam.KIND_ORDER.find("walker")]), 1.0)
	v.struck("light", [8], [], 1.05)
	check_eq(v.state(8), "grab", "a walker's grab still comes")
	check_eq(v.swats, 0, "no swat")


func test_dev_command_rigs_a_biting_hound() -> void:
	var srv: Node = load("res://server/server.gd").new()
	srv.test_now = 100.0
	srv.dev_commands = true
	var ch := CharacterData.normalize({"name": "p1"})
	var here := _here()
	ch.x = here.x
	ch.y = here.y
	ch.z = here.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	var line: String = srv.gloam_command(1, "swat")
	check(line.begins_with("A hound rises"), "the reply says so: %s" % line)
	var w := Gloam.get_by_id(srv.gloam, int(srv.sessions[1].gloam_summoned))
	check_eq(str(w.kind), "hound", "a hound")
	check_eq(str(w.state), "grab", "its bite winding up")
	check_eq(int(w.prey), 1, "on us")
	check(float(w.grab_at) > 100.0 + Gloam.windup_seconds("hound"), "slower than a real bite")
	srv.free()
