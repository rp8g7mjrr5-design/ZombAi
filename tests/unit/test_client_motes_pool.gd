extends TestCase
## Basics 3 (fast to load): the night's ember motes are rolled into two packed arrays and set on
## their MultiMesh as one buffer (Motes.pool, Motes.buffer), not a Dictionary and two
## RenderingServer calls a mote. Every spark must sit and rise exactly where it did before.


## Motes.layout() as it was before the packed pool (2026-12-16), kept here as the reference.
func _old_layout(anchor_list: Array, motes_scale: float = Motes.MAX_SCALE) -> Array:
	var per := Motes.per_anchor(motes_scale)
	var out: Array = []
	out.resize(anchor_list.size() * per)
	for a in anchor_list.size():
		var an: Dictionary = anchor_list[a]
		var k: Array = Motes.KINDS[an.kind]
		var s: float = an.scale
		var spread: float = s * (Motes.TIER2_SPREAD if an.weight > 1.0 else 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = GameConfig.WORLD_SEED + 409 + an.id * 31 + a
		for m in per:
			var ang := rng.randf() * TAU
			var r: float = sqrt(rng.randf_range(k[0] * k[0], k[1] * k[1])) * spread
			var h: float = rng.randf_range(k[2], k[3]) * spread
			var origin: Vector3 = an.pos + Vector3(cos(ang) * r, h, sin(ang) * r)
			var life := rng.randf_range(Motes.LIFE.x, Motes.LIFE.y)
			var size := rng.randf_range(Motes.SIZE.x, Motes.SIZE.y) * (1.25 if an.weight > 1.0 else 1.0)
			var phase := fposmod((float(m) + rng.randf() * 0.6) / per, 1.0)
			out[m * anchor_list.size() + a] = {"origin": origin,
				"custom": Color(phase, 1.0 / life, float(k[4]) * s * float(an.weight), size)}
	return out


func _anchors_with_tall() -> Array:
	var anchors := Motes.anchors()
	# An old ember ash too, so the taller, wider plume's rolls are held as well.
	anchors.append({"pos": Vector3(12.0, 3.0, -7.0), "kind": "ash", "scale": 1.2, "weight": Motes.TIER2_EXTRA, "id": 9001})
	return anchors


func test_the_packed_pool_is_the_old_layout() -> void:
	var anchors := _anchors_with_tall()
	check(anchors.size() > 1, "the world has ember ashes to rise from")
	for sc in [Motes.MAX_SCALE, 1.0, 0.5]:
		var old := _old_layout(anchors, sc)
		check_eq(Motes.layout(anchors, sc), old, "layout() unchanged at motes_scale %s" % sc)
		var p := Motes.pool(anchors, sc)
		var origins: PackedVector3Array = p[0]
		var customs: PackedColorArray = p[1]
		check_eq(origins.size(), old.size(), "one origin a mote")
		check_eq(customs.size(), old.size(), "one custom a mote")
		var same := true
		for i in old.size():
			if origins[i] != old[i].origin or customs[i] != old[i].custom:
				same = false
				break
		check(same, "every spark where it was, at motes_scale %s" % sc)


func test_the_buffer_holds_each_mote() -> void:
	var anchors := _anchors_with_tall()
	var p := Motes.pool(anchors)
	var origins: PackedVector3Array = p[0]
	var customs: PackedColorArray = p[1]
	var buf := Motes.buffer(origins, customs)
	check_eq(buf.size(), origins.size() * 16, "16 floats a mote: transform then custom")
	var ok := true
	for i in origins.size():
		var o := i * 16
		var t := Transform3D(Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]),
			Vector3(buf[o + 2], buf[o + 6], buf[o + 10])), Vector3(buf[o + 3], buf[o + 7], buf[o + 11]))
		var c := Color(buf[o + 12], buf[o + 13], buf[o + 14], buf[o + 15])
		if t != Transform3D(Basis.IDENTITY, origins[i]) or not c.is_equal_approx(customs[i]):
			ok = false
			break
	check(ok, "each mote's slot: an identity basis at its origin, then its phase, rate, rise and size")


func test_build_draws_the_whole_pool() -> void:
	var anchors := _anchors_with_tall()
	var mmi := Motes.build(anchors)
	Motes.fill(mmi)
	var n := anchors.size() * Motes.per_anchor(Motes.MAX_SCALE)
	check_eq(mmi.multimesh.instance_count, n, "the whole High pool")
	check(mmi.multimesh.use_custom_data, "with custom data for the shader")
	check_eq((mmi.get_meta("customs") as PackedColorArray), Motes.pool(anchors)[1], "the live look kept for a regrown node")
	check_eq((mmi.get_meta("ids") as Dictionary).size(), anchors.size(), "every anchor findable by node id")
	mmi.free()
