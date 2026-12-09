extends TestCase
## Client stream: travellers standing about look at each other now and then (SocialLook).


func test_looks_come_and_go_out_of_step() -> void:
	var on := 0
	var flips := 0
	var was := SocialLook.looking(5, 0.0)
	for i in 900: # 90 s
		var l := SocialLook.looking(5, float(i) * 0.1)
		on += 1 if l else 0
		if l != was:
			flips += 1
		was = l
	check(on > 300 and on < 500, "looking a bit under half the time (%d of 900)" % on)
	check(flips >= 16 and flips <= 22, "a look every %.0f s or so (%d changes)" % [SocialLook.PERIOD, flips])
	var same := 0
	for i in 200:
		if SocialLook.looking(5, float(i) * 0.1) == SocialLook.looking(6, float(i) * 0.1):
			same += 1
	check(same < 180, "two travellers don't look in step (%d of 200 alike)" % same)


func test_the_look_at_someone() -> void:
	var left := SocialLook.at(Vector3.ZERO, 0.0, Vector3(2, 0, 2), 1.9)
	check(left.yaw > 0.7 and left.yaw < 0.9, "turns to someone ahead and to the left (%.2f)" % left.yaw)
	var uphill := SocialLook.at(Vector3.ZERO, 0.0, Vector3(0, 1, 3), 1.9)
	check(uphill.pitch < 0.0, "looks up at someone above (%.2f)" % uphill.pitch)
	check(SocialLook.at(Vector3.ZERO, 0.0, Vector3(0, 0, -3), 1.9).is_empty(), "never at someone behind")
	check(SocialLook.at(Vector3.ZERO, 0.0, Vector3(0.1, 0, 0.1), 1.9).is_empty(), "nor someone on top of you")
