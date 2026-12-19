Done: Basics 3, `NodeLayoutPack.packed_ok`'s index check (follow-up from #705) (ws/builder/layout-check)
`packed_ok` no longer sorts the part indices (5 ms to 0.8 ms, seed 1126 v4 3 km); each part is checked against its own layer when its slot is made, and a broken one is left out.
