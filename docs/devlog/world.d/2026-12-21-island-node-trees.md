# 2026-12-21: the island drew every tree on it, every frame (ws/builder/island-node-trees)

**Picked** "v4 ready to freeze": it has a date (the 7 January wipe) and the top item, the landing
time, has had most of the last week's runs. The owner's open PRs hold `client.gd`, `server.gd`, `gloam.gd` and
`carved.gd`, so items needing those waited.

**Found.** New tool `tests/client_smoke/island_budget.gd` stands at every landing and the first of
each ruin kind and counts draw calls and triangles. Every view on seed 1126 cost 1.56 to 1.65M
triangles against a 600k ceiling, on v3 (live) as well as v4. `--parts` put 1.42M of it on
`ResourceNodes`: the trunk, crown and pine layers were one MultiMesh each. That was measured and
right on Ashgrove (512 m, 50k triangles), and nobody had looked since the 3 km island. CI only measures Ashgrove.

**Fix.** On islands those layers (and the glow) are chunked at 512 m with a 600 m range, the far
plane on Medium and High, so nothing leaves the horizon. Ashgrove is untouched, so CI's baseline
doesn't move.

| Seed 1126, noon | Before | After |
|---|---|---|
| landing 0 | 326 calls, 1.62M | 346 calls, 397k |
| windmill | 286 calls, 1.61M | 298 calls, 364k |
| burned farmstead | 270 calls, 1.58M | 288 calls, 374k |

Seeds 7, 42, 2026 and 31337 (every sixth view, 69 frames): median 308 calls and 353k triangles, worst 381
calls and 500k. Worst seen on 1126: quarry at night, 507k. Your own figure adds about 29k.

**Tried:** 256 m chunks: up to 90k fewer triangles but about 25 more draw calls, and draw calls are what is still over.

**Notes to next self**
- Draw calls got 10 to 20 worse on a view and were already over 300. Follow-up filed; the ground is the place to look.
- The counts come from software GL; the frame time on a real GPU was not measured.
- Counts wobble by up to about 30k triangles: the grass fills over a few frames.
- Every tree still shows in the before/after shots (`/mnt/project-files/world/island-budget/`).
- The node plan is in the island file and its key hashes this script, so the first landing after the update rolls the island once more.
- Headless MultiMeshes don't keep instances: read positions from the plan's buffers in tests.
