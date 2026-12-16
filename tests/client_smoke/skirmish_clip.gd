extends SceneTree
## The night skirmish on a real client (Combat 6, for the owner; not a test: it never fails, it
## only films and logs). Logs in, stands in Spawn Meadow (inside Gloam.SAFE_RADIUS, so nothing
## rises on the camera), and films one night bot (`--follow=<bot name>`, a qa_night_walkers bot)
## from a chase camera over its shoulder while it meets walkers and sprinters: the haymakers, the
## let-in grab, the parries, blocks and dodges. Every frame goes to `--frames=<dir>` as a JPEG
## named by the milliseconds since filming began, so tools/skirmish_clip.py can play them back at
## their real pace; every block, parry, dodge, swing, grab and knock-down the client hears about
## the followed bot is logged as "[skirmish] t=<s> <what>", which is how the clip's best
## moments are found.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path game \
##     -s tests/client_smoke/skirmish_clip.gd -- --frames=/abs/dir --follow=BOT --secs=80 \
##     --name=X --password=Y --address=127.0.0.1:PORT --autoconnect
## tools/skirmish_clip.py runs the server, the bots and this together.

const BACK := 4.6 ## m behind the bot
const SIDE := 1.9 ## m off its right shoulder (a three-quarter view: the walker in front shows)
const UP := 2.1 ## m above its feet
const LOOK_AHEAD := 1.6 ## m in front of it at chest height: where the fight is
const EASE := 4.0 ## 1/s: how fast the camera catches up (no snaps when the bot turns)
const TURN_EASE := 2.0 ## 1/s: how fast the camera swings round to the bot's facing
const FIGHT_RANGE := 9.0 ## m: a walker this close to the bot is the fight the camera frames
const FIGHT_BACK := 4.0 ## m: the least the camera stands off the fight's line

var frames := ""
var follow := ""
var secs := 80.0
var cam: Camera3D
var t0 := 0.0
var _yaw := NAN
var _pos := Vector3.INF
var _look := Vector3.INF
var _id := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			frames = a.substr(9)
		elif a.begins_with("--follow="):
			follow = a.substr(9)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
	DirAccess.make_dir_recursive_absolute(frames)
	root.add_child(load("res://main.tscn").instantiate())
	_run.call_deferred()


func _client() -> Node:
	for n in root.get_children():
		var c := n.get_node_or_null("Role")
		if c != null:
			return c
	return null


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _log(what: String) -> void:
	print("[skirmish] t=%.2f %s" % [_now() - t0, what])


func _run() -> void:
	var c: Node = null
	for i in 6000:
		c = _client()
		if c != null and "logged_in" in c and c.logged_in and c.avatars.has(c.my_id):
			break
		await process_frame
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 400.0
	root.add_child(cam)
	t0 = _now()
	_log("logged in")
	_hear(c)
	# Wait for the bot to be in view (it logs in after us and walks out to its post).
	while _id < 0 and _now() - t0 < 180.0:
		for id in c.avatars:
			if str(c.avatars[id].get("name", "")) == follow:
				_id = int(id)
		await process_frame
	if _id < 0:
		push_warning("skirmish: %s never came into view" % follow)
		quit(1)
		return
	_log("following %s (peer %d)" % [follow, _id])
	t0 = _now()
	cam.make_current()
	_hide_words(c)
	var n := 0
	var last := _now()
	while _now() - t0 < secs:
		await process_frame
		var now := _now()
		if n % 10 == 0:
			_hide_words(c)
		_aim(c, minf(now - last, 0.25))
		last = now
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(frames.path_join("%07d.jpg" % int((now - t0) * 1000.0)), 0.9)
		n += 1
		if n % 50 == 0:
			_log("frame %d, %.1f fps, walkers in view %d" % [n, n / maxf(now - t0, 0.01), c.zombai.ids().size()])
	_log("done: %d frames" % n)
	quit(0)


## The camera: with a walker within FIGHT_RANGE of the bot, side-on to the line between them,
## far enough back to hold both (the reach, the grab and the dodge read best from the side); with
## none, behind and to the right of the bot. Always eased, never snapped, and it keeps to the side
## it is already on so the view doesn't flip across the fight.
func _aim(c: Node, dt: float) -> void:
	_find(c)
	if not c.avatars.has(_id):
		return
	var a: Dictionary = c.avatars[_id]
	var node := a.node as Node3D
	var at := node.global_position
	var yaw := float(a.get("yaw", node.rotation.y))
	if is_nan(_yaw):
		_yaw = yaw
	_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-TURN_EASE * dt))
	var fwd := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var want := at - fwd * BACK + right * SIDE + Vector3.UP * UP
	var look := at + fwd * LOOK_AHEAD + Vector3.UP * 1.1
	var foe := _nearest_walker(c, at)
	if foe != Vector3.INF:
		var mid := (at + foe) * 0.5
		var line := Vector3(foe.x - at.x, 0.0, foe.z - at.z)
		var side := Vector3(-line.z, 0.0, line.x).normalized()
		if _pos != Vector3.INF and side.dot(_pos - mid) < 0.0:
			side = -side
		var back := maxf(FIGHT_BACK, line.length() * 0.9 + 2.0)
		want = mid + side * back - line.normalized() * 1.2 + Vector3.UP * UP
		look = mid + Vector3.UP * 1.0
	_pos = want if _pos == Vector3.INF else _pos.lerp(want, 1.0 - exp(-EASE * dt))
	_look = look if _look == Vector3.INF else _look.lerp(look, 1.0 - exp(-EASE * dt))
	cam.global_position = _pos
	cam.look_at(_look, Vector3.UP)


## The followed bot's peer id, found again by name (a bot logs out and back in mid-run).
func _find(c: Node) -> void:
	if c.avatars.has(_id) and str(c.avatars[_id].get("name", "")) == follow:
		return
	for id in c.avatars:
		if str(c.avatars[id].get("name", "")) == follow:
			_id = int(id)
			_log("following %s again (peer %d)" % [follow, _id])
			return


func _nearest_walker(c: Node, at: Vector3) -> Vector3:
	var v: ZombaiView = c.zombai
	var now: float = c._now()
	var best := Vector3.INF
	var best_d := FIGHT_RANGE
	for id in v.ids():
		var p := v.position(int(id), now)
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best


## No words on screen (owner direction 10): the HUD, chat and name tags are hidden in the clip.
func _hide_words(c: Node) -> void:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for tag in root.find_children("*", "Label3D", true, false):
		(tag as Label3D).visible = false


## Logs what the client hears about the followed bot, so the clip's moments can be found.
func _hear(c: Node) -> void:
	var net: Node = c.net
	net.block_changed.connect(func(peer: int, raised: bool, blocked: float, reason: String) -> void:
		if peer == _id:
			if blocked > 0.0:
				_log("guard took a grab: %s (%.1f blocked)" % ["PARRY" if reason == "parry" else "BLOCK" if reason == "" else reason.to_upper(), blocked])
			else:
				_log("guard %s" % ("up" if raised else "down")))
	net.dodged.connect(func(peer: int, _yaw2: float, seconds: float, reason: String) -> void:
		if peer == _id:
			_log("DODGE (%.2f s%s)" % [seconds, "" if reason == "" else ", " + reason]))
	net.swing_begun.connect(func(peer: int, weapon: String, kind: String, _s: float) -> void:
		if peer == _id:
			_log("swing %s %s" % [kind, weapon]))
	net.gloam_struck.connect(func(peer: int, kind: String, ids: Array, downed: Array) -> void:
		if peer == _id and not ids.is_empty():
			_log("struck %s %s, downed %s" % [kind, str(ids), str(downed)]))
	net.system_message.connect(func(text: String) -> void:
		_log("system: %s" % text))
	net.gloam_changed.connect(func(_e: PackedFloat32Array) -> void:
		_note_walkers(c))


var _seen_kinds := {}


func _note_walkers(c: Node) -> void:
	var v: ZombaiView = c.zombai
	for id in v.ids():
		var k := "%d:%s" % [int(id), v.state(int(id))]
		if not _seen_kinds.has(k):
			_seen_kinds[k] = true
			_log("walker %d (%s) %s" % [int(id), v.kind(int(id)), v.state(int(id))])
