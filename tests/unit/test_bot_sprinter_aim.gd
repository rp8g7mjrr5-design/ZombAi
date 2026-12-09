extends TestCase
## The bot test's sprinter fight (behaviour gameplay_sprinter) aims each haymaker where the wire
## last showed the sprinter, so a sprinter shouldered off the line it rose on still gets hit.

const SprinterBehaviour := preload("res://tests/bot_test/behaviours/gameplay_sprinter.gd")


func test_a_haymaker_turns_to_a_sprinter_off_the_line() -> void:
	var from := Vector3(10.0, 3.0, -4.0)
	var at := Vector2(from.x + 1.2, from.z + 0.9) # 1.5 m out, about 53 degrees off +z
	var yaw := SprinterBehaviour.aim(0.0, from, at)
	check(Weapons.in_swing(from, yaw, Vector3(at.x, 0.0, at.y), 0.4, Weapons.FISTS, "heavy"),
		"the aimed haymaker reaches it")
	check(not Weapons.in_swing(from, PI, Vector3(at.x, 0.0, at.y), 0.4, Weapons.FISTS, "heavy"),
		"facing away it would have missed: the aim is what lands it")


func test_unseen_or_underfoot_keeps_the_facing() -> void:
	check_near(SprinterBehaviour.aim(1.25, Vector3.ZERO, Vector2.INF), 1.25, 0.0001)
	check_near(SprinterBehaviour.aim(1.25, Vector3(2.0, 0.0, 2.0), Vector2(2.1, 2.0)), 1.25, 0.0001)
