extends Node
## Net/Play: the RPCs added in protocol v3 (gathering, the pack, crafting), v4 (skills, retired), v5
## (roster, Return to Spawn Meadow), v6 (wildlife), v7 (health, stamina, the first swing), v8
## (character customization), v9 (the world config, placed campfires) and v10 (the Gloam
## walkers). A child of Net so
## Net's own RPC numbering, and with it every old client's login, never changes (see net.gd
## and tests/protocol/README.md). No logic: each RPC re-emits the matching signal on Net.
## Clients call these as `net.play.c2s_*.rpc_id(1, ...)`; the server's _send finds them here.


func _net() -> Node:
	return get_parent()


## Who sent the RPC being handled (0 outside a scene tree, e.g. in unit tests).
func _sender() -> int:
	return multiplayer.get_remote_sender_id() if multiplayer != null else 0


# --- client to server ---

## Start a timed gather on node_id (press E at a tree, rock or seep).
@rpc("any_peer", "call_remote", "reliable")
func c2s_gather_start(node_id: int) -> void:
	_net().gather_start_requested.emit(_sender(), node_id)


## Stop the running gather (let go of E, or the client's Esc).
@rpc("any_peer", "call_remote", "reliable")
func c2s_gather_cancel() -> void:
	_net().gather_cancel_requested.emit(_sender())


## Craft one recipe by its exact id (the crafting window).
@rpc("any_peer", "call_remote", "reliable")
func c2s_craft(recipe_id: String) -> void:
	_net().craft_requested.emit(_sender(), recipe_id)


## Go back to Spawn Meadow (v5): the Esc menu's "Return to Spawn Meadow" button. The server
## answers with s2c_unstuck_result.
@rpc("any_peer", "call_remote", "reliable")
func c2s_unstuck() -> void:
	_net().unstuck_requested.emit(_sender())


# --- server to client ---

@rpc("authority", "call_remote", "reliable")
func s2c_gather_begin(peer_id: int, node_id: int, seconds: float) -> void:
	_net().gather_begun.emit(peer_id, node_id, seconds)


@rpc("authority", "call_remote", "reliable")
func s2c_gather_end(peer_id: int, node_id: int, reason: String) -> void:
	_net().gather_ended.emit(peer_id, node_id, reason)


@rpc("authority", "call_remote", "reliable")
func s2c_gather_result(item_id: String, count: int) -> void:
	_net().gather_result.emit(item_id, count)


@rpc("authority", "call_remote", "reliable")
func s2c_inventory(items: Dictionary) -> void:
	_net().inventory_changed.emit(items)


@rpc("authority", "call_remote", "reliable")
func s2c_nodes(depleted_ids: Array) -> void:
	_net().nodes_depleted.emit(depleted_ids)


@rpc("authority", "call_remote", "reliable")
func s2c_node_state(node_id: int, depleted: bool) -> void:
	_net().node_state.emit(node_id, depleted)


@rpc("authority", "call_remote", "reliable")
func s2c_craft_result(recipe_id: String, ok: bool, text: String) -> void:
	_net().craft_result.emit(recipe_id, ok, text)


# --- protocol v4: skills and XP, retired ---
# The leveling system is gone (owner direction, 2026-11-26), but RPCs are append-only: these
# four keep their place so every RPC after them keeps its number and old clients still log
# in (tests/protocol/README.md). The server never sends them and they do nothing.

@rpc("authority", "call_remote", "reliable")
func s2c_skills(_skills: Dictionary) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func s2c_xp(_skill: String, _gained: int, _total_xp: int) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func s2c_level_up(_skill: String, _level: int, _unlocks: Array) -> void:
	pass


@rpc("authority", "call_remote", "reliable")
func s2c_level_up_seen(_peer_id: int, _skill: String, _level: int) -> void:
	pass


# --- protocol v5: who is online, and getting home ---

## Everyone online, [{id, name}, ...] sorted by name. At login and on every join and leave. Replaces /who.
@rpc("authority", "call_remote", "reliable")
func s2c_roster(entries: Array) -> void:
	_net().roster_changed.emit(entries)


## The answer to c2s_unstuck: ok (you stand in Spawn Meadow now; your next snapshot has the
## new spot, so snap the camera rather than slide), or why not. wait_seconds: until the
## button works again (0 when it is ready).
@rpc("authority", "call_remote", "reliable")
func s2c_unstuck_result(ok: bool, text: String, wait_seconds: float) -> void:
	_net().unstuck_result.emit(ok, text, wait_seconds)


# --- protocol v6: the wildlife outside the meadow ---

## The grazers within GameConfig.VIEW_RANGE of you, sent about 5 times a second (every
## Server.WILDLIFE_SEND_TICKS ticks; interpolate between them). A PackedFloat32Array, 5 values
## per creature (Wildlife.WIRE_STRIDE): [id, x, z, yaw, state_index] (Wildlife.to_wire; int()
## the id and state; y from Terrain.height, yaw 0 looks along +z, state names in
## Wildlife.STATES). A state flipping to "flee" is the bolt: play the
## snort and the dust kick then. Sent only while any are in view, plus one empty Array when the
## last one leaves it (drop them all); one missing from a non-empty list has left your view. Unreliable: a lost one is replaced 0.2 s later.
@rpc("authority", "call_remote", "unreliable_ordered")
func s2c_wildlife(entries: PackedFloat32Array) -> void:
	_net().wildlife_changed.emit(entries)


# --- protocol v7: health, stamina and the first swing (Milestone 2, "First blood") ---

## Swing (left click: kind "light", hold or right click: "heavy") facing `yaw` (the camera
## heading, like c2s_input's). The server answers s2c_swing to everyone in view, then
## s2c_swing_hits when the blow lands, or s2c_attack_refused to you alone.
@rpc("any_peer", "call_remote", "reliable")
func c2s_attack(kind: String, yaw: float) -> void:
	_net().attack_requested.emit(_sender(), kind, yaw)


## Your health and stamina bar, whole points: once right after login and whenever a whole
## point changes (a hit, a swing's stamina, regen). Nothing is sent while it stays put.
@rpc("authority", "call_remote", "reliable")
func s2c_vitals(hp: int, max_hp: int, stamina: int, max_stamina: int) -> void:
	_net().vitals_changed.emit(hp, max_hp, stamina, max_stamina)


## Someone in view (maybe you) swings `weapon` (Weapons id, "fists" bare-handed) with a
## `kind` attack that takes `seconds` in all; the blow lands Weapons.hit_at(weapon, kind)
## seconds in. Play the windup and the whoosh at once.
@rpc("authority", "call_remote", "reliable")
func s2c_swing(peer_id: int, weapon: String, kind: String, seconds: float) -> void:
	_net().swing_begun.emit(peer_id, weapon, kind, seconds)


## The blow of peer_id's swing landed: the grazer ids it struck, nearest first (each one
## bolts). You always get your own, even an empty one (a whiff); others get it only on a hit.
@rpc("authority", "call_remote", "reliable")
func s2c_swing_hits(peer_id: int, kind: String, creature_ids: Array) -> void:
	_net().swing_landed.emit(peer_id, kind, creature_ids)


## Your swing didn't start: reason "busy" (still in the last swing: drop it quietly),
## "gathering" (send c2s_gather_cancel before c2s_attack to swing out of a gather),
## "winded" or "tired" (show Weapons.refusal_text and flash the stamina bar), "dead",
## "unknown" (a bad kind).
@rpc("authority", "call_remote", "reliable")
func s2c_attack_refused(kind: String, reason: String) -> void:
	_net().attack_refused.emit(kind, reason)


# --- protocol v8: character customization ---

## Save my look (the character-creation window's "Set out" or "Save"): a complete Appearance
## look, every key a whole number in range. The server checks it (Appearance.check), stores
## it and answers with s2c_look to everyone, you included; a bad look is refused quietly
## with s2c_system(Appearance.REFUSED).
@rpc("any_peer", "call_remote", "reliable")
func c2s_set_look(look: Dictionary) -> void:
	_net().look_requested.emit(_sender(), look)


## peer_id's look (Appearance; {} = never chosen: draw them from their appearance seed).
## Sent right after s2c_player_joined for everyone already online and for the newcomer, and
## to everyone when someone saves a new look. Your own look comes in s2c_login_result's
## character ("look") and again here whenever you change it.
@rpc("authority", "call_remote", "reliable")
func s2c_look(peer_id: int, look: Dictionary) -> void:
	_net().look_changed.emit(peer_id, look)


# --- protocol v9: which world this is, and campfires you set down ---

## The world this server runs (WorldGen.config(): {seed, size_m, gen_version}). Sent once,
## right after s2c_login_result and before anything else about the world. Call
## WorldGen.apply(config) and build terrain, nodes and spawn from it; gen_version 0 is
## Ashgrove, today's valley, exactly as before.
@rpc("authority", "call_remote", "reliable")
func s2c_world(config: Dictionary) -> void:
	_net().world_config.emit(config)


## Use `item` from your pack: "campfire" is set down in front of you, "bandage" is put on
## (Server.use_bandage, servers from 2026-11-26), "eat" eats your best food (or name a food:
## "cooked_meat", "berries", "raw_meat"), and "cook" cooks all your raw meat at a lit campfire
## (servers from protocol v12). "drink" drinks at fresh water (filling empty waterskins) or
## from a full waterskin (protocol v14). "search" searches the loot spot you stand at (it
## answers when the search ends). For a campfire the server places it
## Campfires.PLACE_DISTANCE ahead of where it has you standing, facing your last yaw, and on
## success everyone also gets s2c_campfires. Either way it answers with s2c_place_result.
@rpc("any_peer", "call_remote", "reliable")
func c2s_place(item: String) -> void:
	_net().place_requested.emit(_sender(), item)


## The answer to c2s_place: ok, or why not. reason is "" on success, else a Campfires.REFUSALS
## key ("no_item", "water", "edge", "crowded", "node", "bench", "too_many", "world_full",
## "down", "unknown") or, for a bandage, a Vitals.BANDAGE_TEXTS key ("no_item", "full",
## "busy", "dead"); text is the line to show as a notice either way.
@rpc("authority", "call_remote", "reliable")
func s2c_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	_net().place_result.emit(item, ok, reason, text)


## Every campfire burning in the world, as a PackedFloat32Array of 5 values per fire
## (Campfires.to_wire): [id, x, y, z, seconds_left] (int() the id). Sent at login when
## any burn, and to everyone whenever one is lit or burns down. A fire missing from the list
## has gone out: leave ash, then nothing. An empty list means none burn.
@rpc("authority", "call_remote", "reliable")
func s2c_campfires(entries: PackedFloat32Array) -> void:
	_net().campfires_changed.emit(entries)


# --- protocol v10: the Gloam walkers (Basics 2, zombie survival) ---

## The walkers within GameConfig.VIEW_RANGE of you, about 5 times a second, as 7 values per
## walker (Gloam.to_wire_near): [id, x, z, yaw, state_index, windup_left, kind_index] (int()
## the id, the state and the kind; names in Gloam.STATES and Gloam.KIND_ORDER, the kind since
## v21: "walker" or "sprinter"; y from Terrain.height). State "grab" is the arms-up
## telegraph and windup_left the seconds until it closes on whoever is still in reach: show
## it, it is the player's cue to step back or land a heavy blow. Unreliable like
## s2c_wildlife; an empty list means the last walker just left your view (sent a few times).
@rpc("authority", "call_remote", "unreliable_ordered")
func s2c_gloam(entries: PackedFloat32Array) -> void:
	_net().gloam_changed.emit(entries)


## peer_id's `kind` blow landed on these walkers (ids from s2c_gloam), nearest first; `downed`
## lists the ones that blow put down (they drop out of the next s2c_gloam). Sent to everyone
## in view, the swinger included, right after s2c_swing_hits, only when a walker was struck.
@rpc("authority", "call_remote", "reliable")
func s2c_gloam_hits(peer_id: int, kind: String, walker_ids: Array, downed: Array) -> void:
	_net().gloam_struck.emit(peer_id, kind, walker_ids, downed)


# --- protocol v12: survival needs (the owner's survival plan, 2026-11-27) ---

## Your needs, whole numbers 0 (empty) to 100 (full), from Needs.to_wire:
## {"hunger": 72, "thirst": 55} ("thirst" from protocol v14).
## Sent once after login and whenever a whole point changes. Keys you don't know yet are
## future needs: ignore them. Show a need only when it is low (Needs.LOW_AT) or worse.
@rpc("authority", "call_remote", "reliable")
func s2c_needs(needs: Dictionary) -> void:
	_net().needs_changed.emit(needs)


# --- protocol v13: the grid pack (owner direction, 2026-11-27) ---

## Move one stack of your pack: `item`'s stack number `index` to cell (x, y), standing or
## turned. The server checks it (PackGrid.move) and answers with s2c_pack either way.
@rpc("any_peer", "call_remote", "reliable")
func c2s_pack_move(item: String, index: int, x: int, y: int, turned: bool) -> void:
	_net().pack_move_requested.emit(_sender(), item, index, x, y, turned)


## Drop one stack of your pack: it is gone. s2c_inventory and s2c_pack follow.
@rpc("any_peer", "call_remote", "reliable")
func c2s_pack_drop(item: String, index: int) -> void:
	_net().pack_drop_requested.emit(_sender(), item, index)


## Your pack's layout, [[item, index, x, y, turned], ...] (PackGrid places): sent just
## before every s2c_inventory, and after a move. Lay it out with PackGrid.layout.
@rpc("authority", "call_remote", "reliable")
func s2c_pack(places: Array) -> void:
	_net().pack_layout_changed.emit(places)


# --- protocol v15: workbenches players build and set down (Benches) ---

## Every workbench a player set down, as a PackedFloat32Array of 5 values per bench
## (Benches.to_wire): [id, x, y, z, rot] (int() the id; rot is the yaw Workbench.parts takes).
## Sent at login when any stand, and to everyone whenever one is set down, moved or comes back
## with its owner. A bench missing from the list is gone. c2s_place("workbench") sets yours down.
@rpc("authority", "call_remote", "reliable")
func s2c_benches(entries: PackedFloat32Array) -> void:
	_net().benches_changed.emit(entries)


# --- protocol v16: the dodge (Dodge) ---

## Dodge heading `yaw` (world: along (sin yaw, cos yaw), as c2s_input's facing): a short dash
## (Dodge.KINDS by the dodger's load, Burden: a roll, a dash or a hop) that costs stamina and cancels your swing and any
## gather. The client sends the way you hold the move keys, or straight back with none
## (Dodge.heading). The server answers with s2c_dodge.
@rpc("any_peer", "call_remote", "reliable")
func c2s_dodge(yaw: float) -> void:
	_net().dodge_requested.emit(_sender(), yaw)


## Player `peer_id` dodges heading `yaw` for `seconds` (the dash; each load's dodge has its own
## length, so Dodge.kind_of_seconds tells a watcher which body to play): to the dodger and to
## everyone in view. A refused dodge goes to the dodger alone with seconds 0 and a reason
## (Dodge.REASONS: "busy", "winded", "tired", ...); `reason` is "" when it went.
@rpc("authority", "call_remote", "reliable")
func s2c_dodge(peer_id: int, yaw: float, seconds: float, reason: String) -> void:
	_net().dodged.emit(peer_id, yaw, seconds, reason)


# --- protocol v17: the sack you drop when knocked down (Sacks) ---

## Your own sack, to you alone: [x, y, z, things in it] (Sacks.to_wire), or empty when you have
## none (you took it all back). Sent at login while one lies out, on a knock-down and after you
## open it. You open it with c2s_place("search") standing at it, like a ruin crate.
@rpc("authority", "call_remote", "reliable")
func s2c_sack(entries: PackedFloat32Array) -> void:
	_net().sack_changed.emit(entries)


# --- protocol v18: the block (Guard) ---

## Raise (true) or lower (false) your guard: sent when right click goes down and up. The
## server answers with s2c_block; while you hold the button and the guard is still down
## (refused "busy" mid-swing), the client asks again every GuardInput.RETRY seconds.
@rpc("any_peer", "call_remote", "reliable")
func c2s_block(raised: bool) -> void:
	_net().block_requested.emit(_sender(), raised)


## Player `peer_id`'s guard went up or down (to them and to everyone in view), or a blow
## landed on it: `blocked` is the damage it took off (> 0 only for a blow; raised stays true).
## A refused raise goes to the raiser alone with raised false, blocked 0 and a reason
## (Guard.REASONS); `reason` is "" otherwise, or "parry" (raised true, `blocked` the whole
## blow) when the guard went up in the last instant and the blow staggered its maker.
@rpc("authority", "call_remote", "reliable")
func s2c_block(peer_id: int, raised: bool, blocked: float, reason: String) -> void:
	_net().block_changed.emit(peer_id, raised, blocked, reason)


# --- protocol v19: the hand bar (HandBar, Combat 3) ---

## Keys 1 to 4: take slot `slot` (0 to 3) of your hand bar in hand; the slot already in hand
## puts it away, -1 puts away whatever you hold. Answered with s2c_hands.
@rpc("any_peer", "call_remote", "reliable")
func c2s_hand(slot: int) -> void:
	_net().hand_requested.emit(_sender(), slot)


## Put `item` (a weapon or tool in your pack) on slot `slot` of your hand bar, "" to clear it;
## if it is on another slot already the two swap. Answered with s2c_hands either way.
@rpc("any_peer", "call_remote", "reliable")
func c2s_hand_set(slot: int, item: String) -> void:
	_net().hand_set_requested.emit(_sender(), slot, item)


## Your hand bar (HandBar.to_wire): the four slots' item ids ("" for empty) and the slot in hand
## (-1 for bare hands). Sent at login, after every c2s_hand or c2s_hand_set, and when a new
## weapon or tool you gained went on the bar by itself.
@rpc("authority", "call_remote", "reliable")
func s2c_hands(slots: PackedStringArray, held: int) -> void:
	_net().hands_changed.emit(slots, held)


# --- protocol v20: wear and repair (Wear, Combat 4) ---

## How worn your tools and weapons are (Wear.to_wire): {item: fraction of life left} for every
## worn one you carry (a missing item is new), and `broke`, the item that just broke ("" for
## none). Sent at login, when one wears a tenth more, cracks, breaks or is repaired. A repair is
## asked for with c2s_craft("repair_<item>") and answered with s2c_craft_result as ever.
@rpc("authority", "call_remote", "reliable")
func s2c_wear(left: Dictionary, broke: String) -> void:
	_net().wear_changed.emit(left, broke)


# --- protocol v22: dropping puts the stack on the ground (GroundDrops) ---

## Every stack lying on the ground (GroundDrops.to_wire): [id, x, y, z, item index, count] per
## drop, item index into Inventory.ITEM_ORDER. Sent at login when any lie out and to everyone
## whenever one is dropped, picked up or runs out. A drop missing from the list is gone. Anyone
## standing at one picks it up with c2s_place("pickup").
@rpc("authority", "call_remote", "reliable")
func s2c_drops(entries: PackedFloat32Array) -> void:
	_net().drops_changed.emit(entries)


# --- protocol v23: others see what you hold, and hear it break ---

## Player `peer_id` holds `item` at rest (HandBar.held_item; "" for bare hands), to everyone else
## online. Sent when it changes (keys 1 to 4, a new tool going on the bar, the item used up or
## dropped) and, for everyone already in the world, at login. `how` is "broke" when it changed
## because a tool or weapon of theirs just broke (Wear): everyone near hears the snap.
@rpc("authority", "call_remote", "reliable")
func s2c_held(peer_id: int, item: String, how: String) -> void:
	_net().held_changed.emit(peer_id, item, how)


# --- protocol v24: base building, the hammer and build mode (BuildPieces, Building 3) ---

## Build `kind` (BuildPieces.KINDS: "foundation", "wall", "doorway", "floor", "roof") where you
## aim: the flat point (x, z) your build mode's ghost stands on, while facing `yaw`. The server
## snaps it to your grid (your first foundation sets it), checks it against the rules, takes
## the cost from your pack and answers with s2c_place_result("build", ...).
@rpc("any_peer", "call_remote", "reliable")
func c2s_build(kind: String, x: float, z: float, yaw: float) -> void:
	_net().build_requested.emit(_sender(), kind, x, z, yaw)


## Every built piece (BuildPieces.to_wire): [id, kind index, x, y, z, turn, legs, mine, hp, tier]
## per piece (protocol v26: hp, the share of whole, joined; v27: tier, 1 built up in stone), kind index into BuildPieces.KINDS. Sent
## at login when any stand, and to everyone whenever one goes up, takes a blow or is mended. A
## piece missing from the list is gone.
@rpc("authority", "call_remote", "reliable")
func s2c_pieces(entries: PackedFloat32Array) -> void:
	_net().pieces_changed.emit(entries)


# --- protocol v25: the chest (BuildPieces, Building 4b) ---

## Your chest: `op` "open" (the one of yours nearest you, in reach), "put" or "take" (`n` of
## `item` between your pack and the chest you have open) or "close". The server answers with
## s2c_chest, or s2c_place_result("chest", false, ...) when it can't.
@rpc("any_peer", "call_remote", "reliable")
func c2s_chest(op: String, item: String, n: int) -> void:
	_net().chest_requested.emit(_sender(), op, item, n)


## What the chest you have open holds (item id -> count), after you opened it or moved
## something; `chest_id` -1 when it is shut.
@rpc("authority", "call_remote", "reliable")
func s2c_chest(chest_id: int, items: Dictionary) -> void:
	_net().chest_changed.emit(chest_id, items)


# --- protocol v28: the crouch (Crouch) ---

## Hold C (true) or let it go (false). The server answers with s2c_crouch; while you hold it and
## you are standing (a knock-down stood you up), the client asks again every GuardInput.RETRY.
@rpc("any_peer", "call_remote", "reliable")
func c2s_crouch(down: bool) -> void:
	_net().crouch_requested.emit(_sender(), down)


## Player `peer_id` crouched (true) or stood up (false): to them and to everyone in view, and at
## login for everyone already crouched. A refused crouch goes to the croucher alone as false.
@rpc("authority", "call_remote", "reliable")
func s2c_crouch(peer_id: int, down: bool) -> void:
	_net().crouch_changed.emit(peer_id, down)


# --- protocol v29: the aimed swing (only the brain) ---

## A swing like c2s_attack, with where the reticle points: the camera's `pitch` (+ looks up)
## and the shoulder it sits over (`side`, +1 right, -1 left). Where the blow lands on a Zombai
## (Gloam.zone_of) comes from it: only a blow to the head puts one down. The answers are
## c2s_attack's.
@rpc("any_peer", "call_remote", "reliable")
func c2s_attack_aimed(kind: String, yaw: float, pitch: float, side: float) -> void:
	_net().attack_aimed_requested.emit(_sender(), kind, yaw, pitch, side)
