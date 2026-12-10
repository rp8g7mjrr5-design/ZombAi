### Peat bank: sloped back (polish)
- `RuinKit._peat_bank` adds a `bank_back` slab behind each spit, tilted by `atan2(h, PEAT_BACK_RUN)` (run 1.1 m), its top edge meeting the spit's back top and its foot sinking into the moor. Same RuinThatch turf colour, a little darker.
- `test_world_peat_cutting` checks one tilted back per spit; the existing pad check covers it (name starts with `bank_`).
- Next: the back is a solid slab, so the camera treats it as a solid. Fine at this size; if it ever snags the camera, add it to `FLAT_PARTS`.
