class_name Jump
## The jump (owner, 2026-12-15: "I should jump with space"). Space hops you up off the turf: the
## body dips to load the legs (AvatarClips.jump_takeoff, TAKEOFF long), leaves the ground on a
## short arc PEAK high and AIR long (AvatarClips.jump_air), and lands with the knees giving
## (AvatarClips.jump_land) and a scuff of the feet (Footsteps.land). The dodge moved to its own
## key (Ctrl) to make room.
##
## For now the hop is drawn on your own screen only: your feet never leave the ground on the
## server, so it can't carry you over a wall, onto a roof or out of a grab, and nothing about the
## world changes. Showing other players' hops needs a protocol bump (s2c_jump), which waits for
## the next one (docs/workstreams/client.d/client-jump-space.md).
##
## Pure, so tests/unit/test_client_jump.gd checks it without a client.

const TAKEOFF := AvatarClips.TAKEOFF ## s of the dip before the feet leave the ground
const AIR := 0.56 ## s off the ground
const PEAK := 0.42 ## m at the top of the arc (a real standing hop, not a leap)
const RECOVER := 0.08 ## s after landing before the next hop: holding Space doesn't bounce
const LENGTH := TAKEOFF + AIR ## s from the press to the feet back on the turf


## Metres above the turf `t` seconds after the press: 0 through the dip, then a parabola up to
## PEAK and back down, 0 once landed (and for a jump that never started, t = INF or NaN).
static func height(t: float) -> float:
	if not is_finite(t) or t <= TAKEOFF or t >= LENGTH:
		return 0.0
	var u := (t - TAKEOFF) / AIR
	return PEAK * 4.0 * u * (1.0 - u)


## Whether a jump is in the air (or dipping for it) `t` seconds after its press.
static func active(t: float) -> bool:
	return is_finite(t) and t >= 0.0 and t < LENGTH


## Whether a new jump may start `since` seconds after the last one was pressed (INF: never).
## Not standing (`busy`: knocked down, mid-dodge, crouched, gathering, in a window) refuses it.
static func can_start(since: float, busy: bool) -> bool:
	if busy:
		return false
	return not is_finite(since) or since >= LENGTH + RECOVER
