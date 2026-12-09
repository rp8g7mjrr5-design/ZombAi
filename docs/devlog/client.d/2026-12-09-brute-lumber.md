### The brute's heavy walk (2026-12-09)

- `ZombaiBody.lumber(phase, speed, t, sd)`: the shamble plus weight. The root sinks `LUMBER_SINK` (4.5 cm) onto each leg with `abs(sway)`, the chest rolls (`LUMBER_ROLL`) and twists against the stride, and both arms hang forward and out (0.26 rad) and swing `LUMBER_SWING` against their own side's leg. No reaching arm and no dead arm: the brute's blow is the two-handed slam, so its walk carries both arms.
- `ZombaiFigures.pose_for` uses it for kind "brute" in the walking states; the slam, stagger, stumble and trip clips are unchanged.
- First try had the arm swing sign backwards (an arm swung forward with its own leg, a march); the test pins it to the foot coming through.
- Next: a heavier footfall (a dust puff and thud on each plant) belongs with the sound and effects stream.
