extends TestCase
## World stream: on open farmland the tall grass hides the low dressing (skeps, a plough), so the
## farmland's table leans to what stands over it: haycocks, dead trees and wayside crosses.


func test_farmland_leans_to_what_stands_over_the_grass() -> void:
	var tall := 0.0
	var total := 0.0
	for e in CountryDressing.BY_BIOME.farmland:
		total += float(e[1])
		if str(e[0]) in ["haycocks", "dead_tree", "wayside_cross"]:
			tall += float(e[1])
	check(tall / total >= 0.5, "half the farmland's dressing stands over the grass (%.0f%%)" % (100.0 * tall / total))
