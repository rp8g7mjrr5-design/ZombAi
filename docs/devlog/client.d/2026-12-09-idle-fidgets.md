# Idle fidgets

- `AvatarClips.idle(t)` adds one small upper-body gesture every `FIDGET_PERIOD` (13 s) at a
  hashed moment in each period, eased in and out over `FIDGET` (1.8 s): a glance back over a
  shoulder (alternating sides), a shoulder roll, a neck stretch. None in the first period, so
  stopping never starts mid-gesture. Upper-body actions (swing, block, draw) cover it as before.
- Tried and dropped: a thumb hitching the pack strap. Without IK on the hand, two tries put the
  arm out to the side like a wave; the neck stretch replaced it.
- `fidget_at(t)` is pure, for the test (counts, every kind, the head's speed under 2.5 rad/s).
- Shots: `/mnt/project-files/animation/idle-fidgets/` (still, glance, roll, stretch mid-way).
