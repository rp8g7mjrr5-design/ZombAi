class_name Knockback
extends RefCounted
## Blows knock the dead the way the weapon was moving (owner, 2026-12-18: "is it possible to make
## it like physics based. If i hit the zombie on the left side of the head with a sledgehammer it
## should get knocked right"). Pure, so the server (Gloam.strike's shoves) and the client (the
## walker's reel, ZombaiBody.stagger) work it out the same way, and it is unit tested
## (test_knockback.gd).
##
## Before this every shove went straight away from whoever struck it, whatever the swing. Now a
## blow pushes along the way the weapon's head was travelling when it met the body, like a real
## hit does:
## - **A haymaker sweeps across.** The heavy swing is a right-handed haymaker (AvatarClips.swing
##   "heavy": loaded over the right shoulder, swung through to the left). The head of a club or a
##   maul is moving across your front when it lands, so it meets a walker facing you on the left
##   side of its head and drives it to its right (your left), a little back as well as across
##   (FORWARD: your body follows the swing through). Hit one from behind and it is the same swing:
##   still knocked to your left, which is its left now.
## - **A thrust drives straight.** A jab, a spear's thrust or lunge and an arrow travel along your
##   facing, so they push straight back along it, as before.
## - **Weight counts.** The heavier the head, the further it goes (HEFT): the stone maul throws
##   one a good third further than a club. Light weapons never shove less than they did.
## The walker's reel leans and turns its head the way it was knocked (ZombaiBody.stagger), and a
## walker knocked sideways into another still knocks that one off balance (Gloam._knock_into),
## so a sweep into a pack topples the next one along, not only the one behind.

## Of a sweeping blow, how much of the push goes straight on (along the swinger-to-target line)
## against 1.0 across the swing: about 60 degrees off straight back, so it reads as knocked sideways
## and still never comes toward you.
const FORWARD := 0.55
## How far across each attack sweeps (1.0: a full right-to-left haymaker; 0: a straight thrust).
## Bare hands' light is a jab; every tool and weapon's light is a short chop, mostly straight.
const SWEEP := {"heavy": 1.0, "light": 0.0}
## Weapons whose every blow is a straight thrust, whatever the attack.
const THRUSTS := ["wooden_spear", "stone_spear", "short_bow"]
## How much further than a club's a weapon's blow shoves (mass in the head). Anything not here is 1.0.
const HEFT := {"stone_maul": 1.35, "stone_axe": 1.1, "stone_pickaxe": 1.15}


## How far across `weapon`'s `kind` blow sweeps (0 to 1).
static func sweep(weapon: String, kind: String) -> float:
	if weapon in THRUSTS:
		return 0.0
	return float(SWEEP.get(kind, 0.0))


## How much further than the base shove `weapon` drives what it hits (1.0 or more).
static func heft(weapon: String) -> float:
	return float(HEFT.get(weapon, 1.0))


## The flat (x, z) way a `kind` blow with `weapon`, swung from `from` facing `yaw`, knocks a body
## standing at `target`, with its length the weapon's heft (so 1.0 for most, more for a maul).
## Facing follows the rest of the game: forward is (sin yaw, cos yaw), left (cos yaw, -sin yaw).
static func push(from: Vector3, yaw: float, weapon: String, kind: String, target: Vector3) -> Vector2:
	var fwd := Vector2(sin(yaw), cos(yaw))
	var line := Vector2(target.x - from.x, target.z - from.z)
	line = line.normalized() if line.length() > 0.05 else fwd
	var s := sweep(weapon, kind)
	var dir := line
	if s > 0.0:
		# The head moves round you on its arc: across the line to the target, toward your left.
		var across := Vector2(line.y, -line.x)
		dir = (line * FORWARD + across * s).normalized()
	return dir * heft(weapon)


## `push` in the struck body's own frame, facing `facing`: x is how far it goes to its own left
## (negative: to its right), y how far back (negative: forward, struck from behind).
static func local(push_dir: Vector2, facing: float) -> Vector2:
	var fwd := Vector2(sin(facing), cos(facing))
	var left := Vector2(cos(facing), -sin(facing))
	return Vector2(push_dir.dot(left), -push_dir.dot(fwd))
