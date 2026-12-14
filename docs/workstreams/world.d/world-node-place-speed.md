Done (part): **The prop scatter, the rest of the way to half** (claude/project-thread-j030az, a builder thread the owner started)
The forest scatter's first call on a 3 km island was mostly resource node placement, not the scatter: `WorldGen._place_nodes` now decides most wild cells by the roll and `open_sea` before reading the ground (seed 1126: v3 1.27 s to 0.69 s, v4 1.58 s to 0.92 s), the same nodes and ids.

Follow-ups:
- [ ] **The prop scatter, the beach ring** (the rest of the item): `near_sand_at`'s 16 ring reads are about 0.33 s of the scatter loop's 1.1 s and 0.19 s of `_trees_off_sand`. A per-point lower bound on v3+ ground (shape, wobble, fen, swell and detail noise, lake reach, river distance, pad heights; see the devlog note) proves most ring points can't be sand without a full height read, about two in five as is and more if the marsh's pool noise is added. Exact by construction, held by the frozen ring. *Fun: the island is there the moment you land.*
