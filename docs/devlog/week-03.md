# Week 03 devlog: Walls That Stand

## Weekly review, Friday 2026-12-18: "Walls That Stand"

Week 03 ran 11 to 17 Dec (weeks start Friday). **100 PRs merged**: 39 from the builder, 8 from
the integrator and 53 from the owner's own threads (one or two PRs each, about 45 threads; combat
feel and the roll on `claude/project-thread-3zpbmg`, `-c5w9m2`, `-2d51dy`, `-t368yx`, `-1suv16`
and `claude/roll-arc-*`, v4's grim places and first-landing speed on a dozen more). The provisional
headline holds: **Walls That Stand**. Solid ruin walls (#611), then trees, boulders, birches, the
beach landmarks, palms and the resource nodes (#616, #617, #618, #621, #634), and no searching
through walls (#676) changed how every minute on the island plays: doors and gaps matter, a trunk
is cover, an arrow can be screened. It is the most player-visible change of the week. The fight's
new weight (the roll, aimed swings, blows on what you saw, directional knockback, the spear) is a
close second and leads the patch notes' second section.

**What shipped, by area**
- **Gameplay:** solid trees, boulders, birches, beach landmarks, palms and nodes (builder #616 to
  #621; owner #634); the crouch (#631, protocol v28); a herd near every v4 landing (#650); no
  searching through walls (#676). The owner's threads remade the fight: blows land on the frame
  and a jab knocks back (#610), a slower, weightier dodge (#678), aimed swings and fists (#699),
  blows on what you saw (`SwingTrack`, #709), knockback the way the weapon moved (#712). The hut
  lived in (#688), the stake pit (#690), the island sack walk (#673) and the hound's tree turn
  (#689) went into the bot test.
- **Client:** about 20 landing PRs, nearly all the builder's: the island file now carries the
  flora, forest, ruts, field walls, country dressing, ruins, beaches, the start terrain, solids and
  road dressing, and opens on every core (#624 to #713). The owner's threads: momentum on your
  feet and a real roll (#683, #698, #701, #708), the spear's thrust (#707), five whole fingers
  (#711), the brute's footfalls (#666), new keys (#675). The builder drew the hearth ward (#694).
- **World:** loot for every place, the beach you wake on too (#630); v4's landmarks that bite back
  (#637, #643), worn road verges (#642), the risen dead's groan (#672); a first landing quicker by
  well over a second on both generators (the coast on every core #647, node, forest, flora, grass
  and birch skips #639, #640, #653, #656, #660, #665, #682, #685, #692, #715), and the fade over
  the first frame (#664).
- **QA:** the basics run bot, the week's biggest proof: one fresh bot plays look, landing, tools,
  ruin, loot, camp, meal, bow, hunt, cook and the first night, on v4 (#632, #645, #648, #649,
  #669); a real server restart (#681) and a monthly wipe (#687) mid-run; unit tests a third faster
  (#620, #623); and a long run of flake fixes (#622, #625, #641, #651, #655, #657, #659, #670,
  #677, #684, #706, #716).

**Fun check.** Main's latest bot test (615a615, green, 18 Dec), against last week's (fe8fae4):
first reward median 8.8 s (was 8.9; worst 12.8, was 10.4), 8.7 rewards a minute (was 9.1),
longest stretch without a reward median 33.9 s (was 40.7; worst 47.4, was 53.5). The night: 4
bots swung 31 times, struck 22 and put 12 down (1.8 blows a down; last week 43 swings, 22 hits,
11 down), and met 10 grabs with 1 parry and 3 dodges. The basics run played every step: ruin at
65 s, loot at 80 s, camp and a meal at 2 minutes, a hunted and cooked grazer at 3 m 18 s, the
first night held at 6 m 40 s. A fresh character's first minute is about as quick as last week,
but every minute after is better: the dead stretch is 7 s shorter, swings land more often (22 of
31 against 22 of 43), and walls and trunks make each fight a place, not a flat field.
- **Most fun thing added:** fighting round things. Backing through a cottage door with a walker
  on you, ducking behind a palm from a hound, rolling out of a run and coming up swinging, a
  haymaker that throws the walker into its neighbour.
- **Most boring or slow thing left:** the first landing on a new island. Rolling a 3 km island
  still takes about 9.4 s on v3 and 12.8 s on v4 on the timing box (world devlog 2026-12-14, CPU
  time before threads), several seconds behind the "Washing ashore" screen even after this week's
  cuts. Return landings are well under a second now, but on 7 January every player's first landing
  is a fresh v4 roll, and the server's boot rolls it too. It now leads world's backlog, ahead of
  the shader warm.

**Didn't work / known bugs**
- `main` went red 18 times out of 86 finished CI runs since 11 Dec (14 more were cancelled by a
  newer push), nearly all bot-test flakes after the scenery went solid (bots pressed against
  benches, trees and their own walls). Each was fixed within the day; the last (#715, a dodge into
  the hut's own wall) by #716 at noon today.
- Server cost rose: 3.28 ms a tick (peak 5.25 of 50), was 2.6 (peak 4.3), and memory peaks at
  209 MB; the bot test's perf notes flag both as over 1.5x their old baselines. Still far inside
  the budget, but it grew with the solids and the extra bot phases; a qa item now measures where
  and re-baselines.
- Phase 1 is still current: five seeds in CI (CI plays seed 1126 on v2, v3 and v4 only) and a
  first landing under 3 s are open. Five seeds had fallen out of every backlog; it is back at the
  top of qa's.
- The Week 02 release on GitHub kept its provisional title "Made It to Morning" (CHANGELOG says
  "Hold the Camp"): the release workflow only names the week at the top of `CHANGELOG.md`, and
  review sessions may not edit releases. Left as is; the notes inside are right.
- Two owner PRs are open and untouched: the axe at your side (#700, auto-merge on) and "only the
  brain" (#667, open since 15 Dec). When #667 lands, gameplay's parked island-fall check applies.

**Budget.** The budget week 9 to 15 Dec saw 38 PRs on `ws/builder/` branches against a cap of
35; a few of them came from the owner's Sunday four-builder round (claims like
`claim/builder-first-landing`), which used builder branch names, so the scheduled builder sat at
about its cap. The budget week that began Wednesday 16 Dec has 13 of 35 so far, all merged.

**Notes for Week 04**
- Week 04 opens with no heading yet; the integrator opens it with the first merge (#715's
  boulder skip). Forecast focus: close Phase 1 (five seeds in CI, a first landing under 3 s), more
  on a Tolling night, and the protocol bump bundle.
- When a builder PR comes from an owner-started round, name its claim and branch outside
  `ws/builder/` (or note it in the PR) so the budget count stays the scheduled builder's own.
- Week 05 should freeze v4: render budget and landing time on a few v4 seeds before the 7 January
  wipe.
