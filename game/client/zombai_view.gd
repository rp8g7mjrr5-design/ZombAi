class_name ZombaiView
extends RefCounted
## What the client knows about the Zombai walkers in view (protocol v10: `net.gloam_changed`
## and `net.gloam_struck`), as plain data: where each one is drawn now, which way it faces,
## what it is doing, how long its raised grab has left, and the walkers just put down, which
## stay on the ground a while before they sink away. No meshes, so the bot test and unit tests
## use it as is; `ZombaiFigures` draws from it.
##
## The fun it is for: you see one coming, you hear it, its arms come up and you have a moment
## to step back or hit first, and when your last blow lands it goes over where it stood.
##
## Smoothing is HerdView's: updates come about 5 a second, unreliable, so each starts a BLEND
## from where the walker is drawn to where the server has it; a first sighting or a jump past
## SNAP_DIST is placed at once. An empty update, or a walker missing from one, has left view,
## unless a blow just put it down: then it becomes a body (`fallen`) for LIE_SECONDS, sinks
## for SINK_SECONDS and is gone.

const BLEND := 0.24 ## a little longer than the 0.2 s between sends, so motion never stalls
const SNAP_DIST := 10.0 ## metres between updates that count as a jump (a sprinter runs 5 m/s at most)
const LIE_SECONDS := 6.0 ## a body stays down this long ...
const SINK_SECONDS := 2.0 ## ... then sinks into the ground over this long
const SINK_DEPTH := 0.6 ## metres it sinks
const FLINCH_SECONDS := 0.25 ## a struck walker jerks for this long
## A blow that puts one down knocks it round as it goes (fall_yaw): it turns into the blow over this
## long, easing out, at most FALL_TURN_MAX (a body spun right round reads as a cartoon).
const FALL_TURN := 0.3
const FALL_TURN_MAX := deg_to_rad(75.0)
## A heavy blow staggers a walker on the frame it lands (s2c_gloam_hits is reliable, s2c_gloam
## is not, so an update sent just before the blow can arrive after it): for this long an
## update that still says it is walking doesn't cancel the stagger and restart it.
const STAGGER_HOLD := 0.35
## A late packet or a fresh grab? Inside STAGGER_HOLD of a swat or a check, a "grab" could be an
## update sent before the blow (the bite or swipe that is already off) or a new grab the server
## really raised (the client guessed the swat or check from its own view, and the server's grab
## may have closed already). s2c_gloam is unreliable_ordered, so one grab's windup_left only
## falls from update to update: a "grab" with more than this left than the last one seen is a
## new grab, and its arms come up at once (a death you can always see coming).
const FRESH_GRAB := 0.05

## A stumble or a trip ("stumble", "trip": the clumsy dead, Gloam.stumble) carries its seconds
## left in windup_left, so the fall and the get-up are timed to the server's: `trip_at` is when
## it started, as this client's clock has it.
##
## id -> {from, to, from_yaw, to_yaw, since, state, windup_left, windup_at, flinch_at, stagger_at, kind, trip_at}
var walkers := {}
## id -> {pos, yaw, since}: walkers put down, lying where they fell
var fallen := {}
var updates := 0
var windups := 0 ## raised grabs seen since the last clear()
var downs := 0 ## walkers seen put down since the last clear()
var bolts := 0 ## hounds seen turn tail, the last of a broken pack (Gloam.HOUND_BOLT_DOWNS)
var kicks := 0 ## crawlers seen kicked back by a jab (Gloam.CRAWLER_KICK)
var swats := 0 ## hounds seen swatted off their bite (Gloam.HOUND_SWAT)
var checks := 0 ## sprinters seen checked off their swipe by a jab (Gloam.SPRINTER_CHECK)
var hitches := 0 ## walkers seen knocked back a step by a jab (Gloam.JAB_HITCH)
var follow_throughs := 0 ## walkers seen put over by a second haymaker (Gloam.FOLLOW_UP)


## One s2c_gloam at time `now`. Returns the moments it brought, each {id, event}: "appear",
## "leave", "windup" (its arms just came up: the grab's telegraph) or "hunt" (it just turned
## on someone: the groan that says it saw you).
func feed(entries: PackedFloat32Array, now: float) -> Array:
	updates += 1
	var events: Array = []
	if entries.size() % Gloam.WIRE_STRIDE != 0:
		return events # malformed: keep what we have, the next one replaces it
	var seen := {}
	for w in Gloam.from_wire(entries):
		var id := int(w.id)
		if fallen.has(id):
			continue # a late packet about one we already saw go down
		var target := Vector3(float(w.x), Terrain.height(float(w.x), float(w.z)), float(w.z))
		var yaw := float(w.yaw)
		var st := str(w.state)
		seen[id] = true
		if not walkers.has(id):
			walkers[id] = {"from": target, "to": target, "from_yaw": yaw, "to_yaw": yaw, "since": now,
				"state": st, "windup_left": float(w.windup_left), "windup_at": now, "flinch_at": -INF, "stagger_at": -INF,
				"kind": str(w.kind), "trip_at": _trip_start(st, float(w.windup_left), now)}
			if st == "stagger":
				walkers[id].stagger_at = now # came into view reeling (a follow-through is on)
			events.append({"id": id, "event": "appear"})
			if st == "grab":
				windups += 1
				events.append({"id": id, "event": "windup"})
			continue
		var c: Dictionary = walkers[id]
		var drawn := position(id, now)
		if Vector2(drawn.x - target.x, drawn.z - target.z).length() > SNAP_DIST:
			drawn = target
		c.from = drawn
		c.from_yaw = facing(id, now)
		c.to = target
		c.to_yaw = yaw
		c.since = now
		# A late update from before the blow: keep reeling. Never over a raised grab, though:
		# the telegraph always shows (a death you can see coming).
		if str(c.state) == "stagger" and not st in ["stagger", "grab", "stumble", "trip"] and now - float(c.stagger_at) < STAGGER_HOLD:
			st = "stagger"
		# A late update from before a swat still shows the bite winding up: it's off.
		if str(c.state) == "recover" and st == "grab" and now - float(c.get("swat_at", -INF)) < STAGGER_HOLD \
				and not _fresh_grab(c, float(w.windup_left)):
			st = "recover"
		# A late update from before a check still shows the swipe winding up: it's off.
		if str(c.state) == "stagger" and st == "grab" and now - float(c.get("check_at", -INF)) < STAGGER_HOLD \
				and not _fresh_grab(c, float(w.windup_left)):
			st = "stagger"
		# A late update from before a follow-through still shows it reeling: it's going over.
		if str(c.state) == "trip" and st != "trip" and now - float(c.get("felled_at", -INF)) < STAGGER_HOLD:
			st = "trip"
		if st != str(c.state):
			if st == "grab":
				windups += 1
				events.append({"id": id, "event": "windup"})
			elif st == "hunt" and not str(c.state) in ["grab", "recover", "stagger"]:
				events.append({"id": id, "event": "hunt"})
			elif st == "drawn" and str(w.kind) == "hound" and str(c.state) in ["hunt", "grab", "recover", "stagger"]:
				# The broken pack (Gloam.HOUND_BOLT_DOWNS): a hound off the hunt straight to a run
				# is the last of its pack turning tail (or, rarely, one giving up on prey that
				# outran it: the whine fits that too).
				bolts += 1
				events.append({"id": id, "event": "bolt"})
			if st == "stagger":
				c.stagger_at = now
			if st in ["stumble", "trip"]:
				c.trip_at = _trip_start(st, float(w.windup_left), now)
				events.append({"id": id, "event": st})
		if st == "grab":
			c.windup_left = float(w.windup_left)
			c.windup_at = now
		c.state = st
		c.kind = str(w.kind) # a walker that lost its legs comes up a crawler
	for id in walkers.keys():
		if not seen.has(id):
			walkers.erase(id)
			events.append({"id": id, "event": "leave"})
	return events


## True when a "grab" with `left` seconds to go is a new grab, not a late update of the one last
## seen (c.windup_left, set by the last "grab" this walker showed): see FRESH_GRAB.
static func _fresh_grab(c: Dictionary, left: float) -> bool:
	return left > float(c.get("windup_left", INF)) + FRESH_GRAB


## s2c_gloam_hits: a blow landed on `ids`; `downed` went down for good. Returns the moments,
## each {id, event}: "struck" for a walker still standing, "down" for one put down. A heavy
## blow staggers at once (before the next s2c_gloam says so), so the hit reads on the frame,
## except on a walker with its arms raised: there only a crafted weapon's blow breaks the grab
## (Gloam.BREAK_POISE) and the blow doesn't say which weapon, so it only jerks and the next
## s2c_gloam (a fifth of a second) tells whether it reels or the grab still closes.
## `hold` (your own blow's hit-stop, HitFeel.stop_seconds) freezes each one struck for that long
## first, so the walker catches on the same frames as your swing and its jerk, reel or fall
## starts after (held).
##
## `jerked`: walkers whose jerk already played when your blow landed on screen (pre_struck,
## ImpactPrediction): they keep that jerk and hold instead of jerking a second time, and only
## what the blow did (a reel, a fall, a kill) plays now.
##
## `knocks`: walker id -> the way the blow drove it (Knockback.push, worked out from the swinger as
## the server does): its reel leans and turns its head that way (push), and one put down turns
## into the blow as it goes over, so it falls the way it was knocked.
func struck(kind: String, ids: Array, downed: Array, now: float, hold: float = 0.0, jerked: Array = [], knocks: Dictionary = {}) -> Array:
	var events: Array = []
	var after := now + maxf(hold, 0.0)
	for raw in ids:
		var id := int(raw)
		if not walkers.has(id):
			continue
		var knock: Vector2 = knocks.get(id, Vector2.ZERO)
		if downed.has(raw) or downed.has(id):
			var t := since_trip(id, now)
			var prone := state(id) == "trip" and t >= Gloam.TRIP_FALL * 0.6 and t < Gloam.TRIP_FALL + Gloam.TRIP_LIE + Gloam.TRIP_GETUP * 0.5
			var yaw := facing(id, now)
			fallen[id] = {"pos": position(id, now), "yaw": yaw if prone else fall_yaw(yaw, knock), "from_yaw": yaw, "since": after, "prone": prone, "held_until": after}
			walkers.erase(id)
			downs += 1
			events.append({"id": id, "event": "down"})
			continue
		var c: Dictionary = walkers[id]
		if knock.length() > 0.01:
			c.knock = Knockback.local(knock, facing(id, now))
			c.knock_at = after
		if not (jerked.has(id) and now - float(c.get("flinch_at", -INF)) < FLINCH_SECONDS + ImpactPrediction.CONFIRM_SECONDS):
			c.flinch_at = after
			c.held_until = after
		c.erase("riposte_until") # only the first blow punishes, as on the server (punishes)
		# Swatted (Gloam.HOUND_SWAT): any blow on a hound winding up its bite turns it away (a
		# hound has no poise), so it breaks off on the frame: a jab twists it away with a yelp,
		# a heavy rocks it back.
		var bite := str(c.get("kind", "")) == "hound" and str(c.state) == "grab"
		if bite and kind != "heavy":
			c.state = "recover"
			c.stagger_at = after
			c.swat_at = after
			swats += 1
			events.append({"id": id, "event": "swatted"})
			continue
		# Kicked (Gloam.CRAWLER_KICK): a jab knocks a crawler back on the frame, unless its claw
		# is already up (or it is already reeling or recovering).
		if kind != "heavy" and str(c.get("kind", "")) == "crawler" and not str(c.state) in ["grab", "recover", "stagger"]:
			c.state = "stagger"
			c.stagger_at = after
			kicks += 1
			events.append({"id": id, "event": "struck"})
			continue
		# Checked (Gloam.SPRINTER_CHECK): a jab on a sprinter winding up its swipe knocks it off
		# its line on the frame, with a sharp cry.
		if kind != "heavy" and str(c.get("kind", "")) == "sprinter" and str(c.state) == "grab":
			c.state = "stagger"
			c.stagger_at = after
			c.check_at = after
			c.riposte_until = after + Gloam.SPRINTER_CHECK_RIPOSTE # the next blow punishes it
			checks += 1
			events.append({"id": id, "event": "checked"})
			continue
		# The jab's hitch (Gloam.JAB_HITCH): a jab knocks a walker coming at you back a step on
		# the frame, at most once in Gloam.JAB_EVERY, as the server has it.
		if kind != "heavy" and str(c.get("kind", "walker")) == "walker" and str(c.state) in ["hunt", "drawn", "wander", "wary"] \
				and after >= float(c.get("jab_ok_at", -INF)):
			c.jab_ok_at = after + Gloam.JAB_EVERY
			c.state = "stagger"
			c.stagger_at = after
			c.hitch_at = after # a hitch, not a reel: no follow-through off it (_follows_through)
			hitches += 1
			events.append({"id": id, "event": "struck"})
			continue
		# Followed through (Gloam.FOLLOW_UP): a haymaker on a walker still reeling from the last
		# one puts it over on the frame, with its grunt, instead of a fifth of a second later.
		if kind == "heavy" and _follows_through(c, after):
			c.state = "trip"
			c.trip_at = after
			c.felled_at = after
			c.stagger_at = -INF
			follow_throughs += 1
			events.append({"id": id, "event": "struck"})
			events.append({"id": id, "event": "trip"})
			continue
		# A haymaker on a buried brute: it doesn't rock back, but the next in rhythm floors it.
		if kind == "heavy" and _buried(c, after):
			c.shaken_at = after
		# (A brute never rocks back: Gloam.steady.)
		if kind == "heavy" and (bite or not str(c.state) in ["grab", "stumble", "trip"]) and not Gloam.steady(str(c.get("kind", "walker"))):
			c.state = "stagger"
			c.stagger_at = after
		events.append({"id": id, "event": "struck"})
	return events


## Your own blow landed on screen at `now` on `ids` (ImpactPrediction.sure_hits), before the
## server's word: each one jerks on the frame, held first for your hit-stop `hold`, as struck()
## would have it. Nothing else changes until s2c_gloam_hits says what the blow did.
func pre_struck(ids: Array, now: float, hold: float = 0.0) -> void:
	var after := now + maxf(hold, 0.0)
	for raw in ids:
		var id := int(raw)
		if walkers.has(id):
			walkers[id].flinch_at = after
			walkers[id].held_until = after


## Whether brute `c` still has its fists in the dirt at `at` (mark_buried, still recovering).
static func _buried(c: Dictionary, at: float) -> bool:
	return str(c.state) == "recover" and at < float(c.get("buried_until", -INF))


## Your dodge made brute `id`'s slam close on air at `now` (a close call): the server buries its
## fists (Gloam.overreach, BRUTE_BURIED), so two haymakers now floor it. Only a brute.
func mark_buried(id: int, now: float) -> void:
	if walkers.has(id) and Gloam.steady(kind(id)):
		walkers[id].buried_until = now + float(Gloam.KINDS.brute.recover) + Gloam.BRUTE_BURIED


## Whether a haymaker at `at` on walker `c` is a follow-through, as Gloam.strike has it: not a
## crawler, hound or brute, not already down, its arms not up (there bare hands may only be
## shrugged off, so the next wire decides), and staggered within Gloam.FOLLOW_UP.
static func _follows_through(c: Dictionary, at: float) -> bool:
	var k := str(c.get("kind", "walker"))
	if Gloam.steady(k):
		# Floored (Gloam.BRUTE_BURIED): a brute whose slam you dodged late (buried) and that
		# took a haymaker inside FOLLOW_UP since.
		return _buried(c, at) and at - float(c.get("shaken_at", -INF)) <= Gloam.FOLLOW_UP
	if k in ["crawler", "hound"]:
		return false
	if str(c.state) in ["grab", "stumble", "trip"]:
		return false
	if float(c.get("hitch_at", -INF)) == float(c.get("stagger_at", -INF)):
		return false # its last stagger was a jab's hitch (Gloam.JAB_HITCH), not a haymaker's reel
	return at - float(c.get("stagger_at", -INF)) <= Gloam.FOLLOW_UP


## Whether a haymaker landing on walker `id` at `now` would put it over (Gloam.FOLLOW_UP), as
## struck() will show it: asked first, so your swing can catch a beat longer (HitFeel "over").
func follows_through(id: int, now: float) -> bool:
	return walkers.has(id) and _follows_through(walkers[id], now)


## Whether a blow landing on walker `id` at `now` punishes it (Gloam.RIPOSTE after a check,
## SPRINTER_CHECK_RIPOSTE): asked first, so your haymaker catches heavier (HitFeel "over").
func punishes(id: int, now: float) -> bool:
	return walkers.has(id) and now < float(walkers[id].get("riposte_until", -INF))


## Drops bodies that have finished sinking. Returns the ids dropped.
func expire(now: float) -> Array:
	var gone: Array = []
	for id in fallen.keys():
		if now - float(fallen[id].since) >= LIE_SECONDS + SINK_SECONDS:
			fallen.erase(id)
			gone.append(id)
	return gone


## Forget every walker and body (logout, disconnect).
func clear() -> void:
	walkers.clear()
	fallen.clear()


func has(id: int) -> bool:
	return walkers.has(id)


## How far from the drawn spot to the server's a walker has come at `now`, 0..1. Even pace
## (not eased in and out): an eased blend slowed and sped up five times a second, which made
## the shamble stutter; a straight one keeps its feet at a steady walk between updates.
func blend(id: int, now: float) -> float:
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty():
		return 1.0
	return clampf((now - float(c.since)) / BLEND, 0.0, 1.0)


## The turn's blend: eased, so a walker swings round instead of snapping.
func turn_blend(id: int, now: float) -> float:
	var t := blend(id, now)
	return t * t * (3.0 - 2.0 * t)


## Where a walker is drawn at `now`, on the ground (a body: where it fell, sinking at the end).
## Vector3.ZERO for one we don't know.
func position(id: int, now: float) -> Vector3:
	if fallen.has(id):
		var f: Dictionary = fallen[id]
		var p: Vector3 = f.pos
		return Vector3(p.x, Terrain.height(p.x, p.z) - sink(id, now), p.z)
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty():
		return Vector3.ZERO
	var q: Vector3 = (c.from as Vector3).lerp(c.to, blend(id, now))
	q.y = Terrain.height(q.x, q.z)
	return q


## How far a body has sunk into the ground at `now`, 0 until LIE_SECONDS.
func sink(id: int, now: float) -> float:
	if not fallen.has(id):
		return 0.0
	var k := clampf((now - float(fallen[id].since) - LIE_SECONDS) / SINK_SECONDS, 0.0, 1.0)
	return SINK_DEPTH * k * k


func facing(id: int, now: float) -> float:
	if fallen.has(id):
		var f: Dictionary = fallen[id]
		var k := clampf((now - float(f.since)) / FALL_TURN, 0.0, 1.0)
		return lerp_angle(float(f.get("from_yaw", f.yaw)), float(f.yaw), 1.0 - (1.0 - k) * (1.0 - k))
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty():
		return 0.0
	return lerp_angle(float(c.from_yaw), float(c.to_yaw), turn_blend(id, now))


func state(id: int) -> String:
	if fallen.has(id):
		return "down"
	return str(walkers.get(id, {}).get("state", ""))


## How far through its raised grab a walker is at `now`, 0..1 (1: the grab closes), counted
## down from the server's windup_left so the pose lands on the server's moment. 0 when it
## isn't winding up.
func windup(id: int, now: float) -> float:
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty() or str(c.state) != "grab":
		return 0.0
	var left := float(c.windup_left) - (now - float(c.windup_at))
	return clampf(1.0 - left / Gloam.windup_seconds(kind(id)), 0.0, 1.0)


## Whether walker `id` is down on the ground at `now`, as Gloam.is_down has it on the server
## (face down in a trip, or a crawler): a haymaker there is a finishing blow.
func grounded(id: int, now: float) -> bool:
	if not walkers.has(id):
		return false
	if kind(id) == "crawler":
		return true
	if state(id) != "trip":
		return false
	var t := since_trip(id, now)
	return t >= Gloam.TRIP_FALL * 0.6 and t < Gloam.TRIP_FALL + Gloam.TRIP_LIE + Gloam.TRIP_GETUP * 0.5


## Whether a haymaker with `weapon` swung from `from` facing `yaw` at `now` would land on a
## walker that is down (grounded): then the swing is drawn as a downward finishing chop
## (AvatarClips "finish") instead of the level haymaker that would sail over its back.
func grounded_in_swing(from: Vector3, yaw: float, weapon: String, now: float) -> bool:
	for id in walkers:
		if grounded(id, now) and Weapons.in_swing(from, yaw, position(id, now), Gloam.radius(kind(id)), weapon, "heavy"):
			return true
	return false


## Walker `id`'s kind ("walker", "sprinter": protocol v21; "brute"), "walker" if unknown.
func kind(id: int) -> String:
	return str(walkers.get(id, {}).get("kind", "walker"))


## Seconds since a walker was last struck (INF if never), and since it last staggered.
func since_flinch(id: int, now: float) -> float:
	return now - float(walkers.get(id, {}).get("flinch_at", -INF))


func since_stagger(id: int, now: float) -> float:
	return now - float(walkers.get(id, {}).get("stagger_at", -INF))


## The way walker `id`'s last blow knocked it, in its own frame (Knockback.local: x to its left, y
## back), while that blow's reel can still be playing; zero when no knock is known (a blow seen
## only through s2c_gloam, or long ago): the reel then rocks straight back as it always did.
func push(id: int, now: float) -> Vector2:
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty() or now - float(c.get("knock_at", -INF)) > STAGGER_HOLD + ZombaiBody.STAGGER:
		return Vector2.ZERO
	return c.get("knock", Vector2.ZERO)


## The yaw a walker facing `yaw` turns to as a blow knocking it along `knock` (world, flat) puts it
## down: the fall (AvatarClips.knockdown) goes over backwards, so it turns until its back is to the
## blow's way, at most FALL_TURN_MAX. No knock: it goes over where it faced.
static func fall_yaw(yaw: float, knock: Vector2) -> float:
	if knock.length() < 0.01:
		return yaw
	var want := atan2(-knock.x, -knock.y) # facing away from the way it goes: it falls back along it
	return wrapf(yaw + clampf(wrapf(want - yaw, -PI, PI), -FALL_TURN_MAX, FALL_TURN_MAX), -PI, PI)


## Seconds since a walker's stumble or trip began (INF when it isn't stumbling or tripping).
func since_trip(id: int, now: float) -> float:
	var c: Dictionary = walkers.get(id, {})
	if c.is_empty() or not str(c.state) in ["stumble", "trip"]:
		return INF
	return maxf(0.0, now - float(c.get("trip_at", now)))


## When a stumble or trip with `left` seconds to go, seen at `now`, began.
static func _trip_start(st: String, left: float, now: float) -> float:
	match st:
		"trip":
			return now - maxf(0.0, Gloam.TRIP_SECONDS - left)
		"stumble":
			return now - maxf(0.0, Gloam.STUMBLE_SECONDS - left)
	return -INF


## Whether a body went down face down (put down on the ground after a trip).
func fell_prone(id: int) -> bool:
	return bool(fallen.get(id, {}).get("prone", false))


## Seconds since a body went down.
## Whether walker or body `id` is held in the hit-stop of a blow that just landed on it (struck).
func held(id: int, now: float) -> bool:
	var c: Dictionary = walkers.get(id, fallen.get(id, {}))
	return now < float(c.get("held_until", -INF))


func since_down(id: int, now: float) -> float:
	return now - float(fallen.get(id, {}).get("since", now))


## Walkers standing in view, lowest id first.
func ids() -> Array:
	var out := walkers.keys()
	out.sort()
	return out


## Bodies on the ground, lowest id first.
func bodies() -> Array:
	var out := fallen.keys()
	out.sort()
	return out
