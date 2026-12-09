extends TestCase
## World stream: the marsh's own country dressing (CountryDressing "peat_cuttings" and
## "sunk_cart"), so a walk across the marsh passes something too. Version 4 only.


func _island(s: int) -> void:
	WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)


func test_the_marsh_has_peat_cuttings_and_sunk_carts() -> void:
	var seen := {}
	var marsh := 0
	for s in [1126, 7, 99]:
		_island(s)
		for sp in CountryDressing.spots():
			var b := WorldGen.biome_at(sp.pos.x, sp.pos.y)
			if b == "marsh":
				marsh += 1
			if sp.kind in ["peat_cuttings", "sunk_cart"]:
				seen[sp.kind] = true
				check(b in ["marsh", "moor"], "%s stands on marsh or moor, not %s" % [sp.kind, b])
	check(seen.has("peat_cuttings") and seen.has("sunk_cart"), "both turn up (%s)" % str(seen.keys()))
	check(marsh >= 6, "the marsh is dressed (%d spots)" % marsh)
	WorldGen.reset()


func test_peat_stooks_and_a_cart_wheel() -> void:
	var out: Array = []
	CountryDressing.dress(out, {"kind": "peat_cuttings", "pos": Vector2(0.0, 0.0), "yaw": 0.0, "seed": 3})
	var turves := out.filter(func(p): return p.name == "peat_turf").size()
	check(turves >= 12, "three to five stooks of four turves (%d)" % turves)
	out.clear()
	CountryDressing.dress(out, {"kind": "sunk_cart", "pos": Vector2(0.0, 0.0), "yaw": 0.0, "seed": 3})
	var names := {}
	for p in out:
		names[p.name] = true
		check(p.color.s < 0.45 and p.color.v > 0.12, "%s is muted" % p.name)
	check(names.has("cart_bed") and names.has("cart_wheel"), "a cart bed and a wheel above the bog")
