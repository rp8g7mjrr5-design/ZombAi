extends TestCase
## World stream: the walled abbey and the garrison fort (grade 3) and the fallen castle
## (grade 4), each laid out by RuinLayout from its site and drawn by RuinKit on the same loot
## spots: a curtain wall with its gate, towers, the keep, and the biggest hauls on the island.
## Puts the world back to Ashgrove.

const SEEDS := [1126, 7]
const KINDS := {
	"walled_abbey": {"yard": RuinLayout.ABBEY_YARD, "loot": ["body", "body", "body", "chest", "crate", "crate", "sack", "sack"]},
	"garrison_fort": {"yard": RuinLayout.FORT_YARD, "loot": ["body", "body", "body", "chest", "crate", "crate", "crate", "sack", "sack"]},
	"fallen_castle": {"yard": RuinLayout.CASTLE_YARD,
		"loot": ["body", "body", "body", "body", "body", "chest", "chest", "chest", "chest", "crate", "crate", "crate", "sack", "sack"]},
}


func test_every_stronghold_has_its_set_piece_and_loot_on_the_live_islands() -> void:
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
				check_eq(kinds, spec.loot, "%s's loot" % r.kind)
				for l in spots:
					var flat := Vector2(l.pos.x - r.pos.x, l.pos.z - r.pos.z).length()
					check(flat < float(spec.yard), "%s's %s inside its yard (%.1f m)" % [r.kind, l.kind, flat])
					check(absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) < 0.001, "%s's %s sits on the ground" % [r.kind, l.kind])
				for i in spots.size():
					for j in range(i + 1, spots.size()):
						check(spots[i].pos.distance_to(spots[j].pos) > 1.5, "%s's loot spots %d and %d are apart" % [r.kind, i, j])
				check_eq(all.filter(func(l): return l.get("ruin_id", -1) == r.id).size(), spots.size(), "the server's loot list holds %s's spots" % r.kind)
				var ps := RuinKit.parts(r)
				check(ps.size() > 100 and ps.size() < 1400, "%s inside its budget (%d parts)" % [r.kind, ps.size()])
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
	for f in [RuinLayout.abbey, RuinLayout.fort, RuinLayout.castle]:
		check_eq(f.call(42), f.call(42), "deterministic")
		check(str(f.call(42)) != str(f.call(43)), "another seed lays it out differently")


func test_the_walls_leave_a_gate_open() -> void:
	for seed in range(1, 30):
		for f in [RuinLayout.abbey, RuinLayout.fort, RuinLayout.castle]:
			var p: Dictionary = f.call(seed)
			var curtain: Dictionary = p.pieces.filter(func(x): return x.piece == "curtain")[0]
			var pts: Array = curtain.points
			var g: int = curtain.gate
			var a: Vector2 = pts[g]
			var b: Vector2 = pts[(g + 1) % pts.size()]
			var mid := (a + b) * 0.5
			# No length of wall stands in the gate: walk the edge the way the kit cuts it.
			var n := maxi(1, int(ceil(a.distance_to(b) / 2.4)))
			var blocked := false
			for i in n:
				var s := a.distance_to(b) / float(n) * (float(i) + 0.5)
				var c := a + (b - a).normalized() * s
				if absf(s - a.distance_to(b) * 0.5) >= float(curtain.gate_w) * 0.5 and c.distance_to(mid) < 1.0:
					blocked = true
			check(not blocked, "seed %d: the gate is open" % seed)
			check(mid.length() > 10.0, "seed %d: the gate is in the outer wall" % seed)


func test_the_castle_keep_stands_tall_and_far() -> void:
	WorldGen.configure(1126, 3000.0, WorldGen.ISLAND_HILLS)
	var castles := Ruins.all().filter(func(r): return r.kind == "fallen_castle")
	check(castles.size() >= 1, "the live island has its castle")
	for r in castles:
		var keep: Dictionary = RuinLayout.plan(r).keep
		check(float(keep.height) >= 16.0 and float(keep.height) <= 18.0, "the keep is 16-18 m (%.1f)" % float(keep.height))
		var top := 0.0
		for p in RuinKit.parts(r):
			if p.name == "tower_wall" and p.far:
				var o: Vector3 = p.xform.origin
				top = maxf(top, o.y - Terrain.height(o.x, o.z) + p.xform.basis.y.length() * 0.5)
		check(top > 15.0, "something of it stands over 15 m and is drawn far (%.1f)" % top)
	WorldGen.reset()
