extends TestCase
## Health and stamina bar (protocol v7 s2c_vitals): a hit drops the fill at once and leaves a
## pale chip that holds then drains; low health pulses; regen glides; both full fades the bars
## out; the login message at full never pops them up; a winded refusal reddens the stamina
## track; and the thump is rate limited.


func _bar() -> VitalsBar:
	var b := VitalsBar.new()
	b.setup(Theme.new())
	return b


func _run(b: VitalsBar, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		b.step(0.02)
		t += 0.02


func test_fraction() -> void:
	check(is_equal_approx(VitalsBar.fraction(70, 100), 0.7), "70 of 100 is 0.7")
	check(VitalsBar.fraction(150, 100) == 1.0 and VitalsBar.fraction(-5, 100) == 0.0, "clamped")
	check(VitalsBar.fraction(0, 0) == 1.0, "unknown max reads full, no divide by zero")


func test_chip_holds_then_drains() -> void:
	check(VitalsBar.chip_value(1.0, 0.6, 0.0) == 1.0, "the chip starts where health was")
	check(VitalsBar.chip_value(1.0, 0.6, VitalsBar.CHIP_HOLD * 0.9) == 1.0, "it holds for CHIP_HOLD")
	var mid := VitalsBar.chip_value(1.0, 0.6, VitalsBar.CHIP_HOLD + 0.2)
	check(mid < 1.0 and mid > 0.6, "then drains (%.3f)" % mid)
	check(VitalsBar.chip_value(1.0, 0.6, 10.0) == 0.6, "and stops at the health fill")
	check(VitalsBar.chip_value(0.4, 0.6, 0.0) == 0.6, "never under the fill")
	var gone := VitalsBar.CHIP_HOLD + 0.4 / VitalsBar.CHIP_RATE
	check(gone < 1.0, "a 40-point chip is gone within a second (%.2f s), no lingering clutter" % gone)


func test_fades_only_when_full() -> void:
	check(VitalsBar.bars_alpha(false, 99.0) == 1.0, "not full: always shown")
	check(VitalsBar.bars_alpha(true, VitalsBar.HOLD_SECONDS) == 1.0, "full: held a moment")
	check(VitalsBar.bars_alpha(true, VitalsBar.HOLD_SECONDS + VitalsBar.FADE_SECONDS) == 0.0, "then gone")
	var half := VitalsBar.bars_alpha(true, VitalsBar.HOLD_SECONDS + VitalsBar.FADE_SECONDS * 0.5)
	check(half > 0.4 and half < 0.6, "fading halfway (%.2f)" % half)


func test_low_health_pulses() -> void:
	check(VitalsBar.low_pulse(0.8, 0.3) == 1.0, "healthy: steady")
	var lo := 9.0
	var hi := -9.0
	for i in 40:
		var v := VitalsBar.low_pulse(0.1, i * VitalsBar.LOW_PERIOD / 40.0)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	check(hi - lo > 0.4, "at 10%% it pulses visibly (%.2f..%.2f)" % [lo, hi])
	check(lo > 0.5 and hi < 1.5, "but never blacks out or blows out")
	var shallow := VitalsBar.low_pulse(0.29, VitalsBar.LOW_PERIOD * 0.25)
	var deep := VitalsBar.low_pulse(0.05, VitalsBar.LOW_PERIOD * 0.25)
	check(deep > shallow, "lower health pulses harder")


func test_change_reads_the_message() -> void:
	var first := VitalsBar.change(false, 0, 100, 0, 100)
	check(not first.hurt and first.lost == 0, "the login message is not a hit")
	var hit := VitalsBar.change(true, 100, 70, 100, 100)
	check(hit.hurt and hit.lost == 30, "30 points lost")
	check(not VitalsBar.change(true, 70, 71, 100, 100).hurt, "regen is not a hit")
	check(VitalsBar.change(true, 10, 0, 100, 100).knocked, "0 health is a knock-down")
	check(VitalsBar.change(true, 100, 100, 8, 0).emptied, "stamina running dry")


func test_login_at_full_stays_hidden() -> void:
	var b := _bar()
	check(not b.showing(), "nothing known: nothing shown")
	var c := b.on_vitals(100, 100, 100, 100)
	check(not c.hurt and not c.thump, "no thump at login")
	check(not b.showing(), "full at login: the bars don't pop up")
	check(b.health_label.text == "100/100", "the number is ready for when they do")
	b.free()


func test_a_hit_shows_drops_and_chips() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	var c := b.on_vitals(70, 100, 100, 100)
	check(c.hurt and c.thump and c.lost == 30, "a hit thumps")
	check(b.showing() and b.modulate.a == 1.0, "a hit shows the bars")
	check(is_equal_approx(b.shown_hp, 0.7), "the fill drops at once")
	check(b.current_chip() == 1.0, "the lost 30 stays as a chip")
	var w := b.health_track.size.x
	check(is_equal_approx(b.health_fill.size.x, w * 0.7), "drawn fill matches")
	check(is_equal_approx(b.chip_fill.size.x, w), "drawn chip matches")
	check(b.health_fill.self_modulate.r > 1.2, "the fill flashes bright on the hit")
	_run(b, 1.5)
	check(is_equal_approx(b.current_chip(), 0.7), "the chip drained to the fill")
	check(is_equal_approx(b.health_fill.self_modulate.r, 1.0), "the flash is over")
	check(b.showing(), "not full: the bars stay up")
	b.free()


func test_two_quick_hits_make_one_longer_chip() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.on_vitals(80, 100, 100, 100)
	b.step(0.05)
	var c := b.on_vitals(60, 100, 100, 100)
	check(b.current_chip() == 1.0, "the chip still starts at full health")
	check(not c.thump, "and the second thump inside HURT_GAP is dropped")
	b.step(VitalsBar.HURT_GAP)
	check(b.on_vitals(50, 100, 100, 100).thump, "a later hit thumps again")
	b.free()


func test_regen_glides_and_full_fades_out() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.on_vitals(60, 100, 100, 100)
	_run(b, 1.0)
	b.on_vitals(61, 100, 100, 100)
	check(b.shown_hp < 0.61, "a gain doesn't jump")
	_run(b, 0.5)
	check(absf(b.shown_hp - 0.61) < 0.005, "it glides there")
	b.on_vitals(100, 100, 100, 100)
	_run(b, VitalsBar.HOLD_SECONDS * 0.5)
	check(b.showing(), "back to full: held a moment")
	_run(b, VitalsBar.HOLD_SECONDS + VitalsBar.FADE_SECONDS)
	check(not b.showing() and b.modulate.a == 0.0, "then the bars fade away")
	b.free()


func test_stamina_warns_on_a_refusal_and_running_dry() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.flash_stamina()
	check(b.warning() and b.showing(), "a winded refusal reddens the stamina track and shows it")
	var box := b.stamina_track.get_theme_stylebox("panel") as StyleBoxFlat
	check(box.bg_color == VitalsBar.TRACK_WARN, "drawn red")
	_run(b, VitalsBar.WARN_SECONDS + 0.05)
	check(not b.warning() and box.bg_color == VitalsBar.TRACK, "then back to normal")
	b.on_vitals(100, 100, 0, 100)
	check(b.warning(), "running dry warns too")
	check(is_equal_approx(b.stamina_fill.size.x, b.stamina_track.size.x), "stamina eases down, not snaps")
	_run(b, 0.5)
	check(b.stamina_fill.size.x < 1.0, "and is empty soon after")
	b.free()


func test_a_swing_spends_on_the_press() -> void:
	check(VitalsBar.drawn_points(80, 12) == 68 and VitalsBar.drawn_points(5, 12) == 0, "held points come off, never under 0")
	check(VitalsBar.answers_spend(12, 80, 68) and not VitalsBar.answers_spend(12, 80, 81), "a drop answers a spend, a regen tick doesn't")
	check(not VitalsBar.answers_spend(0, 80, 60), "nothing held, nothing to answer")
	var b := _bar()
	b.spend(12)
	check(b.held == 0, "nothing is held before the server said anything")
	b.on_vitals(100, 100, 80, 100)
	_run(b, 0.5)
	b.spend(12)
	check(b.held == 12 and b.showing(), "the press holds the cost and shows the bars")
	_run(b, 0.3)
	check(absf(b.shown_stamina - 0.68) < 0.01, "the bar drops with the click (%.3f), not a round trip later" % b.shown_stamina)
	b.on_vitals(100, 100, 81, 100)
	_run(b, 0.3)
	check(b.held == 12 and absf(b.shown_stamina - 0.69) < 0.01, "a regen tick that slipped in first keeps it off (%.3f)" % b.shown_stamina)
	b.on_vitals(100, 100, 69, 100)
	check(b.held == 0, "the server's own drop answers it")
	_run(b, 0.3)
	check(absf(b.shown_stamina - 0.69) < 0.01, "and the bar doesn't jump or dip twice (%.3f)" % b.shown_stamina)
	b.spend(12)
	_run(b, 0.3)
	b.release()
	_run(b, 0.4)
	check(b.held == 0 and absf(b.shown_stamina - 0.69) < 0.01, "a refusal gives the points back (%.3f)" % b.shown_stamina)
	b.spend(12)
	_run(b, VitalsBar.HELD_SECONDS + 0.1)
	check(b.held == 0, "a spend nobody answered is given back")
	b.spend(12)
	b.hide_all()
	check(b.held == 0, "a disconnect forgets it")
	b.free()


func test_client_spends_on_the_press() -> void:
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	check(src.contains("vitals_bar.spend(int(ceilf(Weapons.stamina_cost(weapon, kind))))"), "a predicted swing spends its cost")
	var refused := src.substr(src.find("func _on_attack_refused"), 200)
	check(refused.contains("vitals_bar.release()"), "a refusal gives it back")
	var begun := src.substr(src.find("func _on_swing_begun"), 300)
	check(begun.contains("vitals_bar.release()"), "the server's swing settles it")


func test_a_dodge_spends_on_the_press() -> void:
	check_eq(VitalsBar.dodge_points(100), int(ceilf(float(Vitals.COSTS.dodge))), "a dodge holds its whole cost")
	check(VitalsBar.dodge_points(10) == 10 and VitalsBar.dodge_points(0) == 0, "never more than is left")
	check_eq(VitalsBar.settle({"swing": 8, "dodge": 25}, 8), {"dodge": 25}, "a drop answers the oldest hold first")
	check_eq(VitalsBar.settle({"dodge": 25}, 10), {"dodge": 15}, "a smaller drop answers part of it")
	check_eq(VitalsBar.settle({"swing": 8, "dodge": 25}, 40), {}, "a bigger drop answers them all")
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.spend(VitalsBar.dodge_points(100), "dodge")
	_run(b, 0.3)
	check(b.held == 25 and absf(b.shown_stamina - 0.75) < 0.01, "the bar drops as you roll (%.3f)" % b.shown_stamina)
	b.on_vitals(100, 100, 75, 100)
	check(b.held == 0, "the server's own drop answers it")
	b.release("dodge")
	_run(b, 0.3)
	check(absf(b.shown_stamina - 0.75) < 0.01, "no jump back up on the confirm (%.3f)" % b.shown_stamina)
	b.spend(25, "dodge")
	_run(b, 0.3)
	b.release("dodge")
	_run(b, 0.4)
	check(b.held == 0 and absf(b.shown_stamina - 0.75) < 0.01, "a refused dodge gives it back (%.3f)" % b.shown_stamina)
	b.free()


func test_a_dodge_out_of_a_swing_keeps_both() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.spend(8)
	b.spend(25, "dodge")
	check_eq(b.held, 33, "both presses are off the bar")
	b.on_vitals(100, 100, 92, 100) # the swing's drop comes first
	check_eq(b.held, 25, "the swing's drop leaves the dodge held")
	b.release() # s2c_swing confirms the swing
	check_eq(b.held, 25, "the swing's confirm doesn't give the dodge back")
	_run(b, 0.3)
	check(absf(b.shown_stamina - 0.67) < 0.01, "the bar never bounced up (%.3f)" % b.shown_stamina)
	b.on_vitals(100, 100, 67, 100)
	check_eq(b.held, 0, "the dodge's drop answers the rest")
	b.spend(25, "dodge")
	b.on_vitals(100, 100, 57, 100) # a block's drain slipped in first
	check_eq(b.held, 15, "someone else's drop keeps the bar where it was drawn")
	b.spend(8)
	_run(b, VitalsBar.HELD_SECONDS + 0.1)
	check_eq(b.held, 0, "holds nobody answered are given back")
	b.free()


func test_client_spends_a_dodge_on_the_press() -> void:
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	var dodge := src.substr(src.find("func _dodge("), 600)
	check(dodge.contains('vitals_bar.spend(VitalsBar.dodge_points(vitals_bar.stamina, kind), "dodge")'), "a predicted dodge spends its cost")
	var dodged := src.substr(src.find("func _on_dodged"), 300)
	check(dodged.contains('vitals_bar.release("dodge")'), "the server's answer settles it")


func test_hide_all_forgets() -> void:
	var b := _bar()
	b.on_vitals(100, 100, 100, 100)
	b.on_vitals(40, 100, 100, 100)
	b.hide_all()
	check(not b.known and not b.showing() and b.modulate.a == 0.0, "disconnect hides and forgets")
	var c := b.on_vitals(100, 100, 100, 100)
	check(not c.hurt, "the next login is not a hit")
	b.free()


func test_hurt_sound() -> void:
	var w := Sfx.hurt()
	check(w.data.size() == int(Sfx.RATE * Sfx.HURT_LENGTH) * 2, "0.2 s of 16-bit mono")
	var peak := 0
	var tail := 0
	for i in range(0, w.data.size(), 2):
		var v := w.data[i] | (w.data[i + 1] << 8)
		if v >= 32768:
			v -= 65536
		peak = maxi(peak, absi(v))
		if i >= w.data.size() - 8:
			tail = maxi(tail, absi(v))
	check(peak > 3000 and peak < 16000, "audible but soft (peak %d)" % peak)
	check(tail < 200, "no click at the end (%d)" % tail)
	check(Sfx.hurt().data == w.data, "deterministic")


func test_client_wires_the_bar() -> void:
	var src := FileAccess.get_file_as_string("res://client/client.gd")
	check(src.contains("net.vitals_changed.connect(_on_vitals)"), "client listens for s2c_vitals")
	check(src.contains("net.attack_refused.connect(_on_attack_refused)"), "and for refused swings")
	check(src.contains("vitals_bar.step(delta)"), "the bar steps every frame")
	check(src.contains("vitals_bar.hide_all()"), "and is cleared on disconnect")
