extends SceneTree
## Times a return landing on a big island, step by step: the world file this machine wrote on its
## last visit read back (WorldCache.warm), then the draw in client._on_world_config's order.
## Basics 3 (fast to load). Run it twice: the first run (no file yet) rolls and writes the file,
## the second reads it, which is what a returning player waits for.
##   GV=3 godot --headless --path game -s "$PWD/tools/time_return_landing.gd"   # GV: 3 (live) or 4
## Optional SEED (1126), SIZE (3000) and DIR (user://world_cache_timing). Prints one line a step.
## The headless renderer prints "Parameter \"m\" is null" at exit for the drawn nodes: harmless.

func _t(label: String, f: Callable) -> void:
	var t := Time.get_ticks_usec()
	f.call()
	print("%-34s %8.1f ms" % [label, (Time.get_ticks_usec() - t) / 1000.0])

func _init() -> void:
	var gv := int(OS.get_environment("GV")) if OS.get_environment("GV") != "" else WorldGen.ISLAND_HILLS
	var seed := int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1126
	var size := float(OS.get_environment("SIZE")) if OS.get_environment("SIZE") != "" else 3000.0
	WorldCache.force_enabled = true
	WorldCache.dir = OS.get_environment("DIR") if OS.get_environment("DIR") != "" else "user://world_cache_timing"
	WorldGen.configure(seed, size, gv)
	# What the client already did at launch, behind the login screen (client.start), so it is not
	# timed as part of a landing: naming Quality here compiles it and RealBody with this script
	# (about 0.8 s headless). Left to the first chunked build (Chunks.quality_range_scale loads
	# Quality), it was timed as that build's "first draw" (builder note 2026-12-15 first-draw).
	Quality.use(Quality.MEDIUM)
	var t0 := Time.get_ticks_usec()
	var how := [""]
	_t("key (sources hash, baked in a release)", func(): WorldCache.key(); WorldCache.solids_id())
	t0 = Time.get_ticks_usec()
	_t("WorldCache.warm", func(): how[0] = WorldCache.warm())
	print("return landing, seed %d, %d m, v%d: world data %s" % [seed, size, gv, how[0]])
	# Running from source, warm() works the scripts' hash out again (key, solids_id, about 0.5 s
	# of it): a release reads it baked, so take that off for what a player waits for.
	var t1 := Time.get_ticks_usec()
	var nodes := []
	_t("_environment + _sun", func(): nodes.append(WorldBuilder._environment()); nodes.append(WorldBuilder._sun()))
	_t("TerrainStream.make", func(): nodes.append(TerrainStream.make()))
	_t("_water", func(): nodes.append(WorldBuilder._water()))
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
	_t("Workbench.build", func(): nodes.append(Workbench.build()))
	_t("CampfireProps.build", func(): nodes.append(CampfireProps.build()))
	_t("Motes.build", func(): nodes.append(Motes.build()))
	_t("WorldSolids.ensure", func(): WorldSolids.ensure()) # what WorldBuilder.build calls: all() would make all 25,000 from the packed file (about 140 ms no landing pays)
	_t("RuinKit.build", func(): nodes.append(RuinKit.build()))
	_t("MoveSolids.ensure", func(): MoveSolids.ensure()) # the client files them; all() would make every one
	print("== draw total %.0f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	print("== landing total %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for n in nodes:
		n.queue_free()
	quit()
