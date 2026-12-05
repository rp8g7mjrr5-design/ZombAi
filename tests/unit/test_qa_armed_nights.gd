extends TestCase
## qa "armed nights" (2026-12-05): the bot test's night phase arms its first bot with a wooden
## club and checks the club puts walkers down in fewer blows than bare hands. These pin the
## numbers that check leans on, and the night bot's per-weapon count of swings, blows and downs.

const Behaviour := preload("res://tests/bot_test/behaviours/qa_night_walkers.gd")
const BotScript := preload("res://tests/bot_test/bot.gd")


func _blows(weapon: String) -> int:
	return ceili(Gloam.max_hp("walker") / float(Weapons.WEAPONS[weapon].heavy.damage))


func test_a_club_downs_a_walker_in_fewer_haymakers() -> void:
	check_eq(_blows("wooden_club"), 2)
	check_eq(_blows(Weapons.FISTS), 4)
	check(_blows("wooden_club") < _blows(Weapons.FISTS), "the weapon you made really matters")
	# The seeded club is what a returning player holds: an old save's bar puts it in hand.
	var inv := {"wooden_club": 1}
	check_eq(HandBar.weapon_for(HandBar.from_save("", inv), inv), "wooden_club")


func _rig(armed: String) -> Array:
	var bot: Node = BotScript.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "qa_night_walkers"
	b.active = true
	b.armed = armed
	bot.my_id = 7
	bot.elapsed = 10.0
	return [bot, b]


func test_blows_and_downs_go_to_the_weapon_that_swung() -> void:
	var r := _rig("wooden_club")
	var bot: Node = r[0]
	var b = r[1]
	b._on_swing(7, "wooden_club", "heavy", Weapons.swing_seconds("wooden_club", "heavy"))
	b._on_struck(7, "heavy", [3], [])
	b._on_swing(7, "wooden_club", "heavy", 1.51)
	b._on_struck(7, "heavy", [3, 4], [3])
	b._on_swing(9, "fists", "heavy", 0.92) # someone else's swing
	b._on_swing(7, "fists", "light", 0.44) # the pack went into a sack: bare hands now
	# Walker 3 was ours alone (2 club blows): a solo down. Walker 4 took a club blow, then a
	# friend's, then our fist: down, but not solo.
	b._on_struck(9, "heavy", [4], [])
	b._on_struck(7, "light", [4], [4])
	check_eq(b.weapons, {"wooden_club": {"swings": 2, "blows": 2, "downs": 1, "solo_downs": 1, "solo_blows": 2},
		"fists": {"swings": 1, "blows": 1, "downs": 1, "solo_downs": 0, "solo_blows": 0}})
	check(b._blows_on.is_empty(), "downed walkers are forgotten")
	check(bot.failures.is_empty(), "the first swing was the club: %s" % [bot.failures])
	check_eq([b.hits, b.downs], [4, 2], "every walker each blow struck")
	bot.free()


func test_an_armed_bot_that_swings_bare_hands_first_fails() -> void:
	var r := _rig("wooden_club")
	var b = r[1]
	b._on_swing(7, "fists", "heavy", 0.92)
	check_eq(r[0].failures.size(), 1)
	b._on_swing(7, "fists", "heavy", 0.92)
	check_eq(r[0].failures.size(), 1, "checked once a run")
	r[0].free()


func test_the_next_swing_waits_for_this_weapons_recovery() -> void:
	var r := _rig("wooden_club")
	var bot: Node = r[0]
	var b = r[1]
	# As _swing() leaves it once the press is sent (no server here to send it to).
	b._swinging = true
	b._swing_kind = "heavy"
	b._swing_sent_at = bot.elapsed
	var secs := Weapons.swing_seconds("wooden_club", "heavy")
	b._on_swing(7, "wooden_club", "heavy", secs)
	b._on_landed(7, "heavy", [])
	check_near(b._next_swing, 10.0 + secs + 0.1, 0.001, "a club haymaker is slower than a fist's")
	check(secs > Weapons.swing_seconds(Weapons.FISTS, "heavy"), "the club is the slower swing")
	bot.free()
