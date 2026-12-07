extends TestCase
## The Esc menu (PauseMenu) and how windows arrive (UiMotion), owner 2026-12-06: menus that
## feel like a finished game. Resume first, every way out of the menu says where it goes,
## windows ease in instead of blinking on, and the new sounds are short and quiet.


func test_resume_is_first_and_closing_says_so() -> void:
	var m := PauseMenu.new()
	m.setup(Theme.new())
	var box := m.resume_button.get_parent()
	check_eq(box.get_children().filter(func(c): return c is Button)[0], m.resume_button, "Resume leads")
	var resumed := [0]
	m.resumed.connect(func(): resumed[0] += 1)
	m.visible = true
	m.resume_button.pressed.emit()
	check(not m.visible, "Resume shuts the menu")
	check_eq(resumed[0], 1)
	m.close()
	check_eq(resumed[0], 1, "closing a shut menu says nothing")
	m.free()


func test_settings_and_controls_hand_off_without_resuming() -> void:
	var m := PauseMenu.new()
	m.setup(Theme.new())
	var got := []
	m.resumed.connect(func(): got.append("resumed"))
	m.settings_requested.connect(func(): got.append("settings"))
	m.controls_requested.connect(func(): got.append("controls"))
	m.look_requested.connect(func(): got.append("look"))
	m.quit_requested.connect(func(): got.append("quit"))
	for b in [m.settings_button, m.controls_button, m.look_button]:
		m.visible = true
		b.pressed.emit()
		check(not m.visible, "a hand-off hides the menu")
	m.quit_button.pressed.emit()
	check_eq(got, ["settings", "controls", "look", "quit"], "each button asks for its own thing, none resumes")
	m.free()


func test_title_is_the_world_in_capitals() -> void:
	var m := PauseMenu.new()
	m.setup(Theme.new())
	m.set_title("Ashgrove")
	check_eq(m.title_label.text, "ASHGROVE")
	m.set_title("")
	check_eq(m.title_label.text, "MENU")
	m.free()


func test_pop_in_is_quick_and_restrained() -> void:
	check(UiMotion.IN_SECONDS <= 0.2, "quick: never makes you wait to read it")
	check(UiMotion.FROM_SCALE >= 0.95 and UiMotion.FROM_SCALE < 1.0, "a small settle, no zoom")
	# Out of the tree (nothing drawn yet) a window arrives whole, never stuck clear.
	var c := Control.new()
	c.modulate.a = 0.3
	c.scale = Vector2(0.5, 0.5)
	check(UiMotion.pop_in(c) == null, "no tween off the tree")
	check_eq(c.modulate.a, 1.0)
	check_eq(c.scale, Vector2.ONE)
	c.free()


func test_wired_buttons_answer_a_press() -> void:
	var host := Control.new()
	var b := Button.new()
	host.add_child(b)
	var pressed := [0]
	UiMotion.wire_buttons(host, func(): pass, func(): pressed[0] += 1)
	b.pressed.emit()
	UiMotion.wire_buttons(host, func(): pass, func(): pressed[0] += 1)
	b.pressed.emit()
	check_eq(pressed[0], 2, "a press knocks, and a button is never wired twice")
	host.free()


func test_menu_sounds_are_short_and_quiet() -> void:
	for w in [Sfx.flap(true), Sfx.flap(false), Sfx.press()]:
		var data: PackedByteArray = w.data
		var secs := float(data.size()) / 2.0 / Sfx.RATE
		check(secs > 0.03 and secs <= 0.12, "short: %.3f s" % secs)
		var peak := 0
		for i in range(0, data.size(), 2):
			peak = maxi(peak, absi(data.decode_s16(i)))
		check(peak > 1000, "audible")
		check(peak < 32767 * 0.3, "quiet: peak %d" % peak)
	check(Sfx.flap(true).data != Sfx.flap(false).data, "open and close sound different")
