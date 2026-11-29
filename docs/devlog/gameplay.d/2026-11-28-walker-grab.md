# The first walker is a real threat (ws/builder/walker-grab)

**What:** qa's night runs saw four bare-handed haymakers put a walker down before its grab ever
closed: the server staggered on every heavy blow (`server.gd` passes `stagger = kind == "heavy"`),
and a haymaker every 0.92 s against a 0.7 s stagger was a stun-lock. Now `Gloam.strike` only lets
a heavy blow of at least `Gloam.BREAK_POISE` (12) break a grab in its windup. Every crafted
weapon's heavy is 16 or more, bare hands' is 9, so with empty hands the answer is to step back
from the raised arms (the telegraph is unchanged at 0.9 s). Outside the windup any heavy blow
still staggers, as before, so armed balance is untouched.

**Why this way:** it is all in `game/shared/gloam.gd` and `game/client/zombai_view.gd`. The
obvious fix (use each weapon's own `stagger` flag in `Server._land_swing`) touches `server.gd`,
which the owner's open thirst PR #252 changes, so I stayed out of it. A damage threshold gives
the same split (fists vs crafted) without knowing the weapon. Kept the night windup as is: a
quicker one would make the telegraph less fair, and fists no longer breaking it is threat enough.

**Client:** `ZombaiView.struck` used to predict a stagger on every heavy hit. On a walker with its
arms raised it now only jerks it (s2c_gloam_hits doesn't carry the weapon) and the next s2c_gloam,
at most 0.2 s later, says whether it reels. The stagger hold no longer hides a raised grab either,
so the telegraph always shows. Cost: a club breaking a grab reads one update late (the jerk and
the thwack are still instant).

**Numbers:** in the unit sim a player standing still throwing haymakers now takes at least one
grab (15) per walker and under 60 health. The bot test's night bots fight bare-handed, so expect
more grabs and maybe a few knock-downs (counted, not failures).

**Skipped from the item:** `c2s_dodge` (a protocol bump; the owner's PR #252 holds the v14 bump),
and checking walkers don't crowd fresh players on a beach (`SAFE_RADIUS` is round the world
spawn only; a fresh-player grace needs `server.gd`). Both are follow-ups.

**Next self:** if the night bot test shows too many knock-downs, lower `GRAB_DAMAGE` before
touching the poise. Once #252 lands, consider moving to the per-weapon `stagger` flag and sending
the weapon in s2c_gloam_hits so the client can predict a broken grab on the frame.
