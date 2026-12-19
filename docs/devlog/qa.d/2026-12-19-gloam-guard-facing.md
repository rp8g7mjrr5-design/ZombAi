`ws/builder/layout-check` (#722) went red three CI runs in a row on combat bot checks that its
diff never touches: twice `gameplay_gloam` ("a grab on our guard took 15 health, not about 3.8",
then "3 tries to parry walker N all missed the window", "never blocked"), once `gameplay_kick`
(fixed by the run before this one). `main` stayed green, so this is a flake, not the PR.

Cause, read from the code (the bot-test artifact can't be downloaded from the session; its host
is not on the network allow list): the server only counts a guard when `Guard.covers` puts the
walker inside the 100-degree front arc of the yaw the player sends. During BLOCK and PARRY the
bot held `_face`, the line it faced at `/gloam`. Since #720 the dodge heads away from where the
wire shows the walker, which is not always straight back along `_face`, so the walker can close
from the side. A grab there lands in full (15) on a raised guard, and every parry try after it
misses the same way. The stats fit: `grabs_dodged=1`, `guard_up_seen=True`, `grabs_blocked=0`.

Fix: in BLOCK and PARRY the bot turns its guard to the walker as last seen on the wire
(`haymaker_yaw`), as a player would. The failure line now says whether the walker stood inside
or outside the guard's front, so a repeat tells us at once if it's something else (for example
stamina: `Vitals.hit` drops the block when winded). Unit test:
`test_guard_turns_to_a_walker_that_closes_from_the_side`.

Next self: if `gameplay_gloam` fails again with "inside our guard's front", look at stamina and
`winded_until` after the dodge, not facing.
