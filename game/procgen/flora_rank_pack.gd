class_name FloraRankPack
## The wildflowers' ranked layout (`FloraParts.world_ranked`) as flat arrays, for the island's
## file (Basics 3, a quicker return landing). As {layer: Array of [Transform3D, Color, rank]}
## it was tens of thousands of little Arrays, decoded one Variant at a time on every return
## landing (about 30 ms on a 4-core box), only for Flora to count them: the flora's chunk plan
## comes from the file too. Packed, it is three arrays a layer that decode in a blink.
##
## A ranked layout is either shape: the plain one `FloraParts.ranked_layout()` gives, or the
## packed one `pack()` gives (it has "pack" and no layer keys, so code that reads `ranked[l]`
## straight finds nothing instead of the wrong thing). Read either through the functions here.
## `unpack(pack(r)) == r`, held by a test.
##
## Packed: {"pack": 1, "layers": {layer: {"xf": PackedFloat32Array (12 floats an instance:
## basis x, y, z, origin), "colors": PackedColorArray, "ranks": PackedFloat64Array}}}.
##
## `FloraParts` is one of WorldCache's ROOTS (a change to it rolls every player's island again),
## so it is left alone: `FloraParts.set_world_ranked` takes the packed shape as it is, and
## Flora, the only reader, goes through here.

const VERSION := 1


static func is_packed(r: Dictionary) -> bool:
	return r.has("pack")


## `r` packed (a packed one comes back as it is).
static func pack(r: Dictionary) -> Dictionary:
	if is_packed(r):
		return r
	var layers := {}
	for l in r:
		var all: Array = r[l]
		var xf := PackedFloat32Array()
		xf.resize(all.size() * 12)
		var colors := PackedColorArray()
		colors.resize(all.size())
		var ranks := PackedFloat64Array()
		ranks.resize(all.size())
		var o := 0
		for i in all.size():
			var t: Transform3D = all[i][0]
			var b := t.basis
			for v in [b.x, b.y, b.z, t.origin]:
				xf[o] = v.x
				xf[o + 1] = v.y
				xf[o + 2] = v.z
				o += 3
			colors[i] = all[i][1]
			ranks[i] = all[i][2]
		layers[l] = {"xf": xf, "colors": colors, "ranks": ranks}
	return {"pack": VERSION, "layers": layers}


## The plain ranked layout back: {layer: Array of [Transform3D, Color, rank]}.
static func unpack(r: Dictionary) -> Dictionary:
	if not is_packed(r):
		return r
	var out := {}
	for l in r.layers:
		out[l] = instances(r, l)
	return out


## Whether `v` is a whole packed ranked layout: every layer's three arrays there, the right type
## and the same length. Cheap: no loop over instances.
static func packed_ok(v: Variant) -> bool:
	if not v is Dictionary or not is_packed(v):
		return false
	var r: Dictionary = v
	if int(r.get("pack", 0)) != VERSION or not r.get("layers") is Dictionary:
		return false
	for l in r.layers:
		if not l is String or not r.layers[l] is Dictionary:
			return false
		var one: Dictionary = r.layers[l]
		if not one.get("xf") is PackedFloat32Array or not one.get("colors") is PackedColorArray or not one.get("ranks") is PackedFloat64Array:
			return false
		var n := (one.ranks as PackedFloat64Array).size()
		if (one.xf as PackedFloat32Array).size() != n * 12 or (one.colors as PackedColorArray).size() != n:
			return false
	return true


## Whether layer `l` is one of the ranked (thinned) ones in `r`.
static func has(r: Dictionary, l: String) -> bool:
	return (r.layers as Dictionary).has(l) if is_packed(r) else r.has(l)


## How many instances layer `l` holds in `r` (0 if it isn't there).
static func count(r: Dictionary, l: String) -> int:
	if not has(r, l):
		return 0
	if is_packed(r):
		return (r.layers[l].ranks as PackedFloat64Array).size()
	return (r[l] as Array).size()


## Layer `l`'s instances as [Transform3D, Color, rank], lowest rank first.
static func instances(r: Dictionary, l: String) -> Array:
	if not is_packed(r):
		return r.get(l, [])
	if not has(r, l):
		return []
	var one: Dictionary = r.layers[l]
	var f: PackedFloat32Array = one.xf
	var colors: PackedColorArray = one.colors
	var ranks: PackedFloat64Array = one.ranks
	var out: Array = []
	out.resize(ranks.size())
	for i in ranks.size():
		var o := i * 12
		out[i] = [Transform3D(
			Vector3(f[o], f[o + 1], f[o + 2]), Vector3(f[o + 3], f[o + 4], f[o + 5]),
			Vector3(f[o + 6], f[o + 7], f[o + 8]), Vector3(f[o + 9], f[o + 10], f[o + 11])), colors[i], ranks[i]]
	return out
