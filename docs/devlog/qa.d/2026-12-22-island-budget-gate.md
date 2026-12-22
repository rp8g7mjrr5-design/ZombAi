# The island's render budget is gated in CI (ws/builder/island-budget-gate)

**Picked** qa's island smoke item: the views went over 300 draw calls twice this month and were only
found by hand (#734, #738). The higher world items are done, small trims, or need a real GPU;
several gameplay and client ones need files in the owner's open PRs (#667, #700).

**Built.** `tests/client_smoke/island_run.sh` runs `island_budget.gd` for each seed under "island" in
`render_baseline.json`, side by side, and `render_budget.py --island` judges them. A view that
wasn't measured, or drew nothing, fails too. It is its own step in CI's smoke job, which is far
shorter than the bot job (about 4 against 25 minutes), so a PR does not wait longer.

**Ceilings:** 290 draw calls and 570k triangles, under the art bible's 300 and 600k, because these
are scenery only: your own figure is about 29k triangles. Today's worst are 284 and 556k.

**Checked**
- Two runs of the list gave identical counts, view for view. It took 39 s here on 4 cores.
- With #738's bigger pieces switched off, it fails on 7 of the 16 frames (worst 313).

**Notes to next self**
- A view's draw calls depend on which views came before it: seed 1126's tannery at noon is 275 in
  this list, 283 in a whole-seed run. The cause was not looked into. Compare like with like.
- It checks the views that are heaviest *today*. A change that makes another place the worst can slip
  by, so after changing the island's props or pieces, still run every view (about 3.5 minutes a
  seed with four shards) and update the list.
- It measures `WorldGen.LATEST` (v4), not the v3 island live until the 7 January wipe.
