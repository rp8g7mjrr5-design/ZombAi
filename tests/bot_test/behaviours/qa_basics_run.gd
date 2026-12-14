extends "res://tests/bot_test/bot_behaviour.gd"
## QA (the basics first, owner direction 9): the basics run, one fresh player's first evening
## played end to end by one bot, every step timed.
##
## Only active when the bot is started with `--basics` (run_bot_test.py's basics phase boots the
## live island, `--world=1126:3:3000`, with `--dev-commands=0` like the public server, `--gloam=1`
## so the Zombai are out and the ruins guarded, and a clock offset that puts it at midday). The
## bot uses only what a player can press: no chat commands. In order:
##   look    it has no look yet (a new character), picks one (c2s_set_look, what the creation
##           window sends) and the server echoes it back unchanged (s2c_look);
##   ashore  it washed up on one of the island's landings, on dry sand;
##   pickaxe it pulls wood off the beach (and the nearest trees if the beach runs dry), enough
##           for a pickaxe and a club, and makes a wooden pickaxe in its hands (c2s_craft);
##   weapon  it makes a wooden club and takes it in hand (c2s_hand_set / c2s_hand);
##   ruin    it walks to the nearest ruin and stands on its pad;
##   fight   it puts down a Zombai there (the ruin's guard, or anything that comes at it on the
##           way) with the club: light swings from inside the club's reach (c2s_attack);
##   loot    it searches the ruin's loot spots (c2s_place("search"), the E key's search) until one
##           pays out, and the pack grows.
## Each step's time from washing up is stat "steps" (seconds), reported by the bot test in the
## fun report. Steps the game can't play end to end yet are listed in PENDING and reported as
## such: cooking and eating (a fresh character is full, and meat needs a hunt and a fire) and
## the first night. Add them here as they land (qa backlog, "The basics run").
##
## The bot walks in straight lines like the other island bots, and when it stops gaining ground
## (a wall, a rock, a tree) it steps round to one side, then the other, as a player would.
## Knocked down, the run is over: a fresh player with a club should beat one guard.

const STEPS := ["look", "ashore", "pickaxe", "weapon", "ruin", "fight", "loot"]
const PENDING := ["cook_and_eat", "night"]
const PICKAXE := "wooden_pickaxe"
const WEAPON := "wooden_club"
const LOOK := {"body": 2, "height": 3, "skin": 4, "face": 1, "hair": 2, "hair_colour": 2,
	"beard": 1, "headwear": 1, "tunic": 4, "trousers": 1}

const SETTLE := 2.0 ## after the login answer, before the first press (s2c_world lands first)
const ECHO_TIMEOUT := 4.0
const ASHORE_M := 40.0 ## washed up this close to a landing
const DRY_MARGIN := 0.05
const SEARCH_RADII := [40.0, 80.0, 140.0]
const GATHER_STOP := 1.3 ## metres from a node's centre (ResourceNodes.GATHER_RANGE is more)
const NODE_WALK_TIMEOUT := 25.0
const ANSWER_TIMEOUT := 4.0
const END_SLACK := 3.0
const RETRY_SOON := 0.8
const CRAFT_TIMEOUT := 4.0
const HAND_TIMEOUT := 2.0
const STUCK_CHECK := 1.5 ## seconds between two progress checks on a walk
const STUCK_MIN := 1.5 ## metres closer a walk must get each check, or we step round
const DETOUR_SECONDS := 1.4
const DETOUR_ANGLE := deg_to_rad(75.0)
const HUNT_RANGE := 30.0 ## a walker this close is the fight (the guard wakes at Gloam.GUARD_WAKE)
const STALE_GLOAM := 1.0
const STRIKE_RANGE := 1.5 ## inside the club's reach (1.9)
const SWING_TIMEOUT := 1.5
const SEARCH_STOP := 1.6 ## metres from a loot spot (Loot.REACH is 2.5)
const SEARCH_SETTLE := 0.4 ## stand still this long before pressing (a search stops if you move)
const SEARCH_RETRY := 1.0
const SEARCH_TRIES := 8
const FIGHT_WAIT := 30.0 ## after the loot, keep looking for the guard this long
## A loot spot we have walked at this long without reaching (walls, solids, a door we can't find):
## move on to the next. CI 2026-12-14 (main red): the guard went down at 109 s and the bot spent
## the last 91 s of its 200 never reaching a spot ("the basics run never got to loot").
const SPOT_WALK_TIMEOUT := 20.0
## Once the guard is down, only a walker this close is a fight: one further off (out past a wall,
## another ruin's) no longer pulls the bot off the loot it came for. It still turns to one that
## comes at it.
const ON_US := 5.0
const END_AFTER := 3.0 ## seconds between the run's end and the logout

var active := false
var step := "" ## the step being played, "" before the login, "done" at the end
var times := {} ## step -> seconds from the first login answer
var why := "" ## why the run stopped early, for the report
var _t0 := -1.0
var _home := Vector3.ZERO
var _settled_at := INF
var _pack := {}
var _look_sent_at := -1.0

# Gathering (the wood step)
var _target := -1
var _target_since := 0.0
var _pressed_at := -1.0
var _gather_until := -1.0
var _next_press := 0.0
var _skip := {}
var gathers := 0
var refusals := {}

# Crafting and the hand
var _craft_sent_at := -1.0
var _crafting := ""
var _made := {} ## recipe -> when its yes came
var _hands := PackedStringArray()
var _held := -1
var _hand_sent_at := -1.0

# Walking
var _walk_goal := Vector3.INF
var _check_at := 0.0
var _check_d := INF
var _detour_until := -1.0
var _detour_side := 1.0
var detours := 0

# The ruin, the fight and the loot
var ruin := {}
var _spots: Array = []
var _spot_i := 0
var _walkers: Array = []
var _walkers_at := -INF
var _swing_sent_at := -1.0
var _next_swing := 0.0
var swings := 0
var struck := 0
var downs := 0
var swung_with := {}
var _search_sent_at := -1.0
var _arrived_at := -1.0
var _next_search := 0.0
var _search_tries := 0
var _pack_before := -1
var found := ""
var pack_grew := false
var _loot_done_at := -1.0
var _spot_walk_from := -1.0
var spot_timeouts := 0


func setup(net: Node) -> void:
	active = bot.args.has("basics")
	if not active:
		return
	net.look_changed.connect(_on_look)
	net.gather_begun.connect(_on_begun)
	net.gather_ended.connect(_on_ended)
	net.inventory_changed.connect(_on_inventory)
	net.craft_result.connect(_on_craft)
	net.hands_changed.connect(_on_hands)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.swing_begun.connect(_on_swing)
	net.attack_refused.connect(func(_k, _r): _swing_sent_at = -1.0; _next_swing = bot.elapsed + 0.4)
	net.place_result.connect(_on_place)
	net.system_message.connect(_on_system)


func on_login(reconnect: bool, character: Dictionary) -> void:
	if not active:
		return
	if reconnect:
		return # the run is one login (--single-login); a reconnect has nothing new to play
	_t0 = bot.elapsed
	_settled_at = bot.elapsed + SETTLE
	_home = Vector3(float(character.x), float(character.y), float(character.z))
	_pack = (character.get("inventory", {}) as Dictionary).duplicate()
	if Appearance.is_chosen(character.get("look", {})):
		_stop("a fresh character already had a look: %s" % character.get("look"))
		return
	step = "look"


func on_play(_delta: float) -> void:
	if not active or step == "" or bot.elapsed < _settled_at:
		if active and step != "":
			bot.move = Vector2.ZERO
		return
	if step == "done":
		bot.move = Vector2.ZERO
		return
	match step:
		"look":
			_play_look()
		"ashore":
			_play_ashore()
		"pickaxe":
			_play_wood()
		"weapon":
			_play_weapon()
		_:
			_play_ruin()


func _play_look() -> void:
	bot.move = Vector2.ZERO
	if _look_sent_at < 0.0:
		_look_sent_at = bot.elapsed
		bot.send_play("c2s_set_look", [LOOK])
	elif bot.elapsed - _look_sent_at > ECHO_TIMEOUT:
		_stop("the look we picked was not echoed back within %.0f s" % ECHO_TIMEOUT)


func _on_look(peer: int, look: Dictionary) -> void:
	if step != "look" or peer != int(bot.my_id) or _look_sent_at < 0.0:
		return
	if Appearance.normalize(look) != Appearance.normalize(LOOK):
		_stop("the server echoed a different look: %s" % look)
		return
	_mark("look")
	step = "ashore"


func _play_ashore() -> void:
	bot.move = Vector2.ZERO
	if not WorldGen.is_island():
		_stop("--basics but the server's world is not an island (gen %d)" % WorldGen.gen_version())
		return
	var d := landing_distance(_home, WorldGen.landings())
	if d > ASHORE_M:
		_stop("washed up %.0f m from the nearest landing (over %.0f)" % [d, ASHORE_M])
		return
	if not _dry(_home):
		_stop("washed up in the water at %s" % _home)
		return
	_mark("ashore") # checked once the look is on: the creation window opens on the beach
	step = "pickaxe"


# --- Wood, the pickaxe and the club ---

## What wood the pack still lacks for the pickaxe and the club: {item: count}, empty when it
## holds enough for both. A pickaxe already made counts as made.
static func wood_short(pack: Dictionary) -> Dictionary:
	var need := {}
	for recipe in [PICKAXE, WEAPON]:
		if int(pack.get(recipe, 0)) > 0:
			continue
		var needs: Dictionary = Crafting.RECIPES[recipe].needs
		for item in needs:
			need[item] = int(need.get(item, 0)) + int(needs[item])
	var out := {}
	for item in need:
		var short := int(need[item]) - int(pack.get(item, 0))
		if short > 0:
			out[item] = short
	return out


func _play_wood() -> void:
	if wood_short(_pack).is_empty():
		if _play_craft(PICKAXE):
			_mark("pickaxe")
			step = "weapon"
		return
	if _pressed_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _pressed_at > ANSWER_TIMEOUT:
			fail("no answer to gathering node %d within %.0f s" % [_target, ANSWER_TIMEOUT])
			_pressed_at = -1.0
			_drop_target()
		return
	if _gather_until > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed > _gather_until:
			fail("gather on node %d never ended" % _target)
			_gather_until = -1.0
			_drop_target()
		return
	if _target >= 0 and not _wants(ResourceNodes.get_by_id(_target)):
		_target = -1
	if _target < 0 or bot.elapsed - _target_since > NODE_WALK_TIMEOUT:
		if _target >= 0:
			refusals["unreachable"] = int(refusals.get("unreachable", 0)) + 1
			_drop_target()
		_target = _pick_node()
		_target_since = bot.elapsed
		if _target < 0:
			_stop("no wood left in reach (short %s)" % wood_short(_pack))
			return
	var node := ResourceNodes.get_by_id(_target)
	if not _walk_to(node.pos, GATHER_STOP):
		return
	if bot.elapsed < _next_press:
		return
	_pressed_at = bot.elapsed
	bot.send_play("c2s_gather_start", [_target])


func _drop_target() -> void:
	if _target >= 0:
		_skip[_target] = true
	_target = -1


func _wants(n: Dictionary) -> bool:
	if n.is_empty():
		return false
	var info := ResourceNodes.info(n)
	return wood_short(_pack).has(str(info.get("item", ""))) and not bool(info.get("needs_tool", false))


func _pick_node() -> int:
	for r in SEARCH_RADII:
		var best := -1
		var best_d := INF
		for n in ResourceNodes.near(bot.my_pos, r):
			if _skip.has(int(n.id)) or not _dry(n.pos) or not _wants(n):
				continue
			var d := Vector2(n.pos.x - bot.my_pos.x, n.pos.z - bot.my_pos.z).length()
			if d < best_d:
				best_d = d
				best = int(n.id)
		if best >= 0:
			return best
	return -1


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
		return
	refusals[reason] = int(refusals.get(reason, 0)) + 1
	if reason in ["cooldown", "busy"]:
		_next_press = bot.elapsed + RETRY_SOON
	else:
		_drop_target()


func _on_inventory(items: Dictionary) -> void:
	_pack = items.duplicate()
	if _pack_before >= 0 and pack_total(_pack) > _pack_before:
		pack_grew = true


## Makes `recipe` in hand (no bench): true once the pack holds one.
func _play_craft(recipe: String) -> bool:
	bot.move = Vector2.ZERO
	if int(_pack.get(recipe, 0)) > 0 and _craft_sent_at < 0.0 and _crafting == "":
		return true
	if _made.has(recipe):
		if bot.elapsed - float(_made[recipe]) > CRAFT_TIMEOUT:
			_stop("made a %s but the pack never showed it: %s" % [recipe, _pack])
		return false # the yes came before s2c_inventory: wait for the pack
	if _craft_sent_at < 0.0:
		_crafting = recipe
		_craft_sent_at = bot.elapsed
		bot.send_play("c2s_craft", [recipe])
	elif bot.elapsed - _craft_sent_at > CRAFT_TIMEOUT:
		_stop("no answer to crafting a %s within %.0f s" % [recipe, CRAFT_TIMEOUT])
	return false


func _on_craft(recipe_id: String, ok: bool, text: String) -> void:
	if recipe_id != _crafting or _craft_sent_at < 0.0:
		return
	_craft_sent_at = -1.0
	_crafting = ""
	if not ok:
		_stop("crafting a %s was refused: %s (pack %s)" % [recipe_id, text, _pack])
		return
	_made[recipe_id] = bot.elapsed
	# On a yes, s2c_inventory (sent with it) shows the new item and _play_craft moves on.


func _play_weapon() -> void:
	if not _play_craft(WEAPON):
		return
	var slot := _hands.find(WEAPON)
	if slot >= 0 and _held == slot:
		_mark("weapon")
		step = "ruin"
		return
	if _hand_sent_at > 0.0 and bot.elapsed - _hand_sent_at < HAND_TIMEOUT:
		return
	if _hand_sent_at > 0.0 and slot < 0:
		_stop("the %s never came onto the hand bar (slots %s)" % [WEAPON, _hands])
		return
	_hand_sent_at = bot.elapsed
	if slot < 0:
		bot.send_play("c2s_hand_set", [maxi(_hands.find(""), 0), WEAPON])
	else:
		bot.send_play("c2s_hand", [slot])


func _on_hands(slots: PackedStringArray, held: int) -> void:
	_hands = slots
	_held = held
	_hand_sent_at = -1.0 if held >= 0 and held < slots.size() and slots[held] == WEAPON else _hand_sent_at


# --- The ruin, its guard and its loot ---

func _play_ruin() -> void:
	if ruin.is_empty():
		ruin = Ruins.nearest(bot.my_pos)
		if ruin.is_empty():
			_stop("the island has no ruins")
			return
		_spots = spots_by_distance(RuinLayout.loot_spots(ruin), bot.my_pos)
		if _spots.is_empty():
			_stop("the nearest ruin (%s) has no loot spots" % Ruins.title(ruin))
			return
		stat("ruin", "%s, %.0f m off" % [Ruins.title(ruin), flat_distance(bot.my_pos, ruin.pos)])
	if step == "ruin" and flat_distance(bot.my_pos, ruin.pos) <= float(ruin.radius):
		_mark("ruin")
		step = "loot"
	var w := _nearest_walker()
	if not w.is_empty() and (not times.has("fight") or _walker_m(w) <= ON_US):
		_spot_walk_from = -1.0 # time spent fighting isn't time spent failing to reach a spot
		_fight(w) # the guard, or anything that comes at us on the way: deal with it first
		return
	if step == "ruin":
		_walk_to(ruin.pos, 0.0)
		return
	if not times.has("loot"):
		_play_loot()
		return
	# Looted, no walker down yet: walk the pad's spots to wake the guard, for a while.
	if _loot_done_at > 0.0 and bot.elapsed - _loot_done_at > FIGHT_WAIT:
		_stop("no Zombai came to fight at %s within %.0f s of the loot" % [Ruins.title(ruin), FIGHT_WAIT])
		return
	var spot: Dictionary = _spots[int(bot.elapsed / 6.0) % _spots.size()]
	_walk_to(spot.pos, SEARCH_STOP)


func _fight(w: Dictionary) -> void:
	var to := Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z)
	if _search_sent_at > 0.0:
		return # a search under way: it ends (or a grab stops it) before we swing
	if to.length() > STRIKE_RANGE:
		_walk_to(Vector3(float(w.x), bot.my_pos.y, float(w.z)), STRIKE_RANGE)
		return
	bot.move = Vector2.ZERO
	bot.yaw = atan2(to.x, to.y)
	if _swing_sent_at > 0.0 and bot.elapsed - _swing_sent_at < SWING_TIMEOUT:
		return
	if bot.elapsed < _next_swing:
		return
	_swing_sent_at = bot.elapsed
	bot.send_play("c2s_attack", ["light", bot.yaw])


func _nearest_walker() -> Dictionary:
	if bot.elapsed - _walkers_at > STALE_GLOAM:
		return {}
	var best := {}
	var best_d := HUNT_RANGE
	for w in _walkers:
		var d := _walker_m(w)
		if d < best_d:
			best_d = d
			best = w
	return best


func _walker_m(w: Dictionary) -> float:
	return Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z).length()


func _on_gloam(entries: PackedFloat32Array) -> void:
	_walkers = Gloam.from_wire(entries)
	_walkers_at = bot.elapsed


func _on_swing(peer: int, weapon: String, _kind: String, seconds: float) -> void:
	if peer != int(bot.my_id) or _swing_sent_at < 0.0:
		return
	_swing_sent_at = -1.0
	_next_swing = bot.elapsed + seconds + 0.05
	swings += 1
	swung_with[weapon] = int(swung_with.get(weapon, 0)) + 1


func _on_struck(peer: int, _kind: String, walker_ids: Array, downed: Array) -> void:
	if peer != int(bot.my_id):
		return
	struck += walker_ids.size()
	if downed.is_empty():
		return
	downs += downed.size()
	_walkers = _walkers.filter(func(w): return not downed.has(int(w.id)))
	if not times.has("fight") and step != "done":
		_mark("fight")
		if times.has("loot"):
			_finish_run()


func _play_loot() -> void:
	if _spot_i >= _spots.size():
		_stop("searched every loot spot at %s and none paid out" % Ruins.title(ruin))
		return
	var spot: Dictionary = _spots[_spot_i]
	if _search_sent_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _search_sent_at > Loot.SEARCH_SECONDS + ANSWER_TIMEOUT:
			fail("no answer to a search at %s within %.0f s" % [spot.kind, Loot.SEARCH_SECONDS + ANSWER_TIMEOUT])
			_search_sent_at = -1.0
			_next_search_spot()
		return
	if not _walk_to(spot.pos, SEARCH_STOP):
		_arrived_at = -1.0
		if _spot_walk_from < 0.0:
			_spot_walk_from = bot.elapsed
		elif bot.elapsed - _spot_walk_from > SPOT_WALK_TIMEOUT:
			spot_timeouts += 1
			_next_search_spot()
		return
	_spot_walk_from = -1.0
	if _arrived_at < 0.0:
		_arrived_at = bot.elapsed
	if bot.elapsed - _arrived_at < SEARCH_SETTLE or bot.elapsed < _next_search:
		return
	_search_tries += 1
	if _search_tries > SEARCH_TRIES:
		_stop("gave up searching at %s after %d tries" % [Ruins.title(ruin), SEARCH_TRIES])
		return
	_search_sent_at = bot.elapsed
	_pack_before = pack_total(_pack)
	bot.send_play("c2s_place", ["search"])


func _next_search_spot() -> void:
	_spot_i += 1
	_spot_walk_from = -1.0
	_arrived_at = -1.0
	_reset_walk()


func _on_place(item: String, ok: bool, reason: String, text: String) -> void:
	if item != "search" or _search_sent_at < 0.0:
		return
	_search_sent_at = -1.0
	if ok:
		found = text
		_mark("loot")
		_loot_done_at = bot.elapsed
		if times.has("fight"):
			_finish_run()
		return
	refusals["search_" + reason] = int(refusals.get("search_" + reason, 0)) + 1
	if reason in ["empty", "none"]:
		_next_search_spot()
	else:
		_next_search = bot.elapsed + SEARCH_RETRY # busy, moved, stopped: stand and try again


func _on_system(text: String) -> void:
	if active and text == Vitals.KNOCKED_DOWN_TEXT and step != "" and step != "done":
		_stop("knocked down during the %s step" % step)


# --- Walking ---

## Walks toward `goal`; true (and standing still) once within `stop_at` flat metres. When a
## walk stops gaining ground it steps round, alternating sides, like a player round a wall.
func _walk_to(goal: Vector3, stop_at: float) -> bool:
	if goal.distance_to(_walk_goal) > 0.5:
		_walk_goal = goal
		_reset_walk()
	var to := Vector2(goal.x - bot.my_pos.x, goal.z - bot.my_pos.z)
	var d := to.length()
	if d <= maxf(stop_at, 0.3):
		bot.move = Vector2.ZERO
		return true
	if bot.elapsed >= _check_at:
		if _check_d - d < STUCK_MIN and is_finite(_check_d):
			_detour_until = bot.elapsed + DETOUR_SECONDS
			_detour_side = -_detour_side
			detours += 1
		_check_d = d
		_check_at = bot.elapsed + STUCK_CHECK
	bot.move = walk_dir(to, _detour_side if bot.elapsed < _detour_until else 0.0)
	bot.yaw = atan2(bot.move.x, bot.move.y)
	return false


func _reset_walk() -> void:
	_check_at = bot.elapsed + STUCK_CHECK
	_check_d = INF
	_detour_until = -1.0


## The way to walk toward `to` (flat offset), turned DETOUR_ANGLE to `side` (-1, 0 or 1).
static func walk_dir(to: Vector2, side: float) -> Vector2:
	if to.length() < 0.001:
		return Vector2.ZERO
	return to.normalized().rotated(DETOUR_ANGLE * side)


# --- Helpers and the verdict ---

static func landing_distance(pos: Vector3, landings: Array) -> float:
	var best := INF
	for l in landings:
		var p: Vector2 = l
		best = minf(best, Vector2(pos.x - p.x, pos.z - p.y).length())
	return best


static func spots_by_distance(spots: Array, from: Vector3) -> Array:
	var out := spots.duplicate()
	out.sort_custom(func(a, b): return flat_distance(a.pos, from) < flat_distance(b.pos, from))
	return out


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func pack_total(pack: Dictionary) -> int:
	var t := 0
	for k in pack:
		t += int(pack[k])
	return t


## The first step of STEPS the run never reached, or "" when it played them all.
static func first_missing(done: Dictionary) -> String:
	for s in STEPS:
		if not done.has(s):
			return s
	return ""


func _dry(p: Vector3) -> bool:
	return Terrain.height(p.x, p.z) >= Terrain.water_level() + DRY_MARGIN


func _mark(s: String) -> void:
	if not times.has(s):
		times[s] = snappedf(bot.elapsed - _t0, 0.1)


func _finish_run() -> void:
	step = "done"
	bot.move = Vector2.ZERO
	_end_soon()


func _stop(reason: String) -> void:
	why = reason
	fail(reason)
	step = "done"
	bot.move = Vector2.ZERO
	_end_soon()


## The run is over: log out shortly (bot.gd ends a --single-login bot at its duration) rather
## than stand about for the rest of BASICS_PLAY, so the phase costs CI only what it plays.
func _end_soon() -> void:
	bot.duration = minf(float(bot.duration), bot.elapsed + END_AFTER)


func on_finish() -> void:
	if not active:
		return
	stat("steps", times)
	stat("pending", PENDING)
	stat("stopped_at", first_missing(times))
	stat("why", why)
	stat("gathers", gathers)
	stat("refusals", refusals)
	stat("detours", detours)
	stat("spot_timeouts", spot_timeouts)
	stat("swings", swings)
	stat("struck", struck)
	stat("downs", downs)
	stat("swung_with", swung_with)
	stat("found", found)
	stat("pack_grew", pack_grew)
	stat("pack", _pack)
	var missing := first_missing(times)
	if missing != "" and why == "":
		fail("the basics run never got to %s (playing %s when time ran out)" % [missing, step])
	if times.has("loot") and not pack_grew:
		fail("the search paid out (%s) but the pack never grew" % found)
	if swings > 0 and int(swung_with.get(WEAPON, 0)) == 0:
		fail("fought with %s, not the %s it made" % [swung_with, WEAPON])
