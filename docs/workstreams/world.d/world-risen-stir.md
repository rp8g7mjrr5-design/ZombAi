Done: **Watch the risen dead on a real client at night** (ws/builder/risen-stir, claude/project-thread-ueyj1o)
Rendered on v4 (1126, 3 km) at night. The battlefield's fallen and the lime pit's dead are drawn lying from their first frame, with no stander snapping flat, so no "start lying" pose is needed. The feeding ground's pack idles round the carcass rather than milling. One fix shipped: the risen played a fall thud for a fall nobody saw, and now they stir with a low groan instead.

Follow-ups:
- [ ] The feeding ground's hounds can stand inside each other while they idle round the carcass (seen once in 12 s at seed 1126's first ground: two bodies overlapping). Spread their idle spots, or keep them `SEPARATE` apart while they wander. *Fun: a pack reads as three dogs, not a tangle.*
- [ ] The rigged "/gloam feeding" pack has no carcass under it on the real client (the carcass belongs to the place). That only matters for shots: render the pack at a real ground (the scratch render in the devlog note does this).
