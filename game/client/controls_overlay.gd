class_name ControlsOverlay
extends PanelContainer
## The controls overlay (F1, or the "?" button top right): every key the game uses, drawn as
## keycaps, read live from the InputMap so a rebound key shows its new name. It replaces typing
## "/help" in chat (owner direction 1: chat is for talking). Opening it frees the cursor like
## any other window; F1, Esc or the Close button shut it.

signal closed

const WIDTH := 860.0 ## two columns, so the list fits a 720 p screen (owner, 2026-12-06)
const ACCENT := HudStyle.EMBER ## ember orange, as the workbench window
const DIM := HudStyle.TEXT_DIM

## The game's default key for every rebindable action. `install_input()` puts them in the
## InputMap; the overlay (and later the rebinding window) read the InputMap, never this table.
const DEFAULT_BINDS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E],
	"use_bandage": [KEY_H],
	"hand_1": [KEY_1],
	"hand_2": [KEY_2],
	"hand_3": [KEY_3],
	"hand_4": [KEY_4],
	"jump": [KEY_SPACE], ## owner, 2026-12-15: Space jumps (Jump)
	"dodge": [KEY_CTRL], ## the roll on its own key (it was Space until 2026-12-15)
	"crouch": [KEY_C], ## held (Crouch, protocol v28)
	"eat": [KEY_F],
	"place": [KEY_B],
	"repair": [KEY_R],
	"free_look": [KEY_ALT],
	"swap_shoulder": [KEY_V],
	"toggle_controls": [KEY_F1],
	"toggle_pack": [KEY_TAB, KEY_I], ## Tab, as players expect (owner, 2026-12-15); I still works
	"toggle_players": [KEY_O],
	"toggle_map": [KEY_M],
	"toggle_perf": [KEY_F3],
}
## The game's default mouse button for every rebindable mouse action (same rules as above).
## Left-click gathers the node under the reticle (action camera: "E or left-click") and swings
## anywhere else, light on a tap and heavy on a hold (AttackInput); right-click held raises
## your guard (GuardInput, protocol v18; it swung heavy before).
const DEFAULT_MOUSE := {
	"click_use": [MOUSE_BUTTON_LEFT],
	"block": [MOUSE_BUTTON_RIGHT],
}

## What the overlay lists, in order: [section title, [[what it does, keys], ...]].
## A key entry is an InputMap action name (shown as its first bound key), or "=Text" for a
## fixed input that isn't an action (the mouse, Enter, Esc).
const SECTIONS := [
	["Moving", [
		["Move", ["move_forward", "move_left", "move_back", "move_right"]],
		["Look around", ["=Mouse"]],
		["Free look (camera only)", ["free_look"]],
		["Jump", ["jump"]],
		["Crouch to sneak (hold)", ["crouch"]],
		["Swap shoulder", ["swap_shoulder"]],
		["Zoom the camera", ["=Wheel"]],
		["Lost? Return to Spawn Meadow (Esc menu)", ["=Esc"]],
	]],
	["Doing", [
		["Gather what you look at", ["interact", "click_use"]],
		["Swing (tap light, hold heavy)", ["click_use"]],
		["Block (hold; turn to face the blow)", ["block"]],
		["Take a weapon or tool in hand (again: put it away)", ["hand_1", "hand_2", "hand_3", "hand_4"]],
		["Dodge roll (the way you move, or back)", ["dodge"]],
		["Use the workbench", ["interact"]],
		["Put on a bandage", ["use_bandage"]],
		["Eat (cook raw meat with E at a lit campfire)", ["eat"]],
		["In your pack: eat, drink, hold or put down what you click", ["=Right click"]],
		["Hold up a campfire or workbench, or build with a hammer (wheel: next piece)", ["place"]],
		["Set it down, put it away", ["click_use", "block"]],
		["Open your door; in build mode, take a piece down", ["interact"]],
		["In build mode, mend a battered piece or build it up in stone", ["repair"]],
	]],
	["Talking and menus", [
		["Chat", ["=Enter"]],
		["Your pack", ["toggle_pack"]],
		["Who is online", ["toggle_players"]],
		["The map", ["toggle_map"]],
		["The menu, or close a window", ["=Esc"]],
		["This list", ["toggle_controls"]],
		["Frame rate and draw stats", ["toggle_perf"]],
	]],
]

var _keys_box: HBoxContainer


## Adds every default binding to the InputMap (once; existing actions keep their keys).
static func install_input() -> void:
	for action in DEFAULT_BINDS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in DEFAULT_BINDS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in DEFAULT_MOUSE:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for b in DEFAULT_MOUSE[action]:
			var mb := InputEventMouseButton.new()
			mb.button_index = b
			InputMap.action_add_event(action, mb)


## The name of the first key bound to `action` ("W", "Alt", "F1"), "=Text" entries as their
## text, and "?" for an action with no key (so a broken binding shows, not vanishes).
static func key_text(entry: String) -> String:
	if entry.begins_with("="):
		return entry.substr(1)
	if not InputMap.has_action(entry):
		return "?"
	for ev in InputMap.action_get_events(entry):
		if ev is InputEventKey:
			var code: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
			var s := OS.get_keycode_string(code)
			if s != "":
				return s
		elif ev is InputEventMouseButton:
			return mouse_text(ev.button_index)
	return "?"


## A mouse button's name on a keycap: "Left click", "Right click", "Middle click", "Mouse 4".
static func mouse_text(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return "Left click"
		MOUSE_BUTTON_RIGHT:
			return "Right click"
		MOUSE_BUTTON_MIDDLE:
			return "Middle click"
	return "Mouse %d" % button


## Every row as [section, what it does, [key names]], in display order (unit tested).
static func rows() -> Array:
	var out: Array = []
	for section in SECTIONS:
		for row in section[1]:
			var keys: Array = []
			for k in row[1]:
				keys.append(key_text(k))
			out.append([section[0], row[0], keys])
	return out


## Every InputMap action the overlay shows (so a test can check each one is bound).
static func listed_actions() -> Array:
	var out: Array = []
	for section in SECTIONS:
		for row in section[1]:
			for k in row[1]:
				if not str(k).begins_with("=") and not out.has(k):
					out.append(k)
	return out


## The one-line hint in the top-right corner while you play.
static func corner_hint() -> String:
	return "%s controls  ·  Esc menu" % key_text("toggle_controls")


func setup(theme_res: Theme) -> void:
	theme = theme_res
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = -200
	offset_bottom = 200
	grow_vertical = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", HudStyle.panel()) # the satchel leather every window shares (art bible section 9)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 18) # clear of the stitching
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var title := Label.new()
	title.text = "Controls"
	HudStyle.title(title, 21)
	box.add_child(title)
	_keys_box = HBoxContainer.new()
	_keys_box.add_theme_constant_override("separation", 36)
	box.add_child(_keys_box)
	var foot := HBoxContainer.new()
	box.add_child(foot)
	var note := Label.new()
	note.text = "Key rebinding is coming to Settings."
	note.modulate = DIM
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	var done := Button.new()
	done.text = "Close"
	done.pressed.connect(close)
	foot.add_child(done)
	_fill()


## Rebuilds the rows from the InputMap (called on every open, so rebinds show at once), in two
## columns: whole sections, balanced by rows (`columns_for`).
func _fill() -> void:
	for c in _keys_box.get_children():
		_keys_box.remove_child(c)
		c.queue_free()
	var cols: Array = []
	for i in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_keys_box.add_child(col)
		cols.append(col)
	var where := columns_for(rows())
	var last_section := ""
	for r in rows():
		var col: VBoxContainer = cols[int(where[r[0]])]
		if r[0] != last_section:
			last_section = r[0]
			var head := Label.new()
			head.text = last_section
			head.add_theme_color_override("font_color", HudStyle.BRASS)
			if col.get_child_count() > 0:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(0, 8)
				col.add_child(gap)
			col.add_child(head)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		col.add_child(line)
		var what := Label.new()
		what.text = r[1]
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		for k in r[2]:
			line.add_child(_keycap(k))


## Which column (0 or 1) each section goes in: in order, each to the shorter column so far, so
## the two come out about the same height and a section is never split.
static func columns_for(all_rows: Array) -> Dictionary:
	var sizes := {}
	var order: Array = []
	for r in all_rows:
		if not sizes.has(r[0]):
			sizes[r[0]] = 0
			order.append(r[0])
		sizes[r[0]] += 1
	var heights := [0, 0]
	var out := {}
	for sec in order:
		var c := 0 if heights[0] <= heights[1] else 1
		out[sec] = c
		heights[c] += int(sizes[sec]) + 1
	return out


## One key drawn as a small keycap: a dark rounded box with a lighter bottom edge.
func _keycap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = HudStyle.CONTROL
	sb.border_color = HudStyle.PANEL_EDGE
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	cap.add_theme_stylebox_override("panel", sb)
	cap.custom_minimum_size = Vector2(30, 0)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(l)
	return cap


func open() -> void:
	_fill()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()
