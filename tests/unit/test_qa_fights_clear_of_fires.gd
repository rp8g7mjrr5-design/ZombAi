extends TestCase
## The bot test's scripted fights wait until the bot stands clear of every lit campfire
## (BotBehaviour.clear_of_fires). A walker never comes within Gloam.FIRE_KEEPAWAY of a lit
## fire, so one near the bot held a summoned sprinter at the ring's edge, hunting and never
## swiping: on main (CI run 48546234104) bot *_8's sprinter stood 8.4 m off through six
## haymakers, then stayed up and answered every later "/gloam ..." with its status (five
## "no answer" failures), and later caught the bot and knocked it home (a teleport the
## wildlife view check didn't know about).

const BotScript := preload("res://tests/bot_test/bot.gd")
const BehaviourBase := preload("res://tests/bot_test/bot_behaviour.gd")
const Sprinter := preload("res://tests/bot_test/behaviours/gameplay_sprinter.gd")


## Where a bound sprinter raised SUMMON_DISTANCE in front of a player at the origin ends up
## after 8 s, with one lit fire at `fire`: {dist, grabs}.
func _fight(fire: Vector3) -> Dictionary:
	var st := Gloam.new_state()
	var p := Vector3(0.0, Terrain.height(0.0, 0.0), 0.0)
	Gloam.summon(st, 1, p, 0.0, 0.0, "sprinter", Gloam.SUMMON_DISTANCE)
	var grabs := 0
	var t := 0.0
	while t < 8.0:
		grabs += (Gloam.step(st, [{"id": 1, "pos": p}], [fire], t, 0.05, false).grabs as Array).size()
		t += 0.05
	var ws: Array = st.walkers
	var dist := -1.0 if ws.is_empty() else Vector2(ws[0].pos.x, ws[0].pos.z).length()
	return {"dist": dist, "grabs": grabs}


func test_a_fire_near_us_holds_the_sprinter_off() -> void:
	# The mechanism behind the flake: a fire between us and it, beside us or behind us.
	for fire in [Vector3(0, 0, 3.5), Vector3(2, 0, 0), Vector3(0, 0, -3)]:
		var r := _fight(fire)
		check_eq(r.grabs, 0, "a fire at %s keeps the sprinter's swipe off us" % fire)
		check(r.dist > Gloam.blow_start("sprinter"), "held %.1f m off by a fire at %s" % [r.dist, fire])


func test_clear_of_fires_means_the_sprinter_reaches_us() -> void:
	# Any fire fire_clear() calls clear can't keep it off: the swipe lands.
	var d := Gloam.FIRE_KEEPAWAY + Gloam.SUMMON_DISTANCE + BehaviourBase.FIRE_MARGIN + 0.1
	check(BehaviourBase.fire_clear(d), "%.1f m off is clear" % d)
	for dir in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-0.6, 0, 0.8)]:
		var r := _fight(dir * d)
		check(int(r.grabs) > 0, "a fire %.1f m off toward %s doesn't stop the swipe" % [d, dir])


func test_fire_clear_rule() -> void:
	check(BehaviourBase.fire_clear(INF), "no fire is clear")
	check(not BehaviourBase.fire_clear(8.4), "the fire on main's run is not clear")
	check(not BehaviourBase.fire_clear(Gloam.FIRE_KEEPAWAY + Gloam.SUMMON_DISTANCE), "the walk in's edge is not clear")
	check(not BehaviourBase.fire_clear(20.0, Gloam.SUMMON_FAR), "a far summon needs more room")


func test_bot_reads_lit_fires_and_the_nearest() -> void:
	var bot: Node = BotScript.new()
	# [id, x, y, z, seconds_left]: fire 2 has burned out.
	bot.lit_fires = BotScript.lit_fires_from_wire(PackedFloat32Array([1, 10, 0, 0, 30, 2, 3, 0, 0, 0, 3, 0, 0, -20, 5]))
	check_eq(bot.lit_fires.size(), 2, "the burned-out fire isn't lit")
	bot.my_pos = Vector3(1, 0, 0)
	check_near(bot.nearest_fire_m(), 9.0, 0.001)
	bot.lit_fires = []
	check_eq(bot.nearest_fire_m(), INF, "no fire, no distance")
	bot.free()


func test_a_fight_waits_near_a_fire_and_goes_once_clear() -> void:
	var bot: Node = BotScript.new()
	var b = Sprinter.new()
	b.bot = bot
	b.name = "gameplay_sprinter"
	bot.behaviours = [b]
	bot.my_pos = Vector3.ZERO
	bot.lit_fires = [Vector3(4, 0, 0)]
	check(not b.clear_of_fires(), "a fire 4 m off: wait")
	bot.lit_fires = [Vector3(30, 0, 0)]
	check(b.clear_of_fires(), "a fire 30 m off: go")
	bot.free()


func test_a_failed_sprinter_fight_lays_it_to_rest() -> void:
	var bot: Node = BotScript.new()
	var b = Sprinter.new()
	b.bot = bot
	b.name = "gameplay_sprinter"
	bot.behaviours = [b]
	bot.elapsed = 100.0
	b._step = Sprinter.Step.STATUS
	b._walker = 4
	b._sent_at = 99.0
	b.swings = Sprinter.MAX_SWINGS
	b._on_system("Sprinter 4: 14/14 health, 8.4 m from you, hunt.")
	check_eq(int(b._step), int(Sprinter.Step.DONE), "the fight is over")
	check_eq(bot._commands.size(), 1, "one line queued")
	check_eq(str(bot._commands[0][0]), "/gloam rest", "and it lays the sprinter down")
	check(not bot.get_meta("wildlife_stalking", true), "the bot is free again")
	bot.free()


func test_any_knock_down_is_a_teleport_to_the_checks() -> void:
	var bot: Node = BotScript.new()
	bot.elapsed = 150.0
	bot._on_system(Vitals.KNOCKED_DOWN_TEXT)
	check_eq(float(bot.get_meta("knocked_down_at", -INF)), 150.0, "a knock-down from anything is noted")
	bot.elapsed = 160.0
	bot._on_system("Sprinter 4 crumbles.")
	check_eq(float(bot.get_meta("knocked_down_at", -INF)), 150.0, "other lines aren't")
	bot.free()
