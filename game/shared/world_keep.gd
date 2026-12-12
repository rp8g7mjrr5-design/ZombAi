class_name WorldKeep
## A few worlds' worked-out rolls, kept by WorldGen config so going back to a world reads them
## again instead of rolling them anew (qa, 2026-12-12: the unit suite hopped between Ashgrove
## and the islands thousands of times, rebuilding an island's layout, trunks and boulders
## every time, and outgrew its CI job).
##
## Off in the game (`worlds` 0): a server is on one world for its whole life, and a client
## changes world rarely, so nothing is kept and nothing changes for players. The unit runner
## turns it on. Everything kept is a pure function of the config (same seed, same roll), which
## `test_qa_world_keep` holds to: a kept roll equals one rolled fresh.

static var worlds := 0 ## how many worlds each roll keeps; 0 keeps none (the game)
static var _kept := {} ## roll name -> {config key -> value}, oldest first


## The kept `what` for the world `cfg`, or null when there is none.
static func fetch(what: String, cfg: Dictionary) -> Variant:
	if worlds <= 0:
		return null
	return (_kept.get(what, {}) as Dictionary).get(_key(cfg))


## Keeps `value` as `what` for the world `cfg`, dropping the oldest world past `worlds`.
static func store(what: String, cfg: Dictionary, value: Variant) -> void:
	if worlds <= 0:
		return
	if not _kept.has(what):
		_kept[what] = {}
	var per: Dictionary = _kept[what]
	var k := _key(cfg)
	per.erase(k) # stored again: now the newest
	per[k] = value
	while per.size() > worlds:
		per.erase(per.keys()[0])


## Forgets every kept roll (a test that wants a clean, fresh roll calls this).
static func clear() -> void:
	_kept = {}


static func _key(cfg: Dictionary) -> String:
	return "%d:%d:%s" % [int(cfg.get("seed", 0)), int(cfg.get("gen_version", 0)), str(cfg.get("size_m", 0.0))]
