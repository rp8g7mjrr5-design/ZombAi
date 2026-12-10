# Followed through (2026-12-10)

- **What:** `Gloam.strike` stamps `staggered_at` on every heavy that staggers; a heavy within `FOLLOW_UP` (1.3 s) of that, on a walker or sprinter that isn't already down, trips it (`TRIP_SECONDS`, open to GROUND_HEAVY) instead of staggering it again. Returns `felled`; the server logs "[gloam] X followed through: walker N goes over". Not a brute (steady branch comes first), a hound or a crawler; a bare haymaker on a walker winding its grab still shrugs off (the poise branch comes first). The trip here skips the crawl chance a stumble-trip rolls.
- **Why:** haymakers were a flat count (four bare-handed). Now rhythm matters: a bare heavy cycle is 0.92 s, inside the 1.3 s window, so heavy, heavy, finish drops a walker in three (9 + 9 + 18). Pressure pays.
- **Bot:** `gameplay_follow_through` on *_1 after gameplay_kick: `/gloam reel` rigs a walker 1.3 m off already reeling (Server.REEL_RIG_SECONDS 1.0); one bare haymaker must strike it and the wire must show "trip".
- **Watch:** gameplay_gloam's haymaker fight now usually trips its walker on the second blow; it only checks the walker goes down within MAX_SWINGS, which this helps.
