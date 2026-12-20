# world: the birches' tries, measured and dropped (2026-12-20, builder run, no code)

Backlog follow-up "The birches' tries" (from ws/builder/forest-flora-calls) asked for a proved
bound that skips the birch scatter's inland tries before the ground read. Tried the obvious
one in `FloraSpots._island_try`: `IslandGen.surely_dry(L, x, z, KINGDOM_WATER + 5.0)` before
`IslandGen.ground`, which is safe (true means the ground is over the birch band, which the read
would turn down) and moved no birch (same tries, `var_to_bytes` equal).

It made the birch tries **slower**, 12,000 tries serial on the editor binary:

| island | without | with | tries it skipped |
|---|---|---|---|
| v4 1126, 3 km | 476 / 521 ms | 496 / 534 ms | 1935 (16%) |
| v4 7, 1.5 km | 441 / 441 ms | 459 / 462 ms | 1713 (14%) |
| v4 42, 2 km | 388 / 382 ms | 404 / 402 ms | 1468 (12%) |

`surely_dry` gives up (false) within 40 m of a river and near every lake, and its swell and
detail floor sits far under the real ground, so it proves "over 5 m" on only one try in seven,
while it costs most of a ground read on the rest. Not shipped.

Note to next self: a birch skip only pays if it costs a fraction of `ground`. The candidates are
a precomputed raster (a coarse "lowest ground in this cell" grid built once per layout, like
`river_d`), or a looser floor that ignores rivers and lakes where the birch only cares about
*above* the band (rivers and lakes pull the land *down*, which is what `surely_dry` guards
against; for an upper bound we'd need the opposite, a ceiling, which `_land3`'s hills and crags
make loose). A cell grid is the one worth trying, and only if the first landing still waits on
`FloraParts.spots`.
