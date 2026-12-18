# Bot test: a dodge into a wall is not a failed dodge (ws/builder/dodge-into-wall)

**Why:** `main` went red on #715 (CI run 50314045370, Bot tests). #715 only changed where
boulders and trees are tried, so the diff was not the cause. All three problems were
`bot03646_7: [client_dodge] a predicted dodge didn't move the bot on the frame it was pressed`.
Bot 7 is the hut builder (`restart bot03646_7: pieces_seen=13`). Its `client_dodge` stats were
`predicted=4 answered=4 settled=4 max_settled_error_m=0 landings_heard=4`. So the server agreed
with every one of those dodges. Three of them went nowhere because the bot dodged straight back
from a walker into its own wall, and `Dodge.advance` correctly ends a dash against solids
(`MoveSolids.settle`) on both the client and the server. The first-frame check only asked
whether the bot had moved at least 1 cm.

**What changed:** `client_dodge.walled_on_press(dash, from)` returns true when the dash really
ran on that frame (`done > 0`) and MoveSolids settles its free first step back onto the
starting point. Those presses are now counted (new stat `walled`) instead of failed. A dash
that never ran (no dash, `done == 0`) still fails, so a broken prediction can't hide behind
this check.

**Tests:** two new cases in `test_qa_dodge_settle.gd`: a dodge into the spawn bench's face
counts as walled with no failure, and a dash cancelled before its first frame still fails.

**Not done / notes to next run:**
- I didn't run the bot test locally (lean testing): CI's run on this PR is the check. A rare
  flake can still come from a dodge that clips only the corner of a solid. In that case the
  dash slides along the solid, so the bot moves more than 1 cm and the check still passes.
- Making the build bot dodge sideways inside its hut would make it play more like a person,
  but this check would still need to be fair to a player who backs into a wall, so I left the
  bot alone.
