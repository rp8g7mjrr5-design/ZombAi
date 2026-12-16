## Momentum and the medium roll (owner request, 2026-12-16)
The owner asked for movement and dodge rolling "more like ARC Raiders". Taken as a feel reference (inspired by, never copied): weighty starts and stops, and a roll as the everyday dodge.
- `Momentum` (game/shared/momentum.gd): the held move is eased toward on the client (ACCEL 4/s: rest to a run in 0.25 s; DECEL 6/s: a stop in about 0.17 s; a reversal swings through slow). It runs before Prediction and c2s_input, so the server needs no new state and prediction still matches it. The eased move is re-capped by facing, crouch and guard (`Client._capped_move`), so a turn or a raised guard never runs ahead of the server's cap.
- Not enforced on the server: skipping it only gets you the old instant movement, which is no edge.
- AvatarClips.dodge: medium now plays `_dodge_roll` with its own timing (0.42 s dash); the skimming-dash timeline is gone. Heavy keeps the hop. Tests for the medium clip now check the roll.
- Not done: ARC's sprint roll and "low stamina slows the roll". We have no player sprint yet, and a shorter standing or tired roll would break "every kind clears a grab and a brute's slam". Revisit if sprint lands.
- Next: watch the bot test's prediction error stats; the eased move changes within a tick, so a little more walk timing error is expected, well inside WALK_DEADZONE.
