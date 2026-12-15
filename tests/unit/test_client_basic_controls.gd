extends TestCase
## The basic controls (owner, 2026-12-15: "Tab should open inventory. Right clicking should eat
## or interact with something in the inventory. I should jump with space and dodge roll with a
## different key."): Tab opens the pack (I still does), Space jumps (Jump), Ctrl dodges, and a
## right-click in the pack eats, drinks, bandages or takes in hand (PackWindow.use_kind).


func test_the_keys() -> void:
	ControlsOverlay.install_input()
	check_eq(ControlsOverlay.DEFAULT_BINDS.get("jump"), [KEY_SPACE], "Space jumps")
	check_eq(ControlsOverlay.DEFAULT_BINDS.get("dodge"), [KEY_CTRL], "the roll has its own key")
	check(ControlsOverlay.DEFAULT_BINDS.get("toggle_pack").has(KEY_TAB), "Tab opens the pack")
	check(ControlsOverlay.DEFAULT_BINDS.get("toggle_pack").has(KEY_I), "I still does")
	check_eq(ControlsOverlay.key_text("toggle_pack"), "Tab", "the Pack button and F1 say Tab")
	check(ControlsOverlay.listed_actions().has("jump"), "Jump is in the F1 list")
	# No two actions share a key, so Space can't both jump and dodge.
	var seen := {}
	for action in ControlsOverlay.DEFAULT_BINDS:
		for k in ControlsOverlay.DEFAULT_BINDS[action]:
			check(not seen.has(k), "%s's key is %s's too" % [action, seen.get(k, "")])
			seen[k] = action


func test_tab_is_read_before_the_gui() -> void:
	# Tab is Godot's focus-next key: read in _unhandled_input, a focused button eats it first.
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	var at := src.find("func _input(event: InputEvent)")
	check(at >= 0, "client.gd has an _input")
	var body := src.substr(at, src.find("\nfunc ", at + 1) - at)
	check(body.contains("toggle_pack") and body.contains("_toggle_pack()"), "it opens the pack")
	check(body.contains("chat_edit.has_focus()"), "but not while typing in chat")


func test_jump_arc() -> void:
	check_eq(Jump.height(0.0), 0.0, "the dip: still on the turf")
	check_eq(Jump.height(Jump.TAKEOFF * 0.5), 0.0)
	check(absf(Jump.height(Jump.TAKEOFF + Jump.AIR * 0.5) - Jump.PEAK) < 0.001, "the top of the arc")
	check(Jump.height(Jump.TAKEOFF + 0.1) > 0.08, "clearly off the ground (AvatarAnimator.AIR_HEIGHT) soon after the dip")
	check_eq(Jump.height(Jump.LENGTH), 0.0, "landed")
	check_eq(Jump.height(INF), 0.0, "never jumped")
	check_eq(Jump.height(-INF), 0.0)
	check_eq(Jump.height(NAN), 0.0)
	var last := 0.0
	var t := Jump.TAKEOFF
	while t < Jump.TAKEOFF + Jump.AIR * 0.5:
		check(Jump.height(t) >= last, "rises to the top")
		last = Jump.height(t)
		t += 0.01
	check(Jump.PEAK > 0.25 and Jump.PEAK < 0.8, "a grounded standing hop, not a leap")


func test_jump_rules() -> void:
	check(Jump.can_start(INF, false), "the first hop")
	check(not Jump.can_start(INF, true), "not while busy (down, dodging, crouched, gathering)")
	check(not Jump.can_start(Jump.LENGTH * 0.5, false), "not in the air")
	check(Jump.can_start(Jump.LENGTH + Jump.RECOVER, false), "again once landed")
	check(Jump.active(0.0) and Jump.active(Jump.LENGTH - 0.01), "in the air")
	check(not Jump.active(Jump.LENGTH) and not Jump.active(INF), "on the turf")


func test_jump_plays_the_body() -> void:
	var anim := AvatarAnimator.new()
	anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0})
	anim.jump()
	check_eq(anim.body, "takeoff", "the legs dip on the press")
	var t := 0.0
	var seen := {}
	while t < Jump.LENGTH + 0.4:
		t += 0.016
		anim.step(0.016, {"pos": Vector3.ZERO, "yaw": 0.0, "height": Jump.height(t)})
		seen[anim.body] = true
	check(seen.has("air"), "off the ground")
	check(seen.has("land"), "and down again")
	check_eq(anim.body, "move", "back on its feet")


func test_right_click_uses() -> void:
	check_eq(PackWindow.use_kind("cooked_meat"), "eat")
	check_eq(PackWindow.use_kind("berries"), "eat")
	check_eq(PackWindow.use_kind("full_waterskin"), "drink")
	check_eq(PackWindow.use_kind(Vitals.BANDAGE_ITEM), "bandage")
	check_eq(PackWindow.use_kind(Vitals.CLOTH_BANDAGE_ITEM), "bandage")
	check_eq(PackWindow.use_kind("wooden_axe"), "hold")
	check_eq(PackWindow.use_kind(Campfires.ITEM), "place")
	check_eq(PackWindow.use_kind("ash_wood"), "", "wood does nothing")
	check_eq(PackWindow.use_kind("stone"), "")


func test_right_click_in_the_pack() -> void:
	var w := PackWindow.new()
	w.setup(Theme.new())
	w.seed_pack({"berries": 3, "wooden_axe": 1, "stone": 2})
	var used: Array = []
	w.use_requested.connect(func(i, k): used.append([i, k]))
	var c := PackWindow.CELL
	for p in w.laid().placed:
		var at := (Vector2(int(p.x), int(p.y)) + Vector2(0.5, 0.5)) * c
		var did := w.use_at(at)
		check_eq(did, str(p.item) != "stone", "%s used" % p.item)
	used.sort()
	check_eq(used, [["berries", "eat"], ["wooden_axe", "hold"]])
	w.free()


func test_hand_slot_for_a_right_click() -> void:
	var inv := {"wooden_axe": 1, "wooden_club": 1, "stone_spear": 1}
	var bar := HandBar.empty()
	check_eq(HandBar.slot_for_use(bar, "wooden_axe", inv), 0, "an empty bar: the first slot")
	bar.slots = ["wooden_club", "", "wooden_axe", ""]
	check_eq(HandBar.slot_for_use(bar, "wooden_axe", inv), 2, "already on the bar: that slot")
	check_eq(HandBar.slot_for_use(bar, "stone_spear", inv), 1, "else the first free one")
	bar.slots = ["wooden_club", "stone_axe", "wooden_axe", "x"]
	check_eq(HandBar.slot_for_use(bar, "stone_spear", inv), 1, "a slot naming what you no longer carry is free")
	bar.slots = ["wooden_club", "wooden_axe", "stone_spear", "wooden_club"]
	bar.held = 3
	check_eq(HandBar.slot_for_use(bar, "stone_axe", {"stone_axe": 1, "wooden_club": 1, "wooden_axe": 1, "stone_spear": 1}), 3, "a full bar: the one in hand")
