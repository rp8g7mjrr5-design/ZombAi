# Week 02 devlog: Hold the Camp (provisionally "Made It to Morning")

## Weekly review, Friday 2026-12-11: "Hold the Camp"

Week 02 ran 4 to 10 Dec (weeks start Friday). It was the biggest week yet: **288 PRs merged**,
26 from the builder, 7 from the integrator and about 255 from the owner's own threads (base
defence on `claude/project-thread-xo2ti5`, 65; combat feel on `claude/project-thread-iq7c4q`, 51;
the traveller's look and motion on `claude/project-thread-hu76gr`, 42; about 84 v4 places on
`claude/world-*` branches; the rest smaller threads). The headline, renamed from the provisional
"Made It to Morning", is **Hold the Camp**: from Wednesday on you can build a hut, stake land,
wall it, ward it and defend it on a Tolling night, which is the heart of the game (Phase 3) and
the most player-visible change of the week. The dawn line stays in the intro.

**What shipped, by area**
- **Gameplay:** combat milestone 1 finished by the builder (the hand bar #324, wear and repair
  #329, the sprinter #331, the night skirmish in CI #335 and #336, stamina on the press #337 and
  #340, a town-edge wake #608). The owner's threads did the rest: base building 1 to 6 (#403 to
  #417 and on: solids, the structures table, the hammer, doors, chests, walkers that bash), base
  milestone 2 (the claim, stone, palisade and gate, braziers, barricades, stake pits, the alarm
  drum, the hearth ward, bedrolls, threat, the Tolling), new dead (hounds, brutes, crawlers, the
  clumsy dead), the short bow, ground drops (#352), others see what you hold (#357), the weight
  dodge and close call (#342), and a deep fight (ambush, sneak, shove, riposte, follow-through,
  falter, flank, the quake).
- **Client:** the hand bar on screen (#325), updates keep your island (#326), the menus and title
  screen (#338, #339, owner), the traveller close-up (#314, owner) and some 40 motion and look
  PRs from the owner (wade, winded, warm hands, hoods in four wools, the jolt and the twitch, the
  hit knock-back), and the builder's landing caches (#511, #609).
- **World:** the sprinter's figure (#330, #332, #334); every place on the live island has its
  set piece and loot by place; about 40 new place kinds wait in generator v4 for the 7 January
  wipe (tar kilns, bell pits, fish weirs, ice houses, tree lookouts, hay meadows, fords with
  paths and more).
- **QA:** armed night bots (#328), the night fight proven every run, the walk back to your sack
  at night (#458), and a run of flake fixes (#527, #605, #606, #607).

**Fun check.** Main's latest bot test (fe8fae4, green), compared with the 2 December review:
first reward median 8.9 s (was 9.7; worst 10.4, was 12.4), 9.1 rewards a minute (was 8.6),
longest stretch without a reward median 40.7 s (was 43.9; worst 53.5, was 56.8). The night
fight is the big change: 4 night bots swung 43 times, struck 22, put 11 down, parried 4, blocked
1 and dodged 2, against last week's 27 swings and 2 hits. Server cost is flat at 2.6 ms a tick
(peak 4.3 of 50) and 77 kbit/s down a player. A fresh character's first minute is about as quick
as last week; the difference is what comes after: a weapon in your hand by choice, a camp you
can build by the first evening, and a night that has several kinds of dead.
- **Most fun thing added:** your own camp under siege. Hammering up walls at dusk, a brazier
  lit, a walker beating on your door while you stab it from behind a barricade.
- **Most boring or slow thing left:** the island's scenery is still walk-through. Trees,
  boulders, wreck hulls and the fishing shack stop nothing, so after the ruin walls went solid
  (#611, the owner's playtest) the rest of the world feels like a stage set, and a tree is no
  cover. It now leads gameplay's backlog. Close second: a stretch of about 40 s with no reward
  in the bots' sessions (they walk between nodes); worth watching once real players are on the
  island, not a backlog item yet.

**Didn't work / known bugs**
- `main` was red often: 30 of 144 finished CI runs on `main` failed this week, nearly all bot or
  smoke flakes under load (icon shelf, dodge desync, feedback timing, a stalled sprinter fight),
  plus one GitHub startup failure on 7 Dec that left #342 merged but not deployed until the next
  server change. Each was fixed within the day (#336, #426, #527, #605, #606, #607, #613), and a
  broken runner apt source was hardened in #614. qa's "keep main green" item stays near the top.
- The builder hit its cap: the budget week 2 to 8 Dec used 34 of 35 PRs, and the builder sat
  idle from Monday evening until Wednesday.
- Owner-thread volume outran the backlogs: the integrator folded about 230 PRs in two days and
  parked dozens of follow-ups. Backlogs are back at about 8 each.
- Known: walk-through scenery (above); a door's open state isn't saved; the restart is a unit
  test, not yet a real restart in the bot test; CI plays two island seeds, not five; a first
  landing still rolls the island (return landings are under a second of build).
- Phase order drifted: Phases 2 and 3 are mostly built while Phase 1's last two done-when items
  (five seeds in CI, a first landing under 3 s) are still open. Phase 1 stays "current" by the
  rule, and both items are in qa's and client's backlogs.

**Budget.** The budget week that began Wednesday 9 December (Chicago) has 11 builder PRs so far,
all merged: 11 of 35, with Saturday to Tuesday left.

**Notes for Week 03**
- Week 03 opened as **Walls That Stand** (provisional, the integrator's: solid ruin walls #611
  and blows that land on the frame #610). Solid trees, boulders and wrecks fit it; the basics run
  bot or the crouch would also make a good headline.
- Order: gameplay's solid scenery first, then the crouch; qa's real restart and wipe and the
  basics run bot; client's landing work; world's v4 loot and v4 landing speed before the wipe.
- The 7 January wipe moves the live island to v4. Week 05 should freeze v4 and check its render
  budget and landing time on a few seeds.
