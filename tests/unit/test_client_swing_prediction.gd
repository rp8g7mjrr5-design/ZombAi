extends TestCase
## Your own swing on the press (SwingPrediction, client "the fight answers at once"): it is
## shown only when the server will surely allow it, with the weapon the server will swing,
## s2c_swing confirms it without playing it twice, and a refusal takes it back.

const SHOW_AT := 10.0


func test_weapon_is_the_servers() -> void:
	check_eq(SwingPrediction.weapon_for({}), Weapons.FISTS, "empty pack: bare hands")
	check_eq(SwingPrediction.weapon_for({"wooden_club": 1, "log": 4}), "wooden_club", "the one weapon you carry")
	check_eq(SwingPrediction.weapon_for({"wooden_club": 1, "stone_spear": 1}), "stone_spear", "stone before wood, like Server.weapon_of")
	check_eq(SwingPrediction.weapon_for({"stone_maul": 0, "wooden_spear": 2}), "wooden_spear", "a zero stack is not carried")


func test_only_sure_swings_are_shown() -> void:
	var cost := ceilf(Weapons.stamina_cost("stone_maul", "heavy"))
	var enough := int(cost) + SwingPrediction.STAMINA_MARGIN
	check(SwingPrediction.predictable(true, 100, enough, SHOW_AT, -INF, "stone_maul", "heavy"), "enough stamina: shown on the press")
	check(not SwingPrediction.predictable(true, 100, enough - 1, SHOW_AT, -INF, "stone_maul", "heavy"), "the last point: left to the server")
	check(not SwingPrediction.predictable(false, 100, 100, SHOW_AT, -INF, "stone_maul", "heavy"), "bars not known yet")
	check(not SwingPrediction.predictable(true, 0, 100, SHOW_AT, -INF, "stone_maul", "heavy"), "knocked down")
	check(not SwingPrediction.predictable(true, 100, 100, SHOW_AT, SHOW_AT + 0.2, "stone_maul", "heavy"), "winded")
	check(not SwingPrediction.predictable(true, 100, 100, SHOW_AT, -INF, "stone_maul", "kick"), "not an attack")
	check(SwingPrediction.predictable(true, 100, 100, SHOW_AT, SHOW_AT, Weapons.FISTS, "light"), "bare hands, just unwinded")


## Every swing the server would allow from the bars is also allowed by Vitals.check with the
## exact stamina the bar rounds from, so a shown swing is never refused for being tired.
func test_shown_swings_pass_the_servers_check() -> void:
	for w in Weapons.ORDER + [Weapons.FISTS]:
		for kind in Weapons.ATTACKS:
			for shown in range(0, 101):
				if not SwingPrediction.predictable(true, 100, shown, SHOW_AT, -INF, w, kind):
					continue
				var exact := float(shown) - 0.49 # the lowest value that rounds to `shown`
				var v := Vitals.full()
				v.stamina = exact
				var r := Vitals.spend_cost(v, kind, Weapons.stamina_cost(w, kind), SHOW_AT)
				check(bool(r.ok), "%s %s shown at %d stamina but the server says %s" % [w, kind, shown, r.reason])


func test_confirm_plays_once() -> void:
	var p := SwingPrediction.new()
	var secs := p.start("wooden_club", "light", SHOW_AT)
	check_near(secs, Weapons.swing_seconds("wooden_club", "light"), 0.0001, "the weapon's own pace")
	check(p.ends_at() > SHOW_AT + secs, "the next press waits for the server's swing to end too")
	check_eq(p.on_swing("wooden_club", "light", SHOW_AT + 0.1), "confirm", "s2c_swing confirms: nothing plays twice")
	check_eq(p.on_swing("wooden_club", "light", SHOW_AT + 0.9), "show", "a later swing nobody predicted is shown")
	check_eq([p.predicted, p.confirmed, p.taken_back], [1, 1, 0])


func test_wrong_guess_is_replaced() -> void:
	var p := SwingPrediction.new()
	p.start(Weapons.FISTS, "light", SHOW_AT)
	check_eq(p.on_swing("wooden_club", "light", SHOW_AT + 0.1), "show", "the pack changed under the press: the server's weapon is shown")
	check(p.pending.is_empty(), "and the guess is forgotten")


func test_refusal_takes_it_back() -> void:
	var p := SwingPrediction.new()
	check(not p.on_refused(SHOW_AT), "nothing shown: nothing to take back")
	p.start("stone_spear", "heavy", SHOW_AT)
	check(p.on_refused(SHOW_AT + 0.08), "refused: cut it short")
	check(p.pending.is_empty(), "nothing pending after")
	check_eq(p.ends_at(), 0.0, "the next press is free at once")
	check_eq(p.taken_back, 1)


func test_unanswered_is_forgotten() -> void:
	var p := SwingPrediction.new()
	p.start("wooden_spear", "light", SHOW_AT)
	check_eq(p.on_swing("wooden_spear", "light", SHOW_AT + SwingPrediction.ANSWER_SECONDS + 0.1), "show", "too late to be this press's answer")
	p.start("wooden_spear", "light", SHOW_AT)
	p.reset()
	check(not p.on_refused(SHOW_AT + 0.1), "reset at login forgets it")
