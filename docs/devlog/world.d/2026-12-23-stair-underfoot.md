### Feet on the mound stair (ws/builder/stair-underfoot)

**Picked** after skipping the feeding ground's pack: it needs `gloam.gd`, which the owner's #667 holds.

**Checked first.** A traveller on the proudest tread of seed 1126 stood shin-deep in it (0.35 m), so it shows.

**Built.** `MoveSolids.floor_at` also reads the mound stairs. `RuinParts.stair_floor` gives one row per tread
(top height and sideways lean) and feet go straight from one row to the next, so the climb is smooth.
- `_mound_stair` and `stair_floor` share `_stair_lie`, so the floor can't drift from the drawn logs. All the
  bailey's drawn parts match the old ones to the millimetre on seeds 1126, 7 and 42.
- It stops nobody and adds no land, prop or wire change. From more than `STEP_UP` below you are not lifted.
- A rotted-out tread is walked over level; the gap is one 0.46 m step.

**Measured.** 3 to 5 ms once a world (first `floor_at`), then about 0.2 us a call more (1.9 to 2.1 us).

**Tested.** All 2,692 unit tests, and a 45 s bot test with 8 bots (no wipe, restart, cap, tool, craft or
chat-gate phase; CI runs those). No new bot behaviour: no bot goes to a motte, and the unit test walks
the server's own step (`settle`) up and down three lines of every stair on three seeds.

**Not done.** Walkers are still drawn on the hill under the treads (follow-up in the backlog note).

Shot: `/mnt/project-files/world/stair-underfoot/before-after.png`.
