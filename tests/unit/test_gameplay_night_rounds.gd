extends TestCase
## Night rounds (gameplay backlog, basics 2): a night comes in waves with a lull between them.
## The rounds are pure maths on the world clock (Gloam.night_round); in a lull nothing new
## rises in the open, a wave rises at once and faster, and each round allows a few more about
## you. The client hears a wave start from the same clock (NightRoundsCue, Sfx.rising).


## World seconds at day fraction `frac` (0 midnight, 0.25 sunrise) on a day well after epoch.
func _at(frac: float) -> float:
	return (9.0 + frac - WorldClock.START_FRACTION) * WorldClock.DAY_SECONDS


func _nightfall() -> float:
	return _at(WorldClock.NIGHT_START) + 0.5


func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func test_no_rounds_by_day() -> void:
	for f in [0.3, 0.5, 0.72, 0.25]:
		var r := Gloam.night_round(_at(f))
		check_eq(int(r.round), 0, "no round at %.2f of the day" % f)
		check(not bool(r.wave), "no wave by day")
	check_eq(Gloam.night_elapsed(_at(0.5)), -1.0, "noon is not night")


func test_a_night_runs_wave_lull_wave() -> void:
	var dusk := _nightfall()
	var r := Gloam.night_round(dusk)
	check_eq(int(r.round), 1, "nightfall is round 1")
	check(bool(r.wave), "and the dead come at once")
	check_near(float(r.left), Gloam.ROUND_WAVE - 0.5, 0.01, "a whole wave ahead")
	r = Gloam.night_round(dusk + Gloam.ROUND_WAVE)
	check(int(r.round) == 1 and not bool(r.wave), "then round 1's lull")
	check_near(float(r.left), Gloam.ROUND_LULL - 0.5, 0.01, "a whole lull ahead")
	r = Gloam.night_round(dusk + Gloam.ROUND_WAVE + Gloam.ROUND_LULL)
	check(int(r.round) == 2 and bool(r.wave), "then round 2's wave")
	r = Gloam.night_round(_at(0.0))
	check(int(r.round) == 3 and bool(r.wave), "midnight is in round 3's wave")
	check(float(r.left) > 60.0, "with over a minute of it left: %.0f s" % float(r.left))


func test_the_last_wave_ends_at_dawn() -> void:
	var dawn := _at(WorldClock.DAWN_START + 1.0) # the morning after _nightfall()
	var r := Gloam.night_round(dawn - 10.0)
	check(int(r.round) >= 4, "the end of the night is a late round: %d" % int(r.round))
	check(float(r.left) <= 10.01, "nothing is left past dawn: %.1f" % float(r.left))
	check_eq(int(Gloam.night_round(dawn + 1.0).round), 0, "dawn ends the rounds")
	var most := 0
	var waves := 0
	var was := false
	var t := _nightfall()
	while t < dawn:
		var x := Gloam.night_round(t)
		most = maxi(most, int(x.round))
		if bool(x.wave) and not was:
			waves += 1
		was = bool(x.wave)
		t += 5.0
	check_eq(waves, most, "one wave per round")
	check(most >= 4 and most <= 6, "a handful of rounds a night: %d" % most)


func test_each_round_allows_a_few_more() -> void:
	check_eq(Gloam.round_bonus(0), 0, "no bonus outside the rounds")
	check_eq(Gloam.round_bonus(1), 0, "round 1 is an ordinary night")
	check(Gloam.round_bonus(3) > Gloam.round_bonus(2), "it grows")
	check_eq(Gloam.round_bonus(20), Gloam.ROUND_CAP_MAX, "up to a cap")
	check(Gloam.describe_round(Gloam.night_round(_nightfall())).begins_with("night round 1: the dead are rising"), "the log line")
	check_eq(Gloam.describe_round(Gloam.night_round(_at(0.5))), "", "no log line by day")


func test_nothing_rises_in_the_lull() -> void:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	var g := Gloam.new_state()
	var lull := {"round": 2, "wave": false, "left": 90.0}
	var t := 0.0
	while t < 200.0:
		t += 1.0
		Gloam.rise_near_players(g, players, t, true, lull)
	check_eq(Gloam.count_near(g, field), 0, "a lull is quiet in the open")


func test_a_wave_comes_at_once_and_thicker() -> void:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	var g := Gloam.new_state()
	var t := 0.0
	var lull := {"round": 3, "wave": false, "left": 90.0}
	while t < 30.0:
		t += 1.0
		Gloam.rise_near_players(g, players, t, true, lull) # booked, but the lull holds them
	check_eq(Gloam.count_near(g, field), 0, "quiet before the wave")
	var wave := {"round": 4, "wave": true, "left": 150.0}
	var first := -1.0
	var start := t
	while t < start + 400.0:
		t += 0.5
		Gloam.rise_near_players(g, players, t, true, wave)
		if first < 0.0 and Gloam.count_near(g, field) > 0:
			first = t - start
	check(first >= 0.0 and first <= Gloam.WAVE_ARRIVE + 0.5, "the wave's first walker rises within seconds: %.1f s" % first)
	var plain := Gloam.cap_near(players[0], players, true)
	var n := Gloam.count_near(g, field)
	check(n > plain, "round 4 brings more than an ordinary night: %d > %d" % [n, plain])
	check(n <= plain + Gloam.round_bonus(4), "but no more than its cap: %d" % n)


func test_no_rounds_given_keeps_the_plain_night() -> void:
	var field := _field()
	var players := [{"id": 1, "pos": field}]
	var g := Gloam.new_state()
	var t := 0.0
	while t < 400.0:
		t += 1.0
		Gloam.rise_near_players(g, players, t, true)
	check(Gloam.count_near(g, field) > 0, "walkers still rise without rounds (tests, /gloam)")
	check(Gloam.count_near(g, field) <= Gloam.cap_near(players[0], players, true), "at the plain night's cap")
	check_eq(int(g.wave_round), 0, "no round noted")


func test_the_client_hears_a_wave_start() -> void:
	var cue := NightRoundsCue.new()
	var dusk := _nightfall()
	check(not cue.observe(dusk + 20.0), "logging in mid-wave plays nothing")
	check(not cue.observe(dusk + 30.0), "the same wave stays quiet")
	check(not cue.observe(dusk + Gloam.ROUND_WAVE + 5.0), "the lull has no cue")
	check(cue.observe(dusk + Gloam.ROUND_WAVE + Gloam.ROUND_LULL + 1.0), "the next wave is heard")
	cue.reset()
	check(not cue.observe(_at(0.6)), "after a reset the first look only notes the time")
	check(cue.observe(dusk), "nightfall's wave is heard")
	var throttled := NightRoundsCue.new()
	check(not throttled.step(0.016, _at(0.6)), "first look")
	check(not throttled.step(0.016, dusk), "looks only every CHECK_EVERY")
	check(throttled.step(NightRoundsCue.CHECK_EVERY, dusk), "then hears it")


func test_the_rising_sound_is_far_and_restrained() -> void:
	var wav := Sfx.rising()
	var n := wav.data.size() / 2
	check_near(float(n) / Sfx.RATE, Sfx.RISING_LENGTH, 0.01, "length")
	var peak := 0
	for i in n:
		var v := wav.data.decode_s16(i * 2)
		peak = maxi(peak, absi(v))
	check(peak > 2000, "audible: peak %d" % peak)
	check(peak < 32000, "never clips: peak %d" % peak)
