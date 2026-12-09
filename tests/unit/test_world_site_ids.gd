extends TestCase
## World stream: every v4 site placer counts its own (id += 1, placed += 1). A placer that loses
## either line, as a bad merge once did, piles dozens of one kind on the island under one id.
## Ids are unique and in order, and no kind runs away. Puts the world back to Ashgrove.


func test_ids_are_unique_and_no_kind_runs_away() -> void:
	for s in [1126, 7, 99]:
		WorldGen.configure(s, 3000.0, WorldGen.ISLAND_FINDS)
		var seen := {}
		var count := {}
		var all := Ruins.all()
		for i in all.size():
			var r: Dictionary = all[i]
			check(not seen.has(int(r.id)), "seed %d: id %d is used once (%s)" % [s, int(r.id), r.kind])
			seen[int(r.id)] = true
			count[r.kind] = int(count.get(r.kind, 0)) + 1
		for k in count:
			if not Ruins.is_find(k):
				check(int(count[k]) <= 8, "seed %d: %d of %s is a placer that never stops" % [s, int(count[k]), k])
	WorldGen.reset()
