extends TestCase
## The hand bar on screen (HandBarView): layout and hit test, what each slot shows, the glow on
## the slot that changed, the settle to rest, no words anywhere, and filling it from the pack
## (keys 1 to 4 over a stack, a drag let go over the bar).


func _bar(slots: Array, held: int) -> Dictionary:
	return HandBar.normalize({"slots": slots, "held": held})


func test_layout_and_hit_test() -> void:
	check_eq(HandBarView.WIDTH, HandBarView.SLOT * 4 + HandBarView.GAP * 3)
	for i in HandBar.SLOTS:
		var r := HandBarView.slot_rect(i)
		check_eq(HandBarView.slot_at(r.get_center()), i, "slot %d's middle" % i)
		check_eq(HandBarView.slot_at(r.position + Vector2(1, 1)), i, "slot %d's corner" % i)
	check_eq(HandBarView.slot_at(Vector2(HandBarView.SLOT + 1.0, 10.0)), 0, "the near half of a gap is slot 1's")
	check_eq(HandBarView.slot_at(Vector2(HandBarView.SLOT + HandBarView.GAP - 1.0, 10.0)), 1, "the far half is slot 2's")
	check_eq(HandBarView.slot_at(Vector2(-50, 10)), -1, "left of the bar")
	check_eq(HandBarView.slot_at(Vector2(HandBarView.WIDTH + 50, 10)), -1, "right of the bar")
	check_eq(HandBarView.slot_at(Vector2(20, -40)), -1, "above it")
	check(HandBarView.ICON <= HandBarView.SLOT - 4, "the icon fits its pocket")
	check(IconShelf.SIZES.has(HandBarView.ICON), "the icons are drawn ahead by IconShelf")


func test_what_each_slot_shows() -> void:
	var bar := _bar(["wooden_club", "wooden_axe", "", "stone_spear"], 1)
	var shown := HandBarView.looks(bar, {"wooden_club": 1, "wooden_axe": 1})
	check_eq(shown.size(), 4)
	check_eq(str(shown[0].item), "wooden_club")
	check(not bool(shown[0].held) and bool(shown[0].carried), "the club: carried, not held")
	check(bool(shown[1].held), "slot 2 is marked held")
	check_eq(str(shown[2].item), "", "an empty slot")
	check(not bool(shown[2].carried), "not bool(shown[2].carried)")
	check(not bool(shown[3].carried), "a spear you no longer carry is faint")
	var none := HandBarView.looks({}, {})
	check_eq(none.size(), 4, "before the server tells: four empty pockets")
	for s in none:
		check(str(s.item) == "" and not bool(s.held), "str(s.item) == '' and not bool(s.held)")
	check(not HandBarView.has_items({}), "no bar")
	check(not HandBarView.has_items(HandBar.empty()), "an empty bar")
	check(HandBarView.has_items(bar), "HandBarView.has_items(bar)")


func test_which_slot_glows() -> void:
	var a := _bar(["wooden_club", "wooden_axe", "", ""], 0)
	check_eq(HandBarView.changed_slot({}, a), -1, "logging in is not news")
	check_eq(HandBarView.changed_slot(a, a.duplicate(true)), -1, "the same bar again")
	var b := a.duplicate(true)
	HandBar.select(b, 1)
	check_eq(HandBarView.changed_slot(a, b), 1, "key 2: slot 2 lights")
	var c := b.duplicate(true)
	HandBar.select(c, 1)
	check_eq(HandBarView.changed_slot(b, c), -1, "put away: nothing lights, the rim goes")
	var d := a.duplicate(true)
	d.slots[2] = "stone_spear"
	check_eq(HandBarView.changed_slot(a, d), 2, "a new spear on slot 3 lights it")


func test_fade_and_pulse() -> void:
	check_eq(HandBarView.alpha_at(0.0, false), 1.0, "full when it changes")
	check_eq(HandBarView.alpha_at(HandBarView.HOLD_SECONDS, false), 1.0, "held full")
	check_near(HandBarView.alpha_at(HandBarView.HOLD_SECONDS + HandBarView.FADE_SECONDS + 1.0, false), HandBarView.REST_ALPHA, 0.001, "then it rests")
	check(HandBarView.REST_ALPHA >= 0.4, "but stays readable")
	check_eq(HandBarView.alpha_at(100.0, true), 1.0, "full with the pack open")
	check_near(HandBarView.pulse_at(0.0), HandBarView.PULSE_ALPHA, 0.001, "the glow starts at once (within the press)")
	check(HandBarView.pulse_at(HandBarView.PULSE_SECONDS * 0.5) < HandBarView.PULSE_ALPHA, "and eases off")
	check_eq(HandBarView.pulse_at(HandBarView.PULSE_SECONDS), 0.0, "gone after PULSE_SECONDS")
	check(HandBarView.PULSE_SECONDS <= 0.5, "short (art bible section 10)")
	check(HandBarView.draw_pitch(true) > 1.0 and HandBarView.draw_pitch(false) < 1.0, "taking up sounds higher than putting away")


func test_the_node_follows_the_bar() -> void:
	var v := HandBarView.new()
	v.setup(Theme.new())
	check(not v.visible, "hidden before anything is on it")
	v.set_pack({"wooden_club": 1})
	check_eq(v.show_bar(HandBar.empty()), -1)
	check(not v.visible, "bare hands and nothing on the bar: no bar")
	v.show_bar(_bar(["wooden_club", "", "", ""], -1))
	check(v.visible, "the first club shows the bar")
	check_eq(v.show_bar(_bar(["wooden_club", "", "", ""], 0)), 0, "key 1 lights slot 1")
	check(v.glow() > 0.0, "glowing now")
	v.step(HandBarView.HOLD_SECONDS + HandBarView.FADE_SECONDS + 0.1)
	check_eq(v.glow(), 0.0)
	check_near(v.modulate.a, HandBarView.REST_ALPHA, 0.001, "settled")
	v.step(0.016, true)
	check_eq(v.modulate.a, 1.0, "the pack opened: full strength")
	v.step(0.016, false)
	v.hide_all()
	check(not v.visible and v.bar.is_empty(), "logged out")
	check_eq(v.mouse_filter, Control.MOUSE_FILTER_IGNORE, "never eats a click")
	v.free()


func test_no_words_on_the_bar() -> void:
	# Design bible direction 10: no text on screen in a fight. The bar is icons and a rim.
	var src := FileAccess.get_file_as_string("res://client/hand_bar_view.gd")
	check(not src.contains("draw_string"), "no text drawn")
	check(not src.contains("Label.new"), "no labels")


func test_the_pack_fills_the_bar() -> void:
	ControlsOverlay.install_input()
	var w := PackWindow.new()
	w.setup(Theme.new())
	w.seed_pack({"wooden_club": 1, "ash_wood": 4})
	var asked: Array = []
	var drops: Array = []
	w.hand_set_requested.connect(func(slot, item): asked.append([slot, item]))
	w.drop_requested.connect(func(i, n): drops.append([i, n]))
	var club_at := Vector2.ZERO
	var log_at := Vector2.ZERO
	for p in w.laid().placed:
		var at := (Vector2(int(p.x), int(p.y)) + Vector2(0.5, 0.5)) * PackWindow.CELL
		if str(p.item) == "wooden_club":
			club_at = at
		elif str(p.item) == "ash_wood":
			log_at = at
	# Keys 1 to 4 over a stack.
	check_eq(w.hand_key(2, club_at), "wooden_club", "key 3 over the club")
	check_eq(asked, [[2, "wooden_club"]])
	check_eq(w.hand_key(0, log_at), "", "a log is not for the hands")
	check_eq(w.hand_key(0, Vector2(9.5, 5.5) * PackWindow.CELL), "", "nothing under the mouse")
	check_eq(asked.size(), 1)
	# A drag let go over the bar (the client points hand_slot_at at the HandBarView).
	var below := PackWindow.GRID_H + 200.0
	w.hand_slot_at = func(p: Vector2) -> int: return 1 if p.y > below else -1
	check(w.pick_up_at(club_at), "w.pick_up_at(club_at)")
	check_eq(w.hand_key(3, Vector2(-500, -500)), "wooden_club", "a key with the club held puts the held club")
	check_eq(w.put_down_at(Vector2(30, below + 10.0)), "hand", "let go over slot 2")
	check_eq(asked[asked.size() - 1], [1, "wooden_club"])
	check(drops.is_empty(), "the club is not dropped on the ground")
	check(w.pick_up_at(club_at), "it is still in its place in the pack")
	w.put_down_at(club_at)
	check(w.pick_up_at(log_at), "w.pick_up_at(log_at)")
	check_eq(w.put_down_at(Vector2(30, below + 10.0)), "back", "a log let go over the bar snaps back")
	check(drops.is_empty(), "and is not dropped either")
	check(w.pick_up_at(log_at), "w.pick_up_at(log_at)")
	check_eq(w.put_down_at(Vector2(PackWindow.GRID_W + 80.0, 20.0)), "dropped", "out of the grid elsewhere is still a drop")
	check(PackWindow.HINT.contains("1 to 4"), "the pack says how")
	w.free()
