class_name NodeLayoutPack
## The resource nodes' layout (`NodeParts.layout`) as flat arrays, for the island's file
## (Basics 3, a quicker return landing). As `{layers, slots}` it was the slowest piece of the
## file to read back: about 4,000 slot Dictionaries of [layer, index] pairs and about 79,000
## [Transform3D, Color] pairs, decoded one Variant at a time. Packed, it is a handful of packed
## arrays that decode in a blink, and a slot is made a Dictionary only when something asks for
## it (a node is hit, lit or felled), then kept.
##
## A layout is either shape: the plain one `NodeParts.layout()` gives, or the packed one
## `pack()` gives (it has "pack" and no "layers" or "slots", so code that reads `lay.slots`
## straight fails loudly instead of reading the wrong thing). Read either through the functions
## here. `unpack(pack(lay)) == lay`, part for part, held by a test.
##
## Packed: {"pack": 1, "names": PackedStringArray (the layers, in the plain layout's order),
## "xf": {layer: PackedFloat32Array, 12 floats a part: basis x, y, z, origin}, "colors": {layer:
## PackedColorArray}, "ids": PackedInt64Array (slot order), "kinds": PackedStringArray (kind
## names), "kind": PackedInt32Array (index into kinds), "pos": PackedVector3Array, "scale":
## PackedFloat64Array, "tier": PackedInt32Array, "part_layer": PackedByteArray (each part's
## layer number into names) and "part_index": PackedInt32Array (its index in that layer), every
## slot's live then depleted parts, "starts": PackedInt32Array (2n + 1: slot r's live parts are
## starts[2r] to starts[2r+1], its depleted ones to starts[2r+2])}.
## Kept beside it once asked: "_made" (slot Dictionaries by id); `pack()` of a packed layout
## leaves it out, so it never reaches the file.

const VERSION := 1


static func is_packed(lay: Dictionary) -> bool:
	return lay.has("pack")


## `lay` packed (a packed layout comes back as it is, without what was made from it).
static func pack(lay: Dictionary) -> Dictionary:
	if is_packed(lay):
		var copy := lay.duplicate()
		copy.erase("_made")
		return copy
	var names := PackedStringArray()
	var number := {}
	var xf := {}
	var colors := {}
	for l in lay.layers:
		number[l] = names.size()
		names.append(l)
		var all: Array = lay.layers[l]
		var f := PackedFloat32Array()
		f.resize(all.size() * 12)
		var c := PackedColorArray()
		c.resize(all.size())
		var o := 0
		for i in all.size():
			var t: Transform3D = all[i][0]
			var b := t.basis
			for v in [b.x, b.y, b.z, t.origin]:
				f[o] = v.x
				f[o + 1] = v.y
				f[o + 2] = v.z
				o += 3
			c[i] = all[i][1]
		xf[l] = f
		colors[l] = c
	var n: int = lay.slots.size()
	var ids := PackedInt64Array()
	ids.resize(n)
	var kinds := PackedStringArray()
	var kind_no := {}
	var kind := PackedInt32Array()
	kind.resize(n)
	var pos := PackedVector3Array()
	pos.resize(n)
	var scale := PackedFloat64Array()
	scale.resize(n)
	var tier := PackedInt32Array()
	tier.resize(n)
	var part_layer := PackedByteArray()
	var part_index := PackedInt32Array()
	var starts := PackedInt32Array()
	starts.resize(2 * n + 1)
	var r := 0
	for id in lay.slots:
		var slot: Dictionary = lay.slots[id]
		ids[r] = id
		var k := String(slot.kind)
		if not kind_no.has(k):
			kind_no[k] = kinds.size()
			kinds.append(k)
		kind[r] = kind_no[k]
		pos[r] = slot.pos
		scale[r] = slot.scale
		tier[r] = slot.tier
		for look in 2:
			starts[2 * r + look] = part_index.size()
			for e in slot["depleted" if look == 1 else "live"]:
				part_layer.append(number[e[0]])
				part_index.append(e[1])
		r += 1
	starts[2 * n] = part_index.size()
	return {"pack": VERSION, "names": names, "xf": xf, "colors": colors, "ids": ids, "kinds": kinds,
		"kind": kind, "pos": pos, "scale": scale, "tier": tier,
		"part_layer": part_layer, "part_index": part_index, "starts": starts}


## The plain `{layers, slots}` layout (a plain one comes back as it is).
static func unpack(lay: Dictionary) -> Dictionary:
	if not is_packed(lay):
		return lay
	var layers := {}
	for l in lay.names:
		var a: Array = []
		a.resize(part_count(lay, l))
		for i in a.size():
			a[i] = [xform(lay, l, i), (lay.colors[l] as PackedColorArray)[i]]
		layers[l] = a
	var slots := {}
	var ids: PackedInt64Array = lay.ids
	for r in ids.size():
		slots[ids[r]] = _make(lay, r)
	return {"layers": layers, "slots": slots}


## Whether `lay` is a whole packed layout, every array the right length and every layer
## named as often as it has parts (a cheap check, not a re-roll). A broken one is never taken
## (WorldCache). Each part's index is checked against its own layer when its slot is made
## (`_make`), not here: sorting a copy of about 79,000 indices for their smallest and biggest
## was 4 of this check's 5 ms on every return landing (client note 2026-12-17), and the check
## at `_make` is exact (its own layer, not the biggest) for the few parts a slot has.
static func packed_ok(lay: Variant) -> bool:
	if not lay is Dictionary or int((lay as Dictionary).get("pack", -1)) != VERSION:
		return false
	var d: Dictionary = lay
	var want := {"names": TYPE_PACKED_STRING_ARRAY, "xf": TYPE_DICTIONARY, "colors": TYPE_DICTIONARY,
		"ids": TYPE_PACKED_INT64_ARRAY, "kinds": TYPE_PACKED_STRING_ARRAY, "kind": TYPE_PACKED_INT32_ARRAY,
		"pos": TYPE_PACKED_VECTOR3_ARRAY, "scale": TYPE_PACKED_FLOAT64_ARRAY, "tier": TYPE_PACKED_INT32_ARRAY,
		"part_layer": TYPE_PACKED_BYTE_ARRAY, "part_index": TYPE_PACKED_INT32_ARRAY, "starts": TYPE_PACKED_INT32_ARRAY}
	for k in want:
		if typeof(d.get(k)) != want[k]:
			return false
	var names: PackedStringArray = d.names
	if names.size() > 255:
		return false
	var counts := PackedInt32Array()
	for l in names:
		var f: Variant = d.xf.get(l)
		var c: Variant = d.colors.get(l)
		if not f is PackedFloat32Array or not c is PackedColorArray:
			return false
		if (f as PackedFloat32Array).size() != (c as PackedColorArray).size() * 12:
			return false
		counts.append((c as PackedColorArray).size())
	if d.xf.size() != names.size() or d.colors.size() != names.size():
		return false
	var n: int = d.ids.size()
	for k in ["kind", "pos", "scale", "tier"]:
		if d[k].size() != n:
			return false
	# The range checks below sort copies (C++), not walk tens of thousands of entries in
	# GDScript: every check here is paid on every return landing.
	if n > 0:
		var kind: PackedInt32Array = d.kind.duplicate()
		kind.sort()
		if kind[0] < 0 or kind[n - 1] >= d.kinds.size():
			return false
	var starts: PackedInt32Array = d.starts
	var layer: PackedByteArray = d.part_layer
	var index: PackedInt32Array = d.part_index
	var parts := index.size()
	if layer.size() != parts or starts.size() != 2 * n + 1 or starts[0] != 0 or starts[2 * n] != parts:
		return false
	var sorted := starts.duplicate()
	sorted.sort()
	if sorted != starts:
		return false # a slot's parts run backwards
	# Every part is drawn by exactly one look of one node, so each layer's parts are named once
	# each: its share of part_layer is its part count.
	var named := 0
	for l in names.size():
		var c := layer.count(l)
		named += c
		if c != counts[l]:
			return false
	if named != parts:
		return false # a layer number past names
	return true


## The layer names, in layout order.
static func layer_names(lay: Dictionary) -> Array:
	return Array(lay.names) if is_packed(lay) else lay.layers.keys()


## How many parts layer `l` has (0 for a layer the layout hasn't got).
static func part_count(lay: Dictionary, l: String) -> int:
	if is_packed(lay):
		var c: Variant = lay.colors.get(l)
		return (c as PackedColorArray).size() if c is PackedColorArray else 0
	var a: Variant = lay.layers.get(l)
	return (a as Array).size() if a is Array else 0


## Part (`l`, `i`)'s transform, as laid out (live or not).
static func xform(lay: Dictionary, l: String, i: int) -> Transform3D:
	if not is_packed(lay):
		return lay.layers[l][i][0]
	var f: PackedFloat32Array = lay.xf[l]
	var o := i * 12
	return Transform3D(Basis(Vector3(f[o], f[o + 1], f[o + 2]), Vector3(f[o + 3], f[o + 4], f[o + 5]),
		Vector3(f[o + 6], f[o + 7], f[o + 8])), Vector3(f[o + 9], f[o + 10], f[o + 11]))


## Part (`l`, `i`)'s colour.
static func color(lay: Dictionary, l: String, i: int) -> Color:
	if not is_packed(lay):
		return lay.layers[l][i][1]
	return (lay.colors[l] as PackedColorArray)[i]


## Every node id, in layout order.
static func ids(lay: Dictionary) -> Array:
	return Array(lay.ids) if is_packed(lay) else lay.slots.keys()


static func has(lay: Dictionary, id: int) -> bool:
	if is_packed(lay):
		return _row(lay, id) >= 0
	var slots: Variant = lay.get("slots") # no {} made per ask: the login asks for every node
	return slots is Dictionary and (slots as Dictionary).has(id)


## Node `id`'s row in a packed layout, or -1. Node ids are their rows (ResourceNodes numbers them
## in order), so that is tried first: a search through about 4,000 ids for every node made the
## login's pass over every node cost about 5 ms (Basics 3). Any other id is still searched for.
static func _row(lay: Dictionary, id: int) -> int:
	var ids: PackedInt64Array = lay.ids
	if id >= 0 and id < ids.size() and ids[id] == id:
		return id
	return ids.find(id)


## Node `id`'s slot as the plain layout has it: {live: [[layer, index]...], depleted: [...],
## kind, pos, scale, tier}, or {} for an unknown id. From a packed layout it is made on the
## first ask and kept, so asking every frame costs nothing. Read it, never change it.
static func slot(lay: Dictionary, id: int) -> Dictionary:
	if not is_packed(lay):
		return lay.get("slots", {}).get(id, {})
	var made: Dictionary = lay.get("_made", {})
	if made.has(id):
		return made[id]
	var r := _row(lay, id)
	if r < 0:
		return {}
	var s := _make(lay, r)
	made[id] = s
	lay["_made"] = made
	return s


## A part whose index is past its own layer's parts (only a hand-broken file has one: packed_ok
## checks every length and each layer's share of part_layer, and the zstd frame its size) is left
## out of the slot with a warning, so nothing ever reads or draws past a layer's end.
static func _make(lay: Dictionary, r: int) -> Dictionary:
	var names: PackedStringArray = lay.names
	var layer: PackedByteArray = lay.part_layer
	var index: PackedInt32Array = lay.part_index
	var starts: PackedInt32Array = lay.starts
	var looks := [[], []]
	for look in 2:
		for p in range(starts[2 * r + look], starts[2 * r + look + 1]):
			var l: String = names[layer[p]]
			var i: int = index[p]
			if i < 0 or i >= part_count(lay, l):
				push_warning("NodeLayoutPack: node %d's part %s %d is past its layer, left out" % [(lay.ids as PackedInt64Array)[r], l, i])
				continue
			looks[look].append([l, i])
	return {"live": looks[0], "depleted": looks[1], "kind": (lay.kinds as PackedStringArray)[(lay.kind as PackedInt32Array)[r]],
		"pos": (lay.pos as PackedVector3Array)[r], "scale": (lay.scale as PackedFloat64Array)[r], "tier": (lay.tier as PackedInt32Array)[r]}
