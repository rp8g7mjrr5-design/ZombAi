extends TestCase
## The parry shove (Gloam.PARRY_SHOVE): a parried grab rocks the walker back about PARRY_SHOVE
## metres from whoever parried it, over SHOVE_SECONDS, but not out of bare hands' reach. Without
## the parrier's position (old callers) it only reels; a brute is never shoved; and the shove can
## knock one standing behind it off balance.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _run(g: Dictionary, players: Array, from: float, seconds: float) -> void:
	var t := from
	while t < from + seconds:
		t += DT
		Gloam.step(g, players, [], t, DT, false)


func _grabbing(g: Dictionary, at: Vector3, kind := "walker") -> Dictionary:
	var w := Gloam.rise(g, at, 0.0, 1, kind)
	w.state = "grab"
	w.prey = 1
	w.yaw = PI
	return w


func test_a_parry_rocks_it_back_but_keeps_the_free_swing() -> void:
	var g := Gloam.new_state()
	var w := _grabbing(g, _here())
	var me := _here() + Vector3(0, 0, -Gloam.GRAB_START)
	check(Gloam.parried(g, int(w.id), 0.0, me), "parried")
	check_eq(str(w.state), "stagger", "it reels")
	var start: Vector3 = w.pos
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	var moved := Vector2(w.pos.x - start.x, w.pos.z - start.z)
	check(moved.length() > Gloam.PARRY_SHOVE * 0.7 and moved.length() < Gloam.PARRY_SHOVE * 1.3, "about %.1f m back: %.2f" % [Gloam.PARRY_SHOVE, moved.length()])
	check(moved.y > 0.0 and absf(moved.x) < 0.05, "straight away from the parrier")
	check_eq(str(w.state), "stagger", "still reeling: the free swing is still there")
	var gap := Vector2(w.pos.x - me.x, w.pos.z - me.z).length()
	check(gap <= Weapons.reach(Weapons.FISTS, "heavy") + Gloam.radius("walker"), "still in reach of a bare-handed haymaker: %.2f m" % gap)


func test_without_a_position_it_only_reels() -> void:
	var g := Gloam.new_state()
	var w := _grabbing(g, _here())
	Gloam.parried(g, int(w.id), 0.0)
	check(not w.has("shove"), "no parrier position: no shove")
	check_eq(str(w.state), "stagger", "but it still reels")


func test_a_brute_is_never_shoved() -> void:
	var g := Gloam.new_state()
	var b := _grabbing(g, _here(), "brute")
	Gloam.parried(g, int(b.id), 0.0, _here() + Vector3(0, 0, -1.4))
	check(not b.has("shove"), "a brute doesn't rock back")


func test_the_shove_knocks_the_one_pressed_behind() -> void:
	var g := Gloam.new_state()
	var w := _grabbing(g, _here())
	var behind := Gloam.rise(g, _here() + Vector3(0, 0, 2.0 * Gloam.radius("walker") + 0.2), 0.0, 1, "walker") # pressed up behind it
	behind.state = "hunt"
	behind.prey = 1
	behind.yaw = PI
	var me := _here() + Vector3(0, 0, -1.4)
	Gloam.parried(g, int(w.id), 0.0, me)
	_run(g, [{"id": 1, "pos": me}], 0.0, Gloam.SHOVE_SECONDS + 0.1)
	check_eq(str(behind.state), "stumble", "the one behind is knocked off balance")
	check_eq(int(g.get("knocks", 0)), 1, "one knock")


func test_each_shove_can_knock_again() -> void:
	var g := Gloam.new_state()
	var w := _grabbing(g, _here())
	w.knocked = [99]
	Gloam.parried(g, int(w.id), 0.0, _here() + Vector3(0, 0, -1.4))
	check(not w.has("knocked"), "a new shove starts a fresh list of who it knocked")
