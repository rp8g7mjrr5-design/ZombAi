extends TestCase
## The bot test's bow round (behaviour gameplay_bow): when the pair's second walker steps nearer
## on the line, the bow's one target is the second, so the arrow meant for ours is screened.
## The behaviour counts that and looses another instead of failing (main red, 2026-12-12).

const BowBehaviour := preload("res://tests/bot_test/behaviours/gameplay_bow.gd")
const ServerScript := preload("res://server/server.gd")


func _walker(id: int, at: Vector3) -> Dictionary:
	return {"id": Gloam.target_key(id), "pos": at, "radius": Gloam.radius("walker")}


func test_the_nearer_walker_on_the_line_takes_the_arrow() -> void:
	var from := Vector3.ZERO
	var ours := _walker(7, Vector3(0.0, 0.0, 9.0))
	var second := _walker(8, Vector3(0.1, 0.0, 6.0))
	var hit := Weapons.targets_hit(from, 0.0, Weapons.RANGED[0], "heavy", [ours, second])
	check_eq(hit, ["w8"], "a bow strikes only the nearest: the second screens ours")
	check_eq(Weapons.targets_hit(from, 0.0, Weapons.RANGED[0], "heavy", [ours]), ["w7"],
		"with the second out of the line, ours is struck")


func test_a_screened_shot_is_told_apart() -> void:
	check(BowBehaviour.took_for_ours([8], 7, 8), "the second took it")
	check(not BowBehaviour.took_for_ours([7], 7, 8), "ours took it")
	check(not BowBehaviour.took_for_ours([7, 8], 7, 8), "both struck: ours was hit")
	check(not BowBehaviour.took_for_ours([8], 7, -1), "no pair this round (the ambush)")
	check(not BowBehaviour.took_for_ours([], 7, 8), "a miss is not a screen")


func test_spares_fit_in_the_quiver() -> void:
	# The ambush round, the hunting round and every spare must fit in the arrows /archery hands out.
	check(BowBehaviour.FAR_SHOTS + BowBehaviour.MAX_SHOTS + BowBehaviour.SCREEN_SPARES <= ServerScript.ARCHERY_ARROWS,
		"every shot the bow round may loose is in the quiver")
