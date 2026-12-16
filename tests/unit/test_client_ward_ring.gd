extends TestCase
## Client: see the hearth ward (follow-up from the hearth ward). In build mode, while a lit
## brazier of yours stands on your claim, a faint warm band lies just inside your pegs: the
## line the Zombai can't rise inside. The client reads it by the server's own rule
## (BuildPieces.ward_centres) from the pieces and fires it was sent. On Ashgrove; puts lists back.

const Claim := preload("res://tests/unit/test_gameplay_build_claim.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	BuildPieces.wards = []
	Benches.publish([])
	WorldGen.reset()


## Fern's claim and a brazier on it, as a state, or {} when no ground was found.
func _camp() -> Dictionary:
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var at: Vector2 = c._open()
	var bench: Dictionary = d._bench(at)
	var st := BuildPieces.new_state()
	var stone := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "claim", at + Vector2(2.0, 0.0), 0.0, bench))
	BuildPieces.publish(BuildPieces.list(st))
	for i in 60:
		var q := at + Vector2(cos(i * 0.9), sin(i * 0.9)) * (5.0 + float(i % 6) * 3.0)
		if BuildPieces.plan(st, "Fern", "brazier", q, 0.0, bench).ok:
			var b := BuildPieces.add(st, BuildPieces.plan(st, "Fern", "brazier", q, 0.0, bench))
			return {"state": st, "stone": stone, "brazier": b}
	return {}


func test_a_lit_brazier_wards_your_claim_on_the_client() -> void:
	WorldGen.reset()
	var camp := _camp()
	check(not camp.is_empty(), "found ground for a camp")
	if camp.is_empty():
		_clear()
		return
	var st: Dictionary = camp.state
	var stone: Dictionary = camp.stone
	var fire := BuildPieces.brazier_fire(camp.brazier)
	var mine := BuildPieces.mine_state(BuildPieces.from_wire(BuildPieces.to_wire(st, "Fern")))
	check(BuildMode.lit_wards(mine, []).is_empty(), "no fire, no ward")
	var far := [{"id": 7, "pos": fire + Vector3(4.0, 0.0, 0.0), "left": 60.0}]
	check(BuildMode.lit_wards(mine, far).is_empty(), "a campfire nearby is not the brazier's")
	var lit := [{"id": 7, "pos": fire, "left": 60.0}]
	var wards := BuildMode.lit_wards(mine, lit)
	check_eq(wards.size(), 1, "the brazier burns: one ward")
	if wards.size() == 1:
		var w: Vector3 = wards[0]
		check(Vector2(w.x, w.y).distance_to(stone.at as Vector2) < 0.05, "round your stone")
		check_near(w.z, BuildPieces.claim_radius(st, stone), 0.05, "as far as your claim")
		# The server's ward agrees.
		check_eq(BuildPieces.ward_centres(st, [int(camp.brazier.id)]).size(), 1, "the server wards it too")
	var theirs := BuildPieces.mine_state(BuildPieces.from_wire(BuildPieces.to_wire(st, "Bram")))
	check(BuildMode.lit_wards(theirs, lit).is_empty(), "Bram sees no ward of his own there")
	_clear()


func test_the_band_lies_on_the_ground_inside_the_pegs() -> void:
	WorldGen.reset()
	var at := Vector2(40.0, -30.0)
	var r := BuildPieces.CLAIM_RADIUS
	var band := BuildPieceProps.ward_band(at, r)
	var most := ceili(TAU * (r - BuildPieceProps.WARD_IN) / BuildPieceProps.WARD_STEP)
	check(band.size() > 0 and band.size() <= most, "%d strips, at most %d" % [band.size(), most])
	for t in band:
		var o: Vector3 = (t as Transform3D).origin
		var d := Vector2(o.x, o.z).distance_to(at)
		check(d < r and d > r - BuildPieceProps.WARD_IN - 0.1, "just inside the pegs (%.2f)" % d)
		var g := Terrain.height(o.x, o.z)
		check(absf(o.y - g - BuildPieceProps.WARD_LIFT) < 0.25, "on the ground (%.2f over)" % (o.y - g))
		var b := (t as Transform3D).basis
		check(b.y.length() < 0.05, "flat")
		check(b.x.length() <= BuildPieceProps.WARD_STEP * 1.2, "short strips")
	check(BuildPieceProps.ward_band(at, r + 3.0).size() >= band.size(), "more round a grown claim")
	WorldGen.reset()


func test_build_mode_shows_the_ward_and_hides_it() -> void:
	WorldGen.reset()
	var bp := BuiltPieces.new()
	bp.setup()
	var stone := {"id": 1, "kind": "claim", "pos": Vector3(40, 0, -30), "turn": 0.0, "legs": 0.0, "mine": true, "open": false, "hp": 1.0}
	var ward := Vector3(40.0, -30.0, BuildPieces.CLAIM_RADIUS)
	bp.show_claims([stone], Vector3(40, 0, -30))
	check(not bp.ward_shown(), "an unlit claim has pegs and no band")
	bp.show_claims([stone], Vector3(40, 0, -30), [ward])
	check(bp.ward_shown(), "a lit one has its band")
	var ring: MultiMeshInstance3D = bp.get_node("WardRing")
	check_eq(ring.multimesh.instance_count, BuildPieceProps.ward_band(Vector2(40, -30), BuildPieces.CLAIM_RADIUS).size(), "laid round the claim")
	var tint: Color = ring.material_override.albedo_color
	check(tint.a <= 0.3, "faint (alpha %.2f)" % tint.a)
	check(tint.r > tint.b, "warm")
	check_eq(ring.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "light casts no shadow")
	bp.hide_claims()
	check(not bp.ward_shown(), "hidden with the hammer away")
	bp.show_claims([stone], Vector3(40, 0, -30), [ward])
	check(bp.ward_shown(), "back with the hammer")
	bp.show_claims([stone], Vector3(40, 0, -30))
	check(not bp.ward_shown(), "gone when the brazier burns out")
	bp.free()
	_clear()
