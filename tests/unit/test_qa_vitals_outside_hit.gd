extends TestCase
## gameplay_vitals forgives a real hit that lands while it waits out its own fight (a walker's
## 15-point grab): CI on PR 728 read "Health 55/100, in combat" on the HEAL step and failed.
## The check now waits out the new fight and wants health held at the lower mark (or raised to
## the regen cap if it fell under it). Health that rises, or doesn't hold, still fails.

const Behaviour := preload("res://tests/bot_test/behaviours/gameplay_vitals.gd")
const BotScript := preload("res://tests/bot_test/bot.gd")

const HURT := "You take 30 damage. Health 70/100, stamina 100/100, in combat."
const HIT := "Health 70/100, stamina 100/100, in combat."


func _pair() -> Array:
	var bot: Node = BotScript.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "gameplay_vitals"
	bot.phase = "playing_1"
	bot.elapsed = 20.0
	b._step = Behaviour.Step.HURT
	b._next_at = 0.0
	return [bot, b]


func _frame(bot: Node, b, dt: float = 0.1) -> String:
	bot.elapsed += dt
	b.on_play(dt)
	return bot._next_command()


func _run_until_sent(bot: Node, b, line: String) -> void:
	for i in 200:
		if _frame(bot, b) == line:
			return
	check(false, "%s never went out" % line)


## Up to the HEAL step's /vitals going out.
func _to_heal(bot: Node, b) -> void:
	_run_until_sent(bot, b, "/hurt 30")
	b._on_system(HURT)
	_run_until_sent(bot, b, "/vitals")
	b._on_system(HIT)
	check_eq(b._step, Behaviour.Step.HEAL)
	_run_until_sent(bot, b, "/vitals")


func test_a_grab_in_the_wait_waits_out_the_new_fight() -> void:
	var pb := _pair()
	var bot: Node = pb[0]
	var b = pb[1]
	_to_heal(bot, b)
	b._on_system("Health 55/100, stamina 100/100, in combat.")
	check_eq(Array(bot.failures), [], "a grab mid-wait is play, not a failure")
	check_eq(b._step, Behaviour.Step.HEAL, "still checking the heal")
	check_eq(b.rewaits, 1)
	_run_until_sent(bot, b, "/vitals")
	b._on_system("Health 55/100, stamina 100/100, out of combat.")
	check_eq(Array(bot.failures), [], "held at the lower mark")
	check_eq(b.heals, 1)
	check_eq(b._step, Behaviour.Step.DOWN)
	bot.free()


func test_a_grab_that_ended_shows_in_the_health_push() -> void:
	var pb := _pair()
	var bot: Node = pb[0]
	var b = pb[1]
	_to_heal(bot, b)
	b._on_vitals(55, 100, 100, 100) # grabbed early in the wait; that fight is over by the read
	b._on_system("Health 55/100, stamina 100/100, out of combat.")
	check_eq(Array(bot.failures), [])
	check_eq(b.heals, 1)
	bot.free()


func test_a_hit_under_the_cap_heals_back_to_the_cap() -> void:
	check_eq(Behaviour._want_after_fight(70), 70)
	check_eq(Behaviour._want_after_fight(55), 55)
	check_eq(Behaviour._want_after_fight(20), roundi(Vitals.MAX_HP * Vitals.HP_REGEN_CAP))
	check_eq(Behaviour._want_after_fight(100), 70, "never above /hurt 30's mark")
	check_eq(Behaviour._hp_of("Health 55/100, stamina 100/100, in combat."), 55)
	check_eq(Behaviour._hp_of("You take 30 damage."), -1)


func test_health_that_does_not_hold_still_fails() -> void:
	var pb := _pair()
	var bot: Node = pb[0]
	var b = pb[1]
	_to_heal(bot, b)
	b._on_system("Health 64/100, stamina 100/100, out of combat.") # lost health with no hit
	check(bot.failures.size() == 1, "an unexplained drop still fails")
	bot.free()


func test_health_rising_in_combat_still_fails() -> void:
	var pb := _pair()
	var bot: Node = pb[0]
	var b = pb[1]
	_to_heal(bot, b)
	b._on_system("Health 80/100, stamina 100/100, in combat.")
	check(bot.failures.size() >= 1, "regen above the mark while in combat fails")
	bot.free()


func test_hit_after_hit_lets_the_heal_step_go() -> void:
	var pb := _pair()
	var bot: Node = pb[0]
	var b = pb[1]
	_to_heal(bot, b)
	for i in Behaviour.MAX_REWAITS + 1:
		b._on_system("Health 55/100, stamina 100/100, in combat.")
		if b._step == Behaviour.Step.HEAL:
			_run_until_sent(bot, b, "/vitals")
	check_eq(Array(bot.failures), [])
	check(b.heal_skipped, "let go, not failed")
	check_eq(b._step, Behaviour.Step.DOWN)
	bot.free()
