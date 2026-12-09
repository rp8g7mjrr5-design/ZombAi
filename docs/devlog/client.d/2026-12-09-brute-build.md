### The brute's own bulk (2026-12-09)

- `Carved.brute_style(variant)`: the walker variant's face, hair and rags on the heaviest build (`BUILDS[3]`, 1.24), so both the carved far figure (`Carved.brute_mesh`) and the realistic near body (`RealBody` build 3, its own cached shape) carry the bulk in the torso and limbs.
- `ZombaiFigures`: a brute builds its far mesh per variant when the first one shows (`_brute_meshes`), dresses in `brute_style`, keeps `BRUTE_SCALE` (1.3, 1.16, 1.3) and scales its `Head` bone back by `BRUTE_HEAD` (0.87). The animator only sets bone rotations and positions, so the scale holds (tested across a sync).
- Measured on the carved figure: the build alone barely widens the silhouette across the shoulders (arms hang from fixed joints, +2%), but deepens the chest 22 to 37%. So the width still comes from the node scale and the head bone takes it back: head about 1.13 of a walker's, chest depth 1.6 to 1.8.
- Tried first: a smaller node scale (1.17) and the build alone. From the front the brute read narrower than before; dropped.
- Next: thicker upper arms need their own SDF radius in `_arm` (a `brute` flag on the shape); the build's girth hardly reaches them.
