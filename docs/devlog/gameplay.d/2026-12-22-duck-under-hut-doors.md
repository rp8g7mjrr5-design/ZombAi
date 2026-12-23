### Every log hut's door was shut (ws/builder/duck-under-hut-doors)

**Picked** "No reaching through walls, the test's flood" (basic 4, landmarks with loot). Several
items above it need files in the owner's open PRs (#667, #700) or a protocol bump.

**Found.** Walking straight at the door of every hut on seed 1126: 0 of 6 let you in on v3 (the live
island), 0 of 19 on v4. A hut's lintel log hangs at 1.66 m and a body is 1.8 m tall, so
`MoveSolids` stopped you in the open doorway. Most hut crates could still be searched from the
step, through the door, which hid it. On v4, seeds 1126, 7, 42 and 2026 had 11 loot spots nobody
could reach: ten in log huts, one sack under a fallen stable roof in a manor.

**Built.**
- `MoveSolids.RUIN_DUCK` (1.55 m): a ruin part whose underside is at least that high over the
  ground stops nobody. It was `BODY_HEIGHT` + 1 m. The walls under a wall's upper blocks still stop you.
- `RuinLayout._barn_floor`: the sack in a manor's or inn's stable lies in the half still standing.
  v4 only (v3 has neither place). It draws the same random numbers, so nothing else moves.
- `tests/unit/loot_walk.gd` replaces the old 0.3 m flood. It walks from the loot outwards on a
  0.15 m grid, moving each point clear of the walls as your body is, so narrow and angled doors
  open, and it uses `ReachSight`, so it can't reach through a wall. All 454 spots on the full
  1126 island take about 10 s; the old flood did three kinds.

**Checked.** Every ruin loot spot on v4 1126, 7, 42, 2026 and 31337 at 3 km, and on v3 1126, can be
walked to, and so can every beach spot. CI holds v4 1126 at 3 km and the other four seeds at 1.5 km
(`test_qa_five_seeds` now takes about 30 s here).

**Notes to next self**
- Your head and a 1.66 m lintel overlap by about 14 cm as you pass. Not looked at on a real client.
- One townhouse door in 1126's market town is barred by a barricade: that is its design, and its
  loot has another way in.
- The dead use the same solids, so they can follow you into a hut now. A hut is no longer a safe
  box, though it never was one you could get into.
- `move_solids.gd` and `ruin_layout.gd` are in the island file's key, so the first landing after
  the update rolls the island once more.
- No bot walks into a hut on the wire; the unit test uses the server's own `Movement.step`.

**CI went red once, for another reason.** Both tool-gate bots timed out walking to node 403 on
Ashgrove, which has no ruins, so this change can't reach it. They walked dead straight, and stopped
between 2.4 and 3 m from the node (after the reconnect the server still answered the press). The
likely cause is another bot's camp in the way; CI's logs can't be downloaded from here, so that
is not proven. A 4 m wall 2.4 m short of the node gives the same symptoms in a unit test. The
walk now steps round, as `qa_gather_ledger`'s does, and a timeout says where the bot stopped.
