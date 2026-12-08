extends TestCase
## World stream: the wrecked cart (grade 1), the watchtower, the shepherd's fold, the
## barber-surgeon's house and the watermill (grade 2): each laid out by RuinLayout from its
## site and drawn by RuinKit on the same loot spots. Puts the world back to Ashgrove.

const SEEDS := [1126, 7]
const KINDS := {
	"wrecked_cart": {"yard": RuinLayout.CART_YARD, "loot": ["body", "crate", "sack"]},
	"watchtower": {"yard": RuinLayout.TOWER_YARD, "loot": ["body", "chest", "crate"]},
	"shepherds_fold": {"yard": RuinLayout.FOLD_YARD, "loot": ["body", "crate", "sack"]},
	"barber_surgeon": {"yard": RuinLayout.SURGEON_YARD, "loot": ["body", "chest", "crate", "sack"]},
	"watermill": {"yard": RuinLayout.MILL_YARD, "loot": ["body", "crate", "sack", "sack"]},
	"fishers_hut": {"yard": RuinLayout.FISHER_YARD, "loot": ["body", "crate", "sack"]},
	"toll_bridge": {"yard": RuinLayout.TOLL_YARD, "loot": ["body", "chest", "crate"]},
	"old_mine": {"yard": RuinLayout.MINE_YARD, "loot": ["body", "body", "chest", "crate", "crate", "sack"]},
	# The meadow camp's sacks lie in its standing tents, so their count varies.
	"old_meadow": {"yard": RuinLayout.MEADOW_YARD, "loot": []},
}


func test_every_kind_has_a_set_piece_and_its_loot_on_the_live_islands() -> void:
	var seen := {}
	for s in SEEDS:
		for gen in [WorldGen.ISLAND, WorldGen.ISLAND_HILLS]:
			WorldGen.configure(s, 3000.0, gen)
			var all := RuinLayout.all_loot_spots()
			for r in Ruins.all():
				if not KINDS.has(r.kind):
					continue
				seen[r.kind] = true
				check(RuinLayout.has_plan(r.kind), "%s has a set piece" % r.kind)
				var spec: Dictionary = KINDS[r.kind]
				var spots := RuinLayout.loot_spots(r)
				var kinds := spots.map(func(l): return l.kind)
				kinds.sort()
				if spec.loot.is_empty():
					check(kinds.count("body") == 1 and kinds.count("crate") == 1 and kinds.count("sack") >= 1 \
						and kinds.size() == kinds.count("sack") + 2, "%s's loot %s" % [r.kind, kinds])
				else:
					check_eq(kinds, spec.loot, "%s's loot" % r.kind)
				for l in spots:
					var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
					check(flat < float(spec.yard), "%s's %s inside its yard (%.1f m)" % [r.kind, l.kind, flat])
					check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s's %s sits on the ground" % [r.kind, l.kind])
				for i in spots.size():
					for j in range(i + 1, spots.size()):
						check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "%s's loot spots are apart" % r.kind)
				check_eq(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size(), spots.size(), "the server's loot list holds %s's spots" % r.kind)
				var ps := RuinKit.parts(r)
				check(ps.size() > 8 and ps.size() < 600, "%s inside a small budget (%d parts)" % [r.kind, ps.size()])
				for p in ps:
					var o: Vector3 = p.xform.origin
					check(p.layer in RuinKit.LAYERS, "%s is on a known layer" % p.name)
					check(Vector2(o.x - r.pos.x, o.z - r.pos.z).length() < float(spec.yard) + 1.5, "%s's %s stays on the pad" % [r.kind, p.name])
					check(o.y > Terrain.height(o.x, o.z) - 0.2, "%s's %s is not under the ground" % [r.kind, p.name])
					check(p.color.s < 0.45 and p.color.v > 0.12, "%s's %s is a muted natural" % [r.kind, p.name])
				for l in spots:
					var on := ps.filter(func(p): return (p.name == l.kind or p.name == "body_cloak" and l.kind == "body") \
						and Vector2(p.xform.origin.x - l.pos.x, p.xform.origin.z - l.pos.z).length() < 0.05)
					check(on.size() == 1, "%s's %s drawn on its spot" % [r.kind, l.kind])
	for k in KINDS:
		check(seen.has(k), "the islands have a %s" % k)
	WorldGen.reset()


func test_same_seed_same_layout() -> void:
	for f in [RuinLayout.wrecked_cart, RuinLayout.watchtower, RuinLayout.fold, RuinLayout.surgeon, \
			RuinLayout.fisher, RuinLayout.meadow_camp, RuinLayout.mine]:
		check_eq(f.call(42), f.call(42), "deterministic")
		check(str(f.call(42)) != str(f.call(43)), "another seed lays it out differently")
	check_eq(RuinLayout.watermill(42, Vector3.ZERO, Vector2(1, 0)), RuinLayout.watermill(42, Vector3.ZERO, Vector2(1, 0)), "deterministic")
	check_eq(RuinLayout.toll_house(42, Vector3.ZERO, Vector2(1, 0)), RuinLayout.toll_house(42, Vector3.ZERO, Vector2(1, 0)), "deterministic")


func test_the_watchtower_stands_tall_and_far() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var towers := Ruins.all().filter(func(r): return r.kind == "watchtower")
	check(towers.size() >= 1, "the live island has watchtowers")
	for r in towers:
		var top := 0.0
		for p in RuinKit.parts(r):
			if p.name == "tower_wall":
				check(p.far, "its walls are drawn far")
				var o: Vector3 = p.xform.origin
				top = maxf(top, o.y - Terrain.height(o.x, o.z) + absf(p.xform.basis.y.y) * 0.5)
		check(top > 9.5 and top < 12.5, "it stands 10-12 m (%.1f)" % top)
	WorldGen.reset()


func test_the_mill_wheel_faces_the_river() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var mills := Ruins.all().filter(func(r): return r.kind == "watermill")
	check(mills.size() >= 1, "the live island has a watermill")
	for r in mills:
		var p := RuinLayout.plan(r)
		var wheel: Dictionary = p.pieces.filter(func(x): return x.piece == "wheel")[0]
		var w := RuinLayout.to_world(r, wheel.pos)
		check(WorldGen.river_distance(w.x, w.z) < WorldGen.river_distance(r.pos.x, r.pos.z), "the wheel is on the river side of the mill")
	for seed in range(1, 40):
		var dir := Vector2.from_angle(seed * 0.7)
		var p := RuinLayout.watermill(seed, Vector3.ZERO, dir)
		var house: Dictionary = p.pieces[0]
		var wheel: Dictionary = p.pieces[1]
		check(((wheel.pos as Vector2) - (house.pos as Vector2)).normalized().dot(dir) > 0.95, "the wheel stands at the water end (seed %d)" % seed)
	WorldGen.reset()


## These kinds had no loot before: no ruin that already had spots moved.
func test_no_older_ruin_moved() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var keys := RuinLayout.all_loot_spots().map(func(l): return Loot.key(l))
	for k in keys:
		check(keys.count(k) == 1, "loot key %s is unique" % k)
	var village: Dictionary = Ruins.all().filter(func(r): return r.kind == "abandoned_village")[0]
	check_eq(RuinLayout.plan(village), RuinLayout.village(int(village.layout_seed), village.pos), "the village's plan is unchanged")
	WorldGen.reset()
