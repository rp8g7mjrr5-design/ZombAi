class_name TerrainStream
extends Node3D
## The terrain, built in 64 m chunks around the camera so a 3 km island opens at once (owner,
## 2026-11-26: the island map; world backlog "a generated map that loads fast").
##
## A small world (Ashgrove's 512 m is 64 chunks) is built whole, the same way and in the same
## order as before. A bigger one builds only the chunks within NEAR of where you start before
## the first frame, then works out the rest on one background thread, nearest first, out to
## RANGE (the camera's 600 m far plane plus half a chunk diagonal), and drops chunks past DROP
## as you walk away. The thread only does maths (`TerrainMesh.chunk_arrays`); the main thread
## wraps at most PER_FRAME finished chunks a frame in meshes, which is cheap.
##
## A streamed island then joins the chunks BLOCK by BLOCK into one mesh each, as soon as all of a
## block's chunks stand: the same triangles in the same places, a quarter of the draw calls.
##
## Nothing here changes a height: every chunk is TerrainMesh.build_chunk's, wherever it is
## built (unit test compares).

const SPAN := TerrainMesh.CELL * TerrainMesh.CHUNK_CELLS ## 64 m
const NEAR := 160.0 ## metres around the start built before the first frame
const RANGE := 680.0 ## chunks whose centre is within this are kept built
const DROP := 820.0 ## chunks whose centre is past this are freed
const WHOLE_MAX := 144 ## worlds of this many chunks or fewer are built whole, up front
const PER_FRAME := 4 ## finished chunks put in the world per frame
const BLOCK := 2 ## a streamed world draws its ground in pieces of this many chunks a side (128 m)
const JOINS_PER_FRAME := 1 ## blocks joined per frame, so a landing's worth of them never shows as a hitch
const RETHINK := 0.25 ## seconds between looks at where the camera is

var streaming := false
var focus_override: Variant = null ## a Vector3 to stream around instead of the camera (tests)
var keep_arrays := false ## tests: keep each streamed chunk's arrays as meta "arrays"
var material: Material
var _n := 0 ## chunks per side
var _half := 0.0
var _chunks := {} ## Vector2i -> MeshInstance3D (its own, or its whole block's), main thread only
var _loose := {} ## Vector2i -> surface arrays of a chunk not yet joined into its block, main thread only
var _ready_blocks := {} ## Vector2i block -> true: every chunk stands, waiting to be joined, main thread only
var _wanted := {} ## Vector2i -> true: queued or being built, main thread only
var _think := 0.0

var _thread: Thread
var _mutex := Mutex.new()
var _sem := Semaphore.new()
var _queue: Array = [] ## Vector2i nearest first (under _mutex)
var _finished: Array = [] ## [Vector2i, arrays] (under _mutex)
var _stop := false
var _working := false ## the thread is on a chunk (under _mutex)


## The terrain node for the configured world, named "Terrain" as before. `start` is where the
## first chunks go (the spawn point unless told otherwise).
static func make(start: Variant = null) -> TerrainStream:
	var t := TerrainStream.new()
	t.name = "Terrain"
	t.material = TerrainMesh.material()
	t._half = WorldGen.half_size()
	t._n = int(ceil(WorldGen.size_m() / SPAN))
	# The chunks built here, together, share the heights along their edges (about a quarter
	# fewer to work out), so the start costs a landing less; the ground is the same as one
	# chunk at a time (test_client_terrain_build).
	var shared := {}
	if t._n * t._n <= WHOLE_MAX:
		var z := -t._half
		while z < t._half:
			var x := -t._half
			while x < t._half:
				t._add_built(Vector2i(int(round((x + t._half) / SPAN)), int(round((z + t._half) / SPAN))), shared)
				x += SPAN
			z += SPAN
		return t
	t.streaming = true
	# A return landing (Basics 3): the chunks round the spawn point come back finished from the
	# island file (`world_plan`, about 0.2 s of heights and ground colours a landing), the very
	# arrays this would work out. Any other start, or no plan for this world, works them out.
	if start == null and plan_fits(_start_plan):
		var cells: Array = _start_plan.cells
		for i in cells.size():
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _start_plan.arrays[i])
			t._add(cells[i], mesh)
			t._hold(cells[i], _start_plan.arrays[i])
		return t
	var at: Vector3 = start if start is Vector3 else WorldGen.spawn_point()
	for c in t.cells_within(at, NEAR):
		t._add_built(c, shared)
	return t


## The start's chunks for the world in force, finished (WorldCache keeps them in the island file):
## `{config, cells, arrays}`, the chunks within NEAR of the spawn point nearest first and each
## one's surface arrays, worked out together the way `make` does (sharing their edge heights),
## so `make()` draws the very same ground from them. Empty cells for a world built whole.
static var _start_plan := {}


static func world_plan() -> Dictionary:
	if not plan_fits(_start_plan):
		_start_plan = _plan_start()
	return _start_plan


## Takes a plan read back from WorldCache's file for the world in force now. False (and nothing
## changed) unless it is whole and for this world's start (`plan_fits`).
static func set_world_plan(plan: Variant) -> bool:
	if not plan_fits(plan):
		return false
	_start_plan = plan
	return true


## Forget the world's plan (tests).
static func reset_world_plan() -> void:
	_start_plan = {}


## Whether `plan` is a whole start plan for the world in force: its config, the very chunks
## `make()` builds first, and each chunk's surface whole (a cheap check, not a rebuild: the
## file's key already says the same code made it from the same world).
static func plan_fits(plan: Variant) -> bool:
	if not plan is Dictionary or plan.get("config") != WorldGen.config():
		return false
	var cells: Variant = plan.get("cells")
	var arrays: Variant = plan.get("arrays")
	if not cells is Array or not arrays is Array or (cells as Array).size() != (arrays as Array).size():
		return false
	if cells != _start_cells():
		return false
	var verts := TerrainMesh.CHUNK_CELLS * TerrainMesh.CHUNK_CELLS * 6
	for a in arrays:
		if not a is Array or (a as Array).size() != Mesh.ARRAY_MAX:
			return false
		var v: Variant = a[Mesh.ARRAY_VERTEX]
		var n: Variant = a[Mesh.ARRAY_NORMAL]
		var col: Variant = a[Mesh.ARRAY_COLOR]
		if not v is PackedVector3Array or not n is PackedVector3Array or not col is PackedColorArray:
			return false
		if (v as PackedVector3Array).size() != verts or (n as PackedVector3Array).size() != verts or (col as PackedColorArray).size() != verts:
			return false
	return true


## The chunks `make()` builds before the first frame for the world in force (none when it is
## built whole).
static func _start_cells() -> Array:
	var t := TerrainStream.new()
	t._half = WorldGen.half_size()
	t._n = int(ceil(WorldGen.size_m() / SPAN))
	var out: Array = [] if t._n * t._n <= WHOLE_MAX else t.cells_within(WorldGen.spawn_point(), NEAR)
	t.free()
	return out


static func _plan_start() -> Dictionary:
	var t := TerrainStream.new()
	t._half = WorldGen.half_size()
	var cells := _start_cells()
	var shared := {}
	var arrays: Array = []
	for c in cells:
		var k := t.corner(c)
		arrays.append(TerrainMesh.chunk_arrays(k.x, k.y, TerrainMesh.CHUNK_CELLS, TerrainMesh.CELL, shared, c * TerrainMesh.CHUNK_CELLS))
	t.free()
	return {"config": WorldGen.config(), "cells": cells, "arrays": arrays}


## Builds chunk `c` now, on this thread, sharing heights through `shared` (see make), and puts
## it in the world.
func _add_built(c: Vector2i, shared: Dictionary) -> MeshInstance3D:
	var k := corner(c)
	var arrays := TerrainMesh.chunk_arrays(k.x, k.y, TerrainMesh.CHUNK_CELLS, TerrainMesh.CELL, shared, c * TerrainMesh.CHUNK_CELLS)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := _add(c, mesh)
	_hold(c, arrays)
	return mi


## The world corner (x, z) of chunk `c`.
func corner(c: Vector2i) -> Vector2:
	return Vector2(-_half + c.x * SPAN, -_half + c.y * SPAN)


## Chunks whose centre lies within `r` metres of `p` (horizontally), nearest first.
func cells_within(p: Vector3, r: float) -> Array:
	var out: Array = []
	var lo_x := clampi(int(floor((p.x - r + _half) / SPAN)), 0, _n - 1)
	var hi_x := clampi(int(floor((p.x + r + _half) / SPAN)), 0, _n - 1)
	var lo_z := clampi(int(floor((p.z - r + _half) / SPAN)), 0, _n - 1)
	var hi_z := clampi(int(floor((p.z + r + _half) / SPAN)), 0, _n - 1)
	var dist := {}
	for j in range(lo_z, hi_z + 1):
		for i in range(lo_x, hi_x + 1):
			var c := Vector2i(i, j)
			var d := _centre(c).distance_to(Vector2(p.x, p.z))
			if d <= r:
				out.append(c)
				dist[c] = d
	out.sort_custom(func(a, b): return dist[a] < dist[b])
	return out


func built() -> Array:
	return _chunks.keys()


func is_built(c: Vector2i) -> bool:
	return _chunks.has(c)


func _centre(c: Vector2i) -> Vector2:
	return corner(c) + Vector2(SPAN, SPAN) * 0.5


func _add(c: Vector2i, mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.set_meta("chunk", c)
	add_child(mi)
	_chunks[c] = mi
	return mi


## The node holding chunk `c` (its whole block's once joined), or null.
func chunk_node(c: Vector2i) -> MeshInstance3D:
	return _chunks.get(c)


## Whether chunk `c` is drawn as part of its block.
func is_joined(c: Vector2i) -> bool:
	return _chunks.has(c) and (_chunks[c] as Node).has_meta("block")


## The chunks of block `b` that lie on this world (fewer along its far edges).
func block_cells(b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for j in range(b.y * BLOCK, mini((b.y + 1) * BLOCK, _n)):
		for i in range(b.x * BLOCK, mini((b.x + 1) * BLOCK, _n)):
			out.append(Vector2i(i, j))
	return out


## Keeps standing chunk `c`'s arrays until its block is whole, and marks the block ready when
## `c` is the last of it. A world built whole never joins.
func _hold(c: Vector2i, arrays: Array) -> void:
	if not streaming:
		return
	_loose[c] = arrays
	var b := c / BLOCK
	for m in block_cells(b):
		if not _loose.has(m):
			return
	_ready_blocks[b] = true


## Joins up to `limit` whole blocks into one mesh each: their chunks' very triangles, one after
## the other, swapped for the single chunks within the call, so nothing shows. Returns how many.
func join_blocks(limit: int) -> int:
	var done := 0
	for b in _ready_blocks.keys():
		if done >= limit:
			break
		_ready_blocks.erase(b)
		var cells := block_cells(b)
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colours := PackedColorArray()
		for c in cells:
			var a: Array = _loose[c]
			verts.append_array(a[Mesh.ARRAY_VERTEX])
			normals.append_array(a[Mesh.ARRAY_NORMAL])
			colours.append_array(a[Mesh.ARRAY_COLOR])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colours
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = material
		mi.set_meta("block", b)
		if keep_arrays:
			mi.set_meta("arrays", arrays)
		add_child(mi)
		for c in cells:
			var old: MeshInstance3D = _chunks[c]
			old.visible = false # queue_free only takes it away at the end of the frame
			old.queue_free()
			_chunks[c] = mi
			_loose.erase(c)
		done += 1
	return done


## Builds every missing chunk within `r` metres of `p` now, on this thread, and joins every whole
## block: the ground as it stands once streaming has caught up (screenshots and measuring).
func fill(p: Vector3, r: float) -> void:
	for c in cells_within(p, r):
		if not _chunks.has(c):
			_add_built(c, {})
	join_blocks(_ready_blocks.size())


func _focus() -> Vector3:
	if focus_override is Vector3:
		return focus_override
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam != null:
		return cam.global_position
	return WorldGen.spawn_point()


func _process(delta: float) -> void:
	if not streaming:
		return
	_think -= delta
	if _think <= 0.0:
		_think = RETHINK
		rethink(_focus())
	take_finished(PER_FRAME)
	join_blocks(JOINS_PER_FRAME)


## Works out which chunks should exist around `p`: frees the far ones (a joined block once all of
## it is far) and queues the missing ones, nearest first. Public so tests can drive it without a camera.
func rethink(p: Vector3) -> void:
	var here := Vector2(p.x, p.z)
	for c in _chunks.keys():
		if not _chunks.has(c) or _centre(c).distance_to(here) <= DROP: # gone with its block just now, or near
			continue
		var gone: Array[Vector2i] = [c]
		if is_joined(c):
			gone = block_cells(c / BLOCK)
			if gone.any(func(m: Vector2i) -> bool: return _centre(m).distance_to(here) <= DROP):
				continue
		(_chunks[c] as Node).queue_free()
		for m in gone:
			_chunks.erase(m)
			_loose.erase(m)
		_ready_blocks.erase(c / BLOCK)
	var todo: Array = []
	for c in cells_within(p, RANGE):
		if not _chunks.has(c):
			todo.append(c)
	_mutex.lock()
	_queue = todo # nearest first; anything no longer wanted simply isn't built
	_mutex.unlock()
	_wanted.clear()
	for c in todo:
		_wanted[c] = true
	if not todo.is_empty():
		if _thread == null:
			_thread = Thread.new()
			_thread.start(_work, Thread.PRIORITY_LOW)
		_sem.post()


## Puts up to `limit` chunks the thread has finished into the world. Returns how many.
func take_finished(limit: int) -> int:
	_mutex.lock()
	var take: Array = _finished.slice(0, limit)
	_finished = _finished.slice(limit)
	_mutex.unlock()
	var added := 0
	for f in take:
		var c: Vector2i = f[0]
		if _chunks.has(c) or not _wanted.has(c):
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f[1])
		var mi := _add(c, mesh)
		if keep_arrays:
			mi.set_meta("arrays", f[1])
		_hold(c, f[1])
		added += 1
	return added


## True while the thread still has chunks to build or hand over.
func busy() -> bool:
	_mutex.lock()
	var b := _working or not _queue.is_empty() or not _finished.is_empty()
	_mutex.unlock()
	return b


func _work() -> void:
	while true:
		_mutex.lock()
		if _stop:
			_mutex.unlock()
			return
		var c: Variant = _queue.pop_front() if not _queue.is_empty() else null
		_working = c != null
		_mutex.unlock()
		if c == null:
			_sem.wait()
			continue
		var k: Vector2i = c
		var arrays := TerrainMesh.chunk_arrays(-_half + k.x * SPAN, -_half + k.y * SPAN)
		_mutex.lock()
		_finished.append([k, arrays])
		_working = false
		_mutex.unlock()


func _exit_tree() -> void:
	finish()


## Stops the thread after the chunk it is on. Safe to call twice.
func finish() -> void:
	if _thread == null:
		return
	_mutex.lock()
	_stop = true
	_mutex.unlock()
	_sem.post()
	_thread.wait_to_finish()
	_thread = null
	_stop = false
