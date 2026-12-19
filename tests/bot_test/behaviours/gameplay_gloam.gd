extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): the Gloam walker. The bot raises one with the hidden /gloam dev
## command, feels it through its health bar, and since protocol v10 sees it on the wire:
## s2c_gloam (the walkers in view, with the grab's windup) and s2c_gloam_hits (our blows).
##
## One bot per run (the one named *_3, in long runs only), once, after the reconnect, when
## gameplay_vitals and gameplay_first_swing are finished with this login and between two of
## gameplay_gather_v3's gathers, borrows itself (bot meta "wildlife_stalking", which the
## gather, swing and vitals behaviours already respect), stands still and:
##   1. /gloam: a walker bound to us rises 7 m in front ("A Zombai rises ...");
##   2. waits for it: it shambles up and grabs, and s2c_vitals drops by exactly one grab
##      (Gloam.grab_damage) within GRAB_WITHIN seconds;
##   3. dodges its next grab (protocol v16): when s2c_gloam shows the arms up again it sends
##      c2s_dodge straight away from where the wire shows the walker (dodge_yaw), hears
##      s2c_dodge naming itself, and the grab closes on air: no health lost within the windup
##      and a little more. A dodge a solid cut short (dodge_walled) that the grab then caught
##      is counted in dodges_walled and tried again on the next grab, up to DODGE_TRIES, not
##      failed; a hurt while the wire puts our walker past its reach wasn't its grab;
##   4. blocks its next grab (protocol v18): sends c2s_block(true) facing it, hears
##      s2c_block naming itself raised, and when the grab lands s2c_vitals drops by only the
##      share the guard lets through (Vitals.BLOCK_SHARE off) and s2c_block names the blow on
##      it; then lowers the guard (c2s_block(false), answered raised false);
##   5. parries its next grab (Combat 2): when s2c_gloam shows the arms up again it raises
##      the guard PARRY_LEAD seconds before the grab closes (inside Guard.PARRY_WINDOW), hears
##      s2c_block name the blow a "parry" with the whole grab as `blocked`, loses no health,
##      and sees the walker reel ("stagger" in s2c_gloam); then lowers the guard. Network
##      timing can miss the window, so up to PARRY_TRIES grabs get a try; all missed fails;
##   6. fights back with bare-handed haymakers, c2s_attack("heavy"), facing it, and asks
##      /gloam status every few swings until the answer is "Your walker N is down."
##      within MAX_SWINGS haymakers.
## On the wire (v10): our walker shows in s2c_gloam while it stands, its arms-up "grab" state
## with time left shows before the grab lands, every haymaker that connects comes back in
## s2c_gloam_hits naming it, the one that puts it down lists it as downed, and it drops out
## of s2c_gloam after that.
## Fighting pays (2026-11-30): this is the first walker the bot puts down in this login, so it
## always leaves a scrap of cloth (Gloam.drops_cloth). Since 2026-12-10 it falls at the
## walker's feet, a step from us (Server.cloth_spot), so once /gloam status says it is down the
## bot presses E, c2s_place("pickup"): s2c_gather_result("cloth", 1) comes within CLOTH_WITHIN
## of the put-down and the next s2c_inventory holds one more cloth. A pack with no room for it
## is counted, not failed. E is pressed again every PICKUP_GAP until the toast comes (main's red
## run 50107632351, 2026-12-17: one press, no toast, no cloth, and no way to tell why): the
## server drops a c2s_place sent within PLAY_REQUEST_GAP of another, and E takes the nearest
## stack, which may not be the cloth. The verdict then says which it was: no cloth ever lay in
## reach on s2c_drops (the rule broke), or it lay there and every press was refused (and why).
## The clumsy dead (2026-12-07): as soon as our walker shows on the wire, the bot types
## "/gloam trip". If the answer is "Zombai N trips." s2c_gloam must show it "trip" with its
## seconds left (no more than Gloam.TRIP_SECONDS), then on its feet again, and only then the
## grab; GRAB_WITHIN allows for the trip. "can't trip now" (it was already reaching for us) is
## counted, not failed.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_3"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 8.0
const QUIET_BEFORE := 35.0 ## no fight this close to the end of the run
const ANSWER_TIMEOUT := 4.0
const GRAB_WITHIN := 12.0 + Gloam.TRIP_SECONDS ## 7 m at 1.8 m/s by day, plus the windup, plus the trip, plus slack
const SWINGS_PER_CHECK := 4
const MAX_SWINGS := 10
const SWING_TIMEOUT := 3.0
const DODGE_WITHIN := 10.0 ## from the first grab to its next windup: recovery, a step, the windup
const DODGE_SETTLE := 0.4 ## past the windup's end before the grab counts as missed
## A dodge whose grab landed anyway (CI 2026-12-18, run 50408997864, on a docs-only PR: "walker
## 9's grab landed through our dodge" after an accepted dodge). The dodge went straight back
## from the /gloam facing, which a walker that came in off that line (round a tree, after its
## trip) can stand behind, and a bench, wall or tree behind us cuts a dash short. So the bot
## now dodges away from where the wire shows the walker, and a dash that covered under this
## share of its distance before the grab caught us counts as walled, not as a failed dodge.
const WALLED_SHARE := 0.5
const DODGE_TRIES := 3 ## grabs we try to dodge before going on to the block, if every dash was walled
const OUT_OF_REACH_SLACK := 0.4 ## metres past the walker's reach (and our radius) a hurt can't be its grab
const BLOCK_WITHIN := 10.0 ## from raising the guard to the walker's next grab landing on it
const PARRY_WITHIN := 10.0 ## from lowering the guard to the next windup we can parry
const PARRY_LEAD := 0.14 ## raise this long before the grab closes (Guard.PARRY_WINDOW is 0.25)
const PARRY_TRIES := 3
const STAGGER_WITHIN := 1.0 ## from the parry to s2c_gloam showing our walker reel
const CLOTH_WITHIN := 3.0 ## from the put-down to the cloth's toast and pack
const PICKUP_GAP := 0.6 ## between two presses of E while no cloth toast came
const CLOTH_NEAR := GroundDrops.REACH + 0.5 ## a cloth on s2c_drops this close counts as ours
## The fight aims each haymaker at where the wire last showed our walker (CI 2026-12-15, run
## 49487764254: ten haymakers swung down the /gloam line missed a walker 1.5 m off it, as
## bare hands sweep only Weapons "arc" 70 degrees), and steps in when it stands past reach.
const IN_REACH_SLACK := 0.15 ## step in when the wire puts it further than reach + radius - this
const STEP_LIMIT := 4.0 ## seconds of stepping in before the fight counts as skipped

enum Step { WAIT, SUMMON, GRAB, DODGE, BLOCK, PARRY, FIGHT, STATUS, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0 ## the yaw we hold from /gloam to the end of the fight
var _hp := -1
var _summoned_at := 0.0
var _swinging := false
var _swing_sent_at := 0.0
var _since_check := 0
var _step_from := -1.0 ## when we began stepping in toward our walker; -1 = not stepping
var stepped_in := 0 ## times the fight walked up to our walker before a haymaker
var laid_to_rest := 0 ## "/gloam rest" sent because we gave up with our walker still standing
var summoned := 0
var grabs := 0
var swings := 0
var downs := 0
var skipped := 0
var stuck := 0 ## GRAB_WITHIN ran out with the walker never near us (counted, not failed)
var _grab_closest := INF ## our walker's nearest approach on the wire before its first grab
var refusals := {}
var wire_seen := 0 ## s2c_gloam sends naming our walker
var windup_seen := false ## our walker's "grab" state with time left, before the grab landed
var wire_hits := 0 ## s2c_gloam_hits naming our walker for our blows
var wire_downed := false
var _down_at := -1.0
var _dodge_from := 0.0 ## when the DODGE step began (the first grab)
var _dodge_sent_at := -1.0
var _dodge_clear_at := -1.0 ## the raised grab has closed by then
var dodges := 0 ## s2c_dodge naming us, ours
var dodge_refusals := {}
var grabs_dodged := 0
var dodges_walled := 0 ## dodges a solid cut short that the grab still caught: counted, not failed
var other_hurts := 0 ## health lost in the dodge while the wire put our walker past its reach
var _dodge_pos := Vector2.INF ## where we stood when we sent the dodge
var _block_from := -1.0 ## when we raised the guard
var guard_up_seen := false ## s2c_block naming us raised, for our raise
var guard_down_seen := false ## and lowered, for our lower
var grabs_blocked := 0 ## grabs that came through the guard at its share
var blocked_wire := 0 ## s2c_block naming a blow on our guard
var block_refusals := {}
var _parry_from := -1.0 ## when the PARRY step began (or its last try ended)
var _parry_raise_at := -1.0 ## when to raise for the windup we saw; -1 = none seen yet
var _parry_raised := false
var _parried_at := -1.0 ## s2c_block said "parry"; watching for the stagger since
var parry_tries := 0
var parries := 0 ## s2c_block "parry" naming us, with no health lost
var parry_misses := 0 ## a try whose grab came through as a block or a full grab
var parry_stagger_seen := false
var parry_shoved_m := 0.0 ## how far the wire showed our walker rocked back from us by the first parry
var _seen_at := Vector2.INF ## our walker on the wire, last we saw it
var _parry_from_pos := Vector2.INF ## where it stood on the wire when the first parry landed
var _inv := {} ## the last s2c_inventory
var _trip_sent := false
var trip_said := false ## "Zombai N trips."
var trip_refused := 0 ## "can't trip now"
var trip_wire := false ## s2c_gloam showed it "trip" with time left
var trip_up := false ## ... and later back on its feet
var trip_grabbed_down := false
var _cloth_before := -1 ## cloth in the pack when our walker went down; -1 = not watching
var cloth_toasts := 0
var cloth_pickups := 0
var cloth_in_pack := false
var cloth_no_room := 0
var cloth_on_ground := false ## the last s2c_drops held a cloth in reach when no toast came
var _drops: Array = [] ## the last s2c_drops (GroundDrops.from_wire)
var _next_pickup_at := -1.0 ## when to press E again; -1 = not pressing
var _pickup_refusals: Array = [] ## s2c_place_result("pickup") reasons while waiting for the cloth


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.vitals_changed.connect(_on_vitals)
	net.swing_landed.connect(_on_landed)
	net.attack_refused.connect(_on_refused)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_gloam_struck)
	net.dodged.connect(_on_dodged)
	net.block_changed.connect(_on_block)
	net.gather_result.connect(_on_gather_result)
	net.inventory_changed.connect(_on_inventory)
	net.drops_changed.connect(_on_drops)
	net.place_result.connect(_on_place_result)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_hp = -1
	_next_pickup_at = -1.0
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1 # logged out mid-fight: the walker crumbled with us
		_release(Step.DONE, false)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.SUMMON
		_sent_at = -1.0
		_next_at = bot.elapsed + LOGIN_SETTLE


func _behaviour(behaviour_name: String) -> Object:
	for b in bot.behaviours:
		if b.name == behaviour_name:
			return b
	return null


## The other checks on this bot are done with this login, so a walker's grab can't upset them.
func _others_done() -> bool:
	var v = _behaviour("gameplay_vitals")
	if v != null and int(v._step) != int(v.Step.DONE):
		return false
	var f = _behaviour("gameplay_first_swing")
	if f != null and int(f._step) != int(f.Step.LANDED) and int(f._step) != int(f.Step.WAIT):
		return false
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


## `rest`: when we give up with our walker still standing, lay it to rest ("/gloam rest"), or
## it stays bound to us and every later /gloam rig on this bot is answered with its status
## line, not its own (CI 2026-12-15: gameplay_falter, gameplay_risen and gameplay_feeding all
## failed with "no answer" behind one failed fight).
func _release(next: Step, rest: bool = true) -> void:
	if rest and next == Step.DONE and _walker >= 0 and _down_at < 0.0 \
			and not _step in [Step.WAIT, Step.SUMMON, Step.DONE]:
		laid_to_rest += 1
		bot.send_command("/gloam rest")
	_step_from = -1.0
	_step = next
	_sent_at = -1.0
	_swinging = false
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _parried_at >= 0.0 and not parry_stagger_seen and bot.elapsed - _parried_at > STAGGER_WITHIN:
		fail("walker %d never reeled after our parry" % _walker)
		_parried_at = -1.0
	if _next_pickup_at >= 0.0 and cloth_toasts == 0 and bot.elapsed >= _next_pickup_at:
		_press_pickup()
	if _cloth_before >= 0 and _down_at >= 0.0 and bot.elapsed - _down_at > CLOTH_WITHIN:
		_next_pickup_at = -1.0
		cloth_on_ground = cloth_toasts == 0 and cloth_near(_drops, bot.my_pos)
		if cloth_toasts == 0 and PackGrid.room_for(_inv, [], Gloam.CLOTH_ITEM) <= 0:
			cloth_no_room += 1
		elif cloth_toasts == 0 and not cloth_on_ground:
			fail("walker %d went down and left no cloth (the first in a login always does)" % _walker)
		elif cloth_toasts == 0:
			fail("walker %d's cloth lay in reach but %d presses of E never took it (refused: %s)" \
				% [_walker, cloth_pickups, _pickup_refusals])
		elif not cloth_in_pack:
			fail("the cloth toast came but the pack never held it")
		_cloth_before = -1
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.SUMMON or _sent_at >= 0.0:
		# Stand and keep facing the way we faced at /gloam: the walker rose on that line and
		# comes straight down it (the bot's wander turns yaw every few seconds otherwise).
		bot.move = Vector2.ZERO
		if (_step == Step.BLOCK or _step == Step.PARRY) and _seen_at.is_finite():
			# A guard only covers the front (Guard.covers): turn it to the walker as a player
			# would. Since the dodge heads away from the walker, not back along _face (#720), the
			# walker could close from the side, and a grab there went through the raised guard
			# for full damage (CI 2026-12-19, run 50510833027: "a grab on our guard took 15").
			_face = haymaker_yaw(Vector2(bot.my_pos.x, bot.my_pos.z), _seen_at, _face)
		bot.yaw = _face
	match _step:
		Step.SUMMON:
			if bot.elapsed < _next_at:
				return
			if _sent_at < 0.0:
				if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
					skipped += 1
					_release(Step.DONE)
					return
				if bot.get_meta("wildlife_stalking", false) or not _others_done() or _hp < 0 or not clear_of_fires():
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				bot.move = Vector2.ZERO
				_face = bot.yaw
				heal_for_fight() # start the fight whole, whatever the run did before
				_send("/gloam")
			elif bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam")
				_release(Step.DONE)
		Step.DODGE:
			if _dodge_clear_at >= 0.0 and bot.elapsed >= _dodge_clear_at:
				grabs_dodged += 1 # no health lost while it closed: on air
				_start_block()
			elif _dodge_sent_at < 0.0 and bot.elapsed - _dodge_from > DODGE_WITHIN:
				fail("walker %d never raised its arms again to dodge" % _walker)
				_step = Step.FIGHT
				_next_at = bot.elapsed + 0.2
			elif _dodge_sent_at >= 0.0 and _dodge_clear_at < 0.0 and bot.elapsed - _dodge_sent_at > ANSWER_TIMEOUT:
				fail("no s2c_dodge for our dodge")
				_step = Step.FIGHT
				_next_at = bot.elapsed + 0.2
		Step.PARRY:
			if _parry_raise_at >= 0.0 and not _parry_raised and bot.elapsed >= _parry_raise_at:
				_parry_raised = true
				parry_tries += 1
				bot.send_play("c2s_block", [true])
			elif _parry_raise_at < 0.0 and bot.elapsed - _parry_from > PARRY_WITHIN:
				fail("walker %d never raised its arms again to parry" % _walker)
				_lower_guard()
			elif _parry_raised and bot.elapsed - _parry_raise_at > ANSWER_TIMEOUT:
				fail("the grab we raised our guard for never landed")
				_lower_guard()
		Step.BLOCK:
			if bot.elapsed - _block_from > BLOCK_WITHIN:
				fail("walker %d never grabbed our guard in %.0f s" % [_walker, BLOCK_WITHIN])
				_lower_guard()
		Step.GRAB:
			if bot.elapsed - _summoned_at > GRAB_WITHIN:
				if _grab_closest > Gloam.GRAB_START + 1.0:
					# It never reached us (CI 2026-12-09): something in the world stood between.
					# Nothing after the grab was tested, so this is counted, not failed.
					stuck += 1
					skipped += 1
				else:
					fail("walker %d came within %.1f m but never grabbed us in %.0f s" % [_walker, _grab_closest, GRAB_WITHIN])
				_release(Step.DONE)
		Step.FIGHT:
			if _swinging:
				if bot.elapsed - _swing_sent_at > SWING_TIMEOUT:
					fail("a haymaker at walker %d never landed" % _walker)
					_release(Step.DONE)
				return
			if bot.elapsed < _next_at:
				return
			if _since_check >= SWINGS_PER_CHECK or swings >= MAX_SWINGS:
				_since_check = 0
				_step_from = -1.0
				_step = Step.STATUS
				_send("/gloam status")
				return
			if _seen_at.is_finite():
				var me := Vector2(bot.my_pos.x, bot.my_pos.z)
				_face = haymaker_yaw(me, _seen_at, _face)
				bot.yaw = _face
				if past_reach(me, _seen_at):
					var to := _seen_at - me
					# Past reach (a dodge, a shove or its own step took it off): walk up first.
					if _step_from < 0.0:
						_step_from = bot.elapsed
						stepped_in += 1
					elif bot.elapsed - _step_from > STEP_LIMIT:
						skipped += 1 # never got back to it: the fight wasn't tested, counted
						_release(Step.DONE)
						return
					bot.move = to.normalized()
					return
			_step_from = -1.0
			_swinging = true
			_swing_sent_at = bot.elapsed
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.STATUS:
			if _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
				fail("no answer to /gloam status")
				_release(Step.DONE)


## The yaw that puts our walker, last seen at `seen`, in the middle of a haymaker's arc from
## `me`; `fallback` when it stands on top of us (any facing hits it there, Weapons.in_swing).
static func haymaker_yaw(me: Vector2, seen: Vector2, fallback: float) -> float:
	var to := seen - me
	return atan2(to.x, to.y) if to.length() > 0.3 else fallback


## Whether a guard held at `yaw` from `me` covers our walker last seen at `seen` (Guard.covers;
## unknown when the wire hasn't shown it).
static func guard_faces(yaw: float, me: Vector3, seen: Vector2) -> bool:
	return seen.is_finite() and Guard.covers(yaw, me, Vector3(seen.x, me.y, seen.y))


## True when our walker at `seen` stands too far from `me` for a bare-handed haymaker to land.
static func past_reach(me: Vector2, seen: Vector2) -> bool:
	return me.distance_to(seen) > Weapons.reach(Weapons.FISTS, "heavy") + Gloam.radius("walker") - IN_REACH_SLACK


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0 # until it actually goes out of the queue
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _walker >= 0 and text == "Zombai %d trips." % _walker:
		trip_said = true
		return
	if _walker >= 0 and text.begins_with("Zombai %d can't trip now" % _walker):
		trip_refused += 1
		return
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if _step == Step.SUMMON:
		if not text.begins_with("A Zombai rises"):
			return
		var at := text.rfind("walker ")
		_walker = int(text.substr(at + 7).trim_suffix(")."))
		summoned += 1
		_summoned_at = bot.elapsed
		_grab_closest = INF
		_sent_at = -1.0
		_step = Step.GRAB
	elif _step == Step.STATUS:
		if text == "Your walker %d is down." % _walker:
			downs += 1
			if _cloth_before < 0 and cloth_toasts == 0:
				_cloth_before = Inventory.count(_inv, Gloam.CLOTH_ITEM)
			_down_at = bot.elapsed
			if cloth_toasts == 0:
				_press_pickup() # its cloth lies a step away
			_release(Step.DONE)
		elif text.begins_with("Zombai %d:" % _walker):
			_sent_at = -1.0
			if swings >= MAX_SWINGS:
				fail("walker %d still standing after %d haymakers: %s" % [_walker, swings, text])
				_release(Step.DONE)
				return
			_step = Step.FIGHT
			_next_at = bot.elapsed + 0.2
		elif text.begins_with("No walker"):
			fail("walker %d vanished without going down" % _walker)
			_release(Step.DONE)


func _on_vitals(hp: int, _max_hp: int, _stamina: int, _max_stamina: int) -> void:
	if _step == Step.GRAB and _hp >= 0 and hp < _hp:
		if trip_wire and not trip_up:
			trip_grabbed_down = true
			fail("walker %d grabbed us while it lay tripped" % _walker)
		var drop := _hp - hp
		if absf(float(drop) - Gloam.grab_damage("walker")) > 1.0:
			fail("a grab took %d health, not %d" % [drop, roundi(Gloam.grab_damage("walker"))])
		grabs += 1
		_step = Step.DODGE
		_dodge_from = bot.elapsed
	elif _step == Step.DODGE and _hp >= 0 and hp < _hp:
		var me := Vector2(bot.my_pos.x, bot.my_pos.z)
		if _dodge_sent_at >= 0.0 and _seen_at.is_finite() and out_of_its_reach(me, _seen_at):
			other_hurts += 1 # not our walker's grab (another of the dead, the cold): the dodge stands
		elif _dodge_sent_at >= 0.0 and dodge_walled(_dodge_pos, me):
			grabs += 1
			dodges_walled += 1
			if dodges_walled < DODGE_TRIES:
				_rearm_dodge() # something behind us held the dash: try the next grab
			else:
				_start_block() # never room to dodge here: the rest of the fight is still tested
		else:
			grabs += 1
			if _dodge_sent_at >= 0.0:
				fail("walker %d's grab landed through our dodge (it moved us %.1f m, walker %.1f m off)"
					% [_walker, me.distance_to(_dodge_pos), me.distance_to(_seen_at)])
			_step = Step.FIGHT
			_next_at = bot.elapsed + 0.2
	elif _step == Step.BLOCK and _hp >= 0 and hp < _hp:
		grabs += 1
		var drop := _hp - hp
		var through := Gloam.grab_damage("walker") * (1.0 - Vitals.BLOCK_SHARE)
		if not guard_up_seen:
			fail("walker %d grabbed before s2c_block said our guard was up" % _walker)
		elif absf(float(drop) - through) > 1.0:
			fail("a grab on our guard took %d health, not about %.1f (walker %s our guard's front)"
				% [drop, through, "inside" if guard_faces(bot.yaw, bot.my_pos, _seen_at) else "outside"])
		else:
			grabs_blocked += 1
		_lower_guard()
		_step = Step.PARRY
		_parry_from = bot.elapsed
		_parry_raise_at = -1.0
		_parry_raised = false
	elif _step == Step.PARRY and _hp >= 0 and hp < _hp:
		grabs += 1 # a try that missed the window: a block's share, or the whole grab if late
		parry_misses += 1
		_lower_guard()
		if parry_tries >= PARRY_TRIES:
			fail("%d tries to parry walker %d all missed the window" % [parry_tries, _walker])
		else:
			_step = Step.PARRY
			_parry_from = bot.elapsed
			_parry_raise_at = -1.0
			_parry_raised = false
	elif _step == Step.FIGHT or _step == Step.STATUS:
		if hp < _hp:
			grabs += 1
	_hp = hp


func _lower_guard() -> void:
	bot.send_play("c2s_block", [false])
	_step = Step.FIGHT
	_next_at = bot.elapsed + 0.3


## s2c_block (v18): our raise answered, a blow on our guard, our lower answered.
func _on_block(peer: int, raised: bool, blocked: float, reason: String) -> void:
	if peer != bot.my_id or _block_from < 0.0:
		return
	if reason == "parry":
		if _step != Step.PARRY or not _parry_raised:
			fail("s2c_block said we parried walker %d without trying" % _walker)
			return
		if absf(blocked - Gloam.grab_damage("walker")) > 0.01:
			fail("s2c_block said the parry took %.2f off a grab" % blocked)
		parries += 1
		_parried_at = bot.elapsed
		if parries == 1:
			_parry_from_pos = _seen_at
		_lower_guard() # on to the fight while it reels
		return
	if reason != "":
		block_refusals[reason] = int(block_refusals.get(reason, 0)) + 1
		fail("our guard against walker %d was refused: %s" % [_walker, reason])
		return
	if blocked > 0.0:
		blocked_wire += 1
		if absf(blocked - Gloam.grab_damage("walker") * Vitals.BLOCK_SHARE) > 0.01:
			fail("s2c_block said the guard took %.2f off a grab" % blocked)
	elif raised:
		guard_up_seen = true
	else:
		guard_down_seen = true


func _on_landed(peer: int, kind: String, _ids: Array) -> void:
	if peer != bot.my_id or not _swinging or kind != "heavy":
		return
	_swinging = false
	swings += 1
	_since_check += 1
	# Recovery: the swing is done Weapons.swing_seconds after the press.
	_next_at = _swing_sent_at + Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.1


func _on_refused(kind: String, reason: String) -> void:
	if not _swinging:
		return
	refusals[reason] = int(refusals.get(reason, 0)) + 1
	_swinging = false
	if reason in ["busy", "tired", "winded", "gathering"]:
		_next_at = bot.elapsed + 0.5
	else:
		fail("%s swing at walker %d refused %s" % [kind, _walker, reason])
		_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) != _walker:
			continue
		wire_seen += 1
		_seen_at = Vector2(float(w.x), float(w.z))
		if _step == Step.GRAB:
			_grab_closest = minf(_grab_closest, _seen_at.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z)))
		if _step == Step.GRAB and not _trip_sent:
			_trip_sent = true
			bot.send_command("/gloam trip")
		if str(w.state) == "trip":
			if float(w.windup_left) <= 0.0 or float(w.windup_left) > Gloam.TRIP_SECONDS + 0.01:
				fail("walker %d's trip came with %.2f s left" % [_walker, float(w.windup_left)])
			trip_wire = true
		elif trip_wire and not trip_up:
			trip_up = true
		if _down_at >= 0.0 and bot.elapsed - _down_at > 1.0:
			fail("walker %d is still in s2c_gloam after it went down" % _walker)
			_down_at = -1.0
		if str(w.state) == "grab" and float(w.windup_left) > 0.0 and _step == Step.GRAB:
			windup_seen = true
		if _parried_at >= 0.0 and str(w.state) == "stagger":
			parry_stagger_seen = true
			if _parry_from_pos.is_finite() and bot.elapsed - _parried_at <= Gloam.PARRY_STAGGER:
				var me := Vector2(bot.my_pos.x, bot.my_pos.z)
				parry_shoved_m = maxf(parry_shoved_m, _seen_at.distance_to(me) - _parry_from_pos.distance_to(me))
		if str(w.state) == "grab" and float(w.windup_left) > PARRY_LEAD + 0.05 and _step == Step.PARRY and _parry_raise_at < 0.0:
			_parry_raise_at = bot.elapsed + float(w.windup_left) - PARRY_LEAD
		if str(w.state) == "grab" and float(w.windup_left) > 0.15 and _step == Step.DODGE and _dodge_sent_at < 0.0:
			_dodge_sent_at = bot.elapsed
			_dodge_clear_at = -1.0
			_pending_windup = float(w.windup_left)
			_dodge_pos = Vector2(bot.my_pos.x, bot.my_pos.z)
			bot.send_play("c2s_dodge", [dodge_yaw(_dodge_pos, _seen_at, _face)])


var _pending_windup := 0.0


func _start_block() -> void:
	_step = Step.BLOCK
	_block_from = bot.elapsed
	bot.send_play("c2s_block", [true])


func _rearm_dodge() -> void:
	_dodge_from = bot.elapsed
	_dodge_sent_at = -1.0
	_dodge_clear_at = -1.0


## The yaw of a dodge from `me` straight away from our walker at `seen` (as a player backs off
## the arms they see): `face`'s back when the wire hasn't shown it or it stands on top of us.
static func dodge_yaw(me: Vector2, seen: Vector2, face: float) -> float:
	if not seen.is_finite():
		return Dodge.heading(Vector2.ZERO, face)
	var away := me - seen
	return Dodge.heading(away.normalized() if away.length() > 0.3 else Vector2.ZERO, face)


## Whether a dodge sent at `from` that has us at `now_at` when the grab lands was cut short by
## a solid: it covered under WALLED_SHARE of the shortest dodge's distance.
static func dodge_walled(from: Vector2, now_at: Vector2) -> bool:
	if not from.is_finite() or not now_at.is_finite():
		return false
	var shortest: float = INF
	for k in Dodge.KINDS:
		shortest = minf(shortest, float(Dodge.KINDS[k].distance))
	return from.distance_to(now_at) < shortest * WALLED_SHARE


## Whether our walker at `seen` stands too far from `me` for its grab to have reached us.
static func out_of_its_reach(me: Vector2, seen: Vector2) -> bool:
	return me.distance_to(seen) > Gloam.blow_reach("walker") + OUT_OF_REACH_SLACK


func _on_dodged(peer: int, _yaw: float, seconds: float, reason: String) -> void:
	if peer != bot.my_id or _step != Step.DODGE or _dodge_sent_at < 0.0 or _dodge_clear_at >= 0.0:
		return
	if reason != "":
		dodge_refusals[reason] = int(dodge_refusals.get(reason, 0)) + 1
		fail("our dodge from walker %d was refused: %s" % [_walker, reason])
		_step = Step.FIGHT
		_next_at = bot.elapsed + 0.2
		return
	dodges += 1
	if seconds <= 0.0:
		fail("s2c_dodge said we dodged for %.2f s" % seconds)
	_dodge_clear_at = _dodge_sent_at + _pending_windup + DODGE_SETTLE


func _on_gloam_struck(peer: int, _kind: String, ids: Array, downed: Array) -> void:
	if peer != bot.my_id or _walker < 0 or not (_walker in ids):
		return
	wire_hits += 1
	if _walker in downed:
		wire_downed = true


## The cloth comes with E: the pickup's haul toast, after /gloam status says the walker is
## down, and the pack (s2c_inventory) follows at the end of that tick.
func _on_gather_result(item: String, count: int) -> void:
	if item != Gloam.CLOTH_ITEM or _walker < 0 or not (_step in [Step.FIGHT, Step.STATUS] or wire_downed or _down_at >= 0.0):
		return
	if count != 1:
		fail("a walker left %d cloth, not 1" % count)
	cloth_toasts += 1
	_next_pickup_at = -1.0
	if _cloth_before < 0:
		_cloth_before = Inventory.count(_inv, Gloam.CLOTH_ITEM)


## E: c2s_place("pickup"), and again PICKUP_GAP later until the cloth's toast comes.
func _press_pickup() -> void:
	bot.send_play("c2s_place", ["pickup"])
	cloth_pickups += 1
	_next_pickup_at = bot.elapsed + PICKUP_GAP


## s2c_drops comes in the tick of the put-down, before /gloam status answers, so keep the last.
func _on_drops(entries: PackedFloat32Array) -> void:
	_drops = GroundDrops.from_wire(entries)


## Whether the last s2c_drops held a cloth within `near` (flat) of `me`.
static func cloth_near(drops: Array, me: Vector3, near: float = CLOTH_NEAR) -> bool:
	for d in drops:
		var p: Vector3 = d.pos
		if str(d.item) == Gloam.CLOTH_ITEM and Vector2(p.x - me.x, p.z - me.z).length() <= near:
			return true
	return false


func _on_place_result(item: String, ok: bool, reason: String, _text: String) -> void:
	if item == "pickup" and not ok and _next_pickup_at >= 0.0 and cloth_toasts == 0:
		_pickup_refusals.append(reason)


func _on_inventory(items: Dictionary) -> void:
	_inv = items
	if cloth_toasts > 0 and _cloth_before >= 0 and Inventory.count(items, Gloam.CLOTH_ITEM) > _cloth_before:
		cloth_in_pack = true


func on_finish() -> void:
	if trip_said and not trip_wire and grabs > 0:
		fail("walker %d tripped but s2c_gloam never showed it down" % _walker)
	if trip_wire and not trip_up and grabs > 0:
		fail("walker %d never got up from its trip" % _walker)
	stat("trip_said", trip_said)
	stat("trip_refused", trip_refused)
	stat("trip_wire", trip_wire)
	stat("trip_up", trip_up)
	stat("cloth_pickups", cloth_pickups)
	stat("cloth_toasts", cloth_toasts)
	stat("cloth_in_pack", cloth_in_pack)
	stat("cloth_no_room", cloth_no_room)
	stat("cloth_on_ground", cloth_on_ground)
	stat("summoned", summoned)
	stat("grabs", grabs)
	stat("swings", swings)
	stat("downs", downs)
	stat("skipped", skipped)
	stat("stuck", stuck)
	stat("refusals", refusals)
	stat("stepped_in", stepped_in)
	stat("laid_to_rest", laid_to_rest)
	stat("wire_seen", wire_seen)
	stat("dodges", dodges)
	stat("grabs_dodged", grabs_dodged)
	stat("dodge_refusals", dodge_refusals)
	stat("dodges_walled", dodges_walled)
	stat("other_hurts", other_hurts)
	stat("grabs_blocked", grabs_blocked)
	stat("blocked_wire", blocked_wire)
	stat("guard_up_seen", guard_up_seen)
	stat("guard_down_seen", guard_down_seen)
	stat("block_refusals", block_refusals)
	stat("parry_tries", parry_tries)
	stat("parries", parries)
	stat("parry_misses", parry_misses)
	stat("parry_stagger_seen", parry_stagger_seen)
	stat("parry_shoved_m", snappedf(parry_shoved_m, 0.01))
	if parry_stagger_seen and _parry_from_pos.is_finite() and parry_shoved_m < Gloam.PARRY_SHOVE * 0.12:
		fail("walker %d reeled from our parry but was only rocked back %.2f m" % [_walker, parry_shoved_m])
	stat("windup_seen", windup_seen)
	stat("wire_hits", wire_hits)
	stat("wire_downed", wire_downed)
	if summoned > 0 and wire_seen == 0:
		fail("walker %d never showed in s2c_gloam" % _walker)
	if grabs > 0 and summoned > 0 and not windup_seen:
		fail("walker %d grabbed us without its windup ever showing in s2c_gloam" % _walker)
	if downs > 0 and (wire_hits == 0 or not wire_downed):
		fail("walker %d went down but s2c_gloam_hits said hits=%d downed=%s" % [_walker, wire_hits, wire_downed])
	if _me and summoned > 0 and grabs > 0 and skipped == 0 and grabs_dodged == 0 and dodges_walled < DODGE_TRIES:
		fail("never dodged walker %d's grab" % _walker)
	if _me and summoned > 0 and (grabs_dodged > 0 or dodges_walled >= DODGE_TRIES) and skipped == 0 and (grabs_blocked == 0 or blocked_wire == 0):
		fail("never blocked walker %d's grab (blocked %d, on the wire %d)" % [_walker, grabs_blocked, blocked_wire])
	if grabs_blocked > 0 and not guard_down_seen:
		fail("our guard never came down after the block")
	if _me and summoned > 0 and downs == 0 and skipped == 0:
		fail("summoned a walker and never put it down")
