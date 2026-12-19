### Basics 3: why the worker threads barely help, measured (no game change)
Builder run, 2026-12-18 (the 17:07 Chicago slot). Item: world follow-up "the threads that fight
over one counter" (from #718). Client's Basics 3 items still need `client.gd`, which both open
owner PRs (#667, #700) change, so they were skipped again; gameplay's pack item touches
`gloam.gd`, also in #667.

**What a player feels:** nothing yet. This run found that the follow-up's plan (give each worker
job its own copy of the layout) would not have made a landing faster for players, and why, so the
next runs spend their time on the lever that does. I chose to ship the measurement and the
corrected backlog rather than a change I had just shown to be worthless.

**The measurements** (4-core box, Godot 4.3-stable; the editor binary we test with, and the 4.3
**release export template**, which can run a project folder and a `-s` script directly; I pulled
just `templates/linux_release.x86_64` out of the 1 GB `.tpz` with HTTP range reads):
- `tools/bench_thread_calls.gd`, one job vs 8 jobs on WorkerThreadPool, 800,000 steps:
  - pure maths inline: x4.0 editor, x4.3 release (scales);
  - one static GDScript call a step: x0.37 editor, x0.50 release (twice as *slow* on threads);
  - a self call on the job's own object: x0.51 / x0.52 (same);
  - a shared FastNoiseLite: x0.94 editor, **x4.1 release**; the job's own copy: x1.03 / x4.4.
- So #718's finding that one shared noise was slower on threads is the editor's debug checks on
  every Object call (ObjectDB's lock); a release build scales on a shared noise. Per-job copies
  of `WorldGen._L` and its noises: 80,000 `IslandGen.land` calls, serial 570 ms, 8 jobs on the
  shared layout 650 ms, on per-job deep copies 500 ms (editor). Not worth the plumbing.
- The real wall is in the VM: `GDScriptFunction::call` builds `stack[ADDR_STACK_CLASS] =
  Variant(script)` on every call, and a GDScript is RefCounted, so every call does an atomic
  increment and decrement on its script's count. Four cores calling into one script (and the
  looks call WorldGen, IslandGen, Terrain all the time) fight over that one cache line. 4.4-stable
  and 4.5-stable have the same line, so an engine upgrade wouldn't fix it.
- CoastDress (already threaded): threaded 1.35 s vs the same looks on one thread 1.46 s, release.
- A whole cold v4 landing (seed 1126, 3 km, `tools/time_first_landing.gd`): editor 7.8 s, release
  5.9 s; with `TryRuns.SIDE_BY_SIDE` off, 7.9 s and 6.3 s. Players see the release number.

**What didn't work / not tried:** loading a private copy of a script per job
(`ResourceLoader.CACHE_MODE_IGNORE`) would give each job its own count for calls *inside* that
script, but every call out to WorldGen or Terrain still meets the shared one, and two copies of a
class's static state is a trap. Not pursued.

**Next self:** take "fewer calls in the hottest looks": one inlined island height for the looks
(Terrain.height on an island is about ten GDScript calls), same land to the bit, timed on the
release template. Pure-maths looks scale four-fold on threads, so every call removed counts twice.

**Tests:** no game code changed (a tool and notes only), so the unit suite and bot test are as on
main; CI runs them. No changelog fragment: nothing a player sees changed.

**CI fix (2026-12-19, next run):** this PR's bot test failed on a flake outside its diff:
`client_craft_window` on bot_1 predicted "1 pine wood and 1 plant fibre" where the server said
"1 plant fibre". bot_1 is the ground-drops bot: its `c2s_place("pickup")` handed a stack back
between the window's last s2c_inventory and the press. The quiet-moment guard only heard chat
lines; it now also hears pack-changing play requests (`bot.play_sent`: c2s_place,
c2s_pack_drop, c2s_chest, c2s_build). Unit tests in `test_qa_craft_window_race.gd`.
