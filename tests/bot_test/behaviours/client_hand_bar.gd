extends "res://tests/bot_test/bot_behaviour.gd"
## Client: the hand bar on screen (HandBarView) on a real server, over protocol v19. Each bot
## runs the real view on its own s2c_hands and s2c_inventory, exactly as the client feeds it,
## and checks, network-visible only:
## - the four slots on screen are always the server's last bar, and the marked slot is the
##   server's held slot (none for bare hands);
## - the bar is on screen exactly when something is on it;
## - an item marked carried is one the server's pack holds;
## - when the server's held slot changes to a slot (gameplay_hand_bar's bot _5 presses 1 to 4),
##   that slot glows the moment the answer lands;
## - after the reconnect the view starts again from the saved bar;
## - when the held item changes, the traveller's body draws it (AvatarAnimator.draw, as
##   Client._take_in_hand does): the hand reaches the hip before the item swaps, and the swap
##   comes within AvatarClips.DRAW_SWAP of the press, never later (counted in "draws").
## No text and no procgen: the view's icons are not drawn here (no IconShelf), only its state.

const ViewScript := preload("res://client/hand_bar_view.gd")

var _v: Control
var _pack := {}
var bars := 0
var glows := 0
var shown_checks := 0
var draws := 0
var _anim := AvatarAnimator.new() ## this bot's body, as the client animates it


func setup(net: Node) -> void:
	net.hands_changed.connect(_on_hands)
	net.inventory_changed.connect(_on_inventory)


func on_login(_reconnect: bool, character: Dictionary) -> void:
	if _v == null:
		_v = ViewScript.new()
		_v.setup(Theme.new())
	else:
		_v.hide_all() # as the client does on disconnect
	var inv: Variant = character.get("inventory", {})
	_pack = inv if inv is Dictionary else {}
	_v.set_pack(_pack)


func _on_inventory(items: Dictionary) -> void:
	_pack = items
	if _v != null:
		_v.set_pack(items)


func _on_hands(slots: PackedStringArray, held: int) -> void:
	if _v == null:
		return
	bars += 1
	var before: Dictionary = _v.bar.duplicate(true)
	var lit: int = _v.show_bar({"slots": Array(slots), "held": held})
	var looks: Array = ViewScript.looks(_v.bar, _pack)
	for i in looks.size():
		var s: Dictionary = looks[i]
		if str(s.item) != str(slots[i]):
			fail("slot %d shows %s, the server says %s" % [i + 1, s.item, slots[i]])
		if bool(s.held) != (i == held):
			fail("slot %d marked %s, the server holds %d" % [i + 1, s.held, held])
		if bool(s.carried) and int(_pack.get(str(s.item), 0)) <= 0:
			fail("%s shown as carried, the pack has none" % s.item)
	var any := false
	for s in slots:
		any = any or str(s) != ""
	if _v.visible != any:
		fail("the bar is %s with %s on it" % ["shown" if _v.visible else "hidden", slots])
	shown_checks += 1
	if not before.is_empty() and int(before.get("held", -1)) != held and held >= 0:
		if lit != held or _v.glow() <= 0.0:
			fail("took slot %d in hand but it didn't light (lit %d)" % [held + 1, lit])
		else:
			glows += 1
		var was := str(before.slots[int(before.held)]) if int(before.get("held", -1)) >= 0 else ""
		if was != str(slots[held]):
			_check_draw()


## The draw the client plays on this change: the swap waits for the hip, then comes on time.
func _check_draw() -> void:
	if not _anim.draw():
		fail("an idle body refused to draw (action %s, body %s)" % [_anim.action, _anim.body])
		return
	if _anim.swap_due():
		fail("the item swapped before the hand reached the hip")
	var t := 0.0
	while not _anim.swap_due() and t < 1.0:
		_anim.step(1.0 / 60.0, {"pos": Vector3.ZERO})
		t += 1.0 / 60.0
	if t > AvatarClips.DRAW_SWAP + 0.05:
		fail("the drawn item showed %.2f s after the press" % t)
	else:
		draws += 1


func on_play(delta: float) -> void:
	if _v != null:
		_v.step(delta)


func on_finish() -> void:
	stat("bars", bars)
	stat("glows", glows)
	stat("shown_checks", shown_checks)
	stat("draws", draws)
	if _v != null:
		_v.free()
