Done (part): **Basics 3: the island's draw in about a second** (claude/project-thread-xo2ti5): `NodeProps.build` 194 ms to about 116 ms on a 1,019-node island (one index pass, MultiMesh buffers written whole, depleted parts written collapsed).

Follow-ups:
- [ ] Basics 3, the rest: `Flora.build` and `WorldSolids` (measure them on seed 5 at 1500 m first), and the part index pass (keep each part's node in `NodeParts.layout`, WorldCache FORMAT 3). *Fun: every second off the landing is a second sooner swinging an axe.*
