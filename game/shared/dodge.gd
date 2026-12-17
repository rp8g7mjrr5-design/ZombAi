class_name Dodge
## The dodge (basics 2, protocol v16): a short, quick dash that is your way out of a grab you
## misread. Pure rules over the small state the server keeps per player, so they are unit
## tested without a server (tests/unit/test_gameplay_dodge.gd).
##
## Our take (design bible, "Take the best, then beat it"): action games give the dodge
## invincibility frames, which players have to learn by feel and which look like a cheat from
## the outside. Ours has none: it simply moves you DISTANCE metres in DASH_SECONDS, which is
## far enough that a Zombai's raised grab (Gloam.GRAB_START to start, Gloam.GRAB_REACH when it
## closes) closes on air, because a walker plants its feet while its arms are up. What you
## see is exactly what happened. It costs Vitals.COSTS.dodge stamina through Vitals.spend
## (any stamina left buys a last-gasp dodge; winded refuses it), and it cancels your own swing
## and any gather: dodging is a choice to stop what you were doing.
##
## Any direction works. A dodge is a burst, not running, so the no-backpedal rule
## (Movement.limit_for_facing) doesn't cap it; stepping back out of a grab is the point. It
## is capped by its cost and by RECOVER_SECONDS between dodges, so you can't skate on them.
##
## Your weight picks the dodge (owner, 2026-12-07; Burden): KINDS holds one per load class.
## Light, a long quick tuck roll; medium, the same roll a little shorter (2026-12-16) (DISTANCE, DASH_SECONDS,
## RECOVER_SECONDS, kept as the medium numbers); heavy, a short braced hop that costs more and
## recovers slower. Every kind clears a raised grab (tests). The dash's length in seconds is
## different for each kind, so s2c_dodge's `seconds` also tells a watching client which body
## to play (kind_of_seconds): no new message.
##
## A dodge in flight is {yaw, started, done, kind, distance, dash, recover}: yaw is the heading
## of the dash (world x, z along (sin yaw, cos yaw), as c2s_input's facing), done is how much
## of its distance is already applied (0..1). A dict without the last four (an older test or
## caller) is a medium dodge.
##
## The close call (combat feel, 2026-12-07): a dodge pressed in the last CLOSE_CALL seconds of
## a walker's raised grab, which then closes on air, gives back CLOSE_CALL_REFUND of the
## dodge's stamina. Reading the moment pays; panic-rolling early doesn't.

const DISTANCE := 2.4 ## metres: from GRAB_START (1.5 m) to well past GRAB_REACH (2.0 m)
const DASH_SECONDS := 0.42 ## the dash itself: quick off the mark, easing to a stop (EASE)
const RECOVER_SECONDS := 0.3 ## after the dash before the next dodge can start
## Per load class (Burden.CLASSES): metres, dash seconds, recovery seconds, and a scale on
## Vitals.COSTS.dodge. Dash seconds differ between kinds (kind_of_seconds reads them back).
## Slower and shorter (owner, 2026-12-16: "looks too quick and moves us too far, I want the game
## to feel slower"): each dodge goes about a quarter less far and takes about half again as
## long as before (light was 4.2 m in 0.30 s, medium 3.2 m in 0.25 s, heavy 2.3 m in 0.34 s).
## The light roll's 2.9 m is one turn of the curled body (AvatarClips.ROLL_RADIUS 0.46 m), so
## the roll goes over the ground the way a ball would instead of skating.
const KINDS := {
	"light": {"distance": 2.9, "dash": 0.48, "recover": 0.22, "cost": 0.8, "exit": EXIT_SPEED},
	"medium": {"distance": DISTANCE, "dash": DASH_SECONDS, "recover": RECOVER_SECONDS, "cost": 1.0, "exit": EXIT_SPEED},
	"heavy": {"distance": 1.8, "dash": 0.52, "recover": 0.45, "cost": 1.3, "exit": 0.0},
}
## The rolls' speed as their dash ends, as a share of its average (Dodge.eased): about a jog for
## a standing roll (the landing crouch soaks it up) and most of a run out of a run (RUN_CARRY),
## which the run you hold picks straight up. The heavy hop keeps 0: it lands and stops, braced.
const EXIT_SPEED := 0.6
## Rolling out of a run (owner, 2026-12-17: "as close to ARC Raiders as possible"; in the
## grounded shooters we take after, a roll out of a sprint goes further and faster than one
## from standing): a dodge carries the run you hold its way, up to this share more distance in
## the same seconds (Dodge.carry). A standing roll is unchanged, so every kind still clears a
## grab from standing, and running only adds.
const RUN_CARRY := 0.3
const CLOSE_CALL := 0.35 ## seconds before a grab closes that count as reading it
const CLOSE_CALL_REFUND := 0.6 ## share of the dodge's stamina a close call gives back
## What a dodger is told when it can't (s2c_dodge's reason): never shown as text in a fight
## (owner direction 10); the client answers with a winded breath or nothing.
const REASONS := ["unknown", "busy", "dead", "winded", "tired"]


## The numbers of dodge kind `kind` (an unknown one is medium).
static func kind_data(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS.medium)


## A new dodge heading `yaw`, started at `now`, of kind `kind` (Burden.class_of your pack),
## carrying `carry` (0..1, Dodge.carry) of a run into it: that share of RUN_CARRY is added to
## its distance, over the same seconds (so it is quicker too).
static func start(yaw: float, now: float, kind: String = "medium", carry_share: float = 0.0) -> Dictionary:
	var k := kind if KINDS.has(kind) else "medium"
	var data: Dictionary = KINDS[k]
	var c := clampf(carry_share, 0.0, 1.0) if is_finite(carry_share) else 0.0
	return {"yaw": wrapf(yaw, -PI, PI), "started": now, "done": 0.0, "kind": k,
		"distance": float(data.distance) * (1.0 + RUN_CARRY * c), "dash": float(data.dash), "recover": float(data.recover)}


## The run a dodge heading `yaw` carries (0..1): how much of the move you hold (`move`, world
## x, z as c2s_input, length up to 1 at a full run) already goes that way. Rolling out of a
## run goes further; rolling across it, or from standing, doesn't.
static func carry(move: Vector2, yaw: float) -> float:
	if not is_finite(move.x) or not is_finite(move.y) or not is_finite(yaw):
		return 0.0
	return clampf(move.limit_length(1.0).dot(direction(yaw)), 0.0, 1.0)


## Seconds dodge `d` dashes for.
static func dash_of(d: Dictionary) -> float:
	return float(d.get("dash", DASH_SECONDS))


## Metres dodge `d` covers.
static func distance_of(d: Dictionary) -> float:
	return float(d.get("distance", DISTANCE))


## Seconds after dodge `d`'s dash before the next can start.
static func recover_of(d: Dictionary) -> float:
	return float(d.get("recover", RECOVER_SECONDS))


## Stamina a dodge of `kind` costs.
static func cost(kind: String) -> float:
	return float(Vitals.COSTS.dodge) * float(kind_data(kind).cost)


## The dodge kind whose dash lasts `seconds` (s2c_dodge's), the nearest one: a watching
## client plays that body. 0 or less (a refusal) is medium.
static func kind_of_seconds(seconds: float) -> String:
	var best := "medium"
	var best_d := INF
	if not is_finite(seconds) or seconds <= 0.0:
		return best
	for k in KINDS:
		var dd := absf(float(KINDS[k].dash) - seconds)
		if dd < best_d:
			best_d = dd
			best = k
	return best


## Whether a dodge pressed with `grab_left` seconds of a raised grab still to go is a close
## call (it still has to close on air for the refund).
static func is_close_call(grab_left: float) -> bool:
	return grab_left > 0.0 and grab_left <= CLOSE_CALL


## How much of a dash's distance is covered `share` (0..1) of the way through its seconds,
## for a dash that ends at `exit` of its average speed. Quickest at the push, then holding its
## speed into the landing (owner, 2026-12-17: the roll "still feels off", match ARC Raiders):
## the speed falls in a straight line from (2 - exit) times the average to exit times it, so a
## roll comes out still moving and runs on instead of braking to a dead stop and lurching into
## the run. exit 0 is the plain ease-out every dodge had before (top speed twice the average).
static func eased(share: float, exit: float = EXIT_SPEED) -> float:
	var x := clampf(share, 0.0, 1.0)
	if x >= 1.0:
		return 1.0 # exactly: done reaches 1 and the dash is over, whatever rounding says
	var e := clampf(exit, 0.0, 1.0)
	return (2.0 - e) * x - (1.0 - e) * x * x


## The share of its average speed dodge `d` ends at (its kind's "exit"; an older dict: a roll's).
static func exit_of(d: Dictionary) -> float:
	return float(kind_data(str(d.get("kind", "medium"))).get("exit", EXIT_SPEED))


## Whether `d` (a dodge in flight, or {}) still moves you at `now`.
static func is_dashing(d: Dictionary, now: float) -> bool:
	return not d.is_empty() and now < float(d.started) + dash_of(d)


## Whether a new dodge is refused as "busy" at `now`: the last one's dash and recovery aren't over.
static func is_busy(d: Dictionary, now: float) -> bool:
	return not d.is_empty() and now < float(d.started) + dash_of(d) + recover_of(d)


## A dodge pressed this close (seconds) to the end of the last one's dash and recovery is
## held and goes the moment it may (owner, 2026-12-17: the roll "still needs polish"): a press
## a hair early used to be thrown away, which reads as the game eating the key. Client side:
## the server only ever sees a dodge it may start.
const BUFFER := 0.25
## A held press goes this long after the client's own busy window ends, so it reaches the
## server after the server's (started on the first press's arrival) has ended too: a tick.
const BUFFER_MARGIN := 0.05


## Seconds until a new dodge is no longer "busy" at `now` (0 if it isn't).
static func busy_left(d: Dictionary, now: float) -> float:
	if d.is_empty():
		return 0.0
	return maxf(float(d.started) + dash_of(d) + recover_of(d) - now, 0.0)


## Whether a dodge pressed at `now`, while `d` is still busy, is held for later (BUFFER)
## instead of thrown away.
static func buffers(d: Dictionary, now: float) -> bool:
	var left := busy_left(d, now)
	return left > 0.0 and left <= BUFFER


## Whether a held press may go at `now`: `d` has been over for BUFFER_MARGIN.
static func buffer_ready(d: Dictionary, now: float) -> bool:
	return busy_left(d, now - BUFFER_MARGIN) <= 0.0


## Why a dodge heading `yaw` can't start now, or "": "unknown" (not a number), "busy", then
## Vitals.check's "dead", "winded", "tired". Spends nothing.
static func check(d: Dictionary, vitals: Dictionary, yaw: float, now: float) -> String:
	if not is_finite(yaw):
		return "unknown"
	if is_busy(d, now):
		return "busy"
	return Vitals.check(vitals, "dodge", now)


## The ground direction of a dash heading `yaw`.
static func direction(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## Moves `pos` along dodge `d` up to `now`: the share of its distance (eased) covered since
## the last call (so ticks of any length add up to exactly that distance), clamped to the world
## and put on the ground. Updates d.done. Returns the new position (pos unchanged once it's over).
static func advance(d: Dictionary, pos: Vector3, now: float) -> Vector3:
	if d.is_empty():
		return pos
	var share := eased((now - float(d.started)) / dash_of(d), exit_of(d))
	var step := share - float(d.done)
	if step <= 0.0:
		return pos
	d.done = share
	var dir := direction(float(d.yaw)) * distance_of(d) * step
	# A dodge ends against a bench (or a wall) instead of through it (MoveSolids).
	return MoveSolids.settle(pos + Vector3(dir.x, 0.0, dir.y), pos.y)


## The heading a dodge takes from what the player holds: `move` (world x, z, as c2s_input) if
## any, else straight back from `facing` (the classic step back out of reach).
static func heading(move: Vector2, facing: float) -> float:
	if move.length() > 0.1 and is_finite(move.x) and is_finite(move.y):
		return atan2(move.x, move.y)
	return wrapf(facing + PI, -PI, PI)
