### Hood wools (2026-12-10)

- `Carved.hood_dye(seed)`: an index into the new `Palette.HOOD_WOOLS` (grey, walnut, moss, slate), a quarter each. `hood_colour(0)` is exactly the old `WOOL.darkened(0.18)`, and the near hood's paint for dye 0 is the old expression, so a grey hood is unchanged to the bit.
- `RealBody.shape_of` carries `hood_dye` only under a hood and never on the Zombai. `key_of` adds `.h<dye>` and `parts_of` uses `hood:<face>:<dye>` only for dyes above 0, so every grey-hooded body keeps its old key and cache.
- The far figure's hood and cloak use `hood_col`, which now follows the dye.
- First shades were too rich in daylight (moss read green, walnut orange); pulled all three towards grey. Per the art bible a hood reads by its shape; the shade only tells two apart.
