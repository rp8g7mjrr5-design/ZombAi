### The brute's arms and legs (2026-12-10)

- `RealBody.shape_of` carries `brute` (only for the dead; `Carved.brute_style` sets it), `key_of` adds ".b", and `parts_of` gives the brute its own `body`, `shirt`, `sleeves` and `trousers` parts with a `:zb` tail. `part()` reads `:zb` as dead plus `BRUTE_LIMB` (1.06) limb girth in place of the walker's wasted 0.86. Head, eyes and hair keep `:z`, so they share the walkers' meshes.
- `Carved`: the far brute's arm and leg segments are scaled by `Carved.BRUTE_LIMB` (1.08).
- The first try had 1.2 on the limbs and the torso. It read puffy, with the arms swelling into the chest from the front (shot kept as `arms-after-three-quarter-puffy-rejected.png`). Now the torso stays at the walker's 0.86 and the limbs get 1.06.
- Cost: one more near body to build (4 variants of shirt, sleeves, trousers and body at build 3), and only when a brute first shows.
