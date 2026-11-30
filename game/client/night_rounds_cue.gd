class_name NightRoundsCue
extends RefCounted
## Hears a night's wave come (gameplay "night rounds", Gloam.night_round). The rounds are pure
## maths on the world clock, so the client works them out from the synced time itself and
## plays Sfx.rising when a wave starts: a far chorus of the dead, heard before any walker is
## seen. No words on screen (owner direction 10: a fight is told by motion and sound only).
## The lull after a wave has no cue: the quiet is the cue.

const CHECK_EVERY := 0.5 ## seconds between looks at the clock

var _last_key := "" ## "" until the first look, so a login mid-wave plays nothing
var _wait := 0.0


## Call every frame with the frame's delta and the client's world seconds. True on the one
## look that sees a new wave begin (never on the first look after setup or reset).
func step(delta: float, world_seconds: float) -> bool:
	_wait -= delta
	if _wait > 0.0:
		return false
	_wait = CHECK_EVERY
	return observe(world_seconds)


## One look at the clock, without the throttle (the unit tests call this directly).
func observe(world_seconds: float) -> bool:
	var r := Gloam.night_round(world_seconds)
	var key := "%d:%s" % [int(r.round), str(r.wave)]
	var first := _last_key == ""
	var changed := key != _last_key
	_last_key = key
	return not first and changed and bool(r.wave)


## Forget what was heard (a new login or world): the next look only takes note.
func reset() -> void:
	_last_key = ""
	_wait = 0.0
