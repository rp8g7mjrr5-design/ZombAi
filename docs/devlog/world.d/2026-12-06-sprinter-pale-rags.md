**What:** world's "Basics 2: paler near rags for the sprinter" (follow-up from #330). Why it's more
fun: a pale, thin shape at the treeline is a sprinter at any range, so you know to brace (it is
fast and fragile) before it closes. Before #330's follow-up only the carved far figure was paler;
past 32 m inward it put on the walker's grimed wool.

**How:**
- `RealBody`'s shader gets one float uniform, `rag_bleach` (default 0), on the look material
  (`look_material` reads a style's `rag_bleach`; it is in the material cache key). For the
  `CLOTH` kind only, it greys the colour by `RAG_GREY` (0.4) and lifts it `RAG_LIFT` (2.3) times
  in linear light. Meshes stay shared: no new shape, no rebuild, the walker and traveller
  materials keep 0 (travellers' hoods, caps and wraps are also `CLOTH`, so the default matters).
- `RealBody.bleach(c, amount)` is the same sum on the CPU; `SprinterBody.rag()` uses it, so the
  carved far figure wears what the near body shows and nothing changes colour at 32 m.
- The shader's constants come from the GDScript ones (`%RAG_LIFT%` replaced with `"%.4f"` so a
  whole number would still compile as a float).

**Tried:** lift 2.7 first: at noon the rags got close to the sprinter's pale skin and the holes
stopped reading. 2.3 keeps them apart (bleached rag luminance about 0.47 in sRGB, under bone).

**Shots** (lavapipe Forward+, a bare stage, sprinter left and walker right, before | after):
project files `zombai/sprinter-pale-rags/noon-before-after.png` and `night-before-after.png`.
At night the sprinter now reads clearly lighter than the walker under moonlight.

**Tests:** `test_world_sprinter_body`: the sprinter's material carries the bleach, a walker's and
a traveller's don't, bleaching is paler and greyer but never white, and the far rag equals the
near sum; the shader carries `RAG_LIFT`. Full unit suite green locally (1381 tests, with the 2 new ones, at lift 2.7; the sprinter and real-body tests rerun green at 2.3).

**Next for world:** camera solids for placed workbenches, or the prop scatter speed follow-up.
