# Spears drawn over the shoulder (follow-up from the draw motion)

- `AvatarClips.draw(t, back)`: the reach key becomes an over-the-shoulder reach
  (`DRAW_BACK_X` -2.3, `DRAW_BACK_ELBOW` -2.25, the chest turning into it); hang, present and
  carry are shared, so both draws end the same.
- `HeldItems.FROM_BACK` (the two spears) and `drawn_from_back(id)`; `AvatarAnimator.draw(from_back)`
  keeps it in `action_args`; `client` passes it for your own hand bar and for others' `s2c_held`.
- First pass at -2.5/-2.1 put the forearm out flat behind the head from the side; pulled in.
- Shots: `/mnt/project-files/animation/draw-from-back/` (the reach at the swap moment, from the
  side and behind; spear left off so the arm reads).
