# The basics run, part 2a: make camp and eat (ws/builder/basics-camp-eat)

**What a player feels:** nothing new on screen; the promise is that the first camp and the
first meal (bench, fire, eat) can never silently break, because one bot plays them every run.

**Split.** The backlog item was "cook and eat": hunt a grazer, bench, campfire, cook, eat. The
hunt doesn't fit one run: by day a grazer bolts at `Wildlife.BOLT_RADIUS` 4.5 m, outside a
club's reach (1.9 m), and the only daytime kill is the short bow (bench, 3 ash, 4 fibre, plus
arrows and aiming). So this run ships the camp and the meal, and "cook" stays in PENDING as
part 2b (the bow hunt and the cook). Called it, wrote it down, moved on.

**What landed**
- `qa_basics_run.gd`: two new steps after the loot, `camp` and `eat`. `camp` gathers wood and
  stone for `CAMP` (workbench, campfire; `camp_short`), makes the bench in hand, sets it down
  (`c2s_place("workbench")`), turns round (the bench is 2.4 m in front, too close for a fire),
  makes the campfire at it and sets it down lit. A refused spot turns a quarter and retries;
  every fourth refusal walks 6 m on (`PLACE_SHIFT`), up to `PLACE_TRIES` 12. `eat` eats what
  the pack holds (the loot often gives berries), else picks scrub for berries, and waits for
  s2c_needs to show hunger up. Walkers within `ON_US` are fought first while camping.
- Gathering is now `_gather_for(short)` with `node_gives()` (item or a kind's `also` extras,
  pickaxe for stone, never tier 2 nodes), shared by the wood step and the camp.
- Server: `--hunger-start=N` (test only, a CLI flag with no environment variable, so it can't
  be set on Railway): a new character starts at N hunger. The basics server runs with 60
  (`BASICS_HUNGER`; fine tier, under `FULL_AT` 95 even after berries).
- `BASICS_PLAY` 200 -> 320 s (the camp's gathering is about 60 s).

**Local run** (seed 1126 v3, enet): ruin Roadside Shrine 238 m off; look 2, pickaxe 29,
weapon 29.1, fight 43.1, ruin 74.3, loot 76.9, camp 135.4, eat 135.5 s. 13 gathers; place
refusals node 5, bench 1; ate berries from the loot, hunger 56 -> 66. No failures.

**Next self:** part 2b is the cook: make a short bow at the new bench, arrows in hand, and
shoot a grazer from outside its alert ring; then `c2s_place("cook")` at the fire and eat the
cooked meat. Part 3 (the first night) can follow straight on from this camp.
