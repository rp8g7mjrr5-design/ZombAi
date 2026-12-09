extends TestCase
## Client: build mode shows where claimed land ends (milestone 2). A ring of pegs round each
## boundary stone near you, pale round your own, smoulder red round anyone else's; laid out
## once per change to the claims, hidden when you put the hammer away.


func test_pegs_ring_the_claim_on_the_ground() -> void:
	WorldGen.reset()
	var at := Vector2(40.0, -30.0)
	var pegs := BuildPieceProps.claim_pegs(at)
	var most := ceili(TAU * BuildPieces.CLAIM_RADIUS / BuildPieceProps.CLAIM_PEG_GAP)
	check(pegs.size() > 0 and pegs.size() <= most, "%d pegs, at most %d" % [pegs.size(), most])
	for t in pegs:
		var o: Vector3 = (t as Transform3D).origin
		var d := Vector2(o.x, o.z).distance_to(at)
		check(absf(d - BuildPieces.CLAIM_RADIUS) < 0.01, "on the claim's edge (%.2f)" % d)
		var foot := o.y - BuildPieceProps.CLAIM_PEG.y * 0.5
		check(foot < Terrain.height(o.x, o.z) and foot > Terrain.height(o.x, o.z) - 0.2, "standing in the ground")
	WorldGen.reset()


func test_rings_show_yours_and_theirs_and_hide() -> void:
	WorldGen.reset()
	var bp := BuiltPieces.new()
	bp.setup()
	var pieces := [
		{"id": 1, "kind": "claim", "pos": Vector3(40, 0, -30), "turn": 0.0, "legs": 0.0, "mine": true, "open": false, "hp": 1.0},
		{"id": 2, "kind": "claim", "pos": Vector3(120, 0, -30), "turn": 0.0, "legs": 0.0, "mine": false, "open": false, "hp": 1.0},
		{"id": 3, "kind": "claim", "pos": Vector3(900, 0, 900), "turn": 0.0, "legs": 0.0, "mine": false, "open": false, "hp": 1.0},
		{"id": 4, "kind": "wall", "pos": Vector3(42, 0, -30), "turn": 0.0, "legs": 0.0, "mine": true, "open": false, "hp": 1.0},
	]
	var n := bp.show_claims(pieces, Vector3(40, 0, -30))
	var two := BuildPieceProps.claim_pegs(Vector2(40, -30)).size() + BuildPieceProps.claim_pegs(Vector2(120, -30)).size()
	check_eq(n, two, "your ring and the near neighbour's, not the far one")
	var rings := bp.get_children().filter(func(c): return c.name.begins_with("ClaimRing"))
	check_eq(rings.size(), 2, "two MultiMeshes: yours and theirs")
	check(rings.all(func(r): return r.visible), "both shown")
	check(rings[0].material_override.albedo_color != rings[1].material_override.albedo_color, "tinted apart")
	check_eq(bp.show_claims(pieces, Vector3(40, 0, -30)), n, "the same again lays nothing out anew")
	bp.hide_claims()
	check(rings.all(func(r): return not r.visible), "hidden with the hammer away")
	check_eq(bp.show_claims([], Vector3.ZERO), 0, "no claims, no pegs")
	bp.free()
	BuildPieces.publish([])
	WorldGen.reset()
