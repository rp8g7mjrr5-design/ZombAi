class_name HandBarView
extends Control
## The hand bar on screen (client's "Basics 2: the hand bar on screen", after gameplay's
## Combat 3, protocol v19): four quiet slots at the bottom edge, just right of the health bar,
## showing what is on keys 1 to 4 and which one is in your hand.
##
## - **No words.** The slots hold icons only (no key numbers, no item names): a fight never
##   puts text on screen (design bible direction 10). The order left to right is keys 1 to 4,
##   and the controls overlay (F1) names the keys.
## - **The held slot is marked** with the one accent, a thin ember rim on a slightly lighter
##   pocket (art bible section 9: ember means "yours, ready"). Bare hands mark nothing.
## - **It answers the press.** A key press, a new item landing on the bar, or a slot you set
##   from the pack gives that slot a short soft glow (PULSE_SECONDS) and wakes the bar to full
##   strength; after HOLD_SECONDS it settles back to REST_ALPHA, so it stays readable without
##   sitting loud over the world. Open the pack and it is at full strength, ready to fill.
## - **An item you no longer carry** (eaten by a craft, lost in a sack) stays faint on its slot
##   until it comes back (HandBar: a slot names an item, it doesn't hold it).
## - **Nothing on the bar, no bar:** a fresh traveller with bare hands and no tools sees none,
##   and the first club made appears in its slot with the glow.
##
## - **A cracked item shows it** (Combat 4, Wear): at Wear.CRACKED_AT of its life left, its slot
##   gets a dark split across the icon (crack_lines), and the client plays one dry crack
##   (Sfx.crack) the moment it gets there, so a break is never a surprise. No numbers, no words.
##
## Filling it: with the pack (I) open, hover a weapon or tool and press 1 to 4, or drag it onto a
## slot (PackWindow.hand_set_requested -> c2s_hand_set). The server's s2c_hands has the last word.
##
## Static helpers (layout, hit test, what each slot shows, which slot changed, the fade) are
## unit tested (`tests/unit/test_client_hand_bar_view.gd`); the node only draws.

const SLOT := 40.0 ## px, one slot
const GAP := 6.0
const ICON := IconShelf.TOAST_SIZE ## 32 px: the toast icons, drawn ahead by IconShelf
const WIDTH := SLOT * HandBar.SLOTS + GAP * (HandBar.SLOTS - 1)
const HEIGHT := SLOT
const HOLD_SECONDS := 3.0 ## full strength this long after the last change...
const FADE_SECONDS := 0.8 ## ...then it settles over this...
const REST_ALPHA := 0.5 ## ...to this
const PULSE_SECONDS := 0.3 ## the glow on a slot that just changed
const PULSE_ALPHA := 0.32
const MISSING_ALPHA := 0.3 ## an item on a slot you no longer carry
const RIM := 2.0 ## px, the held slot's ember rim
const CRACK := Color(0.09, 0.07, 0.06, 0.9) ## the split across a cracked item: soot, not a warning red
const CRACK_EDGE := Color(0.78, 0.72, 0.62, 0.55) ## its pale lip, so it reads on a dark icon too
const CRACK_WIDTH := 2.0

const POCKET := HudStyle.PANEL
const POCKET_HELD := HudStyle.CONTROL_HOVER
const EDGE := HudStyle.PANEL_EDGE
const HELD_EDGE := HudStyle.EMBER
const GLOW := HudStyle.GLOW

var icons: IconShelf ## null in the bot test: slots draw empty pockets, the state is the same
var bar := {} ## the HandBar on screen ({} until the server tells it)
var pack := {} ## your pack, to tell carried items from faint ones
var pack_open := false ## the pack window is up: full strength, ready to be filled
var wear := {} ## {item: fraction of life left} (Wear.from_wire); a missing item is new
var pulse_slot := -1
var _since_change := INF
var _since_pulse := INF


## Slot `i`'s rectangle inside the bar.
static func slot_rect(i: int) -> Rect2:
	return Rect2(Vector2(i * (SLOT + GAP), 0.0), Vector2(SLOT, SLOT))


## The slot under `local` (bar px), or -1. The gaps belong to the nearer slot, so a drag let go
## between two pockets still lands.
static func slot_at(local: Vector2) -> int:
	if local.y < -GAP or local.y > SLOT + GAP or local.x < -GAP or local.x > WIDTH + GAP:
		return -1
	return clampi(int(floor((local.x + GAP * 0.5) / (SLOT + GAP))), 0, HandBar.SLOTS - 1)


## What each slot shows: [{item, held, carried, cracked}] for the four slots (item "" for an
## empty one). `cracked`: you carry it and it is near breaking (Wear.cracked).
static func looks(b: Dictionary, inv: Dictionary, w: Dictionary = {}) -> Array:
	var out: Array = []
	var n := HandBar.normalize(b) if not b.is_empty() else HandBar.empty()
	for i in HandBar.SLOTS:
		var item := str(n.slots[i])
		var carried := item != "" and Inventory.count(inv, item) > 0
		out.append({"item": item, "held": int(n.held) == i, "carried": carried,
			"cracked": carried and Wear.cracked(float(w.get(item, 1.0)))})
	return out


## Items that went cracked between wear `old` and `new` (each gets one crack sound). A first
## wear message (`old` unknown, at login) cracks nothing: logging in is not news.
static func newly_cracked(old: Dictionary, new: Dictionary) -> Array:
	var out: Array = []
	for item in new:
		if Wear.cracked(float(new[item])) and not Wear.cracked(float(old.get(item, 1.0))):
			out.append(str(item))
	out.sort()
	return out


## The split drawn over a cracked item in slot rectangle `r`: a jagged line from the top edge
## down across the icon, the same for every slot (a mark, not decoration).
static func crack_lines(r: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for f in [Vector2(0.62, 0.14), Vector2(0.50, 0.36), Vector2(0.58, 0.50), Vector2(0.43, 0.70), Vector2(0.48, 0.86)]:
		pts.append(r.position + r.size * f)
	return pts


## Whether the bar has anything on it to show.
static func has_items(b: Dictionary) -> bool:
	if b.is_empty():
		return false
	for s in b.get("slots", []):
		if str(s) != "":
			return true
	return false


## The slot to glow going from bar `old` to `new`: the newly held slot when the hand changed,
## else the first slot whose item changed, else -1 (nothing to show). A first bar ({} before)
## glows nothing: logging in is not news.
static func changed_slot(old: Dictionary, new: Dictionary) -> int:
	if old.is_empty() or new.is_empty():
		return -1
	if int(old.get("held", HandBar.EMPTY_HANDS)) != int(new.get("held", HandBar.EMPTY_HANDS)):
		return int(new.get("held", HandBar.EMPTY_HANDS)) # -1 when put away: the rim going is the answer
	for i in HandBar.SLOTS:
		if str(old.slots[i]) != str(new.slots[i]):
			return i
	return -1


## The bar's strength `since` seconds after its last change: full for HOLD_SECONDS, then it
## settles to REST_ALPHA over FADE_SECONDS. Full whenever the pack is open.
static func alpha_at(since: float, open: bool) -> float:
	if open or since <= HOLD_SECONDS:
		return 1.0
	var t := clampf((since - HOLD_SECONDS) / FADE_SECONDS, 0.0, 1.0)
	return lerpf(1.0, REST_ALPHA, t)


## The glow on the changed slot `since` seconds after the change, 0..PULSE_ALPHA.
static func pulse_at(since: float) -> float:
	if since < 0.0 or since >= PULSE_SECONDS:
		return 0.0
	return PULSE_ALPHA * (1.0 - since / PULSE_SECONDS)


## The draw sound's pitch (Sfx.draw): taking something in hand a touch higher, putting it away
## a touch lower, so you hear which without looking.
static func draw_pitch(taking: bool) -> float:
	return 1.06 if taking else 0.88


func setup(_theme_res: Theme) -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE # never eats a click meant for the world
	visible = false


## A new bar (s2c_hands, or our own guess on a key press). Returns the slot that glows, or -1.
func show_bar(new_bar: Dictionary) -> int:
	var n := HandBar.normalize(new_bar)
	var slot := changed_slot(bar, n)
	if bar.is_empty() or n != bar:
		_since_change = 0.0 # at login too: it shows itself, then settles
	bar = n
	if slot >= 0:
		pulse_slot = slot
		_since_pulse = 0.0
	_refresh()
	return slot


func set_pack(inv: Dictionary) -> void:
	pack = inv
	_refresh()


## How worn your things are (s2c_wear, Wear.from_wire).
func set_wear(w: Dictionary) -> void:
	wear = w
	_refresh()


func set_pack_open(open: bool) -> void:
	pack_open = open
	_refresh()


## The pack slot under the global point `p`, or -1 (PackWindow asks, for a drag let go here).
func slot_at_global(p: Vector2) -> int:
	if not visible:
		return -1
	return slot_at(get_global_transform().affine_inverse() * p)


## Logged out: forget it all.
func hide_all() -> void:
	bar = {}
	pack = {}
	wear = {}
	pulse_slot = -1
	_since_change = INF
	_since_pulse = INF
	visible = false


## Each frame; `open` is whether the pack window is up.
func step(delta: float, open := false) -> void:
	_since_change += delta
	_since_pulse += delta
	if open != pack_open:
		set_pack_open(open)
	modulate.a = alpha_at(_since_change, pack_open)
	if _since_pulse <= PULSE_SECONDS + delta:
		queue_redraw()


## The glow showing now (tests and the bot test read it).
func glow() -> float:
	return pulse_at(_since_pulse)


func _refresh() -> void:
	visible = has_items(bar) or (pack_open and not bar.is_empty())
	modulate.a = alpha_at(_since_change, pack_open)
	queue_redraw()


func _draw() -> void:
	var shown := looks(bar, pack, wear)
	for i in shown.size():
		var s: Dictionary = shown[i]
		var r := slot_rect(i)
		draw_rect(r, POCKET_HELD if s.held else POCKET)
		if i == pulse_slot:
			var g := pulse_at(_since_pulse)
			if g > 0.0:
				draw_rect(r, Color(GLOW, g))
		if s.held:
			draw_rect(r.grow(-RIM * 0.5), HELD_EDGE, false, RIM)
		else:
			draw_rect(r.grow(-0.5), EDGE, false, 1.0)
		if str(s.item) != "" and icons != null:
			var tex := icons.texture(str(s.item), ICON)
			var at := r.position + (r.size - Vector2(ICON, ICON)) * 0.5
			draw_texture_rect(tex, Rect2(at, Vector2(ICON, ICON)), false, Color(1, 1, 1, 1.0 if s.carried else MISSING_ALPHA))
		if bool(s.cracked):
			var crack := crack_lines(r)
			draw_polyline(crack, CRACK_EDGE, CRACK_WIDTH + 1.5)
			draw_polyline(crack, CRACK, CRACK_WIDTH)
