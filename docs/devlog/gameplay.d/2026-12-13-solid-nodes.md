## 2026-12-13 — solid-nodes

# The resource nodes are solid (claude/project-thread-39jwzl, owner's thread)

The owner asked for "trees, boulders and wrecks solid" on a Sunday with spare usage. The
scatter trees (#616), boulders and birches (#617), beach landmarks (#618) and palms (#621) were
already done, so this took the one walk-through gap left in that family: the resource nodes
themselves. The ash and pine you chop, the stone outcrop you mine (both tiers) and the washed-up
crate were still ghosts, the most-visited scenery on the map.

What shipped:
- `MoveSolids.node_solids()` / `node_box(n)`, from `ResourceNodes.all()` (cached once a world
  through `WorldKeep`, filed in the ruin grid with the other world solids, part of `all()`).
  A tree node's trunk is a turned box 0.30 x scale half (0.45 for the old ember ash), 2.8 (3.5)
  tall; an outcrop's big stone is a world-axis box at `BOULDER_FILL` of its ellipse; a crate is
  a world-axis box at `BOULDER_FILL` of the ellipse inside its stretched body, 0.76 tall.
  Scrub, driftwood, loose stones, kelp and windfalls are walked over.
- Depletion: an emptied node is a stump, rubble or loose planks (all under `RUIN_MIN_TALL`), so it
  is out of the way. `MoveSolids.set_nodes_down(ids)` / `set_node_down(id, down)` keep the list;
  `_push` and `near`/`along` skip a down node. The server sets it in `_node_changed` (the one
  place every depletion and respawn goes through) and clears it in `use_world`; the client from
  `s2c_nodes` / `s2c_node_state`; the bot harness the same, so `gameplay_move_solids` judges as
  the server does. Grown back on someone, they are stepped out on their next tick (settle runs
  even standing still).
- `MoveSolids.node_reach(n)`: how far from a node's middle its solid can stop you. A unit test
  holds every node on Ashgrove and the v3 and v4 islands under `GATHER_RANGE - 0.3` (the widest is
  a big tier-1 outcrop, about 1.8 m), so walking up is always enough to gather.
- Bots: the gathering behaviours (`gameplay_gathering`, `gameplay_gather_v3`, `qa_island`,
  `qa_gather_ledger`) stopped at 1.2 to 1.5 m from a node's centre, inside a rock now; they stop
  at `maxf(STOP_AT, node_reach)`. The pair check finds the leader's node within `GATHER_RANGE`.
  New `gameplay_solid_nodes` (bot *_2) walks through the nearest live node the way
  `gameplay_solid_trees` walks through a trunk.

Gotcha worth knowing: NodeParts' `put` does `(turn * spin).scaled(size)`, and `Basis.scaled`
scales along the *world* axes after the turn. So a node's stones are world-axis ellipsoids
whatever its `rot` (the comment on `STONE_HALF` says "world-axis", now I know why), and a turned
crate is drawn as a sheared box. Only uniformly scaled parts (the trunks) turn with the node.
The unit test samples the drawn parts at two turns, which is what caught it.

- Two bot checks walked into the new solids: `gameplay_gather_v3`'s walk-away picked a random
  heading, and a heading into the trunk it was chopping left it standing still, so the gather
  paid out ("walked away but the gather still paid out"); it now walks away from the node, give
  or take 60 degrees. `gameplay_sprinter` summons the sprinter 7 m in front, and gather_v3 leaves
  the bot facing the node it worked, so the sprinter had to go round a trunk and "closed no
  faster than a walker"; it now first turns to the nearest heading with 9 m clear
  (`ArrowPath.stop`).
- The node solids have their own grid (`_node_grid`, `_refresh_nodes`), and `near(p, false)` skips
  them: `gameplay_solid_beach` and `gameplay_solid_palms` only look at landmarks, so island bots
  running only those never roll the island's 4,000 nodes on top of the walls.

Island phase, locally: on this 4-core container the island wave times out most bots (each bot
freezes about 5 s building the island's solids for `gameplay_solid_beach` while 12 bots and two
servers share the cores). That happens on the base commit (2d66438) too, so it is the machine,
not this change; CI's runner passes it on main. Worth knowing if a local island run looks red.
My first comparison was against a stale `origin/main` ref from a shallow clone (#616): fetch main
before comparing.

Tests: `test_gameplay_solid_nodes.gd` (6 tests, about 2.7 s alone): which kinds are solid, each
solid against the drawn parts at two turns, walk at a tree and over its stump, regrow steps you
out, an outcrop stops you until mined out, an arrow stops at a trunk and flies over the stump,
reach and spawns/landings on three worlds. `test_gameplay_move_solids` counted `all()` minus
trees and flora; it now subtracts nodes too. Local bot test, 180 s main phase with `--fun-check`: PASSED (island, night, gate, haul and cap phases skipped locally; CI runs them).

- `test_gameplay_flank` stood its player at (80, 0) on Ashgrove, the spot a dozen walker tests
  share; a stone outcrop sits 4 m north of it, right on the line the walkers come in on, so the
  nearest no longer came straight. It now stands at (156, 0), open ground. The other tests at
  (80, 0) pass as they are. Full unit suite: 2293 green.

Not done / notes to next run:
- Round solids are still parked; a trunk is a turned square like the scatter's.
- The island phase's `--only-behaviour` list doesn't run `gameplay_move_solids`, so on islands
  only `qa_island` exercises solid nodes (it gathers them). Fine unless islands show stuck bots.
