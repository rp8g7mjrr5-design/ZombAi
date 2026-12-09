class_name ChestWindow
extends PanelContainer
## Your chest (Building 4b), opened with E beside it: your pack on the left, the chest on the
## right, one row a stack. Click a row and the whole stack moves across (c2s_chest "put" or
## "take"); the server answers with s2c_chest and your pack (s2c_inventory), and both sides
## redraw from those. Tools and weapons stay in your pack and show dimmed. E, Esc or Close
## shut it (c2s_chest "close"), and so does walking away.
##
## The texts and rows are static functions, so unit tests check them without a window.

signal move_requested(op: String, item: String, n: int)
signal closed

const WIDTH := 620.0
const HALF_HEIGHT := 210.0
const LIST_HEIGHT := 300.0
const DIM := HudStyle.TEXT_DIM

var chest_id := -1
var items := {} ## what the chest holds (s2c_chest)
var pack := {} ## your pack (s2c_inventory)
var _pack_list: VBoxContainer
var _chest_list: VBoxContainer
var _chest_head: Label


## Rows for one side: [{item, n, text, ok}] in the pack's item order; `ok` false for what
## can't go in a chest (only on the pack side).
static func rows(inv: Dictionary, pack_side: bool) -> Array:
	var out: Array = []
	for item in Inventory.held(inv):
		var n := Inventory.count(inv, item)
		out.append({"item": item, "n": n, "text": "%s  ×%d" % [Inventory.label(item).capitalize(), n],
			"ok": BuildPieces.chest_takes(item) or not pack_side})
	return out


## "Chest  7 of 20" (stacks used of CHEST_SLOTS).
static func head_text(chest_items: Dictionary) -> String:
	return "Chest  %d of %d" % [BuildPieces.chest_slots(chest_items), BuildPieces.CHEST_SLOTS]


func setup(theme_res: Theme) -> void:
	theme = theme_res
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = -HALF_HEIGHT
	offset_bottom = HALF_HEIGHT
	add_theme_stylebox_override("panel", HudStyle.panel())
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	box.add_child(cols)
	var left := _column(cols, "Your pack")
	_pack_list = left[1]
	var right := _column(cols, head_text({}))
	_chest_head = right[0]
	_chest_list = right[1]
	var hint := Label.new()
	hint.text = "Click a stack to move it across."
	hint.add_theme_color_override("font_color", DIM)
	hint.add_theme_font_size_override("font_size", 13)
	box.add_child(hint)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(foot)
	var done := Button.new()
	done.text = "Close"
	done.focus_mode = Control.FOCUS_NONE
	done.pressed.connect(close)
	foot.add_child(done)


func _column(parent: Control, title_text: String) -> Array:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	parent.add_child(col)
	var title := Label.new()
	title.text = title_text
	HudStyle.title(title, 19)
	col.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, LIST_HEIGHT)
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	return [title, list]


## s2c_chest: the chest you have open, and what it holds (-1: it shut).
func on_chest(id: int, held: Dictionary) -> void:
	if id < 0:
		_hide()
		return
	chest_id = id
	items = Inventory.normalize(held)
	visible = true
	_rebuild()


## s2c_inventory while open.
func on_pack(inv: Dictionary) -> void:
	pack = inv
	if visible:
		_rebuild()


func _rebuild() -> void:
	if _pack_list == null:
		return
	_chest_head.text = head_text(items)
	_fill(_pack_list, rows(pack, true), "put")
	_fill(_chest_list, rows(items, false), "take")


func _fill(list: VBoxContainer, rs: Array, op: String) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	if rs.is_empty():
		var none := Label.new()
		none.text = "Empty"
		none.add_theme_color_override("font_color", DIM)
		list.add_child(none)
		return
	for r in rs:
		var b := Button.new()
		b.text = str(r.text)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not bool(r.ok)
		var item: String = r.item
		var n: int = r.n
		b.pressed.connect(func(): move_requested.emit(op, item, n))
		list.add_child(b)


## The rows on screen as text, for tests: [pack rows, chest rows].
func shown() -> Array:
	var out: Array = [[], []]
	for i in 2:
		for c in ([_pack_list, _chest_list][i] as VBoxContainer).get_children():
			if c is Button:
				out[i].append(str(c.text))
	return out


func _hide() -> void:
	visible = false
	chest_id = -1


func close() -> void:
	if not visible:
		return
	_hide()
	closed.emit()
