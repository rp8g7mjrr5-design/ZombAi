extends TestCase
## Days survived at dawn (DawnTally, the client half of "Basics 2: days survived"): a quiet
## card when a dawn counts a night, never on login, never in a fight, gone after a knock-down.


func _tally() -> DawnTally:
	var t := DawnTally.new()
	t.setup(Theme.new())
	return t


func test_card_words() -> void:
	var c := DawnTally.card(1, 1, 0)
	check_eq(c.headline, "1 day survived", "one night, singular")
	check_eq(c.detail, "", "the very first night is not called a best")
	c = DawnTally.card(3, 7, 7)
	check_eq(c.headline, "3 days survived", "plural")
	check_eq(c.detail, "Best 7", "the best to beat")
	check(not c.new_best, "not a best")
	c = DawnTally.card(8, 8, 7)
	check_eq(c.detail, "Your best yet", "beat it")
	check(c.new_best, "a new best")
	c = DawnTally.card(5, 5, 5)
	check_eq(c.detail, "", "level with the best is not a new one, and nothing to beat")
	for d in [1, 2, 10]:
		check(not str(DawnTally.card(d, d + 1, d + 1).headline).contains("!"), "no shouting (art bible 9)")


func test_fades() -> void:
	check_eq(DawnTally.alpha_at(-1.0), 0.0, "before")
	check(DawnTally.alpha_at(DawnTally.FADE_IN * 0.5) > 0.4 and DawnTally.alpha_at(DawnTally.FADE_IN * 0.5) < 0.6, "fading in")
	check_eq(DawnTally.alpha_at(DawnTally.FADE_IN + 1.0), 1.0, "held")
	check(DawnTally.alpha_at(DawnTally.total_seconds() - 0.1) < 0.2, "fading out")
	check_eq(DawnTally.alpha_at(DawnTally.total_seconds()), 0.0, "gone")
	check(DawnTally.total_seconds() < 8.0, "a few seconds, not a banner")


func test_login_only_takes_note() -> void:
	var t := _tally()
	t.on_needs({"hunger": 90, "days": 4, "best_days": 6})
	check(not t.waiting(), "a login is not a dawn")
	check(not t.step(0.1, false), "nothing comes up")
	t.on_needs({"hunger": 89, "days": 4, "best_days": 6})
	check(not t.waiting(), "another need changing is not a dawn")
	t.on_needs({"thirst": 50})
	check_eq(t.days, 4, "a message without days changes nothing")
	t.free()


func test_dawn_shows_the_card_then_fades() -> void:
	var t := _tally()
	t.on_needs({"days": 6, "best_days": 6})
	t.on_needs({"days": 7, "best_days": 7})
	check(t.waiting(), "a dawn counted")
	check(t.step(0.016, false), "it comes up, with the sound")
	check_eq(t.headline_label.text, "7 days survived", "headline")
	check_eq(t.detail_label.text, "Your best yet", "and the new best")
	check(not t.step(DawnTally.FADE_IN + 0.5, false), "the sound plays once")
	check(t.modulate.a > 0.99, "fully shown")
	t.step(DawnTally.HOLD + DawnTally.FADE_OUT, false)
	check(not t.showing(), "gone after a few seconds")
	check_eq(t.modulate.a, 0.0, "invisible")
	t.free()


func test_never_in_a_fight() -> void:
	var t := _tally()
	t.on_needs({"days": 0, "best_days": 3})
	t.on_needs({"days": 1, "best_days": 3})
	for i in 30:
		check(not t.step(0.5, true), "no words in a fight")
	check(t.waiting(), "it waits for the fight to end")
	check(t.step(0.016, false), "then comes up")
	check_eq(t.detail_label.text, "Best 3", "the best to beat")
	t.step(1.0, false)
	t.step(0.016, true)
	t.step(DawnTally.QUICK_OUT + 0.01, true)
	check(not t.showing(), "a fight starting puts it away at once")
	t.free()


func test_a_long_fight_lets_it_go() -> void:
	var t := _tally()
	t.on_needs({"days": 2, "best_days": 2})
	t.on_needs({"days": 3, "best_days": 3})
	t.step(DawnTally.MAX_WAIT + 1.0, true)
	check(not t.waiting(), "dawn is long over")
	check(not t.step(0.1, false), "nothing late")
	t.free()


func test_a_knock_down_ends_the_card_and_logout_forgets() -> void:
	var t := _tally()
	t.on_needs({"days": 2, "best_days": 2})
	t.on_needs({"days": 3, "best_days": 3})
	t.on_needs({"days": 0, "best_days": 3})
	check(not t.waiting(), "the run ended before the card came up")
	t.on_needs({"days": 1, "best_days": 3})
	check(t.waiting(), "the next dawn counts again")
	t.hide_all()
	check(not t.waiting() and t.days == -1, "logged out")
	t.on_needs({"days": 1, "best_days": 3})
	check(not t.waiting(), "the next login only takes note")
	t.free()


func test_dawn_sound_is_short_and_quiet() -> void:
	var w := Sfx.dawn()
	var seconds := w.data.size() / 2.0 / Sfx.RATE
	check(seconds > 0.5 and seconds < 1.2, "under a second or so (%.2f s)" % seconds)
