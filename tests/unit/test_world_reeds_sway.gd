extends TestCase
## World stream: reeds sway in the wind (follow-up from #316). The reed blades and their seed
## heads draw with their own foliage materials whose sway is in world metres (Emberlight
## `sway_world`), so a 9 cm wide blade bends visibly at its tip and its head moves with it.


func test_reed_layers_sway_in_world_metres() -> void:
	var blades := Flora.layer_material("ReedBlades")
	var heads := Flora.layer_material("ReedHeads")
	check(blades != heads, "blades and heads have their own materials")
	check(blades.shader == Emberlight.shader("foliage"), "the blades are foliage (they sway)")
	check(heads.shader == Emberlight.shader("foliage"), "and so are the heads")
	check_eq(float(blades.get_shader_parameter("sway_world")), Flora.REED_SWAY, "a blade's tip sways REED_SWAY metres")
	check(Flora.REED_SWAY > 0.05 and Flora.REED_SWAY < 0.3, "enough to see, not a gale (%.2f m)" % Flora.REED_SWAY)
	check(float(blades.get_shader_parameter("sway_fixed")) < 0.0, "a blade bends more toward its tip")
	check(is_equal_approx(float(heads.get_shader_parameter("sway_fixed")), 0.72 * 0.72), "a head moves as its blade does at 0.72 of its height")
	check(Flora.layer_material("ReedBlades") == blades, "the same material every time")
	check(Emberlight.count() <= 24, "within the art bible's 24-material budget (%d)" % Emberlight.count())


func test_birch_crowns_sway_with_the_reeds() -> void:
	var crowns := Flora.layer_material("BirchCrowns")
	check(crowns == Flora.layer_material("ReedBlades"), "the crowns share the blades' material: no new material")
	check(float(crowns.get_shader_parameter("sway_fixed")) < 0.0, "a crown bends from its foot, where the trunk holds it")


func test_other_flora_keeps_its_materials() -> void:
	check(Flora.layer_material("LilyPads") == Emberlight.material("solid"), "lily pads stay still")
	check(Flora.layer_material("BirchBark") == Emberlight.painted("bark"), "birch bark is still painted bark")


func test_the_shader_offers_world_sway() -> void:
	var code: String = Emberlight.shader("foliage").code
	check(code.contains("sway_world"), "the foliage shader has a world-unit sway")
	check(code.contains("inverse(mat3(MODEL_MATRIX))"), "turned back into mesh units before it is added")
