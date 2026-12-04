# A scuff of feet as a dodge lands (ws/builder/dodge-scuff, 2026-12-04)

Item: client backlog "Basics 2: a scuff of feet as a dodge lands" (follow-up from #291).
Picked as the top basics-tagged item that needs no island bot test and touches nothing the
owner's open PR (#314, `real_body.gd`/`real_sculpt.gd`) changes. Fun: the dodge was a whoosh
and then silence; now the push and the landing are two sounds, so the dash has weight and
you hear it end the instant you can act again.

- `Sfx.dodge_scuff(wet)`: two heel thuds 45 ms apart (lead foot, trailing foot, 78/68 Hz)
  plus a gritty skid of low-passed noise with random grit flecks, 0.24 s. Wet: deeper
  plops that sink in pitch and a burbling slosh, 0.32 s. Peak about the steps' (0.3 full
  scale), about 1.3x+ a step's energy (unit-tested), seeded so it never changes.
- `Footsteps.pick_land` / `land`: heard like a step (yours flat, others' on their 3D voice
  within `HEAR_RANGE`), `SCUFF_DB` (+4 dB) over a step, wet where `Wade.wading`. Reuses the
  avatar's footstep voice (polyphony 2), so no new player node.
- `client.gd _show_dodge` starts a `Dodge.DASH_SECONDS` timer with a per-avatar
  `dodge_token`; a refused press (your predicted dash taken back) bumps the token, so a
  dash that never happened doesn't land. A refusal arriving after 0.25 s would still have
  played the scuff: acceptable, the dash did show.
- Tests: `test_client_dodge_scuff.gd` (length, peak, clean end, heavier than a step, wet is
  its own sound, hearing range, a marsh pool on seed 1126 splashes). Bot: `client_dodge`
  fails if a settled dodge would land silently; stats `landings_heard`, `wet_landings`.

Not done: no ears-on listen (headless box). If it reads too loud next to the whoosh,
lower `Footsteps.SCUFF_DB`; the sound itself is fine to keep.
