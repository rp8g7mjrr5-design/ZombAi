Item: gameplay "Basics 2, Combat 4: wear and repair" (combat plan decision 4). Picked because the fight is Week 02's focus and this was the top gameplay item; main green, no playtest reports, no open builder PR. The world area's "sprinter's figure" sits under the owner's open #314 (`real_body.gd`/`real_sculpt.gd`), and Combat 5 waits for that figure, so wear came first. Nothing here touches #314's files.

**What shipped**
- `game/shared/wear.gd` (`Wear`): pure rules. State is `{item: uses so far}`, one number per item id, which is enough because the pack holds at most one of each tool and weapon (`Inventory.ONE_ONLY`). Life 150 for wood, 300 for stone (by `stone_` prefix). Cracked at 15% left (the 128th use of a wooden club). `use()` answers "", "notch" (a tenth more worn), "cracked" or "broke"; the server only sends `s2c_wear` on those, never on every blow.
- What counts as a use: a swing that struck at least one target (`_land_swing`, after `Vitals.dealt`), and a finished gather with the tool `Gathering.tool_for` picked (`_finish_channel`). A miss is free. So a break always comes after a blow or stroke has landed, as the plan asks. A swing whose weapon left the pack mid-air wears nothing.
- Breaking: `take_item(item, 1)`, `s2c_wear(left, broke)` and `s2c_hands` again. The hand bar slot keeps the name, faint, like a dropped item (HandBar's existing rule), so the next one you make goes back to the same key.
- Wear is forgotten whenever an item leaves the pack (`take_item` to zero) and when one arrives into an empty count (`give_item`), so a re-made club or a stone axe made from a worn wooden one starts new. The monthly wipe clears it with the pack (`WorldWipe.on_login`).
- Repair: `c2s_craft("repair_<item>")`, so no new request RPC. `Wear.repair_cost` is half of each raw part of the recipe, rounded up, never the wooden tool a stone recipe eats (a stone axe costs 2 stone and 1 fibre). Needs any workbench (`Crafting.near_bench`). Refusals: none, fine, bench, missing, each with words for the bench window's status line.
- Save: `characters.wear TEXT NOT NULL DEFAULT ''` (migration 0013, add-only), `CharacterData.wear`, `PgStore.save_character` `$17`; the JSON store saves the dict as is. Old saves read "" and everything is at full condition (hard rule 6).
- Protocol v20: `s2c_wear(left: Dictionary, broke: String)` on Net/Play, frozen `net_v19.gd`/`net_play_v19.gd`. The protocol test passes locally.
- Client: `HandBarView` draws a soot-dark split with a pale lip across a cracked item's icon (`crack_lines`, no red, no words); `Sfx.crack()` (quiet dry creak, played once when an item crosses into cracked, never at login) and `Sfx.snap()` (a break); the bench window's row for a worn tool you carry turns into a Repair row (half the parts, "Worn, 40% left" or "Cracked, about to break"). The old hint "it never wears out" is gone.
- Dev/bot: `/vitals wear` reads your wear, `/vitals wear wooden_club 3` leaves the club 3 uses from breaking.
- Bot: `gameplay_wear` checks every bot is told its wear at each login and that every `s2c_wear` is well formed (and a break leaves the pack); bot `_4` sends a real `c2s_craft("repair_stone_maul")` and must be refused in words naming the maul.

**Decisions**
- Gathers wear the tool too (the plan says "weapons and tools wear"); at today's node pace 150 chops is a long while, and a stone axe lasts twice that. If it feels short in play, raise `Wear.LIFE` rather than make gathers free.
- Tools-as-weapons (an axe swung at a walker) wear per landed blow like a weapon.
- No wear bar or number on screen: the crack and its mark are the warning, the bench window gives the percentage when you are already at the bench (no text in a fight, direction 10).
- Repair needs only a bench, not the stone tier's bench rule per item: every repair is at a bench, wood included, which is what "repair at the bench" says.

**Tests**: unit 1340/1340 (JSON store) with 18 new in `test_gameplay_wear.gd`; bot test 8 x 45 s WebSocket on Postgres PASSED (`gameplay_wear` told 2 of 2 logins on every bot, the probe refused once); protocol test PASSED. Full 3-minute run and smoke test left to CI.

**Not done / notes to next run**: no noon and night shots of the cracked slot (filed to client). Others don't hear your break (follow-up). The night skirmish should exercise a real crack and break (follow-up for Combat 6).
