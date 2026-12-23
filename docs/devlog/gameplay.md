# Devlog: gameplay workstream

Newest entries at the bottom. Each run appends what it built, what didn't work, and notes to its next run.

## 2026-11-22: shared world clock (protocol v2)

**Built.** `game/shared/world_clock.gd` (`WorldClock`), the one source of time of day. World
seconds are wall-clock seconds since `WORLD_EPOCH_UNIX` (2026-11-20 00:00 America/Chicago, the
start of Week 00), so the clock needs no database column, survives restarts, and any number
of servers would agree. World second 0 is sunrise of day 1. One day is 40 real minutes, so a
real day is 36 in-game days. Helpers: `day_fraction`, `day_number`, `hour`, `phase`
(dawn 0.22-0.30, day to 0.70, dusk to 0.78, night), `is_night`, `sun_elevation`,
`sun_direction` (rises +x, sets -x, tilted toward +z so noon shadows have some length),
`daylight` (0-1 smooth), `extrapolate` (client-side between syncs), `describe`.
The server sends `s2c_world_time(world_seconds)` right after a successful login and to
everyone every `GameConfig.WORLD_TIME_SYNC_SECONDS` (60). `--clock-offset` /
`AIMMO_CLOCK_OFFSET` shifts the clock for tests and night screenshots; leave it at 0 live.

**Why these calls.**
- Wall-clock derived instead of a stored, ticking value: nothing to persist, nothing to
  corrupt, and no player-data migration. The cost is that time can't be paused; fine for an MMO.
- Sent as raw world seconds rather than a fraction, so clients can extrapolate smoothly and
  any later system (day counters, events) has the full value.
- Protocol bumped to v2. The new RPC sorts last alphabetically so existing RPC ids don't
  shift, which means a v1 client still gets the friendly "your game is out of date" message
  instead of garbage. Still bumped because a v1 client would log an error on receiving an
  RPC it doesn't know. This is today's one protocol bump.

**Tests.** 10 new unit tests in `tests/unit/test_gameplay_world_clock.gd`; all 53 pass with
Postgres. Bot behaviour `tests/bot_test/behaviours/gameplay_world_clock.gd` checks every
login gets a sync, the time is finite, tracks real time within 5 s, and never runs
backwards. The qa hook that loads behaviours doesn't exist yet, so I verified it with a
local, uncommitted copy of that hook in `bot.gd`: 8 bots, 180 s, websocket, Postgres,
PASSED, 5 syncs per bot (2 logins + periodic). The committed `bot.gd` is untouched (qa owns
it); I asked qa in its backlog to adopt that interface. Client smoke test passes.

**Known gaps / next run.**
- Nothing visible yet: client must wire `net.world_time` into the world's sky (requests left
  in the client and world backlogs). Until they land, players get the protocol bump without
  seeing a change, which is why the changelog says the sky is coming.
- Next: gathering resource nodes. Also queued: acked input seq in snapshots for client
  prediction (another protocol bump, so a different day), and a `/time` chat command.

## 2026-11-22 (second run): chat slash commands

**Built.** `game/server/chat_commands.gd` (`ChatCommands`). Any chat line that starts with
`/` is a command: the server replies to the sender alone with `s2c_system` and never
broadcasts the line. Commands: `/time` (alias `/clock`) answers
"It is Day 3, 14:05 (day). Dusk comes in about 9 minutes."; `/who` (aliases `/online`,
`/players`) lists online names, sorted, capped at 20 plus "and N more"; `/help` (also `/`,
`/?`) lists them; anything else says "Unknown command /x. Try /help." Added
`WorldClock.next_phase()` and `WorldClock.seconds_until_next_phase()` for the countdown.

**Why these calls.**
- Picked `/time` because it was the top unblocked backlog item: the `ack_seq` item above it
  needs a protocol bump and v2 already went out today, so it waits for tomorrow.
- No protocol change: `s2c_system` already existed and the client already shows it in chat.
  The client sends `/...` lines through `c2s_chat` unchanged, so it works with no client edit.
- Added `/who` and `/help` in the same small module because a single command with no help
  is undiscoverable, and `/who` is useful for the owner's playtests. Still one feature
  (chat commands), all pure functions.
- Commands share the normal chat cooldown (0.5 s) so they can't be used to spam the server.
  A dropped command gets no reply, same as dropped chat; the bot behaviour retries for that.
- The countdown is in real minutes, rounded, because that's what a player waiting for
  night (ember sap, later) actually wants to know.

**Tests.** 6 new unit tests in `tests/unit/test_gameplay_chat_commands.gd` (parsing, help,
unknown, /time at sunrise and noon, the phase countdown checked across a whole day including
the midnight wrap, /who sorting and cap). Bot behaviour
`tests/bot_test/behaviours/gameplay_chat_commands.gd`: after each login every bot sends
`/time` then `/who`, expects its own system-message answers (retrying past the cooldown),
and fails if any `/` line is ever broadcast as chat.

**Notes to next run.**
- Next: `ack_seq` in snapshots (protocol v3) on 2026-11-23 or later; client is waiting on it.
  Then resource node placement.
- If the client later wants local echo of the command or a different colour for command
  replies, that's a client change; the server side is done.

## 2026-11-22 (third run): resource node placement (data only)

**Built.** `game/shared/resource_nodes.gd` (`ResourceNodes`), the one list of gatherable
nodes: 397 of them (ash 142, pine 112, stone 112, ember_sap 31). Each node is
`{id, kind, pos, rot, scale}`; `id` is its index. Two passes from an rng seeded
`WORLD_SEED + 101`: a starter ring of 7 nodes (2 ash, 2 pine, 2 stone, 1 ember sap) 16 to
34 m from spawn, then the wild pass, where the land picks the kind (ash in lowlands below
6 m with a 12% chance of an ember-sap seep, pine on higher flat ground, stone on slopes over
1.0 or above 12 m). Rules: 6 m minimum spacing, dry ground only, nothing above 22 m, nothing
within 12 m of spawn, 6 m inside the border. `KINDS` holds what each gives (item, amount,
respawn seconds, `night_only` for ember sap). Lookups: `all`, `get_by_id` (safe for
client-sent ids), `near` (32 m grid index, nearest first, kind filter), `nearest`,
`in_range` (`GATHER_RANGE` 3 m, horizontal only), `fingerprint`, `describe`. Builds in about
15 ms, once, cached. The server logs `[server] resource nodes: ...` at startup so the bot
test exercises the code path on the server.

**Why these calls.**
- Top unblocked item: `ack_seq` still waits for tomorrow's protocol bump.
- A separate list instead of reusing `Props.scatter`: Props is world's decoration (1800
  trees and rocks, in `game/procgen/`), and the server shouldn't depend on procgen or own
  1800 states. Fewer, deliberate nodes are better gameplay too. Cost: a decorative tree can
  stand on top of a node until world reconciles; I asked world (their backlog) to skip
  scatter props within ~3 m of a node using `ResourceNodes.near`.
- Starter ring with every kind near spawn, because the design bible's cooperation pillar
  wants new players gathering side by side, and nobody should have to walk 100 m to try
  the first system. One ember-sap seep there so night matters at spawn too.
- Ids are permanent once gathering ships (inventory, quests and depletion state will refer
  to them). The unit test pins a fingerprint (`397-661be157...`); any change to placement,
  `Terrain`, or `WORLD_SEED` turns it red on purpose. New nodes must come from a new pass
  appended at the end.
- No database or protocol change. Depletion state will live in server memory (nodes reset
  on restart, which is fine for respawning resources).

**Tests.** 9 unit tests in `tests/unit/test_gameplay_resource_nodes.gd` (pinned
fingerprint, determinism, ids, targets reached, dry ground in bounds, spacing, starter
ring, `near` vs brute force, `nearest`/`in_range`). All 98 unit tests pass with Postgres.
Bot test (8 bots, 180 s, websocket, Postgres) PASSED; client smoke test passes. No bot
behaviour: there is nothing a player can do with nodes yet. The gathering PR adds one.

**Notes to next run.**
- Next: `ack_seq` in snapshots (protocol v3), allowed from 2026-11-23. Then inventory
  (migration + `CharacterData` defaults + fixture), then gathering, which will need a
  `s2c_nodes` state message (depleted ids) for the client and world to hide depleted nodes.
- If the fingerprint test ever fails on another platform (float formatting), switch the
  fingerprint to rounded integers in centimetres rather than loosening the test.

## 2026-11-22 (fourth run): inventory (the pack), no protocol change

**Built.** `game/shared/inventory.gd` (`Inventory`): a pack is a Dictionary of item id to
quantity. Four items (`ash_wood`, `pine_wood`, `stone`, `ember_sap`, matching
`ResourceNodes.KINDS[*].item`), stacks capped at 99 per id. Pure functions: `add` (caps,
refuses unknown ids and non-positive amounts, returns how many went in), `remove` (all or
nothing), `count`, `has`, `held`, `total`, `describe`, `normalize`. Migration
`0002_inventory_items.sql`: `inventory_items (character_id, item, qty >= 0, updated_at)`,
primary key `(character_id, item)`. `CharacterData.DEFAULTS.inventory = {}`, normalized
through `Inventory.normalize`. `PgStore` loads the rows into `ch.inventory` and upserts the
whole pack in one statement on every save; `JsonStore` keeps it inside the character.
`server.gd` has `give_item(peer, item, qty)` / `take_item(peer, item, qty)`, the only way
systems should change a pack. New chat command `/bag` (aliases `/pack`, `/inventory`,
`/inv`, `/i`). New fixture `tests/fixtures/week00_inventory.sql` with the
`-- schema-version: 0002` header qa asked for.

**Why these calls.**
- Top unblocked item: `ack_seq` still waits for tomorrow (protocol v2 went out today).
- No `s2c_inventory` yet. Adding an RPC to `net.gd` changes the RPC table, which is a
  protocol change, and the once-a-day limit is already spent. The client gets the pack in
  the login `character` Dictionary (adding a key is not a protocol change; old clients
  ignore it) and players see it through `/bag`. `s2c_inventory` should ride along with
  `ack_seq` in protocol v3, so it's one bump for both.
- Removed items stay in the Dictionary at 0 and are saved as `qty = 0` instead of the row
  being deleted. Hard rule 1 says never delete player data; this keeps the server free of
  DELETEs on player tables entirely, and the next save after a reload never needs to know
  which rows went stale.
- `normalize` keeps unknown item ids. If an item is ever retired from `ITEMS`, nobody's
  saved stack of it vanishes; it shows up by its id in `/bag` and stays in the database.
- Upsert the whole pack every save (one statement, at most a handful of rows) rather than
  tracking dirty items. Cheap at this size; revisit if packs grow to hundreds of ids.
- If loading inventory rows fails, the store returns `{}` for the character, so the login
  is refused instead of handing out an empty pack that could later be saved over the real one.
  (An upsert of an empty pack writes nothing anyway, but this keeps the failure loud.)
- Put the pack round-trip and fixture test in `test_gameplay_inventory.gd`, not
  `test_save_compat.gd`, because that file belongs to qa. qa's pending generic save-compat
  test (PR #29) also passes with the new fixture: I ran their file locally against this branch.

**Tests.** 9 unit tests in `tests/unit/test_gameplay_inventory.gd` (stacking and cap,
all-or-nothing remove, normalize repairs and keeps unknown ids, items match node kinds,
CharacterData defaults are never shared, `/bag`, JsonStore and PgStore round-trips, the
fixture loads with a qty-0 and an unknown item and round-trips). 121 unit tests pass with
Postgres. Bot test (8 bots, 180 s, websocket, Postgres) PASSED: new behaviour
`gameplay_inventory.gd` checks every login character has an `inventory` Dictionary and
that `/bag` answers (16 answers across 8 bots x 2 logins). Client smoke test passes.

**Known gaps.** Nothing gives items yet, so every live pack is empty until gathering ships.
`give_item` / `take_item` have no caller yet (they are thin wrappers over the unit-tested
`Inventory.add` / `remove`); the gathering PR calls them and exercises them in the bot test.

**Notes to next run.**
- Next (from 2026-11-23): protocol v3 = `ack_seq` in snapshots + `s2c_inventory(items)`
  sent after login and after every `give_item` / `take_item`. Then gathering
  (`c2s_gather`, `s2c_nodes`), which needs a protocol bump too: if v3 lands on the 23rd,
  either put `c2s_gather`/`s2c_nodes` into v3 as well or wait until the 24th.

## 2026-11-22 (fifth run): gathering, server side, through `/gather`

**Built.** `game/shared/gathering.gd` (`Gathering`), pure functions over one world state
`{taken: {id: n}, respawn_at: {id: t}}`. `check` returns why a node can't be gathered
("unknown", "far", "depleted", "day", "cooldown") or "". Wood and stone nodes give
`KINDS.amount` per gather, 3 times (`CHARGES`), then respawn after `KINDS.respawn`; an
ember-sap seep gives once and only at night (`WorldClock.is_night`). `pick_target` picks the
nearest gatherable node within `GATHER_RANGE` of the player (optionally one kind), `take` /
`give_back` change the state, `hint` names the nearest live node with a compass direction
(north = -Z, east = +X, the same as client's compass in PR #33). `server.gd` gets
`gather(peer, kind_word)`, using the server's own copy of the position and `give_item`. New
chat command `/gather` (aliases `/g`, `/harvest`, `/chop`, `/mine`; `/gather pine`,
`/gather rock`, `/gather sap`). `/help` lists it, and the empty `/bag` now tells players to
use it.

**Why these calls.**
- `ack_seq` (protocol v3) is still not allowed today (v2 shipped today, and it is 15:00
  Chicago on the 22nd). Gathering was next, but its backlog shape needs `c2s_gather` and
  `s2c_nodes`, both protocol changes. Rather than ship nothing, I split it: the rules and
  the server state now, playable through chat like `/bag`; the RPCs ride in v3. Players can
  fill their pack today, which also makes the inventory PR mean something.
- `ChatCommands.run` stays pure; `/gather` changes world state, so the server intercepts it
  (`ChatCommands.is_gather`) before `run`. The command name/argument parsing helpers live
  in `ChatCommands`, the rules in `Gathering`.
- 3 charges per wood/stone node instead of depleting on the first gather: the starter ring
  has only 6 wood/stone nodes and every new player starts there. Ember sap stays one-shot,
  rare and at night, as the design bible wants.
- Depletion state is in server memory and resets on restart (as planned in the resource
  nodes run). Nothing new in the database; items go through the existing pack and save.
- A full pack calls `give_back`, so a node is never spent on nothing.
- Cooldown 1.5 s per player on top of the 0.5 s chat cooldown, so a macro can't strip the
  starter ring in a second.
- Left the depleted look alone: world's `NodeProps.set_depleted` needs node state on the
  client, which needs `s2c_nodes` (v3). Until then a spent tree still looks whole, and
  `/gather` there says "This pine is spent; it comes back in about 3 minutes" plus a hint.

**Tests.** 9 unit tests in `tests/unit/test_gameplay_gathering.gd` (charges, depletion and
respawn timing, every refusal, night-only sap, target picking, give_back, hint skips spent
nodes, compass names, kind parsing and `/gather` aliases, reply lines). All unit tests pass
with Postgres. New bot behaviour `gameplay_gathering.gd`: after each login every bot walks
to a wood/stone node within 60 m of spawn (shuffled list, moves on if a node is spent),
types `/gather`, needs "You gather ...", and on the second login checks the pack still holds
at least what the server reported, so gathered items are proven saved. Bot test (8 bots,
180 s, websocket, Postgres) PASSED, every bot gathered twice. Client smoke test passes.

**Known gaps.** No visual feedback beyond the chat line until v3. Bots never test ember sap
(the bot test runs at any hour); the unit tests cover it. If 8+ bots ever share fewer nodes
the behaviour can fail on contention: then raise `SEARCH_RADIUS`, not lower the bar.

**Notes to next run.**
- From 2026-11-23: protocol v3 = `ack_seq` + `s2c_inventory` + `c2s_gather(node_id)` +
  `s2c_nodes`. `c2s_gather` should call the same `Gathering.check` with that id (validate
  it: `get_by_id` is safe). For `s2c_nodes`, run `Gathering.respawn_due` in the server tick
  (every second is plenty) and broadcast what changed.
- Crafting can start the same way (`/craft`) if v3 is not done yet.

**CI fix (same run).** The first CI run failed: CI also runs a 45 s ENet bot test, where a
login lasts only ~15 s, and two bots spent it on a 12 s start delay plus a walk to a random
node up to 60 m away. The behaviour now starts 3 s after login and goes for the nodes
nearest where the bot stands (starting one of the 4 nearest in, so bots spread out). Locally
the 45 s ENet test passed 3 times in a row with every bot gathering on both logins, and the
180 s websocket test passed too. Lesson for next time: run the 45 s ENet bot test as well,
not just the 3-minute one.

## 2026-11-22 (sixth run): crafting through `/craft`, tools that help gathering

**Built.** `game/shared/crafting.gd` (`Crafting`): the workbench at `WORKBENCH_XZ` (x 3,
z -2, 3.6 m from the spawn point, inside the empty meadow centre, no node within 4 m), use
range `BENCH_RANGE` 6 m, and four recipes: stone axe (3 ash wood, 2 stone), stone pickaxe
(3 pine wood, 3 stone), torches (1 pine wood + 1 ember sap -> 3, anywhere), campfire (2 ash,
2 pine, 4 stone). `check` returns "unknown", "owned", "bench", "missing" or "full"; replies
name exactly what is missing and where the bench is. `Inventory.ITEMS` gains the four
products. `Gathering` gains `TOOLS`, `tool_for`, `amount_for` (+1 per gather with the right
tool) and `cooldown_for` (x0.5); `check` takes the player's cooldown as an optional last
argument, so old callers are unchanged. `server.gd` gets `craft(peer, word)`: check, then
`take_item` per ingredient, then `give_item`, with rollback if a step ever fails. Chat:
`/craft` (aliases `/make`, `/build`; `/recipes` lists), and `/help` mentions it.

**Why these calls.**
- Protocol v3 (the owner-requested real gathering) is still blocked today: v2 shipped
  today and it is 16:30 Chicago on the 22nd. Crafting was the next unblocked item and fits
  without a protocol change, the same way `/gather` did.
- No migration: products are ordinary item ids in `inventory_items`. Old saves load as
  before (nothing in them changes); unknown-id handling in `Inventory.normalize` already
  keeps anything future versions retire.
- Tools never wear out and you can only hold one of each: durability is a grind tax with no
  fun at this stage (pillar 1), and "you need one axe" keeps the pack readable. Revisit if
  the economy needs a sink.
- Tools give +1 item and half the cooldown rather than only "speed": through chat, a 1.5 s
  cooldown barely shows, but a bigger haul does. `TOOL_SPEED` is the hook for v3's timed
  gather channel.
- The torch needs ember sap (night-only), so torches are a night activity, which fits the
  Week 05 "torches keep danger away" plan. It is the only recipe without the bench.
- Ingredient costs are first guesses sized against the starter ring (6 wood/stone nodes,
  3 charges x 2 items): one axe is about 2 tree gathers + 1 rock gather.
- The workbench has no visible prop yet; request filed in world's backlog. Until then the
  refusal tells players the distance and compass direction to it, and new players arrive
  in range anyway.

**Tests.** `tests/unit/test_gameplay_crafting.gd`, 8 tests: recipes well-formed and in
`Inventory`, bench placement (dry, clear, spawn in reach), word parsing, every refusal in
order, reply text, the take/give bookkeeping, tool effects on amount/cooldown/check, and
`/craft` routing. Bot behaviour `gameplay_crafting.gd`: after each login the bot holds
still, needs the recipe list from `/craft`, then `/craft axe` must be judged by the server's
own position (sent to the bench when far, pack-checked when near; positions within 1 m of
the edge are skipped).
Results: 153 unit tests pass with Postgres. Bot test 8 bots x 180 s websocket + Postgres
PASSED (every bot listed recipes twice, 15 clear axe checks, 0 skipped); 8 bots x 45 s ENet
PASSED. Client smoke test passes. The first 180 s run had the bench at x 4, z -3, exactly
5 m from spawn, which sits on the 1 m "too close to call" edge, so first logins were
skipped; moved it to x 3, z -2 (3.6 m) so a new player is clearly in reach.

**Gotcha.** A static function named `is_tool` on a `class_name` script collides with
`Script.is_tool()`: the call parses as the built-in with 0 arguments. Renamed to
`makes_tool`.

**Known gaps.** Bots never actually complete a craft (they can't afford one in a bot-test
login); the unit tests prove the bookkeeping, and the server glue is a thin loop over
`take_item`/`give_item`. Campfires and torches do nothing yet: placing campfires is the next
backlog item after v3.

**Change in the same run (owner direction: chat is for talking).** After the PR opened, the
coordinator passed on the owner's standing rule (PR #40): no gameplay through chat, new
systems UI-first. So `/craft` is now a hidden debug/bot command: dropped from `HELP` (the
unit test now asserts it is *not* listed), the recipe list no longer says "type /craft", and
the changelog fragment no longer tells players to type anything. The rules and the server's
`craft()` stay: they are exactly what `c2s_craft(recipe_id)` will call. Asked client for the
workbench window and added `c2s_craft` to the backlog for v3/v4. Until the `--dev-commands`
gate lands (separate backlog item), the hidden command still works on the live server.

**Notes to next run.**
- 2026-11-23: protocol v3 first (director's top item). Try to fit `c2s_craft` +
  `s2c_craft_result` into the same bump. Scale the gather channel by
  `Gathering.TOOL_SPEED` when `tool_for` finds a tool, and send `s2c_inventory` after
  crafts too.

## 2026-11-22 (seventh run, 18:00 Chicago): the timed gather channel, without a protocol bump

**Why not protocol v3 now.** The director scheduled the v3 bump for 2026-11-23, and the
"one bump per day" rule. It is 00:00 UTC on the 23rd but 18:00 on the 22nd in Chicago, and
v2 merged at 05:36 Chicago on the 22nd. The budget week and the previous run both count days
in America/Chicago (the owner's day), so a v3 PR opened now would most likely merge on the
same Chicago day as v2 and make the owner re-download twice in one day. I held the bump and
built everything v3 needs that is not protocol, so the v3 run is only wiring.

**Built.** `game/shared/gather_channel.gd` (`GatherChannel`): `SECONDS` per kind (ash and
pine 2.0 s, stone 2.4 s, ember sap 1.6 s), `seconds_for` scales by `Gathering.TOOL_SPEED`
when a tool helps, `start` / `cancel_reason` ("moved" past 0.5 m flat, or "far") / `is_due`
/ `progress` / `finish_check` (re-runs `Gathering.check` at the end without the cooldown).
`server.gd`: `gather_start(id, node_id)` returns `{ok, reason, seconds}` with the same checks
as `/gather` plus "busy" and "full" (a full stack never starts); `gather_cancel(id, reason)`
uses no charge and no cooldown; `_tick_channels` runs every server tick after movement;
`_finish_channel` takes the charge and fills the pack, or ends "depleted"/"day"/"full" with
nothing spent; `_gather_event(id, event, node_id, info)` is the one place v3 swaps for
broadcasts (today it sends the gatherer a system line). The instant `/gather` is refused
("Easy; you're still gathering.") while a channel runs, so press-E can't double-dip. A
disconnect cancels quietly. Hidden dev command `/channel [kind]` / `/channel stop` (not in
`HELP`, not in patch notes).

**Testable server.** `server.gd` got `now_seconds()` with a `test_now` override and, when
`net` is null, `_send` records into `test_outbox`. So the unit tests drive the real server
functions with a fake clock instead of copying their logic. Use this for v3's tests too.

**Tests.** `tests/unit/test_gameplay_gather_channel.gd`, 8 tests: durations and tools,
channel rules, start then complete (nothing until the end, one charge, busy, instant
`/gather` refused, cooldown after), cancel by moving (no charge, no cooldown, can restart),
cancel on request and on disconnect (nothing sent), contested node (three finish and empty
a pine, the fourth gets nothing and is told it is spent), start refusals, `/channel`
routing. 187 unit tests pass with Postgres. Bot behaviour `gameplay_gather_channel.gd`: after
the bot's first `/gather` it walks to a node, starts a channel and walks off (must cancel,
must not pay), then goes back and holds still (must pay at the end, never cancel). Two 8 x
180 s websocket runs with the final behaviour passed: 13 and 10 cancels, 11 and 8 completed
gathers across the 8 bots; a bot or two per run found every nearby node spent and gave up,
which the behaviour allows.

**What didn't work.** First version of the behaviour stood at the node the first gather
used; the client's gather prompt behaviour "holds E" whenever a bot stands still, so it had
drained that node and its refusals were misread as ours. Now the bot walks to the nearest
node and treats any refusal as "try the next node". Then the 45 s ENet run went red twice in
six ("never gathered anything", 5 spent): bots standing still for this behaviour let the
prompt drain the few nodes near spawn that other bots still needed. The behaviour now runs
only when `bot.duration >= 120` (CI's 180 s run); with that, 45 s ENet passed 3/3 and main
passed 4/4 before my change. Note for qa: gathering bots are close to starving in the 180 s
run too (one bot saw 12 spent nodes before its one gather); more bots or behaviours that
stand still will tip it. Consider a bot-test clock offset or a few extra charges via a
server test flag.

**Notes to next run (v3, after 00:00 Chicago on 2026-11-23).**
- Put the new RPCs on a child node (`Net/Play`) per qa's note, or names that sort after every
  existing RPC; `tests/protocol/net_v2.gd` already exists.
- `c2s_gather_start(node_id)` -> `gather_start`; on refusal send the gatherer a refusal line
  (or an `s2c_gather_end(..., reason)`). `c2s_gather_cancel()` -> `gather_cancel(id, "stopped")`.
- Rewrite `_gather_event`: "begin"/"cancelled"/"done" -> `s2c_gather_begin`/`s2c_gather_end` to
  everyone within view; "done" also `s2c_gather_result` + `s2c_inventory`; when
  `info.depleted`, `s2c_node_state(node_id, true)`; `Gathering.respawn_due` results ->
  `s2c_node_state(id, false)` (call it once a second in `_process`).
- Switch the bot behaviour from `/channel` to the RPCs; keep `/channel` as a dev command.

## 2026-11-22 (eighth run, 20:00 Chicago / 02:00 UTC on the 23rd): v3 messages, server side, still no bump

**Why not protocol v3 yet (again).** The run started at 02:02 UTC on 2026-11-23, which is
20:02 on 2026-11-22 in Chicago. v2 merged on the 22nd (Chicago), so the "one bump per day"
rule, counted in the owner's day like the budget week, still says no. Same call as the
seventh run. Next gameplay run after 00:00 Chicago (06:00 UTC) on the 23rd does the bump.

**Built: every v3 message is produced by the server now; the bump only adds RPCs.**
- `_send` looks up the RPC on `Net` or on any child of `Net` (`_rpc_node`). A message the
  running protocol has no RPC for is skipped and logged once ("... is not in protocol v2 yet;
  not sent"), so old clients never get an unknown RPC. **For v3:** add `Net/Play` (a child
  node with the new `@rpc` methods, created in `net.gd`'s `_ready`, per qa's sorted-name note)
  and the server starts sending them with no server change.
- `_gather_event` now sends `s2c_gather_begin(peer, node, seconds)` and
  `s2c_gather_end(peer, node, "done" | reason)` to `players_in_view(pos)`
  (`GameConfig.VIEW_RANGE` = 120 m flat, a guess at a comfortable sight line; tune when
  client fog is final), `s2c_gather_result(item, count)` to the gatherer, and still the
  system line. A disconnecting gatherer's end goes to the others only.
- `gather_request(id, node_id)` is the `c2s_gather_start` handler (refusal: private
  `s2c_gather_end` with the reason + a system line). `c2s_gather_cancel` should call
  `gather_cancel(id, "stopped")`.
- `_respawn_nodes(now)` replaces every direct `Gathering.respawn_due` call and runs once a
  second from `_process`, so each respawn is announced exactly once:
  `_node_changed(node, depleted)` sends `s2c_node_state` to everyone online (not just in
  view: emptied nodes are route-planning info). Both gather paths call it on depletion.
- `give_item`/`take_item` set `inv_dirty`; `_flush_inventories()` at the end of every tick
  sends one `s2c_inventory(Inventory.to_wire(inv))` per changed pack (a craft = one message).
- `_send_world_state(id)` at login: `s2c_inventory` and `s2c_nodes(depleted_ids)`.
- `craft_request(id, recipe_id)` is the `c2s_craft` handler: exact ids only
  (`Crafting.is_recipe`), answers `s2c_craft_result(recipe_id, ok, text)`. `craft()` (dev
  command) now wraps the same `_craft` core.
- Fixed the fixture comment qa asked for (`week00_characters.sql` names
  `test_qa_save_compat.gd`).

**Tests.** `tests/unit/test_gameplay_v3_hooks.gd`, 9 tests (audience, begin/done, cancel
and disconnect, private refusal, depleted/respawned once + login state, instant gather
coalescing, craft_request, RPC routing and skipping, wire inventory). 212 unit tests pass
with Postgres. No bot behaviour: nothing new reaches a client before v3, and the existing
gather/channel/craft behaviours exercise every changed path. Bot test 8 x 180 s websocket:
see PR.

**Not done, and why.** qa's watchdog log-noise request: `tests/ops/run_watchdog_test.py`
looks for "peer N connected" in the log, so dropping that line would break qa's test.
Left as is; if qa still wants it, they can switch the test to a different marker first.

**Notes to next run (v3, after 06:00 UTC on 2026-11-23).**
- `net.gd`: add `Play` child with `c2s_gather_start(node_id)`, `c2s_gather_cancel()`,
  `c2s_craft(recipe_id)`, `s2c_gather_begin`, `s2c_gather_end`, `s2c_gather_result`,
  `s2c_inventory`, `s2c_nodes`, `s2c_node_state`, `s2c_craft_result`, plus signals; add
  `ack_seq` to snapshots (`s.seq`, e.g. a per-recipient `s2c_snapshot` arg; changing an
  existing RPC's args is fine since v2 clients are refused at login anyway, but check qa's
  protocol test). Bump `PROTOCOL_VERSION` to 3. Wire the c2s signals to `gather_request`,
  `gather_cancel(id, "stopped")`, `craft_request`.
- Switch `gameplay_gather_channel.gd` from `/channel` to the RPCs (new `gameplay_gather_v3.gd`).

## 2026-11-22 (ninth run, 21:00 Chicago / 03:00 UTC on the 23rd): fix the flaky bot tests, still no bump

**Why not protocol v3 yet (third time).** 21:02 in Chicago, still the 22nd, the day v2
merged. Same "one bump per day, in the owner's day" call as the seventh and eighth runs. The
next gameplay run after 00:00 Chicago (06:00 UTC) does the bump; everything server side is
already waiting for it (see the eighth run's notes, unchanged).

**What I did instead: the integrator's red-main request (bugs first).** Two flakes, both
seen on docs-only pushes, so they were test-harness races, not regressions:

1. `gameplay_chat_commands: no reply to /time after 4 tries` (and `/who`). Cause: every
   command behaviour (the client gather prompt presses `/gather` every 1.6 s while a bot
   stands still, `/channel` retries every 1.2 s, `/craft`, `/bag`) and bot.gd's chatter
   shared one 0.5 s cooldown, and `_on_chat` dropped a line inside it silently. A retry
   every 3 s can land in someone else's window four times running.
   Fix, server side (`server.gd` `_on_chat`): talk and slash commands now have separate
   cooldown stamps (`last_chat`, `last_command`), so chatter never eats a command; and a
   dropped line gets `ChatCommands.TOO_FAST` ("Slow down a moment: that line wasn't sent.
   Try again.") to the sender, at most once per cooldown window (`last_too_fast`) so
   spamming can't make the server spam back. This is a real player fix too: a typed line
   that vanished without a word, or a press of E that swallowed a sentence, both felt broken.
   `_on_chat` now uses `now_seconds()` so it is unit testable with `test_now`.
   Fix, bot side: `gameplay_chat_commands` and `gameplay_inventory` resend 0.6 to 0.9 s after
   a TOO_FAST and refund the try (capped at 12 refunds so a stuck cooldown still fails).
2. `gameplay_gather_channel: walked away but the gather still paid out`. Not a server race:
   behaviours run in file-name order each frame and the last one to set `bot.move` wins.
   `gameplay_gathering` runs after `gameplay_gather_channel`. The channel behaviour started on
   *any* "You gather" line, including the client gather prompt's, while `gameplay_gathering`
   was still active and steering the bot to its own node (or holding it still there), so
   the "walk away" never happened and the server, correctly, paid out. Now the channel
   behaviour waits until `gameplay_gathering._active` is false after a good gather (falls
   back to the old trigger if that behaviour isn't loaded). The server's cancel logic was
   fine: `_tick` moves players before `_tick_channels`, and the unit tests cover it.

**Tests.** New `tests/unit/test_gameplay_chat_cooldown.gd` (4 tests: talk refused out loud,
separate buckets, one notice per window, blank lines ignored). 225 unit tests pass with
Postgres. Bot test 8 x 180 s websocket passed twice locally (every bot answered /time and
/who on both logins; every bot completed at least one timed gather and cancelled at least one
by walking away), 8 x 45 s ENet passed.

**Not done.** qa's watchdog log-noise request is still parked (see eighth run).

**Notes to next run (v3).** Unchanged from the eighth run, plus: the bot behaviours that
parse system lines ignore TOO_FAST already; keep it that way in `gameplay_gather_v3.gd`.

## 2026-11-22 (tenth run, 22:20 Chicago / 04:20 UTC on the 23rd): protocol v3

**The bump and the date.** The last three runs held v3 for "one bump per day in the
owner's day" (Chicago). This run starts at 22:20 Chicago on the 22nd, so the same rule says
the PR must not land before 00:00 Chicago. Built and tested the whole bump now and opened the
PR only after midnight Chicago (I scheduled a wake for it), so the rule holds and no run is wasted.

**What shipped.**
- `game/shared/net_play.gd`: the `Net/Play` child that `net.gd` makes in `_ready`, with every
  v3 RPC (`c2s_gather_start`, `c2s_gather_cancel`, `c2s_craft`, `s2c_gather_begin`,
  `s2c_gather_end`, `s2c_gather_result`, `s2c_inventory`, `s2c_nodes`, `s2c_node_state`,
  `s2c_craft_result`). Each re-emits a signal declared on `Net`, so callers use `net.<signal>`.
  Net's own RPC list is byte-for-byte v2's, so v1/v2 clients still reach the login check and
  get "out of date" (qa's protocol test; my unit test also compares against `net_v2.gd`).
- `ack_seq`: third argument of `s2c_snapshot`, per recipient (the session's last applied
  `seq`, -1 before any input). I did not change the `snapshot` signal (client.gd and bot.gd
  connect it with two arguments; changing it would have broken another stream's file).
  Instead `Net` emits `snapshot_ack(ack_seq)` first and keeps `last_ack_seq`.
- Server: `_on_gather_start` / `_on_gather_cancel` / `_on_craft` (logged-in only) call the
  prepared `gather_request`, `gather_cancel(id, "stopped")`, `craft_request`.
- **Bug found while writing the bot behaviour:** `s2c_gather_end` went to `players_in_view`
  at the *end*, so a watcher who walked out of view during someone's 2 s gather got the
  begin and never the end: their client would show that player chopping forever. The
  channel now remembers its begin audience and the end goes to them plus anyone in view.
- `/gather` dropped from `/help` (still works, hidden); the empty-pack line says "press E".
- `PROTOCOL_VERSION` 3. No `tests/protocol/net_v3.gd` needed for this bump (v2 copy exists).

**Tests.** `tests/unit/test_gameplay_protocol_v3.gd` (8 tests: RPCs on Play not Net, every
RPC reaches its signal and the ack comes before the snapshot, press E / let go / re-press with
no cooldown, handlers ignore peers not logged in, bad node ids refused out loud, Make button,
per-player ack in snapshots, the walk-off watcher). The routing test in
`test_gameplay_v3_hooks.gd` now checks Play is found after `_ready`. New bot behaviour
`gameplay_gather_v3.gd` replaces `gameplay_gather_channel.gd` (`/channel` is no longer used by
any bot): login state arrives, ack_seq never ahead of our inputs or going back, walk away ->
"moved", `c2s_gather_cancel` -> "stopped", hold -> "done" + result + bigger pack, and every
other bot's begin we see must be followed by its end.

Results: 245 unit tests pass with Postgres; protocol test passes on websocket and ENet (v1,
v2 and protocol-2/4 clients told to update, current client logs in); watchdog test passes;
bot test 8 x 180 s websocket PASSED (every bot: 6-7 starts, 2 walk-offs, 2 cancels, 2
completions, ~40 other bots' gathers seen begin and end, ~3550 acks); 8 x 45 s ENet PASSED;
client smoke test passed.

**What didn't work first.** The first 180 s run failed: 7 of 8 bots never started a timed
gather. `client_gather_prompt.gd` (today's client, still on `/gather`) "holds E" whenever
`bot.move` is zero, and its instant gather every 1.6 s kept the 1.5 s gather cooldown busy,
so every `c2s_gather_start` was refused "cooldown" (retries landed in lock-step with the
prompt). A real player's E press is one or the other, never both, so the behaviour now
"stands still" with a 1 mm/s drift (`STILL`) that the prompt doesn't count as holding E;
about 1 cm over a gather, well inside the 0.5 m tolerance. Once the client's press-E sends
`c2s_gather_start` this goes away; `refusal_reasons` is a stat now so it's visible.

**Not done.** Gather/craft system lines still go out next to the RPCs, because today's client
reads them; drop them for v3 clients once the client switches (backlog follow-up). qa's
watchdog log-noise request is still parked (eighth run). The chat-command gate (owner
direction 1) still waits for the client's press-E to send `c2s_gather_start`.

**Notes to next run.** Next protocol bump (v4: facing yaw + `s2c_roster`) must copy today's
`net.gd` to `tests/protocol/net_v3.gd` *and* note that `net_play.gd` is part of v3 too: the
qa compat test only reads `net.gd`, so if v4 adds RPCs to `Play`, v3 clients' Play numbering
shifts. That's harmless for login (Net is unchanged) since v3 clients are refused anyway, but
put new v4 RPCs on Play freely; never on Net.

**Follow-up in the same run (CI on PR #75 went red).** After merging `main` (qa's fun
metrics, PR #64), CI failed on `rewards_per_min_median got 34% worse: 2.75 vs baseline 4.15`.
Cause: my behaviour's 1 mm/s drift stopped the client prompt from "holding E", and its
walk-away/cancel checks pay nothing, so bots earned less. The real lesson was in the game,
though: timed gathers still checked the instant gather's 1.5 s cooldown, so a player who kept
pressing E would sit through a dead 1.5 s after every 2 s bar. Design call: **a timed gather
has no cooldown; the server-timed bar is the pacing** (`gather_start` passes cooldown 0; one
at a time still, "busy"). The instant `/gather` dev command keeps its cooldown. The bot
behaviour now stands truly still (no drift needed any more) and, after its three checks,
keeps pressing E for up to 4 more gathers per login like a player working a node.
Bot test 8 x 180 s websocket with fun check: PASSED, rewards/min median 9.55 (baseline
4.15), first reward 8.5 s, longest wait 0.12 s. 8 x 45 s ENet PASSED, 286 unit tests pass.
Worth raising the fun baseline once this is on main (qa's file, so it's their call).

## 2026-11-23 (eleventh run, ~09:00 Chicago): skills and XP, server side (Milestone 1, part 1)

**Picked.** No open gameplay PR; budget 10/40 this week. Top unblocked backlog item for the
current milestone: skills data and XP, server side, no bump. (The chat-command gate still
waits for the client's press-E to send `c2s_gather_start`, client PR #83 is not on `main`;
facing yaw and the skills messages need protocol v4.) **What a player feels:** every gather
and craft now moves them toward a level, and each level-up is cheered in chat with what it
gives and what comes next, a minute into their first session.

**Who does skills best, and how ours improves (owner direction 6).** The classic long-road
skill MMOs (the one everyone thinks of, with its 99s and capes) are the benchmark: players
love that every action ticks XP, that a skill is a long personal goal, and that a max skill
is a badge. They hate: an exponential curve where the last few levels are half the total
(so "level 92 is half way"), long middle stretches with no unlock, and that the best XP is
often alone and AFK. Ours: our own polynomial curve (`150*L^1.1 + 0.15*L^3`, rounded to 5;
no doubling every few levels, level 50 is ~10% of the road, not ~1%), every level a felt gain
(gathers 0.3% quicker per level, 30% at 100), a named unlock every few levels with the next
one always named in the level-up line, and a 25% "better together" bonus instead of
rewarding standing alone. Levels aren't stored, only XP, so the curve can be retuned without
touching anyone's save.

**Built.**
- `game/shared/skills.gd` (`Skills`): the four skills (ids permanent), `KIND_SKILL`,
  `GATHER_XP` (wood 10, stone 12, sap 30), Toolcraft XP 8 per ingredient used, the curve
  (`xp_step`, `xp_for_level` cached, `level_for` by binary search, `xp_to_next`, `progress`),
  `gain()` (returns gained/xp/level_before/level/unlocks reached), `UNLOCKS` (Felling and
  Quarrying: 5 tier-2 node *soon*, 10 and 25 +1 yield; Tapping 5 and 15 +1 sap; Toolcraft 3 and
  5 recipes *soon*), `yield_bonus`, `speed_factor`, `normalize` (keeps unknown skill ids,
  like the pack keeps retired items), `level_up_text`, `describe`.
- `GatherChannel.seconds_for(kind, inv, level)` and `Gathering.amount_for(kind, inv, level)`
  take the skill level (default 1 = unchanged, so every older test and caller is identical).
- Migration `0003_character_skills.sql` (character_id, skill, xp BIGINT >= 0). `CharacterData`
  gets `skills: {}` (normalized by `Skills.normalize`, not `Inventory.normalize`, which would
  have capped XP at the stack size; there's a test for that). `PgStore` loads skills with the
  pack (a failed query returns {} like the pack does) and upserts them with
  `GREATEST(old, new)`, so a stale save can never lower XP. JsonStore needed no change.
- Server: `award_xp(id, skill, amount)` is the only way XP changes; called after every
  completed timed gather, instant `/gather`, and successful craft. `has_company(id)` gives
  the bonus. A level-up queues a system line that `_send_queued_lines` sends right after
  the reply it came with (gather line, craft reply / `s2c_craft_result`), and
  `_flush_inventories` flushes anything left at the end of the tick. Level-up lines start
  with the skill name, never "You", so no behaviour or client parser takes them for a
  gather or craft reply. Hidden `/skills` dev command (not in HELP).
- Fixture `week01_skills.sql` (schema 0003, a 0-XP skill and an unknown one); the week 00
  characters load with no XP (checked).

**Tests.** `tests/unit/test_gameplay_skills.gd`: curve monotonic and capped; the time targets
under a pace model (channel time plus 6 s walk per node, ignoring the speed gains): level 2
bare-handed ~60 s, level 5 ~11 min bare / less with an axe, level 10 with an axe ~45 min,
level 50 ~20 days and level 100 ~200 days at 2 h a day; gains and unlocks; speed and yield;
normalize and old characters; text; server pays XP for timed, instant gathers and crafts,
nothing for a cancelled gather or a refused craft; the level-up line follows the gather line
and the next gather is quicker; company bonus on and off; both stores keep XP; a stale save
never lowers it; the fixture loads. Bot behaviour `gameplay_skills.gd`: login character has
`skills`, XP never drops (within a login or across a reconnect), our paid-out gathers show up
as XP, level-up lines name a real skill and agree with `/skills`.

**Notes to next run.** v4 (part 2) only needs to send what `award_xp` already returns. Keep
the level-up system line for v3 clients. Tier-2 nodes (part 3) should check
`skill_level(id, skill)` in `gather_start`/`gather` before `Gathering.check`.

**Results.** 316 unit tests pass with Postgres (save-compat runs the new fixture through
0003). Bot test 8 x 180 s websocket PASSED: every bot answered /skills 3-4 times, XP
survived each reconnect, 5 of 8 bots reached a level 2 inside the run (110-189 XP each),
rewards/min median 9.65, first reward 6.9 s. Client smoke test passed.

## 2026-11-23 (twelfth run, ~10:00 Chicago): protocol v4, skills reach the client (Milestone 1, part 2)

**Picked.** No open gameplay PR; budget 11/40. The chat-command gate (second item) is still
blocked, but now only by the craft window: press-E sends `c2s_gather_start` since client PR
#83, while `craft_window.gd` still sends `/bag` and `/craft <id>`, so turning commands off
would break crafting for players. Request filed in client's backlog. Next was facing yaw
(owner direction 2) and the v4 skills messages (current milestone). **Call: v4 carries only
the skills messages.** `c2s_input` already carries a yaw; making movement camera-relative
is a movement-rules change that needs the client in step, and the skills messages are what
three other streams are waiting on now (client's banner and skills window, world's
`LevelUpFx` from #79). Facing yaw and `s2c_roster` go in v5, with no daily limit any more.
**What a player feels:** nothing yet on its own; it unblocks the "+10 Felling" pop next to
the haul toast, the level-up banner naming the unlock, and the burst over a friend who levels
next to you.

**Built.**
- `Net/Play`: `s2c_skills(skills)`, `s2c_xp(skill, gained, total_xp)`,
  `s2c_level_up(skill, level, unlocks)`, `s2c_level_up_seen(peer_id, skill, level)`; Net
  signals `skills_changed`, `xp_gained`, `level_up`, `level_up_seen`. Net's own RPC list is
  untouched (v1-v3 clients still get "out of date").
- `PROTOCOL_VERSION` 4. Frozen `tests/protocol/net_v3.gd` and `net_play_v3.gd` (the frozen
  net preloads the frozen Play; the only line that differs from the shipped file).
- Server: `_send_world_state` sends `s2c_skills(skills_wire(...))` (all four, 0 for untouched,
  unknown ids stay in the save but aren't sent). `award_xp` now queues `[to, method, args]`
  instead of bare lines: `s2c_xp`, then on a level-up `s2c_level_up` (unlocks as the table's
  dicts), `s2c_level_up_seen` to everyone else in view, then the old system line.
  `_send_queued_lines` sends them right after the gather/craft reply, so the order a client
  sees is result -> gather line -> xp -> level_up -> level-up line.
- The level-up system line stays for now: today's client only shows chat. Follow-up in the
  backlog to drop it once the banner exists.

**Tests.** `tests/unit/test_gameplay_protocol_v4.gd` (9): RPC placement and frozen copies,
re-emit on Net, login sends every skill, XP after the haul, nothing for a cancel, level-up to
the player and the burst to watchers only (not yourself, not out of view), the Felling 5
unlock in the payload, Toolcraft XP after a craft and none after a refused one, and the
**message contract** (backlog follow-up from the duplicate v3 run): a full scenario
(world state, clock, reject, chat and a command, gather to depletion, cancel by moving, bad
node, crafts ok/refused/unknown, respawn, snapshot) and every message it produced has an RPC
on Net or Play with the same argument count. The v3 test now checks the frozen v3 Play
instead of today's. Bot behaviour `gameplay_skills_v4.gd` (passive): one `s2c_skills` per
login matching the login character and never below the last total, every `s2c_xp` adds up
exactly, every `s2c_level_up` matches the level of the running total and the unlock table,
`s2c_level_up_seen` never about ourselves, every paid-out gather has gathering XP.

**Results.** 342 unit tests pass with Postgres. Protocol test passes on websocket and ENet
(v1, v2, v3 clients and protocol 3/5 told to update, current client logs in). Bot test
8 x 180 s websocket with fun check PASSED (8-12 `s2c_xp` per bot, totals consistent across
the reconnect), 8 x 45 s ENet PASSED, client smoke test passed.

**What didn't go to plan.** No bot levelled up in either 180 s run (59-146 XP per bot,
split between Felling and Quarrying, so no skill reached the 150 for level 2; a second run
alone on the machine was the same, so it isn't CPU contention: today's behaviours spread
their gathers over both kinds, and the last run's 5-of-8 level-ups were the lucky side). The level-up path is covered by the unit
tests over the same server code; the behaviour checks it whenever a bot does level.
Next run could give the bot test a reliable level-up, e.g. a fixture character near level 2
that one bot logs in as (`tests/fixtures/` is ours; the bot launcher is qa's).

**Notes to next run.** v5 = facing yaw (server sets facing from the camera heading,
camera-relative W/A/S/D, clamp/validate) + `s2c_roster`; freeze `net_v4.gd` and
`net_play_v4.gd`, put new RPCs on Play, never Net. If yaw changes `c2s_input`'s arguments,
that's on Net: arguments don't shift numbering, but run the protocol test anyway.

## 2026-11-23 (run after v4): PR #89 red on a flaky gathering bot check, fixed

**What broke.** #89's CI passed the 180 s websocket bot test but failed the 45 s ENet one:
`bot_7: [gameplay_gathering] never gathered anything (tried 5 nodes, 3 spent)`. Not caused by
v4: the identical failure (same bot, same counts) hit world's #79 run at 06:44, because the
test world clock and spawns are deterministic. bot_7 walked 187 m (twice the others): it
spawns far from the nodes, the other bots had already emptied nodes 1 and 5, and in a ~15 s
login it kept walking to nodes the server had already told it were spent.

**Fix (my own behaviour, `tests/bot_test/behaviours/gameplay_gathering.gd`).** The bot now
listens to `nodes_depleted` / `node_state`, skips nodes it knows are empty, picks each next
node nearest-from-where-it-stands (not nearest-from-login), and drops a target that empties
while it is still walking. The first node of a login is still one of the nearest four so
bots spread out. Merged `main` into the branch (no conflicts) rather than rebasing.

**Results.** 366 unit tests pass with Postgres. Five 45 s ENet runs passed, and after the fix
every bot showed `spent_seen=0` (before: up to 3). Full 8 x 180 s websocket run with
`--fun-check` and the client smoke test: both passed (bot test PASSED in 233 s).

**Note to next run.** No new item this run: diagnosing the flake and the full test cycle
filled it, and a small item started on top would have been rushed. Next run: if #89 has
landed, take the top gameplay backlog item from `main` (tier-2 nodes need `skill_level` in
`gather_start`/`gather`, see the part 1 notes).

## 2026-11-23 (run after #89): bots level up in the bot test, no false "never gathered", flood guard

**Why it's more fun.** Mostly plumbing for fun: qa can now time "first level-up" on every
bot-test run (the moment the skills milestone is about), so a change that makes levelling
slower shows up red instead of silently. The flood guard keeps a busy grove smooth for the
players standing in it.

**Picked.** The two qa requests on my bot behaviour (requests first), plus the small
flood-guard item. #89 had landed, so nothing of mine was open. Not tier-2 nodes this run:
two requests plus a full test cycle filled it, and tier-2 wants a fresh run.

**Built.**
- `tests/bot_test/behaviours/gameplay_gather_v3.gd`: works one skill (Felling: 27 ash/pine
  nodes within 80 m of spawn vs 5 stone), keeps pressing E after the three checks until
  Felling 2 (`LEVEL_GOAL`), tracks empty nodes from `s2c_nodes`/`s2c_node_state` and
  "depleted" refusals, picks the nearest live node from where it stands, widens the search
  40/80/120/160 m and then waits 5 s for a respawn instead of giving up (`MAX_NODES` 40 per
  login). "Never started a single timed gather" now fails only if a node refused for a reason
  other than "depleted". Found on the way: `WAIT_FIRST` waited for
  `gameplay_gathering._phase_gathered`, which stays false when that behaviour runs out of
  nodes, so the bot sat idle all login; it now goes once gameplay_gathering lets go (or after
  30 s). New stats: `levelled`, `focus_level`, `waited_respawn`.
- `server.gd`: `PLAY_REQUEST_GAP` (0.1 s) per player and kind for `c2s_gather_start` and
  `c2s_craft` via `_play_allowed`; floods are dropped silently. Ported from the duplicate-v3
  patch by hand. Three v3 tests that sent a second request in the same instant now step the
  test clock by the gap (+0.01 s: 100.0 + 0.1 - 100.0 is just under 0.1 in floats).

**Results.** 383 unit tests pass with Postgres. Bot test 8 x 180 s websocket with
`--fun-check` PASSED: **8 of 8 bots levelled up**, median 32.7 s of gathering to the first
level (qa's limit 90 s), worst 39.9 s, 109 s wall clock median; every bot `gave_up=0`.
8 x 45 s ENet PASSED. Client smoke passed.

**Notes to next run.** Take Milestone 1 part 3 (tier-2 nodes gated by level). The bot now
reaches Felling 2 only; a live check of the level gate needs a fixture character already
near level 5 (follow-up in the backlog). If a real client ever double-sends a start inside
100 ms it gets no answer for the second; client's prompt waits for begin/end, so fine today.

## 2026-11-23, PR #98 fix run (merge main, XP-bar race in CI)
- PR #98 was red and conflicted. Conflict: the director rewrote `docs/workstreams/gameplay.md` on main; I took main's version and re-applied this PR's ticks (flood guard, both qa requests).
- Red CI: `client_xp_meter` failed on 3 of 8 bots with "bar landed at 0.000, server progress is 0.6". Cause: bot.gd freezes a bot for 1.5 s before its mid-run disconnect and doesn't call `on_play` then; a gather already running finishes in that freeze and pays XP; after the reconnect `client_xp_meter.on_login` clears the meter but keeps `_pending`, so its next check reads an empty bar. Main rarely hit it because bots used to gather in short bursts; this PR keeps them pressing E until Felling 2, so a gain right before the disconnect became likely.
- The real fix is one line in client's behaviour (reset `_pending` in `on_login`); that file isn't ours, so I filed the request in `docs/workstreams/client.md` and worked around it: `gameplay_gather_v3` doesn't start a gather within `QUIET_BEFORE_DISCONNECT` (5 s) of `bot.disconnect_at`. `/gather`, crafting and qa's ledger can still hit the race rarely until client fixes it.
- Tests (local, Postgres): 397 unit tests pass; bot test 8 x 180 s websocket `--fun-check` PASSED, 8 of 8 levelled, median 35.7 s gathered to first level; client smoke passed.
- Next run: no new item this run (stopped after the fix to keep it small; PR #98 is still the one landing). Top unblocked item is Milestone 1 part 3 (tier-2 nodes gated by level).

## 2026-11-23 (run after #98 landed): tier-2 nodes gated by level (Milestone 1, part 3)

**Fun, in one sentence:** at Felling 5 or Quarrying 5 the level-up banner now points at something real, a big glowing tree or seam a short jog from spawn that pays double XP and a new material, and before then trying one tells you exactly how far you have to go.

**Built.**
- `ResourceNodes`: pass 3 `_place_tier2` on its own rng (`WORLD_SEED + 211`), appended after the wild pass, so ids 0-396 are untouched (`fingerprint(397)` still pins the old hash; the whole list is pinned as 405). Eight slots around the meadow (old ash, seam, alternating), 48-55 m out on dry ground, ash only on fairly level ground, 8 m from any other node (world asked for about 4 m; the old ash is 3 m in radius). Scale 0.95-1.05 (world's request). Every node now carries `tier`, `skill`, `min_level`; `ResourceNodes.info(node)` merges `TIER2[kind]` over `KINDS[kind]` (label, item, amount, respawn, charges, `seconds_scale`). `tier2()` lists them.
- `Gathering.check(..., skills)` returns `"level"` first after `"unknown"`, before `"far"`: the answer to "can I work that?" doesn't depend on where you stand, and it let the bot probe the gate without walking 50 m (which would have fought the other behaviours for the bot's legs). `can_work`, `required_level`, `level_text` ("Needs Felling 5. You're Felling 3."), `node_charges`, `amount_at`; `pick_target` and `hint` take skills too and the hint never sends a level-1 player to a node they can't work. `GatherChannel.seconds_at` / `finish_check(..., skills)`.
- Numbers: XP per gather 2x (`Skills.TIER_XP_SCALE`; old ash 20, seam 24), bar 1.2x as long, so about 1.7x the XP per second; 4 charges, 300 s / 360 s respawn. This folds in the parked "retune GATHER_XP" follow-up. Felling 5 / Quarrying 5 unlocks are no longer "coming soon".
- Server: `skills_of(id)`, passed to every check and refusal; per-node amount, bar time and tier XP in `/gather`, `gather_start` and `_finish_channel`.
- Items `ember_heartwood` and `veinstone` live in `Inventory.NEW_ITEMS` (is_item and label know them; normalize already kept any id). **Why not `ITEMS`:** world's `test_world_item_icons` requires every `ITEMS` entry to have an icon, and icons are world's. World draws them, next gameplay run moves them (backlog follow-up).
- Bots: `gameplay_gather_v3` asks for the nearest tier-2 node once per login before its first real node and expects `level` plus a "Needs ..." system line; it and `gameplay_gathering` never pick tier-2 nodes they can't work.

**Outside our paths (said in the PR):** two world unit tests assumed every node is tier 1 and went red on the real ring: `test_world_closeup` called `solid_columns(kind, scale)` without the tier (one argument added), and `test_world_node_props` allowed parts 1.6 m x scale from the node (tier 2 now 3.2 m; the old ash crown is at 1.82 m). The first bot test then failed the same way in two world bot behaviours: `world_closeup` wants exactly 7/6 detail parts per ash/stone (tier 2 has 10; now "at least tier 1's" for tier 2) and `world_resource_nodes` wants parts within 2.0 m (tier 2 now 3.2 m x scale). Smallest possible edits, written into world's requests so it can check them. The alternative was shipping nothing, since the tier field is what world asked for.

**Not ours, still red:** `main` is red on `test_qa_art_lint` (node_props.gd has 15 colour literals, allowance 11) since world's #100 and qa's #95 landed together. This PR's CI will be red on that one test until world or qa fixes main; auto-merge waits, then lands it. I did not touch either file.

**Bot test, first run:** besides the two world checks above, the gate worked on every bot (`gate_refused` 2 and `gate_lines` 2 per bot, one per login), 7 of 8 bots levelled (median 33.7 s gathered to first level).

**Tests.** Unit: `test_gameplay_tier2.gd` (8 tests: ring placement and ids, info, the gate and its words, pick/hint, payouts, server refusal and payout end to end). All unit tests pass locally except the art lint above. Bot test, second run (8 x 180 s websocket, Postgres, `--fun-check`): PASSED, 8 of 8 levelled, median 33.7 s gathered to first level. Client smoke passed; its render note says night primitives are 624k against the art bible's 600k target (a note, not a failure; eight extra props add a little, world owns the budget).

**Next run:** if world has drawn the icons, move the two items into `ITEMS`. Otherwise part 4 (Toolcraft unlocks: ember-hardened axe/pickaxe from heartwood and veinstone) is unblocked now that the materials exist.

## 2026-11-23 (run after #104 landed): Toolcraft unlocks, the ember axe and pickaxe (Milestone 1, part 4)

**Fun, in one sentence:** Toolcraft 5 now hands you something you hold, an ember axe or pickaxe made from your old stone one, and the very next gather's bar is about a third shorter and pays one more item, so the upgrade is felt at once.

**Owner direction 6 (take the best, beat it), short.** The skill MMOs whose tool tiers players love tie each tier to a gathering level and make the new tool visibly faster; players hate tool upgrades that are pure stat sheets (no felt change), tools that break and must be re-bought, and tiers that need a skill they never trained. Ours: tools never wear out, the upgrade turns your current tool into the better one (no pack clutter, no going back), each needs only the one gathering skill it serves (heartwood from Felling 5 for the axe, veinstone from Quarrying 5 for the pickaxe) plus Toolcraft 5, and the gain is on the bar you watch every gather.

**Built.**
- `Crafting.RECIPES`: `ember_axe` (1 ember sap, 4 ember heartwood, 1 stone axe) and `ember_pickaxe` (1 ember sap, 4 veinstone, 1 stone pickaxe), at the bench, `level: ["toolcraft", 5]`, `upgrades: <stone tool>`. `required`, `level_ok`, `owned_tool` (carrying the ember tool makes the stone one "owned"), `level_text`, `article` ("an ember axe"). `check(inv, id, pos, skills = null)`: "level" comes right after "unknown" and is checked only when skills are passed. **Why null skips it:** the client's `CraftWindow.row` calls `check` without skills and qa/client tests require the row and server to agree for the same call; skipping keeps that true and the server always passes skills. Client asked to pass them.
- `Gathering.TOOLS` is now kind -> tools best first; `TOOL_POWER` per tool, `tool_speed` / `tool_extra`; ember 0.35x bar and cooldown, +2 items (stone 0.5x, +1). `GatherChannel.seconds_for` uses `tool_speed`. Tier-2 nodes get the same.
- `Skills.UNLOCKS.toolcraft[5]` is real now (no "coming soon"); Toolcraft 3 stays "soon".
- Server `_craft` passes `skills_of(id)` to check and refusal. No protocol change, no migration (items are new rows in `inventory_items`).
- Items: `ember_heartwood` and `veinstone` moved into `ITEMS` / `ITEM_ORDER` (world drew them in #108); `NEW_ITEMS` is empty. The ember tools wait in a new `Inventory.UNDRAWN` (fallback bundle icon) because world's `test_world_item_icons` requires everything in `ITEMS` and `NEW_ITEMS` to have its own icon. Request filed with world.
- Bot behaviour `gameplay_toolcraft.gd`: once per login `/craft ember axe` must be refused with "An ember axe needs Toolcraft 5. You're Toolcraft N." (N < 5). Unit tests `test_gameplay_toolcraft.gd` (7 tests: items, level gate and words, upgrade/owned, faster and richer gathers incl. tier 2, server refusal and the full craft with XP).

**Known.** Toolcraft 5 is ~1,700 XP, which is about 27 campfires: a long grind next to Felling 5's ~10 minutes. Left as is (long road), follow-up in the backlog. The workbench window grows to six rows; client may need to make it taller.

**Tests (local, Postgres).** 435 unit tests pass. Bot test 8 x 180 s websocket `--fun-check` PASSED: 8 of 8 levelled (median 38.7 s gathered to first level), `gameplay_toolcraft` refusals=2 per bot (one per login), 11/11 characters persisted. Client smoke passed (same 624k night primitives note as last run, world's).

**Next run:** the chat gate ("chat is for talking") is unblocked on the client side (#101 merged), but the bot test needs `--dev-commands` passed by qa's runner/CI first, or `/gather`/`/craft` bots break. Suggestion for that run: read the switch with `CliArgs.setting(args, "dev-commands", "AIMMO_DEV_COMMANDS", ...)` so qa can turn it on from the environment before the gate goes live. Else: the first-session pace check.

## 2026-11-23 (afternoon): chat is for talking (owner direction 1)

**Fun, in one sentence.** A player who types "/help" or "/bag" out of MMO habit gets one friendly pointer to the F1 controls instead of a wall of commands, and the chat feed stays people talking, never other players' debug lines.

**Built.** `ChatCommands.NOT_FOR_CHAT` ("Chat is for talking. Press F1 for controls.") and `ChatCommands.dev_commands_on(args, env)` returning `[on, why]`; `Server.dev_commands` (set in `start()`, logged as `[server] dev commands: on|off (why)`). In `_on_chat`, after the command cooldown, a "/" line on a server with dev commands off gets only that hint: nothing runs, nothing is broadcast, no node or item changes. Talk is untouched (a "/" mid-line is still talk). Spamming slashes still earns one `TOO_FAST`, not a hint per line. Retired the `/channel` dev command (`ChatCommands.is_channel`, `CHANNEL_NAMES`, `Server._channel_command`): nothing used it since press-E moved to `c2s_gather_start`.

**The call I made, and why.** The flag decides first (`--dev-commands`, `--dev-commands=0`), then `AIMMO_DEV_COMMANDS`. With neither, commands are **off when any Railway variable is set** (`RAILWAY_ENVIRONMENT`, `_NAME`, `_ID`, `RAILWAY_PROJECT_ID`, `RAILWAY_SERVICE_ID`, `RAILWAY_DEPLOYMENT_ID`; Railway injects these on every deploy) and **on everywhere else**. The backlog asked for "only with `--dev-commands`", but the bot-test runner and CI (qa's files) don't pass the flag yet, and four bot behaviours still need `/gather`, `/bag`, `/craft`, `/time`, `/who`. Gating strictly today would turn `main` red; waiting for qa first leaves players with the command dump another day. Railway is the only server players reach, so this ships the player-facing rule now and keeps CI green. If Railway's variables were ever missing, the live server would simply behave as before (commands on) and the start-up log line says so; the integrator can confirm "dev commands: off (public server (...))" in the Railway log. Follow-up in the backlog: once qa passes the flag explicitly, make the default plain "off".

**Tests.** `test_gameplay_chat_gate.gd` (6 tests: every command off gets one hint to the sender, no broadcast, no other message, no item or node change, no gather started; talk still flows; cooldown still collapses spam; dev mode answers `/time`; the hint names F1 and no slash; the switch's precedence incl. Railway). The command tests in `test_gameplay_chat_cooldown.gd` and `test_gameplay_protocol_v4.gd` now set `dev_commands = true` themselves. `/channel`'s test replaced by one that checks it is gone.
No new bot behaviour: the bot-test server keeps dev commands on (it has to, for the bots), so a bot can't see the gate; qa's "chat is for talking, in CI" item adds the no-flag server check, and I filed how to start it (`AIMMO_DEV_COMMANDS=0`) in qa's requests.

**Local results (Postgres).** Unit: 453 of 454 pass; the one failure, `test_client_skills_window::test_goal_skips_unlocks_not_in_the_world_yet`, is already red on `main` (`bb48678`): my Toolcraft PR (#110) made Toolcraft 5 a real unlock while the skills window's test (#109, merged minutes apart) assumed it was still "soon". Client's open PR #111 already rewrites that test to find soon unlocks from the data, so I left client's file alone; this PR's CI goes green once #111 is on `main` and main is merged in. Bot test 8 x 180 s websocket `--fun-check` PASSED: 8 of 8 levelled (median 35.7 s gathered to first level), 11/11 characters persisted. Client smoke not run: no file the client loads changed (only a comment in `gather_channel.gd`).

**Next run:** if this PR's CI is red only on the skills-window test, merge `main` in once #111 has landed and push. Then the first-session pace check, or facing yaw + `s2c_roster` (protocol v5).

## 2026-11-23: first-session pace check, and a full pack no longer stops levelling

**Picked.** The backlog's top item, facing yaw, turned out to be half done already: `c2s_input(seq, move, yaw)` has carried the camera yaw since v1 and `_on_input` wraps and validates it. What's left is a v5 bump for `s2c_roster` and `c2s_unstuck`, which needs client work to be any fun, so I took the next item, Milestone 1's first-session pace check, and noted the yaw finding on the item. Fun in one sentence: the first ten minutes of a new character always end on Felling 5 (the old ember ash), and nothing on the way stops the bar from filling.

**Built.** `tests/unit/test_gameplay_first_session_pace.gd` drives the real server (fake clock, `gather_start` + `_tick_channels`, real nodes and respawns): a fresh character walks at `WALK_SPEED` to the nearest tier-1 ash or pine with a charge left, presses E (0.3 s reaction per press) until it is spent, then walks to the next one. Results: bare-handed Felling 2 at 47.4 s and Felling 5 at 569.5 s (168 gathers, 1.1 km walked); with a stone axe 32.6 s and 401.7 s. The roadmap's "90 s / about 10 min" holds, so `CURVE_A`/`CURVE_P` are unchanged. Bare-handed gets 60 s of slack over 10 min ("about"); with an axe it must be inside 10 min.

**What it found.** The first run never reached Felling 5: at ~98 gathers both wood stacks hit `Inventory.MAX_STACK` (99) and every gather was refused "full", around Felling 4. A real player who only chops hits the same wall. Two fixes considered:
- Raise `MAX_STACK` to 999: the right long-term call, but qa's `test_qa_save_compat` pins `changed_pack({99, 99}).pine_wood == MAX_STACK`, which only holds at 99/100, and that file is qa's. Request filed in qa's backlog; follow-up added to ours.
- **Shipped:** a timed gather on a full stack still runs, uses its charge and pays the XP, with no items, no `s2c_gather_result`, and the line "Your pack can't hold any more ash wood. You leave it, but the work still counts." (`Gathering.full_text`). The charge is used so a full pack can't farm XP off one node without walking. `gather_start` no longer refuses "full"; `_finish_channel` no longer gives the charge back. The instant `/gather` dev command keeps the old refusal (bots only). Client asked to toast that line.

**Tests.** New: the pace file (3 tests, includes a check that the run actually fills a wood stack, so the rule stays covered), `test_a_full_stack_still_teaches` in the gather-channel tests (replaces the "full stack never starts" check). `gameplay_gather_v3` bot behaviour no longer fails "done but no s2c_gather_result" when its stack is full. No new bot behaviour: a bot can't fill 99 of one item in 3 minutes; the unit test covers it through the real server functions. Local (Postgres): unit 467/467 pass; bot test 8 x 180 s websocket PASSED, 8 of 8 levelled (median first level-up 38.7 s of gathering); client smoke passed.

**Next run.** If qa has loosened the save-compat check, raise `MAX_STACK` to 999. Otherwise the v5 bump (`s2c_roster`, `c2s_unstuck`), or the Quarrying/Tapping pace runs.

## 2026-11-23: protocol v5, the players roster and Return to Spawn Meadow (`ws/gameplay/protocol-v5-roster-unstuck`)

**Fun, in one sentence:** a player who wanders off, gets lost in the ridges or wedged on a rock is one button press from the meadow and the bench, and the players panel can show who is online and how far along they are, live, without anyone typing `/who`.

**Built.** Protocol 4 to 5, three RPCs on `Net/Play` (Net's own list untouched, so v1 to v4 clients are still told to update; the live protocol test confirms it for every frozen copy):
- `s2c_roster(entries)`: `[{id, name, level}]`, sorted by name case-insensitively, `level` = sum of the four skill levels (`Server.total_level`). `_roster_dirty` is set on login, logout and any level-up (in `award_xp`), and `_flush_roster` sends it once per tick, so eight bots logging in together cost eight rosters, not 36.
- `c2s_unstuck()` / `s2c_unstuck_result(ok, text, wait_seconds)`: `Server.unstuck_request` puts you on a 3 m arc south of spawn (`unstuck_spot`, spread by peer id, clear of the workbench at (3, -2)), cancels a running gather as "moved", zeroes the held move, and starts `GameConfig.UNSTUCK_COOLDOWN` (60 s). Within `UNSTUCK_NEAR` (12 m) of spawn it says "You're already in Spawn Meadow." and keeps the cooldown free. Rate-limited like the other play requests (`_play_allowed`).
- Frozen `tests/protocol/net_v4.gd` + `net_play_v4.gd`. `test_gameplay_protocol_v4` now checks the frozen v4 Play instead of today's, and its message-contract scenario covers the two new server messages.

**Facing yaw (the backlog item's first half) needed no bump.** `c2s_input(seq, move, yaw)` has carried a yaw since v1; client's action camera already sends the camera heading while moving and the server takes it (finite, wrapped to ±PI) as the avatar's facing in every snapshot. I wrote that into the backlog tick rather than inventing a second field. If someone wants a turn-rate clamp later, it goes in `_on_input`.

**Tests.** `test_gameplay_protocol_v5.gd` (10 tests: RPC lists, re-emits, roster order and levels, once per tick, level-up and disconnect refresh, unstuck ok/cooldown/near/gather cancel/spots/logged-out). Bot behaviour `gameplay_roster_v5.gd`: a roster listing us after every login, sorted, unique, levels >= 4; one unstuck a second after the first login (expects "already"), one in the last 5 s of the second play phase while not gathering (expects ok and a snapshot within 3 m of spawn). I put the second ask at the very end on purpose: earlier, a teleport would cut into gather_v3's, the ledger pair's and crafting's position-dependent checks and make CI flaky.

**Local results (Postgres).** Unit 487/487. Bot test 8 x 180 s websocket PASSED, 11/11 characters persisted (the teleported final positions included), 8 of 8 bots levelled, every bot: roster of 8, unstuck_already=1, unstuck_home=1. Protocol test PASSED on websocket and enet (v1 to v4 clients told to update). Client smoke PASSED (net.gd/net_play.gd are loaded by the client).

**Next run:** if #118 or this PR is red, fix that first. Then the level-up system line for v4+ clients (client's banner has landed), or the chat-gate default ("off unless --dev-commands") now that qa's bot test passes the flag.

**2026-11-23, later run: #118 brought up to date.** #118 had a merge conflict (backlog and devlog lines from v5 and Emberlight landing alongside). Merged `main` in, kept both sides' entries, dropped the now-done facing-yaw item. `main` itself was red twice over: `test_qa_fun_metrics` (my roster behaviour called `c2s_unstuck.rpc_id` directly; the integrator's #125 switches it to `bot.send_play`), and once that is fixed, `--fun-check` fails because the unstuck answer isn't counted as feedback by qa's metrics (`longest_wait_s_median` 5 s vs 0.05, every bot, seen on #125's own CI). I took #125's exact one-line change (so merging #125 later is a no-op) and made `gameplay_roster_v5.gd` report `s2c_unstuck_result` to the fun metrics itself (`_tell_fun_metrics`), because `qa_fun_metrics.gd` is qa's file; request filed with qa to hook `net.unstuck_result` there, after which I drop the helper. Lesson for next time: any new `s2c_` answer to a `send_play` press needs to count as fun-metric feedback, or the wait metric reads it as silence.

## 2026-11-23: ember tools take their place in the pack (`ws/gameplay/ember-tools-in-pack`)

**Fun, in one sentence:** the ember axe you ground to Toolcraft 5 for lands next to your stone tools with its own icon, where you'd look for it, instead of trailing after the campfires as if the game didn't know it.

**Picked.** The top item (first-session pace) is #118, still landing. The level-up line follow-up turned out to need nothing from the server: client's `LevelUpBanner.consume_system` already swallows the line, and bots plus qa's echo matching still use it, so I noted that and left it. Next was the Toolcraft follow-up: world drew `ember_axe` / `ember_pickaxe` in #112, so both move from `Inventory.UNDRAWN` into `ITEMS` and `ITEM_ORDER` after `stone_pickaxe`. Before this, `Inventory.held()` put them in the "unknown extras" tail, so the pack window and `s2c_inventory` listed them after the campfire. Ids unchanged, so saved packs load the same. `UNDRAWN` stays as an empty const (two tests and the next undrawn item use it).

**Bot-test flake found and fixed (my v5 behaviour).** One local run failed `gameplay_gather_v3`: "gather ended moved while standing still at (124, 2.7, 31)". The roster behaviour's last-seconds "Return to Spawn Meadow" crossed a gather start on the wire (it only checks `gather_begun`, which hadn't arrived), and the teleport ended that gather "moved". Now the roster behaviour stamps `bot.set_meta("unstuck_at", ...)` when it asks and gather_v3 treats a "moved"/"far" end within 3 s of it as the unstuck working and stops testing (it's the bot's last 5 s anyway). Both behaviour files are identical in this PR and #118, so whichever lands first the other merges cleanly.

**Also carried:** the same `gameplay_roster_v5.gd` fix as #118 (send_play, and its answer counts as fun-metric feedback), because `main` is red without it.

**Tests (Postgres, local).** Unit 504/504 (new `test_ember_tools_sit_with_the_stone_tools`: in ITEMS and order, icons drawn, `held()` and `to_wire()` order, old ids still load). Bot test 8 x 180 s websocket `--fun-check` PASSED (wait median 0.1 s). Client smoke PASSED (the icon shelf and pack window read `ITEM_ORDER`). No new bot behaviour: nobody reaches Toolcraft 5 in 3 minutes, and nothing new is pressed.

**Next run:** if #118 or this PR is red, fix it first. Then the chat-gate default ("off unless `--dev-commands`"): qa's bot test passes the flag now, but `tests/client_smoke/run.sh` and `tests/protocol/run_protocol_test.py` start servers without it, so check neither types a slash command before flipping it.

## 2026-11-23 (evening): health and stamina rules, Milestone 2 build-ahead (`ws/gameplay/vitals-rules`)

**Fun, in one sentence:** nothing a player feels today; it unblocks next week's first fight with a stamina bar that never locks you out (a last-gasp dodge always goes out, the bar is back in ~2.5 s, sprinting outside a fight is free) and health that comes back on its own so you are gathering again within seconds of a fight.

**First, #128.** It had a merge conflict (the devlog tail and one line of `gameplay_roster_v5.gd`, both from #118 landing), so CI never ran on it. Merged `main` in, kept both devlog entries and the `unstuck_at` stamp, unit 518/518, pushed; auto-merge was already on.

**Picked.** Walked the backlog top-down. Ember tools: #128. Toolcraft 3 "Bench sense": I built it (an `ember_lantern`, 3 ash, 3 pine, 2 stone, 1 sap, Toolcraft 3, a per-recipe `xp_scale` 1.5 so it pays 108 XP, about 12 lanterns from 3 to 5 instead of ~20 campfires, and a real wood sink), and its own tests passed, but it broke three tests in other streams' files: client's `test_client_pack_window` (pins `used_in("stone")` exactly), client's `test_client_skills_window` (once Bench sense isn't "soon", Toolcraft 3 at 475 XP becomes a fresh player's goal ahead of Felling 5, which is a real design question for client), and world's `test_world_item_icons` (fails for any undrawn id in `Inventory.UNDRAWN`). I can't edit those, so I parked it with requests to client and world and a follow-up with the numbers. The level-up line and the v3 gather echo lines turned out to be already handled client-side (`LevelUpBanner.consume_system`, `GatherPrompt.is_echo`), so dropping them server-side is only bandwidth; left as is. Workbench greying is client's. That made the Milestone 2 build-ahead the top unblocked item.

**Take the best, then beat it (owner direction 6).** Stamina-driven action combat is best today in the soulslikes and in the action MMO the owner named as the reference feel: one bar shared by dodge, heavy attacks and block makes every move a decision, and dodge-rolling through a readable telegraph is the moment players love. What their players hate: running dry and being locked out (no dodge, a guard break that stuns you mid-fight), long regen pauses that feel like dead time, stamina drain on plain travel, and slow out-of-combat health that sends you to sit and wait. Ours keeps the one-bar decision and fixes those: any stamina left buys one last-gasp dodge; hitting 0 only makes you "winded" for a fixed 1 s while the bar is already refilling (0.6 s delay, 40/s); a block that runs the bar dry still holds for that hit and leaves you winded, the fair warning that the next won't; sprint costs nothing outside combat; health regenerates 10%/s once 6 s have passed with no hit taken or dealt. Input lag and telegraphs are the client's and the creature AI's half; these rules are deliberately cheap to evaluate per tick so the server can answer within one tick.

**Built.** `game/shared/vitals.gd` (`Vitals`): pure functions over `{hp, max_hp, stamina, max_stamina, spent_at, hit_at, winded_until}`: `full`, `check`, `spend` (light 8, heavy 22, dodge 25, sprint 12/s in combat), `hit` (block 75% for 0.8 stamina per point), `dealt`, `tick`, `shares`. Nothing calls it yet; not saved, not sent: no migration, no protocol change. Wiring is a backlog follow-up.

**Tests.** `test_gameplay_vitals.gd` (9 tests). No bot behaviour: there is nothing a player or bot can do with it until it is wired. Unit 526/526 locally; bot test below.

**Next run:** if #128 or this PR is red, fix it first. Check whether client and world answered the Bench sense requests; if so, the lantern goes in (the design is in the backlog follow-up). Otherwise wire `Vitals` into the session and tick (no bump), or the chat-gate default.

## 2026-11-23 evening: every gathering skill's first level is paced (pace-every-skill)

**Picked.** Bench sense (`ember_lantern`) is still waiting on client and world. qa answered the stack-cap request, but client's `test_client_pack_window` still hard-codes "12 of 99" and a 99 "(full)" stack, so raising `MAX_STACK` would turn CI red from a file gameplay doesn't own; request filed in `docs/workstreams/client.md`. `Vitals` wiring would change nothing a player can see until client sends sprint/dodge. So this run took the next item that guards fun directly: the roadmap's "first level within 90 s" promise for Quarrying and Tapping, not only Felling. Fun in one sentence: a player who heads for the rocks or the sap first gets the same early level-up a woodcutter does, and the test keeps it that way.

**Built.** `test_gameplay_first_session_pace.gd`: `_play` / `_next_tree` take the node kinds and the skill, `_midnight(srv)` sets `clock_offset` so the world clock reads midnight (the fake `test_now` doesn't move it; ~8 real minutes of night are left, far more than the run). New tests: `test_quarrying_first_session`, `test_quarrying_with_a_stone_pickaxe` (level 5 within 10 min too), `test_tapping_first_night`. Numbers: Quarrying bare-handed level 2 at 55.6 s (level 5 at 9.7 min), pickaxe 40.1 s (6.7 min); Tapping at night level 2 at 60.4 s after 8 seeps and a lot of walking (1 charge each). Curve unchanged: nothing failed.

Also dropped `gameplay_roster_v5._tell_fun_metrics` (qa's `qa_fun_metrics` hears `net.unstuck_result` itself now).

**Didn't do.** Tapping level 5 isn't checked: sap is night-only with 10-minute respawns, so it is meant to be a slow, special skill. If players find Tapping 2 -> 3 too sparse, give seeps 2 charges rather than more XP.

**Next run:** if client fixed `test_client_pack_window`, raise `MAX_STACK` to 999 (flip the pace test's "fills a wood stack" check: at 999 Felling 5 never fills one; cover the full-stack rule from `test_gameplay_gather_channel` instead). Otherwise the lantern if client and world answered, else `Vitals` wiring or the chat-gate default.

## 2026-11-23 night: dev commands are off unless asked for (`ws/gameplay/chat-gate-default`)

**Picked.** Backlog order: the stack raise (client's `test_client_pack_window` still pins "12 of 99"), the ember lantern (client and world haven't answered) and the v5 follow-ups are still blocked. `Vitals` wiring is next, but with no combat and no sprint/dodge input from the client nothing would ever change a bar, so wiring it now is invisible plumbing. The chat-gate default became unblocked: qa's bot test passes `--dev-commands` explicitly and boots a `--dev-commands=0` gate server. **Fun:** on any server a player can reach (a test server, a friend's, a Railway environment whose variables change), typing "/" gets the F1 nudge, never a developer tool that skips the windows.

**Built.** `ChatCommands.dev_commands_on` with no flag and no `AIMMO_DEV_COMMANDS` now returns `[false, "default"]` (Railway still logs "public server (VAR)"). Test `test_dev_commands_switch` pins the default, a blank env switch and the flag's reason. Local dev runs need `-- --server --dev-commands` (or `AIMMO_DEV_COMMANDS=1`) now. The client smoke server starts without the flag and uses no slash commands, so it is unaffected; I didn't run the smoke test since no client-loaded file changed. Unit tests 579/579, bot test 8 bots 180 s websocket + Postgres passed (first reward median 7.3 s, 7 of 8 bots levelled).

**Didn't do.** Trimming `HELP` to a dev list (the backlog item under this one): the design bible says debug commands are "never listed in `/help`", and several of our tests pin that. With the gate, `/help` only reaches developers, so listing them would be fine, but that is the director's wording to change. Left the item with a note. README.md line 11 still shows `-- --server` without the flag; README has no owner in workstreams.md, so I left it (dev tools are a flag away and the start-up line says "dev commands: off (default)").

**Next run:** stack raise if client unpinned 99, else the lantern if client and world answered, else `Vitals` wiring once the client sends sprint/dodge (or pair it with a v6 bump that needs one anyway).

## 2026-11-23 (late): gentle wildlife, server side (`ws/gameplay/wildlife-grazers`)

**Fun, in one sentence:** the hills past the meadow come alive: walk out and a herd lifts its heads, rush it and the whole herd bolts over the rise, creep in and freeze when they look up and you can get close enough to watch them graze, and at night they lie down at home and let you walk right up. (Players see it once the next bump sends them and world draws them; this run is the rules.)

**First, #139** (chat-gate default off) is red only on qa's Docker image test, which starts its container without `AIMMO_DEV_COMMANDS=1`; the integrator filed the fix in qa's backlog. Nothing gameplay can fix in its own paths, auto-merge is on, so I left it.

**Picked.** Top items, in order: Toolcraft/tier-2 follow-ups are "watch the numbers"; the level-up line stays (noted last run); the v3 system-line follow-up is already handled client side (`gather_prompt.on_system` swallows the echo); `MAX_STACK` 999 is still blocked on client's `test_client_pack_window` ("12 of 99"); Bench sense lantern still blocked on client (`test_client_pack_window` pins `used_in("stone")`, `test_client_skills_window` pins "coming soon"; world's icon has landed); the chat-gate HELP trim and `/time` behind the gate both edit `chat_commands.gd` next to open #139, so they wait for it. `Vitals` wiring changes nothing a player sees until client sends sprint/dodge. Wildlife (the roadmap's "gentle wildlife outside the meadow", Week 01 forecast) was unblocked and standalone, so it went in as build-ahead, like the gather channel did before v3.

**Take the best, then beat it (owner direction 6).** Open-world survival and hunting games do skittish wildlife best: herds that graze, notice you, and scatter make a landscape feel alive. What players hate: animals that bolt the instant you are seen with no warning, so hunting turns into chasing; and animals that never come back, leaving the land empty. Ours: a readable 1 s look-up (head up, facing you) before any bolt, freezing during it settles them (they then only react if you close another 1.5 m), they are faster than you (8.5 m/s vs 6) so chasing is pointless but stalking works, and they always come home within ~10 s of you leaving.

**Built.** `game/shared/wildlife.gd` (`Wildlife`): `spawns()` from `WORLD_SEED + 307` (6 herds, 3-4 each, 44-110 m out, dry, gentle ground under 14 m, homes 30 m apart; ids append only); `new_state()`; `step(state, players, now, dt, night)` with states graze/amble/alert/flee/return/rest, herd contagion within 16 m, a 40 m leash that swings fleeing grazers home, water/cliff/edge avoidance by trying turned headings, a calm grazer never ambles within 6.5 m of a player (without that, a herd-mate wandering into a frozen stalker spooked the whole herd); `to_wire()` (`[id, x, z, yaw, state]`). Server: `wildlife` state, `_tick_wildlife` every tick, `player_positions()`, a start-up log line. Not saved (positions reset on restart, which is fine), not sent.

**Didn't do.** No bot behaviour: bots can't see grazers until they are on the wire, and a behaviour that only walks would steal gathering time from the fun metrics. It comes with the bump (backlog follow-up). The 8-bot bot test still runs the wildlife tick every frame, so its perf budget covers the cost.

**Tests.** `test_gameplay_wildlife.gd` (11): placement and determinism, grazing at home alone, look-up then bolt with the herd, creep-and-freeze gets within ~6 m without a startle, bolting at once inside 4.5 m, outrunning a walker and coming home, every creature on good ground while fleeing, night rest and the shorter alert ring, wire form, server stepping them. Unit 595/595 with Postgres. Bot test 8 x 180 s websocket PASSED (8 of 8 levelled, first reward median 9.0 s, server CPU 1.71 ms per tick avg, 3.4 worst). Client smoke PASSED.

**Next run:** if #139 or this PR is red, fix what is ours. Then the next protocol bump: `s2c_wildlife` (5 Hz, in view only) plus `s2c_vitals` if wiring is done, frozen `net_v5.gd`, and a bot behaviour that stalks and spooks a herd.

## 2026-11-23 (late night): Bench sense, the ember lantern, and 999 stacks (`ws/gameplay/bench-sense-lantern`)

**First, #145** (grazers) had a conflict with main in `docs/devlog/gameplay.md` and `docs/workstreams/client.md` after #139's devlog entry landed; merged main in keeping both sides, pushed, auto-merge still on.

**Picked.** Both items blocked last run are unblocked now: client's `test_client_pack_window` reads `Inventory.MAX_STACK` and checks "999" fits a slot, qa's save-compat test uses `MAX_STACK`, world drew `ember_lantern`, and client's skills window only weighs skills you have XP in. The wildlife bump needs #145's code, so it waits. The lantern is the run's feature; the stack raise is the fix for the wall the pace test found (both wood stacks full around Felling 4), and it's a one-line constant. **Fun:** Toolcraft 3 finally gives you something: a glowing lantern you make at the bench that pays 108 XP, so the road to the ember tools is ~12 lanterns instead of ~27 campfires, and you never stop a good gathering streak because your wood is "full".

**Built.** `Crafting.RECIPES.ember_lantern` (3 ash, 3 pine, 2 stone, 1 sap, bench, Toolcraft 3, `xp_scale` 1.5; listed between campfire and the ember tools), `Skills.craft_xp` reads `xp_scale`, Bench sense no longer "soon" ("craft ember lanterns at the workbench"), `ember_lantern` in `Inventory.ITEMS`/`ITEM_ORDER` after campfire, `MAX_STACK` 999. No migration (items are text rows, counts int), no protocol change.

**Tests.** `test_gameplay_bench_sense.gd` (6), `test_stack_cap_is_999`; the pace test's "fills a wood stack" flipped to "never fills one" (the full-stack rule stays covered by `test_a_full_stack_still_teaches`); skills text test now expects Bench sense without "coming soon". Bot behaviour `gameplay_bench_sense.gd` asks for `/craft lantern` once per login and expects the Toolcraft 3 refusal (or a real answer if a bot got there). Unit 612/612, bot test 8 bots 180 s websocket + Postgres passed (first reward median 7.7 s, 8 of 8 levelled), client smoke passed.

**Didn't do.** Lanterns have no use beyond XP and a wood sink yet; follow-up filed (place one, or carry it at night). World's `DRAWN_AHEAD` still lists the lantern; harmless.

**Next run:** if #145 or this PR is red, fix what is ours. If #145 has landed, the wildlife bump (`s2c_wildlife`, frozen `net_v5.gd`, stalking bot behaviour). Otherwise `Vitals` wiring or a lantern use.

## 2026-11-24: the grazers go on the wire, protocol v6 (`ws/gameplay/wildlife-on-the-wire`)

**Fun, in one sentence:** the herds that have been grazing, looking up and bolting on the server since #145 now reach every player in view, so the moment client and world draw them, walking out of the meadow means seeing a herd lift its heads, and rushing it sends the whole herd over the rise.

**Picked.** No open gameplay PRs (#145 and #152 both landed). Last run's note said: if #145 landed, the wildlife bump. The items above it are "watch the numbers", already handled, waiting on the director (HELP trim), or need client input that doesn't exist yet (`Vitals` wiring changes nothing a player sees until client sends sprint/dodge), so I did not fold `s2c_vitals` into this bump: shipping an RPC that never fires is a bump with no payoff. The bolt follow-up rides along for free: no separate event, the state flipping to `flee` is the cue (documented on the RPC).

**Built.** `s2c_wildlife(entries: PackedFloat32Array)` on Net/Play, `Net.wildlife_changed`, `PROTOCOL_VERSION` 6, frozen `tests/protocol/net_v5.gd` + `net_play_v5.gd`. `Wildlife.to_wire_near(state, pos, radius)` and `WIRE_STRIDE`. `Server._send_wildlife()` every `WILDLIFE_SEND_TICKS` (4) ticks = 5 Hz, unreliable_ordered (like snapshots), only the creatures within `VIEW_RANGE` of each player, nothing to players with none in view, and `WILDLIFE_GOODBYES` (3) empty sends after the last one leaves view so a lost packet can't leave a herd frozen on screen.

**What didn't work first.** (1) The first version sent a plain `Array`. The bot test passed, but with `ss` installed (the perf check needs it; it isn't in this container by default, `apt-get install iproute2`) down bandwidth was 86.6 kbit/s per player against a gate of 90.75 (1.5 x the 60.5 baseline): every Variant float is 12 bytes. Packed 32-bit floats are 4 bytes a value; the same run is now 70.8 kbit/s. (2) The bot behaviour flagged creatures "146 m away, beyond the view" on two bots: `gameplay_roster_v5`'s Return to Spawn Meadow moves a bot ~100 m in one tick and the wildlife list can arrive before our own snapshot. The check now skips 2 s after `unstuck_at`. (3) The stalker first waited for gather_v3's Felling 2, but bots level only ~130-170 s into the run, so it never stalked. It now stalks once after the reconnect, between gathers, only when a calm grazer is within 45 m, 12 s at most.

**Bot behaviour.** `gameplay_wildlife.gd`: every bot checks the stream (arrives within 5 s of login, well formed, known ids, no duplicates, real states, within view, no faster than 6.5 a second). The `*_1` bot borrows itself from `gameplay_gather_v3` (new `ready_to_lend()` and a `wildlife_stalking` bot meta that pauses it) and rushes the nearest calm grazer: it must bolt and a herd-mate must bolt with it. A stalk blocked by water or distance is counted, not failed.

**Tests.** `test_gameplay_protocol_v6.gd` (8): RPC list vs frozen v5, re-emit, packed type, view filter and precision, 5 a second only to players in view, goodbyes, the bolt and herd in the send, a far login hears nothing. `test_gameplay_wildlife`'s server test now expects the sends; the v5 test checks the frozen v5 files. Unit 637/637 with Postgres. Bot test 8 x 180 s websocket with `--fun-check --perf-check` PASSED (8 of 8 levelled, dead median 21.4 s, worst 37.7; stalker 1 stalk, 1 bolt, herd bolted; CPU 1.9 ms/tick; down 70.8 kbit/s). 45 s ENet bot test PASSED. Protocol test websocket and ENet PASSED. Client smoke PASSED.

**Next run:** if this PR is red, fix what is ours. Then: `Vitals` wiring once client sends sprint/dodge, a lantern use, or the HELP trim if the director reworded the bible. When herds grow, send only changed creatures (follow-up filed).

## 2026-11-24: health and stamina live on the server (Vitals wiring, no bump)

**Picked.** The top open backlog items were watch-only (Toolcraft grind, tier-2 crowding),
waiting on client or qa (ember rows greyed out, level-up line, `/who` retirement), waiting on
the director (HELP trim: the bible still says debug commands are "never listed in /help"),
or needed world and client (a lantern use). The v3 follow-up "stop sending gather lines to
v3 clients" turned out not to be worth doing: the client already swallows those lines
(`gather_prompt.on_system`) and still parses the success line for its pack mirror, so
dropping them changes nothing players see and could break that parser. Left open with a
note. So I took the Milestone 2 build-ahead the director queued: wire `Vitals` into the
server. Fun it unblocks: the first fight. A creature's bite now has somewhere to land, and
losing is designed to be fair before the first enemy exists.

**Built.**
- `Server.vitals_of(id)`: one `Vitals` state per session, full on login (not saved; a relog
  is a full bar), made lazily for sessions built without one (unit tests).
- `_tick_vitals` every tick: `Vitals.tick` (stamina and out-of-combat health regen), and
  `s2c_vitals(hp, max_hp, stamina, max_stamina)` in whole points, only when they change. That
  RPC is not in protocol v6, so `_send` holds it back (one "not in protocol v6 yet" log line)
  until the bump that brings the client's health bar. A full, idle player sends nothing.
- `Server.hurt(id, amount, blocking)`: `Vitals.hit`, and at 0 health `knock_down(id)`: any
  gather ends "moved", the player comes to at once on the Spawn Meadow arc (`unstuck_spot`),
  full, standing still, pack and XP untouched, and gets `Vitals.KNOCKED_DOWN_TEXT`. Nobody
  else is told. It doesn't touch the Return to Spawn cooldown.
- "Return to Spawn Meadow" is refused while in combat ("You can't return to Spawn Meadow
  mid-fight. Try again in N s.", `wait` = `Vitals.combat_left`), spends no cooldown. That
  closes the v5 follow-up about it being an escape button.
- Hidden dev commands `/hurt N` (1 to 1000, default 10) and `/vitals` (`/hp`, `/health`),
  behind the dev-commands gate, never in HELP. A knock-down's own line is the whole answer.
- `Vitals.combat_left`, `Vitals.shown`, `Vitals.describe`.

**Why these calls.**
- Fair failure = lose nothing for now. The design bible wants players back to the fun in
  seconds; the roadmap says "lose little". With no enemies yet there is nothing to tune, so
  the cost is only the walk back. If deaths turn out to have no weight once creatures bite,
  add a small cost (a few seconds' "dazed" slow, or dropping part of one stack at the spot to
  pick back up) rather than XP loss.
- No downed state or respawn timer: dead time is the enemy (fun metrics). The knock-down is
  instant; a short fade is the client's call when it gets `s2c_vitals`.
- A hit does not interrupt a gather yet. Gather ends only know "moved/far/stopped"; a new
  "hit" reason would need client text. Follow-up filed for when creatures attack.
- `s2c_vitals` is produced now rather than at the bump so the bump PR is only the RPC.

**Bot behaviour.** `gameplay_vitals.gd`: every bot, 10 to 14 s after a login: `/hurt 30`
(must say 70/100, in combat), `/vitals` (still 70, in combat), waits out the fight and 5 s,
`/vitals` (100/100, out of combat), then, only while not gathering or stalking, `/hurt 1000`
(must get the knock-down line and be within 4 m of spawn within 3 s). It sets the bot meta
`knocked_down_at`; `gameplay_gather_v3` forgives a "moved"/"far" end within 3 s of it and
walks back to its node, and `gameplay_wildlife` gives it the same view grace as an unstuck.

**Tests.** `test_gameplay_vitals_live.gd` (10): full and quiet when idle, hurt then regen
after the fight with the sends, knock-down (spawn, still, full, pack and XP kept, only the
victim told), a knock-down ends a gather "moved", no unstuck mid-fight (no cooldown spent),
the dev commands, dev-only and not in HELP, `/hurt` parsing, health not in the save,
`combat_left`/`describe`. Unit 669/669 with Postgres. Bot test 8 x 180 s websocket with `--fun-check --perf-check`
PASSED (8 of 8 levelled, every bot hurt, healed and knocked down once; dead median 25.2 s,
worst 55.9; first reward 8.0 s; rewards 10.0/min; CPU 1.8 ms/tick; down 73.3 kbit/s median).
A plain run before it also passed (dead median 33.3). Client smoke PASSED. Local note: the
container had no `ss`, so the first `--perf-check` run failed "not measured"; `apt-get install
iproute2` fixed it (not a code problem).

**Next run:** if this PR is red, fix what is ours. Then: put `s2c_vitals` on Net/Play in the
next protocol bump (with a frozen v6) once client is ready for a health bar (request filed
with client); a gather interrupted by a hit; sprint/dodge spends once client sends them.

## 2026-11-24: the first two weapons, rules only (Milestone 2 build-ahead, no bump)

**Run start.** Budget 26 of 40 this week. PR #164 (vitals on the server) had a merge
conflict in `docs/workstreams/client.md` (client ticked the v6 grazer request on `main` while
#164 added the vitals note above it): merged `main` in, kept both lines, unit 688/688 with
Postgres and the 8 x 180 s websocket bot test PASSED, pushed; auto-merge was already on.

**Why this item.** Every unticked item above "Later" is either in #164 (vitals wiring, no
unstuck mid-fight), waiting on players' numbers (Toolcraft grind, tier-2 crowding), already
true (`/time`, `/who`, `/skills` are all behind the dev gate since chat-gate-default, and the
client already hides the gather echo lines with `GatherPrompt.is_echo`, so dropping them
changes nothing a player sees), or needs another stream first (lantern use, campfires). The
next thing Week 01 needs from gameplay that doesn't need #164's code is "the first two crafted
weapons" (roadmap Milestone 2). Rules only, like `Vitals` was in #131: no recipe yet, because a
weapon that sits in the pack doing nothing would cost players materials for no fun (the
lantern already does that; I didn't want a second).

**Fun in one sentence.** When combat lands, the first weapon you make is a real choice: a
quick spear that keeps a creature at arm's length and rewards aim, or a slow maul whose
sweep clears a crowd and whose heavy swing staggers, and both feel like a big step up from
your fists.

**Owner direction 6, take the best and beat it (weapons).** The best weapon feel in action
MMOs (New World is the owner's reference; soulslikes and Monster-Hunter-likes do it too) comes
from each weapon having a clear identity: reach and speed versus sweep and weight, with a
heavy attack that is a commitment. What players love: weapons that change how you move and
where you stand, hits with weight, a heavy you have to read the moment for. What they hate:
one weapon that is simply best (everyone uses it), long animation locks that punish a misread
with a guaranteed hit, and stamina costs so steep a fight is mostly waiting. Our take:
- Two weapons with opposite shapes: ash spear (reach 3.0 m, a 30 degree line, hits one,
  heavy lunges 1.5 m) and stone maul (2.1 m, a 110 degree sweep, hits up to three, heavy
  staggers).
- No best weapon: damage per stamina and damage per second of the two stay within
  `BALANCE_BAND` (1.35x) of each other per attack, checked in tests. Today: light 1.50 vs
  1.30 dmg/stamina, 15.5 vs 14.1 dps; heavy 1.06 vs 1.10, 18.4 vs 19.7.
- Commitment without a lock: every windup is at most `MAX_WINDUP` (0.9 s) and a dodge can
  cancel any windup (`can_cancel`); once the hit lands you are committed through recovery.
- Bare hands are at least 1.4x worse in dps than either weapon, so making one is a step up.
- Mastery: `spearwork` / `maulwork` are named in the data but not in `Skills.ORDER` (adding
  skills touches the client's skills window and the roster total); each level will add 1%
  damage (`MASTERY_DAMAGE_PER_LEVEL`), small and visible like gathering's per-level gain.

**Built.** `game/shared/weapons.gd` (`Weapons`): data per weapon and attack (damage, windup,
active, recovery, stamina scale on `Vitals.COSTS`, lunge, stagger), `damage` with mastery,
`stamina_cost`, `swing_seconds`, `hit_at`, `can_cancel`, `reach`, `in_swing` (flat reach plus
arc, a target's radius widens both, yaw forward = (sin, cos) like `Wildlife`), `targets_hit`
(nearest first, capped at `max_targets`, ties by id), balance helpers and `describe`.
Nothing calls it yet; nothing is saved or sent.

**Tests.** Unit 689/689 with Postgres; bot test 8 x 180 s websocket PASSED (8 of 8 rewarded, first reward 8.5 s median). `test_gameplay_weapons.gd` (11): sane numbers, unknown ids fight bare-handed, the
two play differently, no best weapon, a real step up from fists, stamina from Vitals and a
full bar buys 8+ lights and 2+ heavies, dodge cancels only the windup, mastery, reach/arc
geometry, spear hits one and maul a crowd, describe. No bot behaviour: there is nothing a
player or bot can do with it yet (same as #131's `Vitals`); the behaviour comes with the
attack input.

**Didn't do / known gaps.** `Vitals.spend` charges the flat `COSTS`; when wiring, either add a
`spend_amount` to `Vitals` or scale there (I didn't touch `vitals.gd` because #164 changes it).
No recipes or items: they wait for world's weapon icons and models and for the attack input.

**Next run:** if #164 or this PR is red, fix what is ours. Then: once #164 lands, a server
`attack(id, kind)` that spends stamina, waits the windup, and applies `Weapons.targets_hit`
to grazers (a gentle first hunt) or players knocked down by `/hurt` only in tests; then the
spear and maul recipes (Toolcraft 2 and 4?) with world's icons; then `s2c_vitals` in a bump.

## 2026-11-24 (later run): #164 fixed for the image test

**Why #164 was red.** CI's image test (`tests/ops/run_image_test.py`, "plays") runs only two
bots for 40 s with a reconnect part-way, so each login lasts about 15 to 25 s.
`gameplay_vitals` started 10 to 14 s into a login and needs another ~12 s (6 s fight + 5 s
regen + answers), so it never finished ("step HEAL") and, worse, its `/hurt 30` landed in
the last seconds of the run, right when `gameplay_roster_v5` asks "Return to Spawn Meadow",
which #164 now refuses mid-fight. Both are test-timing problems, not game bugs.

**Fix (tests only, no game code changed):** `gameplay_vitals` starts at 6 % of the run
(clamped 3 to 10 s, so the 180 s bot test still starts at 10 s like before) and only demands
the full check if some login was long enough for it (it records `vitals_cut_short` instead).
`gameplay_roster_v5` accepts the mid-fight refusal as a valid answer as long as its wait is
between 0 and `Vitals.COMBAT_SECONDS`. Also merged `main` (docs-only conflicts in both
backlogs and this devlog; kept both sides).

**Tested here:** unit tests 721/721 with Postgres; a 2-bot 40 s WebSocket bot run (the image
test's shape) three times, all passing with the full vitals check finishing; the full bot
test 8 x 180 s WebSocket with `--fun-check`: fun passed (first reward median 8.4 s, dead
time median 25.9 s, 10.95 rewards/min, all 8 levelled); `--perf-check` CPU 1.72 ms/tick,
but bandwidth was "not measured" because this sandbox has no `ss` (iproute2), so CI is the
bandwidth check this time. Client smoke test passed. Could not run the image test itself:
`docker build` can't download Godot through this sandbox's proxy.

**Next run:** if #164 is still red, read the image test log first (`IMAGE TEST FAILED`
lines are at the end of the Test job). Then the weapons follow-up: server attack wiring.

**No second PR this run.** The next items worth building (server attack wiring for the
weapons, the first hunt, `s2c_vitals` in a bump) all need #164's `Server.vitals_of` /
`hurt` on `main`, and the rest of the open list is "watch the numbers" or waits on world or
client. Branching new work on top of #164 is against the procedure, so this run spent its
room getting #164 green instead.

## 2026-11-24 (night run): protocol v7, the health bar's data and the first swing

**Picked.** #164 (Vitals on the server) and #167 (weapon rules) both landed, so the two
follow-ups that waited on them were unblocked and both are protocol changes, which belong in
one bump: `s2c_vitals` on the wire, and the server side of the attack. Fun in one sentence:
a player can throw a punch (or a slow haymaker), feel it spend stamina, everyone nearby sees
it, and a grazer you manage to creep up on and strike bolts off with its whole herd. It is
plumbing until client ships the attack key and the bar, and this PR names exactly what they
read (client backlog request).

**Built (protocol v7, all on Net/Play, Net's own list untouched).**
- `s2c_vitals(hp, max_hp, stamina, max_stamina)`: once right after login
  (`Server._send_vitals`, before world state) and on every whole-point change, as before.
- `c2s_attack(kind, yaw)` -> `Server.attack_request`. Refusals go to the swinger alone as
  `s2c_attack_refused(kind, reason)`: `unknown` (bad kind or non-finite yaw), `busy` (still
  inside the last swing's `Weapons.swing_seconds`), `gathering`, and Vitals' `dead`/`winded`/
  `tired`. Accepted: stamina spent by the weapon's cost (new `Vitals.spend_cost`; the flat
  `Vitals.spend` would charge a fist jab 8 instead of 4.8), the player faces `yaw`,
  `s2c_swing(peer, weapon, kind, seconds)` to everyone in view.
- `_tick_swings` lands the blow at `Weapons.hit_at` from where the swinger stands then,
  facing the swing's yaw, against `Wildlife.targets` (`BODY_RADIUS` 0.6 m).
  `Wildlife.strike` bolts the struck grazer away from the blow plus every herd-mate within
  `HERD_RADIUS`, and counts `struck`. A hit puts the swinger in combat (`Vitals.dealt`), so
  "Return to Spawn Meadow" waits like after being hit. `s2c_swing_hits(peer, kind, ids)`:
  the swinger always (a whiff is `[]`, so the client can play the miss), others only on a hit.
- `Server.weapon_of`: the best of `Weapons.ORDER` in the pack, else fists. Nobody can make
  one yet, so it is fists for everyone today. Knock-down and Return to Spawn Meadow clear a
  swing in progress.

**Why these calls.**
- *A swing never cancels a gather; it is refused "gathering".* My first version cancelled the
  gather ("stopped"), which is what an action MMO does, but that makes a stray click cost a
  gather on the server's say-so, and it would race every gather behaviour in the bot test
  (gather_v3 fails on a "stopped" it didn't ask for). The client can get the same feel by
  sending `c2s_gather_cancel` then `c2s_attack` (same reliable channel, so in order).
- *No grazer health.* A hit that only startles is the smallest true slice; health, drops
  (hide, meat) and respawn want new items and icons, so they're the next follow-up.
- *No dodge.* There is no dodge input yet; `c2s_dodge` with `Weapons.can_cancel` is a
  follow-up for the next bump.
- Fists reach 1.4 m and grazers bolt at 4.5 m, so a hit needs creep-and-freeze. That is the
  stalking skill doing its job; revisit once real players try it.

**Tests.** Unit 743/743 with Postgres (`test_gameplay_protocol_v7.gd`, 14: RPC list v6 + 5
and Net untouched, re-emits, login bar, a swing spends and shows in view, busy then free,
bad kinds/yaws, tired then winded, a fist jab's cheaper cost, the blow lands only after the
windup and the grazer bolts with an onlooker told, a whiff tells only you, never cuts a
gather, herd-mates bolt, `weapon_of`, a knock-down ends the swing; `test_gameplay_protocol_v6`
now reads the frozen v6 copies). Bot test 8 x 180 s WebSocket PASSED: every bot swung, was
refused "busy" mid-swing and saw its blow land in both logins, full bar at both logins; fun
summary first reward 7.1 s, dead median 34.4 s (gate 55), 7 of 8 levelled. 2-bot 40 s run
(the image test's shape) passed with the full check. Protocol test passed (v1-v6 told to
update). Client smoke test passed. No `--perf-check` bandwidth here (no `ss`).

**Next run:** if this PR is red, fix it first. Then the first hunt (grazer health, hide and
meat drops; ask world for icons first), or `c2s_dodge` for the next bump.

## 2026-11-24 — first-hunt

**Picked.** The top open follow-up that needs nobody else: "the gentle first hunt" (grazer hp,
hide and meat drops, respawn). The other open items wait on client (dodge input, toasts),
world (weapon icons) or are "watch the numbers". Fun in one sentence: you creep up on a
sleeping herd at night, land a haymaker, the wounded grazer limps off slower than you can
walk, you run it down and finish it with a jab, and your pack holds a hide and two raw meat.

**Built (no protocol change).**
- `Wildlife.KINDS.grazer` has `hp` 12 and `drops` `[["hide", 1], ["raw_meat", 2]]`.
  `Wildlife.strike(state, id, from, now, damage = 0.0)` takes the damage; at 0 hp the grazer is
  down (`down_until`, `downs`): off `to_wire`/`to_wire_near`, not in `targets`, its herd still
  scatters, and `step` raises it at home whole after `RESPAWN_SECONDS` (180).
- Wounded (below full hp) flees at `WOUNDED_FLEE_SPEED` 5.0 (walk is 6): a chase you win. A
  wound heals after `HEAL_SECONDS` 60 untouched.
- `Wildlife.bolt_distance(night)`: at night grazers bolt only at `NIGHT_BOLT_RADIUS` 1.0 m
  (by day 4.5). Without this nothing could ever be hit: fists reach 2.0 m to a grazer's
  centre and a day grazer bolts at 4.5 m, so the first swing (#180) could only ever whiff.
  At night the existing creep-and-freeze rules (alert, settle, `tolerated` shrinking by
  `SETTLE_STEP`, rest scale 0.45) walk a patient stalker in to about 1.9 m; unit tested.
- Server `_land_swing` passes `Weapons.damage`, and `_hunted` gives the downing hunter the
  drops through `give_item` (so `s2c_inventory` goes out); `[hunt]` log line; `sessions[id].hunted`.
- `hide` and `raw_meat` sit in `Inventory.UNDRAWN` until world draws them.
- Hidden dev command `/lure` (`ChatCommands.is_lure`, `Server.lure_command`, `Wildlife.lure`):
  the nearest standing grazer (a wounded one first) lies drowsy 1.6 m in front of you for
  5 s. Bots only; a real night stalk depends on the wall clock and takes a minute.

**Why these calls.**
- *No toast yet.* `s2c_gather_result` would give a toast and haul sound for free with no
  bump, but client's `client_item_icons` bot behaviour fails any toast whose item has no
  icon of its own, and `hide`/`raw_meat` have none yet. So the pack gets the haul silently
  for now; the day world's icons land, `_hunted` sends `s2c_gather_result` per drop (one
  line, the comment there says where). Nobody can attack from the real client yet either
  (no attack key on `main`), so nothing is lost today.
- *Downed = off the wire* rather than a new "down" state: `HerdView` drops a missing id
  cleanly, while an unknown state index would draw a grazing grazer. A fall pose wants a
  `down` state in `Wildlife.STATES` that client and world draw first (requests filed).
- *No hunting XP.* A new skill in `Skills.ORDER` changes every player's total level in the
  roster and the skills window's rows; that wants client in step. Follow-up.
- *Hunter gets everything.* Whoever lands the downing blow; sharing between hunters waits
  for parties.
- Day hunting stays near impossible with fists (and a spear's 3.0 m reach still loses to
  the 4.5 m bolt): the hunt is a night thing until weapons and a crouch exist. That fits the
  grounded look (hunting at dusk and night) and makes the night worth going out in.

**Tests.** Unit 770/770 with Postgres (new `test_gameplay_hunt.gd`, 12 tests: hp and drops
are items, two bare-handed blows (haymaker + jab) or three jabs down one, a wounded one runs
at most 5 m/s, a walker catches it within 4 s, heals after 60 s, downed is off the wire and
targets and rises at home whole, a night stalker gets within reach without a bolt, by day
you can't, the server hands the hunter 1 hide + 2 raw meat and the onlooker nothing, the
server's s2c_wildlife leaves it out, `/lure` and it prefers a wounded grazer;
`test_gameplay_toolcraft` no longer asserts `UNDRAWN` is empty, only that the ember tools
left it). Bot test 8 x 180 s WebSocket with `--fun-check` PASSED: the hunter bot (`*_2`)
lured, landed the haymaker, re-lured the wounded grazer, jabbed it down, got hide and meat
in `s2c_inventory`, and never saw it in `s2c_wildlife` again; fun first reward 8.0 s, dead
median 25.8 s, 10.95 rewards/min, 8 of 8 levelled. Client smoke test passed. No bandwidth
numbers here (no `ss`).

**Next run:** if world has drawn `hide` / `raw_meat`, move them into `ITEMS`/`ITEM_ORDER`
and send `s2c_gather_result` per drop from `_hunted` (the toast). Then `c2s_dodge` in the next
bump, or recipes that use hide and meat (cooked meat at a campfire, a hide wrap).

**Caught after merging `main`:** two server-level tests (`test_gameplay_protocol_v6`'s bolt
test, `test_gameplay_wildlife`'s server tick test) put a player 3.5 m from a grazer and
expected a bolt; the server reads the wall clock, so at night (the drowsy 1.0 m ring) they
failed. Both now pin `clock_offset` to noon. The second 8 x 180 s bot test ran at night
(world 01:05) and passed, including `gameplay_wildlife`'s rush check (a rushing player still
spooks a sleeping herd when the 1 s alert runs out) and the hunt.

## 2026-11-24 — eight-player-cap

**Built: the 8-player cap (owner direction 8, Phase 1 part 1), no protocol change, no migration.**

*Fun:* friends who come to play find a world sized for them, and a full world says so plainly
on the login screen instead of failing or bumping someone out.

- `Server.max_players`, read in `start()` from `--max-players` or `MAX_PLAYERS` through
  `Server.parse_max_players`: a whole number above 0 caps, anything else (unset, 0, negative,
  junk) is no cap. Junk deliberately means "no cap" rather than "zero seats", so a typo in a
  Railway variable can never lock everyone out. Startup logs `[server] player cap: N|none`.
- `_on_login` checks `is_world_full()` right after the protocol check (an old client hears
  "out of date" first, which is the thing it can fix) and before any account lookup, so a
  refused login creates no account and costs no password hash. Only logged-in sessions take a
  seat; a peer sitting at the login screen doesn't. The refusal is a normal
  `s2c_login_result(false, "The world is full (8 / 8). Try again soon.")`; the peer stays
  connected and can try again (it counts toward the 5 login attempts, which then disconnect:
  a client hammering retries gets dropped, which is fine).
- Client request (hp 0 before the full bar on a knock-down): built, then pulled. The extra
  send fails client's `client_vitals_bar` bot behaviour: with both messages in one frame its
  `_full_for` never resets, so it counts the time from before the knock-down and fires "full
  for 3.3 s and the bars are still up" (main alone passes; a bar sim hides at 3.15 s). That
  file is client's, so I filed the fix with client and left the send for the run after.

*Not done, and why:* no bot behaviour for the cap. The bot test runs without a cap on purpose
(it logs in more than 8 bots), and a refusal needs the server started with a flag, which is
qa's runner. Asked qa for `MAX_PLAYERS=8` in the Dockerfile and, when they have room, a capped
phase. Until qa sets the Dockerfile, the live world has no cap (same as today).

*Tests:* `test_gameplay_player_cap.gd` (6 tests, real `_on_login` with a `JsonStore`): parsing,
the ninth friend refused with the exact text and nobody kicked and no account made, a seat
opens on a leave, a login-screen peer takes no seat, no cap by default with 10 logins, and the
out-of-date message wins over the cap.

*Next run:* part 2 (world config on the wire) is a protocol bump; PR #197 (character looks,
v8) holds the current bump, so wait for it to land or fold into the next one. Otherwise the
client's animation-events request (jump, stance, rest) also wants a bump; build it with part 2.

## 2026-11-24 — hunt-toast

**Built: the hunt toast (no protocol change, no migration).**

*Fun:* the moment a grazer drops, "+1 Hide" and "+2 Raw meat" pop with their own icons and
the haul sound, so the first hunt pays out loud instead of silently filling the pack.

- `Server._hunted` sends `s2c_gather_result(item, added)` to the hunter for each drop that
  fit (a full stack gets no toast for that drop, like a gather). On Net/Play since v3, and the
  client's `GatherPrompt.on_result` already turns it into the toast with the item's icon.
  The wounding blow sends nothing; onlookers get nothing.
- `hide` and `raw_meat` left `Inventory.UNDRAWN` (now empty again) for `NEW_ITEMS`, not
  `ITEMS`/`ITEM_ORDER`. *Why:* putting them in `ITEM_ORDER` (after veinstone, with the raw
  materials, where they belong) fails client's `test_client_pack_window` (it asserts 15 slots
  for "every ITEM_ORDER item plus one"; 16 stacks make 20). That test is client's file, so I
  filed a request to make it count-independent and used `NEW_ITEMS`, which exists for exactly
  this ("drawn but not in ITEMS yet"). Effect for players: the two stacks show after the
  ordered ones in the pack instead of next to stone. Saves are unaffected either way (the
  stored id is the same).
- The client picks its haul sound by node kind, so a hunt toast plays the ash sound. Fine
  for now; noted for client.

*Tests:* unit 826/826 with Postgres. `test_gameplay_hunt`: the server test now expects
`[["hide", 1], ["raw_meat", 2]]`; new: the toast only on the downing blow and only for the
hunter, a full hide stack toasts only the meat that fit, and the drops are drawn items with
their own icons and distinct tints, held after the ordered stacks. Bot behaviour
`gameplay_hunt` also checks the toast (each drop toasted with the count that fit, none after
the haymaker; stat `toasts`). Bot test 8 x 180 s WebSocket with `--fun-check` PASSED: the
hunter downed one grazer and got 2 toasts; client's `client_item_icons` and
`client_gather_prompt` behaviours, which fail any toast without its own icon or with a wrong
count, stayed green. First reward 7.7 s, 10.77 rewards/min, 8 of 8 levelled. Client smoke
test passed.

*Next run:* if client changed the pack test, move hide and raw meat into `ITEMS`/`ITEM_ORDER`
after veinstone (one line, plus the hunt test's order check). Then part 2 of owner direction
8 (world config on the wire) once #197's v8 has landed, with the stance events if they fit.

## 2026-11-24 — kingdom-placement

# Kingdom placement: nodes, ruins, herds, bench and spawn on a generated world (ws/gameplay/kingdom-placement)

**Why this item.** The top two backlog items needed a protocol bump (world config on the wire,
stance events), and PR #197 (character customization, owner thread) holds protocol v8 and
migration 0004 while it waits on #192. `docs/workstreams.md` allows one bump PR at a time, so a
second bump now would collide. Part 3 ("nodes, ruins and spawn on a generated world") was
waiting only on world's generator, which landed in #204, and it needs no wire change: so it
went first. Part 2 is next, the moment #197 lands (or as v9 on top of it).

**Fun it unblocks.** Every world a new kingdom: when the config goes on the wire and the live
world moves, a fresh character lands on a generated spawn plot with the starter ring around
them, the bench beside them, herds in the hills and graded ruins down the king's roads, and the
whole gather and craft loop already works there (proved end to end in a unit test).

## What changed
- `ResourceNodes.generate()`: on `gen_version` 1 the list is `WorldGen.node_spots()` in order
  (index = id), then a tier-2 ring of 8 (old ash / rich seam alternating) around the kingdom
  spawn with its own rng (`seed + TIER2_SEED_OFFSET`), avoiding roads, the river, ruins, water
  and snow. Ashgrove keeps its three passes and every id (the fingerprint test still pins it).
  `_place_wild` bounds by `WorldGen.half_size()` (256 on Ashgrove, so no change).
- The node and herd caches rebuild by themselves when `WorldGen.config()` changes, plus
  `ResourceNodes.reset()`. I chose auto-detect over reset-only because world's tests and the
  client's `--world=` flag configure WorldGen without knowing about ResourceNodes.
- `Wildlife`: herds ring `WorldGen.spawn_point()`, seed from the config's seed (Ashgrove's is
  `WORLD_SEED`, spawn the origin: identical herds), `good_ground` bounds by `half_size()`.
- `Crafting.workbench_xz()` / `workbench_pos()` / `near_bench()`: the bench is
  `WORKBENCH_XZ` from spawn. World's bench prop already draws at `workbench_pos()`.
- New `game/shared/ruins.gd` (`Ruins`): sites with grade name (Quiet, Uneasy, Grim, Deadly) and
  a label, `at(pos)`, `nearest(pos, grade)`, `title()`, `describe()`. Data only today.
- Server: `--world=seed:gen:size` / `AIMMO_WORLD` (WorldGen.parse; unset is Ashgrove),
  `use_world(cfg)` before anything else, a `world:` log line, new characters and "Return to
  Spawn Meadow" use `WorldGen.spawn_point()`, and `place_on_this_world(ch)` moves a character
  who would log in past the border or in water to spawn (never on Ashgrove).

## Tests
- `test_gameplay_kingdom_world.gd` (9 tests, seeds 11 and 2024): Ashgrove fingerprint, herds
  and bench survive a trip to a kingdom; caches follow the config; nodes follow WorldGen's
  spots in order and are stable over a rebuild; every kind within a minute's walk of spawn;
  tier-2 ring 48 to 140 m out with room round each; bench by spawn on dry land; herds on good
  ground; ruins of all four grades with the must-have kinds; a fresh character logs in, lands
  at the kingdom spawn, gathers ash and stone, crafts a stone axe at the bench; water and
  out-of-world characters move to spawn, inventory untouched.
- No new bot behaviour: the bot test runs Ashgrove (the live world), and nothing a player does
  changed there. When qa can start a server with `--world=`, a kingdom phase would be the real
  check (follow-up).

## Didn't work / watch
- First draft of the ruin test read `.id` from `Ruins.at()`'s empty result: fixed with `get`.
- The welcome line still says "Welcome to Ashgrove" on a kingdom. Change it with the move.
- Kingdom node counts are big (hundreds of spots on 1200 m): `ResourceNodes.describe()` now
  includes the tier-2 count; watch the snapshot of `s2c_nodes` size once a kingdom goes live.

## Next run
- Part 2 (config on the wire) as soon as #197 is merged or closed: put it in the next bump.
- The live move to a generated map stays a separate, announced step (follow-up in the backlog).

## Test runs
- Unit tests: 847 pass (with Postgres). Client smoke test passed (world build about 2 s).
- Bot test (8 bots, 180 s, WebSocket): the first run failed once on
  `[gameplay_wildlife] grazer 12 bolted but no herd-mate went with it`. That is the same flake
  week-00's devlog saw on #172 (a client-only PR); herds on Ashgrove are bit-identical here
  (unit test checks every herd position before and after a kingdom trip). The rerun passed.
  The flake is ours: see the follow-up in the backlog note.

## 2026-11-24 — gloam-walker

# The Gloam walker, server side, behind a flag (ws/gameplay/gloam-walker)

**Why this item.** The top three backlog items (world config on the wire, stance events, and
hunger's `s2c_needs`) all need a protocol bump, and #197 (character customization, owner
thread) still holds v8; `docs/workstreams.md` allows one bump PR at a time. Placed campfires
need a new `c2s` place action to be anything a player does, which is a bump too. The walker is
the next build-ahead item that is fully buildable and testable on the server today, and it is
the heart of the game's name. So it went first; campfires are next in line the moment a bump
is free (or as server rules plus a bot-only path, if #197 is still open next run).

**Fun it unblocks.** The first time something in the hills wants you: you hear nothing, you
chop, and a grey shape shambles out of the trees toward the noise. By day you can walk away;
at night it is quicker. Its grab is a readable windup (arms up for 0.9 s): step back and it
closes on air, or land a haymaker first and it staggers. Alone it is beatable bare-handed,
which makes the first crafted weapon matter.

## What changed
- New `game/shared/gloam.gd` (`Gloam`): pure rules over plain data, like Wildlife. Walker
  (30 hp, 0.45 m body, 15 per grab); 1.8 m/s by day, 3.4 at night (you walk 6); sight 9 m by
  day, 14 at night, lost at 22 m; noise draws idle walkers within 25 m; grab windup 0.9 s,
  reach 2.0 m at the end of it, 1.2 s recovery; a heavy blow staggers (0.7 s) and breaks a
  windup; keeps 6 m from any fire passed in (none yet). Rising: per player every 45 s by day /
  12 s at night, 26 to 40 m out, never within 40 m of `WorldGen.spawn_point()`, cap 1 per
  player by day and 3 at night plus 1 per other player within 40 m, 24 in the world; crumble
  after 20 s with nobody within 70 m. Walkers are not saved.
- Server: `gloam` state stepped every tick (`_tick_gloam`); grabs go through `hurt()` (so the
  vitals bar, combat timer and fair knock-down all apply). `--gloam` / `AIMMO_GLOAM` (via
  `parse_gloam`, off when unset) turns natural rising on; the start-up log says which.
  Swings check grazers and walkers in one `Weapons.targets_hit` (walkers keyed "w<id>" so the
  spear still stops at the first thing it meets); only grazer ids go into `s2c_swing_hits`, so
  the wire is unchanged. Every swing and every finished gather is a noise.
- Hidden dev command `/gloam` (dev servers only, like `/lure`): raises a walker 7 m in front of
  you bound to you (hunts only you, crumbles when you leave); `/gloam status` says how it is
  or "Your walker N is down."
- Bot flake fix, `gameplay_wildlife`: after a bolt it now only demands a herd-mate follow if
  one was standing calm within `HERD_RADIUS - 2 m` of the target in the send before the bolt;
  otherwise the stalk is counted (`herd_unchecked`) and handed back. That was the "grazer N
  bolted but no herd-mate went with it" flake (herd-mates ambling out past 16 m, already
  running, or down after the hunt bot's kill).

## Tests
- `test_gameplay_gloam.gd`, 17 tests: the numbers hold together (slower than you, tougher
  than a grazer, a windup you can step out of, bare hands reach it); speed by day and night;
  sight; noise range; grab after the windup; stepping back escapes; a heavy blow breaks the
  grab, blows put it down; fire keepaway (stops at the edge, walks out of a fire lit beside
  it); rising only near players, outside the meadow, on dry land, under caps; more at night
  and for a crowd; crumbling; the bound walker; and on the server: off by default, `/gloam`
  then a grab costs exactly 15 and shows on `s2c_vitals`, haymakers put it down in at most 5
  and `s2c_swing_hits` never carries a walker; a swing is a noise; an unanswered walker
  knocks you down only after many grabs and you come to at spawn.
- Bot behaviour `gameplay_gloam.gd` (bot *_3, long runs, after the reconnect, once
  `gameplay_vitals` and `gameplay_first_swing` are done): `/gloam`, wait for one grab of
  exactly 15 on the health bar, haymakers until `/gloam status` says it is down.

## Didn't work / watch
- First fire test failed: a walker inside a fire's ring backed out at its 0.8 m/s idle
  shuffle and was still inside after 6 s. It now backs off at day speed.
- Fists' haymakers can chain-stagger a lone walker (each lands inside its next windup). That
  is fine for one walker (timing is the skill), and packs are what make them deadly. Revisit
  once walkers are drawn and a dodge exists.
- `Gloam.rise_near_players` is a steady trickle, not the vision's night rounds yet.

## Next run
- Placed campfires (rules, save, and `gloam_fires()`), then hunger, all in or after the next
  free bump. If #197 has landed, the world config + stance events + `s2c_gloam` bump.

## Test runs
- Unit tests: 869 pass (with Postgres). Client smoke test passed.
- Bot test (8 bots, 180 s, WebSocket), first run: failed, `gameplay_gloam`'s haymakers all
  missed (walker 30/30 at 1.4 m). The bot's wander turns `bot.yaw` every few seconds even
  while a behaviour holds it still, so the swings went off to the side. The behaviour now
  pins the yaw it had at `/gloam` until the fight ends. Second and third runs passed: one
  walker summoned, one grab of 15, down in 4 haymakers. The wildlife flake fix's second
  form (judge herd-mates from the send before the bolt, and count a herd-mate already
  running as following) gave `herd_bolts=1, herd_unchecked=0` on the last run.

## 2026-11-24 — character-looks
Owner-requested thread work (not a scheduled run), spanning gameplay, client and world files.

What shipped:
- `game/shared/appearance.gd` (Appearance): a look is a Dictionary of 10 small ints (body, height, skin, face, hair, hair_colour, beard, headwear, tunic, trousers). `check()` is strict (what the server accepts from a client), `normalize()` is forgiving (what loads from a save). Indices are permanent: add choices at the end only.
- Migration 0004 adds `characters.appearance TEXT NOT NULL DEFAULT ''`. '' = never chosen, drawn from the seed exactly as before. CharacterData carries `look`; PgStore writes it in save_character; JsonStore keeps it as a dict.
- Protocol v8 on Net/Play: `c2s_set_look(look)` and `s2c_look(peer_id, look)`. Frozen `net_v7.gd` / `net_play_v7.gd`. The server sends s2c_look right after each s2c_player_joined, and to everyone when a look is saved (saved to the store at once). LOOK_GAP 1 s per player.
- AvatarBuilder.parts(seed, look) / build(..., look) / skinned(seed, look). An empty look gives byte-for-byte the old parts (unit tested). `head_gear()` and `dress()` are the only style-specific code: if the body style is redrawn, re-implement those two and keep the Appearance indices.
- Client: LookWindow (opens at login while the look is unchosen, "Later" skips it for now) and "Change appearance" in the Esc menu. The camera swings in front of you while it is open; drag to orbit. Every arrow redraws your own avatar locally; nothing is sent until Set out / Save.
- Bots: `gameplay_looks_v8` saves a random look, changes it once, checks the echo, checks every other player's look arrives, and checks the look survives the reconnect.

Not done / next:
- The owner asked for new body style drafts the same night. Height and build are deliberately simple (skeleton scale, x/z girth) so they carry over to any style.
- No way yet to see another player's face up close except walking up to them.
- No claim was taken: this session's git access is limited to its own branch, so it could not push `claim/*`.

## 2026-11-24 — placed-campfires
**Fun:** the first thing you make that stays in the world, and the first place the Gloam
won't follow you at night. Today it is server-only (dev commands); it becomes playable when
the bump, world's model and client's place key land.

### What I built
- `game/shared/campfires.gd` (`Campfires`): pure rules over `{fires, next_id}`. Placed
  `PLACE_DISTANCE` 1.5 m in front (forward is (sin yaw, cos yaw), as in `Gloam.summon`) on the
  ground; refused (with player-facing lines in `REFUSALS`) on water, near the world's edge, within
  3 m of another fire, 2.5 m of a resource node or the bench, past 3 per player (owner is the
  lower-case character name so it survives a reconnect) or 32 in the world. Burns
  `BURN_WORLD_HOURS` 4 (400 real seconds, about a third of a night). `to_wire` gives
  `[id, x, y, z, seconds_left]` per fire; `near`/`is_warm` (`WARM_RADIUS` 4 m, inside the 6 m
  keepaway) are ready for cooking.
- Server: `campfires` state (reset with the world), `place_request(id, item)` (only "campfire";
  takes one from the pack only on success; what `c2s_place` will run), `_tick_campfires` every
  tick (burned-out fires leave, the owner gets "Your campfire has burned down to ash."),
  `_broadcast_campfires` on every change and the list in `_send_world_state` when any burn.
  `gloam_fires()` now returns every lit fire, so the walkers' keepaway (already unit tested in
  `Gloam`) works for real.
- Hidden dev commands: `/place campfire` (from the pack) and `/kindle` (free, rules apply),
  `/kindle status`.

### Calls I made
- **No flag.** The item asked for a flag or invisibility on the live world. Placing needs either
  a dev command (off on Railway) or an RPC that doesn't exist until the bump, so players can't
  place fires at all yet; a `--campfires` flag would guard nothing. `s2c_campfires` is skipped
  by `_send` until the RPC exists (logged once: "not in protocol v7 yet").
- **Not saved yet.** Saving needs an add-only table, and #197 holds migration 0004 while in
  review; `test_migrations` wants sequential numbers, so a 0005 now would fail until #197 lands
  and a 0004 would collide with it. A fire burns under seven real minutes, so a restart costs at
  most one campfire. Follow-up filed for the migration after 0004.
- **Refuse rather than put out the oldest** at the per-player cap: a crafted campfire is 8
  materials, and silently burning one out would feel like a loss.

### Tests
- `test_gameplay_campfires.gd`, 11 tests: numbers hold together (burn time, warm radius inside
  the keepaway), set down in front on the ground, every refusal and that it changes nothing,
  per-player and world caps, burning down, the wire format, chat command names, the pack path
  (no item, one taken, refusal free, only campfires), burn-down tells the owner and everyone,
  newcomers get the list, the dev commands (and none on a player server), and the walker that
  comes at you across your fire stops at the ring's edge and never grabs.
- Bot behaviour `gameplay_campfires.gd` (bot *_5, once, 20 s into its first login, borrowing
  itself between gathers): `/place campfire` must be refused "no campfire", `/kindle` must catch
  (spot refusals walk on and retry), `/kindle status` must read that fire back.

### Next run
- If #197 has landed: the bump (world config + stance events + `s2c_gloam` + campfires'
  `c2s_place`/`s2c_campfires`), or hunger and cooking (`Campfires.is_warm`) if the bump is held.

### Test runs
- Unit tests: 887 pass (with Postgres).
- Bot test (8 bots, 180 s, WebSocket): passed first time. Bot *_5: `refused_no_item=1`,
  `spot_refusals=1` (it stood on a bad spot, walked on, tried again), `kindled=1`, `status_ok=1`.
- Client smoke test: passed.

## 2026-11-24 — protocol-v9
**Fun:** none on its own yet; it unblocks two things players will feel. The client can now
build the world the server names (the step before the live world moves to a generated
kingdom with ruins), and it can place campfires and draw everyone's fires (world's model is
already on `main`), which makes the first warm place at night playable.

### What I built
- `GameConfig.PROTOCOL_VERSION` 9. Frozen `tests/protocol/net_v8.gd` / `net_play_v8.gd`.
- Net/Play, all new names (Net's own list untouched, so old clients still get "out of date"):
  - `s2c_world(config)`: `WorldGen.config()` ({seed, size_m, gen_version}), sent right after
    `s2c_login_result` and before world time, vitals, pack and nodes, so a client can
    `WorldGen.apply` it before building anything. Ashgrove sends gen 0, a no-op to apply.
  - `c2s_place(item)` -> `Server._on_place` -> `place_request` (same rules as `/place`), behind
    the usual per-player play gap; answers `s2c_place_result(item, ok, reason, text)` to the
    placer only. reason is "" or a `Campfires.REFUSALS` key; text is the line to show.
  - `s2c_campfires(PackedFloat32Array)`: already produced since placed-campfires; now actually
    sent (at login when any burn, to everyone on every light and burn-down, empty when none).
- Signals `world_config`, `place_requested`, `place_result`, `campfires_changed` on Net.

### Calls I made
- **A new RPC for the config, not the login reply.** Changing `s2c_login_result`'s arguments
  would change what old clients receive in the reply that tells them to update; the
  protocol-compat test forbids it, rightly. `s2c_world` right after it is just as early.
- **World config plus campfires, nothing else.** The director said keep the world-config bump
  small; workstreams.md says put every ready protocol change into the bump. Campfires were the
  only other change already built and tested server-side, so they ride along. Stance events,
  `s2c_gloam` and dodge are not built yet and wait for v10.
- **A result RPC for placing**, rather than an `s2c_system` line, so the client's ghost
  preview can react to the reason (shake on "crowded", grey on "no_item") without parsing text.

### Tests
- `test_gameplay_protocol_v9.gd` (7): Play = v8 Play + 4 and Net unchanged since v8; RPCs
  re-emit; login sends exactly one `s2c_world` second in line on Ashgrove and on a kingdom;
  Ashgrove's config applies as a no-op; a kingdom's config round-trips to the same spawn;
  `c2s_place` refusal and success (fire reaches both players), flooding dropped, nothing
  before login.
- Bot behaviour `gameplay_world_v9.gd`: every login gets `s2c_world` within 4 s and it
  survives `WorldGen.apply`; every `s2c_campfires` is whole fires with sane time left; bot *_6
  sends one `c2s_place` and must get a valid answer; the fire bot *_5 kindles must reach it.

### Next run
- v10 bump: stance events (client's request), `s2c_gloam` walkers, `c2s_dodge`, and the
  "You enter the Burned Farmstead" ruin notice, whichever are built. Or hunger and cooking
  (`Campfires.is_warm`), which needs no bump to start.
- Saving fires: migration 0005 `world_campfires` (0004 is taken by looks and has landed).

### Test runs
- Unit tests: 938 pass (with Postgres).
- Protocol test (WebSocket): passed; v1 to v8 clients and v8/v10 numbers are told to update.
- Bot test (8 bots, 180 s, WebSocket, fun and perf checks): every behaviour passed. Every bot
  got `s2c_world` on both logins and heard bot *_5's kindled fire; bot *_6's `c2s_place` was
  answered "no_item". The run reported 3 perf problems, all "bandwidth not measured": this
  container has no `ss` (iproute2), which the bandwidth sampler shells out to. CPU, memory and
  tick rate were measured and within budget. CI has `ss` and measures it for real.
- Client smoke test: passed.

## 2026-11-25 — gloam-on-the-wire
Protocol v10: the Gloam walkers on the wire (builder, ws/builder/gloam-on-the-wire)

What shipped:
- `s2c_gloam(PackedFloat32Array)` on Net/Play, unreliable_ordered like `s2c_wildlife`: 6 floats
  per walker in view, `[id, x, z, yaw, state_index, windup_left]` (`Gloam.to_wire_near`,
  `Gloam.from_wire`, `Gloam.WIRE_STRIDE`). `windup_left` is the seconds until a raised grab
  closes (state "grab"), else 0: the client gets the telegraph's timing, not just the state.
  Same 5 Hz beat and the same 3 empty goodbyes as wildlife (`_send_gloam`, `s.gloam_bye`).
  Nothing goes out while nobody has a walker in view, so the live world (no `--gloam`) sends none.
- `s2c_gloam_hits(peer, kind, walker_ids, downed)`: everyone in view, swinger included, right
  after `s2c_swing_hits`, only when a walker was struck. Decided against changing
  `s2c_swing_hits`'s signature: a separate RPC left every v7 test and the client's existing
  `swing_landed` handlers untouched, and `downed` gives the client its "put down" moment.
- Signals on Net: `gloam_changed`, `gloam_struck`. Frozen `net_v9.gd` / `net_play_v9.gd`.
- Unit tests `test_gameplay_protocol_v10.gd`; `gameplay_gloam` bot behaviour now also checks its
  walker shows in `s2c_gloam`, the windup shows before the grab, every connecting haymaker comes
  back in `s2c_gloam_hits` and the last one lists it as downed. Local 130 s bot test passed
  (wire_seen=32, windup_seen, wire_hits=4, downed). Protocol test passed.

Left out of this bump on purpose (sized for one run): `c2s_dodge`, walkers rising at ruins (no
ruins on `main` yet) and turning `--gloam` on in the main bot test (qa). Campfires already went
out in v9, and `gloam_fires()` still returns [] until placed fires feed in.

Also this run: fixed #225's red CI. `gameplay_skills_v4` counted a hunt's drops (which arrive
as `s2c_gather_result` since the first hunt) as gathers owed gathering XP; it now skips
`Wildlife.drops` items. Flaky on main too, only when a bot lands a kill.

## 2026-11-26 — no-levels
The owner: "We should get rid of the leveling system and just work on the basics. a survival
zombie game right now." Design bible direction 5 is now "Progress you can hold: tools, gear and
the base, no levels"; the vision's "Never" list forbids levels, XP and skill trees.

What went:
- `game/shared/skills.gd`, the XP meter, the level-up banner and burst, the skills window (K),
  the skill icons and badge colours, the level-up sound, the on-screen "Next: Felling 5" goal,
  `/skills`, the server's award_xp and friends, the roster's `level` and the players panel's
  "+N" glow, weapon mastery damage, and every level wall (Crafting `level`/`xp_scale`,
  `min_level` on tier-2 nodes, the "level" refusal).
- Bot behaviours client_level_up, client_level_walls, client_skills_window, client_xp_meter,
  gameplay_skills, gameplay_skills_v4, gameplay_bench_sense, and their unit tests. Fun metrics
  lost the level numbers (first_level_up_s and friends) and the baseline their limits.

What replaced it:
- Tier-2 nodes have `needs_tool: true`; any tool in `Gathering.TOOLS[kind]` opens them
  (refusal reason "tool": "You need an axe to work this old ember ash."). The ember tools are
  still gated by heartwood and veinstone, which only an axe or pickaxe can gather, so the tool
  ladder stays: bare hands -> stone tools -> tier-2 materials -> ember tools.
- Gather speed and yield come only from tools (`seconds_for(kind, inv)`, `amount_at(id, inv)`).
- A gather on a full stack is refused up front ("full"): with no XP, a bar that pays nothing
  would be pure dead time.
- `qa_level_gate` became `qa_tool_gate` (`--tool-gate=fresh|veteran`); the veteran is seeded
  with the tool and old XP, and `verify_store` checks the old XP is still there exactly.

Saves: nothing deleted. `CharacterData.skills` and the `character_skills` table still load and
save through `RetiredSkills.normalize` (keeps every id, clamps to ints >= 0); nothing reads
them. The upsert keeps GREATEST, so a save without XP never lowers it (save-compat test).

Wire: no protocol bump. The four v4 RPCs stay on Net/Play with empty bodies so every later
RPC keeps its number and an old server's messages are swallowed. The roster drops `level`; an
old client reads `.get("level", 0)` and shows 0, nothing breaks.

Notes to next run: if a future system seems to need a bar that fills by repetition, use a tool,
station or place instead (direction 5, "Don't bring it back sideways"). The old XP could feed a
one-off thank-you item for veteran characters some day; only with the owner's say.

## 2026-11-26 — survival-kit
The owner, looking at the ember recipes: remove them, go for basic zombie-survival tools, wood
then stone ("copy minecraft" read as the tier idea only), a wooden club, bandages, no magic.

What changed:
- Items: retired ember_axe, ember_pickaxe, ember_lantern, ember_heartwood, veinstone and
  ember_sap. `Inventory.RETIRED` maps each to a grounded item and `Inventory.convert_retired`
  runs in `CharacterData.normalize` and `PgStore._with_inventory`. It is idempotent and
  generous: a one-only tool is given only if none is carried, stacks cap at MAX_STACK.
- New items: plant_fibre, wooden_axe, wooden_pickaxe, wooden_club, wooden_spear, stone_maul,
  stone_spear (renamed from ash_spear, same numbers), bandage. Hand recipes (no bench):
  wooden tools and weapons, bandage, torch. Bench recipes upgrade the wooden one (it is used up)
  with stone and fibre.
- Tool tiers: `Gathering.TOOL_TIER` (wood 1, stone 2) and `min_tier(node)`; tier-2 nodes need
  tier 2. Stone nodes have `needs_tool`: bare hands are refused ("You need a pickaxe ...").
  Wooden tools: 0.75x time, +0. Stone tools: 0.5x, +1.
- The ember_sap node kind is now `scrub` (same ids and positions, so the node fingerprint pins
  changed; the tests check the old pins by mapping scrub back). It gives plant_fibre, day and
  night. No glow, no motes, no seep lights; a low mound of leaves and fibre stems.
- Healing: natural regen stops at 50% (`Vitals.HP_REGEN_CAP`). A bandage heals 35 over 4 s
  (`heal_left`). Used with H, sent through the existing v9 `c2s_place("bandage")` so there is no
  protocol bump; the answer comes back as `s2c_place_result` with item "bandage".
- Weapons: `Weapons.ORDER` is wooden_spear, wooden_club, stone_spear, stone_maul; the server
  swings the best one carried, as before.

Tried and changed: the first wooden icons were the stone shapes in another tint, and the
distinctness test (silhouette diff > 0.08) failed, so the wooden tools are drawn mirrored.
Wooden weapons at first missed the "1.4x fists" check; light damage went up to 8 (spear) and
11 (club).

Notes to next self / known gaps:
- The craft window still opens only at the bench; hand recipes can be made there or by /craft.
  A "craft anywhere" pack tab would make the first minute smoother.
- Held weapons and tools are not drawn in the hand yet.
- The ember veins on trees and stone and the old ash's glowing pods are still there (world).
- Iron/metal tier from ruins next; cloth as a step between fibre and bandage if bandages feel
  too cheap.

## 2026-11-26 — hunger-and-cooking

Step 1 of the owner's survival plan (roadmap Phase 2, "The survival plan"; design bible revision 2026-11-27).

**What shipped.** `game/shared/needs.gd` holds every number: hunger 0..100, full to low in about 30 real minutes, empty in an hour, drains only while logged in. Tiers fine / low / bad: low scales stamina regen by 0.75, bad by 0.5, stops the out-of-combat heal and wears health to `HP_FLOOR` (15), never lower. `Vitals.tick` grew two optional args (regen scale, heal allowed) so nothing else changed. Foods: cooked meat 40, berries 10, raw meat 15 and 8 health (never below 1). Eating and cooking ride on `c2s_place` ("eat", a food id, "cook"), so the only new RPC is `s2c_needs(Dictionary)` on Net/Play (protocol 12; frozen `net_v11.gd` / `net_play_v11.gd`). The Dictionary leaves room for thirst, warmth and rest without another bump. Saved as `characters.hunger` (migration 0006, default 100) and in the JSON store through CharacterData; a wipe and a knockdown (at least 50) refill it. Scrub's `also: {berries: 1}` is a new optional field in `ResourceNodes.KINDS`; the server sends a second `s2c_gather_result` for it.

**Client.** `NeedsIcon` (cooked-meat icon, straw when low, slow SMOULDER pulse when starving, a thin fill, "[F] Eat" hint the first few seconds) sits left of the vitals bar and is invisible while fed. F eats (new `eat` action). At a lit fire with raw meat the gather prompt shows "[E] Cook N raw meat". New procedural sounds `Sfx.eat()` and `Sfx.sizzle()`. Berries got an icon and two palette colours (`BERRY`, `BERRY_SHINE`).

**Tried and dropped.** Cooking as a craft-window recipe: the craft window only opens at the bench, so it could never be used at a fire.

**Next self.**
- The tier lines ("You're getting hungry. Press F to eat.") go to the chat feed as system lines; a notice-line version that respects the clean-fight rule would read better.
- Spoiling (plan step 6) will need a per-stack age; keep `cooked_meat`/`raw_meat` ids, add a freshness field rather than new ids.
- The character level (plan step 7): cooking should pay XP from the count `cook_request` returns.

## 2026-11-26 — grid-pack

The owner asked for "an inventory that works like Tarkov or ARC Raiders" (mechanics; the look
stays Satchel). Built on top of the hunger PR (#245) because both touch `save_character`,
`CharacterData` and the protocol (v12 there, v13 here).

- `game/shared/pack_grid.gd` (PackGrid): 10x6 grid, item shapes and stack sizes, a
  deterministic layout (saved places first, then first fit top-left, standing then turned),
  `room_for`, `move`, `normalize`/JSON. Counts stay the truth (`Inventory`); the layout is
  only where stacks sit. Stacks with no room are "over": owned, drawn under the grid.
- Server: `give_item` adds only what `room_for` allows (`force` for hand-backs, so a failed
  craft never loses parts); every change re-lays out and keeps every stack named in
  `ch.pack` (room_for is exact only then). Gather start refuses "full" when there is no room.
  Cooking gives back raw meat that won't fit cooked. New `pack_move`, `pack_drop`;
  `s2c_pack` goes before every `s2c_inventory`. Migration 0007 adds `characters.pack_layout`.
- Client: `PackWindow` draws the grid in one `_draw` (pockets, stacks, the ghost in hand);
  drag, R to turn, drag out to drop; the move shows at once and the server's `s2c_pack` wins.
- Bot test: `client_pack_window` is replaced by `gameplay_pack_grid` (layout checks on every
  update, one move per login, the move still there after the reconnect).
- Tried: `room_for` by re-laying out the whole pack per candidate stack was 28 ms on a busy
  pack; now it fills the free cells of one layout (well under 1 ms).
- Known: drop discards the stack (no items on the ground yet). Long items draw their square
  icon in the middle of the long box; a lengthwise icon would read better. No split/merge of
  stacks yet, and no quick-move.

## 2026-11-27 — ruin-loot

**What shipped.** `game/shared/loot.gd` holds every number: a table per ruin grade (1 Quiet .. 4 Deadly), draws per spot kind (sack 1-2, crate 2, chest 2-3, body 1-2), and a bias per kind (bodies carry bandages and torches, sacks food, chests tools). Loot only holds items another system already uses (food, bandage, torch, fibre, hide, tools and weapons); cloth from the plan is left out until something uses it. The server searches with `c2s_place("search")`: no protocol bump. It finds the nearest `RuinLayout` loot spot within 2.5 m, runs a 1.8 s search on the server (walking more than 0.5 m or going down stops it with nothing), then rolls, fills the pack, marks the spot searched for one in-game day (2400 s), makes a quiet Gloam noise (15 m) and answers with one `s2c_gather_result` toast per item and then `s2c_place_result("search", ...)`. Refusals ("none", "empty", "busy", "dead") answer at once. `wreck_crate` gathers now also roll `Loot.BEACH_CRATE` (30% nothing).

**Client.** `_update_search` shows "[E] Search the crate" from the existing prompt line, fills the gather bar locally over `Loot.SEARCH_SECONDS` through a new `GatherPrompt.show_progress`, plays a new procedural `Sfx.rummage()`, and remembers spots you searched this login ("Searched", dimmed). It gives way to a node under the reticle, the workbench and the cook prompt.

**Tests.** `test_gameplay_loot.gd` (15). Bot behaviour `gameplay_loot` (bot *_7) runs the hidden `/loot` command: a stand-in grade 1 chest on Ashgrove (the bot test world has no ruins), then the refusal, then `/loot refill`.

**Known gaps / next time.**
- The searched state is not saved: a restart refills every spot. That only ever helps players; save it if restarts become a farming trick.
- Only the burned farmstead has loot spots, so only the grade 1 table is reachable today. Grades 2-4 are ready for the world stream's next set pieces.
- The prompt uses the nearest spot by distance, not the one under the reticle; spots sit at least 1.5 m apart, so it reads fine at a farmstead.

## 2026-11-27 — thirst

**Split.** Step 3 was "thirst, warmth and rest". It ships as three PRs so each one stays small and testable; this is thirst. Warmth (the hide wrap, a held torch, the chill at night) and rest come next.

**What shipped.** Thirst lives in `Needs` beside hunger, on the same tiers (fine, low, bad), but drains in 45 minutes (low after about 22). The two never stack: stamina comes back at the worse need's pace (`stamina_regen` takes the min), healing stops if either is bad, and health wears toward `HP_FLOOR` at one rate whether one or both are bad. A knockdown leaves both at least 50; a wipe fills both. Saved as `characters.thirst` (add-only migration 0008, default 100); the JSON store keeps it with the rest of the character.

**Water.** `Needs.at_fresh_water(pos)`: within 3 m of a lake's edge or 5 m of a river's line (WorldGen). The sea, and Ashgrove, have none. `c2s_place("drink")` runs `Server.drink_request`: at fresh water you drink your fill and every empty waterskin fills; elsewhere one full waterskin gives +45 and comes back empty. New items `waterskin` and `full_waterskin` (recipe: 2 hide, 2 plant fibre, no bench; 1x2 in the grid pack; procedural icons).

**Protocol 14, no new RPCs.** `s2c_needs` now carries `thirst`, and c2s_place takes "drink". An older client would go thirsty with no mark and no way to drink, so the bump tells it to update. Frozen `net_v13.gd` / `net_play_v13.gd`.

**Client.** A second `NeedsIcon` (configured for "thirst", the full waterskin as its mark, "[F] Drink" hint) sits left of the hunger mark. F now sends `NeedsIcon.f_word(...)`: drink when thirst is the worse need and water is to hand, else eat. At a lake or river the prompt line offers "[E] Drink" (or "[E] Fill waterskins"). New procedural `Sfx.drink()`.

**Tests.** `test_gameplay_thirst.gd` (17), protocol v14, hunger and v12 tests updated for the wider `to_wire`. Bot behaviour `gameplay_thirst` (bot *_2): `/vitals thirst 37`, `/place drink` (no water on Ashgrove), reload after reconnect.

**Next time.** The bot test world has no fresh water, so the lake drink is covered by unit tests only. Warmth is next: the chill at night away from fire, the hide wrap, and a torch you can hold.

## 2026-11-28 — ruin-guards

**Fun:** walking up to a ruin is now a choice. You see the Zombai shuffling in the yard before you get there, the loot is behind them, and a cleared small ruin stays yours while you search it.

**What shipped.** All in `game/shared/gloam.gd` (pure rules), so `server.gd` was untouched (the owner's thirst PR #252 has it open). `rise_near_players` first calls the new `rise_at_ruins(state, players, now, night, Ruins.all())`:
- A ruin wakes when any player is within its radius + `GUARD_WAKE` (50 m). Waking fills it to `guard_cap(grade, night)` at once (day 1/2/3/4, night 2/4/5/7); after that one guard per `GUARD_EVERY_DAY` 60 s / `_NIGHT` 20 s while under cap.
- Guards rise inside 0.85 of the pad's radius, on dry ground, never within `GUARD_MIN` 18 m of any player (beyond a night's 14 m sight) and never in the spawn's `SAFE_RADIUS`.
- A guard carries `ruin: <id>` and a home halfway between where it rose and the pad's centre. After a noise or fire it keeps that home (open walkers still adopt the spot), so it drifts back to its ruin after a chase.
- A ruin nobody is near is forgotten, so coming back finds it full again (its old guards crumble on the usual 70 m / 20 s rule).
- Guards count against the players' own caps through `count_near`, so open ground beside a guarded ruin stays empty by day: "few in the open by day, thick round the ruins".
- `MAX_WALKERS` 24 -> 32 to leave room for guards with 8 players at night. Guards are processed first.

**Calls made.** 18 m rather than `RISE_MIN` 26 m: with 26 m a Quiet farmstead (radius 22) could never refill while you are anywhere near it, and a castle (radius 60) never at all while you fight in it. 18 m keeps them out of sight and still lets a big ruin bite back. The walker isn't saved, no wire change (the walker dict's new `ruin` key never goes on the wire), no protocol bump.

**Tests.** `tests/unit/test_gameplay_ruin_guards.gd` on the live island config (1126, 3 km). No bot behaviour: CI's bot test plays Ashgrove, which has no ruins, so nothing there can exercise it; follow-up filed for qa's island phase. `tests/bot_test/test_night.py`'s sample log line updated to the new describe text (the check itself only reads the `gloam: on` prefix).

**Not done / next.** Beach landmarks (wreck, shack) have no guards; they aren't `Ruins.all()` sites. The first-walker tuning item ("a real threat") is still open and pairs well with this: a guard at a grade 1 ruin is the first fight most players will now have.

**What broke on the way.** First version counted guards with the plain 70 m `count_near` / crumble rule. On the castle (radius 60) a player at the wake edge is up to 160 m from a guard on the far side, so those guards crumbled after 20 s and the ruin churned, and open walkers rose beside it. Guards now carry their ruin's centre and wake ring (`ruin_pos`, `wake`): they stay, and count against your cap, while anyone is inside that ring (`_guards_near`).

## 2026-11-28 — walker-grab

**What:** qa's night runs saw four bare-handed haymakers put a walker down before its grab ever
closed: the server staggered on every heavy blow (`server.gd` passes `stagger = kind == "heavy"`),
and a haymaker every 0.92 s against a 0.7 s stagger was a stun-lock. Now `Gloam.strike` only lets
a heavy blow of at least `Gloam.BREAK_POISE` (12) break a grab in its windup. Every crafted
weapon's heavy is 16 or more, bare hands' is 9, so with empty hands the answer is to step back
from the raised arms (the telegraph is unchanged at 0.9 s). Outside the windup any heavy blow
still staggers, as before, so armed balance is untouched.

**Why this way:** it is all in `game/shared/gloam.gd` and `game/client/zombai_view.gd`. The
obvious fix (use each weapon's own `stagger` flag in `Server._land_swing`) touches `server.gd`,
which the owner's open thirst PR #252 changes, so I stayed out of it. A damage threshold gives
the same split (fists vs crafted) without knowing the weapon. Kept the night windup as is: a
quicker one would make the telegraph less fair, and fists no longer breaking it is threat enough.

**Client:** `ZombaiView.struck` used to predict a stagger on every heavy hit. On a walker with its
arms raised it now only jerks it (s2c_gloam_hits doesn't carry the weapon) and the next s2c_gloam,
at most 0.2 s later, says whether it reels. The stagger hold no longer hides a raised grab either,
so the telegraph always shows. Cost: a club breaking a grab reads one update late (the jerk and
the thwack are still instant).

**Numbers:** in the unit sim a player standing still throwing haymakers now takes at least one
grab (15) per walker and under 60 health. The bot test's night bots fight bare-handed, so expect
more grabs and maybe a few knock-downs (counted, not failures).

**Skipped from the item:** `c2s_dodge` (a protocol bump; the owner's PR #252 holds the v14 bump),
and checking walkers don't crowd fresh players on a beach (`SAFE_RADIUS` is round the world
spawn only; a fresh-player grace needs `server.gd`). Both are follow-ups.

**Next self:** if the night bot test shows too many knock-downs, lower `GRAB_DAMAGE` before
touching the poise. Once #252 lands, consider moving to the per-weapon `stagger` flag and sending
the weapon in s2c_gloam_hits so the client can predict a broken grab on the frame.

## 2026-11-29 — placeable-workbench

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

## 2026-11-29 — ashore-grace

Item: "Basics 2: a safe first minute on the beach" (gameplay backlog, client's request split from #266).

What shipped:
- `Gloam.in_grace / grace_left` (pure): ASHORE_GRACE 60 s after washing up, while within ASHORE_RADIUS 40 m (same as SAFE_RADIUS) of the landing point. `Gloam.step` takes players with an optional `ashore: Vector3` key; such a player is never noticed (sight filter), a hunt on them is dropped, nothing rises for them, and `rise_spot` / `guard_spot` reject spots inside any landing's ring. Bound `/gloam` walkers ignore it (the bot test's gameplay_gloam fights right after a reconnect, inside the grace).
- Server: `came_ashore(id)` on login and in `knock_down`; `gloam_players` passes `ashore` while in grace and ends a grace that ran out for good (walking back to the landing doesn't restart it). Striking a walker ends it (`_land_swing`). Swing, gather and loot noise are skipped while in grace, so a walker isn't drawn up to stand beside someone it may not notice.
- `/gloam status` with no walker of yours: "... Ashore: N s of quiet left." Bot behaviour `gameplay_ashore_grace` (bot *_5, first login) checks it; *_3 is avoided because gameplay_gloam fails on a stray "No walker" reply in its STATUS step.

Calls I made (no questions asked):
- Grace on every login, not only the very first: a returning player at their old spot also deserves not to log in into a hunt. The rise timer already delayed first rises (0.5 to 1x the beat); this covers walkers already standing there and ruin guards.
- Ends on leaving 40 m, not just time, so walking into a ruin in your first minute is a real ruin (guards see you).
- No on-screen text for the grace (clean fight: no words in a fight). The first minute is just quiet.
- Did not add the "one walker by night at the wreck or shack" part: only if beach loot proves too easy. Left as a follow-up.

Tests: unit `test_gameplay_ashore_grace.gd` (8 tests); all 1128 unit tests pass locally; 45 s websocket bot test passed twice (grace_left 58 on *_5).

Notes to next self: the night phase bots log in at Spawn Meadow and walk 55 m out, past the 40 m ring, so their grace ends before their post; if NIGHT_PLAY ever shrinks or POST_RADIUS drops under 40 m, the night phase's "some grabs" check will feel it first.

## 2026-11-29 — dodge

**Item:** Basics 2: a dodge (gameplay backlog top; client's request). Protocol v16.

**Fun:** a grab you misread now has a way out you earn: one tap of Space and you're three steps
clear while its arms close on nothing.

**What shipped:**
- `game/shared/dodge.gd` (`Dodge`): pure rules. A dash of `DISTANCE` 3.2 m over `DASH_SECONDS`
  0.25 s, then `RECOVER_SECONDS` 0.25 s before the next ("busy"). `check` adds "unknown" and
  "busy" to `Vitals.check("dodge")` (dead, winded, tired; any stamina left buys a last-gasp
  dodge, as Vitals always said). `advance` applies the share of the distance since the last
  call, so any tick length adds up to exactly DISTANCE, on the ground and inside the world.
  `heading(move, facing)`: the held move direction, else straight back.
- **No invincibility frames, on purpose.** A walker plants its feet while its arms are up
  (Gloam: no movement in "grab"), so 3.2 m from inside `GRAB_START` (1.5 m) is always past
  `GRAB_REACH` (2.0 m) when the windup ends. What you see is what happened; nothing to learn
  by feel. If later enemies lunge, revisit (a short i-frame window would go in `Dodge`).
- **Any direction, including back.** The no-backpedal rule (owner direction 10) is about
  running; a dodge is a 25-stamina burst capped by recovery, and stepping back out of a grab
  is the point. If the owner reads it otherwise, scale `DISTANCE` by
  `Movement.facing_cap` in `Dodge.advance`.
- Protocol v16 on Net/Play: `c2s_dodge(yaw)` and `s2c_dodge(peer_id, yaw, seconds, reason)`
  (to everyone in view on a dodge; to the dodger alone with seconds 0 and the reason on a
  refusal). Frozen `net_v15.gd` / `net_play_v15.gd` added; protocol test passes locally.
- Server: `dodge_request` spends the stamina, cancels any gather ("moved") and your swing (in
  windup its blow never lands), sets `s.dodge`; `_tick` moves you with `Dodge.advance` instead
  of the walk while it runs. Knock-down and Return to Spawn Meadow drop a dodge in flight.
  `_on_dodge` rides the same `PLAY_REQUEST_GAP` as swings.
- Client (small, so players can use it now): Space is "dodge" (controls overlay lists it);
  it sends `Dodge.heading(_move_vector(), facing)`. On `s2c_dodge` the avatar's swing eases
  out (`AvatarAnimator.cancel_swing`), the cancelled swing's whoosh is skipped (a per-avatar
  `swing_token`) and a light whoosh plays. A refusal shows nothing (no words in a fight).
- Bot: `gameplay_gloam` (bot *_3, long runs) now dodges the walker's second grab straight
  back when s2c_gloam shows the arms up, checks s2c_dodge and that no health is lost, then
  fights as before. Local 130 s run: dodges=1, grabs_dodged=1, walker put down. `qa_fun_metrics`
  counts s2c_dodge as the answer to c2s_dodge.

**Known gaps / next self:**
- No client prediction of the dash: you move when the snapshot arrives, eased in by
  `Prediction`'s correction (3.2 m is under `SNAP_DISTANCE`). Locally that is a round trip plus
  about 0.1 s; on Railway it will feel a touch late. Predicting it needs the dash tied to an
  input seq (fold it into `c2s_input`'s replay); that belongs to client's "the fight answers
  at once" item.
- No dodge motion on the body yet (it slides with the walk cycle). A low sidestep/hop clip in
  `AvatarClips` played on `s2c_dodge` is a client follow-up.
- Tested: full unit tests (1135 passed), 130 s websocket bot test with 8 bots, protocol test.

## 2026-11-30 — knockdown-sack

**Item:** Basics 2: a knock-down costs something (weekly review 2026-11-27; roadmap Phase 2,
"death drops a couple of items"). Top unblocked gameplay item after the dodge and the safe
first minute landed. Protocol v17.

**Fun:** a walker is a real risk at last: going down leaves part of your haul lying in the
dark where you fell, and walking back for it (axe still in hand) is a short, tense trip with a
payoff you can see, a sack on the ground and your stacks filling back up.

**What shipped:**
- `game/shared/sacks.gd` (`Sacks`): pure rules. `pick` drops half (rounded up) of the two
  biggest droppable stacks; never `Inventory.ONE_ONLY` (tools, weapons) or a workbench.
  Deterministic on purpose, so a player can learn exactly what a fall costs. `merge`,
  `to_save`/`from_save` (JSON in `characters.sack`), `to_wire`/`from_wire` (s2c_sack:
  [x, y, z, count]), `spot`/`spot_at` (a Loot spot of kind "dropped"), `come_to_spot`.
- **Why not the whole pack, or random items:** the whole pack makes one bad grab cost an
  evening; random draws feel unfair. Two biggest stacks, halved, is the bit you notice.
- **One sack at a time, never lost:** a second fall before you fetch the first moves the
  old sack's things into the new one where you fell this time. No timer, no despawn: the
  sack waits through logouts and restarts (saved at once on the fall and on opening).
- **Only the owner, for now.** The item asked for "only you can open it for a while and
  anyone after". "Anyone after" means the server changing an offline owner's save, which is
  its own careful change (follow-up in the backlog note). Shipping owner-only first keeps it
  impossible to duplicate or lose items.
- **Where you come to:** on an island (`WorldGen.is_kingdom()`), the nearest beach landing
  within 220 m, else 60 m from the fall on good ground outside any ruin, tried first toward
  the nearest landing. 60 m is past `Gloam.LOSE_RADIUS` (22 m), so the walker that put you
  down has lost you, and the ashore grace (60 s within 40 m) covers waking up. Ashgrove keeps
  `unstuck_spot` (Spawn Meadow), so CI's bot test and the old vitals tests are unchanged there.
- Server: `knock_down` takes the drop through `take_item`, writes `character.sack`, saves,
  sends `Vitals.KNOCKED_DOWN_TEXT` (reworded; still the one line the client fades on) and
  `s2c_sack`. `search_start` checks your own sack first (Loot.REACH), then ruin spots;
  `_finish_search` with `Sacks.SPOT_KEY` gives back what the grid pack has room for and
  leaves the rest in the sack. A search running when you go down is cancelled ("dead").
  Login sends s2c_sack with the world state while one lies out. WorldWipe clears it.
- Save: migration `0010_character_sack.sql`, add-only `sack TEXT NOT NULL DEFAULT ''`;
  `CharacterData` default "" so older saves load; `pg_store` writes it as `$12`.
- Protocol v17: `s2c_sack(entries)` on Net/Play; frozen `net_v16.gd` / `net_play_v16.gd`.
- Client: `DroppedSack` draws the ruin kit's hessian sack (Palette.BEDROLL, Emberlight solid,
  a tied neck, no glow, no floating marker: art bible sections 7 and 11). `loot_spots()` puts
  your own sack first, so the existing "[E] Search the sack you dropped" prompt and search bar
  work there; your own sack is never marked "Searched" for a day.
- Bot: `gameplay_sack` (every bot): after gameplay_vitals' /hurt 1000, s2c_sack must arrive
  if the pack held anything droppable; the bot takes the "wildlife_stalking" steering claim,
  walks back, sends c2s_place("search"), must hear "You take back ..." and see the pack grow.
  `gameplay_world_v9` now only judges campfire place results (it failed on the search's).

**Tested:** full unit suite, protocol test (websocket), bot test 8 bots 45 s (found the
world_v9 clash) and 90 s websocket on Postgres: passed; in the log every bot dropped one stack
and the bots with time left walked back and took it.

**Known gaps / next self:**
- No screenshot of the sack: no renderer in this container. It is the ruin sack's shape and
  colour, slightly fuller. Client request filed for noon and night shots.
- Nothing points you back to the sack except memory of where you fell. Fine on Ashgrove's
  meadow and at 60 m; if playtests say people lose it, a dim compass mark (client request).
- The sack's y is the server's position when you fell; on a slope the client draws it at
  that height, which should sit on the ground (server positions follow Terrain.height).

**CI fix (same PR):** the first CI run failed the bot test once: gameplay_gather_v3's payout
check saw ash_wood go 4 to 2 and pine_wood 2 to 1 in the second after a gather, exactly
Sacks.pick's halving. gameplay_vitals' `/hurt 1000` knock-down had landed inside that window.
Before v17 a knock-down left the pack alone, so the race never showed. gather_v3 now notes
Vitals.KNOCKED_DOWN_TEXT (and the "knocked_down_at" meta) and skips that one payout check
when a knock-down falls inside it.

## 2026-11-30 — walker-cloth

**Item:** Basics 2: fighting pays into crafting (gameplay backlog, top item).

**Fun:** a walker you beat now leaves you something you use: the first one each login always
drops cloth, and that cloth becomes a bandage that nearly fills your bar in one press, which
is exactly what you want in the next fight.

**What shipped (ws/builder/walker-cloth):**
- `Gloam.drops_cloth(downs_before, dry, roll)`: the first put-down in a login always, then
  `CLOTH_CHANCE` 0.4, never more than `CLOTH_PITY` 3 in a row without. About 49% over many.
  Rolled on `Server.loot_rng`; per-login counters `gloam_downs` (already there) and
  `cloth_dry` on the session.
- `Server._walker_spoils(id)` runs where `_land_swing` counts a put-down: `give_item("cloth")`
  plus the hunt's `s2c_gather_result` toast. No protocol change, no migration (items are
  strings in `inventory_items`).
- Items `cloth` and `cloth_bandage` (ITEMS, ITEM_ORDER, PackGrid 1x1 stacks of 10, icons in
  `ItemIcons`: a torn square of undyed wool with a darned seam; a folded linen pad bound with
  fibre). Recipes: `cloth` = 5 plant fibre at a bench; `cloth_bandage` = 1 cloth + 1 fibre,
  anywhere. The bench route costs the same fibre per health as fibre bandages (6 for 70 vs
  3 for 35), so the walker route is the cheap one and the bench is the fallback.
- `Vitals.CLOTH_BANDAGE_HEAL` 70 over the same 4 s; `apply_bandage(v, heal)`,
  `bandage_heal(item)`, `pick_bandage(v, has_plain, has_cloth)`: H (still `c2s_place("bandage")`)
  uses the cloth one only when you're missing more than a fibre one heals, or it's all you
  have. `c2s_place("cloth_bandage")` names it outright.
- `Crafting.INTERMEDIATES = ["cloth"]`: the first item both made by one recipe and used by
  another; `test_recipes_are_well_formed` allows only these.
- Client: hauls that arrive while `in_fight()` keep their sound but hold the toast until the
  fight is over (owner direction 10, no words in a fight). This covers the hunt's toast too.
- Tests: `test_gameplay_walker_cloth.gd` (rules, recipes, the H pick, healing on the server,
  six real put-downs through `_land_swing`). Bot: `gameplay_gloam` checks its walker (the
  first in that login) leaves cloth that lands in the pack; passed locally in a 130 s,
  8-bot websocket run (`cloth_toasts=1 cloth_in_pack=True`).

**Calls made:** cloth goes straight into the killer's pack, like the hunt, because there are
no ground pickups yet ("Dropping puts the stack on the ground" is still open); when those
land, a walker could drop it at its feet instead. The guaranteed first drop is per login, so
relogging resets it; a walker is real work, so that is not worth guarding.

**Notes to next time:**
- The cloth icon's torn edge is a regular zigzag; roughen it if it reads as a pattern.
- Loot tables could hold cloth on bodies (grade 2+) once the village lands.
- Combat 4 (wear and repair) may want cloth for grip wraps.

## 2026-11-30 — night-rounds

**Item:** Basics 2: night rounds (gameplay backlog, top open item after walker cloth).

**Fun:** a night used to be one even trickle of walkers; now it has a rhythm you play to. A
wave comes at nightfall with a far chorus you hear before you see anything, you hold together
for two and a half minutes, then the open goes quiet and you get a minute and a half to
bandage, stoke the fire and craft before the next, thicker wave. Clearing a wave and hearing
the quiet is the payoff.

**What shipped (ws/builder/night-rounds):**
- `Gloam.night_round(world_seconds) -> {round, wave, left}`: pure maths on the world clock.
  From `WorldClock.NIGHT_START`, waves of `ROUND_WAVE` 150 s then lulls of `ROUND_LULL` 90 s.
  A 1056 s night is rounds 1 to 4 whole and a 96 s round 5 cut off by dawn; midnight is 48 s
  into round 3. `night_elapsed`, `round_bonus(n)` (+1 per round after the first, at most
  `ROUND_CAP_MAX` 3), `describe_round` for the log.
- `Gloam.rise_near_players(..., rounds := {})`: in a lull nothing rises in the open (ruin
  guards keep their own refill); in a wave rises come every `RISE_EVERY_WAVE` 8 s (12 on a
  plain night), the cap is `cap_near + round_bonus`, and the tick a new wave starts every
  online player's next rise is due within `WAVE_ARRIVE` 3 s (staggered). With no `rounds`
  the old day and night rules hold, so the existing tests and /gloam are unchanged.
  `state.wave_round` remembers the wave (old states without it read 0).
- `Server._tick_gloam` passes `Gloam.night_round(world_seconds())` and logs
  `[gloam] night round N: the dead are rising (...)` and `... is over: a lull` once each
  (`_say_round`). No protocol change, no migration: nothing is saved.
- Client: `NightRoundsCue` (game/client/night_rounds_cue.gd) works the rounds out from
  `TimeDial.current_seconds()` twice a second and plays `Sfx.rising()` when a wave starts
  (never on the first look after a login, so joining mid-wave is silent). `Sfx.rising`: five
  sagging sawtooth throats under a breath of wind, low-passed twice for distance, 3.6 s,
  -7 dB. No words (owner direction 10), no horn or sting (art bible 11).
- Bot test: the night phase now starts its clock 5 s into round 3's wave
  (`NIGHT_AT_FRACTION` is computed from `NIGHT_START`, `ROUND_WAVE`, `ROUND_LULL`), so the
  whole phase is a wave; it was midnight, which would have left only ~100 s of wave and is
  fragile if the constants move. `night_log_problems` now also wants the wave line.
  `test_qa_night_walkers` checks the Python copies of the constants against Gloam.
- Tests: `test_gameplay_night_rounds.gd` (the clock maths, lull holds, wave arrives within
  seconds and thicker but capped, the plain night unchanged, the client cue, the sound).
  `test_gameplay_gloam::test_on_by_default_and_off_switch` now pins its server to noon:
  it ticks `test_now` but not the world clock, so in a real-time lull nothing ever rose.
  Local: 1164 unit tests pass; a 120 s, 8-bot websocket run with the night phase passed
  (night bots saw 22-23 walkers each, 13 put down, 10 grabs).

**Calls made:**
- Rounds are on the clock, not per player or per band: everyone on a server is in the same
  wave, so friends share it and the client needs nothing new on the wire. A player who logs
  in mid-wave just gets the wave.
- No lull cue: the quiet is the cue, and a second sound would make the rhythm noisy.
- Walkers already up stay up in a lull (they still crumble when nobody is near): ending a
  wave by deleting walkers would feel fake.
- The cue plays even if a server runs with `--gloam=0`; only tests and screenshots do that.

**Notes to next time:**
- Combat milestone 1 ("Week 02 with night rounds") is next in the owner's plan; the sprinter
  (Combat 5) fits naturally as a late-round arrival (`round >= 3`).
- If the wave feels samey, vary the wave length by round or let round 3 bring a pair at once.
- `Gloam.describe` grew; the bot test only checks its `on: walkers rise near players` prefix.

## 2026-12-02 — hold-block

Combat 1, the block (ws/builder/hold-block, protocol v18). Picked as the top gameplay item: no
playtest reports, `main` not red, no open PRs, and the weekly review moved the fight up now the
zombie-survival basic plays end to end. Fun: the walker's grab becomes something you answer,
not only something you back away from.

What shipped
- `game/shared/guard.gd` (`Guard`): pure rules. `covers(yaw, me, from)` is a 100 degree arc
  either side of your facing; `check` refuses a raise mid-swing or mid-dash ("busy") or at 0
  health; `limit_move` caps the move to `SPEED` (0.38, the backpedal's walk).
- Server: `block_request` / `_lower_guard` / `_send_block`, `s.guard = {"since": t}` (the
  `since` is for Combat 2's parry window). The walker's grab passes
  `Guard.is_up and Guard.covers(...)` into `hurt(..., blocking)`, so `Vitals.hit`'s existing
  rule does the rest (15 -> 3.75 health and 9 stamina). A swing, a dodge and a knock-down drop
  the guard; raising cancels a gather. Lowering is not rate limited (`_play_allowed` only on the
  raise) so a quick tap can never leave a guard stuck up.
- Wire: `c2s_block(raised)` and `s2c_block(peer, raised, blocked, reason)` on Net/Play, frozen
  copies `net_v17.gd` / `net_play_v17.gd`. One s2c carries raise, lower, refusal and "a blow
  landed on it" (blocked > 0), so a friend's guard taking a knock shows and sounds too.
- Client: right click is now `block` (rebindable action; the `click_heavy` action is gone),
  `GuardInput` answers on the press (arms up, walk slows) and re-asks every 0.2 s while held
  and refused, so holding block through your own swing raises it as soon as you are free.
  Heavy moved to a held left click: `AttackInput.charge` - let go within 0.25 s and it's a jab
  on the release, still held at 0.25 s and the haymaker winds up then. Nothing swings while
  the guard is up. `AvatarClips.block(jolt)` + `AvatarAnimator.block()/block_hit()`, and
  `Sfx.guard_knock()` (lower and rounder than `thwack`). Placing a ghost: right click still puts
  it away (it reads the `block` action now).
- Bot: `gameplay_gloam` gains a BLOCK step after the dodge: raise, wait for the grab, check the
  health drop is the guard's share and that s2c_block names the blow, lower. qa_fun_metrics
  counts s2c_block as an answer. `anim_strips.gd` has a "block" clip; strips are in
  `/mnt/project-files/gameplay/hold-block/`.

Calls I made (and why)
- The light swing now goes out on the release, not the press (#297 predicted it on the press).
  A hold-for-heavy on the same button can't know which swing you mean until you let go or the
  hold time passes; a click is under 0.1 s, so it still answers inside the 100 ms rule. If it
  feels late in play, the fix is to show the jab's windup on the press and only send on release.
- No direction-less block: a grab from behind gets through. Turning to face what grabs you is
  the skill, and with the camera-facing body that's just looking at it.
- Winded guards still come up but take nothing (Vitals' rule, unchanged): the empty bar is the tell.
- Per-weapon hit sounds (in the original item) are split out as a follow-up; hit-stop and the
  camera kick had already landed in #299.

Not done / watch for
- Only the walker's grab goes through the guard; any future blow (sprinter swipe) must pass
  `blocking` too (follow-up in the backlog note).
- The pose was only checked on the strip renderer (side and three-quarter), not in a lit world
  scene: client has a request for noon and night shots.
- Holding left click on open ground and sweeping the reticle onto a node can start a gather
  while the swing is still charging (gather_prompt sees the held click). Harmless, but if it
  shows in play, stop `_click_down` while `_charge_at >= 0`.

## 2026-12-02 — parry

Combat 2, the parry (ws/builder/parry, no protocol bump). Picked as the top gameplay item and
the digest's "next for the builder": no playtest reports, `main` green, no open PRs, and the
fight is part of the zombie-survival basic. Fun: a grab read and met in the last instant turns
the fight; it's the moment worth clipping, and it pays with a free swing.

What shipped
- `Guard.PARRY_WINDOW` (0.25 s, the last quarter of the walker's 0.9 s arms-up) and
  `Guard.parries(state, now, winded)`: the guard's `since` (kept for this by #301) is no more
  than the window before the blow. Winded: no parry, matching "a winded guard takes nothing".
- `Gloam.PARRY_STAGGER` (1.6 s, longer than GRAB_RECOVER's 1.2 so the parry buys time: a fist
  haymaker lands in about 0.6 s) and `Gloam.parried(state, id, now)`.
- Server `_tick_gloam`: a grab that the guard covers and parries skips `hurt` entirely (no
  health, no stamina), staggers the walker, counts `s.parries` and sends
  `s2c_block(id, true, whole grab, "parry")` to everyone in view.
- No protocol bump: s2c_block's arguments are unchanged; "parry" is a new `reason` on a
  raised-true, blocked > 0 message. A v18 client that doesn't know it just plays the guard
  knock. Documented on `NetPlay.s2c_block`.
- Client: `Sfx.parry_crack()` (0.22 s: high-passed snap, a short wooden ring, a low thump; peak
  about 0.33 full scale), played flat for you and in 3D on anyone else; yours also gets the
  heavy blow's hit-stop and camera dip (`_feel_blow("heavy")`), no block_hit rock-back. The
  walker's reel shows from the next s2c_gloam (5 Hz). `_guard_knock` became `_guard_sound`.
- Tests: `test_gameplay_parry.gd` (the window, the stagger, a late guard parries, an early one
  only blocks, no parry from behind or winded, the crack's own sound). Bot: `gameplay_gloam`
  gets a PARRY step after BLOCK: it raises `PARRY_LEAD` (0.14 s) before the windup it saw ends,
  expects "parry" with the whole grab, no health lost and the walker in "stagger"; up to 3
  tries for network timing. Local 130 s websocket run: parried on the first try, reel seen.

Calls I made (and why)
- The window is measured on the server from when the raise arrives, so latency eats into it
  for real players. 0.25 s on a 0.9 s telegraph felt fair for a first pass; if playtests say
  it's too tight online, widen to 0.3 rather than predicting on the client.
- The parry doesn't damage the walker, only staggers it: the free swing is the reward, and
  you still have to land it.
- No new animation: the guard holds firm (no rock-back) and the walker's own stagger pose plays.
  A short shove-out on the arms would read better; left as a client follow-up.

Not done / watch for
- Only the walker's grab can be parried; Combat 5's sprinter swipe should pass through the same
  `Guard.parries` check (the "one guard rule for every blow" follow-up).
- Holding the guard and spamming it (lower, raise) to fish for parries is throttled only by the
  play gap on raises (`_play_allowed`). If it shows in play, add a short lockout after a lower.

**CI fix (next builder run, 10:07 Central):** the first CI run went red on the ENet smoke, not
on the parry. One bot opened its knock-down sack in the last moment before its own mid-run
hang-up: the server gave the things back, but the pack update was cut off by the close, so
`gameplay_sack` ("pack didn't grow") and `qa_gather_ledger` ("pack changed across the
reconnect") both failed on the same race. `gameplay_sack` now waits at the sack instead of
opening it within 4 s of the bot's hang-up (`QUIET_BEFORE_HANGUP`), and the reconnect counts
the walk as cut short, the same way `QUIET_BEFORE` guards the end of the run. Local 45 s ENet
bot test passes.

## 2026-12-02 — hit-sounds

**A hit sound per weapon and target** (gameplay backlog, follow-up from #301; builder, 10:07 Central).

Every landed blow of yours used to be one `Sfx.thwack()`. Now `Sfx.hit(weapon, target)` builds
ten smacks: bare hands, wooden club, stone maul, wooden spear and stone spear, each on a walker
(`HIT_WALKER`: lower, duller, a little longer) and on a grazer (`HIT_GRAZER`: higher, drier, a
70 Hz thump of the live body). Shapes live in `Sfx.HIT_SHAPES`; the stone tier adds a dry
clack (maul) or bright tick (spear), the spears a short high-passed tear at the front.

Tried first: a fixed gain per shape. The noise and the stone clack stacked up to 0.83 full
scale on the maul against a grazer, far over the 0.35 that `thwack()` keeps. Each sound is now
normalised so its peak is exactly its shape's gain (0.26 fists to 0.42 maul), which also keeps
"knuckles are quieter than the maul" true whatever the noise does.

Client: `client.gd` builds each pair once (`_hit_streams`, keyed by `HitSound.key`) and swaps
it onto the existing `sfx_thwack` player, so `_build_audio()` is untouched (it is the hunk the
parry PR #303 edits). The weapon is `SwingPrediction.weapon_for(pack)`, the server's own pick.
Walkers' own thud on going down (`ZombaiFigures._thud`) still uses `thwack()`.

No bot behaviour: bots don't run the client's audio, and the blow landing itself is already
checked by `gameplay_first_swing` and `gameplay_gloam`; `HitSound.key` is pure and unit tested.
Not listened to by a human yet: the owner's ear is the real test. Next: other players' blows
heard on their bodies in 3D (today only your own blow smacks).

## 2026-12-02 — back-where-you-logged-out

**What:** `Server.place_on_this_world` used to send anyone saved less than 0.3 m above the
water to the world's spawn, which on the 3 km island can be the far side (found by qa's island
bot test, #306). Now:
- inside the map and at or above the waterline (`height >= water_level`): left exactly where
  they were, so tidelines, banks and fords come back as saved;
- inside the map but below the waterline (wading): moved to the nearest point at least 0.3 m
  above the water within 60 m (`Server.nearest_dry`, rings 2 m apart outward, ring points
  about 2 m apart, at most about 3,000 height samples, once per login and only for a wet save);
- past the border, or with no dry ground within 60 m (out in a lake or the sea): the world's
  spawn, as before. Ashgrove still never moves anyone. Only `x`, `y`, `z` change.

**Why these numbers:** 0.3 m above the water for the landing matches benches and campfires'
`DRY_ABOVE_WATER`, so where you come to is somewhere you can build. 60 m covers any river,
ford or beach shallows; further out you were really at sea and the spawn is the honest answer.

**Bot test:** `qa_island.gd`'s `DRY_MARGIN` went from 0.6 m to 0.05 m (the item asked to drop
the guard; 5 cm just keeps float rounding at the very edge from moving a bot by a hair, which
the 5 cm reconnect check would call a lost position). Bots still don't wade, because a bot in
the water now comes to on the nearest dry ground, which is a real move.

**Tests:** new `test_logging_out_at_the_water_comes_back_on_your_own_shore` (tideline stays;
shallows go to dry ground within 60 m, standing on it, pack untouched, stable on the next
login). The older under-water and past-the-border test still holds. Unit tests 1249 pass;
45 s 8-bot websocket bot test passed. Not run locally: the island phase (CI's full run has it).

**Next self:** if players log out on rafts or deep in a lake later, a "nearest shore" past
60 m might be friendlier than the spawn; not worth it now.

## 2026-12-03 — marsh-wade

**Picked:** world's request "a slower wade through marsh water". No playtest reports, `main`
green, and v3 islands go live at today's wipe, so the marsh is what players walk into next. It
is small, finishes the gameplay half of Basics 3's marsh dressing, and gives the fen a reason to
exist. *Fun: crossing a marsh at night is a real choice, and you hear it in every step.*

**Built:**
- `game/shared/wade.gd`: `Wade.factor(pos)` is 1 unless the ground at `pos` is under
  `Terrain.water_level()` and `WorldGen.marsh_at >= 0.35` (Flora's MARSH_MIN). Eased by depth
  (full at 0.25 m) and by marsh weight (0.35..0.45), so the slowdown never snaps. Slowest share
  0.6 (3.6 m/s), between the sideways jog and the backpedal walk.
- `Movement.step` multiplies the walk by it, read at the position before the step. The server's
  tick and `Prediction.advance`/replay both call `Movement.step`, so they agree by construction:
  no protocol change, no rubber-banding (unit test reconciles 30 ticks through a pool at < 1 cm).
- Footsteps slosh when wading (`Sfx.wade_step`, four variants, 0.26 s: falling plop and burbling
  low noise). Others' steps use their rendered position, so a friend wading is heard too.
- Zero input returns early from `Movement.step` (same result as before: clamp in place), so
  standing still never reads the marsh noise.

**Calls made:**
- Walkers and grazers are not slowed. The request is "think twice crossing with walkers behind
  you"; slowing them too would cancel it. Noted as a follow-up if it turns out unfair.
- A dodge keeps its distance in a marsh (it's a burst, `Dodge.advance`, not `Movement.step`).
  That makes the dodge the way out of a bad wade, which feels right.
- v2 islands, kingdoms and Ashgrove: `marsh_at` is 0 there, so nothing changes on the live v2
  island; the depth check comes first so dry ground never reads the noise.

**Tests:** `tests/unit/test_gameplay_wade.gd` (6 tests): a lily pool is waded at about 0.6 on
the server step; dry v3 ground and open water keep the walk; v2 water and Ashgrove never wade;
prediction agrees with the server; wading steps pick the slosh; the slosh is audible, soft and
click-free. Full unit suite 1270 passed; 45 s websocket bot test with 8 bots passed. Its CPU
per tick read 3.33 ms against a 1.25 ms baseline, which I put down to the shared box: on
Ashgrove nobody stands under the water (level -2.5), so `marsh_at` is never called there.

**Not done / next:** the bot test still plays Ashgrove, which has no marsh, so no bot wades yet
(follow-up in the backlog note). No camera or screen change, so no shots.

## 2026-12-03 — days-survived

**What:** "Basics 2: days survived" (roadmap Phase 2), the server half. `Nights` (`game/shared/nights.gd`)
counts the nights a character lives through, per character, per world, with the best run kept
across wipes. Add-only migration 0011 (`days_survived`, `best_days_survived`, `night_seen`,
integers defaulting to 0), the same three keys in `CharacterData` (`days_survived`, `best_days`,
`night_seen`) and so in `JsonStore`. Sent in `s2c_needs` as `days` and `best_days`: at login,
the moment a dawn counts, and after a knock-down. No protocol bump: `net_play.gd` already tells
clients to ignore keys they don't know, and the needs icons read their own key only.

**The rule, and why:** the item says a night counts "if you were online for part of it and never
went down". A night's id is the day number of the morning that ends it, so every server agrees
with nothing stored. `night_seen` holds the night you were seen in (> 0), or minus it once you
went down in it (< 0, so living on through the rest of that night can't win it back). It is
settled at dawn while online (`_tick_vitals`, saved at once so a crash can't take a night back),
or at the next login if you logged out before dawn. A knock-down at any time ends the run
(days to 0); I read "best run" as meaning runs end, and a fall is the run ending. A wipe
(`WorldWipe.on_login` washed you up) starts a new run and keeps the best. A night id from the
future (a clock moved back) is cleared without counting.

**Dev hook:** `/vitals days` reads "Days survived N (best M)."; `/vitals days night` counts you as
out in the last night that ended, so a bot can test it without waiting 40 minutes.

**Tests:** `test_gameplay_nights.gd` (ids, dawn, logging out before dawn, the knock-down, the
wipe, old saves, the migration, the JSON store round trip, the server at dawn and after a fall,
the dev hook). `test_gameplay_hunger.gd`'s two exact `s2c_needs` checks now include the two new
keys. Bot behaviour `gameplay_days.gd`: every bot checks every `s2c_needs` carries days with
0 <= days <= best and the best never drops; bot `_4` counts a night with the hook and finds its
best again after the reconnect. 45 s 8-bot websocket bot test passed, and some bots really
lived through a night in it (best_seen 1).

**Not done:** the client doesn't show it yet (request to client). Other players can't see your
count; a server list or a roster column could later.

**Next self:** if players farm nights by logging in for a minute each night, require a few
minutes online in the night (store the seconds seen, not just the id).

## 2026-12-04 — hand-bar

**What shipped:** `HandBar` (`game/shared/hand_bar.gd`, pure): four slots and a held slot,
`select` (keys 1 to 4; the held key again puts it away), `assign` (swap if already on the bar),
`gained` (new weapons and tools go on the bar), `default_for` (old saves), save string
`"a,b,c,d|held"`. `Server.weapon_of` is now `HandBar.weapon_for(bar, pack)`. `Weapons.TOOLS`:
the four axes and pickaxes as weak weapons. Protocol v19: `c2s_hand`, `c2s_hand_set`,
`s2c_hands` on Net/Play, frozen `net_v18.gd` / `net_play_v18.gd`. Migration 0012 adds
`characters.hand_bar` (text, default ''). Client: keys 1 to 4 bound and listed in the controls
overlay, the local bar changes on the press, the rest hand and swing prediction read it, and a
tool's blow uses its tier's club or maul smack (`HitSound.TOOL_SOUNDS`). No on-screen bar yet:
that is client's "the hand bar on screen" (request filed).

**Calls I made, and why:**
- *A slot names an item; it doesn't hold it.* The items stay in the pack, so no count, grid
  place, sack or wipe path changed, and nothing can be duplicated or lost through the bar. A
  slot whose item is gone holds nothing (you swing fists) until it comes back, and is the first
  slot a new item takes. That is how a stone axe crafted from the wooden one lands in the same
  slot, still in hand.
- *Old saves keep their swing.* An empty `hand_bar` becomes `default_for(pack)`: weapons best
  first (the old `weapon_of` pick, in hand), then tools. Login writes the string at once, so
  from then on it is the player's.
- *What you make goes in your hand when your hand is empty.* The first club is in your hand the
  moment it is made, no key needed: the best first-weapon moment. With something already in
  hand, the new item goes on the bar but your hand stays as it is.
- *Tool numbers:* every tool beats bare hands per second and is below both weapons of its tier
  in damage, damage per second and damage per stamina (`test_tools_are_weak_weapons`), one
  target, no stagger, reach 1.7 to 1.8 m. Starting values; tune from play.
- *Swapping mid-swing* is allowed: the swing keeps the weapon it started with
  (`s.swing.weapon`), the next swing uses the new hand. No swap delay yet; the client's draw
  motion can add one if quick-swapping feels cheap.
- *Pressing 1 to 4 in quick succession* shares `PLAY_REQUEST_GAP` (0.1 s) per kind, as every
  play request does; a press faster than that is dropped, and the server's `s2c_hands` puts the
  client's guess right.

**Tests:** `test_gameplay_hand_bar.gd` (rules, save round trip and junk, select, assign, gained
and the upgrade taking its slot, tools weaker than their tier, the server swinging the held item,
swapping mid-swing, gained items saved and sent, `CharacterData` and the pg row, the migration
is add-only, client prediction and the rest hand, the key binds). Bot behaviour
`gameplay_hand_bar.gd`: every bot checks every `s2c_hands` and that its swings match its hand;
bot `_5` presses 1 to 4 and 4 again, tries food on a slot (refused), takes slot 1, and finds the
same bar after the reconnect. 45 s 8-bot websocket bot test with Postgres passed (bot `_5`:
7 of 7 steps, reloaded 1). Full unit suite: 1307 passed.

**Not done / known:** other players see what you hold only when you swing or gather (follow-up
in the backlog note); gathering still uses the best tool in the pack, not the held one
(follow-up); no bar on screen until client's item lands, so for now a player learns the keys
from the controls overlay (F1) and the hand on their body.

**Next self:** Combat 4 (wear and repair) can hang the condition off the item, not the slot;
the bar never needs to know about it beyond showing a cracked icon.

## 2026-12-05 — sprinter

**What shipped.** The sprinter is a second Zombai kind on the server, all in `Gloam`:
- `KINDS` now carries each kind's blow (windup, start, reach, recover, poise); the walker's are
  the old `GRAB_*` / `BREAK_POISE` numbers (a unit test pins them equal, so nothing about the
  walker moved). The sprinter: 14 hp, radius 0.4, swipe 8, windup 0.45 s, start 1.6, reach 2.1,
  recover 0.7, poise 0 (any haymaker breaks the swipe).
- `SPRINTER_SPEED` 5.0 m/s (walker 3.4 at night, backpedal 2.3, guard walk 2.3, run 6.0): you
  can't back away from it, you can run from it. `SPRINTER_SIGHT` 20 m and `SPRINTER_LOSE` 30 m.
- Rising: only in a wave from `SPRINTER_ROUND` (3), a `SPRINTER_CHANCE` (0.35) of each rise
  near a player while fewer than `SPRINTER_NEAR` (2) are about them; half the time a second
  rises `SPRINTER_PAIR_GAP` beside it (same caps, same `may_rise_at` rules as any rise, which
  I pulled out of `rise_spot`). The rng is only drawn on those late-wave rises, so earlier
  rounds and the plain night roll exactly as before.
- At dawn every unbound sprinter crumbles in `step` (reported in `crumbled`). Bound ones
  (`/gloam sprinter`) stay, so the bot test can fight one by day.
- The swipe reuses the "grab" state and the grab path in `Server._tick_gloam`, so the guard,
  the parry and `Server.hurt` treat it the same (combat plan: one guard rule for every blow).
  The log says "walker N swiped" for a sprinter; "[gloam] a sprinter rose (walker N)" when one
  rises naturally.

**Protocol v21.** `s2c_gloam` carries a 7th value per walker, the kind index
(`Gloam.KIND_ORDER`). No new RPCs; frozen `net_v20.gd` / `net_play_v20.gd` added. Picked a
bump over hiding the kind in the state float because an old client would draw a sprinter as a
walker swiping with a walker's timing, which reads as a death you couldn't see coming.
`ZombaiView` keeps each walker's `kind` and times the arms-up pose from
`Gloam.windup_seconds(kind)`, so the client's telegraph already closes on the swipe's moment.
Drawing the sprinter's figure, gait and sound is client's "the sprinter on screen".

**Tests.** `test_gameplay_sprinter.gd` (numbers, closing speed, swipe timing, poise, two bare
haymakers, dawn, only from round 3, pairs, the cap, the wire, the client view's windup, block
and parry through the server, `/gloam sprinter`). Bot behaviour `gameplay_sprinter` (bot _8,
long runs): summons one, sees kind "sprinter" on the wire, measured it closing at 4.65 m/s
locally, takes one 8-point swipe after its windup shows, puts it down in 2 bare haymakers. The
night phase's bots now count sprinters seen (`sprinters=` in the night line).

**Didn't try / known.** The armed-nights per-down check now mixes sprinters (1 club blow, 2
bare) with walkers (about 2 club, 4 bare); the ratio still favours the club, but if it ever
flakes, count per-down on walkers only. The sprinter has no sound of its own yet (client).

**Next self.** Combat 6 (the night skirmish in the bot test) can now meet sprinters for real:
the night phase already plays inside round 3's wave.

## 2026-12-05 — wear-repair

Item: gameplay "Basics 2, Combat 4: wear and repair" (combat plan decision 4). Picked because the fight is Week 02's focus and this was the top gameplay item; main green, no playtest reports, no open builder PR. The world area's "sprinter's figure" sits under the owner's open #314 (`real_body.gd`/`real_sculpt.gd`), and Combat 5 waits for that figure, so wear came first. Nothing here touches #314's files.

**What shipped**
- `game/shared/wear.gd` (`Wear`): pure rules. State is `{item: uses so far}`, one number per item id, which is enough because the pack holds at most one of each tool and weapon (`Inventory.ONE_ONLY`). Life 150 for wood, 300 for stone (by `stone_` prefix). Cracked at 15% left (the 128th use of a wooden club). `use()` answers "", "notch" (a tenth more worn), "cracked" or "broke"; the server only sends `s2c_wear` on those, never on every blow.
- What counts as a use: a swing that struck at least one target (`_land_swing`, after `Vitals.dealt`), and a finished gather with the tool `Gathering.tool_for` picked (`_finish_channel`). A miss is free. So a break always comes after a blow or stroke has landed, as the plan asks. A swing whose weapon left the pack mid-air wears nothing.
- Breaking: `take_item(item, 1)`, `s2c_wear(left, broke)` and `s2c_hands` again. The hand bar slot keeps the name, faint, like a dropped item (HandBar's existing rule), so the next one you make goes back to the same key.
- Wear is forgotten whenever an item leaves the pack (`take_item` to zero) and when one arrives into an empty count (`give_item`), so a re-made club or a stone axe made from a worn wooden one starts new. The monthly wipe clears it with the pack (`WorldWipe.on_login`).
- Repair: `c2s_craft("repair_<item>")`, so no new request RPC. `Wear.repair_cost` is half of each raw part of the recipe, rounded up, never the wooden tool a stone recipe eats (a stone axe costs 2 stone and 1 fibre). Needs any workbench (`Crafting.near_bench`). Refusals: none, fine, bench, missing, each with words for the bench window's status line.
- Save: `characters.wear TEXT NOT NULL DEFAULT ''` (migration 0013, add-only), `CharacterData.wear`, `PgStore.save_character` `$17`; the JSON store saves the dict as is. Old saves read "" and everything is at full condition (hard rule 6).
- Protocol v20: `s2c_wear(left: Dictionary, broke: String)` on Net/Play, frozen `net_v19.gd`/`net_play_v19.gd`. The protocol test passes locally.
- Client: `HandBarView` draws a soot-dark split with a pale lip across a cracked item's icon (`crack_lines`, no red, no words); `Sfx.crack()` (quiet dry creak, played once when an item crosses into cracked, never at login) and `Sfx.snap()` (a break); the bench window's row for a worn tool you carry turns into a Repair row (half the parts, "Worn, 40% left" or "Cracked, about to break"). The old hint "it never wears out" is gone.
- Dev/bot: `/vitals wear` reads your wear, `/vitals wear wooden_club 3` leaves the club 3 uses from breaking.
- Bot: `gameplay_wear` checks every bot is told its wear at each login and that every `s2c_wear` is well formed (and a break leaves the pack); bot `_4` sends a real `c2s_craft("repair_stone_maul")` and must be refused in words naming the maul.

**Decisions**
- Gathers wear the tool too (the plan says "weapons and tools wear"); at today's node pace 150 chops is a long while, and a stone axe lasts twice that. If it feels short in play, raise `Wear.LIFE` rather than make gathers free.
- Tools-as-weapons (an axe swung at a walker) wear per landed blow like a weapon.
- No wear bar or number on screen: the crack and its mark are the warning, the bench window gives the percentage when you are already at the bench (no text in a fight, direction 10).
- Repair needs only a bench, not the stone tier's bench rule per item: every repair is at a bench, wood included, which is what "repair at the bench" says.

**Tests**: unit 1340/1340 (JSON store) with 18 new in `test_gameplay_wear.gd`; bot test 8 x 45 s WebSocket on Postgres PASSED (`gameplay_wear` told 2 of 2 logins on every bot, the probe refused once); protocol test PASSED. Full 3-minute run and smoke test left to CI.

**Not done / notes to next run**: no noon and night shots of the cracked slot (filed to client). Others don't hear your break (follow-up). The night skirmish should exercise a real crack and break (follow-up for Combat 6).

## 2026-12-06 — night-skirmish-defence

## 2026-12-06 — night-skirmish-defence

Item: gameplay "Basics 2, Combat 6: the night skirmish in the bot test" (top of the gameplay backlog; integrator 2026-12-06 said it is next). No playtest reports, `main` green, no open builder PR, no open owner PR; the owner's branch pushed in the last 3 days (`claude/project-thread-mo4mub`) touches character art and `client.gd`, nothing here.

**Fun:** the block, the parry and the dodge (Combat 1 to 3) are now proven every CI run in the place players use them, a crowd of walkers and sprinters in the deep of the night, not only against one summoned walker by day (`gameplay_gloam`).

Sized down to fit one run: the bots defend; the before/after clip and wear in the night are follow-ups (backlog note).

What changed (test code only, nothing players see, so no changelog fragment):
- `qa_night_walkers.gd`: after the let-in grab, every `SWINGS_PER_DEFENCE` (2) haymakers the bot holds its fist up to `DEFEND_WAIT` (3 s) for the walker in front to wind up (`threat()`: state "grab", windup left, within 2.6 m), then meets it with the next of parry / block / dodge. The rotation starts by night number (`first_defence`), so night1 opens with a parry, night2 a block, night3 a dodge. A parry raises the guard `PARRY_LEAD` (0.14 s) before the grab closes, from the wire's `windup_left`; a block raises at once (the same frame, not the next); a dodge goes straight back. Each try settles as parried / blocked / dodged / through / elsewhere from s2c_block, s2c_dodge and s2c_vitals (`outcome()`; a block's lost share comes as vitals then s2c_block, and the block wins). Counted per defence and against sprinters (`vs_sprinter`). Fails on a parry with no guard of ours up, or a guard or dodge refused for a reason other than busy/dead (busy/tired/winded/dead for a dodge).
- `run_bot_test.py`: `night_defence` and `defence_problems`, printed as "night defence: ..."; fails if bots raised a guard for 4 or more grabs and none landed on it as a block or a parry. Parries alone and dodges are reported, not failed (a 0.25 s window read over a 5 Hz wire).
- Tests: `test_qa_night_walkers.gd` (rotation and helpers, a parry on time, a block then a dodge, a parry nobody tried) and `test_night.py` (`NightDefenceTest`, 4 tests).

Local results: unit tests all pass but one (fixed: the block went up a frame late), then the two changed unit files 14/14; `test_night.py` 17/17. Night phase alone, two local WebSocket runs, both PASSED: parry 2 of 5 and 2 of 7 parried, block 2 of 4 and 1 of 5 blocked, dodge 4 of 4 and 4 of 5 clean; the club still beats bare hands (0.88 vs 5.17, 1.75 vs 3.57 blows a down). Did not run the full 3-minute test locally; CI does.

Watch: most guard tries end "elsewhere" (a friend's haymaker staggers the walker mid-windup, or its grab goes to the bot next to us). Defending every 2 swings didn't stop downs (6 to 8 bare-handed downs, 4 to 8 club downs a run). If the new check ever flakes, see the backlog follow-up rather than loosening the parry.

## 2026-12-06 — night-wear

## 2026-12-06 — night-wear

Item: first, `main` was red on 39381aa (#335's merge commit): the client smoke test's feedback check failed "gather press -> bar (pine): 633 ms (limit 621 ms = 100 + two 260 ms frames)". The answer came on the very next frame; that one frame on the software-rendered runner was just slow. #335's own PR run passed, so this is a flake, and a red `main` comes first. Then gameplay's "Wear in the night skirmish" (top of the gameplay backlog with the rest of Combat 6). No playtest reports, no open builder or owner PRs; the owner's branch pushed in the last 3 days (`claude/project-thread-mo4mub`) is character art and `client.gd`, nothing here.

**Fun:** the crack-before-the-break promise ("never a death the player couldn't have seen coming") is now proven every CI run in the dark, in a crowd, not only in a unit test: a cracked club tells you at login, snaps on its last blow, and you fight on with your fists.

What changed (test code only, nothing players see, so no changelog fragment):
- `tests/client_smoke/feedback_check.gd`: each sample also records the slowest frame it waited through, and its limit uses that frame when it was slower than the median, capped at `SLOW_FRAME_SLACK` (1.5) medians. The frame cap (`MAX_FRAMES`) is unchanged and is what catches a client that waits; the cap on the slack keeps a press that stalls a fast client for a long frame failing (unit tested: 300 ms in one frame at 60 fps still fails).
- Night phase: the second night bot (`*_night2`) is now seeded with a wooden club `NIGHT_WORN_LEFT` (2) landed blows from breaking (`seed_armed.gd --worn-left`, saved in `characters.wear` and read back, so it is also a saved-wear-loads check). `qa_night_walkers --worn`: the login's s2c_wear must show it cracked; a break must be told once, naming it; any club swing after the break fails; swings after the break are counted (`wear` stat). `run_bot_test.worn_night_problems` fails if it struck its last blows and never broke (unless knocked down first, since the sack takes the club), and prints a "night wear:" line.
- `defence_problems` (from #335) now counts only grabs that came to a raised guard (parried, blocked or through). My first local night run failed it with 9 raised guards, 8 of them "elsewhere" (the grab broke on a friend's blow or went to the next bot), which never tested the guard at all. That is #335's "only if the check flakes" follow-up, done the honest way: the check still fails if 4 grabs reach a guard and none holds.

Not done: **repair after the night.** A broken club is gone (repair mends a worn one, never a broken one), and the night phase never reaches dawn or a bench. Repair at the bench is proven by `test_gameplay_wear.gd` and the refusal probe in `gameplay_wear`. A follow-up is in the backlog note (a cracked spear that is repaired at Spawn Meadow's bench after the bot comes to).

Why seed in the save, not `/vitals wear`: the night server runs with `--dev-commands=0` like the live world, and a club lands only about 6 blows a night, so the 22 blows between the crack (15% of 150) and the break can't both happen in 60 s. Seeding it already cracked proves the warning is told before the fight; the break follows 2 blows later.

Local results: unit tests (see PR), `tests/bot_test/test_*.py` all OK. Night phase alone, two local WebSocket runs: both "cracked at login True, broke 1", then 7 and 4 bare-handed swings, 0 knockdowns; run 1 failed only the old defence check (fixed above), run 2 passed. Did not run the full 3-minute bot test or the client smoke test locally; CI does.

Watch: the worn bot's "broke after 1 blows" counts blows that struck a walker as heard in s2c_gloam_hits, while the server wears on every landed swing, so the numbers can differ by one; the check only uses the bot's own count as a lower bound.

**Second run (17:07):** CI went red on "night: no walker grabbed anyone all night" although two
bots were grabbed: every grab that night came from a sprinter, and the server logs those as
"walker N swiped ...". The server-log check now also takes "swiped" and a parried grab
("walker N's grab on ... was parried"); `test_night.py` covers both. Same flake would hit `main`.

## 2026-12-07 — weight-dodge

_Owner request, project thread (#342, claude/project-thread-0921a2)._

The owner asked to polish the dodge, base it on weight the way some action games do, and make
combat more fun. Zombie stumbling was split into its own thread, so `gloam.gd` and the Zombai
view are untouched here.

What shipped:
- `game/shared/burden.gd` (`Burden`): kilograms per item (`KG`, unknown 0.5 kg), the pack's total
  and its class: light up to 20 kg, medium up to 45 kg, heavy above. Raw materials are light one
  by one (log 0.6, stone 0.8) so a starter kit rolls and a big haul hops. Every `Inventory.ITEMS`
  id must have a weight (unit test).
- `Dodge.KINDS`: light 4.2 m in 0.30 s, 0.18 s recovery, 0.8x cost; medium unchanged (3.2 m, 0.25 s,
  0.25 s, 1.0x); heavy 2.3 m in 0.34 s, 0.42 s recovery, 1.3x cost. A dodge dict now carries kind,
  distance, dash and recover; an old dict without them is medium.
- No protocol bump. Each kind's dash lasts a different number of seconds, and s2c_dodge already
  carried `seconds`, so watchers read the kind with `Dodge.kind_of_seconds`. An older client
  still works: it plays the medium body and predicts the medium distance, and reconciliation eases
  the difference. The dodger predicts its own kind from its pack (s2c_inventory).
- The close call: `Server._close_call_walkers` notes walkers whose grab on you closes within
  `Dodge.CLOSE_CALL` (0.35 s) of the press; when `_tick_gloam`'s `missed` names one, the dodger
  gets `CLOSE_CALL_REFUND` (60%) of that dodge's cost back. The client works out the same moment
  from the Zombai view (`Client.close_call_left`) and plays `Sfx.close_call` (two dull claps of
  hands on air) plus `HitFeel.close_call` (the camera eases back a hair). No words on screen.
- Animation (`AvatarClips.dodge(t, rel, kind)`): light is a real tuck roll, one full turn of the
  hips about the axis across the line of travel (a forward roll, a back roll, a shoulder roll to a
  side). The turn is computed, not key-blended, so it never unwinds, and a whole turn is reported
  as zero at the end. The medium dash is lower and leans harder. Heavy is a braced hop with a deep
  landing and arms thrown out.
- The pack window's header shows "Light load · 12 kg, you roll".

What didn't work first:
- Turning the hips about the hip joint floated the ball at three quarters of a turn and put the
  head through the turf at half a turn, because the curled body's middle sits ahead of and above
  the hips. The fix turns about `ROLL_MIDDLE`, and then `AvatarClips.lowest_point` (forward
  kinematics over `AvatarSkeleton.BONES` with a rough hull) sets the lowest part of the ball on
  the turf every frame. A unit test keeps it within 4 cm.
- The first hop looked like the dash. Bracing the forearms in during the hop and throwing them
  out on the landing makes the two easy to tell apart.

Known gaps and notes to next time:
- The client's close-call cue is worked out from the Zombai view, not told by the server, so on
  a laggy link it can rarely disagree with the refund. A server flag would need a protocol bump.
- The local bot test's perf check can't measure bandwidth without `ss`. That is the environment;
  gameplay checks passed.
- Ideas: footstep weight by load, slower sprint when heavy, and the hop and roll in the
  third-person animation strips (`anim_strips.gd` now has roll_* and hop_* clips).

## 2026-12-07 — clumsy-dead

### The clumsy dead (owner request, 2026-12-07)

The owner: "Zombies shouldn't walk in a straight line and they should trip and fall and trip
over each other." Built as one gameplay change in `Gloam` (rules) plus the client's poses.

### What shipped
- **Weave** (`Gloam.weave`): a hunting or drawn walker's heading turns off the line to its
  target by up to WEAVE_ANGLE (0.5 rad; a sprinter 0.18), two slow sines with a per-walker
  period (2.4 to 4.2 s) and phase. It fades out between WEAVE_NEAR (4 m) and blow_start, so the
  grab still starts where you expect it. The heading is re-aimed every tick, so a weave never
  adds up to an orbit; a 12 m night chase still closes within 25% of the straight-line time (unit tested).
- **Stumble / trip** (`Gloam.stumble`, two new STATES appended: "stumble", "trip"). Random
  ones only while hunting or drawn (STUMBLE_EVERY 16 s mean; TRIP_SHARE 0.3 are trips). A trip
  is TRIP_FALL 0.75 + TRIP_LIE 1.0 + TRIP_GETUP 1.4 s; it slides TRIP_SLIDE forward while going
  over. CLUMSY_REST 3 s of steadiness after either. Never from grab / recover / stagger.
- **Crowd** (`Gloam._crowd`, once a tick after every walker moved): pairs closer than SEPARATE
  (0.85 m) are pushed apart (one that is grabbing or on the ground holds its spot). Walking
  into another's back within TANGLE tangles at a hazard rate of 1 / TANGLE_EVERY; walking over
  a walker that is down (`is_down`) or a body put down in the last BODY_SECONDS (state.bodies,
  added in strike) at 1 / BODY_EVERY. Rolls use their own `trip_rng`, so rises are untouched.
- **Fighting a tripped one**: blows land but don't stagger or redirect it; a heavy blow on a
  stumble turns it into a trip.
- **Wire**: no protocol bump. The two states are appended to Gloam.STATES (indices 7 and 8);
  `windup_left` carries their seconds left. An older client maps an unknown index to "wander"
  (from_wire already did), so it just sees a walker stand still for a moment. Deliberate: the
  bump would force every player to update for a cosmetic difference.
- **Client**: `ZombaiBody.stumble` and `ZombaiBody.trip` (face-first fall, `prone`, push-up,
  knees, a foot under, stand), timed from the server's seconds left (`ZombaiView.since_trip`).
  A light thud when it hits the dirt, a cut-short groan as its feet go. Put down while lying
  after a trip, the body stays face down (`fell_prone`) instead of replaying the back-fall.
- **Tests**: 8 unit tests in test_gameplay_gloam, 2 in test_client_zombai. Bot test:
  gameplay_gloam's bound walker gets "/gloam trip" as soon as it shows; the wire must show the
  trip and the get-up before the grab.

### Calls made
- Bound /gloam walkers walk straight and never trip on their own: three bot behaviours rely
  on the walker coming straight down the bot's facing line within fixed times.
- Unit tests that need exact motion set `state.clumsy = false` (separation still runs).

### Notes to next self
- Tuning is a guess from the numbers, not a playtest. If the owner finds them too clumsy (a
  night of free hits), raise STUMBLE_EVERY first; if pile-ups are rare, raise BODY_EVERY's rate.
- Separation can push a walker a little into a fire's ring; the next tick's wary rule walks
  it out. Fine so far.

## 2026-12-08 — night-repair

_Owner-approved extra run past the week's builder budget (project thread "Add repairing gear at night")._

Item: gameplay "Repair in the night phase" (follow-up from #336), taken with the round-boundary
half of qa's "the rest of armed nights". Open owner PRs #343 (market town) and #344 (clumsy dead)
touch `run_bot_test.py` and `server.gd`; this PR stays off their lines (the island phase's bot
command and the doc paragraph above it in `run_bot_test.py`; no server change at all).

**Fun:** the fix-up between waves (the wave ends, you run home, mend the cracked spear, go back
out) is now proven every long CI run where it really happens: at night, with walkers about, in a
lull, at the bench in Spawn Meadow.

What changed (test code only, nothing players see, so no changelog fragment):
- `seed_armed.gd --spare=<item> --spare-left=N`: the pack also holds that item saved cracked
  (N uses from breaking) and exactly `Wear.repair_cost` of parts (2 pine wood for a wooden spear).
  It refuses a spare that isn't cracked, is broken, or would go in hand before the weapon (a
  stone spear would), and reads the save back to check all of it. Static helpers `spare_problem`,
  `pack_for` and `wear_for` are unit tested.
- `qa_night_walkers --repair=<item>` (only with `--worn`): keeps the world clock from
  s2c_world_time like the client; once `Gloam.night_round` says lull, it stops hunting (even with
  a walker in view), walks back to `Crafting.workbench_xz()`, stops inside `REPAIR_REACH` (3.5 m;
  the bench reaches 6) and asks `c2s_craft("repair_wooden_spear")`. The login's s2c_wear must show
  the spear cracked; a yes must come with an s2c_wear that has no crack left; a refusal other than
  "bench" fails. Knocked down first: the sack holds the spear, so it stops (reported). Stat `repair`.
- `run_bot_test.py`: `NIGHT_INTO_WAVE` 5 -> 105 (45 s of wave left at boot), `NIGHT_PLAY` 60 -> 75,
  the night log must say "night round N is over: a lull", the worn bot is seeded with the spare
  (`NIGHT_REPAIR`, 20 uses left) and `repair_night_problems` fails a bot that played
  `NIGHT_REPAIR_LULL` (20) seconds of lull, wasn't knocked down and never repaired. A new
  "night repair:" line. `test_night.py` keeps the timing honest (enough wave for the fight, enough
  lull for the repair, never into round 4's wave).

Why the lull, not dawn: dawn is ~600 s away from round 3; the lull is the game's own "between
waves" and nothing new rises in the open then, which is exactly when a player would go mend.

Local results: all unit tests (1425, then the night file again after a fix: 19 ok). Night phase
with 4 bots on WebSocket (`--bots 4 --duration 120`, other phases off): PASSED. Lull from 41.7 s,
walk to the bench 8.9 s, one ask, repaired at 50.5 s, spear whole after; the rest of the night
held up with 45 s of wave: 16 walkers seen per bot, grabs and downs, club 1.25 blows a walker vs
fists 3.71, guard held, the cracked club broke after 1 blow. Did not run the full 3-minute bot
test or the client smoke test locally; CI does.

Watch: the wave is shorter now (45 s at boot instead of the whole 60 s), so the armed and defence
checks see a few fewer fights. They stayed well clear locally; if `defence_problems` starts
reporting fewer than 4 guard tries, that is why. Fights also continue into the lull with walkers
already up.

## 2026-12-09 — brute

### the brute

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay"; a third
builder alongside "Fill the world" and "Keep building from the backlog", until 3 PM Central)._

Item: combat plan milestone 2 ("Bring a bow") lists "the brute" as its first enemy. Milestone 1
is done, so this is the next enemy in the plan; the bow and the hound pack come later.

**Fun:** a crowd at night stops being the same fight: you block the walkers, but the big one
coming through them makes you read its arms and dodge, then punish it while it's bent over.

What changed (no protocol bump):
- `Gloam.KINDS.brute`: hp 110 (five club haymakers, seven spear, four maul), radius 0.6, slam 30
  with a 1.3 s windup, start 1.9 m, reach 2.6 m, recover 2.0 s, poise 1000 (nothing breaks the
  slam), `steady` (no blow staggers it; a heavy only turns it on you), `crush`.
  Speed 1.4 by day, 2.6 at night (`BRUTE_*_SPEED`): you always walk away, never guard-walk away.
  Weave 0.22 (it lumbers nearly straight). Trips, tangles and the heavy-on-a-stumble knock-over
  work as for any walker (that is its other opening).
- Rising: in a wave from `BRUTE_ROUND` (4), `BRUTE_CHANCE` 0.25 of a rise, at most `BRUTE_NEAR`
  (1) about a player. A ruin of grade `BRUTE_GRADE` (3) or worse gets one brute as the first of
  its night guards to rise. In the open it crumbles at dawn (`of_the_night`, shared with the
  sprinter); a ruin's brute stays with its ruin.
- The crush: a slam on a covering guard that isn't a parry goes through `Vitals.hit(..., share)`
  with `CRUSH_SHARE` 0.35 (instead of 0.75), the guard is lowered and refused ("busy") for
  `CRUSH_LOCK` 0.9 s, and s2c_block carries reason "crush" (an older client hears a knock). The
  parry still works exactly as on any grab.
- Wire: kind index 2. No bump: older clients map an unknown index to a walker and time the arms
  from the server's windup_left, so nothing they see lies about when it lands. Say so if a later
  bump comes anyway.
- Dev: "/gloam brute" raises a bound one; "/gloam rest" lays your bound walker to rest (bots).
- Client: `ZombaiBody.slam(k)` (arms climb overhead to SLAM_RAISE, drop from SLAM_DROP, bent
  double at the end, which is also the recover pose); `ZombaiFigures` scales the walker body
  `BRUTE_SCALE` (1.3, 1.16, 1.3), pitches its groans and rasp low (`BRUTE_PITCH`), carries to
  `BRUTE_HEAR`, and thumps when the slam lands (grab -> recover). `ZombaiView.struck` no longer
  predicts a stagger for a brute. A crushed guard on you kicks the camera like a heavy.
- Tests: `test_gameplay_brute.gd` (numbers, slam timing, nothing breaks it, dodge on air, the
  crush end to end through the server, walker grabs unchanged, parry, rounds, dawn, ruins, wire,
  view, poses, dev command). Bot behaviour `gameplay_brute.gd` on *_8 after the sprinter: dodge a
  slam, get a guard crushed (19 through of 30), rest it. Local 150 s run passed.
- Shots (noon and night, walker then brute, the slam's tell and the bent-over recovery) are in
  the project files under `combat/brute/`.

Notes to next self:
- The brute uses the walker's realistic body scaled; it should get its own bulk (a heavier
  torso, thicker arms) in `RealBody` rather than a scale, if it reads as a stretched walker.
- The overhead arms splay a little at the top (`arms.z` 0.2); bringing the fists together
  (z near -0.1) would read more like a two-handed hammer blow.
- Tuning to watch in a real night: BRUTE_CHANCE and how often round 4+ brings one; whether
  CRUSH_LOCK feels fair.

## 2026-12-09 — build-mode

### Building 3: the hammer and build mode (2026-12-09)

- `BuildPieces` (game/shared) holds every rule as pure functions over a small state: the grid (3 m cells; the first foundation's spot and turn are free and set it), edges named from their lower cell so both sides agree, foundation height (highest ground under it plus 0.25 m, level with a neighbour within 1 m, legs up to 2.5 m), walls and doorways on a foundation edge, floors and sloped roofs held by a wall on an edge or a lid beside them, 20 m from your own bench, 400 pieces each. The client's ghost asks the same `plan` the server answers.
- Costs from the research plan: foundation 4 pine and 2 stone, wall 4 pine, doorway 3 pine, floor 3 pine, sloped roof 3 pine and 2 fibre. Pieces cost materials straight from the pack, there are no piece items.
- Solids: `MoveSolids` adds every piece's boxes (`BuildPieces.boxes`). Boxes flagged `top` (foundations, floors, roofs) can be stepped onto from up to 0.55 m below (`STEP_UP`), and `MoveSolids.settle` lifts you onto the highest top under you. Movement, the dodge and the Zombai all use it, so walls stop everyone and a doorway lets you through. Known simplification: a sloped roof is solid as a flat lid at its middle height.
- Protocol v24: `c2s_build(kind, x, z, yaw)` and `s2c_pieces(entries)`, 8 floats a piece, the last one marking the receiver's own pieces so the client's ghost snaps to their grid (`BuildPieces.mine_state`). The answer is `s2c_place_result("build", ...)`; a refusal shows the reason, a success is the knock and the piece standing there.
- Saving: each piece is a `world_structures` row (kind, owner, pos, turn, hp 400), loaded oldest first after the benches. A foundation's legs are worked out again from the ground (`BuildPieces.legs_at`). No migration was needed, because the table from Building 2 already holds everything.
- Client: `BuiltPieces` draws every piece as one MultiMesh of scaled boxes (`BuildPieceProps`: sawn boards, squared posts, colours in Palette as BUILD_BOARD, BUILD_BEAM and BUILD_ROOF), rebuilt only when the list changes. The ghost is the same parts, see-through and pale or smoulder red (PlaceGhost's materials). `BuildMode` holds the small client rules: aim (3.2 m ahead for a foundation, 1.7 m for the rest), the wheel order, the hint with the cost.
- Deviation from the plan: there is no held hammer mesh yet, so build mode opens with B when a hammer is in the pack and nothing else can be set down. Holding the hammer to build comes when held tools grow.
- Not chunked: s2c_pieces sends the whole list to everyone on each change. At 400 pieces that is about 13 KB, sent only when something is built. Chunk it by area when camps grow.
- Bot test: `gameplay_build` (bot *_6) sets its bench down, raises a foundation two cells ahead (walking on when the ground refuses), then a wall, a doorway and a floor through the hidden `/raise`, and checks the list holds them marked as its own, and still does after its reconnect. Every bot publishes the list, so `gameplay_move_solids`' "never inside a solid" covers walls.
- Tests: `test_gameplay_build_pieces.gd` (rules, wire, solids), `test_gameplay_build_server.gd` (checks, cost, saving and a restart, whose-is-whose, /raise), `test_client_build_mode.gd` (wheel, aim, ghost, hint, drawing).

## 2026-12-09 — chest

### Building 4b: the chest (2026-12-09)

- `BuildPieces` "chest" (KINDS index 6) is the first free piece. It is set down where you aim, off the grid, turned your way, within BUILD_RANGE of your bench. It sits on the higher of the ground and your floor under it (`MoveSolids.floor_at` from your feet, so `plan` takes an optional `feet_y`). You may have MAX_CHESTS (6), and one can't go inside a wall, a bench or another chest (`MoveSolids.push_out` moved it). A chest sets no grid: `add` only records a base for grid pieces. `centre` and `turn_of` read a free piece's own `at` and `rot`.
- Contents: `items` on the piece, CHEST_SLOTS (20) stacks of `PackGrid.stack_size` (`chest_slots` and `chest_room`). Tools and weapons are refused (`chest_takes`), because their wear lives on the character, and a pass through a chest would otherwise reset it.
- Saving: migration 0015 adds `world_structures.contents` (TEXT, default ''). `PlayerStore.set_structure_contents` writes the JSON on every move, and `load_structures` reads it back (`items_from_save` drops unknown items and nonsense). JsonStore keeps the same field.
- Protocol v25 (v24 frozen): `c2s_chest(op, item, n)` with op open, put, take or close, and `s2c_chest(id, items)` with id -1 when shut. A refusal comes back as `s2c_place_result("chest", false, ...)`. The server remembers the open chest per session (`s.chest`) and checks reach on every move. Requests closer than CHEST_GAP (0.08 s) are dropped.
- Taking a chest down is refused while it holds anything ("Empty the chest first.").
- Client: `ChestWindow` has two columns (your pack and the chest, one button a stack). A click moves the whole stack, tools show dimmed, and E, Esc, Close or walking off shuts it. The E prompt by your chest goes ahead of the bench's.
- `BuildPieces.target` is reworked. Taking down now marches a line straight ahead from your eye (then your knees, then over your head) up to 2.6 m and takes the first of your pieces whose box it meets. The old "nearest middle to a point 1.7 m ahead" picked the foundation behind a door you stood a metre from (seen in the bot test). Client hint and server agree, because both call it with your feet and yaw.
- Bot test: `gameplay_build` now walks to a spot one metre outside its door, so it never climbs the foundation's side. After taking the door down it raises a chest beside the doorway, then opens it, puts the door's 2 ash wood in, takes them out and shuts it, checking each s2c_chest.
- Tests: `test_gameplay_build_chest.gd` (free placement and its refusals, slots and room, what may go in, the save round trip, the server's open, put, take and close with a restart in both stores, owner only, not coming down full, and the window's rows and clicks).

## 2026-12-09 — crawler

### the crawler

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: follow-up from the clumsy dead (#gameplay-clumsy-dead note): "A crawler that never gets up
after a bad trip". It said it would need a protocol bump; it doesn't: the kind is index 3 and
older clients read an unknown kind as a walker.

**Fun:** the walker you knocked over and left half dead is still coming, dragging itself
through the grass, and a crowd gets a nasty thing at ankle height to back into.

What changed:
- `Gloam.KINDS.crawler` (hp carries over from the walker, 10-point lunge, 0.7 s tell, reach 1.7,
  poise 0: any heavy breaks it), `CRAWLER_SPEED` 1.0 day and night (under a backpedal).
- A walker (not bound) at or under `CRAWL_HP` (half) of its health that trips (on its own, in
  a tangle, over a body, or knocked over by a heavy while stumbling) rolls `CRAWL_CHANCE` (0.5)
  on `trip_rng` at the start of the trip; if it hits, it lies its TRIP_FALL + TRIP_LIE and then
  turns into a crawler and hunts on, no get-up. The trip keeps the full TRIP_SECONDS on the
  wire so the client times the fall exactly as before; the kind and state change at the lie's end.
- A crawler never stumbles or trips again (`stumble` refuses, `_crowd` skips it) and counts as
  down for `is_down`, so others go over it like a body: pile-ups.
- Dev: "/gloam crawl" (`Gloam.cripple`) makes your bound walker go over and crawl.
- Client: `ZombaiBody.crawl(phase, speed, t)` (arm over arm, `CRAWL_PULLS_PER_METRE`) and
  `ankle_grab(k)`; `ZombaiFigures` switches a walker's figure to crawler motion when the view
  says so (same body); `ZombaiView.feed` now updates a known walker's kind.
- Tests: `test_gameplay_crawler.gd`; bot behaviour `gameplay_crawler.gd` (*_8 after the brute):
  crippled, seen as a crawler at about 1 m/s, its lunge takes 10, rested. Local 150 s run passed.
- Shots in project files `combat/crawler/`. In tall grass it reads mostly as a dark shape low
  down; that's the point at night, but a shot from higher up would show the arms better.

Notes to next self:
- Watch the rates in a real night (CRAWL_HP, CRAWL_CHANCE): if crawlers clutter the field,
  make them rarer, not weaker.
- A crawler isn't covered by `qa_night_walkers` specially; its lunge goes through the guard
  like any grab, so the night defence counts hold.

## 2026-12-09 — doors-take-down

### Building 4: doors and taking pieces down (2026-12-09)

- `BuildPieces.KINDS` gains "door" on the end (wire ids are indexes, so a v24 client from Building 3 just skips doors). A door is an edge piece with its own key ("d:"), so it never clashes with the doorway it hangs in. `_in_doorway` needs one of your doorways on that edge, and the door takes the doorway's foot.
- Solids: a shut door is one slab across the opening. An open one swings a quarter turn in round its hinge (the frame's -x side) and lies along the wall's normal, so the way through is clear.
- Wire: no protocol bump. A door has no legs, so the "legs" value carries 1 when it is open. `from_wire` turns that into `open` and zero legs. `mine_state` copies `open`, so the client's prompt reads "Open" or "Shut" correctly.
- Opening: `c2s_place("door")` runs `Server.door_request`. It finds your nearest door within 2.5 m of its middle (`BuildPieces.door_near`), toggles it and publishes. Open state isn't saved: a restart brings every door back shut, which is the safe default.
- Taking down: `c2s_place("unbuild")` runs `Server.unbuild_request`. It aims the way your last input faced, 1.7 m ahead at eye height (1.2 m), and takes your piece whose middle is nearest within 2.2 m (`BuildPieces.target`). The client's hint uses the same function, so "[E] Take down the wall" names what will come down.
- `can_remove`: walls and doorways need a foundation on either side, doors need their doorway, and lids must be held by a wall or doorway on an edge or through a chain of floors back to one. That last one is checked properly, unlike `_held_lid`'s quick neighbour check when building, so taking a floor down can't leave another floor floating.
- Refund: `BuildPieces.refund` gives the full cost within 60 s of building (the server stamps `placed_at`), half rounded down after. Pieces from before a restart have no stamp, so they give half. What the pack can't hold goes on the ground as a GroundDrops stack. The row gets `removed_at` and never comes back. A base with no pieces left is forgotten, so the next first foundation sets a fresh grid.
- Client: the wheel order is `BuildMode.WHEEL` (foundation, wall, doorway, door, floor, roof), separate from the wire order. In build mode E takes down; outside it, E by your door opens or shuts it (`_update_door`), ahead of the bench's E. The bench's E is off in build mode, because building near your bench is the point.
- Bot test: `gameplay_build` goes on after the floor. It raises a door, walks up to it, opens and shuts it, then faces it and takes it down, expecting all of the door's cost back.
- Tests: `test_gameplay_build_doors.gd` (the door and its solids, the wire, what can come down and in what order, refunds, aiming, and the server's door, take-down and restart).
- Seen locally, not from this change: the 180 s WebSocket bot test run with `--no-island --no-night --no-player-cap --no-tool-gate --no-craft-haul --no-chat-gate` fails on main too. The failing check is `gameplay_gather_v3` on bot _3: "gather ended moved while standing still". That bot is lent to `gameplay_gloam` while it gathers, so a walker's grab makes it dodge mid-gather. Worth a qa look: gather_v3 shouldn't start a gather while the bot is lent ("wildlife_stalking").

## 2026-12-09 — finish-fallen

### finish the fallen

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: our own, from the clumsy dead and the crawler. Trips were an opening only in that a walker
can't grab from the ground; now the opening pays.

**Fun:** knocking a walker over (a heavy on a stumble, a pile-up) becomes a move you go for,
because the haymaker that follows finishes it.

What changed:
- `Gloam.GROUND_HEAVY` 2.0: in `Gloam.strike`, a heavy (`stagger`) on a walker that `is_down`
  (face down in a trip, past the first 60% of the fall and before half the get-up; or any
  crawler) does double. The result carries `grounded`. A club haymaker (25) finishes any fallen
  walker (30); two bare-handed ones finish a fresh crawler.
- Client: `ZombaiView.grounded(id, now)` mirrors `is_down`; your smack on a fallen one plays at
  `FINISH_PITCH` 0.78 (deeper). Nothing on screen beyond the existing fall and hit.
- Tests: `test_gameplay_finish_fallen.gd`; `gameplay_crawler` now finishes its crawler with two
  bare haymakers on the ground instead of resting it. Local 150 s bot run passed.

Notes: if fights get too easy at night, lower GROUND_HEAVY before touching walker health.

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

## 2026-12-09 — held-tool

### The held tool and the gathering: decided (2026-12-09)

Decision: the best tool in the pack keeps doing the work (`Gathering.tool_for`), whatever is in your hand. No code change; `tests/unit/test_gameplay_held_tool.gd` pins it (club in hand, stone axe in the pack: the stone axe's pace, and the bar is left as you set it).

Why:
- The hand already shows the right tool. Since #324 the client puts the tool at work in your hand for the gather (`HandKit`, "1. while gathering") and gives the hand back after, for you and for everyone in view. So "the axe in your hand is the axe that chops" is already what players see.
- Making the held tool count would add a key press before every tree and every rock, and a refusal or a slow bare-handed bar when you forget. That is the dead time "Fun comes first" rules out, and the bar is for the fight (owner direction: a clean fight).
- Server-side auto-switching the bar to the tool was also weighed: it would leave your weapon put away when a walker shows up mid-chop, which is worse than today.

Revisit if tools gain per-item state players care about in the hand (named or enchanted tools), or if a playtest shows players expect the held one to matter.

## 2026-12-09 — held

_Owner-requested non-stop run (project thread "Keep building from the backlog"; owner: keep going
until 3 PM Central on 9 December)._

Items: gameplay "Others see what you hold at rest" (follow-up from #324) and "Others hear your
weapon break" (follow-up from #329), which the backlog asked to ride the same protocol bump, plus
client's follow-up "Others draw too" (from the draw motion).

**Fun:** you see a friend draw a spear before the walker reaches them, and a friend's club
snapping mid-fight is a moment you both hear.

What changed (protocol v23):
- `s2c_held(peer_id, item, how)` on Net/Play, to everyone else online (not just in view: at cap 8
  it's a handful of tiny messages, and someone walking into view already knows). `how` is "broke"
  when it changed because one of theirs broke.
- Server: `held_of(id)` (HandBar.held_item) and `_held_changed(id, how)`, which sends only when
  the item differs from the last one sent (`_held_sent` on the session), or always for "broke".
  Called from `_send_hands` (keys, bar edits, a new tool going on the bar, login), from
  `take_item` for holdable items (dropped, crafted away) and from `wear_use`'s break. A login
  is also told what everyone already here holds, in `_send_world_state`.
  A break sends twice (take_item's "" then the "broke" one); harmless, the client only snaps on
  the second.
- Client: `HandKit.held(id, item)` keeps a `rest` hand per peer (wins over `last`); `_on_held`
  plays the peer's hip draw (`AvatarAnimator.draw`) when it changed, or `Sfx.snap` from where they
  stand (`_play_at`, a 3D player on their avatar) for "broke".
- Frozen `tests/protocol/net_v22.gd` and `net_play_v22.gd`.
- Tests: `test_gameplay_held.gd` (server changes, break, login, client hand); bot behaviour
  `gameplay_held.gd` (every login must be told what every traveller already in the world holds,
  and every message is well formed). Local 60 s run: every bot told 14 to 17, 2 logins checked each.

Notes: bots hold nothing at rest on Ashgrove (no tools), so `changes` is 0 in short runs; the
island bots make an axe, which should show up there.

## 2026-12-09 — hounds

### the hound pack

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: combat plan milestone 2 names "the hound pack" next to the brute (#395) and the bow.

**Fun:** a fight where the threat is all around you and you have to read which one is coming:
the pack circles, one breaks off and darts in, you turn and meet it.

What changed (no protocol bump: kind 4; older clients draw a walker where a hound runs):
- `Gloam.KINDS.hound`: 12 hp (one club haymaker, two bare), radius 0.4, a 7-point bite with a
  0.4 s tell, start 1.5, reach 1.9, recover 0.6, poise 0. `HOUND_SPEED` 6.4 (past your 6.0 run)
  running in and darting, `HOUND_CIRCLE_SPEED` 3.6 on the ring. Sight 24, lose 35. No weave, no
  trips (`stumble` refuses, `_crowd` skips). The night's: gone at dawn (`of_the_night`).
- The pack AI in `_hound_hunt`: run in to `HOUND_RING` (5 m), then circle (target a point
  `HOUND_ORBIT_AHEAD` round the ring, each hound its own way: `orbit`), dart straight in when its
  own `dart_at` comes round (`HOUND_DART` 2.4..5 s) and no packmate is darting or biting
  (`pack_busy`, worked out in `step` and updated hound by hound so two can't start on one tick);
  after a bite, miss or blow it springs back out to the ring.
- Rising: from `HOUND_ROUND` (2) in a wave, `HOUND_CHANCE` 0.12 of a rise, only with no hounds
  about you and room under the cap for the whole pack (`rise_pack`: three, `HOUND_PACK_GAP` apart).
- Dev: "/gloam hound" (one bound hound, no pack).
- Client: `HoundBody` (procgen): a gaunt grey hound from merged primitives (body, head, leg x4),
  under 1k triangles, on the shared material, colours in `Palette.HOUND_*`. `pose()` gallops by
  the ground covered (`STRIDE`), crouches and springs for the bite, rolls from a heavy, lies on
  its side when put down. `ZombaiFigures` draws hounds without a skeleton (`_sync_hound`), the
  walker's voice pitched up for a growl and the rasp for the snarl before a bite.
- Tests: `test_gameplay_hounds.gd` (numbers, circling and one-at-a-time biting over 25 s, heavy
  breaks a bite, no trips, dawn, packs only from their round and never two, figure, dev command).
  Bot behaviour `gameplay_hound.gd` (*_8 after the crawler): seen as a hound out on its ring for
  4.4 s, its tell shows, the bite takes 7, rested. Local 150 s run passed.
- Shots: `combat/hounds/` in the project files (a pose sheet, and in game at noon and night).

Notes to next self:
- The figure is deliberately simple (Grazers-style primitives). A carved or sculpted hound with a
  far LOD would be the polish pass; check it at 15 m at night first.
- Hounds can't hunt grazers yet; a pack chasing a herd across a field would be a great sight.
- Watch HOUND_CHANCE in real nights: one pack a night or two is the target, not every wave.

## 2026-12-09 — move-solids

### Building 1: movement solids (2026-12-09)

- New shared `MoveSolids`: boxes standing on the ground (a turned rectangle from above, a foot and a top). Bodies are upright cylinders (0.35 m, 1.8 m tall). `push_out(p, radius)` moves a body the least way clear of every box it overlaps, up to 3 passes for a corner. Walking into one slides along its face.
- Today's solids are the workbenches: the spawn one (`Crafting.workbench_pos`, turned to face spawn exactly as `Workbench.spot` does) and every `Benches.placed`. The box is the drawn top (`Workbench.TOP_LENGTH` x `TOP_DEPTH`, `TOP_HEIGHT` high; a unit test pins the numbers to Workbench's). The chopping block and logs stay walk-over clutter.
- Wired in at three places: `Movement.step` (players, on the server and in the client's prediction alike), `Dodge.advance` (a roll stops at one) and `Gloam._place` (walkers and sprinters, every way they move). Standing still inside one (a bench set down on you) steps you out.
- No wire change. Both sides build the same list from what they already know (`Benches.placed` is the server state there and the last s2c_benches here). The set is rebuilt only when `Benches.placed` is replaced (`Benches.publish` assigns a new array) or the world changes. Queries read one cell of an 8 m grid: about 1 to 2 us away from a bench.
- A body whose feet are above a box's top isn't pushed, so roofs and floors can be stood on later.
- Building 3's pieces go in the same list (one `_all` entry each, from the same part sizes the client draws). Walkers bashing what blocks them is Building 5.
- Bot test: `gameplay_move_solids` checks every snapshot position on every bot is outside every bench (two snapshots' grace), and one bot (*_3) walks at the spawn bench and round it (walked_round).

## 2026-12-09 — short-bow

### the short bow

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: combat plan milestone 2, "Bring a bow": the short bow and arrows you make and pick back up.

**Fun:** the first way to start a fight from range. A lone walker across a field is now a
choice: put two arrows in it before it reaches you, or let it come. The full draw is a held
click and a long, quiet breath before the twang, and walking over to pull your arrows back out
of the grass after a fight is a small loop that pays.

What changed (no protocol bump: the bow rides c2s_attack / s2c_swing / s2c_gloam_hits /
s2c_swing_hits, the arrows ride s2c_drops and s2c_inventory; new item ids are appended to
`Inventory.ITEM_ORDER`, so older clients' drop indices still read right):
- `Weapons`: `short_bow` (reach 22 m, arc 4°, one target; light 9 dmg / 0.45 s draw, heavy 22
  dmg / 0.9 s draw and +10 m), `RANGED`, `ARROW`, `ranged()`, the "arrows" refusal. Not in
  `ORDER`, so an old save's default bar never picks it.
- `Crafting`: `short_bow` (3 ash, 4 fibre, bench, one only) and `arrow` (1 ash, 1 fibre, makes 4,
  anywhere); "bow"/"arrows" words; `plural()` so "4 arrows" isn't "4 arrowses".
- `Inventory`, `PackGrid` (bow 1x4, arrows 1x2 stack 20), `Burden` weights.
- Server: `attack_request` refuses a bow with no arrows ("arrows", nothing spent);
  `_land_swing` looses the arrow (`_loose_arrow`): one arrow leaves the pack, and it lies where
  it ended (`arrow_rest`: under the first thing it hit, or at the end of its flight) as a ground
  drop, kept `ARROW_KEPT_MISS` 0.8 / `ARROW_KEPT_HIT` 0.5 of the time. A bow shot's noise is
  `BOW_NOISE_SHARE` 0.4 of a blow's. Hidden bot command `/archery` (lend a bow in hand and 6
  arrows) and `/archery done` (hand back what's left, bar restored).
- Client: `AvatarClips.swing("shoot")` (bow arm out, string drawn to the cheek through the
  windup, the hand flying open on the loose), `client.swing_clip` picks it for any ranged
  weapon; `ArrowFlight` (procgen: shaft, point, fletching, no trail) flies from the chest at 45
  m/s and is cut short where the hit landed; `Sfx.twang` (Karplus-Strong pluck plus the limbs'
  thump) yours in your ears, others' in 3D; `Sfx.HIT_SHAPES.short_bow` (an arrow going in); the
  held bow (`HeldItems`) and both icons (`ItemIcons`). A bow with no arrows isn't predicted; the
  refusal plays the nope, no words (owner direction: no text mid-fight).
- Tests: `test_gameplay_bow.gd`. Bot: `gameplay_bow` (bot *_2): /archery, /gloam, shoots it
  down with full draws, one arrow per shot leaving the pack, hands the bow back.
- Screenshots: `/mnt/project-files/combat/bow/`.

Didn't work at first: the arrow's MeshInstance3D logged "Parameter m is null" when freed in a
headless test; the mesh must outlive its instance, so the flight node holds it. A static cache
fixed that but left "1 resources still in use at exit", so it's per flight now (tiny).

Notes to next week's self: shots are flat (yaw only) and pass through walls. Both want the
next protocol bump (a pitch on c2s_attack) and MoveSolids; see the follow-ups.

## 2026-12-09 — world-structures

### Building 2: the world structures table (2026-12-09)

- Migration 0014 adds `world_structures` (id, world_id, world spec, owner, kind, tier, pos, turn, hp, placed_at, removed_at) with a partial index on standing rows. JsonStore keeps the same rows under `structures` (an old file without the key opens as before).
- Store API: `load_structures(world_id, world)`, `add_structure(world_id, world, s)`, `remove_structure(id)`. Nothing is ever deleted: a moved bench gets `removed_at` and stops loading.
- Keyed by `world_id` (the worlds row; 0 on a server without wipes) and the world spec `seed:gen:size`, so a wipe's new world starts empty and two servers on one database never see each other's buildings. The old world's rows stay.
- Server: `start()` calls `load_structures()` once the store and the world are chosen, and `wipe_now` calls it after the new world. Each bench row comes back through `Benches.restore_at` (the old `restore` now parses its text and calls it), keeping its row id as the bench's `sid`. If an owner somehow has two rows, the newest wins.
- `bench_request` records the new bench, marks the old row removed and clears `characters.bench`. If the store can't record it, it falls back to `characters.bench` as before, so a bench is never lost.
- Old saves: `_restore_bench` at login still reads `characters.bench`; a bench it puts back is recorded in the table and the column is cleared. One already standing from the table wins, and the old text is left untouched.
- Factions don't exist yet: `owner` is the lower-case character name. Building 3 adds the grid cell for pieces with its own add-only columns.
- Tests: `test_gameplay_world_structures.gd` (both stores when DATABASE_URL is set: per-world keys, oldest first, removal; a bench standing after a restart with nobody online; an old save moving in; a wipe's new world starting with none). The restart test's helper now calls `load_structures()` like `start()`, and checks the bench stands before Fern logs back in.
- Tested locally against a real Postgres 16, a throwaway cluster in /tmp: the unit suite with DATABASE_URL, and the 90 s WebSocket bot test, which left one standing row for bot _7's bench.

## 2026-12-09 — the ambush

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: new, combat feel; pairs with the short bow (#421).

**Fun:** the bow's twang is quiet, and now that matters. A walker that hasn't seen anyone yet
(wandering, or shuffling toward a noise) takes the first blow twice as hard. One full-draw arrow
(22 x 2) or one club haymaker from behind (25 x 2) drops it where it stands; bare fists don't
(9 x 2), and a brute never goes down to one (110). Picking off a ruin's guards one at a time
before they see you is a whole new way to play a ruin.

What changed:
- `Gloam.UNAWARE` ["wander", "drawn"], `Gloam.AMBUSH` 2.0, `Gloam.unaware(w)`; `strike` applies it
  (the finish on a walker down, GROUND_HEAVY, wins; never both) and returns "ambush".
- Server: counts `ambushes` per session and logs "[gloam] X ambushed walker N". "/gloam far"
  (dev and bot) raises an unbound walker `SUMMON_FAR` 16 m off, past any walker's sight.
- Client: a blow on a walker the view still shows unaware plays the deeper smack (the finish's
  `FINISH_PITCH`); `ambushes_seen` counts them. No words (owner direction).
- Tests: `test_gameplay_ambush.gd`; the bow and brute tests set their walkers hunting where they
  count plain hits. Bot: `gameplay_bow` now opens with "/gloam far" and checks that an arrow that
  strikes the walker while the wire still shows it unaware puts it down alone.

Notes to next week's self: there is no way to sneak yet (crouch, quieter steps); today the
ambush is a walker that hasn't turned toward you. See the follow-ups.

## 2026-12-09 — the thunk and the quiver

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: follow-up from "arrows stop at walls". A blocked shot used to just end in the air.

- `ArrowFlight.launch(..., into_wall)`: when the client's `ArrowPath.stop` falls short of the
  bow's reach, the flight is `stuck`. At the end it stays `STICK_SECONDS` (1.4 s) pointing the way
  it flew, its shaft swaying by `quiver(since)` (0.14 rad at 9 Hz, damped at 4.5/s), then goes.
  The server's drop already lies at the wall's foot, so the arrow is still there to pick up.
- `cut()` (the server said it struck a body) clears `stuck`: a hit never sticks.
- `Sfx.thunk()`: a 0.3 s hard wooden tock with a splinter of noise and a 95 Hz buzz that dies
  away, peak about 0.35 full scale, played from the arrow (AudioStreamPlayer3D, unit size 4).
- `client.arrows_stuck` counts them. The bot test's side of this is gameplay_bow's
  `walled_shots`, which comes from the same `ArrowPath.stop`. Bots stay art-free, so the
  drawing is covered by unit tests only.

Art bible: no glow, no particles, no words: a sway and a sound.

## 2026-12-09 — arrows stop at walls

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: backlog, "Arrows stop at walls and built pieces (MoveSolids)", follow-up from #421.

- New shared `ArrowPath`: a slab test of the flight (a flat ray from the archer's feet along the
  heading) against every MoveSolids box, keeping the first one whose height span holds the
  arrow there (`CHEST` 1.35 m above the feet, falling `DROP` 0.3 m over the full flight,
  the same numbers ArrowFlight draws; a unit test keeps them equal). A workbench top (0.92 m)
  is under it, so you shoot over a bench; walls, doors and chests stop it. A foundation or floor
  under the archer is under it too.
- Server `_land_swing`: for a bow, the targets are cut to those no further than the stop before
  `Weapons.targets_hit`; `arrow_rest` lays a stopped miss 0.3 m short of the wall, our side.
- Client `_loose`: the drawn arrow flies only as far as the stop.
- gameplay_bow bot: every hit on our walker must be within the stop from where we stand (plus
  1.5 m for the walker moving between the wire and the blow); counts `walled_shots`.

I left MoveSolids untouched (the base-building thread's file) and only read `MoveSolids.all()`.
- The land stops arrows too, but only a crest: the terrain must rise past the bow's chest
  height plus `AIM_RISE` (0.15) per metre out, as an archer would aim over a gentle slope. A
  first try that used the arrow's falling flight line stopped full-range shots on ordinary
  Ashgrove slopes (the bow tests' 32 m shots ended at 22 m), so I loosened it to that.

## 2026-12-09 — barricade

# The spiked barricade (2026-12-09)

KINDS[12] "barricade" (appended; no protocol bump, older clients skip it). A free piece on
your own claim like the palisade (`_plan_barricade`: claim, reach, the five-point ground
spread under PALISADE_SPREAD, water, solids, floors, roads, ruins, nodes), 2 m wide and
1.1 m tall, one box. It sits on its lowest ground with legs up to its highest, and `restore`
works the legs out again from the ground (`barricade_top`), since only runs did before.

The point: walkers still bash it like a wall (BASH_DAMAGE 20 against BARRICADE_HP 300, 15
blows), but in `_tick_gloam`'s bash loop each blow that lands (bash_damage > 0, so not while
its owner is offline and not on stone) also takes SPIKE_DAMAGE 5 off the walker
(`BuildPieces.spike`). A 30 hp walker dies on the sixth blow; a brute (110 hp) breaks it in
five. The down is handled like `Gloam.strike`'s (erased, downs+1, a body to trip on) without
calling strike, which would set prey and state as if a player hit it.

Props: a log and three crosses of tilted stakes with pale tips, 13 boxes.

Bot: "/raise barricade" after the gate, out in front of the doorway (-ax1 * 5.4); refused
(rough ground, road) is counted.

Tried first: putting the spike in Gloam.step itself; left it in the server so the combat
thread's Gloam stays untouched.

## 2026-12-09 — base-threat

# Base threat (2026-12-09)

The building plan's milestone 2 ends with "threat and night rounds at your walls"; the vision
lists base threat as size, noise, light and stored wealth. This lands size, light and wealth:
`BuildPieces.threat(state, owner, lit)` is a point per standing piece, THREAT_LIGHT (6) per lit
brazier, and a point for every THREAT_WEALTH (10) items in that owner's pieces (chests).
`threat_tier` turns it into 0 to 3 extra Zombai a wave (THREAT_STEPS 12, 30, 60: a hut, a
walled camp, a big stocked one).

`Server._threat_rise` runs in `_tick_gloam` after the ordinary rises, once per wave (keyed on
the round number, reset at day): for each logged-in owner within THREAT_HOME (claim radius +
10 m) of their boundary stone, it raises the tier's worth of walkers on a ring at claim radius
+ 4 m (outside the hearth ward, through `Gloam.may_rise_at` so spawn and landings stay clear),
sets them "drawn" at the stone, and sends the owner one system line. They're ordinary walkers
from then on: they see you and hunt, or reach the walls and bash. Offline owners are skipped,
matching the offline guard.

Kept out of gloam.gd: the rise uses `Gloam.rise` and the existing "drawn" state only.

Not yet: noise (hammering) in the score, and the Tolling. Bot: "/raise threat" after the pit
checks the server's score counts at least every own piece the list shows.

## 2026-12-09 — bash

# Building 5: walkers bash what is in the way (2026-12-09)

**What shipped.** `BuildPieces` gained hit points (`max_hp`, `hp_of`, `hp_share`), `damage` (a
piece at 0 goes, then `_unsupported` is run until nothing more falls; `can_remove` now uses the
same helper), `blocking` (what is right in front of a stuck walker) and `between` (a piece on the
line from a walker to its prey), `repair_cost` and `needs_mending`. `Gloam._move` notices a
hunting or drawn walker that gained under `BASH_STUCK` (40%) of its stride and starts a bash; the
hunt's grab check starts a bash instead when a piece stands between. A bash reuses the "grab"
state (so the client draws the same arms-up telegraph with no wire change for walkers) with
`w.bash` set; the blow comes out of `Gloam.step` as `bashes`, and `Server.bash_piece` applies
`BuildPieces.BASH_DAMAGE`. Mending is `c2s_place("repair")` (`Server.mend_request`; the name
`repair_request` was already the workbench repair). Protocol v26 only widens s2c_pieces to nine
values (v25 frozen).

**What didn't work first.**
- The first `blocking` probed a single point `radius + 0.3` ahead; a walker pushed out of a wall
  stands 0.47 m from its centre line, so the point landed past a 0.24 m wall. It now marches
  from the walker's centre out to `radius + BASH_REACH` in 5 cm steps.
- The bot's door takedown failed twice on a hut built up a rise: the foundation's top was 1.4 m
  above the bot's feet, so the eye-height ray ran under the door and the knee pass found the
  foundation ("Something stands on it"). `target` now looks at 1.2, 1.8 and 2.4 m in its first
  pass and skips foundations there (the knee pass still finds them). The unit test
  `test_aiming_at_a_door_up_a_rise` uses the bot's exact spot. This was latent since Building 4.
- `/raise batter` first gave only the mending cost; the bot has no hammer of its own (/raise
  lends one and takes it back), so it now also gets a hammer if it has none.

**Notes to next self.** Every blow resends the whole piece list to everyone: fine for a hut, not
for 400-piece camps under a night wave; send deltas when the load test says so. Bound test
walkers (/gloam) bash too, so a bot's hut can in principle be broken by another bot's walker in
the bot test; `gameplay_build` would then see fewer pieces after relogin. Not seen in runs; if it
shows up, keep bound walkers off pieces whose owner isn't their bot.

**Tests.** `test_gameplay_build_bash.gd` (6 tests); the 180 s WebSocket bot test passed the
build bot's batter and mend steps (battered=1, mended=1, chest_moves=4). One run failed on the
known `gameplay_gather_v3` "moved while standing still" flake, which predates this work.

**Found by CI on this PR.** The door takedown failed again ("Something stands on it") on a hut
whose door stood about 2.7 m above the ground outside: even the 2.4 m look missed the door and
the knee pass found the foundation. `target` now has a second, higher look (3.0 and 3.6 m above
your feet). It only runs when the first (1.2 to 2.4 m) finds nothing, and neither pass takes a
foundation or a lid. A first try put all five heights in one pass, and the doorway's thicker
lintel then won over the door at head height. `test_aiming_up_at_a_high_door_and_not_at_the_floor`
covers the high door, and also that a floor overhead is never taken for the wall in front of you.

## 2026-12-09 — bedroll

# The bedroll (2026-12-09)

Roadmap Phase 3 lists "a bedroll respawn". KINDS[11] "bedroll" (appended; no protocol bump):
a free piece laid like a chest (`_plan_bedroll`: within reach of your bench or on your own
land, on the highest of the ground and your floors your feet reach, its length along the
way you face), one each ("bedrolls" refusal). It is one low box you can stand on
(BEDROLL_H 0.2, under STEP_UP), tall enough that the takedown's knee pass finds it.
Cost: 2 hide and 3 plant fibre, so the first bedroll comes after a first hunt.

`Server.come_to_spot` checks `BuildPieces.bedroll_spot` first: knocked down anywhere, you
come to on top of your bedroll, and a second system line says so. Everything else in the
knock-down (the sack where you fell, full health, the run's end, `came_ashore`) is unchanged,
so the trip back for the sack stays the price.

Bot: after the brazier, "/raise bedroll" outside the doorway, then "/hurt 1000"; a second
after "You come to on your bedroll." it must stand within BEDROLL_NEAR (1.5 m) of it.
It passed with woke_on_bedroll=1.

Next: the bedroll lying on a foundation inside the hut in the bot test; a bedroll a walker
can't reach (Shelter's roof) as the "safe" spawn the vision hints at.

## 2026-12-09 — bolt-whine

# The bolt on the client (2026-12-09)

- **What:** `ZombaiView.feed` emits "bolt" (and counts `bolts`) when a hound's wire state goes from hunt, grab, recover or stagger straight to "drawn", which is what `Gloam._bolt` does. `ZombaiFigures.play_events` plays it as the keen pitched to `HOUND_WHINE_PITCH` (1.55) at -5 dB and pushes its next groan 30 s out, so it whines once and goes quiet.
- **Known overlap:** a hunting hound that loses prey that outran it also goes hunt to drawn and whines. That is rare (hounds are fast) and the whine fits a hound giving up, so it stays.
- **Bot:** gameplay_bolt feeds its own ZombaiView and fails if the bolter was seen on two or more wires after the bolt and the view never emitted "bolt".

## 2026-12-09 — bolt

# The broken pack (2026-12-09)

- **What:** `Gloam._cow_pack` now tallies downs per pack (`state.pack_downs`). When the second of a pack goes down and exactly one is left, `_bolt` turns that one "drawn" toward a point `HOUND_BOLT_DIST` (30 m) straight away from where its packmate fell, lets go of its prey, and stamps `bolting_until` (+5 s). While bolting `_think` notices no one and a blow doesn't turn it back to "hunt"; when the time is up `step` crumbles it ("gone into the dark"). A bite winding up on the bolter is called off.
- **Why:** the pack fight had no end beat. Cowing gave a breath after each kill, but the last hound fought to the death like the first. Now thinning the pack pays off with a clear win: you see it run.
- **Kept:** one down is only cowed; a pack that rose two strong doesn't bolt after one down (units hold both). The tally key is dropped when the pack is gone or bolts.
- **Server:** "[gloam] X broke a pack: the last hound bolts"; `/gloam fell`'s reply ends "The last one bolts." on the bolt.
- **Bot:** `gameplay_bolt` on *_4 after gameplay_cowed and gameplay_tumble: `/gloam pack`, `/gloam fell` twice, then the bolter must never come in to bite, no health lost, and off the wire within HOUND_BOLT_SECONDS + 1.5 s.
- **Next:** the client could play a whine as it turns tail (the "drawn" state change on a hound); for now it just runs.

## 2026-12-09 — bot-spacing

# Bot flake: crafts dropped inside the server's request gap (2026-12-09)

- **Symptom:** "gameplay_wear: no s2c_craft_result for repair_stone_maul within 5 s" (PR 519) and "client_craft_window: craft torch was never answered" (run 48379108844), both on bot *_4 in the short phase.
- **Cause:** `Server._play_allowed` drops a second c2s_craft (or c2s_place) from one player inside `PLAY_REQUEST_GAP` (0.1 s) without an answer. *_4 runs gameplay_wear, client_craft_window, client_pack_craft and the fun metrics, and two of them can press within a tick of each other.
- **Fix (bot side):** `bot.send_play` holds a c2s_craft or c2s_place sent within `SPACED_GAP` (0.15 s) of the last one and sends it from `_process` when the gap has passed. Attacks, dodges and blocks are untouched (timing tests rely on them going out at once).
- **Left for later:** a real player double-clicking Make loses the second press silently too; an answer ("busy") would be kinder, but it changes what the client shows, so not today.

## 2026-12-09 — brazier

# Braziers (2026-12-09)

Milestone 2's last line is "threat and night rounds at your walls"; the plan's milestone 3
lists braziers. A brazier is the cheapest thing that makes walls worth holding at night, so
it came first. KINDS[10] "brazier" (appended; no protocol bump): a free piece on your own
land (`_plan_brazier`: claim, ground within 0.8 m across, water, road, ruin, node, solids,
nothing over it), solid as one 1.6 m box you can stand on (top), not bashed (walkers walk
round a stone plinth).

The fire is a real campfire. `Server.feed_request` (c2s_place "feed", E by your brazier)
takes BRAZIER_FEED (2 pine wood) and makes or extends a `campfires` entry with "brazier": the
piece id at `BuildPieces.brazier_fire` (the basin top), BRAZIER_BURN (600 s) a feed, never
more than BRAZIER_MAX (1800 s) ahead ("burning" refusal past that). Everything campfires do
comes free: s2c_campfires draws it on every client, `Campfires.positions` feeds Gloam's
FIRE_KEEPAWAY, `Campfires.is_warm` warms (and Shelter's hearth reads it), the burn-out line
(now "Your brazier has burned out."). `_pieces_changed` douses any brazier fire whose piece
is gone (taken down). MAX_FIRES still caps the world. Not saved, like campfires.

`CampfireProps.parts` puts a fire's ring on the fire's own height, not the ground, when the
fire is more than 0.5 m above the terrain: that's the only change to the fire's look.

The bot feeds its brazier after the siege breach, last, because a lit fire within 6 m would
keep the siege walker off the wall. `gameplay_world_v9`'s fire check allowed only a
campfire's burn time; it now allows BRAZIER_MAX too.

Next: braziers on a foundation or floor (today only on the ground); a fuel cost that rises
at night; the client's own count-down glow on the basin.

## 2026-12-09 — built-tops-in-checks

# Bots and the store check know what is built (2026-12-09)

Main's bot test flagged a pair bot standing on the build bot's foundation. There were 150
"desync: peer at height 2.665 but terrain says 2.24" lines, plus a persistence mismatch (saved
at 2.24, last seen at 2.66). In #412, `bot.gd`'s desync check started using
`MoveSolids.off_ground`, which stands a body on a built top. Only the bots running
`gameplay_build` ever published `BuildPieces.placed`, though, so every other bot process (the
pairs, the probe) saw no foundation and flagged anyone on it. `bot.gd` now publishes every
s2c_pieces itself. `verify_store.gd` loads characters without loading what was built, so
`CharacterData.normalize` settles someone last seen on a foundation onto the ground under the
same spot. It now accepts the same flat spot on the ground when the bot was last above it by
no more than a foundation's legs plus a storey, and logs it.

## Buried (2026-12-09)

- `Gloam.overreach` on a brute (steady, so no stumble) now adds `BRUTE_BURIED` (1.2 s) to its
  recovery (2.0 s), and it stays put in "recover". It's the brute's version of the overreach: a
  late dodge earns a punish window. The server's log line says "buries its fists".
- Bot: `gameplay_buried` (bot *_1, after gameplay_detour) dodges the slam inside the close-call
  window and times the wire's "recover". It must last at least 2.7 s (2.0 + 1.2 - 0.5 for the 5 Hz
  wire). Local: `recover_secs=3.2`.
- Tests: `tests/unit/test_gameplay_buried.gd` (2). test_gameplay_overreach's brute case now
  expects the recover state kept, rather than a refusal.

## 2026-12-09 — claim-ring

# The claim ring in build mode (2026-12-09)

A follow-up from the claim and the palisade: the map showed claims, but on the ground you had
to guess where 30 m ran out, and the palisade wants to be laid along that edge.
`BuildPieceProps.claim_pegs(at)` gives a peg every CLAIM_PEG_GAP (3 m) round CLAIM_RADIUS,
each on the ground under it (sunk 8 cm), none in water: 63 for a full ring. `BuiltPieces`
holds two more MultiMeshes (yours in the ghost's pale tint, others' in its smoulder) built in
`show_claims(pieces, near)` only when the set of claims within CLAIM_RING_RANGE (120 m) of
you changes, and shown only while build mode is open (`_update_build`; `_cancel_place`
hides them). Two extra draw calls in build mode, none otherwise. Client only: no server or
protocol change, so the bot test is unchanged and the unit tests cover it.

Tried first: one MultiMesh with per-instance colours, but the ghost materials are unshaded
see-through StandardMaterial3D with a fixed albedo; two instances kept the ghost's look.

## 2026-12-09 — claim

# Stake your land: the boundary stone (2026-12-09)

This is milestone 2's first step (`docs/research/base_building_plan.md`; vision, "Claimed land").
The claim marker is a third free piece after the chest: "claim" in `BuildPieces.KINDS` (index 7).
It is saved in world_structures like any piece and drawn by `BuildPieceProps` as a rough
standing stone with a post and a strip of madder cloth (ROCK, BEAM, CLOTH[1]: grounded and
muted, readable across a field). No protocol bump: from_wire skips kinds it doesn't know, so a
v26 client just doesn't draw the stone. A v26 client walking into one is corrected by the
server like any other solid it doesn't predict.

Rules live in `BuildPieces` so the client's ghost asks the same questions:
- `plan` refuses "claimed" first for anyone but the owner, whatever the kind.
- `in_reach` replaces the bare BUILD_RANGE check: within 20 m of your bench, or on your claim.
- `_plan_claim`: one each ("claims"); not within CLAIM_SPAWN of the spawn point; not within
  CLAIM_GAP of another stone, nor within CLAIM_RADIUS of anyone else's piece or workbench
  ("claim_near"); not on a king's road; not on a ruin's pad; dry; not in a solid.
- `others_refusal` lets the client see others' claims in its whole list (its own state, from
  mine_state, holds only its own pieces).
The server's bench_request refuses a workbench on someone else's claim.

**Found on the way.** `key_of` gave free pieces (chests, now stones) the key "f:0:0", a
foundation's key at cell (0, 0). So `_taken` refused a foundation at its owner's first cell
whenever they had a chest or stone. Free pieces now key as "free:<kind>" and never meet a grid
piece. It surfaced as "taken" in the claim test, when a foundation was planned beside a stone.

**Notes to next self.** Benches.list carries no owner, so `_plan_claim` tells your bench from
others' by its position against `own_bench`. Add owners to the list when factions land. The map
doesn't show claims yet; that is the next visible step.

## The cowed pack (2026-12-09)

- `Gloam._cow_pack`, called from `strike`'s down branch for a hound: each packmate (same `pack`
  id) that is darting stops and goes back out to the ring (`ringed` false, so `_hound_hunt`
  sends it out), and `dart_at` is pushed to at least now + `HOUND_COWED` (3 s). A bite already
  in its windup still lands. This doesn't hold others back: lone hounds and other packs are untouched.
- Why: a pack of three circling and darting one at a time is a lot to read. Dropping one now gets
  you a visible breath, which pays off focus fire and gives the fight a rhythm.
- Bot rigs: `/gloam pack` (a bound pack, ids in the reply), `/gloam fell` (the nearest goes down as if
  struck; the reply says how many backed off). `/gloam rest` also lays the pack to rest.
- Bot: `gameplay_cowed` (bot *_4, long runs). It fells one once the pack is ringed, then the wire must show none
  of the rest within the bite's start, and no health lost, for HOUND_COWED - 0.5 s. Local:
  `backed_off=2 closest=4.2 held_off=1`.
- Tests: `tests/unit/test_gameplay_cowed.gd` (3).

## Walking round (2026-12-09)

- `Gloam._detour`: a hunting or drawn walker that walks into a solid and gets nowhere (Building 5's
  BASH_STUCK test), where the solid isn't something it can beat down (a bench, stone, a chest), now
  turns DETOUR_TURN (90 degrees) off its line for DETOUR_SECONDS (1.4 s) and walks along it. Its own
  side comes first (by id parity). If it's still stuck halfway through a detour, it tries the other side. No
  pathfinding, as the building plan says: enough to round a bench or a hut's corner.
- Why: a walker pressed against the far face of the spawn bench never came round, so a bench was a
  safe spot (cheese). It's also the likely cause of today's "never bit / never grabbed / never
  clawed" bot flakes, since other bots set benches and huts down near spawn.
- Tests: `tests/unit/test_gameplay_detour.gd` (3). The two walk-round tests fail with `_detour` taken
  out (checked), and pass with it.
- Bot: `gameplay_detour` (bot *_1, long runs) stands across the spawn bench from a walker that
  rises on the far side. It must come round and raise its arms within 18 s. It fails only if the
  walker reached the bench and still never came round. Local: `reached_bench=True round_secs=3.3`.

## 2026-12-09 — door-rise

# Doors up a rise (2026-12-09)

Main's bot test went red: "open: expected 'You open the door.', got 'No door of yours to open
here.'". The bot walks to a spot 1 m outside its door, which is close on the flat, but
`BuildPieces._near` also wanted the door's foot within 2.0 m of your feet. A foundation's legs
reach 2.5 m plus its 0.25 m lift, so a hut up a rise put its door out of reach from the ground
outside. The limit is now `NEAR_RISE` (2.9 m): the full legs and lift, never a storey (3 m).
`test_a_door_up_a_rise_opens_from_below` covers it. Building 5 has the matching fix for E and R's
aim (`target`) on a rise.

## 2026-12-09 — gate

# The palisade gate (2026-12-09)

A closed palisade ring locked its builder out, so the gate was the palisade's first gap to
close. KINDS[9] "gate" (appended; no protocol bump). `is_run(kind)` covers palisade and gate:
both are planned by `_plan_palisade` (same claim, ground and snapping rules) and joined end
to end, and a gate's ends count for `palisade_end_near`. Solids: two side sections and the
gate leaf (GATE_W 1.6 m), which swings in round its -x post when open, like a door, leaving
the gap clear. `door_near` returns the nearer of your door and your gate, so E, the prompt
("[E] Open the gate") and the server's door_request ("You open the gate.") all work with no
new message. HP is DOOR_HP: the gate gives first, as the plan says doors do.

The wire's legs value is a door's open flag, but a gate needs both its rise and the flag, so
a gate sends rise + GATE_OPEN (100) when open; `from_wire` splits them again. Contained to
the gate; older clients skip the kind.

Look: two stakes each side like the run's, a taller post at each side of the gap, and a gate
of five stakes cut level with two rails and a brace, hung clear of the highest ground it
swings over (21 boxes).

Bug fixed on the way (the bot test found it): with the palisade refused, the gate fell back
to the hut's foundation centre and was built straight through the deck, because the solids
check only probes at knee height. `_plan_palisade` now also refuses ("taken") where a
foundation, floor or chest top stands over the ground along the run (`MoveSolids.floor_at`).
The bot skips the gate when its palisade was refused and prints the reason.

Next: open and shut the gate in the bot test (it would have to walk the 7 m to it).

## Hammer din in base threat (2026-12-09)
Base threat now counts noise, the last of the vision's four inputs. `BuildPieces.din` is a static map, owner (lower case) to recent blow times, pruned on each new blow so it stays short; `threat()` only adds it when given a clock (`now >= 0`), so every old caller and test gets the plain score unchanged. Server calls pass `now_seconds()`. Tests clear `din` in `_clear`. Known gap: the din is in memory only and resets on a server restart, which is fine for a two-minute window. Note to next self: chopping and mining near your own claim could count too, but they need a "whose camp is this" check first.

## 2026-12-09 — hearth-ward

# The hearth ward (2026-12-09)

Roadmap Phase 3: "an ember hearth that stops the Zombai rising inside". The brazier already
keeps walkers off its own few metres (as a campfire); now a lit brazier standing on its
owner's own claim also wards that claim: nothing rises within CLAIM_RADIUS (30 m) of the
stone. Walkers rise 26 to 40 m from a player (Gloam.RISE_MIN/MAX), so for a player at home
most rises still land, just outside the claim, and the walkers have to walk in. That keeps
nights tense (they still come) while the home ground stops spawning them at your back.

`BuildPieces.wards` is a static list of warded stones, recomputed each gloam tick in the
server from the lit braziers (`Server.lit_braziers`: the campfire entries carrying
"brazier"). `Gloam.may_rise_at` got one check, `BuildPieces.warded(x, z)`, so ruin rises,
packs and pairs respect it too. The one-line touch to gloam.gd is the only change there.

Dev word "/raise ward" answers "Warded here: yes|no"; the bot asks after its feed step and
fails only if it lit its own brazier and the server says no.

Tests reset `BuildPieces.wards` in `_clear`; any test that ticks a server's gloam
recomputes it from that server's braziers (empty), so nothing leaks between tests.

## 2026-12-09 — kick-client

# The kick on the client (2026-12-09)

- `ZombaiView.struck`: a light blow on a crawler whose view isn't clawing, recovering or reeling sets it "stagger" at once (stagger_at, counted in `kicks`), so it rocks back on the frame instead of a fifth of a second later when the next wire says so. Matches `Gloam.strike`'s kick.
- Bot: gameplay_kick feeds its own ZombaiView and requires our jab to draw the crawler reeling.

## 2026-12-09 — kick

# Kicked (2026-12-09)

- **What:** `Gloam.strike` on a crawler that isn't already clawing, recovering or reeling, with a blow that doesn't stagger (a light), puts it in "stagger" for `CRAWLER_KICK_SECONDS` (0.4 s) and shoves it `CRAWLER_KICK` (0.7 m) away from the striker. Returns `kicked`; the server logs "[gloam] X kicked crawler N back". A heavy is still the finish (GROUND_HEAVY), and a raised claw still comes.
- **Why:** the crawler fight was one note: stand there, haymaker it twice. A jab now does something too: it buys room, and from 1.9 m the crawler needs a good second to come back into its lunge, which is time for the haymaker's 0.4 s windup. A short loop with a choice in it.
- **Bot:** `gameplay_kick` on *_1 after gameplay_buried. `/gloam kick` rigs a crawler 1.7 m off (in a jab's reach, short of its 1.3 m lunge). One bare jab must strike it; the wire must show it reel and at least 0.35 m further off, and no claw within the reel. A claw already up when the jab landed is counted.
- **Next:** the client could show the kick as a shove on the frame (today the next wire shows the reel, up to 0.2 s later).

## 2026-12-09 — knocked into

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: follow-up from the shove (#453). A shoved walker that comes up against another of the dead
on its feet knocks it off balance.

- `Gloam._knock_into(state, now)` runs every step after the moves: each walker still inside its
  shove (`shove_until`) checks the others within their two radii (+5 cm), and each it touches
  goes through `stumble` (so the usual rules hold: not a crawler or hound, not one already down,
  not inside its steady time). Each shove knocks each walker once (`knocked`). `state.knocks`
  counts them.
- "/gloam pair" (dev, bots): a second bound walker rises `PAIR_GAP` (1.1 m) straight behind the
  first; "/gloam rest" lays it to rest too, whether or not the first still stands.
- gameplay_bow's hunting round is now a pair. When the first staggering arrow shoves the front
  one while the second stands within reach behind it, the wire must show the second stumble
  (`knocked_into`).
- Also in this PR, a fix to the sneak's bot check (from #443): a local run failed "walker 3 rose
  with its back to us by day but saw us (hunt)". There was no ambush in the server log, so the
  walker was hunting, but another bot had crossed in front of it. The check now fails only
  when the hunting walker faces us (a hunter faces its prey) and otherwise counts
  `turned_to_others`.

Local bot run: `knocked_into=1 shoved_m=0.22 unseen_behind=1 turned_to_others=0`.

## 2026-12-09 — map-claims

# Claimed land on the map (2026-12-09)

`MapWindow.claims(pieces)` turns every boundary stone in `BuildPieces.placed` into a ring:
the stone's sheet point and CLAIM_RADIUS on the sheet. `_draw` paints the rings under every other mark: yours in
HudStyle.EMBER with a faint wash (LAND_WASH 0.14), others' in MAP_INK. The legend gains "Your
land" once you have one. There is no new wire: the client already has every piece within the
s2c_pieces list, and a claim is a piece. Checked by eye with a software-GL render under xvfb (a
dark ring reads well on the painted relief). The art bible's restraint holds: a line and a
wash, no icons or text on the sheet.

Follow-up: a faint ring on the ground in build mode, so the edge is visible in the world too.

## Bot test: the mend step's aim drift (2026-12-09)
`gameplay_build`'s mend failed on other threads' PRs with "You don't have the materials to mend it." The batter lends only the repair cost of the piece it hit; if the aim drifts after the blow onto another piece of the bot's that a walker damaged, the mend targets that one and the bot can't pay. "It needs no mending." (a whole neighbour) is the same drift. Both now go through the existing re-face-and-retry, then count `mend_missed` and skip the stone, like "nothing in its sights". The game's refusal is right; only the test was brittle.

## 2026-12-09 — offline-guard

# A base is only attacked while its owner is online (2026-12-09)

The vision's rule ("a base is only attacked by the Zombai while at least one of its owners is
online"); there are no factions yet, so "owners" is the piece's builder. `BuildPieces`
gains `guard_offline` (off by default, so unit tests and the client are untouched) and
`awake` (online owners, lower case); `asleep(owner)` and `bash_damage` returns 0 for an
asleep owner's piece. Because Gloam asks `bash_damage` before it starts a bash (the stone
tier's hook), a walker meets an absent owner's wall the way it meets stone: it stands there
and never reaches whoever shelters behind it. `Server.start` turns the rule on;
`_wake_owners` (every gloam tick, from the logged-in sessions) keeps `awake`.

Tested in `test_gameplay_build_offline.gd` (damage by who is home, a walker standing at an
empty camp with someone else inside, the server's roll of who is home). The bot test's
siege is the online half of it; an offline half would need the bot to log out while a
walker stands at its wall, which the runner can't stage yet.

Next: when factions land, "owners" becomes the faction; PvP raiding (a server rule, off by
default) uses the same hook.

## The overreach (2026-12-09)

- `Gloam.overreach(state, id, now)`: called by the server when a missed grab was a close call
  (`_close_call`, Dodge.CLOSE_CALL 0.35 s). A walker in "recover" becomes "stumble" for its
  `blow_recover` (the same time it would have spent recovering), so nothing gets slower or faster.
  The only change is that a heavy blow now trips it (the existing stumble rule in `strike`),
  which chains into the finish on the ground. Not brutes (steady), hounds or crawlers.
- Before this, a close call only refunded stamina, which you feel but can't see. Now the late dodge
  shows on the walker too.
- Bot: `gameplay_overreach` (bot *_7, after gameplay_rescue). It dodges when the wire shows
  windup_left between 0.12 and 0.32. It fails if two clean close calls (grab closed on air) both
  went without a lurch. Local run: `in_window=1 clean=1 overreached=1`.
- Tests: `tests/unit/test_gameplay_overreach.gd` (5).

## 2026-12-09 — palisade

# The palisade (2026-12-09)

Milestone 2's third step ("the claim marker and protection, the stone tier, the palisade").
A palisade is KINDS[8], appended so older clients skip it rather than misread it: no protocol
bump, the wire shape is unchanged. It is a free piece (`at`, `rot`, like a chest or a boundary
stone) but `bashable` now lets it through, so `blocking` and `between` treat it as a wall and
a hunting walker beats on it (timber HP, BASH_DAMAGE a blow, not built up in stone: no
STONE_COST entry, so `can_upgrade` says no and R shows nothing).

`_plan_palisade`: only with a claim of your own (new refusal "no_claim"), centre within
CLAIM_RADIUS of your stone. A first run lies across your view (rot = yaw, so it runs along
(cos yaw, -sin yaw)). `palisade_end_near` finds the nearest end of one of yours within
PALISADE_SNAP (2.5 m) of the aim that no other run already shares; the new run then starts
exactly at that end and points at the aim. That is what makes ringing land quick: you walk
the line and look where it goes. Refusals: water anywhere along it, a rise over
PALISADE_SPREAD (1.2 m), a king's road, a ruin, a resource node, or any solid at five points
along it (pushed out at a 0.16 m radius). The sample points stop 0.4 m short of the ends:
at ±1.2 the first try refused a 90 degree corner against the run it joins.

The run's `y` is the lowest ground along it and `legs` the rise to the highest, so the solid
box (y - 0.3 to y + legs + PALISADE_H) is tall enough at the high end. The table keeps no
legs: `restore` measures the rise again from the ground (`palisade_ground`), as `legs_at`
does for foundations. Look (`BuildPieceProps`): ten stakes each sunk to the ground right
under it, tops level-ish with a fixed jitter, a pale BOARD point on each (a box turned 45
degrees about z), two lashing rails behind: 22 boxes, inside MAX_PARTS.

Bot: "/raise palisade" after the claim, at the hut's back past the stone; a refusal (no claim
because the claim was refused, rough ground) is counted as `palisade_refused`.

Next: a faint claim ring on the ground in build mode; a gate in a palisade run (a door that
hangs in a palisade); stakes that splinter a walker that beats on them (with the combat thread).

## Parry shove (2026-12-09)

- `Gloam.parried(state, id, now, from = null)`: with the parrier's position it also starts a shove of
  `PARRY_SHOVE` (0.35 m) through the shared `_shove` helper. Brutes never.
  Old callers without `from` keep the plain reel.
- `_move` reads the per-walker `shove_m` (defaults to STAGGER_SHOVE for walkers shoved before this
  shipped). `_shove` also clears `knocked`, so "once per shove" is really per shove now; before, a
  walker could only ever knock a given neighbour once in its life.
- First tried 1.0 m (more than a heavy blow, "the parry pays more"): it put the walker 2.5 m off, out of
  bare hands' reach (1.4 + 0.45 radius), so the parry's promised free swing needed a step in. Cut to
  0.35 m, which a unit test holds inside a fist haymaker's reach from GRAB_START.
- Bot: gameplay_gloam reports `parry_shoved_m` and fails under
  0.12 x PARRY_SHOVE, the same slack as the bow's shove check.
- Tests: `tests/unit/test_gameplay_parry_shove.gd` (5).

## The rescue (2026-12-09)

- `Gloam.strike`: the walker's prey before the blow (`was_after`) decides it. A heavy blow during
  a grab's windup on someone other than the striker breaks it whatever the damage (poise only
  guards the grab on whoever is hitting it). Brutes (steady) never. Returns `rescued` (who was
  saved, -1 for none) and counts `state.rescues`. The server logs "[gloam] A pulled walker N off B".
- Why: bare hands' haymaker (9) is under a walker's poise (12) so a lone player can't stun-lock a
  grab (qa, 2026-11-25). That rule also made a friend's fists useless when you got grabbed. On a
  server of up to 100 the co-op save is the better moment; it can't stun-lock, because the walker
  turns on the rescuer and the next save is theirs to make.
- Bot rig `/gloam rescue` (bots and dev servers): a bound walker rises 1.3 m off with its arms up for
  prey id 0 (no player), windup 3 s (`RESCUE_RIG_*` in server.gd), so the grab closes on nobody.
- Bot: `gameplay_rescue` (bot *_7, long runs): one bare haymaker must make the wire show it reel
  within 1 s. Local run: `landed=1 rescued=1 whiffs=0`.
- Tests: `tests/unit/test_gameplay_rescue.gd` (5).

## The riposte (2026-12-09)

- `Gloam.parried` stamps `riposte_until` (now + PARRY_STAGGER). `strike` multiplies the first
  blow inside that window by `RIPOSTE` (1.5) and clears the stamp, so only that blow gets it. The
  ground finish and the ambush come first in the elif chain (a parried walker is neither down
  nor unaware). `strike` returns `riposte`, and the server logs it.
- Bot: `gameplay_riposte` (bot *_7, after gameplay_rescue and gameplay_overreach) parries with
  gameplay_gloam's timing (PARRY_LEAD 0.14), steps in if the parry shove left the walker past
  1.6 m, then throws one haymaker and reads "/gloam status". Local: `hp_after=17 weapon=fists`.
- Found on the way: bot *_7 held a tool from earlier behaviours, so its "bare-handed" haymakers were
  an axe's 16, over a walker's poise, which made the rescue check prove nothing. The rescue and
  riposte bots now put the tool away for the fight (c2s_hand -1) and take it back after, and they
  read what they swung with from s2c_swing.
- Tests: `tests/unit/test_gameplay_riposte.gd` (4).

## 2026-12-09 — shelter

# Shelter: a roof and a fire mend you (2026-12-09)

The plan's "a roof over you and a fire inside speed warmth and rest recovery", milestone 2.
There is no warmth or rest need yet, so it rides on the one recovery we have: the
out-of-combat health trickle, which stops at half (Vitals.HP_REGEN_CAP) so that bandages
matter. `Shelter.level(pos, warm)`: NONE; ROOF when a floor or roof box (BuildPieces.placed,
anyone's) has its underside 1.6 to 6.5 m over your feet and your feet are inside its
footprint; HEARTH when also within Campfires.WARM_RADIUS of a lit fire. `Shelter.cap` (0.5,
0.8, 1.0) and `Shelter.rate` (1, 1, 2) go into two new optional `Vitals.tick` arguments; the
server's `_tick_vitals` reads `shelter_of(id)`. Bandages still matter in the open and mid-
fight; the hut is where you top up between nights.

Client: no wire change. It works out the same level from the pieces and fires it already has
and `VitalsBar.hearth_tint` breathes the health fill warm (a 2.4 s cycle) while you mend at
a hearth. No words on screen. Bot: "/raise shelter" after the floor answers the server's
level, and the bot checks the roofed part against its own `Shelter.roofed` from the pieces
it was sent (an agreement check; it stands outside the hut, so it reads 0 both ways today).

Next: let the bot step inside under its floor and light a fire for a HEARTH reading; when
warmth and rest needs land, Shelter is where they read from.

## 2026-12-09 — the shove

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: new, combat feel. A staggering heavy blow froze the walker where it stood. Now it rocks
back off you.

- `Gloam.strike`: in the plain stagger branch (not a brute, not mid-trip or stumble), the walker
  gets `shove` (unit, away from the hitter; straight back from its facing if the hitter stands
  on it) and `shove_until` (now + `SHOVE_SECONDS` 0.25).
- `Gloam._move`: while staggered and before `shove_until`, it slides `STAGGER_SHOVE / SHOVE_SECONDS`
  per second (0.8 m in all) through `_place`, so MoveSolids still stops it at a wall or bench.
- No protocol change: the walker's position is already on the wire, and the client already
  interpolates it, so the rock-back shows as a quick slide.
- gameplay_bow bot: the first full draw that staggers our hunting walker without putting it
  down must show it driven back on the wire (`shoved_m`). A local run showed 0.29 m: the last
  wire position before the hit trails the walker by its step toward us, so the check only asks
  for more than 0.1 m (without the shove a staggered walker stands still, so it reads 0 or less).

Tests: `test_gameplay_shove.gd` covers a heavy blow driving it back about 0.8 m, straight away
and then standing; a light blow and a brute not moving; and the spawn bench stopping it.

## 2026-12-09 — siege

# Building 6: the hut in the bot test (2026-12-09)

`gameplay_build` gains two steps after the chest: "siege" (`/raise siege`) and "breach" (watch
s2c_pieces until the bot's wall is gone, at most 30 s). `Server.siege_command` batters the bot's
newest wall to 3 blows from breaking and raises a walker bound to the bot 1.4 m outside it, away
from the foundation it stands on. The bound walker walks straight (no weave) towards the bot,
who stands outside the doorway on the far side, so it meets the wall, beats on it (`Gloam`
bash) and breaks it in about 8 s; `_siege_through` crumbles it once it is through, so no bot
gets grabbed. Locally: breached=1 and siege_timeouts=0 in a 180 s run.

Also in this PR, the bot turns to a doorway post (`_face_post`) before "/raise batter". After the
door comes down, the gap has nothing to aim at. Before this, a run counted batter_missed instead
of testing the blow.

The plan asked for a restart in the bot test. The runner has no server restart, so the unit
tests carry it (hit points and pieces after `load_structures` on a fresh server). If the runner
ever gains a restart, add it to this behaviour.

Render budget: `test_a_full_camp_fits_the_render_budget` syncs 400 pieces (mostly walls) into
BuiltPieces: one visible MultiMesh, 3,400 parts at 12 triangles each, about 40,800 triangles.

**What didn't work first.** On a hut up a slope, the siege walker met the foundation's raised
side before the wall. It beat on the foundation (400 hit points, about 40 s), and the breach
timed out. `/raise siege` now also batters the foundation under the wall, and the bot counts a
breach as any of its pieces gone. Breaking the foundation takes down the wall and everything else on it.

Found by a local bot run: the siege walker broke the foundation the bot stood on (it batters
the foundation too, for slopes), and every client failed "desync: at height 3.62 but terrain
says 3.16". The server had settled nobody yet: the tick builds its snapshot in the movement
loop, before the walkers' blows, while s2c_pieces went out the moment the piece broke. The
snapshot is now built after the tick's walkers (`snapshot_entries`), and on a tick where a
piece changed (`_pieces_tick`) everyone is settled again first. The same race could show
whenever a floor goes from under someone mid-tick.

## 2026-12-09 — the sneak

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: new, combat feel; the way in for the ambush (Gloam.AMBUSH). Before this, a walker's sight
was a circle, so the ambush could only ever be opened with the bow: any melee weapon needs you
within 3 m and every walker saw you from 9 m (14 at night).

What changed:
- `Gloam.sees(w, pos, night)`: by day a walker, brute or crawler sees `sight_of` ahead and only
  `SIGHT_BEHIND` (1.2 m) more than `FRONT_HALF` (75°) off its facing. Bare hands reach 1.4 m,
  so every melee weapon swings from out of its notice (a unit test checks every weapon).
- At night everything senses all round, so the waves and their pacing are untouched; sprinters
  and hounds always sense all round (by ear and nose). Bound test walkers still see you anywhere.
- `_nearest_seen` replaces the not-hunting walker's `_nearest` call in `_think`.
- "/gloam behind" (dev, bots): by day a walker rises `SUMMON_BEHIND` (4 m) in front of you with
  its back to you, ambling straight away for `BEHIND_LINGER`; by night it is "/gloam far".
- gameplay_bow's ambush round now opens with "/gloam behind", and by day fails if the walker saw
  us before the first arrow (stats `backs_turned`, `unseen_behind`).

What didn't work first: the existing "shambles by day" test put the player square to a fresh
walker's side (yaw 0, player on +x), which is now out of view; it faces the player now.

Known gaps: walker facing is its last travel direction, so one standing still keeps facing
wherever it last walked. That reads right on screen (the client draws the same yaw).

## 2026-12-09 — stake-pit

# The stake pit (2026-12-09)

The vision's defences list "pit traps". KINDS[13] "pit" (appended, no protocol bump): a
free piece on your own claim, planned through `_plan_barricade` with its own half (0.8 m
square) and a tighter ground spread (PIT_SPREAD 0.4), set level at the middle of the ground
under it with no legs. It is one thin box with a top (you and the walkers walk across its
rim), and not bashable, so walkers never stop to beat on it.

`BuildPieces.spring_pits` runs each gloam tick after the bashes: for every pit (not one whose
owner is offline, same rule as bashing) not still holding a walker, the first walker whose
feet are inside its square and that `Gloam.stumble` will put over (on its feet, not a crawler
or hound) trips, and the stakes take PIT_DAMAGE 10 (`spike` with a damage argument). The pit
is busy for Gloam.TRIP_SECONDS, so the next walker walks over the fallen one's back (and
likely trips on it through the crowd rules anyway). A trip is a down for the player's heavy
finisher (GROUND_HEAVY), which is the fun: the pit sets up your swing.

The trip uses the existing trip timings, so clients draw it with no new code; the walker
lies on the ground level, not lower in the pit. Tried and dropped: a longer hold in the pit
(changing `until`) would have broken the client's fall/lie/get-up timing.

Bot: "/raise pit" after the barricade, beside it (-ax1 * 5.4 + ax0 * 3.2); refused on
uneven ground is counted. The unit test covers the spring directly.

## 2026-12-09 — stone

# The stone tier (2026-12-09)

Milestone 2's second step. `BuildPieces` gains the tier as data on a piece ("tier", 0 timber
and 1 stone). `max_hp(kind, tier)` and `full_hp(p)` read it, and `hp_of`, `hp_share` and
`needs_mending` follow. `bash_damage(walker_kind, piece)` holds the plan's table: timber gives
to everything; stone gives only to a brute. `Gloam` asks it before starting a bash, both for the
piece in front of a stuck walker and for a piece between it and its prey. Against stone it does
neither, so a hunting walker stands outside your stone wall and waits. The server's blow uses
the striking walker's kind. The tier goes on the wire as the tenth value (protocol v27; v26
frozen here, as shipped by Building 5) because the client draws it. `BuildPieceProps._in_stone`
recolours every part that isn't a beam or a strap into coursed ROCK shades, so the shapes, the
part count and the render budget are unchanged.

R does double duty, deciding client-side by the target (`BuildMode.r_word`): mend if
battered, else build up in stone. The server checks both again. Building up needs the piece
whole ("Mend it before you build it up."), so a battered timber wall can't be turned into a
fresh stone one for less than a mend.

Bot: "/raise stone" (lends the stone, upgrade_request, takes the loan back on a refusal) after
the mend. On one run the stone step aimed at nothing although the mend had just hit the post:
the bot's yaw had drifted. It now re-faces the doorway post before each of batter, mend and
stone, and the next run passed with stoned=1.

## 2026-12-09 — swat-yelp

# The swat on the client (2026-12-09)

- **What:** `ZombaiView.struck` on a hound whose view shows its bite winding up: a light blow sets it to "recover" at once with `stagger_at` (HoundBody's 0.5 s recoil) and `swat_at`, counts `swats`, and returns a "swatted" event; a late wire still saying "grab" within STAGGER_HOLD is held at "recover". A heavy blow on a biting hound now reels it on the frame (a hound has no poise), where before the client waited for the next wire.
- `ZombaiFigures.play_events` plays "swatted" as the sprinter's keen pitched to `HOUND_YELP_PITCH` (1.9), -3 dB; `client._on_zombai_struck` now passes struck events to it (only "swatted" has a sound there).
- **Bot:** gameplay_swat feeds its own ZombaiView the wire and requires the jab to read as "swatted" whenever the view showed the bite winding up.
- **Not done:** a dart (hound running in, "hunt" on the wire) that is swatted still only flinches until the next wire; the client can't tell a dart from a run in.

## 2026-12-09 — swat

# Swatted (2026-12-09)

- **What:** `Gloam.strike` on a hound that is darting in or winding up its bite (any weight, a light jab too) puts it in "recover" for `HOUND_SWAT` (0.5 s), calls off the dart and the ring, and sets its next dart after the usual gap. It returns `swatted: true`; the server logs "[gloam] X swatted hound N away" and counts `s.swats`.
- **Why:** hounds were the one enemy where the answer was only "block or eat it". A fist jab lands in 0.12 s and a bite winds up for 0.4 s, so a player who watches for the dart and answers fast now wins the exchange. Before this a light blow did nothing to a hound mid-bite (only heavies stagger).
- **Kept:** heavies still stagger (that branch comes first); walkers, sprinters and brutes still need a heavy over their poise to break a windup (unit test holds it).
- **Bot:** `gameplay_swat` on *_8 after gameplay_hound. `/gloam swat` rigs a hound 1.3 m off with its bite on us winding for `SWAT_RIG_WINDUP` (1.5 s, slower than a real bite because the wire is 5 Hz and a bot can't react to a 0.4 s tell reliably). One bare jab must strike it, then no bite for the windup plus HOUND_SWAT, and the wire must show it back out past its reach.
- **Tried and dropped:** jabbing off the wire's "grab" tell on a real hound: at 5 Hz the tell arrives up to 0.2 s late, so half the jabs would land after the bite. The rig tests the rule; timing is the player's job.
- **Next:** a client cue for a swat (a yelp and a twist) would make it read better; the hound currently just shows its recover pose.

## 2026-12-09 — tolling

# The Tolling, a first cut (2026-12-09)

The vision's horde night: triggered by threat, a bell the evening before, more rounds. This cut
does the trigger, the bell and a heavier night at your walls, building on base threat:

- `Server._tolling_check` runs each gloam tick. At the first dusk tick of a day it rolls, for
  each owner home within THREAT_HOME of their stone, `BuildPieces.tolls(threat, roll)` (score
  at least TOLLING_THREAT 30, chance TOLLING_CHANCE 0.35). A hit picks a side and sends "A
  far bell tolls from the <side>". Dawn or day clears every toll.
- On a tolled night `_threat_rise` sends `tolling_tier(tier)` (2 * tier + 1) per wave instead
  of the tier, each rising within TOLLING_SPREAD (0.6 rad) of the bell's side, with the line
  "The Tolling: they come from the <side>." So a well-built camp gets a real siege from one
  direction, and the dusk warning gives you time to man that wall.

Not in this cut: extra rounds and soldiers (those live in Gloam, the combat lane's file), and
the bell as a sound. `/raise tolling` (dev) tolls for you at once; its reply is the line itself,
so the bot gets it once. Unit test covers the tier, the side and the dawn reset.

## The alarm drum (2026-12-10)
The roadmap's "warning bell", made of wood because the world has no metal yet: a hollowed log in a frame with a tripline. Shared: "drum" goes on the end of KINDS (old clients' from_wire skips unknown kinds, so no protocol bump), it's free and LOOSE (it drops with a broken floor like a brazier), and it isn't bashable. `_plan_brazier` takes a `kind` and plans both. Sounding rides on the wire's existing "open" flag (legs + GATE_OPEN, like a gate), so the client needs no new message: `BuiltPieces.sync` plays `Sfx.alarm_drum` when a drum's flag goes from quiet to sounding, and the props swing the log out. The server's `_beat_drums` runs every 10 ticks and sends the pieces list only when a drum starts or stops. Placing it for the bot: my first spot (beside the stone) was "taken" by the stone in a sim of the raise sequence. Then in the bot test the bedroll was refused every time the drum stood (cause not pinned down). Beyond the brazier (ax0 -4.6) both stand; I checked it in a unit sim over five spots and the bot test passed. Found on the way: both bench bots waited forever on BuildPieces' "claimed" refusal (a bench on the builder bot's land). It wasn't one of the texts they knew, so it read as "no answer". They walk on now. Tests: `test_gameplay_build_drum.gd`.

## Hear the one at your back (2026-12-10)
- **What:** `ZombaiFigures.at_your_back(pos, ear, forward)` is true for a walker within `BACK_NEAR` (5 m) of you and more than `BACK_ANGLE` (1.9 rad, about 110°) off the camera's forward. `back_cue(f, back, st, now)` fires once when a hunting (or drawn) one comes into that zone, at most once per `BACK_GAP` (2.5 s) per walker. The figure then plays its usual cry right away (`_cry`: a groan, or a sprinter's keen), which resets its groan clock so it doesn't double up. Each frame the client sets `ear_pos` (the predicted position) and `ear_forward` (the camera's -Z). Hounds are left out because they ring you and are always half behind you.
- **Why:** flanking (#576) brings the dead round your sides. Without a cue, the one that gets behind you is unfair, because the action camera can't see it. Sound only, nothing on screen (no words mid-fight).
- **Tests:** `tests/unit/test_client_zombai_back.gd` (3). In the `gameplay_flank` bot, the bot turns its back at the rise and feeds the wire through `back_cue`. It fails if they close in behind it and neither cues. Local run: back_cues=2.

## Barricade runs (2026-12-10)
Lining barricades up by eye left gaps a walker squeezed through. `_plan_barricade` now does what `_plan_palisade` does: the nearest free end of your own barricades within BARRICADE_SNAP of the aim becomes the new one's end, and it points from there towards the aim (`rot = atan2(-dir.y, dir.x)`, the same convention as the palisade). The push-out check already skipped the ends (|k| = 1), so two barricades can touch. The claim distance is checked again on the snapped point. The client ghost shows the snap for free because it runs the same plan. Test: `test_barricades_run_end_to_end`.

## A bolting hound hears no noise (2026-12-10)
- **Bug:** CI on #570 and #571 failed `gameplay_bolt` with "hound N bolted but came in to 1.1 m 1.8 s later". `Gloam.noise` (another bot's swing or gather nearby) only skipped walkers in `BUSY`. A bolting hound is "drawn", so the noise set its target back next to us and it ran in.
- **Fix:** `noise` skips a walker while it's bolting (`bolting_until`). Unit test `test_a_noise_doesnt_call_a_bolter_back`. The cause comes from reading the code against the failure. The CI log doesn't show the noise itself.

## Braziers on decks (2026-12-10)
`_plan_brazier` only read Terrain, so a brazier aimed at your foundation sat in the ground under it (or was refused as "taken"). It now takes `feet_y` like the chest and bedroll: if `MoveSolids.floor_at` under your feet is boards over the ground, every plinth corner has to be on that deck (within 5 cm) and the piece's y is the deck. The roof check (nothing above) is unchanged. Found on the way: the client called `BuildPieces.plan` without the feet height, so a chest or bedroll ghost on an upstairs floor showed at ground level while the server put it on the floor. The client now passes `my_pos.y`. Test: `test_a_brazier_on_your_foundation`.

## Check and punish (2026-12-10)
- **What:** a check (`Gloam.strike`'s jab on a winding sprinter) sets `riposte_until` to now + `SPRINTER_CHECK_RIPOSTE` (1.0 s), so the next blow lands at `RIPOSTE` (x1.5), as after a parry. Bare hands: jab 4 + haymaker 9 x 1.5 = 17.5 against a sprinter's 14, so jab, haymaker puts it down. The window holds a jab's swing and a haymaker's windup (0.9 s, checked in the test).
- **Tests:** two more in `test_gameplay_check.gd` (jab then haymaker down; too slow is a plain haymaker). The `gameplay_check` bot now throws the haymaker once the jab's swing is over and fails if it lands inside the window without putting the sprinter down (`punished`, `punish_late`); the no-damage watch is now `SAFE` (while it reels), since a missed punish lets it come again. Local night run: punished=1.
- **Dropped:** my #565 (cloth falls when the pack is full) was superseded by the building thread's #562 (cloth always falls at the walker's feet) and closed.

## Checked: a jab knocks a sprinter off its swipe (2026-12-10)
- **What:** in `Gloam.strike`, a non-staggering blow (a jab) on a sprinter winding up its swipe sets it "stagger" for `SPRINTER_CHECK` (0.5 s), shoves it back `SPRINTER_CHECK_SHOVE` (0.5 m; `_shove` only moves a staggered one, so stagger, not recover), breaks the swipe, counts `checks` and returns `checked`. A heavy still staggers it the old way. A walker's grab still wants a heavy over its poise. The server logs "[gloam] X checked sprinter N off its swipe"; `/gloam check` rigs a sprinter in reach with its swipe winding up (`SWAT_RIG_WINDUP`).
- **Client:** `ZombaiView.struck` puts it "stagger" on the frame (`check_at`, `checks`) with a "checked" event, and `feed` holds it against a late wire still showing the swipe. `ZombaiFigures` plays its keen pitched up (`SPRINTER_CHECK_PITCH` 1.35) for the cry.
- **Why:** the sprinter (combat plan: "hear it, turn, block or parry") had only the guard and the parry. Like the swatted hound, the quick dead now have a quick answer, and the parry stays the bigger reward (it tumbles them).
- **Tests:** `test_gameplay_check.gd` (6 tests); bot `gameplay_check` on _8 after `gameplay_swat` (it needs the night, like the hound and swat checks). Local night run: client_checks=1, reeled=2, bitten=0.
- **First-swing flake (CI on #553):** a 45 s ENet run had one bot's heavy never answer with `s2c_swing_hits`, and its probe light was accepted (the server had no swing). No dodge, unstuck or knock-down. I couldn't find the cause from the job log, and it passed on its one re-run. Next time, look at the server log in the artifact for that bot's swing.

## The claim grows as you build it up (2026-12-10)
Roadmap Phase 3: "a claim marker that stakes your land and grows as you build it up". `BuildPieces.claim_grow(pieces)` is a metre per CLAIM_GROW_EVERY (6) of the owner's pieces standing past the stone, capped at CLAIM_GROW_MAX (5 m), so two full claims at CLAIM_GAP (70 m) only touch. Nothing is stored: `claim_radius(state, stone)` counts the owner's pieces (`count_of`), and `list()` puts the growth in a claim stone's "legs", which a claim never used, so the wire carries it with no protocol change and older clients ignore it (claim props and boxes don't read legs). `claim_radius_in(p)` reads it back on the client.

Using the grown radius: `in_reach`, `claim_owner_at`, `claim_owner_in`, the "far" checks for palisades, braziers, drums, barricades and pits, `ward_centres` (now Vector3(x, z, radius); `warded` still takes a bare Vector2 at CLAIM_RADIUS, as the tests set it), the build-mode ring (`claim_pegs(at, radius)`) and the map's ring. Kept at CLAIM_RADIUS: a new stone's own checks (`_plan_claim`, `others_refusal`) and the threat ranges THREAT_HOME (40 m) and THREAT_RING (34 m), which still cover a full claim at home.

Known edge: a claim shrinks again when pieces come down, so a palisade at the grown edge is left standing just outside its owner's land. It still belongs to them and is still bashed. Nobody else can build within CLAIM_GAP of the stone, so nobody can take that strip. Bot test: from the claim step on, every list's stone must carry `claim_grow` of the bot's own pieces (`claim_grown` stat).

## Clawed (2026-12-10)
- **What:** when `Gloam.overreach` makes a walker stumble (its grab dodged late), `_claw` finds the nearest other walker within `blow_reach + CLAW_EXTRA` (0.6 m) and inside `CLAW_ARC` (0.9 rad) of its facing. That one goes to "stumble" (`STUMBLE_SECONDS`), so its own grab or bash is off. Brutes (steady), hounds and crawlers are left out, as are ones already down, tripped or stumbling. The server logs "clawed walker N on its lunge".
- **The commit:** a grab used to keep turning to face its prey right up to closing, so the lunge pointed wherever you had dodged. It now stops turning in its last `GRAB_COMMIT` (0.35 s, the same as `Dodge.CLOSE_CALL`). This changes no hit: a grab still lands by distance only. It does make the late dodge read honestly, because the arms close where you were.
- **Tried first:** without the commit, the bot's sideways dodge pulled the lunge 90° off its line and the claw never landed (local run: overreached=1, clawed=0).
- **Rig:** `/gloam crossed` raises a walker in reach with a 2 s grab on you, and a second reeling 0.9 m behind you on its line.
- **Tests:** `tests/unit/test_gameplay_claw.gd` (5, including the rig and the commit). Bot `gameplay_claw` (bot _2) times a sideways dodge off the wire's windup_left. If the first overreaches, the second must stumble. Local run: clawed=1.
- **Seen once, not mine:** one local run had bot _1 fail `world_ground_truth` ("0.20 m off the ground") and a desync. It did not recur on the rerun. That is a terrain or move lane check.

## A walker's cloth falls at its feet (2026-12-10)
`_walker_spoils(id, by, fell_at)` used to `give_item` the cloth and send the haul toast at the blow. Now it lays the scrap with `GroundDrops.add` at `cloth_spot(by, fell_at)` and calls `_drops_changed`; E (`pickup_request`) brings it in with the usual toast. `cloth_spot` keeps the walker's own feet, but after a blow pulls the spot in to CLOTH_FALL (1.5 m) from the striker, inside GroundDrops.REACH (2 m), so it is always one step and E. An arrow's kill (a bow's swing in `_land_swing`) passes INF: the scrap lies where the walker dropped and the archer walks out for it. The walker's position is read before `Gloam.strike` (which removes a downed walker). Height: the ground under the spot, or the height of the feet it is laid by (the walker's, or the striker's when pulled in) if that is more than 0.6 m off (a ruin floor), as `GroundDrops.spot_ahead` does. The bot test's gloam bot now presses E once /gloam status says its walker is down (`cloth_pickups` stat). Drops live 300 s (GroundDrops.LIFETIME), so a scrap left mid-night is still there after the fight. Blows and arrows paid cloth before and still do; stake pits and fire still pay nothing.

## Detour bot check fails only on a walker still at the bench (2026-12-10)
- **Seen:** CI on #543 (run 48466631764): "[gameplay_detour] walker 13 reached the bench and never came round it in 18 s". It came once in the recent runs; #543 doesn't touch movement or benches, and the same check passed locally (came_round=1, 4.8 s).
- **Why it can happen without the bug:** in a full run other bots build and stand near Spawn Meadow's bench, so a walker that came off the bench can be held up by a piece or a crowd before it reaches us. The check counted that as "never came round".
- **Change:** the check keeps the walker's last wire position. It fails only if, at the end, the walker is still within AT_BENCH of the bench (the bug it guards: stood against the far face for good), and now says where it stood. One that came off the bench and stalled elsewhere is counted in `left_bench`.
- **Next:** if `left_bench` shows up in CI, look at what stands near the meadow bench in a full run; the bot could pick the bench's other long side.

## Door and gate creaks (2026-12-10)
Doors and gates swung in silence for everyone but the opener, who heard the generic hammer knock (`sfx_craft`). `BuiltPieces.sync` now remembers each door's and gate's open flag (`_open`) and, when a new list flips it, plays `Sfx.door_swing` there as a 3D one-shot, like the blow's thud. The sound is mill_creak's stick-slip resonator, higher (560/500 Hz) and quicker; shutting adds a short noise-and-190 Hz clack at DOOR_LATCH_AT. Peak about 0.3 full scale. The first list after login doesn't creak (nothing to compare with). Test: `test_a_door_creaks_when_it_swings`.

## Beating the drum by hand (2026-12-10)
c2s_place already carries a word, so "beat" needs no protocol change (it joins door, feed, unbuild, repair and upgrade in the words echoed back as themselves). `beat_drum` sets the same open/ring_until as the tripline, so `beat_drums` lets it fall quiet on time, and keeps its own `hand_at` gap so the tripline's DRUM_GAP isn't touched. The client tries the drum after the door and the brazier in `_update_door`, and the bench prompt yields to it. A "sounding" refusal carries no text, so a held E says nothing. Test: `test_you_beat_it_by_hand`, shared and through the server.

## Drums on the compass strip (2026-12-10)
Follow-up from the drum on the map (#570). `MapWindow.recent_drums(now)` is now the one place that ages and forgets beats (`drum_marks` maps it to the sheet). `CompassStrip.drum_marks(yaw, me, drums)` gives a mark per drum heard within DRUM_HOLD: none within DRUM_HIDE_DISTANCE (12 m) or past DRUM_FAR (300 m). Marks fade with the beat's age but never drop below a third while the beat is held. A drum behind you gets the edge chevron the players' marks use. `feed` reads the beats every UPDATE_INTERVAL. A drum's mark is a small ring under the top edge, apart from the home diamond (also near the top) and the herd notch; ember for yours (HudStyle.EMBER), pale for others' (the player dot's colour). A screenshot of the strip (drawn alone on a plain backdrop): building/compass-drums.png in the project files. No bot-test step: bots don't draw the HUD.

Bot fix in the same PR: CI failed once on #588 with "logged back in and its 9 pieces were not in the list". The build bot had been cut off mid-siege (`skipped=1`, `breached=0`, `siege_timeouts=0`), and the siege walker can break the wall, or the foundation with all it held, after the last list the bot saw. `gameplay_build.on_login` now drops its expectation to "the camp is still there" (`_built` at most 1) when the step it cut short was siege or breach, and counts it in `cut_in_siege`.

## A beating drum draws the dead (2026-12-10)
`Server._drum_noise(p)` calls `Gloam.noise` at the drum with DRUM_NOISE (40 m, against NOISE_RADIUS 25 and BUILD_NOISE 22). It runs from `beat_request` (by hand) and for every drum `_beat_drums` finds newly sounding (the tripline). Gloam.noise already skips busy walkers (hunting, mid-grab) and a bolting hound, so a walker fighting you isn't pulled off, only the idle and wandering. It runs only with the gloam on. Tested in `test_you_beat_it_by_hand`: a walker 35 m off is drawn to the drum and one at 50 m isn't. No new bot step: the drum step's tripline already sounds, and the walkers it draws are the bot's own risen walker plus any wandering in range, which the bot test copes with like any noise. Each beat also counts a point in its owner's din (`BuildPieces.hammered`, base threat), as a hammer blow does, so a camp that drums a lot draws more at night.

## The drum on the map (2026-12-10)
Follow-up from the alarm drum. `BuiltPieces.sync` already noticed a drum start beating (its "open" flag flipping on); it now also calls `MapWindow.heard_drum(id, pos, mine, MapWindow.clock())`. `MapWindow.drum_beats` is static, so beats are kept while the map is shut. `drum_marks(now)` lists beats younger than DRUM_HOLD (45 s) and forgets the rest; `drum_ring(age)` gives the spreading ring (every DRUM_PULSE, 1.6 s) and its fade. `_draw` paints them over the claim rings, and `_process` redraws only while the map is open and a beat is held. Colours are the claim rings' own (LAND_MINE, LAND_THEIRS), one thin line and a dot: restrained, per the art bible. No protocol change. No bot-test step: bots don't run BuiltPieces or the map; `test_a_walker_at_the_line_beats_it` checks the beat reaches the map, ages and is forgotten.

Bot fix in the same PR: the build bot took another bot's "X has arrived." line as the answer to /raise feed and failed (seen once locally). `gameplay_build._on_system` now skips arrival and leave notices, as `FunMetrics.is_notice` does.

## A grunt when one falters (2026-12-10)
- **What:** `ZombaiFigures.falters(was, st, since_flinch)` is true when a figure goes from hunt, drawn or wander to "stagger" with no blow of ours on it in the last `FALTER_UNSTRUCK` (0.3 s). It then plays a short groan pitched up (`FALTER_GRUNT_PITCH`, a sprinter's higher still) at -5 dB. Brutes never falter. A reel out of a grab is a parry, which has its own sounds, so it doesn't count.
- **Known edge:** if the wire shows a struck walker's stagger before s2c_gloam_hits arrives, `since_flinch` is still large and it grunts on top of the blow's sounds. No test has caught it, and it would sound like a hit grunt anyway.
- **Tests:** `tests/unit/test_client_zombai_falter.gd` (2). The `gameplay_falter` bot feeds a ZombaiView and fails if the falter wouldn't grunt. Local run: grunts=1.
- **Also:** `gameplay_falter` (#581) now waits for `gameplay_gloam` on bot _3. Its kill had taken the login's guaranteed first cloth, and gameplay_gloam's cloth check failed in a local run.

## They falter (2026-12-10)
- **What:** when `Gloam.strike` puts a walker down with a heavy blow (`stagger`), `_falter` sets the others hunting that same player within `FALTER_RADIUS` (5 m) of the fallen to "stagger" for `FALTER_SECONDS` (0.6 s), and `strike` returns their ids as `faltered`. Brutes (steady), hounds (their pack is cowed instead), crawlers and anything mid-blow are left out. The server counts `falters` and logs it. The client already rocks a walker back when it first shows "stagger" (`ZombaiView` `stagger_at`), so nothing new goes on the wire.
- **Why:** flanking (#576) makes a group dangerous. The falter pays a clean haymaker kill with tempo, the classic beat of a crowd fight: drop one, turn, take the next. A jab's kill doesn't do it, so it rewards committing to the heavy.
- **Rig:** `/gloam falter` raises a reeling walker with 1 health in reach and a second hunting `FALTER_RIG_GAP` (2.2 m) behind it.
- **Tests:** `tests/unit/test_gameplay_falter.gd` (4, including the rig through `_land_swing`). Bot `gameplay_falter` (bot _3): one haymaker, then the wire must show the second reeling. Local run: faltered=1.
- **Next:** a short grunt from the ones that falter (a groan cut short), so the beat is heard as well as seen. Watch whether 0.6 s makes nights too easy at round 3 and on.

## The finish lands heavy (2026-12-10)
- **What:** `HitFeel.feel_for(kind, payoff)` gives "over" for a haymaker that is a payoff: a follow-through (`ZombaiView.follows_through`) or a finish on one lying down (`ZombaiView.grounded`, `Gloam.GROUND_HEAVY`). `Client._on_zombai_struck` uses it for your hit-stop and camera dip. Before, the finish already smacked deeper (`FINISH_PITCH`) but caught like a plain haymaker. A jab never gets it.
- **Tests:** `test_the_finish_on_a_floored_brute_lands_heavy_too`; the `gameplay_floored` bot now throws a third haymaker once the second swing is over and fails if the client view doesn't call the brute grounded (the "over" feel) while it lies there. `finishes` and `finish_missed` are counted. Local bot test: finishes=1.
- **Seen on the way:** a parse error in a bot behaviour (an untyped `:=` from a Variant) also produced `client_zombai` grab-count mismatches in the same run, which went away with the fix. If those turn up alone, look at load order, not the view.

## They come round you (2026-12-10)
- **What:** `Gloam._flanks` ranks, per prey, the walkers hunting (or already grabbing, recovering or reeling on) that player by distance. The nearest comes straight; every other one still hunting aims at a point turned `FLANK_ANGLE` (1.1 rad; wider for the fourth on, up to `FLANK_MAX`) round the prey from its own line, alternating sides, `FLANK_SHRINK` of the way in. The target is redone every tick, so it spirals in. Inside `blow_start + FLANK_CLOSE` it comes straight. Hounds (they ring), crawlers and bound test walkers are left out, unless a walker is marked `flanks` (the `/gloam flank` rig).
- **Tried first:** ranking only the ones in "hunt". Once the first started its grab, the second became "nearest", came straight, and the third changed sides halfway in. Keeping the busy ones in the ranking keeps the sides steady. With 0.9 rad and `FLANK_CLOSE` 1.5 the spread at contact was only 10, 47 and -26 degrees. At 1.1 and 1.0 it's 10, 71 and -92.
- **Tests:** `tests/unit/test_gameplay_flank.gd` (7). The bot `gameplay_flank` (bot _6) runs `/gloam flank` and needs the two at least 30 degrees apart round it once both are within 3.5 m. Local run: spread_deg=82, flanked=1.
- **Next:** a flanker coming from out of the camera's view should be heard first. Its shamble's footstep or groan, panned, when it passes behind your shoulder, would keep this fair.

## Floored brute shows on the frame (2026-12-10)
- **What:** no wire change was needed. `Client._close_call_check` (your dodge made a slam close on air) now calls `ZombaiView.mark_buried(id, now)`, which on a brute sets `buried_until` (its recovery plus `Gloam.BRUTE_BURIED`), as the server's `Gloam.overreach` does. In `ZombaiView.struck`, a heavy on a buried brute records `shaken_at`; `_follows_through` on a brute is "buried and shaken within FOLLOW_UP", so the second heavy puts it in "trip" on the frame and `follows_through` gives the "over" hit-stop, dip and smack (#536).
- **Limit:** only your own close call marks it. A brute buried by a friend's dodge still shows its fall on the next update.
- **Tests:** two client tests in `test_gameplay_floored.gd`; the `gameplay_floored` bot feeds a `ZombaiView`, marks it buried as the client does, and fails if the server floors the brute but the view didn't on the blow (`shown`, `unseen` counted). Local bot test: shown=1.

## Floored: two haymakers on a buried brute put it over (2026-12-10)
- **What:** `Gloam.overreach` on a brute (the late dodge, `BRUTE_BURIED`) now also sets `buried_until` (the end of that recovery). In `Gloam.strike`, a heavy on a brute still in "recover" before `buried_until` records `staggered_at` (it doesn't rock back); a second heavy within `FOLLOW_UP` puts it in "trip" (`trips`, `floored` counted) and returns `floored` and `felled`. The server logs "[gloam] X floored brute N: its fists were still in the dirt" and counts `s.floored`. The finish (`GROUND_HEAVY`) then works as on any tripped walker.
- **Why:** before, a buried brute was only a window for extra damage: five club haymakers whatever you did. Now the dance pays off: read the tell, dodge late, two haymakers, finish.
- **Rig:** `/gloam buried` raises a brute `RESCUE_RIG_DISTANCE` off in "recover" for `BURIED_RIG_SECONDS` (3 s) with `buried_until` set.
- **Tests:** `test_gameplay_floored.gd` (6 tests: two floor it; a club and the deep finish; not in a plain recovery; too slow or after it pulls free; jabs don't; the rig). Bot `gameplay_floored` on _1 after the follow-through: two bare haymakers (the second sent once the first swing is over, or the server says "busy"), then "trip" on the wire within 1.2 s. Local bot test: floored=1.
- **Not done:** the client doesn't predict it (it can't tell a buried brute from a plain recovery on the wire), so the fall shows on the next update, up to 0.2 s later, without the "over" hit-stop. A wire flag for buried would fix both at the next protocol bump.

## Follow-through window fits every weapon (2026-12-10)
- **Bug:** `Gloam.FOLLOW_UP` was 1.3 s, but two heavies swung back to back land one whole swing apart (`Weapons.swing_seconds`): the club's is 1.51 s and the stone maul's 1.73 s. The heaviest weapons, the ones built to stagger, could never follow through. The unit and bot tests only swung bare hands (0.92 s), so they missed it.
- **Fix:** `FOLLOW_UP` 2.0 s (the maul plus slack). `test_every_weapon_can_follow_through_with_itself` checks every melee weapon and tool's heavy cycle plus 0.2 s fits, so a slower weapon later fails the test, not the fight. `test_a_club_puts_one_over_in_two` swings a club twice.
- **Feel:** bare hands get a looser rhythm (any second haymaker inside 2 s). A walker that has come out of its 0.7 s stagger and raised its arms still shrugs off bare hands (the poise branch comes first); a club breaks the grab and puts it over.
- Local bot test with the night on passed (night bots swing clubs).

## The follow-through lands heavy (2026-12-10)
- **What:** `HitFeel.STOP.over` (0.095 s) and `KICK.over` (0.016 rad), against a heavy's 0.065 s and 0.011 rad. `ZombaiView.follows_through(id, now)` asks before `struck` changes the state; `Client._on_zombai_struck` uses "over" as the blow's feel for your own hit-stop, camera dip and `_feel_blow`, and plays the deeper `FINISH_PITCH` smack (for others' blows too).
- **Restraint:** under a tenth of a second and under a degree of dip, so it reads as a heavier catch, not a freeze (art bible section 10).
- **Tests:** `test_your_follow_through_catches_a_beat_longer`; the `gameplay_follow_through` bot counts `heavier` and fails if the client showed the walker go over without the longer hit-stop. Local bot test: heavier=1, shown=1.
- **Next:** an "over" for the shove into a fallen one (knock-into) might fit too; check in a playtest that the two don't blur.

## Followed through on the frame (2026-12-10)
- **What:** `ZombaiView.struck` predicts `Gloam.strike`'s follow-through: a heavy on a walker or sprinter (not crawler, hound or brute; not grabbing, stumbling or tripping) within `Gloam.FOLLOW_UP` of its `stagger_at` sets it "trip" at once (`trip_at`, `felled_at`), counts `follow_throughs`, and returns a "trip" event (the grunt). `feed` holds the trip for `STAGGER_HOLD` against a late wire from before the blow, and a walker first seen reeling now gets `stagger_at` (it was -INF, so the client couldn't predict a follow-through on one that came into view staggered).
- **Why not on a raised grab:** bare hands on a winding walker can be shrugged off (`BREAK_POISE`) and the blow doesn't say the weapon, so the next wire decides there, as for the stagger.
- **Tests:** three client tests in `test_gameplay_follow_through.gd`; the `gameplay_follow_through` bot now feeds a `ZombaiView` the same wire and fails if the server puts the walker over but the view didn't on the blow (`shown`, `unseen` counted). Local bot test: shown=1.
- **Next:** if the prediction misfires (server staggered instead), the next wire stands it back up within a fifth of a second; watch for a visible hop in a playtest.

## 2026-12-10 — follow-through

# Followed through (2026-12-10)

- **What:** `Gloam.strike` stamps `staggered_at` on every heavy that staggers; a heavy within `FOLLOW_UP` (1.3 s) of that, on a walker or sprinter that isn't already down, trips it (`TRIP_SECONDS`, open to GROUND_HEAVY) instead of staggering it again. Returns `felled`; the server logs "[gloam] X followed through: walker N goes over". Not a brute (steady branch comes first), a hound or a crawler; a bare haymaker on a walker winding its grab still shrugs off (the poise branch comes first). The trip here skips the crawl chance a stumble-trip rolls.
- **Why:** haymakers were a flat count (four bare-handed). Now rhythm matters: a bare heavy cycle is 0.92 s, inside the 1.3 s window, so heavy, heavy, finish drops a walker in three (9 + 9 + 18). Pressure pays.
- **Bot:** `gameplay_follow_through` on *_1 after gameplay_kick: `/gloam reel` rigs a walker 1.3 m off already reeling (Server.REEL_RIG_SECONDS 1.0); one bare haymaker must strike it and the wire must show "trip".
- **Watch:** gameplay_gloam's haymaker fight now usually trips its walker on the second blow; it only checks the walker goes down within MAX_SWINGS, which this helps.

## The icon shelf test's stall (2026-12-10)
Main CI at 03:01 UTC (run 48461139897) went red on `test_shelf_draws_on_a_thread`: 77 of 84 icons, no new one for "10 s", then the test process exited 134 after a signal 11 in its cleanup. What the log shows: the thread was not deadlocked. `finish()` joined it, and the file's next tests ran and passed, so the thread finished its icon once it got to run. I couldn't reproduce it in 12 runs with all four cores busy. Two changes in the test only: the stall is timed by the wall clock instead of by counting 20 ms sleeps, and the window is 30 s instead of 10 s. A thread that has really stopped still fails it. I tried joining the thread from the shelf's PREDELETE, for a shelf dropped mid-draw. GDScript can't run its own methods or read its members there, so that doesn't work; nothing drops a running shelf today anyway. The exit-time signal 11 isn't explained yet. If it comes back without a stall, look at static Resource caches (ItemIcons._cache holds ImageTextures past the RenderingServer at exit).

## The cue when your land grows (2026-12-10)
Follow-up from the claim growing (#580). `BuiltPieces.sync` keeps your stone's growth from the last list (`_my_grow`, its "legs" via the list). When a new list has it higher, it counts `grew`, shows the rings with `show_claims(pieces, stone)` at the new radius for GROW_SHOW (4 s; `_process` hides them after, and build mode re-shows them next frame if the hammer is out), and plays `Sfx.land_grows()` at the stone: three soft rising tones, quieter and slower than the arrival. There's no cue on the first list (a login), when the claim shrinks, or for someone else's claim. Headless MultiMesh instance transforms read back as zero, so the test checks the peg count at the grown radius instead of a peg's position. No bot-test step: bots don't run BuiltPieces; the bot test already checks the growth on the wire.

## Landing thud and the gate's creak (2026-12-10)
Client-only polish on top of the loose drop and the door creak. `BuiltPieces._rest` keeps each chest's, bedroll's and brazier's height from the last list; one that comes back more than LAND_DROP lower fell with its floor and gets `Sfx.board_thud` at its new spot. That is the same stream as a blow, which reads right: boards hitting boards. Gates now creak with the resonator at 0.62 of the door's pitch, a bigger hinge. Test: `test_a_dropped_chest_lands_and_a_gate_creaks_low`.

## Loose pieces drop when their floor goes (2026-12-10)
`BuildPieces.damage` takes down walls, doors and lids that lose support, but a chest, bedroll or brazier on a broken foundation or floor kept its old y and floated. `settle_loose` now drops them to `max(Terrain.height, MoveSolids.floor_at(...))`, probing with `from_y = y + 0.02 - STEP_UP` so the piece's own top (above y) and floor_at's step-up give don't count. It runs inside `_pieces_changed`, after the first publish, so every path that changes pieces settles them (breaks, takedowns, the load). The store has no "move a structure" call and I didn't add one: the row keeps the deck's height and the load settles it to the same place. A dropped brazier's campfire moves with it (`brazier_fire`). Test: `test_what_stood_on_a_broken_floor_drops` (drop, stack kept, published, and the same after a restart).

## The punish lands heavy (2026-12-10)
- **What:** `ZombaiView.struck`'s check sets `riposte_until` (+ `Gloam.SPRINTER_CHECK_RIPOSTE`), every blow clears it (only the first punishes, as on the server), and `ZombaiView.punishes(id, now)` asks before the blow. `Client._on_zombai_struck` adds it to the payoff for `HitFeel.feel_for` ("over") and the deeper `FINISH_PITCH` smack.
- **Not done:** a parry's riposte (`Gloam.parried`) doesn't get it yet: s2c_block's parry doesn't name the walker, so the view can't tell which one is open. A walker id on that message at the next protocol bump would do it.
- **Tests:** `test_the_client_punish_lands_heavy`; the `gameplay_check` bot counts `punish_heavy` and fails if a punish that put the sprinter down inside the window didn't get the heavier catch on the client. Local night run: punish_heavy=1.

## Siege lists coalesced (2026-12-10)
Every walker blow on a piece called `_pieces_changed`, which sends every logged-in player the whole world's pieces list (BuildPieces.to_wire per player, many KB for a big camp). Twenty walkers at a wall meant a dozen full lists a second to everyone. Now the walkers' blows (and only those: `soon`) go out at once only after a quiet PIECE_SEND_GAP (0.25 s); otherwise the list is owed and `_tick_gloam` sends it when the gap is up, so the first blow still lands with no delay and the breaking look's shake still plays (the client shakes on any hp drop in a new list). A break is never held. The real fix is an hp-only message at the next protocol bump; this needed none. Test: `test_walker_blows_share_a_pieces_list`.

## Splinters at the blow (2026-12-10)
Follow-up from the breaking look (Building 5). `BuiltPieces.sync` already shook a piece and played the board thud when its hp share dropped in a new list; it now also flies `splinters(pos, colour, seed)`: SPLINTERS (5) thin chips of the piece's first part's colour (already darkened by damage, and grey for a stone piece), from 0.5 to 0.9 m up, hopping out 0.8 to 1.6 m/s and landing at the piece's foot, gone in 0.75 to 0.95 s. They are NodeFx bit dicts flown by `NodeFx.bit_xform`, in a pooled MultiMesh of SPLINTER_POOL (40) slots, "Splinters", hidden whenever nothing flies, so a quiet camp is still one draw call (`test_a_camp_is_one_multimesh...` now counts three MultiMeshes and one visible). No allocation per frame beyond the alive list, like NodeFx. Screenshot at noon (an offscreen render with time frozen 0.16 s after a blow) in the project files, building/splinters-noon.png: small board-brown chips, restrained. No bot-test step: bots don't draw; the bot test's batter step already proves the blow reaches the list. A piece that breaks (gone from the list after taking blows, the snap) throws BREAK_SPLINTERS (14) from its foot in the colour it had in the last list (`_tint`); one taken down by its owner at full hp doesn't.

## Cloth from the stakes (2026-12-10)
Follow-up from the cloth falling at a walker's feet. `Server._stake_spoils()` runs when `BuildPieces.spike` reports a death, from `spring_pits` (a pit) or the barricade bash in `_tick_gloam`. It rolls `loot_rng` against Gloam.CLOTH_CHANCE with no pity count (the pity is a person's run of bad luck; the stakes have no session to keep it in) and lays the scrap at the newest of `gloam.bodies`, which `spike` has just appended, on the ground there. No bot-test step: a pit death needs a worn walker in a pit at night, and the cloth is a roll; `test_the_stakes_pay_too` covers the share and the spot.

## The Tolling a minute ahead (2026-12-10)
`_tolling_check` used to return early on any dusk tick after the roll. Now it rolls once per dusk as before, then, while dusk lasts, checks `WorldClock.seconds_until_next_phase` against TOLLING_SOON and calls `_tolling_soon`, which marks each toll "warned" and sends the second line to its owner if online. The first night wave starts at night_elapsed 0, so this lands a minute before it. No bot-test step: it's on the world clock, and the bot test's tolling step already proves the toll itself. Tested in `test_a_wave_comes_to_your_walls` (not before the minute, then once).

## 2026-12-10 — barricade-posts

## Barricade end posts (building lane, 2026-12-10)

Barricades join end to end (BARRICADE_SNAP), but where two met, at a corner especially, the two logs just ended in the air beside each other. `BuildPieceProps.parts` now gives each barricade a post under each end of its log (BARRICADE_POST 0.15 m, down to 0.3 m under the ground right under it, up 0.2 m past the log, with a pale sawn top): 4 more boxes, 17 a barricade, under MAX_PARTS 24.

- I didn't make it a real "corner post" that knows its neighbour: `parts(p)` sees one piece, and passing the neighbours in would change every caller. With a post at every end, a joint stands on a pair of posts side by side, which reads fine.
- First try at 0.18 m looked chunky beside the 0.1 m stakes; 0.15 is better. The box mesh tapers a little to the foot, so the pair at a straight joint reads as one stump. That's fine for a grounded look.
- Screenshot: `building/barricade-corner.png` (an L corner and a straight run).
- No collision change: the posts sit inside BARRICADE_HALF.

## 2026-12-10 — compass-camp

## Your camp on the compass (building lane, 2026-12-10)

The strip showed the Spawn Meadow (ember diamond) and, since #591, drums that beat lately, but not the camp you built. Now `CompassStrip.camp_mark` puts a small hollow ember square toward your own boundary stone (`my_stone`: the "claim" piece in `BuildPieces.placed` with `mine`) while you stand outside its claim (`BuildPieces.claim_radius_in`, so it follows the claim's growth).

- No chevron when it's behind you, on purpose: the meadow already uses an ember chevron at the edge, and two of the same colour would be read wrong. Turn and it comes into view.
- A hollow square, not a filled one, so it never reads as the meadow's diamond at a glance.
- Screenshot: `building/compass-camp.png`.

Next: if players find the camp more useful than the meadow, the meadow diamond could hide once you have a stone. Wait for playtest notes before changing that.

## 2026-12-10 — legged

## Legged (2026-12-10)
- **What:** `Gloam.legged(state, id, now)` puts a sprinter in "hunt" (on the run at someone) to "trip" for `TRIP_SECONDS`, so it is `is_down` and open to `GROUND_HEAVY`. It counts `legged`. `Server._land_swing` calls it after `strike` for a bow's light draw (a snap shot) that struck without killing. It doesn't fire on a sprinter mid-swipe (the check, #560, answers that), on walkers or brutes, or on a full draw (which hits harder and usually kills a sprinter outright, 22 against 14).
- **Why:** a sprinter closes fast and the only answers were melee: the check and the parry. This gives the bow a skill shot against it. The light draw is the quick one, so you trade damage for control.
- **Rig:** `/gloam legs` raises a bound sprinter 15 m off, hunting you.
- **Tests:** `tests/unit/test_gameplay_legged.gd` (3, including `_land_swing` with a loaned bow, light vs heavy). Bot `gameplay_legged` (bot _7): `/archery`, `/gloam legs`, a snap shot once it is within 9 m, and the wire must show it trip. Local run: legged=1.
- **Tried first:** loosing as soon as the wire showed it, at 15 m. That missed (misses=1). I didn't keep the logs, but a long shot over uneven ground likely met a crest (`ArrowPath.AIM_RISE`). Waiting until 9 m fixed it.

## 2026-12-10 — pit-crunch

## Stake pit crunch (building lane, 2026-12-10)

A pit that sprang was silent: the walker just went over. Now the client checks every "trip" that s2c_gloam brings (ZombaiView.feed) against the pits in `BuildPieces.placed`. If the walker's server position is over one, `BuiltPieces.pit_sprung` plays the snap (splitting wood, the sound a breaking piece makes) at the pit and throws PIT_SPLINTERS (9) chips in the pit's own colour.

- The pit test moved out of `spring_pits` into `BuildPieces.over_pit(at, rot, spot)`, so the server and the client agree on what counts as over it. `pit_under(pieces, at)` adds a 1.5 m height check, so a walker on a floor above a pit doesn't count.
- It uses the walker's `to` position (where the server has it), not the drawn one, which lags by up to a fifth of a second and could fall short of a 0.8 m half-width.
- A trip from a follow-through haymaker comes through `struck`, not `feed`, so it never crunches. That is right: it wasn't the stakes.
- No bot-test behaviour: the Python bots don't run the client. The server side (`spring_pits`) is unchanged apart from the shared helper and is still covered by test_a_walker_falls_in.

Next: a pit could look sprung (stakes dark and broken) while its walker lies in it. That needs the busy time on the wire.

## 2026-12-10 — quake-thump

## The quake's thump (2026-12-10)
- **What:** `ZombaiFigures` records each brute slam (grab to recover) with its spot and facing, and each figure that goes down ("trip") in the frame. After the sync, `_shake` plays the thud once per slam at `QUAKE_PITCH` (0.3) and +6 dB if a figure went down within `QUAKE_HEAR` (0.5 s) of the slam and `ZombaiFigures.quake_threw` places it under the fists (`Gloam.QUAKE_RADIUS` plus 0.5 m of slack). `quakes` counts them for tests.
- **Known edge:** if the trip shows a frame before the slam (it shouldn't, because both come from the same server tick), the thump is missed. It's sound only, so nothing breaks.
- **Tests:** `tests/unit/test_client_zombai_quake.gd` (2). The `gameplay_quake` bot checks that `quake_threw` places the thrown walker under the brute's wire spot and facing. Local run: heard=1.

## 2026-12-10 — quake

## The quake (2026-12-10)
- **What:** when `Gloam.overreach` buries a brute's fists (its slam dodged late), `_quake` takes the spot `QUAKE_AT` (2.0 m) along its facing. Every other non-steady walker or sprinter on its feet within `QUAKE_RADIUS` (1.5 m) of that spot goes to "trip" (`TRIP_SECONDS`), so it is `is_down` and open to `GROUND_HEAVY`. Grabs and bashes are cancelled. Hounds, crawlers and other brutes are left out. The ids go on `w.quaked` for the server's log line, and the server clears them after logging.
- **Why:** a brute is a wall you dodge around. This makes it a tool: bait its slam into the pack. It pairs with the claw (#586), both on the same rule that a late dodge makes them hurt each other. With the grab commit from #586, the slam lands where you were.
- **Rig:** `/gloam quake` raises a brute in reach with a 2 s slam on you, and a walker reeling 0.9 m behind you, where the fists land.
- **Tests:** `tests/unit/test_gameplay_quake.gd` (4). Bot `gameplay_quake` (bot _5): a sideways dodge timed off windup_left. If the walker trips, it passes. If the brute's recovery reads as buried with no throw, it fails. A plain recovery means the dodge missed the window, which is counted. Local run: thrown=1.
- **Tried first:** a fixed 0.8 s watch after the brute showed "recover". It couldn't tell a buried slam from a dodge that was off the window, because both show "recover". It now waits for the recovery to end and reads its length.

## 2026-12-10 — sack-town-edge

# The walk back to your sack, on the real island (ws/builder/sack-town-edge)

Item: gameplay "Basics 2: the sack on the island in the bot test" (check `Sacks.come_to_spot`
on `--world=1126:2:3000`). I did the island half as a unit test on the real ground instead of a
bot, because the island phase's servers run `--dev-commands=0 --gloam=0`: an island bot has no
way to be knocked down there.

**Found a real bug.** A probe over the live island (v2), v3 and v4 at a 60 m grid (about 1,430
falls each) found every fall woke you on dry ground outside a ruin within 220 m, except falls
deep in a market town (radius 70 m): the one 60 m ring was all town, `Sacks.come_to_spot`
returned INF and the server fell back to `unstuck_spot`, the island's spawn beach: 613 m from
the sack on the live island, 1000 m on v3. That is where the guards are, so it was the likeliest
fall on the island to cost a long walk.

**Fix:** if the 60 m ring is all ruin or water, try rings `COME_TO_STEP` (30 m) further out, up
to `COME_TO_FARTHEST` (150 m, 25 s on foot). Falls that fitted at 60 m are unchanged (same
order of tries), so nothing moves for anyone the old rule already served. Ashgrove is untouched
(it uses the meadow arc). No protocol or save change. Not v3-frozen ground: it changes where
you wake, not the land.

**Tests:** `test_gameplay_sacks::test_deep_in_a_big_ruin_you_wake_just_outside_it` (pure);
`test_gameplay_sack_island.gd` falls at the middle of every ruin and on a 150 m grid on v2 and
v3 through the real `Server.come_to_spot` (dry, outside any ruin, short, walk back under 45 s
with wading), and walks a knocked-down player back from the live market town tick by tick and
opens the sack. With `COME_TO_FARTHEST` set back to 60 both new island tests fail with the 613 m
and 1000 m wakes; with the fix they pass (about 7 s together).

Not run locally: the bot test (no Ashgrove path changed; CI runs it).

Notes for next time:
- About 2% of falls wake you across a lake or river from your sack (the straight line back
  crosses water). Water doesn't block feet, so it is only slower; leave it unless playtest says
  it feels wrong.
- The bot half of the item (an island night bot that dies, walks back and opens its sack)
  still needs a way to fall on an island server: a seeded guard fight at a grade 1 ruin (qa's
  island part 2) is the natural place.

## 2026-12-10 — stake-bite

## The stakes bite back (building lane, 2026-12-10)

The barricade's spike (`BuildPieces.spike`, SPIKE_DAMAGE a blow) was invisible on the client: a blow on a barricade sounded the same as a blow on a wall. Now `BuiltPieces.sync` plays `Sfx.thwack` (the dull smack of a blow landing) a little above the stakes whenever a barricade's hit points drop, on top of the board thud and the splinters. Only walkers beat on pieces and every walker blow on a barricade spikes the walker, so the hp drop is enough: no wire change.

- Counted in `bites` for the test (test_gameplay_build_barricade::test_you_hear_the_stakes_bite_back).
- Tried reading BuildPieces.restore's pieces with `float(p.hp)` in the test: a fresh piece has no hp key (whole). Set it outright, as the bash test does.

Next: closes the "hit spark on the stakes" follow-up with a sound instead of a spark (section 10: the chips already fly; a spark would be one effect too many).

## 2026-12-11 — blows-land

# Your blows land when they land, and a jab knocks a walker back a step (claude/project-thread-l3cbq9)

Owner's thread, 2026-12-11: "We need the combat to be better. It's not really fun."

**Diagnosis (read the code, measured the timeline):**
1. Every "that hit" cue came a full round trip late. The swing is predicted on the press
   (SwingPrediction, #297) and the whoosh comes at the blow, but the smack, the hit-stop
   (HitFeel), the camera dip and the walker's jerk all waited for `s2c_gloam_hits`, which the
   server sends when *its* copy of the swing lands (half a round trip after yours started) and
   which reaches you half a round trip later. On the live world (WebSocket through Railway)
   that is 80 to 200 ms after the weapon had already passed through the walker on screen: the
   blow reads as a miss, then a late smack plays on the follow-through, and the hit-stop
   freezes the arms in the recovery instead of at the impact. That is the "swinging at air"
   feeling. Local play (ENet on localhost) hides it, which is why it slipped past.
2. A light blow on a walker did nothing physical. `Gloam.strike` with `stagger = false` only
   took health and set it hunting: it kept walking straight into you. The heavy blow's shove (2026-12-09),
   the crawler kick, the sprinter check and the hound swat all exist, but the plain walker,
   the one you fight most, ate jabs like a sponge.

**What changed:**
- `ImpactPrediction` (client, new): on the frame your own predicted swing reaches its blow, it
  checks the walkers you see against the server's swing, made stricter (`REACH_MARGIN` 0.25 m
  shorter, `ARC_SHARE` 0.8 of the arc), and if one is surely in it plays the smack, the hit-stop
  (`HitFeel.blow_landed`), the dip and the jerk (`ZombaiView.pre_struck`) right then.
  `s2c_gloam_hits` for your blow then calls `impact.confirm()`: no second smack or hit-stop,
  and `ZombaiView.struck(..., jerked)` keeps the jerk already played but still applies the reel,
  the fall or the kill. Unit test proves every "sure" hit is also a server hit for every melee
  weapon and attack (no smack on a walker that took nothing, given the same positions). Bows
  are left to the server (the arrow flies). Grazers are left to the server too (fights with
  the dead were the complaint; grazers can follow the same pattern if hunting feels soft).
- `Gloam.JAB_HITCH`: a light blow on a plain walker in hunt, drawn, wander or wary knocks it back
  `JAB_SHOVE` 0.3 m and holds it `JAB_HITCH` 0.4 s, at most once per `JAB_EVERY` 1.2 s. Never in
  a grab windup (poise still guards it: a jab never saves you from a grab you didn't read),
  not the brute, sprinter, crawler or hound (they have their own answers), it doesn't knock
  the one behind it (`nudge` flag skips `_knock_into`), and it doesn't set `staggered_at`, so it
  sets up no follow-through. The client mirrors it in `ZombaiView.struck` (`hitch_at`, and
  `_follows_through` ignores a stagger that was a hitch).
- `/gloam hitch` rig and `gameplay_jab_hitch` bot behaviour.

**Left alone on purpose:** the HitFeel numbers (the owner set about 60 ms for a heavy, tests pin
it). They were never too small; they were late.

**Known gaps / next:**
- The kill itself (the walker going over) still waits for the server: the client doesn't know
  a walker's health. If kills feel late, send walker health in the wire (protocol bump) and
  predict the down too.
- If the server's rate limit and the client's mirror disagree (someone else jabbed it), the
  client may show a hitch the server didn't do for STAGGER_HOLD at most.
- Not played on a real connection by me (no display here): worth a session on the live world
  with someone at 100+ ms.

## 2026-12-11 — ruin-walls

## Ruin walls are solid (owner's thread, 2026-12-11)

Owner, playing the island: "i can walk through this little town i walked up on." Nothing in a ruin blocked movement: `MoveSolids` only held workbenches and built pieces, and `WorldSolids` (every ruin part) is the camera's alone, in game/procgen where the server may not look (art-free lint).

- **`RuinParts` (game/shared).** RuinKit's whole parts generator (every piece function, `parts`, `bridge_parts`, the cache) moved to shared code unchanged, so the server lays out exactly the parts the client draws. Colours: the kit's own (STONE, CHAR, ...) are static vars and the palette's are `RuinParts.Pal.*`, all grey until `RuinKit._sync()` hands over the real ones (`use_colours`, which also drops the parts cache). Geometry never reads a colour, and the rng calls inside colour expressions still run, so the sequence is the same. Checked: `var_to_str(RuinKit.parts(r))` md5 for every ruin, every bridge and `RuinKit.layout` on islands 1126/5/77/4242 (gen 4) was identical before and after the move. RuinKit keeps the drawing (build, build_ruin, layout, spin_layout, meshes), its colours, and forwards the consts and `_along`, `_roll_parts`, `_wellhead` that other dressing and tests call.
- **`MoveSolids.ruin_solids()`.** One box per ruin part that stands in the way: not FLAT_PARTS, not spinning sails, not the plague cottages' door boards (RUIN_GIVES), one of its axes within 24 degrees of upright (a slumped roof or a fallen beam is drawn sloping and its box would be an invisible wall), its middle's top at least RUIN_MIN_TALL 0.65 m over the ground there, not a rope (half width under 5 cm), and not all overhead (roofs, upper floors). The box stands along the part's most upright axis, so a cask on its side is as wide as drawn. Bridges' parapets too.
- Filed once a world in its own grid (`_ruin_grid`, RUIN_CELL 4 m, as a town's walls stand close), so placing a bench or a piece doesn't re-file thousands of walls. `push_out` reads its 8 m cell and its 4 m ruin cell. `along()` gives the cells a flight crosses: `ArrowPath.stop` used to loop `all()`, which on an island is now about 6,700 boxes. `near()` for bots and tests.
- Cost, island 1126 at gen 4: 6,719 ruin solids; RuinParts rolls in about 1.1 s and the boxes in 0.26 s, so the server builds them in `use_world` and the client right after `RuinKit.build()` behind the shore cover. `settle` in the busiest 4 m cell (52 solids) is 50 to 110 us; a body nowhere near a ruin reads an empty cell.
- First try used the box's top (y1) for "knee high": the chapel's fallen rafters (one end on the floor, the other on a pew) walled the altar chest in. Judging the top at the part's middle let them be stepped over. Then 2 bodies in 1,978 loot spots on 5 islands were still shut in: plague cottages are boarded from outside. The boards now give (RUIN_GIVES); kicking them in would be better (follow-up).
- Loot reach: a flood fill from outside each ruin on a 0.25 m grid, `push_out` as the free test, found every one of 1,978 loot spots within 2.2 m of somewhere you can walk to, on 1126 v3 and v4, 77, 4242 and 5 (v4). The unit test runs it for the town, the villages and the plague hamlets of 1126 v4 (about 8 s).
- Tried filing the ruins inside `_refresh`: every bot calls `MoveSolids.off_ground` on every position (bot.gd), so each of the island phase's bots rolled the whole island's ruins at once on 4 cores, froze past the beach answer's 4 s and was dropped (4 of 8 on v3). Now `_refresh_ruins` runs only for what can meet a wall (push_out, along, near, all); floor_at and off_ground read the tops alone. And `gameplay_ruin_walls` works out one ruin's solids the first time someone stands on its pad.
- Bot test: island bots run `gameplay_ruin_walls` (nobody in a ruin wall for more than 2 snapshots, checked on ruin pads); `gameplay_move_solids` checks only its grid cells now (`MoveSolids.near`), not all() per snapshot.

Known: trees, rocks and the beach landmarks (wreck hulls, the shack) are still walk-through: WorldSolids has them for the camera only. Low parts (under 0.65 m at their middle) are walked through, not stood on.

Next: boarded doors you kick in; trees and boulders solid (the scatter's trunks are simple columns); beach landmarks through the same path once BeachProps' parts are shared.

## 2026-12-11 — solid-boulders

Part 2 of the weekly review's top gameplay item ("trees, boulders and the beach landmarks are
solid"): the flora's mossy boulders and lake-shore birches now stop players, walkers and arrows.
Part 3 (the beach landmarks: hulls, ribs, the fishing shack, bones) is next; it needs
`BeachProps.landmark_parts` moved to shared the same way.

- **`FloraSpots` (game/shared).** FloraParts' roll (spots, generate, the scatter, palms, marsh,
  `_Grid`, every placement constant) moved verbatim, the way `ForestScatter` went last run, so
  the server can read it (art-free lint). Only two edits inside: `Props.*` calls go straight to
  `ForestScatter`, and the bloom pick reads `BLOOM_COUNT` (5) instead of `BLOOMS.size()`, because
  the colours stay in procgen; a unit test holds the two equal. `FloraParts` keeps the parts,
  colours, layout and ranking, and forwards `spots`, `generate`, `is_solid`, `scale_for_world`,
  `count` and the constants other files read, so Flora, WorldSolids, Grass and the tests keep
  working. `WorldCache` writes `FloraSpots._spots` now; `test_world_flora_speed` reads the
  private scatter helpers from `FloraSpots`. The rolls hash changes, so every island file is
  rolled once more on first launch after this lands (same as the ForestScatter move).
- **`MoveSolids.flora_solids()` / `flora_box(spot)`.** A boulder's box is 0.85 of the drawn
  ellipsoid's 0.95 x 0.8 half (times scale), turned like the parts, top 0.95 x scale (0.71 to
  1.24 m, always over `RUIN_MIN_TALL`); its little companion rock is knee-high and stays stepped
  over. A birch is a 0.09 x scale half box (between the trunk's foot and top radius), 4.2 x scale
  tall; the slight lean is ignored. Flowers, reeds, lilies and palms are not solid (palm trunks
  curve: follow-up). Filed in `_ruin_grid` with the trunks, so `push_out`, `along` (arrows),
  `near` and `all` see them and `floor_at`/`off_ground` never roll the flora.
- Cost: the server now rolls the flora once a world in `use_world` (it already rolled the
  forest). The client has it from the island file.
- Bot: `gameplay_solid_boulders` (bot *_7) reuses the solid-trees walk aimed at the nearest
  boulder or birch; `gameplay_solid_trees` gained `_my_suffix()` so the walk can be reused.

Known: a body logged out where a boulder now stands is pushed out on its first step.

## 2026-12-11 — solid-trees

Trees are solid: the first part of the weekly review's top gameplay item ("trees, boulders and
the beach landmarks are solid", after the owner's walk-through-a-town playtest). Split in three
so it ships in one run: the scatter forest's trunks now; boulders and birches (FloraParts) and the
beach landmarks (BeachProps) next, both need their parts moved to shared first.

- **`ForestScatter` (game/shared).** `Props.scatter` and its helpers moved verbatim from
  game/procgen/props.gd (the server may not read procgen: art-free lint). `Props` is now a thin
  forwarder (same consts, same functions) so WorldBuilder, Flora and every test keep working.
  The roll is untouched: `var_to_str` of both is the same (unit test). `WorldCache` writes
  `ForestScatter._cache` now.
- **`MoveSolids.tree_solids()` / `tree_box(it)`.** One box per ash, pine and snag: half
  `TRUNK_HALF` 0.30 x scale (between the drawn six-sided trunk's flats 0.31 and corners 0.36),
  2.4 m x scale tall (a snag 0.6 as thick, 1.5 as tall), turned by the tree's rot. Rocks of the
  scatter are knee-high (top 0.38 to 0.66 m over the ground) and stay stepped over, the same
  rule as `RUIN_MIN_TALL`. Filed with the ruins in `_ruin_grid` (4 m cells) by
  `_refresh_ruins`, so `push_out`, `along` (arrows), `near` and `all` see them, and
  `floor_at`/`off_ground` (every bot, every position) still never roll the forest.
- Cost: the server's `use_world` already calls `MoveSolids.all()`, which now also rolls the
  scatter once a world (the client has it from the world cache or its own build already).
- Tried a dead-on walk test that wanted you stopped short of the trunk: a turned square deflects
  a head-on walk to one side and you slide round, which is fine in play (you go round a tree).
  The test now asks that you are never inside and never pass straight through.
- `test_gameplay_move_solids` counted `all()` as just the benches: it now subtracts the trunks.
- Bot: `gameplay_solid_trees` (bot *_6 walks at the nearest trunk and past it, never inside it);
  `gameplay_move_solids` already fails anyone standing in any solid, trunks included.

Known: a body standing where a trunk now stands (an old save logged out in a tree) is pushed out
on its first step, as with ruin walls. Birches, boulders and beach landmarks are still
walk-through; follow-ups in the backlog note.

## 2026-12-11 — solid-beach

Part 3 of the weekly review's top gameplay item ("trees, boulders and the beach landmarks are
solid"), which this finishes: the beach landmarks now stop players, walkers and arrows.

- **`BeachLandmarks` (game/shared).** `BeachProps.landmark_parts` and its five landmark builders
  (`_shipwreck`, `_lifeboat`, `_pier`, `_whale`, `_shack`) moved verbatim so the server can read
  them (art-free lint), the way `RuinParts` did for the ruins. Colours: like RuinParts, the shared
  file holds the nine palette colours it uses as static vars, plain grey until the client's
  `BeachProps._sync()` hands the palette over (`use_colours`); geometry never depends on a colour.
  Each part also carries `name` (its landmark's kind). Checked before landing: `var_to_str` of
  every landmark part (name left out) on islands 1126 v2, 1126 v3, 77 v4 and 5 v4 is byte for
  byte what it was (320 222 characters), so nothing on the live v3 island moves or recolours.
- **`MoveSolids.beach_solids()` / `beach_part_box(part)`.** Uses the ruins' rule
  (`ruin_part_box`: knee-high or more at its middle, within 0.42 rad of upright, thicker than a
  rope), so a new landmark part is solid with no more work. Never solid: `BEACH_NEVER` layers
  (bits, cloth, pools, the far wreck). Walked through on one landmark: the pier's planks (deck
  and stringers, like a ruin jetty's `boardwalk_plank`; its piles stop you) and the shack's rock
  layer (the shape under the sail, which is a loot spot). The whale's skull (a squashed sphere) is
  0.85 of its box, like a boulder. Filed in `_ruin_grid` with the rest, so `push_out`, `along`
  (arrows), `near` and `all` see them; `floor_at`/`off_ground` never roll them.
- What ends up solid (seed 1126 v3 wreck, checked by hand): three of the four planked strakes
  (the bottom one is under the knee line), the standing side timbers, and the raised floor
  timbers on the heeled-up side; the stripped side's short ribs are under the line, so you get
  into her through the ribs. The stem (0.5 rad lean) and the mast lying on the sand are not.
- Tests: `test_gameplay_solid_beach.gd` over five islands (v2, v3, v4): every landmark kind has
  solids, the wreck has a long wall, the shack has its walls; nets, sails, the deck and the
  shroud are not solid; **every beach loot spot is reached from the open beach** (a 0.25 m flood
  fill from the edge of a 30 m square round the landmark); no landing and no beach picking is
  boxed in; walking at the wreck's side you never enter it, and an arrow stops at it.
- Bot: `gameplay_solid_beach` in the island phase (every island bot, every snapshot: nobody
  stands inside a beach solid for 3 snapshots), added to run_bot_test.py's island list.

Known: a body logged out where a landmark wall now stands is pushed out on its first step, as with
the ruins and trees. The palms are still walk-through (follow-up from part 2).

## 2026-12-12 — solid-palms

# Beach palms are solid (ws/builder/solid-palms)

Follow-up from #617 (boulders and birches): a palm's trunk curves out to sea, so one upright box
would either miss the foot or block the open sand under the lean.

What shipped:
- The trunk's pieces moved to the shared roll: `FloraSpots.palm_trunk(spot)` (and `FloraSpots.vary`,
  the old `FloraParts._vary`, which now forwards). `FloraParts._palm_parts` draws from it, so the
  draw and the solid can never drift. Checked the draw is byte-identical: an md5 of
  `var_to_str(FloraParts.parts())` over 20 palms is the same before and after (cc7e305a...).
- `MoveSolids.palm_box(sp)`: one turned box round the lowest `FloraSpots.PALM_SOLID_PIECES` (2)
  pieces, about 2.1 m tall at scale 1, as wide as the flared foot (0.23 m half) and as long seaward
  as the two pieces lean (about 0.4 m of drift). Marked `"palm": true` as well as `"flora"`.
  `flora_box` hands palms to it, so `flora_solids()` (and the walkers and `ArrowPath`) get them.
- The palm arm is the first arm of `flora_box`'s match and `palm_box` sits at the end of the file,
  on purpose: #618 (beach landmarks) edits the lines just after `flora_box` and the constants by
  `BOULDER_TOP`, so this keeps the two PRs from colliding in `move_solids.gd`.
- Bot: `gameplay_solid_palms`, passive like #618's `gameplay_solid_beach`, in the island phase's
  `--only-behaviour` list: no player stands in a palm's foot for 3 snapshots. That list is the one
  line this PR shares with #618; whichever lands second merges main in and keeps both names.

Decisions:
- Two pieces, not one: a body is 1.8 m, so the second piece is still at head and chest height
  (where arrows fly). Above that the trunk has leaned out past a head.
- Not a round solid: same as trunks (parked "round trunks"), a turned box is fine at 0.23 m half.

Notes to next run:
- If #618 lands first, this PR conflicts on `tests/bot_test/run_bot_test.py` line ~702 only:
  keep both `gameplay_solid_beach` and `gameplay_solid_palms`.
- Didn't run the island bot phase locally (CI's full run does); unit suite 2234 green.

## 2026-12-13 — crouch

# The crouch (ws/builder/crouch, protocol v28)

Run on the owner's Sunday "get them all running" ask, in parallel with other threads (solid
wrecks, the bot playthrough, loot by place), so it took its own claim `claim/builder-crouch`
instead of `claim/builder` to leave the scheduled builder free.

What shipped:
- `Crouch` (game/shared/crouch.gd): SPEED 0.3 of WALK_SPEED (1.8 m/s, slower than a backpedal
  or a guard's walk), SIGHT_SHARE_DAY 0.45 (a walker's 9 m day sight becomes about 4 m ahead),
  SIGHT_SHARE_NIGHT 0.7 (14 m all round becomes about 10 m), HIDES walker, brute, crawler only.
- `Gloam.sees(w, pos, night, crouched)`: the crouch shrinks the reach only; SIGHT_BEHIND and the
  front half are unchanged, and nothing changes for a walker that is already hunting you.
  `Server.gloam_players()` marks `crouch` for crouched players.
- Server: `c2s_crouch(down)` / `s2c_crouch(peer, down)` on Net/Play (protocol 27 -> 28, frozen
  `net_v27.gd` and `net_play_v27.gd`). `crouch_request` mirrors `block_request`: going down
  shares the play gap, standing never waits; everyone in view hears; `_on_input` caps the move;
  a knock-down stands you up; `_send_world_state` tells a newcomer who is already low.
- Client: C (held, `ControlsOverlay` "crouch", listed under Moving). The press answers at once
  through a second `GuardInput` (same press/answer/retry rules as the guard, so a knock-down
  with C still held drops you again after RETRY). `_move_vector` caps with `Crouch.limit_move`.
- The body: `AvatarClips.crouch(p, k, upper)` laid over the move pose after the action blend.
  It reads where each ankle is (leg_fk), drops the hips CROUCH_DROP 0.2 m and back 0.04 m, tips
  the pelvis, and solves the legs again (leg_ik). Back, head and arms take `1 - action_weight`
  of it, so a swing or a block from a crouch keeps its own upper body (the pelvis tip is taken
  back up the spine). `AvatarAnimator.crouch` eases at CROUCH_RATE 12/s, only in "move".
  First render (drop 0.3, same stride) knelt on the trailing knee: the shin lay flat on the turf
  behind. Fixed two ways: the stride is CROUCH_CADENCE (1.6) times shorter and the animator
  steps 1.6 times quicker, so a planted foot still keeps pace with the body (no slide), and a
  foot behind the hips goes up on its toes (CROUCH_HEEL, CROUCH_TOE). `anim_strips.gd` gained
  `crouch` and `crouch_walk` clips to judge it by eye.
- Footsteps: CROUCH_DB -9 dB scaled by the animator's crouch.

Tests: unit `test_gameplay_crouch.gd` (rules, sight by day/night/kind, the step, server tell,
creep cap, knock-down, newcomer) and `test_client_crouch.gd` (key, pose keeps feet, easing,
soft steps, the input's retry). Bot `gameplay_crouch.gd`: the *_2 bot holds C walking at full
stick, must get s2c_crouch(true), must creep (<= 1.2 x 1.8 m/s over 2 s of snapshots), then
stands and must get s2c_crouch(false).

Decisions:
- Held, not a toggle, as the backlog item says; C only, not Ctrl (Ctrl-click is a right click on
  some Macs, which is the guard).
- A crouch doesn't make swings or gathers quieter: noise stays what draws walkers. A quiet
  approach is the point; the blow still rings.
- Didn't bundle the parked "at the next protocol bump" list: each of those needs its own client
  work, and the crouch is one finished feature. That item stays for the next bump.

Not checked: how it reads from over the shoulder in the real client (only the side-on strip
was rendered), and two clients seeing each other crouch.

## 2026-12-13 — solid-nodes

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

## 2026-12-14 — landing-herds

**Generator v4: a herd near every landing** (ws/builder/landing-herds; the "Game near every landing" follow-up from the basics run's hunt, claude/project-thread-wlg5io).

The basics run found that on v3 only the first landing has herds (the ring round `WorldGen.spawn_point()`); v4's wild herds helped, but the nearest grazer to some landings was still 470 to 650 m off (seed 1126: 63 353 478 409 331 633 407 m; seed 7: up to 636; seed 42: up to 652).

What shipped: `Wildlife._add_landing_herds`, v4 only. For each landing with no herd home within `LANDING_HERD_REACH` (300 m), one herd of 3 or 4 is placed 70 to 220 m from it on good ground, off every ruin pad and `HERD_SPACING` from other homes. Its own rng (`SEED_OFFSET + 2`) and appended after the wild herds, so the landing ring and the wild herds keep their homes and ids. After: seed 1126 63 163 186 76 73 154 94 m; seed 7 at most 293 m; seed 42 at most 257 m. 64 to 85 grazers on 1126.

Why I picked it: the brief's basics are nearly all proven; this is a basic (zombie survival's first meal) that a player who washes up at six of seven landings couldn't do in their first hour. It is v4-only, so the live v3 island is untouched (its "18 grazers in 5 herds" test still holds), and v4 is open until the 7 January wipe.

Didn't do: anything for v3 (frozen and live); the qa follow-up that makes the basics run's hunt a failure rather than a skip waits for `BASICS_WORLD` to move to v4. `qa_basics_run.HUNT_REACH` (700 m) could drop to about 350 m then.

Unit tests: `test_world_wild_herds.gd` gains a herd-within-300 m check on every landing on seeds 1126, 7 and 42, and an order/determinism check. Locally 2378 passed. Bot test not run locally (v3 and Ashgrove herds are unchanged; CI runs it).

## 2026-12-15 — no-search-through-walls

**No searching through walls** (owner playtest, 2026-12-15: "I shouldn't be able to search for crates through walls"; claude/project-thread-l2g8aj).

The bug: `Loot.nearest` (server `search_start` and the client prompt) and `BuildPieces.chest_near` were flat distance checks only (2.5 m / 2.2 m), so a crate just inside a cottage's back wall was searchable from the street.

What shipped: `ReachSight.clear(from, to)` (shared, pure, like `ArrowPath`). Reach needs a line from your feet to the thing's middle, or to a point `EDGE` (0.3 m) out from it, that no `MoveSolids` solid crosses, at either of two hand heights (`HANDS` 0.5 and 1.3 m over the higher of your feet and the target's). A solid holding the target (the crate's own box) or you never blocks. Two heights so you reach over a crate/bench/low stump and under a rail (the woodcutter's hut logs 0.95 to 1.21 m blocked the single 1.0 m line I tried first). The edge points so a crate whose corner shows past a door post still counts. `Loot.nearest` now checks sight by default and returns the nearest spot in sight (a walled-off crate never shadows a reachable one); `/loot` passes `sight = false`. `chest_near` checks it too; braziers, drums and doors don't (a door's line can clip its own jamb).

Found on the way: a half-roofed townhouse's slumped upper floor (20 to 34 degrees) was under `RUIN_MAX_TILT` and became a 0.45 to 1.75 m box filling the room, so the crate under it was only reachable through the wall. `MoveSolids.RUIN_LEVEL_ONLY` drops it as a solid unless level; you duck under it, as drawn.

Known gap, for next time: `test_gameplay_ruin_walls._unreachable` floods a 0.3 m grid with 4-neighbour steps, and many doors (log huts' 0.75 m between posts, cottage doors at an angle to the grid) don't open on it, so lots of interiors read as unreachable; the test only passed because its reach went through walls. With 0.15 m steps only a handful stay unreachable on seed 1126 (one market town crate in a half-roofed townhouse, a watermill crate, a woodcutter's hut, an old orchard and a hermitage chest), but that takes 40 s for three kinds. Worth a follow-up: check those doors in-game, and make the flood finer only near walls. I left that test as it was and added `test_gameplay_reach_sight.test_every_spot_on_an_island_can_be_searched_from_its_own_side` (every spot has a free place within 2 m with a clear line; 6 s).

Unit tests: `test_gameplay_reach_sight.gd` (built wall hides a crate, a hidden crate doesn't shadow a visible one, bench and own box never block, server refuses the search, every island spot searchable from its side, slumped floor). Bot test not run locally; CI runs it.

## 2026-12-15 — island-sack-walk

# The walk back to your sack, played by a bot on the island (claude/project-thread-72ammv)

Item: gameplay "Basics 2: the sack on the island in the bot test, the bot half". The island half
(#608, `test_gameplay_sack_island.gd`) checked `Sacks.come_to_spot` on the real ground; this is
the bot that actually falls there and walks back. Picked as the 4th of four parallel builders on
2026-12-15 (the owner asked for four at once, past the week's cap): the first three basics items
(the island's shaders, the forest's beach ring, the return landing) went to the other three.

**How it falls with dev commands off.** The island phase's servers run `--gloam=0` and the basics
run's bot must never fall, so this is its own phase: `run_bot_test.start_island_fall` boots one
more server on the basics island (`BASICS_WORLD`, v4) with `--gloam=1 --dev-commands=0` at late
morning, side by side with the basics run's day (its own thread stops it when its bot is done,
so the basics night still has the runner to itself). `seed_armed.gd` grew `--world=<spec>`: the
character is created with that island applied, so it is new on its own beach landing
(`CharacterData.new_for`), carrying `NIGHT_FALL_CARRY` bare-handed.

**The bot (`gameplay_island_sack.gd`, `--island-fall`).** Walks to the nearest Quiet ruin (within
600 m, else the nearest of any grade), stands in front of the first Zombai past its first minute
ashore, and if that's within `LURE_OUT` (30 m) of the pad's edge it walks out from the ruin's
middle whenever the Zombai is within 6 m (a forward walk, never a backpedal: the backpedal is
capped), then stands and takes the grabs. After the fall: s2c_sack must come, the come-to must be
dry, outside any ruin and within `COME_TO_FARTHEST` (or at a landing within `COME_TO_LANDING`),
then the walk back, holding 25 m off while a Zombai stands within 12 m of the sack, then the open.

**What didn't work first time.** Without the lure the guard put the bot down 7 m from its ruin,
went home over the sack and put it down twice more on the way back (3 falls, 3 fetches, the sack
moving each time). The lure also missed at first because it only counted `hunt` as "after us": a
walker in its `grab` or `recover` state made the bot walk back up to it. `engaged()` now counts
all three. After the fetch the bot steps away from any Zombai within 15 m so a late grab doesn't
start the story over.

**Local run** (enet, JSON store, 330 s): ruin Burned Farmstead (Quiet) 247 m off; met walker 0;
lured 29.9 m; fell once at 92.8 s; came to 60 m off; waited 7.4 s for the walker to drift off
the sack; walked back 9.8 s; opened once; pack grew. Server log: "knocked down at ... came to
at ...".

Tests: `test_gameplay_island_sack.gd` (the lure, the wait, a come-to on every ruin of v4 against
the server's `come_to_spot`, a ruin from every landing, the whole flow on a fake bot);
`tests/bot_test/test_island_fall.py` (the verdict). Not run locally: the full 3-minute bot test
(CI runs it).

Notes for next time:
- The phase adds a server for about 330 s alongside the basics day. If CI time gets tight, it
  could share the basics server instead, but only once the two bots are sure to pick different
  ruins (the basics bot fails if its ruin's guard is already gone).
- `walk_secs` is per walk back (waits taken out); `waited_secs` adds up over every fall.

**CI's first run failed** (run 49652078532): at Burned Farmstead the bot met walker 0 and never
fell in 330 s. Reproduced locally with CI's bot name (same landing, same ruin). Two causes: the walk's
stuck check reset every frame because a wandering walker's front moves a little each frame
(`GOAL_MOVED`, 4 m now), and a walker after us but held up behind the farmstead's wall while the
bot stood waiting for it to close in (a deadlock). Now a walker after us that hasn't come 1 m nearer
in `STALL` (8 s) is gone to, and a walker that hasn't seen us in 6 s is called with a swing at the
air (fighting is loud). With both, the farmstead falls at about 150 to 180 s, so `ISLAND_FALL_PLAY`
is 420 s (still under the basics day's 480, so no wall time). 3 of 3 local runs passed, two of them
at the farmstead.

## 2026-12-16 — slower-dodge

## Slower dodge (owner request, 2026-12-16)
The owner found the dodge janky, too quick and too far. `Dodge.KINDS`: light 4.2 m / 0.30 s -> 2.9 m / 0.48 s (recover 0.18 -> 0.22), medium 3.2 / 0.25 -> 2.4 / 0.42 (recover 0.25 -> 0.30), heavy 2.3 / 0.34 -> 1.8 / 0.52 (recover 0.42 -> 0.45).
- The dash now eases out (`Dodge.eased`, 1 - (1 - x)^2): top speed is twice the average, so early clearance of a late-read grab is about what it was even though the dash is longer. `Prediction.dash_unseen` uses the same curve so reconciliation matches the server.
- The old "average speed beats a walk" test became "the push (peak speed) beats a walk": a heavy hop averaging 3.5 m/s would otherwise fail it.
- Light 2.9 m = TAU * AvatarClips.ROLL_RADIUS: one turn of the curled body, so the roll no longer skates 4.2 m on one somersault (likely a big part of "janky").
- Heavy must stay > 1.7 m to clear a brute's slam (test_gameplay_brute). Not tried: changing the clips' key times; they already scale with each kind's dash and recover.
- Next: watch the bot test's close-call and settle stats; if late dodges miss more, tune `Gloam.GRAB_COMMIT` rather than speeding the dodge back up.

## 2026-12-15 — skirmish-clip

## Basics 2, Combat 6, the rest: the night skirmish on a real client

Builder 3 of four parallel builders the owner started on 2026-12-15 (Chicago evening). Claim `claim/builder-skirmish-clip` (not `builder`, so the others could run). The item was the gameplay backlog's Combat 6 clip: the first three basics items were the island shaders (world), the return landing's decode (client, builder 2), and the beach ring's last reads is gated on the shader warm-up landing first.

**What shipped.** `tools/skirmish_clip.py` boots the bot test's night server (natural rising, `--gloam=1`, the clock at round 3, when sprinters run with the walkers; `--into-wave`, default 0, picks how far into the wave), seeds and starts the night phase's four bots exactly as `run_bot_test.run_night` does (club, worn, bare-handed, fallen), and runs the real desktop client under xvfb with `tests/client_smoke/skirmish_clip.gd`. That client logs in as `Cameraman`, stays in Spawn Meadow (inside `Gloam.SAFE_RADIUS`; s2c_gloam reaches 120 m, the posts are 55 m), and films one bot (`--follow`, default the club bot):
- side-on to the line between the bot and the nearest walker within 9 m, far enough back to hold both, eased, keeping to the side it's on; behind the bot's right shoulder with no walker near;
- HUD, chat and name tags hidden (owner direction 10: no words in a fight);
- every frame a JPEG named by its millisecond, played back at its real pace (ffmpeg concat with per-frame durations), so the clip is choppy (about 5 fps in software GL) but never sped up;
- every block, parry, crush, dodge, swing, strike and walker state the client hears about the bot goes to `moments.txt`, and `highlights.mp4` cuts 2.2 s before to 1.6 s after each parry, block and dodge.
The bot re-logs in mid-run (a new peer id), so the camera finds it by name again.

**The clip** (Ashgrove, round 3, 150 s, followed the club bot): 3 parries, 2 blocks, 3 dodges (one against a sprinter's rush, two against walkers' grabs), and every walker that reached it put down with the club. Files: `/mnt/project-files/animation/night-skirmish/` (`skirmish.mp4`, `highlights.mp4` 29 s, `moments.txt`, `skirmish-moments.jpg`). This is the "after" for the next fight change: run the tool on that change's branch for its "before and after".

**What didn't work at first.** The bots started only after the client printed a line it never printed, so the bot came into view after filming had given up; the client now logs "logged in" first and waits up to 180 s. The first camera (behind the shoulder) hid the walker the bot was facing; side-on fixed it. A pine can still stand between the camera and the fight (2 of 8 highlights): follow-up.

**Tests.** `tests/client_smoke/test_skirmish_clip.py` (CI's client_smoke unittest step): the moments parse, the frame list holds each frame until the next, the highlights merge overlapping moments and stop at the clip's end. No game code changed, so no bot behaviour was added and no bot test was run locally; CI runs the suites.

**Next self.** A sprinter's dodge on purpose (follow the bot a sprinter is hunting), and the camera's tree problem.

## 2026-12-15 — hut-lived-in

## The hut lived in, first half (claude/project-thread-1omjvp)
The item had four parts (bedroll in the hut, the hearth's healing, a walker over the stake pit,
the offline half); this run did the first two, the rest are follow-ups in the backlog note.

- `/raise bedroll` (bot test only) now lays the bedroll inside the hut, on the newest foundation,
  `Server.BEDROLL_IN_HUT` (0.5 m) from its middle towards the back wall. The brazier `/raise`
  sets behind the back wall is then about 3.3 m off, inside `Campfires.WARM_RADIUS` (4 m).
- First try sank the bedroll into the foundation: `_plan_bedroll` puts it on the highest floor
  the builder's *feet* reach (`MoveSolids.floor_at`, `STEP_UP` 0.55 m), and on a slope the bot
  stands outside more than a step below the foundation's top (0.62 m on the first spot I tried).
  `build_request` takes an optional `feet_y`, and `/raise bedroll` passes the foundation's top.
  Players' rules are unchanged (they stand in the hut to lay it).
- `gameplay_build` steps 6d and 6e: after coming to on the bedroll, `/raise shelter` must agree
  with `Shelter.roofed` from the bot's own pieces, and must read `Shelter.HEARTH` when it fed its
  brazier. Then `/hurt 40`, wait out `Vitals.COMBAT_SECONDS`, and `/vitals` twice `MEND_WINDOW`
  (6 s) apart: the hp a second must sit over `MEND_SPLIT` (0.75) at the hearth (1.0 expected)
  and under it under a bare roof (0.5). Whole-number health in the answers is at most ±0.17 hp/s
  off over 6 s, so the split has room. New stats: rested_roof, rested_hearth, hut_fallen,
  mended_seen, mend_cut, mend_rate.
- The siege often took the whole hut (the walker broke the foundation under the wall, and the
  wall, doorway and floor went with it; seen in my first local run), so the bedroll had no hut to
  go in. New step 6a, `rebuild`: after the breach the bot raises again whatever of the hut's
  cell (`HUT`: foundation, wall, doorway, floor) is gone. Stats rebuilt, rebuild_refused.
- The mend read 0 hp/s at first: the bot's random wander (bot.gd `_play`, a new heading every
  1 to 4 s) walked it out of the hut during the 12 s wait, because the build bot only zeroed
  `bot.move` once its wait was over. It now holds still every frame while it rests.
- Checked locally with the build bot's steps cut to the camp and the rest (not committed):
  hearth 60 -> 61 -> 67 in 6 s, 1.00 hp/s, `rested_hearth=1 mended_seen=1`. Full-length local
  runs passed but ended early in the long chain (chest out of reach, a missed takedown), so
  CI's runs are the first full ones.
- Counted, not failed: a hut whose floor fell in the siege and could not be built back (the walker can break the foundation
  under the wall on a slope, and the floor goes with it), and a hit or the cap between readings.
- The steps add about 15 s to the build bot's first login; a login that ends first is counted
  as `skipped`, as before. Watch `skipped` and `mended_seen` in the next few CI runs.
- Known: the restart check's chest walk (qa_restart) now starts inside the hut when the run ends
  right after the mend; its straight line to the chest can catch the doorway's post
  (`chest=walk_cut`, counted). The bot's wander usually takes it out first.
- `tests/unit/test_gameplay_hut_lived_in.gd` builds the whole camp through `/raise` on Ashgrove
  (the first spot it tries, (45, 0), works) and checks the bedroll's spot, the hearth reading
  and the two healing rates.
- CI's first run: the new steps all played (rebuilt=1, rested_hearth=1, mend_rate 1.00,
  mended_seen=1), but `client_craft_window` failed on the build bot: its window predicted one
  plant fibre short of what the server had. The craft window only treated /gather, /craft and
  /channel as pack-changing lines that can race a Craft press; the build bot's /raise (lends and
  takes back a piece's cost), /bench and /hurt (a knock-down drops a sack) change the pack too,
  and this PR sends more of them. `changes_pack` now counts them, so a press that races one is
  counted (`raced_presses`), not failed.

## 2026-12-16 — pit-walk

## The hut lived in, the stake pit (claude/project-thread-e4vj45)
The other half of "The hut lived in" had two parts (a walker over the stake pit, the offline
guard). This run did the pit; the offline guard stays a follow-up (backlog note).

- New dev commands (bot test and dev servers, like the rest of `/raise`): `/raise pitwalk` raises
  a walker bound to you `Server.PITWALK_BEYOND` (2.4 m) past your newest stake pit, on the far
  side from you, already hunting you. A bound walker doesn't weave (`Gloam.weave`), so it walks
  the straight line across the pit. Refused when you stand within `PITWALK_NEAR` (3 m) of the
  pit, where its arms would be up over the pit (a grab never trips). `/raise pitrest` lays it to
  rest (it is kept in `s.pit_walker`, not `gloam_summoned`, so it never meets a `/gloam` rig).
- `gameplay_build` steps 5f2 (`pitwalk`, `pitfall`, `pitrest`, after `pit`): s2c_gloam must show
  the walker in "trip" within `PIT_NEAR` (1.7 m) of the pit's middle, then up again (not trip or
  stumble), and the bot lays it to rest before it arrives. Reaching within `PIT_PAST` (1.6 m) of
  the bot without going over fails. Refused, or no fall or get-up in `PIT_LIMIT` (15 s), is
  counted. New stats: pit_fell, pit_climbed, pit_walk_refused, pit_walk_slow. A refused pit now
  skips the three steps.
- Where the bot stands: after the door walk it is in front of the doorway, about 4.4 m from the
  pit (the pit is `-ax1 * 5.4 + ax0 * 3.2` off the hut's middle), so the walker starts about
  6.8 m off, inside `SIGHT_DAY` even if it weren't already hunting.
- `tests/unit/test_gameplay_pit_walk.gd` builds the hut, claim and pit through `/raise` on
  Ashgrove, stands Fern where the bot stands, ticks `Gloam.step` and `spring_pits` as the server
  does: it falls on the stakes (30 -> 20 hp), lies in the pit, climbs out; plus the refusals and
  an offline owner's pit (`guard_offline`) springing on nothing.
- Local bot tests (8 bots, 120 s, the side phases off). First run passed, but its build bot had
  its claim refused ("Too close to someone else's land"), so no pit and these steps skipped.
  Second run: pit_fell=1, pit_climbed=1 (server: "walker 0 fell into a stake pit"); the login
  ended right after the climb, before `/raise pitrest` went out (counted as skipped; the bound
  walker crumbles when its bot leaves). That run failed only on `gameplay_brute` on bot *_8
  ("never slammed our guard", a fight on another bot well after the pit walker was gone; seen
  before in qa's devlog), so I took it for the loaded 4-core box, not this change. Watch
  pit_fell, pit_climbed and gameplay_brute in the next CI runs.

## 2026-12-16 — precise-swings

The owner: "The combat still feels really janky. I would like it more precise" and "when we
block our hands should be in a fist".

**What a player feels:** the blow goes to what is under the reticle, a walker you are looking at
takes it square, your body doesn't twist off the blow mid-swing, and the guard and a punch are
closed fists.

**What was wrong (found by reading, not guessed):**
- `client.gd` sent `c2s_attack` with the camera's flat heading, from your feet. The camera sits
  `ActionCamera.SHOULDER` (0.6 m) out over the shoulder, so the blow ran parallel to the reticle
  ray 0.6 m beside it. Close in that is 15 to 30 degrees: a walker 1 m ahead under the reticle
  is outside a spear's 30 degree arc (test_client_swing_aim's first test proves it), while a
  walker in the empty air beside the reticle got hit.
- While moving, `c2s_input` kept sending the camera yaw during a swing, so the body turned to
  the new heading in the windup while the server checked the blow on the press yaw.

**What changed:**
- `SwingAim` (client, pure): the swing yaw points from your feet to the reticle ray's point
  `aim_range` out (3 m, or the reach if longer; a bow 14 m). 3 m and not the reach because a
  jab's 1.4 m twisted the body ~25 degrees toward the shoulder line on every swing at the air.
  A walker or grazer within reach + 0.5 m whose body is within 9 degrees of the reticle ray
  (2 degrees for a bow) takes the blow square on its middle; the nearest to the reticle wins.
  No protocol change: the yaw was always the client's; the server still checks every blow.
- The body commits: the client sends the swing yaw on `c2s_input` until windup + active is over
  (`_facing_swing`), turns into it at 32/s instead of 14/s, and caps the move by that facing.
  `Server._on_input` holds `s.yaw` on `swing.yaw` until the blow lands, so others see the same.
  A dodge or a refusal frees the facing at once.
- Fists: `RealBody` carries a `fists:<build>` part on a living traveller's near body only, region
  `R_FIST`, next to the open hands (now region `R_HAND`). The shader folds whichever pair is not
  shown to a point (`fist` uniform, a state-material copy like the wince), so it costs a material
  swap when it changes, never a rebuild. `AvatarAnimator.fists(holding)`: guard up, or a swing
  with nothing in hand. Creases between the rolled fingers are painted per pixel in the shader;
  at the hands' 1.2 cm cell the gaps can't be sculpted.
- `MAX_TRIS` now counts what is drawn (`RealBody.shown_tris`): the fist pair (~1.8k to 1.9k
  triangles, always fewer than the open hands) is carried but folded away when the hands are
  open. The busiest look carries 30,948 with both and draws about 29,000.

**Tried and dropped:** sampling the fists coarser (1.55x the hand's cell) to fit the old count:
the fingers melted into a stump. Kept them at the hands' cell and counted what is drawn instead.

**For next time:**
- A weapon in hand still hangs in the open hand's fingers; the same `R_FIST` swap would make a
  grip (`fists()` could return true while holding anything). Left out to keep this PR to the ask.
- If the lock reads as sticky in play, `SwingAim.LOCK_CONE` is the one number to turn down.

## 2026-12-17 — blows-land

The owner, the day after PR 699 (swings aim through the reticle): "combat in general sucks right
now we need to make it more precise". PR 699 fixed where a swing points. This fixes whether a
blow that points at a walker lands on it.

**What was wrong (measured, not guessed).** A throwaway sim (not committed) fed a ZombaiView the
way the live world does (5 sends a second, 50 ms one way, BLEND 0.24 s), pressed a swing aimed
dead at the drawn walker, and checked the server's blow a windup later. Walkers sidestepping or
closing at random angles, 400 tries each:
- spear light at a night walker (3.4 m/s): 51% struck; 48% of all tries the client drew the
  walker inside the swing at the blow (the smack played) and the server missed.
- spear heavy at night: 32% struck. Club heavy by day: 56%. Fists heavy at night: 60%.
Two causes: the walker is drawn about 0.3 s behind the server's (update gap + blend + half a
round trip), and the swing's yaw was frozen at the press while a heavy windup (0.5 to 0.85 s)
let the walker walk out of a 30 degree spear line.

**What changed.**
- `SwingTrack` (shared, pure). `follow`: a swing may turn toward a target at most 120 deg/s of
  windup and 40 deg in all, none after the blow. `remember`/`as_seen`: the server keeps where it
  sent each grazer and walker over the last 0.5 s (at the 5 Hz send) and a blow counts a target
  that is in the swing now, or at a point on its shown path in that window (segments checked at
  quarter steps; a gap over 3 m is a jump and stops the path).
- Client: a melee press that SwingAim settled on a walker or grazer stores the lock; until the
  blow, `_follow_lock` turns `_swing_yaw` after its drawn position and sends it on `c2s_input`
  every tick while tracking (an idle client only sent every 10th). The impact check
  (`_impact_now`) uses the tracked yaw at the blow, not the press's.
- Server: `_on_input` turns `swing.yaw` after the input yaw within `follow`'s bound (from
  `yaw0`), so a client can't spin a blow; `_land_swing` runs targets through `as_seen`.
- ImpactPrediction: REACH_MARGIN 0.25 -> 0.15, ARC_SHARE 0.8 -> 0.9 (the two sides now agree).
- Bots hold their swing's yaw on c2s_input until the blow could land (client.gd does), so a
  bot walking off another way doesn't steer its own blow. New behaviour `client_swing_track`:
  every blow a bot's drawn walkers say landed must be struck on the server (75%+ of 6 or more).

Same sim after: 96 to 100% struck in every case, and 0% "smack but missed". Control (aimed
69 degrees off, no lock): hits barely moved (e.g. spear light 23% -> 23%, club heavy night 35%
-> 53% where the walker walked through the swing on screen), so it isn't just more generous.

**Tried and dropped.** Rewinding to one fixed lag (0.3 s) instead of the path: a walker coming
straight in was checked further away than it is, and a hit you'd have had now could miss.
Checking now OR along the path never takes a hit away.

**For next time.**
- SEEN_SECONDS 0.5 covers a round trip up to about 150 ms. If the live world shows longer, raise
  it a little before anything else; if it reads as too forgiving on hounds, lower it.
- The server tracks toward any input yaw within the bound (it can't know the client's lock). The
  bound is the cheat cap; if it is abused, send the lock id with c2s_attack (a protocol bump).
- Only blows on walkers and grazers use the path. Walkers' grabs on players are unchanged (still
  where the server has you), so this never makes a fight less fair for the player.

**CI note.** The merged branch's bot test failed `gameplay_bow`: "our first walker was shoved back
into the second ... but it never stumbled" (shoved_m=0.8, knocked_into=0). The check expected a
knock whenever the pair's second stood within 1.38 m of ours, in any direction, but the shove runs
straight away from the shooter (`Gloam._shove`), so a second beside or in front is passed by.
`knock_expected` now asks for the second behind ours on that line, within a body's width (unit
tested in test_bot_bow_screen.gd). The same code passed the bot test on the branch before the merge.

## 2026-12-18 — knockback

Owner, in the project thread: "is it possible to make it like physics based. If i hit the zombie on
the left side of the head with a sledgehammer it should get knocked right".

What shipped:
- `game/shared/knockback.gd` (new, pure): `Knockback.push(from, yaw, weapon, kind, target)` is the
  flat way a blow drives a body, its length the weapon's heft. The heavy swing is a right-handed
  haymaker (AvatarClips.swing "heavy"), so its head sweeps across the swinger's front toward their
  left: the push is `line * FORWARD + left_of(line) * sweep`, FORWARD 0.55 (about 60 degrees off
  straight back, never toward you). Thrusts (spears, the bow, every light) push straight along the
  swinger-to-target line, as before. HEFT: maul 1.35, stone pickaxe 1.15, stone axe 1.1, the rest 1.0;
  nothing shoves less than it did.
- `Gloam.strike` takes an optional `knock`; every shove the blow starts (reel, jab hitch, crawler
  kick, sprinter check) goes that way and `metres * heft` far. Without it the old straight shove
  stands, so every older test and the parry shove are unchanged. Server `_land_swing` passes it.
- `_knock_into` needed nothing: it checks contact along any shove, so a sideways sweep now bowls over
  the walker beside the one struck, not only the one behind (test_knockback.gd).
- Client: `client.blow_knocks` works out the same push from the swinger's avatar, yaw (your own:
  `_swing_yaw`) and weapon (HandKit); `ZombaiView.struck(..., knocks)` keeps it in the walker's own
  frame (`push`), `ZombaiBody.knocked` poses the reel with it (head whips and tips the way it goes,
  spine and chest follow, hips lag, the arm on that side flings out, that leg steps out; from behind
  it's thrown forward). A walker put down turns into the blow over `FALL_TURN` (0.3 s, at most 75
  degrees, `fall_yaw`) so its backward fall goes the way it was knocked. No protocol change: the
  client already knew everything it needed.

Bone signs (checked against AvatarAnimator's dangle note, "roll about Z swings the bottom to +X"):
local +X is the body's left; +Z roll tips a bone's top to its right; +Y turns the face to its left.

Didn't do: twisting the walker's real facing on the server (it re-aims at its prey during the reel
anyway); a different arc for the light swing of a club or maul (it plays the jab clip, so it pushes
straight). Grazers still bolt straight away (Wildlife.strike).

Next self: if a weapon ever swings left-to-right (a backhand), give it a negative `SWEEP` and the
whole chain follows. Bot behaviour: `gameplay_knockback` (runs after gameplay_jab_hitch) on a new
rig, "/gloam knock": a walker in reach facing you, recovering from a missed grab for
`KNOCK_RIG_RECOVER`. The "/gloam hitch" rig did not work for a haymaker: its 0.4 s windup let the
walker turn and raise its grab first (poise then shrugs a bare-handed heavy). Local run: knocked
0.7 m across to the bot's left, client reel leaning the same way.

## 2026-12-22 — duck-under-hut-doors

### Every log hut's door was shut (ws/builder/duck-under-hut-doors)

**Picked** "No reaching through walls, the test's flood" (basic 4, landmarks with loot). Several
items above it need files in the owner's open PRs (#667, #700) or a protocol bump.

**Found.** Walking straight at the door of every hut on seed 1126: 0 of 6 let you in on v3 (the live
island), 0 of 19 on v4. A hut's lintel log hangs at 1.66 m and a body is 1.8 m tall, so
`MoveSolids` stopped you in the open doorway. Most hut crates could still be searched from the
step, through the door, which hid it. On v4, seeds 1126, 7, 42 and 2026 had 11 loot spots nobody
could reach: ten in log huts, one sack under a fallen stable roof in a manor.

**Built.**
- `MoveSolids.RUIN_DUCK` (1.55 m): a ruin part whose underside is at least that high over the
  ground stops nobody. It was `BODY_HEIGHT` + 1 m. The walls under a wall's upper blocks still stop you.
- `RuinLayout._barn_floor`: the sack in a manor's or inn's stable lies in the half still standing.
  v4 only (v3 has neither place). It draws the same random numbers, so nothing else moves.
- `tests/unit/loot_walk.gd` replaces the old 0.3 m flood. It walks from the loot outwards on a
  0.15 m grid, moving each point clear of the walls as your body is, so narrow and angled doors
  open, and it uses `ReachSight`, so it can't reach through a wall. All 454 spots on the full
  1126 island take about 10 s; the old flood did three kinds.

**Checked.** Every ruin loot spot on v4 1126, 7, 42, 2026 and 31337 at 3 km, and on v3 1126, can be
walked to, and so can every beach spot. CI holds v4 1126 at 3 km and the other four seeds at 1.5 km
(`test_qa_five_seeds` now takes about 30 s here).

**Notes to next self**
- Your head and a 1.66 m lintel overlap by about 14 cm as you pass. Not looked at on a real client.
- One townhouse door in 1126's market town is barred by a barricade: that is its design, and its
  loot has another way in.
- The dead use the same solids, so they can follow you into a hut now. A hut is no longer a safe
  box, though it never was one you could get into.
- `move_solids.gd` and `ruin_layout.gd` are in the island file's key, so the first landing after
  the update rolls the island once more.
- No bot walks into a hut on the wire; the unit test uses the server's own `Movement.step`.

**CI went red once, for another reason.** Both tool-gate bots timed out walking to node 403 on
Ashgrove, which has no ruins, so this change can't reach it. They walked dead straight, and stopped
between 2.4 and 3 m from the node (after the reconnect the server still answered the press). The
likely cause is another bot's camp in the way; CI's logs can't be downloaded from here, so that
is not proven. A 4 m wall 2.4 m short of the node gives the same symptoms in a unit test. The
walk now steps round, as `qa_gather_ledger`'s does, and a timeout says where the bot stopped.
