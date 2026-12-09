extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (world): the market town (Basics 4, owner thread 2026-12-07: "Towns. Places to
## loot."), on the islands players really join.
##
## Only active with `--island` (run_bot_test.py's island phase, servers on generator v2 and v3
## with dev commands off). Once the server's world has arrived (s2c_world), each bot lays the
## town out from that config alone, the way every client and the server do, and checks:
##   - the island has a market town with a set piece and the biggest haul (at least
##     MIN_SPOTS loot spots), in RuinLayout.all_loot_spots() (the server's own list);
##   - every spot is on the shared ground and inside the town's pad (Ruins.at), so what the
##     client draws and what the server lets you search are the same place;
##   - its streets keep the grass off (RuinLayout.is_bare at the market place).
## The same for every wrecked cart, watchtower, fold, barber-surgeon, mill, fisher's hut,
## meadow camp, toll house, mine, abbey, fort and castle (at least 3 spots).
## And every small find on a version 4 island (two spots each).
## Stats: towns, spots, houses, small_landmarks, finds.

const SETTLE := 5.0 ## seconds after the login answer: s2c_world has come by then
const MIN_SPOTS := 18
const SMALL := ["wrecked_cart", "watchtower", "shepherds_fold", "barber_surgeon", "watermill",
	"fishers_hut", "old_meadow", "toll_bridge", "old_mine", "walled_abbey", "garrison_fort", "fallen_castle"]

var active := false
var _login_at := -1.0
var _checked := false


func setup(_net: Node) -> void:
	active = bot.args.has("island")


func on_login(_reconnect: bool, _character: Dictionary) -> void:
	if active:
		_login_at = bot.elapsed


func on_play(_delta: float) -> void:
	if not active or _checked or _login_at < 0.0 or bot.elapsed - _login_at < SETTLE:
		return
	_checked = true
	if not WorldGen.is_island():
		return # qa_island reports a server that isn't on an island
	var towns := Ruins.all().filter(func(r): return r.kind == "market_town")
	stat("towns", towns.size())
	if towns.is_empty():
		fail("the island has no market town (%s)" % WorldGen.config())
		return
	var all := RuinLayout.all_loot_spots()
	var spots := 0
	var houses := 0
	for r in towns:
		var p := RuinLayout.plan(r)
		houses += p.pieces.filter(func(x): return x.piece == "townhouse" or x.piece == "cottage").size()
		var mine := RuinLayout.loot_spots(r)
		spots += mine.size()
		if mine.size() < MIN_SPOTS:
			fail("town %d has only %d loot spots" % [r.id, mine.size()])
		if all.filter(func(l): return l.get("ruin_id", -1) == r.id).size() != mine.size():
			fail("the server's loot list doesn't hold town %d's spots" % r.id)
		for l in mine:
			if absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) > 0.01:
				fail("town %d: a %s floats off the ground at %s" % [r.id, l.kind, l.pos])
			if int(Ruins.at(l.pos).get("id", -1)) != int(r.id):
				fail("town %d: a %s lies outside its pad at %s" % [r.id, l.kind, l.pos])
		var sq := RuinLayout.to_world(r, p.square)
		if not RuinLayout.is_bare(sq.x, sq.z):
			fail("town %d: grass grows in the market place" % r.id)
	stat("spots", spots)
	stat("houses", houses)
	# The smaller landmarks (wrecked carts, watchtowers, folds, the barber-surgeon, mills): each
	# one on the island has its set piece and its loot, on the ground and in the server's list.
	var small := 0
	for r in Ruins.all():
		if not r.kind in SMALL:
			continue
		small += 1
		var mine := RuinLayout.loot_spots(r)
		if mine.size() < 3:
			fail("%s %d has only %d loot spots" % [r.kind, r.id, mine.size()])
		if all.filter(func(l): return l.get("ruin_id", -1) == r.id).size() != mine.size():
			fail("the server's loot list doesn't hold %s %d's spots" % [r.kind, r.id])
		for l in mine:
			if absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) > 0.01 or int(Ruins.at(l.pos).get("id", -1)) != int(r.id):
				fail("%s %d: a %s is off its pad or the ground at %s" % [r.kind, r.id, l.kind, l.pos])
	stat("small_landmarks", small)
	# Generator v4's small finds (IslandGen.FINDS): two spots each, in the server's list, on
	# their pads, and none on the map.
	var finds := 0
	for r in Ruins.all():
		if not Ruins.is_find(str(r.kind)):
			continue
		finds += 1
		var two := RuinLayout.loot_spots(r)
		if two.size() != 2:
			fail("%s %d has %d loot spots, not 2" % [r.kind, r.id, two.size()])
		if all.filter(func(l): return l.get("ruin_id", -1) == r.id).size() != two.size():
			fail("the server's loot list doesn't hold %s %d's spots" % [r.kind, r.id])
		for l in two:
			if absf(l.pos.y - Terrain.height(l.pos.x, l.pos.z)) > 0.01 or int(Ruins.at(l.pos).get("id", -1)) != int(r.id):
				fail("%s %d: a %s is off its pad or the ground at %s" % [r.kind, r.id, l.kind, l.pos])
	if WorldGen.gen_version() >= WorldGen.ISLAND_FINDS and finds == 0:
		fail("a version 4 island without small finds")
	stat("finds", finds)
