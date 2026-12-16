class_name Momentum
## Momentum on your feet (owner, 2026-12-16: movement and the dodge roll should feel like a
## grounded modern third-person shooter's): a body with weight doesn't reach a run the frame you press a key, or stop dead
## the frame you let go. The move you ask for (the keys, capped by Movement.limit_for_facing,
## Crouch and Guard) is eased toward: you build to full speed over about a quarter of a second,
## shed it a little quicker when you let go, and a hard turn swings through a slower step
## instead of snapping round. Inspired by grounded third-person shooters' movement; the numbers
## are ours.
##
## Client side only, on the move vector before it is predicted and sent (c2s_input): the server
## still applies whatever move it is sent with Movement.step, so prediction and the server agree
## without any new state on the wire. It is feel, never an edge: skipping it only gets you what
## every client had before. Pure, so tests/unit/test_shared_momentum.gd drives it.

const ACCEL := 4.0 ## share of full speed gained per second: standing to a run in 0.25 s
const DECEL := 6.0 ## share shed per second when you ease off, let go or turn: a stop in about 0.17 s
const REST := 0.02 ## below this, with nothing held, you are standing still (sends exactly zero)


## `current` eased toward `target` (both world x, z moves, length up to 1) over `dt` seconds:
## quicker when you slow or turn (DECEL) than when you build up speed (ACCEL).
static func toward(current: Vector2, target: Vector2, dt: float) -> Vector2:
	if not is_finite(target.x) or not is_finite(target.y):
		target = Vector2.ZERO
	if not is_finite(current.x) or not is_finite(current.y):
		current = Vector2.ZERO
	if not is_finite(dt) or dt <= 0.0:
		return current
	target = target.limit_length(1.0)
	var speeding_up := target.length() > current.length() and (current == Vector2.ZERO or target.dot(current) >= 0.0)
	var rate := ACCEL if speeding_up else DECEL
	var next := current.move_toward(target, rate * dt)
	if target == Vector2.ZERO and next.length() < REST:
		return Vector2.ZERO
	return next
