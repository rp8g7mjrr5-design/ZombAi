extends TestCase
## Cowed (Gloam.HOUND_COWED): when a hound goes down, the rest of its pack breaks off. A darting
## packmate turns back out to the ring and none darts again for HOUND_COWED seconds. Another
## pack, or a lone hound, is not affected.

const DT := 0.05


func _here() -> Vector3:
	return Vector3(80, Terrain.height(80, 0), 0)


func _pack(g: Dictionary) -> Array:
	var ids := Gloam.rise_pack(g, _here(), 0.0, [], 1)
	for hid in ids:
		var h := Gloam.get_by_id(g, int(hid))
		h.state = "hunt"
		h.prey = 1
	return ids


func test_a_fallen_hound_cows_the_rest() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	check_eq(ids.size(), Gloam.HOUND_PACK, "a whole pack")
	var mate := Gloam.get_by_id(g, int(ids[1]))
	mate.darting = true
	mate.dart_at = 1.0
	var r := Gloam.strike(g, int(ids[0]), 1, _here(), 2.0, 100.0, false)
	check(bool(r.down), "the first goes down")
	check(not bool(mate.darting), "the darting one breaks off")
	check(float(mate.dart_at) >= 2.0 + Gloam.HOUND_COWED, "no dart for HOUND_COWED")
	check_eq(int(g.get("cowed", 0)), Gloam.HOUND_PACK - 1, "the rest of the pack, counted")


func test_cowed_hounds_keep_off_for_a_breath() -> void:
	var g := Gloam.new_state()
	var ids := _pack(g)
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -Gloam.HOUND_RING)}
	var t := 0.0
	while t < 1.5: # run in to the ring
		t += DT
		Gloam.step(g, [me], [], t, DT, true)
	Gloam.strike(g, int(ids[0]), 1, me.pos, t, 100.0, false)
	var closest := INF
	var until := t + Gloam.HOUND_COWED - 0.3
	while t < until:
		t += DT
		Gloam.step(g, [me], [], t, DT, true)
		for hid in ids.slice(1):
			var h := Gloam.get_by_id(g, int(hid))
			if not h.is_empty():
				closest = minf(closest, Vector2(h.pos.x - me.pos.x, h.pos.z - me.pos.z).length())
				check(str(h.state) != "grab", "no bite while cowed")
	check(closest > Gloam.blow_start("hound"), "none came in to bite: closest %.1f m" % closest)


func test_another_pack_is_not_cowed() -> void:
	var g := Gloam.new_state()
	var a := _pack(g)
	var b := Gloam.rise_pack(g, _here() + Vector3(20, 0, 0), 0.0, [], 1)
	Gloam.strike(g, int(a[0]), 1, _here(), 2.0, 100.0, false)
	for hid in b:
		check(not Gloam.get_by_id(g, int(hid)).has("cowed_until"), "the other pack hunts on")
	var lone := Gloam.rise(g, _here() + Vector3(-20, 0, 0), 0.0, 1, "hound")
	Gloam.strike(g, int(lone.id), 1, _here(), 2.0, 100.0, false)
	check_eq(int(g.get("cowed", 0)), Gloam.HOUND_PACK - 1, "a lone hound cows nobody")


## The bot check's rule (gameplay_cowed): a packmate that wound up its bite before the server
## cowed the pack still bites and stays close, and the wire shows it mid-bite ("grab", then
## "recover") from the start, so the bot excuses it; the packmate that was out on the ring never
## comes in. Three red CI runs (2026-12-15 and 16) failed a hound that wound up in the moment
## between the bot's /gloam fell and the server's turn.
func test_the_bot_excuses_only_a_bite_already_under_way() -> void:
	var Cowed: GDScript = load("res://tests/bot_test/behaviours/gameplay_cowed.gd")
	var g := Gloam.new_state()
	var ids := _pack(g)
	var me := {"id": 1, "pos": _here() + Vector3(0, 0, -Gloam.HOUND_RING)}
	var t := 0.0
	while t < 1.5: # run in to the ring
		t += DT
		Gloam.step(g, [me], [], t, DT, true)
	var biter := Gloam.get_by_id(g, int(ids[1]))
	var other := Gloam.get_by_id(g, int(ids[2]))
	# The biter is in its windup at our feet when the server runs the fell.
	biter.pos = me.pos + Vector3(1.0, 0, 0)
	biter.darting = true
	biter.ringed = false
	biter.state = "grab"
	biter.grab_at = t + Gloam.windup_seconds("hound") * 0.5
	Gloam.strike(g, int(ids[0]), 1, me.pos, t, 100.0, false)
	var fell_at := t
	var committed := {}
	var came := {}
	var bit := false
	while t < fell_at + Gloam.HOUND_COWED - 0.5:
		t += DT
		var out := Gloam.step(g, [me], [], t, DT, true)
		bit = bit or not (out.grabs as Array).is_empty()
		for w in Gloam.from_wire(Gloam.to_wire_near(g, me.pos, 40.0, t)):
			var hid := int(w.id)
			if hid == int(ids[0]):
				continue
			if Cowed.bite_under_way(str(w.state)) and t <= fell_at + Cowed.COMMIT_SLACK:
				committed[hid] = true
			var d := Vector2(float(w.x) - me.pos.x, float(w.z) - me.pos.z).length()
			if Cowed.came_in(hid, d, committed):
				came[hid] = d
	check(bit, "the bite already wound up still lands")
	check(committed.has(int(ids[1])), "the wire shows the biter mid-bite at once, so it's excused")
	check(not committed.has(int(other.id)), "the hound out on its ring isn't excused")
	check(came.is_empty(), "no hound breaks the cowed promise as the bot reads it: %s" % str(came))
	check(Cowed.came_in(int(other.id), 0.9, {}), "a hound not mid-bite at 0.9 m still fails the check")
