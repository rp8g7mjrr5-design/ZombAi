extends TestCase
## Client compass strip: headings follow the camera, other players land on the right side
## of the strip (or pinned to the edge you should turn to), dots fade with distance, and the
## Spawn Meadow marker points home.

const ClientScript := preload("res://client/client.gd")


## A camera yaw that looks along compass heading `h` (the inverse of CompassStrip.heading).
func _yaw_for(h: float) -> float:
	return -h


func test_heading_matches_the_camera_forward() -> void:
	# The client's camera looks along (-sin(yaw), 0, -cos(yaw)). That direction's bearing
	# must be the heading, for every yaw.
	for i in 36:
		var yaw := i * TAU / 36.0 - PI
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		var h := CompassStrip.heading(yaw)
		check(absf(CompassStrip.relative(h, CompassStrip.bearing(Vector3.ZERO, fwd))) < 0.0001, "yaw %.2f: heading %.3f" % [yaw, h])
	check_near(CompassStrip.heading(0.0), 0.0, 0.0001, "yaw 0 looks north (-Z)")
	check_near(CompassStrip.bearing(Vector3.ZERO, Vector3(10, 0, 0)), PI / 2.0, 0.0001, "+X is east")
	check_near(CompassStrip.bearing(Vector3.ZERO, Vector3(0, 0, 10)), PI, 0.0001, "+Z is south")
	check_near(CompassStrip.bearing(Vector3.ZERO, Vector3(-10, 5, 0)), PI * 1.5, 0.0001, "-X is west, height ignored")


func test_cardinals_on_the_strip() -> void:
	var w := CompassStrip.WIDTH
	var marks := CompassStrip.cardinal_marks(_yaw_for(0.0), w)
	var by := {}
	for m in marks:
		by[m.letter] = m.x
	check_near(by.get("N", -1.0), w * 0.5, 0.01, "looking north: N in the middle")
	check_near(by.get("E", -1.0), w, 0.01, "E at the right edge")
	check_near(by.get("W", -1.0), 0.0, 0.01, "W at the left edge")
	check(not by.has("S"), "S is behind you")
	var east := CompassStrip.cardinal_marks(_yaw_for(PI / 2.0), w)
	var e := {}
	for m in east:
		e[m.letter] = m.x
	check_near(e.get("E", -1.0), w * 0.5, 0.01, "looking east: E in the middle")
	check_near(e.get("S", -1.0), w, 0.01, "S on the right when facing east")


func test_players_left_right_and_behind() -> void:
	var w := CompassStrip.WIDTH
	var me := Vector3(50, 3, 50)
	var yaw := _yaw_for(0.0) # facing north (-Z)
	var others := [
		me + Vector3(0, 0, -20), # straight ahead
		me + Vector3(-20, 0, -20), # ahead-left (45 degrees)
		me + Vector3(20, 0, 0), # due right (90 degrees, still on the strip's edge)
		me + Vector3(-5, 0, 30), # behind, slightly left
		me + Vector3(0.1, 0, 0.1), # standing on you: no direction, skipped
	]
	var marks := CompassStrip.player_marks(yaw, me, others, w)
	check_eq(marks.size(), 4, "one mark per other player, minus the one on top of you")
	check_near(marks[0].x, w * 0.5, 0.01, "ahead is centred")
	check_eq(marks[0].edge, false, "ahead is on the strip")
	check_near(marks[1].x, w * 0.25, 0.01, "45 degrees left is a quarter in")
	check_eq(marks[2].edge, false, "exactly 90 degrees is still on the strip")
	check_near(marks[2].x, w, 0.01, "90 degrees right is at the right edge")
	check_eq(marks[3].edge, true, "behind is pinned to an edge")
	check_eq(marks[3].side, -1, "behind-left points you left")
	check_near(marks[3].x, 0.0, 0.01, "pinned to the left edge")
	for m in marks:
		check(m.x >= 0.0 and m.x <= w, "every mark lies on the strip")


func test_dots_fade_with_distance() -> void:
	check_near(CompassStrip.distance_alpha(5.0), 1.0, 0.0001, "close is opaque")
	check_near(CompassStrip.distance_alpha(CompassStrip.NEAR_DISTANCE), 1.0, 0.0001, "near edge opaque")
	check_near(CompassStrip.distance_alpha(1000.0), CompassStrip.FAR_ALPHA, 0.0001, "far is faint, never gone")
	check_near(CompassStrip.edge_fade(0.0), 0.0, 0.0001, "letters vanish at the left end")
	check_near(CompassStrip.edge_fade(CompassStrip.WIDTH), 0.0, 0.0001, "and at the right end")
	check_near(CompassStrip.edge_fade(CompassStrip.WIDTH * 0.5), 1.0, 0.0001, "solid in the middle")
	var mid := CompassStrip.distance_alpha((CompassStrip.NEAR_DISTANCE + CompassStrip.FAR_DISTANCE) * 0.5)
	check(mid < 1.0 and mid > CompassStrip.FAR_ALPHA, "fades in between, got %.3f" % mid)


func test_home_marker_points_to_the_meadow() -> void:
	var w := CompassStrip.WIDTH
	check(CompassStrip.home_mark(0.0, Vector3(3, 0, -4), w).is_empty(), "no home marker inside the meadow")
	# Standing 100 m east of spawn and looking west: home is dead ahead.
	var h := CompassStrip.home_mark(_yaw_for(PI * 1.5), Vector3(100, 2, 0), w)
	check_near(h.x, w * 0.5, 0.01, "home ahead")
	check_eq(h.edge, false, "home on the strip")
	check_near(h.distance, 100.0, 0.01, "home distance")
	# Looking east instead: home is behind, pinned to an edge.
	var back := CompassStrip.home_mark(_yaw_for(PI / 2.0), Vector3(100, 2, 0), w)
	check_eq(back.edge, true, "home behind you is pinned")


func test_client_feeds_other_players_only() -> void:
	var c = ClientScript.new()
	c.my_id = 7
	var mine := Node3D.new()
	mine.position = Vector3(1, 2, 3)
	var placed := Node3D.new()
	placed.position = Vector3(10, 2, -5)
	var unplaced := Node3D.new()
	unplaced.position = Vector3(0, -100, 0) # joined, no snapshot yet
	c.avatars = {7: {"node": mine}, 8: {"node": placed}, 9: {"node": unplaced}}
	var got: Array = c.other_positions()
	check_eq(got.size(), 1, "only placed other players")
	check_eq(got[0], Vector3(10, 2, -5), "the other player's position")
	var strip := CompassStrip.new()
	strip.setup(Theme.new())
	strip.feed(0.0, mine.position, got)
	check_eq(strip._marks.size(), 1, "strip got one mark")
	check(strip.due(0.0), "first frame is due")
	check(not strip.due(0.01), "throttled after")
	strip.free()
	mine.free()
	placed.free()
	unplaced.free()
	c.free()


func test_a_herd_in_view_is_one_mark() -> void:
	# Looking north (yaw 0): a herd of three 60 m ahead, a lone grazer 80 m east (off to the
	# right but on the strip), one behind you, and one right next to you.
	var herd := [Vector3(-4, 0, -60), Vector3(0, 0, -62), Vector3(5, 0, -58), Vector3(80, 0, 0), Vector3(0, 0, 70), Vector3(3, 0, 2)]
	var marks := CompassStrip.herd_marks(0.0, Vector3.ZERO, herd)
	check_eq(marks.size(), 2, "the herd ahead and the lone one east; none behind, none on top of you: %s" % [marks])
	check_eq(int(marks[0].count), 3, "three grazers, one mark")
	check(absf(float(marks[0].x) - CompassStrip.WIDTH * 0.5) < 6.0, "dead ahead sits mid-strip")
	check(float(marks[1].x) > CompassStrip.WIDTH * 0.9, "east is at the right end when you face north")
	check(float(marks[0].alpha) > float(CompassStrip.herd_marks(0.0, Vector3.ZERO, [Vector3(0, 0, -190)])[0].alpha), "a far herd is fainter")
	check(CompassStrip.herd_marks(0.0, Vector3.ZERO, []).is_empty(), "no grazers, no marks")


func test_client_feeds_the_herd_to_the_strip() -> void:
	var c = ClientScript.new()
	c.herd.feed(PackedFloat32Array([1.0, 0.0, -60.0, 0.0, 0.0, 2.0, 3.0, -61.0, 0.0, 0.0]), c._now())
	var got: Array = c.herd_positions()
	check_eq(got.size(), 2, "every grazer in view")
	var strip := CompassStrip.new()
	strip.setup(Theme.new())
	strip.feed(0.0, Vector3.ZERO, [], got)
	check_eq(strip._herd_marks.size(), 1, "two grazers side by side are one herd mark")
	strip.free()
	c.free()


## Drums on the strip (follow-up from the drum on the map): a ring toward each drum that beat
## lately, ember for yours; a chevron when it is behind you; none when you stand at it or it
## is far off; fading as the beat ages.
func test_a_drum_that_beat_shows_on_the_strip() -> void:
	var me := Vector3(0, 0, 0)
	var ahead := {"pos": Vector3(0, 0, -50), "age": 1.0, "mine": true} # north, and we face north
	var behind := {"pos": Vector3(0, 0, 60), "age": 1.0, "mine": false}
	var here := {"pos": Vector3(3, 0, 0), "age": 1.0, "mine": true}
	var far := {"pos": Vector3(0, 0, -(CompassStrip.DRUM_FAR + 10.0)), "age": 1.0, "mine": true}
	var marks := CompassStrip.drum_marks(0.0, me, [ahead, behind, here, far])
	check_eq(marks.size(), 2, "ahead and behind; not the one you stand at, nor the far one")
	check(not bool(marks[0].edge) and absf(float(marks[0].x) - CompassStrip.WIDTH * 0.5) < 1.0, "dead ahead, mid-strip")
	check(bool(marks[0].mine), "yours")
	check(bool(marks[1].edge), "behind you: a chevron at the edge")
	var old := CompassStrip.drum_marks(0.0, me, [{"pos": ahead.pos, "age": MapWindow.DRUM_HOLD - 1.0, "mine": true}])
	check(float(old[0].alpha) < float(marks[0].alpha), "an old beat is fainter")
	check(float(old[0].alpha) >= 0.35, "but still seen while held")
	# Fed from what BuiltPieces heard (MapWindow.drum_beats).
	MapWindow.drum_beats.clear()
	MapWindow.heard_drum(7, Vector3(0, 0, -50), true, MapWindow.clock())
	var strip := CompassStrip.new()
	strip.feed(0.0, me, [])
	check_eq(strip._drum_marks.size(), 1, "the strip reads the beats the map keeps")
	strip.free()
	MapWindow.drum_beats.clear()


## Your camp on the strip: a square toward your own boundary stone while you're off your land,
## none on it, none behind you, none with no stone, none for someone else's.
func test_your_camp_shows_on_the_strip() -> void:
	var w := CompassStrip.WIDTH
	var stone := Vector3(200, 3, 0)
	var me := Vector3(100, 2, 0)
	var ahead := CompassStrip.camp_mark(_yaw_for(PI / 2.0), me, stone, 30.0, w)
	check_near(float(ahead.x), w * 0.5, 0.01, "looking east: your camp dead ahead")
	check_near(float(ahead.distance), 100.0, 0.01, "100 m off")
	check(CompassStrip.camp_mark(_yaw_for(PI * 1.5), me, stone, 30.0, w).is_empty(), "behind you: no mark (turn and it comes in)")
	check(CompassStrip.camp_mark(_yaw_for(PI / 2.0), Vector3(180, 2, 0), stone, 30.0, w).is_empty(), "on your own land: none")
	check(CompassStrip.camp_mark(_yaw_for(PI / 2.0), me, Vector3(NAN, NAN, NAN), 0.0, w).is_empty(), "no stone: none")
	# Fed from the pieces list: your own stone only.
	var theirs := {"id": 1, "kind": "claim", "pos": Vector3(0, 0, -100), "turn": 0.0, "legs": 0.0, "mine": false}
	var mine := {"id": 2, "kind": "claim", "pos": Vector3(0, 0, -200), "turn": 0.0, "legs": 2.0, "mine": true}
	BuildPieces.publish([theirs])
	var strip := CompassStrip.new()
	strip.feed(0.0, Vector3.ZERO, [])
	check(strip._camp.is_empty(), "someone else's stone: no mark")
	BuildPieces.publish([theirs, mine])
	check_near(float(CompassStrip.my_stone(BuildPieces.placed)[1]), BuildPieces.CLAIM_RADIUS + 2.0, 0.01, "its claim as grown")
	strip.feed(0.0, Vector3.ZERO, [])
	check(not strip._camp.is_empty(), "yours: a mark")
	strip.free()
	BuildPieces.publish([])
