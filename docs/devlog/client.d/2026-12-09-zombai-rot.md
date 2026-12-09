# The Zombai's rot, up close (owner polish list: "The Zombai's polish pass", first part)

- `RealBody` shader, ZSKIN: two ridge-noise vein networks (70 and 160 per metre) darken the skin
  toward a cold purple (`ROT_VEIN` 0.75); patches of dry skin (rough 0.86, slightly paler, with
  fine cracks in the bump height) between waxy ones (rough 0.5). All per pixel, no new vertices.
- Torn cloth: `_paint_cloth` takes the garment's hole noise (seed and cut level from its `fn`:
  shirt 100/0.3, sleeves 101/0.3, trousers 102/0.35) and darkens toward each hole's edge in a
  band `TEAR_BAND` wide (0.2 of the noise, about 2 to 4 cm) by up to `TEAR_DARK` (0.85). Vertex
  colour only, so it costs nothing at draw time. The first try (band 0.12, 0.7) barely showed at
  the 2 cm vertex spacing.
- Shots: `/mnt/project-files/art-direction/zombai-rot/`.

Still open from the item: gear that swings on the Zombai (their figures don't drive the
dangler bones). `ZombaiFigures` was being changed by the brute PR (#395) at the time, so it
waits for that to land.
