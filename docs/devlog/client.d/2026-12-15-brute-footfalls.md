# The brute's footfalls (claude/project-thread-x0mb9k)

Client backlog item "The brute's footfalls" (follow-up from the brute's heavy walk, 2026-12-09).

- `Sfx.brute_step(variant)`: 3 variants, 0.34 s. A sub thump at 44 to 52 Hz whose pitch sags a
  quarter over 0.2 s (the turf giving), under a short dull crunch of twice low-passed noise.
  Peak about 0.55 full scale, faded out (no click).
- `ZombaiFigures.footfall(prev, cur)`: -1 / 1 when the stride crosses `STEP_PHASES` (0.25, 0.75),
  where `ZombaiBody.lumber` sinks deepest onto a leg (`abs(sin(TAU * phase))` peaks). Ignores
  standing still and backwards jumps.
- Each brute gets its own `Feet` AudioStreamPlayer3D (unit_size 6, heard to 40 m, -3 dB), so a
  footfall never cuts off its groan on the `Voice` player. Only in the walking states
  (wander, drawn, hunt, wary) and at 0.25 m/s or more.
- Dust: 4 clods from under that foot, one pooled MultiMesh of 24 (`StepDust`, one draw call,
  no shadows, made once at setup), 0.55 s life (art bible section 10, gone in about half a
  second), peak 0.15 m radius, sand-to-haze. None when the foot is in the water (`Wade.wading`).
- Shots (lavapipe Forward+, a flat sand plane, so the clods read lower than they will on turf):
  `/mnt/project-files/animation/brute-footfalls/` (before left). The puff is a whisper: a few
  pale clods round the heel. First try (3 clods at 0.1 m) didn't show at 4 m; doubled.
- Offline render note: the `smin`/`smax`/`eval` SCRIPT ERRORs from the dressing threads show in
  any `zz_*` render that builds a brute, as on main before (client devlog, 2026-12-10).

Next self: if a pack of brutes ever walks together, the `Feet` players are per brute, so fine;
check on a real night that the thud doesn't mask the walkers' groans (it sits below them).
