class_name ZombaiFigures
extends Node3D
## Draws the Zombai walkers in view (from a ZombaiView) and gives them their voices.
##
## Each walker is a traveller's skeleton wearing one of ZombaiBody's VARIANTS drained bodies
## (built once at setup and shared, so a walker that comes into view costs a node, never a
## mesh build): one draw call a walker, at most Gloam.MAX_WALKERS of them. It shambles with
## the measured ground speed (feet planted, the traveller's own IK), raises its arms through
## the grab's windup timed to the server's windup_left, jerks when struck, rocks back from a
## heavy blow, and when it's put down it goes over and lies where it fell, then sinks away.
##
## Sound (all generated, Sfx): a low groan now and then, more often once it has seen you; a
## rasp as its arms come up (the grab you can hear coming); a dull thud as a body hits the
## ground.
##
## A brute (Gloam's heavy kind) is a walker's face on its own heavy build (Carved.brute_style),
## scaled broad and tall (BRUTE_SCALE) with its head scaled back (BRUTE_HEAD). Its blow
## is the slam (`ZombaiBody.slam`: arms high overhead through its long windup, then driven into
## the ground), its voice is the walker's pitched low, and the slam lands with a heavy thump.
## A blow never rocks it back (ZombaiView.struck leaves it be).
##
## A sprinter (protocol v21's kind, gameplay's Combat 5) wears SprinterBody's stretched, hunched
## figure and lopes on it (`SprinterBody.lope`, the traveller's run in the legs, feet planted);
## its blow is a short swipe tell (`SprinterBody.swipe`, an arm cocked back then raked across)
## timed to its own 0.45 s windup. Its voice is a thin keen (`Sfx.keen`) that carries to
## SprinterBody.SWIPE_HEAR, further than a walker's groan, and it cries as it comes into range
## and when it turns on you: you hear one before you see it. Its rasp is quicker and higher.
##
## Usage: `figures.setup()`, add it to the world, then each frame `figures.sync(view, now,
## delta)`, and pass ZombaiView's events to `play_events(events, view, now)`.

const POSE_RATE := 9.0 ## per second: changes of state blend instead of snapping
const GRAB_RATE := 30.0 ## the windup follows its timeline closely: the telegraph is exact
const SPEED_RATE := 8.0
const FLINCH_KICK := 0.35 ## rad a struck walker's upper body jerks back
const GROAN_HUNT := Vector2(3.5, 7.0) ## seconds between groans once it's after someone
const GROAN_IDLE := Vector2(9.0, 18.0) ## ... and while it wanders
const HEAR_RANGE := 45.0
const KEEN_HUNT := Vector2(2.0, 3.5) ## seconds between a sprinter's cries once it's after someone
const KEEN_IDLE := Vector2(6.0, 11.0) ## ... and while it wanders
const SPRINTER_RASP_PITCH := 1.35 ## its rasp, quicker and higher: over well inside its short windup
## The brute (Gloam.KINDS.brute): the walker's body built bigger and heavier, a deep voice, a
## slow rasp as its arms climb, and a heavy thump when the slam hits the ground.
const BRUTE_SCALE := Vector3(1.3, 1.16, 1.3) ## broad and tall, a big man gone to rot, not a giant
const BRUTE_HEAD := 0.87 ## the brute's head bone, scaled back: its head stays a big man's (about 1.13 a walker's) while the build and BRUTE_SCALE carry the bulk
const BRUTE_PITCH := 0.72 ## its groans and rasp, lower
const BRUTE_HEAR := 55.0
## The hound (Gloam's pack): its growl and snarl are the walker's voice pitched well up.
const HOUND_PITCH := 1.7
const HOUND_YELP_PITCH := 1.9
const SPRINTER_CHECK_PITCH := 1.35 ## a checked sprinter's cry: its keen pitched up, short
const HOUND_WHINE_PITCH := 1.55 ## turning tail, the last of a broken pack ## swatted off its bite: the sprinter's cry, short and high

## At your back (2026-12-10): one of the dead that comes round behind you (out past BACK_ANGLE off
## where the camera looks, within BACK_NEAR) groans (a sprinter cries) as it gets there, so a
## flanker (Gloam.FLANK_ANGLE) is heard before it reaches you. Once a BACK_GAP each; not hounds
## (they ring you, always half behind).
const BACK_NEAR := 5.0
## They falter (Gloam.FALTER_SECONDS): one that reels with no blow on it (its packmate just went
## down to your haymaker) gives a short grunt, so the beat is heard as well as seen.
const FALTER_GRUNT_PITCH := 1.2
## The brute's footfalls (client backlog): each time its weight comes down on a leg (its lumber
## sinks deepest at STEP_PHASES of the stride, ZombaiBody.lumber) a low thud (Sfx.brute_step)
## and a small puff of dust from under that foot, gone in about half a second (art bible
## section 10: a whisper, not a show). Only while it is walking (STEP_MIN_SPEED), never in the
## water (Wade). You hear one coming before you turn round.
const STEP_PHASES := [0.25, 0.75] ## stride phases its weight lands: left, then right
const STEP_MIN_SPEED := 0.25 ## m/s: slower than this it is standing, not stepping
const STEP_DB := -3.0
const STEP_HEAR := 40.0 ## m: about how far a brute's tread carries
const STEP_FOOT := 0.22 ## m off its centre line (before its scale) that each foot lands
const STEP_DUST := 4 ## clods a footfall
const STEP_DUST_POOL := 24
const STEP_DUST_LIFE := 0.55
const STEP_STATES := ["wander", "drawn", "hunt", "wary"] ## on its feet and going somewhere
const QUAKE_PITCH := 0.3 ## the quake's thump: the slam's, deeper
const QUAKE_HEAR := 0.5 ## s after a slam that a figure going down counts as thrown by it (the wire's slack)
## The risen dead (Gloam.get_up: the battlefield's fallen, the lime pit's dead) come into view
## already lying. Their fall was never seen, so it makes no thud; instead a low groan as they
## start to get up (STIR_PITCH, STIR_DB): you hear the ground's dead stir before they stand.
const STIR_PITCH := 0.78
const STIR_DB := -2.0
const FALTER_UNSTRUCK := 0.3 ## s: struck this recently, its reel is the blow's (it has its own sounds)
const BACK_ANGLE := 1.9 ## rad (about 110 degrees) off the camera's forward
const BACK_GAP := 2.5

var _meshes: Array = [] ## ArrayMesh per ZombaiBody variant
var _brute_meshes := {} ## variant -> the brute's far ArrayMesh (Carved.brute_mesh), built when one first shows
var _groans: Array = [] ## AudioStreamWAV per Sfx groan variant
var _rasp: AudioStreamWAV
var _keens: Array = [] ## AudioStreamWAV per Sfx keen variant (the sprinter's cry)
var _thud: AudioStreamWAV
var _slams: Array = [] ## brute slams that hit the ground lately: {pos, yaw, at, f} (the quake)
var _tripped: Array = [] ## where figures went down this frame
var _steps: Array = [] ## AudioStreamWAV per Sfx.brute_step variant
var _dust: MultiMesh ## the footfalls' dust clods, pooled (STEP_DUST_POOL)
var _puffs: Array = [] ## {slot, origin: Vector3, vel: Vector3, born: float}
var _next_puff := 0
var footfalls := 0 ## brute footfalls played (tests)
var quakes := 0 ## quakes heard (tests)
var ear_pos := Vector3.INF ## where you stand (the client sets it each frame; INF: no back cues)
var ear_forward := Vector3.ZERO ## where the camera looks
## id -> {node: Node3D, sk: Skeleton3D, voice: AudioStreamPlayer3D, last: Vector3, phase,
## speed, t, pose: Dictionary, groan_at: float, thudded: bool, kind: String}
var _figs := {}
var drawn := 0 ## walkers and bodies drawn last sync (tests and the F3 panel)
var poses := {} ## id -> the pose last drawn (tests)
var ground := Callable(Terrain, "height") ## the turf under a foot (tests may clear it)
var loud: Array = [] ## where the travellers running hard enough to be heard stand (HoundBody.PRICK_SPEED), set by the client each frame
var eyes: Array = [] ## where the travellers stand (Vector3 at the feet), set by the client each frame: what a hunting walker stares at
## A Zombai that is after someone turns its head to them and keeps it there (stare): the neck
## takes most of it, the chest a little, the shoulders keep their own way.
const STARE_RANGE := 14.0 ## m: further than this it's only shambling towards a sound
const STARE_MAX := 1.15 ## rad its head turns off its facing, at most; past that it lets go
const STARE_RATE := 3.5 ## 1/s: it finds you a little late, then holds
const TWITCHERS := ["walker", "brute"] ## kinds whose dead nerves twitch while unaware (ZombaiBody.twitch)
const STARE_STATES := ["hunt", "drawn", "grab", "recover", "wary"]


## Builds the walker bodies and the sounds. Call once.
func setup() -> void:
	name = "Zombai"
	for v in ZombaiBody.VARIANTS:
		_meshes.append(Carved.zombai_mesh(v))
		RealBody.prepare(Carved.zombai_style(v)) # the realistic bodies build in the background
	SprinterBody.prepare()
	for v in Sfx.GROAN_VARIANTS:
		_groans.append(Sfx.groan(v))
	for v in Sfx.KEEN_VARIANTS:
		_keens.append(Sfx.keen(v))
	_rasp = Sfx.rasp()
	_thud = Sfx.thwack()
	for v in Sfx.BRUTE_STEP_VARIANTS:
		_steps.append(Sfx.brute_step(v))
	_dust = _dust_layer()


## The pose a walker should be in this frame, before blending: pure, for tests.
## `st` is the view's state; `k` the windup (0..1); the times are seconds since a stagger,
## a flinch and going down; `kind` the view's kind ("walker", "sprinter", "brute", "crawler"); `since_trip`
## the seconds since a stumble or trip began; `prone_body` a body put down face down.
static func pose_for(st: String, phase: float, speed: float, t: float, k: float, since_stagger: float,
		since_flinch: float, since_down: float, sd: float, kind: String = "walker", since_trip: float = 0.0, prone_body: bool = false,
		push: Vector2 = Vector2.ZERO) -> Dictionary:
	var p: Dictionary
	var sprinter := kind == "sprinter"
	var brute := kind == "brute"
	var pace := clip_pace(kind)
	if kind == "crawler":
		# On the ground for good: it drags itself, lunges low, and a blow only jerks it there.
		match st:
			"down":
				return ZombaiBody.prone(0.0, sd)
			"grab":
				p = ZombaiBody.ankle_grab(k, sd)
			"recover":
				p = ZombaiBody.ankle_grab(1.0, sd)
			_:
				p = ZombaiBody.crawl(phase, speed if st != "stagger" else 0.0, t, sd)
		return _flinch(p, since_flinch)
	match st:
		"down":
			# Put down where it lay after a trip: it stays face down and goes still.
			return ZombaiBody.prone(0.0, sd) if prone_body else ZombaiBody.fall(since_down * pace)
		"grab":
			p = SprinterBody.swipe(k, sd) if sprinter else (ZombaiBody.slam(k, sd) if brute else ZombaiBody.grab(k, sd))
		"recover":
			# It hangs there a beat, arms out (the sprinter: arm through; the brute: bent double
			# over its fists in the dirt), then sags (the blend).
			p = SprinterBody.swipe(1.0, sd) if sprinter else (ZombaiBody.slam(1.0, sd) if brute else ZombaiBody.grab(1.0, sd))
		"stagger":
			p = ZombaiBody.stagger(minf(since_stagger * pace, ZombaiBody.STAGGER), sd, push)
		"stumble":
			p = ZombaiBody.stumble(minf(since_trip, Gloam.STUMBLE_SECONDS), sd)
		"trip":
			p = ZombaiBody.trip(minf(since_trip, Gloam.TRIP_SECONDS), sd)
		_:
			if sprinter:
				p = SprinterBody.lope(phase, speed, t, sd)
			elif brute:
				p = ZombaiBody.lumber(phase, speed, t, sd)
			else:
				p = ZombaiBody.shamble(phase, speed, t, sd)
	return _flinch(p, since_flinch)


## A struck walker's upper body jerks back for ZombaiView.FLINCH_SECONDS.
static func _flinch(p: Dictionary, since_flinch: float) -> Dictionary:
	if since_flinch >= 0.0 and since_flinch < ZombaiView.FLINCH_SECONDS:
		var j := FLINCH_KICK * (1.0 - since_flinch / ZombaiView.FLINCH_SECONDS)
		p["Spine"] = (p.get("Spine", Vector3.ZERO) as Vector3) - Vector3(j, 0.0, 0.0)
		p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) - Vector3(j * 0.8, 0.0, 0.0)
	return p


## How fast `kind`'s stagger and fall play against a walker's (SprinterBody.QUICK for a sprinter).
static func clip_pace(kind: String) -> float:
	return SprinterBody.QUICK if kind == "sprinter" else 1.0


## Draws every walker and body the view knows at `now`; nodes for ones it no longer knows go.
func sync(view: ZombaiView, now: float, delta: float) -> void:
	drawn = 0
	view.expire(now)
	var live := {}
	for id in view.ids() + view.bodies():
		live[id] = true
		var pos := view.position(id, now)
		var f: Dictionary = _figs.get(id, {})
		if f.is_empty():
			f = _make(id, view.kind(id), pos, now)
			if view.state(id) == "trip" and view.since_trip(id, now) >= Gloam.TRIP_FALL * 0.75:
				f.thudded = true # it was down before we saw it: no fall to hear ...
				f.rising = seen_lying("trip", view.since_trip(id, now)) # ... but we hear it stir as it gets up
		if view.held(id, now) and not (f.pose as Dictionary).is_empty():
			# Your blow's hit-stop: it catches where it stood, with your swing (ZombaiView.held).
			_figs[id] = f
			drawn += 1
			continue
		var st := view.state(id)
		if st == "hunt" and str(f.get("st", "")) in Gloam.UNAWARE:
			f.spotted_at = now # it has just seen someone (ZombaiBody.spot)
		var moved := Vector2(pos.x - f.last.x, pos.z - f.last.z).length()
		if moved > ZombaiView.SNAP_DIST:
			moved = 0.0
		var measured := moved / delta if delta > 0.0 else 0.0
		f.speed = lerpf(float(f.speed), measured, 1.0 - exp(-SPEED_RATE * delta))
		# Short dragging steps, as many a metre as the legs' gait needs for a planted foot to
		# hold still on the ground (no skating, at a day shuffle or a night hunt).
		# A sprinter lopes on its longer legs at a run's cadence.
		if f.kind == "walker" and view.has(id) and view.kind(id) == "crawler":
			f.kind = "crawler" # it lost its legs in a fall: the same body, dragging itself now
		var spm := SprinterBody.strides_per_metre(float(f.speed)) if f.kind == "sprinter" \
			else (ZombaiBody.CRAWL_PULLS_PER_METRE if f.kind == "crawler" else ZombaiBody.strides_per_metre(float(f.speed)))
		if f.kind == "hound":
			spm = 1.0 / HoundBody.STRIDE
		var was_phase := float(f.phase)
		f.phase = fposmod(float(f.phase) + moved * spm, 1.0)
		f.t = float(f.t) + delta
		f.last = pos
		if f.kind == "hound":
			_sync_hound(f, view, id, st, pos, now)
			_figs[id] = f
			drawn += 1
			continue
		var sd := ZombaiBody.lean_side(id)
		var target := pose_for(st, f.phase, f.speed, f.t, view.windup(id, now), view.since_stagger(id, now),
			view.since_flinch(id, now), view.since_down(id, now), sd, str(f.kind), view.since_trip(id, now), view.fell_prone(id),
			view.push(id, now))
		var rate := GRAB_RATE if st in ["grab", "down", "trip", "stumble"] else POSE_RATE
		f.pose = target if (f.pose as Dictionary).is_empty() else AvatarClips.blend(f.pose, target, 1.0 - exp(-rate * delta))
		poses[id] = f.pose
		var node: Node3D = f.node
		node.position = pos
		node.rotation = Vector3(0.0, view.facing(id, now), 0.0)
		var drawn_pose := _with_gear(f, st, pos, node.rotation.y, view.since_flinch(id, now), delta)
		_stare(f, drawn_pose, stare_at(pos, node.rotation.y, eyes) if st in STARE_STATES else {}, delta)
		ZombaiBody.spot(drawn_pose, now - float(f.get("spotted_at", -INF)), sd)
		if st in Gloam.UNAWARE and f.kind in TWITCHERS:
			ZombaiBody.twitch(drawn_pose, float(f.t), id, sd) # a dead nerve firing, now and then
		AvatarAnimator.apply_pose(f.sk, _on_ground(f, drawn_pose, st, pos, node.rotation.y, node.scale.y, delta))
		if f.kind == "brute" and st in STEP_STATES and float(f.speed) >= STEP_MIN_SPEED:
			var side := footfall(was_phase, float(f.phase))
			if side != 0:
				_footfall(f, id, pos, node.rotation.y, side, now)
		if falters(str(f.get("st", st)), st, view.since_flinch(id, now)) and f.kind != "brute":
			_say(f, _groans[posmod(id + 2, _groans.size())], FALTER_GRUNT_PITCH * (1.25 if f.kind == "sprinter" else 1.0), -5.0)
			f.falter_grunts = int(f.get("falter_grunts", 0)) + 1
		if st != str(f.get("st", st)):
			f.thudded = false # a new fall gets its own thud
			if f.kind == "brute" and st == "recover" and str(f.get("st", "")) == "grab":
				_say(f, _thud, 0.45, 2.0) # the slam hits the ground
				_slams.append({"pos": pos, "yaw": node.rotation.y, "at": now, "f": f})
			if st == "trip":
				_tripped.append(pos)
		f.st = st
		var cue := back_cue(f, at_your_back(pos, ear_pos, ear_forward), st, now)
		if st == "down" and not bool(f.thudded) and view.since_down(id, now) * clip_pace(str(f.kind)) >= AvatarClips.KNOCKDOWN * 0.7:
			f.thudded = true
			_say(f, _thud, 0.55, -4.0)
		elif st == "trip" and not bool(f.thudded) and view.since_trip(id, now) >= Gloam.TRIP_FALL * 0.75:
			f.thudded = true # it hits the dirt: a dull thud, lighter than one put down for good
			_say(f, _thud, 0.7, -7.0)
		elif bool(f.get("rising", false)) and (st != "trip" or view.since_trip(id, now) >= Gloam.TRIP_FALL + Gloam.TRIP_LIE):
			f.rising = false
			if st == "trip": # (put down or on another errand before it got up: no stir)
				f.stirs = int(f.get("stirs", 0)) + 1
				_say(f, _groans[posmod(id + 3, _groans.size())], STIR_PITCH * voice_pitch(str(f.kind)), STIR_DB)
				f.groan_at = now + _next_groan(id, "hunt", f.t, str(f.kind))
		elif cue:
			_cry(f, id, st, now) # it came round behind you: you hear it get there
			f.back_cues = int(f.get("back_cues", 0)) + 1
		elif st != "down" and st != "trip" and now >= float(f.groan_at):
			_cry(f, id, st, now)
		_figs[id] = f
		drawn += 1
	_shake(now)
	_step_dust(now)
	for id in _figs.keys():
		if not live.has(id):
			_drop(id)


## Whether a walker first seen in state `st`, `since_trip` seconds into a trip, came into view
## already down on the ground (Gloam.get_up's risen dead): past the point its fall thuds.
static func seen_lying(st: String, since_trip: float) -> bool:
	return st == "trip" and since_trip >= Gloam.TRIP_FALL * 0.75 and since_trip < Gloam.TRIP_FALL + Gloam.TRIP_LIE


## Where a Zombai at `pos` facing `yaw` would look among `targets` (travellers' feet): the
## nearest within STARE_RANGE that it can turn its head to, as {yaw, pitch} off its facing
## (yaw + to its left, as the travellers' own look), or {} for none.
static func stare_at(pos: Vector3, yaw: float, targets: Array) -> Dictionary:
	var best := STARE_RANGE * STARE_RANGE
	var out := {}
	for t in targets:
		var d := Vector2((t as Vector3).x - pos.x, (t as Vector3).z - pos.z)
		var d2 := d.length_squared()
		if d2 >= best or d2 < 0.09:
			continue
		var rel := wrapf(atan2(d.x, d.y) - yaw, -PI, PI)
		if absf(rel) > STARE_MAX:
			continue
		best = d2
		# its eyes sit about where a traveller's do, so the pitch is the height between feet over the reach
		out = {"yaw": rel, "pitch": clampf(-((t as Vector3).y - pos.y) / maxf(sqrt(d2), 0.5), -0.4, 0.4)}
	return out


## Eases f's stare towards `want` ({} lets it go) and lays it on `p`'s neck and head.
func _stare(f: Dictionary, p: Dictionary, want: Dictionary, delta: float) -> void:
	var k := 1.0 - exp(-STARE_RATE * delta)
	var sy := lerpf(float(f.get("stare_yaw", 0.0)), float(want.get("yaw", 0.0)), k)
	var sp := lerpf(float(f.get("stare_pitch", 0.0)), float(want.get("pitch", 0.0)), k)
	f.stare_yaw = sy
	f.stare_pitch = sp
	if absf(sy) < 0.001 and absf(sp) < 0.001:
		return
	p["Chest"] = (p.get("Chest", Vector3.ZERO) as Vector3) + Vector3(0.0, sy * 0.15, 0.0)
	p["Neck"] = (p.get("Neck", Vector3.ZERO) as Vector3) + Vector3(sp * 0.4, sy * 0.4, 0.0)
	p["Head"] = (p.get("Head", Vector3.ZERO) as Vector3) + Vector3(sp * 0.6, sy * 0.45, 0.0)


## A hound (Gloam's pack) has no skeleton: HoundBody poses its few nodes. Its sounds: a
## snarl now and then, a yelp-thud when it goes down.
func _sync_hound(f: Dictionary, view: ZombaiView, id: int, st: String, pos: Vector3, now: float) -> void:
	var node: Node3D = f.node
	node.position = pos
	node.rotation = Vector3(0.0, view.facing(id, now), 0.0)
	var down := view.since_down(id, now) if st == "down" else INF
	var hit := view.since_stagger(id, now)
	var p := HoundBody.pose(st, float(f.phase), float(f.speed), float(f.t), view.windup(id, now), hit, down)
	_hear(f, p, st, pos, node.rotation.y, now)
	poses[id] = p
	f.pose = p
	HoundBody.apply(node, p)
	if st != str(f.get("st", st)):
		f.thudded = false
	f.st = st
	if st == "down" and not bool(f.thudded) and down >= 0.35:
		f.thudded = true
		_say(f, _thud, 0.8, -6.0)
	elif st != "down" and now >= float(f.groan_at):
		_say(f, _groans[posmod(id + int(f.t), _groans.size())], HOUND_PITCH + 0.1 * fposmod(float(id) * 0.37, 1.0), -6.0)
		f.groan_at = now + _next_groan(id, st, float(f.t), "sprinter")


## An unaware, standing hound hears a traveller running near (`loud`): its head comes up and
## turns to the noise, and stays up a while after the noise stops (HoundBody.prick).
func _hear(f: Dictionary, p: Dictionary, st: String, pos: Vector3, yaw: float, now: float) -> void:
	var dt := clampf(now - float(f.get("heard_now", now)), 0.0, 0.1)
	f.heard_now = now
	var near := HoundBody.PRICK_RANGE * HoundBody.PRICK_RANGE
	for l in loud:
		var d := Vector2((l as Vector3).x - pos.x, (l as Vector3).z - pos.z)
		if d.length_squared() < near:
			near = d.length_squared()
			f.heard_at = now
			f.heard_yaw = wrapf(atan2(d.x, d.y) - yaw, -PI, PI)
	var listening := st in ["wander", "drawn"] and now - float(f.get("heard_at", -INF)) < HoundBody.PRICK_HOLD
	var k := float(f.get("prick", 0.0))
	k = lerpf(k, 1.0 if listening else 0.0, 1.0 - exp(-(HoundBody.PRICK_IN if listening else 2.0) * dt))
	f.prick = k
	HoundBody.prick(p, k, float(f.get("heard_yaw", 0.0)))


## Plays a feed's or a blow's moments: a rasp when arms come up, a groan when one turns on
## someone. Returns how many sounds it started.
func play_events(events: Array, view: ZombaiView, now: float) -> int:
	var n := 0
	for e in events:
		var f: Dictionary = _figs.get(int(e.id), {})
		if f.is_empty():
			continue
		match str(e.event):
			"windup":
				if f.kind == "sprinter":
					_say(f, _rasp, SPRINTER_RASP_PITCH, 1.0)
				elif f.kind == "hound":
					_say(f, _rasp, HOUND_PITCH, 0.0) # the snarl as it gathers to spring
				elif f.kind == "brute":
					_say(f, _rasp, BRUTE_PITCH * 0.9, 3.0)
				else:
					_say(f, _rasp, 1.0, 0.0)
				n += 1
			"bolt":
				# The last of a broken pack turns tail: a long whine, its cry pitched down a little.
				_say(f, _keens[posmod(int(e.id) + 2, _keens.size())], HOUND_WHINE_PITCH, -5.0)
				f.groan_at = now + 30.0 # nothing more from it on the way out
				n += 1
			"checked":
				# A sprinter jabbed off its swipe (Gloam.SPRINTER_CHECK): a sharp cry cut short.
				_say(f, _keens[posmod(int(e.id) + 1, _keens.size())], SPRINTER_CHECK_PITCH, -3.0)
				f.groan_at = now + _next_groan(int(e.id), "recover", f.t, "sprinter")
				n += 1
			"swatted":
				# A hound turned off its bite (Gloam.HOUND_SWAT): a short yelp, its cry pitched up.
				_say(f, _keens[posmod(int(e.id), _keens.size())], HOUND_YELP_PITCH, -3.0)
				f.groan_at = now + _next_groan(int(e.id), "recover", f.t, "sprinter")
				n += 1
			"stumble", "trip":
				# A grunt as its feet go (a groan cut short, pitched up), on the next groan's clock.
				if f.kind == "sprinter":
					_say(f, _keens[posmod(int(e.id) + 1, _keens.size())], 1.2, -4.0)
				else:
					_say(f, _groans[posmod(int(e.id) + 1, _groans.size())], 1.3 * voice_pitch(str(f.kind)), -4.0)
				n += 1
			"hunt":
				if f.kind == "sprinter":
					_say(f, _keens[posmod(int(e.id), _keens.size())], 1.04, 0.0)
				else:
					_say(f, _groans[posmod(int(e.id), _groans.size())], 1.05 * voice_pitch(str(f.kind)), -1.0)
				f.groan_at = now + _next_groan(int(e.id), "hunt", f.t, str(f.kind))
				n += 1
	return n


## The quake (Gloam.QUAKE_AT): a brute's slam that throws others down lands with a deeper,
## heavier thump than its plain slam, once a slam: you hear the ground go.
func _shake(now: float) -> void:
	_slams = _slams.filter(func(sl): return now - float(sl.at) <= QUAKE_HEAR)
	for sl in _slams:
		if bool(sl.get("shook", false)):
			continue
		for p in _tripped:
			if quake_threw(sl.pos, float(sl.yaw), p):
				sl.shook = true
				quakes += 1
				_say(sl.f, _thud, QUAKE_PITCH, 6.0)
				break
	_tripped.clear()


## Whether a figure that went down at `pos` was thrown by a brute's slam from `brute` facing
## `yaw` (within Gloam.QUAKE_RADIUS, plus the wire's slack, of where its fists land).
static func quake_threw(brute: Vector3, yaw: float, pos: Vector3) -> bool:
	var spot := Vector2(brute.x, brute.z) + Vector2(sin(yaw), cos(yaw)) * Gloam.QUAKE_AT
	return Vector2(pos.x, pos.z).distance_to(spot) <= Gloam.QUAKE_RADIUS + 0.5


## Whether a figure going from `was` to `st` is faltering: it began to reel with no blow of its
## own in the last FALTER_UNSTRUCK seconds.
static func falters(was: String, st: String, since_flinch: float) -> bool:
	return st == "stagger" and was in ["hunt", "drawn", "wander"] and since_flinch > FALTER_UNSTRUCK


## Whether one at `pos` is at your back: within BACK_NEAR of `ear` and past BACK_ANGLE off
## `forward` (flat).
static func at_your_back(pos: Vector3, ear: Vector3, forward: Vector3) -> bool:
	if not ear.is_finite():
		return false
	var off := Vector2(pos.x - ear.x, pos.z - ear.z)
	var fwd := Vector2(forward.x, forward.z)
	if off.length() > BACK_NEAR or off.length() < 0.01 or fwd.length() < 0.01:
		return false
	return absf(fwd.angle_to(off)) > BACK_ANGLE


## Whether figure `f` (any Dictionary: it keeps at_back and back_at in it) cues now: hunting,
## it has just come round to your back (`back`, not last frame), and not within BACK_GAP of its last.
static func back_cue(f: Dictionary, back: bool, st: String, now: float) -> bool:
	var was := bool(f.get("at_back", false))
	f.at_back = back
	if not back or was or not st in ["hunt", "drawn"] or now - float(f.get("back_at", -INF)) < BACK_GAP:
		return false
	f.back_at = now
	return true


## Seconds until a walker's next groan (a sprinter's next cry: quicker).
static func _next_groan(id: int, st: String, t: float, kind: String = "walker") -> float:
	var hunting := st in ["hunt", "drawn", "grab"]
	var r := (KEEN_HUNT if hunting else KEEN_IDLE) if kind == "sprinter" else (GROAN_HUNT if hunting else GROAN_IDLE)
	return lerpf(r.x, r.y, fposmod(float(id) * 0.6180339 + t * 0.137, 1.0))


## How far kind's voice carries: a sprinter's cry reaches well past where you can see it, and
## a brute's deep groan further than a walker's.
static func hear_range(kind: String) -> float:
	match kind:
		"sprinter":
			return SprinterBody.SWIPE_HEAR
		"brute":
			return BRUTE_HEAR
	return HEAR_RANGE


## How a walker-voiced kind's groans are pitched against a walker's (a brute's lower).
static func voice_pitch(kind: String) -> float:
	return BRUTE_PITCH if kind == "brute" else 1.0


## The groan (a sprinter: the keen) that comes round now and then.
func _cry(f: Dictionary, id: int, st: String, now: float) -> void:
	if f.kind == "sprinter":
		_say(f, _keens[posmod(id + int(f.t), _keens.size())], 0.95 + 0.1 * fposmod(float(id) * 0.37, 1.0), -2.0)
	else:
		_say(f, _groans[posmod(id + int(f.t), _groans.size())], (0.92 + 0.16 * fposmod(float(id) * 0.37, 1.0)) * voice_pitch(str(f.kind)), -3.0)
	f.groan_at = now + _next_groan(id, st, f.t, str(f.kind))


func _make(id: int, kind: String, pos: Vector3, now: float) -> Dictionary:
	var node := Node3D.new()
	node.name = "Walker%d" % id
	node.scale = Vector3.ONE * ZombaiBody.size_of(id) # always even: the sprinter is stretched in its rest
	if kind == "brute":
		node.scale = BRUTE_SCALE
	var sk: Skeleton3D
	if kind == "hound":
		node.scale = Vector3.ONE * (0.95 + 0.1 * fposmod(float(id) * 0.6180339, 1.0))
		node.add_child(HoundBody.build())
		var hv := AudioStreamPlayer3D.new()
		hv.name = "Voice"
		hv.unit_size = 5.0
		hv.max_distance = HEAR_RANGE
		hv.position = Vector3(0.0, 0.7, 0.4)
		node.add_child(hv)
		add_child(node)
		return {"node": node, "sk": null, "voice": hv, "last": pos, "phase": fposmod(float(id) * 0.37, 1.0),
			"speed": 0.0, "t": float(id) * 1.3, "pose": {}, "groan_at": now + 0.5 + fposmod(float(id) * 0.71, 1.0), "thudded": false, "kind": kind}
	if kind == "sprinter":
		sk = SprinterBody.rig(SprinterBody.variant_of(id))
	elif kind == "brute":
		var v := ZombaiBody.variant_of(id)
		if not _brute_meshes.has(v):
			_brute_meshes[v] = Carved.brute_mesh(v)
		sk = Carved.rig(_brute_meshes[v])
		RealBody.dress(sk, Carved.brute_style(v))
		# The animator sets only bones' rotations and positions, so this scale holds.
		sk.set_bone_pose_scale(sk.find_bone("Head"), Vector3.ONE * BRUTE_HEAD)
	else:
		sk = Carved.rig(_meshes[ZombaiBody.variant_of(id)])
		RealBody.dress(sk, Carved.zombai_style(ZombaiBody.variant_of(id)))
	node.add_child(sk)
	var voice := AudioStreamPlayer3D.new()
	voice.name = "Voice"
	voice.unit_size = 7.0 if kind in ["sprinter", "brute"] else 5.0
	voice.max_distance = hear_range(kind)
	voice.position = Vector3(0.0, 1.5, 0.0)
	node.add_child(voice)
	var feet: AudioStreamPlayer3D = null
	if kind == "brute":
		feet = AudioStreamPlayer3D.new() # its own player: a footfall never cuts off a groan
		feet.name = "Feet"
		feet.unit_size = 6.0
		feet.max_distance = STEP_HEAR
		feet.position = Vector3(0.0, 0.1, 0.0)
		node.add_child(feet)
	add_child(node)
	# A sprinter cries out almost as soon as it's in range, often before it's out of the dark.
	var first := 0.3 + fposmod(float(id) * 0.71, 1.0) * 0.5 if kind == "sprinter" else 1.0 + fposmod(float(id) * 0.71, 1.0) * 4.0
	return {"node": node, "sk": sk, "voice": voice, "last": pos, "phase": fposmod(float(id) * 0.37, 1.0),
		"speed": 0.0, "t": float(id) * 1.3, "pose": {}, "groan_at": now + first, "thudded": false, "kind": kind, "feet": feet}


## Its feet onto the turf, tilted to the slope, the hips sunk so the lower one reaches (the
## traveller's AvatarAnimator.ground_feet), easing in and out over PLANT_RATE: a walker on a
## hillside stands on it instead of one foot in the air and one in the hill. Not while it is
## falling or down. The sprinter's legs are the traveller's stretched (SprinterBody.LEG_STRETCH),
## thigh and shin alike, so its feet plant the same way at that scale.
func _on_ground(f: Dictionary, p: Dictionary, st: String, pos: Vector3, yaw: float, leg_scale: float, delta: float) -> Dictionary:
	var want := 0.0 if st in ["down", "trip", "stumble"] or not ground.is_valid() else 1.0
	if f.kind == "sprinter":
		leg_scale *= SprinterBody.LEG_STRETCH
	var pl := move_toward(float(f.get("plant", want)), want, AvatarAnimator.PLANT_RATE * delta)
	f.plant = pl
	if pl <= 0.01:
		return p
	if p == f.pose:
		p = p.duplicate()
	AvatarAnimator.ground_feet(p, pos, yaw, ground, leg_scale, pl)
	return p


## The pose to draw: f's pose with its hanging gear swung (ZombaiGear), kicked by a new flinch;
## a body that is down lies still.
func _with_gear(f: Dictionary, st: String, pos: Vector3, yaw: float, since_flinch: float, delta: float) -> Dictionary:
	if st == "down":
		return f.pose
	if not f.has("gear"):
		f.gear = ZombaiGear.new()
	var gear: ZombaiGear = f.gear
	var fl := since_flinch if since_flinch >= 0.0 else INF
	if fl < 0.2 and fl < float(f.get("flinch_seen", INF)):
		gear.kick()
	f.flinch_seen = fl
	var lean := not st in ["stagger", "trip", "stumble", "grab", "recover"]
	return gear.step(pos, yaw, (f.pose as Dictionary).duplicate(), delta, lean)


func _say(f: Dictionary, stream: AudioStream, pitch: float, db: float) -> void:
	var v: AudioStreamPlayer3D = f.voice
	if v == null or not is_instance_valid(v) or not v.is_inside_tree():
		return
	v.stream = stream
	v.pitch_scale = pitch
	v.volume_db = db
	v.play()


func _drop(id: int) -> void:
	var f: Dictionary = _figs[id]
	if is_instance_valid(f.node):
		(f.node as Node3D).queue_free()
	_figs.erase(id)
	poses.erase(id)


## How many walker nodes exist right now (tests: nothing leaks as walkers come and go).
func live_nodes() -> int:
	return _figs.size()


## Whether a stride going from phase `prev` to `cur` (0..1, forwards by less than half a
## stride) lands a foot: -1 the left (STEP_PHASES[0]), 1 the right, 0 none.
static func footfall(prev: float, cur: float) -> int:
	var step := fposmod(cur - prev, 1.0)
	if step <= 0.0 or step >= 0.5:
		return 0
	for i in STEP_PHASES.size():
		var d := fposmod(float(STEP_PHASES[i]) - prev, 1.0)
		if d > 0.0 and d <= step:
			return -1 if i == 0 else 1
	return 0


## Where one footfall clod is `age` seconds after the foot came down, and how big: low and
## outward, settling as it goes. Scale 0 once it's done.
static func step_dust_xform(origin: Vector3, vel: Vector3, age: float) -> Transform3D:
	if age < 0.0 or age >= STEP_DUST_LIFE:
		return Transform3D(Basis().scaled(Vector3.ZERO), origin)
	var k := age / STEP_DUST_LIFE
	var pos := origin + vel * age * (1.0 - 0.5 * k)
	var s := 0.3 * sin(PI * sqrt(k))
	return Transform3D(Basis().scaled(Vector3(s, s * 0.6, s)), pos)


## A brute's foot comes down on `side` (-1 left, 1 right): the thud from its feet and a puff of
## dust from under that foot (not in the water).
func _footfall(f: Dictionary, id: int, pos: Vector3, yaw: float, side: int, now: float) -> void:
	footfalls += 1
	var feet: AudioStreamPlayer3D = f.get("feet")
	if feet != null and is_instance_valid(feet) and feet.is_inside_tree() and not _steps.is_empty():
		feet.stream = _steps[posmod(id + footfalls, _steps.size())]
		feet.pitch_scale = 0.94 + 0.12 * fposmod(float(id) * 0.37 + float(footfalls) * 0.29, 1.0)
		feet.volume_db = STEP_DB
		feet.play()
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var foot := pos + right * float(side) * STEP_FOOT * BRUTE_SCALE.x
	if Wade.wading(foot):
		return
	for i in STEP_DUST:
		var a := yaw + TAU * (float(i) + 0.5 * float(side)) / float(STEP_DUST)
		var vel := Vector3(sin(a), 0.0, cos(a)) * 0.9 + Vector3(0.0, 0.3 + 0.08 * float(i), 0.0)
		var slot := _next_puff
		_next_puff = (_next_puff + 1) % STEP_DUST_POOL
		_puffs = _puffs.filter(func(p): return int(p.slot) != slot)
		_puffs.append({"slot": slot, "origin": foot + Vector3(0.0, 0.06, 0.0), "vel": vel, "born": now})


func live_puffs() -> int:
	return _puffs.size()


func _dust_layer() -> MultiMesh:
	var clod := SphereMesh.new()
	clod.radius = 0.5
	clod.height = 0.7
	clod.radial_segments = 5
	clod.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Emberlight.paint(clod, Palette.SAND.lerp(Palette.HAZE, 0.65), 0.25)
	mm.instance_count = STEP_DUST_POOL
	for i in STEP_DUST_POOL:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "StepDust"
	mmi.multimesh = mm
	mmi.material_override = Emberlight.material("solid")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	add_child(mmi)
	return mm


func _step_dust(now: float) -> void:
	if _dust == null:
		return
	var keep: Array = []
	for p in _puffs:
		var age: float = now - float(p.born)
		_dust.set_instance_transform(int(p.slot), step_dust_xform(p.origin, p.vel, age))
		if age < STEP_DUST_LIFE:
			keep.append(p)
	_puffs = keep
	var mmi := get_node_or_null("StepDust") as MultiMeshInstance3D
	if mmi != null and mmi.visible != not _puffs.is_empty():
		mmi.visible = not _puffs.is_empty()


## Forget everyone (logout, disconnect).
func clear() -> void:
	for id in _figs.keys():
		_drop(id)
	_puffs.clear()
	_step_dust(0.0)
