class_name MillSails
extends Node3D
## A derelict windmill's sails (RuinKit.build_ruin hangs them here, about the windshaft): they
## still creak round in the wind, never steady. A slow drift with two gusts on top that now and
## then nearly stop them and now and then push them on, so they read as weather, not a motor.
## Client only, one rotation a frame; nothing else is touched. Each mill has its own phase.

const DRIFT := 0.16 ## radians a second at the middle of the wind (about 40 s a turn)
const GUST := 0.6 ## how far the gusts swing that (0.4x to 1.6x the drift, before the lull)
const LULL := 0.12 ## the slowest it ever goes, as a share of the drift: it never quite stops

var axis := Vector3.BACK ## world axis the sails turn about (the windshaft)
var phase := 0.0 ## seconds: where this mill is in the wind
var turned := 0.0 ## radians turned so far (for tests)
var _rest := Basis.IDENTITY


func _ready() -> void:
	_rest = basis


## The sails' turning speed (rad/s) `t` seconds into this mill's wind.
static func speed_at(t: float) -> float:
	var g := 0.65 * sin(t * 0.21) + 0.35 * sin(t * 0.57 + 1.3)
	return DRIFT * maxf(LULL, 1.0 + GUST * g)


func advance(dt: float) -> void:
	turned = fmod(turned + speed_at(phase) * dt, TAU)
	phase += dt
	basis = Basis(axis, -turned) * _rest


func _process(delta: float) -> void:
	advance(delta)
