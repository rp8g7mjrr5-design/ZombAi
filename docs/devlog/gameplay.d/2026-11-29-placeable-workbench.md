# Placeable workbench (ws/builder/placeable-workbench)

**Item:** gameplay backlog "Basics 2: a workbench you build on the island" (top item; the owner
asked for it too). On an island you wash up on a random beach while the one bench stands at
`WorldGen.spawn_point()`, so the stone tier could be a kilometre away.

**Fun:** the stone tier is a few minutes from the beach you wash up on, and your camp has a
centre you built yourself.

**What shipped:**
- `game/shared/benches.gd` (`Benches`): pure rules like `Campfires`. Spot 2.4 m in front of you
  (past `Workbench.FOOTPRINT`), dry ground, inside the edge, 5 m from any other bench (the spawn
  one too), clear of nodes and lit fires. One per player: a new one moves yours (no refund; the
  old one is "taken apart"), and your own never crowds you. `Benches.placed` is a static list
  the running side last knew, which `Crafting.near_bench`, `bench_hint` and `Campfires.check_spot`
  read, so client and server share one rule without passing state.
- Recipe `workbench` (hand): 4 ash, 4 pine, 2 stone. Stone needs the wooden pickaxe, so the
  ladder is pickaxe, stone, bench, stone tools. A 3x2 pack item, one to a stack.
- Server: `c2s_place("workbench")` → `bench_request`, saved at once on the character
  (`characters.bench` TEXT "x,y,z,rot", add-only migration 0009), restored at login
  (`_restore_bench`, re-checking only edge and water), cleared by `WorldWipe.on_login`.
  `s2c_benches` goes out at login (with the world state) and to everyone on each change.
  Hidden dev `/bench` lends you one and sets it down through the real path (bots).
- Protocol v15: `s2c_benches` on Net/Play; frozen `net_v14.gd` / `net_play_v14.gd` added.
- Client: `PlacedBenches` builds a `Workbench.build({pos, rot})` per bench (lantern light off,
  glass shares the meadow material, so no extra lights); the prompt, highlight, craft window and
  pack recipes work at any of them. B sets down a workbench when you carry one (else a campfire);
  `PlaceGhost` got a bench kind (planks, legs, logs, no glass) and `bench_reason_at`.
- `Crafting.bench_hint` names the nearest bench and, 60 m or more from any, says you can make
  your own and what it takes.

**Why one-per-player and save-on-character:** a bench per character fits a column, needs no new
table or world-level store, and survives Railway redeploys. Cost: after a restart a bench only
reappears when its owner logs in again. A world-level table (load all at start) is the follow-up
if that ever feels wrong.

**Known gaps / next self:**
- The client's ghost can't know your own bench after a reconnect unless the login's character
  carries it (it does: `character.bench`), but a bench moved by another session of yours is not
  tracked. The server decides anyway.
- No shot of a placed bench at night yet; it is the spawn bench's own model, so its look is
  already checked by the smoke tests. A smoke hook (`--place-bench`) would be a small qa item.
- Benches are not `WorldSolids` (the camera may clip one placed against a slope). Follow-up.
- Tested: unit tests, plus a short local bot test. CI runs the full bot test.
