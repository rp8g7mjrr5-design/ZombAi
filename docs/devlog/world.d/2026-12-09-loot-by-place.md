## Loot by place

- `Loot.PLACES`: per ruin kind, extra `[item, min, max, weight]` entries drawn together with the grade's table (`table_for(grade, place)`). `Loot.place_of(spot, ruins)` gives a spot's ruin kind, and the server passes it to `roll` in both the search and `/loot`. A place not listed, or a spot outside any ruin, keeps exactly its grade's table, and `roll` without a place behaves as before (default argument).
- This is live on the v3 island too (its places are the same kinds); it's a loot change, not a world change, so nothing moves and nothing is stored.
- Weights are modest, so the grade still decides quality: e.g. the old mine adds stone 22, pickaxe 8, torch 10 to grade 3's 92. The test checks a mine crate holds stone in over 15% of searches, an abbey never does, a hunter's blind sack has over twice a farmstead's hides, and the barber-surgeon's bodies give cloth bandages.
- No bot behaviour: the bot test runs on Ashgrove, which has no ruins; gameplay_loot's stand-in chest ("test:0") has no place, so it is unchanged.
- Next: the orchard's extras get apples once the apples item is on main (PR 383); the manor (PR 387) and the battlefield (PR 385) get their own lines when they land.
