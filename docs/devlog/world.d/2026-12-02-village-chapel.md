The rest of "Basics 4: the abandoned village": its far landmark, the last part of the item.

- **A chapel, not a barn.** The item allowed a church or a barn. I picked a chapel every time:
  farmsteads already have a barn, so a barn silhouette would not tell a village from a
  farmstead at range, and a square tower is the one shape nothing else on the island has.
- `RuinLayout.village()` adds a `chapel` piece at the plan's `gap` (+-0.1 rad), 18-21 m from
  the well, door (+z) to the green within 0.12 rad. Size 5.8-6.6 x 9.5-11 m, a 3.6-4.0 m tower
  behind the far end, 12.5-14 m tall, one belfry face (`broken`, 0-3) fallen. It is drawn from
  the rng **after** the rubble's seed, and its two loot spots (a chest beside the altar, a body
  face down in the aisle) are appended **last**, so every house, spot and `"<ruin_id>:<index>"`
  searched key on the live v2 island is unchanged. `test_the_chapel_moved_no_spot_the_village_had`
  pins three seeds' spots from before this PR (#293) to the centimetre.
- New constants: `VILLAGE_CHAPEL_YARD` (35 m: the chapel and tower stay inside it; the pad is
  42 and flat) and `CHAPEL_WALL` (0.7 m). `VILLAGE_YARD` (26) still bounds the houses.
- `RuinKit._chapel`: dressed stone (`DRESSED`, a little paler than the cottages), three window
  gaps a side with piers broken to different heights, a front gable of eight thin courses with
  the top one or two gone (five thick steps read as a ziggurat in the first shots), 2-3 rafter
  couples left standing, slate heaps and fallen rafters on the floor, pews in two rows with an
  aisle (some gone, some tipped), a stone altar, the tower's four faces (the nave-side face
  closes the back wall's middle, so nothing overlaps coplanar), a belfry beam, the bell on its
  side in the grass (`BELL`, bronze gone green-brown) and stones at the tower's foot. Walls,
  gable, rafters and tower are drawn far (900 m). About 80-100 parts; a village is now well
  inside the test's 450.
- First pass had the tower at 10-11 m: from the green it hid behind the 7.4 m gable. 12.5-14 m
  and a lower gable pitch (0.7) fixed it; from 140 m the tower is the one thing on the skyline.
- Gameplay needs nothing: `all_loot_spots()` reads the plan, the server fills the two new spots
  from the grade 2 table, `WorldSolids.landmark_solids()` gives the camera the walls. Additive
  on the live island like #293. Walls still don't block movement (Building 1). No protocol,
  save or migration change, so no local bot test (CI's plays Ashgrove, which has no ruins).
- Shots (opengl3, seed 1126, first village), before/after at noon, golden hour and night: wide
  (from the green), close (the door) and far (140 m): `/mnt/project-files/world/village-chapel/`.

Next for world: marsh dressing or the prop scatter speed-up (both basics 3).
