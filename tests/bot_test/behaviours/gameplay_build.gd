extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay): base building, Buildings 3 to 5 (BuildPieces; protocol v26).
##
## Every bot keeps BuildPieces.placed in step with s2c_pieces (what the client's BuiltPieces
## does), so gameplay_move_solids' "never inside a solid" check covers built walls and doors,
## and checks that no piece in a list is marked as its own unless it built it.
##
## One bot per run (the one named *_6), once, FIRST_DELAY seconds into its first login, borrows
## itself (bot meta "wildlife_stalking", as gameplay_benches does), stands still and:
##   1. /bench: sets its own workbench down in front of it (a refusal about the spot walks on);
##   2. /raise foundation: a foundation two cells to its right (a refusal about the ground walks
##      on and starts again from 1); the bot keeps its yaw while it builds;
##   3. /raise wall, /raise doorway, /raise floor: a hut's first cell, each answered "You raise";
##      the s2c_pieces after the floor holds at least four pieces marked its own;
##   3b. /raise shelter: the server's reading of the shelter it stands in (Shelter) agrees with
##      its own from the pieces it was sent (roofed or not);
##   4. /raise door hangs a door in the doorway; the bot walks up to it, outside (a walk that runs out of
##      time is counted, not failed), opens and shuts it (/place door), then faces it and takes
##      it down (/place unbuild): everything back, it was built a moment ago;
##   4b. still facing the doorway, /raise batter: the piece it looks at takes a walker's blow
##      (Server.bash_piece), and the s2c_pieces before the answer shows it below whole; then
##      /place repair mends it ("You mend the ...") and the next list shows it whole (nothing
##      in its sights, or a different piece it can't mend, is counted, not failed);
##   4c. /raise stone builds the same piece up in stone (lent the stone; milestone 2's stone
##      tier), answered "... up in stone." and the list shows it at tier 1;
##   5. /raise chest sets a chest on the ground beside the doorway; the bot opens it
##      (c2s_chest "open"), puts the door's 2 ash wood in, takes them out and shuts it, each
##      answered by s2c_chest with what it holds (a chest out of reach is counted, not failed);
##   5b. /raise claim sets its boundary stone behind the hut (milestone 2: claimed land), and the
##      list holds it as its own (a spot too near spawn, a road or another camp is counted);
##      from then on every list's stone carries its growth (its legs), which must be
##      BuildPieces.claim_grow of our pieces standing (the claim grows as you build it up);
##   5c. /raise palisade drives a run of stakes in behind the stone (milestone 2's palisade), and
##      the list holds it as its own (refused, say with no claim or on rough ground: counted);
##   5d. /raise gate hangs a palisade gate on from the run's nearer end, and the list holds it
##      as its own (refused, say out of reach or on rough ground: counted);
##   5e. /raise barricade sets a spiked barricade out in front of the doorway, and the list
##      holds it as its own (refused, say on rough ground or a road: counted);
##   5f. /raise pit digs a stake pit beside it, and the list holds it as its own (refused,
##      say on ground that isn't level: counted);
##   5f2. the hut lived in: /raise pitwalk raises a walker bound to it past the pit, on the far
##      side, hunting it, so it walks straight at the bot across the pit. s2c_gloam must show it
##      go over in the pit (state "trip" within PIT_NEAR of the pit's middle: BuildPieces.spring_pits)
##      and get back up and come on; then /raise pitrest lays it to rest. Seen walking over the
##      pit's middle and reaching the bot (PIT_PAST) without ever going over fails. One that was
##      turned aside on the way (a campfire within Gloam.FIRE_KEEPAWAY, a bench, a blow) and came
##      round the pit is counted, as is refused (stood too close to the pit) or slow (PIT_LIMIT);
##   5g. /raise threat: the server's score of its camp's threat counts at least every piece of
##      its own the list holds;
##   5h. /raise tolling: the far bell tolls for its camp ("A far bell tolls from the ...");
##   6. Building 6, a walker's breach: /raise siege batters its wall to three blows from
##      breaking and raises a walker bound to it just outside; the walker walks into the wall,
##      beats it down (s2c_pieces without the wall) and crumbles (a slow breach is counted);
##   6a. after the breach, it builds back what fell of the hut (HUT, in order: /raise foundation,
##      wall, doorway, floor for each that is gone), so it has a roof to sleep under (a refusal
##      is counted, and the bedroll then lies wherever /raise puts it);
##   6b. after the breach, /raise brazier sets a brazier beside the stone and /raise feed feeds
##      it ("You feed the brazier"; its fire reaches everyone as a campfire). Last, because a
##      lit fire keeps walkers off (refused, say with no claim: counted);
##   6b2. /raise ward after a feed that lit it: "Warded here: yes" (the hearth ward: nothing
##      rises inside a claim whose brazier burns); unlit, either answer is counted;
##   6b3. /raise drum sets an alarm drum beyond the brazier, clear of the stone, and the list
##      holds it as its own (refused, say on rough ground: counted);
##   6c. /raise bedroll lays its bedroll inside the hut, on its floor (the hut lived in), then
##      /hurt 1000 knocks it down and it comes to on the bedroll ("You come to on your bedroll.",
##      within BEDROLL_NEAR of it);
##   6d. lying there, /raise shelter: the server's reading agrees with its own from the pieces
##      (Shelter.roofed): under its roof, and at the hearth (Shelter.HEARTH) when it fed its
##      brazier, whose fire is a few metres off behind the back wall. A hut whose floor fell
##      in the siege is counted, not failed, and ends the run there;
##   6e. /hurt 40, then once the fight is over (Vitals.COMBAT_SECONDS) /vitals twice MEND_WINDOW
##      apart: its health climbs at its shelter's rate (Shelter.rate: twice as fast at the
##      hearth as under a bare roof), read off the two answers (a hit in between, or a mend
##      cut short at the cap, is counted, not failed);
##   7. after its next reconnect, the login's s2c_pieces still holds what stands.
## A login too short to finish is counted, not failed.

const MY_SUFFIX := "_6"
const FIRST_DELAY := 35.0
const QUIET_BEFORE := 25.0
const ANSWER_TIMEOUT := 4.0
const WALK_ON := 3.0
const WALK_LIMIT := 12.0
const OUTSIDE := 1.0 ## metres in front of the door, outside, the walk goes to
const ARRIVED := 0.45 ## metres from that spot that count as there
const MAX_TRIES := 8
const FACE_SECONDS := 0.4
const BEDROLL_NEAR := 1.5 ## metres from its bedroll a knocked-down bot comes to
const BEDROLL_LINE := "You come to on your bedroll."
const HUT := ["foundation", "wall", "doorway", "floor"] ## a hut's first cell, built back after the breach
const WOUND := 40 ## /hurt on its bedroll: from full to 60, under the roof's cap (Shelter.ROOF_CAP)
const MEND_WINDOW := 6.0 ## seconds between the two /vitals readings (3 hp under a roof, 6 at the hearth)
const MEND_SPLIT := 0.75 ## hp a second that tells a hearth (1.0) from a bare roof (0.5)
const PIT_LIMIT := 15.0 ## seconds the pit walker may take to go over and climb out (about 2 to walk in, 3.2 down)
const PIT_NEAR := 1.7 ## metres from the pit's middle a walker lying in it may show (PIT_HALF's corner, and the slide of its fall)
const PIT_PAST := 1.6 ## metres from the bot: a walker this close never went over the pit between them
const PIT_MIDDLE := 0.6 ## metres from the pit's middle a walker is well inside it however the pit is turned (under PIT_HALF)
const PIT_RISES := "A Zombai rises beyond your stake pit (walker "
const SIEGE_LIMIT := 30.0 ## seconds the breach may take (three blows and a short walk: about 8)
const SIEGE_REPLY := "A Zombai rises outside your wall" ## a turn reaches the server with the next inputs
const BENCH_OK := "A workbench stands in front of you"
const RAISED := "You raise a "
const STEPS := ["bench", "foundation", "wall", "doorway", "floor", "shelter", "door", "walk", "open", "shut", "takedown",
	"batter", "mend", "stone", "chest", "chest_open", "chest_put", "chest_take", "chest_close", "claim", "palisade", "gate", "barricade", "pit", "pitwalk", "pitfall", "pitrest", "threat", "tolling", "siege", "breach", "rebuild", "brazier", "feed", "ward", "drum", "bedroll", "knockout", "rest", "wound", "mend_from", "mend_to"]
const CHEST_OPS := {"chest_open": ["open", "", 0], "chest_put": ["put", "ash_wood", 2], "chest_take": ["take", "ash_wood", 2],
	"chest_close": ["close", "", 0]}
const LINES := {"open": "You open the door.", "shut": "You shut the door.",
	"takedown": "You take down the door: 2 ash wood, 2 plant fibre back."}
const GROUND := ["water", "steep", "node", "ruin", "bench", "far", "taken", "edge", "crowded", "fire"]

var _me := false
var _step := -1 ## index into STEPS, -1 waiting, STEPS.size() done
var _next_at := 0.0
var _sent_at := -1.0
var _holding := false
var _tries := 0
var _mine := 0
var cut_in_siege := 0 ## logged out while the siege walker was at our wall (counted)
var claim_grown := 0.0 ## the most our claim grew past CLAIM_RADIUS (m)
var _list: Array = []
var _built := 0
var _walk_until := 0.0
var _yaw := 0.0 ## held while building, so the bench, the hut and the bot stay where /raise put them
var _faced := false ## turned to the door and waited, before taking it down
var _post_faced := "" ## the step it last turned to a doorway post for
var _post_yaw := NAN ## the yaw that faces the door, then the doorway post: held through the takedown, the blow, the mend and the stone
var _pieces_before := 0
var _breach_until := 0.0
var _check_bedroll_at := -1.0
var _bedroll_pos := Vector3.INF
var _door_was: Dictionary = {} ## the door taken down: where its doorway is
var _await_relogin := false
var _relogin_at := 0.0
var raised := 0
var hut_seen := 0
var door_swung := 0
var taken_down := 0
var chest_moves := 0
var battered := 0
var breached := 0
var claimed := 0
var stoned := 0
var stone_missed := 0
var mend_missed := 0
var takedown_missed := 0
var _takedown_tries := 0
var _mend_tries := 0
var shelter_checks := 0
var _stone_tries := 0
var claim_refused := 0
var palisaded := 0
var palisade_refused := 0
var gated := 0
var braziers := 0
var bedrolls := 0
var warded := 0
var _lit := false
var barricades := 0
var drums := 0 ## alarm drums set down beside the stone
var drum_refused := 0
var pits := 0
var threat_checks := 0
var tolled := 0
var pit_refused := 0
var pit_fell := 0 ## the walker led over the pit went over in it (s2c_gloam: trip at the pit)
var pit_climbed := 0 ## ...and got back up and came on
var pit_walk_refused := 0 ## /raise pitwalk refused (stood too close to its pit): counted
var pit_walk_slow := 0 ## no fall, or no getting up, within PIT_LIMIT: counted
var pit_walk_round := 0 ## came round the pit instead of over it (turned aside on the way): counted
var _pit_track: Array = [] ## [state, metres from the pit's middle] of the pit walker, each s2c_gloam
var _pit_walker := -1
var _pit_until := 0.0
var _pit_down := false
var barricade_refused := 0
var woke_on_bedroll := 0
var rested_roof := 0 ## came to on its bedroll under its roof, no fire (the brazier refused or unfed)
var rested_hearth := 0 ## ...and by its brazier's fire: Shelter.HEARTH
var rebuilt := 0 ## pieces of the hut it built back after the breach
var rebuild_refused := 0
var hut_fallen := 0 ## the siege took the hut's floor down, so the bedroll lay in the open (counted)
var mended_seen := 0 ## the two /vitals readings showed health climbing at the shelter's rate
var mend_cut := 0 ## hit, or at the cap, between the readings (counted)
var mend_rate := 0.0 ## hp a second it read on its bedroll
var _shelter := -1 ## the server's reading on the bedroll
var _hp_from := -1.0
var _hp_from_at := 0.0
var bedroll_refused := 0
var fed := 0
var brazier_refused := 0
var gate_refused := 0
var siege_timeouts := 0
var mended := 0
var batter_missed := 0
var chest_out_of_reach := 0
var walk_timeouts := 0
var back_after_login := 0
var spot_refusals := 0
var lists := 0
var skipped := 0


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)
	net.pieces_changed.connect(_on_pieces)
	net.chest_changed.connect(_on_chest)
	net.place_result.connect(_on_place_result)
	net.gloam_changed.connect(_on_gloam)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	if _step >= 0 and _step < STEPS.size():
		skipped += 1
		if STEPS[_step] in ["siege", "breach"]:
			# Cut off mid-siege: the walker may have broken the wall, or the foundation under it
			# with all it held, in the last moments before we left, after the last list we saw
			# (a blow's list is owed up to PIECE_SEND_GAP). How many fell isn't known here, so
			# the relogin only checks that our camp is still there at all.
			cut_in_siege += 1
			_built = mini(_built, 1)
		_release(STEPS.size())
	if reconnect and _built > 0 and back_after_login == 0:
		_await_relogin = true
		_relogin_at = bot.elapsed
	if not reconnect:
		_me = str(bot.bot_name).ends_with(MY_SUFFIX)
		_step = 0 if _me else STEPS.size()
		_next_at = bot.elapsed + FIRST_DELAY


func _on_pieces(entries: PackedFloat32Array) -> void:
	_list = BuildPieces.from_wire(entries)
	BuildPieces.publish(_list) # what the client's BuiltPieces does, so MoveSolids sees the walls
	lists += 1
	_mine = _list.filter(func(p): return bool(p.mine)).size()
	if _mine > 0 and not _me:
		fail("s2c_pieces marked %d pieces as this bot's own; it built none" % _mine)
	if _await_relogin and _mine >= _built:
		back_after_login += 1
		_await_relogin = false
	# The claim grows as we build it up: our stone's legs on the wire carry its growth.
	for p in _list:
		if bool(p.mine) and str(p.kind) == "claim":
			var want := BuildPieces.claim_grow(_mine)
			if absf(float(p.legs) - want) > 0.01:
				fail("our claim has grown %.0f m with %d pieces standing; it should be %.0f" % [float(p.legs), _mine, want])
			claim_grown = maxf(claim_grown, float(p.legs))


func _my_door() -> Dictionary:
	for p in _list:
		if bool(p.mine) and str(p.kind) == "door":
			return p
	return {}


func _lend_ok() -> bool:
	if bot.get_meta("wildlife_stalking", false):
		return false
	for b in bot.behaviours:
		if b.name == "gameplay_gather_v3":
			return b.ready_to_lend()
	return true


func _release(next: int) -> void:
	_step = next
	_sent_at = -1.0
	if _holding:
		bot.set_meta("wildlife_stalking", false)
	_holding = false
	bot.move = Vector2.ZERO


func on_play(_delta: float) -> void:
	if _step < 0 or _step >= STEPS.size():
		return
	if _holding and (bot.elapsed >= _next_at or STEPS[_step] in ["wound", "mend_from", "mend_to"]):
		bot.move = Vector2.ZERO # (lying on its bedroll it stays put while the wander turns it every few seconds)
	if _holding and STEPS[_step] not in ["walk", "open", "shut", "takedown", "batter", "mend", "stone"]:
		bot.yaw = _yaw
	if _holding and not is_nan(_post_yaw) and STEPS[_step] in ["takedown", "batter", "mend", "stone"]:
		bot.yaw = _post_yaw # the bot's own wander turns it every few seconds: hold the post in its sights
	if bot.elapsed < _next_at:
		return
	if _sent_at >= 0.0:
		_face_door()
		if _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
			fail("no answer to the %s step" % STEPS[_step])
			_release(STEPS.size())
		return
	if not _holding:
		if float(bot.duration) - bot.elapsed < QUIET_BEFORE:
			skipped += 1
			_release(STEPS.size())
			return
		if not _lend_ok():
			_next_at = bot.elapsed + 0.5
			return
		bot.set_meta("wildlife_stalking", true)
		_holding = true
		bot.move = Vector2.ZERO
		_yaw = bot.yaw
	match STEPS[_step]:
		"bench":
			_send("/bench")
		"walk":
			_walk()
		"open", "shut":
			_send("/place door")
		"batter", "mend", "stone":
			if _post_faced != STEPS[_step]:
				# Turn to the doorway's post beside where the door hung (the gap has nothing to
				# hit), before each of the three: the server aims along the last input's yaw.
				_post_faced = STEPS[_step]
				_face_post()
				_next_at = bot.elapsed + FACE_SECONDS
				return
			_send({"batter": "/raise batter", "mend": "/place repair", "stone": "/raise stone"}[STEPS[_step]])
		"breach":
			_watch_breach()
		"pitfall":
			if bot.elapsed > _pit_until:
				pit_walk_slow += 1 # (blocked on its way in, or still lying there): counted
				print("[gameplay_build] pit walker %d: %s within %.0f s" % [_pit_walker, "fell but never got up" if _pit_down else "never went over", PIT_LIMIT])
				_step += 1 # lay it to rest
		"rebuild":
			var gone := _hut_gone()
			if gone == "":
				_step += 1
				return
			_send("/raise %s" % gone)
		"knockout":
			if _check_bedroll_at < 0.0:
				_send("/hurt 1000")
			elif bot.elapsed >= _check_bedroll_at:
				_check_bedroll()
		"rest":
			_send("/raise shelter")
		"wound":
			_send("/hurt %d" % WOUND)
		"mend_from", "mend_to":
			_send("/vitals")
		"takedown":
			_face_door()
			if not _faced:
				# The server aims along the yaw of the last input: turn first, then ask.
				_faced = true
				_next_at = bot.elapsed + FACE_SECONDS
				return
			_send("/place unbuild")
		"chest_open", "chest_put", "chest_take", "chest_close":
			_sent_at = bot.elapsed
			bot.send_play("c2s_chest", CHEST_OPS[STEPS[_step]])
		_:
			_send("/raise %s" % STEPS[_step])


## Walks to the spot OUTSIDE in front of the door (a door opens in, along its turn's +z), so
## the walk never has to climb the foundation's side.
func _walk() -> void:
	var d := _my_door()
	if d.is_empty():
		fail("raised a door but s2c_pieces holds none of its own")
		_release(STEPS.size())
		return
	if _walk_until <= 0.0:
		_walk_until = bot.elapsed + WALK_LIMIT
	var inward := Vector2(sin(float(d.turn)), cos(float(d.turn)))
	var spot := Vector2(d.pos.x, d.pos.z) - inward * OUTSIDE
	var to := spot - Vector2(bot.my_pos.x, bot.my_pos.z)
	if to.length() <= ARRIVED:
		bot.move = Vector2.ZERO
		_step += 1
		return
	if bot.elapsed > _walk_until:
		walk_timeouts += 1
		_release(STEPS.size())
		return
	bot.move = to.normalized()
	bot.yaw = atan2(to.x, to.y)


## Building 6: the siege walker beats the wall (or, on a slope, the foundation under it) down
## (s2c_pieces with fewer of its own pieces) within SIEGE_LIMIT;
## a slow one is counted, not failed (the walker crumbles when the bot logs out).
func _watch_breach() -> void:
	if _mine < _pieces_before: # the wall, or the foundation under it with all it held
		breached += 1
		_built = _mine
		_step += 1 # on to building back, then the brazier: lit any earlier, it would keep the siege walker off
	elif bot.elapsed > _breach_until:
		siege_timeouts += 1
		_built = _mine - 1 # it may yet fall before the relogin
		_release(STEPS.size())


## A second after it came to: it stands on (or right by) its bedroll.
func _check_bedroll() -> void:
	var d := Vector2(bot.my_pos.x - _bedroll_pos.x, bot.my_pos.z - _bedroll_pos.z).length()
	if _bedroll_pos == Vector3.INF or d > BEDROLL_NEAR:
		fail("knocked down, it came to %.1f m from its bedroll at %s (at %s)" % [d, _bedroll_pos, bot.my_pos])
		_built = _mine
		_release(STEPS.size())
		return
	woke_on_bedroll += 1
	_built = _mine
	_step += 1 # on to resting there


## Keeps the bot facing its door (taking down aims the way you face).
func _face_door() -> void:
	if STEPS[_step] != "takedown":
		return
	var d := _my_door()
	if not d.is_empty():
		_door_was = d
		bot.yaw = atan2(d.pos.x - bot.my_pos.x, d.pos.z - bot.my_pos.z)
		_post_yaw = bot.yaw


## Faces the doorway's post beside where the door hung (a door is DOOR_W wide, the post beyond).
func _face_post() -> void:
	if _door_was.is_empty():
		return
	var t := float(_door_was.turn)
	var post := Vector2(_door_was.pos.x, _door_was.pos.z) + Vector2(cos(t), -sin(t)) * (BuildPieces.DOOR_W * 0.5 + 0.35)
	bot.yaw = atan2(post.x - bot.my_pos.x, post.y - bot.my_pos.z)
	_post_yaw = bot.yaw


func _send(line: String) -> void:
	_sent_at = bot.elapsed + 30.0
	bot.send_command(line, func(): _sent_at = bot.elapsed)


func _on_system(text: String) -> void:
	if _step < 0 or _step >= STEPS.size() or _sent_at < 0.0 or _sent_at > bot.elapsed:
		return
	if text.ends_with(" has arrived.") or text.ends_with(" has left."):
		return # another bot coming or going (FunMetrics.is_notice), not the answer to our line
	var step: String = STEPS[_step]
	if step == "bench":
		if text.begins_with(BENCH_OK):
			_sent_at = -1.0
			_step = 1
			return
		for key in GROUND:
			if text == Benches.refusal_text(key):
				_walk_on(text)
				return
		if text == BuildPieces.refusal_text("claimed"): # on another bot's claimed land
			_walk_on(text)
			return
		return
	if step == "shelter":
		_sent_at = -1.0
		if not text.begins_with("Shelter here: "):
			fail("/raise shelter: %s" % text)
			_release(STEPS.size())
			return
		var theirs := int(text.trim_prefix("Shelter here: ")) > Shelter.NONE
		if theirs != Shelter.roofed(bot.my_pos):
			fail("the server says roofed=%s here, the pieces it sent say %s" % [theirs, not theirs])
			_release(STEPS.size())
			return
		shelter_checks += 1
		_step += 1
		return
	if step == "rest":
		_on_rest(text)
		return
	if step == "pitwalk":
		if text.begins_with(PIT_RISES):
			_sent_at = -1.0
			_pit_walker = int(text.trim_prefix(PIT_RISES).get_slice(")", 0))
			_pit_until = bot.elapsed + PIT_LIMIT
			_pit_down = false
			_pit_track.clear()
			_step += 1
		elif text.begins_with("Stand back from your stake pit") or text.begins_with("No stake pit of yours"):
			_sent_at = -1.0
			pit_walk_refused += 1 # stood within PITWALK_NEAR of its pit after the barricade: counted
			print("[gameplay_build] pitwalk refused: %s" % text)
			_step += 3
		return
	if step == "pitrest":
		if not text.begins_with("The walker from your pit crumbles") and not text.begins_with("No walker of your pit"):
			return
		_sent_at = -1.0
		_pit_walker = -1
		_step += 1
		return
	if step == "rebuild":
		_sent_at = -1.0
		if text.begins_with(RAISED):
			rebuilt += 1
			raised += 1
			_built = _mine
		else:
			rebuild_refused += 1 # the ground changed under it, or another camp came close: counted
			print("[gameplay_build] building back refused: %s" % text)
			_step += 1
		return
	if step in ["wound", "mend_from", "mend_to"]:
		_on_mend(step, text)
		return
	if step == "batter":
		_sent_at = -1.0
		if text.contains("takes a blow"):
			battered += 1
			_step += 1
			if not _list.any(func(p): return bool(p.mine) and float(p.hp) < 0.999):
				fail("a piece took a blow but s2c_pieces shows all of its own whole")
				_release(STEPS.size())
		elif text == BuildPieces.refusal_text("nothing"):
			batter_missed += 1
			_step += 3 # (mend and stone need a piece in its sights too)
		else:
			fail("/raise batter: %s" % text)
			_release(STEPS.size())
		return
	if step == "siege":
		_sent_at = -1.0
		if not text.begins_with(SIEGE_REPLY):
			fail("/raise siege: %s" % text)
			_release(STEPS.size())
			return
		_pieces_before = _mine
		_breach_until = bot.elapsed + SIEGE_LIMIT
		_step += 1
		return
	if step == "stone":
		_sent_at = -1.0
		if text == BuildPieces.refusal_text("nothing"):
			# The mend just hit it, so the aim drifted a hair off the post: face it again and
			# ask once more, then count the miss, as the batter does.
			_stone_tries += 1
			if _stone_tries < 2:
				_post_faced = ""
			else:
				stone_missed += 1
				_step += 1
			return
		if not text.ends_with("up in stone."):
			fail("/raise stone: %s" % text)
			_release(STEPS.size())
			return
		_step += 1
		if _list.any(func(p): return bool(p.mine) and int(p.get("tier", 0)) == 1):
			stoned += 1
		else:
			fail("built a piece up in stone but s2c_pieces shows none of its own in stone")
			_release(STEPS.size())
		return
	if step == "mend":
		_sent_at = -1.0
		if text in [BuildPieces.refusal_text("nothing"), BuildPieces.refusal_text("mend_cost"), BuildPieces.refusal_text("whole")]:
			# The aim drifted a hair off the post after the blow: nothing in its sights, or a
			# different piece of its own (one a walker hit, whose mend the batter didn't lend
			# for, or one that is whole). Face it again and ask once more, then count the miss
			# (and skip the stone, which needs it in its sights too).
			_mend_tries += 1
			if _mend_tries < 2:
				_post_faced = ""
			else:
				mend_missed += 1
				_step += 2
			return
		if not text.begins_with("You mend the "):
			fail("/place repair: %s" % text)
			_release(STEPS.size())
			return
		mended += 1
		_step += 1
		if _list.any(func(p): return bool(p.mine) and float(p.hp) < 0.999):
			fail("mended but s2c_pieces still shows a piece of its own below whole")
			_release(STEPS.size())
		return
	if step == "takedown" and text in [BuildPieces.refusal_text("holds"), BuildPieces.refusal_text("nothing")]:
		# Its line of sight caught the doorway's post (or missed) instead of the door: face the
		# door again and ask again; after three, count it and end the run here (the chest steps
		# need the door's ash wood back).
		_sent_at = -1.0
		_takedown_tries += 1
		if _takedown_tries < 3:
			_faced = false
		else:
			takedown_missed += 1
			_built = _mine
			_release(STEPS.size())
		return
	if LINES.has(step):
		_sent_at = -1.0
		if text != LINES[step]:
			fail("%s: expected \"%s\", got \"%s\"" % [step, LINES[step], text])
			_release(STEPS.size())
			return
		if step == "shut":
			door_swung += 1
		_step += 1
		if step == "takedown":
			taken_down += 1
		return
	if text.begins_with(RAISED + step):
		raised += 1
		_sent_at = -1.0
		_step += 1
		if step in ["claim", "palisade", "gate", "barricade", "pit", "brazier", "drum", "bedroll"]:
			if _list.any(func(p): return bool(p.mine) and str(p.kind) == step):
				if step == "claim":
					claimed += 1
				elif step == "palisade":
					palisaded += 1
				elif step == "brazier":
					braziers += 1
				elif step == "bedroll":
					bedrolls += 1
				elif step == "barricade":
					barricades += 1
				elif step == "pit":
					pits += 1
				elif step == "drum":
					drums += 1
				else:
					gated += 1
				_built = _mine
			else:
				fail("raised a %s but s2c_pieces holds none of its own" % step)
				_release(STEPS.size())
			return
		if step == "floor":
			# The list that went out before this line holds the hut.
			_built = _mine
			if _mine >= 4:
				hut_seen += 1
			else:
				fail("built a hut's first cell but s2c_pieces holds %d of its pieces" % _mine)
		return
	if step == "feed":
		_sent_at = -1.0
		if text.begins_with("You feed the brazier"):
			fed += 1
			_lit = true
		elif BuildPieces.REFUSALS.values().has(text):
			brazier_refused += 1 # too many fires in the world: counted
			print("[gameplay_build] feed refused: %s" % text)
		else:
			fail("/raise feed: %s" % text)
			_release(STEPS.size())
			return
		_step += 1
		return
	if step == "tolling":
		if not text.begins_with("A far bell tolls from the "):
			return
		_sent_at = -1.0
		tolled += 1
		_step += 1
		return
	if step == "threat":
		if not text.begins_with("Threat: "):
			return
		_sent_at = -1.0
		var score := int(text.trim_prefix("Threat: ").get_slice(" ", 0))
		if score < _mine:
			fail("the server scores its camp's threat %d, but it has %d pieces standing" % [score, _mine])
			_release(STEPS.size())
			return
		threat_checks += 1
		_step += 1
		return
	if step == "ward":
		if not text.begins_with("Warded here: "):
			return
		_sent_at = -1.0
		if text == "Warded here: yes":
			warded += 1
		elif _lit:
			fail("fed its brazier on its own claim, but the server says it isn't warded")
			_release(STEPS.size())
			return
		_step += 1
		return
	if step == "knockout":
		if text != BEDROLL_LINE:
			return # the knock-down line comes first
		_sent_at = -1.0
		var bed: Array = _list.filter(func(p): return bool(p.mine) and str(p.kind) == "bedroll")
		_check_bedroll_at = bot.elapsed + 1.0 # the next snapshots carry where it came to
		_bedroll_pos = (bed[0].pos as Vector3) if not bed.is_empty() else Vector3.INF
		return
	if step in ["claim", "palisade", "gate", "barricade", "pit", "brazier", "drum", "bedroll"] and BuildPieces.REFUSALS.values().has(text):
		# too near spawn, a road or another bot's camp (no claim, so no palisade); a palisade's
		# ground too rough or wet: counted, and on to the siege
		if step == "claim":
			claim_refused += 1
		elif step == "palisade":
			palisade_refused += 1
			_step += 1 # no run, no gate to hang in it
		elif step == "brazier":
			brazier_refused += 1
			_step += 1 # nothing to feed
		elif step == "barricade":
			barricade_refused += 1
		elif step == "pit":
			pit_refused += 1
			_step += 3 # no pit to lead a walker over
		elif step == "drum":
			drum_refused += 1
		elif step == "bedroll":
			bedroll_refused += 1
			_built = _mine
			_release(STEPS.size()) # no bedroll to come to: the knock-down would prove nothing
		else:
			gate_refused += 1
		print("[gameplay_build] %s refused: %s" % [step, text])
		_sent_at = -1.0
		_step += 1
		return
	if step == "chest" and BuildPieces.REFUSALS.values().has(text):
		chest_out_of_reach += 1 # the ground beside the door wouldn't take it: counted
		_built = _mine
		_release(STEPS.size())
		return
	for key in GROUND:
		if text == BuildPieces.refusal_text(key):
			if step == "foundation":
				_walk_on(text)
			else:
				fail("/raise %s refused on its own foundation: %s" % [step, text])
				_release(STEPS.size())
			return


## 5f2. s2c_gloam while the pit walker comes on: it must go over in the pit and get up again.
func _on_gloam(entries: PackedFloat32Array) -> void:
	if _pit_walker < 0 or _step < 0 or _step >= STEPS.size() or STEPS[_step] != "pitfall":
		return
	var pits: Array = _list.filter(func(p): return bool(p.mine) and str(p.kind) == "pit")
	if pits.is_empty():
		return
	var pit: Vector3 = pits[0].pos
	for w in Gloam.from_wire(entries):
		if int(w.id) != _pit_walker:
			continue
		var at := Vector2(float(w.x), float(w.z))
		_pit_track.append([str(w.state), snappedf(at.distance_to(Vector2(pit.x, pit.z)), 0.01)])
		if str(w.state) == "trip":
			if at.distance_to(Vector2(pit.x, pit.z)) <= PIT_NEAR and not _pit_down:
				_pit_down = true
				pit_fell += 1
		elif _pit_down and str(w.state) != "stumble":
			pit_climbed += 1
			_step += 1 # up and coming on: lay it to rest before it reaches us
		elif not _pit_down and at.distance_to(Vector2(bot.my_pos.x, bot.my_pos.z)) <= PIT_PAST:
			if crossed_unsprung(_pit_track):
				fail("walker %d came across its stake pit at %s without going over (it reached the bot at %s; state and metres from the pit: %s)" % [_pit_walker, Vector2(pit.x, pit.z), bot.my_pos, _pit_track])
			else:
				pit_walk_round += 1
				print("[gameplay_build] pit walker %d came round its pit, not over it (state and metres from the pit: %s)" % [_pit_walker, _pit_track])
			_step += 1
		return


## Whether a walker that reached us without tripping should have gone over: it was seen in the
## pit's middle on its feet and hunting, and nothing had turned it aside or knocked it about
## (any other state on the way: "wary" of a fire, "stagger" or "stumble" from a blow).
static func crossed_unsprung(track: Array) -> bool:
	var over := false
	for t in track:
		if str(t[0]) != "hunt":
			return false
		if float(t[1]) <= PIT_MIDDLE:
			over = true
	return over


## The first piece of the hut's cell (HUT) none of its own in the list is, or "".
func _hut_gone() -> String:
	for k in HUT:
		if not _list.any(func(p): return bool(p.mine) and str(p.kind) == k):
			return k
	return ""


## 6d. The server's shelter where it came to, on its bedroll in the hut.
func _on_rest(text: String) -> void:
	if not text.begins_with("Shelter here: "):
		return
	_sent_at = -1.0
	_shelter = int(text.trim_prefix("Shelter here: "))
	var roofed := Shelter.roofed(bot.my_pos)
	if not roofed:
		if _shelter != Shelter.NONE:
			fail("on its bedroll the server says shelter %d, but the pieces it sent put no roof over it" % _shelter)
		else:
			hut_fallen += 1 # the siege brought the floor down (the foundation under the wall): counted
		_release(STEPS.size())
		return
	if _shelter == Shelter.NONE:
		fail("on its bedroll in its hut (roofed by the pieces it was sent at %s), the server says no shelter" % bot.my_pos)
		_release(STEPS.size())
		return
	if _lit and _shelter != Shelter.HEARTH:
		fail("fed its brazier, but on its bedroll %.1f m off the server reads shelter %d, not the hearth" % [_to_brazier(), _shelter])
		_release(STEPS.size())
		return
	if _shelter == Shelter.HEARTH:
		rested_hearth += 1
	else:
		rested_roof += 1
	_step += 1


## Flat metres from the bot to its brazier (for the failure line), or -1.
func _to_brazier() -> float:
	for p in _list:
		if bool(p.mine) and str(p.kind) == "brazier":
			return Vector2(p.pos.x - bot.my_pos.x, p.pos.z - bot.my_pos.z).length()
	return -1.0


## 6e. Wounded on its bedroll, its health comes back at its shelter's rate.
func _on_mend(step: String, text: String) -> void:
	if not text.begins_with("You take ") and not text.begins_with("Health "):
		return
	_sent_at = -1.0
	var hp := _health_in(text)
	if hp < 0.0:
		fail("%s: no health in \"%s\"" % [step, text])
		_release(STEPS.size())
		return
	if step == "wound":
		_step += 1
		_next_at = bot.elapsed + Vitals.COMBAT_SECONDS + 0.6 # the trickle waits out the fight
		return
	if text.contains("in combat") and not text.contains("out of combat"):
		mend_cut += 1 # something hit it after the wound (a walker): counted
		_release(STEPS.size())
		return
	if step == "mend_from":
		_hp_from = hp
		_hp_from_at = bot.elapsed
		_step += 1
		_next_at = bot.elapsed + MEND_WINDOW
		return
	var cap := Vitals.MAX_HP * Shelter.cap(_shelter)
	if hp >= cap - 1.0:
		mend_cut += 1 # topped out before the second reading: counted
		_release(STEPS.size())
		return
	mend_rate = (hp - _hp_from) / maxf(bot.elapsed - _hp_from_at, 0.1)
	var at_hearth := _shelter == Shelter.HEARTH
	if mend_rate <= 0.0 or (mend_rate > MEND_SPLIT) != at_hearth:
		fail("on its bedroll (shelter %d) health went %d -> %d in %.1f s: %.2f hp/s, want %s %.2f" % [_shelter,
			roundi(_hp_from), roundi(hp), bot.elapsed - _hp_from_at, mend_rate, "over" if at_hearth else "up to", MEND_SPLIT])
	else:
		mended_seen += 1
	_release(STEPS.size())


## The health in a /hurt or /vitals answer ("... Health 60/100, stamina ..."), or -1.
func _health_in(text: String) -> float:
	var at := text.find("Health ")
	if at < 0:
		return -1.0
	var num := text.substr(at + 7).get_slice("/", 0)
	return float(num) if num.is_valid_int() else -1.0


## s2c_chest: the answer to each chest step.
func _on_chest(id: int, items: Dictionary) -> void:
	if _step < 0 or _step >= STEPS.size() or not CHEST_OPS.has(STEPS[_step]) or _sent_at < 0.0:
		return
	var step: String = STEPS[_step]
	var ash := int(items.get("ash_wood", 0))
	var bad := ""
	match step:
		"chest_open":
			if id < 0:
				bad = "opened a chest but s2c_chest says none is open"
		"chest_put":
			if ash < 2:
				bad = "put 2 ash wood in but the chest holds %d" % ash
		"chest_take":
			if ash != 0:
				bad = "took the ash wood out but the chest still holds %d" % ash
		"chest_close":
			if id != -1:
				bad = "shut the chest but s2c_chest says %d is open" % id
	_sent_at = -1.0
	if bad != "":
		fail(bad)
		_release(STEPS.size())
		return
	chest_moves += 1
	_step += 1
	_next_at = bot.elapsed + 0.3 # a click a stack, not a burst (Server.CHEST_GAP drops a burst)
	if _step >= STEPS.size():
		_built = _mine
		_release(STEPS.size())
	elif STEPS[_step] in ["claim", "palisade", "gate", "brazier", "feed", "siege"]:
		_built = _mine # if the run ends here, what stands now is what comes back


## A chest refusal (s2c_place_result "chest"): out of reach is counted, anything else fails.
func _on_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	if item != "chest" or ok or _step < 0 or _step >= STEPS.size() or not CHEST_OPS.has(STEPS[_step]):
		return
	if reason == "no_chest":
		chest_out_of_reach += 1
	else:
		fail("%s refused: %s" % [STEPS[_step], text])
	_built = _mine
	_release(STEPS.size())


## The spot won't do: walk a few seconds and start again from the bench.
func _walk_on(text: String) -> void:
	spot_refusals += 1
	_sent_at = -1.0
	_tries += 1
	if _tries >= MAX_TRIES:
		fail("no spot to build after %d tries (last: %s)" % [_tries, text])
		_release(STEPS.size())
		return
	_step = 0
	_next_at = bot.elapsed + WALK_ON
	bot.move = Vector2(cos(_tries * 1.7), sin(_tries * 1.7))


func on_finish() -> void:
	stat("claim_grown", claim_grown)
	stat("cut_in_siege", cut_in_siege)
	stat("raised", raised)
	stat("hut_seen", hut_seen)
	stat("door_swung", door_swung)
	stat("taken_down", taken_down)
	stat("chest_moves", chest_moves)
	stat("battered", battered)
	stat("breached", breached)
	stat("claimed", claimed)
	stat("stoned", stoned)
	stat("stone_missed", stone_missed)
	stat("mend_missed", mend_missed)
	stat("takedown_missed", takedown_missed)
	stat("shelter_checks", shelter_checks)
	stat("claim_refused", claim_refused)
	stat("palisaded", palisaded)
	stat("palisade_refused", palisade_refused)
	stat("gated", gated)
	stat("gate_refused", gate_refused)
	stat("braziers", braziers)
	stat("fed", fed)
	stat("brazier_refused", brazier_refused)
	stat("bedrolls", bedrolls)
	stat("warded", warded)
	stat("barricades", barricades)
	stat("drums", drums)
	stat("drum_refused", drum_refused)
	stat("barricade_refused", barricade_refused)
	stat("pits", pits)
	stat("threat_checks", threat_checks)
	stat("tolled", tolled)
	stat("pit_refused", pit_refused)
	stat("pit_fell", pit_fell)
	stat("pit_climbed", pit_climbed)
	stat("pit_walk_refused", pit_walk_refused)
	stat("pit_walk_slow", pit_walk_slow)
	stat("pit_walk_round", pit_walk_round)
	stat("woke_on_bedroll", woke_on_bedroll)
	stat("rested_roof", rested_roof)
	stat("rested_hearth", rested_hearth)
	stat("hut_fallen", hut_fallen)
	stat("rebuilt", rebuilt)
	stat("rebuild_refused", rebuild_refused)
	stat("mended_seen", mended_seen)
	stat("mend_cut", mend_cut)
	stat("mend_rate", mend_rate)
	stat("bedroll_refused", bedroll_refused)
	stat("siege_timeouts", siege_timeouts)
	stat("mended", mended)
	stat("batter_missed", batter_missed)
	stat("chest_out_of_reach", chest_out_of_reach)
	stat("walk_timeouts", walk_timeouts)
	stat("back_after_login", back_after_login)
	stat("spot_refusals", spot_refusals)
	stat("lists", lists)
	stat("skipped", skipped)
	if _me and skipped == 0 and raised == 0:
		fail("never built anything (step %d)" % _step)
	if _me and _await_relogin and bot.elapsed - _relogin_at > 8.0:
		fail("logged back in and its %d pieces were not in the list" % _built)
