extends TestCase
## Gameplay: wading through marsh water (world's request "a slower wade through marsh water").
## On a v3 island the walk is slower where the ground is under the water in the marsh, the same
## on the server (Movement.step) and in the client's prediction, and the step sloshes. Dry
## ground, v2 islands and Ashgrove keep the full walk. Every test puts Ashgrove back.

const SEED := 1126
const SIZE := 3000.0


func _done() -> void:
	WorldGen.reset()
	ResourceNodes.reset()


## A lily bed's spot: a marsh pool (Flora puts them only in marsh water of a set depth).
func _marsh_pool() -> Vector3:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND_HILLS)
	ResourceNodes.reset()
	for s in FloraParts.spots():
		if s.kind == "lilies":
			var p: Vector3 = s.pos
			var g := Vector3(p.x, Terrain.height(p.x, p.z), p.z)
			if Wade.factor(g) < Wade.SPEED + 0.05:
				return g
	return Vector3.INF


func test_a_marsh_pool_is_waded_slower_on_the_server_step() -> void:
	var g := _marsh_pool()
	check(g != Vector3.INF, "a v3 island has a deep enough marsh pool")
	if g == Vector3.INF:
		_done()
		return
	check(g.y < Terrain.water_level(), "the pool's floor is under the water")
	check(Wade.wading(g), "you wade there")
	var dt := GameConfig.TICK_DT
	var p := Movement.step(g, Vector2(0, 1), dt)
	var moved := Vector2(p.x - g.x, p.z - g.z).length()
	check(moved < GameConfig.WALK_SPEED * dt * (Wade.SPEED + 0.06), "slower in the pool (%.3f m in a tick)" % moved)
	check(moved > GameConfig.WALK_SPEED * dt * (Wade.SPEED - 0.01), "but still moving at a wade (%.3f)" % moved)
	_done()


func test_dry_ground_and_open_water_keep_the_walk() -> void:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND_HILLS)
	var dry := 0
	var sea := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 400:
		var x := rng.randf_range(-SIZE * 0.5, SIZE * 0.5)
		var z := rng.randf_range(-SIZE * 0.5, SIZE * 0.5)
		var g := Vector3(x, Terrain.height(x, z), z)
		if g.y >= Terrain.water_level():
			dry += 1
			check_eq(Wade.factor(g), 1.0, "dry ground is never a wade")
		elif WorldGen.marsh_at(x, z) < Wade.MARSH_MIN:
			sea += 1
			check_eq(Wade.factor(g), 1.0, "water outside the marsh is not a wade")
	check(dry > 20 and sea > 20, "tried both (%d dry, %d sea)" % [dry, sea])
	_done()


func test_v2_islands_and_ashgrove_never_wade() -> void:
	WorldGen.configure(SEED, SIZE, WorldGen.ISLAND)
	var tried := 0
	for i in 60:
		var x := -SIZE * 0.5 + 25.0 * i
		var g := Vector3(x, Terrain.height(x, 0.0), 0.0)
		if g.y < Terrain.water_level():
			tried += 1
			check_eq(Wade.factor(g), 1.0, "v2 water is never a wade")
	check(tried > 0, "tried some v2 water")
	_done()
	var p := Movement.step(Vector3(0, -10, 0), Vector2(0, 1), 1.0)
	check_near(p.z, GameConfig.WALK_SPEED, 0.001, "Ashgrove walks at full speed")


func test_prediction_agrees_with_the_server_through_the_marsh() -> void:
	var g := _marsh_pool()
	if g == Vector3.INF:
		_done()
		return
	var pred := Prediction.new()
	pred.place(g)
	var server := g
	var dt := GameConfig.TICK_DT
	var move := Vector2(0.6, 0.8)
	for seq in range(1, 31):
		pred.advance(seq, move, dt)
		server = Movement.step(server, move, dt)
	var err := pred.reconcile(server, 30)
	check(err < 0.01, "no rubber-band wading (%.4f m)" % err)
	check(Vector2(server.x - g.x, server.z - g.z).length() < GameConfig.WALK_SPEED * dt * 30.0 * 0.95, "the wade slowed the whole walk")
	_done()


func test_wading_steps_slosh() -> void:
	var g := _marsh_pool()
	if g == Vector3.INF:
		_done()
		return
	var fs := Footsteps.new()
	var me := Node3D.new()
	me.position = g
	var anim := WalkAnim.new()
	anim.stepped = true
	check(bool(fs.pick(1, me, anim, 1, g).wet), "a step in the pool sloshes")
	me.position = Vector3(g.x, Terrain.water_level() + 1.0, g.z)
	check(not bool(fs.pick(1, me, anim, 1, g).wet), "a dry step is the turf step")
	check_eq(fs.wet_streams.size(), Sfx.FOOTSTEP_VARIANTS, "a slosh for every variant")
	me.free()
	_done()


func test_slosh_is_audible_soft_and_its_own() -> void:
	for v in Sfx.FOOTSTEP_VARIANTS:
		var w := Sfx.wade_step(v)
		check_near(float(w.data.size() / 2) / Sfx.RATE, Sfx.WADE_STEP_LENGTH, 0.01, "length")
		var peak := 0
		for i in range(0, w.data.size(), 2):
			peak = maxi(peak, absi(w.data.decode_s16(i)))
		check(peak > 2000, "variant %d is audible (peak %d)" % [v, peak])
		check(peak < 20000, "variant %d stays soft (peak %d)" % [v, peak])
		check(absi(w.data.decode_s16(w.data.size() - 2)) < 200, "variant %d ends without a click" % v)
		check(w.data != Sfx.footstep(v).data, "a slosh, not the turf step")
