extends RefCounted
## Base class for pluggable bot-test behaviours.
##
## Drop a script in tests/bot_test/behaviours/<stream>_<what>.gd that does
## `extends "res://tests/bot_test/bot_behaviour.gd"` and overrides any of the hooks
## below. Every bot in the bot test loads every behaviour in that folder, so a stream
## can make bots use its new feature without editing bot.gd.
##
## Inside a hook you can use:
##   bot            the bot node (bot.net for RPCs and signals, bot.my_pos, bot.my_id,
##                  bot.bot_name, bot.rng for deterministic randomness, bot.elapsed)
##   fail(msg)      record a failure; the bot test fails if any behaviour fails
##   stat(k, v)     record a stat, reported under stats.behaviours.<name>.<k>
##
## Keep behaviours deterministic (use bot.rng) and cheap: they run on 8+ bots at once.
## Movement belongs to bot.gd; a behaviour that needs to stand still can set
## bot.move = Vector2.ZERO inside on_play.

const DIR := "res://tests/bot_test/behaviours"
const FIRE_MARGIN := 1.5 ## metres past a fire's ring and the walk in (clear_of_fires)

var bot: Node
var name := ""
var stats := {}


## Called once per bot after it has parsed its args, before it connects.
## `net` is the shared Net node, so this is the place to connect to its signals.
func setup(_net: Node) -> void:
	pass


## Called after every successful login. `reconnect` is true for the second login.
func on_login(_reconnect: bool, _character: Dictionary) -> void:
	pass


## Called every frame while the bot is playing (both play phases).
func on_play(_delta: float) -> void:
	pass


## Called for every new snapshot, after bot.gd has done its own checks.
func on_snapshot(_tick: int, _entries: Array) -> void:
	pass


## Called once just before the bot writes its verdict. Assert end-of-run expectations here.
func on_finish() -> void:
	pass


func fail(msg: String) -> void:
	bot.call("_fail", "[%s] %s" % [name, msg])


func stat(key: String, value: Variant) -> void:
	stats[key] = value


## Loads every behaviour script in `dir`, sorted by file name. Returns
## [behaviours: Array, errors: PackedStringArray]. A script that fails to load or does
## not extend this base is reported as an error rather than silently skipped.
static func load_all(dir: String = DIR) -> Array:
	var out: Array = []
	var errors := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return [out, errors]
	var files := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var base: Script = load("res://tests/bot_test/bot_behaviour.gd")
	for f in files:
		var script: Script = load(dir.path_join(f))
		if script == null or not script.can_instantiate():
			errors.append("behaviour %s failed to load" % f)
			continue
		var inst = script.new()
		if not (inst is RefCounted) or not _extends(script, base):
			errors.append("behaviour %s does not extend bot_behaviour.gd" % f)
			continue
		inst.name = f.get_basename()
		out.append(inst)
	return [out, errors]


## The behaviours named in `names` (all of them when `names` is empty), in load order.
static func only(behaviours: Array, names: PackedStringArray) -> Array:
	if names.is_empty():
		return behaviours
	return behaviours.filter(func(b): return names.has(b.name))


static func _extends(script: Script, base: Script) -> bool:
	var s := script
	while s != null:
		if s == base:
			return true
		s = s.get_base_script()
	return false


## "/vitals heal" before a scripted fight (gameplay_brute, _crawler, _hound, _sprinter, _bow,
## _gloam), so it starts at full health whatever the run did to the bot before (a brute's slam
## on a bot already worn down by the sprinter knocked it home mid-test). Not while
## gameplay_vitals is still checking that health holds where /hurt left it.
func heal_for_fight() -> void:
	if not vitals_done():
		return
	bot.send_command("/vitals heal", func(): pass)


## Whether we stand clear of every lit campfire for a scripted fight with a walker raised
## `summon_m` off: a walker never comes within Gloam.FIRE_KEEPAWAY of a lit fire, so one near
## us holds it at the ring's edge, hunting and never reaching us (CI, 2026-12-10: bot *_8's
## sprinter stood 8.4 m off for six haymakers, and every /gloam after it found it still up).
## The fights wait for this like they wait for "wildlife_stalking"; the bot roams meanwhile.
func clear_of_fires(summon_m: float = Gloam.SUMMON_DISTANCE) -> bool:
	return fire_clear(bot.nearest_fire_m(), summon_m)


## The rule behind clear_of_fires: the walker's whole walk in (at most `summon_m`) and our
## own spot stay outside every fire's ring, with FIRE_MARGIN to spare.
static func fire_clear(nearest_fire_m: float, summon_m: float = Gloam.SUMMON_DISTANCE) -> bool:
	return nearest_fire_m > Gloam.FIRE_KEEPAWAY + summon_m + FIRE_MARGIN


## Whether gameplay_vitals is done with this bot (or isn't running). Until it is, its own
## "/hurt 30" and "/hurt 1000" can land in the middle of a fight and read as a blow.
func vitals_done() -> bool:
	for b in bot.behaviours:
		if b.name == "gameplay_vitals" and int(b._step) != int(b.Step.DONE):
			return false
	return true
