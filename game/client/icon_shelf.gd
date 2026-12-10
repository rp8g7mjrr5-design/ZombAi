class_name IconShelf
extends RefCounted
## The client's item icons, drawn ahead of time so the first "+2 Ash wood" toast never hitches.
##
## World's `ItemIcons` draws each icon in plain maths on an `Image`: about 20 ms at 32 px and
## up to about 130 ms at 44 px, too slow to do in the frame a toast first needs it. So the
## client draws every icon it uses (every item in `Inventory.ITEM_ORDER`, at each size in
## `SIZES`) ahead, from the moment the game starts, while you are still on the login screen.
##
## It draws on the main thread, a few pixel rows at a time: `pump()` runs from the client's
## `_process` and stops once its slice of the frame (`FRAME_USEC`) is spent, so no frame waits
## on a whole icon. It used to draw on a background thread, and that thread stalled for 30 s
## and then crashed the unit test process with signal 11 (main went red three times on
## 2026-12-10; one crash caught locally too). The thread is gone, so the crash can't reach
## a player at the login screen. Drawing everything takes about 3 s of work, spread over the
## first several seconds of frames.
##
## `texture()` never returns null and never waits: if the shelf hasn't reached an icon yet it
## draws that one icon now (through `ItemIcons.texture`, world's cache), so the worst case is
## the old behaviour.

const TOAST_SIZE := 32 ## the icon beside a gather or craft toast
const ROW_SIZE := 32 ## a recipe's product in the workbench window (same as a toast: one drawing)
const PART_SIZE := 18 ## each part ("Ash wood 2/3") in the workbench window
const SLOT_SIZE := 44 ## a slot in the pack window (I)
const SIZES := [TOAST_SIZE, PART_SIZE, SLOT_SIZE] ## every distinct size above
const FRAME_USEC := 3000 ## how much of a frame `pump()` may spend drawing ahead (3 ms of 16)

var _running := false ## start() was called and finish() wasn't
var _images := {} ## "item@size" -> Image, finished drawings
var _textures := {} ## "item@size" -> ImageTexture
var _wanted: Array = [] ## what is left to draw, in order (filled by start)
# The icon being drawn now, a band of rows at a time.
var _img: Image
var _ss: Array = []
var _row := 0


## Every [item, size] the client draws ahead, in the order it draws them (toast size first,
## because a gather toast is the first icon most players see).
static func wanted() -> Array:
	var out: Array = []
	for size in SIZES:
		for item in Inventory.ITEM_ORDER:
			out.append([item, size])
	return out


static func key(item: String, size: int) -> String:
	return "%s@%d" % [item, size]


## Starts drawing every wanted icon ahead, a slice per `pump()`. Calling it twice does nothing.
func start() -> void:
	if _running:
		return
	_running = true
	_wanted = wanted()


## Draws every wanted icon right here, all at once (tests and headless tools).
func draw_all_now() -> void:
	for w in wanted():
		var k := key(w[0], w[1])
		if not _images.has(k):
			_images[k] = ItemIcons.image(str(w[0]), int(w[1]))


## Stops drawing ahead (what is drawn stays; `texture()` draws the rest on demand). Safe twice.
func finish() -> void:
	_running = false
	_wanted.clear()
	_img = null
	_ss = []


## True while there are icons left to draw ahead.
func drawing() -> bool:
	return _running and not _wanted.is_empty()


## Draws ahead for about `budget_usec` microseconds, a pixel row at a time, and returns how
## many icons it finished. Call it once a frame; it does nothing before `start()` or once
## everything is drawn. A row is the smallest step (under 4 ms even at 44 px on a slow CPU).
func pump(budget_usec: int = FRAME_USEC) -> int:
	if not drawing():
		return 0
	var until := Time.get_ticks_usec() + budget_usec
	var done := 0
	while not _wanted.is_empty():
		var w: Array = _wanted[0]
		var k := key(w[0], w[1])
		if _images.has(k): # drawn already (draw_all_now)
			_wanted.pop_front()
			_img = null
			continue
		if _img == null:
			var size := int(w[1])
			_img = Image.create(size, size, false, Image.FORMAT_RGBA8)
			_ss = ItemIcons.prepared(str(w[0]))
			_row = 0
		ItemIcons.rasterise_rows(_ss, _img, _row, _row + 1)
		_row += 1
		if _row >= _img.get_height():
			_images[k] = _img
			_img = null
			_ss = []
			_wanted.pop_front()
			done += 1
		if Time.get_ticks_usec() >= until:
			break
	return done


## How many of the wanted icons are drawn so far.
func ready_count() -> int:
	return _images.size()


func is_ready(item: String, size: int) -> bool:
	var k := key(item, size)
	return _textures.has(k) or _images.has(k)


## The icon for `item` at `size` px, never null. Unknown items get world's cloth bundle.
func texture(item: String, size: int) -> Texture2D:
	var k := key(item, size)
	if _textures.has(k):
		return _textures[k]
	var img: Image = _images.get(k)
	if img == null:
		return ItemIcons.texture(item, size)
	var tex := ImageTexture.create_from_image(img)
	_textures[k] = tex
	return tex
