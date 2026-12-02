Done: **Basics 3: the island in the bot test** (first slice) (ws/builder/island-bot-test)
An island phase on a v3 and the live v2 island: bots wash up, pick the beach, make a wooden axe by hand, log back in with it; logins timed.

Follow-ups:
- [ ] **The island in the bot test, part 2:** one island bot walks to the nearest grade 1 ruin and is met by its guard, searches a beach loot spot (`BeachGen.loot_spots()`) and a roadside shrine, and makes a wooden pickaxe for the beach stones; switch `craft_haul.gd`, `client_craft_window.gd`, `feedback_check.gd` and `test_qa_craft_haul.gd` to `Crafting.workbench_xz()`. *Fun: the whole first hour on the island is tested, not just the first minute.*
- [ ] A client smoke shot on the island inside the render budget (the rest of the island item).
