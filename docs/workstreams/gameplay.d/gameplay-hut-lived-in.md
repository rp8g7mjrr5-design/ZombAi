Done (part): "The hut lived in, in the bot test", the first half: the build bot lays its bedroll inside its hut, comes to on it after a knock-down and reads the hearth's faster healing by its brazier (claude/project-thread-1omjvp)
`/raise bedroll` lays it in the hut on the foundation's top; gameplay_build checks the shelter reading on the bedroll and the mend rate off two /vitals readings.

Follow-ups:
- [ ] **The hut lived in, the rest** (the other half of the item): the build bot leads a walker over its stake pit (it falls in, `BuildPieces.spring_pits`, and climbs out), and logs off so a walker stands at its wall doing no damage (the offline guard, `BuildPieces.guard_offline`), checked on the relogin's s2c_pieces. *Fun: proves a camp keeps you alive, not just that it stands.*
- [ ] The restart check's chest walk can start inside the hut now (qa_restart): walk out through the doorway first (its middle, then the chest), so `chest=walk_cut` doesn't grow.
