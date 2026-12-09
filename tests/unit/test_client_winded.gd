extends TestCase
## Client stream: a long run or a fight leaves a traveller out of breath, standing hunched with
## the chest heaving (AvatarAnimator.winded, AvatarClips.idle's winded), until it eases off.

const DT := 1.0 / 60.0


func _run(anim: AvatarAnimator, from: float, seconds: float, at: Callable) -> void:
	var t := from
	while t < from + seconds:
		anim.step(DT, {"pos": at.call(t), "yaw": 0.0, "height": 0.0})
		t += DT


func test_running_winds_you_and_standing_gets_it_back() -> void:
	var anim := AvatarAnimator.new()
	_run(anim, 0.0, 3.0, func(t): return Vector3(0, 0, 1.5 * t))
	check(anim.winded == 0.0, "a walk never winds you")
	_run(anim, 0.0, AvatarAnimator.WIND_UP * 0.5, func(t): return Vector3(0, 0, 6.0 * t))
	check(anim.winded > 0.4 and anim.winded < 0.6, "half a long run, half winded (%.2f)" % anim.winded)
	var stop := Vector3(0, 0, 6.0 * AvatarAnimator.WIND_UP * 0.5)
	_run(anim, 0.0, 1.0, func(_t): return stop)
	var after := anim.winded
	check(after > 0.3, "still breathing hard just after (%.2f)" % after)
	_run(anim, 0.0, AvatarAnimator.WIND_DOWN, func(_t): return stop)
	check(anim.winded == 0.0, "and gets it back standing")


func test_swings_wind_you() -> void:
	var anim := AvatarAnimator.new()
	for i in 5:
		anim.swing("light", 0.1, 0.1, 0.2)
	check_near(anim.winded, 5 * AvatarAnimator.WIND_SWING, 0.001, "every swing takes a little")


func test_the_winded_stance() -> void:
	var calm := AvatarClips.idle(3.0)
	var hard := AvatarClips.idle(3.0, 1.0)
	check((hard.Spine as Vector3).x > (calm.Spine as Vector3).x + 0.07, "hunched over")
	# the chest heaves faster than the calm breath: count the chest's swings in 10 s
	var flips := [0, 0]
	for j in 2:
		var w := float(j)
		var last := 0.0
		var dir := 0
		for i in 600:
			var x: float = (AvatarClips.idle(float(i) / 60.0, w).Chest as Vector3).x
			var d := signi(int(signf(x - last)))
			if d != 0 and d != dir:
				flips[j] += 1
				dir = d
			last = x
	check(flips[1] > flips[0] * 1.8, "the chest heaves fast (%d swings against %d)" % [flips[1], flips[0]])
	var a := AvatarClips.idle(5.0, 0.4)
	var b := AvatarClips.idle(5.0 + 1.0 / 60.0, 0.41)
	for bone in a:
		if a[bone] is Vector3:
			check(((a[bone] as Vector3) - (b[bone] as Vector3)).length() < 0.05, "%s never jumps as the breath changes" % bone)
