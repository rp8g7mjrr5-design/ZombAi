extends TestCase
## Combat 4: wear and repair (Wear, protocol v20). Tools and weapons wear with every landed blow
## and every finished gather, crack near the end (one sound, a mark on the hand bar), break only
## after a use has landed, and are repaired at a workbench for half their parts. Old saves load
## at full condition.

const ServerScript := preload("res://server/server.gd")
const ProtocolCompat := preload("res://tests/unit/test_qa_protocol_compat.gd")


func _server(at: Vector3 = Vector3(40.0, 0.0, 40.0)) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = at.x
	ch.y = at.y
	ch.z = at.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _sent(srv: Node, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if int(m[0]) == 1 and str(m[1]) == method:
			out.append(m[2])
	return out


# --- the rules (Wear, pure) ---

func test_what_wears_and_how_long() -> void:
	check_eq(Wear.life("wooden_club"), 150, "wood lasts about 150 uses")
	check_eq(Wear.life("wooden_axe"), 150)
	check_eq(Wear.life("stone_maul"), 300, "stone about 300")
	check_eq(Wear.life("stone_pickaxe"), 300)
	check_eq(Wear.life(Weapons.FISTS), 0, "bare hands never wear")
	check_eq(Wear.life("ash_wood"), 0, "a log doesn't wear")
	for item in Weapons.ORDER + Weapons.TOOLS:
		check(Wear.wears(item), "%s wears" % item)
		check(Crafting.is_recipe(item), "%s can be made, so it can be repaired" % item)
	check_eq(Wear.left({}, "wooden_club"), 1.0, "nothing saved: new")


func test_a_use_wears_cracks_and_breaks() -> void:
	var w := {}
	var events := {}
	var cracked_at := -1
	for i in 150:
		var what := Wear.use(w, "wooden_club")
		events[what] = int(events.get(what, 0)) + 1
		if what == "cracked":
			cracked_at = i + 1
		if what == "broke":
			check_eq(i + 1, 150, "breaks on its 150th landed use, not before")
	check_eq(int(events.get("broke", 0)), 1, "one break")
	check_eq(int(events.get("cracked", 0)), 1, "one crack warning")
	check_eq(cracked_at, 128, "cracks with 15% (22 uses) left")
	check(not w.has("wooden_club"), "a broken one's wear is gone")
	check(int(events.get("notch", 0)) >= 7 and int(events.get("notch", 0)) <= 9, "told about once a tenth: %s" % [events])
	check_eq(Wear.use(w, Weapons.FISTS), "", "fists never wear")
	check(w.is_empty(), "nothing left worn")


func test_save_round_trip_and_junk() -> void:
	var w := {"wooden_club": 37, "stone_axe": 4}
	var text := Wear.to_save(w)
	check_eq(text, "{\"stone_axe\":4,\"wooden_club\":37}", "sorted JSON")
	check_eq(Wear.from_save(text), w)
	check_eq(Wear.to_save({}), "", "nothing worn: an old save's empty string")
	check_eq(Wear.from_save(""), {}, "an old save: every item new")
	check_eq(Wear.from_save("nonsense"), {}, "junk is new")
	check_eq(Wear.normalize({"wooden_club": 999, "laser": 3, "ash_wood": 2, "stone_spear": -4, "wooden_axe": "x"}),
		{"wooden_club": 149}, "clamped below a break; unknown, non-wearing and junk dropped")
	check_eq(CharacterData.normalize({}).wear, "", "an old save has none")
	check_eq(CharacterData.from_pg_row({"wear": text}).wear, text, "Postgres row read back")


func test_the_wire_names_only_worn_things_you_carry() -> void:
	var w := {"wooden_club": 75, "stone_axe": 30}
	var wire := Wear.to_wire(w, {"wooden_club": 1})
	check_eq(wire, {"wooden_club": 0.5}, "the axe isn't carried")
	check_eq(Wear.from_wire(wire), {"wooden_club": 0.5})
	check_eq(Wear.from_wire({"wooden_club": 7.0, "rock": 0.1, "stone_maul": "x"}), {"wooden_club": 1.0}, "clamped, junk dropped")
	check_eq(Wear.from_wire("junk"), {})


func test_repair_costs_half_the_parts() -> void:
	check_eq(Wear.repair_cost("wooden_club"), {"ash_wood": 2}, "3 ash, half rounded up")
	check_eq(Wear.repair_cost("wooden_pickaxe"), {"ash_wood": 1, "pine_wood": 1})
	check_eq(Wear.repair_cost("stone_axe"), {"stone": 2, "plant_fibre": 1}, "never the wooden axe it ate")
	check_eq(Wear.repair_cost("stone_maul"), {"stone": 2, "plant_fibre": 1})
	for item in Weapons.ORDER + Weapons.TOOLS:
		var cost := Wear.repair_cost(item)
		check(not cost.is_empty(), "%s has a repair" % item)
		for part in cost:
			check(not Wear.wears(str(part)), "%s's repair asks for no tool" % item)
			check(int(cost[part]) <= int(Crafting.RECIPES[item].needs[part]), "never more than making it")
	check_eq(Wear.repair_id("stone_spear"), "repair_stone_spear")
	check_eq(Wear.repaired_item("repair_stone_spear"), "stone_spear")
	check_eq(Wear.repaired_item("stone_spear"), "", "an ordinary recipe")
	check_eq(Wear.repaired_item("repair_torch"), "", "a torch doesn't wear")
	check_eq(Wear.repaired_item("repair_"), "")


func test_repair_check_reasons() -> void:
	var bench := Crafting.workbench_pos()
	var far := bench + Vector3(60, 0, 0)
	var inv := {"wooden_club": 1, "ash_wood": 2}
	check_eq(Wear.repair_check({"wooden_club": 10}, inv, "wooden_club", bench), "")
	check_eq(Wear.repair_check({}, inv, "wooden_club", bench), "fine", "not worn")
	check_eq(Wear.repair_check({"wooden_club": 10}, inv, "wooden_club", far), "bench")
	check_eq(Wear.repair_check({"wooden_club": 10}, {"wooden_club": 1, "ash_wood": 1}, "wooden_club", bench), "missing")
	check_eq(Wear.repair_check({"stone_maul": 10}, inv, "stone_maul", bench), "none")
	check_eq(Wear.repair_check({}, inv, "torch", bench), "unknown")
	check(Wear.repair_text("missing", {"ash_wood": 1}, "wooden_club").contains("1 ash wood"), Wear.repair_text("missing", {"ash_wood": 1}, "wooden_club"))


# --- the server ---

func test_a_landed_blow_wears_and_a_miss_is_free() -> void:
	var srv := _server()
	var ch: Dictionary = srv.sessions[1].character
	srv.give_item(1, "wooden_club", 1)
	var here := CharacterData.position(ch)
	var sw := {"yaw": PI / 2.0, "weapon": "wooden_club", "kind": "light", "landed": true}
	srv._land_swing(1, sw, srv.test_now)
	check_eq(Wear.used(srv.wear_of(1), "wooden_club"), 0, "a swing at the air wears nothing")
	var w := Gloam.rise(srv.gloam, here + Vector3(1.0, 0, 0), srv.test_now)
	srv._land_swing(1, sw, srv.test_now)
	check_eq(int(w.struck), 1, "the blow landed")
	check_eq(Wear.used(srv.wear_of(1), "wooden_club"), 1, "a landed blow wears the club")
	check(ch.wear.contains("wooden_club"), "kept on the character, saved with it")
	srv.free()


func test_the_crack_and_the_break() -> void:
	var srv := _server()
	var ch: Dictionary = srv.sessions[1].character
	srv.give_item(1, "wooden_club", 1)
	ch.hands = HandBar.to_save(HandBar.from_save("", ch.inventory)) # as login does
	check_eq(srv.weapon_of(1), "wooden_club")
	ch.wear = Wear.to_save({"wooden_club": 127})
	srv.test_outbox.clear()
	check_eq(srv.wear_use(1, "wooden_club"), "cracked", "128th use: cracked")
	var wears := _sent(srv, "s2c_wear")
	check_eq(wears.size(), 1, "told once")
	check(Wear.cracked(float(wears[0][0].wooden_club)), "the wire says cracked: %s" % [wears[0]])
	check_eq(str(wears[0][1]), "", "nothing broke")
	srv.test_outbox.clear()
	check_eq(srv.wear_use(1, "wooden_club"), "", "the next use: nothing new to say")
	check_eq(_sent(srv, "s2c_wear"), [], "no message on every blow")
	ch.wear = Wear.to_save({"wooden_club": 149})
	srv.test_outbox.clear()
	check_eq(srv.wear_use(1, "wooden_club"), "broke", "its last use")
	check_eq(Inventory.count(ch.inventory, "wooden_club"), 0, "gone from the pack")
	check_eq(srv.weapon_of(1), Weapons.FISTS, "bare hands now")
	check(HandBar.from_save(ch.hands, ch.inventory).slots.has("wooden_club"), "its slot remembers it, faint")
	wears = _sent(srv, "s2c_wear")
	check_eq(wears.size(), 1)
	check_eq(str(wears[0][1]), "wooden_club", "the client is told it broke")
	check_eq(wears[0][0], {}, "nothing worn left")
	check_eq(_sent(srv, "s2c_hands").size(), 1, "and the bar again")
	check_eq(ch.wear, "")
	# A new one is new.
	srv.give_item(1, "wooden_club", 1)
	check_eq(Wear.left(srv.wear_of(1), "wooden_club"), 1.0, "made again: full")
	check_eq(int(srv.sessions[1].get("broken", 0)), 1)
	srv.free()


func test_a_finished_gather_wears_the_tool() -> void:
	var srv := _server()
	srv.give_item(1, "wooden_axe", 1)
	var ch: Dictionary = srv.sessions[1].character
	var tree := {}
	for n in ResourceNodes.all():
		if Gathering.tool_for(str(n.kind), {"wooden_axe": 1}) == "wooden_axe":
			tree = n
			break
	check(not tree.is_empty(), "a node the axe works on")
	ch.x = tree.pos.x + 1.0
	ch.z = tree.pos.z
	ch.y = tree.pos.y
	var began: Dictionary = srv.gather_start(1, int(tree.id))
	check(bool(began.get("ok", false)), "began: %s" % [began])
	srv.test_now += 30.0
	srv._finish_channel(1, srv.test_now)
	check_eq(Wear.used(srv.wear_of(1), "wooden_axe"), 1, "one stroke, one use")
	srv.free()


func test_a_tool_dropped_or_crafted_away_forgets_its_wear() -> void:
	var srv := _server(Crafting.workbench_pos())
	var ch: Dictionary = srv.sessions[1].character
	srv.give_item(1, "wooden_axe", 1)
	ch.wear = Wear.to_save({"wooden_axe": 100})
	srv.give_item(1, "stone", 3)
	srv.give_item(1, "plant_fibre", 2)
	check(bool(srv.craft_request(1, "stone_axe").ok), "the wooden axe goes into a stone one")
	check_eq(ch.wear, "", "the wooden axe's wear went with it")
	check_eq(Wear.left(srv.wear_of(1), "stone_axe"), 1.0, "the stone axe is new")
	srv.free()


func test_repair_at_the_bench() -> void:
	var srv := _server(Crafting.workbench_pos())
	var ch: Dictionary = srv.sessions[1].character
	srv.give_item(1, "wooden_club", 1)
	ch.wear = Wear.to_save({"wooden_club": 140})
	srv.give_item(1, "ash_wood", 1)
	srv.test_outbox.clear()
	var r: Dictionary = srv.craft_request(1, "repair_wooden_club")
	check(not bool(r.ok), "one ash short")
	check_eq(str(r.reason), "missing")
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 1, "nothing taken on a refusal")
	var res := _sent(srv, "s2c_craft_result")
	check_eq(res.size(), 1, "always answered")
	check_eq(str(res[0][0]), "repair_wooden_club")
	srv.give_item(1, "ash_wood", 3)
	srv.test_outbox.clear()
	r = srv.craft_request(1, "repair_wooden_club")
	check(bool(r.ok), "repaired: %s" % [r])
	check_eq(Inventory.count(ch.inventory, "ash_wood"), 2, "half of 3 ash, rounded up, taken")
	check_eq(Wear.left(srv.wear_of(1), "wooden_club"), 1.0, "good as new")
	check_eq(Inventory.count(ch.inventory, "wooden_club"), 1, "the same club")
	check_eq(_sent(srv, "s2c_wear").size(), 1, "the crack mark goes")
	check(bool(_sent(srv, "s2c_craft_result")[0][1]), "answered ok")
	check_eq(str(srv.craft_request(1, "repair_wooden_club").reason), "fine", "nothing to mend now")
	# Away from any bench.
	ch.wear = Wear.to_save({"wooden_club": 10})
	ch.x += 80.0
	check_eq(str(srv.craft_request(1, "repair_wooden_club").reason), "bench")
	srv.free()


func test_the_wipe_takes_the_wear_with_the_pack() -> void:
	var src := FileAccess.get_file_as_string("res://server/world_wipe.gd")
	check(src.contains("ch.wear = \"\""), "a wipe empties the pack and forgets its wear")


func test_the_migration_is_add_only() -> void:
	var sql := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../db/migrations/0013_character_wear.sql"))
	check(sql.contains("ADD COLUMN IF NOT EXISTS wear TEXT NOT NULL DEFAULT ''"), "adds the column")
	for line in sql.split("\n"):
		if not line.begins_with("--"):
			check(not line.to_upper().contains("DROP") and not line.to_upper().contains("RENAME"), "add-only: " + line)
	var pg := FileAccess.get_file_as_string("res://server/pg_store.gd")
	check(pg.contains("wear = $17"), "Postgres saves it")


func test_protocol_v20_adds_only_s2c_wear() -> void:
	check(GameConfig.PROTOCOL_VERSION >= 20, "bumped")
	if GameConfig.PROTOCOL_VERSION == 20:
		var was := Array(ProtocolCompat.rpc_names("res://tests/protocol/net_play_v19.gd"))
		var now := Array(ProtocolCompat.rpc_names("res://shared/net_play.gd"))
		var expected := was + ["s2c_wear"]
		expected.sort()
		check_eq(now, expected, "v20 Play = v19 Play + s2c_wear")


# --- the client ---

func test_the_hand_bar_marks_a_cracked_item() -> void:
	var bar := {"slots": ["wooden_club", "stone_axe", "", ""], "held": 0}
	var inv := {"wooden_club": 1, "stone_axe": 1}
	var shown := HandBarView.looks(bar, inv, {"wooden_club": 0.1, "stone_axe": 0.6})
	check(bool(shown[0].cracked), "the club is cracked")
	check(not bool(shown[1].cracked), "the axe is only worn")
	check(not bool(HandBarView.looks(bar, inv)[0].cracked), "no wear known: nothing cracked")
	check(not bool(HandBarView.looks(bar, {"stone_axe": 1}, {"wooden_club": 0.1})[0].cracked), "not carried: faint, not cracked")
	check_eq(HandBarView.newly_cracked({"wooden_club": 0.2}, {"wooden_club": 0.14}), ["wooden_club"], "crossed: one crack")
	check_eq(HandBarView.newly_cracked({"wooden_club": 0.14}, {"wooden_club": 0.13}), [], "already cracked: quiet")
	check_eq(HandBarView.newly_cracked({}, {"wooden_club": 0.5}), [], "only worn")
	check_eq(HandBarView.crack_lines(Rect2(0, 0, 40, 40)).size(), 5)


func test_the_bench_window_offers_a_repair() -> void:
	var bench := Crafting.workbench_pos()
	var inv := {"wooden_club": 1, "ash_wood": 2}
	var fine := CraftWindow.row(inv, "wooden_club", bench, {})
	check_eq(str(fine.button), "Have it", "new: nothing to mend")
	check_eq(str(fine.send), "wooden_club")
	var worn := CraftWindow.row(inv, "wooden_club", bench, {"wooden_club": 0.4})
	check_eq(str(worn.button), "Repair")
	check_eq(str(worn.send), "repair_wooden_club")
	check_eq(str(worn.reason), "", "ready")
	check_eq(worn.parts.size(), 1)
	check_eq(int(worn.parts[0].need), 2)
	check(str(worn.hint).contains("40%"), str(worn.hint))
	var cracked := CraftWindow.row({"wooden_club": 1}, "wooden_club", bench, {"wooden_club": 0.1})
	check_eq(str(cracked.reason), "missing")
	check(str(cracked.hint).begins_with("Cracked"), str(cracked.hint))
	var away := CraftWindow.row(inv, "wooden_club", bench + Vector3(80, 0, 0), {"wooden_club": 0.4})
	check_eq(str(away.reason), "bench")
	check_eq(str(CraftWindow.row(inv, "torch", bench, {"wooden_club": 0.4}).button), "Craft", "other rows unchanged")


func test_the_sounds() -> void:
	var crack := Sfx.crack()
	var snap := Sfx.snap()
	check_eq(crack.data.size(), int(Sfx.RATE * Sfx.CRACK_LENGTH) * 2)
	check_eq(snap.data.size(), int(Sfx.RATE * Sfx.SNAP_LENGTH) * 2)
	check(_peak(crack) > 0.05 and _peak(crack) < 0.35, "the crack is quiet: %f" % _peak(crack))
	check(_peak(snap) > _peak(crack), "the break is louder than the crack")
	check(_peak(snap) < 0.6, "but no louder than a blow: %f" % _peak(snap))
	check_eq(Sfx.crack().data, crack.data, "the same every time")


func _peak(wav: AudioStreamWAV) -> float:
	var peak := 0
	var d := wav.data
	for i in range(0, d.size() - 1, 2):
		var v := d[i] | (d[i + 1] << 8)
		if v >= 32768:
			v -= 65536
		peak = maxi(peak, absi(v))
	return float(peak) / 32767.0
