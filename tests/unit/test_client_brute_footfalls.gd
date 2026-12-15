extends TestCase
## Client stream: the brute's footfalls. Each time its weight comes down on a leg, a low thud
## and a small puff of dust from under that foot; a walker's shuffle makes neither.


func _wire(id: int, x: float, kind: String, state: String = "hunt") -> PackedFloat32Array:
	return PackedFloat32Array([float(id), x, 0.0, 0.0, float(Gloam.STATES.find(state)), 0.0, float(Gloam.KIND_ORDER.find(kind))])


func test_a_footfall_lands_twice_a_stride_once_each_foot() -> void:
	check_eq(ZombaiFigures.footfall(0.2, 0.3), -1, "the left foot at a quarter stride")
	check_eq(ZombaiFigures.footfall(0.7, 0.8), 1, "the right at three quarters")
	check_eq(ZombaiFigures.footfall(0.3, 0.4), 0, "nothing between")
	check_eq(ZombaiFigures.footfall(0.95, 0.3), -1, "across the stride's end")
	check_eq(ZombaiFigures.footfall(0.3, 0.3), 0, "standing still lands nothing")
	check_eq(ZombaiFigures.footfall(0.3, 0.2), 0, "a jump backwards (a snap) lands nothing")
	var n := 0
	var ph := 0.0
	for i in 100:
		var nxt := fposmod(ph + 0.03, 1.0)
		if ZombaiFigures.footfall(ph, nxt) != 0:
			n += 1
		ph = nxt
	check_eq(n, 6, "three strides, six footfalls")


func test_the_dust_is_small_short_and_gone() -> void:
	var o := Vector3(1.0, 2.0, 3.0)
	var v := Vector3(0.7, 0.3, 0.0)
	var mid := ZombaiFigures.step_dust_xform(o, v, ZombaiFigures.STEP_DUST_LIFE * 0.4)
	check(mid.basis.get_scale().x > 0.05 and mid.basis.get_scale().x <= 0.3, "a small clod, not a cloud")
	check(mid.origin.y - o.y < 0.3, "it stays low")
	check(ZombaiFigures.STEP_DUST_LIFE <= 0.6, "gone in about half a second (art bible section 10)")
	var gone := ZombaiFigures.step_dust_xform(o, v, ZombaiFigures.STEP_DUST_LIFE)
	check(gone.basis.get_scale().is_zero_approx(), "then gone")


func test_the_thud_is_low_heavy_and_clean() -> void:
	for i in Sfx.BRUTE_STEP_VARIANTS:
		var w := Sfx.brute_step(i)
		check_eq(w.data.size(), int(Sfx.RATE * Sfx.BRUTE_STEP_LENGTH) * 2, "a third of a second")
		var peak := 0
		for j in range(0, w.data.size(), 2):
			var s := w.data.decode_s16(j)
			peak = maxi(peak, absi(s))
		check(peak > 6000 and peak < 32767, "heard, never clipped (%d)" % peak)
		check(absi(w.data.decode_s16(w.data.size() - 2)) < 200, "no click at the end")
	check(Sfx.brute_step(0).data != Sfx.brute_step(1).data, "the variants differ")


func test_a_walking_brute_thuds_and_kicks_up_dust_a_walker_doesnt() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var t := 0.0
	var x := 0.0
	var puffs := 0
	while t < 4.0:
		view.feed(_wire(4, x, "brute"), t)
		for k in 12:
			t += 1.0 / 60.0
			figs.sync(view, t, 1.0 / 60.0)
			puffs = maxi(puffs, figs.live_puffs())
		x += 0.2 * 0.9 # 0.9 m/s, a brute's hunt
	check(figs.footfalls >= 4, "a brute walking four seconds lands its feet (%d)" % figs.footfalls)
	var node: Node3D = figs.get_node("Walker4")
	check(node.get_node_or_null("Feet") is AudioStreamPlayer3D, "its tread has its own player, apart from its voice")
	check(puffs >= ZombaiFigures.STEP_DUST, "a puff of dust under its feet (%d clods at most)" % puffs)
	var dust := figs.get_node("StepDust") as MultiMeshInstance3D
	check(dust.multimesh.instance_count == ZombaiFigures.STEP_DUST_POOL, "a fixed pool: nothing made while playing")
	check(figs.live_puffs() <= ZombaiFigures.STEP_DUST_POOL, "never more puffs than the pool")
	figs.clear()
	check_eq(figs.live_puffs(), 0, "clear forgets the dust")
	check(not dust.visible, "and hides it")
	figs.free()


func test_a_shuffling_walker_and_a_standing_brute_make_no_footfalls() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	var t := 0.0
	var x := 0.0
	while t < 3.0:
		var wire := _wire(11, x, "walker")
		wire.append_array(_wire(4, 20.0, "brute"))
		view.feed(wire, t)
		for k in 12:
			t += 1.0 / 60.0
			figs.sync(view, t, 1.0 / 60.0)
		x += 0.2 * 0.9
	check_eq(figs.footfalls, 0, "a walker shuffles quietly, a still brute just breathes")
	check_eq(figs.live_puffs(), 0, "no dust")
	figs.clear()
	figs.free()
