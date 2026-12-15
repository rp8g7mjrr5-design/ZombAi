extends SceneTree
## Client smoke (scratch for the "only the brain" PR): logs in, raises a bound walker with
## /gloam and takes it apart with aimed haymakers (c2s_attack_aimed): an arm off, a leg off, the
## crawl, then a blow to the head. Photographs each.
##   xvfb-run godot --rendering-driver opengl3 --path game -s tests/client_smoke/brain_shots.gd -- \
##     --shots=/abs/dir --name=X --password=Y --address=127.0.0.1:PORT --autoconnect

var shots := ""
var c: Node = null


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
	root.add_child(load("res://main.tscn").instantiate())
	_run.call_deferred()


func _client() -> Node:
	for n in root.get_children():
		var r := n.get_node_or_null("Role")
		if r != null:
			return r
	return null


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _walker() -> int:
	var v: ZombaiView = c.zombai
	return -1 if v.ids().is_empty() else int(v.ids()[0])


## Swings a heavy at walker `id` with the reticle's line `h` m over its feet, `side` shoulder.
func _swing(id: int, h: float, side: float) -> void:
	var v: ZombaiView = c.zombai
	var me: Vector3 = c.prediction.position
	var p := v.position(id, _now())
	var yaw := atan2(p.x - me.x, p.z - me.z)
	var dist := Vector2(p.x - me.x, p.z - me.z).length()
	var pitch := atan2(p.y + h - (me.y + Gloam.AIM_PIVOT), dist)
	c.net.play.c2s_attack_aimed.rpc_id(1, "heavy", yaw, pitch, side)


func _wait_close(id: int, within: float) -> void:
	var t := 0.0
	while t < 15.0:
		var me: Vector3 = c.prediction.position
		var p: Vector3 = (c.zombai as ZombaiView).position(id, _now())
		if Vector2(p.x - me.x, p.z - me.z).length() <= within:
			return
		await process_frame
		t += root.get_process_delta_time()


func _run() -> void:
	for i in 900:
		c = _client()
		if c != null and "logged_in" in c and c.logged_in and c.avatars.has(c.my_id):
			break
		await process_frame
	await create_timer(2.5).timeout
	c._on_chat_submitted("/gloam")
	await create_timer(1.5).timeout
	var id := _walker()
	print("[brain] walker ", id)
	await _wait_close(id, 1.6)
	c.cam.yaw += 1.5 # look from the side, a little further out and down
	c.cam.distance = 5.0
	c.cam.pitch = -0.38
	await create_timer(0.5).timeout
	await _save("brain-0-whole.png")
	# An arm: chest height, the line out over the right shoulder.
	for i in 3:
		_swing(id, 1.1, 1.0)
		await create_timer(Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.05).timeout
		if (c.zombai as ZombaiView).limbs(id) != 0:
			break
	await create_timer(0.15).timeout
	await _save("brain-1-arm-off.png")
	await create_timer(0.8).timeout
	await _save("brain-2-arm-lying.png")
	# A leg: at its knees, straight on.
	await _wait_close(id, 1.4)
	for i in 3:
		_swing(id, 0.4, 0.0)
		await create_timer(Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.05).timeout
		if (c.zombai as ZombaiView).kind(id) == "crawler" or (c.zombai as ZombaiView).limbs(id) & 12 != 0:
			break
	await create_timer(0.2).timeout
	await _save("brain-3-leg-off.png")
	await create_timer(2.6).timeout
	await _save("brain-4-crawling.png")
	print("[brain] kind ", (c.zombai as ZombaiView).kind(id), " limbs ", (c.zombai as ZombaiView).limbs(id), " severs ", c.zombai_figures.severs)
	# The head: aimed down at it on the ground.
	await _wait_close(id, 1.3)
	for i in 4:
		if not (c.zombai as ZombaiView).has(id):
			break
		_swing(id, 0.15, 0.0)
		await create_timer(Weapons.swing_seconds(Weapons.FISTS, "heavy") + 0.05).timeout
	await create_timer(1.2).timeout
	await _save("brain-5-down.png")
	print("[brain] downs ", (c.zombai as ZombaiView).downs, " pieces ", c.zombai_figures.pieces())
	quit(0)


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(shots.path_join(name))
	print("[brain] saved ", name)
