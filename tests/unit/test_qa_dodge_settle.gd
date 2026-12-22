extends TestCase
## The client_dodge bot behaviour judges a dodge's settled position only on a snapshot the
## server sent after its dash had ended. On main (CI run 48481385835) bot *_1's light dash
## (4.2 m) read "1.79 m off the server after a dodge settled": the share of the dash a
## snapshot from part way along still shows. A server that goes quiet (a synchronous autosave
## on a loaded runner) leaves that snapshot as the last one past SETTLE. These pin the guard.

const BotScript := preload("res://tests/bot_test/bot.gd")
const Behaviour := preload("res://tests/bot_test/behaviours/client_dodge.gd")
const ME := 7
const DT := 0.05


class FakeNet extends Node:
	var last_ack_seq := 0


## A bot standing at the origin that pressed a dodge straight along +z (yaw 0) and heard it
## answered, with snapshots up to tick 100 before the answer. [bot, behaviour, start].
func _answered_dodge() -> Array:
	var bot: Node = BotScript.new()
	bot.my_id = ME
	bot.net = FakeNet.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "client_dodge"
	b._pred = Prediction.new()
	var start := Vector3(0.0, Terrain.height(0.0, 0.0), 0.0)
	b.on_snapshot(100, [ME, start.x, start.y, start.z, 0.0])
	b._on_play_sent("c2s_dodge", [0.0])
	b._walk_sent(DT)
	b._on_dodged(ME, 0.0, Dodge.dash_of(b._pred.dash), "")
	return [bot, b, start]


func _play(bot: Node, b, seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		bot.elapsed += DT
		b._walk_sent(DT)
		t += DT


## Where the server has us `share` of the way along the dash that `b` predicted.
func _along(b, start: Vector3, share: float) -> Vector3:
	var d := Dodge.direction(float(b._pred.dash.yaw)) * Dodge.distance_of(b._pred.dash) * share
	var p := start + Vector3(d.x, 0.0, d.y)
	p.y = Terrain.height(p.x, p.z)
	return p


func _free(bot: Node) -> void:
	bot.net.free()
	bot.free()


func test_shown_by_tick_waits_out_the_dash() -> void:
	for kind in Dodge.KINDS:
		var dash: float = Dodge.KINDS[kind].dash
		var need: int = Behaviour.shown_by_tick(100, dash)
		check(float(need - 100) * GameConfig.TICK_DT >= dash + GameConfig.TICK_DT,
			"a %s dash (%.2f s) is shown by tick %d: a tick past its own" % [kind, dash, need])
		check(need - 100 <= ceili(dash / GameConfig.TICK_DT) + Behaviour.SHOWN_SLACK_TICKS,
			"and no later than its own ticks and the slack")


func test_a_stale_snapshot_mid_dash_is_not_judged() -> void:
	var r := _answered_dodge()
	var bot: Node = r[0]
	var b = r[1]
	var start: Vector3 = r[2]
	# The server shows us 57% along (the flake's 1.79 m of a 4.2 m dash still unseen)...
	var mid := _along(b, start, 0.57)
	b.on_snapshot(104, [ME, mid.x, mid.y, mid.z, 0.0])
	# ... then goes quiet well past SETTLE.
	_play(bot, b, Behaviour.SETTLE + 0.6)
	check_eq(bot.failures.size(), 0, "no verdict from a snapshot taken part way along: %s" % [bot.failures])
	check_eq(b.settled, 0, "not settled yet")
	check_eq(b.waited_for_snapshot, 1, "counted as a wait")
	# The server wakes: its next snapshot shows the dash's end.
	var end := _along(b, start, 1.0)
	b.on_snapshot(Behaviour.shown_by_tick(100, Dodge.dash_of(b._pred.dash)), [ME, end.x, end.y, end.z, 0.0])
	_play(bot, b, DT)
	check_eq(bot.failures.size(), 0, "the dash's end agrees: %s" % [bot.failures])
	check_eq(b.settled, 1, "settled on the fresh snapshot")
	_free(bot)


func test_a_fresh_snapshot_that_disagrees_still_fails() -> void:
	var r := _answered_dodge()
	var bot: Node = r[0]
	var b = r[1]
	var start: Vector3 = r[2]
	_play(bot, b, Behaviour.SETTLE + 0.2)
	# A snapshot from after the dash ended still has us part way along: the server stopped
	# the dash short (a pull back), which must still fail.
	var mid := _along(b, start, 0.57)
	b.on_snapshot(Behaviour.shown_by_tick(100, Dodge.dash_of(b._pred.dash)) + 3, [ME, mid.x, mid.y, mid.z, 0.0])
	_play(bot, b, DT)
	check_eq(b.settled, 1, "judged on the fresh snapshot")
	check(bot.failures.size() == 1 and "off the server" in bot.failures[0], "the pull back fails: %s" % [bot.failures])
	_free(bot)


func test_a_server_that_never_shows_the_end_fails() -> void:
	var r := _answered_dodge()
	var bot: Node = r[0]
	var b = r[1]
	_play(bot, b, Behaviour.ANSWER_TIMEOUT + 0.2)
	check_eq(b.settled, 0, "never judged on the old snapshot")
	check(bot.failures.size() == 1 and "no snapshot showed" in bot.failures[0], "a silent server fails: %s" % [bot.failures])
	_free(bot)


## On main (CI run 50314045370) the hut-building bot dodged straight back from a walker into
## its own wall three times: the dash rightly went nowhere, on the server too, and the
## first-frame check failed the run. A dodge a solid holds is counted, not failed.
func test_a_dodge_into_the_bench_is_walled_not_failed() -> void:
	var bench := Crafting.workbench_pos()
	var centre := Vector3(bench.x, Terrain.height(bench.x, bench.z), bench.z)
	# Pushed out of the spawn bench's box onto its nearest face, then dodging at its middle.
	var start := MoveSolids.settle(centre, centre.y)
	check(Vector2(start.x - centre.x, start.z - centre.z).length() > 0.3, "the start stands against the bench")
	var yaw := atan2(centre.x - start.x, centre.z - start.z)
	var bot: Node = BotScript.new()
	bot.my_id = ME
	bot.net = FakeNet.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "client_dodge"
	b._pred = Prediction.new()
	b.on_snapshot(100, [ME, start.x, start.y, start.z, 0.0])
	b._on_play_sent("c2s_dodge", [yaw])
	check_eq(b.predicted, 1, "the dash is predicted")
	b._walk_sent(DT)
	check(b._pred.position.distance_to(start) < 0.01, "the bench holds the dash: %s from %s" % [b._pred.position, start])
	check_eq(bot.failures.size(), 0, "a dodge into a bench is no failure: %s" % [bot.failures])
	check_eq(b.walled, 1, "it is counted as walled")
	_free(bot)


func test_a_dash_that_never_ran_still_fails() -> void:
	var bot: Node = BotScript.new()
	bot.my_id = ME
	bot.net = FakeNet.new()
	var b = Behaviour.new()
	b.bot = bot
	b.name = "client_dodge"
	b._pred = Prediction.new()
	var start := Vector3(0.0, Terrain.height(0.0, 0.0), 0.0)
	b.on_snapshot(100, [ME, start.x, start.y, start.z, 0.0])
	b._on_play_sent("c2s_dodge", [0.0])
	b._pred.cancel_dash() # the press predicted nothing that moves
	b._walk_sent(DT)
	check(bot.failures.size() == 1 and "didn't move" in bot.failures[0], "a dash that never ran fails: %s" % [bot.failures])
	check_eq(b.walled, 0, "and isn't counted as walled")
	check(not Behaviour.walled_on_press({}, start), "no dash is never walled")
	_free(bot)
