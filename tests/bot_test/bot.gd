extends Node
## A simulated player for the bot test. Logs in, walks around, chats, disconnects,
## reconnects, checks its saved position came back, and writes a JSON verdict.
## Extra behaviours (one per stream feature) are plugged in from tests/bot_test/behaviours/,
## see bot_behaviour.gd.
##
## Args: --bot --name=bot_1 --password=... --address=127.0.0.1:7777 --transport=enet
##       --duration=180 --result=/path/result.json --expect-peers=7
## Player-cap phase (run_bot_test.run_player_cap): --single-login plays once with no
## disconnect/reconnect cycle (one login expected); --retry-when-full treats "The world is
## full" as a wait, not a failure: it reconnects every FULL_RETRY seconds until let in, then
## plays at least FULL_MIN_PLAY seconds.
## Wipe phase (run_bot_test.run_wipe): --expect-wipe=online|offline, see expect_wipe.

const BotBehaviour := preload("res://tests/bot_test/bot_behaviour.gd")
## Slash commands go out one at a time, at least this far apart, so behaviours never trip the
## server's shared per-player command cooldown (GameConfig.CHAT_COOLDOWN) on each other.
const COMMAND_GAP := GameConfig.CHAT_COOLDOWN + 0.15
## Net/Play requests the server rate-limits per player and drops without an answer when they
## come too close (Server.PLAY_REQUEST_GAP, 0.1 s): send_play spaces these out by SPACED_GAP.
const SPACED_PLAY := {"c2s_craft": true, "c2s_place": true}
const SPACED_GAP := 0.15
const MAX_QUEUED_COMMANDS := 16
## --retry-when-full: seconds between login attempts while the world is full.
const FULL_RETRY := 2.0
## --retry-when-full: once let in, play at least this long (walk, chat, see the others).
const FULL_MIN_PLAY := 15.0
## Server.WIPE_TEXT, the line everyone online gets as the wipe sends them off (a unit test
## keeps the two equal).
const WIPE_TEXT := "The island is wiped. Log back in to wash up on a new one."
## --expect-wipe: the longest a login after the wipe may take (the server rolls the new island
## before it answers anyone), and how long an =offline bot stays away after the one-minute
## warning (the wipe comes at most 65 s after it: the server checks every 5 s).
const WIPE_REJOIN_MAX := 120.0
const WIPE_OFFLINE_BACK := 80.0

## Emitted the moment a queued command goes out (qa_fun_metrics times answers from here).
signal command_sent(text: String)
## Emitted as a Net/Play request (c2s_gather_start, c2s_gather_cancel, c2s_craft) goes out
## through send_play: the player pressed E, walked a cancel or pressed Craft. qa_fun_metrics
## times the game's answer from here, like command_sent for slash commands.
signal play_sent(method: String, args: Array)

var net: Node
var behaviours: Array = []
var bot_name := "bot_1"
var password := "botpassword"
var host := "127.0.0.1"
var port := GameConfig.DEFAULT_PORT
var transport := "enet"
var duration := 180.0
var result_path := ""
var expect_peers := 0
## Every command-line arg, for behaviours with options of their own (qa_gather_ledger's probe).
var args := {}
## --only-behaviour=a,b loads just those behaviours (by file name, without .gd).
var only_behaviours := PackedStringArray()
## --single-login: one login, no disconnect/reconnect cycle.
var single_login := false
## --retry-when-full: a "world is full" refusal means wait and try again.
var retry_when_full := false
## --expect-wipe=online|offline: the server wipes its island while this bot plays, and its
## second login is on the new island (so its place there is not checked against where it left;
## qa_wipe checks it). "online": it is still playing when the wipe sends it off with WIPE_TEXT,
## and logs straight back in. "offline": it logs out at the one-minute warning and comes back
## WIPE_OFFLINE_BACK seconds later, after the wipe. "" (the default): no wipe expected.
var expect_wipe := ""

var phase := "connecting"
var elapsed := 0.0
var my_id := 0
var my_pos := Vector3.ZERO
var have_pos := false
var seq := 0
var move := Vector2.ZERO
var yaw := 0.0
## After a c2s_attack the bot faces that swing's yaw on c2s_input until its blow could land, as
## client.gd does (_facing_swing): the server turns a swing after the input yaw in its windup
## (SwingTrack), so a bot walking off another way must not steer its own blow.
var _swing_face := 0.0
var _swing_face_until := -INF
var rng := RandomNumberGenerator.new()
var next_chat := 0.0
var next_turn := 0.0
var disconnect_at := 0.0
var reconnect_at := 0.0
var last_snapshot_tick := -1
## Lit campfires (x, y, z) from the last s2c_campfires: a walker never comes within
## Gloam.FIRE_KEEPAWAY of one, so the scripted fights wait until we stand clear of them
## (BotBehaviour.clear_of_fires).
var lit_fires: Array = []

var failures: PackedStringArray = []
var stats := {
	"logins": 0, "snapshots": 0, "chats_sent": 0, "chats_from_others": 0,
	"max_peers_seen": 0, "distance_walked": 0.0, "position_restored": false,
	"spawn_before_disconnect": [], "spawn_after_reconnect": [],
	"commands_sent": 0, "max_command_wait": 0.0, "play_sent": 0,
	"full_refusals": 0, "login_waits": [],
}
var _pos_at_disconnect := Vector3.ZERO
var _others := {}
var _phase_started := 0.0
var _spaced_last := {} ## method -> elapsed when one last went out (SPACED_PLAY)
var _spaced_queue: Array = [] ## [method, args] held for SPACED_GAP
var _commands: Array = [] ## [text, on_sent: Callable, queued_at] waiting for the command gap
var _last_command_at := -INF
var _connect_at := 0.0 ## when the last connect began: stats.login_waits times each login from it
var _wiped := false ## heard WIPE_TEXT (--expect-wipe)
var _rejoin_from := 0.0 ## when the login after the wipe began (--expect-wipe): retries keep it


func start(p_net: Node, p_args: Dictionary) -> void:
	net = p_net
	args = p_args
	bot_name = str(args.get("name", bot_name))
	password = str(args.get("password", password))
	var parsed := Transport.parse_address(str(args.get("address", "127.0.0.1:%d" % GameConfig.DEFAULT_PORT)), str(args.get("transport", "enet")))
	transport = parsed[0]
	host = parsed[1]
	port = parsed[2]
	duration = float(args.get("duration", "180"))
	result_path = str(args.get("result", ""))
	expect_peers = int(args.get("expect-peers", "0"))
	if str(args.get("only-behaviour", "")) != "":
		only_behaviours = str(args["only-behaviour"]).split(",", false)
	single_login = args.has("single-login")
	retry_when_full = args.has("retry-when-full")
	expect_wipe = str(args.get("expect-wipe", "")).strip_edges().to_lower()
	if expect_wipe not in ["", "online", "offline"]:
		_fail("--expect-wipe must be online or offline, got " + expect_wipe)
		expect_wipe = ""
	rng.seed = hash(bot_name)
	disconnect_at = INF if single_login or expect_wipe != "" else duration * rng.randf_range(0.35, 0.55)
	next_chat = rng.randf_range(3.0, 8.0)

	net.login_result.connect(_on_login_result)
	net.snapshot.connect(_on_snapshot)
	net.world_config.connect(func(c): WorldGen.apply(c)) # the server's world, as the client does
	# What players built, as the client's BuiltPieces keeps it: the desync check below stands a
	# body on a built floor or foundation (MoveSolids.off_ground), so every bot needs the list,
	# not only those running gameplay_build.
	net.pieces_changed.connect(func(entries): BuildPieces.publish(BuildPieces.from_wire(entries)))
	# Which resource nodes are empty, as the client keeps it: an emptied node is out of the way
	# (MoveSolids.set_node_down), so the solid checks below judge it as the server does.
	net.nodes_depleted.connect(MoveSolids.set_nodes_down)
	net.node_state.connect(MoveSolids.set_node_down)
	net.chat_message.connect(_on_chat)
	net.campfires_changed.connect(func(entries): lit_fires = lit_fires_from_wire(entries))
	# Every knock-down sends us home, whatever caused it (gameplay_vitals' /hurt, or a walker
	# that got to us): checks that judge distances from our position give it TELEPORT_GRACE.
	net.system_message.connect(_on_system)
	net.player_joined.connect(func(id, _n, _s): _others[id] = true)
	net.player_left.connect(func(id): _others.erase(id))
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_load_behaviours()
	_connect()


func _load_behaviours() -> void:
	var loaded: Array = BotBehaviour.load_all()
	for e in loaded[1]:
		_fail(e)
	behaviours = BotBehaviour.only(loaded[0], only_behaviours)
	for want in only_behaviours:
		if not behaviours.any(func(b): return b.name == want):
			_fail("--only-behaviour: no behaviour named %s" % want)
	for b in behaviours:
		b.bot = self
		b.setup(net)


func _connect() -> void:
	var made := Transport.create_client(transport, host, port)
	if made[1] != OK:
		_fail("could not create client: " + error_string(made[1]))
		_finish()
		return
	multiplayer.multiplayer_peer = made[0]
	_phase_started = elapsed
	_connect_at = elapsed


## A login after the wipe can find the server still rolling the new island, too busy to finish
## the handshake: try again until WIPE_REJOIN_MAX. Anywhere else a failed connection fails.
func _on_connection_failed() -> void:
	if expect_wipe != "" and phase == "reconnecting" and elapsed - _rejoin_from < WIPE_REJOIN_MAX:
		stats.rejoin_retries = int(stats.get("rejoin_retries", 0)) + 1
		multiplayer.multiplayer_peer = null
		_connect()
		return
	_fail("connection failed in phase " + phase)


func _on_connected() -> void:
	net.c2s_login.rpc_id(1, GameConfig.PROTOCOL_VERSION, bot_name, password)


func _on_login_result(ok: bool, message: String, id: int, character: Dictionary) -> void:
	if not ok and retry_when_full and stats.logins == 0 and message.begins_with("The world is full"):
		stats.full_refusals += 1
		if not stats.has("full_text"):
			stats.full_text = message
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
		phase = "full_wait"
		_phase_started = elapsed
		reconnect_at = elapsed + FULL_RETRY
		return
	if not ok:
		_fail("login rejected: " + message)
		_finish()
		return
	stats.logins += 1
	stats.login_waits.append(snappedf(elapsed - _connect_at, 0.01))
	my_id = id
	if retry_when_full and stats.logins == 1:
		stats.admitted_at = snappedf(elapsed, 0.1)
		duration = maxf(duration, elapsed + FULL_MIN_PLAY)
	var p := Vector3(character.x, character.y, character.z)
	if phase == "reconnecting":
		stats.spawn_after_reconnect = [p.x, p.y, p.z]
		if expect_wipe != "":
			pass # a new island: qa_wipe checks where it washed up
		elif p.distance_to(_pos_at_disconnect) > 0.05:
			_fail("position not restored: had %s at disconnect, got %s" % [_pos_at_disconnect, p])
		else:
			stats.position_restored = true
	my_pos = p
	have_pos = true
	var reconnect := phase == "reconnecting"
	phase = "playing_2" if reconnect else "playing_1"
	_phase_started = elapsed
	_commands.clear() # a line queued before the disconnect belongs to the old session
	for b in behaviours:
		b.on_login(reconnect, character)


func _on_snapshot(t: int, entries: Array) -> void:
	if t <= last_snapshot_tick:
		return
	last_snapshot_tick = t
	stats.snapshots += 1
	var peers := 0
	var i := 0
	while i + 4 < entries.size():
		var id: int = entries[i]
		var p := Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			_fail("non-finite position for peer %d" % id)
		elif absf(p.x) > WorldGen.half_size() + 0.01 or absf(p.z) > WorldGen.half_size() + 0.01:
			_fail("peer %d outside world: %s" % [id, p])
		elif absf(MoveSolids.off_ground(p)) > 0.01: # the ground, or a built floor (BuildPieces)
			_fail("desync: peer %d at height %.3f but terrain says %.3f" % [id, p.y, Terrain.height(p.x, p.z)])
		if id == my_id:
			if have_pos:
				stats.distance_walked += Vector2(p.x - my_pos.x, p.z - my_pos.z).length()
			my_pos = p
		else:
			peers += 1
		i += 5
	stats.max_peers_seen = maxi(stats.max_peers_seen, peers)
	for b in behaviours:
		b.on_snapshot(t, entries)


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT:
		set_meta("knocked_down_at", elapsed)
	elif expect_wipe != "" and text == WIPE_TEXT and phase == "playing_1":
		_wiped = true
		stats.wipe_line_at = snappedf(elapsed, 0.1)
	elif expect_wipe != "" and text == WipeSchedule.warning(1) and phase == "playing_1":
		stats.warned_at = snappedf(elapsed, 0.1)
		if expect_wipe == "offline":
			disconnect_at = elapsed # logs out now, back after the wipe (WIPE_OFFLINE_BACK)


## The lit fires in an s2c_campfires payload ([id, x, y, z, seconds_left] each).
static func lit_fires_from_wire(entries: PackedFloat32Array) -> Array:
	var out: Array = []
	for i in range(0, entries.size() - 4, 5):
		if entries[i + 4] > 0.0:
			out.append(Vector3(entries[i + 1], entries[i + 2], entries[i + 3]))
	return out


## Metres (flat) from us to the nearest lit fire, INF with none.
func nearest_fire_m() -> float:
	var best := INF
	for f in lit_fires:
		best = minf(best, Vector2(f.x - my_pos.x, f.z - my_pos.z).length())
	return best


func _on_chat(from_name: String, text: String) -> void:
	if from_name != bot_name and text.begins_with("hello from "):
		stats.chats_from_others += 1


func _on_server_disconnected() -> void:
	if expect_wipe == "online" and _wiped and phase == "playing_1":
		# Sent off by the wipe, as everyone online is: log straight back in to the new island.
		_pos_at_disconnect = my_pos
		stats.spawn_before_disconnect = [my_pos.x, my_pos.y, my_pos.z]
		multiplayer.multiplayer_peer = null
		move = Vector2.ZERO
		phase = "offline"
		_phase_started = elapsed
		reconnect_at = elapsed + rng.randf_range(1.0, 3.0)
		return
	if phase != "done":
		_fail("server disconnected us in phase " + phase)
		_finish()


func _process(delta: float) -> void:
	elapsed += delta
	_flush_spaced()
	if phase == "done":
		return
	if elapsed > duration + 60.0:
		_fail("bot timed out in phase " + phase)
		_finish()
		return
	var login_max := WIPE_REJOIN_MAX if expect_wipe != "" and phase == "reconnecting" else 20.0
	if (phase == "connecting" or phase == "reconnecting") and elapsed - _phase_started > login_max:
		_fail("timed out waiting to log in (%s)" % phase)
		_finish()
		return
	match phase:
		"playing_1":
			_play(delta)
			if single_login and elapsed >= duration:
				_stop_and("pausing_2")
			elif elapsed >= disconnect_at:
				_stop_and("pausing_1")
		"pausing_1":
			_send_input()
			if elapsed - _phase_started > 1.5:
				_pos_at_disconnect = my_pos
				stats.spawn_before_disconnect = [my_pos.x, my_pos.y, my_pos.z]
				multiplayer.multiplayer_peer.close()
				multiplayer.multiplayer_peer = null
				phase = "offline"
				_phase_started = elapsed
				reconnect_at = elapsed + (WIPE_OFFLINE_BACK if expect_wipe == "offline" else rng.randf_range(2.0, 5.0))
		"offline":
			if elapsed >= reconnect_at:
				phase = "reconnecting"
				_connect()
				_rejoin_from = elapsed
		"full_wait":
			if elapsed >= reconnect_at:
				phase = "connecting"
				_connect()
		"playing_2":
			_play(delta)
			if elapsed >= duration:
				_stop_and("pausing_2")
		"pausing_2":
			_send_input()
			if elapsed - _phase_started > 1.5:
				stats.final_position = [my_pos.x, my_pos.y, my_pos.z]
				_finish()


func _stop_and(next_phase: String) -> void:
	move = Vector2.ZERO
	phase = next_phase
	_phase_started = elapsed


func _play(delta: float) -> void:
	if elapsed >= next_turn:
		next_turn = elapsed + rng.randf_range(1.0, 4.0)
		var a := rng.randf() * TAU
		move = Vector2(cos(a), sin(a)) * rng.randf_range(0.3, 1.0)
		# Drift back toward spawn so bots stay near each other.
		if Vector2(my_pos.x, my_pos.z).length() > 60.0:
			move = -Vector2(my_pos.x, my_pos.z).normalized()
		yaw = atan2(move.x, move.y)
	for b in behaviours:
		b.on_play(delta)
	_pump_commands()
	_send_input()
	if elapsed >= next_chat:
		next_chat = elapsed + rng.randf_range(8.0, 20.0)
		stats.chats_sent += 1
		net.c2s_chat.rpc_id(1, "hello from %s #%d" % [bot_name, stats.chats_sent])


## Queue a slash command for the server. Behaviours call this instead of c2s_chat so their
## commands are spaced COMMAND_GAP apart and none is dropped by the shared cooldown.
## `on_sent` runs at the moment the line actually goes out (judge positions there).
## Every call sends exactly one line, in the order queued.
func send_command(text: String, on_sent: Callable = Callable()) -> void:
	if _commands.size() >= MAX_QUEUED_COMMANDS:
		_fail("command queue full (%d), dropping %s" % [_commands.size(), text])
		return
	_commands.append([text, on_sent, elapsed])


## Send a protocol v3+ Net/Play request to the server, e.g. send_play("c2s_gather_start",
## [node_id]). Behaviours call this instead of `net.play.<method>.rpc_id(1, ...)` so the fun
## metrics see every press (tests/unit/test_qa_fun_metrics.gd fails a direct call).
## Does nothing while disconnected. Returns false then.
func send_play(method: String, call_args: Array = []) -> bool:
	if net == null or net.play == null or not is_inside_tree() or multiplayer.multiplayer_peer == null:
		return false
	if SPACED_PLAY.has(method) and (elapsed - float(_spaced_last.get(method, -INF)) < SPACED_GAP \
			or _spaced_queue.any(func(q): return q[0] == method)):
		# The server drops a second c2s_craft or c2s_place from one player inside
		# Server.PLAY_REQUEST_GAP without a word, and several behaviours on one bot send them
		# (CI 2026-12-09: "no s2c_craft_result for repair_stone_maul", "craft torch was never
		# answered", both on *_4): hold it until the gap has passed, then send it.
		_spaced_queue.append([method, call_args])
		return true
	return _send_play_now(method, call_args)


func _send_play_now(method: String, call_args: Array) -> bool:
	if SPACED_PLAY.has(method):
		_spaced_last[method] = elapsed
	stats.play_sent += 1
	if method == "c2s_attack" and call_args.size() >= 2:
		_swing_face = float(call_args[1])
		_swing_face_until = elapsed + Weapons.MAX_WINDUP
	elif method == "c2s_dodge":
		_swing_face_until = -INF # a dodge cuts the swing
	play_sent.emit(method, call_args)
	net.play.callv("rpc_id", [1, method] + call_args)
	return true


## Sends the oldest held spaced request whose gap has passed (send_play); drops them all while
## disconnected (the behaviour that sent one hears nothing and times out as it would have).
func _flush_spaced() -> void:
	if _spaced_queue.is_empty():
		return
	if net == null or net.play == null or not is_inside_tree() or multiplayer.multiplayer_peer == null:
		_spaced_queue.clear()
		return
	for i in _spaced_queue.size():
		var q: Array = _spaced_queue[i]
		if elapsed - float(_spaced_last.get(q[0], -INF)) >= SPACED_GAP:
			_spaced_queue.remove_at(i)
			_send_play_now(str(q[0]), q[1])
			return


func _pump_commands() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	var text := _next_command()
	if text != "":
		net.c2s_chat.rpc_id(1, text)


## The command to send this frame ("" when none is due). Runs its on_sent callback, counts it
## and emits command_sent. Split from the RPC so tests/unit/test_qa_fun_metrics.gd can drive it.
func _next_command() -> String:
	if _commands.is_empty() or elapsed - _last_command_at < COMMAND_GAP:
		return ""
	var c: Array = _commands.pop_front()
	_last_command_at = elapsed
	stats.commands_sent += 1
	stats.max_command_wait = maxf(stats.max_command_wait, elapsed - float(c[2]))
	var cb: Callable = c[1]
	if cb.is_valid():
		cb.call()
	command_sent.emit(c[0])
	return c[0]


func _send_input() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	seq += 1
	net.c2s_input.rpc_id(1, seq, move, _swing_face if elapsed < _swing_face_until else yaw)


func _fail(msg: String) -> void:
	failures.append(msg)
	printerr("[bot %s] FAIL: %s" % [bot_name, msg])


func _finish() -> void:
	if phase == "done":
		return
	var final_phase := phase
	phase = "done"
	var behaviour_stats := {}
	for b in behaviours:
		b.on_finish()
		behaviour_stats[b.name] = b.stats
	stats.behaviours = behaviour_stats
	var want_logins := 1 if single_login else 2
	if stats.logins < want_logins:
		_fail("expected %d login(s)%s, got %d (ended in phase %s)" % [want_logins, "" if single_login else " (initial + reconnect)", stats.logins, final_phase])
	if stats.snapshots < 10:
		_fail("received only %d snapshots" % stats.snapshots)
	if stats.distance_walked < 5.0:
		_fail("barely moved: %.2f m" % stats.distance_walked)
	if stats.chats_sent > 0 and expect_peers > 0 and stats.chats_from_others == 0:
		_fail("never received chat from other bots")
	if expect_peers > 0 and stats.max_peers_seen < expect_peers:
		_fail("saw at most %d other players, expected %d" % [stats.max_peers_seen, expect_peers])
	var verdict := {"name": bot_name, "ok": failures.is_empty(), "failures": failures, "stats": stats}
	if result_path != "":
		var f := FileAccess.open(result_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(verdict, "  "))
		f.close()
	print("[bot %s] finished: %s" % [bot_name, "ok" if failures.is_empty() else "FAILED"])
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	get_tree().quit(0 if failures.is_empty() else 1)
