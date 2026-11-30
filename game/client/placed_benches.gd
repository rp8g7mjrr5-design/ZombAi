class_name PlacedBenches
extends Node3D
## The workbenches players set down (Benches, s2c_benches from protocol v15), drawn as the
## same bench that stands at Spawn Meadow (Workbench.build at each spot). The client keeps
## Benches.placed in step with the list, so the "[E] Use Workbench" prompt, the craft window
## and the pack's "At a workbench" recipes light up at any of them, exactly as on the server.
##
## A bench is built when it first appears and freed when it leaves the list (a player moved
## theirs); nothing is rebuilt while it stays. Placed benches keep their lantern light off
## (the glass still glows with the meadow lanterns' shared material), so a field of camps
## costs no extra lights (art bible section 7).

const NODE_NAME := "PlacedBenches"

var _by_id := {} ## bench id -> its Workbench node


func _init() -> void:
	name = NODE_NAME


## Make the drawn benches match `benches` ([{id, pos, rot}], Benches.from_wire) and publish
## them for Crafting.near_bench. Returns how many benches were built this call.
func sync(benches: Array) -> int:
	Benches.publish(benches)
	var keep := {}
	var built := 0
	for b in benches:
		var id := int(b.id)
		keep[id] = true
		if _by_id.has(id):
			continue
		var node := Workbench.build({"pos": b.pos, "rot": float(b.rot)})
		node.name = "Bench%d" % id
		add_child(node)
		_by_id[id] = node
		built += 1
	for id in _by_id.keys():
		if not keep.has(id):
			(_by_id[id] as Node).queue_free()
			_by_id.erase(id)
	return built


func count() -> int:
	return _by_id.size()


## The drawn bench whose reach (Crafting.BENCH_RANGE) `pos` is in, or null.
func node_near(pos: Vector3) -> Node3D:
	var b := Benches.nearest(pos, Crafting.BENCH_RANGE)
	if b.is_empty():
		return null
	return _by_id.get(int(b.id), null)


## Highlights the bench you can use (`on`) and turns every other one off.
func set_highlight(pos: Vector3, on: bool) -> void:
	var lit := node_near(pos) if on else null
	for id in _by_id:
		Workbench.set_highlight(_by_id[id], _by_id[id] == lit)
