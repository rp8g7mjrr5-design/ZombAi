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


## The knock is only expected where the shove can drive ours into the second: behind it on the
## line away from the shooter, not beside it or between us (CI 2026-12-17, #709).
func test_a_knock_is_expected_only_behind_on_the_shove_line() -> void:
	var me := Vector2.ZERO
	var ours := Vector2(0.0, 10.0)
	check(BowBehaviour.knock_expected(me, ours, Vector2(0.0, 11.0)), "right behind it: knocked")
	check(BowBehaviour.knock_expected(me, ours, Vector2(0.5, 11.0)), "a little off the line still touches")
	check(not BowBehaviour.knock_expected(me, ours, Vector2(1.2, 10.3)), "beside it: the shove passes by")
	check(not BowBehaviour.knock_expected(me, ours, Vector2(0.0, 9.0)), "between us: it is shoved away from it")
	check(not BowBehaviour.knock_expected(me, ours, Vector2(0.0, 12.5)), "too far back for the shove")
	check(not BowBehaviour.knock_expected(me, ours, Vector2.INF), "no second seen")


## Knocked down mid-round, half the arrows go into the sack: they were never shot (CI 2026-12-23,
## #741: "7 shots left the bow but 10 arrows left the pack", 4 shot, 3 sacked, 3 shot).
func test_arrows_a_fall_left_in_the_sack_were_not_shot() -> void:
	var dropped := int(Sacks.pick({Weapons.ARROW: 6})[Weapons.ARROW])
	check_eq(BowBehaviour.split_loss(6, 6 - dropped, true), Vector2i(dropped, 0), "the sack's share is no shot")
	check_eq(BowBehaviour.split_loss(6, 6 - dropped - 1, true), Vector2i(dropped, 1), "a shot in the same update still counts")
	check_eq(BowBehaviour.split_loss(6, 5, false), Vector2i(0, 1), "standing: every arrow gone was shot")
	check_eq(BowBehaviour.split_loss(3, 10, false), Vector2i.ZERO, "arrows gained are no loss")
