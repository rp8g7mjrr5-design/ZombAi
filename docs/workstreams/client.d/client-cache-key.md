Done (part): Narrow what churns the island cache key (follow-up from #326) (claude/project-thread-xo2ti5)
GameConfig is out of the rolling code (Ashgrove's numbers moved to WorldDefaults), so a protocol bump keeps the cached island.

Follow-ups:
- [ ] The Palette half: read CoastDress's and Flora's colours at draw time instead of while rolling, so a colour tweak keeps the cached island too. *Fun: a look update never slows your landing.*
- [ ] Before "the island's draw in about a second" can cache `NodeProps.layout`: split NodeProps' pure `parts()`/`layout()` into its own procgen script (no NodeFx, Motes, Lamps), so it can be a `WorldCache.ROOTS` entry without pulling client code into the key.
