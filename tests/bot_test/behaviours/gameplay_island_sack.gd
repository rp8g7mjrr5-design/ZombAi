extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, basics 2): the walk back to your sack, on the island players are on.
##
## Only active when the bot is started with `--island-fall` (run_bot_test.py's island fall
## phase: the next wipe's island, BASICS_WORLD, with `--dev-commands=0` like the public server,
## `--gloam=1` so the Zombai are out and the ruins guarded, and the clock at late morning; the
## bot is saved before the server starts with wood and stone in its pack and nothing in its
## hands, on its own beach landing, seed_armed.gd --world). With only what a player can press:
##   out    it walks to the nearest Quiet ruin (Ruins grade 1, one guard by day; the nearest of
##          any grade if no Quiet one is near) and meets the first Zombai that shows itself (the
##          guard, or a walker that rose near it on the way), standing in front of it;
##   lure   a Zombai on it too near the ruin: the bot backs away from the ruin's middle, never
##          letting it close in (it shambles at a third of a walk by day), until it stands
##          LURE_OUT past the pad's edge, the way a player draws a guard off before a fight;
##   take   it stands there and takes the grabs without fighting back until it is knocked down;
##   fall   it must hear its sack (s2c_sack) with things in it, and come to on dry ground
##          outside any ruin, a short walk from the sack (Sacks.come_to_spot: COME_TO_FARTHEST,
##          or a beach landing within COME_TO_LANDING of it);
##   back   it walks back to the sack, stepping round what's in the way; a Zombai standing over
##          the sack (within CLEAR_M) is waited out HOLD_M off, as a player would;
##   open   it opens the sack (c2s_place("search"), the E key) and must be answered
##          "You take back ...", see the pack grow, and hear s2c_sack empty.
## Knocked down again on the way back, the sack's things go into the new sack (Sacks.merge) and
## it walks to that one. Counted in stat "sack" for run_bot_test.py's verdict (island_fall_problems):
## fell, came_to_m, walk_secs, fetched, waited_secs.

const SETTLE := 2.0 ## after the login answer, before walking (s2c_world lands first)
const QUIET_RUIN_MAX := 600.0 ## metres: a Quiet ruin this near is worth the walk past a nearer grim one
const MEET_RANGE := 30.0 ## a Zombai this close (in s2c_gloam) is the one we meet
const STALE_GLOAM := 1.0
const FRONT := 0.9 ## stand this far in front of it: inside SIGHT_BEHIND, so it sees us whichever way it faces
const LURE_OUT := 30.0 ## metres past the pad's edge before we let it grab: its home is the ruin's heart
const LURE_KEEP := 6.0 ## while luring, step away once it is this close
const CLEAR_M := 12.0 ## a Zombai this near the sack is standing over it (SIGHT_DAY is 9)
const HOLD_M := 25.0 ## wait this far off the sack until it is clear
const KEEP_CLEAR := 15.0 ## done: step away from a Zombai this close
const REACH := 1.4 ## stop this close to the sack (Loot.REACH is 2.5)
## After a "none" (ReachSight, #676: a trunk or a wall stands between us and the sack) walk right
## up onto the sack and open it from there, the way a player steps round the tree.
const CLOSE := 0.35
const OPEN_SETTLE := 0.4 ## stand still this long before pressing (a search stops if you move)
const ANSWER_TIMEOUT := 6.0 ## the search itself takes Loot.SEARCH_SECONDS
const MAX_OPENS := 4
const GREW_AFTER := 0.5 ## the pack's update follows the take-back by a tick
const SACK_TIMEOUT := 6.0 ## a knock-down with things in the pack is answered with s2c_sack this soon
const COME_TO_SLACK := 5.0 ## metres of slack on Sacks' distances (the come-to is pushed out of solids)
const GOAL_MOVED := 4.0 ## metres a walk's goal moves before it counts as a new walk
const CALL_AFTER := 6.0 ## a Zombai in view that hasn't seen us this long: call it with a swing
const CALL_EVERY := 2.0 ## seconds between those swings (fighting is loud: Gloam.NOISE_RADIUS)
const CALL_CLEAR := 2.5 ## a Zombai this close gets the swing thrown away from it (a jab would land)
const STALL := 8.0 ## a Zombai after us that hasn't closed in CLOSING_MIN in this long is held up: go to it
const CLOSING_MIN := 1.0
const STUCK_CHECK := 1.5
const STUCK_MIN := 1.5
const DETOUR_SECONDS := 1.4
const DETOUR_ANGLE := deg_to_rad(75.0)

var active := false
var step := "" ## "out", "take", "down", "back", "open", "done"; "stopped" after a failure
var ruin := {}
var _login_at := -1.0
var _walkers: Array = []
var _walkers_at := -INF
var _pack := {}
var _sack := {} ## Sacks.from_wire of the last s2c_sack: {pos, count}, {} for none
var _down_at := -1.0 ## knocked down, s2c_sack not heard yet
var _back_from := -1.0 ## the come-to's settle ends here: then check where we woke and walk
var _still_since := -1.0
var _sent_at := -1.0
var _opens := 0
var _pack_before := 0
var _walk_goal := Vector3.INF
var _check_at := 0.0
var _check_d := INF
var _detour_until := -1.0
var _detour_side := 1.0
var _wait_from := -1.0
var _set_off_at := -1.0 ## when the walk back began
var _waited_walk := 0.0 ## seconds this walk back spent waiting out a Zombai over the sack
var _unseen_since := -1.0 ## when the Zombai we're meeting last stopped being after us; -1 = it is
var _next_call := 0.0
var calls := 0
var _closing_id := -1 ## the Zombai we're meeting, how near it has come, and when it last came nearer
var _closing_d := INF
var _closing_at := 0.0
var _stalled := false
var stalls := 0
var _grow_at := -1.0 ## when to check the pack grew after a take-back; -1 = nothing to check
var sack := {"fell": 0, "fell_at": -1.0, "came_to_m": -1.0, "walk_secs": -1.0, "fetched": 0, "opened": 0,
	"waited_secs": 0.0, "lured_m": 0.0, "ruin": "", "met": ""}
var detours := 0
var _stop_at := REACH ## REACH, or CLOSE once the server said "none" from where we stood


func setup(net: Node) -> void:
	active = bot.args.has("island-fall")
	if not active:
		return
	net.gloam_changed.connect(_on_gloam)
	net.sack_changed.connect(_on_sack)
	net.place_result.connect(_on_place_result)
	net.system_message.connect(_on_system)
	net.inventory_changed.connect(func(items: Dictionary): _pack = items.duplicate())


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if not active:
		return
	_login_at = bot.elapsed
	_pack = (character.get("inventory", {}) as Dictionary).duplicate()
	if step == "":
		step = "out"
		if Sacks.pick(_pack).is_empty():
			fail("nothing in the pack a knock-down can drop (run_bot_test.py seeds wood and stone): %s" % _pack)
			step = "stopped"


func on_play(delta: float) -> void:
	if active and _grow_at >= 0.0 and bot.elapsed >= _grow_at:
		_grow_at = -1.0
		if pack_total(_pack) <= _pack_before:
			fail("took back our things but the pack didn't grow (%d before, %d now)" % [_pack_before, pack_total(_pack)])
		else:
			sack.fetched = int(sack.fetched) + 1
	if not active or step == "" or not bot.have_pos:
		if active:
			bot.move = Vector2.ZERO
		return
	if bot.elapsed - _login_at < SETTLE:
		return
	if _down_at >= 0.0 and bot.elapsed - _down_at > SACK_TIMEOUT:
		_down_at = -1.0
		fail("no s2c_sack after a knock-down with wood and stone in the pack")
		step = "stopped"
		return
	match step:
		"out":
			_play_out()
		"take":
			_play_take()
		"down":
			bot.move = Vector2.ZERO
			if _back_from >= 0.0 and bot.elapsed >= _back_from:
				_back_from = -1.0
				_check_came_to()
				step = "back"
				sack.walk_secs = -1.0
				_wait_from = -1.0
				_waited_walk = 0.0
				_reset_walk()
				_stop_at = REACH
				_set_off_at = bot.elapsed
		"back":
			_play_back(delta)
		"open":
			_play_open()
		"done", "stopped":
			_keep_clear()


# --- Out to the ruin, and the Zombai that meets us ---

func _play_out() -> void:
	if ruin.is_empty():
		ruin = pick_ruin(bot.my_pos)
		if ruin.is_empty():
			fail("the island has no ruins")
			step = "stopped"
			return
		sack.ruin = "%s, %.0f m off" % [Ruins.title(ruin), flat_distance(bot.my_pos, ruin.pos)]
	var w := _nearest_walker()
	if not w.is_empty() and not _in_grace():
		if sack.met == "":
			sack.met = "%s %d, %.0f m from the ruin" % [str(w.kind), int(w.id), flat_distance(_wpos(w), ruin.pos)]
		step = "take"
		_play_take()
		return
	_walk_to(ruin.pos, float(ruin.radius) * 0.4)


func _play_take() -> void:
	var w := _nearest_walker()
	if w.is_empty():
		step = "out" # it lost us, or another went down: find the next
		_play_out()
		return
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	var at := Vector2(float(w.x), float(w.z))
	var to := at - me
	if int(w.id) != _closing_id or to.length() < _closing_d - CLOSING_MIN or str(w.state) in ["grab", "recover"]:
		_closing_id = int(w.id)
		_closing_d = to.length()
		_closing_at = bot.elapsed
	var stalled: bool = engaged(w) and bot.elapsed - _closing_at > STALL
	if stalled:
		# After us but not closing in (a wall or a rock between us): go to it instead.
		if not _stalled:
			stalls += 1
		_stalled = true
		_stand_in_front(w)
		return
	_stalled = false
	if engaged(w):
		_unseen_since = -1.0
	elif _unseen_since < 0.0:
		_unseen_since = bot.elapsed
	elif bot.elapsed - _unseen_since > CALL_AFTER and bot.elapsed >= _next_call:
		# It hasn't seen us (a wall between us, or it faces away): a swing at the air draws it.
		_next_call = bot.elapsed + CALL_EVERY
		calls += 1
		var aim := atan2(to.x, to.y) + (PI if to.length() <= CALL_CLEAR else 0.0)
		bot.send_play("c2s_attack", ["light", aim])
	var lure := lure_dir(me, Vector2(ruin.pos.x, ruin.pos.z), float(ruin.radius), at)
	if lure != Vector2.ZERO:
		# Too near its ruin: draw it off, never letting it close in.
		if not engaged(w):
			_stand_in_front(w) # it hasn't seen us yet: show ourselves first
			return
		if to.length() < LURE_KEEP:
			bot.move = lure # turn and walk (backing off is capped, a forward walk outpaces it)
			bot.yaw = atan2(lure.x, lure.y)
			sack.lured_m = snappedf(maxf(float(sack.lured_m), flat_distance(bot.my_pos, ruin.pos) - float(ruin.radius)), 0.1)
		else:
			bot.move = Vector2.ZERO
			bot.yaw = atan2(to.x, to.y)
		return
	if engaged(w) and to.length() < MEET_RANGE * 0.5:
		bot.move = Vector2.ZERO # it's coming: stand and take it
		bot.yaw = atan2(to.x, to.y)
		return
	_stand_in_front(w)


## Walks to just in front of walker `w`, where it can't miss us.
func _stand_in_front(w: Dictionary) -> void:
	var yaw := float(w.yaw)
	var spot := Vector3(float(w.x) + sin(yaw) * FRONT, bot.my_pos.y, float(w.z) + cos(yaw) * FRONT)
	if _walk_to(spot, 0.4):
		var to := Vector2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z)
		bot.yaw = atan2(to.x, to.y)


func _in_grace() -> bool:
	# The first minute ashore near the landing, no Zombai notices us (Gloam.ASHORE_GRACE).
	return bot.elapsed - _login_at < Gloam.ASHORE_GRACE + 1.0 and step == "out" and int(sack.fell) == 0 \
		and flat_distance(bot.my_pos, _landing()) < Gloam.ASHORE_RADIUS + 2.0


func _landing() -> Vector3:
	var best := Vector3.INF
	for l in WorldGen.landings():
		var p := Vector3((l as Vector2).x, 0.0, (l as Vector2).y)
		if best == Vector3.INF or flat_distance(p, bot.my_pos) < flat_distance(best, bot.my_pos):
			best = p
	return best


# --- The fall ---

func _on_system(text: String) -> void:
	if not active or text != Vitals.KNOCKED_DOWN_TEXT or step == "stopped":
		return
	sack.fell = int(sack.fell) + 1
	if float(sack.fell_at) < 0.0:
		sack.fell_at = snappedf(bot.elapsed, 0.1)
	_down_at = bot.elapsed
	_sent_at = -1.0 # a search under way is cut off by the fall
	step = "down"
	bot.move = Vector2.ZERO


func _on_sack(entries: PackedFloat32Array) -> void:
	if not active:
		return
	_sack = Sacks.from_wire(entries)
	if _down_at >= 0.0:
		_down_at = -1.0
		if _sack.is_empty():
			fail("knocked down with wood and stone in the pack, but no sack")
			step = "stopped"
			return
		_back_from = bot.elapsed + SETTLE # the come-to's position reaches us in the next snapshots



## Where we came to after the fall: dry ground outside any ruin, near the sack (Sacks.come_to_spot).
func _check_came_to() -> void:
	var p: Vector3 = _sack.pos
	var d := flat_distance(bot.my_pos, p)
	sack.came_to_m = snappedf(d, 0.1)
	var problem := came_to_problem(bot.my_pos, p, WorldGen.landings())
	if problem != "":
		fail(problem)


# --- The walk back and the open ---

func _play_back(_delta: float) -> void:
	if _sack.is_empty():
		step = "done"
		return
	var p: Vector3 = _sack.pos
	var d := flat_distance(bot.my_pos, p)
	var over := guarding(_fresh_walkers(), p)
	if not over.is_empty() and d < HOLD_M + 2.0:
		# A Zombai stands over the sack: wait it out at a distance (it goes home at a wander).
		if _wait_from < 0.0:
			_wait_from = bot.elapsed
		if d < HOLD_M:
			var away := Vector2(bot.my_pos.x - p.x, bot.my_pos.z - p.z)
			bot.move = away.normalized() if away.length() > 0.01 else Vector2(1, 0)
		else:
			bot.move = Vector2.ZERO
		_reset_walk()
		return
	if _wait_from >= 0.0:
		_waited_walk += bot.elapsed - _wait_from
		sack.waited_secs = snappedf(float(sack.waited_secs) + bot.elapsed - _wait_from, 0.1)
		_wait_from = -1.0
	if _walk_to(p, _stop_at):
		if float(sack.walk_secs) < 0.0:
			sack.walk_secs = snappedf(bot.elapsed - _set_off_at - _waited_walk, 0.1)
		step = "open"
		_still_since = bot.elapsed
		_opens = 0


func _play_open() -> void:
	bot.move = Vector2.ZERO
	if _sent_at >= 0.0:
		if bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to opening the sack")
			step = "stopped"
		return
	if bot.elapsed - _still_since < OPEN_SETTLE:
		return
	_opens += 1
	sack.opened = int(sack.opened) + 1
	_pack_before = pack_total(_pack)
	_sent_at = bot.elapsed
	bot.send_play("c2s_place", ["search"])


func _on_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	if not active or item != "search" or step != "open" or _sent_at < 0.0:
		return
	_sent_at = -1.0
	if not ok:
		if reason in ["moved", "none", "busy"] and _opens < MAX_OPENS:
			step = "back" # nudged off it: walk up again
			if reason == "none":
				_stop_at = CLOSE # something stands between: step onto the sack
			return
		fail("opening our sack on the island was refused: %s %s" % [reason, text])
		step = "stopped"
		return
	if not text.begins_with("You take back"):
		fail("opening our sack said: %s" % text)
		step = "stopped"
		return
	# The sack's update came just before this answer; the pack's follows at the end of the tick.
	step = "done"
	_grow_at = bot.elapsed + GREW_AFTER


# --- Walkers ---

func _on_gloam(entries: PackedFloat32Array) -> void:
	_walkers = Gloam.from_wire(entries)
	_walkers_at = bot.elapsed


func _fresh_walkers() -> Array:
	return _walkers if bot.elapsed - _walkers_at <= STALE_GLOAM else []


func _nearest_walker() -> Dictionary:
	var best := {}
	var best_d := MEET_RANGE
	for w in _fresh_walkers():
		var d := flat_distance(_wpos(w), bot.my_pos)
		if d < best_d:
			best_d = d
			best = w
	return best


## Whether walker `w` is after us: hunting, or mid-grab (its windup and recovery).
static func engaged(w: Dictionary) -> bool:
	return str(w.state) in ["hunt", "grab", "recover"]


## Done: the sack is back in the pack, so keep out of any Zombai's reach (they are slower than a
## walk by day) and otherwise stand still until the run ends.
func _keep_clear() -> void:
	var w := _nearest_walker()
	var away := Vector2.ZERO if w.is_empty() else Vector2(bot.my_pos.x - float(w.x), bot.my_pos.z - float(w.z))
	if w.is_empty() or away.length() > KEEP_CLEAR:
		bot.move = Vector2.ZERO
		return
	bot.move = away.normalized() if away.length() > 0.01 else Vector2(1, 0)
	bot.yaw = atan2(bot.move.x, bot.move.y)


static func _wpos(w: Dictionary) -> Vector3:
	return Vector3(float(w.x), 0.0, float(w.z))


# --- Walking (the basics run's way: step round what stops us) ---

func _walk_to(goal: Vector3, stop_at: float) -> bool:
	if goal.distance_to(_walk_goal) > GOAL_MOVED:
		# A new goal. (A wandering Zombai's front moves a little every frame: that is the same
		# goal, or the stuck check would never run and a wall would hold us forever, CI #673.)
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
	var side := _detour_side if bot.elapsed < _detour_until else 0.0
	bot.move = to.normalized().rotated(DETOUR_ANGLE * side)
	bot.yaw = atan2(bot.move.x, bot.move.y)
	return false


func _reset_walk() -> void:
	_check_at = bot.elapsed + STUCK_CHECK
	_check_d = INF
	_detour_until = -1.0


# --- Pure helpers (unit tested in test_gameplay_island_sack.gd) ---

## The ruin to go and fall at from `pos`: the nearest Quiet one (one guard by day) if it is
## within QUIET_RUIN_MAX, else the nearest of any grade; {} if the world has none.
static func pick_ruin(pos: Vector3) -> Dictionary:
	var quiet := Ruins.nearest(pos, 1)
	if not quiet.is_empty() and flat_distance(pos, quiet.pos) <= QUIET_RUIN_MAX:
		return quiet
	return Ruins.nearest(pos)


## Which way to back off while drawing a Zombai at `walker` away from a ruin centred at `centre`
## (pad `radius`), standing at `me`: straight out from the ruin's middle (round the walker's
## side if it stands in that way), or ZERO once we are LURE_OUT past the pad's edge.
static func lure_dir(me: Vector2, centre: Vector2, radius: float, walker: Vector2) -> Vector2:
	var out := me - centre
	if out.length() >= radius + LURE_OUT:
		return Vector2.ZERO
	var dir := out.normalized() if out.length() > 0.01 else Vector2(1, 0)
	var from_w := me - walker
	if from_w.length() > 0.01 and dir.dot(from_w.normalized()) < -0.3:
		# It stands between us and the way out: go out round its side instead.
		dir = (dir + from_w.normalized() * 1.5).normalized()
	return dir


## The Zombai standing over a sack at `at` (within CLEAR_M), nearest first; {} if none.
static func guarding(walkers: Array, at: Vector3) -> Dictionary:
	var best := {}
	var best_d := CLEAR_M
	for w in walkers:
		var d := flat_distance(_wpos(w), at)
		if d < best_d:
			best_d = d
			best = w
	return best


## Why coming to at `at` after falling where the sack lies (`sack_pos`) is wrong, or "": it must
## be dry ground outside any ruin, within COME_TO_FARTHEST of the sack, or at a beach landing
## within COME_TO_LANDING of it.
static func came_to_problem(at: Vector3, sack_pos: Vector3, landings: Array) -> String:
	var d := flat_distance(at, sack_pos)
	if not Ruins.at(at).is_empty():
		return "came to inside %s after the fall" % Ruins.title(Ruins.at(at))
	if Terrain.height(at.x, at.z) < Terrain.water_level():
		return "came to in the water at %s after the fall" % at
	if d <= Sacks.COME_TO_FARTHEST + COME_TO_SLACK:
		return ""
	for l in landings:
		var lp := Vector3((l as Vector2).x, 0.0, (l as Vector2).y)
		if flat_distance(lp, at) <= COME_TO_SLACK and flat_distance(lp, sack_pos) <= Sacks.COME_TO_LANDING + COME_TO_SLACK:
			return ""
	return "came to %.0f m from the sack, past Sacks.COME_TO_FARTHEST (%.0f) and not at a landing near it" % [d, Sacks.COME_TO_FARTHEST]


static func pack_total(items: Dictionary) -> int:
	var n := 0
	for k in items:
		n += int(items[k])
	return n


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func on_finish() -> void:
	if not active:
		return
	if _wait_from >= 0.0:
		sack.waited_secs = snappedf(float(sack.waited_secs) + bot.elapsed - _wait_from, 0.1)
	sack.step = step
	stat("sack", sack)
	stat("detours", detours)
	stat("calls", calls)
	stat("stalls", stalls)
