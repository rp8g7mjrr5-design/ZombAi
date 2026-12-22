class_name Prediction
extends RefCounted
## Client-side prediction and reconciliation for your own character.
##
## Your avatar walks the moment you press W: every frame the client runs the same pure
## `Movement.step` the server runs, instead of waiting a round trip for a snapshot. Each frame's
## walk is also kept in `pending`, labelled with the input seq that carries it to the server.
## When a snapshot arrives with the server's position for you and `ack_seq` (the last input it
## applied), the walks the server has not seen yet are replayed on top of its position. That is
## where you should be; the difference from where you are drawn is eased out over a few frames
## (`CORRECTION_RATE`), so small disagreements never pop and nothing rubber-bands. A big one
## (a teleport, the unstuck button, a reconnect) snaps (`SNAP_DISTANCE`).
##
## The dodge (Dodge, protocol v16) is predicted the same way: the dodge key (Ctrl) starts the dash here at
## once (`start_dash`), it replaces the walk for Dodge.DASH_SECONDS as the server's does, and
## until the server's own dash shows in the snapshots its unseen share is added to the replay
## (`dash_unseen`); corrections wait until the server has shown the whole dash (`dash_held`),
## so the press answers the same frame and the server's later dash never pulls you back. s2c_dodge naming you confirms it (`confirm_dash`); a refusal, or no answer
## within DASH_ANSWER_SECONDS, drops it (`cancel_dash`) and the easing walks you back.
##
## The server stays authoritative: this only decides where your own avatar is drawn.
## Pure (no nodes), so tests/unit/test_client_prediction.gd and the client_prediction bot
## behaviour drive it directly.

## Further than this from where the server says you are, after replaying your unseen input:
## snap there, it was a teleport, not a disagreement. A frame hitch at full speed is ~1 m.
const SNAP_DISTANCE := 4.0
## How fast a small disagreement is eased out, per second (about 95% gone in 0.3 s).
const CORRECTION_RATE := 10.0
## Disagreements smaller than this are left alone while you walk: the server steps whole ticks
## and the client whole frames, so up to a tick of walk (0.3 m) is timing, not error. Standing
## still, everything settles exactly onto the server's position.
const WALK_DEADZONE := GameConfig.WALK_SPEED * GameConfig.TICK_DT * 1.2
## At most this many walk entries waiting for an ack (merged per seq and move, so ~one per tick;
## 256 ticks is 12.8 s of lost acks). Older ones are dropped.
const MAX_PENDING := 256
## A predicted dash the server hasn't answered by then is dropped (a lost or refused press).
const DASH_ANSWER_SECONDS := 1.0

## Where your avatar is drawn.
var position := Vector3.ZERO
## False until the first snapshot (or place) puts you in the world.
var has_position := false
## [seq, move: Vector2, seconds] walks the server has not acknowledged yet, oldest first
## (frames standing still aren't kept: they replay as nothing).
var pending: Array = []
## The disagreement still being eased out (server-replayed minus drawn).
var correction := Vector3.ZERO
## Size of the last snapshot's disagreement, before easing, for tests and the F3 panel.
var last_error := 0.0
## Biggest disagreement that was eased (not snapped) since reset.
var max_error := 0.0
var snaps := 0
var reconciles := 0
## Seconds of advance() since reset: the clock a predicted dash runs on.
var clock := 0.0
## The dash predicted on the press (Dodge.start on `clock`), or {}. Also "answered": the
## clock when s2c_dodge confirmed it, -1 until then.
var dash := {}
var dashes := 0


## Forget everything (logout, reconnect: seqs and ids start over).
func reset() -> void:
	position = Vector3.ZERO
	has_position = false
	pending.clear()
	correction = Vector3.ZERO
	last_error = 0.0
	max_error = 0.0
	snaps = 0
	reconciles = 0
	clock = 0.0
	dash = {}
	dashes = 0


## Put yourself at `pos` with nothing in flight (first sighting, or a snap).
func place(pos: Vector3) -> void:
	position = pos
	has_position = true
	correction = Vector3.ZERO


## One frame of walking with `move` (camera-relative, already in world space like
## c2s_input's) for `dt` seconds. `seq` is the input seq that will carry this walk to the
## server: the next one to be sent. Returns where you are drawn now.
func advance(seq: int, move: Vector2, dt: float) -> Vector3:
	if not has_position or dt <= 0.0 or not is_finite(dt):
		return position
	if not is_finite(move.x) or not is_finite(move.y):
		move = Vector2.ZERO
	move = move.limit_length(1.0)
	clock += dt
	if not dash.is_empty() and float(dash.answered) < 0.0 and clock - float(dash.started) > DASH_ANSWER_SECONDS:
		cancel_dash() # never answered: the press was lost
	if dashing():
		# The dash replaces the walk, as on the server: these walks are never replayed.
		position = Dodge.advance(dash, position, clock)
	else:
		if move != Vector2.ZERO: # standing still replays as nothing, so it isn't kept
			_record(seq, move, dt)
		position = Movement.step(position, move, dt)
	if correction != Vector3.ZERO:
		var k := 1.0 - exp(-CORRECTION_RATE * dt)
		var step := correction * k
		correction -= step
		if correction.length() < 0.001:
			step += correction
			correction = Vector3.ZERO
		position = Terrain.clamp_to_world(position + step)
	return position


## A snapshot says the server has you at `server_pos` after applying input `ack_seq`. Replays
## what it has not seen and starts easing out the difference (or snaps). Returns the size of
## the disagreement.
func reconcile(server_pos: Vector3, ack_seq: int) -> float:
	if not (is_finite(server_pos.x) and is_finite(server_pos.y) and is_finite(server_pos.z)):
		return 0.0
	while not pending.is_empty() and int(pending[0][0]) <= ack_seq:
		pending.pop_front()
	if not has_position:
		place(server_pos)
		return 0.0
	var target := replay(server_pos)
	var err := target - position
	last_error = err.length()
	reconciles += 1
	if last_error > SNAP_DISTANCE:
		snaps += 1
		place(target)
		return last_error
	if dash_held():
		# Mid-dash the server's progress is only known to a frame or a tick, so a correction
		# would shake you back and forth along the line. Both dashes are the same length:
		# trust the press, and settle whatever is left once the server has shown all of it.
		correction = Vector3.ZERO
		return last_error
	max_error = maxf(max_error, last_error)
	if not pending.is_empty() and last_error < WALK_DEADZONE: # walking (only walks are kept)
		correction = Vector3.ZERO
	else:
		correction = err
	return last_error


## `from` with every unacknowledged walk applied, the way the server will apply it, plus the
## share of a predicted dash the server hasn't shown yet.
func replay(from: Vector3) -> Vector3:
	var p := from + dash_unseen()
	for e in pending:
		p = Movement.step(p, e[1], e[2])
	return p


## Starts a dash heading `yaw` (Dodge.heading), of load kind `kind` (Burden), the moment you press: false (and nothing
## starts) before the first snapshot, or while the last dash and its recovery are still on
## (Dodge.is_busy: the server would refuse it as "busy" too).
func start_dash(yaw: float, kind: String = "medium", carry: float = 0.0) -> bool:
	if not has_position or not is_finite(yaw) or Dodge.is_busy(dash, clock):
		return false
	dash = Dodge.start(yaw, clock, kind, carry) # `carry`: the run you hold its way (Dodge.carry), as the server's
	dash.answered = -1.0
	dashes += 1
	return true


## s2c_dodge named you with a dash: the server started it about now (its snapshots carry it
## from here, as late as this answer was). Nothing to confirm if no dash was predicted.
func confirm_dash() -> void:
	if not dash.is_empty() and float(dash.answered) < 0.0:
		dash.answered = clock


## The server refused the dash (or never answered): forget it. Where you were drawn along it
## is eased back by the next reconcile, as any other disagreement (DISTANCE < SNAP_DISTANCE).
func cancel_dash() -> void:
	dash = {}


## Whether a predicted dash is still moving you.
func dashing() -> bool:
	return not dash.is_empty() and float(dash.done) < 1.0


## Whether corrections wait for the dash: from the press until the server's dash has shown
## in full, plus two ticks for the snapshot that carries its end.
func dash_held() -> bool:
	if dash.is_empty():
		return false
	var answered := float(dash.answered)
	return answered < 0.0 or clock - answered < Dodge.dash_of(dash) + 2.0 * GameConfig.TICK_DT


## The part of the predicted dash already drawn that the server's snapshots don't show yet:
## all of it until s2c_dodge confirms it, then less and less as the server's own dash, started
## when that answer left, plays out at the same speed (the answer and the snapshots come down
## the same wire, so their delays cancel).
func dash_unseen() -> Vector3:
	if dash.is_empty():
		return Vector3.ZERO
	var seen := 0.0
	if float(dash.answered) >= 0.0:
		seen = Dodge.eased((clock - float(dash.answered)) / Dodge.dash_of(dash), Dodge.exit_of(dash))
	var unseen := float(dash.done) - seen
	if unseen <= 0.0:
		return Vector3.ZERO
	var d := Dodge.direction(float(dash.yaw)) * Dodge.distance_of(dash) * unseen
	return Vector3(d.x, 0.0, d.y)


## Seconds of walk waiting for an ack.
func pending_seconds() -> float:
	var s := 0.0
	for e in pending:
		s += float(e[2])
	return s


func _record(seq: int, move: Vector2, dt: float) -> void:
	if not pending.is_empty():
		var last: Array = pending[-1]
		if int(last[0]) == seq and last[1] == move:
			last[2] = float(last[2]) + dt
			return
	pending.append([seq, move, dt])
	while pending.size() > MAX_PENDING:
		pending.pop_front()
