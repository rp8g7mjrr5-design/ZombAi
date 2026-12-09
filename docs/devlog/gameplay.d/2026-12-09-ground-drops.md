## 2026-12-09 — ground-drops

_Owner-requested extra run past the week's builder budget (project thread "Keep building from the
backlog": "No we keep going now we got usage left")._

Item: gameplay "Dropping puts the stack on the ground" (follow-up from #250). No open owner PRs
touch the pack or `c2s_place`; the one open PR (#351, world finds) is world-gen only.

**Fun:** a full pack is a choice, not a loss. Drop the logs to take the spear, come back for the
logs; and a friend can hand you a stack by dropping it at your feet.

What changed (protocol v22):
- `GroundDrops` (shared, pure): state `{next_id, drops}`, `add` (cap `MAX_DROPS` 64, the oldest goes),
  `expire` (`LIFETIME` 300 s), `nearest` (`REACH` 2 m flat), `take`, wire form
  `[id, x, y, z, item index, n]` (index into `Inventory.ITEM_ORDER`), `spot_ahead` (0.7 m in front,
  on `Terrain.height` unless that is more than 0.6 m off your feet: a ledge or a ruin floor keeps it
  at your feet), `prompt`.
- Server: `pack_drop` lays the stack down instead of deleting it and sends everyone `s2c_drops`;
  `c2s_place("pickup")` (`pickup_request`) takes the nearest drop in reach: what fits comes in at
  once (no bar), the rest stays down; refusals "none", "full", "have" (a ONE_ONLY tool or weapon you
  already carry), "dead". Answered with the haul toast (`s2c_gather_result`) and
  `s2c_place_result("pickup")`. Expiry runs once a second in `_tick`. Drops are memory only (cleared
  by `use_world`, so a wipe or restart clears them), like campfires.
- Wear: a worn tool or weapon keeps its `used` count on the ground and gets it back on pickup, so
  dropping a cracked spear and taking it back never mends it (unit tested).
- Protocol: `s2c_drops` on Net/Play, `drops_changed` on Net, `PROTOCOL_VERSION` 22, frozen
  `tests/protocol/net_v21.gd` and `net_play_v21.gd`.
- Client: `GroundDropsView` (one MultiMesh of small hessian bundles lying on their side, the
  knock-down sack's colour a shade darker and about half its size, turned by id so a row doesn't
  look stamped; no glow, no marker); `_update_pickup` shows "[E] Pick up 12 Ash wood" and takes E
  before a ruin search or the water (not before a gather target, the bench or the cook prompt).
  A pickup's answer is the haul toast and sound; a refusal is the usual centre line (none in a fight).
- Tests: `test_gameplay_ground_drops.gd` (10), `test_client_ground_drops.gd` (2); bot behaviour
  `gameplay_ground_drops.gd`: bot *_1, 25 s in, stands still, drops its last droppable stack, must
  see it in `s2c_drops` within reach, picks it up and must get exactly that count back and see the
  drop gone. A reconnect mid-way restarts it. Local 120 s run: dropped 1, seen 1, picked 1, gone 1.

Didn't do / notes for next time:
- No drop sound and no drop motion yet; the bundle appearing is the answer. A soft thud in `Sfx`
  would help (client follow-up).
- Drops aren't saved. If players lose things to restarts, save them with the world (same shape as
  the benches table in Building 2).
- No shots in this PR: the bundle reuses the knock-down sack's mesh, colour and material, already
  checked against the art bible (#271); a client smoke shot of a drop would close that.
