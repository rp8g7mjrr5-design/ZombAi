extends TestCase
## Gameplay: the hut lived in (the bot test's build bot, gameplay_build steps 6c to 6e). /raise
## bedroll lays the bedroll inside the hut on its floor, so a knock-down brings you to under your
## own roof, at the hearth while your brazier burns behind the back wall, and you mend there at
## the hearth's rate. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")
const RAISED := ["foundation", "wall", "doorway", "floor", "claim", "brazier", "feed", "bedroll"]


func _clear() -> void:
	BuildPieces.publish([])
	Benches.publish([])
	WorldGen.reset()


## A server with Fern logged in, standing where the bot's whole camp goes up: the bench, a hut's
## first cell, the claim, a fed brazier and the bedroll, all through /raise. {} if no spot did.
func _camp(srv: Node) -> Dictionary:
	var d: TestCase = Doors.new()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	for r in 40:
		var a := float(r) * 2.4
		var q := Vector2(cos(a), sin(a)) * (45.0 + r * 1.5)
		srv.pieces = BuildPieces.new_state()
		srv.benches = Benches.new_state()
		srv.campfires = Campfires.new_state()
		srv._pieces_changed()
		ch.x = q.x
		ch.z = q.y
		ch.y = Terrain.height(q.x, q.y)
		srv.sessions[1].yaw = 0.0
		var ok: bool = str(srv.bench_command(1)).begins_with("A workbench stands")
		for k in RAISED:
			var line: String = srv.raise_command(1, k)
			ok = ok and (line.begins_with("You raise a ") or line.begins_with("You feed the brazier"))
		if ok:
			return ch
	check(false, "found a spot for the whole camp")
	return {}


func _server() -> Node:
	WorldGen.reset()
	var store := JsonStore.new()
	store.path = "user://test_hut_lived_in_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	return srv


func _mine(srv: Node, kind: String) -> Dictionary:
	for pid in srv.pieces.pieces:
		var p: Dictionary = srv.pieces.pieces[pid]
		if str(p.kind) == kind and str(p.owner) == "fern":
			return p
	return {}


func test_the_bedroll_lies_in_the_hut_on_its_floor() -> void:
	var srv: Node = _server()
	var ch: Dictionary = _camp(srv)
	if ch.is_empty():
		srv.free()
		_clear()
		return
	var found := _mine(srv, "foundation")
	var bed := _mine(srv, "bedroll")
	var base := BuildPieces.base_of(srv.pieces, "Fern")
	var mid := BuildPieces.centre(base, found)
	var at := BuildPieces.centre(base, bed)
	check(at.distance_to(mid) < BuildPieces.CELL * 0.5 - BuildPieces.BEDROLL_HALF.x, "inside the hut's cell (%.2f m from its middle)" % at.distance_to(mid))
	check(absf(float(bed.y) - float(found.y)) < 0.01, "on the floor, not sunk in it (%.2f, the floor at %.2f)" % [float(bed.y), float(found.y)])
	var back := BuildPieces.centre(base, _mine(srv, "wall"))
	var door := BuildPieces.centre(base, _mine(srv, "doorway"))
	check(at.distance_to(back) < at.distance_to(door), "towards the back wall, away from the way in")
	var spot := BuildPieces.bedroll_spot(srv.pieces, "Fern")
	check(Shelter.roofed(spot), "under the hut's floor above")
	srv.free()
	_clear()


func test_knocked_down_you_come_to_at_your_hearth_and_mend_there() -> void:
	var srv: Node = _server()
	var ch: Dictionary = _camp(srv)
	if ch.is_empty():
		srv.free()
		_clear()
		return
	ch.x += 30.0 # knocked down out in the field
	ch.y = Terrain.height(ch.x, ch.z)
	srv.knock_down(1)
	var spot := BuildPieces.bedroll_spot(srv.pieces, "Fern")
	check(CharacterData.position(ch).distance_to(spot) < 0.01, "came to on the bedroll")
	check_eq(srv.raise_command(1, "shelter"), "Shelter here: %d" % Shelter.HEARTH, "at the hearth: the brazier behind the wall warms the bed")
	# Wounded, out of the fight: twice as fast as under a bare roof (the bot's 6e reads this off /vitals).
	var mend := func(seconds: float) -> float:
		var v: Dictionary = srv.vitals_of(1)
		v.hp = 60.0
		v.hit_at = -INF
		var n := int(seconds / GameConfig.TICK_DT)
		for i in n:
			srv.test_now += GameConfig.TICK_DT
			srv._tick_vitals(srv.test_now)
		return float(v.hp) - 60.0
	var at_hearth: float = mend.call(6.0)
	srv.campfires = Campfires.new_state() # the brazier burns out
	check_eq(srv.shelter_of(1), Shelter.ROOF, "a cold hut is still a roof")
	var under_roof: float = mend.call(6.0)
	check(under_roof > 2.0 and under_roof < 4.0, "under the roof: about 3 hp in 6 s (%.2f)" % under_roof)
	check(absf(at_hearth - 2.0 * under_roof) < 0.3, "at the hearth twice that (%.2f)" % at_hearth)
	# The bot's split between the two.
	var bot: GDScript = load("res://tests/bot_test/behaviours/gameplay_build.gd")
	var split: float = bot.get_script_constant_map().MEND_SPLIT
	check(under_roof / 6.0 < split and at_hearth / 6.0 > split, "the bot's MEND_SPLIT %.2f tells them apart" % split)
	srv.free()
	_clear()
