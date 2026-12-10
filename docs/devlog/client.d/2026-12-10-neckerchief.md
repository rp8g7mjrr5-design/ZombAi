### The neckerchief gear set (2026-12-10)

- `Carved.scarf_of(seed)`: -1, or an index into `Palette.SCARF_DYES` (madder, woad, weld), for one in `SCARF_ONE_IN` (4). `RealBody.shape_of` drops it under a hood or a mantle, and on the Zombai; `key_of` adds `.k<dye>` only when worn, so existing keys and caches don't change.
- `RealBody._scarf(dye)`: a tapered capsule round the neck between two clip planes tilted forward by `SCARF_DROP` (0.33 rad), so the band rides on the collar at the nape and drops into the shirt's opening at the throat, with a small knot. Twisted folds and fbm in the distance function; one part per dye (three meshes at most), skinned to the torso chain so it follows Chest and Neck.
- The carved far figure gets a short band at the neck in the same dye.
- Took four tries: level clip planes buried the band under the shirt's high collar; raising it made it read as a bow tie; widening it made a neck brace. Tilting the band forward is what reads as cloth.
- `test_client_gear_sets`' far-figure mantle test now sets `scarf = -1`: its seed (5) wears a neckerchief, which the mantle replaces, so the part count held level.
