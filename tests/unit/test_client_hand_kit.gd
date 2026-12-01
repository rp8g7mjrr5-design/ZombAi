extends TestCase
## Client: what each traveller holds in the world (HandKit): the tool at work, the weapon
## swung, and at rest your best kit (yours) or the last thing seen in hand (anyone else's).


func _node(kind: String, tier: int = 1) -> int:
	for n in ResourceNodes.all():
		if str(n.kind) == kind and int(n.get("tier", 1)) == tier:
			return int(n.id)
	return -1


func test_a_gathers_length_names_the_tool() -> void:
	for kind in ["ash", "pine", "stone"]:
		var id := _node(kind)
		check(id >= 0, "the world has a %s node" % kind)
		if id < 0:
			continue
		for tool in Gathering.TOOLS[kind]:
			var inv := {str(tool): 1}
			var secs := GatherChannel.seconds_at(id, inv)
			check_eq(HandKit.tool_from_seconds(id, secs), str(tool), "%s on %s" % [tool, kind])
			check_eq(HandKit.own_tool(id, inv), str(tool), "your own %s on %s" % [tool, kind])
	var ash := _node("ash")
	if ash >= 0:
		check_eq(HandKit.tool_from_seconds(ash, GatherChannel.seconds_at(ash, {})), "", "bare hands on a tree hold nothing")
	var scrub := _node("scrub")
	if scrub >= 0:
		check_eq(HandKit.tool_from_seconds(scrub, GatherChannel.seconds_at(scrub, {})), "", "scrub needs no tool")
	# Both tools carried: the server uses the best one, and so does the hand.
	if ash >= 0:
		var both := {"wooden_axe": 1, "stone_axe": 1}
		check_eq(HandKit.tool_from_seconds(ash, GatherChannel.seconds_at(ash, both)), "stone_axe", "the best axe")
		check_eq(HandKit.own_tool(ash, both), "stone_axe", "your best axe")


func test_tier2_nodes_still_name_the_tool() -> void:
	var old_ash := _node("ash", 2)
	if old_ash < 0:
		return # this world has no tier-2 nodes
	var inv := {"stone_axe": 1}
	check_eq(HandKit.tool_from_seconds(old_ash, GatherChannel.seconds_at(old_ash, inv)), "stone_axe", "a stone axe on an old ash")


func test_gather_then_swing_then_rest() -> void:
	var hk := HandKit.new()
	check_eq(hk.want(7, 0.0), "", "someone never seen holds nothing")
	hk.gather_begun(7, "wooden_pickaxe")
	check_eq(hk.want(7, 1.0), "wooden_pickaxe", "the pickaxe while mining")
	hk.gather_ended(7)
	check_eq(hk.want(7, 2.0), "wooden_pickaxe", "they walk off still holding it")
	hk.swung(7, "stone_spear", 10.0, 0.8)
	check_eq(hk.want(7, 10.1), "stone_spear", "the spear they swing")
	check_eq(hk.want(7, 10.8 + HandKit.SWING_HOLD + 1.0), "stone_spear", "and keep, at rest")
	hk.swung(7, "fists", 20.0, 0.5)
	check_eq(hk.want(7, 20.1), "", "a punch holds nothing")
	hk.forget(7)
	check_eq(hk.want(7, 30.0), "", "gone from view, forgotten")


func test_your_hand_rests_on_your_best_kit() -> void:
	var hk := HandKit.new()
	var pack := {"wooden_axe": 1, "wooden_club": 1, "log": 4}
	check_eq(hk.want(1, 0.0, pack), "wooden_club", "your club, as in the pack figure")
	check_eq(hk.want(1, 0.0, pack), PackPreview.held_for(pack), "the same pick as the pack window")
	hk.gather_begun(1, HandKit.own_tool(_node("ash"), pack))
	check_eq(hk.want(1, 0.5, pack), "wooden_axe", "the axe comes out to chop")
	hk.gather_ended(1)
	check_eq(hk.want(1, 3.0, pack), "wooden_club", "and the club is back after")
	check_eq(hk.want(1, 3.0, {}), "", "an empty pack, empty hands")
	hk.swung(1, "wooden_club", 5.0, 1.0)
	hk.swing_cut(1)
	check_eq(hk.want(1, 5.1, {"wooden_spear": 1}), "wooden_spear", "a dodge ends the swing hold at once")


func test_a_swing_cancels_a_gather() -> void:
	var hk := HandKit.new()
	hk.gather_begun(3, "stone_axe")
	hk.swung(3, "stone_maul", 1.0, 1.0)
	check_eq(hk.want(3, 1.2), "stone_maul", "the maul, not the axe")
	check_eq(HandKit.drawable("fists"), "", "fists draw nothing")
	check_eq(HandKit.drawable("not_an_item"), "", "nor does an unknown id")
