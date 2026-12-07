class_name PauseMenu
extends Control
## The Esc menu while you play (owner, 2026-12-06: menus should feel like a finished game).
## Esc used to open the settings sliders, with the trip home and the appearance button mixed
## in and no way to resume or quit. Now Esc opens this: a short stack of big buttons over a
## dimmed world, Resume first and focused, so Esc, Enter or a click puts you straight back.
## Settings and Controls open their own windows and come back here when closed (client.gd).
##
## The world never stops (other players, the Zombai, the clock), so the menu says so instead
## of claiming the game is paused.

signal resumed
signal settings_requested
signal controls_requested
signal look_requested
## "Return to Spawn Meadow" was pressed and `home` let it through.
signal home_requested
signal quit_requested

const SUBTITLE := "The world keeps going while this is open."
const WIDTH := 360.0
const BUTTON_HEIGHT := 42.0
const BUTTON_FONT := 18

var home := SpawnReturn.new()
var title_label: Label
var panel: PanelContainer
var resume_button: Button
var settings_button: Button
var controls_button: Button
var look_button: Button
var home_button: Button
var quit_button: Button
var _backdrop: ColorRect


func setup(theme_res: Theme) -> void:
	theme = theme_res
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.03, 0.02, 0.02, 0.45)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -WIDTH * 0.5
	panel.offset_right = WIDTH * 0.5
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	title_label = Label.new()
	title_label.text = "Menu"
	HudStyle.title(title_label, 26)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title_label)
	var sub := Label.new()
	sub.text = SUBTITLE
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HudStyle.TEXT_DIM)
	box.add_child(sub)
	box.add_child(_gap(8))

	resume_button = _button(box, "Resume", func(): close())
	settings_button = _button(box, "Settings", func(): _hand_off(settings_requested))
	controls_button = _button(box, "Controls", func(): _hand_off(controls_requested))
	look_button = _button(box, "Change appearance", func(): _hand_off(look_requested))
	look_button.tooltip_text = "Your build, face, hair, beard and clothes. Everyone sees the change."
	home_button = _button(box, SpawnReturn.LABEL, _on_home)
	home_button.tooltip_text = SpawnReturn.TOOLTIP
	box.add_child(_gap(6))
	var rule := HSeparator.new()
	box.add_child(rule)
	box.add_child(_gap(2))
	quit_button = _button(box, "Quit to desktop", func(): quit_requested.emit())
	var hint := Label.new()
	hint.text = "Esc to resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", HudStyle.TEXT_DIM)
	box.add_child(_gap(4))
	box.add_child(hint)


func set_title(world_name: String) -> void:
	title_label.text = HudStyle.title_case(world_name if world_name != "" else "Menu")


func open() -> void:
	refresh_home(Time.get_ticks_msec())
	visible = true
	# The panel settles in while the dim fades up (UiMotion); Resume holds the keyboard focus,
	# so arrow keys and Enter work the menu without the mouse.
	UiMotion.pop_in(panel)
	UiMotion.pop_in(_backdrop, false)
	resume_button.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	visible = false
	resumed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## Hide without the `resumed` signal: another window (Settings, Controls) takes over and
## brings the menu back when it closes.
func _hand_off(sig: Signal) -> void:
	visible = false
	sig.emit()


## A new session: the trip home starts ready (the server keeps its own cooldown).
func reset() -> void:
	visible = false
	home.reset()
	refresh_home(Time.get_ticks_msec())


## Redraws the trip home's countdown; client.gd calls it every frame while the menu is open.
func refresh_home(now_ms: int) -> void:
	home_button.text = home.label(now_ms)
	home_button.disabled = not home.enabled(now_ms)


func _on_home() -> void:
	if home.ask(Time.get_ticks_msec()):
		refresh_home(Time.get_ticks_msec())
		home_requested.emit()


func _button(parent: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	b.add_theme_font_size_override("font_size", BUTTON_FONT)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


static func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
