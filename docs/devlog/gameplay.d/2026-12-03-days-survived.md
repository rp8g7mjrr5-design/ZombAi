**What:** "Basics 2: days survived" (roadmap Phase 2), the server half. `Nights` (`game/shared/nights.gd`)
counts the nights a character lives through, per character, per world, with the best run kept
across wipes. Add-only migration 0011 (`days_survived`, `best_days_survived`, `night_seen`,
integers defaulting to 0), the same three keys in `CharacterData` (`days_survived`, `best_days`,
`night_seen`) and so in `JsonStore`. Sent in `s2c_needs` as `days` and `best_days`: at login,
the moment a dawn counts, and after a knock-down. No protocol bump: `net_play.gd` already tells
clients to ignore keys they don't know, and the needs icons read their own key only.

**The rule, and why:** the item says a night counts "if you were online for part of it and never
went down". A night's id is the day number of the morning that ends it, so every server agrees
with nothing stored. `night_seen` holds the night you were seen in (> 0), or minus it once you
went down in it (< 0, so living on through the rest of that night can't win it back). It is
settled at dawn while online (`_tick_vitals`, saved at once so a crash can't take a night back),
or at the next login if you logged out before dawn. A knock-down at any time ends the run
(days to 0); I read "best run" as meaning runs end, and a fall is the run ending. A wipe
(`WorldWipe.on_login` washed you up) starts a new run and keeps the best. A night id from the
future (a clock moved back) is cleared without counting.

**Dev hook:** `/vitals days` reads "Days survived N (best M)."; `/vitals days night` counts you as
out in the last night that ended, so a bot can test it without waiting 40 minutes.

**Tests:** `test_gameplay_nights.gd` (ids, dawn, logging out before dawn, the knock-down, the
wipe, old saves, the migration, the JSON store round trip, the server at dawn and after a fall,
the dev hook). `test_gameplay_hunger.gd`'s two exact `s2c_needs` checks now include the two new
keys. Bot behaviour `gameplay_days.gd`: every bot checks every `s2c_needs` carries days with
0 <= days <= best and the best never drops; bot `_4` counts a night with the hook and finds its
best again after the reconnect. 45 s 8-bot websocket bot test passed, and some bots really
lived through a night in it (best_seen 1).

**Not done:** the client doesn't show it yet (request to client). Other players can't see your
count; a server list or a roster column could later.

**Next self:** if players farm nights by logging in for a minute each night, require a few
minutes online in the night (store the seconds seen, not just the id).
