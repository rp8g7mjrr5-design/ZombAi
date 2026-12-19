extends TestCase
## gameplay_gloam's dodge check (CI 2026-12-18, run 50408997864, on a docs-only PR: "walker 9's
## grab landed through our dodge" right after s2c_dodge accepted it). The bot now dodges away
## from where the wire shows its walker, a dash a solid cut short counts as walled and is tried
## again, and a hurt while the walker stands past its reach isn't read as its grab. Driven with
## the cloth test's fake bot, no server.

const GloamBehaviour := preload("res://tests/bot_test/behaviours/gameplay_gloam.gd")
const Fakes := preload("res://tests/unit/test_bot_gloam_cloth_pickup.gd")

var _made: Array = []


## A behaviour in the DODGE step that has just sent its dodge from the fake bot's spot, its
## walker 9 1.5 m away on +x, with full health known.
func _dodging() -> Array:
	var b = GloamBehaviour.new()
	var bot = Fakes.FakeBot.new()
	b.bot = bot
	b.name = "gameplay_gloam"
	var net = Fakes.FakeNet.new()
	b.setup(net)
	_made.append_array([bot, net])
	b._walker = 9
	b._hp = 100
	b._step = GloamBehaviour.Step.DODGE
	b._seen_at = Vector2(bot.my_pos.x + 1.5, bot.my_pos.z)
	b._dodge_sent_at = 0.0
	b._dodge_pos = Vector2(bot.my_pos.x, bot.my_pos.z)
	return [b, bot]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


func test_dodge_goes_away_from_the_walker() -> void:
	var me := Vector2(0.0, 0.0)
	# Walker on +x: the dash heads -x, whatever way we faced at /gloam.
	var yaw := GloamBehaviour.dodge_yaw(me, Vector2(1.5, 0.0), 0.0)
	var dir := Dodge.direction(yaw)
	check(dir.dot(Vector2(-1.0, 0.0)) > 0.99, "away from a walker on +x heads -x, got %s" % dir)
	# Walker behind the /gloam facing (facing +z, walker on -z): forward, not back into it.
	var face := 0.0 # yaw 0 faces +z (atan2(x, z))
	dir = Dodge.direction(GloamBehaviour.dodge_yaw(me, Vector2(0.0, -1.5), face))
	check(dir.dot(Vector2(0.0, 1.0)) > 0.99, "a walker behind us: dash forward, got %s" % dir)
	# No wire yet, or on top of us: the facing's back, as before.
	check(is_equal_approx(GloamBehaviour.dodge_yaw(me, Vector2.INF, face), Dodge.heading(Vector2.ZERO, face)), "no wire: straight back")
	check(is_equal_approx(GloamBehaviour.dodge_yaw(me, Vector2(0.1, 0.0), face), Dodge.heading(Vector2.ZERO, face)), "on top of us: straight back")


func test_walled_and_reach_rules() -> void:
	var from := Vector2(3.0, 4.0)
	check(GloamBehaviour.dodge_walled(from, from + Vector2(0.3, 0.0)), "0.3 m moved is walled")
	check(not GloamBehaviour.dodge_walled(from, from + Vector2(1.7, 0.0)), "a full short dash (heavy, 1.8 m) is not")
	check(not GloamBehaviour.dodge_walled(Vector2.INF, from), "no start spot: not walled")
	check(GloamBehaviour.out_of_its_reach(Vector2.ZERO, Vector2(3.5, 0.0)), "3.5 m off is past a walker's reach")
	check(not GloamBehaviour.out_of_its_reach(Vector2.ZERO, Vector2(1.9, 0.0)), "1.9 m is inside it")


func test_walled_dodge_is_tried_again_not_failed() -> void:
	var made := _dodging()
	var b = made[0]
	var bot = made[1]
	bot.my_pos += Vector3(-0.2, 0.0, 0.0) # the dash barely moved us: something behind
	b._on_vitals(90, 100, 100, 100)
	check(bot.failures.is_empty(), "a walled dodge isn't a failure: %s" % [bot.failures])
	check(b.dodges_walled == 1 and b._step == GloamBehaviour.Step.DODGE and b._dodge_sent_at < 0.0, "re-armed for the next grab")
	# Walled every time: on to the block, and the end-of-run checks don't call it never dodged.
	for i in GloamBehaviour.DODGE_TRIES - 1:
		b._dodge_sent_at = bot.elapsed
		b._dodge_pos = Vector2(bot.my_pos.x, bot.my_pos.z)
		b._on_vitals(b._hp - 10, 100, 100, 100)
	check(b._step == GloamBehaviour.Step.BLOCK, "after %d walled dodges the block is tested" % GloamBehaviour.DODGE_TRIES)
	check(bot.sent.any(func(s): return s[0] == "c2s_block" and s[1] == [true]), "the guard goes up")
	check(bot.failures.is_empty(), "still no failure: %s" % [bot.failures])
	_free_fakes()


func test_hurt_with_the_walker_out_of_reach_is_not_its_grab() -> void:
	var made := _dodging()
	var b = made[0]
	var bot = made[1]
	bot.my_pos += Vector3(-2.4, 0.0, 0.0) # a full dash away: 3.9 m from the walker
	b._on_vitals(95, 100, 100, 100)
	check(bot.failures.is_empty(), "not our walker's grab: %s" % [bot.failures])
	check(b.other_hurts == 1 and b.grabs == 0 and b._step == GloamBehaviour.Step.DODGE, "counted aside, the dodge still stands")
	_free_fakes()


func test_full_dash_still_grabbed_fails() -> void:
	var made := _dodging()
	var b = made[0]
	var bot = made[1]
	b._seen_at = Vector2(bot.my_pos.x - 2.0, bot.my_pos.z) # it stood where we dashed to
	bot.my_pos += Vector3(-2.4, 0.0, 0.0)
	b._on_vitals(90, 100, 100, 100)
	check(bot.failures.size() == 1 and str(bot.failures[0]).contains("landed through our dodge"), "the rule's failure: %s" % [bot.failures])
	_free_fakes()


func test_guard_turns_to_a_walker_that_closes_from_the_side() -> void:
	# CI 2026-12-19 (run 50510833027): after a dodge away from the walker it closed from the
	# side, the guard faced the old /gloam line, and the grab went through for full damage.
	var made := _dodging()
	var b = made[0]
	var bot = made[1]
	b._face = 0.0 # facing +z at /gloam
	b._step = GloamBehaviour.Step.BLOCK
	b._block_from = 0.0
	b._seen_at = Vector2(bot.my_pos.x + 1.5, bot.my_pos.z - 1.2) # walker behind on +x: past the front arc
	check(not GloamBehaviour.guard_faces(0.0, bot.my_pos, b._seen_at), "a +z guard doesn't cover it")
	b.on_play(0.05)
	check(GloamBehaviour.guard_faces(bot.yaw, bot.my_pos, b._seen_at), "the guard turned to the walker (yaw %.2f)" % bot.yaw)
	# The parry try turns too: the walker now off on the other side.
	b._step = GloamBehaviour.Step.PARRY
	b._parry_from = 0.0
	b._seen_at = Vector2(bot.my_pos.x - 1.5, bot.my_pos.z + 1.2)
	check(not GloamBehaviour.guard_faces(bot.yaw, bot.my_pos, b._seen_at), "the old guard doesn't cover the new spot")
	b.on_play(0.05)
	check(GloamBehaviour.guard_faces(bot.yaw, bot.my_pos, b._seen_at), "the parry guard turned too (yaw %.2f)" % bot.yaw)
	check(not GloamBehaviour.guard_faces(0.0, bot.my_pos, Vector2.INF), "no wire: not known to cover")
	_free_fakes()
