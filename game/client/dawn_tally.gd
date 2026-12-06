class_name DawnTally
extends Control
## Days survived, said quietly at dawn (the client half of "Basics 2: days survived"; the
## server's `Nights` counts them and sends `days` and `best_days` in s2c_needs).
##
## When a dawn counts a night you lived through, the server's next s2c_needs carries a bigger
## `days`. This card then shows for a few seconds, high in the middle of the screen, above
## where notices sit:
##
##   3 days survived          <- headline, warm, 20 px
##   Your best yet            <- only when this run just beat the best (brass, 15 px);
##   Best 7                   <- or the best to beat, when there is one (soft)
##
## Quiet on purpose (art bible sections 9 and 11): small type, no panel, no exclamation mark,
## one soft rising pair (Sfx.dawn). Never during a fight (owner direction 10, no words in a
## fight): a count that arrives while you are fighting waits until the fight is over (up to
## MAX_WAIT), and a card already showing fades out at once if a fight starts.
##
## The first s2c_needs after a login only takes note (logging in is not a dawn), and a
## knock-down (days back to 0) throws away a card still waiting. Card text and fades are
## static, so they are unit tested headless.

const WIDTH := 520.0
const HEIGHT := 64.0
const FADE_IN := 0.8 ## seconds: dawn comes up slowly
const HOLD := 4.0 ## seconds fully shown
const FADE_OUT := 1.2
const QUICK_OUT := 0.25 ## a fight starts while it shows: gone this fast
const MAX_WAIT := 120.0 ## a count still waiting on a fight after this long is let go
const HEADLINE := Color(0.95, 0.90, 0.78) ## NoticeLine.INFO: a welcome, not a shout
const BEST := HudStyle.BRASS ## a new best: the one muted accent (art bible section 9)
const DETAIL := Color(HudStyle.TEXT, 0.70)

var headline_label: Label
var detail_label: Label
var days := -1 ## -1 until the first s2c_needs after a login
var best := -1
var shown := {} ## the card on screen (card()), or {} for none
var _pending := {}
var _waited := 0.0
var _age := INF ## seconds since the card on screen began


## The words for a run of `d` nights, best `b`, when the best before this dawn was `prev_best`.
## {"headline", "detail", "new_best"}.
static func card(d: int, b: int, prev_best: int) -> Dictionary:
	var new_best := d >= b and d > prev_best and prev_best > 0
	var detail := ""
	if new_best:
		detail = "Your best yet"
	elif b > d:
		detail = "Best %d" % b
	return {
		"headline": "%d %s survived" % [d, "day" if d == 1 else "days"],
		"detail": detail,
		"new_best": new_best,
	}


## The card's opacity `age` seconds after it began (0 before and after).
static func alpha_at(age: float) -> float:
	if age < 0.0 or age >= total_seconds():
		return 0.0
	if age < FADE_IN:
		return age / FADE_IN
	if age < FADE_IN + HOLD:
		return 1.0
	return 1.0 - (age - FADE_IN - HOLD) / FADE_OUT


static func total_seconds() -> float:
	return FADE_IN + HOLD + FADE_OUT


func setup(theme_: Theme) -> void:
	theme = theme_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	headline_label = HudStyle.quiet_label(Label.new(), 20, HEADLINE)
	detail_label = HudStyle.quiet_label(Label.new(), 15, DETAIL)
	for l in [headline_label, detail_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	modulate.a = 0.0


## Every s2c_needs. Keys other than days and best_days are other needs: ignored here.
func on_needs(needs: Dictionary) -> void:
	if not needs.has("days"):
		return
	var d := int(needs.days)
	var b := int(needs.get("best_days", maxi(d, best)))
	if days >= 0 and d > days:
		_pending = card(d, b, best)
		_waited = 0.0
	elif d < days:
		_pending = {} # knocked down: that run is over, and so is its card
	days = d
	best = b


## Call every frame. True on the frame a card comes up (the client plays Sfx.dawn then).
func step(delta: float, fighting: bool) -> bool:
	var began := false
	if showing():
		if fighting:
			_age = maxf(_age, total_seconds() - QUICK_OUT)
		_age += delta
	elif not _pending.is_empty():
		if fighting:
			_waited += delta
			if _waited > MAX_WAIT:
				_pending = {}
		else:
			_show(_pending)
			_pending = {}
			began = true
	if not showing():
		shown = {}
	modulate.a = alpha_at(_age) if showing() else 0.0
	return began


func showing() -> bool:
	return _age < total_seconds()


func waiting() -> bool:
	return not _pending.is_empty()


## Logged out: forget everything, the next login starts by taking note again.
func hide_all() -> void:
	days = -1
	best = -1
	_pending = {}
	_age = INF
	shown = {}
	modulate.a = 0.0


func _show(c: Dictionary) -> void:
	shown = c
	_age = 0.0
	if headline_label != null:
		headline_label.text = c.headline
		detail_label.text = c.detail
		detail_label.visible = c.detail != ""
		detail_label.add_theme_color_override("font_color", BEST if c.new_best else DETAIL)
