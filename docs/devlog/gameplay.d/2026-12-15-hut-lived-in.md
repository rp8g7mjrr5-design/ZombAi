## The hut lived in, first half (claude/project-thread-1omjvp)
The item had four parts (bedroll in the hut, the hearth's healing, a walker over the stake pit,
the offline half); this run did the first two, the rest are follow-ups in the backlog note.

- `/raise bedroll` (bot test only) now lays the bedroll inside the hut, on the newest foundation,
  `Server.BEDROLL_IN_HUT` (0.5 m) from its middle towards the back wall. The brazier `/raise`
  sets behind the back wall is then about 3.3 m off, inside `Campfires.WARM_RADIUS` (4 m).
- First try sank the bedroll into the foundation: `_plan_bedroll` puts it on the highest floor
  the builder's *feet* reach (`MoveSolids.floor_at`, `STEP_UP` 0.55 m), and on a slope the bot
  stands outside more than a step below the foundation's top (0.62 m on the first spot I tried).
  `build_request` takes an optional `feet_y`, and `/raise bedroll` passes the foundation's top.
  Players' rules are unchanged (they stand in the hut to lay it).
- `gameplay_build` steps 6d and 6e: after coming to on the bedroll, `/raise shelter` must agree
  with `Shelter.roofed` from the bot's own pieces, and must read `Shelter.HEARTH` when it fed its
  brazier. Then `/hurt 40`, wait out `Vitals.COMBAT_SECONDS`, and `/vitals` twice `MEND_WINDOW`
  (6 s) apart: the hp a second must sit over `MEND_SPLIT` (0.75) at the hearth (1.0 expected)
  and under it under a bare roof (0.5). Whole-number health in the answers is at most ±0.17 hp/s
  off over 6 s, so the split has room. New stats: rested_roof, rested_hearth, hut_fallen,
  mended_seen, mend_cut, mend_rate.
- The siege often took the whole hut (the walker broke the foundation under the wall, and the
  wall, doorway and floor went with it; seen in my first local run), so the bedroll had no hut to
  go in. New step 6a, `rebuild`: after the breach the bot raises again whatever of the hut's
  cell (`HUT`: foundation, wall, doorway, floor) is gone. Stats rebuilt, rebuild_refused.
- The mend read 0 hp/s at first: the bot's random wander (bot.gd `_play`, a new heading every
  1 to 4 s) walked it out of the hut during the 12 s wait, because the build bot only zeroed
  `bot.move` once its wait was over. It now holds still every frame while it rests.
- Checked locally with the build bot's steps cut to the camp and the rest (not committed):
  hearth 60 -> 61 -> 67 in 6 s, 1.00 hp/s, `rested_hearth=1 mended_seen=1`. Full-length local
  runs passed but ended early in the long chain (chest out of reach, a missed takedown), so
  CI's runs are the first full ones.
- Counted, not failed: a hut whose floor fell in the siege and could not be built back (the walker can break the foundation
  under the wall on a slope, and the floor goes with it), and a hit or the cap between readings.
- The steps add about 15 s to the build bot's first login; a login that ends first is counted
  as `skipped`, as before. Watch `skipped` and `mended_seen` in the next few CI runs.
- Known: the restart check's chest walk (qa_restart) now starts inside the hut when the run ends
  right after the mend; its straight line to the chest can catch the doorway's post
  (`chest=walk_cut`, counted). The bot's wander usually takes it out first.
- `tests/unit/test_gameplay_hut_lived_in.gd` builds the whole camp through `/raise` on Ashgrove
  (the first spot it tries, (45, 0), works) and checks the bedroll's spot, the hearth reading
  and the two healing rates.
- CI's first run: the new steps all played (rebuilt=1, rested_hearth=1, mend_rate 1.00,
  mended_seen=1), but `client_craft_window` failed on the build bot: its window predicted one
  plant fibre short of what the server had. The craft window only treated /gather, /craft and
  /channel as pack-changing lines that can race a Craft press; the build bot's /raise (lends and
  takes back a piece's cost), /bench and /hurt (a knock-down drops a sack) change the pack too,
  and this PR sends more of them. `changes_pack` now counts them, so a press that races one is
  counted (`raced_presses`), not failed.
