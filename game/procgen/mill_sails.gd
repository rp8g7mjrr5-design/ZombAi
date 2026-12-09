class_name MillSails
extends Node3D
## A derelict windmill's sails (RuinKit.build_ruin hangs them here, about the windshaft): they
## still creak round in the wind, never steady. A slow drift with two gusts on top that now and
## then nearly stop them and now and then push them on, so they read as weather, not a motor.
## Client only, one rotation a frame; nothing else is touched. Each mill has its own phase.
## Now and then the old shaft creaks (Sfx.mill_creak, a 3D sound heard near the mill): more
## often when a gust pushes the sails on, never while they all but stand in a lull.

const DRIFT := 0.16 ## radians a second at the middle of the wind (about 40 s a turn)
const GUST := 0.6 ## how far the gusts swing that (0.4x to 1.6x the drift, before the lull)
const LULL := 0.12 ## the slowest it ever goes, as a share of the drift: it never quite stops

var axis := Vector3.BACK ## world axis the sails turn about (the windshaft)
var phase := 0.0 ## seconds: where this mill is in the wind
const CREAK_GAP := Vector2(4.0, 9.0) ## seconds between creaks: the short end in a gust
const CREAK_QUIET := 0.6 ## below this share of the drift the sails are too slow to creak
const CREAK_HEAR := 55.0 ## metres: heard round the mill, not across the fields
const CREAK_DB := -9.0

var turned := 0.0 ## radians turned so far (for tests)
var creaks := 0 ## creaks started (for tests)
var next_creak := 2.0 ## phase (seconds) of the next creak
var _rest := Basis.IDENTITY
var _player: AudioStreamPlayer3D
static var _streams: Array = []


func _ready() -> void:
	_rest = basis
	next_creak = phase + 2.0 + fposmod(phase * 3.7, CREAK_GAP.y)
	if _streams.is_empty():
		for v in Sfx.CREAK_VARIANTS:
			_streams.append(Sfx.mill_creak(v))
	_player = AudioStreamPlayer3D.new()
	_player.name = "Creak"
	_player.max_distance = CREAK_HEAR
	_player.unit_size = 8.0
	_player.volume_db = CREAK_DB
	add_child(_player)


## Whether the shaft creaks now, `t` seconds into this mill's wind, and when it may next.
## Returns the phase of the next creak if it creaks now, else -1.
static func creak_due(t: float, due: float) -> float:
	if t < due:
		return -1.0
	var v := speed_at(t) / DRIFT
	if v < CREAK_QUIET:
		return -1.0 # a lull: the sails all but stand
	var gap := lerpf(CREAK_GAP.y, CREAK_GAP.x, clampf((v - CREAK_QUIET) / (1.0 + GUST - CREAK_QUIET), 0.0, 1.0))
	return t + gap + fposmod(t * 1.618, 1.5)


## The sails' turning speed (rad/s) `t` seconds into this mill's wind.
static func speed_at(t: float) -> float:
	var g := 0.65 * sin(t * 0.21) + 0.35 * sin(t * 0.57 + 1.3)
	return DRIFT * maxf(LULL, 1.0 + GUST * g)


func advance(dt: float) -> void:
	turned = fmod(turned + speed_at(phase) * dt, TAU)
	phase += dt
	basis = Basis(axis, -turned) * _rest
	var nxt := creak_due(phase, next_creak)
	if nxt >= 0.0:
		next_creak = nxt
		creaks += 1
		if _player != null and not _streams.is_empty():
			_player.stream = _streams[creaks % _streams.size()]
			_player.pitch_scale = 0.92 + 0.16 * fposmod(phase * 0.37, 1.0)
			_player.play()


func _process(delta: float) -> void:
	advance(delta)
