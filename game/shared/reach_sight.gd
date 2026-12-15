class_name ReachSight
## No searching through walls (owner playtest, 2026-12-15: "I shouldn't be able to search for
## crates through walls"). A ruin's crate, chest, sack or body (Loot), your dropped sack
## (Sacks) and a chest you built (BuildPieces.chest_near) are only in reach when nothing
## stands between you and it: the flat line from your feet to it may not cross a solid
## (MoveSolids: a ruin wall, a built wall, a tree trunk, a boulder, a wreck's side) that stands
## at your hand's height. What you reach over (a crate, a workbench, a low wall stump) is fair,
## and so is the thing you reach for: a solid with the target inside it (the crate's own box)
## never blocks.
##
## Shared and pure, like ArrowPath: the server refuses the search with it and the client only
## shows "[E] Search" when it holds, over the same MoveSolids list, so the prompt never offers
## what the server would refuse.

## Heights above your feet (or the target's, whichever is higher) your reach can run at: low,
## round a waist-high rail or under a beam, and high, over a crate, a bench, a fence or a low
## wall stump. A solid stops a line only where it stands at that line's height.
const HANDS := [0.5, 1.3]
## How far from its middle you may lay a hand on what you search (a crate is about 0.8 m
## across): a crate whose corner shows past a door post is reachable, one wholly behind a wall
## is not.
const EDGE := 0.3
## Metres short of the point a solid may start and not count (rounding at a face you touch).
const SLACK := 0.05


## Whether a hand at `from` (feet) reaches the thing standing at `to` (its middle) without a
## solid in the way: some line from you to its middle or to a point EDGE out from it, at one of
## the HANDS heights, crosses no solid but the thing itself.
static func clear(from: Vector3, to: Vector3) -> bool:
	if not from.is_finite() or not to.is_finite():
		return true
	var o := Vector2(from.x, from.z)
	var own := Vector2(to.x, to.z)
	if o.distance_to(own) < 0.001:
		return true
	var base := maxf(from.y, to.y)
	for off in [Vector2.ZERO, Vector2(EDGE, 0), Vector2(-EDGE, 0), Vector2(0, EDGE), Vector2(0, -EDGE)]:
		var t: Vector2 = own + off
		var length := o.distance_to(t)
		if length < 0.001:
			return true
		var dir := (t - o) / length
		var solids := MoveSolids.along(o, dir, length)
		for h in HANDS:
			if _line_clear(solids, o, dir, length, own, base + float(h)):
				return true
	return false


## Whether no solid of `solids` but one holding `own` (the thing itself) or `o` (what you lean
## on) stands at height `y` across the line from `o` running `length` along `dir`.
static func _line_clear(solids: Array, o: Vector2, dir: Vector2, length: float, own: Vector2, y: float) -> bool:
	for s in solids:
		if y < float(s.y0) or y > float(s.y1):
			continue # reached over or under
		if _inside(s, own) or _inside(s, o):
			continue
		if ArrowPath._enter(s, o, dir, length) < length - SLACK:
			return false
	return true


## Whether flat point `q` lies inside solid `s` seen from above.
static func _inside(s: Dictionary, q: Vector2) -> bool:
	var ax: Vector2 = s.ax
	var rel := q - (s.c as Vector2)
	var half: Vector2 = s.half
	return absf(rel.dot(ax)) <= half.x and absf(rel.dot(Vector2(-ax.y, ax.x))) <= half.y
