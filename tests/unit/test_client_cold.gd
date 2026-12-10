extends TestCase
## Client stream: soaked at night, a traveller standing about hugs themselves and shivers (AvatarClips._cold).

const ClientScript := preload("res://client/client.gd")


func test_only_wet_and_dark_together_chill() -> void:
	check_eq(ClientScript.cold_of(0.0, 1.0), 0.0, "dry at night: warm enough")
	check_eq(ClientScript.cold_of(1.0, 0.0), 0.0, "soaked by day: the sun warms")
	check_near(ClientScript.cold_of(1.0, 1.0), 1.0, 0.001, "soaked at night: chilled through")
	check(ClientScript.cold_of(0.5, 1.0) > 0.0 and ClientScript.cold_of(0.5, 1.0) < 1.0, "half wet, half cold")


func test_cold_hugs_the_arms_in_and_hunches() -> void:
	var warm := AvatarClips.idle(20.0)
	var cold := AvatarClips.idle(20.0, 0.0, 1.0)
	for s in ["Left", "Right"]:
		check((cold[s + "LowerArm"] as Vector3).x < (warm[s + "LowerArm"] as Vector3).x - 0.8, "%s forearm folded over the chest" % s)
		var sg := 1.0 if s == "Left" else -1.0
		check((cold[s + "UpperArm"] as Vector3).y * sg < -0.6, "%s upper arm turned in, so the forearm lies across the chest" % s)
	check((cold.Head as Vector3).x > (warm.Head as Vector3).x + 0.05, "head down")


func test_the_shiver_comes_and_goes() -> void:
	var biggest := 0.0
	var smallest := INF
	for i in 400:
		var t := 10.0 + i * 0.05
		var a: Vector3 = AvatarClips.idle(t, 0.0, 1.0).Chest
		var b: Vector3 = AvatarClips.idle(t + 0.016, 0.0, 1.0).Chest
		var d := absf(a.y - b.y)
		biggest = maxf(biggest, d)
		smallest = minf(smallest, d)
	check(biggest > 0.005, "a shiver you can see frame to frame (%.4f)" % biggest)
	check(smallest < 0.002, "and lulls between bursts (%.4f)" % smallest)
	check(biggest < 0.06, "a shiver, not a fit")


func test_winded_beats_cold() -> void:
	var both := AvatarClips.idle(20.0, 1.0, 1.0)
	var blown := AvatarClips.idle(20.0, 1.0, 0.0)
	check_eq(both.LeftLowerArm, blown.LeftLowerArm, "too blown to feel the cold")
