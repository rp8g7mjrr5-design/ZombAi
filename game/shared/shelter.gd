class_name Shelter
## Shelter (base building milestone 2; the plan's "a roof over you and a fire inside speed
## rest recovery"): what a hut is for between fights. Pure rules over BuildPieces.placed and
## the lit fires, so the server and the client agree without a word on the wire.
##
## - **Out in the open** health trickles back only to half (Vitals.HP_REGEN_CAP); past that
##   it takes a bandage, as before.
## - **Under a roof** (a floor or roof, anyone's, over your head) it comes back to ROOF_CAP.
## - **Under a roof with a lit fire beside you** (Campfires.WARM_RADIUS) you mend all the way,
##   HEARTH_RATE times as fast: a warm hut is where you get your health back.
## Never in a fight: Vitals' out-of-combat rule still holds.

const NONE := 0
const ROOF := 1
const HEARTH := 2
const ROOF_CAP := 0.8 ## share of max health a roof lets you mend to
const HEARTH_RATE := 2.0 ## how much faster you mend by a fire under a roof
const ABOVE_MIN := 1.6 ## metres over your feet a lid's underside must be (not the floor you stand on)
const ABOVE_MAX := 6.5 ## ...and at most this far up (a storey and a roof's rise)


## Whether a floor or a roof (BuildPieces.placed) is over a body whose feet are at `pos`.
static func roofed(pos: Vector3) -> bool:
	var at := Vector2(pos.x, pos.z)
	for p in BuildPieces.placed:
		if not BuildPieces.is_lid(str(p.kind)):
			continue
		var c: Vector3 = p.pos
		if Vector2(c.x, c.z).distance_to(at) > BuildPieces.CELL:
			continue
		for b in BuildPieces.boxes(p):
			var under := float(b.y0) - pos.y
			if under < ABOVE_MIN or under > ABOVE_MAX:
				continue
			var rel: Vector2 = at - (b.c as Vector2)
			var ax: Vector2 = b.ax
			var half: Vector2 = b.half
			if absf(rel.dot(ax)) <= half.x and absf(rel.dot(Vector2(-ax.y, ax.x))) <= half.y:
				return true
	return false


## A lit fire within Campfires.WARM_RADIUS of `pos` in `fires` ([{pos}], the client's list).
static func warm_in(fires: Array, pos: Vector3) -> bool:
	for f in fires:
		var q: Vector3 = f.pos
		if Vector2(q.x, q.z).distance_to(Vector2(pos.x, pos.z)) <= Campfires.WARM_RADIUS:
			return true
	return false


## NONE, ROOF or HEARTH for feet at `pos`, `warm` whether a lit fire is beside them.
static func level(pos: Vector3, warm: bool) -> int:
	if not roofed(pos):
		return NONE
	return HEARTH if warm else ROOF


## The share of max health the out-of-combat trickle reaches at `lvl`.
static func cap(lvl: int) -> float:
	match lvl:
		ROOF:
			return ROOF_CAP
		HEARTH:
			return 1.0
	return Vitals.HP_REGEN_CAP


## How fast the trickle runs at `lvl` (1 in the open).
static func rate(lvl: int) -> float:
	return HEARTH_RATE if lvl == HEARTH else 1.0
