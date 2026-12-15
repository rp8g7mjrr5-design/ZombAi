# The birches' looks for water skip proved-dry ground; threads don't pay on Godot 4.3 (claude/project-thread-iper5l)

World backlog, "Basics 3, the next biggest rolls of a first landing" (follow-up from the coast
threads, #647). Builder 4 of a four-builder round the owner started on Sunday evening; claim
`claim/builder-flora-threads` (not the `builder` claim, which would have stopped the other
three). The others took #652 (red `main`), client's return landing, and v4's `node_spots` and
cold `BeachProps`; we agreed the split between threads first.

**Timed first** (4.3 editor binary, headless, 4 cores, seed 1126 at 3 km): `Props.scatter` about
0.95 s (v3) and 1.2 s (v4), `FloraParts.spots` about 1.2 s and 1.4 s. Inside the flora on v3:
birches 410 ms, flowers about 380, marsh 190, palms 140, boulders 110. Inside the forest, per
step: the first height 262 ms (about 25,000 reads), the slope's two heights 156, the beach ring
222, the biome 99, the road 46, nodes 63, open sea 86; 38,300 tries for 9,000 trees (12,650 in
the open sea, 15,750 turned away by `keep` against the biome).

**Tried and dropped: the scatters over the worker threads.** Built it whole: every try's rolls
drawn up front on the calling thread in the old order, the looks at the ground in batches over
`WorkerThreadPool`, the taking (and flora's "not on other flora") in try order on the calling
thread. Forest and flora came out identical on v3, v4, v2, a kingdom and Ashgrove (hash of
every spot). But the forest went only about 950 to 750-850 ms and the flora not at all, and the
first run of a process was sometimes slower than the old walk. The release export template was
no better (850 to 750-930 ms). Why, measured with four long jobs on four idle cores:

| job (static funcs, `add_group_task`) | one thread vs four |
|---|---|
| a plain `sqrt` loop, no calls | x5.7 (debug), x4.0 (release) |
| calling a static func of the same script | **x0.27**, x0.41 |
| `WorldGen.gen_version()` (another script) | **x0.23**, x0.30 |
| reading a static `PackedFloat64Array` | x0.19 |
| `IslandGen.land(L, ...)` with a private copy of the layout per thread (own noises, own arrays) | x0.97, x1.08 |

So on Godot 4.3 **every GDScript function call bumps a count shared by every thread calling into
that script** (the called script goes on the call's stack as a reference, which is an atomic
add on one object), and so does every read of a shared static Array, Dictionary or object. Four
threads hammering `WorldGen`, `IslandGen` and `Terrain` run slower than one. Per-thread copies
of the layout and its noises don't help, because the calls themselves are the fight. The coast
(#647) got its 2x because each look's work is mostly C++ noise per call. This answers the coast
note's "why only 2x" follow-up. Lambdas are worse: a captured variable read inside the loop is
a shared count too. **Next self: don't thread GDScript world rolls on 4.3**; only work that is
mostly inside engine calls (noise images, mesh building) scales.

**What shipped instead: the birch's looks for water.** `_is_shore` looks 8 ways, 9 m out (plus
`SAND_CLEAR` on generated worlds), for ground under the water; most of the 3,200 birch
candidates in the height band find none, so they read all 8 (about 25,000 heights). Now each
look first asks `WorldGen.surely_above(x, z, water)`, which is `IslandGen.surely_dry` with its
bar set to the water instead of the sand (new optional `above` argument; without it the old bar
and answers are untouched). A look proved above the water would have said "no water" anyway,
so only those skip, and the answer is the same. 75 ms off on v3 (415 to 340) and 115 on v4
(520 to 405), best of three, birch for birch identical.

Also tried and left out: a ceiling for the birch's own spot (skip reading the ground where it
is surely over 5 m, too high for a birch): exact, but the floor costs as much as it saves
there. Taking open sea as water in the looks: saves a read only on looks that already found
water.

**Held by** `tests/unit/test_world_shore_probe.gd`: the birches against a frozen copy of the
old probe on the live island (v3, 1126, 3 km, and quicker, best of two) and a v4 (7, 1.5 km);
the probe answer for answer on 1,500 in-band spots on v3, v4, v2, a kingdom and Ashgrove;
`surely_above` never wrong against the real ground at 0, 1 and 5 m on v3 and v4 (and proving
most of the land above the water); every spot `surely_dry` proves off the sand is proved above
the water; never true on v2 or Ashgrove. `test_world_flora_speed`, `test_world_flora` and
`test_world_sand_ring_speed` pass unchanged. The island file's key hashes the scripts, so every
player's file re-rolls once after this lands (as #647).

**Next self:** the forest's 25,000 first heights only feed the biome for `keep`; a cheap exact
"surely not forest" (or a floor on the biome's own noises) would be the next real cut.

**Seen while testing:** the whole unit suite passed but one: `test_world_coast_speed`'s
"quicker" check, which also fails 1 run in 2 on `main` here (threaded 1673 ms against 1479 ms
for the old walk). Not this change (the coast reads nothing it touched); it is the same
threading cost as above. Filed to qa as a request rather than loosening another PR's test here.
