extends TestCase
## Client: a dodge lands with a scuff of both feet (client backlog "a scuff of feet as a dodge
## lands", follow-up from #291). The sound is real, a little heavier and longer than a step,
## ends without a click, and has its own wet version for a landing in marsh water; it is heard
## like a step (your own always, others' within Footsteps.HEAR_RANGE), and it plays as the
## dash ends, after the whoosh of the push.

const SEED := 1126
const SIZE := 3000.0


func _peak(w: AudioStreamWAV) -> int:
	var peak := 0
	for i in range(0, w.data.size(), 2):
		peak = maxi(peak, absi(w.data.decode_s16(i)))
	return peak


func _energy(w: AudioStreamWAV) -> float:
	var e := 0.0
	for i in range(0, w.data.size(), 2):
		var s := float(w.data.decode_s16(i)) / 32768.0
		e += s * s
	return e


func test_scuff_is_audible_soft_and_ends_clean() -> void:
	for wet in [false, true]:
		var w := Sfx.dodge_scuff(wet)
		var want := Sfx.WET_SCUFF_LENGTH if wet else Sfx.SCUFF_LENGTH
		check_near(float(w.data.size() / 2) / Sfx.RATE, want, 0.01, "length (wet %s)" % wet)
		var peak := _peak(w)
		check(peak > 3000, "audible (wet %s, peak %d)" % [wet, peak])
		check(peak < 20000, "stays soft (wet %s, peak %d)" % [wet, peak])
		check(absi(w.data.decode_s16(w.data.size() - 2)) < 200, "ends without a click (wet %s)" % wet)
	check(Sfx.dodge_scuff(false).data == Sfx.dodge_scuff(false).data, "the same every time (seeded)")
	check(Sfx.dodge_scuff(false).data != Sfx.dodge_scuff(true).data, "the marsh landing is its own sound")


func test_scuff_is_heavier_than_a_step_and_its_own() -> void:
	var scuff := Sfx.dodge_scuff(false)
	check(Sfx.SCUFF_LENGTH > Sfx.FOOTSTEP_LENGTH, "longer than a step: the soles skid")
	var most_step := 0.0
	for v in Sfx.FOOTSTEP_VARIANTS:
		most_step = maxf(most_step, _energy(Sfx.footstep(v)))
		check(scuff.data != Sfx.footstep(v).data, "not a footstep (variant %d)" % v)
	check(_energy(scuff) > most_step * 1.3, "carries more than any step (%.2f vs %.2f)" % [_energy(scuff), most_step])
	# Two feet catch: the second heel lands after the first.
	check(Sfx.SCUFF_FEET.size() == 2 and float(Sfx.SCUFF_FEET[1]) > float(Sfx.SCUFF_FEET[0]), "lead foot, then trailing foot")


func test_landing_is_heard_like_a_step() -> void:
	var fs := Footsteps.new()
	var here := Vector3(4, 0, 4)
	var mine := fs.pick_land(1, here, 1, here + Vector3(100, 0, 0))
	check(not mine.is_empty() and bool(mine.own), "your own landing is always heard, flat")
	check(float(mine.db) > Footsteps.OWN_DB, "louder than your own step")
	var near := fs.pick_land(2, here, 1, here + Vector3(5, 0, 0))
	check(not near.is_empty() and not bool(near.own), "a friend's landing nearby is heard where they are")
	check(float(near.db) > Footsteps.OTHER_DB, "louder than their step")
	check(fs.pick_land(2, here, 1, here + Vector3(Footsteps.HEAR_RANGE + 1.0, 0, 0)).is_empty(), "too far is silent")
	check(not bool(mine.wet), "Ashgrove turf is the dry scuff")
	check(fs.scuff != null and fs.wet_scuff != null, "both landings made once, up front")


func test_landing_without_a_node_plays_nothing() -> void:
	var fs := Footsteps.new()
	check(not fs.land(2, null, 1, Vector3.ZERO), "no avatar, no sound")
	var loose := Node3D.new() # not in the tree: nothing to play on
	check(not fs.land(2, loose, 1, Vector3.ZERO), "an avatar not in the world plays nothing")
	check_eq(fs.landed, 0, "nothing counted")
	loose.free()


func test_landing_in_a_marsh_splashes() -> void:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	var pool := Vector3.INF
	for s in FloraParts.spots():
		if s.kind == "lilies":
			var p: Vector3 = s.pos
			var g := Vector3(p.x, Terrain.height(p.x, p.z), p.z)
			if Wade.wading(g):
				pool = g
				break
	check(pool != Vector3.INF, "a v3 island has marsh water to land in")
	if pool != Vector3.INF:
		var fs := Footsteps.new()
		check(bool(fs.pick_land(1, pool, 1, pool).wet), "a dodge into the marsh lands with a splash")
	WorldGen.reset()
	ResourceNodes.reset()


func test_the_scuff_lands_as_the_dash_ends() -> void:
	# The landing is timed to the dash's end (client.gd _show_dodge), the moment the clip's
	# feet catch: after the push, before the body is up again.
	check(Dodge.DASH_SECONDS > 0.1, "a dash long enough for push and landing to be two sounds")
	check(Dodge.DASH_SECONDS < AvatarClips.DODGE, "the feet land before the body stands up")
