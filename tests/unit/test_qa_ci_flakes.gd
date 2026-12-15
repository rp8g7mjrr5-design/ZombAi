extends TestCase
## The bot test's flaky checks made steady (qa, 2026-12-14): the sprinter's speed is read at its
## fastest stretch of the wire, not averaged over every moment something held it up.

const Sprinter := preload("res://tests/bot_test/behaviours/gameplay_sprinter.gd")


func test_peak_speed_is_a_full_stride() -> void:
	# A sprinter seen every 0.2 s: held still for a second (a stumble), then 5 m/s.
	var track: Array = []
	var t := 0.0
	var x := 0.0
	for i in 5:
		track.append([t, Vector2(x, 0.0)])
		t += 0.2
	var best := 0.0
	for i in 6:
		x += Gloam.SPRINTER_SPEED * 0.2
		track.append([t, Vector2(x, 0.0)])
		best = maxf(best, Sprinter.peak_over(track, Sprinter.PEAK_WINDOW))
		t += 0.2
	check_near(best, Gloam.SPRINTER_SPEED, 0.01, "its full stride once a window of it is on the wire")
	check(best > Gloam.NIGHT_SPEED, "faster than a walker even though the average over the hold isn't")


func test_peak_needs_a_whole_window() -> void:
	var track: Array = [[0.0, Vector2.ZERO], [0.2, Vector2(1.0, 0.0)]]
	check_eq(Sprinter.peak_over(track, Sprinter.PEAK_WINDOW), 0.0, "two sends 0.2 s apart are no reading")
	check_eq(Sprinter.peak_over([], Sprinter.PEAK_WINDOW), 0.0, "nothing seen, no reading")


## gameplay_gloam's fight (qa, 2026-12-15, main's run 49487764254): ten haymakers swung down the
## /gloam line missed a walker 1.5 m off it, because bare hands sweep only a 70 degree arc.
const GloamBot := preload("res://tests/bot_test/behaviours/gameplay_gloam.gd")


func test_haymakers_aim_at_the_walker_not_the_summon_line() -> void:
	var me := Vector2.ZERO
	var face := 0.0 # the /gloam line: straight ahead, +z
	var seen := Vector2(1.5 * sin(deg_to_rad(60.0)), 1.5 * cos(deg_to_rad(60.0))) # 1.5 m, 60 degrees off
	var at := Vector3(seen.x, 0.0, seen.y)
	var r := Gloam.radius("walker")
	check(not Weapons.in_swing(Vector3.ZERO, face, at, r, Weapons.FISTS, "heavy"), "down the old line the haymaker whiffs (the flake)")
	var yaw := GloamBot.haymaker_yaw(me, seen, face)
	check(Weapons.in_swing(Vector3.ZERO, yaw, at, r, Weapons.FISTS, "heavy"), "aimed at the wire's walker it lands")
	check(not GloamBot.past_reach(me, seen), "1.5 m is inside a haymaker's reach: no step in")
	check_eq(GloamBot.haymaker_yaw(me, Vector2(0.1, 0.1), face), face, "on top of us: keep the facing")


func test_a_walker_past_reach_is_walked_up_to() -> void:
	var far := Vector2(0.0, Weapons.reach(Weapons.FISTS, "heavy") + Gloam.radius("walker") + 0.5)
	check(GloamBot.past_reach(Vector2.ZERO, far), "past reach: step in before swinging")
	check(not Weapons.in_swing(Vector3.ZERO, 0.0, Vector3(far.x, 0.0, far.y), Gloam.radius("walker"), Weapons.FISTS, "heavy"), "a swing from here would whiff")
