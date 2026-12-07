class_name TitleScreen
extends Control
## The front door (owner, 2026-12-06: "menus feel clunky, not like a polished game"). The old
## login was a dev form in a corner: a raw server field first, "A world built and run by AI.",
## and patch notes cut off at the bottom. Now:
##
##   ZOMBAI                                   +- WHAT'S NEW ---------------+
##   A fallen kingdom. The dead walk at night. | Week 02 - Made It to ...   |
##   +- leather ---------------+               | (the whole note, scrolls)  |
##   | Name / Password         |               |                            |
##   | [ Enter the world ]     |               +----------------------------+
##   | Settings        Quit    |
##   | Server 1.2.3.4 · Change |
##   +-------------------------+
##
## over the slow orbit of the world, with a soft shade down the left so the words read. The
## server address is tucked into one quiet line ("Change" opens the field), because almost
## everyone plays the official world. Keyboard first: the name field (or the password, when
## the name is remembered) has focus, Enter moves on and then enters the world.

signal enter_requested
signal settings_requested
signal quit_requested

const TAGLINE := "A fallen kingdom. The dead walk at night."
const COLUMN_WIDTH := 380.0
const NOTES_WIDTH := 400.0
const MARGIN := 64.0

var name_edit: LineEdit
var password_edit: LineEdit
var address_edit: LineEdit
var connect_button: Button
var status_label: Label
var server_label: Label
var change_server_button: Button
var notes: RichTextLabel
var notes_card: PanelContainer
var _server_box: VBoxContainer


func setup(theme_res: Theme, notes_bbcode: String) -> void:
	theme = theme_res
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# A soft shade down the left: the world shows through, the words read on any sky.
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(HudStyle.BAND, 0.62))
	grad.set_color(1, Color(HudStyle.BAND, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.6
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_top = 0.5
	col.anchor_bottom = 0.5
	col.offset_left = MARGIN
	col.offset_right = MARGIN + COLUMN_WIDTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 6)
	add_child(col)

	var mark := Label.new()
	mark.text = "ZombAi"
	HudStyle.title(mark, 70)
	(mark.get_theme_font("font") as FontVariation).spacing_glyph = 10
	mark.add_theme_color_override("font_shadow_color", HudStyle.SHADOW)
	mark.add_theme_constant_override("shadow_offset_x", 2)
	mark.add_theme_constant_override("shadow_offset_y", 3)
	col.add_child(mark)
	var tag := Label.new()
	tag.text = TAGLINE
	HudStyle.quiet_label(tag, 18, HudStyle.TEXT)
	col.add_child(tag)
	col.add_child(_gap(18))

	var panel := PanelContainer.new()
	col.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	name_edit = _field(box, "Name", "3 to 16 letters, numbers, or _")
	password_edit = _field(box, "Password", "New name? This sets your password.")
	password_edit.secret = true
	name_edit.text_submitted.connect(func(_t): password_edit.grab_focus())
	password_edit.text_submitted.connect(func(_t): enter_requested.emit())
	box.add_child(_gap(6))
	connect_button = Button.new()
	connect_button.text = "Enter the world"
	connect_button.custom_minimum_size = Vector2(0, 46)
	connect_button.add_theme_font_size_override("font_size", 19)
	# The one ready button on the screen takes the ember edge (art bible: ember is "ready").
	connect_button.add_theme_stylebox_override("normal", HudStyle.control_box(HudStyle.HIDE, Color(HudStyle.EMBER, 0.7)))
	connect_button.pressed.connect(func(): enter_requested.emit())
	box.add_child(connect_button)
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.visible = false
	box.add_child(status_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var settings := _flat(row, "Settings", func(): settings_requested.emit())
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quit := _flat(row, "Quit", func(): quit_requested.emit())
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	box.add_child(HSeparator.new())
	var srow := HBoxContainer.new()
	box.add_child(srow)
	server_label = Label.new()
	server_label.add_theme_font_size_override("font_size", 13)
	server_label.add_theme_color_override("font_color", HudStyle.TEXT_DIM)
	server_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	server_label.clip_text = true
	srow.add_child(server_label)
	change_server_button = _flat(srow, "Change", toggle_server)
	change_server_button.add_theme_font_size_override("font_size", 13)
	_server_box = VBoxContainer.new()
	_server_box.visible = false
	box.add_child(_server_box)
	address_edit = _field(_server_box, "Server", "host:port, or ws://host:port")
	address_edit.text_changed.connect(func(_t): _refresh_server())
	address_edit.text_submitted.connect(func(_t): toggle_server())

	# What's new: the whole patch note on its own card, right, never cut off.
	notes_card = PanelContainer.new()
	notes_card.anchor_left = 1.0
	notes_card.anchor_right = 1.0
	notes_card.anchor_bottom = 1.0
	notes_card.offset_left = -MARGIN - NOTES_WIDTH
	notes_card.offset_right = -MARGIN
	notes_card.offset_top = MARGIN
	notes_card.offset_bottom = -MARGIN
	add_child(notes_card)
	var nm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		nm.add_theme_constant_override("margin_" + side, 22)
	notes_card.add_child(nm)
	var nbox := VBoxContainer.new()
	nbox.add_theme_constant_override("separation", 10)
	nm.add_child(nbox)
	var nt := Label.new()
	nt.text = "What's new"
	HudStyle.title(nt, 20)
	nbox.add_child(nt)
	notes = RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes.text = notes_bbcode
	nbox.add_child(notes)


## Show or hide the server field (the quiet "Change" on the server line).
func toggle_server() -> void:
	_server_box.visible = not _server_box.visible
	change_server_button.text = "Done" if _server_box.visible else "Change"
	if _server_box.visible and address_edit.is_inside_tree():
		address_edit.grab_focus()
		address_edit.caret_column = address_edit.text.length()
	_refresh_server()


## Call after the address is filled in (saved, default or --address).
func _refresh_server() -> void:
	server_label.text = server_line(address_edit.text)


static func server_line(address: String) -> String:
	var a := address.strip_edges()
	return "Server  ·  %s" % (a if a != "" else "none set")


## Where the keyboard starts: the name, or the password when the name is remembered.
func focus_first() -> void:
	_refresh_server()
	if not is_visible_in_tree():
		return
	if name_edit.text.strip_edges() == "":
		name_edit.grab_focus()
	else:
		password_edit.grab_focus()


func set_status(text: String, is_error: bool) -> void:
	status_label.text = text
	status_label.visible = text != "" # no empty gap in the panel
	status_label.add_theme_color_override("font_color", HudStyle.SHORT if is_error else HudStyle.TEXT_DIM)


func _field(parent: Control, label_text: String, placeholder: String) -> LineEdit:
	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", HudStyle.TEXT_DIM)
	parent.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(0, 36)
	parent.add_child(e)
	return e


func _flat(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


static func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
