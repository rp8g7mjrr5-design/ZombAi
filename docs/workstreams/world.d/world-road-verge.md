Done: Make the roads read better at noon, the rest: a worn verge along the track (claude/project-thread-xsdzat)
Trodden verge patches along both edges of every road (in `RoadRuts`, same layer and draw calls) and grass thinning over 2.5 m toward the road (`Grass.ROAD_THIN`); looks only, v3 and v4.

Follow-ups:
- [ ] If the verge patches still read as flat cut-outs up close on a real GPU, give `RoadRuts.mesh()` a ragged outline (more points on the hexagon, jittered) rather than a softer material. *Fun: the road edge looks walked, not drawn.*
