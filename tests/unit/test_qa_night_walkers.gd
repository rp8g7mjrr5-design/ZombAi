extends TestCase
## The bot test's night phase (behaviour qa_night_walkers, run_bot_test.run_night): bots stand
## their watch where walkers may rise, go for the nearest one, face it the way swings aim, strike
## from inside bare-hand reach, and stay quiet on a normal run. The phase's clock constants
## must match WorldClock.

const NightBehaviour := preload("res://tests/bot_test/behaviours/qa_night_walkers.gd")


class FakeBot:
	extends Node
	var args := {}
	var failures: Array = []
	var bot_name := "botx_night1"
	var elapsed := 0.0
	var my_id := 7
	var my_pos := Vector3.ZERO
	var move := Vector2.ZERO
	var yaw := 0.0
	var rng := RandomNumberGenerator.new()
	var sent: Array = []

	func _fail(msg: String) -> void:
		failures.append(msg)

	func send_play(method: String, call_args: Array = []) -> bool:
		sent.append([method, call_args])
		return true


class FakeNet:
	extends Node
	signal gloam_changed(entries: PackedFloat32Array)
	signal gloam_struck(peer_id: int, kind: String, walker_ids: Array, downed: Array)
	signal vitals_changed(hp: int, max_hp: int, stamina: int, max_stamina: int)
	signal swing_begun(peer_id: int, weapon: String, kind: String, seconds: float)
	signal swing_landed(peer_id: int, kind: String, creature_ids: Array)
	signal attack_refused(kind: String, reason: String)
	signal system_message(text: String)
	signal block_changed(peer_id: int, raised: bool, blocked: float, reason: String)
	signal dodged(peer_id: int, yaw: float, seconds: float, reason: String)
	signal wear_changed(left: Dictionary, broke: String)
	signal world_time(world_seconds: float)
	signal craft_result(recipe_id: String, ok: bool, text: String)
	signal sack_changed(entries: PackedFloat32Array)
	signal place_result(item: String, ok: bool, reason: String, text: String)
	signal inventory_changed(items: Dictionary)


var _made: Array = []


func _behaviour(args: Dictionary) -> Array:
	var b = NightBehaviour.new()
	var bot := FakeBot.new()
	bot.args = args
	b.bot = bot
	b.name = "qa_night_walkers"
	var net := FakeNet.new()
	b.setup(net)
	_made.append_array([bot, net])
	return [b, bot, net]


func _free_fakes() -> void:
	for n in _made:
		n.free()
	_made.clear()


func _wire(walkers: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for w in walkers:
		out.append_array(PackedFloat32Array([w[0], w[1], w[2], 0.0, 2.0, 0.0, 0.0])) # state "hunt", a walker
	return out


func test_posts_are_where_walkers_may_rise() -> void:
	var seen := {}
	for i in 4:
		var name := "bot12345_night%d" % (i + 1)
		var p: Vector2 = NightBehaviour.post_for(name)
		check_eq(p, NightBehaviour.post_for(name), "a bot's post is stable across logins")
		var d := p.distance_to(Vector2(GameConfig.SPAWN_POINT.x, GameConfig.SPAWN_POINT.z))
		check(d > Gloam.SAFE_RADIUS + 5.0, "%s stands past Spawn Meadow's safe ring (%.1f m)" % [name, d])
		check(d + Gloam.RISE_MAX < GameConfig.VIEW_RANGE, "walkers rising near the post are in view")
		seen[str(p)] = true
	check_eq(seen.size(), 4, "four bots, four posts")


## main's red run 49393945215 (2026-12-14): bots named bot82775_night1..4 drew bearings of about
## 328 degrees, straight through Spawn Meadow's bench, and stood against it all night 3 m from
## spawn, where nothing may rise. Every bearing's post must be reachable on foot in a line.
func test_posts_are_reachable_in_a_straight_walk() -> void:
	var sp := Vector2(GameConfig.SPAWN_POINT.x, GameConfig.SPAWN_POINT.z)
	var bench := sp + Vector2(cos(deg_to_rad(326.0)), sin(deg_to_rad(326.0))) * NightBehaviour.POST_RADIUS
	check(not NightBehaviour.walk_reaches(sp, bench), "the walk toward the bench's bearing is held at the bench")
	for i in 4:
		var name := "bot82775_night%d" % (i + 1)
		var p: Vector2 = NightBehaviour.post_for(name)
		check(NightBehaviour.walk_reaches(sp, p), "%s walks straight out to its post %s" % [name, p])
		check(p.distance_to(sp) > Gloam.SAFE_RADIUS + 5.0, "%s's turned post is still past the safe ring" % name)
	var held := 0
	for n in 200:
		var name := "bot%d_night%d" % [10000 + n * 379, 1 + n % 4]
		if not NightBehaviour.walk_reaches(sp, NightBehaviour.post_for(name)):
			held += 1
	check_eq(held, 0, "no run's night bot is held on its way out")


func test_nearest_and_facing() -> void:
	var walkers := Gloam.from_wire(_wire([[1, 10.0, 0.0], [2, 3.0, 4.0], [3, 100.0, 0.0]]))
	var w: Dictionary = NightBehaviour.nearest(walkers, Vector2.ZERO, 45.0)
	check_eq(int(w.id), 2, "the nearest walker is the one we go for")
	check(NightBehaviour.nearest(walkers, Vector2(500, 500), 45.0).is_empty(), "nothing within range")
	var yaw: float = NightBehaviour.yaw_to(Vector2.ZERO, Vector2(3, 4))
	check(Weapons.in_swing(Vector3.ZERO, yaw, Vector3(3, 0, 4) * 0.25, Gloam.radius("walker"), Weapons.FISTS, "heavy"),
		"the bot's facing is the way a swing aims")
	check(NightBehaviour.STRIKE_RANGE <= Weapons.reach(Weapons.FISTS, "heavy") + Gloam.radius("walker"),
		"the bot only swings once the walker is in bare-hand reach")


func test_quiet_on_a_normal_run() -> void:
	var made := _behaviour({})
	var b = made[0]
	b.on_login(false, {})
	b.on_play(0.1)
	b.on_finish()
	check(made[1].failures.is_empty(), "no --night-walkers: nothing is asked of the bot")
	check(b.stats.is_empty(), "no --night-walkers: no stats")
	check(made[1].sent.is_empty(), "no --night-walkers: no swings")
	_free_fakes()


func test_a_night_with_no_walkers_fails() -> void:
	var made := _behaviour({"night-walkers": true})
	var b = made[0]
	b.on_login(false, {})
	b.on_finish()
	check_eq(made[1].failures.size(), 1, "a whole night with no walker near is a failure")
	_free_fakes()


func test_hunt_swing_and_down() -> void:
	var made := _behaviour({"night-walkers": true})
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	bot.my_pos = Vector3(55, 0, 0)
	b.on_login(false, {})
	bot.elapsed = 2.0
	net.gloam_changed.emit(_wire([[5, 65.0, 0.0]]))
	b.on_play(0.1)
	check(bot.move.length() > 0.9 and bot.move.x > 0.0, "walks at the walker")
	check(bot.sent.is_empty(), "no swing from 10 m")
	# In reach: the first walker of a login is let in to grab once, then the bot swings back.
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	b.on_play(0.1)
	check(bot.sent.is_empty(), "lets the first walker grab")
	net.vitals_changed.emit(100, 100, 10, 10)
	net.vitals_changed.emit(85, 100, 10, 10)
	b.on_play(0.1)
	check_eq(bot.sent.size(), 1, "grabbed: swings back")
	if bot.sent.size() == 1:
		check_eq(str(bot.sent[0][0]), "c2s_attack")
		check_eq(str(bot.sent[0][1][0]), "heavy")
	net.swing_landed.emit(bot.my_id, "heavy", [])
	net.gloam_struck.emit(bot.my_id, "heavy", [5], [5])
	b.on_finish()
	check_eq(int(b.stats.grabs), 1)
	check_eq(int(b.stats.downs), 1)
	check_eq(int(b.stats.hits), 1)
	check(bot.failures.is_empty(), "a clean fight: %s" % [bot.failures])
	# A walker we put down must leave the wire.
	bot.elapsed = 5.0
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	check_eq(bot.failures.size(), 1, "a downed walker still on the wire is a failure")
	_free_fakes()


## A knock-down in a swing's windup: the server drops the swing (no s2c_swing_hits), so the
## bot stops waiting for it and doesn't fail "a heavy swing never landed" (CI, PR 728).
func test_a_knock_down_mid_swing_is_not_a_lost_swing() -> void:
	var made := _behaviour({"night-walkers": true})
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	bot.my_pos = Vector3(55, 0, 0)
	b.on_login(false, {})
	bot.elapsed = 2.0
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	b.on_play(0.1)
	net.vitals_changed.emit(100, 100, 10, 10)
	net.vitals_changed.emit(85, 100, 10, 10)
	b.on_play(0.1)
	check_eq(bot.sent.size(), 1, "swings back")
	check(b._swinging, "waiting on the swing")
	net.system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	check(not b._swinging, "the fall ends the swing")
	bot.elapsed += 5.0
	b.on_play(0.1)
	check(not bot.failures.any(func(f): return str(f).contains("never landed")), "no lost swing: %s" % [bot.failures])
	_free_fakes()


func test_a_worn_club_cracks_first_breaks_and_the_bot_fights_on() -> void:
	# Combat 6, "wear in the night skirmish": seeded 2 blows from breaking.
	var made := _behaviour({"night-walkers": true, "armed": "wooden_club", "worn": "2"})
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	b.on_login(false, {})
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	net.wear_changed.emit({"wooden_club": 0.013}, "") # the login's: already cracked
	net.swing_begun.emit(bot.my_id, "wooden_club", "heavy", 0.9)
	net.gloam_struck.emit(bot.my_id, "heavy", [5], [])
	net.swing_begun.emit(bot.my_id, "wooden_club", "heavy", 0.9)
	net.gloam_struck.emit(bot.my_id, "heavy", [5], [5])
	net.wear_changed.emit({}, "wooden_club") # the last blow broke it
	net.swing_begun.emit(bot.my_id, Weapons.FISTS, "heavy", 0.6)
	b.on_finish()
	var w: Dictionary = b.stats.wear
	check(bool(w.told_cracked), "the login told it cracked")
	check_eq(int(w.broke), 1, "broke once")
	check_eq(int(w.swings_after_break.get(Weapons.FISTS, 0)), 1, "fought on bare-handed")
	check(bot.failures.is_empty(), "a clean break: %s" % [bot.failures])
	# Swinging the broken club, or a login that didn't warn, fails.
	net.swing_begun.emit(bot.my_id, "wooden_club", "heavy", 0.9)
	check(bot.failures.size() == 1 and str(bot.failures[0]).contains("after it broke"), "a broken club can't swing: %s" % [bot.failures])
	var made2 := _behaviour({"night-walkers": true, "armed": "wooden_club", "worn": "2"})
	made2[0].on_login(false, {})
	made2[2].wear_changed.emit({"wooden_club": 0.5}, "")
	check(made2[1].failures.size() == 1 and str(made2[1].failures[0]).contains("not cracked"), "no warning at login fails")
	# An unworn armed bot never listens for wear.
	var made3 := _behaviour({"night-walkers": true, "armed": "wooden_club"})
	made3[0].on_finish()
	check(not made3[0].stats.has("wear"), "no wear stat without --worn")
	_free_fakes()


## The first world second (from 0, a whole day) where Gloam.night_round is round `n`, its wave
## when `wave`, else its lull.
func _round_at(n: int, wave: bool) -> float:
	for t in int(WorldClock.DAY_SECONDS):
		var r := Gloam.night_round(float(t))
		if int(r.round) == n and bool(r.wave) == wave:
			return float(t)
	return NAN


func test_in_lull() -> void:
	var wave := _round_at(3, true)
	var lull := _round_at(3, false)
	check(not is_nan(wave) and not is_nan(lull), "round 3 has a wave and a lull")
	check(not NightBehaviour.in_lull(wave), "a wave is no lull")
	check(NightBehaviour.in_lull(lull), "after the wave, the lull")
	check(not NightBehaviour.in_lull(WorldClock.DAY_SECONDS * 0.5 - WorldClock.START_FRACTION * WorldClock.DAY_SECONDS), "midday is no lull")
	check(not NightBehaviour.in_lull(NAN), "no clock yet, no lull")
	check(NightBehaviour.repair_refusal_ok("bench"), "walking up, the bench can be just out of reach")
	for why in ["missing", "fine", "none", "unknown"]:
		check(not NightBehaviour.repair_refusal_ok(why), "a %s refusal is a bug in the night phase" % why)
	check(NightBehaviour.REPAIR_REACH < Crafting.BENCH_RANGE, "the bot stops inside the bench's reach")


## The worn bot with a cracked spear to mend (gameplay "repair in the night phase"), logged in
## at its post with the club and the spear both told cracked.
func _repair_bot() -> Array:
	var made := _behaviour({"night-walkers": true, "armed": "wooden_club", "worn": "2", "repair": "wooden_spear"})
	var bench := Crafting.workbench_xz()
	made[1].my_pos = Vector3(bench.x + 50.0, 0.0, bench.y)
	made[0].on_login(false, {})
	made[2].wear_changed.emit({"wooden_club": 0.013, "wooden_spear": 0.133}, "")
	# The night before the lull: a walker seen, the club swung (on_finish asks for both).
	made[2].gloam_changed.emit(_wire([[9, bench.x + 70.0, bench.y]]))
	made[2].swing_begun.emit(made[1].my_id, "wooden_club", "heavy", 0.9)
	return made


func test_the_spear_is_repaired_at_the_bench_in_the_lull() -> void:
	var made := _repair_bot()
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	var bench := Crafting.workbench_xz()
	# In the wave the bot holds its post: no walk home, no repair.
	net.world_time.emit(_round_at(3, true))
	b.on_play(0.1)
	check(bot.sent.filter(func(x): return x[0] == "c2s_craft").is_empty(), "no repair in the wave")
	check_eq(float(b.repair.lull_secs), 0.0, "no lull yet")
	# The lull: even with a walker in view it heads for the bench.
	net.world_time.emit(_round_at(3, false))
	net.gloam_changed.emit(_wire([[5, bench.x + 55.0, bench.y]]))
	bot.elapsed = 40.0
	b.on_play(0.1)
	check(bot.move.x < -0.9, "walks back toward the bench: %s" % bot.move)
	check(float(b.repair.lull_at) == 40.0, "the lull is noted")
	check(float(b.repair.lull_secs) > 0.0, "lull time counts")
	# At the bench: one ask, no second while it waits.
	bot.my_pos = Vector3(bench.x + 2.0, 0.0, bench.y)
	bot.elapsed = 49.0
	b.on_play(0.1)
	bot.elapsed = 52.0
	b.on_play(0.1)
	var asks := bot.sent.filter(func(x): return x[0] == "c2s_craft")
	check_eq(asks.size(), 1, "asks once and waits for the answer")
	if asks.size() == 1:
		check_eq(asks[0][1], ["repair_wooden_spear"], "asks to repair the spear")
	check_eq(float(b.repair.walk_secs), 9.0, "the walk back is timed")
	# The repair's s2c_wear (no spear left in it) then the yes.
	net.wear_changed.emit({}, "")
	net.craft_result.emit("repair_wooden_spear", true, Wear.repair_text("", {}, "wooden_spear"))
	bot.elapsed = 53.0
	b.on_play(0.1)
	check_eq(bot.sent.filter(func(x): return x[0] == "c2s_craft").size(), 1, "mended: no more asks")
	b.on_finish()
	var r: Dictionary = b.stats.repair
	check(bool(r.told_cracked), "the spear was told cracked at login")
	check_eq(float(r.repaired_at), 52.0, "repaired")
	check_eq(float(r.left_after), 1.0, "whole again")
	check(bot.failures.is_empty(), "a clean repair: %s" % [bot.failures])
	_free_fakes()


func test_repair_failures_and_the_sack() -> void:
	var bench := Crafting.workbench_xz()
	# A yes whose wear still shows the crack fails.
	var made := _repair_bot()
	made[2].world_time.emit(_round_at(3, false))
	made[1].my_pos = Vector3(bench.x + 1.0, 0.0, bench.y)
	made[0].on_play(0.1)
	made[2].wear_changed.emit({"wooden_spear": 0.133}, "")
	made[2].craft_result.emit("repair_wooden_spear", true, "Repaired.")
	made[0].on_finish()
	check(made[1].failures.size() == 1 and str(made[1].failures[0]).contains("wear says"), "still cracked fails: %s" % [made[1].failures])
	# Out of the bench's reach is a retry; short of wood is a bug.
	var made2 := _repair_bot()
	made2[2].world_time.emit(_round_at(3, false))
	made2[1].my_pos = Vector3(bench.x + 1.0, 0.0, bench.y)
	made2[0].on_play(0.1)
	made2[2].craft_result.emit("repair_wooden_spear", false, Wear.repair_text("bench", {}, "wooden_spear"))
	check(made2[1].failures.is_empty(), "the bench just out of reach is fine")
	made2[1].elapsed = 5.0
	made2[0].on_play(0.1)
	check_eq(int(made2[0].repair.asked), 2, "asks again after a refusal")
	made2[2].craft_result.emit("repair_wooden_spear", false, Wear.repair_text("missing", {}, "wooden_spear"))
	check(made2[1].failures.size() == 1 and str(made2[1].failures[0]).contains("refused"), "short of wood fails: %s" % [made2[1].failures])
	# Knocked down before the repair: the sack holds the spear; it stops trying.
	var made3 := _repair_bot()
	made3[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	made3[2].world_time.emit(_round_at(3, false))
	made3[1].my_pos = Vector3(bench.x + 1.0, 0.0, bench.y)
	made3[0].on_play(0.1)
	check(made3[1].sent.filter(func(x): return x[0] == "c2s_craft").is_empty(), "no repair once the sack has the spear")
	check(bool(made3[0].repair.lost), "lost to the sack")
	# A login that doesn't show the spear cracked fails.
	var made4 := _behaviour({"night-walkers": true, "armed": "wooden_club", "worn": "2", "repair": "wooden_spear"})
	made4[0].on_login(false, {})
	made4[2].wear_changed.emit({"wooden_club": 0.013}, "")
	check(made4[1].failures.size() == 1 and str(made4[1].failures[0]).contains("cracked wooden_spear"), "an uncracked spare fails: %s" % [made4[1].failures])
	# Without --worn, --repair is ignored.
	var made5 := _behaviour({"night-walkers": true, "repair": "wooden_spear"})
	made5[0].on_finish()
	check(not made5[0].stats.has("repair"), "no repair stat without --worn")
	_free_fakes()


## The fallen bot (basics 2, the walk back at night): it takes the grabs without fighting back,
## falls, fights on through the wave, and in the lull walks back to its sack and opens it.
func test_the_fallen_bot_walks_back_for_its_sack() -> void:
	var made := _behaviour({"night-walkers": true, "fall": true, "single-login": true})
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	bot.my_pos = Vector3(55, 0, 0)
	b.on_login(false, {"inventory": {"ash_wood": 8, "stone": 6}})
	net.world_time.emit(_round_at(3, true))
	bot.elapsed = 2.0
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	net.vitals_changed.emit(100, 100, 10, 10)
	for hp in [85, 70, 55]:
		net.vitals_changed.emit(hp, 100, 10, 10)
		bot.elapsed += 2.1
		b.on_play(0.1)
	check(bot.sent.is_empty(), "takes the grabs without a swing: %s" % [bot.sent])
	# Down: the sack lies where it fell; it comes to in Spawn Meadow.
	net.system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	net.sack_changed.emit(Sacks.to_wire({"pos": Vector3(55, 0, 0), "items": {"ash_wood": 4, "stone": 3}}))
	net.inventory_changed.emit({"ash_wood": 4, "stone": 3})
	bot.my_pos = Vector3(2, 0, 0)
	check_eq(int(b.sack.dropped), 1, "the fall is counted")
	# Still the wave: no walk back yet, and now it fights like the rest.
	bot.elapsed = 12.0
	net.gloam_changed.emit(_wire([[6, 3.2, 0.0]]))
	b.on_play(0.1)
	b.on_play(0.1)
	check(bot.sent.filter(func(x): return x[0] == "c2s_place").is_empty(), "no walk back in the wave")
	check(bot.sent.filter(func(x): return x[0] == "c2s_attack").size() > 0 or b._let_grab, "fights after its fall")
	b._swinging = false
	# The lull: it heads for the sack, even with a walker in view.
	net.world_time.emit(_round_at(3, false))
	bot.elapsed = 40.0
	b.on_play(0.5)
	check(bot.move.x > 0.9, "walks back toward the sack: %s" % bot.move)
	check(float(b.sack.lull_secs) > 0.0, "lull time with the sack out counts")
	bot.my_pos = Vector3(54.5, 0, 0)
	bot.elapsed = 50.0
	b.on_play(0.1)
	b.on_play(0.1)
	var opens := bot.sent.filter(func(x): return x[0] == "c2s_place")
	check_eq(opens.size(), 1, "opens it once and waits")
	if opens.size() == 1:
		check_eq(opens[0][1], ["search"], "a search, like a ruin crate")
	check_eq(float(b.sack.walk_secs), 10.0, "the walk back is timed")
	net.sack_changed.emit(PackedFloat32Array())
	net.place_result.emit("search", true, "", "You take back 4 ash wood and 3 stone.")
	net.inventory_changed.emit({"ash_wood": 8, "stone": 6})
	bot.elapsed = 51.0
	b.on_play(0.1)
	check_eq(int(b.sack.grew), 1, "the pack grew")
	bot.elapsed = 52.0
	b.on_play(0.1)
	check_eq(bot.sent.filter(func(x): return x[0] == "c2s_place").size(), 1, "fetched: no more opens")
	b.on_finish()
	var sk: Dictionary = b.stats.sack
	check_eq(int(sk.fetched), 1, "took it back")
	check_eq(float(sk.fetched_at), 50.0)
	check(bot.failures.is_empty(), "a clean walk back: %s" % [bot.failures])
	_free_fakes()


func test_sack_failures() -> void:
	# Knocked down with things that can drop, and no s2c_sack: a failure.
	var made := _behaviour({"night-walkers": true})
	made[0].on_login(false, {"inventory": {"ash_wood": 8}})
	made[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	made[1].elapsed = 7.0
	made[0].on_play(0.1)
	check(made[1].failures.size() == 1 and str(made[1].failures[0]).contains("no s2c_sack"), "no sack heard: %s" % [made[1].failures])
	# Nothing that can drop (a club only): no sack is right, and a bot that never fell reports none.
	var made2 := _behaviour({"night-walkers": true, "armed": "wooden_club"})
	made2[0].on_login(false, {"inventory": {"wooden_club": 1}})
	made2[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	made2[2].sack_changed.emit(PackedFloat32Array())
	made2[1].elapsed = 7.0
	made2[0].on_play(0.1)
	made2[0].on_finish()
	check(not made2[0].stats.has("sack"), "no sack story for a bot that dropped none")
	check(made2[1].failures.filter(func(f): return str(f).contains("sack")).is_empty(), "a club never drops: %s" % [made2[1].failures])
	# At the sack: nudged off is a retry, any other refusal fails.
	var made3 := _behaviour({"night-walkers": true})
	var bot3: FakeBot = made3[1]
	made3[0].on_login(false, {"inventory": {"ash_wood": 8}})
	made3[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	made3[2].sack_changed.emit(Sacks.to_wire({"pos": Vector3(55, 0, 0), "items": {"ash_wood": 4}}))
	made3[2].world_time.emit(_round_at(3, false))
	bot3.my_pos = Vector3(55, 0, 0.5)
	made3[0].on_play(0.1)
	check_eq(int(made3[0].sack.opened), 0, "lets the come-to settle first")
	bot3.elapsed = 3.0
	made3[0].on_play(0.1)
	check_eq(int(made3[0].sack.opened), 1, "then opens it")
	made3[2].place_result.emit("search", false, "moved", "You moved.")
	check(bot3.failures.is_empty(), "nudged off: try again")
	bot3.elapsed = 3.5
	made3[0].on_play(0.1)
	check_eq(int(made3[0].sack.opened), 1, "not too soon: the server drops a second ask")
	bot3.elapsed = 5.0
	made3[0].on_play(0.1)
	check_eq(int(made3[0].sack.opened), 2, "opens again")
	made3[2].place_result.emit("search", false, "busy", "No.")
	check(bot3.failures.size() == 1 and str(bot3.failures[0]).contains("refused"), "a refusal fails: %s" % [bot3.failures])
	# A take-back that doesn't grow the pack fails.
	var made4 := _behaviour({"night-walkers": true})
	var bot4: FakeBot = made4[1]
	made4[0].on_login(false, {"inventory": {"ash_wood": 8}})
	made4[2].system_message.emit(Vitals.KNOCKED_DOWN_TEXT)
	made4[2].sack_changed.emit(Sacks.to_wire({"pos": Vector3(55, 0, 0), "items": {"ash_wood": 4}}))
	made4[2].inventory_changed.emit({"ash_wood": 4})
	made4[2].world_time.emit(_round_at(3, false))
	bot4.my_pos = Vector3(55, 0, 0.5)
	bot4.elapsed = 3.0
	made4[0].on_play(0.1)
	made4[2].place_result.emit("search", true, "", "You take back 4 ash wood.")
	bot4.elapsed = 4.0
	made4[0].on_play(0.1)
	check(bot4.failures.size() == 1 and str(bot4.failures[0]).contains("didn't grow"), "the pack must grow: %s" % [bot4.failures])
	_free_fakes()


func test_seeded_carry() -> void:
	var Seed := load("res://tests/bot_test/seed_armed.gd")
	check_eq(Seed.carry_from(""), {}, "nothing to carry")
	check_eq(Seed.carry_from("ash_wood:8,stone:6"), {"ash_wood": 8, "stone": 6})
	for bad in ["ash_wood", "ash_wood:0", "ash_wood:x", "wooden_club:1", "nope:2"]:
		check(Seed.carry_from(bad).has("?"), "%s is refused" % bad)
	var inv: Dictionary = Sacks.merge(Seed.pack_for(Weapons.FISTS, ""), Seed.carry_from("ash_wood:8,stone:6"))
	check_eq(inv, {"ash_wood": 8, "stone": 6}, "bare-handed with wood and stone")
	check_eq(HandBar.weapon_for(HandBar.from_save("", inv), inv), Weapons.FISTS, "nothing in hand")
	check(not Sacks.pick(inv).is_empty(), "a fall drops some of it")


func test_seeded_spare() -> void:
	var Seed := load("res://tests/bot_test/seed_armed.gd")
	check_eq(Seed.spare_problem("wooden_club", "", 0), "", "no spare is fine")
	check_eq(Seed.spare_problem("wooden_club", "wooden_spear", 20), "", "a cracked spear behind a club")
	check(Seed.spare_problem("wooden_club", "wooden_spear", 40) != "", "not cracked: refused")
	check(Seed.spare_problem("wooden_club", "wooden_spear", 0) != "", "broken: refused (a broken one can't be repaired)")
	check(Seed.spare_problem("wooden_club", "wooden_club", 10) != "", "the spare is another thing")
	check(Seed.spare_problem("wooden_club", "stone_spear", 20) != "", "a stone spear would go in hand first")
	var inv: Dictionary = Seed.pack_for("wooden_club", "wooden_spear")
	check_eq(inv, {"wooden_club": 1, "wooden_spear": 1, "pine_wood": 2}, "club, spear and the wood to mend it")
	check(Wear.repair_missing(inv, "wooden_spear").is_empty(), "nothing short for the repair")
	check_eq(HandBar.weapon_for(HandBar.from_save("", inv), inv), "wooden_club", "the club is in hand")
	var w: Dictionary = Seed.wear_for("wooden_club", 2, "wooden_spear", 20)
	check(Wear.cracked(Wear.left(w, "wooden_spear")) and Wear.cracked(Wear.left(w, "wooden_club")), "both cracked")
	check_eq(Wear.repair_check(w, inv, "wooden_spear", Crafting.workbench_pos()), "", "repairable at Spawn Meadow's bench")
	check_eq(Wear.repair_check(w, inv, "wooden_spear", Crafting.workbench_pos() + Vector3(55, 0, 0)), "bench", "not from the post")


## One walker at (x, z) winding up a grab with `left` seconds to go (state "grab").
func _windup(id: int, x: float, z: float, left: float, sprinter := false) -> PackedFloat32Array:
	return PackedFloat32Array([id, x, z, 0.0, float(Gloam.STATES.find("grab")), left, 1.0 if sprinter else 0.0])


func test_defence_rotation_and_helpers() -> void:
	var starts := {}
	for i in 3:
		starts[NightBehaviour.first_defence("bot99_night%d" % (i + 1))] = true
	check_eq(starts.size(), 3, "the first three night bots open with parry, block and dodge between them")
	check_eq(NightBehaviour.DEFENCES[NightBehaviour.first_defence("bot99_night1")], "parry")
	var w := Gloam.from_wire(_windup(4, 1.2, 0.0, 0.6) + _wire([[5, 0.5, 0.0]]) + _windup(6, 9.0, 0.0, 0.6))
	check_eq(int(NightBehaviour.threat(w, Vector2.ZERO).id), 4, "the threat is the near walker with its arms up")
	check(NightBehaviour.threat(Gloam.from_wire(_windup(6, 9.0, 0.0, 0.6)), Vector2.ZERO).is_empty(),
		"a windup out of grab reach is someone else's")
	check(NightBehaviour.THREAT_RANGE >= Gloam.KINDS.sprinter.reach, "every kind's grab reach is a threat")
	check(is_equal_approx(NightBehaviour.raise_delay("parry", 0.6), 0.6 - NightBehaviour.PARRY_LEAD), "a parry waits")
	check_eq(NightBehaviour.raise_delay("block", 0.6), 0.0, "a block goes up at once")
	check(NightBehaviour.PARRY_LEAD < Guard.PARRY_WINDOW, "the parry's lead is inside the window")
	check_eq(NightBehaviour.outcome(true, true, true, true), "parried")
	check_eq(NightBehaviour.outcome(false, true, true, false), "blocked", "a block's share lost is still a block")
	check_eq(NightBehaviour.outcome(false, false, true, true), "through")
	check_eq(NightBehaviour.outcome(false, false, false, true), "dodged")
	check_eq(NightBehaviour.outcome(false, false, false, false), "elsewhere")


## A bot at (55, 0) past its let-in grab and due a defence.
func _defender(bot_name: String) -> Array:
	var made := _behaviour({"night-walkers": true})
	var b = made[0]
	var bot: FakeBot = made[1]
	bot.bot_name = bot_name
	b._defence_turn = NightBehaviour.first_defence(bot_name)
	bot.my_pos = Vector3(55, 0, 0)
	b.on_login(false, {})
	b._let_grab = false
	b._since_defence = NightBehaviour.SWINGS_PER_DEFENCE
	bot.elapsed = 2.0
	return made


func _sent(bot: FakeBot, method: String) -> Array:
	return bot.sent.filter(func(c): return str(c[0]) == method)


func test_a_parry_on_time() -> void:
	var made := _defender("botx_night1")
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	net.gloam_changed.emit(_wire([[5, 56.2, 0.0]]))
	b.on_play(0.1)
	check(bot.sent.is_empty(), "due a defence: holds the fist until the arms come up")
	net.gloam_changed.emit(_windup(5, 56.2, 0.0, 0.6))
	b.on_play(0.1)
	check(_sent(bot, "c2s_block").is_empty(), "a parry doesn't raise early")
	bot.elapsed += 0.5
	b.on_play(0.1)
	check_eq(_sent(bot, "c2s_block").size(), 1, "raised just before the grab closes")
	check(_sent(bot, "c2s_attack").is_empty(), "no swing while defending")
	net.block_changed.emit(bot.my_id, true, 0.0, "")
	net.block_changed.emit(bot.my_id, true, Gloam.grab_damage("walker"), "parry")
	var blocks := _sent(bot, "c2s_block")
	check(blocks.size() == 2 and blocks[1][1] == [false], "the guard comes down after the parry")
	bot.elapsed += 0.2
	b.on_play(0.1)
	check_eq(_sent(bot, "c2s_attack").size(), 1, "and the bot hits the reeling walker")
	b.on_finish()
	check_eq(int(b.stats.defence.parry.tries), 1)
	check_eq(int(b.stats.defence.parry.parried), 1)
	check(bot.failures.is_empty(), "a clean parry: %s" % [bot.failures])
	_free_fakes()


func test_a_block_and_a_dodge() -> void:
	var made := _defender("botx_night2")
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	net.vitals_changed.emit(100, 100, 10, 10)
	net.gloam_changed.emit(_windup(5, 56.2, 0.0, 0.6, true))
	b.on_play(0.1)
	check_eq(_sent(bot, "c2s_block").size(), 1, "a block goes up at once")
	net.vitals_changed.emit(98, 100, 6, 10) # a sprinter's swipe, mostly on the guard
	net.block_changed.emit(bot.my_id, true, 6.0, "")
	b.on_finish()
	check_eq(int(b.stats.defence.block.blocked), 1, "the share lost on the guard is a block, not a grab through")
	check_eq(int(b.stats.vs_sprinter.blocked), 1, "counted against the sprinter too")
	# Next turn is the dodge.
	b._since_defence = NightBehaviour.SWINGS_PER_DEFENCE
	bot.elapsed += 2.0
	net.gloam_changed.emit(_windup(5, 56.2, 0.0, 0.6))
	b.on_play(0.1)
	var dodges := _sent(bot, "c2s_dodge")
	check_eq(dodges.size(), 1, "dodges the next grab")
	net.dodged.emit(bot.my_id, 0.0, Dodge.DASH_SECONDS, "")
	bot.elapsed += 0.6 + NightBehaviour.DEFENCE_SETTLE + 0.01
	b.on_play(0.1)
	b.on_finish()
	check_eq(int(b.stats.defence.dodge.dodged), 1, "no health lost: the grab closed on air")
	check(bot.failures.is_empty(), "clean: %s" % [bot.failures])
	_free_fakes()


func test_a_parry_nobody_tried_fails() -> void:
	var made := _defender("botx_night3")
	var net: FakeNet = made[2]
	net.block_changed.emit(made[1].my_id, true, 15.0, "parry")
	check_eq(made[1].failures.size(), 1, "the server said parry with no guard of ours up")
	net.block_changed.emit(made[1].my_id, false, 0.0, "busy")
	check_eq(made[1].failures.size(), 1, "a busy raise is fine")
	net.block_changed.emit(made[1].my_id, false, 0.0, "unknown")
	check_eq(made[1].failures.size(), 2, "an unknown refusal is not")
	_free_fakes()


func test_a_late_parry_still_counts_as_a_parry() -> void:
	# On a busy server the parry's answer can land after the try settled; it is still ours.
	var made := _defender("botx_night4")
	var b = made[0]
	var bot: FakeBot = made[1]
	var net: FakeNet = made[2]
	net.gloam_changed.emit(_windup(5, 56.2, 0.0, 0.6))
	b.on_play(0.1)
	bot.elapsed += 0.5
	b.on_play(0.1)
	check_eq(_sent(bot, "c2s_block").size(), 1, "the guard went up for the parry")
	bot.elapsed += 0.1 + NightBehaviour.DEFENCE_SETTLE + 0.05
	b.on_play(0.1)
	check_eq(_sent(bot, "c2s_block").size(), 2, "no answer yet: the try settled and the guard came down")
	bot.elapsed += 0.3
	net.block_changed.emit(bot.my_id, true, Gloam.grab_damage("walker"), "parry")
	check(bot.failures.is_empty(), "a late parry is not a failure: %s" % [bot.failures])
	b.on_finish()
	check_eq(int(b.stats.defence.parry.parried), 1, "it counts as the parry it was")
	check_eq(int(b.stats.defence.parry.tries), 1, "still one try")
	check_eq(int(b.stats.get("late_parries", 0)), 1, "and is reported as late")
	# Long after, with no try, a parry is still wrong.
	bot.elapsed += NightBehaviour.LATE_ANSWER + 1.0
	net.block_changed.emit(bot.my_id, true, 15.0, "parry")
	check_eq(bot.failures.size(), 1, "a parry long after any try still fails")
	_free_fakes()


func test_phase_clock_matches_world_clock() -> void:
	var text := FileAccess.get_file_as_string("res://tests/bot_test/run_bot_test.py")
	check(text != "", "run_bot_test.py is readable")
	for pair in [["WORLD_EPOCH_UNIX", WorldClock.WORLD_EPOCH_UNIX], ["DAY_SECONDS", WorldClock.DAY_SECONDS],
			["START_FRACTION", WorldClock.START_FRACTION], ["NIGHT_START", WorldClock.NIGHT_START],
			["ROUND_WAVE", Gloam.ROUND_WAVE], ["ROUND_LULL", Gloam.ROUND_LULL]]:
		var re := RegEx.create_from_string("(?m)^%s = ([0-9.]+)" % pair[0])
		var m := re.search(text)
		check(m != null, "%s is set in run_bot_test.py" % pair[0])
		if m != null:
			check_eq(m.get_string(1).to_float(), float(pair[1]), pair[0])
