extends TestCase
## Basics 3, the login's pass over every resource node (follow-up from #713): the client calls
## `NodeProps.set_depleted` for every node at login (about 4,000 on the island), live ones too,
## and each call rewrote the node's parts, refreshed its effects and asked the motes. Now the
## same state again is a no-op, so the pass only touches the few nodes that are empty. The look
## is still right: a node felled in an earlier session comes back live, an empty one goes down.


func _world() -> Node3D:
	var world := Node3D.new()
	world.add_child(NodeProps.build())
	world.add_child(Motes.build())
	return world


func _first(kind: String) -> Dictionary:
	for n in ResourceNodes.all():
		if n.kind == kind:
			return n
	return {}


## The client's login pass (`_on_nodes_depleted`), without the client.
func _login(root: Node3D, dead_ids: Array) -> void:
	var dead := {}
	for id in dead_ids:
		dead[int(id)] = true
	for n in ResourceNodes.all():
		NodeProps.set_depleted(root, int(n.id), dead.has(int(n.id)))


func _first_live_part(root: Node3D, id: int) -> Array:
	var slot: Dictionary = NodeLayoutPack.slot(root.get_meta("layout"), id)
	return slot.live[0]


func test_the_same_state_again_touches_nothing() -> void:
	var world := _world()
	var root := world.get_node("ResourceNodes") as Node3D
	var ash := _first("ash")
	var e := _first_live_part(root, int(ash.id))
	# A mark no rewrite would keep: one of the live node's parts recorded as hidden. (The
	# dummy renderer keeps no instance transforms, so the record is what a test can read.)
	var hidden: Dictionary = root.get_meta("hidden")
	var h: PackedByteArray = hidden[e[0]]
	h[e[1]] = 1
	hidden[e[0]] = h
	check(NodeProps.set_depleted(root, int(ash.id), false), "a known node answers true")
	check_eq(int((root.get_meta("hidden")[e[0]] as PackedByteArray)[e[1]]), 1, "a live node told it's live is left as it is")
	# ...while a real change still goes through and writes every part.
	check(NodeProps.set_depleted(root, int(ash.id), true), "felled")
	check(NodeProps.set_depleted(root, int(ash.id), false), "and back")
	check_eq(int((root.get_meta("hidden")[e[0]] as PackedByteArray)[e[1]]), 0, "a real change rewrites the part")
	check(not NodeProps.set_depleted(root, -7, false), "an unknown id is still false")
	world.free()


func test_the_login_pass_still_shows_the_right_look() -> void:
	var world := _world()
	var root := world.get_node("ResourceNodes") as Node3D
	var ash := _first("ash")
	var pine := _first("pine")
	# An earlier session: both felled.
	NodeProps.set_depleted(root, int(ash.id), true)
	NodeProps.set_depleted(root, int(pine.id), true)
	check(Motes.is_dark(world, int(ash.id)), "the felled ash's sparks went out")
	# Logging in again: only the pine is still down.
	_login(root, [pine.id])
	var dead: Dictionary = root.get_meta("depleted")
	check(not dead.has(int(ash.id)), "the ash grew back")
	check(dead.has(int(pine.id)), "the pine is still a stump")
	check_eq(dead.size(), 1, "nothing else is down")
	check(not Motes.is_dark(world, int(ash.id)), "the ash breathes sparks again")
	var hidden: Dictionary = root.get_meta("hidden")
	var live := _first_live_part(root, int(ash.id))
	check_eq(int((hidden[live[0]] as PackedByteArray)[live[1]]), 0, "the ash's live parts show")
	var stump: Array = NodeLayoutPack.slot(root.get_meta("layout"), int(pine.id)).depleted
	if not stump.is_empty():
		check_eq(int((hidden[stump[0][0]] as PackedByteArray)[stump[0][1]]), 0, "the pine's stump shows")
	var pine_live := _first_live_part(root, int(pine.id))
	check_eq(int((hidden[pine_live[0]] as PackedByteArray)[pine_live[1]]), 1, "the pine's live parts are hidden")
	world.free()


func test_a_login_with_everything_live_is_quick() -> void:
	var world := _world()
	var root := world.get_node("ResourceNodes") as Node3D
	var ids: Array = ResourceNodes.all().map(func(n): return int(n.id))
	# The old pass's work for a live node: rewrite its parts, refresh its effects, ask its motes.
	var old_way := func():
		var lay: Dictionary = root.get_meta("layout")
		for id in ids:
			var slot: Dictionary = NodeLayoutPack.slot(lay, id)
			NodeProps._show(root, slot.live, true)
			NodeProps._show(root, slot.depleted, false)
			(root.get_node("Fx") as NodeFx).refresh(id)
			Motes.set_dark(world, id, false)
	var new_way := func(): _login(root, [])
	var new_us := time_us(new_way)
	var old_us := time_us(old_way)
	check_quicker(new_us, old_us, new_way, old_way, "a login pass over %d live nodes" % ids.size())
	check_eq((root.get_meta("depleted") as Dictionary).size(), 0, "all still live")
	world.free()
