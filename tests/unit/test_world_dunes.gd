extends TestCase
## World stream: generator v4's dune ridge along the back of the sand (IslandGen.V4_DUNE_*),
## "a back edge you climb over", while the waterline and v3 stay as they are. Puts the world
## back to Ashgrove.


## Heights along 90 rays from the heart, where the outline's shape is in [lo, hi).
func _band(gen: int, lo: float, hi: float) -> PackedFloat32Array:
	WorldGen.configure(1126, 3000.0, gen)
	Terrain.height(0.0, 0.0)
	var L: Dictionary = WorldGen._L
	var out := PackedFloat32Array()
	for k in 90:
		var a := TAU * k / 90.0
		for d in range(800, 1500, 2):
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(a) * float(d)
			var s := IslandGen.shape(L, p.x, p.y)
			if s >= lo and s < hi:
				out.append(Terrain.height(p.x, p.y))
	return out


func test_version_four_raises_dunes_at_the_back_of_the_sand() -> void:
	var lo := IslandGen.V4_DUNE_AT - IslandGen.V4_DUNE_HALF
	var hi := IslandGen.V4_DUNE_AT + IslandGen.V4_DUNE_HALF
	var v3 := _band(WorldGen.ISLAND_HILLS, lo, hi)
	var v4 := _band(WorldGen.ISLAND_FINDS, lo, hi)
	check_eq(v3.size(), v4.size(), "the same ground sampled")
	var raised := 0
	var most := 0.0
	for i in v3.size():
		var d := v4[i] - v3[i]
		if d > 1.0:
			raised += 1
		most = maxf(most, d)
	check(raised > v3.size() / 10, "the ridge stands over a metre along much of the coast (%d of %d)" % [raised, v3.size()])
	check(raised < v3.size() * 0.6, "and breaks into humps and gaps (%d of %d)" % [raised, v3.size()])
	check(most <= IslandGen.V4_DUNE_H + 0.01 or most > 5.0, "no dune taller than %.1f m (%.2f; a find's pad aside)" % [IslandGen.V4_DUNE_H, most])
	WorldGen.reset()


func test_the_waterline_stays_put() -> void:
	var v3 := _band(WorldGen.ISLAND_HILLS, 0.975, 1.0)
	var v4 := _band(WorldGen.ISLAND_FINDS, 0.975, 1.0)
	var moved := 0
	for i in v3.size():
		if absf(v4[i] - v3[i]) > 0.05:
			moved += 1
	check(moved < v3.size() / 100, "the wet sand and the sea are v3's (%d of %d moved)" % [moved, v3.size()])
	WorldGen.reset()
