extends TestCase
## The front door (TitleScreen, owner 2026-12-06): sign-in first, the server tucked away,
## the patch note whole, and Enter walks you through it.


func _screen() -> TitleScreen:
	var t := TitleScreen.new()
	t.setup(Theme.new(), "[b]Week 02[/b]\nNotes.")
	return t


func test_server_is_one_quiet_line_until_asked() -> void:
	var t := _screen()
	t.address_edit.text = "zombai.example:443"
	t._refresh_server()
	check_eq(t.server_label.text, "Server  ·  zombai.example:443")
	check(not t.address_edit.is_visible_in_tree() or not t.address_edit.get_parent().visible, "the field starts hidden")
	t.toggle_server()
	check(t.address_edit.get_parent().visible, "Change opens it")
	check_eq(t.change_server_button.text, "Done")
	t.toggle_server()
	check(not t.address_edit.get_parent().visible, "and Done tucks it away")
	check_eq(TitleScreen.server_line(" "), "Server  ·  none set")
	t.free()


func test_enter_and_buttons_say_what_they_want() -> void:
	var t := _screen()
	var got := []
	t.enter_requested.connect(func(): got.append("enter"))
	t.settings_requested.connect(func(): got.append("settings"))
	t.quit_requested.connect(func(): got.append("quit"))
	t.password_edit.text_submitted.emit("pw")
	t.connect_button.pressed.emit()
	check_eq(got, ["enter", "enter"], "Enter in the password and the button both enter")
	t.free()


func test_no_old_dev_words() -> void:
	var t := _screen()
	var words := []
	for l in t.find_children("*", "Label", true, false):
		words.append((l as Label).text)
	var all := " ".join(words)
	check(not all.contains("built and run by AI"), all)
	check(t.notes.text.contains("Week 02"), "the patch note is shown whole")
	t.free()


func test_status_colours_are_calm() -> void:
	var t := _screen()
	t.set_status("Could not reach the server.", true)
	check_eq(t.status_label.get_theme_color("font_color"), HudStyle.SHORT)
	t.set_status("Connecting...", false)
	check_eq(t.status_label.get_theme_color("font_color"), HudStyle.TEXT_DIM)
	t.free()
