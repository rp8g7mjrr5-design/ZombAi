# Generator v4 still lands fast: the layout rides in the island's file (ws/builder/v4-layout-cache)

**Measured first** (seed 1126, 3 km, this box, headless editor build, cold): v3 against v4.

| step | v3 | v4 |
|---|---|---|
| `WorldGen` layout (`IslandGen.build`) | 170 ms | 1,340 ms |
| `node_spots` | 1,960 ms | 2,410 ms |
| `Flora.build` (cold) | 2,600 ms | 2,970 ms |
| `BeachProps.build` (cold) | 2,170 ms | 2,660 ms |
| `FieldWalls` / `CountryDressing` (cold; already cached in the file) | 0 | 505 / 333 ms |

The layout was the one big v4 cost that a return landing still paid: `WorldCache.install()`
called `WorldGen._ensure()`, which rolls it, and `WorldKeep` is off in the game. So the layout
now rides in the island's file: `WorldGen.layout_snapshot()` (everything `_build_layout` made,
each `FastNoiseLite` as its stored properties under `NOISE_TAG`, the lazily filled `nodes` left
out) and `WorldGen.set_layout()` (refuses another gen version or size, junk, a layout carrying
node spots, or any noise that won't read back; never over a built layout). `install()` puts it in
force before `_ensure()`. The file's key already hashes `WorldGen` (and so `IslandGen`), so any
generator change starts a new file. A file without a layout still loads and gets one added
once (`layout_read`, like the solids).

**Result** (`WorldCache.warm()` on a return landing, seed 1126, 3 km): v4 2,603 ms to 1,509 ms;
v3 about the same (1,557 vs 1,618 ms, noise: its layout was only 0.17 s). The file grows about
430 KB (the road and river rasters, zstd). Ground, biome, sand and inland at 3,000 spots equal
bit for bit after a read back.

**Tried and dropped (for now): making the layout roll itself faster, bit for bit.** Of v4's
1.0 s of placing, about 0.6 s is four coast places (wrecks 257 ms, salt pans 161, smugglers 136,
fishing villages 68). Nearly all of it is `_site_ok`: ~5,000 candidate spots for wrecks alone,
most turned away by the "shore" ring (8 more `land()` calls at 10.7 us each) after passing the
band. The checks are pure, so their order is free, but the failing spots pay the full ring
whatever the order, and there's no exact cheap lower bound for `land(q) < water` (marsh pools,
lakes and rivers all dip under it). The way through changes v4's placements (still allowed
until the 7 January wipe): sample the coast places along the coast instead of the whole disk.

**Next self:**
- The first landing after the wipe still rolls the layout (about 1.3 s, server too): the coast
  places' sampling above. Builder 1 (2026-12-14) is changing barrow and battlefield spawns, not
  their placing, so this doesn't collide.
- `node_spots` (+0.45 s on v4) and the cold `BeachProps` (+0.5 s) are the other v4 additions on
  a first landing; both are already in the file for return landings.
- What is left of the 1.5 s on a return landing: read the file (13 MB zstd) and
  `ResourceNodes.reset()` rolled from the beaches; time those next.

Local tests: the new `test_world_layout_snapshot.gd` (v4, v3 and a kingdom read back exactly;
every noise's settings; refusals) and a new case in `test_client_world_cache.gd`; the full
unit suite. No server or protocol change, so no local bot test; CI runs it.
