extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (qa): the restart check (CLAUDE.md hard rules 1 and 6), run only by the bots
## run_bot_test.run_restart sends into a restarted server: the same store, a fresh process.
## Inert without --restart-expect.
##
## --restart-expect=<file> is store_snapshot.gd's file from before the restart. The bot stands
## still until it has checked the restarted server gave back everything it saved:
##   1. it logs in where it was saved (within POS_EPS);
##   2. its first s2c_inventory is exactly its saved pack;
##   3. its first s2c_pieces holds every saved built piece of the world (kind, place and stone
##      tier), marked its own exactly when its row is;
##   4. its first s2c_benches holds every saved workbench;
##   5. if it owns a chest, it walks to it, opens it (c2s_chest "open") and the chest holds
##      exactly what its row holds; a chest it can't reach in CHEST_WALK seconds (a wall in the
##      straight way) or that refuses it as out of reach is counted, not failed.
## Then it walks about like any bot (bot.gd), so the restarted world is played, not just loaded.

const POS_EPS := 0.05 ## metres a saved place may differ from where the bot logs in
const CHEST_NEAR := 1.2 ## metres (flat) from its chest's row the bot stops and opens it
const CHEST_WALK := 25.0 ## seconds the walk to the chest may take (the bench bot ends the main run near spawn, about 60 m off)
const HOLD_MAX := 6.0 ## seconds after login the bot waits for its lists before it walks anyway

var active := false
var expect := {} ## store_snapshot.take()'s dictionary
var me := {} ## this bot's {pos, pack} in it, {} if it had no saved character
var _logged_in := false
var _pieces_seen := false
var _benches_seen := false
var _pack_seen := false
var _chest_row := {}
var _login_at := 0.0
var _walk_from := -1.0 ## when the walk to the chest began
var _chest_state := "" ## "", "walking", "asked", "checked", "out_of_reach", "walk_cut"


func setup(net: Node) -> void:
	var path := str(bot.args.get("restart-expect", ""))
	if path == "":
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		fail("could not read the snapshot %s" % path)
		return
	active = true
	expect = data
	me = expect.get("characters", {}).get(bot.bot_name, {})
	_chest_row = own_chest(expect.get("structures", []), bot.bot_name)
	net.inventory_changed.connect(_on_inventory)
	net.pieces_changed.connect(_on_pieces)
	net.benches_changed.connect(_on_benches)
	net.chest_changed.connect(_on_chest)
	net.place_result.connect(_on_place_result)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if not active or _logged_in:
		return
	_logged_in = true
	_login_at = bot.elapsed
	if me.is_empty():
		fail("%s had no saved character before the restart" % bot.bot_name)
		return
	var why := pos_problem(me.pos, Vector3(character.x, character.y, character.z))
	stat("pos_ok", why == "")
	if why != "":
		fail(why)


func on_play(_delta: float) -> void:
	if not active:
		return
	if not _lists_in() and bot.elapsed - _login_at < HOLD_MAX:
		bot.move = Vector2.ZERO # standing where it came back until every list is checked
		return
	if _chest_row.is_empty() or _chest_state in ["checked", "out_of_reach", "walk_cut"]:
		return # bot.gd walks it about
	if _chest_state == "asked":
		bot.move = Vector2.ZERO
		return
	if _chest_state == "":
		_chest_state = "walking"
		_walk_from = bot.elapsed
	var to := Vector2(float(_chest_row.pos[0]) - bot.my_pos.x, float(_chest_row.pos[2]) - bot.my_pos.z)
	if to.length() <= CHEST_NEAR:
		bot.move = Vector2.ZERO
		bot.yaw = atan2(to.x, to.y)
		_chest_state = "asked"
		bot.send_play("c2s_chest", ["open", "", 0])
	elif bot.elapsed - _walk_from > CHEST_WALK:
		_chest_state = "walk_cut"
	else:
		bot.move = to.normalized()
		bot.yaw = atan2(to.x, to.y)


func _on_inventory(items: Dictionary) -> void:
	if not active or _pack_seen or me.is_empty():
		return
	_pack_seen = true
	var why := pack_problem(me.pack, items)
	stat("pack_ok", why == "")
	if why != "":
		fail(why)


func _on_pieces(entries: PackedFloat32Array) -> void:
	if not active or _pieces_seen:
		return
	_pieces_seen = true
	var missing := missing_pieces(expect.get("structures", []), BuildPieces.from_wire(entries), bot.bot_name)
	stat("pieces_seen", BuildPieces.from_wire(entries).size())
	stat("pieces_missing", missing.size())
	for m in missing:
		fail(m)


func _on_benches(entries: PackedFloat32Array) -> void:
	if not active or _benches_seen:
		return
	_benches_seen = true
	var missing := missing_benches(expect.get("structures", []), Benches.from_wire(entries))
	stat("benches_seen", Benches.from_wire(entries).size())
	for m in missing:
		fail(m)


func _on_chest(chest_id: int, items: Dictionary) -> void:
	if not active or _chest_state != "asked" or chest_id < 0:
		return
	_chest_state = "checked"
	var want := Inventory.to_wire(BuildPieces.items_from_save(str(_chest_row.contents)))
	var why := pack_problem(want, items)
	stat("chest_ok", why == "")
	if why != "":
		fail("its chest: " + why)
	bot.send_play("c2s_chest", ["close", "", 0])


func _on_place_result(item: String, ok: bool, reason: String, _text: String) -> void:
	if active and item == "chest" and not ok and reason == "no_chest" and _chest_state == "asked":
		_chest_state = "out_of_reach"


## The pack, and the pieces and benches when any were saved, have arrived and been checked.
func _lists_in() -> bool:
	var rows: Array = expect.get("structures", [])
	return (_pack_seen or me.is_empty()) and (_pieces_seen or saved_pieces(rows).is_empty()) \
		and (_benches_seen or saved_benches(rows).is_empty())


func on_finish() -> void:
	if not active:
		return
	stat("chest", _chest_state if not _chest_row.is_empty() else "none")
	if not _logged_in:
		fail("never logged in to the restarted server")
		return
	if not me.is_empty() and not _pack_seen:
		fail("the restarted server never sent its pack")
	if not _pieces_seen and not saved_pieces(expect.get("structures", [])).is_empty():
		fail("the restarted server never sent the built pieces (%d saved)" % saved_pieces(expect.get("structures", [])).size())
	if not _benches_seen and not saved_benches(expect.get("structures", [])).is_empty():
		fail("the restarted server never sent the workbenches (%d saved)" % saved_benches(expect.get("structures", [])).size())


## Where it logs in against where it was saved ([x, y, z]); "" when they agree.
static func pos_problem(saved: Array, got: Vector3) -> String:
	var want := Vector3(float(saved[0]), float(saved[1]), float(saved[2]))
	if got.distance_to(want) > POS_EPS:
		return "logged in at %s but was saved at %s (%.2f m apart)" % [got, want, got.distance_to(want)]
	return ""


## A pack the server sent against the saved one (both {item: n}); "" when they hold the same.
static func pack_problem(saved: Dictionary, got: Dictionary) -> String:
	var a := Inventory.to_wire(Inventory.normalize(saved))
	var b := Inventory.to_wire(Inventory.normalize(got))
	if a != b:
		return "came back holding %s but saved %s" % [b, a]
	return ""


static func saved_pieces(rows: Array) -> Array:
	return rows.filter(func(r): return BuildPieces.is_kind(str(r.kind)))


static func saved_benches(rows: Array) -> Array:
	return rows.filter(func(r): return str(r.kind) == Benches.ITEM)


## This bot's saved chest row, {} if it has none.
static func own_chest(rows: Array, bot_name: String) -> Dictionary:
	for r in rows:
		if str(r.kind) == "chest" and str(r.owner) == bot_name.to_lower():
			return r
	return {}


## One line per saved built piece the s2c_pieces list (BuildPieces.from_wire) lacks: none of
## the same kind within POS_EPS of its row, at its stone tier, marked ours exactly when the
## row's owner is `bot_name`. Each listed piece answers one row at most.
static func missing_pieces(rows: Array, list: Array, bot_name: String) -> Array:
	var out: Array = []
	var used := {}
	for r in saved_pieces(rows):
		var at := Vector3(float(r.pos[0]), float(r.pos[1]), float(r.pos[2]))
		var mine := str(r.owner) == bot_name.to_lower()
		var tier := 1 if int(r.tier) >= 1 and BuildPieces.STONE_COST.has(str(r.kind)) else 0
		var found := false
		for i in list.size():
			var p: Dictionary = list[i]
			if used.has(i) or str(p.kind) != str(r.kind) or (p.pos as Vector3).distance_to(at) > POS_EPS:
				continue
			if int(p.tier) != tier or bool(p.mine) != mine:
				continue
			used[i] = true
			found = true
			break
		if not found:
			out.append("%s's %s (row %d, tier %d) at %s did not come back after the restart" % [r.owner, r.kind, int(r.id), tier, at])
	return out


## One line per saved workbench the s2c_benches list (Benches.from_wire) lacks, matched flat:
## a bench always stands on the ground (Benches.restore_at).
static func missing_benches(rows: Array, list: Array) -> Array:
	var out: Array = []
	for r in saved_benches(rows):
		var at := Vector3(float(r.pos[0]), float(r.pos[1]), float(r.pos[2]))
		if not list.any(func(b): return Vector2(b.pos.x, b.pos.z).distance_to(Vector2(at.x, at.z)) <= POS_EPS):
			out.append("%s's workbench (row %d) at %s did not come back after the restart" % [r.owner, int(r.id), at])
	return out
