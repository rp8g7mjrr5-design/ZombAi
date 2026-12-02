# Woodcutter's hut set piece (ws/builder/woodcutters-hut)

Took the backlog note's follow-up from the roadside shrine run: "Basics 4: the woodcutter's hut
(grade 1)". Same recipe as the shrine, so it fits one run. The village (grade 2) stays.

- `RuinLayout.woodcutter(layout_seed, site_pos)`: a 3.8-4.4 x 3.0-3.4 m log hut near the
  middle of the 12 m pad, door on the front long side, chimney at a random gable end, a third
  `caved` (the back roof slope slumped inside, the ridge sagging). Chopping block 2.6-3.3 m out
  from the door; log pile against a random side wall (local x along the wall, ends out); 3 to 5
  stumps 5.5-9 m out, kept 2 m clear of every piece and loot spot; one felled trunk 6.5-7.5 m
  behind the hut. Loot: crate inside against the back wall (walk in through the door gap),
  body beside the block, sack past the log pile's back end. Everything inside `HUT_YARD` (10.5).
- `RuinKit._hut/_block/_logpile/_stumps`: kit boxes and cylinders only. Wall logs are
  RuinRound cylinders laid down; the side walls sit half a course up so the corners interlock.
  Chimney is a broad firebox to the eaves then a narrower stack, 4.6 m: the far landmark with
  the roof slopes and ridge (all `far`). About 80 to 100 parts per hut. New colours are static
  vars from Palette (HUT_LOGS, SHAKES, FRESH_CUT); FRESH_CUT first came out at 0.46
  saturation and failed the muted check, so it is lerped further toward ROCK.
- GDScript gotcha: `var a := (lambda.call(...) - pos).angle()` fails to parse ("cannot infer
  the type"), so the hut's local-to-pad helper is a static func (`_hut_at`) instead.
- Gameplay needs nothing new, as with the shrine: `all_loot_spots()` reads the plan, the server
  fills the spots, `WorldSolids.landmark_solids()` gives the camera solids. Adds loot spots to
  the live v2 island's two woodcutter's huts: additive, no terrain or save change. Movement is
  not blocked by the walls yet (Building 1), so the crate inside is always reachable.
- Shots (opengl3 driver, live v2 island seed 1126, first hut), before/after at noon, golden
  hour and night: `/mnt/project-files/world/woodcutters-hut/`. On v2 the huts stand in open
  meadow, not forest, so "clearing" reads as a felled patch; on v3 they are placed on forest.

Next: the village (grade 2), the last part of the item, probably split in two runs (the
houses and well first, the church or barn landmark second).
