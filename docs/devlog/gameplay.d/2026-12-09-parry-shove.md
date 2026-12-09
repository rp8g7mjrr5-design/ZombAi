## Parry shove (2026-12-09)

- `Gloam.parried(state, id, now, from = null)`: with the parrier's position it also starts a shove of
  `PARRY_SHOVE` (0.35 m) through the shared `_shove` helper. Brutes never.
  Old callers without `from` keep the plain reel.
- `_move` reads the per-walker `shove_m` (defaults to STAGGER_SHOVE for walkers shoved before this
  shipped). `_shove` also clears `knocked`, so "once per shove" is really per shove now; before, a
  walker could only ever knock a given neighbour once in its life.
- First tried 1.0 m (more than a heavy blow, "the parry pays more"): it put the walker 2.5 m off, out of
  bare hands' reach (1.4 + 0.45 radius), so the parry's promised free swing needed a step in. Cut to
  0.35 m, which a unit test holds inside a fist haymaker's reach from GRAB_START.
- Bot: gameplay_gloam reports `parry_shoved_m` and fails under
  0.12 x PARRY_SHOVE, the same slack as the bow's shove check.
- Tests: `tests/unit/test_gameplay_parry_shove.gd` (5).
