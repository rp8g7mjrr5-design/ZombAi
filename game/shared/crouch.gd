class_name Crouch
## The crouch (protocol v28): hold C (or Ctrl) and you drop low and creep. Pure rules, unit
## tested without a server (test_gameplay_crouch.gd).
##
## Why: the sneak (Gloam.FRONT_HALF, SIGHT_BEHIND) and the ambush (Gloam.AMBUSH) were there, but
## getting behind a ruin's guard was luck: by day a walker spots you SIGHT_DAY ahead, and there
## was no way to make yourself smaller. Crouched, the shambling dead see you only half as far
## ahead (SIGHT_SHARE_DAY), so you can work round a guard, creep in and swing first. At night
## they still sense all round, a little less far (SIGHT_SHARE_NIGHT): the dark is never safe.
## Sprinters and hounds hunt by ear and nose, so a crouch doesn't hide you from them (HIDES).
##
## What it costs: you creep (SPEED of GameConfig.WALK_SPEED, slower than a backpedal), and it
## doesn't hide you from something already hunting you: it only changes who notices you.
## A crouch never locks you in: let go and you stand. You can swing, block and dodge from it.
## A knock-down stands you up (the server says so with s2c_crouch false).
##
## A state on the server is a bool on the session ("crouch").

## Share of GameConfig.WALK_SPEED you may move at crouched (about 1.8 m/s: a creep).
const SPEED := 0.3
## Share of a walker's sight (Gloam.sight_of) at which it notices a crouched player, by day.
## 9 m becomes about 4 m: inside it, it sees you as ever.
const SIGHT_SHARE_DAY := 0.45
## ... at night (the dead are restless and sense all round): 14 m becomes about 10 m.
const SIGHT_SHARE_NIGHT := 0.7
## Kinds of the dead a crouch hides you from (Gloam.KINDS). Sprinters and hounds always hear you.
const HIDES := ["walker", "brute", "crawler"]


## `move` (world x, z, length up to 1) capped for someone crouched. Applying it twice changes
## nothing, so the client's capped move passes the server's cap untouched.
static func limit_move(move: Vector2) -> Vector2:
	if not is_finite(move.x) or not is_finite(move.y):
		return Vector2.ZERO
	return move.limit_length(SPEED)


## How far off a walker of `kind` notices a crouched player, as a share of its usual sight.
## 1 for the dead a crouch doesn't fool.
static func sight_share(kind: String, night: bool) -> float:
	if not kind in HIDES:
		return 1.0
	return SIGHT_SHARE_NIGHT if night else SIGHT_SHARE_DAY


## "" if player can crouch now, else why not: "dead" with no health left.
static func check(vitals: Dictionary) -> String:
	if vitals.is_empty() or Vitals.is_dead(vitals):
		return "dead"
	return ""
