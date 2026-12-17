Done: Basics 3, the draw's biggest steps on a return landing (measured 2026-12-17, seed 1126 v4, from the file) (ws/builder/chunk-build-lean)
Measured inside each: all node making; the chunk loops now do no per-chunk GDScript calls (Flora.build 33 to 22 ms, NodeProps.build 16 to 12 ms on repeat builds).

Follow-ups:
- [ ] Basics 3, `Motes.build`'s pool (about 12 ms every landing, every spark rolled from the resource nodes in GDScript): keep it in the island's file like the road dressing's plan, or roll it on a worker thread at build and take it when the motes first show or a node goes dark. *Fun: you're swinging an axe the moment you land.*
