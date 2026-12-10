### Winded on the move (2026-12-10)

- `AvatarClips.winded_walk(p, t, speed, w)` reuses `_winded` (the standing hunch and heave) on the move. Its weight is `w * walk`, where walk is `clamp(speed / 0.8) * (1 - run_amount(speed))`, so it's zero standing (the idle already has its own) and zero at a run. On top of that, the spine bends +0.1, the head hangs +0.1, and the upper-arm swing is cut by 35%.
- `AvatarAnimator.body_pose` calls it after `wounded`, using `clock` and the measured `winded` (which already eases off twice as slowly walking as standing).
- First pass at 0.85 of the standing hunch with no extra bend didn't show in the shots, so I added the extra bend and the head hang.
