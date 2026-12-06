class_name UiMotion
extends RefCounted
## How a window arrives (owner, 2026-12-06: "menus feel clunky, not like a polished game").
## Every window used to blink on in one frame. Now it eases in: a quick fade from clear with
## a small settle from 97% size, about 140 ms, so it reads as a satchel flap opening, not a
## page cut. Closing stays instant (an action game gives your hands back at once), and the
## close is heard instead (Sfx.flap). Restrained on purpose (art bible section 10): no bounce,
## no slide across the screen, nothing that makes you wait to read it.
##
## Pure helpers, unit tested in tests/unit/test_client_ui_motion.gd.

const IN_SECONDS := 0.14
const FROM_SCALE := 0.97


## Ease `c` in from clear (and from FROM_SCALE about its centre when `grow`). Safe to call
## again while a previous ease runs: the newest one wins.
static func pop_in(c: Control, grow := true) -> Variant:
	if c.has_meta("ui_motion_tween"):
		var old = c.get_meta("ui_motion_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if not c.is_inside_tree():
		c.modulate.a = 1.0 # nothing to draw yet: arrive whole
		c.scale = Vector2.ONE
		return null
	c.modulate.a = 0.0
	if grow:
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(FROM_SCALE, FROM_SCALE)
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, IN_SECONDS)
	if grow:
		tw.tween_property(c, "scale", Vector2.ONE, IN_SECONDS)
	c.set_meta("ui_motion_tween", tw)
	return tw


## Ease `c` in every time it is shown. `grow` false for a window that covers the whole screen
## (the map's dimmed sheet), where a scale would show its edges.
static func watch(c: Control, grow := true) -> void:
	c.visibility_changed.connect(func():
		if c.visible and c.is_inside_tree():
			pop_in(c, grow)
		elif not c.visible:
			# A window hidden mid-ease must come back whole next time, never stuck half clear.
			c.modulate.a = 1.0
			c.scale = Vector2.ONE)


## Every button under `root`, now and later, ticks softly under the pointer (or keyboard
## focus) and knocks when pressed, so a press always answers within a frame (design bible,
## "Fun comes first": every action answers within about 100 ms).
static func wire_buttons(root: Node, hover: Callable, press: Callable) -> void:
	for b in root.find_children("*", "BaseButton", true, false):
		_wire(b, hover, press)
	if root.is_inside_tree():
		root.get_tree().node_added.connect(func(n: Node):
			if n is BaseButton and root.is_ancestor_of(n):
				_wire(n, hover, press))


static func _wire(b: BaseButton, hover: Callable, press: Callable) -> void:
	if b.has_meta("ui_motion_wired"):
		return
	b.set_meta("ui_motion_wired", true)
	b.mouse_entered.connect(func():
		if not b.disabled and b.is_visible_in_tree():
			hover.call())
	b.focus_entered.connect(func():
		# Keyboard focus moving between buttons ticks too; a mouse press also takes focus, so
		# only a focus change the mouse did not cause makes the sound.
		if not b.disabled and not b.get_global_rect().has_point(b.get_global_mouse_position()):
			hover.call())
	b.pressed.connect(func(): press.call())
