class_name ShoreCover
extends CanvasLayer
## "Washing ashore": a plain dark screen over the few seconds the client builds a big world
## (an island server's s2c_world, about 6 s for 3 km), so joining never looks like a freeze or
## a crash. Drawn once before the build starts (RenderingServer.force_draw: the build holds the
## main thread), then held over the new world's first draw and faded out over the first
## moments on the new ground.
##
## The hold: the first frame that draws a new island is a long one (every shader and buffer
## the island brings, about 2 s in software GL; builder note 2026-12-15 first-draw), and the
## frame before it carries the whole build in its delta. Fading by raw delta, the cover was
## gone in one step before the world had drawn, so you watched a frozen "Washing ashore" and
## then the island popped in with no fade at all. Now the cover stays full until the world
## has drawn (HOLD_FRAMES), and the fade steps at most MAX_STEP a frame, so it always plays.
## Grounded and quiet (art bible 0, 11): no spinner, no tip text, one line in the HUD's colours.

const TEXT := "Washing ashore"
const FADE := 0.6 ## seconds to fade out once the world is built
## Frames the cover stays full after `done()`: the one whose delta is the build, and the one
## that draws the new world for the first time (its shaders and buffers).
const HOLD_FRAMES := 2
## The longest step the fade takes in one frame (s), so a hitch never skips the fade.
const MAX_STEP := 0.1

var _bg: ColorRect
var _label: Label
var _fading := 0.0
var _hold := 0 ## frames left before the fade starts


func _init() -> void:
	layer = 50
	name = "ShoreCover"
	_bg = ColorRect.new()
	_bg.color = Color(0.06, 0.07, 0.08) # the sea at night, nearly black
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_label = HudStyle.quiet_label(Label.new(), 22, HudStyle.TEXT_DIM)
	_label.text = TEXT
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.add_child(_label)
	visible = false


## Shows the cover and draws one frame now, before a long build on the main thread.
func show_now() -> void:
	_fading = 0.0
	_hold = 0
	_bg.modulate.a = 1.0
	visible = true
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(true, 0.0)


## Starts the fade out.
func done() -> void:
	if visible:
		_fading = FADE
		_hold = HOLD_FRAMES


func _process(delta: float) -> void:
	if _fading <= 0.0:
		return
	if _hold > 0:
		_hold -= 1
		return
	_fading = maxf(0.0, _fading - minf(delta, MAX_STEP))
	_bg.modulate.a = _fading / FADE
	if _fading <= 0.0:
		visible = false


func is_covering() -> bool:
	return visible
