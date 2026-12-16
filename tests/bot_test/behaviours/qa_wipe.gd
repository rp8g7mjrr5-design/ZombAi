extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (qa): the monthly wipe in the middle of a run (CLAUDE.md hard rules 1 and 6),
## run only by the bots run_bot_test.run_wipe sends with --expect-wipe (bot.gd). Inert without it.
##
## Before the wipe it borrows a bow and arrows (/archery), so its pack holds something the wipe
## must keep in the archive, and with --wipe-bench it also sets a workbench down (/bench), so the
## old island has a row in the store. It remembers its last pack and the island it was on.
##
## After the wipe (its second login) it must be on a new island: s2c_world names another seed on
## the newest island generator, it logs in at that island's landing for its name, its first
## s2c_inventory is empty, and it is told it washed up with nothing (WASHED_UP_TEXT). The store
## check after the server stops (wipe_check.py) proves the old pack is in the archive and the
## old island's rows are still in the store.

## Server.WASHED_UP_TEXT (a unit test keeps the two equal).
const WASHED_UP_TEXT := "A new island. You wash up with nothing."
## Metres the login place may be from the new island's landing for this name (the server moves
## a landing that is under water to the nearest dry ground, place_on_this_world).
const LANDING_EPS := 4.0
const ASK_AFTER := 2.0 ## seconds after the first login before it asks for the bow
const BENCH_TRIES := 4 ## /bench attempts (a slope or a tree in the way refuses one), BENCH_GAP apart
const BENCH_GAP := 4.0

var active := false
var _logins := 0
var _first_login_at := 0.0
var _old_world := {}
var _new_world := {}
var _pack := {} ## the last pack seen before the wipe (items with a count)
var _bow_asked := false
var _bench_wanted := false
var _bench_tries := 0
var _bench_next := 0.0
var _bench_ok := false
var _new_char := {}
var _new_pack_seen := false
var _washed_text := false


func setup(net: Node) -> void:
	if str(bot.args.get("expect-wipe", "")) == "":
		return
	active = true
	_bench_wanted = bot.args.has("wipe-bench")
	net.world_config.connect(_on_world)
	net.inventory_changed.connect(_on_inventory)
	net.system_message.connect(_on_system)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if not active:
		return
	_logins += 1
	if _logins == 1:
		_first_login_at = bot.elapsed
	elif _logins == 2:
		_new_char = character


func on_play(_delta: float) -> void:
	if not active or _logins != 1 or bot.elapsed - _first_login_at < ASK_AFTER:
		return
	if not _bow_asked:
		_bow_asked = true
		bot.send_command("/archery")
		_bench_next = bot.elapsed + BENCH_GAP
	elif _bench_wanted and not _bench_ok and _bench_tries < BENCH_TRIES and bot.elapsed >= _bench_next:
		_bench_tries += 1
		_bench_next = bot.elapsed + BENCH_GAP
		bot.send_command("/bench")


func _on_world(config: Dictionary) -> void:
	if _logins == 1 and _old_world.is_empty():
		_old_world = config.duplicate()
	elif _logins == 2 and _new_world.is_empty():
		_new_world = config.duplicate()
		var why := new_world_problem(_old_world, _new_world)
		stat("new_island", why == "")
		if why != "":
			fail(why)
		# bot.gd applied the new world before us (it connected first), so the landing is this island's.
		var at := Vector3(float(_new_char.get("x", 0.0)), float(_new_char.get("y", 0.0)), float(_new_char.get("z", 0.0)))
		var off := landing_off(bot.bot_name, at)
		stat("landing_off_m", snappedf(off, 0.01))
		if off > LANDING_EPS:
			fail("logged in %.1f m from the new island's landing for its name (at %s)" % [off, at])


func _on_inventory(items: Dictionary) -> void:
	if not active:
		return
	if _logins == 1 and not bot._wiped:
		_pack = held(items)
	elif _logins == 2 and not _new_pack_seen:
		_new_pack_seen = true
		var left := held(items)
		stat("pack_after", left)
		if not left.is_empty():
			fail("washed up on the new island still carrying %s" % left)


func _on_system(text: String) -> void:
	if not active:
		return
	if text == WASHED_UP_TEXT and _logins == 2:
		_washed_text = true
	elif text.begins_with("A workbench stands in front of you"):
		_bench_ok = true


func on_finish() -> void:
	if not active:
		return
	stat("pack_before", _pack)
	stat("bench", _bench_ok)
	stat("bench_tries", _bench_tries)
	stat("old_seed", int(_old_world.get("seed", -1)))
	stat("new_seed", int(_new_world.get("seed", -1)))
	stat("washed_text", _washed_text)
	if _logins < 2:
		fail("never came back after the wipe (%d login)" % _logins)
		return
	if _pack.is_empty():
		fail("its pack was empty before the wipe (no bow lent), so the archive proves nothing")
	if _bench_wanted and not _bench_ok:
		fail("could not set a workbench down on the old island in %d tries" % _bench_tries)
	if _new_world.is_empty():
		fail("the server never sent the new island (s2c_world) after the wipe")
	if not _new_pack_seen:
		fail("the server never sent its pack after the wipe")
	if not _washed_text:
		fail("never told it washed up on a new island with nothing")


## Items with a count above zero.
static func held(items: Dictionary) -> Dictionary:
	var out := {}
	for k in items:
		if int(items[k]) > 0:
			out[str(k)] = int(items[k])
	return out


## Why `new` is not the island a wipe rolls after `old` ("" if it is): another seed, the newest
## island generator, the same size.
static func new_world_problem(old: Dictionary, new: Dictionary) -> String:
	if old.is_empty():
		return "never saw the old island's config"
	if int(new.get("seed", -1)) == int(old.get("seed", -1)):
		return "the island after the wipe has the old seed %d" % int(old.seed)
	if int(new.get("gen_version", -1)) != WorldGen.LATEST:
		return "the island after the wipe is on generator %d, not the newest (%d)" % [int(new.get("gen_version", -1)), WorldGen.LATEST]
	if absf(float(new.get("size_m", 0.0)) - float(old.get("size_m", 0.0))) > 0.5:
		return "the island after the wipe is %d m across, the old one %d m" % [roundi(float(new.get("size_m", 0.0))), roundi(float(old.get("size_m", 0.0)))]
	return ""


## Metres (flat) from `at` to the landing WorldWipe.on_login gives `bot_name` on the world
## WorldGen holds now.
static func landing_off(bot_name: String, at: Vector3) -> float:
	var key := hash(bot_name.to_lower()) & 0x7FFFFFFF
	var p := Terrain.clamp_to_world(WorldGen.landing_for(key))
	return Vector2(p.x - at.x, p.z - at.z).length()
