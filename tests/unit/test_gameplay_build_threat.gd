extends TestCase
## Gameplay: base threat (vision, "Base threat"; the building plan's "threat and night rounds at
## your walls"). A camp's size, light and stored wealth score how much it draws the dead; when a
## night wave arrives, an owner at home gets that many more Zombai rising at the claim's edge and
## walking in at the stone. On Ashgrove; puts lists back.

const ServerScript := preload("res://server/server.gd")
const Claim := preload("res://tests/unit/test_gameplay_build_claim.gd")
const Doors := preload("res://tests/unit/test_gameplay_build_doors.gd")


func _clear() -> void:
	BuildPieces.publish([])
	BuildPieces.wards = []
	BuildPieces.din = {}
	Benches.publish([])
	WorldGen.reset()


func test_hammering_draws_them_for_a_while() -> void:
	_clear()
	var st := BuildPieces.new_state()
	st.pieces[1] = {"id": 1, "owner": "fern", "kind": "wall", "items": {}}
	check_eq(BuildPieces.threat(st, "Fern", [], 100.0), 1, "a quiet camp")
	for i in 3:
		BuildPieces.hammered("Fern", 100.0 + i)
	check_eq(BuildPieces.threat(st, "Fern", [], 103.0), 4, "a point a hammer blow")
	check_eq(BuildPieces.threat(st, "Fern"), 1, "no clock, no din (the plain score)")
	check_eq(BuildPieces.threat(st, "Ash", [], 103.0), 0, "only your own hammering")
	check_eq(BuildPieces.threat(st, "Fern", [], 102.0 + BuildPieces.THREAT_NOISE_SECONDS + 0.5), 1 + 0, "it dies away")
	for i in 40:
		BuildPieces.hammered("fern", 500.0)
	check_eq(BuildPieces.din_points("Fern", 500.0), BuildPieces.THREAT_NOISE_CAP, "never more than the cap")
	check(BuildPieces.din["fern"].size() <= 41, "old blows are dropped")
	BuildPieces.hammered("fern", 900.0)
	check_eq(BuildPieces.din["fern"].size(), 1, "and the list stays short")
	_clear()


func test_size_light_and_wealth_score_the_threat() -> void:
	var st := BuildPieces.new_state()
	check_eq(BuildPieces.threat(st, "Fern"), 0, "nothing built, nothing drawn")
	for i in 5:
		st.pieces[i + 1] = {"id": i + 1, "owner": "fern", "kind": "wall", "items": {}}
	st.pieces[6] = {"id": 6, "owner": "fern", "kind": "brazier", "items": {}}
	st.pieces[7] = {"id": 7, "owner": "fern", "kind": "chest", "items": {"stone": 25, "pine_wood": 15}}
	st.pieces[8] = {"id": 8, "owner": "ash", "kind": "wall", "items": {}}
	check_eq(BuildPieces.threat(st, "Fern"), 7 + 4, "a point a piece, one for every ten stored")
	check_eq(BuildPieces.threat(st, "Fern", [6]), 7 + 4 + BuildPieces.THREAT_LIGHT, "a lit fire draws them")
	check_eq(BuildPieces.threat(st, "Ash"), 1, "only your own")
	check_eq(BuildPieces.threat_tier(0), 0, "a camp of nothing draws nothing extra")
	check_eq(BuildPieces.threat_tier(BuildPieces.THREAT_STEPS[0]), 1, "a hut draws one")
	check_eq(BuildPieces.threat_tier(999), BuildPieces.THREAT_STEPS.size(), "never more than the steps")
	check(not BuildPieces.tolls(BuildPieces.TOLLING_THREAT - 1, 0.0), "a small camp never hears the bell")
	check(BuildPieces.tolls(BuildPieces.TOLLING_THREAT, 0.0) and not BuildPieces.tolls(999, 0.99), "a big one sometimes does")


func test_a_wave_comes_to_your_walls() -> void:
	WorldGen.reset()
	var c: TestCase = Claim.new()
	var d: TestCase = Doors.new()
	var store := JsonStore.new()
	store.path = "user://test_threat_%d/players.json" % Time.get_ticks_usec()
	store.open()
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.store = store
	srv.use_world(WorldGen.parse(""))
	srv.load_structures()
	var ch: Dictionary = d._login(srv, 1, "Fern")
	var at: Vector2 = c._open()
	ch.x = at.x
	ch.z = at.y
	ch.y = Terrain.height(at.x, at.y)
	srv.sessions[1].yaw = 0.0
	var b := Vector3(at.x + 6.0, 0.0, at.y)
	b.y = Terrain.height(b.x, b.z)
	Benches.restore_at(srv.benches, "Fern", b, 0.0)
	srv.give_item(1, BuildPieces.HAMMER, 1)
	for item in BuildPieces.COST.claim:
		srv.give_item(1, item, int(BuildPieces.COST.claim[item]))
	check(srv.build_request(1, "claim", at.x + 2.0, at.y, 0.0).ok, "a claim")
	check(BuildPieces.din_points("Fern", srv.now_seconds()) >= 1, "the hammering is heard")
	var stone: Dictionary = BuildPieces.claim_of(srv.pieces, "Fern")
	var wave := {"round": 1, "wave": true, "left": 60.0}
	check(srv._threat_rise(wave, 100.0, srv.gloam_players()).is_empty(), "a lone stone draws nothing extra")
	stone.items = {"stone": 10 * BuildPieces.THREAT_STEPS[1]} # a rich camp: two steps
	srv._threat_round = 0
	var risen: Array = srv._threat_rise(wave, 100.0, srv.gloam_players())
	check_eq(risen.size(), 2, "two more come for a camp that rich")
	for id in risen:
		var w := Gloam.get_by_id(srv.gloam, int(id))
		var d2 := Vector2(w.pos.x, w.pos.z).distance_to(stone.at as Vector2)
		check(absf(d2 - srv.THREAT_RING) < 0.5, "it rises at the claim's edge (%.1f m)" % d2)
		check_eq(str(w.state), "drawn", "and walks in")
		check(Vector2(w.target.x, w.target.z).distance_to(stone.at as Vector2) < 0.01, "at the stone")
	check(srv._threat_rise(wave, 101.0, srv.gloam_players()).is_empty(), "once a wave")
	check(srv._threat_rise({"round": 1, "wave": false, "left": 30.0}, 160.0, srv.gloam_players()).is_empty(), "not in the lull")
	var next: Array = srv._threat_rise({"round": 2, "wave": true, "left": 60.0}, 200.0, srv.gloam_players())
	check_eq(next.size(), 2, "and again the next wave")
	# Away from home, the camp doesn't call them.
	ch.x = at.x + srv.THREAT_HOME + 20.0
	check(srv._threat_rise({"round": 3, "wave": true, "left": 60.0}, 300.0, srv.gloam_players()).is_empty(), "not while you're away")
	check(srv.raise_command(1, "threat").begins_with("Threat: "), srv.raise_command(1, "threat"))
	# The Tolling: the bell tolls for the camp, and the next wave comes doubled and more, from
	# the side it tolled from.
	ch.x = at.x
	var line: String = srv.raise_command(1, "tolling")
	check(line.begins_with("A far bell tolls from the "), line)
	var toll: Dictionary = srv._tolling["fern"]
	var big: Array = srv._threat_rise({"round": 4, "wave": true, "left": 60.0}, 400.0, srv.gloam_players())
	check_eq(big.size(), BuildPieces.tolling_tier(2), "a Tolling wave: twice the threat's and one more")
	var side := Vector2(cos(float(toll.angle)), sin(float(toll.angle)))
	for id in big:
		var w := Gloam.get_by_id(srv.gloam, int(id))
		var off := (Vector2(w.pos.x, w.pos.z) - (stone.at as Vector2)).normalized()
		check(off.dot(side) > cos(srv.TOLLING_SPREAD) - 0.01, "from the side the bell tolled from")
	# A minute before dark the bell sounds again, nearer: once.
	var dusk_end := (WorldClock.NIGHT_START - WorldClock.START_FRACTION) * WorldClock.DAY_SECONDS
	srv._tolled_day = WorldClock.day_number(dusk_end - 30.0) # tonight's roll is done
	var soon := func() -> int: return srv.test_outbox.filter(func(m): return m[0] == 1 and m[1] == "s2c_system" and str(m[2][0]).begins_with("The bell again")).size()
	srv._tolling_check(dusk_end - srv.TOLLING_SOON - 30.0)
	check_eq(soon.call(), 0, "not yet")
	srv._tolling_check(dusk_end - 30.0)
	check_eq(soon.call(), 1, "a minute off: the bell again")
	srv._tolling_check(dusk_end - 20.0)
	check_eq(soon.call(), 1, "once")
	# Dawn clears it.
	srv._tolling_check(0.0) # world second 0 is sunrise
	check(srv._tolling.is_empty(), "gone by dawn")
	srv.free()
	_clear()
