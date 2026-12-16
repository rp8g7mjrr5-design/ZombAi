Done: "Basics 3, the grass's first fill, the near cells" (follow-up from the clump skip) (claude/project-thread-c7iu1b)
Marram on the beach is coloured from the dune weight `growth()` already read (`Grass.beach_colour`, held bit for bit to `Palette.ground_at`), and a near cell reads its whole ground in one pass (`Ground.whole`): about 16% off the first fill at the v3 landing, 12% at v4's, the same tufts.

Follow-ups:
- [ ] **Basics 3, the grass's first fill, what is left** (after the near cells): about 1.86 G instructions a fill at the v3 1126 landing, nearly all `Terrain.height` (about 8,200 reads) and `growth()`'s beach branch (`biome_for`, `dune_weight`, `RuinLayout.is_bare`). Neither can shrink without touching `worldgen.gd` / `island_gen.gd` / `palette.gd`, which are in the island file's key: ride along with a change that rolls the island anyway (a v5, or the Palette half of the cache key), e.g. one `biome_for` for both the biome and the beach depth.
