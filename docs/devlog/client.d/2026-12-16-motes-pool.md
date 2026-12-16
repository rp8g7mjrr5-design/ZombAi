# The ember motes from packed arrays (ws/builder/motes-pool)

Client backlog, the follow-up from ws/builder/beach-chunks: "time `WorldCache.warm` and
`Motes.build` with `tools/time_return_landing.gd` and cut the biggest". Builder run, 2026-12-16
13:07 Chicago.

**What a player feels:** the island is there a little sooner when you come back to it. Small on
its own (about 35 ms), but every draw step under 20 ms now except the terrain and the three
40 to 60 ms scatter layers.

**Timed first** (seed 1126, 3 km, v4, this 4-core box, two runs each, return landing):
- `WorldCache.warm` with the id baked (I baked it locally with `WorldCache.bake()` and removed
  the file after): `read_data` 170 to 176 ms (zstd decode and `bytes_to_var`), `install` 63 ms.
  The tool's "WorldCache.warm" line (1.0 to 1.35 s) is nearly all the source hash, which a
  release reads baked.
- `TerrainStream.make` 200 to 340 ms: **the biggest step of the draw**, and not named by any item
  yet. Roughly half is `Terrain.height` (IslandGen noise, about 23 us a point) and half
  `Palette.ground_at` per triangle, plus SurfaceTool. See next self.
- `Motes.build` 47 to 53 ms; `WorldSolids.all` 140 ms.
- **The tool lied about WorldSolids:** it called `WorldSolids.all()`, which makes all 25,000
  solids into Dictionaries from the packed file. The client never does that on a return landing
  (`WorldBuilder.build` calls `ensure()`, and `warm()` only calls `all()` when the file was old).
  The tool now times `ensure()` (0.0 ms). So a return landing's draw was really about 140 ms
  shorter than the tool said.

**What changed:**
- `Motes.pool(anchors, scale)` rolls the pool into a `PackedVector3Array` of origins and a
  `PackedColorArray` of customs, with the same seeds and the same rolls in the same order (one
  `RandomNumberGenerator`, reseeded per anchor: setting `seed` resets the PCG state, so each
  anchor's sequence is the one a fresh generator gave). `layout()` is now a Dictionary view of
  `pool()`, so tests and the shader maths keep one source.
- `Motes.buffer()` packs them into the MultiMesh buffer (identity basis, origin, custom) and
  `build()` sets it in one go instead of `set_instance_transform` + `set_instance_custom_data`
  per mote (about 10,800 motes at High's pool size, two RenderingServer calls each).
- Motes is not in the island file's key (the landing after this still read the file), so nobody's
  island rolls again.

**Result:** `Motes.build` 47 to 53 ms on main, 14.7 to 14.9 ms with the pool (`build(anchors)`
alone 41 to 9 ms; `anchors()` 5 ms and `layout`-equivalent rolls about 9 ms are what's left).
Draw total in the tool 625 to 777 ms before (with the false 140 ms), about 400 ms after.

**Held by** `test_client_motes_pool`: the old `layout()` is kept in the test as the reference and
`layout()` and `pool()` match it exactly at three motes scales, with an old ember ash added for
the tall plume; the buffer puts an identity basis at each origin and the custom after it;
`build()` draws the whole High pool with custom data, and keeps the customs and ids metas
`set_dark()` reads. The 2538 unit tests are green (the two `test_client_world_cache` checks that
failed on my first full run did so only because my locally baked id file was there; they pass
without it).

**Next self:** the terrain is the step to cut now (200 to 340 ms). Ideas, cheapest first: the
near chunks' heights from a coarse grid the file already could hold is too big to roll (about 13
s for the whole island), so instead keep the heights `TerrainStream` already worked out around
where you logged out (the `shared` Dictionary of `make()`) in the island file on quit, or cache
`Palette.ground_at` per chunk. Either one needs its own key care: `Terrain.height` and `palette.gd`
are in the rolls key already, so heights in the file stay right.
