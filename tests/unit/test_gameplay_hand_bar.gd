extends TestCase
## Combat 3: the hand bar (HandBar, protocol v19). Four slots on keys 1 to 4; you fight with what
## you hold, shown on the body; tools hit weaker than a weapon of their tier. Replaces "you swing
## the best weapon in your pack" (the old Server.weapon_of). Old saves keep their swing.

const ServerScript := preload("res://server/server.gd")


func _server() -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	var ch := CharacterData.normalize({"name": "p1"})
	ch.x = 40.0
	ch.z = 40.0
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _hands_sent(srv: Node) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if int(m[0]) == 1 and str(m[1]) == "s2c_hands":
			out.append(m[2])
	return out


# --- the rules (HandBar, pure) ---

func test_an_old_save_holds_what_it_swung_before() -> void:
	var inv := {"wooden_club": 1, "stone_spear": 1, "stone_axe": 1, "wooden_pickaxe": 1, "ash_wood": 9}
	var bar := HandBar.from_save("", inv)
	check_eq(bar.slots, ["stone_spear", "wooden_club", "stone_axe", "wooden_pickaxe"], "weapons best first, then tools")
	check_eq(int(bar.held), 0)
	check_eq(HandBar.weapon_for(bar, inv), "stone_spear", "the weapon the old best-in-pack rule picked")
	var none := HandBar.from_save("", {"ash_wood": 3})
	check_eq(none.slots, ["", "", "", ""])
	check_eq(int(none.held), HandBar.EMPTY_HANDS, "nothing to hold: bare hands")
	check_eq(HandBar.weapon_for(none, {}), Weapons.FISTS)
	# Five things, four slots: the least of them waits in the pack.
	var full := HandBar.default_for({"wooden_spear": 1, "wooden_club": 1, "stone_maul": 1, "stone_spear": 1, "stone_axe": 1})
	check(not "stone_axe" in full.slots, "a fifth holdable stays off the bar")


func test_save_round_trip_and_junk() -> void:
	var inv := {"wooden_club": 1, "stone_axe": 1}
	var bar := {"slots": ["", "stone_axe", "wooden_club", ""], "held": 2}
	var text := HandBar.to_save(bar)
	check_eq(text, ",stone_axe,wooden_club,|2")
	check_eq(HandBar.from_save(text, inv), bar)
	check_eq(HandBar.from_save(",,,|-1", inv).held, HandBar.EMPTY_HANDS, "an empty bar saved is kept empty, not refilled")
	check_eq(HandBar.from_save(",,,|-1", inv).slots, ["", "", "", ""])
	check_eq(HandBar.from_save("nonsense", inv), HandBar.default_for(inv), "junk is the old-save default")
	var odd := HandBar.normalize({"slots": ["stone_axe", "stone_axe", "berries", "laser", "wooden_club"], "held": 9})
	check_eq(odd.slots, ["stone_axe", "", "", ""], "no duplicates, no food, no unknown ids, four slots")
	check_eq(int(odd.held), HandBar.EMPTY_HANDS, "held out of range is bare hands")
	check_eq(HandBar.normalize("junk"), HandBar.empty())


func test_keys_take_in_hand_and_put_away() -> void:
	var inv := {"wooden_club": 1, "wooden_spear": 1}
	var bar := HandBar.normalize({"slots": ["wooden_club", "wooden_spear", "", ""], "held": 0})
	check(HandBar.select(bar, 1), "key 2")
	check_eq(HandBar.weapon_for(bar, inv), "wooden_spear", "spear in hand")
	check(HandBar.select(bar, 1), "key 2 again")
	check_eq(int(bar.held), HandBar.EMPTY_HANDS, "the held slot again puts it away")
	check_eq(HandBar.weapon_for(bar, inv), Weapons.FISTS, "bare hands")
	check(HandBar.select(bar, 2), "an empty slot can be taken")
	check_eq(HandBar.weapon_for(bar, inv), Weapons.FISTS, "an empty slot is bare hands")
	check(not HandBar.select(bar, 7), "no slot 8")
	check(not HandBar.select(bar, -5), "nonsense")
	check(HandBar.select(bar, HandBar.EMPTY_HANDS), "-1 puts away")
	check(not HandBar.select(bar, HandBar.EMPTY_HANDS), "already empty-handed")


func test_an_item_you_no_longer_carry_is_bare_hands() -> void:
	var bar := HandBar.normalize({"slots": ["stone_maul", "", "", ""], "held": 0})
	check_eq(HandBar.weapon_for(bar, {"stone_maul": 1}), "stone_maul")
	check_eq(HandBar.weapon_for(bar, {}), Weapons.FISTS, "dropped it: you swing your fists, the slot remembers it")
	check_eq(HandBar.held_item(bar, {}), "")


func test_assign_swaps_and_checks() -> void:
	var inv := {"wooden_club": 1, "stone_axe": 1, "berries": 4}
	var bar := HandBar.normalize({"slots": ["wooden_club", "", "", ""], "held": 0})
	check_eq(HandBar.assign(bar, 2, "stone_axe", inv), "")
	check_eq(bar.slots, ["wooden_club", "", "stone_axe", ""])
	check_eq(HandBar.assign(bar, 0, "stone_axe", inv), "", "onto a full slot")
	check_eq(bar.slots, ["stone_axe", "", "wooden_club", ""], "the two swap: never on the bar twice")
	check_eq(HandBar.assign(bar, 1, "berries", inv), "item", "food is not held to fight")
	check_eq(HandBar.assign(bar, 1, "stone_maul", inv), "missing", "only what you carry")
	check_eq(HandBar.assign(bar, 4, "stone_axe", inv), "slot")
	check_eq(HandBar.assign(bar, 0, "", inv), "", "clear a slot")
	check_eq(bar.slots, ["", "", "wooden_club", ""])


func test_what_you_make_goes_on_the_bar() -> void:
	var inv := {"wooden_axe": 1}
	var bar := HandBar.empty()
	check(HandBar.gained(bar, "wooden_axe", inv), "the first tool")
	check_eq(bar.slots[0], "wooden_axe")
	check_eq(int(bar.held), 0, "empty-handed: what you just made is in your hand")
	inv["wooden_club"] = 1
	check(HandBar.gained(bar, "wooden_club", inv), "HandBar.gained(bar, wooden_club, inv)")
	check_eq(bar.slots, ["wooden_axe", "wooden_club", "", ""])
	check_eq(int(bar.held), 0, "already holding something: it stays in hand")
	check(not HandBar.gained(bar, "wooden_club", inv), "already on the bar")
	check(not HandBar.gained(bar, "berries", inv), "not holdable")
	# The stone axe is made from the wooden one: it takes its slot, still in hand.
	inv.erase("wooden_axe")
	inv["stone_axe"] = 1
	check(HandBar.gained(bar, "stone_axe", inv), "HandBar.gained(bar, stone_axe, inv)")
	check_eq(bar.slots, ["stone_axe", "wooden_club", "", ""], "the upgrade takes the old tool's place")
	check_eq(HandBar.weapon_for(bar, inv), "stone_axe")
	# A full bar of things you carry: the new one waits in the pack.
	var full_inv := {"wooden_club": 1, "wooden_spear": 1, "stone_axe": 1, "stone_pickaxe": 1, "stone_maul": 1}
	var full := HandBar.normalize({"slots": ["wooden_club", "wooden_spear", "stone_axe", "stone_pickaxe"], "held": 1})
	check(not HandBar.gained(full, "stone_maul", full_inv), "no room on the bar")
	check_eq(int(full.held), 1)


# --- tools hit, weaker than a weapon of their tier ---

func test_tools_are_weak_weapons() -> void:
	for tool in Weapons.TOOLS:
		check(Weapons.exists(tool) and Weapons.is_hand_tool(tool) and HandBar.holdable(tool), tool)
		check(Gathering.TOOL_TIER.has(tool), "%s is a real gathering tool" % tool)
		var tier: Array = Weapons.TIERS[int(Weapons.TOOL_TIER[tool])]
		for kind in Weapons.ATTACKS:
			check(Weapons.damage_per_second(tool, kind) > Weapons.damage_per_second(Weapons.FISTS, kind), "%s %s beats bare hands" % [tool, kind])
			for weapon in tier:
				check(Weapons.damage(tool, kind) < Weapons.damage(weapon, kind), "%s %s hits softer than %s" % [tool, kind, weapon])
				check(Weapons.damage_per_second(tool, kind) < Weapons.damage_per_second(weapon, kind), "%s %s per second under %s" % [tool, kind, weapon])
				check(Weapons.damage_per_stamina(tool, kind) < Weapons.damage_per_stamina(weapon, kind), "%s %s per stamina under %s" % [tool, kind, weapon])
			check(float(Weapons.attack(tool, kind).windup) <= Weapons.MAX_WINDUP, "%s %s windup" % [tool, kind])
			check(not bool(Weapons.attack(tool, kind).stagger), "%s never staggers" % tool)
		check_eq(int(Weapons.data(tool).max_targets), 1, "%s hits one thing" % tool)
	for id in Weapons.ORDER:
		check(not Weapons.is_hand_tool(id), id)
	check(not HandBar.holdable(Weapons.FISTS), "bare hands aren't a slot")
	check(not HandBar.holdable("torch"), "a torch isn't swung (yet)")


# --- the server ---

func test_the_server_swings_what_you_hold() -> void:
	var srv := _server()
	srv.give_item(1, "wooden_club", 1)
	srv.give_item(1, "wooden_spear", 1)
	srv.give_item(1, "wooden_axe", 1)
	srv.sessions[1].character.hands = HandBar.to_save(HandBar.from_save("", srv.sessions[1].character.inventory))
	srv.test_outbox.clear()
	var bar: Dictionary = srv.hands_of(1)
	var spear: int = bar.slots.find("wooden_spear")
	var axe: int = bar.slots.find("wooden_axe")
	check(spear >= 0 and axe >= 0, "all on the bar: %s" % [bar.slots])
	check(srv.hand_request(1, spear), "take the spear")
	check_eq(srv.weapon_of(1), "wooden_spear", "not the club the old rule would pick")
	check_eq(_hands_sent(srv).size(), 1, "answered with s2c_hands")
	check_eq(int(_hands_sent(srv)[0][1]), spear)
	check(srv.attack_request(1, "light", 0.0).ok, "srv.attack_request(1, light, 0.0).ok")
	check_eq(str(srv.sessions[1].swing.weapon), "wooden_spear", "the swing uses the hand")
	# Swap mid-swing: this swing keeps its spear, the next one is the axe.
	srv.hand_request(1, axe)
	check_eq(str(srv.sessions[1].swing.weapon), "wooden_spear")
	srv.test_now += 2.0
	check(srv.attack_request(1, "light", 0.0).ok, "srv.attack_request(1, light, 0.0).ok")
	check_eq(str(srv.sessions[1].swing.weapon), "wooden_axe", "an axe in hand is swung")
	srv.test_now += 2.0
	srv.hand_request(1, axe)
	check_eq(srv.weapon_of(1), Weapons.FISTS, "put away: bare hands")
	check_eq(int(srv.sessions[1].get("hand_swaps", 0)), 3)
	srv.free()


func test_the_server_puts_new_things_on_the_bar_and_saves_it() -> void:
	var srv := _server()
	var ch: Dictionary = srv.sessions[1].character
	ch.hands = HandBar.to_save(HandBar.from_save("", ch.inventory)) # as login does
	check_eq(ch.hands, ",,,|-1")
	srv.test_outbox.clear()
	srv.give_item(1, "wooden_club", 1)
	check_eq(ch.hands, "wooden_club,,,|0", "made a club: on the bar and in hand")
	check_eq(_hands_sent(srv), [[PackedStringArray(["wooden_club", "", "", ""]), 0]])
	check_eq(srv.weapon_of(1), "wooden_club")
	srv.test_outbox.clear()
	srv.give_item(1, "ash_wood", 5)
	check_eq(_hands_sent(srv), [], "wood isn't held: nothing said")
	# Set a slot by hand, refused and allowed: answered both ways.
	check_eq(srv.hand_set_request(1, 3, "stone_maul"), "missing")
	check_eq(srv.hand_set_request(1, 3, "wooden_club"), "")
	check_eq(ch.hands, ",,,wooden_club|0", "moved to slot 4; slot 1 in hand is now empty")
	check_eq(srv.weapon_of(1), Weapons.FISTS)
	check_eq(_hands_sent(srv).size(), 2)
	# What CharacterData keeps (both stores save this string).
	check_eq(CharacterData.normalize(ch).hands, ",,,wooden_club|0")
	check_eq(CharacterData.normalize({}).hands, "", "an old save has none")
	check_eq(CharacterData.from_pg_row({"hand_bar": "wooden_club,,,|0"}).hands, "wooden_club,,,|0")
	srv.free()


func test_the_migration_is_add_only() -> void:
	var sql := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../db/migrations/0012_character_hand_bar.sql"))
	check(sql.contains("ADD COLUMN IF NOT EXISTS hand_bar TEXT NOT NULL DEFAULT ''"), "adds the column")
	for line in sql.split("\n"):
		if not line.begins_with("--"):
			check(not line.to_upper().contains("DROP") and not line.to_upper().contains("RENAME"), "add-only: " + line)


# --- the client ---

func test_the_client_predicts_from_the_hand() -> void:
	var inv := {"wooden_club": 1, "stone_spear": 1}
	check_eq(SwingPrediction.weapon_for(inv), "stone_spear", "before s2c_hands: the old best-in-pack guess")
	var bar := HandBar.normalize({"slots": ["wooden_club", "stone_spear", "", ""], "held": 0})
	check_eq(SwingPrediction.weapon_for(inv, bar), "wooden_club", "after: what you hold")
	var kit := HandKit.new()
	check_eq(kit.want(1, 0.0, inv, bar), "wooden_club", "the body holds it at rest")
	HandBar.select(bar, 0)
	check_eq(kit.want(1, 0.0, inv, bar), "", "put away: empty hands")
	check_eq(kit.want(1, 0.0, inv), PackPreview.held_for(inv), "no bar yet: as before")
	check_eq(HitSound.key("stone_axe", "walker"), "stone_maul/walker", "a stone tool clacks like stone")
	check_eq(HitSound.key("wooden_pickaxe", "grazer"), "wooden_club/grazer")
	for i in 4:
		check(ControlsOverlay.DEFAULT_BINDS.has(HandInput.ACTIONS[i]), HandInput.ACTIONS[i])
	check_eq(ControlsOverlay.DEFAULT_BINDS.hand_1, [KEY_1])
	check_eq(ControlsOverlay.DEFAULT_BINDS.hand_4, [KEY_4])
