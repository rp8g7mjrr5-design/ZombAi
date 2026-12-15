extends TestCase
## The "Washing ashore" cover holds over a new island's first draw and always plays its fade
## (builder note 2026-12-15 first-draw): the frame after a big build carries the whole build in
## its delta, and the island's first drawn frame is a long one, so fading by raw delta hid the
## cover in one step before the world had drawn, and the island popped in.


func _cover() -> ShoreCover:
	var c := ShoreCover.new()
	c.show_now()
	return c


func test_a_long_build_frame_does_not_skip_the_hold_or_the_fade() -> void:
	var c := _cover()
	c.done()
	c._process(6.0) # the frame whose delta is the whole build
	check(c.is_covering() and is_equal_approx(c._bg.modulate.a, 1.0), "full over the frame that carried the build")
	c._process(2.0) # the frame that drew the island for the first time
	check(c.is_covering() and is_equal_approx(c._bg.modulate.a, 1.0), "still full while the island draws its first frame")
	c._process(2.0) # a hitch right after: the fade steps, it doesn't jump
	check(c.is_covering(), "a long frame doesn't end the fade")
	check_near(c._bg.modulate.a, 1.0 - ShoreCover.MAX_STEP / ShoreCover.FADE, 0.001, "one capped step of the fade")
	c.free()


func test_the_fade_plays_over_its_time_at_a_steady_frame_rate() -> void:
	var c := _cover()
	c.done()
	var frames := 0
	var seen := []
	while c.is_covering() and frames < 1000:
		c._process(1.0 / 60.0)
		seen.append(c._bg.modulate.a)
		frames += 1
	check(not c.is_covering(), "gone in the end")
	var fade_frames := frames - ShoreCover.HOLD_FRAMES
	check(absi(fade_frames - int(ShoreCover.FADE * 60.0)) <= 1, "fades over FADE at 60 fps: %d frames" % fade_frames)
	for i in range(1, seen.size()):
		check(seen[i] <= seen[i - 1] + 0.0001, "never brightens back")
	c.free()


func test_shown_again_starts_full_and_held() -> void:
	var c := _cover()
	c.done()
	for i in 5:
		c._process(0.1)
	c.show_now() # a second island before the first fade ended
	check(c.is_covering() and is_equal_approx(c._bg.modulate.a, 1.0), "full again")
	c._process(5.0)
	check(is_equal_approx(c._bg.modulate.a, 1.0), "and not fading until done()")
	c.done()
	for i in ShoreCover.HOLD_FRAMES:
		c._process(3.0)
	check(is_equal_approx(c._bg.modulate.a, 1.0), "held over the new island's first draw too")
	c.free()
