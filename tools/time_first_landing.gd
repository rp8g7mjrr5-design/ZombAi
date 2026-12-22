extends SceneTree
## Times a cold first landing on a big island, step by step: every roll WorldCache.roll() makes, in
## its order, then the draw in client._on_world_config's order. Basics 3 (fast to load).
##   GV=3 godot --headless --path game -s "$PWD/tools/time_first_landing.gd"   # GV: 3 (live) or 4
## Optional SEED (1126) and SIZE (3000). Prints one line a step and the totals. The headless
## renderer prints "Parameter \"m\" is null" at exit for the drawn nodes: harmless.
## Players run release builds, and the same landing is about a quarter quicker on the 4.3 release
## template than in the editor binary (5.9 s against 7.8 s, integrator 2026-12-20), so quote the
## template's number, which is what players wait. The first line says which binary ran. To run
## the template (no project export needed, it runs a project folder like the editor does):
##   GV=4 <linux_release.x86_64 from Godot_v4.3-stable_export_templates.tpz> --headless --path game -s "$PWD/tools/time_first_landing.gd"

func _t(label: String, f: Callable) -> void:
	var t := Time.get_ticks_usec()
	f.call()
	print("%-34s %8.1f ms" % [label, (Time.get_ticks_usec() - t) / 1000.0])

## Which Godot binary is running: players wait the release template's time, not the editor's.
static func binary() -> String:
	if OS.has_feature("editor"):
		return "editor binary (players run the release template: quote that number)"
	if OS.has_feature("template_release"):
		return "release template (what players run)"
	return "debug template"


func _init() -> void:
	var gv := int(OS.get_environment("GV")) if OS.get_environment("GV") != "" else WorldGen.ISLAND_HILLS
	var seed := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1126
	var size := float(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 3000.0
	WorldGen.configure(seed, size, gv)
	print("first landing, seed %d, %d m, v%d, on the %s" % [seed, size, gv, binary()])
	# What the client already did at launch, behind the login screen (client.start), so it is not
	# timed as part of a landing: naming Quality here compiles it and RealBody with this script
	# (about 0.8 s headless). Left to the first chunked build (Chunks.quality_range_scale loads
	# Quality), it was timed as that build's "first draw" (builder note 2026-12-15 first-draw).
	Quality.use(Quality.MEDIUM)
	var t0 := Time.get_ticks_usec()
	_t("layout (_ensure)", func(): WorldGen._ensure())
	_t("node_spots", func(): WorldGen.node_spots())
	_t("BeachGen.all", func(): BeachGen.all())
	_t("ResourceNodes.all", func(): ResourceNodes.all())
	_t("Props.scatter", func(): Props.scatter())
	_t("FloraParts.spots", func(): FloraParts.spots())
	_t("CoastDress.parts", func(): CoastDress.parts())
	_t("NodeParts.world_layout", func(): NodeParts.world_layout())
	_t("FloraParts.world_ranked", func(): FloraParts.world_ranked())
	_t("NodeProps.world_plan", func(): NodeProps.world_plan())
	_t("Flora.world_plan", func(): Flora.world_plan())
	_t("scatter_world_plan", func(): WorldBuilder.scatter_world_plan())
	_t("RoadRuts.world_plan", func(): RoadRuts.world_plan())
	_t("FieldWalls.world_plan", func(): FieldWalls.world_plan())
	_t("CountryDressing.world_plan", func(): CountryDressing.world_plan())
	_t("RoadDressing.world_plan", func(): RoadDressing.world_plan())
	_t("RuinKit.world_plan", func(): RuinKit.world_plan())
	_t("BeachProps.world_plan", func(): BeachProps.world_plan())
	_t("TerrainStream.world_plan", func(): TerrainStream.world_plan())
	_t("WorldSolids.all", func(): WorldSolids.all())
	var roll := (Time.get_ticks_usec() - t0) / 1000.0
	print("== roll total %.0f ms" % roll)
	# What the landing still pays for the world file (the rest is written while you are ashore).
	# From source it works the scripts' hash out twice (key and solids_id); a release reads it
	# baked, so that is timed first and taken off.
	WorldCache.dir = "user://world_cache_timing_first"
	var th := Time.get_ticks_usec()
	WorldCache.key()
	WorldCache.solids_id()
	var hash_us := Time.get_ticks_usec() - th
	th = Time.get_ticks_usec()
	WorldCache.save_later()
	var save_us := maxi(0, Time.get_ticks_usec() - th - hash_us)
	print("%-34s %8.1f ms" % ["WorldCache.save_later", save_us / 1000.0])
	t0 += hash_us * 2 # the hashing, timed and in the save, is no part of a player's wait
	var t1 := Time.get_ticks_usec()
	var nodes := []
	_t("TerrainStream.make", func(): nodes.append(TerrainStream.make()))
	_t("_props", func(): nodes.append_array(WorldBuilder._props()))
	_t("Flora.build", func(): nodes.append(Flora.build()))
	_t("RoadDressing.build", func(): nodes.append(RoadDressing.build()))
	_t("RoadRuts.build", func(): nodes.append(RoadRuts.build()))
	_t("FieldWalls.build", func(): nodes.append(FieldWalls.build()))
	_t("Grass.build", func(): nodes.append(Grass.build()))
	_t("NodeProps.build", func(): nodes.append(NodeProps.build()))
	_t("CountryDressing.build", func(): nodes.append(CountryDressing.build()))
	_t("BeachProps.build", func(): nodes.append(BeachProps.build()))
	_t("Lamps.build", func(): nodes.append(Lamps.build()))
	_t("RuinKit.build", func(): nodes.append(RuinKit.build()))
	_t("MoveSolids.ensure", func(): MoveSolids.ensure()) # what the client does
	print("== draw total %.0f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	print("== landing total %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	WorldCache.finish_save()
	for n in nodes:
		n.queue_free()
	quit()
