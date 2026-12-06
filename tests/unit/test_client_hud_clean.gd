extends TestCase
## The cleaner HUD (owner, 2026-12-06: menus and HUD should feel like a finished game): no
## dev numbers on screen, words over the world get a soft band instead of a box.

const ClientScript := preload("res://client/client.gd")


func test_top_line_has_no_coordinates() -> void:
	var t: String = ClientScript.hud_text("Ashgrove", 3)
	check_eq(t, "Ashgrove  ·  3 online")
	check(not t.contains(","), "no x, z on the HUD")


func test_coordinates_live_in_f3() -> void:
	var p := PerfOverlay.new()
	p.setup(Theme.new())
	p.where = "120, -45"
	p.visible = true
	p.step(0.3)
	check(p.text().ends_with("\n120, -45"), p.text())
	p.free()


func test_notice_band_hugs_the_words() -> void:
	check_eq(NoticeLine.band_width(100.0), 100.0 + NoticeLine.BAND_PAD * 2.0)
	check_eq(NoticeLine.band_width(5000.0), NoticeLine.WIDTH, "never wider than the notice")
	check(NoticeLine.BAND_ALPHA <= 0.6, "a soft band, not a slab")


func test_band_colour_is_a_calm_dark() -> void:
	check(HudStyle.BAND.v < 0.1, "dark")
	check(HudStyle.saturation(HudStyle.BAND) < 0.45, "not tinted loud")
