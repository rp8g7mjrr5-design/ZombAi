class_name WorldCache
## Washing ashore in a second, not six (Basics 3). A 3 km island took about 6.6 s to build on
## every join, 5 s of it rolling the same beaches, coast driftwood, forest and flowers this
## machine rolled the last time it joined that island. The official island stays the same for
## a whole month, so the client keeps those results on disk and reads them back next time.
##
## Safe by construction: the file is keyed by the world's config AND the running client build
## (`Updater.running_build`, CI's run number, which every update changes). The same build rolls
## the same data from the same config, so a file can only ever hold what this build would have
## rolled itself; a new build or a new world simply starts a new file. Builds without a number
## (the editor, local runs, CI's tests) never read or write one unless a test asks.
##
## Only rolled data goes in, never anything the server decides: the spots resource nodes may
## stand on (WorldGen.node_spots), the beaches (BeachGen), the forest (Props), the flora spots
## (Flora) and the coast's dressing (CoastDress). A file that
## is missing, old, cut short or unreadable is ignored and the data is rolled as before.

const DIR := "user://world_cache"
const FORMAT := 1 ## bump when what goes in the file changes shape
const KEEP := 3 ## newest files kept; older worlds and builds are deleted
const MIN_SIZE_M := 1000.0 ## only worlds this big are worth a file (Ashgrove builds in a blink)

static var force_enabled := false ## tests: use the cache in a build without a number
static var dir := DIR ## tests point it at a scratch folder


static func enabled() -> bool:
	return force_enabled or Updater.running_build() > 0


## This world's file name for this build.
static func key() -> String:
	return ("%s|%d|%d" % [JSON.stringify(WorldGen.config(), "", true), Updater.running_build(), FORMAT]).md5_text()


static func path() -> String:
	return "%s/%s.bin" % [dir, key()]


## Makes sure every cache a big world's build reads is filled: from this machine's file when
## it has one, otherwise rolled here (then saved for next time). Returns "file", "rolled" or
## "small" (a world too small to bother, left to build as it always has).
static func warm() -> String:
	if WorldGen.size_m() <= MIN_SIZE_M:
		return "small"
	if enabled() and load_file():
		return "file"
	roll()
	if enabled():
		save_file()
	return "rolled"


## Rolls every cached piece for the current world, in the order they feed each other.
static func roll() -> void:
	WorldGen.node_spots()
	BeachGen.all()
	ResourceNodes.all()
	Props.scatter()
	Flora.spots()
	CoastDress.parts()


## The pieces as one Dictionary (what goes in the file).
static func snapshot() -> Dictionary:
	return {
		"format": FORMAT,
		"config": WorldGen.config(),
		"node_spots": WorldGen.node_spots(),
		"beaches": BeachGen.all(),
		"props": Props.scatter(),
		"flora": Flora.spots(),
		"coast": CoastDress.parts(),
	}


## Puts a snapshot's pieces into their caches. False (and nothing changed) unless it is
## whole and for the world in force now.
static func install(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	for k in ["node_spots", "beaches", "props", "flora", "coast"]:
		if not d.get(k) is Array:
			return false
	if int(d.get("format", -1)) != FORMAT or d.get("config") != WorldGen.config():
		return false
	var cfg := WorldGen.config()
	WorldGen._ensure()
	WorldGen._L.nodes = d.node_spots # where resource nodes may stand: the slowest roll of all
	BeachGen._beaches = d.beaches
	BeachGen._built_for = cfg
	Props._cache = d.props
	Props._cache_key = [cfg, 1800] # Props.scatter()'s default count, the one the world draws
	Flora._spots = d.flora
	Flora._built_for = cfg
	CoastDress._parts = d.coast
	CoastDress._built_for = WorldGen.config()
	ResourceNodes.reset() # rolled again from the beaches above (about 20 ms)
	return true


## Reads this world's file into the caches. False when there is none or it won't do.
static func load_file() -> bool:
	var p := path()
	if not FileAccess.file_exists(p):
		return false
	var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var data: Variant = f.get_var(false) # plain data only, never objects
	f.close()
	return install(data)


## Writes the caches to this world's file and drops the oldest files past KEEP.
static func save_file() -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var p := path()
	var tmp := p + ".part"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(snapshot(), false)
	f.close()
	if DirAccess.rename_absolute(tmp, p) != OK: # whole or not at all: a cut-short write is never read
		DirAccess.remove_absolute(tmp)
		return false
	_prune()
	return true


static func _prune() -> void:
	var files: Array = []
	for name in DirAccess.get_files_at(dir):
		if name.ends_with(".bin"):
			var full := "%s/%s" % [dir, name]
			files.append([FileAccess.get_modified_time(full), full])
	files.sort_custom(func(a, b): return a[0] > b[0])
	for i in range(KEEP, files.size()):
		DirAccess.remove_absolute(files[i][1])
