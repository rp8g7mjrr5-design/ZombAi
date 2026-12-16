class_name CoastPack
## The coast's dressing (`CoastDress.parts`) as flat arrays, for the island's file (Basics 3, a
## quicker return landing). As an Array of {layer, xform, color} it was about 20,000
## Dictionaries on a 3 km island, decoded one Variant at a time on every return landing (about
## 30 ms on a 4-core box); packed, it is four arrays that decode in a blink, and BeachProps
## draws straight from them, so the Dictionaries are never made at all.
##
## Packed: {"pack": 1, "names": PackedStringArray (BeachProps' layers the parts use, in order
## of first use), "layer": PackedByteArray (each part's layer number into names), "xf":
## PackedFloat32Array (12 floats a part: basis x, y, z, origin), "colors": PackedColorArray}.
## Transforms and colours are 32-bit floats in Godot, so `unpack(pack(parts)) == parts`, part
## for part, held by a test.
##
## `CoastDress` is one of WorldCache's ROOTS (a change to it is a new key, and every player's
## island file is rolled again), so it is left alone: its `_parts` stays an Array. The packed
## coast the file gave is held here instead (`set_world`), and BeachProps reads the coast
## through `world_parts`, `count`, `layer_of`, `xform` and `color`.

const VERSION := 1

static var _world: Dictionary = {} ## the packed coast the file gave, for the world in `_world_for`
static var _world_for: Dictionary = {}
static var _unpacked: Array = [] ## `unpack(_world)`, made only if something asks for Dictionaries


static func is_packed(v: Variant) -> bool:
	return v is Dictionary and (v as Dictionary).has("pack")


## `parts` packed.
static func pack(parts: Array) -> Dictionary:
	var names := PackedStringArray()
	var number := {}
	var n := parts.size()
	var layer := PackedByteArray()
	layer.resize(n)
	var xf := PackedFloat32Array()
	xf.resize(n * 12)
	var colors := PackedColorArray()
	colors.resize(n)
	var o := 0
	for i in n:
		var p: Dictionary = parts[i]
		var l := str(p.layer)
		if not number.has(l):
			number[l] = names.size()
			names.append(l)
		layer[i] = number[l]
		var t: Transform3D = p.xform
		var b := t.basis
		for v in [b.x, b.y, b.z, t.origin]:
			xf[o] = v.x
			xf[o + 1] = v.y
			xf[o + 2] = v.z
			o += 3
		colors[i] = p.color
	return {"pack": VERSION, "names": names, "layer": layer, "xf": xf, "colors": colors}


## The plain parts back, in order: Array of {layer, xform, color}.
static func unpack(c: Dictionary) -> Array:
	var out: Array = []
	var n := count(c)
	out.resize(n)
	for i in n:
		out[i] = {"layer": layer_of(c, i), "xform": xform(c, i), "color": color(c, i)}
	return out


## Whether `v` is a whole packed coast: every array there, the right type and length, and every
## part's layer number one of its names (one of BeachProps' layers). Cheap: no loop over parts.
static func packed_ok(v: Variant) -> bool:
	if not is_packed(v):
		return false
	var c: Dictionary = v
	if int(c.get("pack", 0)) != VERSION:
		return false
	if not c.get("names") is PackedStringArray or not c.get("layer") is PackedByteArray:
		return false
	if not c.get("xf") is PackedFloat32Array or not c.get("colors") is PackedColorArray:
		return false
	var names: PackedStringArray = c.names
	var layer: PackedByteArray = c.layer
	var n := layer.size()
	if (c.xf as PackedFloat32Array).size() != n * 12 or (c.colors as PackedColorArray).size() != n:
		return false
	if names.size() > 255:
		return false
	var counted := 0
	for i in names.size():
		if not BeachProps.LAYERS.has(names[i]):
			return false
		counted += layer.count(i)
	return counted == n # no part numbered past the names


static func count(c: Dictionary) -> int:
	return (c.layer as PackedByteArray).size()


static func layer_of(c: Dictionary, i: int) -> String:
	return c.names[c.layer[i]]


static func xform(c: Dictionary, i: int) -> Transform3D:
	var f: PackedFloat32Array = c.xf
	var o := i * 12
	return Transform3D(
		Vector3(f[o], f[o + 1], f[o + 2]), Vector3(f[o + 3], f[o + 4], f[o + 5]),
		Vector3(f[o + 6], f[o + 7], f[o + 8]), Vector3(f[o + 9], f[o + 10], f[o + 11]))


static func color(c: Dictionary, i: int) -> Color:
	return (c.colors as PackedColorArray)[i]


## Holds a packed coast read from the island's file as the world in force's (WorldCache).
static func set_world(c: Dictionary) -> void:
	_world = c
	_world_for = WorldGen.config()
	_unpacked = []


## Whether a packed coast from the file is held for the world in force.
static func held() -> bool:
	return not _world.is_empty() and _world_for == WorldGen.config()


## The coast of the world in force, packed: the file's when held, otherwise CoastDress's roll
## packed (for the file).
static func world_packed() -> Dictionary:
	return _world if held() else pack(CoastDress.parts())


## The coast of the world in force as plain parts: CoastDress's roll, or the file's unpacked
## once (only if something asks; BeachProps draws from the packed one).
static func world_parts() -> Array:
	if not held():
		return CoastDress.parts()
	if _unpacked.is_empty() and count(_world) > 0:
		_unpacked = unpack(_world)
	return _unpacked


## Forgets the held coast (tests).
static func reset() -> void:
	_world = {}
	_world_for = {}
	_unpacked = []
