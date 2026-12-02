# Coming back where you logged out (ws/builder/back-where-you-logged-out)

**What:** `Server.place_on_this_world` used to send anyone saved less than 0.3 m above the
water to the world's spawn, which on the 3 km island can be the far side (found by qa's island
bot test, #306). Now:
- inside the map and at or above the waterline (`height >= water_level`): left exactly where
  they were, so tidelines, banks and fords come back as saved;
- inside the map but below the waterline (wading): moved to the nearest point at least 0.3 m
  above the water within 60 m (`Server.nearest_dry`, rings 2 m apart outward, ring points
  about 2 m apart, at most about 3,000 height samples, once per login and only for a wet save);
- past the border, or with no dry ground within 60 m (out in a lake or the sea): the world's
  spawn, as before. Ashgrove still never moves anyone. Only `x`, `y`, `z` change.

**Why these numbers:** 0.3 m above the water for the landing matches benches and campfires'
`DRY_ABOVE_WATER`, so where you come to is somewhere you can build. 60 m covers any river,
ford or beach shallows; further out you were really at sea and the spawn is the honest answer.

**Bot test:** `qa_island.gd`'s `DRY_MARGIN` went from 0.6 m to 0.05 m (the item asked to drop
the guard; 5 cm just keeps float rounding at the very edge from moving a bot by a hair, which
the 5 cm reconnect check would call a lost position). Bots still don't wade, because a bot in
the water now comes to on the nearest dry ground, which is a real move.

**Tests:** new `test_logging_out_at_the_water_comes_back_on_your_own_shore` (tideline stays;
shallows go to dry ground within 60 m, standing on it, pack untouched, stable on the next
login). The older under-water and past-the-border test still holds. Unit tests 1249 pass;
45 s 8-bot websocket bot test passed. Not run locally: the island phase (CI's full run has it).

**Next self:** if players log out on rafts or deep in a lake later, a "nearest shore" past
60 m might be friendlier than the spawn; not worth it now.
