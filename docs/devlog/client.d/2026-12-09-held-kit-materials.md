# Held kit materials (the look of held items)

- Next to the realistic figures (owner direction 2026-11-30) the held items were flat-shaded,
  one-colour carved blocks and read as toys. They keep their shapes and triangle counts but
  each part now has a kind (`HeldItems.K_WOOD/K_STONE/K_FIBRE/K_HIDE/K_RAG`), set by a static
  `_k` that `parts()` switches as it goes (`_lash` and `_haft` set their own), carried to the
  shader in vertex UV.x.
- `geometry()` keeps flat facets for stone and the flame, and uses the primitive's own normals
  for the round kinds (smooth), except where a normal turns more than ~70 degrees from the face
  (a cylinder's cap rim), so the ends stay crisp.
- `HeldItems.material()` is one ShaderMaterial for every item: wood grain streaks in item
  space (so they run along the haft however the hand turns it), a grip polished and darkened
  within 0.1 m of the hand, stone speckle and flake scars, twisted lashing, a spiral hide wrap,
  the torch rag's weave, and the figures' restrained moonlit edge (RealBody.NIGHT_RIM).
- World's test `test_world_held_items` asked for flat facets everywhere; it now asks for flat
  stone and round wood, and the held material instead of Carved's.
- Not done: the hand doesn't close round the haft (RealBody's hand is one relaxed sculpt).
