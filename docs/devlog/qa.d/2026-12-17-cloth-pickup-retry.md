Red `main` first (builder step 4): CI run 50107632351 on 92526a5 (#705, a client-only change to
the road dressing) failed one bot check: `bot_3: [gameplay_gloam] walker 13 went down and left no
cloth (the first in a login always does)`. Builder run, 2026-12-17 13:07 Chicago.

**What a player feels:** nothing directly; fixes reach players again (a red `main` holds every
deploy and release until it is green).

**What the stats said:** `cloth_pickups=1 cloth_toasts=0`. The walker went down, the bot pressed E
once, and no cloth toast came. The run's artifact (server log) can't be downloaded from this box
(the blob host is blocked by the session's network policy), so I could not see the `[gloam] ... put
walker 13 down, its cloth falls` or `[pack] ... picked up` lines. #705 touches no server or bot
code, so this is a race, not a regression.

**Ways one press can miss, all in the server as it is:**
- `_on_place` drops a c2s_place sent within `PLAY_REQUEST_GAP` (0.1 s) of the player's last one,
  with no answer at all; any other behaviour on bot_3 sending c2s_place then eats the press.
- `pickup_request` takes the *nearest* stack within `GroundDrops.REACH`, not the cloth: anything
  else lying at the bot's feet is taken first, and its toast is not the cloth's.
- The bot only knew "no toast", so it could not say which.

**What shipped (tests only):** `gameplay_gloam` presses E again every `PICKUP_GAP` (0.6 s) until
the cloth's toast comes, inside the same `CLOTH_WITHIN` (3 s, so up to five presses). It keeps the
last `s2c_drops`, and the verdict now tells two failures apart: no cloth ever lay within
`REACH + 0.5` of the bot (the first-down rule broke: same message as before), or a cloth lay in
reach and every press failed (new message, with the refusal reasons). New stat
`cloth_on_ground`. Unit test `tests/unit/test_bot_gloam_cloth_pickup.gd` drives the behaviour with
a fake bot: the retry, the stop after the toast, and both verdicts.

**Not tested locally:** the behaviour runs only in long runs (>= 120 s, after the reconnect), and
CI's bot test took 21 minutes; CI's PR run is the real check. No changelog fragment: nothing a
player sees changed.

**Next self:** if `gameplay_gloam` fails again with "left no cloth", it is real (no cloth was on
`s2c_drops` near the bot): look at `_walker_spoils` and whether another behaviour put a walker
down earlier in bot_3's second login (`gloam_downs` counts every down in the session). If it fails
with "lay in reach", the refusal reasons say whether it was "none" (server position off from the
bot's) or the rate gap.
