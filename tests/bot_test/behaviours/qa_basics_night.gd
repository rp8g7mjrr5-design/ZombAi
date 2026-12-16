extends "res://tests/bot_test/behaviours/qa_basics_run.gd"
## QA (the basics first, owner direction 9): the basics run, part 3, the first night. The same
## bot that played the day (qa_basics_run) comes back at dusk and lives through round 1 of the
## night by its own fire.
##
## Only active when the bot is started with `--basics-night`. run_bot_test.run_basics plays it as
## a second leg once the day leg has eaten: the basics server stops, and a new one starts on the
## same save (the bot's character, pack and workbench are kept; a campfire is not saved, so the
## day's fire is gone) with the clock BASICS_DUSK_LEAD seconds before nightfall. The bot logs in
## where it logged out, by its camp, and with only what a player can press:
##   fire    in the dusk it gathers what a campfire takes (wood and stone), walks back to its
##           workbench, makes the campfire there and sets it down lit, facing away from the bench
##           (a bench past BENCH_WALK, after a far hunt: it makes camp again where it stands);
##   night   round 1's wave comes (Gloam.night_round, from s2c_world_time as the client keeps
##           it). The dead never step within Gloam.FIRE_KEEPAWAY of a lit fire, so the bot keeps
##           to its fire and puts down every walker that comes to the ring (FIRE_GUARD of the
##           fire), stepping out to the ring's edge to swing, then back. The step is played once
##           the wave turns to its lull and no walker is left at the fire: alive, by its fire,
##           the ones that came put down.
## Knocked down, the night is lost (qa_basics_run._on_system). A lull that comes with walkers
## still at the fire gets LULL_CLEAR seconds to put them down. A wave where no walker came to the
## fire at all fails too: that night tested nothing.
## Step times are seconds from this leg's login; the harness adds the day leg's "eat" so the
## whole run reads as one list of seconds played (the jump to dusk isn't counted). Whatever the
## day left in hand (the bow, after the hunt), the club comes back into it for the fight.

const NIGHT_STEPS := ["fire", "night"]
const FIRE := "campfire"
const BENCH_STAND := 3.5 ## metres from the bench's centre to stand when making and setting the fire (BENCH_RANGE 6)
## Our bench is the nearest one to where we logged in (the basics world holds only ours). The
## day leg can end far from it: berries picked for the meal, or a hunt and a cook up to
## qa_basics_run.HUNT_REACH off. Within BENCH_WALK we walk back to it; further, we make camp
## again where we stand (a new workbench in hand, then the fire), as a player caught out at dusk would.
const BENCH_WALK := 120.0
const BENCHES_WAIT := 3.0 ## seconds after settling to wait for s2c_benches before deciding there is no bench
const FIRE_HOLD := 2.0 ## with nothing at the ring, stand this close to the fire
## A walker this close to our fire has come for us: it is put down. The dead stop at
## Gloam.FIRE_KEEPAWAY (6 m); the rest is their stopping short and the swing's room.
const FIRE_GUARD := Gloam.FIRE_KEEPAWAY + 3.5
const LULL_CLEAR := 30.0 ## seconds of lull to put down what is still at the fire
## The dead rise Gloam.RISE_MIN to RISE_MAX from you and see only SIGHT_NIGHT at night, so a quiet
## player by a fire can sit out a wave unseen (2026-12-14 local run: three rose, none came). In a
## wave with nothing at the ring, the bot calls them in the way the night phase's bots do: it
## steps CALL_OUT toward the nearest walker it can see and swings at the air every CALL_EVERY
## seconds (a swing is a noise of Gloam.NOISE_RADIUS, hit or miss), then goes back to its fire.
const CALL_OUT := 4.0
const CALL_EVERY := 5.0
## A walker that rose or wandered past NOISE_RADIUS of that step never hears the call (CI
## 2026-12-14: 30 calls, the nearest walker 57.7 m off, none came). So the bot goes out as far as
## it takes to stand CALL_REACH from the nearest one, up to CALL_OUT_MAX from its fire, and
## heads back to the fire as soon as one is within CALL_BACK of it (just past SIGHT_NIGHT): the
## next call, from nearer the fire, pulls it in the rest of the way.
## Out there, one on us (ON_US) is fought where we stand, as by day (_defend); CI's first run of
## this (2026-12-14: came=7, then knocked down) went out to 24 m and turned back at 16 m.
## Calls stop once one has come to the fire: the night is tested, and CI's runs that called all
## wave long (came=7) ended knocked down with the seventh. It holds its fire after that.
## CALL_OUT_MAX was 18 m: main's run on #651 and #652's run (2026-12-14) called 30 times with the
## nearest walker 47.2 m from the fire, 29 m from the bot, past a swing's noise, and none came.
## Out to 28 m a call reaches one 49 m off; _defend still fights one on us where we stand.
## CI kept failing at 28 m all the same (seven runs, 2026-12-14 and 15: seen=4, the nearest
## 47 to 58 m from the fire, 30 calls, none came). The walkers that rise in the first minute
## can't rise within Gloam.ASHORE_RADIUS (40 m) of our landing, by the fire; they fill our cap
## out there and never crumble, so nothing rises nearer all wave. CALL_OUT_MAX is now 45 m, a
## call's reach of a walker 66 m off, still inside its crumble ring.
## A walker that heard us and hunts is slower than our walk (Gloam.NIGHT_SPEED 3.4 against
## 6 m/s): run straight back and it loses us past LOSE_RADIUS on the way. So the bot leads it
## home: it walks to the fire only while the walker is within TOW_GAP, and waits for it
## (facing it) when it falls further behind.
const CALL_REACH := Gloam.NOISE_RADIUS - 4.0
const CALL_OUT_MAX := 45.0
const CALL_BACK := Gloam.SIGHT_NIGHT + 4.0
const TOW_GAP := 8.0

var _camp := Vector3.INF ## where we logged in (where the day leg logged out)
var _benches: Array = [] ## the last s2c_benches, [{id, pos, rot}]
var _bench := {} ## our workbench: the nearest of _benches to _camp
var _stand := Vector3.INF ## where we make and light the fire (bench_stand)
var _faced := false ## turned away from the bench at the stand
var _fire := Vector3.INF ## where our campfire caught
var _placing_at := Vector3.INF ## where the campfire we asked to set down will catch
var _clock_secs := NAN
var _clock_at := 0
var _lull_at := -1.0
var saw_wave := false
var fire_before_wave := false
var came := {} ## walker id -> true: every walker that came within FIRE_GUARD of our lit fire
var downed := {} ## walker id -> true: every walker we put down
var at_fire_left := 0 ## walkers still at the fire when the run ended
var new_camp := false ## our bench was past BENCH_WALK: we made camp again where we stood
var seen := {} ## walker id -> true: every walker on the wire after the fire was lit
var nearest_seen := INF ## the closest any walker came to the fire (flat metres)
var calls := 0 ## swings at the air to call them in
var _next_call := 0.0


func setup(net: Node) -> void:
	active = bot.args.has("basics-night")
	if not active:
		return
	net.gather_begun.connect(_on_begun)
	net.gather_ended.connect(_on_ended)
	net.inventory_changed.connect(_on_inventory)
	net.hands_changed.connect(_on_hands)
	net.craft_result.connect(_on_craft)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.swing_begun.connect(_on_swing)
	net.attack_refused.connect(func(_k, _r): _swing_sent_at = -1.0; _next_swing = bot.elapsed + 0.4)
	net.place_result.connect(_on_place)
	net.system_message.connect(_on_system)
	net.benches_changed.connect(_on_benches)
	net.world_time.connect(_on_world_time)


func on_login(reconnect: bool, character: Dictionary) -> void:
	if not active or reconnect:
		return
	_t0 = bot.elapsed
	_settled_at = bot.elapsed + SETTLE
	_camp = Vector3(float(character.x), float(character.y), float(character.z))
	_pack = (character.get("inventory", {}) as Dictionary).duplicate()
	if not Appearance.is_chosen(character.get("look", {})):
		_stop("came back for the night as a fresh character (no look): the day's save was lost")
		return
	step = "fire"


func on_play(_delta: float) -> void:
	if not active or step == "" or bot.elapsed < _settled_at:
		if active and step != "":
			bot.move = Vector2.ZERO
		return
	_watch_clock()
	match step:
		"fire":
			_play_fire()
		"night":
			_play_night()
		_:
			bot.move = Vector2.ZERO


# --- The fire ---

func _play_fire() -> void:
	if _defend():
		return
	if not _gather_for(short_for(_pack, [FIRE])):
		return
	if _bench.is_empty() and not new_camp:
		_bench = Benches.nearest(_camp, INF, _benches)
		if _bench.is_empty() and bot.elapsed - _t0 < SETTLE + BENCHES_WAIT:
			return # s2c_benches comes with the world state; give it a moment
		new_camp = _bench.is_empty() or flat_distance(_bench.pos, _camp) > BENCH_WALK
		if _bench.is_empty():
			stat("bench_missing", "%d benches on the wire" % _benches.size())
	if new_camp:
		_play_new_camp()
		return
	if _stand == Vector3.INF:
		_stand = bench_stand(_bench.pos, bot.my_pos)
	if _place_tries == 0 and _placing == "" and not _walk_to(_stand, 0.6):
		return # (after a refused spot, _play_place walks on by itself)
	if not _faced:
		# The fire goes in front, the bench behind us; let the turn reach the server first.
		_faced = true
		bot.yaw = away_from(_bench.pos, bot.my_pos)
		_next_place = bot.elapsed + PLACE_SETTLE
	if not _play_craft(FIRE):
		return
	if _placing == "" and _place_sent_at < 0.0 and bot.elapsed >= _next_place:
		_placing_at = Campfires.spot_in_front(bot.my_pos, bot.yaw)
	_play_place(FIRE)


## Our bench is too far off: make camp here, the day's way (qa_basics_run._play_camp), the bench
## first and the fire behind us.
func _play_new_camp() -> void:
	if not _gather_for(camp_short(_pack, placed)):
		return
	for item in CAMP:
		if placed.has(item):
			continue
		if not _play_craft(item):
			return
		if item == FIRE and _placing == "" and _place_sent_at < 0.0 and bot.elapsed >= _next_place:
			_placing_at = Campfires.spot_in_front(bot.my_pos, bot.yaw)
		_play_place(item)
		return


## Where to stand to make and light the fire: BENCH_STAND from the bench's centre on the side
## toward `from` (where we are), so the walk back is short and the fire lands clear of the bench.
static func bench_stand(bench: Vector3, from: Vector3) -> Vector3:
	var d := Vector2(from.x - bench.x, from.z - bench.z)
	if d.length() < 0.01:
		d = Vector2(0.0, 1.0)
	d = d.normalized() * BENCH_STAND
	return Vector3(bench.x + d.x, from.y, bench.z + d.y)


## The yaw that faces straight away from `bench`, standing at `at` (yaw = atan2(x, z)).
static func away_from(bench: Vector3, at: Vector3) -> float:
	return atan2(at.x - bench.x, at.z - bench.z)


func _on_placed(item: String, ok: bool, reason: String) -> void:
	if not active or item != FIRE or not ok:
		super._on_placed(item, ok, reason)
		return
	_place_sent_at = -1.0
	_placing = ""
	placed[item] = true
	_fire = _placing_at if _placing_at != Vector3.INF else Campfires.spot_in_front(bot.my_pos, bot.yaw)
	fire_before_wave = not saw_wave
	_mark("fire")
	step = "night"
	_reset_walk()


# --- The night ---

func _play_night() -> void:
	var lull := in_first_lull(_world_now(), saw_wave)
	var w := _fire_walker()
	if not w.is_empty():
		if _hold(WEAPON): # the club, whatever the day left in hand (the bow is no use at the ring)
			_fight(w)
		else:
			_walk_to(Vector3(float(w.x), bot.my_pos.y, float(w.z)), STRIKE_RANGE) # closing in while it comes to hand
	elif lull:
		_mark("night")
		_finish_run()
		return
	elif saw_wave and came.is_empty():
		_call_them_in()
	else:
		_walk_to(_fire, FIRE_HOLD)
	if lull:
		if _lull_at < 0.0:
			_lull_at = bot.elapsed
		elif bot.elapsed - _lull_at > LULL_CLEAR:
			_stop("%d walker(s) still at the fire %.0f s into the lull" % [_at_fire().size(), LULL_CLEAR])


## Nothing at the ring in the wave: step toward the nearest walker in sight and swing at the air
## (CALL_OUT, CALL_EVERY), or wait by the fire when none is in sight.
func _call_them_in() -> void:
	if _defend():
		return
	var w := _nearest_seen()
	if w.is_empty():
		_walk_to(_fire, FIRE_HOLD)
		return
	var off := Vector2(float(w.x) - _fire.x, float(w.z) - _fire.z)
	var to := off.normalized()
	var out_m := call_out(off.length())
	var me_off := Vector2(bot.my_pos.x - _fire.x, bot.my_pos.z - _fire.z).length()
	if me_off > CALL_OUT + 1.0 and _walker_m(w) <= CALL_BACK:
		# It has heard us and is close: lead it back to the fire, never further ahead than TOW_GAP.
		# Waiting, it calls again when a call is due (one that only drifted near still hears it).
		if _walker_m(w) <= TOW_GAP:
			_walk_to(_fire, FIRE_HOLD)
			return
		bot.move = Vector2.ZERO
		bot.yaw = atan2(float(w.x) - bot.my_pos.x, float(w.z) - bot.my_pos.z)
	else:
		var spot := _fire + Vector3(to.x, 0.0, to.y) * out_m
		if not _walk_to(spot, 0.6):
			return
		bot.yaw = atan2(to.x, to.y)
	if bot.elapsed < _next_call or bot.elapsed < _next_swing or _swing_sent_at > 0.0 or not _hold(WEAPON):
		return
	_next_call = bot.elapsed + CALL_EVERY
	_swing_sent_at = bot.elapsed
	calls += 1
	bot.send_play("c2s_attack", ["light", bot.yaw])


## How far from our fire to stand to call a walker `walker_m` from it: close enough that a swing's
## noise reaches it (CALL_REACH), at least CALL_OUT, and never past CALL_OUT_MAX.
static func call_out(walker_m: float) -> float:
	return clampf(walker_m - CALL_REACH, CALL_OUT, CALL_OUT_MAX)


## The nearest walker to our fire on the wire (any distance), noting every one seen, or {}.
func _nearest_seen() -> Dictionary:
	if bot.elapsed - _walkers_at > STALE_GLOAM:
		return {}
	var best := {}
	var best_d := INF
	for w in _walkers:
		if downed.has(int(w.id)):
			continue
		var d := Vector2(float(w.x) - _fire.x, float(w.z) - _fire.z).length()
		if d < best_d:
			best_d = d
			best = w
	return best


## Whether round 1's wave is over at `world_seconds`: its lull, or any later part of the night,
## once we have seen the wave (a login that only ever saw dusk and then a lull didn't fight it).
static func in_first_lull(world_seconds: float, saw: bool) -> bool:
	if not saw or not is_finite(world_seconds):
		return false
	var r := Gloam.night_round(world_seconds)
	if int(r.round) <= 0:
		return false
	return int(r.round) > 1 or not bool(r.wave)


func _watch_clock() -> void:
	var now := _world_now()
	if not is_finite(now):
		return
	var r := Gloam.night_round(now)
	if int(r.round) >= 1 and bool(r.wave):
		saw_wave = true


func _world_now() -> float:
	if is_nan(_clock_secs):
		return NAN
	return WorldClock.extrapolate(_clock_secs, _clock_at, Time.get_ticks_msec())


## The walkers at our fire (FIRE_GUARD of it), nearest to us first; each is noted as one that came.
func _at_fire() -> Array:
	if _fire == Vector3.INF or bot.elapsed - _walkers_at > STALE_GLOAM:
		return []
	var out: Array = []
	for w in _walkers:
		if downed.has(int(w.id)):
			continue
		if Vector2(float(w.x) - _fire.x, float(w.z) - _fire.z).length() <= FIRE_GUARD:
			came[int(w.id)] = true
			out.append(w)
	out.sort_custom(func(a, b): return _walker_m(a) < _walker_m(b))
	return out


func _fire_walker() -> Dictionary:
	var ws := _at_fire()
	return {} if ws.is_empty() else ws[0]


func _on_gloam(entries: PackedFloat32Array) -> void:
	super._on_gloam(entries)
	if _fire == Vector3.INF:
		return
	for w in _walkers:
		seen[int(w.id)] = true
		nearest_seen = minf(nearest_seen, Vector2(float(w.x) - _fire.x, float(w.z) - _fire.z).length())


func _on_struck(peer: int, _kind: String, walker_ids: Array, down: Array) -> void:
	if peer != int(bot.my_id):
		return
	struck += walker_ids.size()
	for id in down:
		downed[int(id)] = true
	downs += down.size()
	_walkers = _walkers.filter(func(w): return not down.has(int(w.id)))


## s2c_benches can come before the login's answer (the newcomer gets the list with the world
## state), so the list is kept and our bench picked from it when the fire needs it.
func _on_benches(entries: PackedFloat32Array) -> void:
	_benches = Benches.from_wire(entries)
	_bench = {}


func _on_world_time(world_seconds: float) -> void:
	_clock_secs = world_seconds
	_clock_at = Time.get_ticks_msec()


func on_finish() -> void:
	if not active:
		return
	at_fire_left = _at_fire().size()
	stat("steps", times)
	stat("stopped_at", first_night_missing(times))
	stat("why", why)
	stat("gathers", gathers)
	stat("refusals", refusals)
	stat("place_refusals", place_refusals)
	stat("detours", detours)
	stat("swings", swings)
	stat("struck", struck)
	stat("downs", downs)
	stat("came", came.size())
	stat("at_fire_left", at_fire_left)
	stat("saw_wave", saw_wave)
	stat("seen", seen.size())
	stat("nearest_seen", snappedf(nearest_seen, 0.1) if is_finite(nearest_seen) else -1.0)
	stat("calls", calls)
	stat("new_camp", new_camp)
	stat("fire_before_wave", fire_before_wave)
	stat("swung_with", swung_with)
	var missing := first_night_missing(times)
	if missing != "" and why == "":
		fail("the first night never got to %s (playing %s when time ran out; wave seen: %s)" % [missing, step, saw_wave])
	if times.has("night") and came.is_empty():
		fail("no walker came to the fire all through round 1's wave")


## The first of NIGHT_STEPS the night never reached, or "" when it played them all.
static func first_night_missing(done: Dictionary) -> String:
	for s in NIGHT_STEPS:
		if not done.has(s):
			return s
	return ""
