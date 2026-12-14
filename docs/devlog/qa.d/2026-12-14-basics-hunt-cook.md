# The basics run, part 2b: the hunt and the cook (claude/project-thread-wlg5io)

**What a player feels:** nothing new on screen; the promise is that the first hunted meal
(bow at the bench, a grazer from range, meat over the fire, eaten) can never silently break.

**What landed** (`tests/bot_test/behaviours/qa_basics_run.gd`)
- Three new steps after `eat`: `bow`, `hunt`, `cook`. `cook` left PENDING; only `night` is
  pending now. `fun_report.BASICS_*` and the run's log line follow.
- `bow`: gathers for a short bow, a second campfire and 8 arrows (`bow_short`, two crafts of 4),
  walks back to where it stood when the bench went down, makes the bow and the fire at the
  bench, the arrows in hand, and holds the bow (`_hold`, which now serves the club too;
  `bar_slot_for` never puts the bow over the club). `_play_craft` takes a count now, so a
  second arrow craft waits for the pack to grow instead of timing out.
- `hunt`: the nearest grazer on `s2c_wildlife` that isn't fleeing, else the nearest herd home
  from `Wildlife.spawns()`. It stops at `SHOOT_FROM` 16 m (alert ring 13), stands
  `SHOT_SETTLE`, aims where the grazer will be after the 0.9 s full draw (`lead`, velocity from
  two wire samples) and checks the line with `ArrowPath` (a tree or a rise: step across 3 m).
  A full draw is 22 against 12 hp, so one arrow brings it down; the hunt is timed when raw meat
  lands in the pack. A walker within `ON_US` while camping, crafting or hunting: the club goes
  back in hand for the fight (`_defend`).
- `cook`: if the camp's fire is within 40 m and `s2c_campfires` says it outlasts the walk back by
  30 s, walk to it; else set the carried fire down here. Then `c2s_place("cook")`, wait for the
  cooked meat in the pack, and eat (the server eats cooked meat first): hunger up ends the run.

**What didn't work first**
- Run 1 (enet, landing 0): one arrow, one grazer, but the bot pressed cook twice: the yes came
  before `s2c_inventory`, the next frame saw no cooked meat and cooked again ("no_raw"). It now
  waits for the pack after a yes (`_cooked_at`).
- Run 1's hunt took 134 s: the herds were 400+ m back from the ruin's camp. Walking back to the
  camp's fire on a far hunt could outlive its 400 s burn, hence the carried fire.
- Run 3 (websocket) washed up on another landing and wandered 240 s without seeing a grazer.
  Probe (seed 1126): v3's five herds all ring the first landing; from the other six the nearest
  home is 1006 to 2387 m off. v4: 63, 352, 478, 409, 331, 632, 406 m. That's a real basics gap
  for players too (filed in the backlog note). The bot now skips the hunt and the cook when no
  herd home is within `HUNT_REACH` 700 m and reports why (`skipped`); `basics_problems` and the
  fun report treat a skipped step as reported, not missing.

**Local runs** (seed 1126 v3): enet, landing 0: ... camp 151.8, eat 174, bow 224.1, hunt 357.8,
cook 358.2 s; 1 shot, 1 hit, cooked at the carried fire, hunger 60 -> 100. Two more runs (enet and
websocket) landed elsewhere: bow at 182 and 206 s, hunt and cook skipped (nearest herd 1264 and
1383 m), no failures.

**Next self:** the hunt plays about one run in seven until the herds are near every landing (or
the basics run moves to v4 at the wipe); see the backlog note. Part 3 (the first night) can
start from the same camp.

**CI time:** the Bot tests job took 17 min of its 25 on main today. A run that skips the hunt
adds about a minute (the bow's gathering); a full hunt from landing 0 about 3 min; the worst
case, a hunt that times out (`HUNT_TIMEOUT` 200 s), about 4.5 min. If the job nears 25 min,
split its phases across two runners (parked qa item).
