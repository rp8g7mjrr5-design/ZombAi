# Week 01 devlog: The Dead Bite Back (provisionally "The Beach Pays Out")

## Weekly review, Wednesday 2026-12-02: "The Dead Bite Back"

Week 01 runs 27 Nov to 3 Dec (weeks start Friday). This review ran on Wednesday the 2nd, the
day before the week ends, because that is when the routine fired; anything that lands on
Thursday still goes under Week 01's heading and the release keeps updating. 29 PRs merged
since the Week 00 review: 15 from the builder, 10 from the owner's threads, 4 from the
integrator. The headline, renamed from the provisional "The Beach Pays Out", is **The Dead
Bite Back**: eight of the builder's fifteen PRs made the Zombai a real threat (guarded ruins,
a grab fists can't break, a dodge, a knock-down sack, cloth, night rounds), and that is what a
player feels most from one session to the next. The beach still pays out, and it leads the
intro of the patch notes.

**What shipped, by area**
- **Gameplay:** ruins guarded by grade (#265), a real grab (#266), a workbench you build and set
  down (#267, protocol v15), a quiet first minute ashore (#269), the dodge on Space (#270, v16),
  the knock-down sack (#271, v17, migration 0010), cloth and the cloth bandage (#276), night
  rounds (#277). Owner: thirst and the waterskin (#252, v14).
- **Client:** wash ashore in about 2 s on a return visit (#278), character creation polish
  (#281), the kit in your hand in the world (#282). Owner: craft from the pack with your figure
  in it (#261), grass that thins instead of popping (#260), realistic characters (#273),
  left-click placing (#279).
- **World:** loot in the shipwreck and the shack (#258), camera solids for ruins and wrecks
  (#259), roadside shrines with three loot spots (#283). Owner: island generator v3 with biomes
  and real hills, live from the 3 December wipe (#262).
- **QA:** the torch-after-gather save check (#263, owner thread), the ashore-grace bot check
  that re-asks a dropped command (#285).
- **Docs (owner):** the base building plan (#272), the combat plan (#274), the builder budget
  raised to 35 PRs a week and 5 runs a day (#284).

**Fun check.** Main's latest bot test (1a08cbc, green), compared with last Friday's 78684c2:
first reward median 9.7 s (was 8.8; worst 12.4, was 9.6), 8.6 rewards a minute (was 8.25),
longest gap between rewards median 43.9 s (was 39; worst 56.8, was 61). The numbers are flat
because CI's bots still play Ashgrove, not the island, so they miss most of this week (beach
loot, guarded ruins, the island's landings). By reading the changes, a fresh character's first
minute is clearly better than last week: the wreck's sea chest and the drowned sailor are
searchable within seconds of waking, the Zombai leave you that minute to do it, you craft a
club from your pack on the spot and see it in your hand. The bots' fights: 27 swings, 16
refused, 2 hits, 1 kill; worth a look in qa's "armed nights" (refused swings are probably
reach or stamina, not checked).
- **Most fun thing added:** the fight has stakes. A walker's raised arms now mean something,
  Space gets you out, and going down costs a sack you walk back for.
- **Most boring or slow thing left:** the fight answers late on your own screen. Your swing
  and your dodge wait for the server's round trip before anything moves, and there is still
  no way to answer a grab except backing off or dodging. Client's top two items are now the
  dodge on screen and the swing on the press; gameplay's top two are the block and the parry
  (combat milestone 1, owner-approved).

**Didn't work / known bugs**
- `main` went red once (b43a88a, the shrine's push run, 2 Dec): `gameplay_ashore_grace` lost a
  `/gloam status` to the chat cooldown over WebSocket. Fixed by #285 (re-ask up to 3 times);
  green again from 3f65c3b. Same flake shape as `gameplay_vitals` in #175.
- The HUD still says "Ashgrove" on the island (client item 4; worth doing around the wipe).
- First joins still take 6 to 7 s; only returning joins are about 2 s. The island's draw is
  client's fifth item, the prop scatter world's fifth.
- The ember glow is still on resource nodes, against owner direction 11 (no magic). It has
  waited since 26 Nov for #241, which landed long ago; it is now world's first item.
- CI has never played a v3 island, and v3 goes live tomorrow at the wipe. qa's first item.
  The wipe itself is also untested end to end in CI (qa's second item).
- The live server can't be reached from the review's sandbox, so its health was judged from
  main's green CI and Railway's wait-for-CI rule. CI's own deploy job is skipped by design.

**Budget.** The budget week that ran Wednesday 25 Nov to Tuesday 1 Dec (Chicago) saw 22
builder PRs: 18 by Tuesday morning against the old cap of 21, then 4 more after the owner
raised the cap to 35 on Tuesday evening (#284). The new budget week began today: 0 of 35 by
Chicago time. (The budget check's date compare uses UTC, so it counts #283 and #285, opened
on Tuesday evening Chicago time, in the new week: 2 of 35.)

**Notes for next week**
- The wipe is Thursday 3 December at 19:00 UTC. If anything about it goes wrong (characters
  not carried over, the new island failing to build), fixing it beats everything else.
- Keep the builder on the fight first (client dodge and swing, gameplay block and parry),
  then world's no-magic pass, then the island and wipe in CI.
- Days survived is new on gameplay's backlog (roadmap Phase 2), shown only at dawn so it
  never puts words on screen in a fight.

## Weekly review close-out, Friday 2026-12-04

The Wednesday review named the week two days early; this is the Friday close-out the procedure
expects. Week 01 (27 Nov to 3 Dec, Chicago) ended with **68 PRs merged**: 33 from the builder,
19 integrator runs, 16 from the owner's threads and the reviews. The headline stays **The Dead
Bite Back** (renaming a published release for the same week would only flip-flop), and it fits
even better now: Wednesday and Thursday gave the fight its answers.

**Landed after the Wednesday review, by area**
- **Gameplay:** hold right click to block and hold left click for heavy (#301, protocol v18),
  the parry (#303), a hit sound per weapon and target (#305), back where you logged out at the
  waterline (#308), the slower marsh wade (#317), days survived (#318, migration 0011).
- **Client:** the dodge on the press (#291), the swing on the press (#297), hit-stop, camera
  kick and the grab's red edge (#299), the HUD, map and dial name the island (#310).
- **World:** woodcutter's huts (#288), abandoned villages (#293) with a broken chapel and bell
  tower (#295), about a fifth off the island's prop scatter (#313), reeds and lily pads in v3
  marshes (#316).
- **QA:** the island in the bot test, v2 and v3 (#306), and the WebSocket buffer fix for the
  island flake that turned `main` red on Wednesday (#312).
- **Owner:** "a little magic is fine" (#289): the ember glow on nodes stays.

**The wipe.** The first monthly wipe was due Thursday 3 December at 19:00 UTC, moving the live
world onto generator v3. Main stayed green and Railway redeployed after it (the integrator's
digest, 4 Dec); no playtest reports came in. Nothing in CI drives a wipe end to end yet, and the
live server can't be reached from the review's sandbox, so the wipe itself is unverified here.
qa's second item is the restart-and-wipe bot check.

**Fun check** (main's bot test at 4969224, green, against Wednesday's 1a08cbc): first reward
median 9.08 s (was 9.7; worst 13.2, was 12.4), 8.96 rewards a minute (was 8.6), longest gap
median 42.0 s (was 43.9; worst 51.8, was 56.8). The island bots now report too: first reward
about 6 s and a wooden axe in their hands in 11 to 24 s on both islands, a returning login in
0.09 s of server time. Server: 1.5 ms a tick (peak 2.4 of a 50 ms budget), 74 kbit/s down a
player. The bots' fights are still poor: 22 swings, 16 refused, 2 hits, 1 kill, the same shape
as Wednesday's; nobody has checked why (qa's first item now).
- **Most fun thing added:** the parry. A guard raised in the last instant throws the grab off
  with a crack and a free swing, so the walker's raised arms are now a read, not just a threat.
- **Most boring or slow thing left:** joining after an update. The island cache is keyed by the
  client build, and the game updates several times a day, so most real joins are first joins at
  6 to 7 s on a loading screen. Client's top item now keys the cache on the generator's own
  sources instead.

**Didn't work / known bugs**
- #319's first CI run failed on `gameplay_pack_grid` after a reconnect; #321 showed it was the
  bot remembering a stack that had been crafted away, not a lost move (hard rule 1 holds).
- Bot swings refused 16 of 22 (above). A first join still takes 6 to 7 s. CI plays two island
  seeds, not the five Phase 1 asks for. The far `Carved` hood still reads poorly.
- The live island is v3 now, so v3 is frozen like v2 was: world's "deer on the hills and dune
  relief" moved behind a v4 generator for the 7 January wipe, and every backlog says so.

**Budget.** The budget week that began Wednesday 2 December (Chicago) has 20 builder PRs so far,
all merged: 20 of 35, with Saturday to Tuesday left. At the builder's five runs a day it will
reach the cap around Monday.

**Notes for Week 02**
- Week 02 opened as **Made It to Morning** (provisional; the dawn line #319 and the dodge scuff
  #322 landed on Friday). The real headline will likely be the hand bar and the sprinter.
- Order: gameplay's Combat 3 to 6 (hand bar, wear and repair, the sprinter, the night skirmish
  in CI), with client's hand bar and sprinter on screen and world's sprinter figure; client's
  cache fix first of all; qa's armed nights, then the restart-and-wipe check.
- The owner's #314 is open and changes `real_body.gd` and `real_sculpt.gd`: the sprinter's
  figure must not touch those two files while it is open.
