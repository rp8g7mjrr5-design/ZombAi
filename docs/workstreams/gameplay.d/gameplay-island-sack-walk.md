Done: "Basics 2: the sack on the island in the bot test, the bot half" (claude/project-thread-72ammv)
A new island fall phase (beside the basics run, v4, Zombai out by day): a bot seeded with wood and stone draws the first Zombai at its nearest Quiet ruin 30 m off the pad, is knocked down, comes to a short walk off, waits out a Zombai over the sack, opens it and its pack grows.

Follow-ups:
- [ ] The island fall phase plays one landing per run (the bot's name picks it). If it ever flakes, give it a fixed landing by index (seed_armed `--world` plus a `--landing=<n>`) so a failure can be replayed.
- [ ] Once the owner's "only the brain" work lands (#667, limbs and crawlers), check the island fall still falls to a whole walker and not a crawler that can't grab.
