_Builder run, 17:07 Central._

**What:** `test_client_item_icons::test_shelf_draws_on_a_thread` turned `main` red at 3363b63
("thread drew them all in 20000 ms, expected 84, got 83"); the next push (6a2ce16) was green
with no code change, so it is a timing flake, not a bug in `IconShelf`. The thread runs at
`Thread.PRIORITY_LOW` and the wanted list grows with every new item (84 icons now, three sizes),
so a flat 20 s budget on a busy runner was bound to run out one day.

**Fix:** the test now waits as long as the thread keeps drawing and fails only if no new icon
appears for 10 s (a real stall or a dead thread) or the whole run passes 180 s. It still proves
every wanted icon gets drawn on the thread. No game code changed.

**Why this item:** a red `main` comes first (builder step 4), and a flaky unit test blocks every
auto-merge behind it, the owner's PRs included.

**Not done / next self:** nothing in the game changes, so no changelog fragment. If the shelf
ever gets slow for players (the login screen is where it draws), measure `IconShelf` per icon
before touching the test again.
