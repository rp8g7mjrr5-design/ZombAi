class_name RealSculpt
extends RefCounted
## The sculpting engine behind the realistic characters (RealBody; owner direction, 2026-11-30,
## art bible section 3): a shape is a list of signed distance operations (smooth unions, cuts
## and clips of spheres, ellipsoids, round cones and rounded boxes), meshed with narrow-band
## surface nets. Pure maths, no renderer, so it runs on a worker thread, in tests and headless.
##
## Speed is the whole game in GDScript, so two tricks:
## - every primitive carries a bounding box; an operation that cannot change the distance at a
##   point (its box is farther away than the blend) is skipped, so a point near the hand never
##   pays for the face;
## - meshing samples a coarse grid first and only fills in the fine grid in coarse cells the
##   surface can pass through.
##
## Conventions: avatar space (+Z forward, +X the figure's left, feet at y = 0), metres.

enum { SPHERE, ELL, RC, BOX, SHELL, PLANE, GROUP }
enum { UNION, CUT, CLIP, MIN }

const BIG := 1e9


## One operation: Dictionary {op, kind, k, lo, hi, ...params}. Built by the helpers below.
static func _op(op: int, kind: int, k: float, lo: Vector3, hi: Vector3, args: Dictionary) -> Dictionary:
	args.op = op
	args.kind = kind
	args.k = k
	args.lo = lo
	args.hi = hi
	return args


static func sphere(c: Vector3, r: float, op := UNION, k := 0.0) -> Dictionary:
	return _op(op, SPHERE, k, c - Vector3.ONE * r, c + Vector3.ONE * r, {"c": c, "r": r})


## Ellipsoid with half-axes `r`, turned by `b` (its columns are the axes in avatar space).
static func ell(c: Vector3, r: Vector3, op := UNION, k := 0.0, b := Basis()) -> Dictionary:
	var m := maxf(r.x, maxf(r.y, r.z))
	var e := r if b == Basis() else Vector3.ONE * m
	return _op(op, ELL, k, c - e, c + e, {"c": c, "r": r, "b": b, "rot": b != Basis()})


## Round cone from `a` (radius r1) to `b` (radius r2).
static func rc(a: Vector3, b: Vector3, r1: float, r2: float, op := UNION, k := 0.0) -> Dictionary:
	var m := maxf(r1, r2)
	return _op(op, RC, k, a.min(b) - Vector3.ONE * m, a.max(b) + Vector3.ONE * m,
		{"a": a, "b": b, "r1": r1, "r2": r2})


## Rounded box: centre, half sizes, corner radius, turned by `b`.
static func box(c: Vector3, h: Vector3, rad := 0.0, op := UNION, k := 0.0, b := Basis()) -> Dictionary:
	var e := h if b == Basis() else Vector3.ONE * h.length()
	return _op(op, BOX, k, c - e, c + e, {"c": c, "h": h, "rad": rad, "b": b, "rot": b != Basis()})


## A thin spherical shell (eyelids): centre, radius, half thickness.
static func shell(c: Vector3, r: float, t: float, op := UNION, k := 0.0) -> Dictionary:
	var e := Vector3.ONE * (r + t)
	return _op(op, SHELL, k, c - e, c + e, {"c": c, "r": r, "t": t})


## The half space where dot(n, p) > d is solid... used as CLIP: keeps dot(n, p) <= d.
static func plane(n: Vector3, d: float, op := CLIP, k := 0.0) -> Dictionary:
	return _op(op, PLANE, k, -Vector3.ONE * BIG, Vector3.ONE * BIG, {"n": n.normalized(), "d": d})


## A nested list of operations, evaluated on its own and then combined (grown by `offset`).
static func group(ops: Array, op := UNION, k := 0.0, offset := 0.0) -> Dictionary:
	var lo := Vector3.ONE * BIG
	var hi := -Vector3.ONE * BIG
	for o in ops:
		if o.op == UNION or o.op == MIN:
			lo = lo.min(o.lo - Vector3.ONE * o.k)
			hi = hi.max(o.hi + Vector3.ONE * o.k)
	return _op(op, GROUP, k, lo - Vector3.ONE * offset, hi + Vector3.ONE * offset, {"ops": ops, "off": offset})


# ------------------------------------------------------------------ evaluation

static func _box_dist(p: Vector3, lo: Vector3, hi: Vector3) -> float:
	return (lo - p).max(p - hi).max(Vector3.ZERO).length()


static func smin(a: float, b: float, k: float) -> float:
	if k <= 0.0:
		return minf(a, b)
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return b + (a - b) * h - k * h * (1.0 - h)


static func smax(a: float, b: float, k: float) -> float:
	return -smin(-a, -b, k)


static func prim(o: Dictionary, p: Vector3) -> float:
	match int(o.kind):
		SPHERE:
			return (p - o.c).length() - o.r
		ELL:
			var q: Vector3 = p - o.c
			if o.rot:
				q = (o.b as Basis).transposed() * q
			var r: Vector3 = o.r
			var k0 := (q / r).length()
			var k1 := (q / (r * r)).length()
			return k0 * (k0 - 1.0) / maxf(k1, 1e-9)
		RC:
			return _rc(p, o.a, o.b, o.r1, o.r2)
		BOX:
			var q2: Vector3 = p - o.c
			if o.rot:
				q2 = (o.b as Basis).transposed() * q2
			var rad: float = o.rad
			var qq := q2.abs() - ((o.h as Vector3) - Vector3.ONE * rad)
			return qq.max(Vector3.ZERO).length() + minf(maxf(qq.x, maxf(qq.y, qq.z)), 0.0) - rad
		SHELL:
			return absf((p - o.c).length() - o.r) - o.t
		PLANE:
			return (o.n as Vector3).dot(p) - o.d
		GROUP:
			return eval(o.ops, p) - o.off
	return BIG


static func _rc(p: Vector3, a: Vector3, b: Vector3, r1: float, r2: float) -> float:
	var ba := b - a
	var l2 := ba.dot(ba)
	var rr := r1 - r2
	var a2 := l2 - rr * rr
	var il2 := 1.0 / l2
	var pa := p - a
	var y := pa.dot(ba)
	var z := y - l2
	var xv := pa * l2 - ba * y
	var x2 := xv.dot(xv)
	var y2 := y * y * l2
	var z2 := z * z * l2
	var k := signf(rr) * rr * rr * x2
	if signf(z) * a2 * z2 > k:
		return sqrt(x2 + z2) * il2 - r2
	if signf(y) * a2 * y2 < k:
		return sqrt(x2 + y2) * il2 - r1
	return (sqrt(maxf(x2 * a2 * il2, 0.0)) + y * rr) * il2 - r1


## The signed distance of `ops` at `p` (negative inside).
static func eval(ops: Array, p: Vector3) -> float:
	var d := BIG
	for o in ops:
		var op: int = o.op
		var k: float = o.k
		if op == UNION or op == MIN:
			if _box_dist(p, o.lo, o.hi) >= d + k:
				continue
			var ds := prim(o, p)
			d = minf(d, ds) if op == MIN else smin(d, ds, k)
		elif op == CUT:
			if _box_dist(p, o.lo, o.hi) >= k - d:
				continue
			d = smax(d, -prim(o, p), k)
		else: # CLIP
			d = smax(d, prim(o, p), k)
	return d


# ------------------------------------------------------------------ meshing

## Meshes the surface of `fn` (a Callable p -> distance) inside [lo, hi] at `cell` metres.
## Returns {verts: PackedVector3Array, normals: PackedVector3Array, tris: PackedInt32Array}.
static func mesh(fn: Callable, lo: Vector3, hi: Vector3, cell: float) -> Dictionary:
	const C := 4 # fine cells per coarse cell
	# one cell of margin all round: the outermost cells are never meshed, so a surface that
	# reached the box's edge (a hem, a sole, a cuff) was left open there
	lo -= Vector3.ONE * cell
	hi += Vector3.ONE * cell
	var n := Vector3i(((hi - lo) / cell).ceil()) + Vector3i.ONE
	n = Vector3i(int(ceil(n.x / float(C))) * C + 1, int(ceil(n.y / float(C))) * C + 1, int(ceil(n.z / float(C))) * C + 1)
	var nc := (n - Vector3i.ONE) / C
	var nx := n.x
	var nxy := n.x * n.y
	var vals := PackedFloat32Array()
	vals.resize(n.x * n.y * n.z)
	vals.fill(BIG)
	var band := cell * C * 1.9
	# coarse pass: the corners of every coarse cell
	var near := {} # coarse cell -> true where the surface may pass
	var cvals := PackedFloat32Array()
	cvals.resize((nc.x + 1) * (nc.y + 1) * (nc.z + 1))
	for z in nc.z + 1:
		for y in nc.y + 1:
			for x in nc.x + 1:
				var f: float = fn.call(lo + Vector3(x, y, z) * cell * C)
				cvals[x + (nc.x + 1) * (y + (nc.y + 1) * z)] = f
				vals[x * C + nx * (y * C) + nxy * (z * C)] = f
	for z in nc.z:
		for y in nc.y:
			for x in nc.x:
				var m := BIG
				for c in 8:
					var i := (x + (c & 1)) + (nc.x + 1) * ((y + ((c >> 1) & 1)) + (nc.y + 1) * (z + ((c >> 2) & 1)))
					m = minf(m, absf(cvals[i]))
				if m < band:
					near[Vector3i(x, y, z)] = true
	# fine pass inside the band
	for cc in near:
		var b: Vector3i = cc * C
		for z in C + 1:
			for y in C + 1:
				for x in C + 1:
					var gi := (b.x + x) + nx * (b.y + y) + nxy * (b.z + z)
					if vals[gi] >= BIG:
						vals[gi] = fn.call(lo + Vector3(b.x + x, b.y + y, b.z + z) * cell)
	# the box's skin is outside, so every surface closes
	# surface nets: one vertex per sign-changing fine cell
	var idx := {}
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
		Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	var v := PackedFloat32Array()
	v.resize(8)
	for cc in near:
		var b: Vector3i = cc * C
		for z in C:
			for y in C:
				for x in C:
					var g := Vector3i(b.x + x, b.y + y, b.z + z)
					if g.x >= n.x - 1 or g.y >= n.y - 1 or g.z >= n.z - 1 or g.x == 0 or g.y == 0 or g.z == 0:
						continue
					var neg := 0
					var ok := true
					for c in 8:
						var f := vals[(g.x + corner[c].x) + nx * (g.y + corner[c].y) + nxy * (g.z + corner[c].z)]
						if f >= BIG:
							ok = false
							break
						v[c] = f
						if f < 0.0:
							neg += 1
					if not ok or neg == 0 or neg == 8:
						continue
					var acc := Vector3.ZERO
					var cnt := 0
					for e in edges:
						var fa := v[e[0]]
						var fb := v[e[1]]
						if (fa < 0.0) != (fb < 0.0):
							acc += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), fa / (fa - fb))
							cnt += 1
					var t := acc / cnt
					# the gradient of the trilinear field at the vertex
					var gx := lerpf(lerpf(v[1] - v[0], v[3] - v[2], t.y), lerpf(v[5] - v[4], v[7] - v[6], t.y), t.z)
					var gy := lerpf(lerpf(v[2] - v[0], v[3] - v[1], t.x), lerpf(v[6] - v[4], v[7] - v[5], t.x), t.z)
					var gz := lerpf(lerpf(v[4] - v[0], v[5] - v[1], t.x), lerpf(v[6] - v[2], v[7] - v[3], t.x), t.y)
					idx[g] = verts.size()
					verts.append(lo + (Vector3(g) + t) * cell)
					normals.append(Vector3(gx, gy, gz).normalized())
	var tris := PackedInt32Array()
	for key in idx:
		var g: Vector3i = key
		var f0 := vals[g.x + nx * g.y + nxy * g.z]
		for axis in 3:
			var q := g + (Vector3i(1, 0, 0) if axis == 0 else (Vector3i(0, 1, 0) if axis == 1 else Vector3i(0, 0, 1)))
			if q.x >= n.x or q.y >= n.y or q.z >= n.z:
				continue
			var f1 := vals[q.x + nx * q.y + nxy * q.z]
			if f1 >= BIG or (f0 < 0.0) == (f1 < 0.0):
				continue
			var u := Vector3i(0, 1, 0) if axis == 0 else (Vector3i(0, 0, 1) if axis == 1 else Vector3i(1, 0, 0))
			var w := Vector3i(0, 0, 1) if axis == 0 else (Vector3i(1, 0, 0) if axis == 1 else Vector3i(0, 1, 0))
			var c1 := g - u
			var c2 := g - u - w
			var c3 := g - w
			if not (idx.has(c1) and idx.has(c2) and idx.has(c3)):
				continue
			var i0: int = idx[g]
			var i1: int = idx[c1]
			var i2: int = idx[c2]
			var i3: int = idx[c3]
			# Godot's front faces wind clockwise seen from outside
			if f0 < 0.0:
				tris.append_array([i0, i2, i1, i0, i3, i2])
			else:
				tris.append_array([i0, i1, i2, i0, i2, i3])
	return {"verts": verts, "normals": normals, "tris": tris}


# ------------------------------------------------------------------ tubes

## A smooth tube through the joints `pts` (radius `rad` at each), for shapes too thin for the
## meshing grid (fingers: a 1.8 cm finger on a 1.2 cm grid broke into stubs and webbing).
## The path is a Catmull-Rom curve with `sub` rings to a segment; each ring is an ellipse
## `around` vertices round, `flat` times as tall (along `up`, carried down the path without
## twisting) as it is wide (`buried`: the first segment is hidden, so it gets no rings between
## its ends). Open at the start (bury it in what it grows from), closed at the
## end in a rounded cap. Returns {verts, normals, tris} like mesh(), and `nail`: per vertex, how
## much it lies on the back of the last segment's tip (0 to 1), for a fingernail's paint.
static func tube(pts: PackedVector3Array, rad: PackedFloat32Array, up: Vector3, flat := 0.85,
		around := 10, sub := 3, buried := false) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tris := PackedInt32Array()
	var nail := PackedFloat32Array()
	var m := pts.size()
	# the rings' centres, radii and how far along the last segment each is
	var cs := PackedVector3Array()
	var rs := PackedFloat32Array()
	var ts := PackedFloat32Array()
	for s in m - 1:
		var p0: Vector3 = pts[maxi(s - 1, 0)]
		var p1: Vector3 = pts[s]
		var p2: Vector3 = pts[s + 1]
		var p3: Vector3 = pts[mini(s + 2, m - 1)]
		if s == 0:
			p0 = p1 - (p2 - p1)
		if s == m - 2:
			p3 = p2 + (p2 - p1)
		var k := 1 if s == 0 and buried else sub # a buried first segment needs no rings between
		for j in (k + 1 if s == m - 2 else k):
			var t := float(j) / k
			cs.append(_catmull(p0, p1, p2, p3, t))
			rs.append(lerpf(rad[s], rad[s + 1], t))
			ts.append(t if s == m - 2 else 0.0)
	var n := cs.size()
	var u := up
	var ring_t := PackedVector3Array()
	var ring_u := PackedVector3Array()
	for i in n:
		var tg: Vector3 = (cs[mini(i + 1, n - 1)] - cs[maxi(i - 1, 0)]).normalized()
		u = (u - tg * u.dot(tg)).normalized()
		ring_t.append(tg)
		ring_u.append(u)
	for i in n:
		_tube_ring(verts, normals, nail, cs[i], ring_t[i], ring_u[i], rs[i], 1.0, 0.0, ts[i], flat, around)
	# the cap: two rings closing in, then the tip
	var end: Vector3 = cs[n - 1]
	var te: Vector3 = ring_t[n - 1]
	var re: float = rs[n - 1]
	for phi in [0.55, 1.05]:
		_tube_ring(verts, normals, nail, end + te * re * sin(phi) * 0.95, te, ring_u[n - 1], re, cos(phi), sin(phi), 1.0, flat, around)
	var rings := n + 2
	for i in rings - 1:
		for a in around:
			var a2 := (a + 1) % around
			var i0 := i * around + a
			var i1 := i * around + a2
			var i2 := (i + 1) * around + a2
			var i3 := (i + 1) * around + a
			tris.append_array(_wind(verts, normals, i0, i1, i2))
			tris.append_array(_wind(verts, normals, i0, i2, i3))
	var tip := verts.size()
	verts.append(end + te * re * 0.95)
	normals.append(te)
	nail.append(0.0)
	for a in around:
		var base := (rings - 1) * around
		tris.append_array(_wind(verts, normals, base + a, base + (a + 1) % around, tip))
	return {"verts": verts, "normals": normals, "tris": tris, "nail": nail}


## Appends one ring of tube() to its arrays (Packed arrays passed to a function are shared).
static func _tube_ring(verts: PackedVector3Array, normals: PackedVector3Array, nail: PackedFloat32Array,
		c: Vector3, tg: Vector3, uu: Vector3, r: float, sc: float, nt: float, tip: float, flat: float, around: int) -> void:
	var sd := uu.cross(tg)
	var w := r * sc
	var h := r * sc * flat
	for a in around:
		var ang := TAU * a / around
		verts.append(c + sd * (w * cos(ang)) + uu * (h * sin(ang)))
		var nn := (sd * (cos(ang) * flat) + uu * sin(ang)).normalized() # an ellipse's normal
		normals.append((nn * (1.0 - nt) + tg * nt).normalized())
		# the nail: the back of the finger over the tip's last part, fading at its sides
		nail.append(clampf((tip - 0.45) / 0.25, 0.0, 1.0) * clampf((sin(ang) - 0.35) / 0.35, 0.0, 1.0))


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	return 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t2 * t)


## One triangle, wound the way mesh() winds them (clockwise seen from outside).
static func _wind(v: PackedVector3Array, nn: PackedVector3Array, a: int, b: int, c: int) -> PackedInt32Array:
	var f := (v[b] - v[a]).cross(v[c] - v[a])
	if f.dot(nn[a] + nn[b] + nn[c]) > 0.0:
		return PackedInt32Array([a, c, b])
	return PackedInt32Array([a, b, c])


## `b`'s triangles and vertices added after `a`'s (both as mesh() returns them).
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var base: int = a.verts.size()
	var verts: PackedVector3Array = a.verts.duplicate()
	var normals: PackedVector3Array = a.normals.duplicate()
	var tris: PackedInt32Array = a.tris.duplicate()
	verts.append_array(b.verts)
	normals.append_array(b.normals)
	for t in b.tris:
		tris.append(t + base)
	var out := {"verts": verts, "normals": normals, "tris": tris}
	if a.has("nail") or b.has("nail"):
		var nail := PackedFloat32Array()
		nail.resize(verts.size())
		for i in a.verts.size():
			nail[i] = a.nail[i] if a.has("nail") else 0.0
		for i in b.verts.size():
			nail[base + i] = b.nail[i] if b.has("nail") else 0.0
		out.nail = nail
	return out
