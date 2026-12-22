Done: **v4 ready to freeze, the landing times** (ws/builder/world-file-after-landing)
All five seeds land cold in 4.7 to 5.6 s, none far slower than 1126; every view on all five is under 600k triangles, but four frames are a little over 300 draw calls (below). The island file is now mostly written after you land (about 0.3 s off a first landing).

Follow-ups:
- [ ] Add to "Room for you and the dead in the island's draw calls": it starts from over, not from 297. Seed 2026's lone grave is 313 at noon; the live seed 1126's ford is 311 at night and 303 at noon, its tannery 302 at noon. Fix the live seed's two before the 7 January wipe if it takes a change to v4's props. *Fun: a steady frame rate with a pack on you.*
- [ ] Basics 3, the rest of the island file's save (only alongside other first-landing work): `WorldSolids.packed` (0.05 to 0.09 s) could go to the writing thread once it has a pure `pack(list, grid)`. *Fun: a touch sooner ashore.*
