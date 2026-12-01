extends TestCase
## The character-creation window (LookWindow): its rows, titles, and that it previews,
## saves and cancels without the server in the loop.


func test_rows_follow_appearance_order() -> void:
	var r := LookWindow.rows(Appearance.DEFAULT)
	check_eq(r.size(), Appearance.ORDER.size())
	for i in r.size():
		check_eq(r[i].key, Appearance.ORDER[i])
		check(str(r[i].value) != "", "%s has a name" % r[i].key)
	check_eq(LookWindow.rows({}).size(), Appearance.ORDER.size(), "a never-chosen look still shows every row")


func test_titles() -> void:
	check_eq(LookWindow.title_text(true), LookWindow.CREATE_TITLE)
	check_eq(LookWindow.save_text(true), "Set out")
	check_eq(LookWindow.save_text(false), "Save")


func test_open_preview_save_and_cancel() -> void:
	var w := LookWindow.new() # not set up: no controls, just the logic
	var previews: Array = []
	var saves: Array = []
	w.previewed.connect(func(l): previews.append(l))
	w.saved.connect(func(l): saves.append(l))
	w.open({}, 1234, true)
	check(w.visible, "open")
	check_eq(w.look, Appearance.from_seed(1234), "a first-timer starts on their seed look")
	check_eq(previews.size(), 1, "opening previews")
	w.step("beard", 1)
	check_eq(w.look.beard, 1)
	check_eq(previews.size(), 2, "every step previews")
	w.save()
	check(not w.visible, "closed")
	check_eq(saves.size(), 1, "saved once")
	check_eq(Appearance.check(saves[0]), "", "the saved look is complete and valid")
	var mine := saves[0] as Dictionary
	w.open(mine, 1234, false)
	w.step("skin", 1)
	w.cancel()
	check_eq(previews[previews.size() - 1], mine, "cancel puts the old look back")
	check_eq(saves.size(), 1, "cancel never saves")
	w.drag(30.0)
	check(w.orbit != 0.0, "dragging turns the camera")
	w.free()


func test_look_camera_faces_the_traveller() -> void:
	var ClientScript := load("res://client/client.gd")
	var xf: Transform3D = ClientScript.look_camera(Vector3(10, 0, 5), 0.0)
	check(xf.origin.z > 5.0 + 2.0, "in front of a traveller facing +z")
	check((-xf.basis.z).z < 0.0, "looking back at them")


func test_keyboard_picks_and_steps_rows() -> void:
	var w := LookWindow.new()
	var ticks: Array = []
	var saves: Array = []
	w.ticked.connect(func(d): ticks.append(d))
	w.saved.connect(func(l): saves.append(l))
	w.visible = false # as setup() leaves it
	check(not w.key(KEY_RIGHT), "a closed window takes no keys")
	w.open({}, 99, true)
	check_eq(w.row, 0, "opens on the first row")
	check(w.key(KEY_UP), "up is the window's")
	check_eq(w.row, Appearance.ORDER.size() - 1, "up from the top wraps to the last row")
	check(w.key(KEY_DOWN), "KEY_DOWN is the window's")
	check(w.key(KEY_S), "KEY_S is the window's")
	check_eq(w.row, 1, "down and S move down")
	var key: String = Appearance.ORDER[1]
	var before := int(w.look[key])
	check(w.key(KEY_RIGHT), "KEY_RIGHT is the window's")
	check_eq(w.look, Appearance.stepped(Appearance.from_seed(99), key, 1), "right steps the picked row")
	check(w.key(KEY_A), "KEY_A is the window's")
	check_eq(int(w.look[key]), before, "A steps it back")
	check_eq(ticks, [1, -1], "each step clicks, with its direction")
	check(w.key(KEY_R), "KEY_R is the window's")
	check_eq(ticks.size(), 3, "a roll clicks too")
	check(not w.key(KEY_ESCAPE), "Esc stays with the client (it cancels)")
	check(not w.key(KEY_I), "other keys pass through")
	check(w.key(KEY_ENTER), "KEY_ENTER is the window's")
	check(not w.visible, "Enter saves and closes")
	check_eq(saves.size(), 1)
	w.free()


func test_clicking_an_arrow_moves_the_keyboard_row() -> void:
	var w := LookWindow.new()
	w.setup(Theme.new())
	w.open({}, 5, false)
	var beard_row := Appearance.ORDER.find("beard")
	var arrows: Array = []
	for b in w.find_children("*", "Button", true, false):
		if (b as Button).text == "▶":
			arrows.append(b)
	check_eq(arrows.size(), Appearance.ORDER.size(), "one ▶ per row")
	(arrows[beard_row] as Button).pressed.emit()
	check_eq(w.row, beard_row, "the clicked row becomes the keyboard's row")
	w.free()


func test_tick_sound() -> void:
	var wav := Sfx.tick()
	check(wav.data.size() > 0, "the tick has samples")
	check(wav.data.size() / 2.0 / Sfx.RATE < 0.06, "the tick is short")
	check(Sfx.tick_pitch(1) > Sfx.tick_pitch(0) and Sfx.tick_pitch(0) > Sfx.tick_pitch(-1), "forward is higher than back")


func test_the_hud_steps_aside_for_the_window() -> void:
	# The client is too big to stand up here, so read what it lists (a source check).
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	var at := src.find("func look_hud_nodes()")
	check(at != -1, "the client lists the HUD to hide")
	var body := src.substr(at, src.find("\n\n", at) - at)
	for n in ["chat_panel", "vitals_bar", "compass", "gather_prompt", "hud_label", "pack_button"]:
		check(body.find(n) != -1, "%s steps aside" % n)
	check(src.find("_hide_hud_for_look(true)") != -1, "opening hides the HUD")
	check(src.find("_hide_hud_for_look(false)") != -1, "closing brings it back")
