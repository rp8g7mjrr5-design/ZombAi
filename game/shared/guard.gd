class_name Guard
## The block (combat plan, "Hold your ground" 1; protocol v18): hold right click and your arms
## come up. Pure rules over a small Dictionary, so they are unit tested without a server.
##
## What a raised guard does (Vitals.hit already holds the damage rule):
## - A blow from in front (within FRONT_ARC of where you face) is taken mostly on the guard:
##   Vitals.BLOCK_SHARE off the damage, paid in stamina. A walker's 15-point grab costs about
##   4 health and 9 stamina instead of 15 health. A blow from behind or the side gets through:
##   turn to face what grabs you.
## - You walk while you guard (SPEED, the same walk as a backpedal): the guard is a stance you
##   hold your ground in, not a way to run through a crowd untouched.
## - It never locks you in: a dodge or a swing drops it at once (the server lowers it), and
##   lowering is always allowed. Raising waits for a swing or a dash to finish ("busy"); the
##   client keeps asking while you hold the button, so the arms come up the moment you are free.
## - Winded (Vitals.is_winded) the arms still come up but take nothing: the fair tell that
##   the bar is empty, as Vitals has it.
##
## - **The parry** (Combat 2): a guard raised no more than PARRY_WINDOW before a blow from in
##   front lands takes the whole blow, costs no stamina, and staggers the attacker
##   (Gloam.parried) with a hard crack. Raise it early and it is an ordinary block; raise it in
##   the last instant and it is the moment worth clipping. Winded, there is no parry either.
##
## A state is {} (down) or {"since": seconds it went up}.

## How far off your facing a blow can come from and still land on the guard, in radians
## (100 degrees either side: the front and a little round the shoulders).
const FRONT_ARC := deg_to_rad(100.0)
## How late a guard can go up before a blow and still parry it, in seconds (Combat 2). A
## walker's grab winds up for Gloam.GRAB_WINDUP (0.9 s), so the window is the last quarter
## of the arms-up telegraph.
const PARRY_WINDOW := 0.25
## Share of GameConfig.WALK_SPEED you may move at while guarding (a walk, like Movement.BACK_SPEED).
const SPEED := 0.38
## Why a raise was refused, as the server says it (s2c_block's `blocked` is 0, raised false).
const REASONS := ["busy", "dead", "unknown"]


## Whether a blow from `from` lands on the guard of someone at `me` facing `yaw` (the heading
## c2s_input carries: facing (sin yaw, cos yaw)). A blow from right on top of you counts as
## in front.
static func covers(yaw: float, me: Vector3, from: Vector3) -> bool:
	if not is_finite(yaw):
		return false
	var d := Vector2(from.x - me.x, from.z - me.z)
	if not d.is_finite():
		return false
	if d.length() < 0.05:
		return true
	var face := Vector2(sin(yaw), cos(yaw))
	return d.normalized().dot(face) >= cos(FRONT_ARC) - 0.0001


## "" if a guard can go up now, else why not: "busy" mid-swing or mid-dash, "dead" with no
## health left. `swinging` and `dashing` are the server's own (Server.attack_request's swing,
## Dodge.is_dashing).
static func check(vitals: Dictionary, swinging: bool, dashing: bool) -> String:
	if vitals.is_empty() or Vitals.is_dead(vitals):
		return "dead"
	if swinging or dashing:
		return "busy"
	return ""


## A guard raised at `now`.
static func raise(now: float) -> Dictionary:
	return {"since": now}


static func is_up(state: Dictionary) -> bool:
	return not state.is_empty()


## Whether a blow landing at `now` on guard `state` (already known to cover it) is parried:
## the guard went up no more than PARRY_WINDOW before, and its holder isn't `winded`.
static func parries(state: Dictionary, now: float, winded: bool) -> bool:
	if not is_up(state) or winded or not is_finite(now):
		return false
	var age := now - float(state.get("since", -INF))
	return age >= 0.0 and age <= PARRY_WINDOW + 0.0001


## `move` (world x, z, length up to 1) capped to the guard's walk. Applying it twice changes
## nothing, and it never makes a move longer, so it sits on top of Movement.limit_for_facing.
static func limit_move(move: Vector2) -> Vector2:
	if not is_finite(move.x) or not is_finite(move.y):
		return Vector2.ZERO
	return move.limit_length(SPEED)
