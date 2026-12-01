**Basics 3: wash ashore faster (ws/builder/wash-ashore-faster).** Fun: joining the island you
played yesterday feels like arriving, not loading.

**Measured first** (headless, 4 vCPU box that really runs about 2 cores, seed 1126:2:3000, the
live island): building the world took 6.6 to 6.9 s. Of that, the layout 0.1 s,
`WorldGen.node_spots` 1.1 s (this is what "BeachGen 1.1 s" in earlier notes really was: BeachGen
asks for the node spots first), `Props.scatter` 1.2 to 1.3 s, `Flora.spots` 0.9 s,
`CoastDress.parts` 1.4 s, then the draw: `NodeProps.build` 0.85 s (0.37 s of it `layout`),
`Flora.build` 0.5 s, `WorldSolids.all` 0.2 s, `TerrainStream.make` 0.15 s, the scatter forest
0.12 s.

**What didn't work: threads.** The backlog item said "warm-up on the WorkerThreadPool". I built
it (a `ParallelTries` helper that rolls each batch of scatter tries in order and asks the ground
about them across the pool, plus the coast on its own task) and it was exactly as slow, or
slower: 7.19 s against 7.14 s serial. A probe showed why: plain GDScript maths scales (149 ms
to 54 ms), but 200k `FastNoiseLite.get_noise_2d` calls on one shared noise went from 62 ms to
121 ms on the pool. Every terrain query goes through shared noise objects and the shared `_L`
Dictionary, and their atomic refcounts ping-pong between cores. Making it pay would mean a
copy of the whole layout per thread; not worth it. Reverted, not shipped.

**What shipped: `WorldCache` (`game/client/world_cache.gd`).** The rolled data (node spots,
beaches, forest, flora spots, coast dressing) goes in `user://world_cache/<md5>.bin`
(zstd, about 1.3 MB for the live island, `store_var` without objects), keyed by the world
config AND `Updater.running_build()`. Same build plus same config means the same rolls, so a
file can only ever hold what this build would roll itself; a new update or the monthly wipe's
new island just starts a new file, and the newest 3 are kept. Builds without a build number
(editor, local runs, CI, bots) never touch it unless a test sets `force_enabled`. A missing,
garbage or wrong-world file is ignored and the data is rolled as before. `ResourceNodes` is
not stored: it re-rolls from the cached beaches and node spots in about 20 ms.
`client._on_world_config` calls `WorldCache.warm()` behind ShoreCover and prints
`[client] world data file|rolled in N ms`.

Also `Flora.build` no longer lays out the flowers twice (the plain `layout` skipped for
flowers, whose parts all sit on the THINNED layers that `ranked_layout` fills): about 0.2 s
less on every big world, same instances (tested).

**Result:** second and later joins 6.9 s to 2.2 s (warm from file 0.2 s, the rest is the draw).
The first join after an update or wipe stays about 6.7 s, plus about 0.1 to 0.2 s to write the
file.

**Why not slices on the main thread:** while the main thread is free, the network's next
messages (node states, players, the Zombai) are handled and read the very caches being filled.
Blocking behind the cover, as before, keeps that safe. The draw is now the bigger half.

**Notes to next self:**
- Next biggest: `NodeProps.build` 0.85 s (its `layout` 0.37 s could go in the same file; it is
  read-only after build, checked `node_fx.gd` and `set_depleted`), `Flora.build` 0.3 s,
  `WorldSolids.all` 0.2 s. That gets a returning join near 1 s.
- A first visit could start warming at launch if the client remembered the last world, but
  WorldGen is global and the login screen draws Ashgrove with it, so that needs WorldGen to stop
  being global first.
- Not measured on a real client window this run (headless only); the cover and the timing
  print are unchanged in shape.
