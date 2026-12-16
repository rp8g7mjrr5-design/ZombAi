class_name BuildPieceProps
extends RefCounted
## How the timber pieces players build (BuildPieces, Building 3) look: plain sawn boards and
## squared posts, the same pale ash and weathered timber as the workbench (Workbench.ASH_WOOD),
## no paint, no trim (art bible sections 0 and 11: grounded, worked by hand). Every piece is a
## handful of scaled unit boxes, so a whole camp is one MultiMesh and one draw call
## (BuiltPieces), and the build ghost shows exactly the same shapes.
##
## `parts(p)` takes a piece as BuildPieces.list / from_wire give it ({kind, pos, turn, legs})
## and returns [{xform, color}] in world space. A piece's local frame: x along its length (a
## wall runs along x), z across (a roof falls towards +z), y up from `pos.y` (a foundation's
## or a lid's top, a wall's foot).

const BOARD := Palette.BUILD_BOARD ## sawn boards
const BEAM := Palette.BUILD_BEAM ## posts, beams and plates
const ROOF := Palette.BUILD_ROOF ## roof boards
const DECK_BOARDS := 5
const WALL_BOARDS := 6
const ROOF_BOARDS := 6
const POST := 0.22
const PALISADE_STAKES := 10
## The most boxes one piece is drawn with (the ghost's MultiMesh holds this many).
const MAX_PARTS := 24
const BARRICADE_POST := 0.15 ## a barricade's end posts, thicker than its stakes


static func parts(p: Dictionary) -> Array:
	var out: Array = []
	var origin: Vector3 = p.pos
	var turn := Basis(Vector3.UP, float(p.turn))
	var put := func(local: Vector3, size: Vector3, color: Color, tilt: Basis = Basis.IDENTITY) -> void:
		out.append({"xform": Transform3D(turn * tilt * Basis.from_scale(size), origin + turn * local), "color": color})
	var c := BuildPieces.CELL
	match str(p.kind):
		"foundation":
			_deck(put, c, 0.1)
			for x in [-1.0, 1.0]: # two beams under the boards, across them
				put.call(Vector3(x * (c * 0.5 - 0.2), -0.2, 0), Vector3(0.2, 0.22, c), BEAM)
			# A post at each corner, down to the ground right under it (a foundation on a slope
			# stands on long legs on its low side).
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					var local := Vector3(x * (c * 0.5 - 0.2), 0, z * (c * 0.5 - 0.2))
					var w := origin + turn * local
					var foot := Terrain.height(w.x, w.z) - origin.y - 0.15
					var top := -0.3
					if top - foot > 0.02:
						put.call(Vector3(local.x, (top + foot) * 0.5, local.z), Vector3(POST, top - foot, POST), BEAM)
		"floor":
			_deck(put, c, BuildPieces.LID_T)
		"wall":
			_boards(put, -c * 0.5, c * 0.5, 0.0, BuildPieces.WALL_H)
			for x in [-1.0, 1.0]:
				put.call(Vector3(x * (c * 0.5 - POST * 0.5), BuildPieces.WALL_H * 0.5, 0), Vector3(POST, BuildPieces.WALL_H, BuildPieces.WALL_T + 0.06), BEAM)
		"doorway":
			var half := BuildPieces.DOOR_W * 0.5
			_boards(put, -c * 0.5, -half, 0.0, BuildPieces.WALL_H)
			_boards(put, half, c * 0.5, 0.0, BuildPieces.WALL_H)
			_boards(put, -half, half, BuildPieces.DOOR_H, BuildPieces.WALL_H)
			for x in [-1.0, 1.0]: # the door frame's posts, and the outer corner posts
				put.call(Vector3(x * (half + POST * 0.5), BuildPieces.WALL_H * 0.5, 0), Vector3(POST, BuildPieces.WALL_H, BuildPieces.WALL_T + 0.06), BEAM)
				put.call(Vector3(x * (c * 0.5 - POST * 0.5), BuildPieces.WALL_H * 0.5, 0), Vector3(POST, BuildPieces.WALL_H, BuildPieces.WALL_T + 0.06), BEAM)
			put.call(Vector3(0, BuildPieces.DOOR_H + 0.09, 0), Vector3(BuildPieces.DOOR_W + POST * 2.0, 0.18, BuildPieces.WALL_T + 0.08), BEAM)
		"door":
			# Four ledged boards and two battens, hung on the frame's -x side. Open, it swings
			# a quarter turn in round that hinge, to lie along +z.
			var dw := BuildPieces.DOOR_W - 0.06
			var dh := BuildPieces.DOOR_H - 0.04
			var hinge := Vector3(-BuildPieces.DOOR_W * 0.5, 0, 0)
			var swing := Basis(Vector3.UP, -PI * 0.5) if bool(p.get("open", false)) else Basis.IDENTITY
			var hang := func(local: Vector3, size: Vector3, color: Color) -> void:
				put.call(hinge + swing * (local - hinge), size, color, swing)
			var bw := dw / 4.0
			for i in 4:
				hang.call(Vector3(-dw * 0.5 + bw * (i + 0.5), 0.02 + dh * 0.5, 0), Vector3(bw - 0.015, dh, BuildPieces.DOOR_T), BOARD.darkened(0.05 * ((i * 2) % 3)))
			for y in [0.45, dh - 0.45]:
				hang.call(Vector3(0, y, 0.05), Vector3(dw - 0.1, 0.14, 0.04), BEAM)
		"chest":
			# A plank chest: boards round a squared frame, a lid a shade darker, two dark
			# straps over it. Turned to face whoever set it down (+z).
			var hx := BuildPieces.CHEST_HALF.x
			var hz := BuildPieces.CHEST_HALF.y
			var body := BuildPieces.CHEST_H - 0.12
			for i in 3:
				var bh := body / 3.0
				put.call(Vector3(0, bh * (i + 0.5), 0), Vector3(hx * 2.0, bh - 0.015, hz * 2.0), BOARD.darkened(0.05 * ((i * 2) % 3)))
			put.call(Vector3(0, body + 0.06, 0), Vector3(hx * 2.0 + 0.04, 0.12, hz * 2.0 + 0.04), BEAM)
			for x in [-1.0, 1.0]:
				put.call(Vector3(x * (hx - 0.18), BuildPieces.CHEST_H * 0.5, 0), Vector3(0.06, BuildPieces.CHEST_H + 0.01, hz * 2.0 + 0.03), Palette.LEATHER_DARK)
		"claim":
			# A boundary stone (milestone 2): a rough grey standing stone sunk into the ground,
			# a narrower block set on it a touch askew, and beside it a squared post with a
			# strip of madder cloth on a short arm, so the claim reads from across a field.
			put.call(Vector3(-0.08, 0.35, 0), Vector3(0.66, 1.0, 0.4), Palette.ROCK)
			put.call(Vector3(-0.1, 1.02, 0.01), Vector3(0.52, 0.42, 0.34), Palette.ROCK.darkened(0.08), Basis(Vector3.FORWARD, 0.06))
			put.call(Vector3(-0.08, 1.26, 0), Vector3(0.4, 0.1, 0.28), Palette.ROCK.darkened(0.14))
			put.call(Vector3(0.36, 1.0, 0), Vector3(0.12, 2.3, 0.12), BEAM)
			put.call(Vector3(0.5, 2.05, 0), Vector3(0.36, 0.07, 0.07), BEAM)
			put.call(Vector3(0.6, 1.6, 0), Vector3(0.24, 0.84, 0.02), Palette.CLOTH[1])
		"palisade":
			# A palisade (milestone 2): ten pine stakes, each sunk into the ground right under
			# it and cut to a point that shows the pale wood inside, their tops a little uneven,
			# lashed to two rails behind them. Driven in by hand, not sawn: the posts' dark
			# timber, no two stakes the same height.
			var n := PALISADE_STAKES
			var w := BuildPieces.PALISADE_HALF.x * 2.0 / n
			var top := float(p.get("legs", 0.0)) + BuildPieces.PALISADE_H
			for i in n:
				var x := -BuildPieces.PALISADE_HALF.x + w * (i + 0.5)
				var g := origin + turn * Vector3(x, 0, 0)
				var foot := Terrain.height(g.x, g.z) - origin.y - 0.3
				var t: float = top + [0.0, 0.12, -0.06, 0.16, 0.03, -0.1, 0.09, -0.02, 0.14, -0.05][i % 10]
				put.call(Vector3(x, (t + foot) * 0.5, 0), Vector3(w - 0.03, t - foot, w - 0.05), BEAM.darkened(0.05 * ((i * 2) % 3)))
				put.call(Vector3(x, t, 0), Vector3(0.18, 0.18, w - 0.07), BOARD, Basis(Vector3.BACK, PI * 0.25))
			for y in [float(p.get("legs", 0.0)) + 0.5, top - 0.5]:
				put.call(Vector3(0, y, 0.17), Vector3(BuildPieces.PALISADE_HALF.x * 2.0, 0.1, 0.08), BEAM.darkened(0.12))
		"bedroll":
			# A bedroll: a bed of pine boughs, a hide laid over it, its head end rolled, and two
			# hide ties. Its length runs along local z.
			var hx := BuildPieces.BEDROLL_HALF.x
			var hz := BuildPieces.BEDROLL_HALF.y
			put.call(Vector3(0, 0.04, 0), Vector3(hx * 2.1, 0.08, hz * 2.05), Palette.PINE.darkened(0.1))
			put.call(Vector3(0, 0.11, 0.1), Vector3(hx * 1.8, 0.06, hz * 1.7), Palette.LEATHER)
			put.call(Vector3(0, 0.15, -hz + 0.2), Vector3(hx * 1.85, 0.14, 0.32), Palette.LEATHER.darkened(0.1))
			for z in [-hz + 0.12, -hz + 0.28]:
				put.call(Vector3(0, 0.155, z), Vector3(hx * 1.9, 0.15, 0.04), Palette.LEATHER_DARK)
		"barricade":
			# A spiked barricade: a pine log along local x on three crosses of stakes, each
			# pair crossed through it to point out front and back, their sharpened ends showing
			# the pale wood. It sits on the highest ground under it.
			# Each end of the log rests on a stout post driven into the ground right under it,
			# its sawn top pale, so a run of them meets on posts and a corner where two meet at
			# an angle stands on a pair of them instead of two log ends in the air.
			var hx := BuildPieces.BARRICADE_HALF.x
			var mid := float(p.get("legs", 0.0)) + 0.55
			put.call(Vector3(0, mid, 0), Vector3(hx * 2.0, 0.16, 0.16), BEAM.darkened(0.12))
			for e in [-1.0, 1.0]:
				var x: float = e * (hx - BARRICADE_POST * 0.5)
				var g := origin + turn * Vector3(x, 0, 0)
				var foot := Terrain.height(g.x, g.z) - origin.y - 0.3
				var top := mid + 0.2
				put.call(Vector3(x, (top + foot) * 0.5, 0), Vector3(BARRICADE_POST, top - foot, BARRICADE_POST), BEAM.darkened(0.2))
				put.call(Vector3(x, top + 0.01, 0), Vector3(BARRICADE_POST - 0.03, 0.02, BARRICADE_POST - 0.03), BOARD)
			for x in [-hx + 0.25, 0.0, hx - 0.25]:
				for a in [-0.7, 0.7]:
					var tilt := Basis(Vector3.RIGHT, a)
					put.call(Vector3(x, mid, 0), Vector3(0.1, 1.4, 0.1), BEAM.darkened(0.05 if a > 0.0 else 0.0), tilt)
					put.call(Vector3(x, mid, 0) + tilt * Vector3(0, 0.68, 0), Vector3(0.11, 0.14, 0.11), BOARD, tilt)
		"pit":
			# A stake pit: a square of dark dug earth, a low bank of spoil round it with a
			# stone at each corner holding the edge, and five sharpened stakes standing up from
			# its floor, leaning a little, their tips pale.
			var hx := BuildPieces.PIT_HALF.x
			put.call(Vector3(0, -0.02, 0), Vector3(hx * 2.0 - 0.2, 0.06, hx * 2.0 - 0.2), Palette.SOOT.lerp(Palette.PEAT, 0.5))
			for side in [-1.0, 1.0]:
				put.call(Vector3(0, 0.06, side * (hx - 0.05)), Vector3(hx * 2.0, 0.14, 0.16), Palette.BARE_EARTH)
				put.call(Vector3(side * (hx - 0.05), 0.06, 0), Vector3(0.16, 0.14, hx * 2.0 - 0.3), Palette.BARE_EARTH.darkened(0.06))
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					put.call(Vector3(x * (hx - 0.05), 0.1, z * (hx - 0.05)), Vector3(0.24, 0.16, 0.22), Palette.ROCK.darkened(0.04 * (x + z + 2.0)))
			for st in [Vector3(-0.35, 0.0, -0.3), Vector3(0.3, 0.0, -0.25), Vector3(0.0, 0.0, 0.1), Vector3(-0.3, 0.0, 0.35), Vector3(0.35, 0.0, 0.3)]:
				var lean := Basis(Vector3.RIGHT, st.z * 0.5) * Basis(Vector3.BACK, -st.x * 0.5)
				put.call(st + Vector3(0, 0.1, 0), Vector3(0.07, 0.42, 0.07), BEAM, lean)
				put.call(st + lean * Vector3(0, 0.32, 0) + Vector3(0, 0.1, 0), Vector3(0.075, 0.1, 0.075), BOARD, lean)
		"brazier":
			# A brazier (milestone 2): a squat plinth of dressed grey stone, two courses a
			# shade apart, a slab cap with a lip, the fire basin on top (the fire itself is a
			# campfire drawn there: CampfireProps), and four timber corner braces.
			var hx := BuildPieces.BRAZIER_HALF.x
			var h := BuildPieces.BRAZIER_H
			var foot := -0.2
			put.call(Vector3(0, (foot + h * 0.45) * 0.5, 0), Vector3(hx * 1.7, h * 0.45 - foot, hx * 1.7), Palette.ROCK.darkened(0.06))
			put.call(Vector3(0.02, h * 0.45 + h * 0.2, -0.01), Vector3(hx * 1.55, h * 0.4, hx * 1.55), Palette.ROCK.lightened(0.04))
			put.call(Vector3(0, h - 0.06, 0), Vector3(hx * 2.0, 0.12, hx * 2.0), Palette.ROCK.darkened(0.12))
			for x in [-1.0, 1.0]:
				put.call(Vector3(x * hx * 0.9, h - 0.02, 0), Vector3(0.12, 0.14, hx * 2.0), Palette.ROCK.darkened(0.2))
				put.call(Vector3(0, h - 0.02, x * hx * 0.9), Vector3(hx * 2.0, 0.14, 0.12), Palette.ROCK.darkened(0.2))
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					put.call(Vector3(x * hx * 0.82, h * 0.35, z * hx * 0.82), Vector3(0.12, h * 0.7, 0.12), BEAM)
		"drum":
			# An alarm drum (the roadmap's warning bell): two pine posts and a crossbar, a
			# hollowed ash log hung along it on two cords with a dark slot cut down its side, a
			# beater lashed to swing against it, and the tripline: a cord run out low to a stake
			# a few strides off. Sounding ("open"), the log hangs swung out on its cords.
			var hx := BuildPieces.DRUM_HALF.x
			var h := BuildPieces.DRUM_H
			for x in [-hx, hx]:
				put.call(Vector3(x, (h - 0.2) * 0.5, 0), Vector3(0.14, h + 0.2, 0.14), BEAM.darkened(0.05))
			put.call(Vector3(0, h - 0.05, 0), Vector3(hx * 2.0 + 0.3, 0.13, 0.14), BEAM.darkened(0.12))
			var swing := Basis(Vector3.RIGHT, 0.35 if bool(p.get("open", false)) else 0.0)
			var hang := Vector3(0, h - 0.1, 0)
			put.call(hang + swing * Vector3(0, -0.75, 0), Vector3(hx * 1.5, 0.34, 0.34), Palette.TRUNK.lightened(0.08), swing)
			put.call(hang + swing * Vector3(0, -0.6, 0.17), Vector3(hx * 1.1, 0.05, 0.02), Palette.SOOT, swing)
			for x in [-hx * 0.55, hx * 0.55]:
				put.call(hang + swing * Vector3(x, -0.28, 0), Vector3(0.03, 0.56, 0.03), Palette.LEATHER_DARK, swing)
			put.call(Vector3(hx * 0.3, 0.95, -0.28), Vector3(0.06, 0.7, 0.06), BOARD, Basis(Vector3.BACK, 0.3))
			put.call(Vector3(0, 0.12, -1.6), Vector3(0.02, 0.02, 2.6), Palette.LEATHER_DARK)
			put.call(Vector3(0, 0.12, -2.9), Vector3(0.07, 0.4, 0.07), BEAM)
		"gate":
			# A palisade gate: two stakes either side, like the run's, a taller post at each
			# side of the opening, and a gate of five stakes cut level, held by two rails and a
			# brace, hung on the -x post. Open, it swings a quarter turn in round that post, as
			# a door does.
			var top := float(p.get("legs", 0.0)) + BuildPieces.PALISADE_H
			var half := BuildPieces.PALISADE_HALF.x
			var gw := BuildPieces.GATE_W * 0.5
			var sw := (half - gw) / 2.0
			for i in 4:
				var x := (-half + sw * (i + 0.5)) if i < 2 else (gw + sw * (i - 2 + 0.5))
				var g := origin + turn * Vector3(x, 0, 0)
				var foot := Terrain.height(g.x, g.z) - origin.y - 0.3
				var t: float = top + [0.08, -0.05, 0.12, -0.02][i]
				put.call(Vector3(x, (t + foot) * 0.5, 0), Vector3(sw - 0.03, t - foot, sw - 0.05), BEAM.darkened(0.05 * ((i * 2) % 3)))
				put.call(Vector3(x, t, 0), Vector3(0.18, 0.18, sw - 0.07), BOARD, Basis(Vector3.BACK, PI * 0.25))
			var sill := -INF # the gate hangs clear of the highest ground it swings over
			for x in [-gw, 0.0, gw]:
				var g := origin + turn * Vector3(x, 0, 0)
				sill = maxf(sill, Terrain.height(g.x, g.z) - origin.y)
			for x in [-gw, gw]:
				var g := origin + turn * Vector3(x, 0, 0)
				var foot := Terrain.height(g.x, g.z) - origin.y - 0.3
				put.call(Vector3(x, (top + 0.3 + foot) * 0.5, 0), Vector3(0.24, top + 0.3 - foot, 0.24), BEAM.darkened(0.1))
			var hinge := Vector3(-gw, 0, 0)
			var swing := Basis(Vector3.UP, -PI * 0.5) if bool(p.get("open", false)) else Basis.IDENTITY
			var hang := func(local: Vector3, size: Vector3, color: Color, tilt: Basis = Basis.IDENTITY) -> void:
				put.call(hinge + swing * (local - hinge), size, color, swing * tilt)
			var lo := sill + 0.08
			var hi := top - 0.15
			var lw := (gw * 2.0 - 0.24) / 5.0
			for i in 5:
				hang.call(Vector3(-gw + 0.12 + lw * (i + 0.5), (lo + hi) * 0.5, 0), Vector3(lw - 0.02, hi - lo, 0.14), BEAM.darkened(0.04 * ((i * 2) % 3)))
			for y in [lo + 0.35, hi - 0.35]:
				hang.call(Vector3(0, y, 0.1), Vector3(gw * 2.0 - 0.3, 0.12, 0.07), BOARD.darkened(0.08))
			var rise := (hi - lo) - 0.7
			var run := gw * 2.0 - 0.4
			hang.call(Vector3(0, (lo + hi) * 0.5, 0.1), Vector3(sqrt(run * run + rise * rise), 0.11, 0.06), BOARD.darkened(0.12), Basis(Vector3.BACK, atan2(rise, run)))
		"roof":
			# Boards running along x, the whole lid tilted to fall towards +z.
			var a := atan2(BuildPieces.ROOF_RISE, c)
			var tilt := Basis(Vector3.RIGHT, a)
			var length := sqrt(c * c + BuildPieces.ROOF_RISE * BuildPieces.ROOF_RISE)
			var w := length / ROOF_BOARDS
			for i in ROOF_BOARDS:
				var z := -length * 0.5 + w * (i + 0.5)
				var shade := ROOF.darkened(0.05 * ((i * 2) % 3))
				put.call(tilt * Vector3(0.02 * (i % 2), -0.06, z), Vector3(c + 0.2, 0.1, w - 0.02), shade, tilt)
			for x in [-1.0, 1.0]: # a rafter under each end
				put.call(tilt * Vector3(x * (c * 0.5 - 0.15), -0.18, 0), Vector3(0.16, 0.16, length), BEAM, tilt)
	if int(p.get("tier", 0)) >= 1:
		_in_stone(out)
	return out


## Built up in stone (milestone 2): every board becomes a course of dressed grey stone, a
## shade apart from its neighbours so the courses read; the timber posts and beams stay.
static func _in_stone(out: Array) -> void:
	for i in out.size():
		var c: Color = out[i].color
		if c.is_equal_approx(BEAM) or c.is_equal_approx(Palette.LEATHER_DARK):
			continue
		out[i].color = Palette.ROCK.lightened(0.06).darkened(0.07 * ((i * 2) % 3))


## A deck of boards across the cell, its top at local y 0, `thick` thick.
static func _deck(put: Callable, c: float, thick: float) -> void:
	var w := c / DECK_BOARDS
	for i in DECK_BOARDS:
		var z := -c * 0.5 + w * (i + 0.5)
		var shade := BOARD.darkened(0.06 * ((i * 2) % 3)) # no two neighbours alike
		put.call(Vector3(0.025 * (i - 2), -thick * 0.5, z), Vector3(c, thick, w - 0.025), shade)


## Horizontal boards filling local x from `x0` to `x1`, y from `y0` to `y1`.
static func _boards(put: Callable, x0: float, x1: float, y0: float, y1: float) -> void:
	var n := maxi(1, roundi((y1 - y0) / (BuildPieces.WALL_H / WALL_BOARDS)))
	var h := (y1 - y0) / n
	for i in n:
		var shade := BOARD.darkened(0.05 * ((i * 2 + int(x0 * 3.0)) % 3))
		put.call(Vector3((x0 + x1) * 0.5, y0 + h * (i + 0.5), 0), Vector3(x1 - x0, h - 0.02, BuildPieces.WALL_T), shade)


## The edge of claimed land, shown in build mode (milestone 2): a ring of thin marker pegs
## CLAIM_PEG_GAP apart round a boundary stone at `at` (the flat point), `radius` out (its grown
## claim, BuildPieces.claim_radius_in), each standing on the
## ground under it; none in water. [Transform3D] for a MultiMesh of unit boxes.
const CLAIM_PEG_GAP := 3.0
const CLAIM_PEG := Vector3(0.07, 0.55, 0.07)


static func claim_pegs(at: Vector2, radius: float = BuildPieces.CLAIM_RADIUS) -> Array:
	var out: Array = []
	var n := ceili(TAU * radius / CLAIM_PEG_GAP)
	for i in n:
		var a := TAU * float(i) / float(n)
		var q := at + Vector2(cos(a), sin(a)) * radius
		var h := Terrain.height(q.x, q.y)
		if h < Terrain.water_level():
			continue
		out.append(Transform3D(Basis.from_scale(CLAIM_PEG), Vector3(q.x, h + CLAIM_PEG.y * 0.5 - 0.08, q.y)))
	return out


## The hearth ward, seen in build mode: while a lit brazier of yours wards your claim (nothing
## rises inside it, BuildPieces.ward_centres), a faint warm band of light lies on the ground just
## inside the pegs, so you see the line the Zombai can't rise inside. Short flat strips about
## WARD_STEP long laid end to end round `at`, `radius` out, each tilted to the ground under its
## two ends and none over water. [Transform3D] for a MultiMesh of unit boxes.
const WARD_STEP := 1.2
const WARD_BAND := Vector2(0.32, 0.02) ## the band's width across the edge and its thickness
const WARD_IN := 0.35 ## metres inside the pegs, so it reads as the claim's own light
const WARD_LIFT := 0.04 ## over the ground, clear of the terrain's facets


static func ward_band(at: Vector2, radius: float) -> Array:
	var out: Array = []
	var r := maxf(radius - WARD_IN, 1.0)
	var n := maxi(ceili(TAU * r / WARD_STEP), 8)
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var p0 := at + Vector2(cos(a0), sin(a0)) * r
		var p1 := at + Vector2(cos(a1), sin(a1)) * r
		var h0 := Terrain.height(p0.x, p0.y)
		var h1 := Terrain.height(p1.x, p1.y)
		if minf(h0, h1) < Terrain.water_level():
			continue
		var a := Vector3(p0.x, h0, p0.y)
		var b := Vector3(p1.x, h1, p1.y)
		var along := b - a
		var x := along.normalized()
		var z := x.cross(Vector3.UP).normalized() # across the edge, level
		var y := z.cross(x).normalized()
		var basis := Basis(x * along.length() * 1.04, y * WARD_BAND.y, z * WARD_BAND.x)
		out.append(Transform3D(basis, (a + b) * 0.5 + Vector3(0.0, WARD_LIFT, 0.0)))
	return out


static func mesh() -> Mesh:
	return Emberlight.bake(BoxMesh.new(), 0.25)
