Done: Arrows stop at walls and built pieces (`MoveSolids`) instead of passing through (follow-up from #421): `ArrowPath.stop` on the server cuts the targets and the arrow's rest, the client cuts the drawn flight (claude/project-thread-iq7c4q)

Follow-ups:
- [ ] A thunk and a quiver where an arrow strikes a wall (client: Sfx and a short shake of the shaft), so a blocked shot reads as one.
- [ ] Playtest `ArrowPath.AIM_RISE` on the islands' hills: too lenient and arrows pass through crests, too strict and uphill shots die.
