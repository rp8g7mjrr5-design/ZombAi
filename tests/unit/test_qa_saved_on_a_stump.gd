extends TestCase
## The bot test's persistence check (tests/bot_test/verify_store.gd) reads a save in a fresh
## process, where every node stands: a bot saved on the stump of a tree it felled must still read
## back exactly where the server saved it.

const VerifyStore := preload("res://tests/bot_test/verify_store.gd")


func test_a_bot_saved_on_a_stump_reads_back_where_it_was() -> void:
	# CI 2026-12-23, main red: bot 7 stood beside the ash it had just emptied (node 3).
	var at := Vector3(-14.43541, 0.5, 9.984348)
	MoveSolids.set_nodes_down([])
	check(_loaded(at).distance_to(at) > 0.05, "a standing ash pushes it, as it did in CI")
	VerifyStore.clear_nodes()
	check(_loaded(at).distance_to(at) < 0.001, "loaded at %s" % _loaded(at))
	MoveSolids.set_nodes_down([])


func test_what_never_goes_away_still_settles_a_load() -> void:
	VerifyStore.clear_nodes()
	var bench := Vector3(Crafting.WORKBENCH_XZ.x, 0.0, Crafting.WORKBENCH_XZ.y)
	bench.y = Terrain.height(bench.x, bench.z)
	check(_loaded(bench).distance_to(bench) > 0.05, "nobody loads inside the spawn bench")
	MoveSolids.set_nodes_down([])


func _loaded(at: Vector3) -> Vector3:
	return CharacterData.position(CharacterData.normalize({"name": "Stump", "x": at.x, "y": at.y, "z": at.z}))
