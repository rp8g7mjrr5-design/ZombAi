extends Node
## The one RPC endpoint. It lives at /root/Main/Net on every peer, carries no logic, and
## re-emits each RPC as a signal so the server, client, and bots can handle them.
## Clients call c2s_* on the server (peer 1). The server calls s2c_* on clients.
##
## Net's own RPC list must never change again: Godot numbers RPCs by sorted name, so a new
## one here would shift c2s_login / s2c_login_result and old clients would hang at login
## instead of being told to update (tests/protocol/README.md). Every RPC added from v3 on
## lives on the child node `Net/Play` (net_play.gd), which every role gets from _ready, and
## re-emits its signal here so callers keep using `net.<signal>`.

const PlayScript := preload("res://shared/net_play.gd")

signal login_requested(peer_id: int, protocol: int, username: String, password: String)
signal input_received(peer_id: int, seq: int, move: Vector2, yaw: float)
signal chat_requested(peer_id: int, text: String)

signal login_result(ok: bool, message: String, my_id: int, character: Dictionary)
signal player_joined(id: int, name: String, appearance_seed: int)
signal player_left(id: int)
signal snapshot(tick: int, entries: Array)
signal chat_message(from_name: String, text: String)
signal system_message(text: String)
signal world_time(world_seconds: float)
## Emitted just before `snapshot`, with the last input seq the server applied for this
## client (-1 before the first). Also kept in last_ack_seq. Protocol v3.
signal snapshot_ack(ack_seq: int)

# --- protocol v3, carried by Net/Play (see net_play.gd) ---
signal gather_start_requested(peer_id: int, node_id: int)
signal gather_cancel_requested(peer_id: int)
signal craft_requested(peer_id: int, recipe_id: String)
## Someone in view (peer_id, maybe you) started a timed gather on node_id, `seconds` long.
signal gather_begun(peer_id: int, node_id: int, seconds: float)
## That gather ended: reason "done", or why it stopped ("moved", "far", "stopped",
## "disconnected", "depleted", "full", ...). Also sent to you alone when a start is refused.
signal gather_ended(peer_id: int, node_id: int, reason: String)
## Your gather paid out: what you got, for the haul toast.
signal gather_result(item_id: String, count: int)
## Your whole pack, item id -> count, after login and after every change.
signal inventory_changed(items: Dictionary)
## At login: every resource node that is empty right now.
signal nodes_depleted(depleted_ids: Array)
## A node emptied (true) or came back (false).
signal node_state(node_id: int, depleted: bool)
signal craft_result(recipe_id: String, ok: bool, text: String)

# --- protocol v5, carried by Net/Play: who is online, and getting home ---
## Who is online, for the players panel: [{id, name}, ...] sorted by name. Sent at login and
## when anyone joins or leaves. (Servers before 2026-11-26 also sent a total skill `level`.)
signal roster_changed(entries: Array)
## A player asked to go back to Spawn Meadow (the Esc menu's "Return to Spawn Meadow").
signal unstuck_requested(peer_id: int)
## The answer: ok (you are at spawn now) or why not, and the seconds until you can ask again.
signal unstuck_result(ok: bool, text: String, wait_seconds: float)

# --- protocol v6, carried by Net/Play: the wildlife outside the meadow ---
## The grazers within GameConfig.VIEW_RANGE of you, about 5 times a second: a PackedFloat32Array
## of [id, x, z, yaw, state_index] per creature (Wildlife.to_wire; y from Terrain.height, state
## names in Wildlife.STATES). An empty one means the last one just left your view.
signal wildlife_changed(entries: PackedFloat32Array)

# --- protocol v7, carried by Net/Play: health, stamina and the first swing ---
## A player swings: kind "light" or "heavy", facing yaw.
signal attack_requested(peer_id: int, kind: String, yaw: float)
## Your health and stamina, whole points: at login and on every change.
signal vitals_changed(hp: int, max_hp: int, stamina: int, max_stamina: int)
## Someone in view (maybe you) started a swing of `seconds` with `weapon`.
signal swing_begun(peer_id: int, weapon: String, kind: String, seconds: float)
## That swing's blow landed on these grazer ids (empty: a whiff, sent only to the swinger).
signal swing_landed(peer_id: int, kind: String, creature_ids: Array)
## Your swing was refused: "busy", "winded", "tired", "dead" or "unknown".
signal attack_refused(kind: String, reason: String)

# --- protocol v8, carried by Net/Play: character customization ---
## A player saved a new look (Appearance) from the character-creation window.
signal look_requested(peer_id: int, look: Dictionary)
## peer_id's look ({} = never chosen: draw them from their appearance seed).
signal look_changed(peer_id: int, look: Dictionary)

# --- protocol v9, carried by Net/Play: the world config, placed campfires ---
## The world the server runs: {seed, size_m, gen_version} (WorldGen.config). Once, after login.
signal world_config(config: Dictionary)
## A player wants to set `item` (today "campfire") down in front of them.
signal place_requested(peer_id: int, item: String)
## The answer to that: ok, or why not (a Campfires.REFUSALS key) and the line to show.
signal place_result(item: String, ok: bool, reason: String, text: String)
## Every campfire burning: [id, x, y, z, seconds_left] per fire (Campfires.to_wire).
signal campfires_changed(entries: PackedFloat32Array)

# --- protocol v10, carried by Net/Play: the Gloam walkers ---
## The walkers within GameConfig.VIEW_RANGE of you, about 5 times a second: a
## PackedFloat32Array of [id, x, z, yaw, state_index, windup_left] per walker (Gloam.to_wire;
## y from Terrain.height, state names in Gloam.STATES). windup_left is the seconds until a
## raised grab closes ("grab" state), else 0. An empty one means the last one left your view.
signal gloam_changed(entries: PackedFloat32Array)
## peer_id's blow landed on these walker ids; `downed` are the ones it put down for good.
signal gloam_struck(peer_id: int, kind: String, walker_ids: Array, downed: Array)
# --- protocol v12, carried by Net/Play: survival needs ---
## Your needs as whole numbers 0..100 (Needs.to_wire): {"hunger": 72, "thirst": 55} (thirst from v14); warmth
## and rest join the same Dictionary later. At login and whenever a whole point changes.
signal needs_changed(needs: Dictionary)
# --- protocol v13, carried by Net/Play: the grid pack ---
## peer_id moves one stack of their pack to (x, y), standing or turned (PackGrid.move).
signal pack_move_requested(peer_id: int, item: String, index: int, x: int, y: int, turned: bool)
## peer_id drops one stack of their pack (it is gone).
signal pack_drop_requested(peer_id: int, item: String, index: int)
## Your pack's layout (PackGrid places), sent with every s2c_inventory and after a move.
signal pack_layout_changed(places: Array)
# --- protocol v15, carried by Net/Play: workbenches players set down ---
## Every workbench a player set down: [id, x, y, z, rot] per bench (Benches.to_wire).
signal benches_changed(entries: PackedFloat32Array)
# --- protocol v16, carried by Net/Play: the dodge ---
## peer_id asks to dodge heading yaw (Dodge).
signal dodge_requested(peer_id: int, yaw: float)
## peer_id dodged heading yaw for seconds, or (to the dodger alone) was refused: seconds 0, reason.
signal dodged(peer_id: int, yaw: float, seconds: float, reason: String)
# --- protocol v17, carried by Net/Play: the sack you drop when knocked down ---
## Your own sack (Sacks.to_wire): [x, y, z, things in it], empty for none.
signal sack_changed(entries: PackedFloat32Array)
# --- protocol v18, carried by Net/Play: the block ---
## peer_id raises (true) or lowers (false) their guard (Guard).
signal block_requested(peer_id: int, raised: bool)
## peer_id's guard is up or down; blocked > 0 when a blow just landed on it; a refused raise
## (to the raiser alone) carries a reason.
signal block_changed(peer_id: int, raised: bool, blocked: float, reason: String)
# --- protocol v19, carried by Net/Play: the hand bar (HandBar) ---
## peer_id pressed 1 to 4: take slot `slot` in hand (the held one again puts it away).
signal hand_requested(peer_id: int, slot: int)
## peer_id puts `item` on slot `slot` of their hand bar ("" clears it).
signal hand_set_requested(peer_id: int, slot: int, item: String)
## Your hand bar: four item ids ("" for empty) and the slot in hand (-1 for bare hands).
signal hands_changed(slots: PackedStringArray, held: int)

# --- protocol v20, carried by Net/Play: wear and repair (Wear) ---
## How worn your tools and weapons are ({item: fraction left}) and the item that just broke ("").
signal wear_changed(left: Dictionary, broke: String)
# --- protocol v22, carried by Net/Play: dropping puts the stack on the ground ---
## Every stack lying on the ground: [id, x, y, z, item index, count] per drop (GroundDrops.to_wire).
signal drops_changed(entries: PackedFloat32Array)
# --- protocol v23, carried by Net/Play: others see what you hold ---
## peer_id holds `item` at rest ("" for bare hands); `how` is "broke" when one of theirs just broke.
signal held_changed(peer_id: int, item: String, how: String)

# --- protocol v24, carried by Net/Play: base building (BuildPieces, Building 3) ---
signal build_requested(peer_id: int, kind: String, x: float, z: float, yaw: float)
signal pieces_changed(entries: PackedFloat32Array)

# --- protocol v25, carried by Net/Play: the chest (BuildPieces, Building 4b) ---
signal chest_requested(peer_id: int, op: String, item: String, n: int)
signal chest_changed(chest_id: int, items: Dictionary)

# --- protocol v28, carried by Net/Play: the crouch (Crouch) ---
## peer_id holds C (true) or lets it go (false).
signal crouch_requested(peer_id: int, down: bool)
## peer_id crouched (true) or stood up (false): to them and to everyone in view.
signal crouch_changed(peer_id: int, down: bool)

# --- protocol v29, carried by Net/Play: the aimed swing (only the brain, Gloam.zone_of) ---
## peer_id swings `kind` facing `yaw`, the camera at `pitch` over the `side` shoulder.
signal attack_aimed_requested(peer_id: int, kind: String, yaw: float, pitch: float, side: float)

var last_ack_seq := -1
var play: Node


func _ready() -> void:
	play = PlayScript.new()
	play.name = "Play"
	add_child(play)


# --- client to server ---

@rpc("any_peer", "call_remote", "reliable")
func c2s_login(protocol: int, username: String, password: String) -> void:
	login_requested.emit(multiplayer.get_remote_sender_id(), protocol, username, password)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func c2s_input(seq: int, move: Vector2, yaw: float) -> void:
	input_received.emit(multiplayer.get_remote_sender_id(), seq, move, yaw)


@rpc("any_peer", "call_remote", "reliable")
func c2s_chat(text: String) -> void:
	chat_requested.emit(multiplayer.get_remote_sender_id(), text)


# --- server to client ---

@rpc("authority", "call_remote", "reliable")
func s2c_login_result(ok: bool, message: String, my_id: int, character: Dictionary) -> void:
	login_result.emit(ok, message, my_id, character)


@rpc("authority", "call_remote", "reliable")
func s2c_player_joined(id: int, player_name: String, appearance_seed: int) -> void:
	player_joined.emit(id, player_name, appearance_seed)


@rpc("authority", "call_remote", "reliable")
func s2c_player_left(id: int) -> void:
	player_left.emit(id)


## entries: flat array [id, x, y, z, yaw, id, x, y, z, yaw, ...]
## ack_seq: the last c2s_input seq the server applied for the receiving player (v3), so the
## client can replay its newer inputs on top of the server's position.
@rpc("authority", "call_remote", "unreliable_ordered")
func s2c_snapshot(tick: int, entries: Array, ack_seq: int) -> void:
	last_ack_seq = ack_seq
	snapshot_ack.emit(ack_seq)
	snapshot.emit(tick, entries)


@rpc("authority", "call_remote", "reliable")
func s2c_chat(from_name: String, text: String) -> void:
	chat_message.emit(from_name, text)


@rpc("authority", "call_remote", "reliable")
func s2c_system(text: String) -> void:
	system_message.emit(text)


## The shared clock, in world seconds (see WorldClock). Sent right after a successful login
## and every GameConfig.WORLD_TIME_SYNC_SECONDS. Clients extrapolate between syncs.
@rpc("authority", "call_remote", "reliable")
func s2c_world_time(world_seconds: float) -> void:
	world_time.emit(world_seconds)
