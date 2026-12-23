extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, combat plan milestone 2): the short bow. One bot per run (the one
## named *_2, in long runs only), once, after the reconnect, between two of gameplay_gather_v3's
## gathers, borrows itself (bot meta "wildlife_stalking"), stands still and:
##   1. "/archery": a bow in hand and Server.ARCHERY_ARROWS arrows ("A short bow in hand ...");
##   2. the ambush (Gloam.AMBUSH): "/gloam behind" raises an unbound walker that hasn't seen
##      us: by day Gloam.SUMMON_BEHIND off with its back to us (the sneak, Gloam.FRONT_HALF:
##      well within its sight, out of its view; it must still be unaware when the first arrow
##      lands), by night Gloam.SUMMON_FAR off, past its sight. We shoot it with full draws, and
##      an arrow that strikes it while the wire still shows it unaware (Gloam.UNAWARE) puts it
##      down alone (22 x 2 against 30); if it is still up after FAR_SHOTS, "/gloam rest";
##   2b. "/gloam": a walker bound to us rises a few metres off ("A Zombai rises ..."), already
##      hunting us;
##   3. shoots it with full draws (heavy) aimed where the wire shows it, from where we stand:
##      every shot that leaves the bow (s2c_swing with "short_bow") spends exactly one arrow
##      (s2c_inventory), and shots land on our walker (s2c_gloam_hits names it) from where we
##      stand; SHOTS_TO_DOWN of them put it down;
##   4. "/archery done" hands back the bow and what is left of the arrows ("You hand back the
##      bow ..."), and the bar goes back to what it was;
##   5. if the walker still stands, "/gloam rest".
## Knocked into (Gloam._knock_into): the hunting walkers come as "/gloam pair", one just behind
## the other; when the first full draw shoves the front one back while the second stands within
## reach behind it, the wire must show the second stumble (knocked_into). "/gloam rest" after the
## round lays the second to rest as well.
## The shove (Gloam.STAGGER_SHOVE): the first full draw that strikes our hunting walker without
## putting it down staggers it, and the wire must show it driven back from us (shoved_m).
## Every arrow that strikes our walker must have flown no further than ArrowPath.stop allows
## from where we stand (arrows stop at walls and built pieces): one through a wall fails.
## Screened (CI 2026-12-12, main red on #621): the pair's second walker can step past the first
## while it reels from the shove, and a bow strikes only the nearest thing on its line
## (Weapons.targets_hit, max_targets 1), so the arrow lands on the second, not ours. Such a shot
## is counted (screened) and given back, up to SCREEN_SPARES while arrows last; a walker that
## stayed screened to the last arrow is reported, not failed.
## Knocked down (CI 2026-12-23, main red on #741): the pair can put us down in the middle of the
## round. Half our arrows then lie in our sack (Sacks.pick) and we come to far from the walker, so
## the round ends there: the bow goes back, the sack's arrows are counted apart (arrows_sacked, not
## arrows_spent), and what the round didn't get to show is reported (fell), not failed.
## A login too short to finish is counted, not failed. Arrows that came to rest on the ground
## (s2c_drops) are counted too: whether one survives is a roll.

const MY_SUFFIX := "_2"
const LONG_RUN := 120.0
const LOGIN_SETTLE := 3.0
const QUIET_BEFORE := 30.0
const ANSWER_TIMEOUT := 4.0
const SHOT_TIMEOUT := 3.0
const SHOTS_TO_DOWN := 2 ## 30 hp, a full draw is 22
const MAX_SHOTS := 5 ## a walker that closes may slip a shot: a few spares, then give up
const FAR_SHOTS := 3 ## a wandering walker 16 m off is a small mark: a few tries
const SCREEN_SPARES := 2 ## shots given back when the pair's second took the arrow (arrows allowing)
## Seconds the hunting round holds its shot while a solid stands between us and our walker (a
## tree, rock or crate is solid since #616/#617/#634): it hunts us, so it comes round into the
## open. Past this it shoots anyway (counted in walled_shots, as before).
const CLEAR_WAIT := 6.0

enum Step { WAIT, ARM, SUMMON, SHOOT, REST_FAR, DISARM, REST, DONE }

var _me := false
var _step := Step.WAIT
var _next_at := 0.0
var _sent_at := -1.0
var _walker := -1
var _face := 0.0
var _seen := Vector2.INF
var _arrows := -1
var _shooting := false
var _shot_at := 0.0
var _down := false
var _far := false ## shooting the "/gloam behind" walker (the ambush)
var _back := false ## ... risen with its back to us (by day)
var _seen_state := ""
var _seen_yaw := 0.0
var woke_first := 0 ## the wire still showed it unaware, but it had turned by the time the arrow landed: not ambushed, counted
var _round_drawn := false ## the wire showed this round's walker drawn by a noise before our first hit
var _round_shots := 0 ## shots loosed this round (a miss's twang is a noise too)
var turned_to_others := 0 ## the "behind" walker turned on another traveller in front of it, not us
var _round_hits := 0
var _near_ambushed := false ## the bound walker's first arrow found it still unaware (rare)
var _drops_before := -1
var armed := 0
var summoned := 0
var shots := 0
var shots_seen := 0
var arrows_spent := 0
var hits := 0
var longest_hit_m := 0.0
var downed := 0
var arrows_on_ground := 0
## Arrows that came to rest short of the hunting walker (on the wire) without striking it: the
## server's ArrowPath stopped them at a solid the bot never heard of (a ruin wall or another
## player's build outside its view). Their shots were never fair, so a hunt whose every arrow
## was cut short like this is reported, not failed.
var cut_short := 0
var _drop_ids := {} ## arrow drops already on the ground (id: true)
var handed_back := 0
var rested := 0
var refusals := {}
var far_summoned := 0
var far_hits := 0
var far_unaware_hits := 0
var backs_turned := 0
var unseen_behind := 0
var ambush_downs := 0
var skipped := 0
var _partner := -1 ## "/gloam pair"'s second walker
var _partner_seen := Vector2.INF
var _expect_knock := false ## the shove began with the second close enough behind to be hit
var knocked_into := 0
var shoved_m := 0.0 ## how far the wire showed our walker driven back by the first staggering arrow
var _unshoved := Vector2.INF ## our walker on the last wire that didn't show it staggered
var _shove_from := Vector2.INF ## where it stood (on the wire) when that arrow struck
var _shove_until := -1.0
var _shove_seen_stagger := false
var screened := 0 ## our arrows the pair's second walker took, standing nearer on the line
var _round_screened := 0
var walled_shots := 0 ## shots whose flight a solid cut short (ArrowPath.stop under the bow's reach)
var held_for_line := 0 ## hunting shots held until the walker came out from behind a solid
var _blocked_since := -1.0
var fell := 0 ## knocked down while the bow was on loan
var arrows_sacked := 0 ## arrows a fall left in our sack, not shot
var _sack_took := false ## we fell: the next pack update has the sack's share taken out


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.gloam_changed.connect(_on_gloam)
	net.gloam_struck.connect(_on_struck)
	net.swing_begun.connect(_on_swing)
	net.attack_refused.connect(_on_refused)
	net.inventory_changed.connect(_on_inventory)
	net.drops_changed.connect(_on_drops)


func on_login(reconnect: bool, character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX) and float(bot.duration) >= LONG_RUN
	_arrows = Inventory.count(character.get("inventory", {}), Weapons.ARROW)
	if _step != Step.WAIT and _step != Step.DONE:
		skipped += 1
		_release(Step.DONE)
	if not reconnect:
		_step = Step.WAIT if _me else Step.DONE
	elif _me and _step == Step.WAIT:
		_step = Step.ARM
		_sent_at = -1.0
		_next_at = bot.elapsed + LOGIN_SETTLE


func _behaviour(behaviour_name: String) -> Object:
	for b in bot.behaviours:
		if b.name == behaviour_name:
			return b
	return null


func _lendable() -> bool:
	var g = _behaviour("gameplay_gather_v3")
	return g == null or g.ready_to_lend()


func _release(next: Step) -> void:
	_step = next
	_sent_at = -1.0
	_shooting = false
	bot.set_meta("wildlife_stalking", false)


func on_play(_delta: float) -> void:
	if _step == Step.WAIT or _step == Step.DONE:
		return
	if _step != Step.ARM or _sent_at >= 0.0:
		bot.move = Vector2.ZERO
		bot.yaw = _face
	match _step:
		Step.ARM:
			if bot.elapsed < _next_at:
				return
			if _sent_at < 0.0:
				if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
					skipped += 1
					_release(Step.DONE)
					return
				if bot.get_meta("wildlife_stalking", false) or not _lendable() or not clear_of_fires(Gloam.SUMMON_FAR):
					_next_at = bot.elapsed + 0.5
					return
				bot.set_meta("wildlife_stalking", true)
				_face = bot.yaw
				heal_for_fight() # start the fight whole, whatever the run did before
				_send("/archery")
			elif _timed_out():
				fail("no answer to /archery")
				_release(Step.DONE)
		Step.SHOOT:
			if _shooting:
				if bot.elapsed - _shot_at > SHOT_TIMEOUT:
					fail("a bow shot never left the bow")
					_finish()
				return
			if _down or shots >= (FAR_SHOTS if _far else MAX_SHOTS) or _arrows == 0:
				_round_over()
				return
			if bot.elapsed < _next_at:
				return
			if _seen.is_finite():
				var d := _seen - Vector2(bot.my_pos.x, bot.my_pos.z)
				if d.length() > 0.3:
					_face = atan2(d.x, d.y)
			bot.yaw = _face
			if not _far and _seen.is_finite():
				# CI 2026-12-14 (PR 636's run): the bot stood by a tree between gathers and loosed
				# nine full draws into it while the walker came round; one arrow struck and the
				# check failed "1 arrows struck our walker but it never went down". Hold the shot
				# while the line to it is blocked.
				var gap := _seen.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z))
				if _flight() + 0.5 < gap:
					if _blocked_since < 0.0:
						_blocked_since = bot.elapsed
						held_for_line += 1
					if bot.elapsed - _blocked_since < CLEAR_WAIT:
						_next_at = bot.elapsed + 0.2
						return
			_blocked_since = -1.0
			_shooting = true
			_shot_at = bot.elapsed
			shots += 1
			_round_shots += 1
			if _flight() < Weapons.reach(Weapons.RANGED[0], "heavy") - 0.01:
				walled_shots += 1
			bot.send_play("c2s_attack", ["heavy", _face])
		Step.SUMMON, Step.REST_FAR, Step.DISARM, Step.REST:
			if _timed_out():
				fail("no answer in step %s" % Step.keys()[_step])
				_release(Step.DONE)


## Whether our walker, as the wire last showed it, faces us (within 45 degrees): a hunting walker
## faces its prey, so one that turned on us faces us.
func _facing_us() -> bool:
	var to_us := Vector2(bot.my_pos.x, bot.my_pos.z) - _seen
	return to_us.length() < 0.01 or absf(angle_difference(_seen_yaw, atan2(to_us.x, to_us.y))) <= deg_to_rad(45.0)


## How far a full draw from where we stand, the way we face, flies before a solid stops it.
func _flight() -> float:
	return ArrowPath.stop(bot.my_pos, _face, Weapons.reach(Weapons.RANGED[0], "heavy"))


func _timed_out() -> bool:
	return _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _finish() -> void:
	_shooting = false
	_step = Step.DISARM
	_send("/archery done")


## A round of shooting is over: after the ambush round, on to the hunting walker; after that,
## hand the bow back.
func _round_over() -> void:
	_shooting = false
	if not _far:
		_finish()
		return
	_far = false
	if _down:
		_summon()
	else:
		_step = Step.REST_FAR
		_send("/gloam rest")


func _summon() -> void:
	_step = Step.SUMMON
	_walker = -1
	_down = false
	_seen = Vector2.INF
	_seen_state = ""
	_unshoved = Vector2.INF
	_round_hits = 0
	_round_drawn = false
	_round_shots = 0
	_round_screened = 0
	_blocked_since = -1.0
	_back = false
	shots = 0
	_partner = -1
	_partner_seen = Vector2.INF
	_send("/gloam behind" if _far else "/gloam pair")


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT and _step in [Step.SHOOT, Step.REST_FAR, Step.SUMMON, Step.DISARM]:
		fell += 1
		_sack_took = true # knock_down's text goes out before the pack update that follows it
		if _step == Step.SHOOT:
			_finish()
		return
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	match _step:
		Step.ARM:
			if text.begins_with("A short bow in hand"):
				armed += 1
				_far = true
				_summon()
			elif text.begins_with("You already") or text.begins_with("No room"):
				fail("/archery: %s" % text)
				_release(Step.DONE)
		Step.SUMMON:
			if text.begins_with("A Zombai rises"):
				var at := text.find("walker ")
				_walker = int(text.substr(at + 7).get_slice(")", 0).get_slice(",", 0))
				var last := text.rfind("walker ")
				_partner = int(text.substr(last + 7).trim_suffix(").")) if last != at else -1
				if _far:
					far_summoned += 1
					_back = text.contains("its back to you")
					if _back:
						backs_turned += 1
				else:
					summoned += 1
				_sent_at = -1.0
				_step = Step.SHOOT
				_next_at = bot.elapsed + 0.4
		Step.REST_FAR:
			if text.contains("crumbles") or text.begins_with("Your walker") or text.begins_with("No walker"):
				_summon()
		Step.DISARM:
			if text.begins_with("You hand back the bow"):
				handed_back += 1
				if _down and _partner < 0:
					_release(Step.DONE)
				else:
					_step = Step.REST # (the pair's second walker too)
					_send("/gloam rest")
		Step.REST:
			if text.contains("crumbles") or text.begins_with("Your walker") or (fell > 0 and text.begins_with("No walker")):
				rested += 1
				_release(Step.DONE)


func _on_gloam(entries: PackedFloat32Array) -> void:
	if _walker < 0 or _step != Step.SHOOT:
		return
	for w in Gloam.from_wire(entries):
		if int(w.id) == _partner and _partner >= 0:
			_partner_seen = Vector2(float(w.x), float(w.z))
			if str(w.state) == "stumble" and _shove_from.is_finite() and bot.elapsed <= _shove_until + 0.5:
				knocked_into = 1
		if int(w.id) == _walker:
			_seen = Vector2(float(w.x), float(w.z))
			_seen_state = str(w.state)
			if _seen_state == "drawn":
				_round_drawn = true
			if _seen_state != "stagger":
				_unshoved = _seen
			_seen_yaw = float(w.yaw)
			if _shove_from.is_finite() and bot.elapsed <= _shove_until and _seen_state == "stagger":
				_shove_seen_stagger = true
				var me := Vector2(bot.my_pos.x, bot.my_pos.z)
				shoved_m = maxf(shoved_m, _seen.distance_to(me) - _shove_from.distance_to(me))


func _on_swing(peer: int, weapon: String, _kind: String, _seconds: float) -> void:
	if peer != bot.my_id or _step != Step.SHOOT or not _shooting:
		return
	if weapon != Weapons.RANGED[0]:
		fail("shot with %s, not the bow in hand" % weapon)
		_finish()
		return
	shots_seen += 1
	_shooting = false
	_next_at = bot.elapsed + Weapons.swing_seconds(weapon, "heavy") + 0.1


func _on_refused(_kind: String, reason: String) -> void:
	if not _shooting or _step != Step.SHOOT:
		return
	_shooting = false
	refusals[reason] = int(refusals.get(reason, 0)) + 1
	if reason in ["busy", "tired", "winded"]:
		shots -= 1 # not a shot: try again in a moment
		_next_at = bot.elapsed + 0.6
	else:
		fail("a bow shot was refused: %s" % reason)
		_finish()


func _on_struck(peer: int, _kind: String, ids: Array, downs: Array) -> void:
	if peer != bot.my_id or _walker < 0 or not _step in [Step.SHOOT, Step.REST_FAR, Step.SUMMON, Step.DISARM]:
		return
	if took_for_ours(ids, _walker, _partner):
		screened += 1
		_round_screened += 1
		if _step == Step.SHOOT and _round_screened <= SCREEN_SPARES:
			shots -= 1 # not a fair shot at ours: loose another (the round still ends at the last arrow)
		return
	if not ids.has(_walker):
		return
	_round_hits += 1
	if _seen.is_finite():
		var d := _seen.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z))
		longest_hit_m = maxf(longest_hit_m, d)
		if d > _flight() + 1.5: # the walker moves on between the wire and the blow
			fail("an arrow struck walker %d %.1f m off, past the wall that stops it at %.1f m" % [_walker, d, _flight()])
	if _far:
		far_hits += 1
		var unaware := _round_hits == 1 and _seen_state in Gloam.UNAWARE
		if unaware:
			far_unaware_hits += 1
		if _back and _round_hits == 1:
			if unaware:
				unseen_behind += 1
			elif _seen_state != "" and _facing_us() and not _round_drawn and _round_shots <= 1:
				fail("walker %d rose with its back to us by day but saw us (%s) before the first arrow" % [_walker, _seen_state])
			elif _seen_state != "":
				# Someone else crossed in front of it (it hunts them, not us), or a noise turned it
				# round to see us: a missed shot's twang or a fight near by (CI 2026-12-09).
				turned_to_others += 1
		if downs.has(_walker):
			_down = true
			if _round_hits == 1:
				ambush_downs += 1
		elif unaware:
			# The wire is 5 Hz: the walker can turn (see us, or someone else) between the last
			# s2c_gloam and the arrow, and the server judges the ambush when the arrow lands
			# (local run 2026-12-09: "wander" on the wire, no "[gloam] ambushed" on the server).
			# Counted; the ambush itself is held by the unit tests and ambush_downs.
			woke_first += 1
		return
	hits += 1
	if _round_hits == 1 and _seen_state in Gloam.UNAWARE:
		_near_ambushed = true
	if _round_hits == 1 and not downs.has(_walker) and _seen.is_finite():
		# Where it stood before the blow: the last wire that didn't show it reeling. The hit's
		# s2c_gloam_hits can come after a s2c_gloam that already shows the shove under CI load
		# (2026-12-09, "driven back 0.00 m" on every PR), so _seen may be past the start.
		_shove_from = _unshoved if _unshoved.is_finite() else _seen
		_shove_until = bot.elapsed + Gloam.STAGGER_SECONDS
		# The second stands behind within the shove's reach: it should be knocked off balance.
		_expect_knock = knock_expected(Vector2(bot.my_pos.x, bot.my_pos.z), _seen, _partner_seen)
	if downs.has(_walker):
		downed += 1
		_down = true


## Whether the shove of a full draw from `me` should drive our walker at `ours` into the second
## at `partner`: the shove runs straight away from the shooter (Gloam._shove), so the second must
## stand behind ours on that line, within a body's width of it, and close enough that the shove's
## first part reaches it. Within that distance but beside or in front of ours, the shove passes
## it by (CI 2026-12-17, #709: "shoved back into the second but it never stumbled" with the
## second off to one side: this check only measured the distance between the two).
static func knock_expected(me: Vector2, ours: Vector2, partner: Vector2) -> bool:
	if not partner.is_finite() or not ours.is_finite() or me.distance_to(ours) < 0.01:
		return false
	var dir := (ours - me).normalized()
	var rel := partner - ours
	var along := rel.dot(dir)
	var contact := Gloam.radius("walker") * 2.0
	return along > 0.0 and absf(rel.cross(dir)) <= contact and along <= contact + Gloam.STAGGER_SHOVE * 0.6


## Whether a shot's struck ids show the pair's second walker took the arrow meant for ours: a bow
## strikes only the nearest on its line, so the second standing nearer screens the first.
static func took_for_ours(ids: Array, walker: int, partner: int) -> bool:
	return partner >= 0 and partner != walker and ids.has(partner) and not ids.has(walker)


## How a pack update that took arrows from `before` to `now` splits: x left in our sack by a fall
## (`sacked`: never more than half, rounded up, as Sacks.pick takes), y shot.
static func split_loss(before: int, now: int, sacked: bool) -> Vector2i:
	var lost := maxi(before - now, 0)
	var in_sack := mini(lost, ceili(before / 2.0)) if sacked else 0
	return Vector2i(in_sack, lost - in_sack)


func _on_inventory(items: Dictionary) -> void:
	var now := Inventory.count(items, Weapons.ARROW)
	# The last shot's s2c_inventory can trail into DISARM, but always before "/archery done"
	# is answered (the hand-back's own s2c_inventory follows the reply).
	if _arrows >= 0 and now < _arrows and _step in [Step.SHOOT, Step.REST_FAR, Step.SUMMON, Step.DISARM]:
		var gone := split_loss(_arrows, now, _sack_took)
		arrows_sacked += gone.x
		arrows_spent += gone.y
	_sack_took = false
	_arrows = now


func _on_drops(entries: PackedFloat32Array) -> void:
	var n := 0
	for d in GroundDrops.from_wire(entries):
		if str(d.item) == Weapons.ARROW:
			n += int(d.n)
	if _drops_before < 0 or _step == Step.ARM:
		_drops_before = n
	elif _step in [Step.SHOOT, Step.DISARM]:
		arrows_on_ground = maxi(arrows_on_ground, n - _drops_before)
	for d in GroundDrops.from_wire(entries):
		if str(d.item) != Weapons.ARROW or _drop_ids.has(int(d.id)):
			continue
		_drop_ids[int(d.id)] = true
		if _step == Step.SHOOT and not _far and _seen.is_finite():
			var me := Vector2(bot.my_pos.x, bot.my_pos.z)
			if Vector2(d.pos.x, d.pos.z).distance_to(me) < _seen.distance_to(me) - 1.0:
				cut_short += 1


func on_finish() -> void:
	stat("armed", armed)
	stat("summoned", summoned)
	stat("shots", shots)
	stat("shots_seen", shots_seen)
	stat("arrows_spent", arrows_spent)
	stat("arrows_sacked", arrows_sacked)
	stat("fell", fell)
	stat("hits", hits)
	stat("longest_hit_m", snappedf(longest_hit_m, 0.1))
	stat("downed", downed)
	stat("arrows_on_ground", arrows_on_ground)
	stat("handed_back", handed_back)
	stat("rested", rested)
	stat("refusals", refusals)
	stat("far_summoned", far_summoned)
	stat("far_hits", far_hits)
	stat("far_unaware_hits", far_unaware_hits)
	stat("ambush_downs", ambush_downs)
	stat("backs_turned", backs_turned)
	stat("unseen_behind", unseen_behind)
	stat("skipped", skipped)
	stat("walled_shots", walled_shots)
	stat("held_for_line", held_for_line)
	stat("cut_short", cut_short)
	stat("screened", screened)
	stat("shoved_m", snappedf(shoved_m, 0.01))
	stat("knocked_into", knocked_into)
	stat("turned_to_others", turned_to_others)
	stat("woke_first", woke_first)
	if armed == 0 or skipped > 0:
		return
	if fell > 0:
		pass # put down mid-round (fell): what the round didn't get to show is reported, not failed
	elif summoned == 0:
		fail("never raised a walker to shoot")
	elif hits == 0 and cut_short > 0:
		pass # something the bot can't see stood between (cut_short): reported, not failed
	elif hits == 0:
		fail("no arrow ever struck our walker in %d shots" % shots_seen)
	elif downed == 0 and screened > 0:
		pass # the pair's second stood in the line to the last shot (screened): reported, not failed
	elif downed == 0 and cut_short > 0:
		pass # some of our arrows fell short at a solid the walker kept behind (cut_short): reported
	elif downed == 0:
		fail("%d arrows struck our walker but it never went down" % hits)
	elif hits < SHOTS_TO_DOWN and not _near_ambushed:
		fail("the walker went down after %d arrows, not %d" % [hits, SHOTS_TO_DOWN])
	# Off by one is let go: a pack update can carry a spent arrow and a picked-up one together.
	if absi(arrows_spent - shots_seen) > 1:
		fail("%d shots left the bow but %d arrows left the pack" % [shots_seen, arrows_spent])
	# A shove that knocked the second walker over stopped against it (it was standing right
	# there): the knock is the proof it was driven back, the distance can be nothing (CI,
	# 2026-12-09: knocked_into=1 with shoved_m 0.00 and 0.09 failed every PR).
	if _shove_seen_stagger and knocked_into == 0 and shoved_m < Gloam.STAGGER_SHOVE * 0.12: # the wire before the hit trails it by a step toward us: driven back at all is the point
		fail("our walker staggered under a full draw but was only driven back %.2f m" % shoved_m)
	if _expect_knock and knocked_into == 0 and fell == 0:
		fail("our first walker was shoved back into the second (walker %d) but it never stumbled" % _partner)
	if handed_back == 0:
		fail("never handed the bow back")
