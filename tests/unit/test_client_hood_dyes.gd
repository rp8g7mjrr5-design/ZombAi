extends TestCase
## Client stream: gear sets, so no two travellers look alike: hoods in four wool shades (Carved.hood_dye).


func test_every_shade_turns_up_and_holds_per_traveller() -> void:
	var seen := {}
	for sd in 200:
		var d := Carved.hood_dye(sd)
		check_eq(Carved.hood_dye(sd), d, "steady per traveller")
		check(d >= 0 and d < Palette.HOOD_WOOLS.size(), "a real wool")
		seen[d] = int(seen.get(d, 0)) + 1
	check_eq(seen.size(), Palette.HOOD_WOOLS.size(), "every shade turns up")
	for d in seen:
		check(int(seen[d]) > 25, "none rare (%d: %d of 200)" % [d, int(seen[d])])


func test_the_old_grey_is_unchanged() -> void:
	check(Carved.hood_colour(0).is_equal_approx(Palette.WOOL.darkened(0.18)), "dye 0 is the old hood, exactly")
	var st := Carved.style({"body": 1, "headwear": 1, "face": 2}, 5)
	st.hood_dye = 0
	var shape := RealBody.shape_of(st)
	check(RealBody.parts_of(shape).has("hood:2"), "the old part key")
	check(not RealBody.key_of(shape).contains(".h"), "and the old body key, so nothing is rebuilt")


func test_a_dyed_hood_is_its_own_part_and_far_colour() -> void:
	var st := Carved.style({"body": 1, "headwear": 1, "face": 2}, 5)
	st.hood_dye = 2
	st.hood_col = Carved.hood_colour(2)
	var shape := RealBody.shape_of(st)
	check(RealBody.parts_of(shape).has("hood:2:2"), "a part per shade")
	check(RealBody.key_of(shape).ends_with(".h2"), "its own body key")
	var found := false
	for p in Carved.parts(st):
		if (p[2] as Color).is_equal_approx(Palette.HOOD_WOOLS[2]):
			found = true
	check(found, "the far figure's hood in the same wool")
	var bare := st.duplicate()
	bare.headwear = 0
	check_eq(int(RealBody.shape_of(bare).hood_dye), 0, "no hood, no dye in the key")
	var dead := Carved.zombai_style(0)
	dead.hood_dye = 3
	check_eq(int(RealBody.shape_of(dead).hood_dye), 0, "the Zombai keep their few shapes")


func _mean(key: String) -> Color:
	var cols: PackedColorArray = RealBody.part_arrays(key, 1).colors
	var m := Color(0, 0, 0)
	for c in cols:
		m += c
	return m / float(maxi(cols.size(), 1))


func test_the_dyed_hood_paints_in_its_wool() -> void:
	var old := _mean("hood:2")
	var slate := _mean("hood:2:3")
	check((slate.b - slate.r) > (old.b - old.r) + 0.03, "the slate hood is bluer than the old grey one")
	RealBody.forget()
