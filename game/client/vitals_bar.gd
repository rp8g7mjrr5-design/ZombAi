class_name VitalsBar
extends Control
## Your health and stamina, bottom centre (gameplay's protocol v7
## `s2c_vitals`, roadmap Milestone 2 "First blood"). Built to read at a glance mid-swing:
## - **A hit you can see land.** Health drops at once, the bar flashes bright, and the part
##   you just lost stays behind as a pale chip for CHIP_HOLD before it drains away, so a big
##   hit and a small one look different even if you blinked. A soft low thump goes with it
##   (`Sfx.hurt`, played by client.gd on `hurt`).
## - **Low health pulses** below LOW_SHARE, so "back off now" is felt without reading numbers.
## - **Stamina** is its own thinner bar in sage green (the glow owns gold); `flash_stamina()` reddens
##   its track when a swing is refused for being winded or tired, so the "why" is on the bar
##   your eyes go to.
## - **A swing's or a dodge's cost leaves with the press.** `spend()` takes its points off the
##   drawn bar on the press (client.gd, when SwingPrediction shows the swing or Prediction the
##   dash); the server's own s2c_vitals then carries the real number, and a refusal gives the
##   points back (`release()`). Each kind of press holds its own points, so a dodge out of a
##   swing never gives the swing's back early, or the other way round.
## - **Out of the way when it doesn't matter.** Both bars full: they fade out HOLD_SECONDS
##   after the last change, so gathering in peace has a clean screen. Anything not full, they
##   stay. The first s2c_vitals at login (full) doesn't pop the bars up at all.
##
## Pure static helpers (fractions, chip, fades, pulse) are unit tested; the node only draws.

const WIDTH := 260.0
const HEIGHT := 26.0
const HP_H := 9.0
const ST_H := 5.0
const GAP := 4.0
const HEALTH := Color(0.86, 0.29, 0.2) ## ember red: warm like the valley, not alarm red
const CHIP := Color(1.0, 0.86, 0.66) ## the just-lost part, pale ember
const STAMINA := HudStyle.OK ## sage green; ember is the accent's
const TRACK := HudStyle.TRACK
const TRACK_WARN := Color(0.62, 0.12, 0.08, 0.85) ## the stamina track when a swing is refused
const LABEL := HudStyle.TEXT
const CHIP_HOLD := 0.45 ## the lost chip waits this long...
const CHIP_RATE := 0.9 ## ...then drains at this share of the bar per second
const FLASH_SECONDS := 0.22 ## a hit brightens the health fill for this long
const FLASH_GLOW := Color(1.9, 1.7, 1.5)
const LOW_SHARE := 0.3 ## at or under this share of max health the fill pulses
const LOW_PERIOD := 0.9 ## seconds per pulse
const HEARTH_GLOW := Color(1.25, 1.12, 0.9) ## the health fill by a fire under a roof: warm, breathing slowly
const HEARTH_PERIOD := 2.4
const WARN_SECONDS := 0.45 ## the stamina track stays red this long after a refusal
const HOLD_SECONDS := 2.5 ## both full: the bars stay this long after the last change...
const FADE_SECONDS := 0.6 ## ...then fade out over this
const SMOOTH := 18.0 ## fills ease toward the server's value (1-point regen steps glide)
const HURT_GAP := 0.15 ## at most one thump per this many seconds
const HELD_SECONDS := 2.0 ## a spend nobody answered is given back after this (SwingPrediction.ANSWER_SECONDS)

var health_track: Panel
var chip_fill: Panel
var health_fill: Panel
var stamina_track: Panel
var stamina_fill: Panel
var health_label: Label

var hp := 0
var max_hp := 0
var stamina := 0
var max_stamina := 0
var known := false ## has the server told us anything since login?
var held := 0 ## stamina points spent on the press and not yet answered (drawn off, not in `stamina`): the sum of `_holds`
var shown_hp := 1.0 ## the drawn health fraction (eases toward the server's)
var shown_stamina := 1.0
var chip_from := 1.0 ## where the chip started draining from
var _since_loss := INF
var _since_change := INF
var _since_hit := INF
var _since_warn := INF
var _since_thump := INF
var _holds := {} ## press kind ("swing", "dodge") -> {points, age}, oldest first
var _t := 0.0
var shelter := 0 ## Shelter's level where you stand: by a fire under a roof the health fill glows warm while it mends


## Share of a bar, 0..1 (an empty or unknown max reads as full, never a divide by zero).
static func fraction(value: int, maximum: int) -> float:
	if maximum <= 0:
		return 1.0
	return clampf(float(value) / float(maximum), 0.0, 1.0)


## The chip (the part just lost) `since` seconds after the last loss: it holds at `from`
## for CHIP_HOLD, then drains at CHIP_RATE down to `to`. It never sits under the health fill.
static func chip_value(from: float, to: float, since: float) -> float:
	if from <= to:
		return to
	if since < CHIP_HOLD:
		return from
	return maxf(to, from - CHIP_RATE * (since - CHIP_HOLD))


## Alpha of both bars: always 1 while either is not full; when both are, 1 for HOLD_SECONDS
## after the last change, then a fade over FADE_SECONDS.
static func bars_alpha(both_full: bool, since_change: float) -> float:
	if not both_full:
		return 1.0
	if since_change <= HOLD_SECONDS:
		return 1.0
	return clampf(1.0 - (since_change - HOLD_SECONDS) / FADE_SECONDS, 0.0, 1.0)


## Stamina points to draw: the server's `stamina` less what a press has `held` off it, never under 0.
static func drawn_points(p_stamina: int, p_held: int) -> int:
	return maxi(0, p_stamina - maxi(0, p_held))


## The stamina points a dodge pressed now takes off the bar: Vitals' dodge cost, or what is
## left when that is less (a dodge needs only some stamina; the server spends what there is).
static func dodge_points(p_stamina: int, kind: String = "medium") -> int:
	return clampi(int(ceilf(Dodge.cost(kind))), 0, maxi(p_stamina, 0))


## What is left held after the server's stamina fell by `drop` points: the drop answers the
## oldest holds first, a whole hold or part of one, so a drop that is someone else's (a block's
## drain) still leaves the bar where it was drawn, and the real spend's drop then finds less to
## answer. Takes and returns {kind: points}, in the same order. Pure, for tests.
static func settle(holds: Dictionary, drop: int) -> Dictionary:
	var out := {}
	var left := maxi(drop, 0)
	for k in holds:
		var p := int(holds[k])
		var take := mini(p, left)
		left -= take
		if p - take > 0:
			out[k] = p - take
	return out


## Whether an s2c_vitals answers a spend held on the press: the server's stamina fell (it
## spends before it says s2c_swing, on the same ordered channel). A regen tick that slipped in
## first only raises it, so the held points stay off until the real drop arrives.
static func answers_spend(held_points: int, old_st: int, new_st: int) -> bool:
	return held_points > 0 and new_st < old_st


## Brightness of the health fill: 1 above LOW_SHARE; at or under it, a pulse between about
## 0.65 and 1.35 every LOW_PERIOD seconds (stronger the lower you are).
static func low_pulse(share: float, t: float) -> float:
	if share > LOW_SHARE or share <= 0.0:
		return 1.0
	var depth := 0.2 + 0.15 * (1.0 - share / LOW_SHARE)
	return 1.0 + depth * sin(TAU * t / LOW_PERIOD)


## How bright a hit's flash is `since` seconds after it: 1 at the hit, 0 after FLASH_SECONDS.
static func flash_amount(since: float) -> float:
	if since >= FLASH_SECONDS:
		return 0.0
	return 1.0 - since / FLASH_SECONDS


## What an s2c_vitals means next to what we knew: {hurt, lost, knocked, emptied}
## (on_vitals adds `thump`: hurt, and the last thump was HURT_GAP or more ago). `lost` is
## health points gone (0 on the first message after login: nothing was "lost" then).
static func change(known_before: bool, old_hp: int, new_hp: int, old_st: int, new_st: int) -> Dictionary:
	var lost := maxi(0, old_hp - new_hp) if known_before else 0
	return {
		"hurt": lost > 0,
		"lost": lost,
		"knocked": known_before and old_hp > 0 and new_hp <= 0,
		"emptied": known_before and old_st > 0 and new_st <= 0,
	}


func setup(p_theme: Theme) -> void:
	theme = p_theme
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	var bar_w := WIDTH - 60.0
	health_track = _panel(TRACK, Vector2(0, 0), Vector2(bar_w, HP_H))
	chip_fill = _panel(CHIP, Vector2(0, 0), Vector2(bar_w, HP_H))
	health_fill = _panel(HEALTH, Vector2(0, 0), Vector2(bar_w, HP_H))
	stamina_track = _panel(TRACK, Vector2(0, HP_H + GAP), Vector2(bar_w, ST_H))
	stamina_fill = _panel(STAMINA, Vector2(0, HP_H + GAP), Vector2(bar_w, ST_H))
	health_label = Label.new()
	health_label.position = Vector2(bar_w + 8.0, -6.0)
	health_label.size = Vector2(52, 20)
	health_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudStyle.quiet_label(health_label, 13, LABEL)
	add_child(health_label)
	_draw_bars()


func _panel(color: Color, pos: Vector2, sz: Vector2) -> Panel:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(2)
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = pos
	p.size = sz
	add_child(p)
	return p


## s2c_vitals: the server's whole points. Returns change() plus `thump` for client.gd
## and for tests and bots.
func on_vitals(p_hp: int, p_max_hp: int, p_stamina: int, p_max_stamina: int) -> Dictionary:
	var c := change(known, hp, p_hp, stamina, p_stamina)
	var was_known := known
	if c.hurt:
		# The chip starts from what was drawn (or still draining), so two quick hits read as one longer chip.
		chip_from = maxf(current_chip(), shown_hp)
		_since_loss = 0.0
		_since_hit = 0.0
	if c.emptied:
		_since_warn = 0.0
	if answers_spend(held, stamina, p_stamina):
		var left := settle(_points_by_kind(), stamina - p_stamina)
		for k in _holds.keys():
			if left.has(k):
				_holds[k].points = int(left[k])
			else:
				_holds.erase(k)
		held = _sum_held()
	var changed := not was_known or p_hp != hp or p_max_hp != max_hp or p_stamina != stamina or p_max_stamina != max_stamina
	hp = p_hp
	max_hp = p_max_hp
	stamina = p_stamina
	max_stamina = p_max_stamina
	known = true
	if not was_known:
		# The login message: draw it as it is, no slide in from full.
		shown_hp = fraction(hp, max_hp)
		shown_stamina = fraction(stamina, max_stamina)
		chip_from = shown_hp
		# Full at login: stay hidden (as if it changed long ago). Hurt at login: show.
		_since_change = INF if full() else 0.0
	elif changed:
		_since_change = 0.0
	if c.hurt:
		shown_hp = fraction(hp, max_hp) # a loss shows at once; the chip carries the drama
	c["thump"] = c.hurt and _since_thump >= HURT_GAP
	if c.thump:
		_since_thump = 0.0
	_draw_bars()
	return c


## Your own swing or dodge shown on the press: its `points` leave the stamina bar now instead
## of a round trip later. `kind` keeps a swing's points apart from a dodge's (a dodge can cut
## a swing whose answer is still on its way); a second press of the same kind adds to it.
func spend(points: int, kind: String = "swing") -> void:
	if not known or points <= 0:
		return
	if _holds.has(kind):
		_holds[kind].points = int(_holds[kind].points) + points
		_holds[kind].age = 0.0
	else:
		_holds[kind] = {"points": points, "age": 0.0}
	held = _sum_held()
	_since_change = 0.0
	_draw_bars()


## That `kind` of press was answered (confirmed or refused) or forgotten: its points come off
## the hold, so the bar draws the server's own number again. After a refusal this gives them
## back; after a confirm the drop already came with s2c_vitals (sent first).
func release(kind: String = "swing") -> void:
	if not _holds.has(kind):
		return
	_holds.erase(kind)
	held = _sum_held()
	_since_change = 0.0
	_draw_bars()


func _sum_held() -> int:
	var n := 0
	for k in _holds:
		n += int(_holds[k].points)
	return n


func _points_by_kind() -> Dictionary:
	var out := {}
	for k in _holds:
		out[k] = int(_holds[k].points)
	return out


## A swing refused for "winded" or "tired": redden the stamina track for WARN_SECONDS.
func flash_stamina() -> void:
	_since_warn = 0.0
	_since_change = 0.0
	_draw_bars()


## Every frame while playing.
func step(delta: float) -> void:
	_t += delta
	_since_loss += delta
	_since_change += delta
	_since_hit += delta
	_since_warn += delta
	_since_thump += delta
	for k in _holds.keys():
		_holds[k].age = float(_holds[k].age) + delta
		if float(_holds[k].age) > HELD_SECONDS:
			release(k) # nobody answered: give it back
	if known:
		var k := 1.0 - exp(-SMOOTH * delta)
		var want_hp := fraction(hp, max_hp)
		# Health gains (regen in 1-point steps) glide; a loss already showed in on_vitals.
		shown_hp = lerpf(shown_hp, want_hp, k) if want_hp > shown_hp else want_hp
		shown_stamina = lerpf(shown_stamina, fraction(drawn_points(stamina, held), max_stamina), k)
	_draw_bars()


## The health fill's tint at `t` seconds while mending at a hearth (Shelter.HEARTH), white
## otherwise: a slow warm breath, never a flash.
static func hearth_tint(lvl: int, hurt: bool, t: float) -> Color:
	if lvl != Shelter.HEARTH or not hurt:
		return Color.WHITE
	return Color.WHITE.lerp(HEARTH_GLOW, 0.5 + 0.5 * sin(t * TAU / HEARTH_PERIOD))


## Both bars full (or nothing known yet).
func full() -> bool:
	return not known or (hp >= max_hp and drawn_points(stamina, held) >= max_stamina)


## Is anything on screen right now?
func showing() -> bool:
	return known and bars_alpha(full(), _since_change) > 0.0


func current_chip() -> float:
	return chip_value(chip_from, shown_hp, _since_loss)


## Is the stamina track red right now (a refusal or running dry just happened)?
func warning() -> bool:
	return _since_warn < WARN_SECONDS


func hide_all() -> void:
	known = false
	hp = 0
	max_hp = 0
	stamina = 0
	max_stamina = 0
	held = 0
	_holds.clear()
	shown_hp = 1.0
	shown_stamina = 1.0
	chip_from = 1.0
	_since_loss = INF
	_since_change = INF
	_since_hit = INF
	_since_warn = INF
	_draw_bars()


func _draw_bars() -> void:
	if health_fill == null:
		return
	var bar_w := health_track.size.x
	modulate.a = bars_alpha(full(), _since_change) if known else 0.0
	health_fill.size.x = bar_w * shown_hp
	chip_fill.size.x = bar_w * current_chip()
	stamina_fill.size.x = bar_w * shown_stamina
	var glow := Color.WHITE.lerp(FLASH_GLOW, flash_amount(_since_hit))
	var pulse := low_pulse(fraction(hp, max_hp), _t)
	var warm := hearth_tint(shelter, hp < max_hp, _t)
	health_fill.self_modulate = Color(glow.r * pulse * warm.r, glow.g * pulse * warm.g, glow.b * pulse * warm.b, 1.0)
	var track_box := stamina_track.get_theme_stylebox("panel") as StyleBoxFlat
	if track_box != null:
		track_box.bg_color = TRACK_WARN if warning() else TRACK
	health_label.text = "%d/%d" % [hp, max_hp] if known else ""
