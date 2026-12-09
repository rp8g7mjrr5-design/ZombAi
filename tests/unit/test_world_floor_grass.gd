extends TestCase
## World stream: no grass inside a set piece's walls (RuinLayout.floors, read by is_bare): a
## roofless cottage, the farmhouse and the chapel read as rooms, not hedges, while the grass
## still grows up to their walls outside. Looks only. Puts the world back to Ashgrove.


func test_floors_come_from_walled_pieces() -> void:
	var p := RuinLayout.village(77)
	var walled := (p.pieces as Array).filter(func(x): return str(x.piece) in ["cottage", "chapel"])
	check_eq(RuinLayout.floors(p).size(), walled.size(), "one floor per cottage and the chapel")
	for fp in RuinLayout.floors(RuinLayout.farmstead(5)):
		check((fp.half as Vector2).x > 1.0 and (fp.half as Vector2).y > 1.0, "the farm's floors are room sized")
	check_eq(RuinLayout.floors(RuinLayout.wrecked_cart(3)).size(), 0, "a cart has no floor")


func test_no_grass_inside_a_village_cottage() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var checked := 0
	for r in Ruins.all():
		if r.kind != "abandoned_village":
			continue
		var p := RuinLayout.plan(r)
		for piece in p.pieces:
			if str(piece.piece) != "cottage":
				continue
			var mid := RuinLayout.to_world(r, piece.pos)
			check(RuinLayout.is_bare(mid.x, mid.z), "the cottage floor is bare")
			var out_local: Vector2 = piece.pos + Vector2(0.0, -((piece.size as Vector2).y * 0.5 + 1.5)).rotated(-float(piece.rot))
			var out := RuinLayout.to_world(r, out_local)
			check(not RuinLayout.is_bare(out.x, out.z), "grass grows behind the cottage")
			checked += 1
	check(checked > 0, "the island has a village with cottages")
	WorldGen.reset()
