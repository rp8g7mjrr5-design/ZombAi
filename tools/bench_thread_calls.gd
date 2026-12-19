extends SceneTree
## What spreads over the worker threads in GDScript, and what doesn't (Basics 3, the first landing).
## The same work is timed on one job, then cut into 8 jobs on WorkerThreadPool:
##   godot --headless --path game -s "$PWD/tools/bench_thread_calls.gd"
## Players run release builds, so time it on a release export template too (no project export
## needed: the template runs a project folder like the editor does):
##   <linux_release.x86_64 from Godot_v4.3-stable_export_templates.tpz> --headless --path game -s "$PWD/tools/bench_thread_calls.gd"
## Measured 2026-12-18 (4-core box; builder note docs/devlog/world.d/2026-12-18-thread-calls.md):
## pure maths and a native call on a job's own object (FastNoiseLite) get faster on threads in
## a release build, but every GDScript function call gets about twice as slow, editor and release
## alike. Godot 4.3's VM (4.4 and 4.5 the same) puts the called function's script in a Variant
## on every call (gdscript_vm.cpp, `stack[ADDR_STACK_CLASS] = Variant(script)`), and the script
## is RefCounted: every call bumps one shared atomic count, so four cores calling into one script
## fight over one cache line. Fewer calls in a hot look scale; more threads don't.

const N := 800000
const JOBS := 8


class Job:
	var noise: FastNoiseLite

	func _init(seed: int) -> void:
		noise = FastNoiseLite.new()
		noise.seed = seed

	func dist(x: float, z: float) -> float:
		return Vector2(x, z).distance_to(Vector2.ZERO)

	func self_calls(a: int, b: int) -> float:
		var s := 0.0
		for i in range(a, b):
			s += dist(float(i), 1.0)
		return s


static func static_dist(x: float, z: float) -> float:
	return Vector2(x, z).distance_to(Vector2.ZERO)


func _time(label: String, f: Callable) -> void:
	var t := Time.get_ticks_usec()
	f.call(1)
	var one := (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	f.call(JOBS)
	var many := (Time.get_ticks_usec() - t) / 1000.0
	print("%-34s one job %6.0f ms   %d jobs %6.0f ms   x%.2f" % [label, one, JOBS, many, one / maxf(many, 0.001)])


## Runs `body(first, last)` over [0, N): on the calling thread when jobs is 1, else in JOBS jobs.
func _spread(jobs: int, body: Callable) -> void:
	if jobs == 1:
		body.call(0, N, 0)
		return
	var per := N / jobs
	var task := WorkerThreadPool.add_group_task(func(k: int): body.call(k * per, (k + 1) * per, k), jobs, -1, true, "bench")
	WorkerThreadPool.wait_for_group_task_completion(task)


func _init() -> void:
	print("Godot %s, %d cores" % [Engine.get_version_info().string, OS.get_processor_count()])
	var sums: Array = []
	sums.resize(JOBS)
	var jobs: Array = []
	for k in JOBS:
		jobs.append(Job.new(3))
	var shared := FastNoiseLite.new()
	shared.seed = 3
	for rep in 2:
		_time("pure maths, inline", func(n: int): _spread(n, func(a: int, b: int, k: int):
			var s := 0.0
			for i in range(a, b):
				s += Vector2(float(i), 1.0).distance_to(Vector2.ZERO)
			sums[k] = s))
		_time("a static GDScript call each", func(n: int): _spread(n, func(a: int, b: int, k: int):
			var s := 0.0
			for i in range(a, b):
				s += static_dist(float(i), 1.0)
			sums[k] = s))
		_time("a self call on the job's own object", func(n: int): _spread(n, func(a: int, b: int, k: int):
			sums[k] = (jobs[k] as Job).self_calls(a, b)))
		_time("noise, one shared FastNoiseLite", func(n: int): _spread(n, func(a: int, b: int, k: int):
			var s := 0.0
			for i in range(a, b):
				s += shared.get_noise_2d(float(i % 2800), float(i / 28))
			sums[k] = s))
		_time("noise, the job's own copy", func(n: int): _spread(n, func(a: int, b: int, k: int):
			var noise: FastNoiseLite = (jobs[k] as Job).noise
			var s := 0.0
			for i in range(a, b):
				s += noise.get_noise_2d(float(i % 2800), float(i / 28))
			sums[k] = s))
	quit()
