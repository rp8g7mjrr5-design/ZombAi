extends Node
## Authoritative dedicated server. Clients send movement input and chat; the server owns
## every position, saves characters, and broadcasts snapshots at TICK_RATE.

var net: Node
var store: PlayerStore
var transport := "enet"
var port := GameConfig.DEFAULT_PORT

## peer_id -> session Dictionary
var sessions := {}
var tick := 0
var _pieces_tick := -1 ## the tick a piece last changed in (the snapshot settles players again then)
var _accum := 0.0
var _autosave_timer := 0.0
var _stop_file := ""
var _stopping := false
var _stop_check := 0.0
var _clock_sync_timer := 0.0
## Shifts the world clock, for testing and screenshots (e.g. --clock-offset=1200 jumps half a
## day). Leave it at 0 in production so every server restart keeps the same time.
var clock_offset := 0.0
## Slash commands run only when this is on (ChatCommands.dev_commands_on, set in start()).
## Off, a "/" line gets ChatCommands.NOT_FOR_CHAT and nothing else (chat is for talking).
## Unit tests set it themselves.
var dev_commands := false
## Which resource nodes are used up, and when they come back (see Gathering).
var gathering := Gathering.new_state()
## Unit tests only: when >= 0, now_seconds() returns this instead of the real clock, and with
## no net every message goes to test_outbox instead of the network.
var test_now := -1.0
var test_outbox: Array = []
## Unit tests only: when >= 0, now_unix() returns this (Unix seconds) instead of the real date.
var test_unix := -1
## The bot test's wipe phase only (--wipe-in, never an environment variable): seconds added to
## the real date so this world's wipe falls a set time after the server starts listening.
var unix_offset := 0
## Monthly wipes (WorldWipe): the rule (AIMMO_WIPE / --wipe, "never" unless set), the world
## spec it rolls new worlds from, and the store's record of the world running now ({} with
## wipes off, which is always the case on Ashgrove).
var wipe_rule := WipeSchedule.NEVER
var world_record := {}
var _wipe_cfg := {}
var _wipe_check := 0.0
var _wipe_warned := {}
## Peers the wipe sent off (peer id -> now_seconds() when they are dropped): the wipe's line goes
## out first and the connection is closed WIPE_SEND_OFF later, because closing at once threw the
## line away unsent (the bot test's wipe phase caught it: nobody was ever told why).
var _send_off := {}
const WIPE_SEND_OFF := 1.0
## Seconds until the next respawn sweep (see _respawn_nodes).
var _respawn_timer := 0.0
## Messages the server already produces but the current protocol has no RPC for yet (see
## _send). Logged once each so the gap is visible, never an error.
var _not_in_protocol := {}
## The grazers outside the meadow (Wildlife): stepped every tick, sent to whoever can see
## them every WILDLIFE_SEND_TICKS ticks (s2c_wildlife, protocol v6).
var wildlife := Wildlife.new_state()
## Ticks between s2c_wildlife sends: 4 at 20 Hz is 5 a second, plenty for animals that the
## client interpolates, at a quarter of the snapshot's bandwidth.
const WILDLIFE_SEND_TICKS := 4
## Where the grazers and walkers were sent over the last SwingTrack.SEEN_SECONDS (SwingTrack.remember):
## a blow lands on one where its swinger saw it, not only where it is now (_land_swing).
var seen_targets := {}
## After the last grazer leaves a player's view, the empty s2c_wildlife goes out this many
## sends in a row (it is unreliable, so one lost packet must not leave a herd frozen on screen).
const WILDLIFE_GOODBYES := 3
## Someone joined or left since the last tick: send everyone the new roster
## (once per tick, so eight players logging in at once is eight rosters, not 36).
var _roster_dirty := false
## How many players may be logged in at once (owner direction 8: a world for 2 to 8 friends).
## From --max-players or MAX_PLAYERS; 0 (unset) means no cap, so local runs and the bot test
## (8 main bots plus the extra ones) are never turned away. A login past the cap is refused
## with world_full_text() and never kicks anyone already in.
var max_players := 0
## The Zombai walkers (Gloam in the code): stepped every tick. Walkers rise near players on
## their own when gloam_on: on by default since the client draws them (owner, 2026-11-25:
## "we just need the Zombai"); `--gloam=0` / AIMMO_GLOAM=0 turns them off. The hidden /gloam
## dev command raises one bound to its caller either way. On the wire since v10, not saved.
var gloam := Gloam.new_state()
var gloam_on := false
## Test only (the bot test's basics run, which must be able to eat in its first minutes): a new
## character starts at this much hunger, not full. -1 (the default) is off. A command-line flag
## only, with no environment variable, so it can never be set on Railway.
var hunger_start := -1.0
var _round_said := "" ## the last night round _say_round logged, "round:wave"
## Placed campfires (Phase 2 build-ahead, Campfires): set down from the pack (place_request,
## through c2s_place from protocol v9, or the /place and /kindle dev commands), burn out on
## their own, and keep the Gloam walkers away (gloam_fires). s2c_campfires goes out to
## everyone on every change and at login.
## Not saved yet: a restart puts every fire out.
var campfires := Campfires.new_state()
## Workbenches players built and set down (Benches; protocol v15's s2c_benches). Each is a
## world structure (Building 2, migration 0014: store.load_structures), back at server start
## whoever is online; a bench still saved the old way (characters.bench, migration 0009) moves
## in at its owner's next login. Benches.placed mirrors this state so Crafting.near_bench
## counts every one. A bench's world_structures id is its "sid".
var benches := Benches.new_state()
## Building 3: the timber pieces players built (BuildPieces; protocol v24's s2c_pieces), each a
## world structure like a bench (its world_structures id is the piece's "sid"), back at server
## start whoever is online. BuildPieces.placed mirrors this, so MoveSolids stops you at walls.
var pieces := BuildPieces.new_state()
## Stacks dropped from packs, lying on the ground for anyone (GroundDrops; protocol v22's
## s2c_drops). Not saved: a restart or a wipe clears them.
var drops := GroundDrops.new_state()
## Ruin loot (Loot, step 2 of the survival plan): which loot spots were searched and when.
## `loot_spots` is RuinLayout.all_loot_spots() for the running world, `loot_ruins` Ruins.all().
## Not saved: a restart refills every spot.
var loot := Loot.new_state()
var loot_spots: Array = []
var loot_ruins: Array = []
var loot_rng := RandomNumberGenerator.new()
## A swing landing is a noise this loud (m), a finished gather this loud.
const SWING_NOISE := Gloam.NOISE_RADIUS
## "/gloam rescue" (bots, dev servers): the rig for Gloam.strike's rescue. It rises this close
## (in reach of bare hands), its arms up this long for a prey id no player has (peer ids start at 1).
const RESCUE_RIG_DISTANCE := 1.3
const RESCUE_RIG_WINDUP := 3.0
const RESCUE_RIG_PREY := 0
## "/gloam swat" (bots, dev servers): a hound rises this close with its bite already winding
## up on you, slower than a real one so a bot's jab over the wire lands in time (Gloam.HOUND_SWAT).
const SWAT_RIG_WINDUP := 1.5
## "/gloam kick" (bots, dev servers): a crawler rises this close, in bare hands' reach (1.4 m
## plus its 0.45 m) and 0.4 s of crawling short of starting its lunge (1.3 m).
const KICK_RIG_DISTANCE := 1.7
## "/gloam hitch" (bots, dev servers): a walker rises this close with its back to you, ambling
## away, just past where it senses you behind it (Gloam.SIGHT_BEHIND) and in bare hands' reach
## for the next few tenths of a second.
const HITCH_RIG_DISTANCE := 1.3
## "/gloam knock" (bots, dev servers): a walker rises HITCH_RIG_DISTANCE off, facing you, still
## recovering from a grab that missed for this long, so a bot's bare-handed haymaker over the wire
## meets the left side of its head before it can grab: it must be knocked to its right (Knockback).
const KNOCK_RIG_RECOVER := 2.0
## "/gloam feeding": where the rigged pack's carcass lies, so a hound wandering anywhere round it
## (Gloam.WANDER_RADIUS) stays past its sight (Gloam.HOUND_SIGHT) with FEED_RIG_MARGIN to spare,
## inside the view range. (It was 30 m, and a hound wandering 8 m our way came to 22 m and saw us.)
const FEED_RIG_MARGIN := 4.0
const FEED_RIG_DISTANCE := Gloam.HOUND_SIGHT + Gloam.WANDER_RADIUS + FEED_RIG_MARGIN
const LEGS_RIG_DISTANCE := 15.0 ## "/gloam legs": far enough off for a bot to see it come and loose a snap shot
const CROSSED_RIG_WINDUP := 2.0 ## "/gloam crossed": the grab's windup, slow enough for a bot's late dodge over the wire
const CROSSED_RIG_BEHIND := 0.9 ## ... and the second stands this far behind you
const FALTER_RIG_GAP := 2.2 ## "/gloam falter": the second rises this far behind the first, hunting you
const FLANK_RIG_GAP := 2.5 ## "/gloam flank": the second walker rises this far behind the first
## "/gloam reel" (bots, dev servers): how long the rigged walker reels, the bot's haymaker
## (0.4 s windup) plus the round trip inside it, and inside Gloam.FOLLOW_UP.
const REEL_RIG_SECONDS := 1.0
## "/gloam buried" (bots, dev servers): a brute rises in reach with its fists in the dirt this
## long (a slam dodged late: Gloam.BRUTE_BURIED), for two haymakers to floor it.
const BURIED_RIG_SECONDS := 3.0
const BOW_NOISE_SHARE := 0.4 ## a bow shot draws the Gloam from this share of a blow's radius
const GATHER_NOISE := Gloam.NOISE_RADIUS


func start(p_net: Node, args: Dictionary) -> void:
	net = p_net
	BuildPieces.guard_offline = true # a base is only attacked while its owner is online
	use_world(WorldGen.parse(CliArgs.setting(args, "world", "AIMMO_WORLD", "")))
	transport = CliArgs.setting(args, "transport", "AIMMO_TRANSPORT", "enet")
	port = CliArgs.setting(args, "port", "AIMMO_PORT", OS.get_environment("PORT") if OS.get_environment("PORT") != "" else str(GameConfig.DEFAULT_PORT)).to_int()
	_stop_file = CliArgs.setting(args, "stop-file", "AIMMO_STOP_FILE", "")
	clock_offset = CliArgs.setting(args, "clock-offset", "AIMMO_CLOCK_OFFSET", "0").to_float()
	var dev: Array = ChatCommands.dev_commands_on(args)
	dev_commands = dev[0]
	max_players = parse_max_players(CliArgs.setting(args, "max-players", "MAX_PLAYERS", ""))
	gloam_on = parse_gloam(args)
	hunger_start = parse_hunger_start(args)
	if hunger_start >= 0.0:
		print("[server] test only: new characters start at hunger %d" % int(hunger_start))
	print("[server] player cap: %s" % (str(max_players) if max_players > 0 else "none"))
	print("[server] dev commands: %s (%s)" % ["on" if dev_commands else "off", dev[1]])
	var data_dir := CliArgs.setting(args, "data-dir", "AIMMO_DATA_DIR", OS.get_user_data_dir())

	Engine.max_fps = 60
	store = PlayerStore.create_from_env(data_dir)
	if store is PgStore:
		(store as PgStore).migrations_dir = Migrator.default_dir()
	if not store.open():
		push_error("[server] storage failed to open: " + store.last_error)
		get_tree().quit(2)
		return
	print("[server] storage ready: ", "postgres" if store is PgStore else "json (dev only)")
	start_wipes(WipeSchedule.parse(CliArgs.setting(args, "wipe", "AIMMO_WIPE", "")), WorldGen.config())
	load_structures()

	var made := Transport.create_server(transport, port)
	if made[1] != OK:
		push_error("[server] could not listen on port %d (%s): %s" % [port, transport, error_string(made[1])])
		get_tree().quit(3)
		return
	# No client-to-client relay: clients only ever talk to the server, and the relay's own
	# ADD/DEL_PEER notices are sent without our _is_live() guard, so a peer that drops while
	# another joins or leaves logged "Unable to send packet on channel 0, max channels: 0".
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = made[0]
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	net.login_requested.connect(_on_login)
	net.input_received.connect(_on_input)
	net.chat_requested.connect(_on_chat)
	net.gather_start_requested.connect(_on_gather_start)
	net.gather_cancel_requested.connect(_on_gather_cancel)
	net.craft_requested.connect(_on_craft)
	net.unstuck_requested.connect(_on_unstuck)
	net.attack_requested.connect(_on_attack)
	net.look_requested.connect(_on_set_look)
	net.place_requested.connect(_on_place)
	net.pack_move_requested.connect(_on_pack_move)
	net.pack_drop_requested.connect(_on_pack_drop)
	net.dodge_requested.connect(_on_dodge)
	net.block_requested.connect(_on_block)
	net.crouch_requested.connect(_on_crouch)
	net.hand_requested.connect(_on_hand)
	net.hand_set_requested.connect(_on_hand_set)
	net.build_requested.connect(_on_build)
	net.chest_requested.connect(_on_chest)
	get_tree().set_auto_accept_quit(false)
	var wipe_in := parse_wipe_in(args)
	if wipe_in >= 0 and not world_record.is_empty():
		unix_offset = wipe_test_offset(int(world_record.wipes_at), int(Time.get_unix_time_from_system()), wipe_in)
		print("[server] test only: the date is moved so world %d wipes in %d s" % [int(world_record.id), wipe_in])
	print("[server] listening on port %d via %s, protocol v%d" % [port, transport, GameConfig.PROTOCOL_VERSION])
	print("[server] world clock: ", WorldClock.describe(world_seconds()))
	print("[server] world: ", describe_world())
	print("[server] resource nodes: ", ResourceNodes.describe())
	print("[server] wildlife: ", Wildlife.describe())
	print("[server] gloam: ", Gloam.describe(gloam_on))


## Runs this server on the world `cfg` names ({seed, size_m, gen_version}, as WorldGen.parse
## and WorldGen.config give it; from --world=seed:gen:size or AIMMO_WORLD). Unset or junk is
## Ashgrove (gen_version 0), today's world, exactly as before. A generated kingdom (gen 1) puts
## nodes, the tier-2 ring, herds, the bench and spawn where its seed says (Phase 1 part 3).
## Call before any player logs in: node ids and positions follow the world.
func use_world(cfg: Dictionary) -> void:
	WorldGen.apply(cfg)
	ResourceNodes.reset()
	gathering = Gathering.new_state()
	MoveSolids.set_nodes_down([]) # every node starts live, trunk and rock in the way
	wildlife = Wildlife.new_state()
	gloam = Gloam.new_state()
	campfires = Campfires.new_state()
	benches = Benches.new_state()
	Benches.publish([])
	pieces = BuildPieces.new_state()
	BuildPieces.publish([])
	drops = GroundDrops.new_state()
	loot = Loot.new_state()
	loot_ruins = Ruins.all()
	loot_spots = RuinLayout.all_loot_spots()
	MoveSolids.all() # the ruins' walls (about a second on a big island), now, not on the first step
	loot_rng.randomize()


## Turns monthly wipes on for world spec `cfg` when `rule` asks and the world is generated
## (WorldWipe.enabled), and runs the store's current world, or a new one if it is due. Needs the
## store open. Off, nothing changes.
func start_wipes(rule: String, cfg: Dictionary) -> void:
	wipe_rule = rule
	world_record = {}
	_wipe_warned.clear()
	if not WorldWipe.enabled(rule, cfg):
		print("[server] wipes: off" if rule == WipeSchedule.NEVER else "[server] wipes: off (Ashgrove never wipes; they need a generated world)")
		return
	_wipe_cfg = cfg.duplicate()
	var rec := WorldWipe.choose(store, cfg, now_unix())
	if rec.is_empty():
		push_error("[server] wipes: could not read or record the world (%s); running without wipes" % store.last_error)
		return
	world_record = rec
	use_world(WorldWipe.config_of(rec))
	print("[server] wipes: %s, world %d (seed %d), next wipe %s" % [rule, int(rec.id), int(rec.seed), WipeSchedule.describe(int(rec.wipes_at))])


## Unix seconds (UTC) now, for the wipe schedule.
func now_unix() -> int:
	return test_unix if test_unix >= 0 else int(Time.get_unix_time_from_system()) + unix_offset


## --wipe-in=N (test only, never an environment variable): the bot test's wipe phase moves the
## date so the running world's wipe falls N seconds after the server starts listening. -1 when
## unset or not a whole number; never below 0.
static func parse_wipe_in(args: Dictionary) -> int:
	if not args.has("wipe-in"):
		return -1
	var v := str(args["wipe-in"]).strip_edges()
	return maxi(0, int(v)) if v.is_valid_int() else -1


## The unix_offset that puts a world wiping at `wipes_at` `wipe_in` seconds after `real_now`.
static func wipe_test_offset(wipes_at: int, real_now: int, wipe_in: int) -> int:
	return wipes_at - real_now - wipe_in


## Warns everyone online at 60, 10 and 1 minutes, and wipes when the time comes.
func _tick_wipe(now: int) -> void:
	if world_record.is_empty():
		return
	var left := int(world_record.wipes_at) - now
	if left <= 0:
		wipe_now(now)
		return
	var say := 0
	for m in WipeSchedule.WARN_MINUTES:
		if left <= m * 60 and not _wipe_warned.has(m):
			_wipe_warned[m] = true
			say = m
	if say > 0:
		_broadcast_system(WipeSchedule.warning(say))


## The wipe: saves everyone, sends them off with a line saying why, and rolls the next world
## (new seed). Their packs are emptied when they come back (WorldWipe.on_login); the old world's
## record and everything they had stay in the store.
func wipe_now(now: int) -> void:
	print("[server] wipe: world %d ends, saving and sending everyone off" % int(world_record.id))
	_save_all()
	var leaving: Array = []
	for id in sessions.keys():
		if sessions.has(id) and sessions[id].logged_in:
			_send(id, "s2c_system", [WIPE_TEXT])
			_on_peer_disconnected(id) # saved, and out of the world: nothing more reaches it
			leaving.append(id)
	var rec := WorldWipe.roll(store, _wipe_cfg, now, false)
	if rec.is_empty():
		push_error("[server] wipe: could not record the new world (%s); trying again in an hour" % store.last_error)
		world_record.wipes_at = now + 3600
	else:
		world_record = rec
		_wipe_warned.clear()
		use_world(WorldWipe.config_of(rec))
		load_structures() # none yet: the old world's stay in the store with it
		print("[server] wipe: new world %d, %s; next wipe %s" % [int(rec.id), describe_world(), WipeSchedule.describe(int(rec.wipes_at))])
	for id in leaving: # dropped once the line has gone out (rolling the island can take seconds)
		_send_off[id] = now_seconds() + WIPE_SEND_OFF


## Closes the connections the wipe sent off once their WIPE_SEND_OFF has passed. A peer that
## already left is skipped.
func _drop_sent_off() -> void:
	var now := now_seconds()
	for id in _send_off.keys():
		if now < float(_send_off[id]):
			continue
		_send_off.erase(id)
		if net != null and multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(id):
			multiplayer.multiplayer_peer.disconnect_peer(id)


const WIPE_TEXT := "The island is wiped. Log back in to wash up on a new one."
const WASHED_UP_TEXT := "A new island. You wash up with nothing."


func _broadcast_system(text: String) -> void:
	for id in sessions:
		if sessions[id].logged_in:
			_send(id, "s2c_system", [text])


## Whether walkers rise on their own: `--gloam` (or `--gloam=0/1`) wins, then AIMMO_GLOAM
## (0/false/off turns them off). Unset is on (the Zombai are in the game, 2026-11-25). `env`
## is a name -> value lookup, for tests.
## --hunger-start=N (test only, never an environment variable): the hunger a new character
## starts at, clamped to 0..Needs.MAX; -1 when unset or not a number.
static func parse_hunger_start(args: Dictionary) -> float:
	if not args.has("hunger-start"):
		return -1.0
	var v := str(args["hunger-start"]).strip_edges()
	if not v.is_valid_float():
		return -1.0
	return clampf(v.to_float(), 0.0, Needs.MAX)


static func parse_gloam(args: Dictionary, env: Callable = Callable(OS, "get_environment")) -> bool:
	if args.has("gloam"):
		var v = args["gloam"]
		return true if typeof(v) == TYPE_BOOL else ChatCommands._truthy(str(v))
	var e := str(env.call("AIMMO_GLOAM")).strip_edges()
	return e == "" or ChatCommands._truthy(e)


## How far `place_on_this_world` looks for dry ground around a character saved in the water.
const NEAREST_DRY_M := 60.0
## Ring spacing for that search, in metres.
const NEAREST_DRY_STEP := 2.0
## How far above the waterline the dry ground they are moved to must be.
const DRY_ABOVE_WATER := 0.3


## A character comes back where they logged out whenever that ground is still dry on this
## world, even right at the waterline (a tideline, a river bank, a ford). Saved in the water,
## they come to on the nearest dry ground within NEAREST_DRY_M; out past the border, or far
## out in a lake or the sea, at this world's spawn. Only position changes: pack and
## everything else are untouched. On Ashgrove nobody is ever moved, so the live world behaves
## exactly as before. Returns true if it moved them.
static func place_on_this_world(ch: Dictionary) -> bool:
	if not WorldGen.is_kingdom():
		return false
	var x := float(ch.get("x", 0.0))
	var z := float(ch.get("z", 0.0))
	var lim := WorldGen.half_size() - 2.0
	var inside := absf(x) <= lim and absf(z) <= lim
	if inside and Terrain.height(x, z) >= Terrain.water_level():
		return false
	var to := nearest_dry(x, z) if inside else Vector3.INF
	if to == Vector3.INF:
		to = WorldGen.spawn_point()
	ch.x = to.x
	ch.y = to.y
	ch.z = to.z
	return true


## The nearest point at least DRY_ABOVE_WATER above the water within NEAREST_DRY_M of (x, z)
## and inside the map, searched in rings outward; Vector3.INF if there is none.
static func nearest_dry(x: float, z: float) -> Vector3:
	var lim := WorldGen.half_size() - 2.0
	var dry_at := Terrain.water_level() + DRY_ABOVE_WATER
	var r := NEAREST_DRY_STEP
	while r <= NEAREST_DRY_M + 0.001:
		var n := maxi(8, ceili(TAU * r / NEAREST_DRY_STEP))
		for i in n:
			var a := TAU * float(i) / float(n)
			var px := x + sin(a) * r
			var pz := z + cos(a) * r
			if absf(px) > lim or absf(pz) > lim:
				continue
			var h := Terrain.height(px, pz)
			if h >= dry_at:
				return Vector3(px, h, pz)
		r += NEAREST_DRY_STEP
	return Vector3.INF


## One line for the log: which world this is, where its spawn is and what ruins it has.
static func describe_world() -> String:
	var c := WorldGen.config()
	if not WorldGen.is_kingdom():
		return "Ashgrove (gen 0, 512 m)"
	var sp := WorldGen.spawn_point()
	return "kingdom seed %d, %d m (gen %d), spawn (%.0f, %.0f), %s" % [int(c.seed), int(c.size_m),
		int(c.gen_version), sp.x, sp.z, Ruins.describe()]


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()


func _process(delta: float) -> void:
	if store == null or _stopping:
		return
	if not _send_off.is_empty():
		_drop_sent_off()
	_accum += delta
	var steps := 0
	while _accum >= GameConfig.TICK_DT and steps < 5:
		_accum -= GameConfig.TICK_DT
		steps += 1
		_tick()
	if _accum > GameConfig.TICK_DT * 5:
		_accum = 0.0 # fell far behind; drop time rather than spiral
	_autosave_timer += delta
	if _autosave_timer >= GameConfig.AUTOSAVE_SECONDS:
		_autosave_timer = 0.0
		_save_all()
	_respawn_timer -= delta
	if _respawn_timer <= 0.0:
		_respawn_timer = RESPAWN_SWEEP_SECONDS
		_respawn_nodes(now_seconds())
	_clock_sync_timer += delta
	if _clock_sync_timer >= GameConfig.WORLD_TIME_SYNC_SECONDS:
		_clock_sync_timer = 0.0
		_broadcast_world_time()
	_stop_check += delta
	_wipe_check += delta
	if _wipe_check >= 5.0:
		_wipe_check = 0.0
		_tick_wipe(now_unix())
	if _stop_file != "" and _stop_check >= 0.5:
		_stop_check = 0.0
		if FileAccess.file_exists(_stop_file):
			shutdown()


func _tick() -> void:
	tick += 1
	var entries: Array
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var ch: Dictionary = s.character
		var p: Vector3
		var dodge: Dictionary = s.get("dodge", {})
		if Dodge.is_dashing(dodge, now_seconds()) or (not dodge.is_empty() and float(dodge.done) < 1.0):
			p = Dodge.advance(dodge, CharacterData.position(ch), now_seconds()) # the dash replaces the walk
		else:
			p = Movement.step(CharacterData.position(ch), s.move, GameConfig.TICK_DT)
		ch.x = p.x
		ch.y = p.y
		ch.z = p.z
		ch.yaw = s.yaw
	_tick_channels(now_seconds())
	_tick_searches(now_seconds())
	if tick % GameConfig.TICK_RATE == 0 and GroundDrops.expire(drops, now_seconds()):
		_drops_changed() # once a second: drops whose time ran out are gone for everyone
	_tick_vitals(now_seconds())
	_tick_swings(now_seconds())
	_tick_wildlife(now_seconds())
	_tick_campfires(now_seconds())
	# One clock reading for the walkers' step and their send: read twice, a trip or stumble
	# that ends between the two readings went out as "trip" with 0 s left.
	var gloam_now := now_seconds()
	_tick_gloam(gloam_now)
	if tick % WILDLIFE_SEND_TICKS == 0:
		_send_wildlife()
		_send_gloam(gloam_now)
		# Where everyone is shown the grazers and walkers now: a blow checks them there too.
		SwingTrack.remember(seen_targets, Wildlife.targets(wildlife) + Gloam.targets(gloam), gloam_now)
	_flush_inventories()
	_flush_roster()
	entries = snapshot_entries()
	if entries.is_empty():
		return
	for id in sessions:
		if sessions[id].logged_in:
			_send(id, "s2c_snapshot", [tick, entries, int(sessions[id].seq)])


## The snapshot's [id, x, y, z, yaw] for every logged-in player, read after the tick's walkers
## and blows. A piece that broke or came down this tick (a walker's blow, a siege) went out in
## s2c_pieces already: whoever stood on it is settled again first, so the snapshot never
## shows them on a floor the clients no longer have.
func snapshot_entries() -> Array:
	var entries: Array = []
	var settle := _pieces_tick == tick
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var ch: Dictionary = s.character
		if settle:
			var q := MoveSolids.settle(CharacterData.position(ch), float(ch.y))
			ch.x = q.x
			ch.y = q.y
			ch.z = q.z
		entries.append_array([id, float(ch.x), float(ch.y), float(ch.z), s.yaw])
	return entries


## Every logged-in player's position, for the grazers to watch.
func player_positions() -> Array:
	var out: Array = []
	for id in sessions:
		if sessions[id].logged_in:
			out.append(CharacterData.position(sessions[id].character))
	return out


## The grazers take one step (Wildlife.step). Returns the ids that bolted.
func _tick_wildlife(now: float) -> Array:
	return Wildlife.step(wildlife, player_positions(), now, GameConfig.TICK_DT, WorldClock.is_night(world_seconds()))


## Every logged-in player as Gloam.step wants them: [{id, pos}], plus `ashore` (where they
## came ashore) while they are in their safe first minute (Gloam.in_grace). A grace that ran
## out is ended for good, so walking back to your landing doesn't bring it back.
func gloam_players() -> Array:
	var out: Array = []
	var now := now_seconds()
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var p := {"id": id, "pos": CharacterData.position(s.character)}
		if bool(s.get("crouch", false)):
			p.crouch = true # v28: the dead a crouch fools see you less far (Crouch.sight_share)
		if in_ashore_grace(id, now):
			p.ashore = s.ashore_pos
		elif is_finite(float(s.get("ashore_at", -INF))):
			end_ashore_grace(id)
		out.append(p)
	return out


## Player `id` washes up here and now (a login, or coming to after a knock-down): their safe
## first minute starts (Gloam.ASHORE_GRACE, Gloam.ASHORE_RADIUS).
func came_ashore(id: int) -> void:
	var s: Dictionary = sessions[id]
	s.ashore_at = now_seconds()
	s.ashore_pos = CharacterData.position(s.character)


## Whether player `id` is still in their safe first minute ashore.
func in_ashore_grace(id: int, now: float = now_seconds()) -> bool:
	return ashore_grace_left(id, now) > 0.0


func ashore_grace_left(id: int, now: float = now_seconds()) -> float:
	if not sessions.has(id) or not sessions[id].logged_in:
		return 0.0
	var s: Dictionary = sessions[id]
	return Gloam.grace_left(s.get("ashore_pos", Vector3.ZERO), float(s.get("ashore_at", -INF)),
		CharacterData.position(s.character), now)


## The safe first minute is over for player `id` (ran out, walked off, or struck a walker).
func end_ashore_grace(id: int) -> void:
	if sessions.has(id):
		sessions[id].ashore_at = -INF


## Lit fires the walkers keep away from (Gloam.FIRE_KEEPAWAY): every placed campfire still
## burning. (A held torch joins them once torches can be held; backlog.)
func gloam_fires() -> Array:
	return Campfires.positions(campfires)


## --- Placed campfires (Phase 2 build-ahead) ---

## Player `id` sets down a campfire from their pack, in front of them (Campfires.place). Only
## "campfire" can be placed today. On success one campfire leaves the pack, everyone gets the
## new list (s2c_campfires) and the placer a line; a refusal costs nothing. This is what the
## /place dev command and c2s_place (protocol v9) run.
## Returns {ok, reason, text, fire_id}.
func place_request(id: int, item: String) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {"ok": false, "reason": "down", "text": Campfires.refusal_text("down"), "fire_id": -1}
	var s: Dictionary = sessions[id]
	var word := item.strip_edges().to_lower()
	if word in ["", "fire", "camp_fire"]:
		word = Campfires.ITEM
	if word in [Vitals.BANDAGE_ITEM, "bandages"]:
		return use_bandage(id)
	if word in [Vitals.CLOTH_BANDAGE_ITEM, "cloth_bandages"]:
		return use_bandage(id, Vitals.CLOTH_BANDAGE_ITEM)
	if word == "eat":
		return eat_request(id)
	if Needs.is_food(word):
		return eat_request(id, word)
	if word == "cook":
		return cook_request(id)
	if word == "search":
		return search_start(id)
	if word == "pickup":
		return pickup_request(id)
	if word == "drink" or Needs.is_drink(word):
		return drink_request(id)
	if word in [Benches.ITEM, "bench", "work_bench"]:
		return bench_request(id)
	if word == "door":
		return door_request(id)
	if word == "feed":
		return feed_request(id)
	if word == "beat":
		return beat_request(id)
	if word == "unbuild":
		return unbuild_request(id)
	if word == "repair":
		return mend_request(id)
	if word == "upgrade":
		return upgrade_request(id)
	if word != Campfires.ITEM:
		return _refuse_place("unknown")
	if Vitals.is_dead(vitals_of(id)):
		return _refuse_place("down")
	if not Inventory.has(s.character.inventory, Campfires.ITEM):
		return _refuse_place("no_item")
	var r := Campfires.place(campfires, str(s.character.name), CharacterData.position(s.character), float(s.get("yaw", 0.0)), now_seconds())
	if not r.ok:
		return _refuse_place(str(r.reason))
	take_item(id, Campfires.ITEM, 1)
	_lit(r.fire, s.character.name)
	return {"ok": true, "reason": "", "text": PLACED_TEXT, "fire_id": int(r.fire.id)}


## Player `id` puts a bandage from their pack on (owner direction, 2026-11-26: bandages).
## c2s_place("bandage") runs this (protocol v9's "use this from my pack", so no protocol
## bump); the client sends it on H. Refused ("no_item", "full", "busy", "dead") it costs
## nothing; on success one bandage leaves the pack and Vitals heals BANDAGE_HEAL over
## BANDAGE_SECONDS (the bar fills up through s2c_vitals). Returns {ok, reason, text, fire_id: -1}.
## Which bandage: `item` names one, or "" lets Vitals.pick_bandage choose (H sends "bandage":
## the cloth one when you're hurt by more than a plain one heals, 2026-11-30).
func use_bandage(id: int, item: String = "") -> Dictionary:
	var s: Dictionary = sessions[id]
	var inv: Dictionary = s.character.inventory
	var v := vitals_of(id)
	if item == "":
		item = Vitals.pick_bandage(v, Inventory.has(inv, Vitals.BANDAGE_ITEM), Inventory.has(inv, Vitals.CLOTH_BANDAGE_ITEM))
	var why := ""
	if item == "" or not Inventory.has(inv, item):
		why = "dead" if Vitals.is_dead(v) else "no_item"
	else:
		why = Vitals.apply_bandage(v, Vitals.bandage_heal(item))
	if why == "":
		take_item(id, item, 1)
	var text := Vitals.bandage_text("cloth" if why == "" and item == Vitals.CLOTH_BANDAGE_ITEM else why)
	return {"ok": why == "", "reason": why, "text": text, "fire_id": -1}


## Player `id` sets down a workbench from their pack, in front of them (Benches.place). Their
## old bench, if any, is taken away. On success one workbench leaves the pack, the bench is
## saved as a world structure at once (it cost real work; on the character if the store
## can't), and everyone gets s2c_benches.
## Returns {ok, reason, text, fire_id: -1}.
func bench_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var why := ""
	if Vitals.is_dead(vitals_of(id)):
		why = "down"
	elif not Inventory.has(s.character.inventory, Benches.ITEM):
		why = "no_item"
	if why != "":
		return {"ok": false, "reason": why, "text": Benches.refusal_text(why), "fire_id": -1}
	var spot := Benches.spot_in_front(CharacterData.position(s.character), float(s.get("yaw", 0.0)))
	var holder := BuildPieces.claim_owner_at(pieces, Vector2(spot.x, spot.z))
	if holder != "" and holder != str(s.character.name).to_lower():
		return {"ok": false, "reason": "claimed", "text": BuildPieces.refusal_text("claimed"), "fire_id": -1}
	var old_sid := int(Benches.owned_by(benches, str(s.character.name)).get("sid", -1))
	var r := Benches.place(benches, str(s.character.name), CharacterData.position(s.character), float(s.get("yaw", 0.0)),
		Campfires.positions(campfires))
	if not r.ok:
		return {"ok": false, "reason": str(r.reason), "text": Benches.refusal_text(str(r.reason)), "fire_id": -1}
	take_item(id, Benches.ITEM, 1)
	var sid := _bench_structure(str(s.character.name), r.bench)
	if old_sid >= 0 and store != null and not store.remove_structure(old_sid):
		push_error("[server] failed to take %s's old workbench out of the world: %s" % [s.character.name, store.last_error])
	# In the world's table now; only if that failed does it go on the character the old way.
	s.character.bench = "" if sid >= 0 else Benches.to_save(r.bench)
	if store != null and not store.save_character(s.character):
		push_error("[server] failed to save %s's workbench: %s" % [s.character.name, store.last_error])
	print("[bench] %s set down workbench %d at (%.1f, %.1f)%s, %d standing" % [s.character.name, int(r.bench.id),
		r.bench.pos.x, r.bench.pos.z, " (moved)" if r.moved else "", Benches.count(benches)])
	_benches_changed()
	return {"ok": true, "reason": "", "text": BENCH_MOVED_TEXT if r.moved else BENCH_PLACED_TEXT, "fire_id": -1}


## The hidden dev command /bench (bot test, dev servers only): lends you a workbench and sets
## it down in front of you through bench_request (every rule applies; a refusal takes the
## loan back). Returns the reply.
func bench_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	give_item(id, Benches.ITEM, 1)
	var r := bench_request(id)
	if not r.ok:
		take_item(id, Benches.ITEM, 1)
		return str(r.text)
	return "A workbench stands in front of you (workbench %d)." % int(Benches.owned_by(benches, str(s.character.name)).id)


const BENCH_PLACED_TEXT := "You set down your workbench. Stone tools and campfires are made here now."
const BENCH_MOVED_TEXT := "You set down your workbench here and take the old one apart."


## Puts the character's workbench, if it is still saved the old way (characters.bench, from
## before Building 2), back in the world at login (Benches.restore) and moves it into the
## world's table, so from then on it stands whoever is online. A bench the world can't hold any
## more (under water after a world change) is forgotten. One already standing (from the table)
## wins, and the old text is left as it is.
func _restore_bench(ch: Dictionary) -> void:
	var saved := str(ch.get("bench", ""))
	if saved == "":
		return
	var had := Benches.count(benches)
	var b := Benches.restore(benches, str(ch.name), saved)
	if b.is_empty():
		ch.bench = ""
		return
	if Benches.count(benches) != had and _bench_structure(str(ch.name), b) >= 0:
		ch.bench = "" # moved into world_structures
		print("[structures] %s's workbench moved into the world's table" % ch.name)
	if Benches.count(benches) != had:
		_benches_changed(str(ch.name)) # the newcomer gets the list with the world state


## Building 2: the world this server's structures belong to: [world_id (0 without wipes),
## world spec "seed:gen_version:size_m"].
func structures_world() -> Array:
	var cfg := WorldGen.config()
	return [int(world_record.get("id", 0)), "%d:%d:%d" % [int(cfg.seed), int(cfg.gen_version), roundi(float(cfg.size_m))]]


## Every workbench standing on this world (world_structures), back in place whoever is
## online: at server start and on a wipe's new world. The newest row wins if an owner somehow
## has two. Benches the ground can't hold any more are skipped, not removed.
func load_structures() -> void:
	if store == null:
		return
	var w := structures_world()
	var rows := store.load_structures(int(w[0]), str(w[1]))
	rows.reverse()
	var n := 0
	var built: Array = []
	for st in rows:
		if BuildPieces.is_kind(str(st.kind)):
			built.push_front(st) # oldest first: a wall comes back after the floor it stands on
			continue
		if str(st.kind) != Benches.ITEM:
			continue
		var b := Benches.restore_at(benches, str(st.owner), st.pos, float(st.turn))
		if b.is_empty() or b.has("sid"):
			continue
		b.sid = int(st.id)
		n += 1
	print("[structures] world %d (%s): %d workbench%s standing" % [int(w[0]), str(w[1]), n, "" if n == 1 else "es"])
	if n > 0:
		_benches_changed()
	var k := 0
	for st in built:
		var p := BuildPieces.restore(pieces, str(st.owner), str(st.kind), st.pos, float(st.turn),
			BuildPieces.legs_at(st.pos, float(st.turn)) if str(st.kind) == "foundation" else 0.0)
		if p.is_empty():
			continue
		p.sid = int(st.id)
		if str(st.kind) == "chest":
			p.items = BuildPieces.items_from_save(str(st.get("contents", "")))
		if int(st.get("tier", 0)) >= 1 and BuildPieces.STONE_COST.has(str(st.kind)):
			p.tier = 1
		if int(st.get("hp", 0)) > 0: # 0: a row from before Building 5, whole
			p.hp = float(mini(int(st.hp), BuildPieces.full_hp(p)))
		k += 1
	print("[structures] world %d: %d built piece%s standing" % [int(w[0]), k, "" if k == 1 else "s"])
	if k > 0:
		_pieces_changed()


## Records bench `b` of `owner` in the world's table and keeps its id on it ("sid"). The id,
## or -1 if the store couldn't (the caller then keeps it on the character).
func _bench_structure(owner: String, b: Dictionary) -> int:
	if store == null:
		return -1
	var w := structures_world()
	var sid := store.add_structure(int(w[0]), str(w[1]), {"owner": owner.to_lower(), "kind": Benches.ITEM, "tier": 0,
		"pos": b.pos, "turn": float(b.rot), "hp": 0})
	if sid < 0:
		push_error("[server] failed to record %s's workbench in the world: %s" % [owner, store.last_error])
		return -1
	b.sid = sid
	return sid


## Benches.placed follows the state, and everyone online gets the whole list.
func _benches_changed(skip_name: String = "") -> void:
	Benches.publish(Benches.list(benches))
	var entries := Benches.to_wire(benches)
	for pid in sessions:
		if sessions[pid].logged_in and str(sessions[pid].character.name) != skip_name:
			_send(pid, "s2c_benches", [entries])


## Seconds between two build requests per player: a click is one piece, and building a hut
## wall by wall is quick, so this only stops a broken client spamming the store.
const BUILD_GAP := 0.25
## Metres from you to the spot you build at (the client aims a few metres ahead).
const BUILD_REACH := 9.0
## How far a hammer's knocks carry to the Zombai (Gloam.noise): building is loud work.
const BUILD_NOISE := 22.0


func _on_build(id: int, kind: String, x: float, z: float, yaw: float) -> void:
	if not sessions.has(id) or not sessions[id].logged_in:
		return
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	if now - float(s.get("_last_build", -1000.0)) < BUILD_GAP:
		return
	s._last_build = now
	var r := build_request(id, kind, x, z, yaw)
	_send(id, "s2c_place_result", ["build", r.ok, str(r.reason), str(r.text)])


## Player `id` builds `kind` (BuildPieces.KINDS) at the flat point (x, z), facing `yaw`. Needs a
## hammer in the pack, their own workbench near, and the piece's cost (taken from the pack).
## The piece is saved as a world structure at once and everyone gets s2c_pieces.
## `feet_y`, when given, stands in for the builder's feet height (/raise's bedroll in the hut).
## Returns {ok, reason, text}.
func build_request(id: int, kind: String, x: float, z: float, yaw: float, feet_y: float = NAN) -> Dictionary:
	var s: Dictionary = sessions[id]
	var inv: Dictionary = s.character.inventory
	var k := kind.strip_edges().to_lower().left(16)
	var why := ""
	if not is_finite(x) or not is_finite(z) or not is_finite(yaw):
		why = "kind"
	elif Vitals.is_dead(vitals_of(id)):
		why = "down"
	elif not BuildPieces.is_kind(k):
		why = "kind"
	elif not Inventory.has(inv, BuildPieces.HAMMER):
		why = "no_hammer"
	elif not BuildPieces.can_pay(inv, k):
		why = "cost"
	if why != "":
		return {"ok": false, "reason": why, "text": BuildPieces.refusal_text(why)}
	var me := CharacterData.position(s.character)
	var aim := Vector2(x, z)
	if aim.distance_to(Vector2(me.x, me.z)) > BUILD_REACH:
		return {"ok": false, "reason": "reach", "text": BuildPieces.refusal_text("reach")}
	var name := str(s.character.name)
	var plan := BuildPieces.plan(pieces, name, k, aim, yaw, Benches.owned_by(benches, name), Benches.list(benches),
		me.y if is_nan(feet_y) else feet_y)
	if not plan.ok:
		return {"ok": false, "reason": str(plan.reason), "text": BuildPieces.refusal_text(str(plan.reason))}
	var need: Dictionary = BuildPieces.COST[k]
	for item in need:
		take_item(id, item, int(need[item]))
	var p := BuildPieces.add(pieces, plan)
	p.placed_at = now_seconds() # taken down within a minute, everything comes back
	var at := BuildPieces.centre(BuildPieces.base_of(pieces, name), p)
	var pos := Vector3(at.x, float(p.y), at.y)
	if store != null:
		var w := structures_world()
		var sid := store.add_structure(int(w[0]), str(w[1]), {"owner": name.to_lower(), "kind": k, "tier": 0, "pos": pos,
			"turn": BuildPieces.turn_of(BuildPieces.base_of(pieces, name), p), "hp": BuildPieces.max_hp(k)})
		if sid >= 0:
			p.sid = sid
		else:
			push_error("[server] failed to record %s's %s in the world: %s" % [name, k, store.last_error])
	if gloam_on:
		Gloam.noise(gloam, pos, now_seconds(), BUILD_NOISE)
	BuildPieces.hammered(name, now_seconds())
	print("[build] %s built a %s (piece %d) at (%.1f, %.1f), %d standing" % [name, k, int(p.id), pos.x, pos.z, pieces.pieces.size()])
	_pieces_changed()
	return {"ok": true, "reason": "", "text": ""}


const BEDROLL_IN_HUT := 0.5 ## metres from the hut's middle towards its back wall that /raise bedroll lays it


## The hidden dev command /raise <kind> (bot test, dev servers only): lends you a hammer and the
## cost, and builds `kind` (a foundation when blank) through build_request: a foundation two
## cells to your right (clear of the bench you just set down in front of you, and with nothing
## between you and its doorway), a wall on your
## newest foundation's +v edge, a doorway (and its door) on its -v edge, a floor or roof over
## it, a chest on the ground outside beside the doorway, a bedroll inside on its floor. The loan
## is taken back whatever happens. Returns the reply.
func raise_command(id: int, word: String) -> String:
	var s: Dictionary = sessions[id]
	var k := word.strip_edges().to_lower()
	if k == "":
		k = "foundation"
	if k == "feed": # feeds your newest brazier wherever you stand, with lent pine wood
		for item in BuildPieces.BRAZIER_FEED:
			give_item(id, item, int(BuildPieces.BRAZIER_FEED[item]))
		var fed := feed_request(id, true)
		if not fed.ok:
			for item in BuildPieces.BRAZIER_FEED:
				take_item(id, item, int(BuildPieces.BRAZIER_FEED[item]))
		return str(fed.text)
	if k == "tolling": # the bell tolls for your camp tonight (dev servers and the bot test)
		return toll_for(id, false) # (the reply is the line)
	if k == "threat": # how much your camp draws the dead, and how many more a wave sends
		var score := BuildPieces.threat(pieces, str(s.character.name), lit_braziers(), now_seconds())
		return "Threat: %d (%d more a wave)" % [score, BuildPieces.threat_tier(score)]
	if k == "ward": # whether a lit brazier wards where you stand (the bot checks it after feeding)
		var me := CharacterData.position(s.character)
		BuildPieces.wards = BuildPieces.ward_centres(pieces, lit_braziers())
		return "Warded here: %s" % ("yes" if BuildPieces.warded(me.x, me.z) else "no")
	if k == "shelter": # what shelter you stand in (the bot checks its own reading against it)
		return "Shelter here: %d" % shelter_of(id)
	if k == "batter":
		return batter_command(id)
	if k == "siege":
		return siege_command(id)
	if k == "stone":
		return stone_command(id)
	if k == "pitwalk":
		return pitwalk_command(id)
	if k == "pitrest":
		return pitrest_command(id)
	if not BuildPieces.is_kind(k):
		return BuildPieces.refusal_text("kind")
	var lent: Dictionary = BuildPieces.COST[k].duplicate()
	lent[BuildPieces.HAMMER] = 0 if Inventory.has(s.character.inventory, BuildPieces.HAMMER) else 1
	for item in lent:
		if int(lent[item]) > 0:
			give_item(id, item, int(lent[item]))
	var me := CharacterData.position(s.character)
	var yaw := float(s.get("yaw", 0.0))
	var ahead := Vector2(me.x, me.z) + Vector2(cos(yaw), -sin(yaw)) * BuildPieces.CELL * 2.0
	var name := str(s.character.name)
	var newest := {}
	for pid in pieces.pieces:
		var p: Dictionary = pieces.pieces[pid]
		if str(p.owner) == name.to_lower() and str(p.kind) == "foundation" and (newest.is_empty() or int(p.id) > int(newest.id)):
			newest = p
	if k != "foundation" and not newest.is_empty():
		var base := BuildPieces.base_of(pieces, name)
		var ax1: Vector2 = BuildPieces.axes(float(base.turn))[1]
		ahead = BuildPieces.centre(base, newest)
		if k == "wall":
			ahead += ax1 * BuildPieces.CELL * 0.45
		elif k == "doorway" or k == "door":
			ahead -= ax1 * BuildPieces.CELL * 0.45
		elif k == "chest": # on the ground outside, beside the doorway
			ahead += -ax1 * 2.7 - BuildPieces.axes(float(base.turn))[0] * 1.4
		elif k == "claim": # the boundary stone on the ground behind the hut
			ahead += ax1 * 3.4 + BuildPieces.axes(float(base.turn))[0] * 1.2
		elif k == "palisade": # a run of stakes behind the boundary stone, along the hut's back
			ahead += ax1 * 5.6 - BuildPieces.axes(float(base.turn))[0] * 1.0
		elif k == "bedroll": # inside the hut, on its floor towards the back wall, under the lid and
			ahead += ax1 * BEDROLL_IN_HUT # within a fire's warmth of the brazier behind it (Shelter's hearth)
		elif k == "barricade": # out in front of the doorway, across the way in
			ahead -= ax1 * 5.4
		elif k == "pit": # out in front, beside where the barricade goes
			ahead += -ax1 * 5.4 + BuildPieces.axes(float(base.turn))[0] * 3.2
		elif k == "brazier": # on the ground beside the boundary stone, towards you
			ahead += ax1 * 3.4 - BuildPieces.axes(float(base.turn))[0] * 1.6
		elif k == "drum": # beyond the brazier, clear of the stone
			ahead += ax1 * 3.4 - BuildPieces.axes(float(base.turn))[0] * 4.6
	if k == "gate": # on from the end of your newest run nearer you, the way that run goes
		var run := {}
		for pid in pieces.pieces:
			var p: Dictionary = pieces.pieces[pid]
			if str(p.owner) == name.to_lower() and BuildPieces.is_run(str(p.kind)) and (run.is_empty() or int(p.id) > int(run.id)):
				run = p
		if not run.is_empty():
			var ends: Array = BuildPieces.palisade_ends(run)
			var flat := Vector2(me.x, me.z)
			var near: Vector2 = ends[0] if (ends[0] as Vector2).distance_to(flat) <= (ends[1] as Vector2).distance_to(flat) else ends[1]
			var far: Vector2 = ends[1] if near == ends[0] else ends[0]
			ahead = near + (near - far).normalized() * BuildPieces.PALISADE_HALF.x
	# A bedroll in the hut is laid as if stood on its floor (the foundation's top can be more than a
	# step above the ground the bot stands on outside, on a slope).
	var feet_y := float(newest.y) if k == "bedroll" and not newest.is_empty() else NAN
	var r := build_request(id, k, ahead.x, ahead.y, yaw, feet_y)
	var back: Dictionary = {} if r.ok else BuildPieces.COST[k].duplicate()
	if int(lent[BuildPieces.HAMMER]) > 0:
		back[BuildPieces.HAMMER] = 1
	for item in back:
		take_item(id, item, int(back[item]))
	if not r.ok:
		return str(r.text)
	return "You raise a %s (%d pieces standing)." % [k, pieces.pieces.size()]


## Building 4: player `id` opens or shuts their door nearest them (BuildPieces.door_near; only
## its builder can). Not saved: a door comes back shut after a restart. c2s_place("door").
func door_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	var d := BuildPieces.door_near(pieces, str(s.character.name), CharacterData.position(s.character))
	if d.is_empty():
		return {"ok": false, "reason": "no_door", "text": BuildPieces.refusal_text("no_door"), "fire_id": -1}
	d.open = not bool(d.get("open", false))
	_pieces_changed()
	var what := "gate" if str(d.kind) == "gate" else "door"
	return {"ok": true, "reason": "open" if d.open else "shut", "text": ("You open the %s." if d.open else "You shut the %s.") % what, "fire_id": -1}


## Milestone 2: player `id` feeds their brazier nearest them (BuildPieces.brazier_near, or the
## newest anywhere when `anywhere`: the bot's /raise feed) BRAZIER_FEED pine wood. Its fire
## (a campfire entry with "brazier": its piece id, at the top of the basin) catches or burns
## BRAZIER_BURN longer, at most BRAZIER_MAX ahead. c2s_place("feed").
func feed_request(id: int, anywhere: bool = false) -> Dictionary:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	var b := BuildPieces.brazier_near(pieces, name, CharacterData.position(s.character))
	if anywhere:
		for pid in pieces.pieces:
			var p: Dictionary = pieces.pieces[pid]
			if str(p.owner) == name.to_lower() and str(p.kind) == "brazier" and (b.is_empty() or int(p.id) > int(b.id)):
				b = p
	if b.is_empty():
		return {"ok": false, "reason": "no_brazier", "text": BuildPieces.refusal_text("no_brazier"), "fire_id": -1}
	for item in BuildPieces.BRAZIER_FEED:
		if Inventory.count(s.character.inventory, item) < int(BuildPieces.BRAZIER_FEED[item]):
			return {"ok": false, "reason": "feed_cost", "text": BuildPieces.refusal_text("feed_cost"), "fire_id": -1}
	var now := now_seconds()
	var fire := brazier_fire_of(int(b.id))
	if not fire.is_empty() and float(fire.out_at) - now > BuildPieces.BRAZIER_MAX - BuildPieces.BRAZIER_BURN:
		return {"ok": false, "reason": "burning", "text": BuildPieces.refusal_text("burning"), "fire_id": -1}
	if fire.is_empty():
		if Campfires.count(campfires) >= Campfires.MAX_FIRES:
			return {"ok": false, "reason": "fires", "text": BuildPieces.refusal_text("fires"), "fire_id": -1}
		var fid := int(campfires.next_id)
		campfires.next_id = fid + 1
		fire = {"id": fid, "pos": BuildPieces.brazier_fire(b), "owner": name.to_lower(), "lit_at": now, "out_at": now,
			"brazier": int(b.id)}
		campfires.fires[fid] = fire
	fire.out_at = minf(maxf(float(fire.out_at), now) + BuildPieces.BRAZIER_BURN, now + BuildPieces.BRAZIER_MAX)
	for item in BuildPieces.BRAZIER_FEED:
		take_item(id, item, int(BuildPieces.BRAZIER_FEED[item]))
	print("[build] %s fed their brazier (piece %d): %d s left" % [name, int(b.id), roundi(float(fire.out_at) - now)])
	_broadcast_campfires()
	var minutes := maxi(1, roundi((float(fire.out_at) - now) / 60.0))
	return {"ok": true, "reason": "", "text": "You feed the brazier: it will burn for about %d minutes." % minutes, "fire_id": int(fire.id)}


## Who is online, for BuildPieces.asleep: a base is only attacked while its owner is here.
func _wake_owners() -> void:
	var on := {}
	for id in sessions:
		if sessions[id].logged_in:
			on[str(sessions[id].character.name).to_lower()] = true
	BuildPieces.awake = on


## The fire burning in brazier piece `pid`, or {}.
## Night rounds at your walls (base threat): when a wave arrives, each camp whose owner is
## online and at home (within THREAT_HOME of their boundary stone) draws BuildPieces.threat_tier
## more Zombai. They rise at the claim's edge (outside its ward) and walk in at the stone, drawn,
## and the owner hears it ("THREAT_TEXT"). Once a wave. Returns the risen ids.
const THREAT_HOME := BuildPieces.CLAIM_RADIUS + 10.0
const THREAT_RING := BuildPieces.CLAIM_RADIUS + 4.0
const THREAT_TEXT := "Something on the wind: the dead are drawn to your camp."


func _threat_rise(rounds: Dictionary, now: float, players: Array) -> Array:
	var out: Array = []
	var n := int(rounds.get("round", 0))
	if n <= 0 or not bool(rounds.get("wave", false)) or n == _threat_round:
		if not bool(rounds.get("wave", false)):
			_threat_round = 0 if n <= 0 else _threat_round
		return out
	_threat_round = n
	var lit := lit_braziers()
	var sp := WorldGen.spawn_point()
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var name := str(s.character.name)
		var c := BuildPieces.claim_of(pieces, name)
		if c.is_empty():
			continue
		var stone: Vector2 = c.at
		var me := CharacterData.position(s.character)
		if Vector2(me.x, me.z).distance_to(stone) > THREAT_HOME:
			continue
		var want := BuildPieces.threat_tier(BuildPieces.threat(pieces, name, lit, now_seconds()))
		var toll: Dictionary = _tolling.get(name.to_lower(), {})
		if not toll.is_empty():
			want = BuildPieces.tolling_tier(want)
		var came := 0
		for attempt in want * 6:
			if came >= want or Gloam.count(gloam) >= Gloam.MAX_WALKERS:
				break
			var a := loot_rng.randf() * TAU
			if not toll.is_empty():
				a = float(toll.angle) + loot_rng.randf_range(-TOLLING_SPREAD, TOLLING_SPREAD)
			var x := stone.x + cos(a) * THREAT_RING
			var z := stone.y + sin(a) * THREAT_RING
			if not Gloam.may_rise_at(x, z, players, sp):
				continue
			var w := Gloam.rise(gloam, Vector3(x, 0.0, z), now)
			w.state = "drawn"
			w.target = Vector3(stone.x, Terrain.height(stone.x, stone.y), stone.y)
			w.until = now
			out.append(int(w.id))
			came += 1
		if came > 0:
			_send(id, "s2c_system", [THREAT_TEXT if toll.is_empty() else TOLLING_COME_TEXT % str(toll.side)])
			print("[gloam] %d Zombai drawn to %s's camp (threat %d)" % [came, name, BuildPieces.threat(pieces, name, lit, now_seconds())])
	return out


## The Tolling (BuildPieces.TOLLING_*): at dusk, once a day, each owner at home whose camp
## scores enough may hear the far bell; that night's waves come at those walls doubled and
## more, from the side it tolled from (TOLLING_SPREAD either way). Cleared at dawn.
const TOLLING_SPREAD := 0.6
const TOLLING_TEXT := "A far bell tolls from the %s. Tonight the dead come for your camp in strength."
const TOLLING_COME_TEXT := "The Tolling: they come from the %s."


func _tolling_check(ws: float) -> void:
	var phase := WorldClock.phase(ws)
	if phase == "dawn" or phase == "day":
		_tolling.clear()
		return
	var day := WorldClock.day_number(ws)
	if phase != "dusk":
		return
	if day != _tolled_day:
		_tolled_day = day
		var lit := lit_braziers()
		for id in sessions:
			var s: Dictionary = sessions[id]
			if not s.logged_in:
				continue
			var name := str(s.character.name)
			if _at_home(id).is_empty():
				continue
			if BuildPieces.tolls(BuildPieces.threat(pieces, name, lit, now_seconds()), loot_rng.randf()):
				toll_for(id)
	if WorldClock.seconds_until_next_phase(ws) <= TOLLING_SOON:
		_tolling_soon()


## The Tolling announced a minute ahead (the roadmap's "announced a minute ahead"): once dark is
## TOLLING_SOON seconds off on a night the bell tolled, each of those owners online hears it
## again, nearer. Once a night.
const TOLLING_SOON := 60.0
const TOLLING_SOON_TEXT := "The bell again, nearer. The dead from the %s are a minute off."


func _tolling_soon() -> void:
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var toll: Dictionary = _tolling.get(str(s.character.name).to_lower(), {})
		if toll.is_empty() or bool(toll.get("warned", false)):
			continue
		toll.warned = true
		_send(id, "s2c_system", [TOLLING_SOON_TEXT % str(toll.side)])
		print("[gloam] the bell again for %s's camp: a minute off" % s.character.name)


## Player `id`'s boundary stone if they stand within THREAT_HOME of it, else {}.
func _at_home(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var c := BuildPieces.claim_of(pieces, str(s.character.name))
	if c.is_empty():
		return {}
	var me := CharacterData.position(s.character)
	return c if Vector2(me.x, me.z).distance_to(c.at as Vector2) <= THREAT_HOME else {}


## The bell tolls for player `id`'s camp tonight, from a side picked at random. Returns the line.
func toll_for(id: int, tell: bool = true) -> String:
	var s: Dictionary = sessions[id]
	var a := loot_rng.randf() * TAU
	var side := Gathering.direction_name(Vector3(cos(a), 0.0, sin(a)) * 10.0)
	_tolling[str(s.character.name).to_lower()] = {"angle": a, "side": side}
	var line := TOLLING_TEXT % side
	if tell:
		_send(id, "s2c_system", [line])
	print("[gloam] the bell tolls for %s's camp (from the %s)" % [s.character.name, side])
	return line


## The ids of the braziers whose fire burns.
func lit_braziers() -> Array:
	var out: Array = []
	for fid in campfires.fires:
		var b := int(campfires.fires[fid].get("brazier", -1))
		if b >= 0:
			out.append(b)
	return out


func brazier_fire_of(pid: int) -> Dictionary:
	for fid in campfires.fires:
		if int(campfires.fires[fid].get("brazier", -1)) == pid:
			return campfires.fires[fid]
	return {}


## Building 4: player `id` takes down their piece they look at (BuildPieces.target along the
## yaw their last input carried, as the client's build mode does), once nothing else of theirs
## leans on it (BuildPieces.can_remove). Everything comes back within a minute of building it,
## half after (BuildPieces.refund); what the pack can't hold is laid on the ground. The row is
## marked removed, never deleted. c2s_place("unbuild").
func unbuild_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	var me := CharacterData.position(s.character)
	var p := BuildPieces.target(pieces, name, me, float(s.get("yaw", 0.0)))
	if p.is_empty():
		return {"ok": false, "reason": "nothing", "text": BuildPieces.refusal_text("nothing"), "fire_id": -1}
	if str(p.kind) == "chest" and not (p.get("items", {}) as Dictionary).is_empty():
		return {"ok": false, "reason": "not_empty", "text": BuildPieces.refusal_text("not_empty"), "fire_id": -1}
	if not BuildPieces.can_remove(pieces, int(p.id)):
		return {"ok": false, "reason": "holds", "text": BuildPieces.refusal_text("holds"), "fire_id": -1}
	var at := BuildPieces.middle(pieces, p)
	var back := BuildPieces.refund(str(p.kind), now_seconds() - float(p.get("placed_at", -INF)), int(p.get("tier", 0)))
	BuildPieces.remove(pieces, int(p.id))
	if p.has("sid") and store != null and not store.remove_structure(int(p.sid)):
		push_error("[server] failed to take %s's %s out of the world: %s" % [name, p.kind, store.last_error])
	var parts := PackedStringArray()
	var dropped := false
	for item in back:
		var n := int(back[item])
		var got := give_item(id, item, n)
		if got < n:
			GroundDrops.add(drops, item, n - got, Vector3(at.x, Terrain.height(at.x, at.z), at.z), now_seconds())
			dropped = true
		parts.append("%d %s" % [n, Inventory.label(item)])
	if dropped:
		_drops_changed()
	print("[build] %s took down a %s (piece %d), %d standing" % [name, p.kind, int(p.id), pieces.pieces.size()])
	_pieces_changed()
	var got_text := " and nothing back" if parts.is_empty() else ": %s back" % ", ".join(parts)
	return {"ok": true, "reason": "", "text": "You take down the %s%s." % [BuildPieces.LABELS.get(str(p.kind), str(p.kind)), got_text], "fire_id": -1}


## How far from the one who put a walker down its cloth may land (m): inside GroundDrops.REACH,
## so the scrap is a step away and E picks it up (cloth_spot).
const CLOTH_FALL := 1.5

## Seconds between pieces lists sent for walkers' blows (bash_piece's `soon`).
const PIECE_SEND_GAP := 0.25
var _pieces_owed := false ## a walker's blow is not sent yet
var _pieces_sent_at := -1000.0 ## when the last pieces list went out


## Building 5: `amount` hit points off piece `pid` (a walker's blow, BuildPieces.BASH_DAMAGE),
## from `by` (for the log). When it breaks it goes, with everything it held up, and their rows
## are marked removed; otherwise its hit points are saved within HP_SAVE_SECONDS. Everyone gets
## the list, so the blow shows (the breaking look, BuiltPieces). Returns BuildPieces.damage's
## answer.
##
## `soon` (the walkers' blows): a blow that breaks nothing goes out at once only if no list went
## out in the last PIECE_SEND_GAP seconds; otherwise it is owed, and _tick_gloam sends it when
## the gap is up. A camp under twenty walkers resends its list a few times a second, not at every
## blow, to every player (a big camp's list is many kilobytes).
func bash_piece(pid: int, amount: float, by: String, soon: bool = false) -> Dictionary:
	var r := BuildPieces.damage(pieces, pid, amount)
	if r.is_empty():
		return r
	if bool(r.broken):
		for g in r.gone:
			_hp_dirty.erase(int(g.id))
			if g.has("sid") and store != null and not store.remove_structure(int(g.sid)):
				push_error("[server] failed to take broken piece %d out of the world: %s" % [int(g.id), store.last_error])
		var first: Dictionary = r.gone[0]
		print("[build] %s broke %s's %s (piece %d)%s, %d standing" % [by, first.owner, first.kind, pid,
			"" if r.gone.size() == 1 else " and %d more fell" % (r.gone.size() - 1), pieces.pieces.size()])
	else:
		_hp_dirty[pid] = true
		if soon and now_seconds() - _pieces_sent_at < PIECE_SEND_GAP:
			_pieces_owed = true
			return r
	_pieces_changed()
	return r


## Player `id` beats their alarm drum within reach by hand (calling friends home): it sounds
## for everyone near (BuildPieces.beat_drum). c2s_place("beat").
const NO_DRUM_TEXT := "No drum of yours to beat here."


func beat_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	var d := BuildPieces.drum_near(pieces, str(s.character.name), CharacterData.position(s.character))
	if d.is_empty():
		return {"ok": false, "reason": "nothing", "text": NO_DRUM_TEXT, "fire_id": -1}
	if not BuildPieces.beat_drum(d, now_seconds()):
		return {"ok": false, "reason": "sounding", "text": "", "fire_id": -1} # it is still sounding: nothing to say
	var drawn := _drum_noise(d)
	print("[build] %s beats their alarm drum (piece %d)%s" % [s.character.name, int(d.id), ", and %d of the dead hear it" % drawn if drawn > 0 else ""])
	_pieces_changed()
	return {"ok": true, "reason": "", "text": "", "fire_id": -1}


## Ticks between looks at the alarm drums' triplines (BuildPieces.beat_drums).
const DRUM_EVERY := 10
## How far a beating drum is heard by the dead (m): further than a swing or a hammer
## (Gloam.NOISE_RADIUS, BUILD_NOISE). A drum calls your friends home and the dead to it alike,
## so where you hang one is a choice: by the hut, or out at the line as a lure onto your stakes.
const DRUM_NOISE := 40.0


## Drum `p` (a piece) beats: every walker within DRUM_NOISE that isn't busy shambles to it
## (Gloam.noise), and the beat counts in its owner's din (BuildPieces.hammered), so a camp that
## drums a lot draws more at night. Returns how many it drew.
func _drum_noise(p: Dictionary) -> int:
	BuildPieces.hammered(str(p.owner), now_seconds()) # and it counts in the camp's din, like a hammer blow (base threat)
	if not gloam_on:
		return 0
	var at: Vector2 = p.at
	return Gloam.noise(gloam, Vector3(at.x, float(p.y), at.y), now_seconds(), DRUM_NOISE).size()


## Alarm drums a walker blundered into sound for everyone near (the "open" flag in s2c_pieces:
## the client beats it), and fall quiet again after DRUM_RING.
func _beat_drums(now: float) -> void:
	var r := BuildPieces.beat_drums(pieces, gloam, now)
	for p in r[0]:
		var drawn := _drum_noise(p)
		print("[gloam] %s's alarm drum (piece %d) is beating: the dead are at the line%s" % [p.owner, int(p.id), ", and %d more come to it" % drawn if drawn > 0 else ""])
	if not (r[0] as Array).is_empty() or not (r[1] as Array).is_empty():
		_pieces_changed()


## Send the pieces list a walker's blow owed (bash_piece's `soon`) once PIECE_SEND_GAP is up.
func _send_owed_pieces(now: float) -> void:
	if _pieces_owed and now - _pieces_sent_at >= PIECE_SEND_GAP:
		_pieces_changed()


## The hidden dev command "/raise siege" (bot test, dev servers only; Building 6): your newest
## wall, and the foundation under it (on a slope its raised side is what a walker meets first),
## are battered down to SIEGE_BLOWS blows from breaking, and a walker bound
## to you rises SIEGE_OUTSIDE metres outside it, so it walks into the wall on its way to you,
## beats on it and breaks through in seconds, the whole breach a real walker would make. It
## crumbles once it is through (`_siege_through`): a test, not a fight. Returns the reply.
func siege_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	var wall := {}
	for pid in pieces.pieces:
		var p: Dictionary = pieces.pieces[pid]
		if str(p.owner) == name.to_lower() and str(p.kind) == "wall" and (wall.is_empty() or int(p.id) > int(wall.id)):
			wall = p
	if wall.is_empty():
		return "No wall of yours to lay siege to."
	var base := BuildPieces.base_of(pieces, name)
	var at := BuildPieces.centre(base, wall)
	var fid := _foundation_near(name, at)
	var c: Vector2 = BuildPieces.centre(base, pieces.pieces[fid]) if fid >= 0 else at # out is away from it
	var out := (at - c).normalized() if at.distance_to(c) > 0.01 else Vector2(1, 0)
	wall.hp = minf(BuildPieces.hp_of(wall), BuildPieces.BASH_DAMAGE * SIEGE_BLOWS)
	_hp_dirty[int(wall.id)] = true
	var under: Dictionary = pieces.pieces.get(_foundation_near(name, at), {})
	if not under.is_empty(): # on a slope the walker meets the foundation's raised side first
		under.hp = minf(BuildPieces.hp_of(under), BuildPieces.BASH_DAMAGE * SIEGE_BLOWS)
		_hp_dirty[int(under.id)] = true
	_pieces_changed()
	var spot := at + out * SIEGE_OUTSIDE
	var w := Gloam.rise(gloam, Vector3(spot.x, 0.0, spot.y), now_seconds(), id)
	w.siege = true
	return "A Zombai rises outside your wall (walker %d)." % int(w.id)


const PITWALK_BEYOND := 2.4 ## metres past the pit's middle, on the far side from you, the walker rises
const PITWALK_NEAR := 3.0 ## closer to your pit than this and its arms would be up over the pit (no trip)


## The hidden dev command /raise pitwalk (bot test, dev servers only): a walker bound to you
## rises PITWALK_BEYOND past your newest stake pit, on the far side from you, already hunting
## you, so it walks straight at you across the pit (BuildPieces.spring_pits: it goes over on the
## stakes and climbs out). /raise pitrest lays it to rest. Returns the reply.
func pitwalk_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	var pit := {}
	for pid in pieces.pieces:
		var p: Dictionary = pieces.pieces[pid]
		if str(p.owner) == name.to_lower() and str(p.kind) == "pit" and (pit.is_empty() or int(p.id) > int(pit.id)):
			pit = p
	if pit.is_empty():
		return "No stake pit of yours to lead a walker over."
	var me := CharacterData.position(s.character)
	var at: Vector2 = pit.at
	var away := at - Vector2(me.x, me.z)
	if away.length() < PITWALK_NEAR:
		return "Stand back from your stake pit to lead a walker over it."
	pitrest_command(id)
	var spot := at + away.normalized() * PITWALK_BEYOND
	var w := Gloam.rise(gloam, Vector3(spot.x, 0.0, spot.y), now_seconds(), id)
	w.state = "hunt" # it has seen you: straight at you, over the pit (a bound walker doesn't weave)
	w.prey = id
	w.target = me
	w.yaw = atan2(me.x - spot.x, me.z - spot.y)
	s.pit_walker = int(w.id)
	return "A Zombai rises beyond your stake pit (walker %d)." % int(w.id)


## /raise pitrest: the walker /raise pitwalk raised crumbles where it stands, if it still does.
func pitrest_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var w := Gloam.get_by_id(gloam, int(s.get("pit_walker", -1)))
	s.pit_walker = -1
	if w.is_empty():
		return "No walker of your pit is standing."
	gloam.walkers.erase(w)
	return "The walker from your pit crumbles (walker %d)." % int(w.id)


## `owner`'s foundation nearest the flat point `at` (the one a wall there stands on), or -1.
func _foundation_near(owner: String, at: Vector2) -> int:
	var base := BuildPieces.base_of(pieces, owner)
	var best := -1
	var best_d := INF
	for pid in pieces.pieces:
		var f: Dictionary = pieces.pieces[pid]
		if str(f.owner) == owner.to_lower() and str(f.kind) == "foundation":
			var d := BuildPieces.centre(base, f).distance_to(at)
			if d < best_d:
				best_d = d
				best = int(pid)
	return best


const SIEGE_BLOWS := 3.0
const SIEGE_OUTSIDE := 1.4


## A /raise siege walker that broke through crumbles.
func _siege_through(wid: int) -> void:
	var w := Gloam.get_by_id(gloam, wid)
	if not w.is_empty() and bool(w.get("siege", false)):
		gloam.walkers.erase(w)
		print("[gloam] siege walker %d is through and crumbles" % wid)


## Seconds between saves of the hit points pieces lost: a wall under blows writes once in a
## while, not every blow (a restart loses at most this much of the damage).
const HP_SAVE_SECONDS := 5.0
var _hp_dirty := {} ## piece id -> true: hit points not saved yet
var _hp_saved_at := 0.0
var _pit_busy := {} ## stake pit id -> when the walker lying in it is up again (BuildPieces.spring_pits)
var _threat_round := 0 ## the night round whose wave last drew the dead to the camps (_threat_rise)
var _tolling := {} ## owner (lower case) -> {angle, side}: tonight the bell tolled for their camp
var _tolled_day := -1 ## the day whose dusk last rang the bells


func _save_piece_hp() -> void:
	if _hp_dirty.is_empty():
		return
	for pid in _hp_dirty:
		var p: Dictionary = pieces.pieces.get(pid, {})
		if store != null and p.has("sid") and not store.set_structure_hp(int(p.sid), maxi(1, roundi(BuildPieces.hp_of(p)))):
			push_error("[server] failed to save piece %d's hit points: %s" % [int(pid), store.last_error])
	_hp_dirty.clear()


## Building 5: player `id` mends their piece they look at (BuildPieces.target, as taking down)
## back to whole with the hammer, for half its cost (BuildPieces.repair_cost). The blows are a
## noise, like building. c2s_place("repair").
func mend_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	var inv: Dictionary = s.character.inventory
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	if not Inventory.has(inv, BuildPieces.HAMMER):
		return {"ok": false, "reason": "no_hammer", "text": BuildPieces.refusal_text("no_hammer"), "fire_id": -1}
	var me := CharacterData.position(s.character)
	var p := BuildPieces.target(pieces, name, me, float(s.get("yaw", 0.0)))
	if p.is_empty():
		return {"ok": false, "reason": "nothing", "text": BuildPieces.refusal_text("nothing"), "fire_id": -1}
	if not BuildPieces.needs_mending(p):
		return {"ok": false, "reason": "whole", "text": BuildPieces.refusal_text("whole"), "fire_id": -1}
	var need := BuildPieces.repair_cost(str(p.kind), int(p.get("tier", 0)))
	for item in need:
		if Inventory.count(inv, item) < int(need[item]):
			return {"ok": false, "reason": "mend_cost", "text": BuildPieces.refusal_text("mend_cost"), "fire_id": -1}
	for item in need:
		take_item(id, item, int(need[item]))
	p.hp = float(BuildPieces.full_hp(p))
	_hp_dirty[int(p.id)] = true
	_save_piece_hp()
	if gloam_on:
		Gloam.noise(gloam, BuildPieces.middle(pieces, p), now_seconds(), BUILD_NOISE)
	BuildPieces.hammered(name, now_seconds())
	print("[build] %s mended their %s (piece %d)" % [name, p.kind, int(p.id)])
	_pieces_changed()
	return {"ok": true, "reason": "", "text": "You mend the %s." % BuildPieces.LABELS.get(str(p.kind), str(p.kind)), "fire_id": -1}


## Milestone 2, the stone tier: player `id` builds their whole timber piece they look at
## (BuildPieces.target) up in stone with the hammer, for BuildPieces.STONE_COST: STONE_HP, and
## only a brute can hurt it. Mend it first if it is battered. Noise, like building; the tier
## is saved with its row at once. c2s_place("upgrade").
func upgrade_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	var inv: Dictionary = s.character.inventory
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down"), "fire_id": -1}
	if not Inventory.has(inv, BuildPieces.HAMMER):
		return {"ok": false, "reason": "no_hammer", "text": BuildPieces.refusal_text("no_hammer"), "fire_id": -1}
	var p := BuildPieces.target(pieces, name, CharacterData.position(s.character), float(s.get("yaw", 0.0)))
	if p.is_empty():
		return {"ok": false, "reason": "nothing", "text": BuildPieces.refusal_text("nothing"), "fire_id": -1}
	if not BuildPieces.can_upgrade(p):
		return {"ok": false, "reason": "no_stone", "text": BuildPieces.refusal_text("no_stone"), "fire_id": -1}
	if BuildPieces.needs_mending(p):
		return {"ok": false, "reason": "mend_first", "text": BuildPieces.refusal_text("mend_first"), "fire_id": -1}
	var need: Dictionary = BuildPieces.STONE_COST[str(p.kind)]
	for item in need:
		if Inventory.count(inv, item) < int(need[item]):
			return {"ok": false, "reason": "stone_cost", "text": BuildPieces.refusal_text("stone_cost"), "fire_id": -1}
	for item in need:
		take_item(id, item, int(need[item]))
	p.tier = 1
	p.hp = float(BuildPieces.full_hp(p))
	if store != null and p.has("sid") and not (store.set_structure_tier(int(p.sid), 1) and store.set_structure_hp(int(p.sid), BuildPieces.full_hp(p))):
		push_error("[server] failed to save %s's stone %s: %s" % [name, p.kind, store.last_error])
	if gloam_on:
		Gloam.noise(gloam, BuildPieces.middle(pieces, p), now_seconds(), BUILD_NOISE)
	BuildPieces.hammered(name, now_seconds())
	print("[build] %s built their %s (piece %d) up in stone" % [name, p.kind, int(p.id)])
	_pieces_changed()
	return {"ok": true, "reason": "", "text": "You build the %s up in stone." % BuildPieces.LABELS.get(str(p.kind), str(p.kind)), "fire_id": -1}


## The hidden dev command "/raise stone" (bot test, dev servers only): lends you the stone and
## builds your piece you look at up in stone through upgrade_request (every rule applies; the
## loan is taken back if it refuses). Returns the reply.
func stone_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var p := BuildPieces.target(pieces, str(s.character.name), CharacterData.position(s.character), float(s.get("yaw", 0.0)))
	var lent: Dictionary = BuildPieces.STONE_COST.get(str(p.get("kind", "")), {}).duplicate()
	for item in lent:
		give_item(id, item, int(lent[item]))
	var r := upgrade_request(id)
	if not r.ok:
		for item in lent:
			take_item(id, item, int(lent[item]))
	return str(r.text)


## The hidden dev command "/raise batter" (bot test, dev servers only): your piece you look at
## takes one walker's blow (bash_piece), and you are given what mending it costs (and a hammer
## if you have none), so a bot can
## see the blow land and mend it without a walker. Returns the reply.
func batter_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var p := BuildPieces.target(pieces, str(s.character.name), CharacterData.position(s.character), float(s.get("yaw", 0.0)))
	if p.is_empty():
		return BuildPieces.refusal_text("nothing")
	var r := bash_piece(int(p.id), BuildPieces.BASH_DAMAGE, str(s.character.name))
	if bool(r.broken):
		return "Your %s breaks." % p.kind
	var need := BuildPieces.repair_cost(str(p.kind), int(p.get("tier", 0)))
	if not Inventory.has(s.character.inventory, BuildPieces.HAMMER):
		need[BuildPieces.HAMMER] = 1
	for item in need:
		give_item(id, item, int(need[item]))
	return "Your %s takes a blow (%d of %d)." % [p.kind, roundi(float(r.hp)), BuildPieces.full_hp(p)]


func _on_chest(id: int, op: String, item: String, n: int) -> void:
	if not sessions.has(id) or not sessions[id].logged_in:
		return
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	if now - float(s.get("_last_chest", -1000.0)) < CHEST_GAP:
		return
	s._last_chest = now
	var r := chest_request(id, op, item, n)
	if not r.ok:
		_send(id, "s2c_place_result", ["chest", false, str(r.reason), str(r.text)])


## Seconds between two chest requests per player: one click moves one stack.
const CHEST_GAP := 0.08


## Building 4b: player `id` opens their chest nearest them, moves `n` of `item` between their
## pack and the chest they have open ("put", "take"), or shuts it ("close"). Only its builder
## can, in reach. Tools and weapons stay in the pack (their wear is yours). The chest's items
## are saved with its row at once, and the player gets s2c_chest. Returns {ok, reason, text}.
func chest_request(id: int, op: String, item: String, n: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var name := str(s.character.name)
	var me := CharacterData.position(s.character)
	var word := op.strip_edges().to_lower()
	if word == "close":
		s.chest = -1
		_send(id, "s2c_chest", [-1, {}])
		return {"ok": true, "reason": "", "text": ""}
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "down", "text": BuildPieces.refusal_text("down")}
	var c: Dictionary = {}
	if word == "open":
		c = BuildPieces.chest_near(pieces, name, me)
	elif pieces.pieces.has(int(s.get("chest", -1))):
		c = pieces.pieces[int(s.chest)]
		var m := BuildPieces.middle(pieces, c)
		if Vector2(m.x, m.z).distance_to(Vector2(me.x, me.z)) > BuildPieces.CHEST_REACH + 0.5:
			c = {} # walked off
	if c.is_empty() or str(c.kind) != "chest":
		s.chest = -1
		return {"ok": false, "reason": "no_chest", "text": BuildPieces.refusal_text("no_chest")}
	var items: Dictionary = c.items
	var k := item.strip_edges().to_lower()
	match word:
		"open":
			s.chest = int(c.id)
		"put":
			if not BuildPieces.chest_takes(k):
				return {"ok": false, "reason": "keep", "text": BuildPieces.refusal_text("keep")}
			var q := mini(mini(n, Inventory.count(s.character.inventory, k)), BuildPieces.chest_room(items, k))
			if q <= 0:
				return {"ok": false, "reason": "chest_full", "text": BuildPieces.refusal_text("chest_full")}
			if not take_item(id, k, q):
				return {"ok": false, "reason": "chest_full", "text": BuildPieces.refusal_text("chest_full")}
			items[k] = int(items.get(k, 0)) + q
			_save_chest(c)
		"take":
			var q := mini(n, int(items.get(k, 0)))
			var got := give_item(id, k, q) if q > 0 else 0
			if got <= 0:
				return {"ok": false, "reason": "full", "text": GroundDrops.text("full")}
			items[k] = int(items[k]) - got
			if int(items[k]) <= 0:
				items.erase(k)
			_save_chest(c)
		_:
			return {"ok": false, "reason": "kind", "text": BuildPieces.refusal_text("kind")}
	_send(id, "s2c_chest", [int(c.id), Inventory.to_wire(items)])
	return {"ok": true, "reason": "", "text": ""}


func _save_chest(c: Dictionary) -> void:
	if store != null and c.has("sid") and not store.set_structure_contents(int(c.sid), BuildPieces.items_to_save(c.items)):
		push_error("[server] failed to save chest %d: %s" % [int(c.id), store.last_error])


## BuildPieces.placed follows the state, and everyone online gets the whole list.
func _pieces_changed() -> void:
	BuildPieces.publish(BuildPieces.list(pieces))
	_settle_loose()
	_pieces_tick = tick
	_pieces_owed = false
	_pieces_sent_at = now_seconds()
	var doused := false # a brazier taken down or broken takes its fire with it
	for fid in campfires.fires.keys():
		var bid := int(campfires.fires[fid].get("brazier", -1))
		if bid >= 0 and not pieces.pieces.has(bid):
			campfires.fires.erase(fid)
			doused = true
	if doused:
		_broadcast_campfires()
	for pid in sessions:
		if sessions[pid].logged_in:
			_send(pid, "s2c_pieces", [BuildPieces.to_wire(pieces, str(sessions[pid].character.name))])


## A chest, bedroll or brazier whose floor broke or came down drops to what is under it now
## (BuildPieces.settle_loose), its stack and its fire with it; a world loaded from rows saved
## before it dropped settles the same way.
func _settle_loose() -> void:
	var dropped := BuildPieces.settle_loose(pieces)
	if dropped.is_empty():
		return
	BuildPieces.publish(BuildPieces.list(pieces))
	var moved := false
	for p in dropped:
		print("[build] %s's %s (piece %d) dropped to %.1f" % [p.owner, p.kind, int(p.id), float(p.y)])
		if str(p.kind) != "brazier":
			continue
		var fire := brazier_fire_of(int(p.id))
		if not fire.is_empty():
			fire.pos = BuildPieces.brazier_fire(p)
			moved = true
	if moved:
		_broadcast_campfires()


## What the placer is told when a fire catches.
const PLACED_TEXT := "You set down a campfire. It catches and will burn for about four hours."


func _refuse_place(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "text": Campfires.refusal_text(reason), "fire_id": -1}


func _lit(fire: Dictionary, who: String) -> void:
	print("[campfire] %s lit campfire %d at (%.1f, %.1f), %d burning" % [who, int(fire.id), fire.pos.x, fire.pos.z, Campfires.count(campfires)])
	_broadcast_campfires()


## The hidden dev command /kindle (bot test, dev servers only): lights a campfire in front of
## you without using one from the pack (the placement rules still apply). "/kindle status"
## says how the nearest fire within 20 m is doing. Returns the reply.
func kindle_command(id: int, arg: String) -> String:
	var s: Dictionary = sessions[id]
	var pos := CharacterData.position(s.character)
	if arg.strip_edges().to_lower() == "status":
		var close := Campfires.near(campfires, pos, 20.0)
		return "No campfire is burning near you." if close.is_empty() else Campfires.describe_fire(close[0], pos, now_seconds())
	var r := Campfires.place(campfires, str(s.character.name), pos, float(s.get("yaw", 0.0)), now_seconds())
	if not r.ok:
		return Campfires.refusal_text(str(r.reason))
	_lit(r.fire, s.character.name)
	return "A campfire catches in front of you (campfire %d)." % int(r.fire.id)


## Every tick: fires that burned down go out; everyone gets the new list, and their owner (if
## online) is told. Returns the fires that went out.
func _tick_campfires(now: float) -> Array:
	var out := Campfires.step(campfires, now)
	if out.is_empty():
		return out
	for f in out:
		print("[campfire] campfire %d burned down" % int(f.id))
		for pid in sessions:
			var s: Dictionary = sessions[pid]
			if s.logged_in and str(s.character.name).to_lower() == str(f.owner):
				_send(pid, "s2c_system", [BRAZIER_OUT_TEXT if f.has("brazier") else BURNED_DOWN_TEXT])
	_broadcast_campfires()
	return out


const BURNED_DOWN_TEXT := "Your campfire has burned down to ash."
const BRAZIER_OUT_TEXT := "Your brazier has burned out."
const BEDROLL_TEXT := "You come to on your bedroll."


## s2c_campfires(entries) to every logged-in player: the whole list (Campfires.to_wire),
## empty when the last one burns down.
func _broadcast_campfires() -> void:
	var entries := Campfires.to_wire(campfires, now_seconds())
	for pid in sessions:
		if sessions[pid].logged_in:
			_send(pid, "s2c_campfires", [entries])


## The walkers take one step: they rise near players (only when gloam_on), hunt, and grab.
## A grab hurts its player through Vitals (hurt), which can knock them down. Returns
## Gloam.step's result plus "risen".
func _tick_gloam(now: float) -> Dictionary:
	_wake_owners()
	var players := gloam_players()
	var night := WorldClock.is_night(world_seconds())
	var rounds := Gloam.night_round(world_seconds())
	if gloam_on:
		_say_round(rounds)
	BuildPieces.wards = BuildPieces.ward_centres(pieces, lit_braziers())
	_tolling_check(world_seconds())
	var risen: Array = Gloam.rise_near_players(gloam, players, now, night, rounds) if gloam_on else []
	if gloam_on:
		risen.append_array(_threat_rise(rounds, now, players))
	for wid in risen:
		if _walker_kind(int(wid)) == "sprinter":
			print("[gloam] a sprinter rose (walker %d)" % int(wid))
		var rw := Gloam.get_by_id(gloam, int(wid))
		if bool(rw.get("from_the_line", false)):
			print("[gloam] the dead get up on the battlefield's line (walker %d)" % int(wid))
		elif bool(rw.get("mouth", false)):
			print("[gloam] a dead stands in a barrow's doorway (walker %d)" % int(wid))
	var r := Gloam.step(gloam, players, gloam_fires(), now, GameConfig.TICK_DT, night)
	r.risen = risen
	for b in r.bashes:
		var struck: Dictionary = pieces.pieces.get(int(b.piece), {})
		var dealt := BuildPieces.bash_damage(_walker_kind(int(b.walker)), struck)
		var hit := bash_piece(int(b.piece), dealt, "walker %d" % int(b.walker), true)
		if str(struck.get("kind", "")) == "barricade" and dealt > 0.0 and BuildPieces.spike(gloam, int(b.walker), now):
			print("[gloam] walker %d died on a spiked barricade%s" % [int(b.walker), ", its cloth falls" if _stake_spoils() else ""])
			continue
		if bool(hit.get("broken", false)):
			_siege_through(int(b.walker))
	_send_owed_pieces(now_seconds())
	if tick % DRUM_EVERY == 0:
		_beat_drums(now)
	for sp in BuildPieces.spring_pits(pieces, gloam, now, _pit_busy):
		var paid := bool(sp.down) and _stake_spoils()
		print("[gloam] walker %d fell into a stake pit%s%s" % [int(sp.walker), " and died on the stakes" if bool(sp.down) else "", ", its cloth falls" if paid else ""])
	if now - _hp_saved_at >= HP_SAVE_SECONDS:
		_save_piece_hp()
		_hp_saved_at = now
	for wid in r.missed:
		var claws_before := int(gloam.get("claws", 0))
		if _close_call(int(wid), now) and Gloam.overreach(gloam, int(wid), now):
			print("[gloam] walker %d overreached and %s" % [int(wid), "buries its fists" if Gloam.steady(_walker_kind(int(wid))) else "stumbles"])
			if not (Gloam.get_by_id(gloam, int(wid)).get("quaked", []) as Array).is_empty():
				print("[gloam] brute %d's slam threw down walker %s" % [int(wid), Gloam.get_by_id(gloam, int(wid)).quaked])
				Gloam.get_by_id(gloam, int(wid)).quaked = []
			if int(gloam.get("claws", 0)) > claws_before:
				print("[gloam] walker %d clawed walker %d on its lunge" % [int(wid), int(Gloam.get_by_id(gloam, int(wid)).get("clawed", -1))])
	for g in r.grabs:
		var pid := int(g.player)
		if not sessions.has(pid) or not sessions[pid].logged_in:
			continue
		var s: Dictionary = sessions[pid]
		s.gloam_grabbed = int(s.get("gloam_grabbed", 0)) + 1
		var guarded := Guard.is_up(s.get("guard", {})) and Guard.covers(float(s.yaw), CharacterData.position(s.character), gloam_walker_pos(int(g.walker)))
		var v := vitals_of(pid)
		if guarded and not v.is_empty() and Guard.parries(s.guard, now, Vitals.is_winded(v, now)):
			# The parry (Combat 2): the guard went up in the last instant. Nothing gets
			# through, no stamina is paid, and the walker reels (Gloam.parried).
			Gloam.parried(gloam, int(g.walker), now, CharacterData.position(s.character)) # and rocked back a step
			s.parries = int(s.get("parries", 0)) + 1
			_send_block(pid, float(g.damage), "parry") # the hard crack, for everyone in view
			print("[gloam] walker %d's grab on %s was parried" % [int(g.walker), s.character.name])
			continue
		var kind := _walker_kind(int(g.walker))
		var crush := guarded and Gloam.crushes(kind)
		var hit := hurt(pid, float(g.damage), guarded, Gloam.CRUSH_SHARE if crush else Vitals.BLOCK_SHARE)
		if float(hit.get("blocked", 0.0)) > 0.0:
			s.blocked_grabs = int(s.get("blocked_grabs", 0)) + 1
			if not bool(hit.get("knocked_down", false)):
				# The thud on the guard, for everyone in view; a brute's slam crushes it
				# ("crush": a v23 client that doesn't know the word still hears a knock).
				_send_block(pid, float(hit.blocked), "crush" if crush else "")
		if crush and not bool(hit.get("knocked_down", false)):
			s.crushed_guards = int(s.get("crushed_guards", 0)) + 1
			_lower_guard(pid) # the arms are beaten down for CRUSH_LOCK (the client keeps asking while held)
			s.guard_beaten_until = now + Gloam.CRUSH_LOCK
		print("[gloam] walker %d %s %s for %d%s%s" % [int(g.walker), {"sprinter": "swiped", "brute": "slammed", "crawler": "clawed at", "hound": "bit"}.get(kind, "grabbed"),
			s.character.name, roundi(float(hit.get("taken", 0.0))),
			(" through a crushed guard" if crush else " through a block") if float(hit.get("blocked", 0.0)) > 0.0 else "",
			" and knocked them down" if bool(hit.get("knocked_down", false)) else ""])
	return r


## The server log's line when a night's wave starts or ends (Gloam.night_round). The client
## works the rounds out from the world clock itself, so nothing goes on the wire.
func _say_round(rounds: Dictionary) -> void:
	var key := "%d:%s" % [int(rounds.round), str(rounds.wave)]
	if key == _round_said:
		return
	_round_said = key
	var line := Gloam.describe_round(rounds)
	if line != "":
		print("[gloam] ", line)


## s2c_gloam to every logged-in player (protocol v10): the walkers within GameConfig.VIEW_RANGE
## of them, with the grab's windup, on the same 5 Hz beat and goodbye rule as s2c_wildlife.
## Nothing goes out while nobody has a walker in view.
func _send_gloam(now: float = -1.0) -> void:
	if now < 0.0:
		now = now_seconds() # tests send without a tick
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var entries := Gloam.to_wire_near(gloam, CharacterData.position(s.character), GameConfig.VIEW_RANGE, now)
		if entries.is_empty():
			var bye := int(s.get("gloam_bye", 0))
			if bye <= 0:
				continue
			s.gloam_bye = bye - 1
		else:
			s.gloam_bye = WILDLIFE_GOODBYES
		_send(id, "s2c_gloam", [entries])


## s2c_wildlife to every logged-in player: the grazers within GameConfig.VIEW_RANGE of them.
## Nothing to players with none in view, except WILDLIFE_GOODBYES empty sends once the last
## one leaves. A new login starts with none seen, so its first send is the herd in view.
func _send_wildlife() -> void:
	for id in sessions:
		var s: Dictionary = sessions[id]
		if not s.logged_in:
			continue
		var entries := Wildlife.to_wire_near(wildlife, CharacterData.position(s.character), GameConfig.VIEW_RANGE)
		if entries.is_empty():
			var bye := int(s.get("wildlife_bye", 0))
			if bye <= 0:
				continue
			s.wildlife_bye = bye - 1
		else:
			s.wildlife_bye = WILDLIFE_GOODBYES
		_send(id, "s2c_wildlife", [entries])


func _on_peer_connected(id: int) -> void:
	sessions[id] = {"logged_in": false, "character": {}, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1, "last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0, "channel": {}, "login_attempts": 0, "inv_dirty": false}
	print("[server] peer %d connected" % id)


func _on_peer_disconnected(id: int) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if GatherChannel.is_active(s.channel):
		gather_cancel(id, "disconnected")
	s.erase("search")
	sessions.erase(id)
	if s.logged_in:
		if not store.save_character(s.character):
			push_error("[server] failed to save %s on disconnect: %s" % [s.character.name, store.last_error])
		for other in sessions:
			if sessions[other].logged_in:
				_send(other, "s2c_player_left", [id])
				_send(other, "s2c_system", ["%s has left." % s.character.name])
		_roster_dirty = true
		print("[server] %s (peer %d) left, saved at %s" % [s.character.name, id, CharacterData.position(s.character)])
	else:
		print("[server] peer %d disconnected before logging in" % id)


func _on_login(id: int, protocol: int, username: String, password: String) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if s.logged_in:
		return
	s.login_attempts += 1
	if s.login_attempts > 5:
		_reject(id, "Too many attempts. Reconnect to try again.")
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	if protocol != GameConfig.PROTOCOL_VERSION:
		_reject(id, "Your game is out of date. Download the latest client from the Releases page.")
		return
	if is_world_full():
		_reject(id, world_full_text())
		print("[server] turned a login away: the world is full (%d / %d)" % [players_online(), max_players])
		return
	var name_err := Validation.check_name(username)
	if name_err != "":
		_reject(id, name_err)
		return
	var pw_err := Validation.check_password(password)
	if pw_err != "":
		_reject(id, pw_err)
		return
	var lc := Validation.canonical(username)
	for other in sessions:
		if sessions[other].logged_in and Validation.canonical(sessions[other].character.name) == lc:
			_reject(id, "That character is already online.")
			return

	var account := store.find_account(lc)
	var is_new := false
	if account.is_empty():
		account = store.create_account(username, lc, CryptoUtil.hash_password(password))
		if account.is_empty():
			_reject(id, "Could not create that account. Try another name.")
			if store.last_error != "":
				push_error("[server] create_account failed: " + store.last_error)
			return
		is_new = true
	elif not CryptoUtil.verify_password(password, account.password_hash):
		_reject(id, "Wrong password for that name.")
		return

	var ch := store.load_or_create_character(account)
	if ch.is_empty():
		push_error("[server] could not load character for %s: %s" % [lc, store.last_error])
		_reject(id, "The server could not load your character. Please try again soon.")
		return
	store.touch_login(account.id)
	if not sessions.has(id):
		return # disconnected while we were talking to the database
	s.logged_in = true
	var washed := WorldWipe.on_login(store, ch, world_record)
	if washed:
		Nights.new_world(ch) # a new island, a new run; the best is kept
	if Nights.tick(ch, world_seconds()): # a night you logged out in, before its dawn
		print("[nights] %s lived through night %d while away (days %d, best %d)" % [ch.name, Nights.last_night_id(world_seconds()), Nights.days(ch), Nights.best(ch)])
		if not washed and not store.save_character(ch):
			push_error("[server] could not save %s's days survived: %s" % [ch.name, store.last_error])
	if washed and not store.save_character(ch):
		push_error("[server] could not save %s after the wipe: %s" % [ch.name, store.last_error])
	place_on_this_world(ch)
	if is_new and hunger_start >= 0.0:
		Needs.set_hunger(ch, hunger_start) # test only (--hunger-start): a fresh bot can eat
	s.character = ch
	_restore_bench(ch) # before the world state goes out, so the newcomer gets their own bench too
	_relayout(ch) # an older save gets its grid places here (PackGrid)
	ch.hands = HandBar.to_save(HandBar.from_save(str(ch.get("hands", "")), ch.inventory)) # an older save gets its bar here
	s.yaw = ch.yaw
	s.vitals = Vitals.full() # not saved: every login starts at full health
	s.vitals_shown = Vitals.shown(s.vitals)
	came_ashore(id) # a quiet first minute where you wash up (Gloam.in_grace)
	_send(id, "s2c_login_result", [true, "Welcome to %s, %s!" % [WorldGen.world_name(), ch.name] if is_new else "Welcome back, %s." % ch.name, id, ch])
	_send(id, "s2c_world", [WorldGen.config()]) # v9: build this world before anything in it
	_send(id, "s2c_world_time", [world_seconds()])
	_send_vitals(id) # the bar starts right, before anything changes it
	s.hunger_tier = Needs.tier_of(ch)
	s.thirst_tier = Needs.thirst_tier_of(ch)
	_send_needs(id) # v12: hunger, once, then on every whole-point change
	_send_world_state(id)
	if washed and not is_new:
		_send(id, "s2c_system", [WASHED_UP_TEXT])
	if not world_record.is_empty():
		_send(id, "s2c_system", [WipeSchedule.notice(int(world_record.wipes_at), now_unix())])
	# Tell the newcomer about everyone already here, and everyone about the newcomer.
	for other in sessions:
		var o: Dictionary = sessions[other]
		if other == id or not o.logged_in:
			continue
		_send(id, "s2c_player_joined", [other, o.character.name, o.character.appearance_seed])
		_send(id, "s2c_look", [other, o.character.get("look", {})])
		_send(other, "s2c_player_joined", [id, ch.name, ch.appearance_seed])
		_send(other, "s2c_look", [id, ch.get("look", {})])
		_send(other, "s2c_system", ["%s has arrived." % ch.name])
	_roster_dirty = true
	print("[server] %s logged in as peer %d (%s) at %s" % [ch.name, id, "new" if is_new else "returning", CharacterData.position(ch)])


## Real seconds on the server's monotonic clock (what Gathering and GatherChannel call `now`).
func now_seconds() -> float:
	return test_now if test_now >= 0.0 else Time.get_ticks_msec() / 1000.0


## The authoritative world clock in world seconds (see WorldClock).
func world_seconds() -> float:
	return WorldClock.now_seconds(clock_offset)


func _broadcast_world_time() -> void:
	var t := world_seconds()
	for id in sessions:
		if sessions[id].logged_in:
			_send(id, "s2c_world_time", [t])


## The player cap from its setting: a whole number above 0, or 0 for no cap (unset, junk, 0
## or negative all mean no cap, so a typo never locks everyone out).
static func parse_max_players(raw: String) -> int:
	var t := raw.strip_edges()
	if not t.is_valid_int():
		return 0
	return maxi(t.to_int(), 0)


## Players logged in right now (a peer still at the login screen doesn't count).
func players_online() -> int:
	var n := 0
	for other in sessions:
		if sessions[other].logged_in:
			n += 1
	return n


func is_world_full() -> bool:
	return max_players > 0 and players_online() >= max_players


## What a player turned away by the cap reads on the login screen.
func world_full_text() -> String:
	return "The world is full (%d / %d). Try again soon." % [players_online(), max_players]


func _reject(id: int, msg: String) -> void:
	_send(id, "s2c_login_result", [false, msg, id, {}])


func _on_input(id: int, seq: int, move: Vector2, yaw: float) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if not s.logged_in or seq <= s.seq:
		return
	s.seq = seq
	if not is_finite(move.x) or not is_finite(move.y):
		move = Vector2.ZERO
	s.yaw = wrapf(yaw, -PI, PI) if is_finite(yaw) else s.yaw
	# Your body is committed to a swing until its blow lands: you face the way you swung, so
	# what everyone sees you swing at is what the blow is checked against (_land_swing).
	var sw: Dictionary = s.get("swing", {})
	if not sw.is_empty() and not bool(sw.landed):
		# ... turning only after the walker it settled on, within SwingTrack's bound.
		if is_finite(yaw) and SwingTrack.tracks(str(sw.weapon)):
			sw.yaw = SwingTrack.follow(float(sw.get("yaw0", sw.yaw)), wrapf(yaw, -PI, PI), float(sw.started), now_seconds(), float(sw.lands_at))
		s.yaw = float(sw.yaw)
	# Full speed only where you face: a backpedal is a walk (Movement.limit_for_facing).
	s.move = Movement.limit_for_facing(move, float(s.yaw))
	if Guard.is_up(s.get("guard", {})):
		s.move = Guard.limit_move(s.move) # a guard is held at a walk (Guard.SPEED)
	if bool(s.get("crouch", false)):
		s.move = Crouch.limit_move(s.move) # crouched, you creep (Crouch.SPEED)


func _on_chat(id: int, text: String) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if not s.logged_in:
		return
	var now := now_seconds()
	var clean := Validation.clean_chat(text)
	if clean == "":
		return
	# Talk and slash commands have separate cooldowns: a press of E (sent as /gather until
	# protocol v3) must not eat the line a player just typed, and the other way round.
	var key := "last_command" if ChatCommands.is_command(clean) else "last_chat"
	if now - float(s.get(key, -1000.0)) < GameConfig.CHAT_COOLDOWN:
		# Never drop a line silently: say so, at most once per cooldown window.
		if now - float(s.get("last_too_fast", -1000.0)) >= GameConfig.CHAT_COOLDOWN:
			s.last_too_fast = now
			_send(id, "s2c_system", [ChatCommands.TOO_FAST])
		return
	s[key] = now
	if ChatCommands.is_command(clean) and not dev_commands:
		# Chat is for talking (owner direction 1): nothing runs, nothing is broadcast.
		_send(id, "s2c_system", [ChatCommands.NOT_FOR_CHAT])
		return
	if ChatCommands.is_gather(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [gather(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_hurt(clean) or ChatCommands.is_vitals(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		var reply := vitals_command(id, clean)
		if reply != "": # a knock-down already said what happened
			_send(id, "s2c_system", [reply])
		return
	if ChatCommands.is_gloam(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [gloam_command(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_place(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [place_request(id, ChatCommands.argument(clean)).text])
		return
	if ChatCommands.is_loot(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [loot_command(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_kindle(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [kindle_command(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_bench(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [bench_command(id)])
		return
	if ChatCommands.is_raise(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [raise_command(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_archery(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [archery_command(id, ChatCommands.argument(clean))])
		return
	if ChatCommands.is_lure(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [lure_command(id)])
		return
	if ChatCommands.is_craft(clean):
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [craft(id, "" if ChatCommands.name_of(clean) == "recipes" else ChatCommands.argument(clean))])
		return
	if ChatCommands.is_command(clean):
		var online: Array = []
		for other in sessions:
			if sessions[other].logged_in:
				online.append(sessions[other].character.name)
		var reply := ChatCommands.run(clean, {"world_seconds": world_seconds(), "online": online, "inventory": s.character.inventory})
		print("[chat] %s ran %s" % [s.character.name, clean.substr(0, 40)])
		_send(id, "s2c_system", [reply])
		return
	print("[chat] %s: %s" % [s.character.name, clean])
	for other in sessions:
		if sessions[other].logged_in:
			_send(other, "s2c_chat", [s.character.name, clean])


## c2s_gather_start(node_id): press E at a node. Only logged-in players; a bad id is
## answered like any refusal (gather_request).
func _on_gather_start(id: int, node_id: int) -> void:
	if not _play_allowed(id, "_last_gather_start"):
		return
	gather_request(id, node_id)


## c2s_gather_cancel(): the player let go. No charge used, no cooldown spent.
func _on_gather_cancel(id: int) -> void:
	if not sessions.has(id) or not sessions[id].logged_in:
		return
	gather_cancel(id, "stopped")


## c2s_unstuck(): the Esc menu's "Return to Spawn Meadow".
func _on_unstuck(id: int) -> void:
	if not _play_allowed(id, "_last_unstuck"):
		return
	unstuck_request(id)


## c2s_craft(recipe_id): the crafting window's Make button.
func _on_craft(id: int, recipe_id: String) -> void:
	if not _play_allowed(id, "_last_craft"):
		return
	craft_request(id, recipe_id)


## c2s_attack(kind, yaw): a swing (protocol v7).
func _on_attack(id: int, kind: String, yaw: float) -> void:
	if not _play_allowed(id, "_last_attack"):
		return
	attack_request(id, kind, yaw)


## c2s_dodge(yaw): a dodge (protocol v16).
func _on_dodge(id: int, yaw: float) -> void:
	if not _play_allowed(id, "_last_dodge"):
		return
	dodge_request(id, yaw)


## c2s_block(raised): right click held or let go (protocol v18). Lowering is never rate
## limited, so a quick tap can't leave a guard stuck up; raising shares the play gap.
func _on_block(id: int, raised: bool) -> void:
	if raised and not _play_allowed(id, "_last_block"):
		return
	block_request(id, raised)


## c2s_crouch(down): C held or let go (protocol v28). Standing up is never rate limited, so a
## quick tap can't leave you stuck low; going down shares the play gap.
func _on_crouch(id: int, down: bool) -> void:
	if down and not _play_allowed(id, "_last_crouch"):
		return
	crouch_request(id, down)


## c2s_set_look(look): the character-creation window saved a look (protocol v8).
func _on_set_look(id: int, look: Dictionary) -> void:
	if not _play_allowed(id, "_last_look"):
		return
	set_look(id, look)


## c2s_place(item): set a campfire down from the pack, or put a bandage on (protocol v9). The answer goes to the
## placer as s2c_place_result; a fire that catches reaches everyone as s2c_campfires.
func _on_place(id: int, item: String) -> void:
	if not _play_allowed(id, "_last_place"):
		return
	var r := place_request(id, item)
	var word := item.strip_edges().to_lower().left(32)
	if word == "search":
		if not r.ok:
			_send(id, "s2c_place_result", ["search", false, str(r.reason), str(r.text)])
		return # a search that started answers when it ends (_finish_search)
	if word == "pickup":
		_send(id, "s2c_place_result", ["pickup", r.ok, str(r.reason), str(r.text)])
		return
	if r.ok:
		if word in [Vitals.BANDAGE_ITEM, "bandages"]:
			word = Vitals.BANDAGE_ITEM
		elif word == "eat" or Needs.is_food(word):
			word = "eat"
		elif word == "drink" or Needs.is_drink(word):
			word = "drink"
		elif word in [Benches.ITEM, "bench", "work_bench"]:
			word = Benches.ITEM
		elif word in ["door", "unbuild", "repair", "upgrade", "feed", "beat"]:
			pass
		elif word != "cook":
			word = Campfires.ITEM
	_send(id, "s2c_place_result", [word, r.ok, str(r.reason), str(r.text)])


## Seconds between two saved looks per player: the window sends one per click of Save, so
## this only stops a broken or hostile client from making the server save and broadcast in a
## loop.
const LOOK_GAP := 1.0


## Checks and stores `look` as player `id`'s, saves the character at once (a look is chosen
## rarely and should survive a crash a moment later), and tells everyone online, `id`
## included. Returns "" when saved, else why not (the player gets Appearance.REFUSED).
func set_look(id: int, look: Variant) -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return "not logged in"
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	if now - float(s.get("_look_saved", -1000.0)) < LOOK_GAP:
		return "too soon"
	var why := Appearance.check(look)
	if why != "":
		print("[server] refused a look from %s: %s" % [s.character.name, why])
		_send(id, "s2c_system", [Appearance.REFUSED])
		return why
	s._look_saved = now
	s.character.look = Appearance.normalize(look)
	if store != null and not store.save_character(s.character):
		push_error("[server] failed to save %s's look: %s" % [s.character.name, store.last_error])
	for other in sessions:
		if sessions[other].logged_in:
			_send(other, "s2c_look", [id, s.character.look])
	return ""


## Requests that make the server answer (gather start, craft; gather start also tells
## everyone in view) are taken at most once every PLAY_REQUEST_GAP per player and kind, and
## the rest are dropped silently, so a flooding client can't make the server spam back. A
## real key press or button click is never that fast.
const PLAY_REQUEST_GAP := 0.1


func _play_allowed(id: int, key: String) -> bool:
	if not sessions.has(id) or not sessions[id].logged_in:
		return false
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	if now - float(s.get(key, -1000.0)) < PLAY_REQUEST_GAP:
		return false
	s[key] = now
	return true


## A player gathers from the node they stand at ("/gather", or "/gather pine" for one kind).
## The server checks reach (from its own copy of the position), depletion, night-only
## nodes and the per-player cooldown, then puts the items in the pack via give_item.
## Returns the reply for the player.
func gather(id: int, kind_word: String = "") -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return ""
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	var ws := world_seconds()
	_respawn_nodes(now)
	var kind = Gathering.parse_kind(kind_word)
	if kind == null:
		return "Gather what? Try /gather, or /gather ash, pine, stone or sap."
	var inv: Dictionary = s.character.inventory
	if GatherChannel.is_active(s.channel):
		return Gathering.refusal("cooldown", gathering, -1, CharacterData.position(s.character), now, ws, kind, inv)
	var pos := CharacterData.position(s.character)
	var node_id := Gathering.pick_target(gathering, pos, now, ws, kind, inv)
	if node_id < 0:
		return Gathering.refusal("none", gathering, -1, pos, now, ws, kind, inv)
	var node := ResourceNodes.get_by_id(node_id)
	var node_kind := str(node.kind)
	var why := Gathering.check(gathering, node_id, pos, now, ws, s.last_gather, Gathering.cooldown_for(node_kind, inv), inv)
	if why != "":
		return Gathering.refusal(why, gathering, node_id, pos, now, ws, kind, inv)
	var tool := Gathering.tool_for(node_kind, inv)
	var got := Gathering.take(gathering, node_id, now)
	var added := give_item(id, got.item, Gathering.amount_at(node_id, inv))
	if added <= 0:
		Gathering.give_back(gathering, node_id)
		return Gathering.refusal("full", gathering, node_id, pos, now, ws, kind, inv)
	s.last_gather = now
	if got.depleted:
		_node_changed(node_id, true, got.respawn)
	return Gathering.success(node_id, added, Inventory.count(s.character.inventory, got.item), got.depleted, tool)


## Starts a timed gather (GatherChannel) on node `node_id` for player `id`: the same checks
## as an instant gather (reach from the server's own position, depletion, night-only; not
## the instant gather's cooldown, the bar itself paces it), plus "busy" if a gather is already
## running and "full" when the pack can't hold one more of what the node gives (there is no
## XP any more, so a gather that can pay nothing would be dead time). Returns {ok, reason,
## seconds}. On success the channel runs
## in _tick_channels and ends in _gather_event "done" or "cancelled".
## Protocol v3's c2s_gather_start calls this directly.
func gather_start(id: int, node_id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {"ok": false, "reason": "offline", "seconds": 0.0}
	var s: Dictionary = sessions[id]
	if GatherChannel.is_active(s.channel):
		return {"ok": false, "reason": "busy", "seconds": 0.0}
	if not s.get("search", {}).is_empty():
		search_cancel(id, "stopped") # walking up to a node and pressing E again moves on
	var now := now_seconds()
	_respawn_nodes(now)
	var pos := CharacterData.position(s.character)
	var node := ResourceNodes.get_by_id(node_id)
	var inv: Dictionary = s.character.inventory
	var kind := str(node.get("kind", ""))
	# No gather cooldown here: the channel's own server-timed bar is the pacing, so a player
	# who keeps pressing E goes straight from one gather into the next (no dead time). The
	# cooldown stays for the instant /gather dev command.
	var why := Gathering.check(gathering, node_id, pos, now, world_seconds(), -INF, 0.0, inv)
	if why == "" and PackGrid.room_for(inv, s_pack(id), str(ResourceNodes.info(node).get("item", ""))) <= 0:
		why = "full" # the grid pack has no room for what this node gives (or the stack is at MAX_STACK)
	if why != "":
		return {"ok": false, "reason": why, "seconds": 0.0}
	var secs := GatherChannel.seconds_at(node_id, inv)
	s.channel = GatherChannel.start(node_id, pos, now, secs)
	_gather_event(id, "begin", node_id, {"seconds": secs})
	return {"ok": true, "reason": "", "seconds": secs}


## Stops player `id`'s running gather: no charge used, no cooldown spent. `reason` is
## "moved", "far", "stopped" (the player asked) or "disconnected".
func gather_cancel(id: int, reason: String = "stopped") -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if not GatherChannel.is_active(s.channel):
		return
	var node_id := int(s.channel.node_id)
	var audience: Array = s.channel.get("audience", [])
	s.channel = {}
	_gather_event(id, "cancelled", node_id, {"reason": reason, "audience": audience})


## Every tick: cancel gathers whose player walked off, finish the ones that are due.
func _tick_channels(now: float) -> void:
	for id in sessions.keys():
		var s: Dictionary = sessions[id]
		if not s.logged_in or not GatherChannel.is_active(s.channel):
			continue
		var pos := CharacterData.position(s.character)
		var why := GatherChannel.cancel_reason(s.channel, pos)
		if why != "":
			gather_cancel(id, why)
		elif GatherChannel.is_due(s.channel, now):
			_finish_channel(id, now)


## A gather ran its full time: re-check the node (someone may have emptied it meanwhile),
## then take a charge and fill the pack. A node that went away ends the gather with nothing
## taken and no cooldown, like a cancel.
func _finish_channel(id: int, now: float) -> void:
	var s: Dictionary = sessions[id]
	var ch: Dictionary = s.channel
	s.channel = {}
	var node_id := int(ch.node_id)
	var pos := CharacterData.position(s.character)
	var ws := world_seconds()
	_respawn_nodes(now)
	var audience: Array = ch.get("audience", [])
	var why := GatherChannel.finish_check(gathering, ch, pos, now, ws, s.character.inventory)
	if why != "":
		_gather_event(id, "cancelled", node_id, {"reason": why, "audience": audience})
		return
	var node := ResourceNodes.get_by_id(node_id)
	var kind := str(node.kind)
	var inv: Dictionary = s.character.inventory
	var tool := Gathering.tool_for(kind, inv)
	var got := Gathering.take(gathering, node_id, now)
	# A stack that filled up while the bar ran (another gather or a craft can't, but be
	# safe) takes nothing, but the gather still happened: the charge is used. "done" with
	# count 0: no haul toast, a system line.
	var added := give_item(id, got.item, Gathering.amount_at(node_id, inv))
	var also: Dictionary = ResourceNodes.kind_info(kind).get("also", {})
	var extras := {}
	for extra in also:
		extras[str(extra)] = give_item(id, str(extra), int(also[extra]))
	if kind == "wreck_crate":
		var found := Loot.roll_beach(loot_rng)
		for extra in found:
			extras[str(extra)] = int(extras.get(str(extra), 0)) + give_item(id, str(extra), int(found[extra]))
	s.last_gather = now
	if got.depleted:
		_node_changed(node_id, true, got.respawn)
	if not in_ashore_grace(id, now):
		Gloam.noise(gloam, pos, now, GATHER_NOISE) # chopping and mining carry (not in your first minute ashore)
	_gather_event(id, "done", node_id, {"item": got.item, "count": added, "tool": tool, "depleted": got.depleted, "audience": audience})
	if tool != "":
		wear_use(id, tool) # every stroke wears the axe or pickaxe that did it (Combat 4)
	for extra in extras:
		if int(extras[extra]) > 0:
			_send(id, "s2c_gather_result", [extra, int(extras[extra])]) # a second haul toast


## Where a timed gather's begin / cancelled / done is told to players:
## - everyone in view (players_in_view) gets s2c_gather_begin(peer, node, seconds), and
##   s2c_gather_end(peer, node, "done" | reason) goes to everyone who got the begin (kept in
##   the channel's "audience", even if they walked out of view meanwhile, so nobody is left
##   watching a gather that never ends) plus anyone in view now;
## - the gatherer also gets s2c_gather_result(item, count) on "done" for the haul toast
##   (s2c_inventory follows from give_item), and a system line, which the client's
##   chat feed reads today.
## The s2c_gather_* RPCs are on Net/Play since protocol v3.
func _gather_event(id: int, event: String, node_id: int, info: Dictionary) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	var pos := CharacterData.position(s.character)
	var text := ""
	var reason := ""
	match event:
		"begin":
			text = GatherChannel.begin_text(node_id, float(info.seconds))
			var watchers := players_in_view(pos)
			if GatherChannel.is_active(s.channel):
				s.channel.audience = watchers
			for other in watchers:
				_send(other, "s2c_gather_begin", [id, node_id, float(info.seconds)])
		"done":
			reason = "done"
			if int(info.count) > 0:
				text = Gathering.success(node_id, int(info.count), Inventory.count(s.character.inventory, str(info.item)), bool(info.depleted), str(info.tool))
				_send(id, "s2c_gather_result", [str(info.item), int(info.count)])
			else:
				text = Gathering.full_text(node_id, bool(info.depleted))
		"cancelled":
			reason = str(info.reason)
			if reason in ["moved", "far", "stopped"]:
				text = GatherChannel.cancel_text(reason)
			elif reason != "disconnected":
				text = Gathering.refusal(reason, gathering, node_id, pos, now, world_seconds(), "", s.character.inventory)
	if reason != "":
		var to := players_in_view(pos)
		for other in info.get("audience", []):
			if not to.has(other) and sessions.has(other) and sessions[other].logged_in:
				to.append(other)
		to.sort()
		for other in to:
			if other != id or reason != "disconnected":
				_send(other, "s2c_gather_end", [id, node_id, reason])
	if text != "":
		_send(id, "s2c_system", [text])


## What protocol v3's c2s_gather_start(node_id) does: start a timed gather on that node.
## A refusal goes back to the gatherer only, as s2c_gather_end(peer, node, reason) for the
## client's bar and a system line saying why. Returns gather_start's result.
func gather_request(id: int, node_id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {"ok": false, "reason": "offline", "seconds": 0.0}
	var r := gather_start(id, node_id)
	if not r.ok:
		var s: Dictionary = sessions[id]
		var pos := CharacterData.position(s.character)
		var reason := "cooldown" if r.reason == "busy" else str(r.reason)
		_send(id, "s2c_gather_end", [id, node_id, str(r.reason)])
		if ResourceNodes.get_by_id(node_id).is_empty():
			_send(id, "s2c_system", ["There is nothing to gather there."])
		else:
			_send(id, "s2c_system", [Gathering.refusal(reason, gathering, node_id, pos, now_seconds(), world_seconds(), "", s.character.inventory)])
	return r


## Logged-in players close enough to `pos` to see something happen there (flat distance,
## GameConfig.VIEW_RANGE), sorted by peer id.
func players_in_view(pos: Vector3) -> Array:
	var out: Array = []
	var here := Vector2(pos.x, pos.z)
	for other in sessions:
		var o: Dictionary = sessions[other]
		if not o.logged_in:
			continue
		var p := CharacterData.position(o.character)
		if here.distance_to(Vector2(p.x, p.z)) <= GameConfig.VIEW_RANGE:
			out.append(other)
	out.sort()
	return out


## How often depleted nodes are checked for respawn when nobody is gathering.
const RESPAWN_SWEEP_SECONDS := 1.0


## The only place nodes come back: every gather path and the once-a-second sweep in
## _process call this, so each respawn is announced exactly once. Returns the ids.
func _respawn_nodes(now: float) -> Array:
	var back := Gathering.respawn_due(gathering, now)
	for node_id in back:
		_node_changed(int(node_id), false)
	return back


## A node emptied (`depleted`, back in `respawn` seconds) or came back. Everyone online
## hears s2c_node_state(node, depleted) so their world shows it (NodeProps.set_depleted):
## a node is a landmark, and players far away plan their route by it.
func _node_changed(node_id: int, depleted: bool, respawn: float = 0.0) -> void:
	MoveSolids.set_node_down(node_id, depleted) # a stump or rubble is stepped over; regrown, in the way again
	if depleted:
		print("[gather] node %d depleted for %ds" % [node_id, int(respawn)])
	for other in sessions:
		if sessions[other].logged_in:
			_send(other, "s2c_node_state", [node_id, depleted])


## Right after login: the player's pack and which nodes are empty right now.
func _send_world_state(id: int) -> void:
	_send(id, "s2c_pack", [sessions[id].character.get("pack", [])])
	_send(id, "s2c_inventory", [Inventory.to_wire(sessions[id].character.inventory)])
	_send(id, "s2c_nodes", [Gathering.depleted_ids(gathering, now_seconds())])
	if Campfires.count(campfires) > 0:
		_send(id, "s2c_campfires", [Campfires.to_wire(campfires, now_seconds())])
	if Benches.count(benches) > 0:
		_send(id, "s2c_benches", [Benches.to_wire(benches)])
	if not pieces.pieces.is_empty():
		_send(id, "s2c_pieces", [BuildPieces.to_wire(pieces, str(sessions[id].character.name))])
	if not sack_of(id).is_empty():
		_send_sack(id) # v17: the sack you dropped and haven't fetched yet
	if GroundDrops.count(drops) > 0:
		_send(id, "s2c_drops", [GroundDrops.to_wire(drops)]) # v22: stacks lying on the ground
	_send_hands(id) # v19: your hand bar (and, v23, what you hold to everyone else)
	for pid in sessions: # v23: what everyone already here holds
		if pid != id and sessions[pid].logged_in:
			_send(id, "s2c_held", [pid, held_of(pid), ""])
			if bool(sessions[pid].get("crouch", false)):
				_send(id, "s2c_crouch", [pid, true]) # v28: who is already crouched
	_send_wear(id) # v20: how worn your tools and weapons are
	sessions[id].inv_dirty = false


## Sends s2c_inventory once to every player whose pack changed since the last tick, so a
## craft that takes three items and gives one is one message, not four.
func _flush_inventories() -> void:
	for id in sessions:
		var s: Dictionary = sessions[id]
		if s.logged_in and s.get("inv_dirty", false):
			s.inv_dirty = false
			_send(id, "s2c_pack", [s.character.get("pack", [])])
			_send(id, "s2c_inventory", [Inventory.to_wire(s.character.inventory)])


## A player crafts ("/craft axe"), or lists the recipes ("/craft" or "/recipes"). The
## server checks the recipe against its own copy of the pack and position (Crafting.check),
## then uses up the ingredients and hands over the product through take_item/give_item.
## check() already made sure everything is there and there is room, so this can't half-run;
## if it ever does, the ingredients taken so far go back. Returns the reply for the player.
func craft(id: int, recipe_word: String = "") -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return ""
	var inv: Dictionary = sessions[id].character.inventory
	var recipe = Crafting.parse_recipe(recipe_word)
	if recipe == null:
		return "Unknown recipe \"%s\". %s" % [recipe_word.substr(0, 20), Crafting.recipes_text(inv)]
	if recipe == "":
		return Crafting.recipes_text(inv)
	return _craft(id, recipe).text


## What protocol v3/v4's c2s_craft(recipe_id) does, for the crafting window: the id must be
## an exact recipe id (no word guessing, that is only for the dev command). Answers with
## s2c_craft_result(recipe_id, ok, text); the pack follows as s2c_inventory on the next
## tick. Returns {ok, reason, text}.
func craft_request(id: int, recipe_id: String) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {"ok": false, "reason": "offline", "text": ""}
	var r: Dictionary
	if Wear.repaired_item(recipe_id) != "":
		r = repair_request(id, Wear.repaired_item(recipe_id))
	elif not Crafting.is_recipe(recipe_id):
		r = {"ok": false, "reason": "unknown", "text": "You don't know how to make that."}
	else:
		r = _craft(id, recipe_id)
	_send(id, "s2c_craft_result", [recipe_id.substr(0, 32), bool(r.ok), str(r.text)])
	return r


## Crafts a known recipe id for player `id`. Returns {ok, reason, text}.
func _craft(id: int, recipe: String) -> Dictionary:
	var s: Dictionary = sessions[id]
	var inv: Dictionary = s.character.inventory
	var pos := CharacterData.position(s.character)
	var why := Crafting.check(inv, recipe, pos)
	if why != "":
		return {"ok": false, "reason": why, "text": Crafting.refusal(why, inv, recipe, pos)}
	var r: Dictionary = Crafting.RECIPES[recipe]
	var taken := {}
	for item in r.needs:
		if not take_item(id, item, int(r.needs[item])):
			for back in taken:
				give_item(id, back, int(taken[back]), true)
			return {"ok": false, "reason": "missing", "text": Crafting.refusal("missing", inv, recipe, pos)}
		taken[item] = int(r.needs[item])
	# All of it or none: the grid pack must hold the whole batch (PackGrid.room_for).
	var made := 0
	if PackGrid.room_for(inv, s.character.get("pack", []), recipe) >= int(r.makes):
		made = give_item(id, recipe, int(r.makes))
	if made <= 0:
		for back in taken:
			give_item(id, back, int(taken[back]), true)
		return {"ok": false, "reason": "full", "text": Crafting.refusal("full", inv, recipe, pos)}
	print("[craft] %s made %d %s" % [s.character.name, made, recipe])
	return {"ok": true, "reason": "", "text": Crafting.success(recipe, made, inv)}


## --- Wear and repair (protocol v20, Combat 4; Wear) ---

## Player `id`'s wear (Wear), read from their character (saved with it).
func wear_of(id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	return Wear.from_save(str(sessions[id].character.get("wear", "")))


func _set_wear(id: int, w: Dictionary) -> void:
	sessions[id].character.wear = Wear.to_save(w)


func _forget_wear(id: int, item: String) -> void:
	var w := wear_of(id)
	if Wear.forget(w, item):
		_set_wear(id, w)


## s2c_wear(left, broke): {item: fraction left} for every worn thing you carry, and the item
## that just broke ("" for none). At login, and when Wear.use says something changed.
func _send_wear(id: int, broke: String = "") -> void:
	_send(id, "s2c_wear", [Wear.to_wire(wear_of(id), sessions[id].character.get("inventory", {})), broke])


## One use of `item` by player `id` (a landed blow, a finished gather). Breaks it on its last use:
## it leaves the pack (its hand bar slot keeps the name, faint, like a dropped one), and the
## player hears it go. Returns Wear.use's answer.
func wear_use(id: int, item: String) -> String:
	if not sessions.has(id) or not sessions[id].logged_in or not Wear.wears(item):
		return ""
	var s: Dictionary = sessions[id]
	if Inventory.count(s.character.inventory, item) <= 0:
		return "" # it left the pack while the blow was in the air
	var w := wear_of(id)
	var what := Wear.use(w, item)
	_set_wear(id, w)
	match what:
		"broke":
			take_item(id, item, 1)
			s.broken = int(s.get("broken", 0)) + 1
			print("[wear] %s's %s broke" % [s.character.name, Weapons.label(item).to_lower()])
			_send_wear(id, item)
			_held_changed(id, "broke") # everyone else hears it snap (v23)
			_send_hands(id)
		"cracked", "notch":
			_send_wear(id)
	return what


## c2s_craft("repair_<item>"): mends `item` at a workbench for half its materials (Wear.repair_cost).
## Returns {ok, reason, text} like _craft; craft_request sends the s2c_craft_result.
func repair_request(id: int, item: String) -> Dictionary:
	var s: Dictionary = sessions[id]
	var inv: Dictionary = s.character.inventory
	var w := wear_of(id)
	var why := Wear.repair_check(w, inv, item, CharacterData.position(s.character))
	if why != "":
		return {"ok": false, "reason": why, "text": Wear.repair_text(why, inv, item)}
	var cost := Wear.repair_cost(item)
	var taken := {}
	for part in cost:
		if not take_item(id, str(part), int(cost[part])):
			for back in taken:
				give_item(id, back, int(taken[back]), true)
			return {"ok": false, "reason": "missing", "text": Wear.repair_text("missing", inv, item)}
		taken[str(part)] = int(cost[part])
	Wear.mend(w, item)
	_set_wear(id, w)
	s.repairs = int(s.get("repairs", 0)) + 1
	print("[wear] %s repaired their %s" % [s.character.name, Weapons.label(item).to_lower()])
	_send_wear(id)
	return {"ok": true, "reason": "", "text": Wear.repair_text("", inv, item)}


## Everyone online for the players panel (s2c_roster): [{id, name}, ...] sorted by name,
## case-insensitively.
func roster() -> Array:
	var out: Array = []
	for id in sessions:
		var s: Dictionary = sessions[id]
		if s.logged_in:
			out.append({"id": int(id), "name": str(s.character.name)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.nocasecmp_to(b.name) < 0)
	return out


func _flush_roster() -> void:
	if not _roster_dirty:
		return
	_roster_dirty = false
	var r := roster()
	for id in sessions:
		if sessions[id].logged_in:
			_send(id, "s2c_roster", [r])


## "Return to Spawn Meadow" (c2s_unstuck): puts a player who is stuck, lost or far from the
## bench back at spawn, once every GameConfig.UNSTUCK_COOLDOWN seconds. A running gather is
## cancelled ("moved"). Players already near spawn are told so and keep their cooldown.
## Always answers with s2c_unstuck_result. Returns {ok, text, wait}.
func unstuck_request(id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	var wait := float(s.get("unstuck_at", -1000.0)) + GameConfig.UNSTUCK_COOLDOWN - now
	var pos := CharacterData.position(s.character)
	var r := {}
	var fight := Vitals.combat_left(vitals_of(id), now)
	if fight > 0.0:
		# Never an escape button: you can go home only once nothing has hit you for a while.
		r = {"ok": false, "text": "You can't return to Spawn Meadow mid-fight. Try again in %d s." % ceili(fight), "wait": fight}
	elif wait > 0.0:
		r = {"ok": false, "text": "You can return to Spawn Meadow again in %d s." % ceili(wait), "wait": wait}
	elif Vector2(pos.x - WorldGen.spawn_point().x, pos.z - WorldGen.spawn_point().z).length() < GameConfig.UNSTUCK_NEAR:
		r = {"ok": false, "text": "You're already in Spawn Meadow.", "wait": 0.0}
	else:
		if GatherChannel.is_active(s.channel):
			gather_cancel(id, "moved")
		var spot := unstuck_spot(id)
		s.character.x = spot.x
		s.character.y = spot.y
		s.character.z = spot.z
		s.move = Vector2.ZERO
		s.swing = {}
		s.dodge = {}
		s.unstuck_at = now
		r = {"ok": true, "text": "Back in Spawn Meadow.", "wait": GameConfig.UNSTUCK_COOLDOWN}
		print("[server] %s returned to Spawn Meadow from %s" % [s.character.name, pos])
	_send(id, "s2c_unstuck_result", [bool(r.ok), str(r.text), float(r.wait)])
	return r


## --- Health and stamina (Vitals, roadmap Milestone 2 "First blood") ---

## Player `id`'s Vitals state ({} for a player who is not here). Made full on login; a
## session built without one (unit tests) gets a full one on first use.
func vitals_of(id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	if not s.has("vitals"):
		s.vitals = Vitals.full()
		s.vitals_shown = Vitals.shown(s.vitals)
	return s.vitals


## Every tick: stamina and health come back (Vitals.tick), and a player whose whole points
## changed gets s2c_vitals(hp, max_hp, stamina, max_stamina) (protocol v7, also sent once at login).
func _tick_vitals(now: float) -> void:
	var ws := world_seconds()
	for id in sessions:
		if not sessions[id].logged_in:
			continue
		var s: Dictionary = sessions[id]
		if Nights.tick(s.character, ws):
			_lived_through_the_night(id, ws)
		var v := vitals_of(id)
		var tier := Needs.tick(s.character, v, GameConfig.TICK_DT)
		var lvl := shelter_of(id)
		Vitals.tick(v, now, GameConfig.TICK_DT, Needs.stamina_regen(s.character), Needs.can_heal(s.character),
			Shelter.cap(lvl), Shelter.rate(lvl))
		_send_vitals_if_changed(id)
		_tick_needs(id, tier)


## Player `id`'s shelter where they stand (Shelter): NONE, ROOF, or HEARTH by a lit fire.
func shelter_of(id: int) -> int:
	var pos := CharacterData.position(sessions[id].character)
	return Shelter.level(pos, Campfires.is_warm(campfires, pos))


func _send_vitals_if_changed(id: int) -> void:
	var s: Dictionary = sessions[id]
	var v := vitals_of(id)
	var shown := Vitals.shown(v)
	if shown == s.get("vitals_shown", []):
		return
	_send_vitals(id)


## s2c_vitals(hp, max_hp, stamina, max_stamina) in whole points, and remember what was shown.
func _send_vitals(id: int) -> void:
	var v := vitals_of(id)
	if v.is_empty():
		return
	var shown := Vitals.shown(v)
	sessions[id].vitals_shown = shown
	_send(id, "s2c_vitals", [shown[0], roundi(float(v.max_hp)), shown[1], roundi(float(v.max_stamina))])


## --- Hunger, the first survival need (Needs; the owner's survival plan, 2026-11-27) ---

## After each tick's Needs.tick: a tier that got worse is told once (getting hungry,
## starving), and s2c_needs goes out when the whole number changed.
func _tick_needs(id: int, tier: String) -> void:
	var s: Dictionary = sessions[id]
	var was := str(s.get("hunger_tier", "fine"))
	if tier != was:
		s.hunger_tier = tier
		if Needs.TIERS.find(tier) > Needs.TIERS.find(was) and Needs.text(tier) != "":
			_send(id, "s2c_system", [Needs.text(tier)])
	var thirst := Needs.thirst_tier_of(s.character)
	var was_thirst := str(s.get("thirst_tier", "fine"))
	if thirst != was_thirst:
		s.thirst_tier = thirst
		if Needs.TIERS.find(thirst) > Needs.TIERS.find(was_thirst) and Needs.text("thirst_" + thirst) != "":
			_send(id, "s2c_system", [Needs.text("thirst_" + thirst)])
	if needs_wire(s.character) != s.get("needs_shown", {}):
		_send_needs(id)


## What s2c_needs carries: the needs (Needs.to_wire) and days survived (Nights.to_wire), so
## the client hears the count at login and the moment a dawn adds to it.
static func needs_wire(ch: Dictionary) -> Dictionary:
	var wire := Needs.to_wire(ch)
	wire.merge(Nights.to_wire(ch))
	return wire


## Player `id` lived through the night that just ended (Nights.tick counted it): saved at
## once, so a crash at dawn never takes a night back, and the new count goes out in s2c_needs.
func _lived_through_the_night(id: int, ws: float) -> void:
	var s: Dictionary = sessions[id]
	print("[nights] %s lived through night %d (days %d, best %d)" % [s.character.name, Nights.last_night_id(ws), Nights.days(s.character), Nights.best(s.character)])
	if store != null and not store.save_character(s.character):
		push_error("[server] could not save %s's days survived: %s" % [s.character.name, store.last_error])
	_send_needs(id)


## s2c_needs({"hunger": 0..100, ...}) (protocol v12), and remember what was shown.
func _send_needs(id: int) -> void:
	var s: Dictionary = sessions[id]
	var wire := needs_wire(s.character)
	s.needs_shown = wire
	_send(id, "s2c_needs", [wire])


## Player `id` drinks (Needs, thirst): at fresh water (Needs.at_fresh_water) they drink their
## fill and every empty waterskin fills; anywhere else one full waterskin is drunk and comes
## back empty. c2s_place("drink") runs this (the client sends it on F when thirst is the
## worse need, and on E at a lake or river). Refused ("no_water", "not_thirsty", "dead") it
## costs nothing. Returns {ok, reason, text, fire_id: -1}.
func drink_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var v := vitals_of(id)
	var at_water := Needs.at_fresh_water(CharacterData.position(s.character))
	var how := Needs.drink_check(s.character, v, at_water)
	var text := ""
	match how:
		"fresh":
			var thirsty := Needs.thirst_of(s.character) < Needs.FULL_AT
			Needs.set_thirst(s.character, Needs.MAX)
			var filled := 0
			for empty in Needs.FILLS:
				var n := Inventory.count(s.character.inventory, empty)
				if n > 0 and take_item(id, empty, n):
					filled += give_item(id, str(Needs.FILLS[empty]), n)
			if thirsty:
				text = Needs.text("drank_fresh_filled") % filled if filled > 0 else Needs.text("drank_fresh")
			else:
				text = Needs.text("filled") % filled
		"skin":
			var full := "full_waterskin"
			if not take_item(id, full, 1):
				return {"ok": false, "reason": "no_water", "text": Needs.text("no_water"), "fire_id": -1}
			Needs.drink(s.character, full)
			give_item(id, str(Needs.DRINKS[full].leaves), 1)
			text = Needs.text("drank_skin")
		_:
			return {"ok": false, "reason": how, "text": Needs.text(how), "fire_id": -1}
	print("[needs] %s drank (%s), thirst %d" % [s.character.name, how, Needs.shown_thirst(s.character)])
	_tick_needs(id, Needs.tier_of(s.character))
	return {"ok": true, "reason": "", "text": text, "fire_id": -1}


## Player `id` eats `food` (an Inventory id), or the best food in their pack for "".
## c2s_place("eat") / c2s_place("<food>") runs this, so there is no new client message.
## Refused ("no_food", "full", "dead") it costs nothing. Returns {ok, reason, text, fire_id: -1}.
func eat_request(id: int, food: String = "") -> Dictionary:
	var s: Dictionary = sessions[id]
	var v := vitals_of(id)
	var why := Needs.eat_check(s.character, v, food)
	if why != "":
		return {"ok": false, "reason": why, "text": Needs.text(why), "fire_id": -1}
	var item := food if food != "" else Needs.best_food(s.character.inventory)
	if not take_item(id, item, 1):
		return {"ok": false, "reason": "no_food", "text": Needs.text("no_food"), "fire_id": -1}
	var r := Needs.eat(s.character, v, item)
	print("[needs] %s ate %s, hunger %d" % [s.character.name, item, Needs.shown(s.character)])
	_send_vitals_if_changed(id)
	_tick_needs(id, Needs.tier_of(s.character))
	return {"ok": true, "reason": "", "text": Needs.ate_text(item), "fire_id": -1, "item": item}


## --- Ruin loot (Loot; step 2 of the survival plan) ---

## Player `id` starts searching the loot spot they stand at (Loot.REACH). c2s_place("search")
## runs this, so there is no new client message. The search runs Loot.SEARCH_SECONDS on the
## server and ends in _finish_search (or search_cancel when they walk off). Refused ("none",
## "empty", "busy", "dead") it costs nothing. Returns {ok, reason, text, fire_id: -1, seconds}.
func search_start(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "dead", "text": "", "fire_id": -1}
	if GatherChannel.is_active(s.channel) or not s.get("search", {}).is_empty():
		return {"ok": false, "reason": "busy", "text": Loot.text("busy"), "fire_id": -1}
	var pos := CharacterData.position(s.character)
	var now := now_seconds()
	# Your own sack from a knock-down (Sacks) comes first: it is what you walked back for.
	var own := Sacks.spot(sack_of(id))
	if not own.is_empty() and not Loot.nearest([own], pos).is_empty():
		s.search = {"key": Sacks.SPOT_KEY, "spot": own, "from": pos, "due": now + Loot.SEARCH_SECONDS}
		return {"ok": true, "reason": "", "text": Loot.text("begin", Sacks.KIND), "fire_id": -1, "seconds": Loot.SEARCH_SECONDS}
	var spot := Loot.nearest(loot_spots, pos)
	if spot.is_empty():
		return {"ok": false, "reason": "none", "text": Loot.text("none"), "fire_id": -1}
	var k := Loot.key(spot)
	if Loot.is_empty(loot, k, now):
		return {"ok": false, "reason": "empty", "text": Loot.text("empty", str(spot.kind)), "fire_id": -1}
	s.search = {"key": k, "spot": spot, "from": pos, "due": now + Loot.SEARCH_SECONDS}
	return {"ok": true, "reason": "", "text": Loot.text("begin", str(spot.kind)), "fire_id": -1, "seconds": Loot.SEARCH_SECONDS}


## Stops player `id`'s search with nothing found. `reason` "moved", "stopped" or "dead".
func search_cancel(id: int, reason: String) -> void:
	if not sessions.has(id):
		return
	var s: Dictionary = sessions[id]
	if s.get("search", {}).is_empty():
		return
	s.erase("search")
	_send(id, "s2c_place_result", ["search", false, reason, Loot.text(reason)])


## Every tick: stop searches whose player walked off or went down, finish the ones that are due.
func _tick_searches(now: float) -> void:
	for id in sessions.keys():
		var s: Dictionary = sessions[id]
		if not s.logged_in or s.get("search", {}).is_empty():
			continue
		var from: Vector3 = s.search.from
		var pos := CharacterData.position(s.character)
		if Vitals.is_dead(vitals_of(id)):
			search_cancel(id, "dead")
		elif Vector2(pos.x - from.x, pos.z - from.z).length() > Loot.MOVE_TOLERANCE:
			search_cancel(id, "moved")
		elif now >= float(s.search.due):
			_finish_search(id, now)


## A search ran its full time: roll the spot's ruin grade and kind (Loot.roll), fill the pack,
## mark the spot searched, make a little noise, and answer with haul toasts
## (s2c_gather_result per item) and s2c_place_result("search", true, "", the found line).
## Someone else who emptied the spot meanwhile leaves this one with nothing.
func _finish_search(id: int, now: float) -> void:
	var s: Dictionary = sessions[id]
	var sr: Dictionary = s.search
	s.erase("search")
	var spot: Dictionary = sr.spot
	var k := str(sr.key)
	var found := {}
	if k == Sacks.SPOT_KEY:
		found = _empty_sack_into_pack(id)
	elif not Loot.is_empty(loot, k, now):
		var rolled := Loot.roll(Loot.grade_of(spot, loot_ruins), str(spot.kind), loot_rng, Loot.place_of(spot, loot_ruins))
		for item in rolled:
			var added := give_item(id, str(item), int(rolled[item]))
			if added > 0:
				found[str(item)] = added
		Loot.mark_searched(loot, k, now)
	if not in_ashore_grace(id, now):
		Gloam.noise(gloam, CharacterData.position(s.character), now, Loot.NOISE)
	print("[loot] %s searched %s (%s): %s" % [s.character.name, k, spot.kind, str(found)])
	for item in Inventory.ITEM_ORDER:
		if found.has(item):
			_send(id, "s2c_gather_result", [item, int(found[item])])
	_send(id, "s2c_place_result", ["search", true, "", Loot.found_text(str(spot.kind), found)])


## The hidden /loot dev and bot command: searches the nearest loot spot in the whole world at
## once (no walk, no bar), or a stand-in grade 1 chest ("test:0") on a world without ruins
## (Ashgrove), through the same tables and searched state. "/loot refill" empties the state.
func loot_command(id: int, arg: String) -> String:
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	if arg.strip_edges().to_lower() == "refill":
		loot = Loot.new_state()
		return "Every loot spot is full again."
	var spot := Loot.nearest(loot_spots, CharacterData.position(s.character), INF, false)
	if spot.is_empty():
		spot = {"ruin_id": -1, "index": 0, "kind": "chest", "pos": Vector3.ZERO}
	var k := Loot.key(spot) if int(spot.ruin_id) >= 0 else "test:0"
	if Loot.is_empty(loot, k, now):
		return Loot.text("empty", str(spot.kind))
	var rolled := Loot.roll(Loot.grade_of(spot, loot_ruins), str(spot.kind), loot_rng, Loot.place_of(spot, loot_ruins))
	var found := {}
	for item in rolled:
		var added := give_item(id, str(item), int(rolled[item]))
		if added > 0:
			found[str(item)] = added
	Loot.mark_searched(loot, k, now)
	return Loot.found_text(str(spot.kind), found)


## Player `id` cooks every raw meat in their pack over a lit campfire they stand at
## (Campfires.is_warm). c2s_place("cook") runs this. Returns {ok, reason, text, fire_id: -1, cooked}.
func cook_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "dead", "text": "", "fire_id": -1, "cooked": 0}
	if not Campfires.is_warm(campfires, CharacterData.position(s.character)):
		return {"ok": false, "reason": "no_fire", "text": Needs.text("no_fire"), "fire_id": -1, "cooked": 0}
	var cooked := 0
	for raw in Needs.COOKS:
		var n := Inventory.count(s.character.inventory, raw)
		if n <= 0:
			continue
		var into := str(Needs.COOKS[raw])
		var room := Inventory.MAX_STACK - Inventory.count(s.character.inventory, into)
		n = mini(n, room)
		if n > 0 and take_item(id, raw, n):
			var got := give_item(id, into, n)
			if got < n: # no room in the grid for all of it cooked: the rest stays raw
				give_item(id, raw, n - got, true)
			cooked += got
	if cooked <= 0:
		return {"ok": false, "reason": "no_raw", "text": Needs.text("no_raw"), "fire_id": -1, "cooked": 0}
	print("[needs] %s cooked %d meat" % [s.character.name, cooked])
	return {"ok": true, "reason": "", "text": Needs.text("cooked") % cooked, "fire_id": -1, "cooked": cooked}


## A hit of `amount` damage on player `id` (Vitals.hit; `blocking` takes most of it on
## stamina). At 0 health they are knocked down (knock_down). The only source today is the
## hidden /hurt dev command; creatures call this once they fight. Returns Vitals.hit's
## {taken, blocked, dead} plus "knocked_down", or {} for a player who is not here.
func hurt(id: int, amount: float, blocking: bool = false, share: float = Vitals.BLOCK_SHARE) -> Dictionary:
	var v := vitals_of(id)
	if v.is_empty() or not is_finite(amount):
		return {}
	var r := Vitals.hit(v, amount, now_seconds(), blocking, share)
	r.knocked_down = false
	if bool(r.dead):
		knock_down(id)
		r.knocked_down = true
	else:
		_send_vitals_if_changed(id)
	return r


## Player `id` hit 0 health. Any gather stops and they drop a couple of things in a sack
## where they fell (Sacks.pick; never tools or weapons), merged with any sack still lying out,
## saved at once and shown to them alone (s2c_sack). They come to at once, full, a short walk
## off (Sacks.come_to_spot on an island; the Spawn Meadow arc, unstuck_spot, on Ashgrove), and
## are told so. Doesn't touch the Return to Spawn Meadow cooldown.
func knock_down(id: int) -> void:
	if not sessions.has(id) or not sessions[id].logged_in:
		return
	var s: Dictionary = sessions[id]
	var pos := CharacterData.position(s.character)
	if GatherChannel.is_active(s.channel):
		gather_cancel(id, "moved")
	if not s.get("search", {}).is_empty():
		search_cancel(id, "dead")
	var dropped := Sacks.pick(s.character.inventory)
	for item in dropped.keys():
		if not take_item(id, str(item), int(dropped[item])):
			dropped.erase(item)
	var old := sack_of(id)
	var items := Sacks.merge(old.get("items", {}), dropped)
	var had_run := Nights.days(s.character) > 0
	Nights.down(s.character, world_seconds()) # the run is over, and this night can't count
	if not items.is_empty():
		s.character.sack = Sacks.to_save({"pos": Terrain.clamp_to_world(pos), "items": items})
	if not items.is_empty() or had_run:
		if store != null and not store.save_character(s.character):
			push_error("[server] failed to save %s's dropped sack: %s" % [s.character.name, store.last_error])
	var spot := come_to_spot(id, pos)
	s.character.x = spot.x
	s.character.y = spot.y
	s.character.z = spot.z
	s.move = Vector2.ZERO
	s.vitals = Vitals.full()
	Needs.after_knockdown(s.character)
	s.swing = {}
	s.dodge = {}
	_lower_guard(id)
	_stand_up(id) # you come to on your feet (the client asks again if C is still held)
	s.knocked_down_at = now_seconds()
	s.knockdowns = int(s.get("knockdowns", 0)) + 1
	came_ashore(id) # you come to somewhere quiet, not into the same walkers
	_send_vitals_if_changed(id)
	_send(id, "s2c_system", [Vitals.KNOCKED_DOWN_TEXT])
	if spot == BuildPieces.bedroll_spot(pieces, str(s.character.name)):
		_send(id, "s2c_system", [BEDROLL_TEXT])
	_send_sack(id)
	if needs_wire(s.character) != s.get("needs_shown", {}):
		_send_needs(id) # the run went back to 0
	print("[combat] %s was knocked down at %s, dropped %s (sack holds %d) and came to at %s" % [s.character.name, pos,
		str(dropped), Sacks.total(sack_of(id)), spot])


## Where player `id` comes to after falling at `fall`: on their bedroll if they have one; on an island, Sacks.come_to_spot (a near
## beach landing, or dry ground outside any ruin a short walk off); on Ashgrove, or when nothing
## fits, the Spawn Meadow arc (unstuck_spot).
func come_to_spot(id: int, fall: Vector3) -> Vector3:
	var bed := BuildPieces.bedroll_spot(pieces, str(sessions[id].character.name)) if sessions.has(id) else Vector3.INF
	if bed != Vector3.INF:
		return bed # your own bedroll, wherever you fell
	if WorldGen.is_kingdom():
		var ok := func(p: Vector3) -> bool: return Gloam.good_ground(p.x, p.z) and Ruins.at(p).is_empty()
		var at := Sacks.come_to_spot(fall, WorldGen.landings(), ok, func(x: float, z: float) -> float: return Terrain.height(x, z))
		if at != Vector3.INF:
			return Terrain.clamp_to_world(at)
	return unstuck_spot(id)


## Player `id`'s sack from a knock-down (Sacks.from_save of characters.sack): {pos, items} or {}.
func sack_of(id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	return Sacks.from_save(str(sessions[id].character.get("sack", "")))


## s2c_sack (v17) to player `id` alone: where their sack lies and how much is in it, or empty.
func _send_sack(id: int) -> void:
	_send(id, "s2c_sack", [Sacks.to_wire(sack_of(id))])


## Player `id` opened their own sack: what their pack has room for comes back (give_item), the
## rest stays in it. Saved at once either way. Returns {item: qty} taken back.
func _empty_sack_into_pack(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var sack := sack_of(id)
	var got := {}
	if sack.is_empty():
		return got
	var left := {}
	for item in Inventory.ITEM_ORDER + sack.items.keys():
		if not sack.items.has(item) or got.has(item) or left.has(item):
			continue
		var want := int(sack.items[item])
		var added := give_item(id, str(item), want)
		if added > 0:
			got[item] = added
		if want - added > 0:
			left[item] = want - added
	s.character.sack = Sacks.to_save({"pos": sack.pos, "items": left})
	if store != null and not store.save_character(s.character):
		push_error("[server] failed to save %s after opening their sack: %s" % [s.character.name, store.last_error])
	_send_sack(id)
	return got


## --- The first swing (protocol v7, roadmap Milestone 2 "First blood") ---

## What player `id` swings: what they hold on their hand bar (HandBar, Combat 3), a weapon or a
## tool as a weak one, or bare hands. Weapons are crafted (Crafting: club and spear in wood, then
## stone).
func weapon_of(id: int) -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return Weapons.FISTS
	return HandBar.weapon_for(hands_of(id), sessions[id].character.get("inventory", {}))


## --- The hand bar (protocol v19, Combat 3) ---

## Player `id`'s hand bar (HandBar), read from their character (saved with it).
func hands_of(id: int) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return HandBar.empty()
	var ch: Dictionary = sessions[id].character
	return HandBar.from_save(str(ch.get("hands", "")), ch.get("inventory", {}))


func _set_hands(id: int, bar: Dictionary) -> void:
	sessions[id].character.hands = HandBar.to_save(bar)


func _send_hands(id: int) -> void:
	var wire := HandBar.to_wire(hands_of(id))
	_send(id, "s2c_hands", [wire[0], wire[1]])
	_held_changed(id)


## What player `id` holds at rest (HandBar.held_item; "" for bare hands).
func held_of(id: int) -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return ""
	return HandBar.held_item(hands_of(id), sessions[id].character.get("inventory", {}))


## s2c_held (v23) to everyone else online when what player `id` holds changed since they were
## last told, or always with `how` "broke" (the snap of one of theirs breaking).
func _held_changed(id: int, how: String = "") -> void:
	if not sessions.has(id) or not sessions[id].logged_in:
		return
	var s: Dictionary = sessions[id]
	var item := held_of(id)
	if how == "" and s.has("_held_sent") and str(s._held_sent) == item:
		return
	s._held_sent = item
	for pid in sessions:
		if pid != id and sessions[pid].logged_in:
			_send(pid, "s2c_held", [id, item, how])


## Keys 1 to 4 (c2s_hand): take slot `slot` in hand, or put it away (HandBar.select). A swing
## already going keeps the weapon it started with; the next one uses the new hand. Always
## answered with s2c_hands, so a stray press still hears back. Returns whether it changed.
func hand_request(id: int, slot: int) -> bool:
	if not sessions.has(id) or not sessions[id].logged_in:
		return false
	var bar := hands_of(id)
	var changed := HandBar.select(bar, slot)
	if changed:
		_set_hands(id, bar)
		_count_hand_swap(id)
	_send_hands(id)
	return changed


## c2s_hand_set: put `item` on slot `slot` ("" clears it; HandBar.assign). Answered with
## s2c_hands either way. Returns "" when done, else HandBar.assign's reason.
func hand_set_request(id: int, slot: int, item: String) -> String:
	if not sessions.has(id) or not sessions[id].logged_in:
		return "offline"
	var bar := hands_of(id)
	var why := HandBar.assign(bar, slot, item.left(32), sessions[id].character.get("inventory", {}))
	if why == "":
		_set_hands(id, bar)
	_send_hands(id)
	return why


## Counts hand swaps per session (bot test and logs).
func _count_hand_swap(id: int) -> void:
	sessions[id].hand_swaps = int(sessions[id].get("hand_swaps", 0)) + 1


## A weapon or tool came into `id`'s pack: on the bar it goes, if there is room (HandBar.gained).
func _hand_gained(id: int, item: String) -> void:
	if not HandBar.holdable(item):
		return
	var bar := hands_of(id)
	if HandBar.gained(bar, item, sessions[id].character.inventory):
		_set_hands(id, bar)
		_send_hands(id)


func _on_hand(id: int, slot: int) -> void:
	if not _play_allowed(id, "_last_hand"):
		return
	hand_request(id, slot)


func _on_hand_set(id: int, slot: int, item: String) -> void:
	if not _play_allowed(id, "_last_hand_set"):
		return
	hand_set_request(id, slot, item)


## A swing (c2s_attack): `kind` "light" or "heavy", facing `yaw`. Refused ("unknown", "busy"
## while the last swing is still going, "gathering" while your hands are on a node, or
## Vitals' "dead", "winded", "tired") with s2c_attack_refused to the swinger alone. A client
## that wants the swing to win sends c2s_gather_cancel first (both are reliable and ordered,
## so the cancel lands first); the server never cuts a gather short on its own, so no
## gather is lost to a stray click. Otherwise the stamina is spent (Weapons.stamina_cost),
## you turn to face `yaw`, and everyone in view gets s2c_swing; the blow lands Weapons.hit_at later
## in _tick_swings. Returns {ok, reason}.
func attack_request(id: int, kind: String, yaw: float) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	var weapon := weapon_of(id)
	var why := ""
	if not Weapons.is_attack(kind) or not is_finite(yaw):
		why = "unknown"
	elif not s.get("swing", {}).is_empty() and now < float(s.swing.done_at):
		why = "busy"
	elif GatherChannel.is_active(s.channel):
		why = "gathering"
	elif Weapons.ranged(weapon) and Inventory.count(s.character.inventory, Weapons.ARROW) <= 0:
		why = "arrows" # a bow with no arrows: nothing spent, the pack says what to make
	else:
		var r := Vitals.spend_cost(vitals_of(id), kind, Weapons.stamina_cost(weapon, kind), now)
		why = str(r.reason)
	if why != "":
		_send(id, "s2c_attack_refused", [kind if Weapons.is_attack(kind) else "", why])
		return {"ok": false, "reason": why}
	yaw = wrapf(yaw, -PI, PI)
	s.yaw = yaw
	_lower_guard(id) # a swing drops the guard (Guard: it never locks you in)
	s.swing = {"weapon": weapon, "kind": kind, "yaw": yaw, "yaw0": yaw, "started": now,
		"lands_at": now + Weapons.hit_at(weapon, kind), "done_at": now + Weapons.swing_seconds(weapon, kind), "landed": false}
	s.swings = int(s.get("swings", 0)) + 1
	_send_vitals_if_changed(id)
	var secs := Weapons.swing_seconds(weapon, kind)
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_swing", [id, weapon, kind, secs])
	return {"ok": true, "reason": ""}


## A dodge (c2s_dodge, protocol v16) heading `yaw`: refused (Dodge.check: "unknown", "busy",
## "dead", "winded", "tired") with s2c_dodge(id, yaw, 0, reason) to the dodger alone.
## Otherwise it spends Vitals' dodge stamina, cancels your swing (in its windup the blow never
## lands; in recovery you are free at once) and any gather, and you roll, dash or hop (Dodge.KINDS,
## picked by your pack's weight, Burden; it costs that kind's Dodge.cost) in _tick; everyone in view, you too, gets s2c_dodge. Your
## facing doesn't change. Returns {ok, reason}.
func dodge_request(id: int, yaw: float) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	var now := now_seconds()
	var why := Dodge.check(s.get("dodge", {}), vitals_of(id), yaw, now)
	var kind := Burden.class_of(s.character.inventory) # your haul picks the dodge (Burden)
	if why == "":
		why = str(Vitals.spend_cost(vitals_of(id), "dodge", Dodge.cost(kind), now).reason)
	if why != "":
		_send(id, "s2c_dodge", [id, yaw if is_finite(yaw) else 0.0, 0.0, why])
		return {"ok": false, "reason": why}
	if GatherChannel.is_active(s.channel):
		gather_cancel(id, "moved")
	var cut: bool = not s.get("swing", {}).is_empty() and not bool(s.swing.landed)
	s.swing = {}
	_lower_guard(id) # dodging out of a guard drops it
	s.dodge = Dodge.start(yaw, now, kind, Dodge.carry(s.get("move", Vector2.ZERO), yaw)) # out of a run it goes further
	s.dodge.close = _close_call_walkers(id, now)
	s.dodges = int(s.get("dodges", 0)) + 1
	_send_vitals_if_changed(id)
	print("[combat] %s dodged (%s)%s" % [s.character.name, kind, " out of a swing" if cut else ""])
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_dodge", [id, float(s.dodge.yaw), Dodge.dash_of(s.dodge), ""])
	return {"ok": true, "reason": ""}


## The walkers whose raised grab on player `id` closes within Dodge.CLOSE_CALL of `now`: a
## dodge pressed now reads them, and if their grab then closes on air (_tick_gloam's missed)
## it is a close call and gives stamina back.
func _close_call_walkers(id: int, now: float) -> Array:
	var out: Array = []
	for w in gloam.walkers:
		if int(w.prey) == id and Dodge.is_close_call(Gloam.windup_left(w, now)):
			out.append(int(w.id))
	return out


## A grab by walker `walker_id` closed on air at `now`. If its prey dodged it as a close call
## (Dodge.is_close_call when they pressed), they get Dodge.CLOSE_CALL_REFUND of that dodge's
## stamina back, at once: the bar fills as the arms close on nothing. Returns whether it was one.
func _close_call(walker_id: int, now: float) -> bool:
	var w := Gloam.get_by_id(gloam, walker_id)
	if w.is_empty():
		return false
	var pid := int(w.prey)
	if not sessions.has(pid) or not sessions[pid].logged_in:
		return false
	var s: Dictionary = sessions[pid]
	var d: Dictionary = s.get("dodge", {})
	if d.is_empty() or not walker_id in d.get("close", []):
		return false
	d.close.erase(walker_id)
	var v := vitals_of(pid)
	if v.is_empty() or Vitals.is_dead(v):
		return false
	v.stamina = minf(float(v.get("max_stamina", Vitals.MAX_STAMINA)), float(v.stamina) + Dodge.cost(str(d.get("kind", "medium"))) * Dodge.CLOSE_CALL_REFUND)
	s.close_calls = int(s.get("close_calls", 0)) + 1
	_send_vitals_if_changed(pid)
	print("[combat] %s read walker %d's grab: a close call" % [s.character.name, walker_id])
	return true


## Raise or lower player `id`'s guard (c2s_block, protocol v18; Guard). Lowering always goes.
## A raise is refused (Guard.check: "busy" mid-swing or mid-dash, "dead") with
## s2c_block(id, false, 0, reason) to the raiser alone; otherwise any gather stops, the guard
## goes up and everyone in view, the raiser too, gets s2c_block(id, true, 0, ""). Raising an
## already raised guard changes nothing and says nothing. Returns {ok, reason}.
func block_request(id: int, raised: bool) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	if not raised:
		_lower_guard(id)
		return {"ok": true, "reason": ""}
	if Guard.is_up(s.get("guard", {})):
		return {"ok": true, "reason": ""}
	var now := now_seconds()
	var sw: Dictionary = s.get("swing", {})
	var why := Guard.check(vitals_of(id), not sw.is_empty() and now < float(sw.done_at), Dodge.is_dashing(s.get("dodge", {}), now))
	if why == "" and now < float(s.get("guard_beaten_until", -INF)):
		why = "busy" # a brute's slam just beat the arms down (Gloam.CRUSH_LOCK)
	if why != "":
		_send(id, "s2c_block", [id, false, 0.0, why])
		return {"ok": false, "reason": why}
	if GatherChannel.is_active(s.channel):
		gather_cancel(id, "moved")
	s.guard = Guard.raise(now)
	s.guards = int(s.get("guards", 0)) + 1
	s.move = Guard.limit_move(s.get("move", Vector2.ZERO))
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_block", [id, true, 0.0, ""])
	return {"ok": true, "reason": ""}


## Crouch or stand player `id` (c2s_crouch, protocol v28; Crouch). Standing always goes. Going
## down is refused (Crouch.check: "dead") with s2c_crouch(id, false) to the croucher alone;
## otherwise the move you already had slows to a creep and everyone in view, the croucher too,
## gets s2c_crouch(id, true). Crouching again changes nothing and says nothing. A crouch doesn't
## stop a gather or a swing: you can work and fight low. Returns {ok, reason}.
func crouch_request(id: int, down: bool) -> Dictionary:
	if not sessions.has(id) or not sessions[id].logged_in:
		return {}
	var s: Dictionary = sessions[id]
	if not down:
		_stand_up(id)
		return {"ok": true, "reason": ""}
	if bool(s.get("crouch", false)):
		return {"ok": true, "reason": ""}
	var why := Crouch.check(vitals_of(id))
	if why != "":
		_send(id, "s2c_crouch", [id, false])
		return {"ok": false, "reason": why}
	s.crouch = true
	s.crouches = int(s.get("crouches", 0)) + 1
	s.move = Crouch.limit_move(s.get("move", Vector2.ZERO))
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_crouch", [id, true])
	return {"ok": true, "reason": ""}


## Stands player `id` up if they are crouched, and tells everyone in view (s2c_crouch false).
func _stand_up(id: int) -> void:
	var s: Dictionary = sessions.get(id, {})
	if s.is_empty() or not bool(s.get("crouch", false)):
		return
	s.crouch = false
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_crouch", [id, false])


## Drops player `id`'s guard if it is up, and tells everyone in view (s2c_block raised false).
func _lower_guard(id: int) -> void:
	var s: Dictionary = sessions.get(id, {})
	if s.is_empty() or not Guard.is_up(s.get("guard", {})):
		return
	s.guard = {}
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_block", [id, false, 0.0, ""])


## A blow landed on player `id`'s raised guard, taking `blocked` damage off: everyone in view
## hears and sees it (s2c_block with blocked > 0). A parry (Guard.parries) says "parry" as
## its reason, with the whole blow as `blocked`: a v18 client that doesn't know the word
## still hears a knock on the guard.
func _send_block(id: int, blocked: float, reason: String = "") -> void:
	var s: Dictionary = sessions.get(id, {})
	if s.is_empty():
		return
	for other in players_in_view(CharacterData.position(s.character)):
		_send(other, "s2c_block", [id, true, blocked, reason])


## Where walker `walker_id` stands (for which way its grab comes from), or far off if it is
## gone (a grab from a walker that crumbled this tick then counts as not in front).
## Walker `walker_id`'s kind (Gloam.KINDS), or "" when it is gone.
func _walker_kind(walker_id: int) -> String:
	var w := Gloam.get_by_id(gloam, walker_id)
	return "" if w.is_empty() else str(w.kind)


func gloam_walker_pos(walker_id: int) -> Vector3:
	for w in gloam.get("walkers", []):
		if int(w.id) == walker_id:
			return w.pos
	return Vector3(INF, 0.0, INF)


## Every tick: swings whose windup is over land. The blow is checked from where the swinger
## stands now, facing the way they swung (Weapons.targets_hit against every grazer); each
## grazer struck bolts with its herd (Wildlife.strike) and a hit puts the swinger in combat.
## The swinger always hears back (s2c_swing_hits, maybe empty); everyone else in view only
## on a hit.
func _tick_swings(now: float) -> void:
	for id in sessions.keys():
		var s: Dictionary = sessions[id]
		if not s.logged_in or s.get("swing", {}).is_empty():
			continue
		var sw: Dictionary = s.swing
		if not bool(sw.landed) and now >= float(sw.lands_at):
			sw.landed = true
			_land_swing(id, sw, now)
		if bool(sw.landed) and now >= float(sw.done_at):
			s.swing = {}


func _land_swing(id: int, sw: Dictionary, now: float) -> Array:
	var s: Dictionary = sessions[id]
	var pos := CharacterData.position(s.character)
	var bow := Weapons.ranged(str(sw.weapon))
	# Each target where it is now, or where the swinger was shown it a moment ago (SwingTrack).
	var targets: Array = SwingTrack.as_seen(pos, float(sw.yaw), str(sw.weapon), str(sw.kind), Wildlife.targets(wildlife) + Gloam.targets(gloam), seen_targets, now)
	var flight := Weapons.reach(str(sw.weapon), str(sw.kind))
	if bow:
		# Arrows stop at walls (ArrowPath): nothing behind the first solid in the way is struck.
		flight = ArrowPath.stop(pos, float(sw.yaw), flight)
		targets = targets.filter(func(t): return ArrowPath.reaches(pos, t.pos, flight))
	var all_hits := Weapons.targets_hit(pos, float(sw.yaw), str(sw.weapon), str(sw.kind), targets)
	var damage := Weapons.damage(str(sw.weapon), str(sw.kind))
	# Grazers keep their int ids (s2c_swing_hits names only them, as since v7); walkers are
	# "w<id>" here and go out by their int id in s2c_gloam_hits (v10).
	var hits: Array = []
	var walkers: Array = []
	for t in all_hits:
		if typeof(t) == TYPE_STRING:
			walkers.append(Gloam.id_of_key(t))
		else:
			hits.append(t)
	for cid in hits:
		Wildlife.strike(wildlife, int(cid), pos, now, damage)
		if Wildlife.is_down(wildlife, int(cid)):
			_hunted(id, int(cid))
	var stagger := str(sw.kind) == "heavy"
	var downed: Array = []
	for wid in walkers:
		var bolts_before := int(gloam.get("bolts", 0))
		var fell_at: Vector3 = Gloam.get_by_id(gloam, int(wid)).get("pos", pos)
		# It goes the way the weapon was moving when it met it (Knockback, owner 2026-12-18).
		var knock := Knockback.push(pos, float(sw.yaw), str(sw.weapon), str(sw.kind), fell_at)
		var r := Gloam.strike(gloam, int(wid), id, pos, now, damage, stagger, knock)
		if int(gloam.get("bolts", 0)) > bolts_before:
			print("[gloam] %s broke a pack: the last hound bolts" % s.character.name)
		if int(r.get("rescued", -1)) >= 0:
			s.rescues = int(s.get("rescues", 0)) + 1
			var friend: Dictionary = sessions.get(int(r.rescued), {})
			print("[gloam] %s pulled walker %d off %s" % [s.character.name, int(wid), friend.character.name if friend.get("logged_in", false) else "someone"])
		if bool(r.get("riposte", false)):
			s.ripostes = int(s.get("ripostes", 0)) + 1
			print("[gloam] %s's riposte struck walker %d (x%.1f)" % [s.character.name, int(wid), Gloam.RIPOSTE])
		if bool(r.get("floored", false)):
			s.floored = int(s.get("floored", 0)) + 1
			print("[gloam] %s floored brute %d: its fists were still in the dirt" % [s.character.name, int(wid)])
		elif bool(r.get("felled", false)):
			s.follow_throughs = int(s.get("follow_throughs", 0)) + 1
			print("[gloam] %s followed through: walker %d goes over" % [s.character.name, int(wid)])
		if bool(r.get("kicked", false)):
			s.kicks = int(s.get("kicks", 0)) + 1
			print("[gloam] %s kicked crawler %d back" % [s.character.name, int(wid)])
		if bool(r.get("checked", false)):
			s.checks = int(s.get("checks", 0)) + 1
			print("[gloam] %s checked sprinter %d off its swipe" % [s.character.name, int(wid)])
		if bool(r.get("swatted", false)):
			s.swats = int(s.get("swats", 0)) + 1
			print("[gloam] %s swatted hound %d away" % [s.character.name, int(wid)])
		if bool(r.get("ambush", false)):
			s.ambushes = int(s.get("ambushes", 0)) + 1
			print("[gloam] %s ambushed walker %d (x%.0f)" % [s.character.name, int(wid), Gloam.AMBUSH])
		if bow and str(sw.kind) == "light" and not bool(r.get("down", false)) and Gloam.legged(gloam, int(wid), now):
			s.legged = int(s.get("legged", 0)) + 1
			print("[gloam] %s's snap shot took sprinter %d's legs" % [s.character.name, int(wid)])
		if bool(r.get("down", false)):
			downed.append(int(wid))
			var spoils := _walker_spoils(id, pos, fell_at, INF if bow else CLOTH_FALL)
			s.gloam_downs = int(s.get("gloam_downs", 0)) + 1
			print("[gloam] %s put walker %d down%s" % [s.character.name, int(wid), ", its cloth falls" if spoils > 0 else ""])
			if not (r.get("faltered", []) as Array).is_empty():
				s.falters = int(s.get("falters", 0)) + (r.faltered as Array).size()
				print("[gloam] walker %s falter as walker %d falls" % [r.faltered, int(wid)])
	if not all_hits.is_empty():
		Vitals.dealt(vitals_of(id), now)
		s.swing_hits = int(s.get("swing_hits", 0)) + all_hits.size()
		wear_use(id, str(sw.weapon)) # a landed blow wears what struck it (Combat 4); a miss is free
	if not hits.is_empty():
		print("[combat] %s's %s %s struck grazer %s" % [s.character.name, Weapons.label(str(sw.weapon)).to_lower(), sw.kind, hits])
	if not walkers.is_empty():
		print("[combat] %s's %s %s struck walker %s" % [s.character.name, Weapons.label(str(sw.weapon)).to_lower(), sw.kind, walkers])
	# Striking a walker ends your safe first minute ashore: you picked the fight.
	if not walkers.is_empty():
		end_ashore_grace(id)
	if bow:
		_loose_arrow(id, pos, float(sw.yaw), str(sw.kind), all_hits, flight)
	# Fighting is loud: every swing draws the Gloam, hit or miss (not in your first minute ashore).
	# A bow's twang is quieter than a blow: the one way to start a fight from far off.
	if not in_ashore_grace(id, now):
		Gloam.noise(gloam, pos, now, SWING_NOISE * (BOW_NOISE_SHARE if bow else 1.0))
	for other in players_in_view(pos):
		if other == id or not hits.is_empty():
			_send(other, "s2c_swing_hits", [id, str(sw.kind), hits])
		if not walkers.is_empty():
			_send(other, "s2c_gloam_hits", [id, str(sw.kind), walkers.duplicate(), downed.duplicate()])
	return hits


## A bow shot by player `id` (Weapons.RANGED) from `pos` heading `yaw` just loosed: one arrow
## leaves the pack. It lies where it ended (in what it hit, or at the end of its flight on the
## ground) for anyone to pick up (GroundDrops, E), unless it splintered (Weapons.ARROW_KEPT_*).
## Returns the drop's id, or -1 when it broke.
func _loose_arrow(id: int, pos: Vector3, yaw: float, kind: String, hit_keys: Array, flight: float = INF) -> int:
	if not take_item(id, Weapons.ARROW, 1):
		return -1
	var s: Dictionary = sessions[id]
	s.arrows_loosed = int(s.get("arrows_loosed", 0)) + 1
	var kept := Weapons.ARROW_KEPT_HIT if not hit_keys.is_empty() else Weapons.ARROW_KEPT_MISS
	if loot_rng.randf() >= kept:
		return -1
	var at := arrow_rest(pos, yaw, kind, hit_keys, flight)
	var drop_id := GroundDrops.add(drops, Weapons.ARROW, 1, at, now_seconds())
	if drop_id >= 0:
		_drops_changed()
	return drop_id


## Where a loosed arrow comes to rest: under the first thing it hit, else at the end of its
## flight (Weapons.reach, or `flight` metres when a wall stopped it: ArrowPath) on the ground,
## kept inside the world.
func arrow_rest(pos: Vector3, yaw: float, kind: String, hit_keys: Array, flight: float = INF) -> Vector3:
	var at := Vector3.INF
	if not hit_keys.is_empty():
		var key = hit_keys[0]
		if typeof(key) == TYPE_STRING:
			at = gloam_walker_pos(Gloam.id_of_key(key))
		else:
			var c := Wildlife.get_by_id(wildlife, int(key))
			if not c.is_empty():
				at = c.pos
	if not at.is_finite():
		var far := Weapons.reach(Weapons.RANGED[0], kind)
		if flight < far:
			at = ArrowPath.rest_point(pos, yaw, flight) # at the foot of the wall that stopped it
		else:
			at = Vector3(pos.x + sin(yaw) * far, 0.0, pos.z + cos(yaw) * far)
	at = Terrain.clamp_to_world(at)
	return Vector3(at.x, Terrain.height(at.x, at.z), at.z)


## Fighting pays into crafting (2026-11-30): player `id` just put a walker down, and it may
## leave a scrap of cloth (Gloam.drops_cloth: always the first in a login, then a chance with
## a short run of bad luck at most). It goes straight into the pack with the hunt's toast
## (s2c_gather_result, on Net/Play since v3; no new RPC). Returns how much cloth went in.
func _walker_spoils(id: int, by: Vector3, fell_at: Vector3, fall: float = CLOTH_FALL) -> int:
	var s: Dictionary = sessions[id]
	var dry := int(s.get("cloth_dry", 0))
	if not Gloam.drops_cloth(int(s.get("gloam_downs", 0)), dry, loot_rng.randf()):
		s.cloth_dry = dry + 1
		return 0
	s.cloth_dry = 0
	if GroundDrops.add(drops, Gloam.CLOTH_ITEM, 1, cloth_spot(by, fell_at, fall), now_seconds()) < 0:
		return 0
	_drops_changed()
	return 1


## A walker that just died on your stakes (a pit or a spiked barricade, BuildPieces.spike) pays
## like one you put down by hand, CLOTH_CHANCE, but with no pity count (that is a person's run
## of bad luck, and stakes have none): the scrap lies where it died, the last of Gloam's bodies,
## for whoever comes out in the morning. True when one fell.
func _stake_spoils() -> bool:
	var bodies: Array = gloam.get("bodies", [])
	if bodies.is_empty() or loot_rng.randf() >= Gloam.CLOTH_CHANCE:
		return false
	var at: Vector3 = bodies[bodies.size() - 1].pos
	var y := Terrain.height(at.x, at.z)
	if not is_finite(y) or absf(y - at.y) > 0.6:
		y = at.y
	if GroundDrops.add(drops, Gloam.CLOTH_ITEM, 1, Vector3(at.x, y, at.z), now_seconds()) < 0:
		return false
	_drops_changed()
	return true


## Where a put-down walker's cloth lands (follow-up from #276): at its feet, where the fight
## was. After a blow it is never further than `fall` (CLOTH_FALL) from the one who struck it, so
## one step and E picks it up (GroundDrops.REACH); an arrow's kill passes INF, so the archer walks
## out to where it dropped. On the ground under that spot, or at the height of the feet it is
## laid by (the walker's, or the striker's when pulled in) on a floor.
func cloth_spot(by: Vector3, fell_at: Vector3, fall: float = CLOTH_FALL) -> Vector3:
	var flat := Vector2(fell_at.x - by.x, fell_at.z - by.z)
	var ref_y := fell_at.y # where it fell: its own feet's height
	if flat.length() > fall:
		flat = flat.normalized() * fall
		ref_y = by.y # pulled in beside the striker: their feet's height
	var at := Terrain.clamp_to_world(Vector3(by.x + flat.x, ref_y, by.z + flat.y))
	var y := Terrain.height(at.x, at.z)
	if not is_finite(y) or absf(y - ref_y) > 0.6:
		y = ref_y
	return Vector3(at.x, y, at.z)


## The first hunt (2026-11-24): player `id`'s blow brought creature `cid` down, so its drops
## (Wildlife.drops) go into their pack; s2c_inventory follows at the end of the tick. The
## hunter also gets one s2c_gather_result(item, count) per drop that fit (the hunt toast,
## 2026-11-24, once world drew the hide and meat icons, #200), so a kill pops "+1 Hide" and
## "+2 Raw meat" with the haul sound, exactly like a gather. No new RPC: it has been on
## Net/Play since v3. Returns {item: count added}.
func _hunted(id: int, cid: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	var c := Wildlife.get_by_id(wildlife, cid)
	var got := {}
	var words: Array = []
	for d in Wildlife.drops(str(c.get("kind", "grazer"))):
		var added := give_item(id, str(d[0]), int(d[1]))
		if added > 0:
			got[str(d[0])] = added
			_send(id, "s2c_gather_result", [str(d[0]), added])
			words.append("+%d %s" % [added, Inventory.label(str(d[0]))])
	s.hunted = int(s.get("hunted", 0)) + 1
	print("[hunt] %s brought down %s %d: %s" % [s.character.name, Wildlife.KINDS.get(str(c.get("kind", "grazer")), {}).get("label", "creature"), cid, ", ".join(words) if not words.is_empty() else "pack full"])
	return got


## The hidden dev command /archery (bot test only, ChatCommands.ARCHERY_NAMES): lends player
## `id` a short bow, in hand on the bar's last slot, and ARCHERY_ARROWS arrows, remembering their
## bar. "/archery done" takes back the bow if it was lent and as many arrows as are left of the
## loan, and puts the bar back as it was. Returns the reply.
const ARCHERY_ARROWS := 10
func archery_command(id: int, arg: String) -> String:
	var s: Dictionary = sessions[id]
	var bow: String = Weapons.RANGED[0]
	if arg.strip_edges().to_lower() == "done":
		if not s.has("archery"):
			return "No bow on loan."
		var loan: Dictionary = s.archery
		s.erase("archery")
		var back := mini(int(loan.arrows), Inventory.count(s.character.inventory, Weapons.ARROW))
		if back > 0:
			take_item(id, Weapons.ARROW, back)
		if bool(loan.bow):
			take_item(id, bow, 1)
		s.character.hands = str(loan.hands)
		_send_hands(id)
		return "You hand back the bow (%d arrows back)." % back
	if s.has("archery"):
		return "You already have a bow on loan."
	var had_bow := Inventory.count(s.character.inventory, bow) > 0
	var loan := {"hands": str(s.character.get("hands", "")), "bow": not had_bow, "arrows": 0}
	if not had_bow and give_item(id, bow, 1, true) <= 0:
		return "No room for a bow."
	loan.arrows = give_item(id, Weapons.ARROW, ARCHERY_ARROWS, true)
	s.archery = loan
	var bar := hands_of(id)
	HandBar.assign(bar, HandBar.SLOTS - 1, bow, s.character.inventory)
	bar.held = HandBar.SLOTS - 1
	_set_hands(id, bar)
	_send_hands(id)
	return "A short bow in hand and %d arrows (/archery done gives them back)." % int(loan.arrows)


## The hidden dev command /lure (bot test only): the nearest standing grazer lies down drowsy
## just in front of you (Wildlife.lure), so a bot can land the blows of a hunt without a
## minute-long night stalk. Returns the reply.
func lure_command(id: int) -> String:
	var s: Dictionary = sessions[id]
	var cid := Wildlife.lure(wildlife, CharacterData.position(s.character), float(s.get("yaw", 0.0)), now_seconds(), int(s.get("lured", -1)))
	s.lured = cid
	if cid < 0:
		return "No grazer is standing to lure."
	return "Grazer %d lies down in front of you." % cid


## The hidden dev command /gloam (bot test, dev servers only): with no walker of yours
## standing, one rises Gloam.SUMMON_DISTANCE in front of you, bound to you (it hunts only you
## and crumbles when you leave). "/gloam status" (or /gloam with yours still standing) says
## how it is; once you put it down it says so. "/gloam trip" makes yours trip now (Gloam.trip).
## Returns the reply.
func gloam_command(id: int, arg: String) -> String:
	var s: Dictionary = sessions[id]
	var pos := CharacterData.position(s.character)
	var mine := Gloam.get_by_id(gloam, int(s.get("gloam_summoned", -1)))
	if not mine.is_empty() and arg.strip_edges().to_lower() == "trip":
		# "/gloam trip" (bots, dev servers): your walker goes over now, if it is on its feet and walking.
		if Gloam.trip(gloam, int(mine.id), now_seconds()):
			return "%s %d trips." % [Gloam.KINDS.get(str(mine.kind), Gloam.KINDS.walker).label, int(mine.id)]
		return "%s %d can't trip now (%s)." % [Gloam.KINDS.get(str(mine.kind), Gloam.KINDS.walker).label, int(mine.id), str(mine.state)]
	if not mine.is_empty() and arg.strip_edges().to_lower() == "crawl":
		# "/gloam crawl" (bots, dev servers): your walker goes over now and comes up a crawler.
		if Gloam.cripple(gloam, int(mine.id), now_seconds()):
			return "Zombai %d goes down and won't get up." % int(mine.id)
		return "%s %d can't go down now (%s)." % [Gloam.KINDS.get(str(mine.kind), Gloam.KINDS.walker).label, int(mine.id), str(mine.state)]
	if arg.strip_edges().to_lower() == "fell":
		# "/gloam fell" (bots, dev servers): the nearest standing hound of your "/gloam pack" goes
		# down as if you struck it, and the rest of the pack is cowed (Gloam.HOUND_COWED).
		var best := {}
		for hid in s.get("gloam_pack", []):
			var h := Gloam.get_by_id(gloam, int(hid))
			if not h.is_empty() and (best.is_empty() or Vector2(h.pos.x - pos.x, h.pos.z - pos.z).length() < Vector2(best.pos.x - pos.x, best.pos.z - pos.z).length()):
				best = h
		if best.is_empty():
			return "No hound of your pack is standing."
		var fid := int(best.id)
		var cowed_before := int(gloam.get("cowed", 0))
		var bolts_before := int(gloam.get("bolts", 0))
		Gloam.strike(gloam, fid, id, pos, now_seconds(), Gloam.max_hp("hound") * 10.0, false)
		var line := "Hound %d falls; %d of its pack back off." % [fid, int(gloam.get("cowed", 0)) - cowed_before]
		if int(gloam.get("bolts", 0)) > bolts_before:
			line += " The last one bolts."
		return line
	if arg.strip_edges().to_lower() == "rest":
		# "/gloam pair"'s second walker and "/gloam pack"'s hounds go with "/gloam rest", whether
		# or not the first still stands.
		var partner := Gloam.get_by_id(gloam, int(s.get("gloam_partner", -1)))
		if not partner.is_empty():
			gloam.walkers.erase(partner)
		s.gloam_partner = -1
		var gone := 0
		for hid in s.get("gloam_pack", []):
			var h := Gloam.get_by_id(gloam, int(hid))
			if not h.is_empty():
				gloam.walkers.erase(h)
				gone += 1
		var had_pack: bool = not (s.get("gloam_pack", []) as Array).is_empty()
		s.gloam_pack = []
		if had_pack and mine.is_empty():
			return "The pack crumbles (%d)." % gone
	if not mine.is_empty() and arg.strip_edges().to_lower() == "rest":
		# "/gloam rest" (bots, dev servers): yours crumbles where it stands (a test that is done with it).
		gloam.walkers.erase(mine)
		return "%s %d crumbles." % [Gloam.KINDS.get(str(mine.kind), Gloam.KINDS.walker).label, int(mine.id)]
	if not mine.is_empty():
		return Gloam.describe_walker(mine, pos)
	if arg.strip_edges().to_lower() in ["status", "rest", "crawl"]:
		if int(s.get("gloam_summoned", -1)) >= 0:
			return "Your walker %d is down." % int(s.gloam_summoned)
		var left := ashore_grace_left(id)
		if left > 0.0:
			return "No walker of yours is standing. Ashore: %d s of quiet left." % ceili(left)
		return "No walker of yours is standing."
	var word := arg.strip_edges().to_lower()
	var kind := word if word in ["sprinter", "brute", "hound"] else ("hound" if word == "swat" else ("brute" if word in ["buried", "quake"] else ("sprinter" if word in ["check", "legs"] else "walker")))
	# "/gloam far": one rises Gloam.SUMMON_FAR off, past its sight and not bound to you, so it
	# wanders unaware (Gloam.UNAWARE) until it sees someone: the ambush test. "/gloam behind"
	# (the sneak): by day one rises Gloam.SUMMON_BEHIND off with its back to you, ambling away,
	# well within its sight but out of its view (Gloam.FRONT_HALF); by night, when the dead
	# sense all round, it is "/gloam far".
	var yaw := float(s.get("yaw", 0.0))
	var back := word == "behind" and not WorldClock.is_night(world_seconds())
	var far := word == "far" or (word == "behind" and not back)
	var dist := Gloam.SUMMON_BEHIND if back else (Gloam.SUMMON_FAR if far else Gloam.SUMMON_DISTANCE)
	if word in ["rescue", "swat", "reel", "buried", "check", "falter", "crossed", "quake"]:
		dist = RESCUE_RIG_DISTANCE
	if word == "kick":
		dist = KICK_RIG_DISTANCE
	if word in ["hitch", "knock"]:
		dist = HITCH_RIG_DISTANCE
	if word == "legs":
		dist = LEGS_RIG_DISTANCE
	if word == "feeding":
		# "/gloam feeding" (bots, dev servers): a feeding ground's pack (Gloam.rise_at_feeding_grounds),
		# bound to you, idling FEED_RIG_DISTANCE in front: past a hound's sight, so they wander
		# round the spot unaware until you come closer. "/gloam rest" lays them to rest.
		var at := Vector3(pos.x + sin(yaw) * FEED_RIG_DISTANCE, 0.0, pos.z + cos(yaw) * FEED_RIG_DISTANCE)
		var fids := Gloam.rise_pack(gloam, at, now_seconds(), [], id)
		for hid in fids:
			var h := Gloam.get_by_id(gloam, int(hid))
			h.home = Vector3(at.x, h.pos.y, at.z) # they wander round the carcass
			h.feed = -1 # a rigged ground: no real feeding ground's rest is kept for it
		s.gloam_pack = fids
		s.gloam_summoned = -1
		return "A pack of %d hounds idles %d m in front of you (walkers %s)." % [fids.size(), roundi(FEED_RIG_DISTANCE), ", ".join(PackedStringArray(fids.map(func(i): return str(i))))]
	if word == "pack":
		# "/gloam pack" (bots, dev servers): a pack of Gloam.HOUND_PACK hounds bound to you rises
		# SUMMON_DISTANCE in front, for "/gloam fell" (the cowed pack). They count as one
		# summon: "/gloam rest" lays them all to rest.
		var spot := Vector3(pos.x + sin(yaw) * dist, 0.0, pos.z + cos(yaw) * dist)
		var ids := Gloam.rise_pack(gloam, spot, now_seconds(), [], id)
		s.gloam_pack = ids
		s.gloam_summoned = -1
		return "A pack of %d hounds rises %d m in front of you (walkers %s)." % [ids.size(), roundi(dist), ", ".join(PackedStringArray(ids.map(func(i): return str(i))))]
	var w := Gloam.summon(gloam, id, pos, yaw, now_seconds(), kind, dist)
	if far or back:
		w.bound = -1
	if back:
		w.yaw = yaw
		w.target = Vector3(w.pos.x + sin(yaw) * Gloam.WANDER_RADIUS, 0.0, w.pos.z + cos(yaw) * Gloam.WANDER_RADIUS)
		w.until = now_seconds() + Gloam.BEHIND_LINGER
	s.gloam_summoned = int(w.id)
	if word == "rescue":
		# "/gloam rescue" (bots, dev servers): one rises in reach with its arms already up for
		# someone else (a prey id no player has, so the grab closes on nobody), a long windup
		# so a bot's bare-handed haymaker can pull it off them (Gloam.strike's rescue).
		w.state = "grab"
		w.prey = RESCUE_RIG_PREY
		w.grab_at = now_seconds() + RESCUE_RIG_WINDUP
		return "A Zombai rises %d m in front of you, reaching for someone else (walker %d)." % [roundi(dist), int(w.id)]
	if word == "reel":
		# "/gloam reel" (bots, dev servers): a walker rises in reach already reeling from a
		# haymaker, for a second one to follow through (Gloam.FOLLOW_UP).
		w.state = "stagger"
		w.until = now_seconds() + REEL_RIG_SECONDS
		w.staggered_at = now_seconds()
		w.prey = id
		return "A Zombai rises %.1f m in front of you, reeling (walker %d)." % [dist, int(w.id)]
	if word == "buried":
		# "/gloam buried" (bots, dev servers): a brute rises in reach with its fists buried, as
		# after a late dodge of its slam (Gloam.overreach), for two haymakers to floor it.
		w.state = "recover"
		w.until = now_seconds() + BURIED_RIG_SECONDS
		w.buried_until = float(w.until)
		w.prey = id
		return "A brute rises %.1f m in front of you, its fists in the dirt (walker %d)." % [dist, int(w.id)]
	if word == "risen":
		# "/gloam risen" (bots, dev servers): one of the battlefield's fallen gets up in front of
		# you (Gloam.get_up): down on the ground for Gloam.LINE_LIE, then up and after you.
		Gloam.get_up(w, now_seconds(), pos)
		w.prey = id
		return "A Zombai gets up off the ground %d m in front of you (walker %d)." % [roundi(dist), int(w.id)]
	if word == "kick":
		# "/gloam kick" (bots, dev servers): a crawler rises at your feet and comes on, for a
		# light jab to knock back (Gloam.strike's kick, CRAWLER_KICK).
		w.kind = "crawler"
		w.state = "hunt"
		w.prey = id
		return "A crawler rises %.1f m in front of you, at your feet (walker %d)." % [dist, int(w.id)]
	if word == "hitch":
		# "/gloam hitch" (bots, dev servers): a walker rises in bare hands' reach with its back
		# to you, ambling away unaware, so a bot's light jab lands on one that isn't winding up
		# a grab: it must hitch, knocked back a step (Gloam.JAB_HITCH).
		w.yaw = yaw
		w.state = "wander"
		w.target = Vector3(w.pos.x + sin(yaw) * Gloam.WANDER_RADIUS, 0.0, w.pos.z + cos(yaw) * Gloam.WANDER_RADIUS)
		w.until = now_seconds() + Gloam.BEHIND_LINGER
		return "A Zombai rises %.1f m in front of you, its back to you (walker %d)." % [dist, int(w.id)]
	if word == "knock":
		# "/gloam knock" (bots, dev servers): a walker rises in bare hands' reach facing you, off
		# balance from a grab that missed (KNOCK_RIG_RECOVER), for a haymaker to knock it across.
		w.yaw = Gloam._yaw_to(w.pos, pos)
		w.state = "recover"
		w.prey = id
		w.until = now_seconds() + KNOCK_RIG_RECOVER
		return "A Zombai rises %.1f m in front of you, facing you, off balance (walker %d)." % [dist, int(w.id)]
	if word == "check":
		# "/gloam check" (bots, dev servers): a sprinter rises in reach with its swipe on you
		# already winding up (SWAT_RIG_WINDUP), so a bot's light jab can check it (Gloam.strike).
		w.state = "grab"
		w.prey = id
		w.grab_at = now_seconds() + SWAT_RIG_WINDUP
		return "A sprinter rises %.1f m in front of you, its swipe winding up (walker %d)." % [dist, int(w.id)]
	if word == "swat":
		# "/gloam swat" (bots, dev servers): a hound rises in reach with its bite on you already
		# winding up (SWAT_RIG_WINDUP), so a bot's light jab can turn it away (Gloam.strike's swat).
		w.state = "grab"
		w.prey = id
		w.grab_at = now_seconds() + SWAT_RIG_WINDUP
		return "A hound rises %.1f m in front of you, its bite winding up (walker %d)." % [dist, int(w.id)]
	if word == "legs":
		# "/gloam legs" (bots, dev servers): a sprinter rises LEGS_RIG_DISTANCE in front and comes
		# for you on the run: a snap shot (a light draw) takes its legs (Gloam.legged).
		w.state = "hunt"
		w.prey = id
		return "A sprinter rises %d m in front of you, running at you (walker %d)." % [roundi(dist), int(w.id)]
	if word == "quake":
		# "/gloam quake" (bots, dev servers): a brute rises in reach with its slam on you winding up
		# (CROSSED_RIG_WINDUP), and a walker stands reeling CROSSED_RIG_BEHIND behind you, where
		# its fists will land: dodge the slam late and the ground throws the walker down (Gloam.QUAKE_AT).
		w.state = "grab"
		w.prey = id
		w.grab_at = now_seconds() + CROSSED_RIG_WINDUP
		var under := Gloam.summon(gloam, id, pos, yaw, now_seconds(), "walker", -CROSSED_RIG_BEHIND)
		under.state = "stagger"
		under.until = now_seconds() + CROSSED_RIG_WINDUP + 2.0
		under.prey = id
		s.gloam_partner = int(under.id)
		return "A brute rises %.1f m in front of you, its slam coming, a Zombai just behind you (walker %d, walker %d)." % [dist, int(w.id), int(under.id)]
	if word == "crossed":
		# "/gloam crossed" (bots, dev servers): a walker rises in reach with its grab on you winding
		# up (CROSSED_RIG_WINDUP), and a second stands reeling CROSSED_RIG_BEHIND behind you, on its
		# line: dodge the grab late and its lunge claws the one behind you (Gloam.CLAW_EXTRA).
		w.state = "grab"
		w.prey = id
		w.grab_at = now_seconds() + CROSSED_RIG_WINDUP
		w.yaw = Gloam._yaw_to(w.pos, pos)
		var behind := Gloam.summon(gloam, id, pos, yaw, now_seconds(), "walker", -CROSSED_RIG_BEHIND)
		behind.state = "stagger"
		behind.until = now_seconds() + CROSSED_RIG_WINDUP + 2.0
		behind.prey = id
		s.gloam_partner = int(behind.id)
		return "A Zombai rises %.1f m in front of you reaching for you, another just behind you (walker %d, walker %d)." % [dist, int(w.id), int(behind.id)]
	if word == "falter":
		# "/gloam falter" (bots, dev servers): a walker rises in reach on its last legs (1 health),
		# standing reeling (REEL_RIG_SECONDS), and a second, bound to you, comes on FALTER_RIG_GAP
		# behind it: put the first down with a haymaker and the second flinches (Gloam.FALTER_SECONDS).
		w.state = "stagger"
		w.until = now_seconds() + REEL_RIG_SECONDS
		w.hp = 1.0
		w.prey = id
		var behind := Gloam.summon(gloam, id, pos, yaw, now_seconds(), "walker", dist + FALTER_RIG_GAP)
		behind.state = "hunt"
		behind.prey = id
		s.gloam_partner = int(behind.id)
		return "A Zombai rises %.1f m in front of you on its last legs, another behind it (walker %d, walker %d)." % [dist, int(w.id), int(behind.id)]
	if word == "flank":
		# "/gloam flank" (bots, dev servers): two walkers bound to you rise in line in front,
		# SUMMON_DISTANCE and FLANK_RIG_GAP further, and come for you as free ones do: the nearer
		# straight on, the other round to your flank (Gloam.FLANK_ANGLE). "/gloam rest" takes both.
		var behind := Gloam.summon(gloam, id, pos, yaw, now_seconds(), "walker", dist + FLANK_RIG_GAP)
		s.gloam_partner = int(behind.id)
		for one in [w, behind]:
			one.flanks = true
			one.state = "hunt"
			one.prey = id
		return "Two Zombai rise in front of you, one behind the other (walker %d, walker %d)." % [int(w.id), int(behind.id)]
	if word == "pair":
		# "/gloam pair" (bots, dev servers): a second walker bound to you rises Gloam.PAIR_GAP
		# straight behind the first, so a heavy blow's shove drives the first into it (Gloam.KNOCK).
		var second := Gloam.summon(gloam, id, pos, yaw, now_seconds(), "walker", dist + Gloam.PAIR_GAP)
		s.gloam_partner = int(second.id)
		return "A Zombai rises %d m in front of you, another just behind it (walker %d, walker %d)." % [roundi(dist), int(w.id), int(second.id)]
	return "A %s rises %d m in front of you%s (walker %d)." % [kind if kind != "walker" else "Zombai",
		roundi(dist), ", its back to you" if back else "", int(w.id)]


## The hidden dev commands /hurt N (1 to 1000 damage, default 10) and /vitals. Returns the
## reply ("" after a knock-down, whose own line is the answer).
func vitals_command(id: int, line: String) -> String:
	if ChatCommands.is_vitals(line):
		var arg := ChatCommands.argument(line).to_lower().split(" ", false)
		if arg.size() >= 1 and arg[0] == "hunger":
			# "/vitals hunger" reads hunger, "/vitals hunger 30" sets it (bots, dev servers).
			if arg.size() == 2 and arg[1].is_valid_float():
				Needs.set_hunger(sessions[id].character, arg[1].to_float())
				_tick_needs(id, Needs.tier_of(sessions[id].character))
			return "%s %s" % [Vitals.describe(vitals_of(id), now_seconds()), Needs.describe(sessions[id].character)]
		if arg.size() >= 1 and arg[0] == "days":
			# "/vitals days" reads days survived; "/vitals days night" (bots, dev servers) counts
			# you as having been out in the last night that ended, so the next tick settles it
			# as it would at dawn (a bot can't wait out a 40-minute day).
			if arg.size() == 2 and arg[1] == "night":
				sessions[id].character.night_seen = Nights.last_night_id(world_seconds())
				if Nights.tick(sessions[id].character, world_seconds()):
					_lived_through_the_night(id, world_seconds())
			return Nights.describe(sessions[id].character)
		if arg.size() >= 1 and arg[0] == "wear":
			# "/vitals wear" reads your wear; "/vitals wear wooden_club 3" (bots, dev servers) leaves
			# the club 3 uses from breaking, so a bot can hear the crack and the break, and repair.
			if arg.size() == 3 and Wear.wears(arg[1]) and arg[2].is_valid_int():
				var w := wear_of(id)
				var uses := clampi(Wear.life(arg[1]) - arg[2].to_int(), 0, Wear.life(arg[1]) - 1)
				if uses > 0:
					w[arg[1]] = uses
				else:
					w.erase(arg[1])
				_set_wear(id, w)
				_send_wear(id)
			return "Wear: %s" % JSON.stringify(Wear.to_wire(wear_of(id), sessions[id].character.inventory))
		if arg.size() >= 1 and arg[0] == "heal":
			# "/vitals heal" (bots, dev servers): full health and stamina, so a bot's scripted
			# fight starts the same whatever the run did to it before.
			var v := vitals_of(id)
			v.hp = float(v.get("max_hp", Vitals.MAX_HP))
			v.stamina = float(v.get("max_stamina", Vitals.MAX_STAMINA))
			v.winded_until = -INF
			_send_vitals_if_changed(id)
			return Vitals.describe(v, now_seconds())
		if arg.size() >= 1 and arg[0] == "thirst":
			# "/vitals thirst" reads thirst, "/vitals thirst 30" sets it (bots, dev servers).
			if arg.size() == 2 and arg[1].is_valid_float():
				Needs.set_thirst(sessions[id].character, arg[1].to_float())
				_tick_needs(id, Needs.tier_of(sessions[id].character))
			return "%s %s" % [Vitals.describe(vitals_of(id), now_seconds()), Needs.describe_thirst(sessions[id].character)]
		return Vitals.describe(vitals_of(id), now_seconds())
	var amount := ChatCommands.hurt_amount(line)
	if amount <= 0:
		return "Hurt how much? Try /hurt 30 (1 to %d)." % ChatCommands.HURT_MAX
	var r := hurt(id, float(amount))
	if r.is_empty():
		return ""
	if bool(r.knocked_down):
		return "" # knock_down sent Vitals.KNOCKED_DOWN_TEXT, which says it all
	return "You take %d damage. %s" % [amount, Vitals.describe(vitals_of(id), now_seconds())]


## Where "Return to Spawn Meadow" puts player `id`: on a 3 m arc south of spawn, away from
## the workbench (3, -2), spread by peer id so a crowd doesn't land in one spot.
static func unstuck_spot(id: int) -> Vector3:
	var a := PI / 6.0 + float(absi(id) % 5) * (PI * 2.0 / 3.0) / 4.0 # PI/6 .. 5PI/6
	return Terrain.clamp_to_world(WorldGen.spawn_point() + Vector3(cos(a), 0.0, sin(a)) * 3.0)


## Server-authoritative inventory changes. Every system that hands out or uses up items
## (gathering, crafting, quests) goes through these two, never edits the Dictionary itself.
## The change is saved with the character (autosave, logout, shutdown), and the player gets
## their new pack as s2c_inventory at the end of the tick (_flush_inventories).
## Returns how many were added: only what the grid pack has room for (PackGrid.room_for),
## and stacks cap at Inventory.MAX_STACK. `force` skips the room check, only for handing back
## what was just taken (a craft that failed), so nothing is ever lost.
func give_item(id: int, item: String, qty: int, force := false) -> int:
	if not sessions.has(id) or not sessions[id].logged_in:
		return 0
	var ch: Dictionary = sessions[id].character
	if not force:
		qty = mini(qty, PackGrid.room_for(ch.inventory, ch.get("pack", []), item))
	var fresh := Wear.wears(item) and Inventory.count(ch.inventory, item) <= 0
	var added := Inventory.add(ch.inventory, item, qty)
	if added > 0 and fresh:
		_forget_wear(id, item) # a new one is new, whatever happened to the last
	if added > 0:
		_relayout(ch)
		sessions[id].inv_dirty = true
		print("[inventory] %s +%d %s" % [sessions[id].character.name, added, item])
		_hand_gained(id, item) # a new weapon or tool goes on the hand bar (HandBar.gained)
	return added


## Lays `ch`'s pack out again after a change and keeps every stack's place, so the
## saved layout always names every stack (PackGrid.room_for relies on that).
func s_pack(id: int) -> Array:
	return sessions[id].character.get("pack", []) if sessions.has(id) else []


static func _relayout(ch: Dictionary) -> void:
	ch.pack = PackGrid.places_of(PackGrid.layout(ch.get("inventory", {}), ch.get("pack", [])))


## c2s_pack_move (v13): moves one stack in player `id`'s grid pack. Returns whether it moved;
## the layout goes back to the player either way, so a refused drag snaps back.
func pack_move(id: int, item: String, index: int, x: int, y: int, turned: bool) -> bool:
	if not sessions.has(id) or not sessions[id].logged_in:
		return false
	var ch: Dictionary = sessions[id].character
	var places := PackGrid.move(ch.inventory, ch.get("pack", []), item.left(32), index, x, y, turned)
	if not places.is_empty():
		ch.pack = places
		_relayout(ch)
	_send(id, "s2c_pack", [ch.pack])
	return not places.is_empty()


## c2s_pack_drop (v13): player `id` drops one whole stack of their pack (it is gone).
## Returns how many were dropped.
func pack_drop(id: int, item: String, index: int) -> int:
	if not sessions.has(id) or not sessions[id].logged_in:
		return 0
	var ch: Dictionary = sessions[id].character
	var laid := PackGrid.layout(ch.inventory, ch.get("pack", []))
	for st in (laid.placed as Array) + (laid.over as Array):
		if str(st.item) == item and int(st.index) == index:
			# The stack's own place goes too, and the stacks after it keep theirs.
			var places: Array = []
			for p in ch.get("pack", []):
				if str(p[0]) != item or int(p[1]) < index:
					places.append(p)
				elif int(p[1]) > index:
					places.append([p[0], int(p[1]) - 1, p[2], p[3], p[4]])
			var was: Array = ch.pack
			ch.pack = places
			var used := Wear.used(wear_of(id), item) # a worn tool keeps its wear on the ground
			if take_item(id, item, int(st.n)):
				var at := GroundDrops.spot_ahead(CharacterData.position(ch), float(sessions[id].get("yaw", 0.0)),
					func(x: float, z: float) -> float: return Terrain.height(x, z))
				var drop_id := GroundDrops.add(drops, item, int(st.n), Terrain.clamp_to_world(at), now_seconds(), used)
				print("[pack] %s dropped %d %s on the ground (drop %d, %d lying out)" % [ch.name, int(st.n), item,
					drop_id, GroundDrops.count(drops)])
				_drops_changed()
				return int(st.n)
			ch.pack = was
	return 0


## c2s_place("pickup") (v22): player `id` picks up the nearest stack lying within
## GroundDrops.REACH. What their pack has room for comes in at once; the rest stays down.
## Answered with s2c_place_result("pickup") and a haul toast (s2c_gather_result); everyone gets
## s2c_drops. Refused ("none", "full", "have", "dead") it costs nothing.
func pickup_request(id: int) -> Dictionary:
	var s: Dictionary = sessions[id]
	if Vitals.is_dead(vitals_of(id)):
		return {"ok": false, "reason": "dead", "text": GroundDrops.text("dead"), "fire_id": -1}
	var d := GroundDrops.nearest(GroundDrops.list(drops), CharacterData.position(s.character))
	if d.is_empty():
		return {"ok": false, "reason": "none", "text": GroundDrops.text("none"), "fire_id": -1}
	var item := str(d.item)
	if item in Inventory.ONE_ONLY and Inventory.has(s.character.inventory, item):
		return {"ok": false, "reason": "have", "text": GroundDrops.text("have"), "fire_id": -1}
	var room := PackGrid.room_for(s.character.inventory, s.character.get("pack", []), item)
	var used := int(d.get("used", 0))
	var n := GroundDrops.take(drops, int(d.id), room)
	if n <= 0:
		return {"ok": false, "reason": "full", "text": GroundDrops.text("full"), "fire_id": -1}
	var got := give_item(id, item, n)
	if got < n: # the pack's count said yes but the stack cap said no: lay the rest back down
		GroundDrops.add(drops, item, n - got, d.pos, now_seconds(), used)
	if got > 0 and used > 0:
		var w := wear_of(id)
		w[item] = used
		_set_wear(id, w)
		_send_wear(id)
	print("[pack] %s picked up %d %s (drop %d, %d lying out)" % [s.character.name, got, item, int(d.id), GroundDrops.count(drops)])
	_drops_changed()
	if got > 0:
		_send(id, "s2c_gather_result", [item, got])
	return {"ok": got > 0, "reason": "" if got > 0 else "full", "text": "" if got > 0 else GroundDrops.text("full"), "fire_id": -1}


## Everyone online gets the whole list of drops (s2c_drops, v22).
func _drops_changed() -> void:
	var entries := GroundDrops.to_wire(drops)
	for pid in sessions:
		if sessions[pid].logged_in:
			_send(pid, "s2c_drops", [entries])


func _on_pack_move(id: int, item: String, index: int, x: int, y: int, turned: bool) -> void:
	if not _play_allowed(id, "_last_pack"):
		return
	pack_move(id, item, index, x, y, turned)


func _on_pack_drop(id: int, item: String, index: int) -> void:
	if not _play_allowed(id, "_last_pack"):
		return
	pack_drop(id, item, index)


## Removes exactly qty of item, or nothing. Returns whether it was removed.
func take_item(id: int, item: String, qty: int) -> bool:
	if not sessions.has(id) or not sessions[id].logged_in:
		return false
	var ok := Inventory.remove(sessions[id].character.inventory, item, qty)
	if ok and Inventory.count(sessions[id].character.inventory, item) <= 0:
		_forget_wear(id, item) # gone from the pack: its wear goes with it (Wear.forget)
	if ok:
		_relayout(sessions[id].character)
		sessions[id].inv_dirty = true
		print("[inventory] %s -%d %s" % [sessions[id].character.name, qty, item])
		if HandBar.holdable(item):
			_held_changed(id) # the thing in hand may be gone (dropped, crafted away)
	return ok


## Sends an RPC only if the peer is still fully connected. A peer that has started
## disconnecting but whose disconnect signal has not fired yet has no channels left.
## The RPC lives on Net itself or on one of Net's child nodes (new RPCs go on a child, so
## old clients' RPC numbering stays the same; see tests/protocol/README.md). A message the
## running protocol has no RPC for yet is skipped, so the server can produce v3 messages
## before the v3 bump without old clients ever receiving an unknown RPC.
func _send(id: int, method: StringName, args: Array) -> void:
	if net == null:
		test_outbox.append([id, str(method), args])
		return
	var target := _rpc_node(method)
	if target == null:
		if not _not_in_protocol.has(method):
			_not_in_protocol[method] = true
			print("[server] %s is not in protocol v%d yet; not sent" % [method, GameConfig.PROTOCOL_VERSION])
		return
	if not _is_live(id):
		return
	Callable(target, "rpc_id").callv([id, method] + args)


func _rpc_node(method: StringName) -> Node:
	if net.has_method(method):
		return net
	for child in net.get_children():
		if child.has_method(method):
			return child
	return null


func _is_live(id: int) -> bool:
	var mp := multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer:
		var p: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(id)
		return p != null and p.get_state() == ENetPacketPeer.STATE_CONNECTED
	if mp is WebSocketMultiplayerPeer:
		var w: WebSocketPeer = (mp as WebSocketMultiplayerPeer).get_peer(id)
		return w != null and w.get_ready_state() == WebSocketPeer.STATE_OPEN
	return mp != null


func _save_all() -> void:
	var n := 0
	for id in sessions:
		var s: Dictionary = sessions[id]
		if s.logged_in:
			if store.save_character(s.character):
				n += 1
			else:
				push_error("[server] autosave failed for %s: %s" % [s.character.name, store.last_error])
	if n > 0:
		print("[server] autosaved %d characters" % n)


func shutdown() -> void:
	if _stopping:
		return
	_stopping = true
	print("[server] shutting down, saving everyone")
	_save_all()
	store.close()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	print("[server] stopped cleanly")
	get_tree().quit(0)
