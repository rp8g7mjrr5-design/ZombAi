Owner playtest, 2026-12-17 (project thread): "I crafted a spear and it's in my hand but I
don't use it." Not a backlog item; a bug fix.

**The bug.** The server swung the spear fine (reach 2.7/3.0 m, damage, all of it), but the
body never used it: `AvatarClips.swing` had only the bare-hand clips. A tap played the "light"
jab, which punches with the **left** arm, while the spear sat in the right hand; a hold played
the haymaker, which swung the 1.9 m shaft round like a club with the point at the sky. So it
looked like you weren't using the spear at all.

**What shipped**
- `AvatarClips.clip_for(kind, weapon)`: a spear plays "thrust" on a tap and "lunge" on a hold;
  a bow "shoot" (moved here from `client.swing_clip`); everything else as before.
  `client.swing_clip` still turns a heavy at a grounded Zombai into "finish" for every weapon.
- `AvatarClips.spear(heavy, ...)` and `spear_ready()`: side-on ready stance (chest turned right,
  left shoulder and foot forward), the right hand draws back past the hip in the windup, then
  snaps the shaft straight out as the chest turns into it. The lunge turns and sinks further
  and steps the lead foot longer. Same keyframe shape as the other swings (ready, draw, drive,
  follow, ready), so hit-stop, cancel and the upper-body layer over a run all just work.
- The wince treats "lunge" as heavy.
- `anim_strips.gd` has `spear_light` and `spear_heavy` (stone spear in hand, the real
  `Weapons` timings). Before/after strips: project files `animation/spear-thrust/`.

**What tripped me (notes to self)**
- The shaft runs at right angles to the fist (`HeldItems.GRIP` turns item +Y onto the hand's
  +Z), so a straight arm holds the spear pointing **up**. The wrist ("hand", +X flexes the point
  down) has to fold about 1.0 to 1.2 to bring it level. Rule of thumb that the test checks:
  upper arm x + elbow + hand + spine x + chest x near 0 keeps the point level.
- Spine/Chest **+y turns the chest left** (right shoulder forward). My first pass had every
  turn backwards: the windup pointed the spear across the body to the left.
- The left hand doesn't quite sit on the shaft; at play distance it reads, but a real
  two-handed grip would need an IK-ish solve for the left arm. Not worth it yet.

**Follow-ups**
- A club or an axe on a tap still plays the left-fist jab, the same bug in a milder form:
  give one-handed weapons a right-hand forehand for "light".
- A spear's "finish" is still the overhead chop; a downward stab would read better.
