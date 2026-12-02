# The weapon in your hand in the world (ws/builder/held-in-world)

Item: "Basics 2: the weapon in your hand in the world" (client backlog, follow-up from #261).
Fun: what you just crafted is in your hand on the beach, and a friend's stone axe reads as a
stone axe from across the clearing.

What shipped:
- `game/client/hand_kit.gd` (`HandKit`, pure, unit tested): what each traveller in view holds.
  Gathering shows the tool at work; a swing shows the swung weapon (from `s2c_swing`) for the
  swing plus `SWING_HOLD` (1.5 s); at rest you hold `PackPreview.held_for(your pack)` (the
  same as your pack figure) and anyone else holds the last thing seen in their hand.
- No protocol change. Other players' gather tools are read from the gather's length in
  `s2c_gather_begin`: the server computes it as `GatherChannel.seconds_at(node, inv)`, which
  only depends on the best tool for that kind (`Gathering.tool_for`), so matching each
  candidate's seconds is exact (tolerance 0.02 s; the tools are 0.75x and 0.5x apart). Bare
  hands match no tool and hold nothing.
- `client.gd` feeds it from gather begin/end, swing and dodge, and `_update_hand` calls
  `HeldItems.attach` each frame only when the wanted item differs from `HeldItems.held(skel)`,
  so a rebuilt body (`_restyle`) gets its item back the next frame.
- Bot behaviour `client_hand_kit.gd`: each bot checks that what others would see in its hand
  for its own gathers (read from seconds) is the tool the server used for its pack.

Decisions:
- Others at rest hold the last thing seen, not their best kit: nobody is told another
  traveller's pack, and sending it would be a protocol bump for a small gain. If it reads
  wrong in play (a friend "keeps" an axe after chopping), a v-next could add a held id to the
  snapshot or the roster.
- The bandaging motion on H was left out (it needs a new clip); it is a follow-up.

Checks: unit tests 1181 green; 45 s websocket bot test with 8 bots passed (that short run had
no gathers, so `own_gathers` was 0; CI's 3-minute run exercises it). Shots at noon and night,
before and after: project files `animation/held-in-world/`. The four figures are idle with a
club, walking with a stone spear, mid-chop with a stone axe, and mid-swing with a wooden
pickaxe. Items are the existing HeldItems meshes (a few hundred triangles, one draw call each).

Notes to next run: the spear held at a walk points forward level with the ground; if it looks
like a lance in play, a rest angle for long hafts (carried sloped over the shoulder) is a
small `HeldItems`/`AvatarClips` follow-up.
