class_name Grime
extends RefCounted
## Mud and blood that build up on a traveller and wash off in water (the owner's polish list,
## "Wear and variety"). Client-side looks only: nothing goes on the wire or in a save, so each
## player sees everyone in view weather the same rules, and it starts clean on every join.
##
## - Mud builds slowly with every metre walked, fast wading through a marsh (Wade).
## - Blood: a hurt spatters you (a grab); landing blows on the Zombai spatters you a little.
## - Standing in clear water (the sea, a lake: under the water level but not marsh) washes both
##   off in a few seconds. Both also fade very slowly on their own (rain and wear).
##
## - Wet: wading or standing in water soaks the clothes up to how deep it is; out of it they
##   dry from the top down over a minute and a half.
##
## Usage: `grime.step(id, pos, delta)` each frame for each traveller, `grime.hurt(id)` and
## `grime.struck(id)` on those moments, then
## `RealBody.set_wear(skel, grime.mud(id), grime.blood(id), grime.wet(id))`.

const MUD_PER_M := 0.0012 ## mud a metre on dry ground (about 800 m from clean to the knees)
const MUD_WADE := 0.25 ## mud a second wading through marsh water
const WASH := 0.45 ## mud and blood a second washed off standing in clear water
const FADE := 0.002 ## mud and blood a second worn off on their own (about 8 minutes)
const BLOOD_HURT := 0.4 ## blood a hurt spatters on
const BLOOD_STRIKE := 0.12 ## blood a blow you land spatters on
const JUMP := 6.0 ## m in a frame: a teleport, not a walk (no mud)
const WASH_DEPTH := 0.15 ## m of water over the ground that starts washing
const SOAK := 2.5 ## wet a second, rising to the water's depth
const DRY := 1.0 / 90.0 ## wet a second drying out of the water
const WADE_WET := 0.45 ## how high a marsh soaks you (share of RealBody.WET_HEIGHT): to the knees

var _state := {} ## id -> {mud, blood, last: Vector3}


## One frame for traveller `id` standing at `pos` (pos.y is the ground there).
func step(id: int, pos: Vector3, delta: float, water_level := NAN, wading := false) -> void:
	var s: Dictionary = _state.get(id, {})
	if s.is_empty():
		s = {"mud": 0.0, "blood": 0.0, "wet": 0.0, "last": pos}
		_state[id] = s
	var walked := Vector2(pos.x - s.last.x, pos.z - s.last.z).length()
	if walked > JUMP:
		walked = 0.0
	s.last = pos
	var wl := water_level if not is_nan(water_level) else Terrain.water_level()
	var in_water := is_finite(wl) and wl - pos.y > WASH_DEPTH
	var wade := wading if not is_nan(water_level) else Wade.wading(pos)
	var mud := float(s.mud)
	var blood := float(s.blood)
	if wade:
		mud += MUD_WADE * delta
	elif in_water:
		mud -= WASH * delta
		blood -= WASH * delta
	else:
		mud += MUD_PER_M * walked
	mud -= FADE * delta
	blood -= FADE * delta
	# soaked up to the water's depth (a marsh to the knees), drying from the top once out
	var depth := 0.0
	if is_finite(wl) and wl > pos.y:
		depth = clampf((wl - pos.y) / RealBody.WET_HEIGHT, 0.0, 1.0)
	if wade:
		depth = maxf(depth, WADE_WET)
	var wet := float(s.get("wet", 0.0))
	s.wet = minf(wet + SOAK * delta, depth) if depth > wet else maxf(wet - DRY * delta, depth)
	s.mud = clampf(mud, 0.0, 1.0)
	s.blood = clampf(blood, 0.0, 1.0)


## `id` was hurt: blood spatters on.
func hurt(id: int) -> void:
	_add(id, "blood", BLOOD_HURT)


## `id` landed a blow on one of the Zombai: a little of it on them.
func struck(id: int) -> void:
	_add(id, "blood", BLOOD_STRIKE)


func mud(id: int) -> float:
	return float(_state.get(id, {}).get("mud", 0.0))


func wet(id: int) -> float:
	return float(_state.get(id, {}).get("wet", 0.0))


func blood(id: int) -> float:
	return float(_state.get(id, {}).get("blood", 0.0))


## Forget `id` (they left view): they come back clean.
func forget(id: int) -> void:
	_state.erase(id)


func _add(id: int, key: String, amount: float) -> void:
	if not _state.has(id):
		return
	var s: Dictionary = _state[id]
	s[key] = clampf(float(s[key]) + amount, 0.0, 1.0)
