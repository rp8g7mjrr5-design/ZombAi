class_name Nights
## Days survived (Basics 2, roadmap Phase 2): the nights a character lives through on this
## island. A number you want to beat, and a reason to make it to morning.
##
## The rule (always-on world): a night counts if you were online for part of it and never went
## down during it. It is counted at dawn if you are online, or at your next login if you logged
## out before the sun came up. A knock-down ends the run (back to 0, and that night can't count
## any more); a wipe starts a new run on the new island. The best run is kept for good, across
## wipes.
##
## Three numbers on the character, all add-only (migration 0011), all 0 in older saves:
##   days_survived  the current run, in nights lived through;
##   best_days      the longest run this character ever had;
##   night_seen     the night being lived through now: its id (> 0) once you were online in it,
##                  minus its id (< 0) once you went down in it, 0 for none.
## A night's id is the day number (WorldClock.day_number) of the morning that ends it, so the
## night before day 5 is night 5, and every server agrees on it with nothing stored.
##
## Pure maths on a character Dictionary; the server calls tick() every tick, down() on a
## knock-down and new_world() after a wipe.


## The id of the night that `world_seconds` falls in (only meaningful at night): the day number
## of the morning that ends it.
static func night_id(world_seconds: float) -> int:
	var day := WorldClock.day_number(world_seconds)
	return day + 1 if WorldClock.day_fraction(world_seconds) >= WorldClock.NIGHT_START else day


## The id of the last night that has already ended at `world_seconds`.
static func last_night_id(world_seconds: float) -> int:
	if WorldClock.is_night(world_seconds):
		return night_id(world_seconds) - 1
	return WorldClock.day_number(world_seconds)


## Settle a night that is over, then mark the one going on now. Returns true when a night was
## just counted (the caller saves the character and tells the player).
static func tick(ch: Dictionary, world_seconds: float) -> bool:
	var counted := settle(ch, world_seconds)
	if WorldClock.is_night(world_seconds) and int(ch.get("night_seen", 0)) == 0:
		ch.night_seen = night_id(world_seconds)
	return counted


## If the night in `night_seen` has ended, count it (when it was lived through) and clear it.
## A night id from the future (a clock moved backwards) is cleared without counting.
static func settle(ch: Dictionary, world_seconds: float) -> bool:
	var seen := int(ch.get("night_seen", 0))
	if seen == 0:
		return false
	var now_id := night_id(world_seconds) if WorldClock.is_night(world_seconds) else -1
	if absi(seen) == now_id:
		return false # still going on
	ch.night_seen = 0
	if seen < 0 or seen > last_night_id(world_seconds):
		return false
	ch.days_survived = days(ch) + 1
	ch.best_days = maxi(best(ch), days(ch))
	return true


## A knock-down: the run is over, and the night it happened in can't count.
static func down(ch: Dictionary, world_seconds: float) -> void:
	settle(ch, world_seconds) # a night that ended before the fall still counted
	ch.days_survived = 0
	ch.night_seen = -night_id(world_seconds) if WorldClock.is_night(world_seconds) else 0


## A wipe washed this character up on a new island: a new run, the best kept.
static func new_world(ch: Dictionary) -> void:
	ch.best_days = best(ch)
	ch.days_survived = 0
	ch.night_seen = 0


static func days(ch: Dictionary) -> int:
	return maxi(0, int(ch.get("days_survived", 0)))


static func best(ch: Dictionary) -> int:
	return maxi(days(ch), int(ch.get("best_days", 0)))


## What joins s2c_needs (no protocol bump: clients ignore keys they don't know).
static func to_wire(ch: Dictionary) -> Dictionary:
	return {"days": days(ch), "best_days": best(ch)}


## "Days survived 3 (best 7)." for the hidden /vitals days dev command.
static func describe(ch: Dictionary) -> String:
	return "Days survived %d (best %d)." % [days(ch), best(ch)]
