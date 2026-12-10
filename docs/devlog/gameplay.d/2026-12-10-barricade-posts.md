## Barricade end posts (building lane, 2026-12-10)

Barricades join end to end (BARRICADE_SNAP), but where two met, at a corner especially, the two logs just ended in the air beside each other. `BuildPieceProps.parts` now gives each barricade a post under each end of its log (BARRICADE_POST 0.15 m, down to 0.3 m under the ground right under it, up 0.2 m past the log, with a pale sawn top): 4 more boxes, 17 a barricade, under MAX_PARTS 24.

- I didn't make it a real "corner post" that knows its neighbour: `parts(p)` sees one piece, and passing the neighbours in would change every caller. With a post at every end, a joint stands on a pair of posts side by side, which reads fine.
- First try at 0.18 m looked chunky beside the 0.1 m stakes; 0.15 is better. The box mesh tapers a little to the foot, so the pair at a straight joint reads as one stump. That's fine for a grounded look.
- Screenshot: `building/barricade-corner.png` (an L corner and a straight run).
- No collision change: the posts sit inside BARRICADE_HALF.
