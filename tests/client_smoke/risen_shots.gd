extends SceneTree
## The risen dead on a real client at night (not a test: it never fails, it only draws and logs).
## Logs in, then "/gloam risen" (one of the battlefield's fallen, Gloam.get_up, first seen lying)
## and "/gloam feeding" (a feeding ground's pack), photographing each from its first frame on.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path game \
##     -s tests/client_smoke/risen_shots.gd -- --shots=/abs/dir --name=X --password=Y \
##     --address=127.0.0.1:PORT --autoconnect

var shots := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.substr(8)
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


func _run() -> void:
	var c: Node = null
	for i in 3000:
		c = _client()
		if c != null and "logged_in" in c and c.logged_in and c.avatars.has(c.my_id):
			break
		await process_frame
	await create_timer(4.0).timeout
	await _save("risen-0-before.png")
	var v: ZombaiView = c.zombai
	c._on_chat_submitted("/gloam risen")
	# Every frame from the first one the walker is drawn: its state, time into the trip, and the
	# figure's hips height (lying low, then up), for 3.5 s.
	var first := -1
	var shot := 0
	var t0 := 0.0
	var next_shot := 0.0
	for i in 4000:
		await process_frame
		var ids := v.ids()
		if ids.is_empty():
			continue
		var id := int(ids[0])
		var now := _now()
		if first < 0:
			first = id
			t0 = now
		var hips := _hips_y(c, id)
		print("[risen] t=%.2f state=%s since_trip=%.2f hips=%.3f" % [now - t0, v.state(id), v.since_trip(id, now), hips])
		if now - t0 >= next_shot:
			await _save("risen-%02d-t%.1f.png" % [shot, now - t0])
			shot += 1
			next_shot += 0.35
		if now - t0 > 3.6:
			break
	c._on_chat_submitted("/gloam rest")
	await create_timer(2.0).timeout
	c._on_chat_submitted("/gloam feeding")
	var seen := -1.0
	for i in 4000:
		await process_frame
		if v.ids().size() >= 2 and seen < 0.0:
			seen = _now()
			await _save("feeding-0-first.png")
		if seen > 0.0 and _now() - seen > 1.5:
			await _save("feeding-1-later.png")
			break
	for id in v.ids():
		print("[feeding] id=%d kind=%s state=%s" % [int(id), v.kind(int(id)), v.state(int(id))])
	quit(0)


func _hips_y(c: Node, id: int) -> float:
	var figs = c.zombai_figures
	var f: Dictionary = figs._figs.get(id, {})
	if f.is_empty():
		return NAN
	var sk: Skeleton3D = f.sk
	var b := sk.find_bone("Hips")
	if b < 0:
		return NAN
	return (sk.global_transform * sk.get_bone_global_pose(b)).origin.y - (f.node as Node3D).global_position.y


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(shots.path_join(name))
	print("[risen] saved ", name)
