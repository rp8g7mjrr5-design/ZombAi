Done (in part): **Basics 3: the prop scatter in half the time** (ws/builder/props-scatter-speed)
About 20% off `Props.scatter` on the 3 km islands (v2 1.36 s to about 1.05 s, v3 1.66 s to about 1.37 s) and 5 to 8% off `Flora.generate`, tree for tree identical; not yet half.

Follow-ups:
- [ ] **The prop scatter, the rest of the way to half** (follow-up from ws/builder/props-scatter-speed): what is left is about 10 µs of GDScript per `Terrain.height` (25k land tries plus 16 per beach ring that can't exit early, about 2k rings) and `biome_for` on every land try. Ideas, each held by `test_world_props_speed.gd`: share the angle between `IslandGen.shape` and `cliff` inside `land`/`_land3`, read the lakes' wobble once (not per lake) and only within reach, and a reject for `y < KINGDOM_WATER - 0.2` before `biome_for`. *Fun: the island is there the moment you land.*
