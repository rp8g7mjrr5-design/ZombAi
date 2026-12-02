extends TestCase
## A hit sound per weapon and target (Sfx.hit, HitSound; gameplay follow-up from #301): every
## weapon and bare hands sound their own on a walker and on a grazer, inside the loudness
## and length the rest of the fight's sounds keep, with no click at the end.


func _peak(w: AudioStreamWAV) -> float:
	var p := 0
	for i in range(0, w.data.size(), 2):
		var v := w.data[i] | (w.data[i + 1] << 8)
		if v >= 32768:
			v -= 65536
		p = maxi(p, absi(v))
	return float(p) / 32767.0


func _last(w: AudioStreamWAV) -> float:
	var n := w.data.size()
	var v := w.data[n - 2] | (w.data[n - 1] << 8)
	if v >= 32768:
		v -= 65536
	return absf(float(v) / 32767.0)


func _all() -> Array:
	return [Weapons.FISTS] + Weapons.ORDER


func test_every_weapon_and_target_sounds_its_own() -> void:
	var seen := {}
	for w in _all():
		for t in [Sfx.HIT_WALKER, Sfx.HIT_GRAZER]:
			var s := Sfx.hit(w, t)
			var key := HitSound.key(w, t)
			check(not seen.has(s.data), "%s sounds like another hit" % key)
			seen[s.data] = key
	check_eq(seen.size(), 10, "five ways to hit, two things to hit")
	check(Sfx.hit("wooden_club", Sfx.HIT_WALKER).data != Sfx.thwack().data, "not the old one-size smack")
	check(Sfx.hit("fists", Sfx.HIT_WALKER).data != Sfx.guard_knock().data, "never a blow on a guard")


func test_loudness_length_and_no_click() -> void:
	for w in _all():
		for t in [Sfx.HIT_WALKER, Sfx.HIT_GRAZER]:
			var s := Sfx.hit(w, t)
			var secs := float(s.data.size()) / 2.0 / Sfx.RATE
			var label := HitSound.key(w, t)
			check(secs >= 0.09 and secs <= 0.2, "%s is short: %.3f s" % [label, secs])
			var p := _peak(s)
			check(p > 0.2 and p <= 0.46, "%s peak %.2f is heard but restrained" % [label, p])
			check(_last(s) < 0.02, "%s fades out without a click" % label)


func test_bare_hands_are_quieter_than_the_stone_maul() -> void:
	for t in [Sfx.HIT_WALKER, Sfx.HIT_GRAZER]:
		check(_peak(Sfx.hit("fists", t)) < _peak(Sfx.hit("stone_maul", t)), "the maul lands harder than knuckles on a %s" % t)


func test_the_key_follows_the_weapon_in_hand() -> void:
	check_eq(HitSound.key(SwingPrediction.weapon_for({}), Sfx.HIT_WALKER), "fists/walker", "empty pack: bare hands")
	var inv := {"wooden_spear": 1, "wooden_club": 1}
	check_eq(HitSound.key(SwingPrediction.weapon_for(inv), Sfx.HIT_GRAZER), "wooden_club/grazer", "the best one carried, like the server")
	check_eq(HitSound.key("mystery", "rock"), "fists/walker", "unknown falls back, never fails")
	check(HitSound.stream("stone_spear/grazer").data == Sfx.hit("stone_spear", Sfx.HIT_GRAZER).data, "stream builds the keyed sound")
