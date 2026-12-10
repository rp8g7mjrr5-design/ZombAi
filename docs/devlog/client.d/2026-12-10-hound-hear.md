### Hounds hear a runner (2026-12-10)

- The client fills `ZombaiFigures.loud` with every avatar moving faster than `HoundBody.PRICK_SPEED` (3.2 m/s on the feet: a run, not a walk). `_hear` finds the nearest within `PRICK_RANGE` (18 m) and remembers when and from which bearing.
- While the hound is unaware (wander, drawn) and heard something within `PRICK_HOLD` (2.5 s), `prick` eases in at `PRICK_IN` (6/s, fast) and out at 2/s: head up past the timed listen's pitch, turned up to `PRICK_TURN` towards the noise, chest lifted, legs still. A hunting hound already has you and isn't changed.
- Purely a tell: the server still decides when a pack wakes. It answers last night's follow-up ("tie the listen to the player's noise"). The hearing test's settle check lands on purpose in the sniff part of the hound's own `SNIFF_BOUT`, since the timed listen also lifts the head.
