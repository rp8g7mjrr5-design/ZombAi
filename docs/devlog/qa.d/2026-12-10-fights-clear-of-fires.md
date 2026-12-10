# The fights clear of fires (builder, ws/builder/fights-clear-of-fires)

**Picked:** qa's top item, "Main's flakes, 2026-12-10", the half #605 left open: on main at 8045bdc (CI run 48546234104) bot06906_8 failed 16 checks at once: its sprinter "never swiped us in 6 s", "still standing after 6 haymakers: Sprinter 4: 14/14 health, 8.4 m from you, hunt", "closed at 0.3 m/s"; then "no answer to /gloam brute", "/gloam", "/gloam hound", "/gloam swat", "/gloam check"; and seven "sent creature N ~131 m away, beyond the view (150.3 s in)". `main` is green now (#605), so this was the top unblocked item. Owner threads are busy on v4 places, combat feel and base defence; this only touches `tests/`.

**The cause, one root, three symptoms**
1. *The sprinter couldn't reach the bot.* A walker never comes within `Gloam.FIRE_KEEPAWAY` (6 m) of a lit campfire (`Gloam._move`: heading into a ring, it stops at its edge). Bot *_5 kindles a fire in the bots' 60 m roaming disc and it burns for 4 world hours; if *_8 picks its sprinter fight within about 13 m of one, the sprinter hunts at the ring's edge and never swipes. Reproduced in a headless probe: a fire 3.5 m in front, 2 m beside or 3 m behind the bot holds a bound sprinter 9.5 / 5.75 / 3 m off, in "hunt", 0 grabs; no fire, it swipes 6 times in 8 s. The CI artifact (server log) was out of reach from this session (blob host not allowed), so the fire near *_8 is inferred from the identical symptom, not seen.
2. *Every later /gloam "had no answer".* `Server.gloam_command` answers any summon with the status of your bound walker while it still stands ("Sprinter 4: ... hunt."), and the sprinter behaviour left it standing after failing. So brute, crawler, hound, swat and check never saw "A ... rises" and timed out.
3. *The wildlife "beyond the view" at 150.3 s.* The still-hunting sprinter later caught the bot and knocked it down (qa_fun_metrics: dead time from 149.9 s; sacks dropped 2 but gameplay_vitals' knock-downs 1). The come-to moved it, but only gameplay_vitals' own `/hurt 1000` set `knocked_down_at`, so the view check had no teleport grace.

**What changed (tests only)**
- `bot.gd`: keeps `lit_fires` from every s2c_campfires and `nearest_fire_m()`; any `Vitals.KNOCKED_DOWN_TEXT` sets `knocked_down_at`, whatever caused it.
- `bot_behaviour.gd`: `clear_of_fires(summon_m)` / `fire_clear()`: no lit fire within `FIRE_KEEPAWAY + summon_m + 1.5 m`. All 24 behaviours that raise a walker with `/gloam` wait for it in the same gate as "wildlife_stalking" (the bot roams meanwhile); `gameplay_legged` and `gameplay_bow` use `SUMMON_FAR` (their walkers rise 15 m off).
- `gameplay_sprinter.gd`: a failed fight sends "/gloam rest" (`_lay_to_rest`), so one failure stays one failure; its two "didn't reach us" failures now print the nearest lit fire.
- `tests/unit/test_qa_fights_clear_of_fires.gd`: the mechanism (a fire near us holds it off, a fire `fire_clear` calls clear doesn't), the rule, the wire reading, the rest on failure, any knock-down noted.

**Not changed:** the game. Fires keeping the dead back is the design (Ember keeps them wary); the bound /gloam walker already ignores the ashore grace as a test, but making it ignore fires would hide a real rule from the tests that check it.

**Note to next run:** the `client_dodge` 1.79 m one-off is still open (backlog note). If a `/gloam` fight ever reports "nearest lit fire" under 14 m again, `clear_of_fires` isn't reaching that behaviour.
