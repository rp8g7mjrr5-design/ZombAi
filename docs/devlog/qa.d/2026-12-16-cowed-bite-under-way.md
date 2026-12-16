# The cowed pack check excuses a bite already under way (claude/project-thread-inxpa0)

**Why:** `gameplay_cowed` failed three CI runs, one of them on `main` (49712486381 on 16615aa,
49730180265, 49389125525): "cowed hound N came in to 0.9 m (1.0 m) within 2.0 to 2.5 s of its
packmate falling". The 2026-12-16 fix before this one (timing the watch from the send, not the
answer) did not stop it: run 49730180265 already had it.

**Cause:** the server (`Gloam._cow_pack`) calls off darts, never a bite that is already wound up:
a hound in "grab" lands its bite and then stands in "recover" for 0.6 s at about 1 m before it
springs back out. The bot decided "a bite was under way" from the last wire frame *before* it
sent `/gloam fell`, and only from "grab". On a busy CI server the command reaches the server's
turn a good while after the send, so a packmate that darted in and wound up in between was
cowed mid-bite, stayed close, and failed the check. A cowed hound can't start a new bite
(no dart before `HOUND_COWED`, and `_hound_hunt` returns before the grab check when it isn't
darting), so any hound the wire shows mid-bite between the send and the answer is one of those.

**What:** `gameplay_cowed` keeps `_committed`, the hounds the wire shows in "grab" or "recover"
from the last frame before the send until `COMMIT_SLACK` (0.3 s) after the answer. Those are
counted (`biting_at_fell`) and not watched; every other packmate is still failed if it comes
within its bite's start less 0.4 m, and a bite is still failed if no packmate had one under way.
Two static helpers (`bite_under_way`, `came_in`) carry the rule, and
`test_gameplay_cowed.test_the_bot_excuses_only_a_bite_already_under_way` runs the real `Gloam`
with a packmate mid-windup at the fell and reads the wire the way the bot does.

**The real cause (found when CI failed again on this PR, run 49751524959, "hound 10 came in to
1.0 m within 2.2 s", nothing mid-bite):** a game bug in `Gloam._move`. A hound circling its ring
that runs into a trunk took the walkers' detour, a quarter turn off its way, and on a ring a
quarter turn points straight at the prey: it ran in to about 1 m without a dart and stood at the
player's feet. A scratch sweep of 600 Ashgrove spots, fell times and bearings found 53 such
hounds; with the fix, none. Fixed: a circling hound ignores the detour turn, and when a trunk
stops it on its ring it circles back the other way (`orbit` flips). New unit test
`test_a_trunk_on_the_ring_doesnt_turn_a_cowed_hound_in` replays five of those spots.
The bite-under-way excuse above is kept: it is still true of the server.

**Owner's work:** `game/shared/gloam.gd` and `game/server/server.gd` are in the owner's open #667,
so the first fix stayed in the bot. The real fix has to be in `gloam.gd`: it changes only
`_move`'s detour lines (about 1068 and 1100), which #667's hunks don't touch, so the two merge
cleanly. Telling the bot which hounds were mid-bite in the `/gloam fell` reply would still be
exact but touches `server.gd`; leave it unless the check flakes again.

**Branch:** built from an owner-started project thread, so it is on `claude/project-thread-inxpa0`
(the session's branch), not `ws/builder/`.
