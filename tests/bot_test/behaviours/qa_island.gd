extends "res://tests/bot_test/bot_behaviour.gd"
## QA (basics 3, a generated map): the island players really join, played end to end.
##
## Only active when the bot is started with `--island` (run_bot_test.py's island phase boots
## a server with `--world=<seed>:<gen>:3000`, the way the official world runs since
## 2026-11-26, and a few bots with `--only-behaviour=gameplay_starting_beach,qa_island
## --island`). CI's main bot test plays Ashgrove; this is the first loop a new player has on
## the island: wash up, pick something off the beach, pull wood, make a wooden axe in your
## hands, log out and back in with it.
##
## Each bot, over both its logins, the way a player presses E (c2s_gather_start, no chat
## commands: the island server runs with --dev-commands=0 like the public one):
##   1. the first reward: walk to the nearest beach picking (BeachGen) and gather it; the
##      seconds from washing up to its s2c_gather_result are stat "first_reward_s";
##   2. wood: gather driftwood or a tier-1 ash (both give ash wood by hand) until the pack
##      holds a wooden axe's worth (Crafting.RECIPES.wooden_axe);
##   3. c2s_craft("wooden_axe") anywhere: craft_result ok and the axe in s2c_inventory;
##   4. on the next login (if the axe came before the mid-run logout) the save still has it.
## A node that refuses (emptied by another bot, busy, cooldown) is skipped or retried, and a
## node we can't reach in WALK_TIMEOUT is dropped, like a player picking another.
## bot.gd checks every position against the island's terrain and that the reconnect comes back
## where the bot left; it also records stat login_waits (connect to login answer, per login).

const RECIPE := "wooden_axe"
## After a login, before the first press: past gameplay_starting_beach's one out-of-reach ask
## (its ASK_AFTER, 3 s) and its answer, so our gather never makes its answer "busy".
const SETTLE := 4.5
const SEARCH_RADII := [40.0, 80.0, 140.0]
const STOP_AT := 1.3 ## metres from a node's centre (reach is ResourceNodes.GATHER_RANGE)
const WALK_TIMEOUT := 25.0
const ANSWER_TIMEOUT := 4.0 ## a start must be answered (begin or end) this soon
const END_SLACK := 3.0 ## past a gather's own seconds, the "done" must have come
const RETRY_SOON := 0.8 ## after "cooldown" or "busy"
const CRAFT_TIMEOUT := 4.0
const WOOD_KINDS := ["driftwood", "ash"] ## both give ash_wood by hand
const DRY_MARGIN := 0.05 ## metres above the water: Server.place_on_this_world keeps anyone at or above it
const HOME_RADIUS := 25.0

var active := false
var _goal := "" ## "first", "wood", "craft", "done"
var _login_at := -1.0
var _first_login_at := -1.0
var _target := -1
var _target_since := 0.0
var _pressed_at := -1.0 ## a start is out, unanswered
var _gather_until := -1.0 ## a begun gather must end by then
var _next_press := 0.0
var _skip := {} ## node id -> true: refused or unreachable, try another
var _pack := {}
var _craft_sent_at := -1.0
var _axe_before_logout := false
var _checked_world := false
var _repick := false ## the goal moved on: choose a node for the new one
var _home := Vector3.ZERO ## where this bot washed up

var gathers := 0
var refusals := {}
var first_reward_s := -1.0
var axe_made_s := -1.0
var axe_kept := false


func setup(net: Node) -> void:
	active = bot.args.has("island")
	if not active:
		return
	net.gather_begun.connect(_on_begun)
	net.gather_ended.connect(_on_ended)
	net.gather_result.connect(_on_result)
	net.inventory_changed.connect(func(items: Dictionary): _pack = items.duplicate())
	net.craft_result.connect(_on_craft)


func on_login(reconnect: bool, character: Dictionary) -> void:
	if not active:
		return
	_login_at = bot.elapsed
	if _first_login_at < 0.0:
		_first_login_at = bot.elapsed
	_pack = (character.get("inventory", {}) as Dictionary).duplicate()
	if reconnect and _axe_before_logout:
		axe_kept = int(_pack.get(RECIPE, 0)) >= 1
		if not axe_kept:
			fail("the wooden axe made before logging out is not in the pack after logging back in: %s" % _pack)
	if not reconnect:
		_goal = "first"
		_home = Vector3(float(character.x), float(character.y), float(character.z))
	_target = -1
	_pressed_at = -1.0
	_gather_until = -1.0
	_craft_sent_at = -1.0
	_repick = false
	_skip.clear()
	_next_press = bot.elapsed + SETTLE


func on_play(_delta: float) -> void:
	if not active or _login_at < 0.0 or _goal == "":
		return
	if not _checked_world and bot.elapsed - _login_at >= SETTLE:
		# s2c_world comes just after the login answer, so ask once it has had a moment.
		_checked_world = true
		if not WorldGen.is_island():
			fail("--island but the server's world is not an island (gen %d)" % WorldGen.gen_version())
			active = false
			return
	if _goal == "done":
		_stay_ashore()
		return
	if _goal == "wood" and _wood() >= _wood_needed():
		_goal = "craft"
	if _goal == "craft":
		bot.move = Vector2.ZERO
		if _craft_sent_at < 0.0 and bot.elapsed >= _next_press:
			_craft_sent_at = bot.elapsed
			bot.send_play("c2s_craft", [RECIPE])
		elif _craft_sent_at > 0.0 and bot.elapsed - _craft_sent_at > CRAFT_TIMEOUT:
			fail("no answer to crafting a %s within %.0f s" % [RECIPE, CRAFT_TIMEOUT])
			_goal = "done"
		return
	# Gathering: hold still while a gather runs or a press is out.
	if _pressed_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _pressed_at > ANSWER_TIMEOUT:
			fail("no answer to gathering node %d within %.0f s" % [_target, ANSWER_TIMEOUT])
			_pressed_at = -1.0
			_skip[_target] = true
			_target = -1
		return
	if _gather_until > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed > _gather_until:
			fail("gather on node %d never ended" % _target)
			_gather_until = -1.0
			_skip[_target] = true
			_target = -1
		return
	if _repick:
		_repick = false
		_target = -1
	if _target < 0 or bot.elapsed - _target_since > WALK_TIMEOUT:
		if _target >= 0:
			_skip[_target] = true
			refusals["unreachable"] = int(refusals.get("unreachable", 0)) + 1
		_target = _pick()
		_target_since = bot.elapsed
		if _target < 0:
			_stay_ashore() # nothing in reach yet: wander near the landing, look again next frame
			return
	var node := ResourceNodes.get_by_id(_target)
	var off: Vector3 = node.pos - bot.my_pos
	var flat := Vector2(off.x, off.z)
	if flat.length() > maxf(STOP_AT, MoveSolids.node_reach(node)): # a trunk or rock stops you at its side
		bot.move = flat.normalized()
		bot.yaw = atan2(bot.move.x, bot.move.y)
		return
	bot.move = Vector2.ZERO
	if bot.elapsed < _next_press:
		return
	_pressed_at = bot.elapsed
	bot.send_play("c2s_gather_start", [_target])


## The nearest node this goal wants, not skipped, searching wider until one turns up.
func _pick() -> int:
	for r in SEARCH_RADII:
		for n in ResourceNodes.near(bot.my_pos, r):
			if _skip.has(int(n.id)) or not _dry(n.pos):
				continue
			if _goal == "first" and ResourceNodes.BEACH_KINDS.has(n.kind):
				return int(n.id)
			if _goal == "wood" and WOOD_KINDS.has(n.kind) and int(n.get("tier", 1)) == 1 \
					and not bool(ResourceNodes.kind_info(n.kind).get("needs_tool", false)):
				return int(n.id)
	return -1


## Kept out of the water: the server moves a character saved in it to the nearest dry ground
## (Server.place_on_this_world), which would read as a lost position on the reconnect. The
## waterline itself is fine since #306 was fixed.
func _dry(p: Vector3) -> bool:
	return Terrain.height(p.x, p.z) >= Terrain.water_level() + DRY_MARGIN


## bot.gd drifts every bot toward the world's centre, which on a 3 km island is a long walk
## through rivers and lakes. Instead stay within HOME_RADIUS of the landing, on dry ground.
func _stay_ashore() -> void:
	var to_home := Vector2(_home.x - bot.my_pos.x, _home.z - bot.my_pos.z)
	var ahead: Vector3 = bot.my_pos + Vector3(bot.move.x, 0.0, bot.move.y) * 3.0
	if to_home.length() > HOME_RADIUS or (bot.move != Vector2.ZERO and not _dry(ahead)):
		bot.move = to_home.normalized() if to_home.length() > 0.5 else Vector2.ZERO
		bot.yaw = atan2(bot.move.x, bot.move.y)


func _wood() -> int:
	return int(_pack.get("ash_wood", 0))


func _wood_needed() -> int:
	return int(Crafting.RECIPES[RECIPE].needs.ash_wood)


func _on_begun(peer: int, node_id: int, seconds: float) -> void:
	if peer != int(bot.my_id) or node_id != _target or _pressed_at < 0.0:
		return
	_pressed_at = -1.0
	_gather_until = bot.elapsed + seconds + END_SLACK


func _on_ended(peer: int, node_id: int, reason: String) -> void:
	if peer != int(bot.my_id) or node_id != _target or (_pressed_at < 0.0 and _gather_until < 0.0):
		return
	_pressed_at = -1.0
	_gather_until = -1.0
	if reason == "done":
		gathers += 1
		_next_press = bot.elapsed + Gathering.COOLDOWN + 0.1
		return # the same node again if it has charges left; a "depleted" refusal moves on
	refusals[reason] = int(refusals.get(reason, 0)) + 1
	if reason in ["cooldown", "busy"]:
		_next_press = bot.elapsed + RETRY_SOON
	elif reason in ["depleted", "far", "moved", "tool"]:
		_skip[node_id] = true
		_target = -1
	else:
		fail("gathering node %d (%s) refused for %s" % [node_id, ResourceNodes.get_by_id(node_id).kind, reason])
		_skip[node_id] = true
		_target = -1


func _on_result(_item: String, count: int) -> void:
	if count <= 0:
		return
	if _goal == "first":
		first_reward_s = snappedf(bot.elapsed - _first_login_at, 0.1)
		_goal = "wood"
		_repick = true # s2c_gather_result can come before s2c_gather_end: let that land first


func _on_craft(recipe_id: String, ok: bool, text: String) -> void:
	if recipe_id != RECIPE or _craft_sent_at < 0.0:
		return
	_craft_sent_at = -1.0
	if not ok:
		fail("crafting a %s with %d ash wood was refused: %s" % [RECIPE, _wood(), text])
		_goal = "done"
		return
	axe_made_s = snappedf(bot.elapsed - _first_login_at, 0.1)
	_axe_before_logout = bot.phase == "playing_1"
	_goal = "done"


func on_finish() -> void:
	if not active:
		return
	stat("gathers", gathers)
	stat("refusals", refusals)
	stat("first_reward_s", first_reward_s)
	stat("axe_made_s", axe_made_s)
	stat("axe_kept", axe_kept)
	stat("axe_in_pack", int(_pack.get(RECIPE, 0)))
	stat("goal", _goal)
	if first_reward_s < 0.0:
		fail("never gathered anything off the beach it washed up on")
	elif axe_made_s < 0.0:
		fail("never made a %s by hand (goal %s, %d ash wood, %d gathers)" % [RECIPE, _goal, _wood(), gathers])
	elif int(_pack.get(RECIPE, 0)) < 1:
		fail("made a %s but the pack at the end holds none: %s" % [RECIPE, _pack])
