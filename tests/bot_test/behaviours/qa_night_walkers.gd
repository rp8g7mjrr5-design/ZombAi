extends "res://tests/bot_test/bot_behaviour.gd"
## QA (basics 2, zombie survival): the first night against walkers that rise on their own.
##
## Only active when the bot is started with `--night-walkers` (run_bot_test.py's night phase
## boots a server with `--gloam=1` and a clock offset that puts it at midnight, the way the
## live world runs after dark, and a few bots with `--only-behaviour=qa_night_walkers
## --night-walkers`). The main bot test keeps `--gloam=0` because its gather and persistence
## checks assume a quiet world; this phase is where natural rising meets a group of players.
##
## Each bot walks out of Spawn Meadow to its own post (POST_RADIUS from spawn, past
## Gloam.SAFE_RADIUS, where walkers may rise) and plays like a player caught out at night:
##   - no walker in view: hold the post and throw a light swing at the air every CALL_EVERY
##     seconds (fighting is loud: Gloam.NOISE_RADIUS draws them in);
##   - a walker in s2c_gloam within HUNT_RANGE: walk at the nearest, face it, and throw
##     haymakers (c2s_attack "heavy") once it is in reach, until s2c_gloam_hits says it's down;
##   - caught off guard: the first walker of each login is let in to grab once (or for
##     LET_GRAB_MAX seconds) before the bot swings back, so the grab, the hurt and the fight
##     after it are on the wire every run (a bot that always hits first is never grabbed);
##   - grabbed: s2c_vitals drops (counted); knocked down: the server's line, the bot comes to
##     in Spawn Meadow with full health and walks back out (counted, not a failure).
## Armed (`--armed=<weapon>`, run_bot_test.py seeds that bot's pack with it, held on the hand
## bar): its first swing must be with that weapon. Every bot counts, per weapon it swung
## (s2c_swing names it), its swings, the blows that struck a walker, the walkers those blows
## put down, and the "solo" downs (a walker nobody else struck) with their blows, so the night
## phase can check a crafted weapon puts walkers down in fewer blows than bare hands (qa "armed
## nights"; solo downs are reported only, since bots crowd the same walkers; a knock-down drops
## the pack, so later swings may be bare).
## Worn (`--worn=<uses left>` with `--armed`, Combat 6 "wear in the night skirmish": run_bot_test.py
## saves that bot's weapon cracked, that many landed blows from breaking): the login's s2c_wear
## must already show it cracked (the warning comes before the night, never as the break), the
## break must come as one s2c_wear naming it once its last blow lands, and every swing after the
## break must be bare-handed (the bot fights on; a club swing after its break fails). Counted in
## the "wear" stat for run_bot_test.py's group check.
## Repairs in the lull (`--repair=<item>` with `--worn`, gameplay "repair in the night phase":
## run_bot_test.py also saves that bot's pack with the item cracked and the parts to mend it):
## the login's s2c_wear must show it cracked too. The bot keeps the world clock from
## s2c_world_time, as the client does, and once Gloam.night_round says the wave is over (a lull:
## nothing new rises in the open), it stops hunting, walks back to Spawn Meadow's bench and asks
## for c2s_craft("repair_<item>"), the way a player mends a cracked spear between waves. The
## answer must be a yes, and the s2c_wear that came with it must show the item whole again; a
## refusal for anything but the bench's reach fails. Knocked down first, the sack holds the
## spear and the parts, so it gives up (reported, not failed). Counted in the "repair" stat.
## The walk back at night (basics 2, "the rest of armed nights"): every night bot keeps its own
## sack (s2c_sack, Sacks). Knocked down with droppable things in the pack, it must hear its sack,
## fight on through the wave, and once Gloam.night_round says the wave is over it walks to where
## it fell (before the repair: the sack may hold the spare's wood), opens the sack with
## c2s_place("search") like a ruin crate, must be answered "You take back ...", and its pack must
## grow. The fallen bot (`--fall`, run_bot_test.py seeds its pack with wood and stone and gives
## it one login) stands in a walker's reach without fighting back until it is knocked down once,
## so a fall happens every night run; after that it fights like the rest. Counted in the "sack"
## stat for run_bot_test.py's check.
## Holds its ground (Combat 6, the night skirmish): once the let-in grab is over, every
## SWINGS_PER_DEFENCE haymakers the bot holds its fist and waits (up to DEFEND_WAIT) for the
## walker in front to raise its arms, then meets the grab with the next defence in its own
## rotation (DEFENCES, starting at a place set by its name, so four bots cover all three):
##   - parry: raise the guard PARRY_LEAD before the grab closes (inside Guard.PARRY_WINDOW);
##   - block: raise the guard at once and take the grab on it;
##   - dodge: c2s_dodge straight back, out of the grab's reach.
## Every try ends in what the server said (Gloam's windup_left says when): "parried"
## (s2c_block "parry"), "blocked" (s2c_block with a share off), "dodged" (an answered dodge and
## no health lost), "through" (health lost with nothing on the guard), or "elsewhere" (the grab
## went to someone else, or missed). Counted per defence and against sprinters on their own.
## A parry nobody tried, or a guard or dodge refused for a reason a player could never see, fails.
## Checked here: every walker on the wire has a finite position and a known state, a walker
## we put down leaves s2c_gloam, and walkers rose near this bot at all. run_bot_test.py checks
## the group as a whole (some grabs, some walkers put down) and the server log.

const POST_RADIUS := 55.0
const POST_SLACK := 3.0
const POST_TURN := TAU / 36.0 ## a blocked bearing turns this much at a time (10 degrees)
const POST_TURNS := 36
const WALK_STEP := 0.25 ## metres a step when post_for walks the line (a tick's walk is about 0.3)
const HUNT_RANGE := 45.0
const CALL_EVERY := 4.0
## Swing once the walker's centre is this close: bare-hand reach plus its body, less slack.
const STRIKE_RANGE := 1.6
const SWING_TIMEOUT := 3.0
const LET_GRAB_MAX := 6.0
const STALE_GLOAM := 1.0 ## s2c_gloam comes at 5 Hz; older than this, the view is empty
const GONE_AFTER := 1.0 ## a downed walker may linger in one in-flight s2c_gloam, not longer
## Combat 6: how the bot holds its ground between haymakers.
const DEFENCES := ["parry", "block", "dodge"]
const OUTCOMES := ["parried", "blocked", "dodged", "through", "elsewhere"]
const SWINGS_PER_DEFENCE := 2 ## haymakers between two defences
const DEFEND_WAIT := 3.0 ## seconds to hold for a windup before swinging anyway
const THREAT_RANGE := 2.6 ## a winding-up walker this close may be grabbing us (Gloam reach 2.0-2.1, plus slack)
const PARRY_LEAD := 0.14 ## raise this long before the grab closes (Guard.PARRY_WINDOW is 0.25)
const DODGE_MIN_WINDUP := 0.12 ## too little windup left for a dodge to clear it: don't try
const DEFENCE_SETTLE := 0.5 ## past the windup's end before a try with no answer is settled
const LATE_ANSWER := 1.5 ## an answer this long after a raised try settled still belongs to it (a busy server or a stale windup)
## The walk back: stop this close to the sack (Loot.REACH is 2.5), wait this long for the search's
## answer (Loot.SEARCH_SECONDS is 1.8), and try this many times when nudged off it.
const SACK_REACH := 1.4
## After a "none" (ReachSight, #676: a trunk, a wall or a built piece stands between us and the
## sack) walk right up onto the sack and open it from there.
const SACK_CLOSE := 0.35
const SACK_ANSWER := 6.0
const SACK_TRIES := 3
const FALL_CALL_EVERY := 1.5 ## the fallen bot calls louder and more often, to be found before the wave ends
const SACK_SETTLE := 2.0 ## after a fall, let the come-to's position reach us before walking back
const SACK_RETRY := 1.5 ## between two asks: the server drops a second c2s_place sent too soon
const SACK_GREW_AFTER := 0.5 ## the pack's update follows the search's answer at the end of the tick
## Repair in the lull: stop this close to the bench's centre (Crafting.BENCH_RANGE is 6) and ask.
const REPAIR_REACH := 3.5
const REPAIR_RETRY := 1.5 ## seconds before asking again after a refusal or no answer
const REPAIR_TRIES := 4 ## asks before giving up (each refusal is counted)

var active := false
var _post := Vector2.ZERO
var _walkers: Array = [] ## the last s2c_gloam, from_wire
var _walkers_at := -INF
var _target := -1
var _swinging := false
var _swing_sent_at := 0.0
var _swing_kind := ""
var _next_swing := 0.0
var _hp := -1
var _let_grab := true ## this login's first walker gets one grab in before we swing
var _let_since := -1.0
var _downed_at := {} ## walker id -> bot.elapsed when our blow put it down

var seen := {} ## walker ids seen on the wire
var sprinters := {} ## of those, the sprinters (Combat 5: late waves, protocol v21's kind)
var hunted := 0 ## walkers we went for
var heavies := 0
var calls := 0
var hits := 0 ## our blows that struck a walker
var downs := 0
var grabs := 0
var knockdowns := 0
var refusals := {}
var weapons := {} ## weapon -> {swings, blows, downs}
var armed := "" ## --armed: the weapon this bot was seeded with, "" for bare hands
var worn := 0 ## --worn: landed blows the armed weapon had left when seeded, 0 = not worn
var wear := {"told_cracked": false, "left_at_login": -1.0, "broke": 0, "blows_before_break": 0,
	"swings_after_break": {}} ## the worn bot's story, for run_bot_test.py
var _swing_weapon := Weapons.FISTS ## the weapon of our last s2c_swing
var _swing_secs := 0.0 ## and its length
var _first_swing_checked := false
var _blows_on := {} ## walker id -> {mine, others}: blows heard on it so far
var _since_defence := 0 ## haymakers since our last defence
var _defend_from := -1.0 ## when we began holding for a windup; -1 = not holding
var _defence_turn := 0 ## next index into DEFENCES
var _try := {} ## the defence in progress: {kind, walker, walker_kind, raise_at, raised, settle_at, ...}
var _settled := {} ## the last try settled with its guard up: {kind, walker_kind, outcome, at}, for a late parry
var defence := {} ## defence kind -> {tries, parried, blocked, dodged, through, elsewhere}
var vs_sprinter := {} ## outcome -> n, against sprinters only
var late_parries := 0 ## parries answered after their try settled (counted as parried)
var block_refusals := {}
var dodge_refusals := {}
var repair_item := "" ## --repair: a cracked spare to mend at the bench in the lull, "" for none
var repair := {"told_cracked": false, "left_at_login": -1.0, "lull_at": -1.0, "set_off_at": -1.0,
	"asked": 0, "refused": {}, "repaired_at": -1.0, "left_after": -1.0, "lost": false,
	"walk_secs": -1.0, "lull_secs": 0.0} ## the repair's story, for run_bot_test.py
var _clock_secs := NAN ## the last s2c_world_time
var _clock_at := 0 ## and when it came (msec)
var _repair_waiting := false
var _repair_next := 0.0
var fall := false ## --fall: take the grabs without fighting back until the first knock-down
var sack := {"dropped": 0, "fell_at": -1.0, "lull_secs": 0.0, "set_off_at": -1.0, "walk_secs": -1.0,
	"opened": 0, "refused": {}, "fetched": 0, "fetched_at": -1.0, "grew": 0, "gave_up": false} ## the walk back's story
var _sack := {} ## Sacks.from_wire of our last s2c_sack: {pos, count}, {} for none
var _pack := {}
var _down_pending := false ## knocked down, s2c_sack not heard yet
var _down_at := 0.0
var _droppable_before := false
var _sack_sent_at := -1.0 ## when we asked to open it; -1 = not waiting
var _sack_next := 0.0 ## not before this (bot.elapsed): the settle after a fall, the gap between asks
var _sack_pack_before := 0
var _sack_grow_at := -1.0 ## when to check the pack grew after a take-back; -1 = nothing to check
var _sack_fetched := false ## took back what fit since the last fall (anything left waits for a later trip)
var _repair_best := INF ## our nearest approach to the bench on this walk
var _repair_best_at := 0.0 ## when it last got nearer
var _repair_side_until := -1.0 ## sidestepping something in the way until then


func setup(net: Node) -> void:
	active = bot.args.has("night-walkers")
	if not active:
		return
	armed = str(bot.args.get("armed", ""))
	worn = int(str(bot.args.get("worn", "0"))) if armed != "" else 0
	repair_item = str(bot.args.get("repair", "")) if worn > 0 else ""
	fall = bot.args.has("fall")
	if worn > 0:
		net.wear_changed.connect(_on_wear)
	if repair_item != "":
		net.craft_result.connect(_on_craft_result)
	net.world_time.connect(_on_world_time) # the lull: the repair and the walk back to the sack
	net.sack_changed.connect(_on_sack)
	net.place_result.connect(_on_place_result)
	net.inventory_changed.connect(func(items: Dictionary): _pack = items)
	net.swing_begun.connect(_on_swing)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.vitals_changed.connect(_on_vitals)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
	net.system_message.connect(_on_system)
	net.block_changed.connect(_on_block)
	net.dodged.connect(_on_dodged)
	_defence_turn = first_defence(str(bot.bot_name))


## Where bot `bot_name` stands its watch: its own bearing, POST_RADIUS from spawn. The bot walks
## there in a straight line, so a bearing whose line runs into a solid (Spawn Meadow's bench, a
## trunk or an outcrop since they turned solid, #634) is turned POST_TURN at a time until the walk
## is clear: a bot held at the bench stood 3 m from spawn all night, where nothing may rise
## (main's red run 49393945215, 2026-12-14: all four posts on one bearing, all four "no walker").
static func post_for(bot_name: String) -> Vector2:
	var a := float(hash(bot_name) % 3600) / 3600.0 * TAU
	var sp := Vector2(GameConfig.SPAWN_POINT.x, GameConfig.SPAWN_POINT.z)
	for turn in POST_TURNS:
		var b := a + float(turn) * POST_TURN
		var post := sp + Vector2(cos(b), sin(b)) * POST_RADIUS
		if walk_reaches(sp, post):
			return post
	return sp + Vector2(cos(a), sin(a)) * POST_RADIUS


## Whether a body walking straight from `from` toward `to` (as on_play steers: the flat line to
## the post, pushed out of solids the way the server moves it) gets within POST_SLACK of it.
static func walk_reaches(from: Vector2, to: Vector2) -> bool:
	var p := Vector3(from.x, 0.0, from.y)
	var steps := ceili(from.distance_to(to) / WALK_STEP) * 2
	for i in steps:
		var left := to - Vector2(p.x, p.z)
		if left.length() <= POST_SLACK:
			return true
		var d := left.normalized() * WALK_STEP
		p = MoveSolids.push_out(Vector3(p.x + d.x, p.y, p.z + d.y))
	return to.distance_to(Vector2(p.x, p.z)) <= POST_SLACK


## The nearest walker in `walkers` (from_wire entries) within `radius` of `pos`, or {}.
static func nearest(walkers: Array, pos: Vector2, radius: float) -> Dictionary:
	var best := {}
	var best_d := radius
	for w in walkers:
		var d := pos.distance_to(Vector2(float(w.x), float(w.z)))
		if d <= best_d:
			best = w
			best_d = d
	return best


## Where in DEFENCES bot `bot_name` starts its rotation: by its night number (run_bot_test
## names them *_night1 to *_night4), so the first three bots each open with a different one;
## any other name by its hash. Stable, so a run is repeatable.
static func first_defence(bot_name: String) -> int:
	var n := bot_name.get_slice("_night", 1)
	if bot_name.contains("_night") and n.is_valid_int():
		return (int(n) - 1) % DEFENCES.size()
	return hash(bot_name) % DEFENCES.size()


## The walker in `walkers` (from_wire entries) winding up a grab within THREAT_RANGE of `pos`
## with time left on its windup (the nearest, if several), or {}.
static func threat(walkers: Array, pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := THREAT_RANGE
	for w in walkers:
		if str(w.state) != "grab" or float(w.windup_left) <= 0.0:
			continue
		var d := pos.distance_to(Vector2(float(w.x), float(w.z)))
		if d <= best_d:
			best = w
			best_d = d
	return best


## When to raise the guard for defence `kind` against a grab closing in `windup_left` seconds,
## counted from now: a parry waits until PARRY_LEAD before it closes, a block goes up at once.
static func raise_delay(kind: String, windup_left: float) -> float:
	if kind == "parry":
		return maxf(0.0, windup_left - PARRY_LEAD)
	return 0.0


## What a settled try came to, from what the server said during it (see the header).
static func outcome(parried: bool, blocked: bool, hp_lost: bool, dodge_ok: bool) -> String:
	if parried:
		return "parried"
	if blocked:
		return "blocked"
	if hp_lost:
		return "through"
	if dodge_ok:
		return "dodged"
	return "elsewhere"


## The yaw that faces `to` from `from` (Weapons: forward is (sin yaw, cos yaw)).
static func yaw_to(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return atan2(d.x, d.y)


## Whether `world_seconds` is in a night's lull (Gloam.night_round: a round, not its wave).
static func in_lull(world_seconds: float) -> bool:
	if not is_finite(world_seconds):
		return false
	var r := Gloam.night_round(world_seconds)
	return int(r.round) > 0 and not bool(r.wave)


## Whether a repair refusal is one a player could meet on the way (the bench just out of reach
## as you walk up); any other reason ("missing", "fine", "none", "unknown") is a bug here.
static func repair_refusal_ok(reason: String) -> bool:
	return reason == "bench"


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if not active:
		return
	_repair_waiting = false
	_pack = character.get("inventory", {})
	_sack = {} # a sack still out there comes again as s2c_sack right after the login
	_sack_sent_at = -1.0
	_sack_grow_at = -1.0
	_down_pending = false
	_post = post_for(str(bot.bot_name))
	_walkers = []
	_target = -1
	_swinging = false
	_hp = -1
	_let_grab = true
	_let_since = -1.0
	_next_swing = bot.elapsed + 1.0
	_since_defence = 0
	_defend_from = -1.0
	_try = {}
	_settled = {}


func on_play(delta: float) -> void:
	if not active:
		return
	if repair_item != "" and not is_nan(_clock_secs) and in_lull(WorldClock.extrapolate(_clock_secs, _clock_at, Time.get_ticks_msec())):
		repair.lull_secs = float(repair.lull_secs) + delta # seconds of lull spent playing
	_check_sack(delta)
	var me := Vector2(bot.my_pos.x, bot.my_pos.z)
	if not _try.is_empty():
		_play_defence()
		return
	if _swinging:
		bot.move = Vector2.ZERO
		if bot.elapsed - _swing_sent_at > SWING_TIMEOUT:
			fail("a %s swing never landed" % _swing_kind)
			_swinging = false
		return
	if _sack_due():
		_play_sack(me)
		return
	if _repair_due():
		_play_repair(me)
		return
	var view: Array = _walkers if bot.elapsed - _walkers_at < STALE_GLOAM else []
	var w := nearest(view, me, HUNT_RANGE)
	if w.is_empty():
		_target = -1
		var to_post := _post - me
		if to_post.length() > POST_SLACK:
			bot.move = to_post.normalized()
			bot.yaw = yaw_to(me, _post)
		else:
			bot.move = Vector2.ZERO
			if bot.elapsed >= _next_swing:
				calls += 1
				_swing("light", bot.rng.randf() * TAU)
		return
	if int(w.id) != _target:
		_target = int(w.id)
		hunted += 1
	var at := Vector2(float(w.x), float(w.z))
	var face := yaw_to(me, at)
	bot.yaw = face
	if me.distance_to(at) > STRIKE_RANGE:
		bot.move = (at - me).normalized()
		return
	bot.move = Vector2.ZERO
	if fall and knockdowns == 0:
		return # the fallen bot: stand in its reach and take the grabs, no swing, no guard
	if _let_grab:
		if _let_since < 0.0:
			_let_since = bot.elapsed
		if bot.elapsed - _let_since < LET_GRAB_MAX:
			return
		_let_grab = false
	if _since_defence >= SWINGS_PER_DEFENCE:
		# Hold the fist and wait for its arms to come up, then meet the grab (Combat 6).
		if _defend_from < 0.0:
			_defend_from = bot.elapsed
		var t := threat(view, me)
		if not t.is_empty() and bot.elapsed >= _next_swing and _begin_defence(t, face):
			return
		if bot.elapsed - _defend_from < DEFEND_WAIT:
			return
		_since_defence = 0 # it never wound up: back to swinging
		_defend_from = -1.0
	if bot.elapsed >= _next_swing:
		heavies += 1
		_since_defence += 1
		_swing("heavy", face)


## Whether it is time to go and mend the spare: we carry one, it isn't mended or lost, and the
## clock we were told says the wave is over.
func _repair_due() -> bool:
	if repair_item == "" or float(repair.repaired_at) >= 0.0 or bool(repair.lost):
		return false
	if int(repair.asked) >= REPAIR_TRIES and not _repair_waiting:
		return false
	if is_nan(_clock_secs):
		return false
	if not in_lull(WorldClock.extrapolate(_clock_secs, _clock_at, Time.get_ticks_msec())):
		return false
	if float(repair.lull_at) < 0.0:
		repair.lull_at = bot.elapsed
	return true


## The lull: walk back to Spawn Meadow's bench (walkers don't rise there) and ask for the repair.
func _play_repair(me: Vector2) -> void:
	if float(repair.set_off_at) < 0.0:
		repair.set_off_at = bot.elapsed
		_target = -1
	var bench := Crafting.workbench_xz()
	var gap := me.distance_to(bench)
	if gap > REPAIR_REACH:
		if gap < _repair_best - 0.3:
			_repair_best = gap
			_repair_best_at = bot.elapsed
		elif bot.elapsed - _repair_best_at > 2.0 and bot.elapsed > _repair_side_until:
			# No nearer for 2 s: a prop or a body is in the way. Sidestep round it for a beat.
			_repair_side_until = bot.elapsed + 1.2
			_repair_best_at = bot.elapsed
		var to := (bench - me).normalized()
		bot.move = Vector2(to.y, -to.x) if bot.elapsed < _repair_side_until else to
		bot.yaw = yaw_to(me, bench)
		return
	bot.move = Vector2.ZERO
	if float(repair.walk_secs) < 0.0:
		repair.walk_secs = snappedf(bot.elapsed - float(repair.set_off_at), 0.1)
	if _repair_waiting or bot.elapsed < _repair_next:
		return
	if bot.send_play("c2s_craft", [Wear.repair_id(repair_item)]):
		repair.asked = int(repair.asked) + 1
		_repair_waiting = true
	_repair_next = bot.elapsed + REPAIR_RETRY


func _in_lull_now() -> bool:
	return not is_nan(_clock_secs) and in_lull(WorldClock.extrapolate(_clock_secs, _clock_at, Time.get_ticks_msec()))


## Whether it is time to walk back to our sack: one lies out there, the wave is over, and we
## haven't given up on it.
func _sack_due() -> bool:
	if _sack.is_empty() or bool(sack.gave_up) or _sack_fetched or bot.elapsed < _sack_next and _sack_sent_at < 0.0:
		return false
	return _sack_sent_at >= 0.0 or _in_lull_now()


## Per frame: a knock-down's s2c_sack that never came, lull time with a sack out, and the pack
## growing after a take-back.
func _check_sack(delta: float) -> void:
	if _down_pending and bot.elapsed - _down_at > SACK_ANSWER:
		_down_pending = false
		if _droppable_before:
			fail("no s2c_sack after a knock-down with droppable things in the pack")
	if not _sack.is_empty() and not _sack_fetched and not bool(sack.gave_up) and _in_lull_now():
		sack.lull_secs = float(sack.lull_secs) + delta # seconds of lull with our sack still out
	if _sack_grow_at >= 0.0 and bot.elapsed >= _sack_grow_at:
		_sack_grow_at = -1.0
		if pack_total(_pack) <= _sack_pack_before:
			fail("took back our things but the pack didn't grow (%d before, %d now)" % [_sack_pack_before, pack_total(_pack)])
		else:
			sack.grew = int(sack.grew) + 1


static func pack_total(items: Dictionary) -> int:
	var n := 0
	for k in items:
		n += int(items[k])
	return n


## The lull: walk to where we fell and open the sack, the way a player goes back for it.
func _play_sack(me: Vector2) -> void:
	if float(sack.set_off_at) < 0.0:
		sack.set_off_at = bot.elapsed
		_target = -1
	var p: Vector3 = _sack.pos
	var at := Vector2(p.x, p.z)
	if _sack_sent_at >= 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _sack_sent_at > SACK_ANSWER:
			fail("no answer to opening our sack")
			_sack_sent_at = -1.0
			sack.gave_up = true
		return
	if me.distance_to(at) > (SACK_CLOSE if int(sack.refused.get("none", 0)) > 0 else SACK_REACH):
		bot.move = (at - me).normalized()
		bot.yaw = yaw_to(me, at)
		return
	bot.move = Vector2.ZERO
	if float(sack.walk_secs) < 0.0:
		sack.walk_secs = snappedf(bot.elapsed - float(sack.set_off_at), 0.1)
	if bot.elapsed < _sack_next:
		return
	if int(sack.opened) >= SACK_TRIES:
		fail("couldn't open our sack in %d tries (%s)" % [SACK_TRIES, sack.refused])
		sack.gave_up = true
		return
	if bot.send_play("c2s_place", ["search"]):
		sack.opened = int(sack.opened) + 1
		_sack_sent_at = bot.elapsed
		_sack_next = bot.elapsed + SACK_RETRY
		_sack_pack_before = pack_total(_pack)


## s2c_sack: where our sack lies (and how much is in it), or empty once it is fetched.
func _on_sack(entries: PackedFloat32Array) -> void:
	_sack = Sacks.from_wire(entries)
	if not _down_pending:
		return
	_down_pending = false
	if _sack.is_empty():
		if _droppable_before:
			fail("knocked down with droppable things in the pack, but no sack")
		return
	sack.dropped = int(sack.dropped) + 1
	_sack_fetched = false
	sack.opened = 0
	sack.lull_secs = 0.0 # lull counted since this fall
	sack.fell_at = snappedf(bot.elapsed, 0.1)
	sack.set_off_at = -1.0
	sack.walk_secs = -1.0


## The search's answer, when we asked to open our sack.
func _on_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	if item != "search" or _sack_sent_at < 0.0:
		return
	_sack_sent_at = -1.0
	if not ok:
		sack.refused[reason] = int(sack.refused.get(reason, 0)) + 1
		if reason != "moved" and reason != "none":
			fail("opening our sack was refused: %s %s" % [reason, text])
			sack.gave_up = true
		return # nudged off it, or not quite there: walk up and try again (SACK_TRIES)
	if not text.begins_with("You take back"):
		fail("opening our sack said: %s" % text)
		sack.gave_up = true
		return
	sack.fetched = int(sack.fetched) + 1
	sack.fetched_at = snappedf(bot.elapsed, 0.1)
	_sack_fetched = true
	_sack_grow_at = bot.elapsed + SACK_GREW_AFTER


func _on_world_time(world_seconds: float) -> void:
	_clock_secs = world_seconds
	_clock_at = Time.get_ticks_msec()


## s2c_craft_result for our repair: a yes, or a refusal we can explain.
func _on_craft_result(recipe_id: String, ok: bool, text: String) -> void:
	if recipe_id != Wear.repair_id(repair_item) or not _repair_waiting:
		return
	_repair_waiting = false
	if ok:
		repair.repaired_at = bot.elapsed
		return
	var reason := "bench" if text == Wear.repair_text("bench", {}, repair_item) else text
	repair.refused[reason] = int(repair.refused.get(reason, 0)) + 1
	if not repair_refusal_ok(reason):
		fail("the bench refused to repair our cracked %s: %s" % [repair_item, text])


## Starts the next defence in our rotation against walker `w` (winding up a grab), facing
## `face`. False if this one can't be tried (too little windup left to dodge).
func _begin_defence(w: Dictionary, face: float) -> bool:
	var kind: String = DEFENCES[_defence_turn % DEFENCES.size()]
	var left := float(w.windup_left)
	if kind == "dodge" and left < DODGE_MIN_WINDUP:
		return false
	_defence_turn += 1
	_since_defence = 0
	_defend_from = -1.0
	_try = {"kind": kind, "walker": int(w.id), "walker_kind": str(w.kind), "face": face,
		"raise_at": bot.elapsed + raise_delay(kind, left), "raised": false,
		"settle_at": bot.elapsed + left + DEFENCE_SETTLE, "parried": false, "blocked": false,
		"hp_lost": false, "dodge_ok": false}
	_count(kind, "tries")
	if kind == "dodge":
		bot.send_play("c2s_dodge", [Dodge.heading(Vector2.ZERO, face)])
	_play_defence() # a block goes up this frame, not the next
	return true


## A defence in progress: stand facing the walker, raise the guard on time, settle the try.
func _play_defence() -> void:
	bot.move = Vector2.ZERO
	bot.yaw = float(_try.face)
	if str(_try.kind) != "dodge" and not bool(_try.raised) and bot.elapsed >= float(_try.raise_at):
		_try.raised = true
		bot.send_play("c2s_block", [true])
	if bot.elapsed >= float(_try.settle_at):
		_settle()


## Ends the try in progress: counts what it came to, lowers the guard, back to the fight.
func _settle() -> void:
	if _try.is_empty():
		return
	var o := outcome(bool(_try.parried), bool(_try.blocked), bool(_try.hp_lost), bool(_try.dodge_ok))
	_count(str(_try.kind), o)
	if str(_try.walker_kind) == "sprinter":
		vs_sprinter[o] = int(vs_sprinter.get(o, 0)) + 1
	if bool(_try.raised):
		bot.send_play("c2s_block", [false])
		_settled = {"kind": str(_try.kind), "walker_kind": str(_try.walker_kind), "outcome": o, "at": bot.elapsed}
	else:
		_settled = {}
	_try = {}
	_next_swing = bot.elapsed + 0.1 # a parried walker reels: hit it now


## A parry whose answer came after its try settled (the server was busy, or the windup we
## timed from was a stale s2c_gloam): the try was a parry after all, so move its count there.
func _recount_late_parry() -> void:
	var kind := str(_settled.kind)
	var was := str(_settled.outcome)
	if was != "parried":
		defence[kind][was] = int(defence[kind][was]) - 1
		_count(kind, "parried")
		if str(_settled.walker_kind) == "sprinter":
			vs_sprinter[was] = int(vs_sprinter.get(was, 0)) - 1
			vs_sprinter["parried"] = int(vs_sprinter.get("parried", 0)) + 1
	late_parries += 1
	_settled = {}


## Add one to defence[kind][what].
func _count(kind: String, what: String) -> void:
	if not defence.has(kind):
		defence[kind] = {"tries": 0}
		for o in OUTCOMES:
			defence[kind][o] = 0
	defence[kind][what] = int(defence[kind][what]) + 1


## s2c_block (v18): our guard up, a blow on it, a parry, or a refused raise.
func _on_block(peer: int, raised: bool, blocked: float, reason: String) -> void:
	if peer != bot.my_id:
		return
	if reason == "parry":
		if _try.is_empty() and not _settled.is_empty() and bot.elapsed - float(_settled.at) <= LATE_ANSWER:
			_recount_late_parry()
			return
		if _try.is_empty() or not bool(_try.raised):
			fail("s2c_block said we parried with no guard raised for it")
			return
		_try.parried = true
		_settle()
		return
	if reason == "crush":
		# A brute's slam crushed the guard (Gloam.crushes): still a blow on it, counted as blocked.
		if blocked > 0.0 and not _try.is_empty():
			_try.blocked = true
			_settle()
		return
	if reason != "":
		block_refusals[reason] = int(block_refusals.get(reason, 0)) + 1
		if not reason in ["busy", "dead"]:
			fail("our guard was refused: %s" % reason)
		return
	if raised and blocked > 0.0 and not _try.is_empty():
		_try.blocked = true
		_settle()


## s2c_dodge (v16): our dodge answered, or refused.
func _on_dodged(peer: int, _yaw: float, seconds: float, reason: String) -> void:
	if peer != bot.my_id or _try.is_empty() or str(_try.kind) != "dodge":
		return
	if reason != "":
		dodge_refusals[reason] = int(dodge_refusals.get(reason, 0)) + 1
		if not reason in ["busy", "tired", "winded", "dead"]:
			fail("our dodge was refused: %s" % reason)
		return
	if seconds <= 0.0:
		fail("s2c_dodge said we dodged for %.2f s" % seconds)
		return
	_try.dodge_ok = true


func _swing(kind: String, face: float) -> void:
	bot.yaw = face
	_swinging = true
	_swing_kind = kind
	_swing_sent_at = bot.elapsed
	if not bot.send_play("c2s_attack", [kind, face]):
		_swinging = false
		_next_swing = bot.elapsed + 0.5


func _on_swing(peer: int, weapon: String, _kind: String, seconds: float) -> void:
	if peer != bot.my_id:
		return
	_swing_weapon = weapon
	_swing_secs = seconds
	_tally(weapon, "swings", 1)
	if worn > 0 and int(wear.broke) > 0:
		wear.swings_after_break[weapon] = int(wear.swings_after_break.get(weapon, 0)) + 1
		if weapon == armed:
			fail("swung the %s after it broke" % armed)
	if armed != "" and not _first_swing_checked:
		_first_swing_checked = true
		if weapon != armed:
			fail("armed with a %s, but the first swing was with %s" % [armed, weapon])


## s2c_wear for the worn bot: the first one (the login's) must show the weapon cracked; a
## break names it once, after its last blow.
func _on_wear(left: Dictionary, broke: String) -> void:
	if repair_item != "":
		if float(repair.left_at_login) < 0.0:
			repair.left_at_login = float(left.get(repair_item, 1.0))
			repair.told_cracked = Wear.cracked(float(repair.left_at_login))
			if not repair.told_cracked:
				fail("seeded a cracked %s to repair, but the login told it at %.3f left" % [repair_item, float(repair.left_at_login)])
		elif int(repair.asked) > 0:
			# Every s2c_wear after we asked: the repair's own comes just before its answer.
			repair.left_after = float(left.get(repair_item, 1.0))
	if float(wear.left_at_login) < 0.0 and int(wear.broke) == 0:
		wear.left_at_login = float(left.get(armed, 1.0))
		wear.told_cracked = Wear.cracked(float(wear.left_at_login))
		if not wear.told_cracked:
			fail("seeded %d blows from breaking, but the login told the %s at %.3f left, not cracked" % [worn, armed, float(wear.left_at_login)])
	if broke == "":
		return
	if broke != armed:
		fail("s2c_wear says %s broke; this bot only carried a %s" % [broke, armed])
		return
	wear.broke = int(wear.broke) + 1
	if int(wear.broke) > 1:
		fail("the %s broke %d times" % [armed, int(wear.broke)])
	wear.blows_before_break = int(weapons.get(armed, {}).get("blows", 0))


## Add `n` to weapons[weapon][what].
func _tally(weapon: String, what: String, n: int) -> void:
	if not weapons.has(weapon):
		weapons[weapon] = {"swings": 0, "blows": 0, "downs": 0, "solo_downs": 0, "solo_blows": 0}
	weapons[weapon][what] = int(weapons[weapon][what]) + n


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or not _swinging or kind != _swing_kind:
		return
	_swinging = false
	# The swing's own length (s2c_swing), so a club's slower haymaker isn't pressed again
	# while it is still recovering (it would be refused "busy").
	var secs := _swing_secs if _swing_secs > 0.0 else Weapons.swing_seconds(Weapons.FISTS, kind)
	var recover := _swing_sent_at + secs + 0.1
	_next_swing = recover if kind == "heavy" else bot.elapsed + (FALL_CALL_EVERY if fall and knockdowns == 0 else CALL_EVERY)


func _on_refused(kind: String, reason: String) -> void:
	if not _swinging:
		return
	refusals[reason] = int(refusals.get(reason, 0)) + 1
	_swinging = false
	_next_swing = bot.elapsed + 0.5
	if not reason in ["busy", "tired", "winded"]:
		fail("%s swing refused: %s" % [kind, reason])


func _on_gloam(entries: PackedFloat32Array) -> void:
	_walkers = Gloam.from_wire(entries)
	_walkers_at = bot.elapsed
	for w in _walkers:
		var id := int(w.id)
		seen[id] = true
		if str(w.kind) == "sprinter":
			sprinters[id] = true
		if not (is_finite(float(w.x)) and is_finite(float(w.z))):
			fail("walker %d has a non-finite position on the wire" % id)
		if int(Gloam.STATES.find(str(w.state))) < 0:
			fail("walker %d has an unknown state %s" % [id, str(w.state)])
		if _downed_at.has(id) and bot.elapsed - float(_downed_at[id]) > GONE_AFTER:
			fail("walker %d is still in s2c_gloam after we put it down" % id)
			_downed_at.erase(id)


func _on_struck(peer: int, _kind: String, ids: Array, downed: Array) -> void:
	# Everyone in view hears every blow (s2c_gloam_hits), so each walker's blows are split
	# into ours and others'. A walker we put down that nobody else touched is a "solo" down:
	# its blows say how many this weapon needs, with no help from a friend's fists.
	for id in ids:
		var b: Dictionary = _blows_on.get(int(id), {"mine": 0, "others": 0})
		b["mine" if peer == bot.my_id else "others"] = int(b["mine" if peer == bot.my_id else "others"]) + 1
		_blows_on[int(id)] = b
	if peer != bot.my_id:
		for id in downed:
			_blows_on.erase(int(id))
		return
	for id in downed:
		var b: Dictionary = _blows_on.get(int(id), {"mine": 0, "others": 0})
		_blows_on.erase(int(id))
		if int(b.others) == 0 and int(b.mine) > 0:
			_tally(_swing_weapon, "solo_downs", 1)
			_tally(_swing_weapon, "solo_blows", int(b.mine))
	hits += ids.size()
	if not ids.is_empty():
		_tally(_swing_weapon, "blows", 1)
	if not downed.is_empty():
		_tally(_swing_weapon, "downs", downed.size())
	for id in downed:
		downs += 1
		_downed_at[int(id)] = bot.elapsed
		if int(id) == _target:
			_target = -1


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _hp >= 0 and hp < _hp:
		grabs += 1
		_let_grab = false
		if not _try.is_empty():
			_try.hp_lost = true # a block's share comes as s2c_block right after, which wins
	_hp = hp


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT:
		knockdowns += 1
		_down_pending = true
		_down_at = bot.elapsed
		_droppable_before = not Sacks.pick(_pack).is_empty()
		_sack_sent_at = -1.0 # a search in progress is cut off by the fall
		_sack_next = bot.elapsed + SACK_SETTLE
		if repair_item != "" and float(repair.repaired_at) < 0.0:
			repair.lost = true # the sack holds the spare and its parts now
			_repair_waiting = false
		_target = -1
		# Going down clears a swing still in its windup (server knock-down: s.swing = {}), so
		# no s2c_swing_hits follows it; waiting for one failed CI on PR 728.
		_swinging = false
		if not _try.is_empty():
			_try.hp_lost = true
			_try.raised = false # the server dropped everything when we went down
			_settle()
		_hp = -1 # the full bar that follows is not a heal to judge


func on_finish() -> void:
	if not active:
		return
	stat("seen", seen.size())
	stat("sprinters", sprinters.size())
	stat("hunted", hunted)
	stat("heavies", heavies)
	stat("calls", calls)
	stat("hits", hits)
	stat("downs", downs)
	stat("grabs", grabs)
	stat("knockdowns", knockdowns)
	stat("refusals", refusals)
	stat("weapons", weapons)
	if worn > 0:
		stat("wear", wear)
		if float(wear.left_at_login) < 0.0:
			fail("seeded with a worn %s but never told its wear" % armed)
	if repair_item != "":
		for k in ["lull_secs", "lull_at", "repaired_at"]:
			repair[k] = snappedf(float(repair[k]), 0.1)
		stat("repair", repair)
		if float(repair.left_at_login) < 0.0:
			fail("carried a cracked %s to repair but was never told its wear" % repair_item)
		if float(repair.repaired_at) >= 0.0 and float(repair.left_after) < 1.0:
			fail("the bench said our %s was repaired, but its wear says %.3f left" % [repair_item, float(repair.left_after)])
	stat("defence", defence)
	if fall or int(sack.dropped) > 0:
		sack.lull_secs = snappedf(float(sack.lull_secs), 0.1)
		stat("sack", sack)
	stat("vs_sprinter", vs_sprinter)
	if late_parries > 0:
		stat("late_parries", late_parries)
	stat("block_refusals", block_refusals)
	stat("dodge_refusals", dodge_refusals)
	if armed != "" and not _first_swing_checked:
		fail("armed with a %s but never swung it" % armed)
	if seen.is_empty():
		fail("no walker rose near us all night (post %s)" % _post)
