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
