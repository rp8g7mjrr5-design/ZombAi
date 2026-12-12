Done (part 3 of 3): "The beach landmarks are solid" (ws/builder/solid-beach)
Landmark parts moved to shared `BeachLandmarks`; `MoveSolids.beach_solids()` makes hulls, ribs, the boat's sides, pier piles, whale ribs and skull and the shack's walls stop players, the Zombai and arrows. With parts 1 and 2 this finishes "Trees, boulders and the beach landmarks are solid".

Follow-ups:
- [ ] **The wreck's stem post and the pier's deck** (only if playtests ask): the stem rears at about 0.5 rad off upright and the pier's deck stands over your head on the shore, so the ruins' rule (`ruin_part_box`) leaves both walk-through; a leaning-post solid and a deck you can walk out on (a top in `MoveSolids`) would finish them. *Fun: you can walk out to the end of the old pier and look back at the island.*
- [ ] **WorldSolids reads BeachLandmarks** (client, tidy): the camera's landmark solids still go through `BeachProps.landmark_parts`, which forwards to the shared parts; nothing to fix unless BeachProps grows another layer.
