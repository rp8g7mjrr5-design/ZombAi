## 2026-12-09 — two bot-test flakes that blocked merges

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay"); the
coordinator asked for this first because it was failing other threads' PRs (410, 414) and main._

1. **"[gameplay_gather_v3] cancel test: ended moved while standing still"** (bot *_3, on and off).
   The server ends a gather "moved" for more than walking: a dodge, a raised guard, a
   knock-down (Server.dodge_request, block_request, knock_down). Only /hurt's and
   Return to Spawn Meadow's were forgiven. Bot *_3 also runs gameplay_gloam (dodges, guards,
   three grabs), and any stray Zombai can knock a worn bot down. Now gameplay_gather_v3 notes its
   own dodge (s2c_dodge), raised guard (s2c_block) and knock-down line, and forgives a "moved" or
   "far" end within 3 s of one (`forgiven_moves`). The server ends the gather before it sends the
   cause, so a "moved" end now waits `CAUSE_WAIT` (0.5 s) before it's judged.
   Tried first: reading it as gameplay_brute or gameplay_bow borrowing the gather bot mid-gather.
   They borrow only through `ready_to_lend()` (between gathers) and run on *_8 and *_2, not *_3,
   so that wasn't it.

2. **gameplay_brute: "slam landed through our dodge", "never slammed our guard"** (main at 6d87aed).
   The brute fight runs after the sprinter and the first walker on bot *_8, so the bot can start
   it worn down. Hunger's slow wear can also tick during the dodge window, and any drop counted as
   the slam. Now:
   - a new dev command, `/vitals heal`, sets full health and stamina and clears winded;
   - `BotBehaviour.heal_for_fight()` sends it before each scripted fight (sprinter, brute,
     crawler, hound, bow, the first walker), but never while gameplay_vitals is still checking
     that health holds at 70;
   - only a drop of at least half the slam counts as the slam landing;
   - a knock-down mid-test is counted as skipped, not failed.

Not mine and not touched: "players off the ground on built floors" (397d6f8) was the backlog
thread's, fixed in its PR 412.
