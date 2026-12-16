extends "res://tests/bot_test/bot_behaviour.gd"
## QA (the basics first, owner direction 9): the basics run, one fresh player's first evening
## played end to end by one bot, every step timed.
##
## Only active when the bot is started with `--basics` (run_bot_test.py's basics phase boots the
## next wipe's island (generator v4), `--world=1126:4:3000`, with `--dev-commands=0` like the public server, `--gloam=1`
## so the Zombai are out and the ruins guarded, `--hunger-start` so a fresh character is a little
## hungry and can eat, and a clock offset that puts it at midday). The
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
##           pays out, and the pack grows;
##   camp    it gathers wood and stone (the pickaxe breaks the rock) for a workbench and a
##           campfire, makes the bench in its hands and sets it down (c2s_place("workbench"), the
##           B key), makes the campfire at it and sets that down lit (c2s_place("campfire"));
##   eat     with no food in the pack (the loot may have given some) it picks scrub for berries,
##           then eats (c2s_place("eat"), the F key) and its hunger goes up (s2c_needs);
##   bow     by day a grazer bolts at Wildlife.BOLT_RADIUS, outside a club's reach, so it makes a
##           short bow at its bench, a second campfire to carry (the herds can be a long walk
##           from camp, and a fire burns Campfires.BURN_WORLD_HOURS) and ARROWS arrows in hand
##           (wood, stone, and scrub for the fibre), and takes the bow in hand;
##   hunt    it walks to the nearest herd (Wildlife.spawns(), then what s2c_wildlife shows),
##           stops SHOOT_FROM off (outside the alert ring), aims where the grazer will be at the
##           end of the draw over a clear line (ArrowPath) and looses full draws until one comes
##           down and its raw meat is in the pack;
##   cook    it walks back to its camp's fire if that is near and still burning (s2c_campfires),
##           else sets the fire it carried down where it stands; it cooks the meat
##           (c2s_place("cook")) and eats the cooked meat, its hunger going up.
## Each step's time from washing up is stat "steps" (seconds), reported by the bot test in the
## fun report. Steps the game can't play end to end yet are listed in PENDING and reported as
## such: none today. The first night is its own leg on a restarted server at dusk:
## qa_basics_night.gd (run_bot_test.run_basics_night).
##
## The bot walks in straight lines like the other island bots, and when it stops gaining ground
## (a wall, a rock, a tree) it steps round to one side, then the other, as a player would.
## Knocked down, the run is over: a fresh player with a club should beat one guard.

const STEPS := ["look", "ashore", "pickaxe", "weapon", "ruin", "fight", "loot", "camp", "eat", "bow", "hunt", "cook"]
const PENDING := []
const PICKAXE := "wooden_pickaxe"
const WEAPON := "wooden_club"
const BOW := "short_bow"
const ARROWS := 8 ## made before the hunt (two crafts of Crafting's 4)
const CAMP := ["workbench", "campfire"] ## made and set down in this order (the fire at the bench)
const LOOK := {"body": 2, "height": 3, "skin": 4, "face": 1, "hair": 2, "hair_colour": 2,
	"beard": 1, "headwear": 1, "tunic": 4, "trousers": 1}

const SETTLE := 2.0 ## after the login answer, before the first press (s2c_world lands first)
const ECHO_TIMEOUT := 4.0
const ASHORE_M := 40.0 ## washed up this close to a landing
const DRY_MARGIN := 0.05
## The nearest wanted node within the first of these that has one. The last two are for the
## sparse beaches: v4's east landing (1361, 273 on seed 1126) has only three scrub within 140 m,
## one of them wet, so a run that washed up there ran out of plant fibre before the bow
## (PR #671's bot test, run tag 69131); five lie within 220 m and six within 320 m.
const SEARCH_RADII := [40.0, 80.0, 140.0, 220.0, 320.0]
const GATHER_STOP := 1.3 ## metres from a node's centre (ResourceNodes.GATHER_RANGE is more)
const NODE_WALK_TIMEOUT := 25.0 ## at least this long to reach a node; a far one gets longer (_walk_allowance)
const WALK_SLACK := 1.6 ## times the straight walk at WALK_SPEED, for detours round what's in the way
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
const PLACE_SETTLE := 0.5 ## after turning, before pressing to set something down (the yaw reaches the server)
const PLACE_TRIES := 12
const PLACE_SHIFT := 6.0 ## every fourth refused spot, walk this far on and try there
const EAT_TIMEOUT := 4.0 ## after the eat's yes, the hunger must have gone up within this
## The hunt. A grazer looks up at Wildlife.ALERT_RADIUS (13 m) and bolts at once at BOLT_RADIUS:
## we shoot from outside the alert ring, well inside a full draw's flight (Weapons.reach 32 m).
const SHOOT_FROM := 16.0
const SHOT_SETTLE := 0.35 ## stand still this long before loosing (the server shoots from where we stand)
const SHOT_TIMEOUT := 3.0 ## after the press, the shot must leave the bow within this
const DRAW := "heavy" ## the full draw: 22 against a grazer's 12 hp, one arrow brings it down
const SIDESTEP := 3.0 ## metres to step across when a solid or a rise is in the line
const STALE_WILDLIFE := 1.0
const HERD_SEEN := 20.0 ## at a herd's home with no grazer in view: try the next home
const HUNT_TIMEOUT := 200.0
## A grazer we can't get near: CI (2026-12-15, two runs on one landing) walked at one for the
## whole HUNT_TIMEOUT, 46 detours and never a shot, the beast across something the side-steps
## couldn't get round. A stalk that hasn't come QUARRY_PROGRESS closer in QUARRY_STUCK seconds
## shoots from where it stands if the beast is within SHOOT_FAR and the line is clear, or else
## gives that grazer up for another one, or the next herd.
const QUARRY_STUCK := 15.0
const QUARRY_PROGRESS := 2.0
const SHOOT_FAR := 24.0 ## well inside a full draw's 32 m
## The hunt: a herd's home must lie this close to the camp, or the run fails. The basics run plays
## generator v4 (run_bot_test.BASICS_WORLD), which puts a herd within Wildlife.LANDING_HERD_REACH
## of every landing (#650): from the camp at the nearest ruin the nearest home is 92 to 219 m off
## on seed 1126 (at most 339 m on seeds 7 and 42), checked for every landing by
## test_qa_basics_run.test_every_landing_has_a_herd_in_reach. On v3 (live until the 7 January
## wipe) six landings of seven had none within 860 m, so the hunt was skipped there.
const HUNT_REACH := 350.0
const COOK_STOP := 1.0 ## metres from where we stood when the fire went down (WARM_RADIUS is 4)
const CAMP_FIRE_NEAR := 40.0 ## the camp's fire this close after the hunt: walk back to it
const FIRE_LEFT := 30.0 ## ... if it still has this many seconds to burn when we get there
const WALK_SPEED := 5.0 ## m/s, a little under GameConfig.WALK_SPEED (detours), for that sum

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
var _target_allowed := NODE_WALK_TIMEOUT ## seconds this target may take to reach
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

# The camp and the meal
var placed := {} ## CAMP item -> true once set down
var _place_sent_at := -1.0
var _placing := ""
var _next_place := 0.0
var _place_tries := 0
var _shift_goal := Vector3.INF
var place_refusals := {}
var hunger := -1.0 ## from s2c_needs
var hunger_before := -1.0 ## when the eat was pressed
var _eat_sent_at := -1.0
var _ate_at := -1.0
var ate := ""
var _bench_at := Vector3.INF ## where we stood when the bench went down (at it, BENCH_RANGE)
var _fire_at := Vector3.INF ## where we stood when the fire went down (in its warmth)
var _want_hold := "" ## what the last hand press was for

# The bow, the hunt and the cook
var _craft_count_at := 0 ## the pack's count of what we are crafting when we pressed
var _grazers: Array = [] ## [{id, pos: Vector3, state, vel: Vector2}] from s2c_wildlife
var _grazers_at := -INF
var _quarry := -1
var _quarry_best := INF ## the nearest the stalk of _quarry has come (flat metres)
var _quarry_best_at := 0.0 ## when it last came QUARRY_PROGRESS nearer
var _far_shot := false ## the stalk stalled within SHOOT_FAR: shoot from here
var _given_up := {} ## grazer id -> true: stalked QUARRY_STUCK without getting nearer
var quarries_given_up := 0
var _homes_tried := {} ## herd home index -> true once visited with nothing in view
var _home_goal := -1
var _still_since := -1.0
var _shot_sent_at := -1.0
var _side_goal := Vector3.INF
var _meat_before := -1
var _hunt_from := -1.0
var shots := 0
var arrow_hits := 0
var blocked_lines := 0
var grazers_seen := 0 ## most grazers one s2c_wildlife showed during the hunt
var herds_tried := 0
var skipped := {} ## step -> why the run left it out (not a failure); none today, every step plays
var hunted := ""
var cooked := ""
var _cook_sent_at := -1.0
var _cooked_at := -1.0
var _fires: Array = [] ## [Vector3 pos, seconds_left] from s2c_campfires
var _fires_at := -INF
var fire_for_cook := "" ## "camp" or "carried"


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
	net.needs_changed.connect(_on_needs)
	net.wildlife_changed.connect(_on_wildlife)
	net.swing_landed.connect(_on_landed)
	net.campfires_changed.connect(_on_campfires)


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
		"camp":
			_play_camp()
		"eat":
			_play_eat()
		"bow":
			_play_bow()
		"hunt":
			_play_hunt()
		"cook":
			_play_cook()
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
	return short_for(pack, [PICKAXE, WEAPON])


## What the pack still lacks for the workbench and the campfire; one already made (in the pack)
## or set down (`done`) counts as made.
static func camp_short(pack: Dictionary, done: Dictionary) -> Dictionary:
	return short_for(pack, CAMP, done)


## What the pack lacks to make every recipe in `recipes` that it doesn't hold yet and isn't
## in `done`: {item: count}, empty when nothing is short.
static func short_for(pack: Dictionary, recipes: Array, done: Dictionary = {}) -> Dictionary:
	var need := {}
	for recipe in recipes:
		if int(pack.get(recipe, 0)) > 0 or done.has(recipe):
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
	if _gather_for(wood_short(_pack)):
		if _play_craft(PICKAXE):
			_mark("pickaxe")
			step = "weapon"


var _short := {} ## what the gathering is for right now (_gather_for)


## Gathers toward `short` ({item: count}): true (standing still) once nothing is short.
func _gather_for(short: Dictionary) -> bool:
	_short = short
	if short.is_empty() and _pressed_at < 0.0 and _gather_until < 0.0:
		return true
	if _pressed_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _pressed_at > ANSWER_TIMEOUT:
			fail("no answer to gathering node %d within %.0f s" % [_target, ANSWER_TIMEOUT])
			_pressed_at = -1.0
			_drop_target()
		return false
	if _gather_until > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed > _gather_until:
			fail("gather on node %d never ended" % _target)
			_gather_until = -1.0
			_drop_target()
		return false
	if _target >= 0 and not _wants(ResourceNodes.get_by_id(_target)):
		_target = -1
	if _target < 0 or bot.elapsed - _target_since > _target_allowed:
		if _target >= 0:
			refusals["unreachable"] = int(refusals.get("unreachable", 0)) + 1
			_drop_target()
		_target = _pick_node()
		_target_since = bot.elapsed
		if _target >= 0:
			_target_allowed = walk_allowance(bot.my_pos, ResourceNodes.get_by_id(_target).pos)
		if _target < 0:
			_stop("nothing left in reach to gather (short %s)" % short)
			return false
	var node := ResourceNodes.get_by_id(_target)
	if not _walk_to(node.pos, GATHER_STOP):
		return false
	if bot.elapsed < _next_press:
		return false
	_pressed_at = bot.elapsed
	bot.send_play("c2s_gather_start", [_target])
	return false


func _drop_target() -> void:
	if _target >= 0:
		_skip[_target] = true
	_target = -1


func _wants(n: Dictionary) -> bool:
	return node_gives(n, _short, _pack)


## Whether gathering node `n` with this pack gives something `short` lacks: its item or one
## of its extras (scrub's berries), and the pack carries a tool it needs (stone wants the
## pickaxe; a tier 2 node wants a better one than the bot makes).
static func node_gives(n: Dictionary, short: Dictionary, pack: Dictionary) -> bool:
	if n.is_empty():
		return false
	var info := ResourceNodes.info(n)
	if bool(info.get("needs_tool", false)) and (int(info.get("tier", 1)) >= 2 or Gathering.tool_for(str(n.kind), pack) == ""):
		return false
	if short.has(str(info.get("item", ""))):
		return true
	for extra in (info.get("also", {}) as Dictionary):
		if short.has(str(extra)):
			return true
	return false


## How long a walk from `from` to `to` may take before the node counts as unreachable: never
## under NODE_WALK_TIMEOUT, and WALK_SLACK times the straight walk for a far one.
static func walk_allowance(from: Vector3, to: Vector3) -> float:
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	return maxf(NODE_WALK_TIMEOUT, d / GameConfig.WALK_SPEED * WALK_SLACK)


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


## Makes `recipe` (in hand, or at a bench we stand at): true once the pack holds `want` of it.
func _play_craft(recipe: String, want: int = 1) -> bool:
	bot.move = Vector2.ZERO
	var have := int(_pack.get(recipe, 0))
	if have >= want and _craft_sent_at < 0.0 and _crafting == "":
		_made.erase(recipe)
		return true
	if _made.has(recipe):
		if have > _craft_count_at:
			_made.erase(recipe) # the pack showed this one: make the next
		elif bot.elapsed - float(_made[recipe]) > CRAFT_TIMEOUT:
			_stop("made a %s but the pack never showed it: %s" % [recipe, _pack])
		return false # the yes came before s2c_inventory: wait for the pack
	if _craft_sent_at < 0.0:
		_crafting = recipe
		_craft_sent_at = bot.elapsed
		_craft_count_at = have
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
	if _hold(WEAPON):
		_mark("weapon")
		step = "ruin"


## Takes `item` in hand (keys 1 to 4): puts it on the bar first if it isn't there (c2s_hand_set),
## then holds its slot (c2s_hand). True once the bar shows it held.
func _hold(item: String) -> bool:
	var slot := _hands.find(item)
	if slot >= 0 and _held == slot:
		return true
	if _hand_sent_at > 0.0 and _want_hold == item and bot.elapsed - _hand_sent_at < HAND_TIMEOUT:
		return false
	if _hand_sent_at > 0.0 and _want_hold == item and slot < 0:
		_stop("the %s never came onto the hand bar (slots %s)" % [item, _hands])
		return false
	_want_hold = item
	_hand_sent_at = bot.elapsed
	if slot < 0:
		bot.send_play("c2s_hand_set", [bar_slot_for(_hands, [WEAPON, BOW, PICKAXE]), item])
	else:
		bot.send_play("c2s_hand", [slot])
	return false


## The bar slot to put something new on: an empty one, else the first holding nothing in `keep`
## (in order of what to keep longest: the last of `keep` goes first), else 0.
static func bar_slot_for(slots: PackedStringArray, keep: Array) -> int:
	var empty := slots.find("")
	if empty >= 0 or slots.is_empty():
		return maxi(empty, 0)
	for i in slots.size():
		if not keep.has(slots[i]):
			return i
	for k in range(keep.size() - 1, -1, -1):
		var i := slots.find(str(keep[k]))
		if i >= 0:
			return i
	return 0


func _on_hands(slots: PackedStringArray, held: int) -> void:
	_hands = slots
	_held = held
	if held >= 0 and held < slots.size() and slots[held] == _want_hold:
		_hand_sent_at = -1.0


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
	if peer == int(bot.my_id) and weapon == BOW and _shot_sent_at > 0.0:
		_shot_sent_at = bot.elapsed + seconds - SHOT_TIMEOUT + 0.3 # held still until the arrow is away
		shots += 1
		swung_with[weapon] = int(swung_with.get(weapon, 0)) + 1
		return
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
			_to_camp()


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
	if item == _placing and _place_sent_at > 0.0:
		_on_placed(item, ok, reason)
		return
	if item == "eat" and _eat_sent_at > 0.0:
		_on_ate(ok, reason, text)
		return
	if item == "cook" and _cook_sent_at > 0.0:
		_on_cooked(ok, reason, text)
		return
	if item != "search" or _search_sent_at < 0.0:
		return
	_search_sent_at = -1.0
	if ok:
		found = text
		_mark("loot")
		_loot_done_at = bot.elapsed
		if times.has("fight"):
			_to_camp()
		return
	refusals["search_" + reason] = int(refusals.get("search_" + reason, 0)) + 1
	if reason in ["empty", "none"]:
		_next_search_spot()
	else:
		_next_search = bot.elapsed + SEARCH_RETRY # busy, moved, stopped: stand and try again


# --- The camp and the meal ---

## The ruin is done: make camp next (the gathering state starts afresh).
func _to_camp() -> void:
	step = "camp"
	_target = -1
	_pressed_at = -1.0
	_gather_until = -1.0
	_reset_walk()


## Anything that comes at us while we camp and eat is dealt with first; true while fighting.
func _defend() -> bool:
	var w := _nearest_walker()
	if w.is_empty() or _walker_m(w) > ON_US or _pressed_at > 0.0 or _gather_until > 0.0:
		return false
	if _shot_sent_at > 0.0 or _craft_sent_at > 0.0:
		return true # a shot or a craft under way: it ends first
	bot.move = Vector2.ZERO
	if _hold(WEAPON): # the bow is no use this close: the club
		_fight(w)
	return true


func _play_camp() -> void:
	if _defend():
		return
	if not _gather_for(camp_short(_pack, placed)):
		return
	for item in CAMP:
		if placed.has(item):
			continue
		if not _play_craft(item):
			return
		_play_place(item)
		return
	_mark("camp")
	step = "eat"


## Sets `item` down in front of us (c2s_place, the B key). A refused spot (a node, the bench,
## wet ground) turns us a quarter and tries again; every fourth refusal walks on a few metres.
func _play_place(item: String) -> void:
	if _shift_goal != Vector3.INF:
		if not _walk_to(_shift_goal, 0.5):
			return
		_shift_goal = Vector3.INF
		_next_place = bot.elapsed + PLACE_SETTLE
	bot.move = Vector2.ZERO
	if _place_sent_at > 0.0:
		if bot.elapsed - _place_sent_at > ANSWER_TIMEOUT:
			_stop("no answer to setting down a %s within %.0f s" % [item, ANSWER_TIMEOUT])
		return
	if bot.elapsed < _next_place:
		return
	_place_tries += 1
	if _place_tries > PLACE_TRIES:
		_stop("found nowhere to set down a %s in %d tries (refused: %s)" % [item, PLACE_TRIES, place_refusals])
		return
	_placing = item
	_place_sent_at = bot.elapsed
	bot.send_play("c2s_place", [item])


func _on_placed(item: String, ok: bool, reason: String) -> void:
	_place_sent_at = -1.0
	_placing = ""
	if ok:
		placed[item] = true
		_place_tries = 0
		if item == "workbench":
			_bench_at = bot.my_pos
		elif item == "campfire":
			_fire_at = bot.my_pos
			if step == "cook":
				placed["carried"] = true
		# The fire goes behind us: the bench stands PLACE_DISTANCE in front, too close for one.
		bot.yaw = wrapf(bot.yaw + PI, -PI, PI)
		_next_place = bot.elapsed + PLACE_SETTLE
		return
	place_refusals[reason] = int(place_refusals.get(reason, 0)) + 1
	if reason in ["no_item", "too_many", "world_full", "unknown"]:
		_stop("setting down a %s was refused: %s" % [item, reason])
		return
	bot.yaw = wrapf(bot.yaw + PI * 0.5, -PI, PI)
	_next_place = bot.elapsed + PLACE_SETTLE
	if _place_tries % 4 == 0:
		_shift_goal = bot.my_pos + Vector3(sin(bot.yaw), 0.0, cos(bot.yaw)) * PLACE_SHIFT


static func has_food(pack: Dictionary) -> bool:
	for food in Needs.EAT_ORDER:
		if int(pack.get(food, 0)) > 0:
			return true
	return false


func _play_eat() -> void:
	if _defend():
		return
	if _ate_at < 0.0 and not has_food(_pack):
		_gather_for({"berries": 1}) # scrub gives a handful of berries with its fibre
		return
	if _eat_meal():
		_mark("eat")
		_ate_at = -1.0
		step = "bow"
		_reset_walk()


## Eats (c2s_place("eat"): the server picks the best food, Needs.EAT_ORDER) once any gather is
## over: true once s2c_needs shows the hunger up.
func _eat_meal() -> bool:
	if _ate_at > 0.0:
		bot.move = Vector2.ZERO
		if hunger > hunger_before:
			return true
		if bot.elapsed - _ate_at > EAT_TIMEOUT:
			_stop("ate %s but hunger stayed at %.0f" % [ate, hunger])
		return false
	if not _gather_for({}):
		return false # a gather still under way
	bot.move = Vector2.ZERO
	if _eat_sent_at > 0.0:
		if bot.elapsed - _eat_sent_at > ANSWER_TIMEOUT:
			_stop("no answer to eating within %.0f s" % ANSWER_TIMEOUT)
		return false
	if hunger < 0.0:
		_stop("the server never sent our hunger (s2c_needs)")
		return false
	hunger_before = hunger
	_eat_sent_at = bot.elapsed
	bot.send_play("c2s_place", ["eat"])
	return false


func _on_ate(ok: bool, reason: String, text: String) -> void:
	_eat_sent_at = -1.0
	if not ok:
		_stop("eating was refused: %s (%s; hunger %.0f, is the server's --hunger-start set?)" % [reason, text, hunger])
		return
	ate = text if ate == "" else "%s; %s" % [ate, text]
	_ate_at = bot.elapsed


func _on_needs(needs: Dictionary) -> void:
	if needs.has("hunger"):
		hunger = float(needs.hunger)


# --- The bow, the hunt and the cook ---

## What the pack still lacks for a short bow and a campfire to carry (unless it holds them) and
## ARROWS arrows: {item: count}.
static func bow_short(pack: Dictionary) -> Dictionary:
	var need := {}
	for recipe in [BOW, "campfire"]:
		if int(pack.get(recipe, 0)) <= 0:
			var needs: Dictionary = Crafting.RECIPES[recipe].needs
			for item in needs:
				need[item] = int(need.get(item, 0)) + int(needs[item])
	var crafts := arrow_crafts(pack)
	var per: Dictionary = Crafting.RECIPES[Weapons.ARROW].needs
	for item in per:
		need[item] = int(need.get(item, 0)) + int(per[item]) * crafts
	var out := {}
	for item in need:
		var short := int(need[item]) - int(pack.get(item, 0))
		if short > 0:
			out[item] = short
	return out


## Arrow crafts still to make for ARROWS in the pack.
static func arrow_crafts(pack: Dictionary) -> int:
	var makes := int(Crafting.RECIPES[Weapons.ARROW].makes)
	var lack := ARROWS - int(pack.get(Weapons.ARROW, 0))
	return 0 if lack <= 0 else ceili(float(lack) / float(makes))


func _play_bow() -> void:
	if _defend():
		return
	if not _gather_for(bow_short(_pack)):
		return
	for recipe in [BOW, "campfire"]:
		if int(_pack.get(recipe, 0)) > 0 and not _made.has(recipe):
			continue
		if _bench_at == Vector3.INF:
			_stop("no bench to make the %s at" % recipe)
			return
		if not _walk_to(_bench_at, 1.0):
			return
		if not _play_craft(recipe):
			return
	if not _play_craft(Weapons.ARROW, ARROWS):
		return
	if not _hold(BOW):
		return
	_mark("bow")
	var herd := nearest_herd_m(bot.my_pos, herd_homes(Wildlife.spawns()))
	stat("herd_m", snappedf(herd, 1.0))
	if herd > HUNT_REACH:
		_stop("no herd within %.0f m of the camp (nearest %.0f m)" % [HUNT_REACH, herd])
		return
	step = "hunt"
	_meat_before = int(_pack.get("raw_meat", 0))
	_hunt_from = bot.elapsed
	_reset_walk()


func _play_hunt() -> void:
	if _defend():
		return
	if int(_pack.get("raw_meat", 0)) > _meat_before:
		hunted = "%d raw meat" % (int(_pack.get("raw_meat", 0)) - _meat_before)
		_mark("hunt")
		step = "cook"
		_reset_walk()
		return
	if bot.elapsed - _hunt_from > HUNT_TIMEOUT:
		_stop("no grazer brought down within %.0f s of taking up the bow (%d shots, %d hit)" % [HUNT_TIMEOUT, shots, arrow_hits])
		return
	if _shot_sent_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _shot_sent_at > SHOT_TIMEOUT:
			_shot_sent_at = -1.0 # the draw was refused or lost: aim again
		return
	if not _hold(BOW):
		bot.move = Vector2.ZERO
		return
	if int(_pack.get(Weapons.ARROW, 0)) <= 0:
		_stop("out of arrows after %d shots (%d hit) and no grazer down" % [shots, arrow_hits])
		return
	if _side_goal != Vector3.INF:
		if _walk_to(_side_goal, 0.4) or bot.elapsed - _still_since > 4.0:
			_side_goal = Vector3.INF
			_still_since = -1.0
		return
	var g := _pick_grazer()
	if g.is_empty():
		_quarry = -1
		_still_since = -1.0
		_walk_to_herd()
		return
	if int(g.id) != _quarry:
		_quarry_best = INF
		_quarry_best_at = bot.elapsed
		_far_shot = false
	_quarry = int(g.id)
	_home_goal = -1
	var to := Vector2(g.pos.x - bot.my_pos.x, g.pos.z - bot.my_pos.z)
	if to.length() > SHOOT_FROM and not _far_shot:
		if to.length() < _quarry_best - QUARRY_PROGRESS:
			_quarry_best = to.length()
			_quarry_best_at = bot.elapsed
		elif bot.elapsed - _quarry_best_at > QUARRY_STUCK:
			if to.length() <= SHOOT_FAR:
				_far_shot = true # near enough for a full draw: from here
			else:
				_give_up_quarry(g.pos)
				return
		if not _far_shot:
			_still_since = -1.0
			_walk_to(g.pos, SHOOT_FROM)
			return
	if _far_shot and to.length() > SHOOT_FAR:
		_give_up_quarry(g.pos) # it wandered off past a long shot: not this one
		return
	bot.move = Vector2.ZERO
	if _still_since < 0.0:
		_still_since = bot.elapsed
	var aim := lead(g.pos, g.vel, Weapons.attack(BOW, DRAW).windup)
	var yaw := atan2(aim.x - bot.my_pos.x, aim.z - bot.my_pos.z)
	bot.yaw = yaw
	if bot.elapsed - _still_since < SHOT_SETTLE:
		return
	if not ArrowPath.reaches(bot.my_pos, aim, ArrowPath.stop(bot.my_pos, yaw, Weapons.reach(BOW, DRAW))):
		blocked_lines += 1 # a tree, a rock or a rise between us: step across and look again
		if _far_shot:
			_give_up_quarry(g.pos) # stalled and no clear line from here either: another one
			return
		var across := Vector2(-to.y, to.x).normalized() * SIDESTEP * (1.0 if blocked_lines % 2 == 1 else -2.0)
		_side_goal = bot.my_pos + Vector3(across.x, 0.0, across.y)
		_still_since = bot.elapsed
		return
	_shot_sent_at = bot.elapsed
	bot.send_play("c2s_attack", [DRAW, yaw])


## The stalk of _quarry (standing `at`) got nowhere: leave it be and look for another, and
## count its herd's home as tried, so with none left in view we walk on to the next herd.
func _give_up_quarry(at: Vector3) -> void:
	_given_up[_quarry] = true
	var homes := herd_homes(Wildlife.spawns())
	var best_d := INF
	var best := -1
	for i in homes.size():
		var d := flat_distance(homes[i], at)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		_homes_tried[best] = true
	quarries_given_up += 1
	_quarry = -1
	_far_shot = false
	_still_since = -1.0
	bot.move = Vector2.ZERO


## Where something at `pos` moving at `vel` (m/s, flat) will be in `seconds`.
static func lead(pos: Vector3, vel: Vector2, seconds: float) -> Vector3:
	return Vector3(pos.x + vel.x * seconds, pos.y, pos.z + vel.y * seconds)


## The grazer to stalk: the one we are on while it stands, else the nearest that isn't running.
func _pick_grazer() -> Dictionary:
	if bot.elapsed - _grazers_at > STALE_WILDLIFE:
		return {}
	var best := {}
	var best_d := INF
	for g in _grazers:
		if str(g.state) == "flee" or _given_up.has(int(g.id)):
			continue
		var d := flat_distance(g.pos, bot.my_pos)
		if int(g.id) == _quarry:
			return g
		if d < best_d:
			best_d = d
			best = g
	return best


## Nothing in view: walk to the nearest herd's home we haven't found empty.
func _walk_to_herd() -> void:
	var homes := herd_homes(Wildlife.spawns())
	if _home_goal < 0 or _homes_tried.has(_home_goal):
		_home_goal = -1
		var best_d := INF
		for i in homes.size():
			if _homes_tried.has(i):
				continue
			var d := flat_distance(homes[i], bot.my_pos)
			if d < best_d:
				best_d = d
				_home_goal = i
		if _home_goal < 0:
			_stop("walked to every herd and found no grazer standing")
			return
	if _walk_to(homes[_home_goal], HERD_SEEN):
		_homes_tried[_home_goal] = true # here, and nothing in view standing: the next herd
		herds_tried += 1


## Flat metres from `pos` to the nearest of `homes`, INF for none.
static func nearest_herd_m(pos: Vector3, homes: Array) -> float:
	var best := INF
	for h in homes:
		best = minf(best, flat_distance(h, pos))
	return best


## Every herd's home in herd order (Wildlife.spawns' entries carry their herd's home).
static func herd_homes(spawns: Array) -> Array:
	var homes := {}
	for sp in spawns:
		if not homes.has(int(sp.herd)):
			homes[int(sp.herd)] = sp.home
	var keys := homes.keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		out.append(homes[k])
	return out


func _on_wildlife(entries: PackedFloat32Array) -> void:
	var was := {}
	for g in _grazers:
		was[int(g.id)] = g
	var dt: float = bot.elapsed - _grazers_at
	_grazers = []
	for i in range(0, entries.size() - Wildlife.WIRE_STRIDE + 1, Wildlife.WIRE_STRIDE):
		var x := entries[i + 1]
		var z := entries[i + 2]
		var g := {"id": int(entries[i]), "pos": Vector3(x, Terrain.height(x, z), z),
			"state": Wildlife.STATES[clampi(int(entries[i + 4]), 0, Wildlife.STATES.size() - 1)], "vel": Vector2.ZERO}
		if was.has(g.id) and dt > 0.05 and dt < 1.0:
			var p: Vector3 = was[g.id].pos
			g.vel = Vector2(x - p.x, z - p.z) / dt
		_grazers.append(g)
	_grazers_at = bot.elapsed
	if step == "hunt":
		grazers_seen = maxi(grazers_seen, _grazers.size())


func _on_landed(peer: int, _kind: String, creature_ids: Array) -> void:
	if peer == int(bot.my_id) and step == "hunt" and not creature_ids.is_empty():
		arrow_hits += 1


func _play_cook() -> void:
	if _defend():
		return
	if int(_pack.get("cooked_meat", 0)) > 0 or _ate_at > 0.0:
		if _eat_meal():
			_mark("cook")
			_finish_run()
		return
	if _cooked_at > 0.0:
		bot.move = Vector2.ZERO
		if bot.elapsed - _cooked_at > CRAFT_TIMEOUT:
			_stop("cooked (%s) but the pack never showed cooked meat: %s" % [cooked, _pack])
		return # the yes came before s2c_inventory: wait for the pack
	if fire_for_cook == "":
		var d := flat_distance(_fire_at, bot.my_pos) if _fire_at != Vector3.INF else INF
		if d <= CAMP_FIRE_NEAR and _fire_left(_fire_at) > d / WALK_SPEED + FIRE_LEFT:
			fire_for_cook = "camp"
		elif int(_pack.get("campfire", 0)) > 0:
			fire_for_cook = "carried"
			_place_tries = 0
		else:
			_stop("the camp's fire is %.0f m off or burning out and we carry no other" % d)
			return
	if fire_for_cook == "carried" and not placed.has("carried"):
		_play_place("campfire") # _on_placed marks it "carried" and moves _fire_at here
		return
	if not _walk_to(_fire_at, COOK_STOP):
		return
	if _cook_sent_at > 0.0:
		if bot.elapsed - _cook_sent_at > ANSWER_TIMEOUT:
			_stop("no answer to cooking within %.0f s" % ANSWER_TIMEOUT)
		return
	_cook_sent_at = bot.elapsed
	bot.send_play("c2s_place", ["cook"])


## Seconds the fire nearest `at` (within a few metres) still burns, from s2c_campfires; 0 for none.
func _fire_left(at: Vector3) -> float:
	for f in _fires:
		if flat_distance(f[0], at) <= Campfires.PLACE_DISTANCE + 1.0:
			return float(f[1]) - (bot.elapsed - _fires_at)
	return 0.0


func _on_campfires(entries: PackedFloat32Array) -> void:
	_fires = []
	for i in range(0, entries.size() - 4, 5):
		_fires.append([Vector3(entries[i + 1], entries[i + 2], entries[i + 3]), entries[i + 4]])
	_fires_at = bot.elapsed


func _on_cooked(ok: bool, reason: String, text: String) -> void:
	_cook_sent_at = -1.0
	if not ok:
		_stop("cooking was refused: %s (%s)" % [reason, text])
		return
	cooked = text
	_cooked_at = bot.elapsed # s2c_inventory brings the cooked meat; _play_cook eats it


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


## The first step of STEPS the run never reached (and didn't skip for a reason), or "" when it
## played them all.
static func first_missing(done: Dictionary, left_out: Dictionary = {}) -> String:
	for s in STEPS:
		if not done.has(s) and not left_out.has(s):
			return s
	return ""


static func _dry(p: Vector3) -> bool:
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
	stat("stopped_at", first_missing(times, skipped))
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
	stat("placed", placed.keys())
	stat("place_refusals", place_refusals)
	stat("ate", ate)
	stat("shots", shots)
	stat("arrow_hits", arrow_hits)
	stat("blocked_lines", blocked_lines)
	stat("hunted", hunted)
	stat("cooked", cooked)
	stat("fire_for_cook", fire_for_cook)
	stat("grazers_seen", grazers_seen)
	stat("skipped", skipped)
	stat("herds_tried", herds_tried)
	stat("quarries_given_up", quarries_given_up)
	stat("at", [snappedf(bot.my_pos.x, 1.0), snappedf(bot.my_pos.z, 1.0)])
	if step == "hunt" or (why != "" and times.has("bow") and not times.has("hunt")):
		var homes := herd_homes(Wildlife.spawns())
		stat("herd_goal", [snappedf(homes[_home_goal].x, 1.0), snappedf(homes[_home_goal].z, 1.0)] if _home_goal >= 0 and _home_goal < homes.size() else [])
	stat("hunger", [snappedf(hunger_before, 1.0), snappedf(hunger, 1.0)])
	stat("pack_grew", pack_grew)
	stat("pack", _pack)
	var missing := first_missing(times, skipped)
	if missing != "" and why == "":
		fail("the basics run never got to %s (playing %s when time ran out)" % [missing, step])
	if times.has("loot") and not pack_grew:
		fail("the search paid out (%s) but the pack never grew" % found)
	if swings > 0 and int(swung_with.get(WEAPON, 0)) == 0:
		fail("fought with %s, not the %s it made" % [swung_with, WEAPON])
