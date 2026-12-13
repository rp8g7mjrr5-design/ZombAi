class_name Footsteps
extends RefCounted
## Footstep sounds in time with every avatar's walk cycle. The animator's `stepped`
## (AvatarAnimator, the same interface WalkAnim had) says on which frame a foot comes down; this plays a soft turf step right then. Your own steps are heard
## flat (they are always under you); other players' steps come from where they walk and fade
## out with distance, so a player passing close by is heard before they reach the screen edge.
## Wading through marsh water (Wade) the step is a slosh instead (Sfx.wade_step).
##
## A dodge lands with a scuff (Sfx.dodge_scuff): `land(id, node, my_id, my_pos)` as the dash
## ends, a skid of both feet on the turf, or a splash in marsh water.
##
## Usage: `build(parent)` once, then `step(id, node, anim, my_id, my_pos)` for each avatar
## after its `anim.step()`, `land(...)` when a dodge's dash ends, and `forget(id)` when an
## avatar leaves.

const OWN_DB := -15.0       ## your own steps: quiet, under the world
const OTHER_DB := -9.0      ## another player's steps at a metre (3D falloff from there)
const SLOW_DROP_DB := -6.0  ## extra quiet at the slowest gait that still steps
const HEAR_RANGE := 18.0    ## metres; further steps are not played at all
const PITCH_SPREAD := 0.06  ## each step's pitch varies by up to this much either way
const SCUFF_DB := 4.0       ## a dodge's landing over a step: both feet, a skid
const CROUCH_DB := -9.0     ## crouched (Crouch, protocol v28): a creeping step is a soft pad

var streams: Array[AudioStreamWAV] = []
var wet_streams: Array[AudioStreamWAV] = [] ## the same variants, sloshing through a marsh
var own: AudioStreamPlayer
var voices := {} ## peer id -> AudioStreamPlayer3D on that avatar
var played := 0  ## steps actually played, for tests and the bot behaviour
var scuff: AudioStreamWAV     ## a dodge landing on turf
var wet_scuff: AudioStreamWAV ## a dodge landing in marsh water
var landed := 0  ## dodge landings actually played, for tests
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 31337
	for v in Sfx.FOOTSTEP_VARIANTS:
		streams.append(Sfx.footstep(v))
		wet_streams.append(Sfx.wade_step(v))
	scuff = Sfx.dodge_scuff(false)
	wet_scuff = Sfx.dodge_scuff(true)


## Makes the player for your own steps under `parent`.
func build(parent: Node) -> void:
	own = AudioStreamPlayer.new()
	own.name = "Footsteps"
	own.volume_db = OWN_DB
	own.max_polyphony = 2
	parent.add_child(own)


## The variant for an avatar's nth footfall: walks through all four, starting where the
## avatar's id puts it, so two players side by side don't step with the same sound.
static func variant_for(id: int, count: int) -> int:
	return posmod(id + count, Sfx.FOOTSTEP_VARIANTS)


## How much quieter a step is at gait `amount` (0..1): full at a walk, softer when easing in.
static func gait_db(amount: float) -> float:
	var span := 1.0 - WalkAnim.FOOTSTEP_MIN_GAIT
	var k := clampf((amount - WalkAnim.FOOTSTEP_MIN_GAIT) / span, 0.0, 1.0)
	return lerpf(SLOW_DROP_DB, 0.0, k)


## How much quieter a step is for how low `anim` is crouched (its `crouch`, 0..1; 0 for an
## animator that has none).
static func crouch_db(anim) -> float:
	var c = anim.get("crouch") if anim is Object else null
	return CROUCH_DB * clampf(float(c), 0.0, 1.0) if c != null else 0.0


## Whether this avatar's footfall should be heard at all.
static func hears(id: int, my_id: int, distance: float) -> bool:
	return id == my_id or distance <= HEAR_RANGE


## What a footfall would play right now: {} when nothing (no foot down, or too far), else
## {own: bool, variant: int, pitch: float, db: float, wet: bool}. Pure apart from the pitch
## dice. `wet` is a step through marsh water (Wade.wading where the avatar stands).
func pick(id: int, node: Node3D, anim, my_id: int, my_pos: Vector3) -> Dictionary:
	if not anim.stepped or node == null:
		return {}
	if not hears(id, my_id, node.position.distance_to(my_pos)):
		return {}
	var own_step := id == my_id
	return {
		"own": own_step,
		"variant": variant_for(id, anim.footsteps),
		"pitch": 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD),
		"db": (OWN_DB if own_step else OTHER_DB) + gait_db(anim.amount()) + crouch_db(anim),
		"wet": Wade.wading(node.position),
	}


## Call after `anim.step()`. Plays a step if a foot just came down. Returns true if it did.
func step(id: int, node: Node3D, anim, my_id: int, my_pos: Vector3) -> bool:
	var k := pick(id, node, anim, my_id, my_pos)
	if k.is_empty() or not node.is_inside_tree():
		return false
	var p: Node = own if k.own else voice(id, node)
	if p == null or not p.is_inside_tree():
		return false
	p.set("stream", (wet_streams if k.wet else streams)[k.variant])
	p.set("pitch_scale", k.pitch)
	p.set("volume_db", k.db)
	p.call("play")
	played += 1
	return true


## What a dodge landing would play right now for avatar `id` standing at `pos`: {} when too
## far to hear, else {own: bool, pitch: float, db: float, wet: bool}. A step's loudness plus
## SCUFF_DB; `wet` in marsh water (Wade.wading). Pure apart from the pitch dice.
func pick_land(id: int, pos: Vector3, my_id: int, my_pos: Vector3) -> Dictionary:
	if not hears(id, my_id, pos.distance_to(my_pos)):
		return {}
	var own_land := id == my_id
	return {
		"own": own_land,
		"pitch": 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD),
		"db": (OWN_DB if own_land else OTHER_DB) + SCUFF_DB,
		"wet": Wade.wading(pos),
	}


## Plays a dodge's landing on avatar `id` (its node `node`), heard like its steps. Returns
## true if it did.
func land(id: int, node: Node3D, my_id: int, my_pos: Vector3) -> bool:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return false
	var k := pick_land(id, node.position, my_id, my_pos)
	if k.is_empty():
		return false
	var p: Node = own if k.own else voice(id, node)
	if p == null or not p.is_inside_tree():
		return false
	p.set("stream", wet_scuff if k.wet else scuff)
	p.set("pitch_scale", k.pitch)
	p.set("volume_db", k.db)
	p.call("play")
	landed += 1
	return true


## Drops the voice of an avatar that left (its node is freed with it).
func forget(id: int) -> void:
	voices.erase(id)


## The 3D voice riding avatar `node`, made on first use.
func voice(id: int, node: Node3D) -> AudioStreamPlayer3D:
	var had: Variant = voices.get(id) # untyped: the avatar (and its voice) may have been freed
	if had != null and is_instance_valid(had) and (had as Node).get_parent() == node:
		return had
	var p := AudioStreamPlayer3D.new()
	p.name = "Footsteps"
	p.unit_size = 3.0
	p.max_distance = HEAR_RANGE
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.max_polyphony = 2
	node.add_child(p)
	voices[id] = p
	return p
