class_name WorldCache
## Washing ashore in a second, not six (Basics 3). A 3 km island took about 6.6 s to build on
## every join, 5 s of it rolling the same beaches, coast driftwood, forest and flowers this
## machine rolled the last time it joined that island. The official island stays the same for
## a whole month, so the client keeps those results on disk and reads them back next time.
##
## Safe by construction: the file is keyed by the world's config AND the code that rolls it
## (`rolls_id`): a hash of every script the rolls can reach (`sources`, followed from `ROOTS`
## through every class name and preload they use) and the engine version. The same code rolls
## the same data from the same config, so a file can only ever hold what this build would have
## rolled itself; an update that changes any of those scripts, or a new world, simply starts a
## new file. An update that doesn't (most of them) keeps the island: you wash ashore in about a
## second instead of six (weekly review 2026-12-04; before, the key was the build number, so
## every update threw the file away). Exported builds can't read their own sources (scripts
## ship as tokens), so CI bakes the hash into `ROLLS_FILE` before export, like the build
## number. Builds without a number (the editor, local runs, CI's tests) never read or write a
## file unless a test asks.
##
## Only rolled data goes in, never anything the server decides: the spots resource nodes may
## stand on (WorldGen.node_spots), the beaches (BeachGen), the forest (Props), the flora spots
## (Flora) and the coast's dressing (CoastDress). A file that
## is missing, old, cut short or unreadable is ignored and the data is rolled as before.
##
## The camera's decoration solids (WorldSolids, about 0.3 s on a big island) ride in the same
## file under a key of their own (`solids_id`, the hash of every script WorldSolids reaches).
## They are worked out from the drawn meshes, so that reach is wide (the drawing, the ruins,
## the bodies): folding it into the file's key would throw the whole island away on most
## updates. Instead an update that changes it keeps the island and only builds the solids
## again, once, and writes them back.
##
## The resource nodes' chunk buffers (`NodeProps.world_plan`, about 0.2 s on a 3 km island)
## ride under the same key: they are drawing too, and `SOLIDS_ROOTS` reaches `NodeProps` and
## `Chunks`. A file without them (from before) is kept, and they are added once. So are the
## flora's (`Flora.world_plan`, birches, palms, reeds and every wildflower, about 0.2 s on a 3 km
## island): `WorldSolids` reaches `Flora` too. And the scatter forest's
## (`WorldBuilder.scatter_world_plan`, every trunk, crown and rock, about 0.2 s on a 3 km island):
## `WorldSolids` reaches `WorldBuilder` for the scatter's shapes. And the roads' cart ruts
## (`RoadRuts.world_plan`, about 5,000 strips laid on the ground, about 0.13 s on a 3 km island):
## `WorldBuilder` reaches `RoadRuts`. And v4's field walls and hedgerows
## (`FieldWalls.world_plan`, every field edge walked and about 9,000 stones and clumps, about
## 0.35 s on a 3 km v4 island, with the runs CountryDressing reads): `WorldBuilder` reaches
## `FieldWalls`. And v4's country dressing (`CountryDressing.world_plan`, every cell rolled over
## the ground and each haycock, stone and barrow dressed on it, about 0.2 s on a 3 km v4 island):
## `WorldBuilder` reaches `CountryDressing`. And v4's road dressing (`RoadDressing.world_plan`,
## every road walked for its milestones and crosses, about 36 ms of a 3 km v4 island's landing):
## `WorldBuilder` reaches `RoadDressing`. And the solids bodies walk round (`MoveSolids.world_plan`:
## every ruin wall and bridge parapet, about 0.4 s on a 3 km v4 island and 0.15 s on v3, and the
## resource nodes' trunks and rocks, with the forest's, flora's and beach's and the grids they're
## read by, packed since 2026-12-16): `SOLIDS_ROOTS` names `MoveSolids` as well. And the ruins' and bridges' draw
## (`RuinKit.world_plan`, every set piece laid out part by part, about 0.25 s of a 3 km v4
## island's landing): `WorldSolids` reaches `RuinKit`. And the beaches' and the coast's draw
## (`BeachProps.world_plan`, about 20,000 parts in their chunks' buffers, 40 to 53 ms of a 3 km
## island's return landing): `WorldSolids` reaches `BeachProps`. And the ground's first chunks round
## the spawn (`TerrainStream.world_plan`, 19 chunks' finished surfaces on a 3 km island, about
## 0.2 s of a return landing): `WorldSolids` reaches `TerrainStream` through `WorldBuilder`.
##
## The island's layout itself (`WorldGen.layout_snapshot`: its lakes, rivers, roads, every
## place and its pad) rides in the file too. Generator v4's forty-odd places took it from
## about 0.17 s to about 1.3 s of every landing on a 3 km island, rolled before anything else
## could be read. It is WorldGen's own roll, so `ROOTS` already hashes it into the key.

const DIR := "user://world_cache"
const FORMAT := 3 ## bump when what goes in the file changes shape
const MAGIC := "ZWC2" ## a file written piece by piece (write_data): each piece its own zstd frame, read side by side
const MAGIC_ONE_FRAME := "ZWC1" ## the file from 2026-12-15 to 2026-12-17: the whole snapshot as one frame (still read, rewritten once)
const MAX_PIECES := 256 ## a piece count past this is a broken file (a snapshot has about 20)
const MAX_KEY := 64 ## the same for a piece's name
const MAX_PLAIN := 1 << 30 ## a plain size past this is a broken file, never a world (a 3 km v4 island is about 50 MB)
const KEEP := 3 ## newest files kept; older worlds and builds are deleted
const MIN_SIZE_M := 1000.0 ## only worlds this big are worth a file (Ashgrove builds in a blink)
const ROLLS_FILE := "res://client/world_rolls_id.txt" ## baked by CI before export (`bake`)
## Every class whose roll goes in the file (see `roll`). `sources` follows them to everything
## they use, so a new dependency is hashed without anyone remembering to list it.
const ROOTS := ["WorldGen", "BeachGen", "ResourceNodes", "Props", "FloraParts", "CoastDress", "NodeParts"]
const SOLIDS_ROOTS := ["WorldSolids", "MoveSolids"] ## what builds the solids (its own key, see above)

static var force_enabled := false ## tests: use the cache in a build without a number
static var dir := DIR ## tests point it at a scratch folder
static var solids_read := false ## the last load_file() also gave back the camera's solids
static var chunks_read := false ## ...and the resource nodes' chunk buffers
static var flora_read := false ## ...and the flora's
static var scatter_read := false ## ...and the scatter forest's
static var ruts_read := false ## ...and the cart ruts'
static var walls_read := false ## ...and the field walls'
static var country_read := false ## ...and the country dressing's
static var roads_read := false ## ...and the road dressing's
static var ruins_read := false ## ...and the ruins' and bridges'
static var moves_read := false ## ...and the ruins' and nodes' movement solids (MoveSolids)
static var beach_read := false ## ...and the beaches' and coast's chunk buffers (BeachProps)
static var terrain_read := false ## ...and the ground's first chunks round the spawn (TerrainStream)
static var solids_old := false ## ...but as the older Array of Dictionaries (written back packed)
static var layout_old := false ## the nodes' layout was the older {layers, slots} (written back packed)
static var coast_old := false ## the coast was the older Array of Dictionaries (written back packed)
static var ranked_old := false ## the wildflowers' ranked layout was the older plain one (written back packed)
static var layout_read := false ## ...and the island's layout (so it wasn't rolled at all)
static var _saving: Thread ## still writing a world file, or null (save_later, finish_save)
static var read_old := false ## the last read_data() read a file in an older, slower wrapping (written back once)


static func enabled() -> bool:
	return force_enabled or Updater.running_build() > 0


## This world's file name for this build's rolling code.
static func key() -> String:
	return ("%s|%s|%d" % [JSON.stringify(WorldGen.config(), "", true), rolls_id(), FORMAT]).md5_text()


## What rolls the data: the hash CI baked into this build, or (running from source: the
## editor, tests, CI before export) the hash worked out now. If neither is there, the build
## number, which is never wrong, only slower (a new file every update, as before).
static func rolls_id() -> String:
	return _id(0, ROOTS)


## What builds the camera's solids, the same way: the baked file's second line, or worked out
## now from the sources, or the build number.
static func solids_id() -> String:
	return _id(1, SOLIDS_ROOTS)


static func _id(line: int, roots: Array) -> String:
	if FileAccess.file_exists(ROLLS_FILE):
		var lines := FileAccess.get_file_as_string(ROLLS_FILE).strip_edges().split("\n")
		if lines.size() > line and not lines[line].strip_edges().is_empty():
			return lines[line].strip_edges()
	var live := sources_hash(Callable(), roots)
	return live if not live.is_empty() else "build-%d" % Updater.running_build()


## The hash of every script in `sources()` (path and text) and the engine version, or "" if a
## source can't be read (an exported build). `read` swaps the file reader (tests).
static func sources_hash(read: Callable = Callable(), roots: Array = ROOTS) -> String:
	var paths := sources(read, roots)
	if paths.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(("engine %s|format %d\n" % [Engine.get_version_info().string, FORMAT]).to_utf8_buffer())
	for p in paths:
		var text: String = _read(p, read)
		if text.is_empty():
			return ""
		ctx.update(("%s\n%d\n" % [p, text.length()]).to_utf8_buffer())
		ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 32)


## Every script the rolls can reach, sorted: the `ROOTS`, then every global class, autoload
## and preloaded or loaded script named in their code (comments left out), and so on. Errs
## wide on purpose: a script that is reached but rolls nothing only costs an extra new file
## when it changes; one that is missed could serve a stale island. Empty if a source can't
## be read.
static func sources(read: Callable = Callable(), roots: Array = ROOTS) -> PackedStringArray:
	var named := {}
	for c in ProjectSettings.get_global_class_list():
		named[String(c["class"])] = String(c["path"])
	for prop in ProjectSettings.get_property_list():
		var n: String = prop.name
		if n.begins_with("autoload/"):
			var at := String(ProjectSettings.get_setting(n)).trim_prefix("*")
			if at.ends_with(".gd"):
				named[n.trim_prefix("autoload/")] = at
	var todo: Array = []
	for r in roots:
		todo.append(named[r])
	var seen := {}
	var words := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	var loads := RegEx.create_from_string("load\\(\\s*\"(res://[^\"]+\\.gd)\"")
	while not todo.is_empty():
		var p: String = todo.pop_back()
		if seen.has(p):
			continue
		seen[p] = true
		var text := _read(p, read)
		if text.is_empty():
			return PackedStringArray()
		var code := _no_comments(text)
		for m in loads.search_all(code):
			todo.append(m.get_string(1))
		for m in words.search_all(code):
			var w := m.get_string()
			if named.has(w):
				todo.append(named[w])
	var out := PackedStringArray(seen.keys())
	out.sort()
	return out


## Writes `sources_hash()` and the solids' hash into `ROLLS_FILE`, one a line (CI, before
## export). False if it can't.
static func bake() -> bool:
	var h := sources_hash()
	var hs := sources_hash(Callable(), SOLIDS_ROOTS)
	if h.is_empty() or hs.is_empty():
		return false
	var f := FileAccess.open(ROLLS_FILE, FileAccess.WRITE)
	if f == null:
		return false
	f.store_line(h)
	f.store_line(hs)
	f.close()
	return true


static func _read(p: String, read: Callable) -> String:
	if read.is_valid():
		return read.call(p)
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""


## The code without its comments. A `#` inside a string is left alone.
static func _no_comments(text: String) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var quote := ""
		var cut := line.length()
		for i in line.length():
			var ch := line[i]
			if quote.is_empty():
				if ch == "#":
					cut = i
					break
				if ch == "\"" or ch == "'":
					quote = ch
			elif ch == quote and (i == 0 or line[i - 1] != "\\"):
				quote = ""
		out.append(line.substr(0, cut))
	return "\n".join(out)


static func path() -> String:
	return "%s/%s.bin" % [dir, key()]


## Makes sure every cache a big world's build reads is filled: from this machine's file when
## it has one, otherwise rolled here (then saved for next time). Returns "file", "rolled" or
## "small" (a world too small to bother, left to build as it always has).
static func warm() -> String:
	if WorldGen.size_m() <= MIN_SIZE_M:
		return "small"
	if enabled() and load_file():
		if read_old or solids_old or layout_old or coast_old or ranked_old or not layout_read or not solids_read or not chunks_read or not flora_read or not scatter_read or not ruts_read or not walls_read or not country_read or not roads_read or not ruins_read or not moves_read or not beach_read or not terrain_read:
			WorldSolids.all() # an update changed how the solids are built: once, then kept
			NodeProps.world_plan()
			Flora.world_plan()
			WorldBuilder.scatter_world_plan()
			RoadRuts.world_plan()
			FieldWalls.world_plan()
			CountryDressing.world_plan()
			RoadDressing.world_plan()
			RuinKit.world_plan()
			MoveSolids.world_plan()
			BeachProps.world_plan()
			TerrainStream.world_plan()
			save_later() # (and a file in the old wrapping is written in the new one, once)
		return "file"
	roll()
	if enabled():
		save_later()
	return "rolled"


## Rolls every cached piece for the current world, in the order they feed each other.
static func roll() -> void:
	WorldGen.node_spots()
	BeachGen.all()
	ResourceNodes.all()
	Props.scatter()
	FloraParts.spots()
	CoastDress.parts()
	NodeParts.world_layout()
	FloraParts.world_ranked()
	NodeProps.world_plan()
	Flora.world_plan()
	WorldBuilder.scatter_world_plan()
	RoadRuts.world_plan()
	FieldWalls.world_plan()
	CountryDressing.world_plan() # after the walls: it keeps off their runs
	RoadDressing.world_plan()
	RuinKit.world_plan()
	BeachProps.world_plan()
	TerrainStream.world_plan()
	WorldSolids.all()


## The pieces as one Dictionary (what goes in the file).
static func snapshot() -> Dictionary:
	return _snapshot({
		"coast": CoastPack.world_packed(), # flat arrays: as 20,000 Dictionaries it was slow to read
		"node_layout": NodeLayoutPack.pack(NodeParts.world_layout()), # flat arrays: as {layers, slots} it was the slowest piece to read
		"flora_ranked": FloraRankPack.pack(FloraParts.world_ranked()), # flat arrays, the same way
	})


static func _snapshot(packs: Dictionary) -> Dictionary:
	return {
		"format": FORMAT,
		"config": WorldGen.config(),
		"layout": WorldGen.layout_snapshot(),
		"node_spots": WorldGen.node_spots(),
		"beaches": BeachGen.all(),
		"props": Props.scatter(),
		"flora": FloraParts.spots(),
		"coast": packs.coast,
		"node_layout": packs.node_layout,
		"flora_ranked": packs.flora_ranked,
		"solids_id": solids_id(),
		"solids": WorldSolids.packed(), # flat arrays: as an Array of Dictionaries it was the slowest piece to read
		"node_chunks": NodeProps.world_plan(),
		"flora_chunks": Flora.world_plan(),
		"scatter_chunks": WorldBuilder.scatter_world_plan(),
		"rut_chunks": RoadRuts.world_plan(),
		"wall_chunks": FieldWalls.world_plan(),
		"country_chunks": CountryDressing.world_plan(),
		"road_chunks": RoadDressing.world_plan(),
		"ruin_plan": RuinKit.world_plan(),
		"move_solids": MoveSolids.world_plan(),
		"beach_chunks": BeachProps.world_plan(),
		"terrain_start": TerrainStream.world_plan(),
	}


## The snapshot with its three slowest pieces left for the writing thread to pack (about 0.25 s
## of a 3 km island's first landing), as Callables holding the plain rolls. Only for a roll still
## in its plain shape: nothing writes to one once it is laid out. A packed one (a file read back)
## makes its slots as they are asked for, so it is packed now, which is quick.
static func _unpacked_yet() -> Dictionary:
	var lay := NodeParts.world_layout()
	var ranked := FloraParts.world_ranked()
	return {
		"coast": CoastPack.world_packed() if CoastPack.held() else CoastPack.pack.bind(CoastDress.parts()),
		"node_layout": NodeLayoutPack.pack(lay) if NodeLayoutPack.is_packed(lay) else NodeLayoutPack.pack.bind(lay),
		"flora_ranked": FloraRankPack.pack(ranked) if FloraRankPack.is_packed(ranked) else FloraRankPack.pack.bind(ranked),
	}


## Puts a snapshot's pieces into their caches. False (and nothing changed) unless it is
## whole and for the world in force now.
static func install(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for k in ["node_spots", "beaches", "props", "flora"]:
		if not d.get(k) is Array:
			return false
	if not d.get("coast") is Array and not d.get("coast") is Dictionary:
		return false
	for k in ["node_layout", "flora_ranked"]:
		if not d.get(k) is Dictionary:
			return false
	if int(d.get("format", -1)) != FORMAT or d.get("config") != WorldGen.config():
		return false
	var cfg := WorldGen.config()
	# The layout first (about 1.3 s on a 3 km v4 island), so nothing below rolls it. A file
	# without one (or one this world can't use) still holds a good island: it is rolled as before.
	var lay: Variant = d.get("layout")
	layout_read = lay is Dictionary and not (lay as Dictionary).is_empty() and (WorldGen.set_layout(lay) or WorldGen.has_layout())
	WorldGen._ensure()
	WorldGen._L.nodes = d.node_spots # where resource nodes may stand: the slowest roll of all
	BeachGen._beaches = d.beaches
	BeachGen._built_for = cfg
	ForestScatter._cache = d.props
	ForestScatter._cache_key = [cfg, 1800] # Props.scatter()'s default count, the one the world draws
	FloraSpots._spots = d.flora
	FloraSpots._built_for = cfg
	# The coast's dressing, packed since 2026-12-16 (CoastPack, held there: CoastDress is one of
	# the ROOTS and keeps its Array); a file from before holds the Array of Dictionaries, still
	# taken, and written back packed once (coast_old). A broken packed one is rolled again.
	CoastPack.reset()
	coast_old = d.coast is Array
	if coast_old:
		CoastDress._parts = d.coast
		CoastDress._built_for = WorldGen.config()
	elif CoastPack.packed_ok(d.coast):
		CoastPack.set_world(d.coast)
	else:
		coast_old = true # rolled by whoever asks (CoastDress.parts), and written back
	ResourceNodes.reset() # rolled again from the beaches above (about 20 ms)
	# The trees' and stones' parts (0.37 s on a big island). Packed since 2026-12-16
	# (NodeLayoutPack); a file from before holds them as {layers, slots}, still taken, and
	# written back packed once (layout_old). A broken packed one is rolled again.
	layout_old = not NodeLayoutPack.is_packed(d.node_layout)
	if layout_old or NodeLayoutPack.packed_ok(d.node_layout):
		NodeParts.set_world_layout(d.node_layout)
	else:
		layout_old = true # rolled below by whoever asks (world_layout), and written back
	# Every wildflower stood on its ground (0.25 s), packed since 2026-12-16 (FloraRankPack); a
	# file from before holds the plain layout, still taken, and written back packed once
	# (ranked_old). A broken packed one is laid out again.
	ranked_old = not FloraRankPack.is_packed(d.flora_ranked)
	if ranked_old or FloraRankPack.packed_ok(d.flora_ranked):
		FloraParts.set_world_ranked(d.flora_ranked)
	else:
		ranked_old = true # laid out again by whoever asks (world_ranked), and written back
	# The camera's solids, only if this build makes them the same way (a file from before they
	# were kept, or from a build that changed them, is still a good island: they're built anew).
	# Packed since 2026-12-15 (WorldSolids.packed); a file from before holds them as an Array of
	# Dictionaries, still taken, and written back packed once (solids_old).
	solids_read = false
	solids_old = false
	if d.get("solids_id") == solids_id():
		if d.get("solids") is Array:
			WorldSolids.set_all(d.solids) # every tree, wall and hull the camera keeps out of (0.3 s)
			solids_read = true
			solids_old = true
		else:
			solids_read = WorldSolids.set_packed(d.get("solids"))
	# The resource nodes' chunk buffers (0.2 s), under the same key as the solids.
	chunks_read = solids_read and NodeProps.set_world_plan(d.get("node_chunks"))
	# The flora's chunk buffers (0.2 s), the same way.
	flora_read = solids_read and Flora.set_world_plan(d.get("flora_chunks"))
	# The scatter forest's chunk buffers (0.2 s), the same way.
	scatter_read = solids_read and WorldBuilder.set_scatter_world_plan(d.get("scatter_chunks"))
	# The roads' cart ruts (0.13 s), the same way.
	ruts_read = solids_read and RoadRuts.set_world_plan(d.get("rut_chunks"))
	# v4's field walls and hedgerows (0.35 s), the same way.
	walls_read = solids_read and FieldWalls.set_world_plan(d.get("wall_chunks"))
	# v4's country dressing (0.2 s), the same way; after the walls, whose runs it keeps off.
	country_read = solids_read and CountryDressing.set_world_plan(d.get("country_chunks"))
	# v4's road dressing (about 36 ms: every road walked for its milestones and crosses), the same
	# way. A file from before holds none: planned again and written back once.
	roads_read = solids_read and RoadDressing.set_world_plan(d.get("road_chunks"))
	# The ruins' and bridges' draw (0.25 s on v4), the same way.
	ruins_read = solids_read and RuinKit.set_world_plan(d.get("ruin_plan"))
	# Every solid bodies walk round (the ruins' walls, 0.4 s on v4 to work out, and the forest's,
	# flora's, beach's and nodes'), the same way. Packed since 2026-12-16 with the grids they're
	# read by (about 0.12 s of a return landing before): a solid is made when a body comes near
	# it. An older file's plan isn't taken (its solids_id is another anyway): worked out again
	# and written back.
	moves_read = solids_read and MoveSolids.set_world_plan(d.get("move_solids"))
	# The beaches' and the coast's chunk buffers (about 40 to 53 ms of a return landing on a 3 km
	# island), the same way. A file from before holds none: planned again and written back once.
	beach_read = solids_read and BeachProps.set_world_plan(d.get("beach_chunks"))
	# The ground's first chunks round the spawn (about 0.2 s of a return landing on a 3 km island:
	# their heights and ground colours), the same way: `WorldSolids` reaches `TerrainStream`
	# through `WorldBuilder`. A file from before holds none: worked out again and written back once.
	terrain_read = solids_read and TerrainStream.set_world_plan(d.get("terrain_start"))
	return true


## Reads this world's file into the caches. False when there is none or it won't do.
static func load_file() -> bool:
	layout_read = false
	solids_read = false
	solids_old = false
	layout_old = false
	coast_old = false
	ranked_old = false
	chunks_read = false
	flora_read = false
	scatter_read = false
	ruts_read = false
	walls_read = false
	country_read = false
	roads_read = false
	ruins_read = false
	moves_read = false
	beach_read = false
	terrain_read = false
	return install(read_data(path()))


## A world file's snapshot, or null when there is none or it can't be read. Reads every shape
## it was ever written in: the current one (MAGIC, then each piece as its own zstd frame), the
## one frame of 2026-12-15 (MAGIC_ONE_FRAME) and the older Godot compressed file, so a returning
## player's island is never rolled again just because the file's wrapping changed. Either older
## shape sets `read_old`, and warm() writes the file back in the current one once.
static func read_data(p: String) -> Variant:
	finish_save() # it may be the very file still being written
	read_old = false
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var head := f.get_buffer(4)
	if head == MAGIC.to_ascii_buffer():
		var got: Variant = _read_pieces(f)
		f.close()
		return got
	read_old = true
	if head != MAGIC_ONE_FRAME.to_ascii_buffer():
		f.close()
		var old := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if old == null:
			return null
		var was: Variant = old.get_var(false) # plain data only, never objects
		old.close()
		return was
	var plain_size := f.get_64()
	var packed := f.get_buffer(f.get_length() - f.get_position())
	f.close()
	if plain_size <= 0 or plain_size > MAX_PLAIN or packed.is_empty():
		return null
	var plain := packed.decompress(plain_size, FileAccess.COMPRESSION_ZSTD)
	if plain.size() != plain_size:
		return null # cut short or not ours
	return bytes_to_var(plain) # plain data only, never objects


## The pieces after MAGIC: their count, then each one's name, plain size, packed size and zstd
## frame. Every frame is decompressed and decoded on the worker threads side by side (about
## 100 ms of a 3 km island's return landing in one frame on one thread; about 55 ms on four
## cores). Null if anything is short, oversized, left over or doesn't decode.
static func _read_pieces(f: FileAccess) -> Variant:
	var n := f.get_32()
	if n == 0 or n > MAX_PIECES:
		return null
	var names := PackedStringArray()
	var sizes := PackedInt64Array()
	var frames: Array[PackedByteArray] = []
	var total := 0
	for i in n:
		var name_len := f.get_32()
		if name_len == 0 or name_len > MAX_KEY or f.get_position() + name_len > f.get_length():
			return null
		names.append(f.get_buffer(name_len).get_string_from_utf8())
		var plain_size := f.get_64()
		var packed_size := f.get_64()
		sizes.append(plain_size)
		total += plain_size
		if plain_size <= 0 or total > MAX_PLAIN or packed_size <= 0 or f.get_position() + packed_size > f.get_length():
			return null
		frames.append(f.get_buffer(packed_size))
	if f.get_position() != f.get_length():
		return null # not ours: something after the last piece
	var got: Array[Array] = []
	for i in n:
		got.append([]) # one holder a piece, so no two threads ever write the same Array
	_side_by_side(n, func(i: int) -> void:
		var plain := frames[i].decompress(sizes[i], FileAccess.COMPRESSION_ZSTD)
		if plain.size() == sizes[i]:
			got[i].append(bytes_to_var(plain))) # plain data only, never objects
	var out := {}
	for i in n:
		if got[i].size() != 1:
			return null # cut short or not ours
		out[names[i]] = got[i][0]
	return out


## Writes a snapshot piece by piece after MAGIC: each piece's name, plain size, packed size and
## its own zstd frame, compressed side by side on the worker threads. Godot's compressed
## FileAccess cut the data into 4 KB blocks (about 280 ms of a 3 km island's 40 MB on every
## landing); one frame for the whole snapshot (2026-12-15) was about 100 ms decompressed and
## decoded on one thread; a frame a piece lets the reader spread that over every core. The
## pieces go heaviest to decode first (the Arrays of Dictionaries, then by size), so the long
## ones start first and the short ones fill in round them.
static func write_data(p: String, data: Variant) -> bool:
	var pieces := _plain_pieces(data)
	return not pieces.is_empty() and _write_pieces(p, pieces, true)


## A snapshot as plain bytes, `[names, bytes of each, is each an Array]`, or [] when it can't be
## a world file. The bytes are a copy: whatever the game does to its caches after this never
## reaches the file. A piece still to be packed (`_unpacked_yet`) stays a Callable.
static func _plain_pieces(data: Variant) -> Array:
	if not data is Dictionary or (data as Dictionary).is_empty() or (data as Dictionary).size() > MAX_PIECES:
		return []
	var d: Dictionary = data
	var names: Array = d.keys()
	var plains: Array = []
	var slow: Array = []
	for k in names:
		if not k is String or (k as String).to_utf8_buffer().size() > MAX_KEY or (k as String).is_empty():
			return []
		plains.append(d[k] if d[k] is Callable else var_to_bytes(d[k]))
		slow.append(d[k] is Array)
	return [names, plains, slow]


## Compresses the pieces (`side_by_side`: on every core, for a caller that is waiting) and
## writes them to `p`.
static func _write_pieces(p: String, pieces: Array, side_by_side: bool) -> bool:
	var names: Array = pieces[0]
	var slow: Array = pieces[2]
	var plains: Array[PackedByteArray] = []
	for piece in pieces[1]:
		plains.append(var_to_bytes(piece.call()) if piece is Callable else piece)
	var order := range(names.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if slow[a] != slow[b]:
			return slow[a]
		return plains[a].size() > plains[b].size())
	var packed: Array[Array] = []
	for i in names.size():
		packed.append([])
	var squeeze := func(i: int) -> void:
		packed[i].append(plains[i].compress(FileAccess.COMPRESSION_ZSTD))
	if side_by_side:
		_side_by_side(names.size(), squeeze)
	else:
		for i in names.size():
			squeeze.call(i)
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(names.size())
	for i in order:
		var name_bytes := (names[i] as String).to_utf8_buffer()
		var frame: PackedByteArray = packed[i][0]
		f.store_32(name_bytes.size())
		f.store_buffer(name_bytes)
		f.store_64(plains[i].size())
		f.store_64(frame.size())
		f.store_buffer(frame)
	var ok := f.get_error() == OK
	f.close()
	return ok


## Runs `task(i)` for every i below `n` on the worker threads and waits for them all (one at a
## time here on a single core). Only for plain data work: nothing in the scene tree.
static func _side_by_side(n: int, task: Callable) -> void:
	if n < 2 or OS.get_processor_count() < 2:
		for i in n:
			task.call(i)
		return
	var id := WorkerThreadPool.add_group_task(task, n, -1, true, "world file")
	WorkerThreadPool.wait_for_group_task_completion(id)


## Writes the caches to this world's file, now, and drops the oldest files past KEEP.
static func save_file() -> bool:
	finish_save()
	DirAccess.make_dir_recursive_absolute(dir)
	var pieces := _plain_pieces(snapshot())
	return not pieces.is_empty() and _save_pieces(path(), pieces, true)


## The same, but only the copy is taken now (`_plain_pieces`); one low-priority thread
## of its own (the worker pool's few low-priority slots paint the map) packs, compresses and
## writes it while you are already ashore. Nobody on the beach needs the file: it is
## for the next visit. `finish_save` waits for it: before the next save or read, and when the game
## closes.
static func save_later() -> void:
	finish_save()
	DirAccess.make_dir_recursive_absolute(dir)
	var pieces := _plain_pieces(_snapshot(_unpacked_yet()))
	if pieces.is_empty():
		return
	var p := path() # this world's, even if the next one is in force before it is written
	_saving = Thread.new()
	_saving.start(func() -> void: _save_pieces(p, pieces, false), Thread.PRIORITY_LOW)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		_finish_on_close(tree.root)


## Quitting a moment after landing still keeps the file: closing `root` waits for it.
static func _finish_on_close(root: Node) -> void:
	if not root.tree_exiting.is_connected(finish_save):
		root.tree_exiting.connect(finish_save)


## Waits for a file `save_later` is still writing. Nothing to wait for: returns at once.
static func finish_save() -> void:
	if _saving != null:
		_saving.wait_to_finish()
		_saving = null


## Whole or not at all: written beside the real file, then moved over it.
static func _save_pieces(p: String, pieces: Array, side_by_side: bool) -> bool:
	var tmp := p + ".part"
	if not _write_pieces(tmp, pieces, side_by_side):
		DirAccess.remove_absolute(tmp)
		return false
	if DirAccess.rename_absolute(tmp, p) != OK: # a cut-short write is never read
		DirAccess.remove_absolute(tmp)
		return false
	_prune(p.get_base_dir())
	return true


static func _prune(folder: String) -> void:
	var files: Array = []
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".bin"):
			var full := "%s/%s" % [folder, name]
			files.append([FileAccess.get_modified_time(full), full])
	files.sort_custom(func(a, b): return a[0] > b[0])
	for i in range(KEEP, files.size()):
		DirAccess.remove_absolute(files[i][1])
