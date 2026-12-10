extends TestCase
## Client stream: they falter (ZombaiFigures.falters): one that starts to reel with no blow on it
## grunts once; one reeling from your own blow doesn't (the blow has its own sounds).


func test_what_counts_as_a_falter() -> void:
	check(ZombaiFigures.falters("hunt", "stagger", INF), "coming on, then reeling unstruck")
	check(not ZombaiFigures.falters("hunt", "stagger", 0.1), "just struck: that's the blow's reel")
	check(not ZombaiFigures.falters("stagger", "stagger", INF), "already reeling: once only")
	check(not ZombaiFigures.falters("grab", "stagger", INF), "out of a grab: a parry, not a falter")
	check(not ZombaiFigures.falters("hunt", "hunt", INF), "nothing happened")


func test_a_faltering_walker_grunts_once() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	figs.ground = Callable()
	var view := ZombaiView.new()
	view.feed(PackedFloat32Array([11.0, 0.0, 3.0, 0.0, float(Gloam.STATES.find("hunt")), 0.0, 0.0]), 0.0)
	for i in 5:
		figs.sync(view, 0.016 * i, 0.016)
	view.feed(PackedFloat32Array([11.0, 0.0, 3.0, 0.0, float(Gloam.STATES.find("stagger")), 0.0, 0.0]), 0.1)
	for i in 10:
		figs.sync(view, 0.1 + 0.016 * i, 0.016)
	check_eq(int(figs._figs[11].get("falter_grunts", 0)), 1, "one grunt")
	figs.clear()
	figs.free()
