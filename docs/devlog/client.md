# Devlog: client workstream

Newest entries at the bottom. Each run appends what it built, what didn't work, and notes to its next run.

## 2026-11-22: Settings menu (ws/client/settings-menu)

**Why this item:** the top backlog item, client-side prediction, needs the server to echo the
last processed input seq in snapshots, which is `gameplay`'s protocol. I filed that request in
`docs/workstreams/gameplay.md` and took the next unblocked item, the settings menu.

**Built:**
- `game/client/settings.gd` (`ClientSettings`): mouse sensitivity (0.25 to 3x), invert Y,
  master volume, shadows (Off/Low/High = 0/60/120 m), draw distance (150 to 600 m). Saved to
  `user://settings.cfg`. Every value is type-checked and clamped on load, so a broken or
  hand-edited file falls back to defaults instead of crashing.
- `game/client/settings_menu.gd` (`SettingsMenu`): a centred panel. Esc toggles it in game
  (Esc first leaves the chat box if it has focus); the login screen has a Settings button.
  Changes apply live; the file is written when the window closes. Movement and mouse look are
  paused while it's open.
- `client.gd`: `look_delta()` (static, tested) applies sensitivity and invert; `_apply_settings`
  sets the master bus volume (muted at 0), `camera.far`, and the sun's shadow distance.
- Test hook `--open-settings` opens the window at start, for screenshots.

**Decisions:**
- Separate file from `client.cfg`, because the login screen rebuilds `client.cfg` from scratch
  on every connect and would wipe settings stored there.
- Shadow "High" equals the world's original 120 m, and draw distance defaults to the old
  600 m far plane, so nothing looks different until a player changes something.
- No bot behaviour: settings are purely client-side and never touch the server, so there is
  nothing for a bot to exercise. Covered by 6 unit tests and a manual screenshot instead.

**What didn't work at first:** `cfg.get_value(...) == true` raises a SCRIPT ERROR in Godot 4.3
when the stored value is a String (it doesn't just return false). The unit test still showed
`ok` because the runner ignores script errors; fixed with a `typeof` check, and asked `qa` to
make the runner fail on SCRIPT ERROR.

**Notes to next run:**
- If gameplay has shipped an acked seq in snapshots, do prediction next; otherwise take the
  minimap/compass.
- `tests/client_smoke/run.sh` (qa-owned) could also screenshot with `--open-settings`.

## 2026-11-22: Walk animation (ws/client/walk-animation)

**Why this item:** prediction is still blocked (no acked input seq on `main`; gameplay's
world-clock PR #8 is v2 and the director's pending backlog puts `ack_seq` in v3). The
director's unmerged PR #10 reorders my backlog with the sky-clock wiring and time-of-day dial
first, but both need #8 and world's #9 on `main`, and inventory/gather need gameplay PRs that
don't exist yet. Walk animation was the highest item in both the merged and the pending
backlog that is unblocked today, and the director ranks it above the compass, so I took it
over the minimap my last note suggested.

**Built:**
- `game/client/walk_anim.gd` (`WalkAnim`): one per avatar. Speed comes from how fast the
  *rendered* (already smoothed) position moves, so it works for every avatar including your
  own, with no server data. Gives bob (|sin| so it rises on each footstep), side roll, forward
  lean, and arm/leg swing, all scaled by speed / `WALK_SPEED`. Moves over 3 m in one frame
  (spawn snap from y=-100, corrections) count as teleports, not running. When stopping, the
  phase eases to the nearest rest pose instead of freezing mid-stride; idle avatars breathe.
- `client.gd`: `wrap_avatar()` puts `AvatarBuilder`'s output under a steady root as a child
  named `Body` and moves the `Label3D` name tag onto the root, so tags don't bob or sway.
  `avatars[id]` gains `body` and `anim`; `_process` steps and applies the anim after the
  position/yaw lerp.
- Tests: 7 unit tests in `tests/unit/test_client_walk_anim.gd`, and a bot behaviour
  `client_walk_anim.gd` that runs `WalkAnim` on the real snapshot stream for every other
  peer and fails on NaN/out-of-range poses or if no peer ever breaks into a walk. Bot run:
  ~24k poses per bot, max gait 1.0, all 8 bots ok, Postgres verify 8/8.

**Decisions:**
- The avatar meshes are world's (`game/procgen/avatar_builder.gd`), so I didn't add arms. The
  anim swings `ArmL`/`ArmR`/`LegL`/`LegR` if present; requested those in world's backlog.
  Until then the bob + waddle + lean carry it, and it reads well on the capsule.
- Wrapper node instead of animating the avatar root, because the root's position and yaw are
  owned by snapshot smoothing.

**What didn't work at first:** building a real avatar (or even a bare `Label3D`) in a headless
unit test prints `Parameter "m" is null` from the dummy renderer. Not a failure in the runner,
but noisy, so the wrap test uses a stand-in `Node3D` and skips the tag part when headless (the
smoke run covers the real avatar; checked its world screenshot: tag sits above the body).

**Notes to next run:**
- Footsteps are the natural follow-up: `WalkAnim.phase` crosses 0 and PI once per step; play a
  quiet procedural thud from `Sfx` for your own avatar only (added to backlog).
- If #8 and #9 are on `main`, do the sky-clock wiring next (director's #1). If prediction's
  `ack_seq` lands, prediction must keep the wrapper: animate `Body`, move the root.

## 2026-11-22: Sky on the server clock + time dial (ws/client/time-dial)

**Why this item:** gameplay's world clock (#8) and world's shared-clock sky (#13) are both on
`main` now, so the top backlog item (wire the server clock to the sky) was finally unblocked.
On its own it is three lines, so I shipped it together with the time-of-day dial (backlog
item 3), which is the visible half of the same feature: the sky and the HUD agree with the
server. Prediction is still blocked on gameplay's `ack_seq`.

**Built:**
- `client.gd`: `net.world_time` -> `_on_world_time` -> `DayNight.set_world_seconds` (exactly
  world's requested entry point). `DayNight.clear_sync()` on disconnect, so the login-screen
  sky falls back to the local wall clock (same epoch, no jump).
- `game/client/time_dial.gd` (`TimeDial`): a 40 px disk above the chat. Upper half is the sky
  in the phase's colour, lower half ground; the sun rides the rim by day (rises left, top at
  noon, sets right) and a crescent moon takes over at night (top at midnight). Readout next to
  it: `Day 86 · 04:46 · Night`. Redraws every 0.5 s (an in-game minute is ~1.7 s) and on every
  sync. All maths in static `TimeDial.state(world_seconds)`.
- `TimeDial.current_seconds()` honours `AIMMO_TIME_OF_DAY` pinning so screenshot dial and sky
  agree.
- Tests: 5 unit tests in `tests/unit/test_client_time_dial.gd` (sun/moon placement over a whole
  day, readout and phase labels, 23:59 edge, pinning, and the client's world_time handler
  driving DayNight, including a NaN). Bot behaviour `client_time_dial.gd` checks every real
  `s2c_world_time` against the clock and that each login got at least one sync. Bot run: all 8
  bots ok, 5 syncs each, Postgres verify 8/8. Smoke test passed; checked the world screenshot:
  night dial with the moon, sitting cleanly above the chat.

**Decisions:**
- The dial reads time through `DayNight` rather than keeping its own synced copy, so there is
  exactly one client-side clock (world's note asked for that).
- Phase colours are local constants in the dial rather than palette.gd, since palette.gd is
  world-owned; if world adds UI sky colours there, switch to them.
- No 12-hour clock option: 24-hour is unambiguous and matches `WorldClock.describe`.

**What didn't work at first:** nothing broke; I'd worried the dial's `Label` child would
inherit the anchored parent's size oddly, but placing it by position inside a fixed-size
Control is fine.

**Notes to next run:**
- Next unblocked items: gather interaction / inventory still need gameplay PRs; chat polish
  (timestamps could reuse `TimeDial.state(...).text` style in-game time) or the compass strip
  are good picks.
- The dial sits at a fixed offset above the chat panel (offset_top -316). If chat panel size
  changes, move the dial with it.

## 2026-11-22: Chat polish (ws/client/chat-polish)

**Why this item:** prediction still needs gameplay's `ack_seq`, and inventory/gather need
gameplay's inventory and node PRs (#22 is only node placement), so chat polish was the top
unblocked item. It also closes my own follow-up (fade the dial text with the chat).

**Built:**
- `game/client/chat_feed.gd` (`ChatFeed`): static `timestamp`, `escape`, `chat_line`,
  `system_line`, `alpha`, plus a small stateful `step`/`wake`/`append`. Lines look like
  `14:05 Ash: hello` with a dim in-game time read from `TimeDial.current_seconds()` (so pinned
  screenshots, the dial, and chat agree). Panel holds at 0.92 for 12 s of quiet, then
  smoothsteps to 0 over 1.5 s. Typing, settings open, or the mouse over the panel keep it
  awake; a new line or Enter wakes it. The time dial's label follows the panel's alpha, the
  disk stays. Log capped at 150 lines with `RichTextLabel.remove_paragraph(0)`.
- `client.gd`: `chat_panel` is now a field (was reached via `chat_log.get_parent().get_parent()`),
  `_update_chat_fade` each logged-in frame, placeholder mentions /help.
- Tests: 6 unit tests in `tests/unit/test_client_chat_feed.gd` (timestamps match the dial at
  every quarter hour, BBCode escaping incl. the rendered text, fade curve, wake rules, line cap,
  and the client's handler). Bot behaviour `client_chat_feed.gd` renders every real chat and
  system line through `ChatFeed` into a RichTextLabel and checks the exact parsed text. Bot run:
  8/8 ok, ~125 lines per bot, Postgres verify 8/8. Smoke passed; world shot shows `12:00` on the
  welcome line matching the dial's `12:00`.

**Decisions:**
- In-game time, not real time, for timestamps: it is the world's clock and everyone shares it.
- Fade to fully hidden rather than a ghost: the top-right help line already says "Enter to chat",
  and the screen is cleaner for screenshots. Hover brings it back.
- Escaping is now `[lb]`/`[rb]` (shows brackets exactly) instead of the old system-line
  replacement of `[` with `(`. The server strips brackets from chat already; this is defence in
  depth for names and system text.
- "/who display": gameplay's `/who` answer already arrives as a system line, so nothing new to
  build there; the placeholder hint makes commands discoverable instead.

**What didn't work at first:** calling `_on_chat` in a unit test plays `sfx_chime` outside the
tree, which logs an engine error that the runner counts as a failure; the handler test uses
`_on_system` instead.

**Notes to next run:**
- Bot run never hit the 150 cap or a faded chat (bots chat every 8 to 20 s); both are unit tested.
- Good next picks: compass strip, key rebinding, chat history on Up arrow. Prediction as soon as
  gameplay ships `ack_seq`.

## 2026-11-22: Compass strip (ws/client/compass)

**Why this item:** prediction still waits on gameplay's `ack_seq`; inventory window and gather
interaction still wait on gameplay (no `s2c_inventory` or gather RPC on main yet, only `/bag`
and node placement). The compass strip was the top unblocked item, and it serves the
Cooperation-first pillar directly: you can see where other people are and walk to them.

**Built:**
- `game/client/compass.gd` (`CompassStrip`): a 480x30 strip, top centre under the HUD line.
  Shows ticks every 15 degrees, N/E/S/W (N in ember orange), a dot per other player (opaque
  within 40 m, fading to 0.35 at 200 m), a chevron pinned to the near edge for players more
  than 90 degrees off your view, pointing the shorter way to turn, and an ember diamond for the
  Spawn Meadow (hidden within 12 m of it). Letters and ticks fade over the last 28 px of the
  strip so they don't hang half off the ends (first smoke shot had a clipped "E" and "W").
- Conventions: north = -Z, east = +X, headings clockwise from north. `heading(cam_yaw)` is
  `-cam_yaw`, which matches the client camera forward `(-sin(yaw), 0, -cos(yaw))`; the unit
  test checks that for 36 yaws.
- `client.gd`: `compass` field, built in `_build_ui`, shown on login and hidden on disconnect,
  fed at 20 Hz (`due()` throttle) from `other_positions()` (rendered positions of other avatars,
  skipping ones still parked at y=-100 before their first snapshot).
- Tests: 6 unit tests in `tests/unit/test_client_compass.gd` (heading vs camera forward,
  cardinals, left/right/behind placement, distance and edge fade, home marker, client feed).
  Bot behaviour `client_compass.gd` builds the marks from every real snapshot with a turning
  camera and checks one mark per player, all on the strip, dots at the true bearing, chevrons on
  the right side. Bot run: 8/8 ok, ~24k marks per bot (about half of them edge chevrons), up to 7
  other players seen, Postgres verify 8/8. Smoke passed; world shot shows the strip facing S.

**Decisions:**
- 180-degree span: matches a wide third-person view closely enough that a dot near the strip's
  edge is near the screen's edge too, and still leaves room to spread out a crowd.
- Players behind you are always shown (as chevrons) rather than dropped, because "where is
  everyone?" is the question the compass answers.
- No names on the dots for now: a crowd at spawn would turn into unreadable text. Logged as a
  follow-up (nearest-dot name) if it feels anonymous.

**Notes to next run:**
- Smoke test only ever has one player, so the dots are covered by the unit and bot tests, not
  the screenshot.
- Good next picks: key rebinding, chat history on Up arrow. Gather/inventory UI as soon as
  gameplay ships the RPCs; the compass can then mark nodes too.

## 2026-11-22: Press E to gather (ws/client/gather-prompt)

**Why this item:** gameplay asked for it ("Requests from other streams" come first), and
gathering is live on main through `/gather` only, which is a chat command, not a game action.
Prediction still waits on `ack_seq`, the inventory window on `s2c_inventory`.

**Built:**
- `game/client/gather_prompt.gd` (`GatherPrompt`), bottom centre above the chat line:
  "E  Gather Ember ash" for the nearest node within `ResourceNodes.GATHER_RANGE`; a seep in
  daylight shows dimmed "Ember-sap seep  only seeps at night" and E does nothing. Press or hold
  E: the client sends `/gather <kind>` as chat at most once per `PRESS_INTERVAL` (1.6 s, the
  server's 1.5 s cooldown plus slack, and above the 0.5 s chat cooldown), an ember bar fills over
  that interval, and the server's success line ("You gather 2 ash wood ... (6 in your pack)")
  becomes a toast "+2 Ash wood  (6)" that floats up and fades over 2.2 s. Replies still land in
  chat as before.
- `client.gd`: `interact` action on E in `_setup_input` (so key rebinding picks it up later),
  `_update_gather` each logged-in frame (ignored while typing or in Settings), `_on_system`
  hands lines to the prompt, hidden on disconnect, help line mentions E.
- Tests: 7 unit tests in `tests/unit/test_client_gather_prompt.gd` (reach, agreement with
  `Gathering.pick_target` on 180 positions, seeps at night, press interval, parsing every
  `Gathering.success` line incl. "spent", toast fade, the widget sending twice in 3 s of held E).
  Bot behaviour `client_gather_prompt.gd` runs the real widget on every bot, holding E whenever
  the bot stands still. Bot run (8 bots, 180 s, websocket, Postgres): 8/8 ok, 2 to 5 presses and
  2 to 4 toasts per bot, ~800 to 2200 prompt frames each, verify 8/8. Smoke passed.

**Decisions:**
- Send `/gather <kind>` of the prompted node, not bare `/gather`, so what you get is what the
  prompt said (nodes are 6 m apart and reach is 3 m, so the kind picks that exact node; the unit
  test checks it).
- Hold-to-repeat: holding E while standing at a node is the natural way to empty it, and the
  interval keeps it under the server cooldown so you don't get "Easy; you're still gathering."
- Parse the server's English success line for the toast. Brittle on purpose for now: the regex
  is unit tested against `Gathering.success` itself, so if gameplay rewords it the test goes red.
  Protocol v3 should replace this with structured data.

**Known gaps / notes to next run:**
- The client can't tell a spent node (no `s2c_nodes` before v3), so the prompt shows on it and
  the server's refusal explains in chat.
- The smoke test spawns in the cleared meadow centre, so no screenshot shows the prompt; layout
  is checked by unit tests only. If a playtester reports overlap with the chat, move it up.
- Good next picks: key rebinding (now includes `interact`), chat history on Up arrow.

**Update (same day, merge of main):** the director's gathering plan (#38) landed while this PR
was open: new top backlog item plus "How gathering feels" in the design bible. Resolved the
backlog conflict by keeping #38's order and marking the old gather item as this stopgap. Aligned
the stopgap with the bible: prompt reads "[E] Chop Ember Ash" / "Mine Stone Outcrop" / "Collect
Ember Sap", toasts read "+2 Ash wood (6)", and the changelog no longer mentions `/gather` (the
bible keeps it as a hidden debug command). Dropped my three follow-ups (v3 rewire, chop sound,
node highlight) because the new top item covers all of them. Re-ran after the merge: 154 unit
tests passed, bot test 8/8 with verify 8/8, smoke passed.

## 2026-11-22 (late): Over-the-shoulder action camera (ws/client/action-camera)

**Why this item:** the top item (gathering on protocol v3) is still blocked: v3 is not on main
(`PROTOCOL_VERSION` is 2) and building against a stub of messages gameplay hasn't written yet
risks a rewrite. The crafting window request is real, but the director placed the camera (owner
direction 2) above it and the roadmap orders "camera, then chat-to-UI, then crafting". So:
the camera, next unblocked owner direction.

**Built:**
- `game/client/action_camera.gd` (`ActionCamera`): pivot 1.65 m up, 0.6 m over the shoulder,
  3.5 m arm (wheel 1.5 to 6 m), pitch -1.25..0.85. Pure static maths for forward/right/look_dir,
  shoulder point, camera point, camera-relative `move_vector`, `facing_yaw`, `clear_arm`
  (samples the arm every 0.1 m against `Terrain.height` and rough columns for each resource
  node prop, `PROP_COLUMNS`), `ease_arm`, `follow`, `aimed_node`, `wants_capture`. `step()` is
  the one stateful bit: eased pivot (rate 16, frame-rate independent), shoulder swap slides over,
  arm snaps in instantly when blocked and eases out at rate 4, free-look keeps `heading` and the
  camera swings back on release.
- Facing: the server already takes the client's yaw in `c2s_input` (`s.yaw = yaw`), so while
  moving the client now sends `facing_yaw(camera heading)` instead of the move direction. That's
  real server-side facing for everyone, no gameplay change needed (backlog said "needs gameplay's
  facing-yaw input"; it turned out to already be there). Strafing and backing up keep facing
  forward.
- `client.gd`: cursor captured while playing, freed while typing, in Settings, or when the
  window loses focus (`get_window().has_focus()`); Esc still opens Settings, which frees it.
  New actions `free_look` (Alt) and `swap_shoulder` (V, saved to settings). Own name tag is
  hidden (it hung right in front of the camera in the first smoke shot). Help line shortened so
  it no longer runs into the top-left HUD at 1280 px.
- `game/client/reticle.gd`: thin ring and dot, turns ember orange when E would gather something.
- Look-to-interact: `GatherPrompt.target/update` take the camera eye and look direction;
  `GatherPrompt.pick` prefers the node within 28° of the reticle ray, else the nearest. Because
  the server's `/gather <kind>` takes the nearest node of a kind, an aimed node only wins if no
  closer node of the same kind is in reach (so the prompt never names a node the server won't
  take). Today nodes are 6 m apart with 3 m reach, so this almost never changes the pick; it is
  ready for v3's gather-by-id.
- Settings: field of view (55 to 100, default 70) and camera shoulder (right/left).
- World's gather-feedback PR landed on main while this was in progress, so after merging main
  the client now calls `NodeProps.set_highlight` for the prompt's target every frame (off while
  typing, on disconnect). It follows the reticle, so the node that glows is the one E takes.
  `play_hit` still waits for v3's `s2c_gather_result`.
- Tests: 12 unit tests in `tests/unit/test_client_action_camera.gd`. Bot behaviour
  `client_action_camera.gd` runs the camera behind every bot on real positions with a sweeping
  "mouse", checking never under ground, never inside a node prop, arm in limits, W along the
  look, aimed targets in reach.

**Didn't work first time:** `clear_arm` only kept vertical clearance, so against a cliff face the
camera sat exactly on the face (unit test caught it: arm 2.0 with a wall at x=2). Now it also
probes CLEARANCE further along the arm.

**Second thing that didn't work:** the first bot run failed with ~200 "camera inside ash/pine
node" frames out of ~200k: a bot gathering within 1.5 m of a tree and the "mouse" nodding down
lifts the camera into the crown even at the shortest arm. Pulling in can't fix that (only fading
the occluder could), so the behaviour now counts it as `unavoidable_inside_frames` (0 to 124 per
bot) and fails only when a shorter arm would have avoided the prop. From inside a crown you see
out through it (back faces are culled), so it reads as "leaves around the camera".

**Results (after merging main):** 191 unit tests passed (12 new). Bot test (8 bots, 180 s, websocket, Postgres):
8/8 ok, verify 8/8, ~25k camera frames per bot, ~36% of frames pulled in (mostly looking up
against the ground), min arm 0.35 to 1.1 m, look-to-interact target on 1.2k to 3k frames per
bot, all in reach. Client smoke passed; world shot shows the character left of centre with the
reticle (copied to the project's week-00 folder).

**Known gaps / notes to next run:**
- Flora that isn't a resource node (birches, boulders, the Props forest) doesn't pull the camera
  in yet; follow-up logged. Camera may clip a birch crown.
- Follow-up idea: fade a node's crown when the camera is inside it (needs a per-instance alpha
  from world's NodeProps, ask world).
- Prop columns are hand-measured from `node_props.gd` meshes; if world resizes props, update
  `PROP_COLUMNS`.
- Mouse capture under xvfb: the window never has focus, so the smoke shot runs with a visible
  cursor; the capture rule itself is unit tested.
- Next: the top gathering item as soon as v3 lands, else the pack window (chat-to-UI).

## 2026-11-23: keep PR #47 (action camera) current

PR #47 was green but one commit behind `main` (the integrator's changelog fold, docs only).
Per "finish before starting" I merged `main` into the branch and stopped, no new feature this
run. The merge touched no code (CHANGELOG.md, week-00 devlog, workstreams.md, deleted two other
streams' fragments), so I left the full unit/bot/smoke run to CI on the pushed head rather than
spending a local 3-minute bot run on an unchanged game. No review comments to address.

## 2026-11-23 (later): camera uses world's exact prop shapes (ws/client/camera-solid-props)

**Why this item:** the top item (gathering on protocol v3) is still blocked: `PROTOCOL_VERSION`
is 2 and there is no `s2c_gather_*` or `s2c_inventory` on main, so the pack window has no data
either. Requests from other streams come first, and world's close-up read request is a real bug
players can see (the camera ending up inside an ash crown or the lowest pine tier), so: that.

**Built:** `ActionCamera.inside_prop` now just calls `NodeProps.inside_solid(p, node, margin)`;
`PROP_COLUMNS` is gone. World's columns are bigger and scale per node (ash crown 1.92 m vs our
1.6 m, pine tiers from 1.15 m, stone 1.56 m tall, sap seeps now solid too), so the camera pulls
in a little more often near nodes. One unit test changed: "a flat seep doesn't block" is no
longer true (a seep is 1.3 m tall at the shoulder line), so the seep now sits in a dip below the
arm. New test `test_prop_shapes_come_from_world` checks the wide ash crown, node scale, seeps,
and that `inside_prop` agrees with `NodeProps.inside_solid` for every kind.

**Results:** 221 unit tests passed (with Postgres). Client smoke passed. First bot run: camera
behaviour fine (0 avoidable inside frames), but one bot failed `gameplay_chat_commands` "no reply
to /time after 4 tries". That is a chat-cooldown race between behaviours, unrelated to this change
(server log: the bot's `/time` never got through the shared 0.5 s cooldown on its first login);
logged as a request in qa's backlog. Second bot run (same commit): PASSED in 185 s, 8/8 verify, 0 camera failures, 495 to 1951 unavoidable inside frames per bot (bots standing under crowns, up from 323 to 1649 because the shapes are now the real, bigger ones).

**World's `camera_inside_mesh_with_client_columns` stat** is not 0 after the switch (3 to 109 per
bot). I checked why: it counts every look where the client arm ends inside a prop, including
looks where even `ARM_MIN` is inside, i.e. the bot is standing inside the prop's footprint (no
server collision with nodes, and stone's base is up to 2.3 m round inside a 3 m gather reach).
World's own check skips those (`arm > Cam.ARM_MIN`). With identical columns the only remaining
hits are those unavoidable ones (clear_arm only returns a length whose sample it checked with CLEARANCE, so an arm above `ARM_MIN` can never end inside a prop). Asked world to skip `ARM_MIN` looks in that stat so it reads 0.

**Notes to next run:** the gathering item as soon as v3 lands. Otherwise the crafting window
read-only (gameplay's request) or the F1 controls overlay (chat-to-UI, needs no server data).
A camera crown fade (world's per-instance alpha) is the real fix for standing under a tree.

## 2026-11-23 (night): the workbench window (ws/client/workbench-window)

**Why this item:** the top item (gathering on protocol v3) is still blocked: main is on
protocol v2, with no `s2c_gather_*`, `s2c_inventory` or `c2s_craft` RPC on `Net`. Requests from
other streams come first, and gameplay's crafting-window request is the only one left open.
It also does owner direction 1 (chat is for talking) for crafting.

**Fun, in one sentence:** you walk up to the bench, press E, and see at a glance how close you
are to your first axe ("Ash wood 2/3"), then craft it with a click, a knock-knock-chime and a
"Crafted: Stone axe!" pop-up, instead of knowing that a hidden `/craft axe` command exists.

**Built:** `game/client/craft_window.gd` (`CraftWindow`): "[E] Use Workbench" in the gather
prompt line when you are within `Crafting.BENCH_RANGE` and no node is in reach (the node prompt
wins). E opens a centred window: every recipe in `Crafting.RECIPE_ORDER`, each part as
have/need in green or red, a hint line (Ready / Need 1 ash wood / In your pack / craft
anywhere), and a Craft button enabled only when `Crafting.check` on the client's view is "".
E, Esc or Close shuts it; walking a metre past the range closes it too. Movement and the
camera are frozen while it is open and the cursor is freed (`window_open()` in client.gd).
New procedural `Sfx.craft()` (two wooden knocks and a rising pair), toast via
`GatherPrompt.show_toast`.

**Decision: make it work now, not read-only.** Gameplay asked for a read-only window until
`c2s_craft` exists, but the server already runs the real craft code for the hidden `/craft`
command, and the gather prompt set the precedent of sending a hidden chat command until v3.
So Craft sends `/craft <recipe_id>` and opening sends `/bag`; the replies are shown in the
window and kept out of the chat box (the window "consumes" only lines it was waiting for).
The window queues its lines and never sends faster than `CHAT_COOLDOWN` + 0.1 s; a line the
cooldown drops silently times out after 1.5 s (bag: asked again; craft: "The bench didn't
answer").

**The pack mirror:** with no `s2c_inventory` in v2, the client keeps a mirror only to light
the buttons: seeded from the login character's `inventory`, then updated from "Your pack: ..."
lines, gather successes ("(6 in your pack)") and our own craft successes. The server still
decides; a "You need ..." reply means the mirror was stale and triggers a fresh `/bag`.

**Tests:** 6 unit tests in `tests/unit/test_client_craft_window.gd` (pack text round trip for
every item, mirror equals the server after gather and craft lines, every row's reason equals
`Crafting.check` across packs and positions, refusals vs successes, one line per cooldown with
timeout retry, walk-away close). Bot behaviour `client_craft_window.gd` is passive (sends no
chat, since chat cooldown races already hurt the gameplay behaviours): it seeds the window from
login, feeds it every system line, and fails if the mirror ever disagrees with a real
"Your pack" answer (from gameplay_inventory's /bag) or if the axe row disagrees with the
server's "You need ..." refusal (from gameplay_crafting).

**Didn't work first time:** the Craft buttons stayed enabled for a moment after a press,
because the craft line sits in the send queue before it becomes the awaited line; `refresh`
now checks the queue too (`_crafting()`). The first screenshot showed the panel spilling off
the bottom (it grows down from a centre anchor), so it now grows both ways with a solid dark
panel.

**Notes to next run:** when gameplay's v3/v4 lands, replace the `/bag` and `/craft` lines with
`c2s_craft` and feed `s2c_inventory` to `seed_pack` (follow-up in the backlog). Then the top
gathering item. The F1 controls overlay is still the best no-dependency item after that.

## 2026-11-23 (early morning): item icons on toasts and the workbench (ws/client/item-icons)

**Why this item:** the top item (gathering on protocol v3) is still blocked: main is still on
protocol v2 (`GameConfig.PROTOCOL_VERSION := 2`, no `s2c_gather_*` RPCs). Requests from other
streams come first, and world's item-icons request was the only one still open.

**Fun, in one sentence:** every gather now pops a little picture of the log, stone or glowing
sap drop you just got next to "+2 Ash wood (6)", and every craft pops the tool you made, so the
reward reads at a glance instead of as a line of text; the workbench shows each recipe's
picture and an icon by every part.

**Built:** `game/client/icon_shelf.gd` (`IconShelf`). World's `ItemIcons.image` is slow (I
measured 12 ms at 24 px, 20 ms at 32 px, 74 ms at 64 px per icon here), so the client draws
every item at the two sizes it uses (32 px for toasts and recipe rows, 18 px for parts) on a
low-priority `Thread` that starts in `client.start()`, i.e. while you're on the login screen.
Drawing an `Image` touches no shared state; only `ImageTexture.create_from_image` runs on the
main thread, lazily, in `texture()`. If an icon isn't drawn yet `texture()` falls back to
`ItemIcons.texture` (draws it now), so it never returns null and the worst case is the old cost.
`client._exit_tree` joins the thread. I used my own cache rather than writing into world's
`ItemIcons._cache`, which is world's file and not thread-safe.
`GatherPrompt.show_toast(text, item)` puts a 32 px icon left of the text and centres the pair
(`icon_x`); gather toasts take the item from `parse_gain`, craft toasts from the recipe id.
`CraftWindow` rows get a product icon, and the parts line is built with `RichTextLabel.add_image`
instead of bbcode (`parts_bbcode` stays for tests and the bot); parts now carry `item`.
New test hook `--show-toast=<item>` shows a gather toast just before `--screenshot`.

**Didn't work first time:** the campfire's three parts wrapped onto a second line once each
had an icon; the window is 600 px wide now (was 520).

**Tests:** 7 unit tests in `tests/unit/test_client_item_icons.gd` (every item at every size,
same pixels as world's `ItemIcons.image`, threaded draw completes and joins, never null incl.
unknown items and an early stop, every resource kind's real gather line gets its item's icon,
icon/text centring, workbench rows). Bot behaviour `client_item_icons.gd` is passive: it starts
the shelf like the client and checks every real gather success gets its own icon (not the
bundle). Bot run: 4 to 9 iconed toasts per bot, shelf ready in 0.6 to 1.1 s with 8 bots and a
server sharing the CPU. Smoke passed.

**Notes to next run:** still the v3 gathering item first. When the inventory window is built,
use `IconShelf` and add its slot size to `SIZES`. The F1 controls overlay remains the best
no-dependency item.

## 2026-11-23: self-updating client (owner request)

**Why:** the owner had to download a new zip from the Releases page every time the client
changed. Now they install once and every launch plays the newest build.

**How:** the exported binary stays fixed; only the game pack changes. CI now also exports
`AiMMO-<os>.pck` per platform (about 260 KB, since all art is procedural) and `update.json`
(`build` = the CI run number, `engine` = `GODOT_VERSION`, per-file size and SHA-256), uploaded
last so a half-uploaded release is never offered. It bakes `client/build_id.txt` and
`client/update_url.txt` (`https://github.com/<repo>/releases/latest/download`) into the client.
At startup `main.gd` shows `Updater` (only in exported builds with a build number, never in
tests, bots, the editor or the server). It fetches `update.json` (6 s timeout), and if the build is
newer it downloads the pack to `user://updates/`, checks the SHA-256 and restarts the same
executable with `--main-pack <pack> -- --updated`. Godot then boots that pack as the whole game,
including the global class cache and autoloads.

**Tried first and dropped:** loading the new pack in-process with `ProjectSettings.load_resource_pack`.
New `class_name` scripts are not registered after startup in Godot 4, and we add classes almost
every PR, so the in-process route would break on the first new class. Replacing the exe itself
was also out (Windows locks a running exe; macOS app bundles need permission bits).

**Safety:** never downgrades (build numbers only go up). A pack that fails to reach the game
8 s after launch three times is skipped and not downloaded again until a newer build exists.
Offline, it boots the newest pack already downloaded. If `update.json` names a different engine
version, the player gets a "new installer, just this once" screen with a button to the
download page and can keep playing what they have. When the server refuses a login as "out of
date", an installed client restarts itself to update.

**Tested:** 10 unit tests in `tests/unit/test_client_updater.gd` (manifest parsing incl. path
tricks, every decide() branch, relaunch args). End to end by hand with a real Linux export:
build 1 binary + a local server offering build 2: it downloaded, restarted into build 2 (login
screen rendered), marked it good; second launch relaunched without downloading; offline launch
still booted build 2; a 30 MB slow download showed the progress screen. Packs export for all
three platforms with no errors. Windows and macOS were not run (no machines here); they use
the same `--main-pack` engine flag.

**Notes:** `OS.get_cmdline_args()` is empty in exported builds, so engine flags (like
`--rendering-driver`) are not carried over on the restart; players don't pass any. Bumping
`GODOT_VERSION` means everyone needs one new download (the engine is in the exe), so do it rarely.

## 2026-11-23 (morning): camera keeps out of decoration, bench glows, craft-window flake (ws/client/camera-clears-decoration)

**Why this item:** the top item (gathering on protocol v3) is still blocked: main is on
protocol v2. Three requests from other streams were open, all small and all from world (plus
one flake), so they come first. I shipped them as one PR: one feature (camera clearance for
decoration) plus the bench highlight wiring (one line) and a bug fix (the flake).

**Fun, in one sentence:** walking through the forest or past the lanterns and workbench, the
camera now slides in front of trunks and boulders instead of putting you inside a wall of bark,
and the bench lights up warm the moment you can use it, the same "this is ready" cue as a node
in reach.

**Built:**
- `ActionCamera.camera_solids(pos, radius = DIST_MAX + 3)`: `ResourceNodes.near + WorldSolids.near`,
  exactly as world asked. `client.gd` passes it to `cam.step`. Gathering and look-to-interact
  still use `ResourceNodes.near` only. `clear_arm` needed no change: `NodeProps.inside_solid`
  already dispatches on `columns`.
- `_update_bench` calls `Workbench.set_highlight(world.get_node_or_null("Workbench"), at_bench and free)`
  every frame, so it is lit exactly while the prompt shows (hidden while typing or a window is open).
- **Flake root cause:** not a race. The bot's window mirror never sends "/craft" itself (it
  only listens), while `gameplay_crafting` sends "/craft axe" on the same bot. `apply_line`
  only applied a "You craft ..." line when `crafted` named the recipe the window had sent, so
  another sender's successful craft was ignored and the next "Your pack" line disagreed. A
  unit test even asserted "a craft we didn't ask for changes nothing", which was the wrong
  call: "You craft" lines are only ever about your own pack. New `CraftWindow.crafted_in(text)`
  reads the recipe from the server's own success wording (`Crafting.success`), and
  `apply_line` uses it when nothing was sent. In the real client this also fixes a dev-command
  `/craft` leaving the window stale.

**Tests:** `test_client_action_camera::test_camera_solids_include_decoration` (workbench and
nodes are in the set, an arm backing straight into the widest decorative column pulls in before
it, both via `clear_arm` and a settled `step`), `test_client_craft_window::test_mirror_follows_crafts_it_did_not_send`
(every recipe, the exact flake numbers, axe vs pickaxe). New bot behaviour
`client_camera_solids.gd`: 8 looks a second through the client's own `camera_solids`, fails if
the camera ends inside anything.

**Not tested directly:** the bench highlight call has no unit test of its own (it is one line in
`client.gd` calling world's tested `Workbench.set_highlight`); the smoke run still loads the
client with it and fails on any script error.

**Notes to next run:** still the v3 gathering item first. If v3 is not on main, the F1 controls
overlay (third item, replaces `/help`) is the best no-dependency item.

## 2026-11-23 (evening): F1 controls overlay (ws/client/controls-overlay)

**Why this item:** the top item (gathering on protocol v3) is still blocked: `main` is on
protocol v2 (`GameConfig.PROTOCOL_VERSION == 2`). No open requests from other streams. The
last run's note said the F1 overlay is the best no-dependency item, and it is part of owner
direction 1 (chat is for talking), which is in Milestone 0's "done when".

**Fun, in one sentence:** a new player who wonders "how do I gather?" presses F1 (or clicks
"?") and sees every key as a keycap on one card, instead of typing a slash command into chat
or reading a 120-character line in the corner.

**Built:**
- `ControlsOverlay` (`game/client/controls_overlay.gd`): a centre window in the workbench's
  style. Sections Moving / Doing / Talking and menus; each row reads its key from the InputMap on
  every open (`key_text`), so the future rebinding window needs no change here.
- The default keys moved from `client._setup_input` into `ControlsOverlay.DEFAULT_BINDS` (one
  table; `install_input()` adds them). New action `toggle_controls` (F1).
- F1 toggles it (not while the workbench or Settings is open); Esc closes it first; it counts
  as a window, so the cursor is freed and movement stops while it is open. A "?" button sits
  top right beside the corner hint, which is now just "F1 controls · Esc settings". The chat
  placeholder says "F1 for controls" instead of "/help for commands".
- Test hook `--open-controls` opens it after login (for a future smoke shot).

**Tests:** 6 unit tests in `tests/unit/test_client_controls_overlay.gd` (every listed action
bound, key names, rows cover every key, a rebind shows the new key, hint has no /help, window
toggles). Bot behaviour `client_controls_overlay.gd`: each bot builds the real window, checks
every row has a key, and opens/closes it every 7 s while playing.

**Not done:** no smoke screenshot of the overlay (the smoke script is qa's; follow-up in the
backlog). The server's `/help` command still works for anyone who types it; that is gameplay's
to retire when every command has UI. `CHANGELOG.md` still mentions /help in old entries
(integrator only).

**Notes to next run:** still v3 gathering first. If v3 is still not on main, the time dial
hover tooltip (replaces `/time`) or the centre-screen system messages are the next
no-dependency slices of the third item.

## 2026-11-23 (night): timed gathering on protocol v3 (ws/client/timed-gathering)

**Why this item:** protocol v3 is on `main` now (`GameConfig.PROTOCOL_VERSION == 3`), so the
top item, blocked for three runs, is unblocked. It is the owner's top request.

**Fun, in one sentence:** pressing E at a tree now feels like chopping it: a bar fills over
exactly the server's time with "Chopping Ember Ash", the haul lands with a chop/clink/slosh
and a chime, holding E keeps you swinging with no dead time, and a spent tree visibly empties
after its last shake instead of a refusal in chat.

**Built:**
- `GatherPrompt` rewritten around the v3 channel: `decide()` (pure) turns E held/pressed,
  moving, the target and the channel state into start/cancel. Holding E chains gathers;
  pressing E again or moving cancels (locally at once, then `c2s_gather_cancel`); after a
  refusal or cancel, holding does nothing until E is let go (no hammering the server). An
  unanswered start is re-asked after `ASK_TIMEOUT` (1.5 s). The bar fills from
  `s2c_gather_begin`'s `seconds`. Toast from `s2c_gather_result` with the count from
  `s2c_inventory` (which the server sends first). `notice_text(reason)` gives short centre
  words for "full", "depleted", "day", "far", "unknown"; the server's longer line stays in chat.
- `target()` takes the set of spent nodes and skips them, so the prompt moves on to the next
  live node in reach; with only spent nodes in reach it shows "Pine is spent for now", greyed.
  `pick()` no longer avoids an aimed node whose kind has a nearer twin: v3 gathers by id.
- `GatherWatch` (`game/client/gather_watch.gd`): tracks everyone's running gathers and turns
  events into `play_hit` / `set_depleted` ops. The server sends `s2c_node_state` *before* the
  "done" end that emptied the node, so a depletion on a node someone is gathering waits for
  that end (max 0.6 s), giving world's "hit first, then depleted" order.
- `Sfx.haul(kind)`: wood thunk + bite, stone clink, sap slosh, each followed by a two-note
  pickup chime, ~0.46 s. One player per kind in the client.
- Chat: the server's echo lines for your own gather ("You start gathering", "You gather",
  "You stop gathering") are kept out of chat (`GatherPrompt.is_echo`). Gameplay can keep
  sending them; nothing else reads them except the workbench mirror, which still sees them.
- The workbench window now seeds from every `s2c_inventory` too.

**Tests:** unit: `test_decide`, `test_widget_runs_a_timed_gather` (start, no double start,
bar at half time, toast, chained next gather, cancel, no restart while held, refusal notice),
`test_unanswered_start_is_asked_again`, `test_spent_nodes_are_skipped`,
`test_watch_hits_before_depletion`, `test_haul_sounds`, plus the old target tests. Bot:
`client_gather_prompt.gd` rewritten to be passive: it feeds the real widget and watch every v3
event of the gathers `gameplay_gather_v3` makes on the same bot, applies ops to a real
NodeProps world, and checks bar, toasts, notices, spent nodes. It can't press E itself:
`gameplay_gather_v3` fails on any begin it didn't ask for. `client_item_icons.gd` now toasts
from `s2c_gather_result`.

**Not done / known:** no avatar gather swing yet (follow-up). The one `rpc_id` line that sends
the start in `client.gd` is covered only by the smoke run loading the client; the bot's
gathers prove the server side of the same calls. Other players' "done" ends shake the node
but make no sound.

**Notes to next run:** the avatar swing is the natural next slice (it finishes the top item).
Then XP (`s2c_xp`) once gameplay's v4 lands.

## 2026-11-23 (morning): the gather swing (ws/client/gather-swing)

**Why this item:** the top backlog items are done or in review except the XP items, which
need gameplay's protocol v4 (PR #89, still open; the procedure says never build on an
unmerged PR). The avatar gather swing is the last missing piece of the owner's top request
("gathering that feels like an MMO") and needs nobody else. qa's request (Medium shadows by
default) is a one-line fix, so it rides along as a bug fix.

**Fun, in one sentence:** when you press E at a tree your wanderer now turns to it and chops,
blow after blow, instead of standing still beside a filling bar; and you can see across the
meadow who is mining, chopping or collecting sap.

**Built:**
- `GatherSwing` (`game/client/gather_swing.gd`): per avatar, driven from
  `GatherWatch.running` (so it covers you and every other player in view). Three stroke
  styles: chop (ash, pine; 0.8 s, slow wind-up over the head, accelerating bite down), mine
  (stone; 1.0 s, higher and heavier, deeper lean into the blow), collect (sap; 1.4 s, hands
  low and forward, dipping). Blends in at 10/s and out at 7/s over the walk pose, both arms
  together. Only the rendered `Body` turns to face the node (root yaw stays the server's).
- `client.gd`: one block in the avatar loop after `WalkAnim.apply`.
- Settings: `shadow_quality` defaults to 1 (60 m) for new installs, per qa's request and the
  art bible's Medium default. Saved values are kept (`from_config` reads the saved key first;
  unit test `test_saved_high_shadows_are_kept`).

**Tests:** unit `tests/unit/test_client_gather_swing.gd` (facing maths, styles for every node
kind, stroke shape, blend in/out with no snap, turn relative to root yaw, no spin on top of
the node, the real rig's arms and body). Bot `client_gather_swing.gd`: every bot poses a real
rig for every avatar it sees from snapshots and v3 gather events, checks facing during
settled gathers, arm range per gather, blend-out within 1.5 s, and no NaN poses.

**What didn't work:** qa expected the 60 m default to cut the spawn frame's primitives. It
didn't: the smoke run (fresh settings, so 60 m) measured 1,998,157 noon / 1,999,513 night,
the same as the 120 m baseline plus world's ember veins. The forest is a handful of
world-spanning MultiMeshes, so the shadow pass can't cull them by distance and draws every
instance either way. The fix is world chunking its MultiMeshes (or casting no shadow from
flora), not a client setting. Told qa in its backlog. The default stays at 60 m anyway: it is
the art bible's Medium and gives sharper shadows near you.

**Not done:** no tool in the hands; no sound on other players' blows; your own last blow
isn't timed to the bar's end (follow-ups). The render ceiling in qa's `render_baseline.json`
is qa's file and needs no change (nothing dropped).

**Notes to next run:** XP floaters (`s2c_xp`) as soon as protocol v4 (PR #89) is on main.
If it isn't, the Graphics quality setting (Low/Medium/High plus F3 overlay) is the next
no-dependency item; it can reuse the shadow default changed here.

## 2026-11-23 (afternoon): Graphics quality and the F3 overlay (ws/client/graphics-quality)

**Why this item:** the XP items still need gameplay's protocol v4 (PR #89, open), and the
procedure says never build on an unmerged PR. My last note said the Graphics quality setting
was the next no-dependency item, and it is a director item for owner direction 7.

**Fun, in one sentence:** a player on an older laptop picks Low and gets smooth movement
instead of a stuttering camera, and the owner can press F3 to see exactly what a scene costs.

**Built:**
- `Quality` (`game/client/quality.gd`): one static `level` (Low, Medium default, High) and a
  preset table: shadow distance (60/60/120 m via the existing `shadow_quality` index), view
  distance (400/600/600 m; 600 m is where the 0.006 haze is about 97% solid, so it is "the end
  of the haze"), sun shadow map (2048 on Low), soft-shadow filter (hard/low/medium), and
  `flora_density()` / `motes_scale()` for world to read.
- Settings: a Graphics row; picking a level writes its shadows and distance into the two rows
  below, which still fine-tune. Saved as `graphics_quality`; files without it read as Medium
  and keep their own values (loading never re-applies a preset). Shadow labels renamed from
  Off/Low/High to Off/60 m/120 m, because "Graphics: Medium, Shadows: Low" read as a contradiction
  (indices unchanged, so saved files are fine).
- `PerfOverlay` (`game/client/perf_overlay.gd`) on F3, bottom-right (the only free corner, also
  on the login screen): fps and average frame ms over each quarter second, draw calls,
  triangles, and the level. Works anywhere, never takes the cursor. In the F1 list. Test hook
  `--show-perf`.

**Render defaults:** checked the art bible's list. Nothing in the project enables SDFGI,
VoxelGI, SSR, SSIL or SSAO, there is one sun, and the far plane already ends at the haze, so
`project.godot` needed no change. I found no `glow_enabled` anywhere; the "one glow pass" may
not be on at all. That's world's environment; noted here, not touched.

**Tests:** unit `tests/unit/test_client_quality.gd` (presets, apply, saved and old files,
garbage, overlay text and refresh, F3 listed). Bot `client_graphics_quality.gd`: every bot
cycles levels with save/reload to its own file and runs the real overlay on its frames
(about 19 picks and 690 redraws per bot). Unit 365 passed, bot test passed (8 bots, 180 s),
client smoke passed (render numbers unchanged: Medium is today's defaults).

**Not done:** flora density and motes don't change yet (world's code; requested in its
backlog). A level change mid-game moves shadows and distance at once, flora only after world
wires it. No Low smoke screenshot yet (follow-up).

**Notes to next run:** XP floaters (`s2c_xp`) the moment PR #89 is on main. If not, the
time-dial tooltip (replaces `/time`) or the Players panel are small no-dependency items.

## 2026-11-23: XP you can see (ws/client/xp-floaters)

**Why this item:** protocol v4 (PR #89) is on `main`, so Milestone 1 part 1 is unblocked and
is the top open item that isn't waiting on another window. The slash-command item ahead of it
needs the pack window, which is bigger than a run.

**Fun, in one sentence:** every chop now pays twice in the same instant, the wood and a gold
"+10 Felling" with a bar that visibly moves, so a player always sees how close the next level is.

**Built:** `XpMeter` (`game/client/xp_meter.gd`), centred just under the gather prompt.
`skills_changed` seeds a running total per skill; each `xp_gained` pops "+N Skill" (rises 22 px,
fades over 1.6 s) and shows "Felling 2 · 215 XP to 3" with a thin gold bar that slides from the
old progress to the new over 0.55 s (ease out), holds 3 s and fades over 0.8 s. A gain that
crosses a level runs the bar to full and wraps into the new level. Hidden and cleared on
disconnect. Test hook `--show-xp` (with `--show-toast`) for screenshots.

**What didn't work:** the first bot run failed every check that the bar landed on the server's
progress (0.350 vs 0.347): Godot's ProgressBar defaults to `step = 0.01` and snaps the value.
`bar.step = 0.0` fixed it, and it also makes the slide smooth instead of stepped.

**Tests:** unit `tests/unit/test_client_xp_meter.gd` (texts, motion within and across a level,
slide easing and landing, fades, node lifecycle). Bot `client_xp_meter.gd` runs the real meter on
the server's messages: label texts, running total equals the server's, bar lands on
`Skills.progress(total)`, then fades (7 to 12 gains per bot). Unit 382 passed, bot test passed
(8 bots, 180 s), client smoke passed (render numbers unchanged).

**Not done:** no XP sound of its own (the haul sound carries the moment); the level-up chat
line still goes out (part 2's banner replaces it). Mid-slide second gains restart from the
remembered progress, not the bar's current position; at ~1 gain per 1.6 s that never shows.

**Notes to next run:** part 2, the level-up moment: `level_up` -> rising chord in `sfx.gd`,
banner with the unlock, `LevelUpFx.play(avatar)`; `level_up_seen` -> the burst on that avatar.
Then tell gameplay (its backlog) the banner shows so it can drop the chat line for v4 clients.

## 2026-11-23: the workbench on c2s_craft (ws/client/workbench-c2s-craft)

**Why this item:** top of the backlog, and the last thing holding gameplay's chat gate
(owner direction 1, Milestone 0 "no chat command anywhere"). No dependency: `c2s_craft`,
`craft_result` and `s2c_inventory` have been on `main` since protocol v3.

**Fun, in one sentence:** the window opens already knowing your pack and answers a Craft
press in one round trip (toast with the icon, craft sound, "+N Toolcraft"), instead of
waiting out the 0.5 s chat cooldown for "/bag" and then "/craft", so crafting feels like a
button, not a command.

**Built:** `CraftWindow` lost every chat path: `parse_pack`, `apply_line`, `crafted_in`,
`item_for_label`, `craft_reply`, the send queue and `on_system` are gone (about 150 lines).
`craft(id)` now emits `craft_requested(id)` (one request in flight; refuses with the pack
unknown or an unknown id) and `client.gd` sends it as `net.play.c2s_craft`. `on_craft_result`
shows the server's text (accent on success, red on a refusal) and returns the recipe for the
toast. The pack comes from `seed_pack` on login and every `inventory_changed` (already wired).
`tick()` no longer returns a line; it closes on walking away and gives up on an answer after
`REPLY_TIMEOUT` (3 s) with "The bench didn't answer. Try again." `client._on_system` no longer
routes lines through the window. Also fixed gameplay's request: the `client_xp_meter` bot
resets `_pending`/`_age` on login.

**Tests:** unit `test_client_craft_window.gd` rewritten (one request per press, answer
handling, refusals in the window, timeout, late answers for another recipe, walk-away, and a
check that the script contains no "/bag", "/craft", c2s_chat or on_system). Bot
`client_craft_window.gd` now presses Craft through the real window up to 4 times per login at
quiet moments (no gather running or just ended, 6 s clear of a disconnect, torches or a
campfire only so gameplay_crafting's "/craft axe" answers stay as it expects), and checks each
answer: right recipe, the row predicted it, a "missing" refusal in the server's exact words,
the window shows the text, and Toolcraft XP for every success. Unit 396 passed (with
Postgres), bot test passed (8 bots, 180 s; 8 presses and 8 answers per bot), client smoke
passed. Screenshot by hand with `--open-workbench`: rows counted at once, nothing in chat.

**What didn't work / not done:** every bot press was a refusal (bots don't hold pine wood
and ember sap together), so the success path is proven by unit tests only; follow-up added.
`gather_prompt.on_system` still parses gather echo lines from the `/gather` dev path; that is
for bots and goes away with gameplay's gate.

**Notes to next run:** part 2, the level-up moment (`level_up` -> chord, banner,
`LevelUpFx.play`; `level_up_seen` -> burst on that avatar). Then the skills window (K).

## 2026-11-23: the skills window and the next goal (ws/client/skills-window)

**Why this item:** Milestone 1 part 3 is the top backlog item not already in a PR (part 2,
the level-up moment, is #102). It needs nothing from #102: it reads `Skills` and world's
`SkillIcons`, both on `main`.

**Fun, in one sentence:** you can always see where your next payoff is and how close it is
("Next: Felling 5 unlocks Old ember ash (1,680 XP)"), so every gather is a step toward
something you can name, and K shows the whole road at a glance.

**Built:** `SkillsWindow` (`game/client/skills_window.gd`): Ember-bordered window like the F1
list; title, gold "Total level N · X XP", then one row per skill: world's badge (40 px),
"Felling 3", "1,240 XP to level 4", a gold bar, and the next named unlock ("Level 5: Old ember
ash, ...", "(coming soon)" for unlocks not built yet). K (new `toggle_skills` in
`ControlsOverlay.DEFAULT_BINDS`, listed in F1) or the "Skills" button opens it; K, Esc or Close
shut it; it frees the cursor via `window_open()`. It doesn't open over the workbench, F1 or
Settings. Goal line: a 14 px label under the compass (y 76 to 96, clear of #102's banner at
96) with `SkillsWindow.goal_text`, the named unlock with the least XP left across all skills.
**Decision:** `soon` unlocks are skipped as goals (Toolcraft 3 would be the cheapest goal for
many players, but sending them toward something that isn't in the game is a broken promise);
ties go to the skill listed first. When a gain moves the goal on, the line flashes gold for
1.2 s (`goal_colour`). Test hook `--open-skills`.

**Tests:** unit `test_client_skills_window.gd` (totals, grouping, row texts, closest goal,
soon skipped, goal moves on and runs out at the cap, flash colour, K bound and listed, the
window's rows follow on_skills/on_gain, reset). Bot `client_skills_window.gd`, network-only:
on every s2c_xp the texts match the shared rules for the server's total, total level is the
sum, and the goal is a built unlock still ahead whose XP left equals the threshold minus the
server total and never rises for the same goal. 8-bot runs saw 12 to 23 gains and goal changes
per bot.

**What went wrong:** the first local bot run failed in qa's pair check (both pair bots
picked tier-2 node 403, which needs level 5, since #104). Not my code; the rerun passed. I
wrote it up in qa's backlog with the one-line fix (skip tier 2 in `GatherLedger.pair_node`).
A first screenshot attempt failed on Vulkan; use `--rendering-driver opengl3` like run.sh.

**Notes to next run:** when #102 lands, hide the goal line while the banner shows (follow-up
added). Then part 4 (level requirements in prompts) can reuse `SkillsWindow.next_goal`'s need.

## 2026-11-23: the level-up moment (ws/client/level-up-moment)

**First, PR #101 (workbench on `c2s_craft`):** it had a merge conflict in the client and
gameplay backlogs (both sides added a request line). Merged `main` in, kept both lines, pushed;
auto-merge is still on. Its code merged cleanly.

**`main` is red, not from us:** `test_qa_art_lint::test_only_palette_hard_codes_colours` fails
on `main` itself (`node_props.gd: 15, allowed 11`), from world's #100 landing beside qa's #95.
That file is world's, so I left a request in world's backlog instead of touching it. Both my
open PRs will show a red Test until it is fixed; auto-merge waits, and the next run merges
`main` in.

**Why this item:** Milestone 1 part 2 is the top backlog item that isn't already in a PR (the
craft window is #101) and needs nothing from another stream: protocol v4's `level_up` and
`level_up_seen`, world's `LevelUpFx` and `SkillIcons` are all on `main`.

**Fun, in one sentence:** reaching a level now *feels* like a payoff, a gold "Felling 5" with
what you unlocked and what's next, a rising chord and a burst of ember light, instead of a
line of grey text in chat.

**Built:** `LevelUpBanner` (`game/client/level_up_banner.gd`), top centre under the compass:
skill badge, "Felling 5", the unlock line (or "Your gathers are a little quicker"), and "Next:
Felling 10, Clean cuts". Pops 0.6 -> ~1.08 -> 1.0 over 0.22 s (ease-out-back), holds, fades;
1.9 s in all; every Control ignores the mouse, so nothing blocks input. `Sfx.level_up()`: C-E-G-C
arpeggio in 0.21 s landing on a held C major chord with a shimmering high G, 1.5 s. Own level-up:
banner + chord + `LevelUpFx.play(own avatar)`. `level_up_seen`: the burst over that player only
(no banner, no sound yet: follow-up). Chat: the banner remembers `Skills.level_up_text(...)` for
the level-up and `_on_system` drops exactly that line once, so no gameplay change was needed to
clean chat; gameplay told it can drop the line later. Test hook `--show-level-up` (with
`--screenshot`) for a smoke shot.

**Decisions:** a second level-up while the banner shows replaces it rather than queueing; it
only happens if one craft levels Toolcraft twice, rare at these XP rates (follow-up added). I
skipped the XP meter "hold at full" follow-up to keep the run small.

**Tests:** unit `tests/unit/test_client_level_up.gd` (texts, pop overshoot, fade inside 2 s,
mouse-ignore on every child, badge set, chat-line swallow once, sound length, no clip, no end
click, rising notes). Bot `client_level_up.gd` is network-only (art bible section 7): level
matches the last XP total, unlocks match the shared table, banner texts, and the server's line
equals `LevelUpBanner.announcement(...)` so it would be kept out of chat.

**Notes to next run:** merge `main` into #101 and this PR once world fixes the palette lint.
Then part 3 (skills window on K + the next-goal line); `LevelUpBanner.next_text` already builds
the "Next: Felling 10, Clean cuts" string the goal line wants.

**Later run, 2026-11-23 (fix-up):** #101 landed, then #102 had conflicts in `client.gd` (both
added handlers next to each other), the client devlog and the client/gameplay/world backlogs.
Merged `main` in and kept both sides. World fixed the palette lint on `main` (#103), so I took
my request out of world's backlog. Gameplay's #104 made the old ember ash live, so the unit test
that expected "(coming soon)" on Felling 5 now checks the live text and tests the tag on a copy
with `soon` set. Unit tests (431), the 8-bot 180 s WebSocket bot test (8 of 8 levelled) and the
client smoke test pass locally.

## 2026-11-23: Budda Games intro replaces the Godot splash (owner request)

Run outside the schedule, on the owner's direct request in a project thread; took the
`client` claim like a worker run.

**Built:** `Intro` (`game/client/intro.gd`), a CanvasLayer with a `VideoStreamPlayer` in a
16:9 `AspectRatioContainer` over the video's background colour (#1d161a). `main.gd` awaits it
in the client branch before the updater. `project.godot` sets
`boot_splash/show_image=false` and `boot_splash/bg_color` to the same colour, so launch goes
background → video with no logo or flash. Any key press (not echo), mouse button or pad button
fades it out in 0.25 s; a 10 s timer guards against a stalled stream. It never plays headless
or with `--no-intro`, `--updated` (relaunch after a self-update already showed it),
`--screenshot`, `--autoconnect`, `--bot`, `--server`; `--intro` forces it for tests.

**Asset:** the owner's mp4 (1920x1080, 60 fps, H.264/AAC, 0.95 MB) converted with ffmpeg to
Theora/Vorbis at 1920x1080, 30 fps, `-q:v 8 -q:a 4`: 1.15 MB, so updates stay small. 720p was
0.7 MB but softened the pixel-art logo. Added `client/intro/*.ogv` to the three client presets'
include filters (the server preset already excludes `client/*`). The owner-approved exception
to the procedural rule is written into the design bible ("Studio intro").

**Tests:** unit `test_client_intro.gd` (plays on a normal launch, every automated flag skips,
`--intro` forces, skip events, the file loads as Theora and stays under 2 MB, client presets
pack it and the server leaves it out, boot splash off with the matching colour). By hand under
xvfb: the real client plays the whole clip and lands on login; a scripted key press ends it in
285 ms. No bot behaviour: bots never boot the client role, and bot behaviours must stay art-free.

**Known:** after the clip, its dark last frame stays up while the client builds the world
(about 5 s on llvmpipe). Follow-up added.

**Follow-up (same run):** after merging `main`, `test_goal_skips_unlocks_not_in_the_world_yet`
failed: it hard-coded Toolcraft as the "coming soon" example, and #110 built Toolcraft 5. The
test now finds a soon unlock from `Skills` data, so it keeps working as unlocks get built.
Then the 45 s ENet bot run failed in `client_craft_window` ("window would say 1 pine wood and
1 ember sap, server said 1 ember sap"), about one run in two locally. Cause: another
behaviour's instant `/gather` landed in the same server tick as the Craft press, and the pack
is only flushed at the end of the tick, so the window judged an older pack. The behaviour now
re-checks a disagreeing prediction against the pack the server judged (rebuilt from the next
`s2c_inventory`) and fails only if that disagrees too; a new `raced` stat counts the excused
ones. 7 ENet runs passed after it.

**Scheduled run, 2026-11-23 ~14:30 UTC (looking after #111):** #111 was red (fun metric
`longest_dead_s_median` 49.9 s vs baseline 35, nothing to do with the intro since bots never
boot the client role) and in conflict with `main`. qa's #114 landed in the meantime: it fixed
the same `client_craft_window` race its own way (a `raced_presses` stat that excuses presses a
pack-changing chat line may have overtaken) and re-baselined dead time to 40 s. Another session had already merged `main` the same way (8341772); I
and took qa's version of `client_craft_window.gd` over this branch's re-check, because two
fixes for one race in one file would fight and qa owns `tests/`; the PR is back to just the
intro. Did not start a second item this run: the intro PR getting green is the useful thing.
Unit (456), 8-bot 180 s WebSocket bot test (PASSED, dead-time median 35.05 s) and client smoke test pass locally after the merge.

## 2026-11-23, scheduled run: level requirements in prompts (ws/client/level-requirements)

**Picked:** the two gameplay requests at the top of "Requests from other streams" (tier-2
node prompts, Toolcraft 5 recipes), which together are backlog item "Milestone 1, part 4:
level requirements in prompts". Requests first per the worker procedure; the pack window (I)
is the item above it but the requests are bugs players hit today: the workbench lit Craft for
an ember axe you can't make, and E on an old ash said nothing centre screen.

**Fun:** a tier-2 node stops being a silent wall and becomes a goal you are standing next to:
"Old Ember Ash · Felling 5 (1,205 XP to go)", greyed, and the moment you hit the level it reads
"[E] Chop Old Ember Ash". The workbench shows the same for the ember tools.

**Built:**
- `GatherPrompt.target` takes your skills (new 6th arg), names nodes with `ResourceNodes.info`
  (so "Old Ember Ash", "Rich Stone Seam" and the bar's "Chopping Old Ember Ash"), and walls a
  node `Gathering.can_work` says no to: `can` false, `needs_level` true, `need_text` with the XP
  to go (`SkillsWindow._grouped` for the comma). `doing_for(node)` replaces `doing_text(kind)`
  inside the prompt; `doing_text` stays for kind-only callers.
- `"level"` in `NOTICES`, and `notice_for(reason, node_id)` words it "Needs Felling 5".
- `CraftWindow.row` takes skills (4th arg, null = unknown, server decides, as before) and a
  `"level"` reason shows "Needs Toolcraft 5 · N XP to go" with the name dimmed and Craft off.
  `on_skills` feeds it; `reset` forgets them.
- `client.gd` `_share_skills()` after every `skills_changed` / `xp_gained`.
- The prompt is 380 px wide now (was 300): "Rich Stone Seam · Quarrying 5 (1,680 XP to go)" was
  355 px at 16 pt. The gather bar stays 150 px (`BAR_WIDTH`). A unit test measures the longest
  need line against `WIDTH` so a longer node name can't overflow silently.

**Tests:** unit tests for the walled prompt, agreement with `Gathering.check` at levels 1/4/5/9
on every tier-2 node, the level notice, the width, and the gated workbench rows (static rows
against `Crafting.check` with skills at Toolcraft 1/4/5/8, and a live window that greys then
lifts). `test_prompt_agrees_with_the_server_rules` now checks `can` equals the server's
verdict both ways, not just "offered implies allowed". New bot behaviour
`client_level_walls.gd`, network-only (no art classes, per qa's lint): it keeps the skills from
the wire and checks every tier-2 prompt and gated row against the shared rules on every change,
and that any "level" refusal of our gathers was for a node the prompt showed as walled.

**Didn't do:** a real Craft press on an ember axe from a bot. `client_craft_window`'s
`_on_craft_result` fails on an answer for a recipe it didn't press while its own press is out,
so a second presser would race it. Left the end-to-end refusal to gameplay's own bot.

**Next run:** the pack window on I is now the top client item.

First 8-bot run failed 16 times in `client_gather_prompt`: gameplay's bots do press E on tier-2
nodes and get "level" refusals, and that behaviour compared the centre notice with
`notice_text(reason)` ("Your level is too low") while the prompt now says "Needs Felling 5".
It now compares with `notice_for(reason, node_id)`. Good news hidden in it: the level refusal
path is exercised on the real server every run, so `client_level_walls`' refusal check runs too.

**Workbench fit (bug, same PR):** a screenshot with `--open-workbench` at 1280x720 showed six
recipes pushing the window's title and Close button off screen (gameplay's ember tools made it
six). The recipe rows now sit in a `ScrollContainer` (`LIST_HEIGHT` 410 px, vertical only) in a
600 px window; a unit test checks the window's minimum height stays under 700 px. Screenshot
after: the title, four rows, a scroll bar and Close all on screen, the ember rows below.
Second 8-bot run PASSED (client_level_walls: ~170 checks, 2 real "level" refusals per bot).

## 2026-11-23, scheduled run: the pack window on I (ws/client/pack-window)

**Fun in one sentence:** you press I and see your haul as a grid of real icons with counts,
and the stack you just added to glows gold with "+2", so a gather pays off a second time when
you look at it, without typing `/bag`.

**Built:** `PackWindow` (`game/client/pack_window.gd`), opened by I (`toggle_pack` in
`ControlsOverlay.DEFAULT_BINDS`, listed in F1) or a "Pack" button left of "Skills". Fed only by
the server: the login character's `inventory` and every `inventory_changed`, same as the craft
window. Five columns, at least two rows; slots in `Inventory.held` order so nothing shuffles.
Count turns red at `Inventory.MAX_STACK` (a full stack is why a gather stops adding). Hover
tooltip: name, "N of 99", and "Used in: stone axe, campfire" from `Crafting.RECIPES`, or a tool
note. A slot that rose glows gold for 1.4 s with "+N" (a second haul while glowing adds to the
+N). The first pack after login never glows. Icons at a new `IconShelf.SLOT_SIZE` (44 px), drawn
ahead on the icon thread like the others. The corner hint moved 60 px left to make room for the
button. Windows stay mutually exclusive (pack, skills, F1, workbench, settings), Esc closes it.

**Tests:** `test_client_pack_window.gd` (slots, texts, glow and +N, reset, I key, icon size).
Bot behaviour `client_pack_window.gd` is network-only: on every real `s2c_inventory` it checks
the slots match the server's pack exactly, the header total adds up, and each glow equals the
rise (15-22 updates per bot in the 8-bot run, which PASSED). Unit tests 482 passed with Postgres;
client smoke passed. Screenshot with a test hook `--open-pack=ash_wood:12,stone:99,...` (display
only, never sent; one more of the first item arrives just before the shot to catch the glow).

**Didn't do:** a sound for a slot filling while the window is open (follow-up), and the smoke
screenshot in qa's `run.sh` (qa's file; follow-up).

**Next run:** the players panel (O) is the next piece of "every slash command gets real UI",
then left-click gather.

## 2026-11-23, scheduled run: the players panel on O (ws/client/players-panel)

**Picked:** the players panel, next piece of "every slash command gets real UI" and part (1) of
gameplay's v5 request (`s2c_roster` was on `main` with nothing on the client reading it).
Return to Spawn Meadow (part 2) is a separate backlog item: one feature per run.

**Fun in one sentence:** you press O and see who else is in the valley with how far along they
are, and when an ember burst goes up across the meadow the matching row glows gold "+1", so
other players stop being anonymous avatars; the "Players 5" button shows the valley's size
without opening anything.

**Built:** `PlayersPanel` (`game/client/players_panel.gd`), on O (`toggle_players` in
`ControlsOverlay.DEFAULT_BINDS`, listed in F1 under "Who is online") or a "Players N" button
left of Pack (the corner hint moved 90 px further left). Fed only by `roster_changed`; rows in
the server's order (by name), you in ember orange with "(you)", each with "Total level N".
`changes(old, new)` gives joined ids and level rises: a newcomer's row glows "just arrived",
a rise glows "+N" (a second rise while glowing adds up), 1.6 s fade. The first roster after a
login never glows, nor does your own arrival. `set_me(id)` at login re-marks you in case the
roster beat the login answer. Malformed entries and a second row for one id are skipped. The
list sizes to its rows (30 px each, scrolls past ~11) and the panel shrinks back around it.
Windows stay mutually exclusive (pack, skills, players, F1, workbench, settings); Esc closes.

**Tests:** `test_client_players_panel.gd` (10 tests: rows, bad entries, texts, changes, glow
and +N stacking and fade, reset, roster-before-login, O bound once and in F1, 40 players fit
under 700 px). Bot behaviour `client_players_panel.gd`, network-only: on every real roster the
rows equal the entries, exactly one is us, header and button agree, every "just arrived" is
new and every "+N" equals the rise. 8-bot run PASSED (26-29 rosters, 9-14 arrivals and 7-8 level
glows per bot, 8 online at most). Unit tests 517 passed with Postgres; client smoke passed.

**Didn't work first time:** the `--open-players=Ash:9,...` screenshot hook gave its made-up
players ids from 900 and kept real ids below 900, but real peer ids are large random ints, so
your own row vanished from the shot. Made-up ids are negative now. The first shot also showed a
fixed 330 px list with three rows in a mostly empty box, hence the sizing to rows.
Screenshot: `/mnt/project-files/client/players-panel.png`.

**Next run:** Return to Spawn Meadow in the Esc menu (v5 `c2s_unstuck`), or left-click gather.

## 2026-11-23, scheduled run: the time dial tooltip (ws/client/time-dial-tooltip)

**Picked:** the time dial tooltip, the next unticked piece of "every slash command gets real
UI" (it replaces `/time`). Chosen over Return to Spawn Meadow and left-click gather because it
is the last reply of `/time`, `/who`, `/bag`, `/help` with no UI, and it fits one run with
room to test it properly.

**Fun in one sentence:** you see night coming instead of being surprised by it: hover the dial
for "Dusk in about 9 minutes, then night in about 13", and in the last 90 s of a phase the
readout itself says "· Night soon", so you can choose to head for the bench lantern or stay
out for the ember glow.

**Built (all in `game/client/time_dial.gd`):** `tooltip_text_at(world_seconds)` (four lines:
exact time, next phase with countdown, the phase after with countdown, day length),
`until_text` ("in less than a minute" / "about a minute" / "about N minutes"), `soon_text`
and `label_text` (the readout plus "· Dusk soon" in a phase's last `SOON_SECONDS` = 90 s;
`state().text` itself is unchanged so `ChatFeed`'s timestamp test still holds). The dial is
now `MOUSE_FILTER_PASS` with `_get_tooltip` (text built when the tooltip opens) and
`_has_point` limiting the hover to the disk and the readout, not the whole 460 px strip; the
tooltip is a custom dark panel edged in the current phase's sky colour. Hover only works with
the cursor free (chat open, or any window up): that is fine, chat open is exactly when your
eyes are next to the dial, and the "soon" warning covers play with the cursor captured.

**Tests:** 4 new unit tests in `test_client_time_dial.gd` (tooltip lines at noon and late
night, every 15 in-game minutes the next phase is right; rounding; the warning shows for
exactly 90 s per change, 4 changes a day; hover area and panel). Bot behaviour
`client_time_dial` now checks on every `s2c_world_time` that the tooltip agrees with the
readout, names the server clock's next phase with a matching countdown, and that the warning
shows iff that phase is 90 s or less away. Unit tests 521 passed with Postgres; 8-bot 180 s
WebSocket run PASSED (5 tooltips checked per bot; no warnings hit that run, the window is
90 s of every 40 min, so the unit test covers it); client smoke passed.

**Didn't work first time:** the hand screenshot set `_state` directly and the dial's first
`refresh` overwrote it with the real clock; pinning `DayNight.pinned_fraction` is the right
way (it is what `current_seconds` reads). Screenshot:
`/mnt/project-files/client/time-dial-tooltip.png`.

**Told gameplay** (its Requests) that `/time` can go behind the dev gate once this lands.

**Next run:** move system notices to centre screen (last piece of the chat-to-UI item), or
Return to Spawn Meadow, or left-click gather.

## 2026-11-23: system notices centre screen (`ws/client/centre-notices`)

**Fun:** a refusal ("Chat is for talking", "this ash is spent, back in about 3 minutes, the
next one is 23 m north-east") now pops up just above the reticle where your eyes already are,
with a soft low "nope", instead of scrolling past in a chat box you weren't reading. Chat is
left with only what people say and who arrives or leaves. Last piece of the "chat is for
talking" item (owner direction 1).

**Built:** `NoticeLine` (`game/client/notice_line.gd`): a centre notice 150 px above screen
centre, first sentence as a 20 px warm headline, the rest as a 15 px detail line; pops (1.12
-> 1.0 in 0.14 s), holds 2.4 to 6 s by length, fades over 0.6 s; a new notice replaces the
old one, the same notice again just holds longer. `NoticeLine.route(text, paired_reason)`:
"X has arrived." / "X has left." and lines over 220 chars or with newlines (dev command
answers) stay in chat; a server line arriving within 1 s of a gather refusal whose toast
already says it all (full, day, busy, cooldown, level, far, unknown) is dropped; everything
else is centre screen. "depleted" is the one refusal whose server line adds something (when
it comes back, where the next node is), so it shows centre. The login welcome is a centre
notice (gold, no nope) instead of the first chat line. `Sfx.nope()`: D4 then B-flat 3,
0.34 s, quiet, played on every gather refusal toast and every unpaired centre refusal (never
twice for one refusal). Test hook `--show-notice[=text]` for screenshots.

**Why drop rather than show the toast-paired lines:** the bottom toast is where your eyes are
while gathering; saying "Your pack is full" there and "Your pack can't hold any more ash
wood" centre screen is the same thing twice. Only new information earns the centre.

**Tests:** 6 unit tests in `test_client_notice_line.gd` (routing, toast pairing, splitting,
hold/fade/pop, the node replacing/repeating/fading, the nope's length and level), plus
`test_client_chat_feed` now checks joins stay in chat and a refusal goes centre. New bot
behaviour `client_notices` runs NoticeLine on every real `s2c_system` in the client's order,
pairs it with the bot's own `s2c_gather_end`, and fails on a non-presence line in chat, a
notice not showing its headline, a drop with no toast behind it, or a notice up past its
hold. Unit tests 545 passed with Postgres; client smoke passed; 8-bot 180 s WebSocket bot
test PASSED (per bot about 55 system lines: ~30 centre, ~22 in chat (joins/leaves and long
dev answers), 2 dropped behind a toast, 12 to 18 gather refusals).

**Didn't work first time:** `test_client_chat_feed` builds a bare `client.gd` without `_ready`,
so `notice_line` was null in `_on_system`; it now falls back to chat when the notice isn't set
up (only ever in that test). The first bot run failed on two test bugs of mine: the "stayed up
past its hold" check counted from when the notice first appeared, not from the newest
notice that replaced it, and the behaviour's NoticeLine was never freed, so its labels leaked
at exit (Godot's leak lines count as error logs). Both fixed; the second run passed.

**Next run:** left-click gather (action camera follow-up), or Return to Spawn Meadow, or
client-side prediction.

## 2026-11-23: left-click gathering (ws/client/left-click-gather)

**Built:** the action camera's "E or left-click" (owner direction 3). A new `click_use`
action (left mouse button) lives in `ControlsOverlay.DEFAULT_MOUSE` and is installed next to
the keys; F1 shows it as "Left click" beside E. `GatherPrompt.target` now says whether its
node is `aimed` (under the reticle) and `decide` takes `click_held` / `click_pressed`.

**Calls I made, and why:**
- A click only takes the node under the reticle, never the nearest-node fallback E uses.
  Clicking at the sky to look around shouldn't start chopping the tree beside you.
- A click never cancels. Players mash the button in action games; mashing should keep you
  chopping, not toggle the swing on and off. E or moving still stops.
- Only a click the game itself took counts: `_unhandled_input` sets `_click_tap` /
  `_click_down` when the cursor is captured. `Input.is_action_just_pressed` alone would also
  fire for the click on a window's Close button or the Pack button, and start a gather the
  same frame the window shut.
- Holding the button after a refusal or after E stopped you waits until you let go (shares
  `_hold_blocked` with E).

**Tests:** 4 unit tests in `test_client_click_gather.gd` (decide rules, `aimed` on real nodes,
the widget's click/hold/E-stop sequence, binding and F1 row); `test_client_controls_overlay`
accepts mouse defaults. New bot behaviour `client_click_gather`: on every server-begun gather
of the bot's own, it aims a camera at that node and checks the click path asks for that very
node and that a click mid-gather wouldn't stop it; it sends nothing. Unit tests 584 passed with
Postgres; 8-bot 180 s WebSocket bot test PASSED (21 to 28 gathers checked per bot, 0 skipped);
client smoke passed.

**Didn't work first time:** nothing failed this run. Known gap: the bot check builds its own
camera eye 2.2 m above the bot, not the real `ActionCamera` arm, so it proves the aim rules,
not the exact shoulder offset (that path is unit tested in `test_client_action_camera`).

**Next run:** client-side prediction (unblocked since v3's `ack_seq`), or the art-check move
out of the bot behaviours, or Return to Spawn Meadow once v5 is on `main`.

## 2026-11-23: gameplay's three requests (ws/client/long-road-ready)

**Why this and not prediction:** the worker procedure puts requests from other streams first,
and three gameplay requests were waiting on client tests: raising `Inventory.MAX_STACK` to
999 (the long road needs it), the Toolcraft 3 ember lantern recipe, and a toast for gathers
that end on a full stack. All three were small and unblock gameplay's next runs.

**Built:**
- `test_client_pack_window` builds its texts from `Inventory.MAX_STACK` and `Crafting.RECIPES`
  instead of pinning "99" and today's recipe list. A new test proves "999" fits a 68 px slot
  at the count's 15 px font.
- The goal line (`SkillsWindow.next_goal`) now only weighs skills you have XP in. A fresh
  character is pointed at `Skills.ORDER[0]` (Felling 5). If every trained skill is past its
  last built unlock, the untrained skills compete again. Gameplay suggested "skip skills
  at 0 XP". I took that, plus the fresh-character fallback, because without it a fresh
  player (0 XP everywhere) would get no goal or the cheap Toolcraft 3 they have no materials for.
- The Bench sense row test follows the unlock's `soon` flag, so it holds before and after
  the lantern lands.
- `GatherPrompt.parse_full` / `full_toast_text`: the server's "Your pack can't hold any
  more ash wood. You leave it, but the work still counts." becomes a bottom toast "Pack full:
  Ash wood (99) · XP still counts" with the item icon, in the warm notice colour. Before
  this it showed as a centre notice with the "nope" sound, which reads as a mistake although
  the gather worked and paid XP.

**Tests:** I simulated gameplay's planned changes locally (MAX_STACK 999, the lantern recipe,
Bench sense not soon). All 171 client tests passed. Only gameplay's own tests failed,
as expected, and those changes were reverted before committing. New unit tests:
`test_full_stack_gather_gets_a_quiet_toast`, `test_a_three_digit_stack_fits_its_slot`,
`test_goal_follows_the_skills_you_train`. The `client_skills_window` bot behaviour now fails
if the goal is in a skill the bot never trained (stat `goals_in_trained_skills`). Unit tests:
587 passed with Postgres. 8-bot 180 s WebSocket bot test: PASSED. Client smoke test: passed.

**Didn't work first time:** my first simulation run used a sed pattern that didn't match
`MAX_STACK := 99 ##`. I caught it from `git diff --stat` and reran.

**Known gap:** no bot fills a stack (99 takes far longer than 3 minutes), so the full-pack
toast is proven only by unit tests on the server's own `Gathering.full_text` lines.

**Next run:** client-side prediction, or moving the art checks out of the bot behaviours.

## 2026-11-23: client-side prediction (ws/client/prediction)

**Why this:** top unblocked backlog item, and the biggest "feels like a modern action MMO" gain
left in movement. No requests from other streams were waiting on client. Before this your own
avatar was eased toward the server's snapshots like everyone else's, so every key press waited
a round trip plus the easing before your feet moved (about 150 ms on a good connection, far
more on a bad one). A player will feel the wanderer start, stop and turn on the frame they
press the key.

**Built:** `Prediction` (`game/client/prediction.gd`, pure, no nodes).
- Every frame `advance(seq + 1, move, dt)` runs the shared `Movement.step` locally and keeps the
  walk in `pending`, labelled with the input seq that will carry it (merged per seq and move,
  so about one entry per tick; standing still isn't kept because it replays as nothing).
- Each snapshot `reconcile(server_pos, net.last_ack_seq)` drops acked walks, replays the rest
  on the server's position, and eases the difference out at `CORRECTION_RATE` 10/s. Past
  `SNAP_DISTANCE` 4 m it snaps (Return to Spawn Meadow, reconnects).
- While walking, a disagreement under `WALK_DEADZONE` (1.2 ticks of walk, 0.36 m) is left
  alone: the server steps whole 50 ms ticks from whenever an input arrives and the client
  steps frames, so up to a tick is timing, not error. Correcting it made the drawn position
  shiver along the walk. Standing still it settles exactly onto the server.
- `client.gd`: your avatar's node is placed at `prediction.position` instead of lerping;
  others are unchanged. The login character places it; disconnect resets it. Your own yaw is
  set when the input goes out, and the snapshot's echo of it is ignored.

**Tests:** `test_client_prediction.gd` (10 tests) runs the client's real send loop against a
server tick with 20/60/150 ms one-way delay at 30/60/144 fps: no backward step while walking
straight, no snaps, disagreement under 2x the deadzone, exact settle after stopping, about a
round trip of lead over the server, walls hold in the replay, bad input ignored. Bot
behaviour `client_prediction` runs the same class on each bot against the real server (walks
whatever bot.gd actually sent, via call_deferred after the frame's input goes out, because
other behaviours zero `bot.move` after `on_play`). In the 8-bot run: ~3,550 reconciles per
bot, mean disagreement 8 to 11 mm, max 0.22 to 0.48 m, one snap each (the Return to Spawn
Meadow teleport). Unit tests: 600 passed with Postgres. 8-bot 180 s WebSocket bot test:
PASSED. Client smoke test: passed.

**Didn't work first time:** I kept standing-still frames in `pending`; unsent zero inputs
(the client skips sending while idle) never got acked, so the list held half a second of
nothing. Dropping zero walks fixed it.

**Known gaps:** localhost bots see almost no latency, so the bot numbers prove agreement, not
the feel on a 150 ms link (the unit sim covers that). The server applies the latest input
per tick rather than per input, so a quick tap shorter than a tick can be walked for a whole
tick server-side; the ease hides it (at most 0.3 m).

**Next run:** the art checks out of the bot behaviours (qa's request), or the F3 prediction numbers.

## 2026-11-23: the level-up moment reads clean, and a saved Low really starts Low (ws/client/level-up-reads-clean)

**Why this:** the backlog's top item (camera heading with input) is still blocked on
gameplay's v5 facing yaw, so I took qa's open bug request first (requests and bugs come
first), plus two small level-up follow-ups that make Milestone 1's payoff land. What a player
will feel: when you level, the XP bar fills to the brim and stays there glowing while the
banner says "Felling 5", instead of snapping back to empty underneath it; and the goal line
no longer sits on top of the banner, it comes back in gold with your new goal as the banner
hands over.

**Built:**
- `XpMeter`: a gain that crosses a level eases up to full over `FILL_SECONDS`, holds full for
  `LEVEL_HOLD` 0.6 s with the bar brightened (`FULL_GLOW` on `self_modulate`), then slides
  from empty into the new level over `WRAP_SECONDS` 0.35 s. Rest is at 1.5 s, before the bar
  starts fading at 3 s; the hold ends (1.15 s) before the banner starts fading (1.45 s).
  `settle_seconds(levels)`, `holding_full`, `settled()`, `levels_crossed()` are new.
- Goal line: `SkillsWindow.goal_alpha(banner_alpha)` = 1 - banner alpha, and
  `goal_flash_after` freezes the gold "new goal" flash while the banner is up, so it plays as
  the banner fades. `LevelUpBanner.current_alpha()` feeds it.
- Low graphics bug (qa): `Quality.use(level)` sets `Quality.level` and pushes the shadow map;
  `client.start()` now calls it with the saved level before `WorldBuilder.build()`, and
  `_apply_settings` uses it too. World's `_QualityWatch` already thinned flora within half a
  second after `_apply_settings`, so before this the world was built at Medium and then
  thinned; now the first build is light, and anything world builds once (not watched) gets
  the right level.

**Tests:** new unit tests `test_a_level_up_holds_the_bar_full_while_the_banner_pops`,
`test_goal_line_steps_aside_for_the_level_up_banner`, `test_current_alpha_follows_the_banner`,
`test_saved_level_is_in_force_before_the_world_builds` (checks the call order in client.gd
by source, and that a first `Flora.build()` on Low is already thinned). The
`client_xp_meter` bot behaviour now waits for `settled()` instead of `FILL_SECONDS` and fails
if a level-up gain isn't holding the bar full (stat `level_holds`: 1 per bot in the 8-bot
run). Unit tests: 622 passed with Postgres. 8-bot 180 s WebSocket bot test: PASSED.
Client smoke test: passed; the Low shot now measures warmth 0.160 against noon's 0.094
(before this qa saw it within 0.001), so it is really drawing differently.

**Didn't do:** the goal line still uses its own wording (`goal_text`); it agrees with the
banner's `next_text` today, so I left it. Two level-ups in one gain still replace each
other in the banner (separate follow-up).

**Next run:** the art checks out of the bot behaviours (director item), or the F3 prediction
numbers.

## 2026-11-24: Return to Spawn Meadow in the Esc menu (ws/client/return-to-spawn)

**Why this:** the top backlog item (camera heading with input) is still blocked on gameplay's
facing yaw. The next director item is moving art checks out of four bot behaviours, which is
plumbing; the Return to Spawn Meadow button answers gameplay's open v5 request and closes a
real gap players hit today: slash commands are off on public servers (`dev_commands_on`), so a
player who wanders off or wedges between rocks had no way home at all. What a player will
feel: lost or stuck, press Esc, click once, and you're standing by the workbench with the
camera right behind you, with a countdown that tells you when you can do it again.

**Built:**
- `SpawnReturn` (`game/client/spawn_return.gd`, pure): `ask`/`answered`/`enabled`/`label`.
  The countdown comes from the server's `wait_seconds` (60 after a trip, the rest on a
  cooldown refusal, 0 for "already in Spawn Meadow"), "Heading home..." while waiting, a
  double click sends one ask, and an ask with no answer in 5 s gives the button back.
- `SettingsMenu`: the button under the settings grid, shown only in game (`set_in_game`
  on login, off and reset on disconnect), redrawn each frame while the menu is open.
  `close(quiet)` skips the chime when the trip home plays the arrival sound.
- `client.gd`: the press sends `net.play.c2s_unstuck`; the answer shows centre screen
  (refusals red with the nope sound), and on ok the menu closes and `Sfx.arrive` plays.
  Prediction already snapped past 4 m; now any snap also calls `ActionCamera.jump_to`, so
  the camera moves with you (pivot jumps; yaw, pitch, zoom and shoulder stay) instead of
  easing across the whole map. That helps any big correction, not only this button.
- F1: "Lost? Return to Spawn Meadow (Esc menu)" in Moving.

**Tests:** `test_client_spawn_return.gd` (11 tests: countdown rounding, refusals, NaN wait,
lost answer, reset, the menu only in game, quiet close, camera jump, wiring by source, F1 row).
Bot behaviour `client_spawn_return` mirrors gameplay_roster_v5's asks (it reads its
`unstuck_at` meta, so it adds no traffic and doesn't trip that behaviour's "didn't ask"
check) and fails if the server takes us home while our button showed a countdown, refuses
for cooldown while our button showed ready, or the countdown differs from the server's wait.

**Didn't do:** no screenshot hook yet (qa owns the smoke script); the trip home reuses the
arrival sound rather than its own whoosh. Follow-ups are in the backlog.

**Next run:** the art checks out of the bot behaviours (director item), or the F3 prediction
numbers.

## 2026-11-24 — ws/client/grazers-on-screen: the herds show up

**Picked:** gameplay's request (protocol v6 is on `main`, #158): draw the grazers. Requests
from other streams come first, and the top backlog item (camera heading) is still blocked on
gameplay's facing-yaw input. World's critter model isn't built yet ("Milestone 2 build-ahead,
only once nothing above is unblocked"), and gameplay's request said to draw a placeholder
until it lands, so this run draws one rather than wait: the herds are already moving on the
server and nobody can see them. **What a player feels that they didn't:** walk out of the
meadow and the hills are alive; rush a herd and it snorts, kicks up dust and bolts.

**Built:**
- `HerdView` (`game/client/herd_view.gd`, pure, no art, so the bot uses it as is): each
  s2c_wildlife starts a 0.24 s smoothstep blend from where a grazer is drawn now to where the
  server has it (a touch longer than the 0.2 s send interval, so motion never stalls); first
  sighting or a >12 m jump places it at once; empty list or missing id drops it. `feed()`
  returns moments: appear, leave, alert, bolt (only a flip into flee on a grazer already in
  view; one that comes into view already running isn't a bolt you saw). `POSES` per state.
- `GrazerFigures` (`game/client/grazer_figures.gd`): placeholder low-poly grazer (6-sided
  capsule body, tapered 5-sided snout, four 5-sided legs) on the shared Emberlight "solid"
  material, colours lerped from palette tokens. Four MultiMeshes for the whole system
  (bodies, heads, legs, dust), slot = creature id, all made at setup: 4 draw calls however
  many grazers, nothing created while playing. Graze head down, alert head up, rest lies
  down with legs folded, legs swing in diagonal pairs with the smoothed speed, size varies
  ±12% by id. A bolt: 6 dust clods from a 48-clod pool kick out behind, and a positional
  `Sfx.snort()` (4 voices; at most 2 snorts per update because a whole herd bolts on one
  tick).
- `Sfx.snort()`: two breathy filtered-noise bursts with a low rasp, then two hoof thuds, 0.5 s.
- `client.gd`: `net.wildlife_changed` -> `herd.feed` -> `grazers.play_events`; `grazers.sync`
  every frame; herd cleared on login and disconnect.

**Tests:** `test_client_grazers.gd` (11): placement, blend without jumps or overshoot, snap,
bolt/alert moments, leaving view, poses (head down/up, lying, facing matches the wire's yaw),
leg swing only when moving and in diagonal pairs, sizes, dust life, the figures node (four
MultiMeshes on Emberlight, slots hidden when out of view, dust settles), the snort's length
and level. Bot behaviour `client_grazers` keeps a HerdView per bot and fails if the herd it
would draw differs from what the server sent, a grazer jumps on an update, doesn't land on
the server's spot after the blend, or the bolt moments differ from the server's flips to flee.

**Budget:** the client smoke night shot went 286 -> 298 draw calls of 300 with the first version (sun shadows on three herd layers through two cascades, plus empty layers still drawn). Now no grazer casts a sun shadow and an empty layer is hidden: 292 night / 275 noon. The ceiling is close; a blob shadow or real shadows for grazers needs world to free draw calls first.

**Didn't work at first:** checked the MultiMesh instance transforms in the unit test, but the
headless dummy renderer keeps no MultiMesh data (reads back identity), so `GrazerFigures`
keeps `bodies` (id -> last body transform) for tests. And `AudioStreamPlayer3D.play()` off
the tree logs an error, so the snort only plays in the tree.

**Notes to next run:** the placeholder goes when world's critter model lands (request in
world's backlog asks for a static `part_xforms` like ours so the swap is a few lines). The
alert moment has no sound yet (follow-up). No smoke hook for a herd shot yet (qa owns the
script); taken by hand.

## 2026-11-24: intro trimmed and sharpened (owner request)

Run outside the schedule on the owner's request in a project thread ("I can see my other game
at the tail end of the intro", "it looks a little blurry"); took the `client` claim.

**Tail:** frame-diffing the shipped ogv against a held logo frame showed it identical until
~6.43 s, then the owner's recording crossfades into a different game's title screen
("BlightShore", menu buttons, moon) for the last ~0.45 s under a fade to black. Re-encoded
from the owner's original mp4 (project uploads), cut at 6.4 s with `fade=out:st=5.95:d=0.35`
to #1d161a (= `Intro.BG`) and a matching audio fade, so the clip lands on the intro's own
background. Checked every tail frame with autocontrast: only the logo.

**Blur:** the client window opens at 1280x720 with stretch disabled, so the 1080p video was
GPU-bilinear-shrunk by 2/3 in an `AspectRatioContainer`. Now there are two encodes
(1080p q9 1.7 MB, Lanczos 720p q9 0.97 MB; tests cap each at 2 MB and both at 3 MB).
`Intro.pick_video` plays the 1080p one only when the window holds it 1:1, otherwise the 720p
one; `Intro.video_scale` uses the largest whole scale (nearest filter), shrinking with linear
only when the window is smaller than 720p. The video's edges are BG, so it sits centred on the
ColorRect at any size. Under xvfb at 1280x720 the edges are visibly cleaner than the old
screenshot, but not perfect: the art's pixels are ~3.4 screen px at 720p, so any downscale of
a 1080p master softens them a bit. Follow-up added (native 720p export from the owner).

**Tests:** `test_client_intro.gd` gains pick/scale tests and checks both files. 680 unit tests pass.

**Same day, owner sent a 4K60 export** (3840x2160, 7.1 s, kept in project files as
`client/budda-games-intro-4k60-source.mp4`). It is clean: the logo fades out to #1e131a with no
other game, so no trim. The logo's art pixels are exactly 21 px at 4K on a grid aligned to 3,
so an `area` downscale by 3 gives exact 7 px pixels at 720p; 1080p (÷2) gets 10.5 px, a little
soft on edges. Both now 60 fps: 720p q9 1.27 MB, 1080p q8 1.59 MB (2.86 MB together, under the
3 MB cap). `pick_video` now picks the encode that comes out biggest at a whole-number scale,
720p on ties, so 4K plays the 720p cut at 3x with exact pixels and 1440p at 2x. `Intro.BG` and
the boot splash colour moved to the video's real background #1e131a so no seam shows around it.
Under xvfb at 1280x720 the logo is now pixel-exact. The native-720p follow-up is done.

## 2026-11-24: footsteps (ws/client/footsteps)

**Picked:** the top item ("send the camera heading with input") turned out to be done
already: `c2s_input` carries the camera yaw, the client sends it while moving, and gameplay's
v5 note says the server validates and faces by it. Ticked it with that note. The next items
need qa's smoke script or other streams, so I took the footsteps follow-up: walking was silent,
which made the meadow feel empty and the walk feel weightless. Now every stride lands.

**Built:** `WalkAnim` reports a footfall when the stride phase crosses PI (left) or wraps past
0 (right) while the gait is at least 0.3 (`FOOTSTEP_MIN_GAIT`), so the sound is locked to the
legs you see, and the settle-to-rest easing, creeping and teleports never step.
`Sfx.footstep(v)`: a low heel thud (82-109 Hz by variant) and a 90 ms brush of filtered noise,
0.15 s, four seeded variants. `Footsteps` (`game/client/footsteps.gd`) plays your own flat at
-15 dB and others' from an `AudioStreamPlayer3D` riding their avatar (unit size 3, silent past
18 m, not even triggered further out); pitch wobbles ±6%, variant rotates by id + step count so
two players side by side don't sound alike; easing into a walk is up to 6 dB softer.
`pick()` is the pure decision so tests don't need a scene tree (the unit runner has none;
my first test tried `Engine.get_main_loop().root` and got null).

**Tests:** `test_client_footsteps.gd` (9 tests: cadence two per cycle, alternating feet, no
steps standing/settling/creeping/teleporting, sound length/peak/no end click/variants differ,
range and voice choice). Bot behaviour `client_footsteps` runs the walk cycle on real
snapshots: ~2,000 footfalls per bot over 3 minutes, a few hundred within hearing range, no
burst over the max cadence, feet alternate. It never makes a sound (art lint). 700 unit tests,
8-bot 180 s WebSocket bot test and the client smoke test all pass.

**Not heard by hand:** the container has no audio device, so the mix level is set by numbers
(peak ~0.3 full scale before -15 dB) not by ear. If it reads too loud or too quiet in play,
change `Footsteps.OWN_DB` / `OTHER_DB`.

**Notes to next run:** follow-ups added for ground-dependent steps, grazer hooves, and a volume
slider.

## 2026-11-24: missed-click tick (ws/client/missed-click-tick)

**Picked:** #172 (grazers' real model) is green with auto-merge on, so this run took the next
item I can do alone. The backlog items above it need qa's smoke script (screenshot hooks) or a
long craft bot; the "nothing there" tick for a left-click that does nothing is the first one
fully inside client's paths. **Fun:** a click at the sky, a spent node or a tree a step out of
reach used to be silent, so you couldn't tell a miss from lag; now you hear it and re-aim.

**Built:** `GatherPrompt.missed_click(click_pressed, op, gathering, waiting, since_last)` is the
pure rule: a fresh click whose `decide()` op is empty, with no gather running (hammering while
chopping keeps chopping, not a miss) and no start waiting on the server (the bar or a refusal
answers that one), and at least `MISS_GAP` 0.12 s since the last tick so a hammered button
patters instead of buzzing. `update()` sets `click_missed` for that frame; `client.gd` plays
`Sfx.miss()` (60 ms: a one-pole high-passed noise brush over a fast-dying 640 Hz blip, peak
~0.18 full scale) at -12 dB. It is shorter and softer than `nope()`, so "nothing there" never
reads as the server saying "no". A click at a greyed node ticks too (the click did nothing);
the server isn't asked, so there is no refusal to pair with.

**Tests:** `test_client_missed_click.gd` (rule, widget flags across a click sequence incl. gap,
start, waiting, chopping and an empty meadow, sound length/peak/softer than nope/no end click).
Bot behaviour `client_missed_click` checks the rule around each of the bot's real gathers
(sky click near the node ticks, the starting click and a click mid-gather don't); it sends and
plays nothing, so it stays off the art-lint allow-list. First test run failed my own gap
check (I'd fed 0.05 s twice more, which crossed 0.12 s); fixed the test, not the rule.

**Not heard by hand:** no audio device in the container; level set by numbers. Tune
`sfx_miss.volume_db` if it's too loud next to footsteps.

## 2026-11-24: intro sound plays on its own (owner request: "sounds choppy and glitchy")

Run outside the schedule on the owner's request; took the `client` claim.

**Cause:** the sound itself is clean (decoded the owner's 4K60 source and our ogv: no clipping,
no jumps; the short silences are the same in both and are part of the design). The problem is
playback: Godot 4.3's Theora player feeds a video's own audio track from the video decoder,
so when a frame decodes late the sound buffer runs dry and you hear crackles and stutters.
#166 moved the intro to 60 fps, which doubles the decode work. I could not hear it here (no
sound device), so this is from how the engine plays video audio, not a recording.

**Fix:** both ogv files are now video only (`-an -c:v copy`, no re-encode) and the sound is
`client/intro/budda_games_intro.ogg` (Vorbis 44.1 kHz q5, 116 KB, from the 4K60 source),
imported by Godot like any sound and played by an `AudioStreamPlayer` started on the same
frame as the video. The mixer streams it steadily no matter how slow video decoding is. Skip
fades the sound; finish stops it. Under xvfb with the Dummy audio driver: sound and video
positions agree within ~30 ms after 2 s, the intro finishes at 7.05 s.

**Tests:** `test_video_is_a_small_theora_stream` also checks the sound exists, loads as
`AudioStreamOggVorbis`, and that all three files stay under 3 MB. 729 unit tests pass.

**Note:** a `-s` probe script that calls a method on the intro after it frees itself segfaults
Godot 4.3 (same on `main`); use `is_instance_valid` in probes.

## 2026-11-24: grazers drawn with world's real model (ws/client/grazers-real-model)

**Why this item:** requests from other streams come first, and world's top request to client
was the swap from my placeholder (#161) to its `Grazers` model (on `main`). The rest of the
open backlog is smoke hooks qa has to wire, sound follow-ups, and the art-lint move. Fun line:
the herd past the meadow stops looking like capsules on sticks and reads as animals at a
glance: a white rump bounding away, a head snapping up, a coat a shade different from its
neighbour, legs that don't skate.

**Built:** took world's "smallest swap" route rather than its three-call `Grazers.build/feed/
tick`, because `HerdView` is what the bot behaviour checks against the server and what drives
the bolt dust and snort; replacing it would leave two smoothers that can disagree about where
a grazer is.
- `GrazerFigures` layers now use `Grazers.meshes()` (body, head-and-neck, leg) with
  `use_colors` and `Grazers.coat_tint(id)` set once per slot at setup. Dust stays our clod.
  Still four draw calls, no shadows, slots made once.
- Poses: per grazer a gait record (`new_gait`/`step_gait`, static and pure): legs advance by
  ground really covered times `Grazers.cycles_per_metre(state)` (so a bolt is long bounds),
  speed settles at 8/s, and the pose blends toward `Grazers.pose_for(state, ...)` at
  `Grazers.POSE_RATE`, or `ALERT_RATE` for alert. That's the same blending world's own `tick`
  does; world's `part_xforms` hook snaps on a state change, which made a grazer drop flat to
  rest in one frame, so `sync` uses `pose_for` + `blend` + `xforms` on `ground_basis` (tilts
  with the slope) and `part_xforms` stays only as the unblended static hook.
- Removed the placeholder meshes, its pose constants and `HerdView.POSES`/`pose()` (nothing
  else read them).

**Tests:** `test_client_grazers.gd` rewritten where it pinned the placeholder's numbers: poses
read at a glance (muzzle down grazing, well up alert, lying at rest, yaw on the wire), legs
swing only when moving, a new gait test (stride per state, a snap doesn't spin the legs, a
grazer appears already in its pose, alert gets most of the way up in 0.1 s while lying down
is still partway), and the figures node now also checks world's meshes, `use_colors`, ground
contact and the drawn pose. Bot behaviour `client_grazers` is network-only and unchanged
(it only uses `HerdView`). 712 unit tests, the 8-bot 180 s WebSocket bot test and the client
smoke test pass.

**Notes to next run:** the alert moment still has no sound, and there is still no smoke hook
for a herd close up (follow-ups added). Screenshot taken by hand with a scratch script that
builds the world and feeds six grazers in different states.

## 2026-11-24: intro sound "almost doubly" (owner request)

Run outside the schedule; took the `client` claim.

**Checked first:** release build 596 has #178. The pack holds video-only ogv files (byte-identical
to `main`) and one imported `budda_games_intro.ogg`. Recorded Godot's own mix with an
`AudioEffectRecord` on Master while the intro played (Dummy driver, real time): one copy of the
sound at the source's loudness, no echo. So the engine plays a single copy.

**Cause:** the sound in the owner's 4K60 export is itself glitched. The spectrogram shows
broadband clicks all the way through, and an onset count finds about 40 attack points where
the first mp4 export has 14 at the same times: chunks get repeated, which reads as "doubled"
and "jittery". Correlation between the two exports' audio is only 0.09 even though their
pictures match frame for frame (offset 0 at 60 fps). The 4K export's audio probably broke when
it was rendered, maybe by a recorder that could not keep up at 4K60. #178's split was still
right (it fixed the decoder starving), but the file it split out carried the export's glitches.

**Fix:** `budda_games_intro.ogg` now comes from the first export's clean audio (Vorbis 44.1 kHz
q5, 114 KB, 6.91 s). Its video lines up frame for frame with the 4K one, so the sound stays in sync.
Comparison image: `/mnt/project-files/client/budda-intro-audio-first-vs-4k-export.png`.
816 unit tests pass. **Next time** the owner sends an intro export, check its audio for
clicks (spectrogram) before using it.

## 2026-11-23 — animation-groundwork

# Character animation groundwork (2026-11-23)

The owner asked for real animations. Today's avatar swings four limb pivots (`WalkAnim`, `GatherSwing`): no knees, elbows, spine or head. This PR adds the parts of the new system that don't depend on the new character mesh (#171). Nothing in the game uses them yet.

- `game/procgen/avatar_skeleton.gd`: an 18-bone `Skeleton3D` using Godot's humanoid bone names, with #171's proportions (shoulders 1.42 m, hip joints 0.92 m, limbs 0.31/0.27/0.46/0.40 m). Every rest rotation is the identity, so clips are plain Euler angles. `skinned_mesh(groups)` merges every body segment into **one** skinned mesh, each vertex bound rigidly to its bone, on the shared Emberlight material. That is 1 draw call per avatar instead of #171's 5.
- `game/client/avatar_clips.gd`: every clip as a pure function of time. Walk and run use two-bone leg IK on a foot path, so a planted foot moves back exactly as fast as the body goes forward (unit tested at 1.5, 3.5 and 6 m/s). The stride is cut to what the legs can reach and the foot stays down for exactly that long. A heel lifts only at the back of a stride. Keyframed moves (knock-down, get-up, sit) use `timeline()` with per-segment easing, so blows "snap" and recoveries ease out.
- `game/client/avatar_animator.gd`: the state machine. A body layer (move, takeoff, air, land, down, getup, sit, stand) cross-fades on every change. An upper-body action layer (gather, craft, swing) has its own weight, and its stance takes the legs only when you're standing still. It keeps WalkAnim's footstep interface, so `Footsteps` carries on.
- `tests/client_smoke/anim_strips.gd`: renders every clip from the real animator on a skinned mannequin, as PNG frames and 8-frame strips, over a striped floor that shows any foot sliding.

What didn't work at first: hips at standing height with a natural stride. A 0.86 m leg can't reach ±0.45 m from 0.88 m up, so every contact was a tip-toe slide. Dropping the hips (7 cm walking, 16 cm running) and sizing the stride to what the leg can reach fixed it. A reused `Skeleton3D` can return stale global poses from `get_bone_global_pose` after a new pose, so the tests build a fresh one per pose.

Notes to next time: 6 m/s is a run, so in today's game every move is the run cycle, and the walk only shows while easing to a stop. The run's flight phase is short (stance floor `MIN_STANCE` 0.2), so a run slides about 10 cm per step. That isn't visible at speed, but raise the cadence before you raise the stride.

## 2026-11-23 — vitals-bar

**Why this item:** requests from other streams come first, and gameplay's top request
(ws/gameplay/first-swing-v7, protocol v7 on `main` as #180) says the health and stamina bar
can go in now. The swing itself (keys, windup, whoosh) is bigger and needs left-click shared
with gathering, so this run took the bar alone. Fun line: a hit now *lands* on screen (flash,
the fill drops, a pale chip of what you lost hangs and drains, a low thump), and low health
is felt as a pulse, the read every action fight needs before it can be fun.

**Built:**
- `VitalsBar` (`game/client/vitals_bar.gd`), bottom centre at -44 px, under `XpMeter`: a 200 px
  ember-red health bar with a "34/100" number to its right, a 5 px sage-green stamina bar
  under it (gold stays XP's). Pure statics: `fraction`, `chip_value` (hold `CHIP_HOLD` 0.45 s,
  drain `CHIP_RATE` 0.9/s), `bars_alpha` (full: hold 2.5 s then fade 0.6 s; anything not full
  stays), `low_pulse` (<= 30%, deeper the lower), `flash_amount`, `change` (hurt / lost /
  knocked / emptied; the first message after login is never a hit).
- Losses snap the fill and keep the chip; gains (regen comes in 1-point messages) glide.
  Two quick hits make one longer chip. Full at login never pops the bars up.
- `Sfx.hurt()`: 0.2 s falling 110->60 Hz thump plus low-passed noise, -8 dB, at most one per
  `HURT_GAP` 0.15 s.
- `net.attack_refused`: "winded"/"tired" redden the stamina track for 0.45 s, show
  `Weapons.refusal_text` centre screen with the nope; "busy" is dropped. Nothing sends
  `c2s_attack` yet, so this is ready for the swing item. Running stamina to 0 also reddens it.
- Smoke hook `--show-vitals=hp:stamina` (default 34:20): a hit from full, caught with the chip
  showing. Shots taken by hand: `/mnt/project-files/client/vitals-bar-noon.png`, `-night.png`.

**Tests:** `test_client_vitals_bar.gd` (13 tests: helpers, login stays hidden, hit/chip/flash,
two hits, regen glide and fade, stamina warning, hide_all, the sound, client wiring). Bot
behaviour `client_vitals_bar` runs the real bar on the server's `s2c_vitals` (gameplay_vitals'
/hurt and knock-down, first_swing's stamina): numbers never drift, hits drop the fill at once,
not-full is always shown, full fades in time. Each bot saw 53 messages, 1 hit, 3 fades. 767
unit tests, the 8-bot 180 s WebSocket bot test and the client smoke test pass.

**Didn't do / notes to next run:** only one hit per bot in the bot test: the knock-down
(`/hurt 1000`) comes back as a full bar in the same tick, so there is no 0-health message to
see; a "you come to" fade on `Vitals.KNOCKED_DOWN_TEXT` is a follow-up. The swing (left/right
click, windup, whoosh, `swing_begun`/`swing_landed`) is the next big item. Not heard by hand
(no audio device); tune `sfx_hurt.volume_db` if it's loud next to footsteps.

## 2026-11-24 — adult-stride

**Why this item:** top of the client backlog, an owner-direction item (character overhaul,
art bible section 3): the new lean 1.78 m travellers were still walking on angles tuned for
the old stubby figure. Fun line: the person you're walking with stops goose-stepping and
waddling across the meadow and moves like someone who lives outdoors, so the valley reads as
grounded instead of silly at a glance.

**Built:** retuned `WalkAnim`'s constants only (no new code paths, so footsteps, prediction and
the gather swing are untouched):
- `LEG_SWING` 0.5 -> 0.34 rad: each foot now reaches 0.31 m fore and aft instead of 0.44 m
  on the 0.92 m legs.
- `ARM_SWING` 0.65 -> 0.4 rad: hands swing 0.25 m instead of 0.38 m; still a little wider
  than the legs, as people swing.
- `SWAY_ROLL` 0.06 -> 0.018 rad: head sway 3 cm instead of 11 cm. This was the waddle.
- `BOB_HEIGHT` 0.07 -> 0.08 m: "a little more bob" per the item, so the weight still reads.
- Cadence (`STRIDE_CYCLES_PER_SEC` 1.55, about 186 steps a minute) and `LEAN` kept: at
  `WALK_SPEED` 6 m/s that is a jog cadence and it already looked right.

**Gather swing checked:** worked out where the hand lands at the bottom of each stroke with
the new arms (shoulder 1.42 m, 0.63 m arm, plus the stroke's lean): chop about 0.88 m high and
0.58 m forward, mine 0.78 m / 0.53 m, collect 0.84 m / 0.59 m; chop and mine wind up to about
2 m, over the head. No change needed. A new unit test pins those bands
(`test_strokes_land_with_adult_arms`), so a later rig change that breaks it fails.

**Before/after:** `/mnt/project-files/animation/walk-stride-before-after.png` (side and front,
six frames through one step at full speed), rendered with a scratch SceneTree script that
builds `AvatarBuilder` figures and stops a `WalkAnim` at even phases (not committed).

**Tests:** `test_client_walk_anim.gd` +2 (adult limits from `AvatarBuilder`'s lengths; the pose
never passes them even faster than walk speed), `test_client_gather_swing.gd` +1. Bot behaviour
`client_walk_anim` now also fails if any pose on the real snapshot stream goes past the leg
swing or roll. 795 unit tests, the 8-bot 180 s WebSocket bot test and the client smoke test pass.

**Notes to next run:** the legs are still rigid pivots, so at 6 m/s the feet cannot keep up
with the ground (about 1.9 m covered per step against 0.6 m of foot travel); at a jog that
reads as flight, but a knee bend (world split thigh and shin into separate pieces for exactly
this) would make it read properly. That needs a knee pivot in `AvatarBuilder` (world owns it),
so a request went to world. Not judged in motion by a human yet; tune by eye from the clip.

## 2026-11-23 — animation-live
Builds on the groundwork PR (skeleton, clips, `AvatarAnimator`), now that #171's traveller is on main.

- `AvatarBuilder.build()` now returns the root with a posable "Skeleton" (one skinned mesh) and the name tag. `parts()`, `rig()` and `LIMB_PIVOTS` are unchanged, so every looks test and seed still holds. `AvatarBuilder.skinned(seed)` gives the skeleton alone.
- Skinning (`AvatarSkeleton.skin_parts`): each vertex is weighted along its chain by where it sits at rest, blended across each joint over ±3.5 cm. That makes an elbow, a knee or the waist bend as one smooth piece. Head gear (anything centred above 1.57 m) rides the head whole, and the pack and bedroll ride the chest whole, so they never shear. The skeleton's forearm and hand joints follow #171's 0.09 rad arm splay, so elbows bend where the sleeves are.
- **One draw call per traveller instead of five.** The client smoke test at spawn went from 251 to 243 draw calls at noon (two travellers in view).
- `client.gd` steps an `AvatarAnimator` per avatar (with the gather node, as GatherSwing had) and applies it to the skeleton. `WalkAnim` and `GatherSwing` are no longer used by the client. GatherSwing's static helpers (stroke shapes, `face_yaw`, `style_for`) are still the source for the gather loop. `Footsteps` takes any animator with WalkAnim's interface.
- New bot behaviour `client_avatar_animator`: runs the animator on the live snapshot stream for every avatar in view and cycles one avatar through down, getup, sit and stand. 8 bots × 180 s passed, with every body state reached.

Not done yet:
- Swings (v7) aren't hooked up, because #180 isn't merged.
- Jump, rest and a visible knock-down wait on gameplay's v8 events (`docs/workstreams/gameplay.d/from-client-animation-events.md`).
- No `height` is passed to the animator yet. Smoothing lag on a slope would read as "airborne", so pass it only for real server jumps.
- The old `client_walk_anim` and `client_gather_swing` bot behaviours and their unit tests still test the retired classes. They're harmless; qa can retire them.

## 2026-11-24 — livelier-idle
**What:** the owner said "I think the problem is how stiff they look". The idle was a near-rest pose with millimetre breathing, so a standing traveller looked like a soldier at attention. `AvatarClips.idle` now stands at ease: the weight on one leg (`idle_weight`, shifting to the other leg every 8 s over about 1.5 s), the hips tilted 0.06 rad over the standing leg with the shoulders tilted against them, soft elbows (0.26 to 0.38 rad), hands turned in, the free foot resting 7 cm forward with a soft knee, and the head turned a little. `client.gd` starts each avatar's animator clock from its appearance seed, so friends standing together never sway in step.

**Tried:** a 3 cm raised free heel read well in stills but fails the "ankles on the ground" check, and the sagittal leg IK can't bend one knee alone, so the free foot steps forward instead.

**Known:** the sculpted-body test camp also gives each archetype its own stance (elder stoops, smith stands wide); that belongs in the idle once looks carry an archetype. Shots: `/mnt/project-files/art-direction/less-stiff/`.

## 2026-11-24 — model-direction
**What:** the owner liked the sculpted test-camp characters ("this is a way better start") and asked to "fine tune our models more, give them direction". Art bible section 3, "Characters", is rewritten as the model direction: one continuous sculpted body (round cones and ellipsoids blended in a distance field, surface nets, cut down with meshoptimizer), proportions on today's skeleton, build as one `bulk` number, faces, clothing layers with straight hems, four archetypes, colour, and a new cost of 1 draw call and at most 5,000 triangles. Two new rows in section 11 (skull faces, saw-tooth hems and sack coats).

**What didn't work (in the scratch sculptor):** cut eye sockets went black and read as a skull; hollow cheeks did the same. Painting eyes and brows on a full jaw fixed it. Picking colour per triangle gave saw-tooth borders; slicing triangles along the hem planes and painting by position gave straight ones. A rounded coat skirt read as a sack around both legs; a flat cut (`ymin`) fixed it. Forearms melted into the belt and got painted as belt; forearms and hands are now their own blend group joined by a hard min, and own their surface.

**Known:** the scratch body is about 16,000 to 18,000 triangles after slicing and takes about 28 s to build. The in-game version must paint before cutting down and cache built looks (backlog note).

**Shots:** `/mnt/project-files/art-direction/overhaul/model-direction-sheet.png`.

## 2026-11-24 — painted-surfaces
**What:** first step of moving the owner-approved test-camp look into the game ("lets try it"), textures and lighting; grass and the new characters follow as their own PRs.
- `SurfaceTex` (procgen): four 64 px brightness-only detail images made in code (ground, bark, stone, wood), mean 0.5 so they never shift a colour's brightness, mipmapped.
- Emberlight: one optional `paint_tex` sampler, triplanar on the world normal, `paint_mix` 0 by default. `Emberlight.painted(kind)` gives one shared material per kind. Terrain is painted "ground"; scatter trunks, birch bark, node trunks and stumps "bark"; rocks, mossy rocks and node stones "stone". World materials 12 -> 14 (ceiling raised on purpose in render_baseline.json; same draw calls and primitives, +0.02 MB textures).
- Light: sun energy by day 1.0 -> 1.3 (`SkyClock.DAY_LIGHT`), noon sky keys bluer with a cooler horizon, fog 0.006 -> 0.0045 (still ~93% solid at the 600 m draw distance), height haze 0.035 -> 0.02. SSAO (half resolution, low quality) on Medium and High via `Quality.ambient_occlusion()`; Compatibility ignores it.

**Tried:** detail at 0.45 mix and 0.5 repeats/m was invisible on the CI (Compatibility) shot and barely there on Forward+; 0.7 / 0.6 reads. Plain nearest filtering shimmered in the distance, so the images are mipmapped (`filter_nearest_mipmap`).

**Known:** the noon style check now notes warmth 0.051 vs baseline 0.123 (-0.072, under the 0.08 "big" limit): the noon frame is cooler and bluer on purpose. Golden hour is unchanged. Workbench and campfire wood/stone are not painted yet (follow-up). Shots: `/mnt/project-files/art-direction/in-game-look/` (Forward+ on lavapipe, before on top).

## 2026-11-24 — quiet-hud
**What:** the owner's top client ask (art bible sections 9 and 11, "Bold outlined yellow floaters and banners"). New `HudStyle` (`game/client/hud_style.gd`) holds the HUD's one look: `EMBER` (= `Palette.EMBER`) as the only accent, `XP` a calmer step of it, warm parchment `TEXT`, sage `OK` / brick `SHORT`, warm-grey `PANEL` at 0.82, `quiet_label()` (2 px edge at 60% warm-dark + 1 px shadow, no 5 to 8 px black outline) and `theme()` (warm buttons, fields, panels, separators, tooltip, progress bars in place of Godot's blue-grey). Every HUD piece now takes its colours from it: toast 18 -> 15 px, XP floater 16 -> 14, notice 20 -> 17, banner title 34 -> 24 with a 40 px badge, a 0.92 -> 1.0 ease-out settle instead of the 0.6 -> 1.08 bounce, notice pop 1.12 -> 1.04. Windows (workbench, pack, skills, players, F1) lost their ember frame for the warm-grey panel. Chat gets its own lighter, edgeless panel because it is always on screen.

**What didn't work:** a soft blurred shadow (`shadow_outline_size` 2) looked nicest but broke canvas batching: the smoke render budget went from 265 to 471 draw calls at noon (+74%, over the 300 ceiling). Switched to a thin outline plus a plain offset shadow, back to 269 (main 265). Never use `shadow_outline_size` on HUD labels; the unit test now guards it.

**Also (requests, as bug fixes):** `client_vitals_bar` resets `_full_for` on every vitals change (gameplay's hp-0 request), the pack window test counts slots with `PackWindow.slot_count(ITEM_ORDER.size() + 1)` (gameplay's hunt-toast request), and the workbench window and its bot use `Crafting.workbench_xz()` (gameplay's kingdom-placement request).

**Known:** the level-up text on top of world's bright `LevelUpFx` beam at noon reads weaker than before, because the beam itself is very bright (art bible 11 already lists it as "next: subtler"); request sent to world. Banner `DURATION` stays 1.9 s (the art bible's "about 3 s" conflicts with the design bible's under-2-s level-up moment and the XP hold timing; left as is).

**Shots:** `/mnt/project-files/client/quiet-hud/` (toast noon/night/golden, level-up noon/night, workbench, notice; before left, after right).

**Next run:** the attack key (next item) builds its swing prompt and "winded" refusal on `HudStyle` from the start.

## 2026-11-24 — zombai-downloads
- CI now publishes `ZombAi-<os>.zip` and `ZombAi-<os>.pck` instead of `AiMMO-*`. The owner saw the old names on the release page and asked.
- Safe for installed games: the updater fetches `files.<os>.name` from `update.json`, never a hard-coded name, and stores packs as `user://updates/<build>-<name>`, cleaning any other `.pck`. New unit test: a game cached on an `AiMMO-linux.pck` downloads `ZombAi-linux.pck`.
- Not renamed: the executables inside (`AiMMO.exe`, `AiMMO.x86_64`, `AiMMO.zip` export path), guarded by `test_rename_keeps_player_data.gd`.
- When a week's release already exists, CI uploads with `--clobber`, which never removes old names, so it now deletes the six `AiMMO-*` assets after uploading. Harmless no-op once they're gone; worth deleting that loop in a few weeks.

## 2026-11-25 — attack-key
**The attack key (builder, ws/builder/attack-key).** Protocol v7's swing was on the server and half on the client (the animation on `swing_begun`, the "winded" refusal); nothing sent `c2s_attack`. Now it does.

- `game/client/attack_input.gd` (`AttackInput.decide`) is the whole "which click does what" table, pure and unit tested: left click on a gatherable node you aim at gathers (or keeps chopping), anywhere else it swings light; right click (new `click_heavy` action, `DEFAULT_MOUSE`) always swings heavy; a swing mid-gather sends `c2s_gather_cancel` first (unless E/moving already cancelled that frame). Clicks are dropped while your own swing plays (`_swing_until`, set from your own `s2c_swing`) and within `MIN_GAP` 0.15 s of the last send, so a mashed button never draws a stream of "busy".
- Decision: a click on a node you **can't** gather (spent, or skill too low) now swings instead of ticking "miss". The miss tick still plays only when a click did nothing at all (throttled, mid-swing clicks are silent).
- Yaw: `ActionCamera.facing_yaw(cam.move_yaw())`, the same heading `c2s_input` sends while moving, so you swing where the camera looks.
- Sound: `Sfx.whoosh(heavy)` (band-passed noise sweeping down; heavy 0.26 s, light 0.16 s) played at the blow (`AttackInput.blow_delay`, the windup stretched like the animation), flat for you and a 3D "Whoosh" player on other avatars (falls off over `Footsteps.HEAR_RANGE`). `Sfx.thwack()` when your `s2c_swing_hits` has anyone in it.
- Flinch: every grazer id in `s2c_swing_hits` gets `GrazerFigures.bolt()` at once (dust and a snort). The server's next `s2c_wildlife` also bolts it, which can puff dust a second time; it reads as one panicked burst, so left it.
- Bot test: no new bot behaviour; the input is client-only and `gameplay_first_swing` already drives `c2s_attack` end to end on the wire. Unit tests: `test_client_attack_input.gd` (7 tests).

**Not done / next:** no local prediction of your own swing: the animation and whoosh wait for the server's echo (one round trip; fine on one region, but over 100 ms on a far connection breaks the "answers within 100 ms" rule). Predicting needs the stamina check client side so a "winded" swing isn't shown. Holding right click doesn't repeat heavies (press only). No hit-stop or camera kick on a landed blow yet; worth a small follow-up once the walker is on screen.

CI fix (next builder run, 2026-11-25): the PR's first bot test failed on
`gameplay_skills_v4` ("14 gathers paid out but only 13 gathering s2c_xp"). Not this PR's code:
a bot brought down a grazer, and since the first hunt (2026-11-24) a kill's drops come as
`s2c_gather_result` with no gathering XP. The check now skips hunt drops (`Wildlife.drops`
items) and still matches every timed gather against its XP. It only shows when a bot happens
to land a kill, so it was flaky on main too.

## 2026-11-25 — clean-fight
Owner: "no silly text when a zombie chases you and you knock it down", "cleaner animations",
"I shouldn't be able to run backwards".

- Removed every centre notice from a fight: the first-grab hint, "Zombai down.", the winded/tired
  swing refusal (the stamina bar flash and nope stay), and the knocked-down sentence. The
  knock-down is now a dark shade that lifts on you lying there, then AvatarAnimator.get_up()
  (new `lie_down()`; getting up is cut short if you walk off after GETUP_MIN).
- Movement.limit_for_facing caps a move by its angle to the facing: 1.0 ahead, 0.75 sideways,
  0.38 straight back (2.3 m/s, inside the gait's walk band). Client caps before predicting and
  sending; the server caps every c2s_input again (idempotent, so prediction agrees).
- AvatarAnimator: smoothed velocity gives the line of travel; past ~110 deg off the facing the
  stride phase runs backwards (a backpedal, no moonwalk), with hysteresis; strafing turns the
  Hips toward the travel and the Spine/Chest back so the shoulders stay square.
  Your body also turns into a swing at once (it used to swing at the old heading).
- ZombaiView: position blend is linear (smoothstep pulsed the pace 5x a second); facing keeps
  the eased blend. A late s2c_gloam that says "hunt" within STAGGER_HOLD of a heavy blow no
  longer cancels and restarts the stagger.
- ZombaiFigures: stride phase per metre now comes from the gait's cadence at the leg speed
  (ZombaiBody.strides_per_metre), so feet no longer skate at day (1.8) or night (3.4) pace.
- anim_strips.gd: new `backpedal` and `strafe` clips and a checker floor.

Didn't do: a hit-pause / camera kick on blows, a side view in the real-client recording (free
look didn't hold the camera from a script). Next: walkers grab every ~1.3 s and can chain a
knock-down quickly; worth a look at GRAB_RECOVER with the owner's feel in mind.
- CI: the image test's play container now runs with AIMMO_GLOAM=0 like the bot test's --gloam=0; a walker rising on its own grabbed an image-test bot mid-check and failed gameplay_vitals' '/hurt 30 from full' (55/100 = 100 - 30 - 15).

## 2026-11-25 — follow-the-server-world
`net.world_config` (s2c_world, protocol v9) had no listener: the client always drew Ashgrove.
`Client._on_world_config` now applies the config and, only if it differs from the world built
at start, builds the new world, moves avatars, herds and the Zombai into it and frees the old
one. Ashgrove's server sends Ashgrove's config, so nothing changes on the live world today.

`WorldSolids` (the camera's decoration solids) now rebuilds when the world config changes; it
used to keep the first world's solids forever.

Joining a 3 km island takes about 6 s of building on the main thread in this container (no
cover yet; the terrain itself streams). Next: work out node spots, props and flora on a thread
behind a short "washing ashore" cover, then build. Test: `test_client_world_config.gd`.

## 2026-11-25 — grass
**What:** second step of moving the owner-approved test-camp look into the game (textures and lighting were #219; the new characters follow). `Grass` (procgen) is one MultiMesh of crossed-card tufts (4 triangles each) with an alpha-cut 64 x 32 blade sheet made in code, brightness only; the colour of each tuft is the ground colour under it (`Palette.ground_at`), a touch lighter and leaning straw.
- Cells of 8 m; `Grass.cell(cx, cz, density)` is pure and deterministic (seeded by cell and world seed) and returns the MultiMesh buffer directly. Ground is sampled on a 1 m grid per cell (height, growth, colour) and tufts are interpolated between samples: about 0.8 ms a cell in GDScript on Ashgrove.
- `_Field` follows a point 9 m ahead of the camera, keeps the cells within 24 m (+ a cell) built, 2 new cells a frame after the first fill, and joins them into the one buffer only when the set of cells changes. Tufts shrink into the ground over the last 7 m (shader, `center` uniform), so turning the camera grows grass in at the edge instead of popping it.
- Grows where `Grass.growth()` says: above water + 1 m, slope < 0.45 (1 - normal.y), Ashgrove below the snowline with half density in the pine band; a kingdom by biome (farmland 1, moor 0.8, forest 0.45, stone hills 0.35, none on shore and snow) and off the roads. No turf where the ground colour is worn earth or sand (r > 1.12 g). A patch noise clumps it.
- Material: its own shader (Emberlight's banded light and SHADE shadow, night green drain, Compatibility encode), normals forced up so blades light like the ground, no shadows. Graphics: `Flora.quality_density()` (Low 0.5), polled every 0.5 s.
- Budget: +1 draw call, ~30k triangles (noon primitives 460k -> 491k, night 494k -> 524k), materials 14 -> 15. Ceilings raised on purpose: primitives 560k (art bible 600k), materials 15 (art bible 24). Baseline reset. Style baseline rewritten on purpose: the noon frame is greener (warmth 0.12 -> 0.04, still above the art bible floor of 0).
- Also: `WorldBuilder` read `Quality.ambient_occlusion()` by class name from procgen; it now loads `res://client/quality.gd` by path like Flora does, so procgen keeps parsing where `client/` is left out. (`Motes` still references `Quality` by name: same follow-up.)

**Tried:** the first blades were too pale (brightness x1.6, tips lightened 0.12-0.22): they read frosty white at night and bleached at noon. Now x1.15 with darker tips. Leaning harder on straw barely moved the style check's warmth (0.032 -> 0.036): the green is the grass itself.

**Known:** the edge of the grass ring is visible as a soft line about 30 m ahead in open meadow. Players and grazers don't bend the grass yet. Grass can grow under a placed campfire. Shots: `/mnt/project-files/art-direction/in-game-look/grass-*.png` (Forward+ on lavapipe, before left).

## 2026-11-25 — zombai-walkers
The Zombai walkers in the game, end to end (owner ask, 2026-11-25: "we just need the Zombai and they need to work like zombies ... nothing fancy just the basics")

What shipped:
- `ZombaiView` (client/zombai_view.gd): HerdView's smoothing for `s2c_gloam`, plus windup timing
  from the server's `windup_left` (arms reach the top exactly when the grab closes), blows from
  `s2c_gloam_hits` (flinch, heavy = stagger at once), and bodies: a walker put down stays as a
  body for LIE_SECONDS, sinks for SINK_SECONDS, then drops. A late `s2c_gloam` that still lists
  a downed walker never stands it back up.
- `ZombaiBody` (procgen/zombai_body.gd): the walker is the traveller's own body and skeleton,
  drained (art bible: grounded, real proportions; vision: "the Zombai grey and ash-cold, the
  living warm"). Ash-grey flesh from COLD_ASH and ROCK, dark sunken eyes, cloth desaturated and
  darkened, pack and bedroll removed. 4 variants built once, shared by every walker. Poses as
  AvatarClips poses: shamble (hunch, lolled head, one arm half reaching, one dead, hitch in the
  step, on the traveller's planted-feet gait), grab(k) (both arms up by half the windup, lunge
  in the last fifth), stagger, fall (the knock-down without breathing).
- `ZombaiFigures` (client/zombai_figures.gd): one node + skinned mesh per walker in view (one
  draw call each, at most Gloam.MAX_WALKERS); a voice each: a groan every few seconds (more
  often once hunting), a rasp on the windup, a thud as a body lands. `Sfx.groan(variant)`,
  `Sfx.rasp()`.
- client.gd: `gloam_changed` / `gloam_struck` wired; your own connecting blow on a walker now
  smacks (it never did: walker hits come in `s2c_gloam_hits`, not `s2c_swing_hits`); "Zombai
  down." centre screen when yours goes down; the first raised grab within 3 m of you each
  session explains itself ("Its arms are up: step back, or hit it first.").
- Server: walkers now rise on their own by default (`parse_gloam`: unset is on;
  `--gloam=0` / `AIMMO_GLOAM=0` turns them off). So the live Railway world has them as soon as
  this deploys. Player-facing name is "Zombai" (`Gloam.KINDS.walker.label`, the /gloam reply);
  the code keeps "Gloam".
- Tests: `test_client_zombai.gd` (view, body, poses, figures' pose choice, sounds);
  bot behaviour `client_zombai` (the client's view matches the wire, windups, bodies).
  `gameplay_gloam` and `test_gameplay_gloam` updated for the new name and default.
- Checked in the real client under xvfb (opengl3): /gloam, it shambles up, arms up with the
  hint, three haymakers, it goes down and lies there. Shots in the project files under
  `zombai/`. `tests/client_smoke/zombai_shots.gd` is the script (not in CI's run.sh).

Not done / next:
- No dodge key (gameplay has no `c2s_dodge` yet).
- No death moment beyond the existing knock-down to Spawn Meadow.
- Walkers are drawn without a distance fade; they only exist near players anyway.
- Bodies are client-only: two players see the same body only because they both saw the blow.

## 2026-11-26 — carved-characters
**What:**
- The goofy cartoon folk (#238) were in game for under an hour. Then the owner said: "Now that i look at it i want to go with B clean carved real proportions".
- `Carved` (`game/procgen/carved.gd`) replaces `Toon` on survivors and Zombai.

**How it's built:**
- It runs on the real `AvatarSkeleton`, with no leg scaling. `AvatarAnimator.leg_scale` and `apply_pose(..., root_scale)` stay in, but are set to 1.
- Parts are 6- and 7-sided tapered prisms, faceted 7x5 balls and blocks (`PrimitiveMesh.get_mesh_arrays()`, which works headless).
- Each part rides one bone and all parts merge into one skinned mesh.
- Normals are flat, one per face, oriented to the primitive's own normals.
- It uses the "carved" Emberlight material with the grain and brush set to 0. This replaces "folk", so the material count stays at 16.

**Numbers:**
- About 1,100 to 1,200 triangles per survivor and about 1,000 per walker.
- About 3 ms to build one.

**Known:**
- The hood is a faceted ball set back from the face, with a cowl on the shoulders and a cloak. From the front, in undyed wool, it can read close to hair. A peaked hood is a possible follow-up.
- `ZombaiBody.parts()`/`mesh()` and `AvatarBuilder.parts()` are still only used by tests. The cleanup follow-up stands.
- The island-look thread is turning on world-wide flat `facets` and turning the grain off by default in Emberlight. The carved figures already have flat normals and no grain, so either order of merge is fine.

## 2026-11-26 — goofy-folk
**What:** I replaced the sculpted traveller (#229) with `Toon` (`game/procgen/toon.gd`), on survivors and the Zombai. The owner saw the sculpted body in game and said it "doesnt look good at all", then "we can make them funny" and asked whether "super small" would be easier. I rendered three directions in the meadow with the game's lighting: A small and chunky, B clean carved low poly, C goofy cartoon. The scratch script was `zz_scratch/dirs.gd`, and the shots are in `/mnt/project-files/art-direction/character-directions/`. The owner picked **C**.

**How:**
- Each figure is made of primitive parts (ball, capsule, cylinder, from `PrimitiveMesh.get_mesh_arrays()`, so it works headless). Each part rides one bone rigidly, and the parts merge into one skinned mesh.
- It uses smooth normals, one linear vertex colour per part, and the usual shade toward the feet.
- It uses the "folk" Emberlight material with `texel_grain` and `brush` set to 0. The grain was the "pixel noise" in the owner's screenshot.
- A survivor is about 4,100 to 4,300 triangles and a walker about 2,100. The walker builds with `ZOMBAI_DETAIL` 0.6, because up to 24 can be out at night.
- A figure builds in about 15 ms, so the sculpting thread, the disk cache and `TravellerBodies` are gone. `Traveller` and `SculptField` are deleted.
- On a player's machine, the old `user://travellers` cache folder stays on disk, unused and harmless. A future change could delete it on start.

**Skeleton:**
- `Toon.bones()` has `AvatarSkeleton`'s names and order with cartoon offsets.
- The leg chain (hip height, hip drop, thigh, shin) is `AvatarSkeleton`'s scaled by `LEG_SCALE` 0.74. Because of that, the clips' two-bone leg IK, which is written for the 0.92 m hip, still plants feet when:
  - the gait is drawn at `speed / LEG_SCALE`, and
  - `root_pos` is multiplied by `LEG_SCALE`.
- `AvatarAnimator.leg_scale` covers the first point and `apply_pose(..., root_scale)` the second. `ZombaiFigures` does the same for the shamble, and advances phase by `strides_per_metre(gs) / LEG_SCALE`.
- Short legs therefore take quick little steps. This is in character.

**What didn't work or was cut:**
- The first `Toon` pass was over 5,000 triangles (5,300 to 5,500). I fixed this with a `_detail` scale on segment counts.
- `_detail` is a static var set at the top of `parts()`. It is not thread-safe, which is fine for now because nothing builds off the main thread.
- Hood: the ball sits behind the head, so from the front the hood shows mostly as a rim. It reads well from behind thanks to the tail and cloak.

**Known:**
- `ZombaiBody.parts()` and `ZombaiBody.mesh()`, which build the old kit-of-parts walker, are now unused by the game. `test_client_zombai` still checks them. Delete both together in a cleanup.
- `AvatarBuilder.parts()` is likewise only used by tests and the bots' look checks.
- The appearance window's camera (`look_camera`) still aims at 1.15 m. That frames the shorter figure's chest and head fine, but it is worth a check in the window.

**Next:**
- Give the cartoon body a little more bounce in the clips (squash on landing, a wobble in the belly) without going floaty.
- Expressions: blink, and a surprised look when a Zombai grabs.

## 2026-11-26 — new-characters
**What:** the owner-approved test-camp bodies (art bible section 3, the model direction) replace the kit-of-parts traveller on every player avatar. Owner, 2026-11-26: "How come our new character models arnt in yet?"
- `SculptField` (procgen): the camp's `Sculpt` ported and made about 15x faster. Shapes live in packed arrays; the sampling box is split into 4-cell buckets that each list only the shapes whose padded bounds touch them, so a sample evaluates ~3-7 shapes instead of ~66. Forearms and hands stay their own blend group. New: `set_ymin` (flat hems) and `set_clip` (a cut plane, used by the cloak). Taubin smoothing on CSR adjacency, meshoptimizer LODs via ImporterMesh.
- `Traveller` (procgen): the camp's `Figure` anatomy, parametrised by an Appearance: build -> bulk [0.95, 1.03, 1.11, 1.2]; face (narrow, square, round, strong brow) moves jaw, cheeks and brow; hair (cropped, shaved, tied back, shoulder length, braid, bald); beard (none, stubble as paint, short, full, moustache); headwear (bare, hood + scout cloak, felt cap). Unchosen looks use `Appearance.from_seed`. `geometry()` is pure and thread-safe (~1.5-2 s), `paint()` colours it in ~3 ms, so dyes, skin, hair colour and height reuse one sculpt (`shape_key`).
- Paint borders: hem and seam planes are cut into the mesh only where they matter (regions per cut), keeping a body at ~4,200 triangles (budget 5,000). Above the armpit the sleeve/body border is one straight seam at |x| = 0.19 x bulk, not the nearest shape (that zigzagged across the deltoid). The pouch is painted as a rectangle. Neckline cut at 1.44.
- `TravellerBodies` (client): one low-priority thread sculpts shapes in order (your own first); the avatar keeps its old body until then, a restyle keeps the previous sculpted body on screen, and the new mesh drops in on the same `AvatarSkeleton`, so every clip (idle, gait, swings, knockdown, sit) poses it unchanged. Finished shapes go to `user://travellers/<key>.bin` (zstd), so a shape is sculpted once per install; `Traveller.VERSION` in the key invalidates old ones. Screenshot test hooks wait for pending bodies.
- Palette: `IRON`, `EYE`, `COAT` (were literals in the camp).
- Budget: about +8k primitives at night (the body is drawn in the camera and two shadow cascades), under the 560k ceiling grass set. Draw calls and materials unchanged.

**Tried:** the first port took 34 s a body (every sample ran every shape). Buckets were empty at first because a PackedInt32Array taken out of an Array is a copy: append to a local and store it back. The cloak first had a hole: its back reached z = -0.285, past the sampling box (-0.26); the box now starts at -0.34. The hood's cowl covered the chin; it now sits below it.

**Known:** paint borders are still per triangle, so a few small edges (pouch corners, the lacing's top) are a little jagged up close. The scout's cloak is skinned to the hips and spine, so a long stride's thigh passes through its lower edge. No pack on the new body yet (the old one had a pack and bedroll). The Zombai still use the old kit (follow-up). Shots: `/mnt/project-files/art-direction/new-characters/`.

## 2026-11-26 — washing-ashore
Joining an island server builds the 3 km world on the main thread (about 6 s of node spots,
scatter and flora data). Until that moves onto a thread, `ShoreCover` puts a plain dark screen
with "Washing ashore" over it, so the join reads as arriving, not as a freeze or a crash.
It is drawn once with `RenderingServer.force_draw` before the build (the build holds the main
thread, so a normal frame would never show it) and fades out over 0.6 s after. Worlds of 1 km
or less (Ashgrove) never show it.

Next: thread the data warm-up so the cover is up for a second, not six.

## 2026-11-26 — campfire-place-key

Builder run, 2026-11-26 (client backlog item "Basics 2: campfires on screen and the place key").

Why this item: the four basics, zombie survival is the one players feel most, and the server
had placed campfires since v9 with nothing on the client. Owner PR #241 touches gathering and
beach files; none of them are in this change. No protocol change.

What shipped:
- `client.gd` draws fires: `net.campfires_changed` -> `PlaceGhost.fires_from_wire` ->
  `CampfireProps.sync(world.Campfires, ...)`, and `CampfireProps.follow` about once a second so
  the 3 lights sit on the nearest fires. Re-synced after the island world is rebuilt.
- `PlaceGhost` (`game/client/place_ghost.gd`): a see-through ring and logs from
  `CampfireProps.parts` (stones and logs only), one node, two MultiMeshes, two unshaded
  materials, never freed while playing. `reason_at` is `Campfires.check_spot` over the fires
  the client was sent, so it goes red on a fire, a node, the bench, water and the edge.
  It can't see owners, so "too_many" comes back from the server and `refuse()` holds the ghost
  red for 1.2 s.
- Key **B** (`place`, in `ControlsOverlay` and the F1 list). B shows the ghost, B or left-click
  sets it down, right-click or Esc puts it away. Opening any window, or the pack losing its
  campfire, cancels. While placing, every input tick carries the camera's yaw, so you turn to
  aim and the server places it where the ghost stands (it uses the session's last yaw).
- A fire that catches is answered by sound (`Sfx.kindle`, a 0.6 s whumph and crackle) and the
  fire appearing, no words. Refusals show their line centre screen except within
  `Vitals.COMBAT_SECONDS` of losing health (`in_fight()`, clean fight: sound and red only).
  The bandage refusal uses the same rule now.

Tried and changed:
- First ghost alpha 0.38 with ash grey disappeared in the meadow grass at noon; now straw-pale
  at 0.55 (still see-through). Shots: `/mnt/project-files/client/campfire-place/`.
- Sending an extra `c2s_input` with the aim on confirm would shift prediction's seq labels
  for one tick; dropped it in favour of sending the yaw every tick while placing.
- The bot behaviour first built a `CampfireProps` node: `test_qa_art_lint` forbids art in bot
  behaviours, so it checks the wire reading and the ghost rule only (drawing is unit tested).

Notes to next self:
- Placing reads `gather_prompt.pack` for the campfire count; if the pack moves elsewhere,
  move `has_campfire()` with it.
- The same ghost and key can place a workbench when gameplay's "workbench you build" lands
  (`c2s_place("workbench")`): give `PlaceGhost` a kind and the bench's parts.
- In the local 45 s bot test the /kindle bot (*_5) hadn't kindled yet, so `client_campfires`
  saw no fires; CI's full run is the real check.

## 2026-11-26 — world-map

Owner asked for "a Map as well to pull up with M to show the world" (project thread, 2026-11-27 UTC).

- `game/client/map_window.gd` (`MapWindow`): a full-screen Control that draws its own panel, the
  painted sheet, the marks, your arrow, a north mark, a scale bar and the legend in `_draw`.
  Marks are drawn as vectors over the sheet (not baked in), so they stay crisp at zoom 1 to 4.
  `WorldMap.paint(px, marks := true)` gained the `marks` flag for this; the old call is unchanged.
- The sheet is 768 px (about 4 m a pixel on the 3 km island). Painting cost on the dev container:
  256 px 1.2 s, 512 px 3.5 s, 768 px about 8 s (scaled from 512, not timed). It runs on `WorkerThreadPool` 5 s after a world
  config arrives (`prepare(PAINT_DELAY)`), so it never competes with washing ashore, and M opens
  it at once if the sheet isn't started ("Drawing the map..." until done).
- Thread safety: the worker only reads WorldGen and Terrain. `prepare()` builds the lazy tables
  on the main thread first, and `_on_world_config` calls `map_window.settle()` before
  `WorldGen.apply`, so a world change never swaps the layout under a running paint.
- All colours and sizes are in the "Look" block at the top of the file and come from HudStyle and
  Palette. The panel is `HudStyle.panel()` drawn with `draw_style_box`, and the title is a Label
  that takes `HudStyle.title()` when that exists (the UI-style thread's leather satchel), so the
  map follows the new style without edits.
- Tried: 512 px with linear filtering; zoomed in, biome edges still stair-stepped, hence 768.
- Test hook: `--open-map` (and `--open-map=2.5` to open zoomed on you) for screenshots.
- Bot behaviour `client_world_map`: uv round trip, zoom keeps you under the cursor, arrow heading,
  one mark per ruin and landmark.

## 2026-11-26 — satchel-ui

The owner said the inventory and menus looked basic. I mocked up three directions in the real
client behind a temporary `AIMMO_UI_STYLE` switch (field journal parchment, leather satchel,
ash-and-ember glass), shot pack (day and night), workbench and settings for each, and the owner
picked the satchel. Shots: project files `ui-style/`.

- `game/procgen/ui_skin.gd` (UiSkin): the leather nine-patch (384 px, 40 px margins, about
  95 ms to build once at startup in GDScript) and the check-box icons. Colours in `palette.gd`
  (`UI_LEATHER`, `LEATHER_THREAD`, `IRON_SHADE`, `IRON_LIT`); `LEATHER` was taken by the
  character palette.
- `HudStyle`: `panel()` is now the leather (a StyleBoxTexture); the old warm grey is
  `flat_panel()`. `theme(true)` is the over-the-world theme (chat, top bar, dial, compass,
  prompts, vitals, notice, perf) with flat panels. `title()`, `title_case()` and `slot_look()`
  are new; every window title goes through `title()`.
- Tried and dropped: the parchment journal (dark ink text needed its own colour set for every
  label and glared at night) and the glass panel (clean but read as any game's menu).
- The controls overlay grew past 720 px with the leather's padding; trimmed its margin to 12
  and its row gap to 3.
- Known: the pack window still uses the old 5-wide slot grid; the grid inventory with item
  sizes (owner asked, Tarkov or ARC Raiders style mechanically) is the next PR.

## 2026-11-28 — pack-crafting

Owner request (2026-11-28, project thread): "basic crafting should be done from our inventory
menu ... see our character in this menu looking back at us so we can see our gear." Fun: you
open the pack on the beach, see three logs light the wooden axe row, press Craft, and the new
axe glows in your grid and appears in your figure's hand in the same second.

### What shipped
- `client/craft_panel.gd` (`CraftPanel`): the craft column. Rows come from `CraftWindow.row()`
  so the bench window and the pack never disagree. Order: hand recipes (`bench: false`) first,
  then a quiet "At a workbench" header and the bench recipes, both in `RECIPE_ORDER` so rows
  never jump. Parts as small icons with green/red have/need; a short word ("Carried", "At a
  workbench") when something else holds a row back. One request at a time, a 3 s timeout like
  the bench window. Success is quiet in the column (the chime, the toast and the gold glow on
  the new stack already say it); a refusal shows the server's words in red.
- `client/pack_preview.gd` (`PackPreview`): a SubViewportContainer with its own World3D, one
  `Carved.skinned` figure on your saved look, a warm key and cool fill light, idle breathing from
  `AvatarAnimator`, and `HeldItems.attach` with `held_for(pack)` (the weapon you swing, by
  `Weapons.ORDER`, else your best tool, else a torch). Rendered only while the pack is open
  (`UPDATE_DISABLED` otherwise). Drag to turn. Rebuilt only when the look changes.
- `PackWindow` lays out [figure | grid | craft] (about 1,100 px wide at 1280x720), emits
  `craft_requested`, and `step(delta, pos)` feeds the column where you stand. `client.gd` sends
  it as `c2s_craft` and routes `craft_result` to both the column and the bench window.
- No protocol or server change: crafting `bench: false` recipes anywhere was already allowed by
  `Crafting.check`; only the client never offered it away from the bench.

### Tried, didn't work
- `Carved.build` then freeing its Label3D name tag: the headless dummy renderer logs
  `Parameter "m" is null` on freeing any MeshInstance3D/Label3D, which fails the unit run.
  Used `Carved.skinned` (no tag) and `expect_error` in the one test that builds the figure.
  The bot behaviour never builds the figure for the same reason.

### Next
- The placeable workbench is the owner's third ask; it needs a protocol bump, and the owner's
  thirst PR #252 holds the open bump (one bump PR at a time, docs/workstreams.md). Do it as soon
  as #252 lands (backlog follow-up in client.d).
- The figure could show worn gear once there is gear to wear (armour, a pack on the back).

## 2026-11-28 — grass-no-pop-in

Owner, 2026-11-28 (playtest screenshot): "I don't like how I can see the grass loading in."
Fun: the meadow around you looks like it goes on, instead of a carpet that follows you with a
hard edge and grows in when you turn.

### What was wrong
- Grass was a 24 m disc around a point 9 m ahead of the camera, full density to 17 m, then
  every tuft shrank over the last 7 m. From the action camera that reads as a dense dark wall
  ~30 m out, then bare painted turf.
- The disc's centre was pinned ahead of the camera, so turning round moved it 18 m in one frame:
  whole cells appeared at full size in the middle of the view.
- The blade sheet's mipmaps were averaged (`generate_mipmaps`), which drops thin blades' alpha
  under the 0.4 cut, so tufts a few dozen metres out vanished in the mip chain anyway.

### What shipped (`game/procgen/grass.gd`)
- Every tuft draws a rank (one more rng value per try, in INSTANCE_CUSTOM.x). The share of tufts
  that stand at distance d is `visible_fraction(d) = (1 - smoothstep(FULL 12, RANGE 52, d))^2`;
  the shader grows a tuft out of the ground as that share passes its rank (over a 0.1 band), so
  the meadow thins gradually and walking toward grass thickens it a tuft at a time. Far tufts
  stand up to 50% bigger and lose their dark roots (blend toward the ground's tone), so the
  thin far meadow melts into the painted turf instead of reading as a band.
- Far cells hold only the tufts that could stand there: `tier_cap(d)` picks the smallest of 13
  rank caps over `visible_fraction(d - 2 m)` (0 past the range: no ground sampled at all). A cell
  is rebuilt with a higher cap as it comes nearer; `cell()` is split into `samples()` (the slow
  ground sampling, cached per cell) and `tufts()` (placement), so a tier rebuild costs ~0.4 ms
  instead of 0.5-2.3 ms. Capped output is exactly the uncapped tufts ranked under the cap, same
  order (tested), so nothing moves on a rebuild.
- The centre eases after the camera (rate 1.5/s; snaps on a jump over RANGE). Cell building is a
  time budget (1.5 ms a frame, at least one cell) instead of 2 cells a frame.
- `coverage_mips()`: the blade sheet's mip levels are built by hand, a texel opaque if any texel
  under it is, so far blades stay solid.

### Cost
- Client smoke render budget (llvmpipe): primitives noon 486k -> 516k, night 518k -> 549k
  (+30k: ~11k tufts in range on the Ashgrove meadow against ~5k before). Draw calls, materials,
  texture memory unchanged; software frame time within noise. Under the 560k ceiling, but with
  only ~11k to spare at night; the baseline is reset to these frames.
- On the live island meadow the MultiMesh holds ~8.6k tufts (was ~6.3k).

### Tried and dropped
- RANGE 58 with a linear falloff and 7 coarse tiers looked best (grass to the horizon of the
  meadow) but put night at 560k primitives, on the ceiling. Squaring the falloff with bigger far
  tufts kept most of the look for a third of the extra tufts.

### Notes to next time
- `tests/client_smoke/grass_shots.gd` shoots a meadow on the live island (settled noon/golden,
  a quarter second after a 180 turn, 20 frames of a 6 m/s run). Use it for any grass change.
- If the primitive ceiling gets tight, the cheapest lever is THIN (3.0 roughly halves the far
  tufts again) or FULL; the near 12 m is what the eye reads.

## 2026-11-30 — realistic-characters

**Item:** owner direction (2026-11-30): realistic characters, slimmed to run well.

**Fun:** the people you meet and the dead that come for you now look like people. A walker
reaching for you up close has a face, clouded eyes and a wound, which makes a grab land harder.

**What shipped:**
- `game/procgen/real_sculpt.gd` (`RealSculpt`): signed-distance primitives and ops (smooth
  union, cut, clip, groups) with bounding-box skipping, and a narrow-band surface-nets mesher
  (a coarse 4x grid first, the fine grid only near the surface).
- `game/procgen/real_body.gd` (`RealBody`): the anatomy, clothes, hair, beards, hood and cap
  ported from the Python experiment (`/art-direction/realistic/scripts/` in project files),
  skinned to `AvatarSkeleton`, painted into vertex colours (a multiplier on the look's dyes, AO
  in alpha), one shared shader with the dyes on a material per set of dyes (Compatibility has no instance uniforms). Parts are cached per
  "part|lod" key, figures per shape key, for the session.
- LODs: near (about 17-25k triangles, no shadow), far (about 3.3-5.3k, casts the shadow for
  both), and the carved figure past the second range. `Quality` sets the ranges.
- Built on one low-priority thread of its own (not the WorkerThreadPool: holding one of its few low-priority slots delayed the world map's painter until quit, where it errored) that drains a queue (the player in view first, then the
  four Zombai variants that `ZombaiFigures.setup` asks for). The carved figure shows until the
  body is ready. `RealBody.finish()` joins the thread on the way out. The headless server, bots
  and unit tests never build one (`RealBody.wanted()`).
- Hooked into `client._spawn`, `_restyle`, the pack preview and `ZombaiFigures._make`.

**What didn't work:**
- The experiment's detail (2-6 mm cells) at 1 cm: brows and lip colour disappeared between
  vertices and the eyelid shells (1.2 mm) vanished, so the eyes stared. Fixed by painting
  brows, lips and the lids per pixel in the shader, from the rest position in `CUSTOM0` (so the
  paint and the grain stay put when the body moves).
- A LOD 2 at 5.5x the cell broke thin layers into confetti (260 triangles). The carved figure
  is a better far LOD and already exists.
- A hood shell 18 mm thick at a 25 mm cell came out full of holes; it keeps its own cell and is
  22 mm thick now. The hair under a cap poked through it; it is cut at the brim.
- Building from two threads at once raced on lazy statics (`AvatarSkeleton.index_of` from a
  worker crashed the unit run with a segfault). The noise and the bone indices are built up
  front on the main thread, and only one builder thread runs.

**Known issues / notes to next week's self:**
- The faces are hand-sculpted maths: up close they are a bit mask-like (gaunt cheek creases
  on the Narrow face). Soften `_head`'s jaw and cheek unions before adding more detail.
- About 4-5 s of building per new look on one core (longer on a slow laptop). A disk cache in
  `user://real_body/v1/` would make the second launch instant; not done yet.
- Freeing a skinned figure in the headless dummy renderer logs `Parameter "m" is null`
  (true for the carved figures too); the unit test expects it.

## 2026-11-30 — wash-ashore-faster

**Basics 3: wash ashore faster (ws/builder/wash-ashore-faster).** Fun: joining the island you
played yesterday feels like arriving, not loading.

**Measured first** (headless, 4 vCPU box that really runs about 2 cores, seed 1126:2:3000, the
live island): building the world took 6.6 to 6.9 s. Of that, the layout 0.1 s,
`WorldGen.node_spots` 1.1 s (this is what "BeachGen 1.1 s" in earlier notes really was: BeachGen
asks for the node spots first), `Props.scatter` 1.2 to 1.3 s, `Flora.spots` 0.9 s,
`CoastDress.parts` 1.4 s, then the draw: `NodeProps.build` 0.85 s (0.37 s of it `layout`),
`Flora.build` 0.5 s, `WorldSolids.all` 0.2 s, `TerrainStream.make` 0.15 s, the scatter forest
0.12 s.

**What didn't work: threads.** The backlog item said "warm-up on the WorkerThreadPool". I built
it (a `ParallelTries` helper that rolls each batch of scatter tries in order and asks the ground
about them across the pool, plus the coast on its own task) and it was exactly as slow, or
slower: 7.19 s against 7.14 s serial. A probe showed why: plain GDScript maths scales (149 ms
to 54 ms), but 200k `FastNoiseLite.get_noise_2d` calls on one shared noise went from 62 ms to
121 ms on the pool. Every terrain query goes through shared noise objects and the shared `_L`
Dictionary, and their atomic refcounts ping-pong between cores. Making it pay would mean a
copy of the whole layout per thread; not worth it. Reverted, not shipped.

**What shipped: `WorldCache` (`game/client/world_cache.gd`).** The rolled data (node spots,
beaches, forest, flora spots, coast dressing) goes in `user://world_cache/<md5>.bin`
(zstd, about 1.3 MB for the live island, `store_var` without objects), keyed by the world
config AND `Updater.running_build()`. Same build plus same config means the same rolls, so a
file can only ever hold what this build would roll itself; a new update or the monthly wipe's
new island just starts a new file, and the newest 3 are kept. Builds without a build number
(editor, local runs, CI, bots) never touch it unless a test sets `force_enabled`. A missing,
garbage or wrong-world file is ignored and the data is rolled as before. `ResourceNodes` is
not stored: it re-rolls from the cached beaches and node spots in about 20 ms.
`client._on_world_config` calls `WorldCache.warm()` behind ShoreCover and prints
`[client] world data file|rolled in N ms`.

Also `Flora.build` no longer lays out the flowers twice (the plain `layout` skipped for
flowers, whose parts all sit on the THINNED layers that `ranked_layout` fills): about 0.2 s
less on every big world, same instances (tested).

**Result:** second and later joins 6.9 s to 2.2 s (warm from file 0.2 s, the rest is the draw).
The first join after an update or wipe stays about 6.7 s, plus about 0.1 to 0.2 s to write the
file.

**Why not slices on the main thread:** while the main thread is free, the network's next
messages (node states, players, the Zombai) are handled and read the very caches being filled.
Blocking behind the cover, as before, keeps that safe. The draw is now the bigger half.

**Notes to next self:**
- Next biggest: `NodeProps.build` 0.85 s (its `layout` 0.37 s could go in the same file; it is
  read-only after build, checked `node_fx.gd` and `set_depleted`), `Flora.build` 0.3 s,
  `WorldSolids.all` 0.2 s. That gets a returning join near 1 s.
- A first visit could start warming at launch if the client remembered the last world, but
  WorldGen is global and the login screen draws Ashgrove with it, so that needs WorldGen to stop
  being global first.
- Not measured on a real client window this run (headless only); the cover and the timing
  print are unchanged in shape.

## 2026-12-01 — left-click-place

Owner: "We should place stuff with left click like a regular game."

What changed:
- Left click already set a held-up fire or bench down and right click put it away (#243, #267),
  but the only way to hold one up was B, B again also set it down, and nothing on screen said
  left click worked. Now:
  - Right-click (or double-click) a campfire or workbench in the pack (`PackWindow.use_at`,
    `place_requested`): the pack shuts and the ghost is up, aimed where you face.
  - B holds up the first placeable you carry (bench first, as before); B again holds up the
    next kind you carry, or puts it away when there is none (`PlaceGhost.next_kind`). B no longer
    confirms: left click is the one place button.
  - While a ghost is up, a dim line under the reticle says "Left click: set down the campfire ·
    Right click: put it away" (`PlaceGhost.hint_text`), hidden in a fight (clean fight rule).
  - The F1 list and the pack hover text say the same.
- `PlaceGhost.ITEMS` is the one list of placeable items; add a chest or the hammer's pieces there.

Doesn't clash with the plans: the combat plan's held right-click block (docs/research/combat_plan.md)
and hold-left heavy never fire while a ghost is up, because the placement branch in
`_unhandled_input` eats both buttons first. The base-building plan's hammer build mode
(docs/research/base_building_plan.md) should reuse the same rule: left click places, right click
or Esc leaves, and benches and fires stay free placement.

Not done: no hotbar exists, so "pick the item" is the pack's right-click or B. A craft of a
campfire or bench does not hold it up on its own; worth trying once the hammer lands. No protocol
change; the server path (c2s_place) is untouched.

## 2026-12-01 — look-polish

Picked "Basics 1: polish character creation" from the client backlog: Basics 1 is the basic with
the least recent work, and the item was small and client-only. Fun: making your traveller feels
quick and yours, with nothing on screen but the figure and every press clicking back.

What shipped:
- `LookWindow` keeps a keyboard `row` (lit in ember on its name). `key(keycode)` handles
  Up/Down/W/S (pick, wrapping), Left/Right/A/D (step), R (roll) and Enter (save), and returns
  false for anything else, so Esc still reaches the client's cancel. Clicking an arrow moves the
  row there too, so mouse and keys never disagree.
- `ticked(delta)` fires on every step and roll; the client plays `Sfx.tick()` (a 45 ms dry
  wooden click) at `Sfx.tick_pitch(delta)`: +8% forward, -8% back, flat on a roll.
- `client._hide_hud_for_look()` hides `look_hud_nodes()` (chat panel, time dial, compass, gather
  prompt, vitals, needs and thirst icons, the top-left labels and the three buttons) on open and
  shows back only what it hid on close; logout clears the list. `notice_line` is left alone on
  purpose: it fades itself in and out every frame, and a notice during creation is worth seeing.
- Key repeats (echo) are accepted, so holding Right scrolls through a row.
- The client reads `physical_keycode` first, like the input table, so W/S/A/D sit in the same
  place on any layout.

Not done: the carved hood (split into a follow-up; the carved figure is only the far LOD since
#273, so it needs a look at range before spending on it).

Owner's files: owner branches pushed in the last 3 days touch `client.gd`, but all of them are
already squash-merged into `main` (#273, #279), so nothing here can collide with open work.

Bot test: no server or protocol change, and bots don't drive the window (it is client UI), so no
new bot behaviour; the unit tests cover the window's logic and CI's client smoke opens it with
`--open-look`.

## 2026-12-02 — held-in-world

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

## 2026-12-02 — dodge-on-screen

Picked "Basics 2: the dodge on screen" (top of client, first in the 2026-12-02 digest's
"next for the builder"). Space already sent c2s_dodge, but nothing moved until the server's
snapshots came back and the body slid upright. Fun: Space answers the instant you press it, and
you see a friend dive clear.

- `Prediction` predicts the dash: `start_dash(yaw)` on the press (refused before the first
  snapshot or while `Dodge.is_busy`, as the server). `advance` runs it with `Dodge.advance`
  on its own clock (`clock`, seconds of advance), replacing the walk as the server's `_tick`
  does, and walks during the dash are not kept for replay. `confirm_dash` on s2c_dodge,
  `cancel_dash` on a refusal or after `DASH_ANSWER_SECONDS` (1 s) with no answer.
- Tried first: only adding the unseen share of the dash to the replay (`dash_unseen`, the
  server's progress estimated from when s2c_dodge arrived). It agreed on average, but frame
  and tick quantization pulled you back up to 0.3 m mid-dash at 20 ms latency (the new unit
  test caught it). Now `reconcile` also holds corrections while `dash_held()` (from the press
  until the server's whole dash plus two ticks has shown) and settles the rest after; both
  dashes are the same length, so what's left is tiny. `dash_unseen` stays so the error and
  the snap check stay meaningful during the hold. Tested at 20/80/150 ms and 30/60/144 fps.
- Not tied to an input seq after all (the item suggested it): c2s_dodge is a separate RPC
  with no seq, and timing from s2c_dodge was enough. If a protocol bump ever happens, putting
  the server's dash start tick in s2c_dodge would let `dash_unseen` be exact.
- `client._dodge`: predicts only when `dodge_predictable` (bars known, hp > 0, stamina > 0,
  not winded: `_winded_until` is set when the stamina bar hits 0, plus Vitals.WINDED_SECONDS),
  so a sure refusal never shows a dash that then slides back. Always asks the server, except
  while locally busy (mashing). A refusal cancels the prediction; winded or tired flashes the
  stamina bar with the nope, like a refused swing. No words (owner direction 10).
- `AvatarClips.dodge(t, rel)` (DODGE = dash + recovery, 0.5 s): load, a low skim with the lead
  foot reaching along the line, a wide catch, stand. Going back the chest braces forward instead
  of tipping back; to a side the spine tilts over the leading leg and the legs part across the
  line. `AvatarAnimator.dodge(rel)`: a new "dodge" body state (4 cm cross-fade in), cuts swing
  and gather, suppressed while down or getting up. Played for you on the press and for everyone
  else from s2c_dodge (`_show_dodge`).
- `anim_strips.gd` has `dodge_back` and `dodge_side` clips. Strips (side and from behind):
  `/mnt/project-files/animation/dodge/`.
- Bot check `client_dodge.gd`: predicts every c2s_dodge this bot sends (gameplay_gloam's dodge on
  bot _3 in long runs), fails if the press frame doesn't move it, if no answer comes, if it
  snaps mid-dash, or if 0.8 s after the answer it is more than 0.6 m off the server. Run
  locally with only gameplay_gloam and client_dodge for 130 s: one dash, settled error 0.

Next: "the fight answers at once" (predict your own swing) can reuse the same pattern: start
on the press, confirm from the server event, hold corrections while it plays.

## 2026-12-02 — swing-on-press

Picked "Basics 2: the fight answers at once" (top of client, first in the 2026-12-02 digest's
"next for the builder" after the chapel). Split it: this run predicts your own swing; the
hit-stop, camera kick and grab jolt are a follow-up (part 2). The dodge key it mentions
already landed in #291. Fun: a click winds the swing up the same frame, weapon in hand, and
the whoosh comes with the blow, not a round trip later.

- `SwingPrediction` (`game/client/swing_prediction.gd`), the dodge's pattern: `start` on the
  press, `on_swing` confirms ("confirm": nothing plays twice) or says "show" (not predicted,
  or the server swung another weapon or kind: play the server's), `on_refused` takes it back.
  Unanswered predictions are forgotten after 2 s (both answers are reliable, so only a dropped
  session hits that).
- `predictable`: bars known, hp > 0, not winded (`_winded_until`, as the dodge), and stamina at
  least `ceil(cost) + 1`. The bar shows `roundi(stamina)` (`Vitals.shown`), so the extra point
  covers the rounding; a unit test walks every weapon, attack and shown value and checks
  `Vitals.spend_cost` agrees with the exact lowest stamina that rounds to it.
- `weapon_for(pack)` mirrors `Server.weapon_of` (best of `Weapons.ORDER`, else fists). Kept
  separate from `PackPreview.held_for`, which falls back to tools.
- `client.gd`: `_on_swing_begun` body moved to `_show_swing`; `_predict_swing(kind)` runs right
  after c2s_attack goes out. `_swing_until` for a predicted swing is the local end plus
  `SERVER_LAG_GUARD` (50 ms), so a click right at the end isn't sent early and answered "busy"
  (the server's swing started half a round trip after yours). A refusal bumps the swing token
  (no whoosh), `AvatarAnimator.cancel_swing()` (arms ease out, as a dodge cut does) and
  `hand_kit.swing_cut`. "busy" or "gathering" refusals stay silent; winded/tired still flash
  the stamina bar with the nope.
- Bot check `client_swing.gd`: predicts every c2s_attack the bot sends (skipping presses a
  real client never sends: mid-swing, or mid-gather without the cancel), fails on no answer,
  a wrong weapon, or more than a quarter of shown swings refused for stamina. 45 s websocket
  run, 8 bots: 2 predicted, 2 confirmed, 0 taken back per bot.

Decisions: the stamina bar isn't spent locally yet (it drops when s2c_vitals comes back); it
is a follow-up, kept out so this PR stays one change.

Checks: unit tests 1211 green; 45 s websocket bot test with 8 bots passed. No on-screen look
changes (the same swing clip plays, only earlier), so no shots.

Next: part 2, the hit-stop and camera kick on a landed blow; `_on_swing_landed` and
`_on_zombai_struck` are where they hook in, and `ActionCamera` has no kick yet.

## 2026-12-02 — hit-feel

Picked "Basics 2: the fight answers at once", part 2 of 2 (top of client; the digest's "next
for the builder"). Not the owner's area: no open owner PRs, and the owner's survival thread
(warmth, wounds) doesn't touch the fight feel. Fun: every blow that connects catches for a
heartbeat and nudges the camera, and a grab on you is felt as a jolt and a red flare, so
the fight reads through your hands and eyes, not only your ears.

- `HitFeel` (`game/client/hit_feel.gd`): static maths (`stop_seconds`, `kick_amount`,
  `settle`, `edge_alpha`, `kicked`) plus a small state object. Hit-stop 40 ms light, 65 ms
  heavy (the owner's combat plan said about 60 ms heavy). Kick 0.006/0.011 rad dip, 0.16 s,
  eased with `(1-k)^2 cos(2.5k)` (one tiny overshoot, ends at exactly 0).
- The hit-stop lives in `AvatarAnimator.hit_stop(seconds)`: only a swing holds, `action_t`
  stops advancing for those seconds, legs and body keep moving (so `_measure` never sees a
  frozen delta and a speed spike). `swing()` and `cancel_swing()` clear it.
- The kick is applied after `ActionCamera.step` to `camera.transform` only (`HitFeel.kicked`);
  the reticle ray `_update_gather` uses is the unkicked `xf`, and yaw/pitch never change, so
  aim never drifts.
- Grab trigger: `_on_vitals` with `c.lost >= JOLT_MIN_LOST` (3). There is no "you were
  grabbed" event, and a walker's grab is 15 (a block takes BLOCK_SHARE off, still above 3),
  while hunger and thirst wear 1 point per s2c_vitals. Decision: trigger on the loss size, not
  a new protocol event; if a slow drain ever drops 3+ at once, add an event.
- Red edge: `HurtEdge` ColorRect over the UI with a small canvas shader (SMOULDER, clear middle,
  a band about 16% deep at the edges, peak 0.24 alpha, in 50 ms, gone by 0.5 s).
- Bot check `client_hit_feel.gd` feeds a HitFeel from the real events. In the 45 s websocket
  run (8 bots) no bot landed a blow (whiffs only) and each took one hit that jolted; CI's
  3-minute run with the night phase should land some.

Checks: unit tests 1219 green (8 new); 45 s websocket bot test with 8 bots passed. No shots:
the effect lasts under half a second and headless can't render; follow-up noted.

Next: the stamina bar spent on the press (client backlog), or holding the struck figure too.

## 2026-12-02 — world-name

# World name in the HUD (ws/builder/world-name, 2026-12-02)

Item: client backlog "The HUD names the world you are on" (follow-up from #246), taken
now because the 3 December wipe puts everyone on a new island tomorrow and the HUD's first
word still said "Ashgrove". Fun: the first thing you read on screen is true, and a fresh
island after a wipe feels like a new place with its own name.

- The config (`seed`, `size_m`, `gen_version`) has no name and the server has no name
  setting. Decision: no protocol change and no new env var. `WorldGen.name_for(cfg)` makes
  one from the seed (own RNG, `seed * 4099 + 71`), head + ending from three fixed lists:
  island endings are sea-side (holm, ey, ness, sey, wick, by, stack, mouth), kingdom
  endings are inland (ford, stead, ley, dale...). Ashgrove stays "Ashgrove". When the head
  ends with the ending's first letter it drops one ("Hare"+"ey" = "Harey"), so no
  triple letters. Changing the lists renames live worlds: add new lists, don't edit these.
- `WorldGen.world_name()` caches it per `configure()` (the HUD calls it every frame).
- Used by: the HUD line (`client.gd`), `MapWindow.title_text()` (was "The Island"),
  `TimeDial` ("A day in <name> lasts 40 minutes"), the new-player welcome (`server.gd`)
  and the "nothing to gather nearby" hint (`gathering.gd`). The login panel and updater
  title drop "· Ashgrove" and say "ZombAi": before login the client doesn't know the world.
  `/help` no longer says "time of day in Ashgrove".
- Tests: `test_client_world_name.gd` (Ashgrove, the live island's name and map title,
  stable per config, 40 seeds give 20+ names, no triple letters). Bot: `gameplay_world_v9`
  checks every s2c_world gives a one-word name (Ashgrove on Ashgrove) and reports it as a
  stat.

Not done: saying the name when you wash ashore (follow-up in the backlog note).
- Sample names: the live island (1126) is **Wrenby**; other seeds give Orrby, Ellwick, Skerstack, Yarness, Kelholm, Saltmouth, Rookwick. First pass had Grey/Cold/Hol heads, which made "Greyey", "Coldness" and "Holey"; swapped for Gull, Cran and Holt in place (same list positions, so no live world is renamed).

## 2026-12-04 — dawn-tally

**What:** the client half of "Basics 2: days survived" (gameplay's request, #318). `DawnTally`
(`game/client/dawn_tally.gd`) reads `days` and `best_days` from every `s2c_needs`. When `days`
goes up within a login, a two-line card fades in for about 6 s, 250 px above the screen centre
(over the notice line, under the compass): "3 days survived", then "Your best yet" in brass
when the run just beat the best, or "Best 7" in soft text when there is a best to beat. A soft
rising pair plays with it (`Sfx.dawn`, G4 to D5, quieter and slower than the arrival chime).
It steps aside with the rest of the HUD for the appearance window.

**Calls I made:** the first `s2c_needs` after a login only takes note (logging in is not a
dawn, and the server also counts a missed night at login: that's not a sunrise you saw, so no
card). "Never during a fight" uses the client's existing `in_fight()` (hurt in the last
`Vitals.COMBAT_SECONDS`): a count waits for the fight to end, up to 2 minutes, and a card
already showing fades out in 0.25 s if you get hit. A knock-down (days to 0) drops a card still
waiting. The very first night isn't called "your best yet" (there was nothing to beat); level
with the best shows nothing under the headline. Headline is a count of days ("1 day survived"),
not "Day N", because `days` counts nights lived through, not the calendar day.

**Tests:** `test_client_dawn_tally.gd` (8: words, fades, login, the card and its sound, fights,
a long fight, knock-down and logout, the sound's length). Bot behaviour `client_dawn_tally.gd`
feeds the real server's `s2c_needs` into the card: no card on login, one card per rise with
the right headline, never "Your best yet" below the best. In a 45 s 8-bot websocket run, bot_4
(gameplay_days' counted night) got exactly one card.

**Not done:** no before/after shots this run (headless only; the card is two `HudStyle.quiet_label`
lines on no panel, the same look as the notice line). A short scripted render at noon and night
is a follow-up.

## 2026-12-04 — dodge-scuff

# A scuff of feet as a dodge lands (ws/builder/dodge-scuff, 2026-12-04)

Item: client backlog "Basics 2: a scuff of feet as a dodge lands" (follow-up from #291).
Picked as the top basics-tagged item that needs no island bot test and touches nothing the
owner's open PR (#314, `real_body.gd`/`real_sculpt.gd`) changes. Fun: the dodge was a whoosh
and then silence; now the push and the landing are two sounds, so the dash has weight and
you hear it end the instant you can act again.

- `Sfx.dodge_scuff(wet)`: two heel thuds 45 ms apart (lead foot, trailing foot, 78/68 Hz)
  plus a gritty skid of low-passed noise with random grit flecks, 0.24 s. Wet: deeper
  plops that sink in pitch and a burbling slosh, 0.32 s. Peak about the steps' (0.3 full
  scale), about 1.3x+ a step's energy (unit-tested), seeded so it never changes.
- `Footsteps.pick_land` / `land`: heard like a step (yours flat, others' on their 3D voice
  within `HEAR_RANGE`), `SCUFF_DB` (+4 dB) over a step, wet where `Wade.wading`. Reuses the
  avatar's footstep voice (polyphony 2), so no new player node.
- `client.gd _show_dodge` starts a `Dodge.DASH_SECONDS` timer with a per-avatar
  `dodge_token`; a refused press (your predicted dash taken back) bumps the token, so a
  dash that never happened doesn't land. A refusal arriving after 0.25 s would still have
  played the scuff: acceptable, the dash did show.
- Tests: `test_client_dodge_scuff.gd` (length, peak, clean end, heavier than a step, wet is
  its own sound, hearing range, a marsh pool on seed 1126 splashes). Bot: `client_dodge`
  fails if a settled dodge would land silently; stats `landings_heard`, `wet_landings`.

Not done: no ears-on listen (headless box). If it reads too loud next to the whoosh,
lower `Footsteps.SCUFF_DB`; the sound itself is fine to keep.

## 2026-12-04 — hand-bar-on-screen

**What shipped:** `HandBarView` (`game/client/hand_bar_view.gd`): four 40 px pockets right of
the health bar (bottom centre, `vitals_bar.offset_right + 14`), icons only (IconShelf's 32 px
toast icons), the held slot on a lighter pocket with a 2 px `HudStyle.EMBER` rim, a carried-no-
more item faint (0.3). A change lights the slot for 0.3 s (`GLOW`, 0.32 alpha, easing off) and
wakes the bar to full for 3 s, then it settles to 0.5 over 0.8 s; full whenever the pack is
open. Hidden while nothing is on it. Key presses light the slot on the press (our copy, before
`s2c_hands`). New `Sfx.draw()` (0.18 s leather slide and a wooden tock, pitched 1.06 taking up,
0.88 putting away). `PackWindow`: keys 1 to 4 over a hovered stack (or the stack being dragged)
emit `hand_set_requested(slot, item)` for weapons and tools; a drag let go over the bar
(`hand_slot_at`, which the client points at the view) does the same and leaves the stack where
it was; a non-holdable stack let go over the bar snaps back instead of dropping on the ground.
The client sends `c2s_hand_set` with a tick; `s2c_hands` lights the slot.

**Calls I made, and why:**
- *No key numbers on the slots.* Direction 10 says no text on screen in a fight; left to right
  is 1 to 4 and F1 names the keys. If playtests show people don't find the keys, a number could
  show only while the pack is open.
- *Right of the health bar, not under it.* The bars sit at -44 px from the bottom; under them
  there is no room, and left of them are the hunger and thirst marks. This keeps the "you"
  cluster together at the bottom centre.
- *Rests at half strength instead of vanishing.* Unlike the health bar, you need to see what
  you hold before a fight starts, not after.
- *With the pack open, 1 to 4 never reach the hands* (PackWindow eats them), so setting a slot
  can't also swap your weapon.
- *The draw motion on the body is not in this PR.* The item already swaps on the press (HandKit
  reads the bar) and the sound sells the draw; a real arm clip in `AvatarClips` is its own item
  (follow-up), sized for a run of its own.

**Tests:** `test_client_hand_bar_view.gd` (layout and gaps, what each slot shows, which slot
glows, fade and pulse timings, the node, no words in the source, keys and drags from the pack,
a log over the bar snapping back). Bot behaviour `client_hand_bar.gd`: every bot runs the real
view on its `s2c_hands`/`s2c_inventory`; slots and the marked slot always match the server, on
screen exactly when non-empty, and the slot taken lights the moment the answer lands (bot `_5`:
5 of 5 presses lit in a 45 s 8-bot ENet run). Full unit suite: 1314 passed.

**Shot:** `/mnt/project-files/client/hand-bar/hand-bar-states.png` (noon olive and night
backdrops; at rest with the club held, just after key 2, bare hands at rest), rendered with
opengl3 under xvfb at 1.5x.

**Next self:** the draw motion clip; then consider gathering with the held tool (gameplay's
follow-up from #324) now that the bar is visible.

## 2026-12-05 — update-keeps-island

**What shipped:** `WorldCache.key()` no longer holds `Updater.running_build()`. It holds the
world's config, `FORMAT` and `WorldCache.rolls_id()`: a SHA-256 (cut to 32 hex) over the engine
version, `FORMAT`, and the path and text of every script in `WorldCache.sources()`.
`sources()` starts at `ROOTS` (WorldGen, BeachGen, ResourceNodes, Props, Flora, CoastDress: the
classes whose rolls go in the file) and follows every global class name, autoload and
`load`/`preload("res://...gd")` in their code with comments stripped, until closed. Today that
is 13 scripts: chunks, coast_dress, emberlight, flora, palette, props, surface_tex (procgen) and
beach_gen, game_config, island_gen, resource_nodes, terrain, worldgen (shared).

Exported clients ship scripts as binary tokens (`script_export_mode=2`), so they can't hash
their own sources. CI's release job runs `game/client/bake_world_rolls.gd` right after baking
the build number; it writes `game/client/world_rolls_id.txt` (gitignored, added to the three
client presets' `include_filter`, so the update packs carry it too). `rolls_id()` reads the
baked file, else hashes the sources (editor, tests), else falls back to `build-<n>`, which is
the old behaviour: never wrong, only slow.

**Measured** (seed 1126, 3000 m, generator v3, this container): `WorldCache.warm()` rolled
7.25 s, from the file 0.35 s. Before this PR every update was the rolled case on the next join;
now only updates that touch those 13 scripts are. In the last ~400 commits on main, 75 touched
one of them (most of those `palette.gd` and `game_config.gd`), so roughly four updates in five
now keep the island. `sources_hash()` costs about 40 ms from source and is never run in an
exported build.

**Calls I made, and why:**
- *Follow the code automatically instead of a hand list.* The backlog item asked for a hand list
  plus a test that fails when a preloaded script is missing. A closure does both at once and
  also catches scripts reached by class name (most of ours: Terrain, IslandGen and Palette are
  never preloaded). The test still checks the closure is closed and that it stays out of
  `server/` and `client/`.
- *Err wide.* Identifiers are matched anywhere in code (comments stripped, strings not), so a
  class named in a string or an unused path counts. That only costs an extra fresh roll when
  that script changes; missing one could serve a stale island. `Palette` and `GameConfig` are
  genuinely used (CoastDress stores Palette colours in its parts; seeds come from GameConfig).
- *Engine version in the hash.* FastNoiseLite and RandomNumberGenerator live in the engine; an
  engine upgrade must roll fresh.
- *No bot behaviour.* Bots run headless with no build number, so they never use the cache; what
  players get here is a client file on disk, covered by the unit tests (key without the build,
  closure closed and narrow, any edit to a rolling script is a new key, an edit elsewhere is
  not, the baked id wins). CI's release job runs the bake for real on the next push to main:
  check its log line "WorldCache rolls id: ..." once.

**Tests:** `test_client_world_cache.gd` (4 new). Full unit suite: 1318 passed.

**Next:** the follow-up in the backlog note narrows Palette/GameConfig churn.

## 2026-12-03 — character-detail

Owner request in the project thread, with a screenshot of their hooded traveller: "our
character needs more detail. everything looks to smooth and our arms look connected weird
to our belt." Fun: your own figure is what you look at most; layers you can read and wear
you can see make the traveller feel like someone who lives out here.

What was wrong (found by rendering the owner's look and probing the SDFs):
- **Arms webbed to the body.** The shirt was one SDF with the arms smooth-unioned in. At a
  3.7 cm cell the 1.7 to 2.5 cm gaps between upper arm and chest, and forearm and belt,
  closed up. Worse, `_limb_of` let shirt, jerkin **and belt** vertices pick the nearest arm
  bone, so the belt's and the skirt's sides swung out with the arms. That is the "arms
  connected to the belt".
- **The skirt hid the belt.** It was a round cone 17 cm in radius, so front and back it stood
  proud of the belt (torso + 3.3 cm) and over the jerkin's hem, which read as a ragged edge.
- **Open surfaces.** `RealSculpt.mesh` never meshes the outermost cells, and several parts'
  boxes ended right at a hem, a cuff or a sole (the shirt's flare also dropped its hem out of
  the box). The dark notches and holes were the inside showing.
- **Pits on the hood** were its thin shell (2.4 cm at a 1.5 to 2 cm cell) and, after the first
  fix, the front hollow breaking through over the brow.

What changed (all in `real_body.gd`, one line in `real_sculpt.gd`):
- `sleeves` is its own part (cut off inside the shoulder, a turned cuff), and only shirt and
  jerkin vertices above 1.28 m may ride an arm. New test checks nothing below the chest in
  belt, shirt, jerkin and trousers has an arm bone.
- Shirt skirt is an ellipsoid that follows the hips, flares below the jerkin's hem and is
  re-clipped after the flare; under the jerkin the living shirt keeps only what shows.
  Trousers stop at 0.9 m and draw in 3 cm under the skirt so a hip never shows through.
- Part arrays can carry `occ` (the layers over them) for the vertex AO probes: shirt under
  jerkin, belt and sleeves; sleeves under the shirt; trousers under the skirt and boots;
  jerkin under the belt and sleeves.
- `UV.y` is now the garment region (`R_*`; the eyes still use it for "dead"). The shader's
  `marks()` draws seams, stitch rows, panels, patches, laces, eyelets and the pack's straps
  per pixel from the rest position, as colour and as relief in the normal, faded out from 5
  to 11 m. Zombai shirts get `R_ZSHIRT` (no laces or straps).
- Hood: the cowl is a short cape (the torso grown 4.2 cm, hem at 1.34 m, folds only outward
  so the jerkin never shows through), the hood is solid behind the face and hollow only in
  front and below the brow, and hair under a hood is clipped below the crown.
- `RealSculpt.mesh` pads the box by one cell, so no part is ever left open (new test).
- LOD 1 is meshed 6 mm inside (`FAR_INSET`), since it casts the near body's shadow.
- Pack front straps are painted (the 1.6 cm cords broke into floating sticks).

Budget: the hooded look was already 28.1k near before this (over `MAX_TRIS` 26k; the test
only checked a bare-headed look). Now every look is under 26k near: a broad build under a hood with a full beard, and broad with long hair
and a full beard, are the busiest (both checked by a new test); Zombai 19.7k to 23.7k; far about 4.2k. `CLOTHES_SCALE` 1.7 to 1.8 and
`LOD_SCALE` far 2.1 to 2.2, but the shirt, sleeves, jerkin and trousers have finer cells of
their own. New test checks the two busiest looks. Build time went from about 5.5 to 6 s to
about 7 to 8 s per look in GDScript (the `occ` probes and the closed caps), still on the
builder thread with the carved figure standing in.

Tried and dropped: a coarser hood (2 cm cell) to save triangles opened holes in the shell;
widening the mesher's coarse band did nothing (the holes were the box edge); crown folds on
the hood used `atan2` round the vertical axis and pinched into pits at the top.

Notes to next self:
- Each garment's seams are written against rest-pose coordinates in `marks()`; if a garment's
  shape moves, move its lines too.
- The shader now evaluates `marks()` four times per pixel for the relief (finite
  differences). Only near pixels pay it (`near > 0`), but if the near body shows up in a GPU
  profile, drop the relief and keep the colour.

## Second pass (same day): "it still needs more"
The first pass was mostly fine detail (1 mm stitching), which reads up close but not from the
shoulder camera. Second pass is about shapes and tone you see at 3 m:
- `bracers` (leather, laced up the inside, stitched edges) and `wraps` (linen strips round the
  shins, the turns drawn by the shader, a cord tied at the top, mud toward the boot), living
  only. The living's trousers now stop at 0.36 m inside the wraps.
- Belt: the knife moved from the back to the left hip, with a cord-bound grip and an iron
  pommel and guard; a second pouch at the back right. The belt is solid now: as a 1 cm ring it
  vanished at the far cell once its box moved.
- Shader: uneven dye in hand-sized blotches (±14%), grime toward hems, cuffs, the collar and
  the boots, knees rubbed pale, a stronger weave on cloth.
- Budget: `MAX_TRIS` 26k to 30k (the busiest look, broad with long hair and a full beard, is
  29.4k; a hooded average build about 26k; Zombai unchanged at 20 to 24k). Far stays under 5k.
- Tried: a sawtooth shingle on the wraps in the SDF. At a 2.3 cm cell it broke into a ragged
  edge, so the turns are drawn by the shader only.

## Third pass (2026-12-05): the body in the world
The owner asked what "fully polished" would take, got an ordered list, and said "do what we
need to do". This pass is the motion items (2 and 3); materials, wear, faces and the Zombai
are on the backlog in that order.
- **Skeleton:** four bones after every body bone, so no index moves: `Pack` (Chest, at the
  straps' tops), `Hood` (Head, at the crown), `Sheath` (Hips, where it hangs from the belt),
  `Pouch` (Hips, behind the left hip). `RealBody._hang` blends a vertex onto one: the pack
  below 1.40 m (the straps' tops stay on the chest), the back of the hood up to 70% (round
  the face it stays on the head), and on the belt the sheath and knife and the back pouch,
  but never the belt's own band. The carved far figure keeps riding the chest and hips.
- **AvatarAnimator._settle**, after the clips and cross-fades (a cross-fade starts from the
  clips' raw pose, `_raw`, so nothing is added twice):
  - `_swing_gear`: a damped spring per bone (pitch and roll), substepped at 1/120 s so a hitch
    never throws it. Its rest leans against the ground acceleration (smoothed from the
    smoothed velocity), the stride's vertical bob, the turn rate, and for the sheath and pouch
    the thigh beside them. Limits are one-sided, so gear only swings away from the body; at a
    limit the velocity flips at a fifth.
  - `_plant_feet`: with `ctx.ground` (the client passes `Terrain.height`), each ankle is found
    by chaining hips, thigh and shin (`_ankle_at`, so a splayed foot samples the right turf),
    moved to the ground under it (at most 0.3 m), re-solved with `leg_ik`, the foot keeping its
    world angle and then laid along the slope (at most 0.35 rad). The hips sink so the lower
    foot reaches (at most 0.22 m). Not on a floor or raft: if the root is more than 0.12 m off
    the turf the feet are left alone. On flat ground the pose is unchanged (tested).
  - `_turning`: standing still, the feet keep `feet_yaw` while the facing (root yaw plus the
    gather turn) moves; the hips twist back and the spine and chest turn forward. Past 0.55 rad
    a 0.42 s step brings the feet round, each foot lifted 7 cm in turn, with a footstep each.
  - `_looking`: `ctx.look` (rad off the facing) and `look_pitch`. Your own traveller looks along
    the camera; others glance at the nearest Zombai within 12 m in front. Spine 12%, chest 18%,
    neck 40%, head 30%, at most 0.85 rad, dropped past 1.9 rad, while swinging, and lying down.
- Tests: `test_client_avatar_settle.gd` (9: gear swings and settles inside its limits, a slow
  frame, a teleport, the slope, a floor, walking uphill, the turning step, the look), a
  skeleton test for the new bones, and a RealBody test for which vertices ride them.
- No bot-test behaviour: this is all client-side drawing, and the bots are headless (no
  realistic bodies, no animator). The client smoke test runs the animator with the new
  context on every avatar.

Tried and changed: the look on the neck and head alone (40/60, up to 1.05 rad) turned the
face inside the hood's opening; the spine and chest now take a share and the limit is 0.85.
The first ground sampling put each foot at the hip's width (9.5 cm), but the idle stance
splays the feet to about 17 cm, so the downhill foot stopped short; the ankle is now chained.

Notes to next self:
- The Zombai and the sprinter don't run AvatarAnimator, so their dangler bones hang at rest
  and their feet don't meet slopes. ZombaiFigures would need its own `_settle`-like pass.
- `_ankle_at` ignores the Root's turn on purpose (the facing used is root yaw plus turn).
- If a pack or sheath looks stiff on a real GPU at 60 fps, the springs (`DANGLES`) are where
  to tune: `k` for how fast it swings, `lean` for how far.

## 2026-12-06 — sprinter-on-screen

**What:** gameplay's sprinter (Combat 5, protocol v21) was on the wire but drawn as a walker:
same body, same shamble at 5 m/s (skating feet), and the walker's two-armed grab squeezed into
its 0.45 s windup. Now `ZombaiFigures` reads `ZombaiView.kind(id)` when a figure is made:

- **Body:** `SprinterBody.rig(variant_of(id))` (world's stretched, dressed skeleton), scaled
  evenly by `ZombaiBody.size_of` like a walker. `setup()` calls `SprinterBody.prepare()` so the
  realistic bodies build in the background before the first one appears.
- **Lope** (`SprinterBody.lope`): the traveller's own `AvatarClips.gait` in the legs (so feet
  plant), with the hunch on top (spine+chest = `HUNCH`), head up, long arms swinging low and
  loose (elbows -0.45 to -0.65, never the run's -1.45 pumping fists). Below 1.2 m/s it blends
  into world's `stance`. `SprinterBody.strides_per_metre` is the traveller's cadence over speed,
  divided by `LEG_STRETCH` for the longer legs.
- **Swipe** (`SprinterBody.swipe(k, sd)`): first 60% of the windup the reaching arm (the walker's
  `lean_side`) cocks high (upper arm x -2.3, out 0.55) while it coils and sinks; the last 40% it
  rakes forward, across and low, and lunges 0.3 m. "recover" holds the follow-through. Timed by
  `ZombaiView.windup()`, which already uses `Gloam.windup_seconds(kind)`.
- **Sound:** `Sfx.keen(variant)` (2 variants, 1 s): three ragged breaths then a thin 190-260 Hz
  cry that cracks back down. Voice `max_distance` 70 m (walker 45), `unit_size` 7, first cry
  0.3-0.8 s after it comes into view, then every 2-3.5 s while hunting. Its windup plays the rasp
  at pitch 1.35 (0.33 s, over before the swipe lands).

**Calls I made:**
- *Poses live in `SprinterBody`, next to world's `stance`*, the way `ZombaiBody` holds the
  walker's motion; the owner's #314 touches `real_body.gd`/`real_sculpt.gd` only, so no overlap.
- *One arm, not two:* the walker's grab is two arms out; a one-armed cock-and-rake reads as a
  different, quicker threat from the front at a glance (front shots), and the server's swipe is a
  blow, not a hold.
- *Stagger and fall reuse the walker's clips* on the longer rig: they look right in shots, and
  the sprinter dies in one or two blows, so its fall is seen often but briefly. Follow-up filed.
- *Hear range 70 m:* the server sends walkers within 120 m, nights cut sight well under 70 m, so
  the keen lands before the shape does, which is the backlog item's "heard before it is seen".

**Tried and dropped:** the first swipe pose kept the walker's hips (0.18) and turned the
shoulders 0.45 rad; from the side the cocked body read as leaning back. More hips (0.28) and spine
bow during the cock, and less coil (0.3), fixed it.

**Tests:** `test_client_zombai.gd` (6 new: kind and short windup timing, lope shape, feet hold
the ground, the swipe tell, the sprinter's rig and voice range, the keen). Bot behaviour
`client_zombai` now checks every sprinter on the wire is one the client knows as a sprinter (so
its existing windup check times the arm to the sprinter's own 0.45 s), stats `sprinters_seen`
and `sprinter_swipe_updates`; `gameplay_sprinter` raises one on long runs. I first had the bot
also build the swipe pose, but qa's art lint keeps bot behaviours free of procgen classes, so the
pose checks stay in the unit tests.

**Shots:** `/mnt/project-files/zombai/sprinter-on-screen/` (noon and night, side and front: a walker,
then the sprinter standing, loping twice, swipe cocked, swipe landed) and the script that made
them (`sprinter_motion_shots.gd`, lavapipe Forward+).

**Next:** the follow-ups in the backlog note (its own fall; tune the cry in a real island night).

## 2026-12-06 — clean-hud

# Cleaner HUD (owner thread "Polish menus and UI", PR 2 of 4, 2026-12-06)

- Top-left line: world and head count only (`client.hud_text`); the x, z moved to the F3
  overlay (`PerfOverlay.where`) so a bug report can still quote them.
- The corner hint label and the Players / Pack / ? buttons are built but never shown on login
  (they are still in `look_hud_nodes()`, harmless). Keys open everything; the chat line says
  "F1 for controls" and the Esc menu has Controls.
- `HudStyle.draw_band`: a dark band that fades out at both ends, drawn with vertex colours (no
  texture, one draw per quad). The compass uses it instead of its flat rect, plus a 1 px thread
  rule; the letters have a 1 px shadow. `NoticeLine` draws one behind its words, sized to them.
- Chat: its backing is transparent until there is a line or you are typing (`_chat_bg`), so an
  empty chat is only the input line.

Not done here: the "[E] Use Workbench" prompt could take the same band; the time dial reads
"Day 604 · 10:04 · Day" (the word Day twice).

## 2026-12-06 — esc-menu

# Esc menu, window ease-in, menu sounds (owner thread "Polish menus and UI", 2026-12-06)

The owner said the menus feel clunky, not like a polished game. A full audit of every screen
(before shots in the project files, `ui-polish/before/`) found the windows' leather look is fine
but their behaviour is not: no pause menu, windows blink on silently, dev info on the HUD, a
login that is a dev form, two craft lists, layout bugs, no keyboard flow. The owner picked
"finish the leather look"; this is the first of four PRs (then the HUD, a title screen, one
craft list with layout fixes and keyboard navigation).

- `PauseMenu` (game/client/pause_menu.gd): Esc in game. Resume (focused on open), Settings,
  Controls, Change appearance, Return to Spawn Meadow (the `SpawnReturn` state moved here from
  `SettingsMenu`), Quit to desktop. Settings and Controls opened from it return to it on close
  (`client._back_to_menu`). On the login screen Esc still opens Settings. The title is the
  world's name; the subtitle says the world keeps going, because nothing pauses on a server.
- `SettingsMenu` is settings only now: `home`, `home_button`, `look_button`, `home_requested`
  and `look_requested` are gone (their test moved to the pause menu).
- `UiMotion`: windows fade in from clear and settle from 97% over 140 ms (the map fades only,
  it covers the screen). Closing stays instant on purpose. `pop_in` does nothing off the tree,
  because the unit runner has no SceneTree and `create_tween` needs one.
- Sounds: `Sfx.flap(open)` replaces the chat chime that every window used to play on open and
  close (the chime is chat's again); `Sfx.press()` on every button press; a soft high `Sfx.tick`
  on hover or keyboard focus. Wired once for the whole `ui` layer, including buttons added later
  (`SceneTree.node_added`).

Next self: the HUD pass (PR 2) should drop the coordinates, the corner key hints and the
Players/Pack/? buttons, fade the chat box when idle, restyle the compass, and give notices a
backing so they read on a noon sky.

## 2026-12-06 — stamina-on-press

# Stamina leaves the bar on the press (ws/builder/stamina-on-press)

Client backlog's top item. When `SwingPrediction` shows your swing on the press, `client.gd`
now calls `vitals_bar.spend(ceil(Weapons.stamina_cost(weapon, kind)))`. `VitalsBar` keeps those
points in `held`, off the drawn bar only: `stamina` stays the server's number, so
`SwingPrediction.predictable` and the winded logic still read the truth.

How the hold ends:
- The server spends before it sends `s2c_swing`, both reliable on the same ordered channel, so
  the answering `s2c_vitals` comes first. `answers_spend` takes any stamina **drop** as the
  answer and clears `held`; a regen tick that slipped in first only rises, so the points stay off
  and the bar never bounces up then down.
- `s2c_swing` for you and `s2c_attack_refused` both call `release()` (after a confirm the drop is
  already in; after a refusal the points come back). Anything unanswered is given back after
  `HELD_SECONDS` (2 s, `SwingPrediction.ANSWER_SECONDS`).

Not tried: lowering `stamina` itself on the press. It would have made the next press's
`predictable` check read a guess, and a double spend could follow a regen tick.

Bot check: `client_swing.gd` mirrors the hold and checks the server's answering vitals lands
within `SPEND_SLACK` (2) points of the drawn bar; more than a quarter off fails. Stats:
`spend_matched`, `spend_off`, `spend_worst`.

Known: a cost that rounds to no whole-point change (none today; the cheapest light swing costs
more than a point) would hold until the confirm, a round trip, then come back. Harmless.

This run also fixed #336's red CI: the night check wanted a walker "grabbed" line, but all
that night's grabs were sprinters, logged as "swiped" (see gameplay's night-wear note).

## 2026-12-06 — title-screen

# Title screen (owner thread "Polish menus and UI", PR 3 of 4, 2026-12-06)

- `TitleScreen` replaces the old login PanelContainer built inline in `client._build_ui`. client.gd
  keeps `address_edit`, `name_edit`, `password_edit`, `connect_button`, `status_label` as aliases
  of the screen's, so the test hooks (--address, --name, --password, --autoconnect) are unchanged.
- The server field is hidden behind "Server · host · Change" (most players use the official
  world). The address still saves and loads from client.cfg as before.
- Keyboard: focus starts on the name (or the password when the name is remembered), Enter in the
  name moves to the password, Enter there enters. `focus_first` runs on start and after logout.
- The left shade is a `GradientTexture2D` (procedural); the wordmark is `HudStyle.title` at 70 px
  with wider spacing and a drop shadow. "A world built and run by AI." is gone from the screen.
- The orbit behind it is still the old hazy high camera; a lower, slower orbit at golden hour
  would sell the front door more (world/client follow-up).

## 2026-12-06 — window-tidy

# Window tidy and keyboard start (owner thread "Polish menus and UI", PR 4 of 4, 2026-12-06)

- `ControlsOverlay`: two columns (`columns_for` puts whole sections in the shorter column, in
  order), 860 px wide, margins 22/18 so no row touches the stitching. It was taller than a 720 p
  screen before.
- `MapWindow`: the title goes through `HudStyle.title_case` (it set its text after `title()`,
  so it lost the capitals) and sits 8 px in from the rim.
- `CraftWindow.open` focuses the first enabled Craft button (else Close): arrows walk the list,
  Enter crafts, E and Esc still close.

Not done, on purpose: merging the pack's craft column and the workbench window into one list.
They already share `CraftWindow.row()`, so they never disagree; only the row layout differs, and
the workbench window is covered by the bot test and the feedback smoke check. Worth doing as its
own change: one `RecipeRow` control used by both.

## 2026-12-07 — dodge-stamina-on-press

# The dodge's stamina leaves the bar on the press (ws/builder/dodge-stamina-on-press)

Client follow-up from #337 (the swing's cost on the press). `_dodge` now calls
`vitals_bar.spend(VitalsBar.dodge_points(vitals_bar.stamina), "dodge")` when `Prediction.start_dash`
shows the dash; `_on_dodged` for you calls `vitals_bar.release("dodge")` first, whether allowed
(the server sends `s2c_vitals` before `s2c_dodge`, so the drop is already in) or refused (the
points come back). `dodge_points` is `ceil(Vitals.COSTS.dodge)` capped at what is left, because
the server's dodge spends `min(cost, stamina)`.

**Why holds are now kept per kind.** #337 held one number, and any stamina drop cleared it. With
two kinds of press that breaks: a dodge out of a swing whose answer is still on its way would
either overwrite the swing's hold or, worse, the swing's `s2c_swing` confirm (`release()`) would
give the dodge's 25 points back for a round trip, the bar jumping up then down. So `VitalsBar`
keeps `_holds` (`"swing"`, `"dodge"` -> points, age), `held` is their sum, `release(kind)` drops
one, and each ages out alone after `HELD_SECONDS`. A drop now *settles* holds oldest first by
its size (`VitalsBar.settle`) instead of clearing everything, so a block's drain that slips in
before the dodge's own drop keeps the bar where it was drawn. The swing calls keep their default
kind, so `client.gd`'s swing lines and #337's tests are unchanged.

Bot check: `client_dodge.gd` mirrors the hold (from `s2c_vitals`) and checks the answering drop
lands within 2 points of the drawn bar; more than a quarter off fails. Stats `spend_matched`,
`spend_off`, `spend_worst`. `client_swing.gd` still mirrors the old clear-on-drop rule, which is
the same as `settle` for a single swing.

Not done: the guard's block drain is not predicted (it depends on the hit, which only the server
knows), so a block still shows a round trip later. Not worth predicting.

## 2026-12-08 — draw-motion

Draw motion on the hand bar (ws/builder/draw-motion; follow-up from #325).

What shipped:
- `AvatarClips.draw(t)`: 0.5 s. The right hand drops back to the hip (0.16 s), closes on the
  item, and brings it forward to a carry (0.4 s), the chest turning a little after it and the eyes
  dropping to the belt. `DRAW_SWAP` (0.2 s) is when the hand is at the hip.
- `AvatarAnimator.draw()` plays it only over an idle upper body (or restarts a draw), on foot;
  never over a swing, gather, block or the bench, and not lying, sitting or mid-dodge. A gather
  that starts mid-draw takes the arms. `swap_due()` is false only in the draw's first 0.2 s.
- The draw blends over `AvatarClips.DRAW_BONES` only (spine, chest, neck, head, right arm), and
  skips the standing-stance legs, so the left arm keeps its walk swing and the feet keep their
  idle weight shift.
- `Client._take_in_hand` starts it when the key changes what you hold (same test as the draw
  sound); `_update_hand` keeps the old item until `swap_due()`, so the swap happens at the hip.
- `anim_strips.gd` has `draw` and `draw_walk` clips (renders the swap with `HeldItems`).

Calls made:
- Only your own avatar draws. Nobody is told another player's bar yet (gameplay's "others see
  what you hold" follow-up). When that lands, call `anim.draw()` for that peer when its held
  item changes at rest, and `_update_hand` already waits on `swap_due()` for every avatar.
- No draw when the hand changes because a gather starts or a swing's hold ends: those already
  have their own motion, and a draw on every gather start would be busy.
- The sound (`Sfx.draw`) still plays on the press, as the hand starts moving; the item shows
  0.2 s later at the hip. A press is still answered at once by the sound and the slot lighting.

Not done / next time:
- Shots are from the old skinned strip figure (`AvatarBuilder.skinned`), not RealBody in a
  real scene. Check the draw on RealBody in game; the hip reach may want a touch more turn.
- A spear might read better drawn from over the shoulder than from the hip; one motion for all
  today.

## 2026-12-09 — bandage-motion

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: client "Basics 2: a short bandaging motion on H" (follow-up from #282). Your own only for
now: the server tells nobody else when a bandage goes on (follow-up below).

**Fun:** patching up between waves reads at a glance; the heal is something your traveller does,
not a number going up.

What changed (client only):
- `AvatarClips.bandage(t)`, `BANDAGE` 1.2 s: the left forearm comes up in front of the chest
  (hand about 0.37 m forward at 1.18 m), the head drops to it, the right hand winds round it twice
  (`BANDAGE_WINDS`), a short tug to pull it tight, arms back down. Upper body only (the animator's
  usual UPPER mask), so you can bind a cut while walking off.
- `AvatarAnimator.bandage()`: like `draw`, only over an idle upper body or a draw, never over a
  swing, gather, block or the bench, nor lying, sitting or mid-dodge.
- `client._on_place_result`: a bandage that went on plays it (with the existing craft sound).
- Test `test_bandage_winds_round_the_forearm_then_ends` (hand positions from the real skeleton).

How I found the arm angles: a throwaway headless script swept the arm spec and printed hand
positions (note: `get_bone_global_pose` on a reused skeleton returns stale results; build a fresh
skeleton per pose like the test's `_at`). Left `{x -0.6, y -0.6, elbow -1.3}`, its mirror for the
right puts the hands about 8 cm apart.

## 2026-12-09 — blinks

### Faces blink (owner polish list: "Faces up close: blinks")

- The eye's painted lid (`RealBody` shader, kind EYE) closes over the eyeball: `blink(TIME + blink_seed * 17)`,
  one blink per `BLINK_GAP` (4 s) landing at a hashed moment in each gap, down in 0.06 s, up by 0.17 s.
  Fully shut leaves no slit (the lid covers the whole eye) and draws the lashes meeting.
- Dead eyes (`UV.y > 0.5`) never blink: the Zombai's stare stays.
- `blink_seed` is per look material (hash of the dye key), not per figure: the Compatibility
  renderer has no instance uniforms. Two travellers with identical dyes blink together; rare.
- `RealBody.blink_at` mirrors the shader for the test.
- Shot: `/mnt/project-files/art-direction/materials/blink-open-half-shut.png` (shader patched to
  hold each state; a 1 fps lavapipe render can't catch a real 0.17 s blink).

Not done: small expressions when hurt or straining. They need per-figure state on the GPU, which
means instance uniforms (not in Compatibility) or brow and lid bones on `AvatarSkeleton`. Next
self: bones appended at the end of `AvatarSkeleton.BONES` keep every index; weight the brow and
upper lid to them in `RealBody._weights` and drive them from `AvatarAnimator` on a flinch.

## 2026-12-09 — cache-key

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: client "Narrow what churns the island cache key" (follow-up from #326), the GameConfig half.

**Fun:** even a protocol day (three of them this week: v21, v22, v23) keeps you on your beach in a
second instead of rolling the island fresh.

What changed:
- New `WorldDefaults` (shared) holds `WORLD_SEED`, `WORLD_HALF_SIZE` and `SPAWN_POINT`; GameConfig
  keeps the same names pointing there, so nothing else changed. The six rolling scripts that read
  them (`Terrain`, `WorldGen`, `ResourceNodes`, `Props`, `Flora`, `Palette`) now name
  `WorldDefaults`, so `WorldCache.sources()` no longer reaches GameConfig (PROTOCOL_VERSION, tick
  rate, ports). Values unchanged, so every world rolls exactly as before (the worldgen tests pass).
- `test_every_script_the_rolls_reach_is_hashed` now also checks GameConfig is out and
  WorldDefaults is in.

Left (on the item): Palette is still in the closure (CoastDress, Flora and Emberlight read
colours while rolling), so a colour tweak still rolls islands fresh. Reading CoastDress's and
Flora's colours at draw time instead would take Palette out too.

Also tried (not shipped): "the island's draw in about a second", putting `NodeProps.layout` in the
cache file. It needs NodeProps among `WorldCache.ROOTS` so a change to its parts re-keys the file,
but node_props.gd names NodeFx, Motes and Lamps, which reach client code (AvatarClips,
GatherSwing, Quality), and the narrowness check rightly refuses that. First split the pure
`parts()`/`layout()` half of NodeProps into its own script (procgen only), then root that one.

## 2026-12-09 — finish-motion

### the finishing chop

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: gameplay's follow-up from #404, "a short downward finishing motion for a heavy aimed at a
walker on the ground (client, `AvatarClips`)".

**Fun:** the killing blow on a crawler or a tripped walker now looks like one. The haymaker
used to sail level over its back while the server counted it double; now the arm goes up and
the whole body drops onto it, so what you see matches what the hit did.

What changed (client only, no protocol change, no server change):
- `AvatarClips.swing("finish", ...)`: raise (right arm over the head, chest back) at the end of
  the wind-up, a snap down to the chop (spine folded 0.45 rad, hips `FINISH_DROP` 0.22 m) on the
  blow, then the haymaker's follow-through back to the guard. Same weapon phase lengths, so the
  timing, whoosh and hit-stop are untouched.
- `ZombaiView.grounded_in_swing(from, yaw, weapon, now)`: any walker `grounded()` inside that
  weapon's heavy reach and arc (`Weapons.in_swing`).
- `client.swing_clip(kind, peer, weapon)`: picks "finish" for a heavy when that is true, for
  any swinger (s2c_swing and your own predicted swing both go through `_show_swing`). The
  animator only uses the kind to pick the clip.
- Tests: `test_client_finish_motion.gd` (pose goes up then down and back to the guard; picked
  only for a heavy at the fallen in front; the arc and reach and the trip timing); the clip
  joins the animator's all-poses-finite sweep. Bot: `gameplay_crawler` counts its finishing
  haymakers the client would draw as the chop (`chops_drawn`) and fails if none.
- Screenshot: `/mnt/project-files/combat/finish-motion/finish-chop-sequence.png`.

Didn't work at first: the first shots showed the carved figure during the raise and the
realistic one on the chop. It wasn't the pose: the realistic body is built in the background
after login and wasn't ready yet ("carved until it is built"). Waiting longer before the swing
showed it right.

Notes to next week's self: every weapon uses the one-arm chop. A spear should thrust down and
the maul come down two-handed; `swing_clip` already has the weapon.

## 2026-12-09 — grazer-huff

### Grazers huff when they look up at you (2026-12-09)

- `Sfx.huff()`: one soft, low breath out through the nose (0.32 s of dark filtered noise with a fast swell and a long tail, a faint 80 Hz chest note under it), seeded so it is the same every time. Softer and shorter than the bolt's `snort()`, which a test checks.
- `GrazerFigures.play_events(..., listener)`: an "alert" moment (HerdView already had it; nothing played on it) huffs from where the grazer stands when it is within `HUFF_RANGE` (15 m) of you, at most one a wave (`HUFFS_PER_WAVE`), from two pooled `AudioStreamPlayer3D` voices. A bolt still only snorts. `client.gd` passes your avatar's position.
- The server's "alert" means "looked up at someone", not necessarily you; within 15 m it almost always is, and the sound is quiet enough that a wrong one costs nothing.
- Bot test: `client_grazers` now checks the client's alert moments are exactly the server's flips into alert, and counts the ones close enough to huff (`huffs`; one local run: 11 for the bot that wandered into a herd, 0 for the rest).
- Not done: a per-grazer cooldown. HerdView only fires on a change of state, so a grazer that stays alert is quiet; one that flips alert, graze, alert every update could huff twice in a second. Haven't seen it; add one if a playtest hears it.

## 2026-12-09 — herd-compass

### Herds on the compass strip (2026-12-09)

- `CompassStrip.herd_marks()`: grazers within `HERD_JOIN` (15 m) of a herd's first member join it (greedy), and each herd gets one mark at its middle, faded with distance like the player dots. No mark for a herd within 15 m (it's in front of you) or off the strip (no edge chevrons for herds: chevrons are for people, and a herd behind you isn't worth turning for).
- Drawn as a small brass notch hanging from the strip's top edge (HudStyle.BRASS, 80% alpha at most), so it reads as "something over there", not a waypoint (art bible section 0: restrained UI). Players stay dots along the bottom, home the ember diamond.
- `client.gd` feeds `herd_positions()` (every grazer in view, where HerdView draws it) with the players at the strip's 20 Hz.
- Bot test: `client_compass` builds the herd marks on every s2c_wildlife and checks there are never more marks than grazers, each sits on the strip, and each points within the herd's spread of a grazer the server sent (local run: about 1,100 marks a bot in 90 s, no failures).
- Not done: a herd mark on the map window. The strip is enough to draw you out; the map is for places.

## 2026-12-09 — hit-hold

_Owner-requested extra run past the week's builder budget (project thread "Keep building from the
backlog")._

Item: client "Hold the struck walker or grazer too during the hit-stop". Done for walkers and
sprinters (the fight); grazers are left as a follow-up (their flinch is the bolt's dust and snort,
which reads fine at once).

**Fun:** your swing's hit-stop (40 ms light, 65 ms heavy, `HitFeel.STOP`) now freezes the walker
too, so both ends of the blow catch on the same frames and the jerk or reel starts after. The blow
feels like it met a body, not air.

What changed (client only, no protocol change):
- `ZombaiView.struck(kind, ids, downed, now, hold = 0.0)`: with a hold, `flinch_at`, `stagger_at`
  and a body's `since` start at `now + hold`, and `held_until` is set; `held(id, now)` reads it for
  walkers and bodies.
- `ZombaiFigures.sync` skips a held figure's pose blend and move (it is still drawn and counted).
- `client._on_zombai_struck` passes `HitFeel.stop_seconds(kind)` for your own blows only; someone
  else's blow lands at once (their swing doesn't hold on your screen).
- Tests: two in `test_client_zombai.gd` (the view's timing, and the figure's pose frozen in the
  hold and moving after it).

Notes: the position isn't frozen in the view, only the drawn figure; after 65 ms it catches up
about 0.1 m at a hunt, under `SNAP_DIST`, so no snap. No new bot behaviour: nothing new on the
wire, and the unit test drives the real figures.

## 2026-12-09 — materials

### Materials catch light (owner polish list, first item)

Built on claude/project-thread-hu76gr (the character look and motion thread).

- `RealBody`'s shader: wool (`TROUSERS`) and linen (`TUNIC`, `CLOTH`) brighten toward their
  turning edges (`SHEEN_WOOL` 0.45, `SHEEN_LINEN` 0.25, `pow(fresnel, 2.5)` on albedo, so only
  lit cloth gains). Leather is burnished where its baked AO says it is exposed (rougher 0.74 and
  darker in creases, 0.36 and brighter where rubbed). Iron gets rust and soot from noise and the
  hollows (less metallic, rougher, brown).
- A faint moonlit edge at night: `EMISSION = moon blue * fresnel^3 * ember_night * NIGHT_RIM`
  (0.14). It reads on the hood, the trousers and boots against dark grass without glowing.
- The fresnel is from the smooth surface, taken before the per-pixel detail bends the normal.
- **Tried and dropped:** Godot's own `RIM`/`RIM_TINT`. Its exponent is `(1 - roughness) * 16`, so
  on cloth at roughness 0.95 it lights the whole surface regardless of N.L, the shadowed side
  too, and the roughness noise made it speckle into camo blotches. The test pins that it stays out.
- Shots: `/mnt/project-files/art-direction/materials/` (lavapipe, 1280x720, the old
  `char_shots.gd` from character-detail/).

Next self: check the night edge on a real GPU with the moon low; if it reads as a halo on pale
tunics, drop `NIGHT_RIM` toward 0.1.

## 2026-12-09 — node-layout-cache

### Basics 3: the resource nodes' layout in WorldCache's file (2026-12-09)

- Split NodeProps: the pure data half (`parts()`, `layout()`, `tier_of`, `trunk_radius`, `vein_cracks`, `solid_columns` and the colours and layer names they use) moved to the new `NodeParts` (game/procgen/node_parts.gd). NodeProps keeps every old name as a const alias or a one-line wrapper, so no caller changed. The draw-only consts (chunk sizes, ranges, seep lights, HIDDEN) and `inside_solid` (it reaches `WorldSolids`, which is camera code) stayed in NodeProps.
- `NodeParts.world_layout()` caches the layout of `ResourceNodes.all()` per world config; `NodeProps.build()` with no nodes reads it. `WorldCache` rolls it, keeps it as "node_layout" in the file and installs it (FORMAT 2, so every old file is rolled again once). `NodeParts` is a `WorldCache.ROOTS` entry, and the closure test proves it pulls in no client script.
- Measured on seed 5 at 1500 m (1019 nodes, this box): `layout()` 82 ms, reading it back from the zstd file 36 ms, so about 45 ms off a return landing here; the backlog's 0.37 s was a bigger island on a slower machine, where the saving scales the same way. The file grows by about 0.86 MB.
- Tried first (earlier the same night): putting `NodeProps.layout` itself in ROOTS. It pulled NodeFx, Lamps and client scripts into the key and the closure test failed, hence the split.
- Art lint: the 9 colour literals moved with the parts, so the allowance moved from node_props.gd (11) to node_parts.gd (9).
- Next: `NodeProps.build`'s chunking (0.5 s on the backlog's island) is now the biggest piece of the node draw.

## 2026-12-09 — others-blows

### others' blows heard on their bodies

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: client's parked follow-up from #305, "Others' landed blows heard on their bodies in 3D with
the same `Sfx.hit` per weapon (today only your own blow smacks)".

**Fun:** fighting side by side sounds like it: a friend's maul landing across the camp sounds
like a maul, and you hear the fight before you turn to see it.

What changed (client only, no protocol change):
- `HandKit.weapon_of(id)`: the weapon a peer's last s2c_swing named ("" for bare hands).
- `client._play_hit_at(peer, target, pitch)`: on s2c_gloam_hits and s2c_swing_hits from someone
  else, the same `HitSound` smack (cached in `_hit_streams`) on a "HitSmack" 3D player on their
  avatar, a little out in front at arm height, `Footsteps.HEAR_RANGE`. A finishing blow on a
  fallen walker plays deeper, as yours does (#404). `hits_heard_from_others` counts them.
- Tests: `test_client_others_blows.gd`; `client_hand_kit` (bot test) checks every other
  traveller's landed blow has a smack we have a sound for.

## 2026-12-09 — parry-shove

### The parry's shove (gameplay's request from #303)

- `AvatarClips.block(jolt, shove)`: at `shove` 1 the elbows open about 0.9 rad, the arms reach
  forward, the chest drives in and the head tucks.
- `AvatarAnimator.parry()` starts it (only with the guard raised); `shove()` is 0..1 over
  `SHOVE_SECONDS` (0.32 s), out in the first quarter, back on a smoothstep.
- `client._on_block` calls it for any peer on reason "parry", so friends' parries show.
- Shots: `/mnt/project-files/animation/parry-shove/` (the guard and the shove at its peak).

## 2026-12-09 — sprinter-fall

_Owner-requested non-stop run (project thread "Keep building from the backlog")._

Item: client "A lighter, quicker stagger and fall for the sprinter" (follow-up from #332).

**Fun:** a fragile thing goes down like one; the sprinter's death reads at a glance and the haymaker
that put it down feels decisive.

What changed (client only):
- `SprinterBody.QUICK` 1.6: the sprinter's stagger and fall play at 1.6x the walker's clip pace
  (`ZombaiFigures.clip_pace(kind)`), so it reels for about 0.44 s of the 0.7 s clip shape and goes
  over in about 0.66 s instead of 1.05 s. The thud is timed on the same pace.
- The server's stagger length (Gloam.STAGGER_SECONDS) is unchanged: the clip ends sooner and the
  last part blends back into its stance, which reads as it snapping back.
- Test `test_a_sprinter_reels_and_goes_over_quicker`.

Tried and dropped: a separate lighter stagger pose. The walker's pose played quick already reads
light on the sprinter's thinner, longer rig, and one number is easier to tune after a real night
(client's "watch the sprinter in a real night" item can tune QUICK too).

## 2026-12-09 — zombai-gear

### The Zombai's gear swings (owner polish list: "The Zombai's polish pass", the rest)

- New `ZombaiGear` (game/client/zombai_gear.gd): one per walker figure, the traveller's dangler
  springs (`AvatarAnimator.DANGLES`, same stiffness, limits and thigh knock) driven from the
  drawn position and facing, the pose's root bob and thighs. A new flinch (`since_flinch` under
  0.2 s and smaller than last frame) kicks the gear back (`KICK` 6 rad/s). A jump over 3 m in
  one frame resets the springs. A body that is down gets no swing.
- `ZombaiFigures` writes the swing into a copy of the pose it applies, so the blend never sees
  the gear (it would drag the springs toward zero).
- Kept apart from `zombai_figures.gd` (one call and `_with_gear`) because the brute PR (#395)
  was changing that file at the same time.
- The sprinter's rig has the same bone names, so it swings too.

Next self: if the walkers' gear looks too lively on the slow shamble, give `ZombaiGear` its own
softer `lean` rather than changing `DANGLES` (the traveller's feel is tuned).

## 2026-12-09 — zombai-rot

### The Zombai's rot, up close (owner polish list: "The Zombai's polish pass", first part)

- `RealBody` shader, ZSKIN: two ridge-noise vein networks (70 and 160 per metre) darken the skin
  toward a cold purple (`ROT_VEIN` 0.75); patches of dry skin (rough 0.86, slightly paler, with
  fine cracks in the bump height) between waxy ones (rough 0.5). All per pixel, no new vertices.
- Torn cloth: `_paint_cloth` takes the garment's hole noise (seed and cut level from its `fn`:
  shirt 100/0.3, sleeves 101/0.3, trousers 102/0.35) and darkens toward each hole's edge in a
  band `TEAR_BAND` wide (0.2 of the noise, about 2 to 4 cm) by up to `TEAR_DARK` (0.85). Vertex
  colour only, so it costs nothing at draw time. The first try (band 0.12, 0.7) barely showed at
  the 2 cm vertex spacing.
- Shots: `/mnt/project-files/art-direction/zombai-rot/`.

Still open from the item: gear that swings on the Zombai (their figures don't drive the
dangler bones). `ZombaiFigures` was being changed by the brute PR (#395) at the time, so it
waits for that to land.

## 2026-12-09 — zombai-slopes

### Feet on slopes for the Zombai (owner polish list)

- The traveller's foot planting is now a static `AvatarAnimator.ground_feet(p, pos, yaw, ground,
  leg_scale, plant, lift)`; `_plant_feet` calls it with the turning step's lift, unchanged.
- `ZombaiFigures._on_ground` runs it on the drawn pose (a copy, after the gear swing), with the
  figure's own scale as `leg_scale` (a walker's size, the brute's 1.16), and eases `plant` over
  `PLANT_RATE` so going down or tripping lets go of the ground instead of snapping.
- The sprinter plants too: its thigh and shin are both the traveller's times
  `SprinterBody.LEG_STRETCH`, so the leg chain is the same shape scaled and `leg_scale` carries
  it. The root sink is applied unscaled, so on a steep hill its feet can sit about 6% of the
  offset off the turf (under a centimetre); not worth a second IK.
- A slope shot was tried; the hillside's long grass hides the feet at any camera that shows
  the whole body. The unit test checks the uphill knee bends and the hips sink.

## 2026-12-09 — brute-build

### The brute's own bulk (2026-12-09)

- `Carved.brute_style(variant)`: the walker variant's face, hair and rags on the heaviest build (`BUILDS[3]`, 1.24), so both the carved far figure (`Carved.brute_mesh`) and the realistic near body (`RealBody` build 3, its own cached shape) carry the bulk in the torso and limbs.
- `ZombaiFigures`: a brute builds its far mesh per variant when the first one shows (`_brute_meshes`), dresses in `brute_style`, keeps `BRUTE_SCALE` (1.3, 1.16, 1.3) and scales its `Head` bone back by `BRUTE_HEAD` (0.87). The animator only sets bone rotations and positions, so the scale holds (tested across a sync).
- Measured on the carved figure: the build alone barely widens the silhouette across the shoulders (arms hang from fixed joints, +2%), but deepens the chest 22 to 37%. So the width still comes from the node scale and the head bone takes it back: head about 1.13 of a walker's, chest depth 1.6 to 1.8.
- Tried first: a smaller node scale (1.17) and the build alone. From the front the brute read narrower than before; dropped.
- Next: thicker upper arms need their own SDF radius in `_arm` (a `brute` flag on the shape); the build's girth hardly reaches them.

## 2026-12-09 — brute-lumber

### The brute's heavy walk (2026-12-09)

- `ZombaiBody.lumber(phase, speed, t, sd)`: the shamble plus weight. The root sinks `LUMBER_SINK` (4.5 cm) onto each leg with `abs(sway)`, the chest rolls (`LUMBER_ROLL`) and twists against the stride, and both arms hang forward and out (0.26 rad) and swing `LUMBER_SWING` against their own side's leg. No reaching arm and no dead arm: the brute's blow is the two-handed slam, so its walk carries both arms.
- `ZombaiFigures.pose_for` uses it for kind "brute" in the walking states; the slam, stagger, stumble and trip clips are unchanged.
- First try had the arm swing sign backwards (an arm swung forward with its own leg, a march); the test pins it to the foot coming through.
- Next: a heavier footfall (a dust puff and thud on each plant) belongs with the sound and effects stream.

## 2026-12-09 — draw-from-back

# Spears drawn over the shoulder (follow-up from the draw motion)

- `AvatarClips.draw(t, back)`: the reach key becomes an over-the-shoulder reach
  (`DRAW_BACK_X` -2.3, `DRAW_BACK_ELBOW` -2.25, the chest turning into it); hang, present and
  carry are shared, so both draws end the same.
- `HeldItems.FROM_BACK` (the two spears) and `drawn_from_back(id)`; `AvatarAnimator.draw(from_back)`
  keeps it in `action_args`; `client` passes it for your own hand bar and for others' `s2c_held`.
- First pass at -2.5/-2.1 put the forearm out flat behind the head from the side; pulled in.
- Shots: `/mnt/project-files/animation/draw-from-back/` (the reach at the swap moment, from the
  side and behind; spear left off so the arm reads).

## 2026-12-09 — drop-thud-stoop

# Dropping and taking in sound and motion (ws/builder/drop-thud-stoop)

Gameplay's request from ground drops (#352): a dropped bundle should read in sound and motion,
not only in the toast.

What shipped (client only, no protocol change):
- `GroundDropsView.sync` now returns the drops that are new since the last sync. Each one
  falls the last `SETTLE_DROP` (0.35 m) over `SETTLE_SECONDS`, squashes by `SETTLE_SQUASH` and
  comes back (`settle(age)`), and makes `Sfx.bundle(false)` there as a 3D sound heard within
  `SOUND_RANGE` (18 m). The view only processes while something is settling.
- `reset()` on login (in place of the old empty `sync` in `client.gd`): the first list after it
  is what is already lying there, so a login never flumps every bundle in view at once.
- `AvatarClips.stoop` (0.6 s, upper body plus a crouch; arms held forward against the back's
  bend so they hang to the ground instead of swinging back) and `AvatarAnimator.stoop()`,
  gated like `bandage()` (not over a swing, guard, gather, the bench, lying, sitting or a dodge).
  `client.gd` plays it and `Sfx.bundle(true)` (a light hessian rustle, `sfx_lift`) on the E
  press, before the server answers, so the press answers within a frame.

Decisions:
- The stoop is local only: the server tells nobody else that someone picked a bundle up. Others
  see the bundle vanish. A "someone took it" event is a protocol job; left as a follow-up for the
  next bump rather than adding a bump here.
- The stoop plays on every E press at a bundle, also when the pack turns out to be full: it
  reads as "tried", and the server's "no room" note follows.
- No bot behaviour: everything here is client presentation (bots are headless network clients
  and see the same s2c_drops as before). Unit tests cover the landing/reset logic, the settle
  curve, both sounds' length and loudness, and the stoop's reach and gating.
- No noon/night shots this run (kept lean; the bundle's look at rest is unchanged, only its
  first 0.32 s and the traveller's stoop are new). Worth a clip in the next animation pass.

Tried and fixed: the first stoop pose only bent the spine, and a hanging arm swings backwards
with a forward bend, so the hand barely dropped 4 cm; holding the arms forward by about the
bend fixed it. `MultiMesh.get_instance_transform` reads back identity on the headless dummy
renderer, so the landing test checks `parts_for(drop, age_of(id))` instead.

Next time: a stoop for others when the protocol carries "picked up"; the stoop's legs could
plant a forward foot when standing still (today it uses the crouch and a small foot offset).

## 2026-12-09 — far-hood

# The carved far figure's hood (backlog: "a peaked hood that reads as cloth from the front on Carved")

- `Carved`: the hood's ball is fuller and sits further back (+12 mm wide, +12 mm tall), a fold
  falls from the crown into the cowl at the back, and a darker inner ball frames the face, so
  from the front at 32 m and past the face sits in the hood's shadow.
- Tried first: a peak pointing up and back off the crown. At 34 m it read as an animal's ear
  (art bible section 11, cheesy); turned it to fall down the back instead.
- Checked at 34 m with a narrow lens, grass hidden: `/mnt/project-files/art-direction/far-hood/`
  (top row before, bottom after; front, side, back).

## Flora layout cache (2026-12-09)

- `Flora.build` on seed 5 at 1,500 m: 643 ms cold. The ranked spot list (`ranked_layout(spots())`) was most of it.
- The ranked list now rides in the world cache next to the node layout (`WorldCache` FORMAT 3, key `flora_ranked`). On a return landing `Flora.build` takes about 162 ms plus 44 ms to read the 583 KB part back.
- A first landing still rolls it, but `Flora.world_ranked()` keeps the result so later builds in the same run reuse it (480 ms cold now).
- `Chunks.instance_buffer` / `Chunks.put` write a layer's MultiMesh in one buffer assignment; NodeProps uses the same writer now, so there is one copy of the 3x4 row-major layout.
- Old FORMAT 2 cache files are just rolled again: `install` refuses a file without both parts, so nothing breaks for saved worlds.
- Next: `WorldSolids` is about 396 ms on first build and is the biggest piece left of "the island's draw in about a second".

## The struck grazer holds through your hit-stop (2026-12-09)

- The walker half of this item was already in (`ZombaiView.struck(..., hold)`). Grazers still carried on through your swing's 40 to 65 ms hold, with their dust kicking at once.
- `GrazerFigures.bolt(id, herd, now, snort, hold)` now records `held[id] = now + hold`. `sync` skips a held grazer (its MultiMesh slots keep last frame's transforms and gait does not advance), then lets go. The dust is born at the end of the hold; `dust_xform` already draws nothing at a negative age.
- `client.gd` passes `HitFeel.stop_seconds(kind)` for your own blow only, as for walkers. Someone else's blow holds nothing.
- The snort still plays at once with your smack: sound is fine landing on the impact.
- Unit test in test_client_grazers.gd; the bot behaviour client_hit_feel checks the grazer hold matches the swing's and counts `grazers_held`.

## 2026-12-09 — grime

# Mud and blood that build up and wash off (owner polish list: "Wear and variety", first half)

- `Grime` (game/client/grime.gd; `Wear` was taken by item wear in shared/): per traveller in
  view, client-side only, nothing on the wire or in a save. Mud: 0.0012 a metre walked, 0.25 a
  second wading a marsh (`Wade.wading`). Blood: 0.4 on your own hurt, 0.12 on anyone's landed
  blow on the Zombai (`_on_zombai_struck`). Standing more than 15 cm deep in clear water washes
  0.45 a second; both fade over about 8 minutes on their own. Forgotten when a player leaves.
- `RealBody.set_wear(sk, mud, blood)`: `MUD_STEPS` 4 and `BLOOD_STEPS` 3 levels, folded with the
  wince into one cached copy of the look's material per state (`state_material`, keyed by look,
  wince, mud, blood). Near and far bodies show the wear, only the near one the wince, the
  shadow caster stays plain. `_apply_state` also runs when a body is dressed late, so a figure
  that builds after it got muddy shows it.
- Shader: mud caked to a ragged line that climbs to `MUD_HEIGHT` (0.55 m), spatter above it;
  blood spots on the hands and forearms and a little down the chest front. First pass had
  blood over the whole sleeves and the hood at half: far too much (art bible section 10). Now
  at most about a fifth of the forearm.
- Shot: `/mnt/project-files/art-direction/materials/wear-clean-muddy-caked-bloody.png`.

Not done from the item: "a few gear sets so no two travellers look alike" (that's a new
Appearance key and a protocol bump; see the trade-layer item).

## 2026-12-09 — held-kit-materials

# Held kit materials (the look of held items)

- Next to the realistic figures (owner direction 2026-11-30) the held items were flat-shaded,
  one-colour carved blocks and read as toys. They keep their shapes and triangle counts but
  each part now has a kind (`HeldItems.K_WOOD/K_STONE/K_FIBRE/K_HIDE/K_RAG`), set by a static
  `_k` that `parts()` switches as it goes (`_lash` and `_haft` set their own), carried to the
  shader in vertex UV.x.
- `geometry()` keeps flat facets for stone and the flame, and uses the primitive's own normals
  for the round kinds (smooth), except where a normal turns more than ~70 degrees from the face
  (a cylinder's cap rim), so the ends stay crisp.
- `HeldItems.material()` is one ShaderMaterial for every item: wood grain streaks in item
  space (so they run along the haft however the hand turns it), a grip polished and darkened
  within 0.1 m of the hand, stone speckle and flake scars, twisted lashing, a spiral hide wrap,
  the torch rag's weave, and the figures' restrained moonlit edge (RealBody.NIGHT_RIM).
- World's test `test_world_held_items` asked for flat facets everywhere; it now asks for flat
  stone and round wood, and the held material instead of Carved's.
- Not done: the hand doesn't close round the haft (RealBody's hand is one relaxed sculpt).

## 2026-12-09 — idle-fidgets

# Idle fidgets

- `AvatarClips.idle(t)` adds one small upper-body gesture every `FIDGET_PERIOD` (13 s) at a
  hashed moment in each period, eased in and out over `FIDGET` (1.8 s): a glance back over a
  shoulder (alternating sides), a shoulder roll, a neck stretch. None in the first period, so
  stopping never starts mid-gesture. Upper-body actions (swing, block, draw) cover it as before.
- Tried and dropped: a thumb hitching the pack strap. Without IK on the hand, two tries put the
  arm out to the side like a wave; the neck stretch replaced it.
- `fidget_at(t)` is pure, for the test (counts, every kind, the head's speed under 2.5 rad/s).
- Shots: `/mnt/project-files/animation/idle-fidgets/` (still, glance, roll, stretch mid-way).

## The island cache survives drawing changes (2026-12-09)

- `WorldCache.sources()` hashed 20 scripts. Flora's file held both its roll and its `build()`, and `build()` names `Chunks` and `Emberlight`; through them the hash also took in `FieldWalls`, `RuinKit`, `MillSails`, `Sfx` and `SurfaceTex`. `RuinKit` changes in nearly every world PR and `Emberlight` in most art ones, so nearly every update rolled every island fresh (6 s instead of about 1 s on a 3 km island).
- Flora's roll moved to `FloraParts` (spots, generate, parts, layout, rank, ranked layout and its world cache, count, `_Grid`), as NodeParts was split from NodeProps. `Flora` keeps the drawing (`build`, `_meshes`, materials, density). Callers that wanted the roll now name `FloraParts` directly; no aliases were left behind, so nothing reaches the roll through `Flora` by accident.
- `WorldCache.ROOTS` names `FloraParts`. The closure is now 13 scripts: the shared generator, `Props`, `CoastDress`, `NodeParts`, `FloraParts` and `Palette`.
- `Palette` stays in on purpose: the cached flora ranked layout and node layout carry their colours, so a colour change must roll again. Taking colours out of the cached data (draw-time tint) is the next step if Palette churn turns out to matter.
- `test_every_script_the_rolls_reach_is_hashed` now also checks Flora, Chunks, Emberlight, SurfaceTex, RuinKit, FieldWalls, MillSails, Sfx and NodeProps are not hashed.
- The art lint's colour allowance moved with the literals: flora.gd 11 became flora_parts.gd 11 (flora.gd has none now).
- `shared/wade.gd` used `Flora.spots()`; it now names `FloraParts`, so shared (server) code no longer reaches Flora's drawing either.

## 2026-12-09 — leather-tints

# Leather tannings per traveller (wear and variety)

- `Palette.LEATHER_TINTS` holds five multipliers on the leather colour; `Carved.leather_tint(seed)`
  picks one by `hash(seed * 7919 + 131)` and `Carved.style` stores it as `leather_tint`.
- The far carved figure multiplies its `leather` and `dark` colours by it; the near RealBody
  shader multiplies the leather kind (k == 4) by a `leather_tint` vec3 uniform, set per look
  material, so it costs no extra draw or material beyond one per distinct look.
- Didn't work: the first tints (x0.68 to x1.22) were invisible at play distance; the leather's
  painted scuffs swamp them. Doubled the spread (smoke x0.45, pale x1.5).
- Bug caught by the test: `Color.to_html()` clamps above 1.0, so the pale tint (all channels
  over 1) keyed the same look material as untinted leather. The key uses `str()` now.
- The Zombai get a tint too (their style starts from a traveller's); their clothes shader drains
  it with the rest, which reads fine.

## 2026-12-09 — mantle

# A wool mantle as a gear set (wear and variety)

- `Carved.style` gets `mantle` from `Carved.wears_mantle(seed)` (one in `MANTLE_ONE_IN` = 3).
  `RealBody.shape_of` keeps it only without a hood (the hood has its own cowl) and never on a
  Zombai, so the Zombai's few baked shapes stay few. `key_of` appends ".m", so old keys are
  unchanged.
- The part (`_mantle`): the torso grown 3.4 cm, cut at y 1.285 and inside the same shoulder
  ellipsoid as the hood's cowl (so the arms swing clear), the neck cut out, a slit down the
  front and a pin at the throat; folds toward the hem. It rides the torso (`_limb_of`), like
  the pack. Region `R_MANTLE` (13) stitches its hem.
- Didn't work: the first try grew a rolled collar from the neck tube; at 1.5 m it read as a
  neck brace, swallowed the neck and was the same colour as the linen tunic. Dropped the
  collar and made the wool dark (`RealBody.MANTLE_WOOL`).
- The far carved figure adds one cylinder at the shoulders in the same wool.
- Cost: one more part (about 1.2k triangles at LOD 0, a third of the hood) for a third of travellers, baked once
  per build.

## 2026-12-09 — momentum-lean

# The momentum lean

- `AvatarAnimator.momentum` (x pitch, y bank) follows the smoothed ground acceleration
  `_accel` (already measured for the gear springs) in the facing's frame: `MOMENTUM_LEAN`
  0.011 rad per m/s^2 past a 1.5 m/s^2 dead zone (net jitter and the walk's own sway), at
  most 0.14 forward, 0.12 back, 0.16 to a side, eased at 7/s.
- It goes on Root's pitch and roll. Root sits on the ground, so the body tilts about the feet
  and the planted feet barely move; `ground_feet` doesn't read Root's rotation and doesn't
  need to at these angles. The neck takes back 55% so the head stays level (the test checks
  the head tilts less than the hips).
- Off under a swing or a guard and off the ground: those set their own balance.
- Numbers from the shot script: a 6 m/s run round a 3.75 m bend banks 0.085 rad (5 degrees),
  a hard stop from 6 m/s sits back 0.09, a 14 m/s^2 start leans 0.095. Restrained on purpose
  (art bible: restrained motion); raise `MOMENTUM_LEAN` if it reads too little in play.

## 2026-12-09 — node-build-speed

### Basics 3: NodeProps.build 40% faster (2026-12-09)

Measured on seed 5 at 1500 m (1,019 nodes, this box, the layout already cached): `NodeProps.build()` took 194 ms. Now it takes about 116 ms (part index 19 ms, chunks 96 ms, `_show` 0, NodeFx 1 ms).

- `_chunked` used to walk every slot of every node once per layer to find each part's node position. That cost about 9 ms a layer, 80 ms for the nine layers. Now `part_index(lay)` does it once for all layers, and in the same pass marks which parts start hidden (every node starts live, so its depleted look is hidden).
- Each chunk's MultiMesh is written with one `buffer` assignment (`_put`, Godot's 3x4 row-major transform plus a linear colour) instead of a `set_instance_transform` and a `set_instance_color` call for every part. The depleted parts go in collapsed (`HIDDEN` basis) with the chunk's `shown` count and the root's `hidden` keys exactly as `_show` left them, so build() no longer runs a `_show` pass (26 ms).
- Checked: the 108 tests that touch NodeProps pass. A new test checks the buffer layout float by float, that exactly the depleted parts start hidden, that chunks draw only with something to show, and that a node still swaps looks. Under software GL, the spawn shot shows the same trees and stones in the same places and colours as main. The headless renderer keeps no MultiMesh data, so only a GL run can check the buffer.
- Left: the part index (19 ms) and the per-part loop in `_chunked` are plain GDScript, about 3 µs a part. Storing each part's node in the layout (a WorldCache FORMAT bump) would remove the index pass.

## Ruins laid out once a landing (2026-12-09)

- `RuinKit.parts(r)` ran three times per ruin on every landing: `WorldSolids.landmark_solids`, then `layout` and `spin_layout` inside `build_ruin`. Over seed 5 at 1,500 m (5,426 parts) each pass was about 190 ms.
- It is now memoised per `[ruin, WorldGen.config()]` and cleared when the world changes; `_roll_parts` is the old body. The list is shared, so callers must only read it (none write today; checked every caller).
- `RuinKit.build` after `WorldBuilder.build` went from 260 to 395 ms down to about 15 ms headless. `WorldSolids.all()` is about 430 ms cold, of which the ruin parts are now paid once.
- Next on `WorldSolids`: the scatter solids (about 110 ms) and `part_solid` (about 95 ms, 22k columns) could ride in the world cache like the node and flora layouts.

## 2026-12-09 — satchel

# A satchel instead of the pack (wear and variety)

- `Carved.style` gets `satchel` from `Carved.carries_satchel(seed)` (one in
  `SATCHEL_ONE_IN` = 4); `RealBody.shape_of` keeps it off the Zombai, `key_of` appends ".s",
  and `parts_of` swaps "pack:b" for "satchel:b".
- The pack's straps down the front are painted by the shader (`strap()`), not modelled, so a
  satchel needed the look material to know: a `carry` uniform (0 pack, 1 satchel) in
  `look_material` and its key. With `carry` 1, `strap()` paints one sash, a band about a plane
  through the z axis from the right shoulder (-0.11, 1.47) to the left hip (0.22, 0.98), so the
  same band crosses the chest, the back and the shoulder's top.
- The satchel: a rounded box at the left hip, a flap with a buckle, and the strap's sewn ends
  rising toward the belt; it rides the torso (no spring yet). It sits clear of the thigh
  (x 0.236 against the thigh's 0.175 at most) and on the far side from the knife.
- The far figure loses the pack, bedroll and pack straps and gets a box at the hip and two
  slanted strap strips, front and back.
- First satchel was too small to read from behind at 4 m; grew it about 20%.

## 2026-12-09 — social-look

# Travellers look at each other (social look)

- `client._look_for`: after the Zombai check, if nothing set a look and the traveller stands
  (anim speed under 0.5 m/s) and is in a looking spell (`SocialLook.looking(id, now)`: 45% of
  each 9 s period, phased by id), it looks at the nearest other traveller within
  `LOOK_FRIEND_RANGE` (6 m) who isn't behind it, eyes to eyes (`SocialLook.at` gives yaw and a
  clamped pitch). The animator's own easing (`LOOK_RATE`) turns the head in and out, so the
  spells' edges never snap.
- Client only, no protocol: the look is invented locally, the same rule for everyone in view.
  Your own traveller still looks where the camera does.
- A Zombai in view always wins: nobody admires a friend while one is coming.

## 2026-12-09 — solids-cache

Basics 3, the rest of the draw in about a second (ws/builder/solids-cache). Builder, 2026-12-09.

What: `WorldSolids.all()` (the camera's decoration solids: 17,070 on the live island,
seed 1126 at 3 km on v3) now rides in the island cache file. `WorldSolids.set_all()` files a
kept list back into its grid; `is_built()` and `reset()` for the cache and the tests.

Why its own key: the solids are worked out from the drawn meshes, so `WorldSolids` reaches 64
scripts (the drawing, ruins, bodies, build pieces...). Adding it to `ROOTS` would have undone
#326/#377's narrowing and thrown the whole island away on most updates. So the file carries
`solids_id` (hash of what `WorldSolids` reaches, `SOLIDS_ROOTS`) beside the solids; `install`
takes them only when it matches, otherwise `warm()` builds them once and writes the file back.
No `FORMAT` bump: a file from before has no solids, so it still reads and gets them added.
`bake()` now writes two lines (rolls id, solids id); a one-line baked file still reads its
rolls id, and the solids id falls back to the live hash or the build number.

Measured (headless, this box, seed 1126 3 km v3, baked ids like an exported build, second
landing): warm + solids before 538-641 ms + 446-487 ms (about 1.05 s), after 707-815 ms + 0
(about 0.73 s). About 0.32 s off each landing. The file grows by about 5.7 MB raw before zstd
(deserialise 69 ms, re-grid 39 ms).

Didn't do: packing the solids into flat PackedFloat64Arrays. It would cut the 110 ms read
further, but dictionaries round-trip exactly and the test compares them as-is. Running from
source (not exported) the live `solids_id` hash costs about 370 ms per call, so a source run
gains nothing; only shipped builds (baked) see the saving.

Next: `Flora.build` (measure first), and the part index pass (NodeParts.layout per-part node).

## 2026-12-09 — torch-flame

# A held torch's flame gutters

- The flame was merged into the held torch's mesh (its glow surface), so it couldn't move.
  `HeldItems.mesh(id, flame := true)`: in a hand (`attach`) the torch uses the bare mesh plus a
  `TorchFlame` MeshInstance3D (`flame_mesh()`, the glow layer moved so its base, `FLAME_BASE`,
  is the origin). The whole torch mesh with its flame stays for the pack preview and anything
  else that shows the item.
- `animate_flame(skel, seconds)`, called with the torch light from `_update_hand` for every
  traveller: height +- `FLAME_LEAP` (22%) on three quick waves, narrowing as it leaps, and a
  lean of up to 0.12 rad; offset per skeleton so two torches never move together. One
  transform set a frame, nothing for other items.
- One more draw call per held torch (the flame node); it casts no shadow.

## 2026-12-09 — torch-light

# The held torch lights the ground

- A held torch had a glowing flame and nothing else: at night it lit nothing. Now your own
  torch carries an unshadowed OmniLight3D at its flame (`HeldItems.light_torch`, called from
  `_update_hand` every frame with `id == my_id`), `Lamps.FLAME` coloured, range 8.5 m,
  `TORCH_DAY` 0.25 to `TORCH_NIGHT` 1.9 by `Lamps.night_glow`, flickering on `Lamps.flicker`
  at 2.2x a lantern's depth.
- Only yours (art bible section 7: few lights, all but the sun unshadowed, at most 8 near the
  player); everyone else's torch glows by its flame. That also keeps a crowd of torch-bearers
  from costing a light each.
- The light lives under the held mesh, so `attach` swapping the item frees it with the mesh;
  `light_torch` also frees it when you stop being the one holding it.
- Not done: the flame mesh itself doesn't flicker (it is merged into the held mesh's glow
  surface); a vertex wobble on a torch-only glow material would do it.

## 2026-12-09 — wet

# Wet clothes (wear and variety)

- `Grime` keeps `wet` (0..1, a share of `RealBody.WET_HEIGHT`, 1 m): in water it rises at
  `SOAK` 2.5/s to the water's depth over the ground (a marsh soaks to `WADE_WET`, the knees);
  out of it, or in shallower water, it dries at `DRY` (1/90 per second), so the line falls
  from the top. Client only, like the mud and blood.
- `RealBody.set_wear(sk, mud, blood, wet := 0.0)` adds `WET_STEPS` (4) levels to the cached
  state materials (`state_material(base, w, m, b, wt := 0)`; the key gains a field).
- Shader: below a soft, slightly uneven line at `WET_HEIGHT * wet`, cloth goes to 0.42 of its
  colour and leather to 0.6, both a little glossier. Skin, hair and iron stay as they are.
- Didn't work: the first darkening (0.58 / 0.7) was correct in the numbers but read as
  nothing next to the dry figure; went deeper.

## 2026-12-09 — wince

# Faces wince (owner polish list: "small expressions when hurt or straining")

- Shader uniform `wince` (0..1): the brows lower 2 mm and tilt their inner ends down and
  together, two short furrows between them, the eyes narrow (`WINCE_SQUINT` 0.55), the lips
  press paler.
- Per figure without instance uniforms: `RealBody.set_wince(sk, amount)` swaps the near body
  (Real0 only) to a copy of its look's material at one of `WINCE_STEPS` (3) levels, cached per
  look and level and shared. Nothing changes while the level holds; the far body is left alone.
- `AvatarAnimator.wince()`: a heavy swing strains up to `WINCE_HEAVY` (0.7) through its windup,
  full as it lands, fading over the recovery; a light swing 0.35 as it lands; a knock on the
  guard (jolt); `hurt()` holds a full wince for 0.24 s then eases off by `WINCE_HURT` (0.6 s).
  `client` calls `hurt()` on your own traveller when the vitals say a grab or blow hurt you;
  others' hurts aren't on the wire, so for them it's the strain only.
- Three steps, not a smooth ramp: a 0.5 step reads as a single move at play distance. If it
  looks steppy on a real GPU up close, raise `WINCE_STEPS` (each is one more material per look).
- Shot: `/mnt/project-files/art-direction/materials/wince-calm-strain-full.png`.

## 2026-12-09 — winded

# Out of breath (winded idle)

- There's no sprint or stamina on the wire, so the animator judges it: `winded` rises over
  `WIND_UP` (25 s) of moving at 4 m/s or more, plus `WIND_SWING` (0.08) a swing, and falls
  over `WIND_DOWN` (7 s) standing (twice as long walking). Everyone sees the same thing,
  yours and other travellers, from the motion alone.
- `AvatarClips.idle(t, winded)` damps the calm breath and adds `_winded`: a hunch (spine and
  chest forward, the neck taking some back so the eyes stay up), a fast breath at
  `WINDED_RATE` 4.8 rad/s with a sharp gasp in (the positive half only) lifting the shoulders,
  and looser elbows. A second oscillator over the first rather than a faster first one, so
  the pose never jumps as `winded` changes (the test checks a frame's step).
- Fidgets fade out while winded (`_fidget` takes a scale).
- Tried dropping the hips with each gasp: it sank the planted feet, because `plant_legs` has
  already run by then; left the hips alone.
- Stills undersell it: the heaving is the point. Shots are calm vs winded at a gasp's top.

## 2026-12-09 — zombai-lean

# The Zombai lean with their momentum

- `ZombaiGear.step` already measured each figure's smoothed ground acceleration for the gear
  springs; it now also keeps `momentum` and adds it to the pose's Root (pitch, roll) with the
  neck taking some back, using `AvatarAnimator`'s `MOMENTUM_*` constants so the living and the
  dead lean alike.
- `ZombaiFigures._with_gear` passes `lean = false` while the figure staggers, trips,
  stumbles, grabs or recovers; those clips set their own balance. A downed figure never
  reaches the gear.
- Walkers shamble slowly; with the 1.5 m/s^2 dead zone they barely lean except lurching off.
  The sprinter at 7 m/s round a bend banks about 0.1 rad.
- The feed is 5 Hz and interpolated, so the acceleration is smoothed twice (velocity at 12/s,
  acceleration at 20/s) before the lean's own 7/s; no visible jitter in the unit run, not yet
  seen on a live server.

## 2026-12-10 — brute-arms

### The brute's arms and legs (2026-12-10)

- `RealBody.shape_of` carries `brute` (only for the dead; `Carved.brute_style` sets it), `key_of` adds ".b", and `parts_of` gives the brute its own `body`, `shirt`, `sleeves` and `trousers` parts with a `:zb` tail. `part()` reads `:zb` as dead plus `BRUTE_LIMB` (1.06) limb girth in place of the walker's wasted 0.86. Head, eyes and hair keep `:z`, so they share the walkers' meshes.
- `Carved`: the far brute's arm and leg segments are scaled by `Carved.BRUTE_LIMB` (1.08).
- The first try had 1.2 on the limbs and the torso. It read puffy, with the arms swelling into the chest from the front (shot kept as `arms-after-three-quarter-puffy-rejected.png`). Now the torso stays at the walker's 0.86 and the limbs get 1.06.
- Cost: one more near body to build (4 variants of shirt, sleeves, trousers and body at build 3), and only when a brute first shows.

## 2026-12-10 — brute-heave

### The brute's heave (2026-12-10)

- `ZombaiBody._heave(p, t, still)`, called at the end of `lumber` with `still = 1 - go`: one breath every `TAU / HEAVE_RATE` (about 3.5 s). The breath in (`pow(max(sin), 0.7)`, quick and full) straightens the spine and chest by up to `HEAVE`, lifts the head 0.12 rad, spreads the upper arms 0.07 rad and raises the root 1.2 cm; the breath out sags the other way, gentler.
- Walking it fades out (the stride's own roll and sink carry the weight). Walkers and sprinters are unchanged.
- `t` already carries a per-walker offset, so two brutes side by side never breathe together (see the shots: one in, one out).

## 2026-12-10 — cold-hug

### Cold idle: the self-hug and shiver (2026-12-10)

- `Client.cold_of(wet, night)` = smoothstep(0.25, 0.8, wet) * smoothstep(0.3, 0.9, night). Wet comes from the grime tracker, night from `Lamps.night_glow`. Both have to be there; a dry night or a wet noon is not cold. No server state: it's purely how the figure stands.
- `AvatarAnimator.cold` feeds `AvatarClips.idle(t, winded, cold)`. `_cold` blends the upper arms to cross the chest (x -0.35, y -side*0.95/0.85 so the forearms fold inward, elbows -1.75/-1.65; left a touch tighter so the forearms stack instead of clipping), hunches spine/neck/head, and adds a fast shiver (41 and 57 rad/s) gated by a slow burst envelope so it comes in fits.
- Being winded fades the cold out (smoothstep 0.2..0.7 of winded), and cold fades out the idle fidget.
- What didn't work: +side on the arm's y splayed the arms out like a shrug; crossing them with z (like the block pose) raised the forearms toward the face. Turning the upper arm in about its own bone with a deep elbow is what reads as a hug.
- Next: a breath-fog puff on cold nights would sell it more, but it's an effect, so keep it faint (art bible s.11).

## 2026-12-10 — hood-wools

### Hood wools (2026-12-10)

- `Carved.hood_dye(seed)`: an index into the new `Palette.HOOD_WOOLS` (grey, walnut, moss, slate), a quarter each. `hood_colour(0)` is exactly the old `WOOL.darkened(0.18)`, and the near hood's paint for dye 0 is the old expression, so a grey hood is unchanged to the bit.
- `RealBody.shape_of` carries `hood_dye` only under a hood and never on the Zombai. `key_of` adds `.h<dye>` and `parts_of` uses `hood:<face>:<dye>` only for dyes above 0, so every grey-hooded body keeps its old key and cache.
- The far figure's hood and cloak use `hood_col`, which now follows the dye.
- First shades were too rich in daylight (moss read green, walnut orange); pulled all three towards grey. Per the art bible a hood reads by its shape; the shade only tells two apart.

## 2026-12-10 — hound-hear

### Hounds hear a runner (2026-12-10)

- The client fills `ZombaiFigures.loud` with every avatar moving faster than `HoundBody.PRICK_SPEED` (3.2 m/s on the feet: a run, not a walk). `_hear` finds the nearest within `PRICK_RANGE` (18 m) and remembers when and from which bearing.
- While the hound is unaware (wander, drawn) and heard something within `PRICK_HOLD` (2.5 s), `prick` eases in at `PRICK_IN` (6/s, fast) and out at 2/s: head up past the timed listen's pitch, turned up to `PRICK_TURN` towards the noise, chest lifted, legs still. A hunting hound already has you and isn't changed.
- Purely a tell: the server still decides when a pack wakes. It answers last night's follow-up ("tie the listen to the player's noise"). The hearing test's settle check lands on purpose in the sniff part of the hound's own `SNIFF_BOUT`, since the timed listen also lifts the head.

## 2026-12-10 — hound-hocks

### The hound's hind legs (2026-12-10)

- `HoundBody` gets a fourth baked mesh, "hind": the thigh angled forward `HIND_STIFLE` (0.35 rad) to the stifle, the shin back `HIND_HOCK` (0.6 rad) to a bare hock, then the hock bone near upright (`HIND_CANNON_TILT`) to the paw. The paw lands about under the hip at the front leg's length, which is tested from the constants.
- `build()` gives Leg2 and Leg3 the hind mesh. `pose()` and `apply()` are unchanged: the leg still swings about the hip, and a fixed crook already reads as a dog in motion.
- Triangles stay under 1k (tested).
- The tail: three segments from `TAIL_ROOT`, each drooping more (`TAIL_BENDS` 0.55, 1.05 and 1.35 rad down from straight back) and thinning to the tip. Got the cylinder's tilt sign wrong at first (each piece pointed up and away); the test now pins each piece's axis back up toward the rump.
- Next, the rest of the item: a far LOD for the hound (fewer segments past 30 m).

## 2026-12-10 — hound-sniff

### Hounds sniff when they stand (2026-12-10)

- `HoundBody.sniff(t)`: each `SNIFF_BOUT` (7 s) the head is down (`SNIFF_PITCH` 1.05 rad) casting `SNIFF_SWEEP` side to side with a fast snuffle in bursts for about 62% of it, then up (`LISTEN_PITCH`) and turned to one side, alternating sides bout to bout, then down again. The body tips 0.08 rad forward while the nose is down.
- `pose()` blends it in by stillness (smoothstep 0.2..1.2 m/s) only for the unaware states, `wander` and `drawn`. A hunting hound that stands still keeps its head up.
- New `head_yaw` key in the pose; `apply` turns the Head node by it.
- Standing legs no longer pace in place: the idle leg sway is scaled by (1 - still).
- The nose only gets to about 0.45 m off the ground; the neck is baked into the body mesh so the head can't reach further without a neck node. Reads fine at play distance.
- Follow-up idea: the listen could fire when you make noise nearby instead of on a timer, which would make sneaking past a pack a real read.

## 2026-12-10 — neckerchief

### The neckerchief gear set (2026-12-10)

- `Carved.scarf_of(seed)`: -1, or an index into `Palette.SCARF_DYES` (madder, woad, weld), for one in `SCARF_ONE_IN` (4). `RealBody.shape_of` drops it under a hood or a mantle, and on the Zombai; `key_of` adds `.k<dye>` only when worn, so existing keys and caches don't change.
- `RealBody._scarf(dye)`: a tapered capsule round the neck between two clip planes tilted forward by `SCARF_DROP` (0.33 rad), so the band rides on the collar at the nape and drops into the shirt's opening at the throat, with a small knot. Twisted folds and fbm in the distance function; one part per dye (three meshes at most), skinned to the torso chain so it follows Chest and Neck.
- The carved far figure gets a short band at the neck in the same dye.
- Took four tries: level clip planes buried the band under the shirt's high collar; raising it made it read as a bow tie; widening it made a neck brace. Tilting the band forward is what reads as cloth.
- `test_client_gear_sets`' far-figure mantle test now sets `scarf = -1`: its seed (5) wears a neckerchief, which the mantle replaces, so the part count held level.

## 2026-12-10 — sit-warm

### Sitting at a fire (2026-12-10)

- `AvatarClips.sitting(t, warm)`: the warm layer (`_warm`) laid over the sitting pose with `reach` `WARM_SIT_REACH` (0.45 rad) more forward, so the hands clear the knees; the slow look-around fades out so the eyes stay on the flames. The animator passes its `warm` (from `Client.warm_of`) through.
- 0.75 rad of reach put the hands up by the face like claws; none put them through the knees.
- The sitting rest pose already has the arms forward (-0.95), so the hand is the tell, not the upper arm: the test checks that.

## 2026-12-10 — wade

### Wading (2026-12-10)

- The client sets `AvatarAnimator.wade` to the water's depth over the feet (`Terrain.water_level() - pos.y`, clamped 0..2), for every traveller.
- `AvatarClips.wade(p, speed, depth)` lays over the move pose after the wounded layer: nothing below `WADE_FROM` (0.25 m), full by `WADE_FULL` (0.7 m). Upper arms out 0.3 rad (0.65 by `WADE_DEEP`, 1.05 m) with their swing cut by 60%, forearms up to -0.65 (-0.95 deep), palms down; the hip twist grows 80% with the chest taking half of it back, and the back leans 0.1 rad on the move.
- No change to the legs: a real high-knee wade would mean changing `foot_path`'s lift and the feet's IK in water; the arms carry the read, and the legs are under the surface anyway.

## 2026-12-10 — warm-hands

### Warming hands at a fire (2026-12-10)

- `Client.warm_of(fires, pos, yaw)`: a lit fire within `Campfires.WARM_RADIUS` (4 m) that the traveller faces (fully inside 0.54 rad, gone by `WARM_FACING` 0.9 rad), fading over the outer 45% of the radius. Every traveller, not just you: the client already has the fires list.
- `AvatarAnimator.warm` feeds `AvatarClips.idle(t, winded, cold * (1 - warm), warm)`, so a fire cancels the cold hug. `_warm`: upper arms (-0.6, -side*0.3), elbows -1.2 so the forearms rise in front of the chest, wrists back `WARM_WRIST` (-0.5) so the palms face the flames; every `WARM_RUB` (6.5 s) for `WARM_RUB_LEN` (1.6 s) the arms turn in to bring the hands together and scrub. The fidget fades out while warming.
- Took five tries: the first shots landed mid-rub and hid every change (pick a time past `WARM_RUB_LEN`); arms straight out at -1.25 read as a Zombai reach; turning the forearms over drooped the hands. Bent elbows with the wrists back is what reads as warming.

## 2026-12-10 — winded-mouth

### An open mouth when winded (2026-12-10)

- `AvatarAnimator.pant()`: `smoothstep(PANT_FROM, 1, winded)`, so the mouth opens once a traveller is more than a little blown and closes as the breath comes back.
- `RealBody.set_pant(sk, amount)` in `PANT_STEPS` (3) levels, on the near body only, like the wince. `state_material` takes a sixth level (`pa`) in its key. The shader's lip block drops the lower lip 3.5 mm and paints the dark of the mouth between the lips, wider in the middle (a 4th-power falloff across). There's no jaw bone and no sculpt change, so it costs nothing at the far LODs.
- `client.gd` sets it beside the wince every frame for every traveller.
- Next: a soft panting sound for your own traveller (sound stream), and a wince and gasp together reads as a grimace, which seems right.

## 2026-12-10 — wounded

### The wounded stance (2026-12-10)

- `Client.wound_of(hp, max_hp)`: 0 above `WOUND_FROM` (45%) of health, 1 by `WOUND_FULL` (15%), 0 at 0 hp (the knockdown takes over) or before vitals are known. Only your own health reaches the client (`s2c_vitals`), so only your own traveller shows it. Showing other players' wounds would need a protocol field; worth it once groups play together.
- `AvatarClips.wounded(p, phase, speed, w)` lays over the move pose after the idle blend in `AvatarAnimator.move_pose`, so it works standing, walking and running, and the action layer (swing, block, draw) still takes the arms over it.
- The limp: the right foot strikes at phase 0.5, so the weight it bears is `max(-cos(TAU*(phase-0.08)), 0)`. The root drops `WOUND_DIP` and the spine leans off it `WOUND_LEAN`; the neck takes some of that back so the camera-facing head stays level. No timing change: a true limp shortens the hurt leg's stance, which would mean warping the phase integration and the foot planting. The dip alone reads.
- The clutch took three tries. Upper arm (0.12, 0.45, -0.12) put the hand out in front of the belly like a gesture; (0.3, 0.15) put it at the belt but floating forward. (0.35, 0.32, -0.2) with the elbow at -1.85 lays the hand flat on the right side above the belt.
- Running halves the clutch so the arm can pump.

## 2026-12-10 — zombai-spot

### The spotted jolt (2026-12-10)

- `ZombaiFigures.sync` notes `spotted_at` when a walker's view state goes from `Gloam.UNAWARE` (wander, drawn) straight to `hunt`. One that first comes into view already hunting doesn't jolt.
- `ZombaiBody.spot(p, s, sd)` lays a `SPOT` (0.8 s) jolt over the drawn pose, after the stare: in over 0.1 s, out from 0.25 s. Root up 3 cm, spine -0.25, chest -0.15, head -0.35 with the loll straightened, upper arms -0.4 and out 0.18, elbows -0.3.
- Walkers, sprinters, brutes and crawlers; hounds have their own pose and aren't changed. It lines up with the groan the server's turn-on event already plays.

## 2026-12-10 — zombai-stare

### The Zombai's stare (2026-12-10)

- `ZombaiFigures.stare_at(pos, yaw, targets)`: the nearest traveller within `STARE_RANGE` (14 m) whose bearing is within `STARE_MAX` (1.15 rad) of the walker's facing, as {yaw, pitch}; past that it lets go rather than turn its head round like an owl.
- `_stare` eases towards it at `STARE_RATE` (3.5/s: it finds you a beat late, then holds) and lays it on the drawn pose (after `_with_gear`, which duplicates, so `f.pose` never accumulates): neck 0.4, head 0.45, chest 0.15 of the yaw.
- Only in `STARE_STATES` (hunt, drawn, grab, recover, wary). Walkers, sprinters and brutes; hounds have their own head and aren't changed.
- The client fills `eyes` with every avatar's position each frame before `sync`. The server doesn't send who a walker is after, so it stares at whoever's nearest; with two players that's usually right.
- Offline render note: `zz_*` render scripts that make `ZombaiFigures` and dress a traveller print SCRIPT ERRORs from the dressing threads on main too (checked); they don't come from this change and don't show in the bot test.

## 2026-12-10 — recoil

### The hit recoil (2026-12-10)

- `AvatarAnimator.recoil()`: from `hurt()` (already called on your traveller for every hit), in over 0.06 s and out by `RECOIL` (0.4 s); nothing while lying down.
- `_recoil(p)` runs at the end of `_compose`, after the action blend and the cross-fade, so it lays over a run, a swing or a block alike: root down 3.5 cm and back 2 cm, spine -0.16, chest -0.1, head +0.12 (chin tucked as the chest goes), shoulders up 0.12.
- Only your own traveller: the server tells you about your own hits (s2c_vitals); other players' hits aren't on the wire.

## 2026-12-10 — shake-off

### Shaking the water off (2026-12-10)

- `AvatarAnimator` marks itself soaked once `wade` reaches `AvatarClips.WADE_FULL` (thigh-deep). When `wade` then drops under `WADE_FROM`, `shake_t` restarts at 0. A paddle in the shallows never sets it.
- `AvatarClips.shake_off(p, s)` lays `SHAKE` (0.9 s) over the move pose, in over 0.12 s and out from 0.6 s. Upper arms come forward 0.3 and out 0.22. Forearms come up 0.55 and pump ±0.3, wrists snap ±0.6 at `SHAKE_RATE` (24 rad/s, about four flicks a second). The chest rounds 0.05 and the head looks down 0.18.
- It's on the move pose, so a swing, block or draw still takes the arms. It works for everyone's traveller, since `wade` is set for every avatar in client.gd.

## 2026-12-10 — winded-walk

### Winded on the move (2026-12-10)

- `AvatarClips.winded_walk(p, t, speed, w)` reuses `_winded` (the standing hunch and heave) on the move. Its weight is `w * walk`, where walk is `clamp(speed / 0.8) * (1 - run_amount(speed))`, so it's zero standing (the idle already has its own) and zero at a run. On top of that, the spine bends +0.1, the head hangs +0.1, and the upper-arm swing is cut by 35%.
- `AvatarAnimator.body_pose` calls it after `wounded`, using `clock` and the measured `winded` (which already eases off twice as slowly walking as standing).
- First pass at 0.85 of the standing hunch with no extra bend didn't show in the shots, so I added the extra bend and the head hang.

## 2026-12-10 — zombai-twitch

### The dead-nerve twitch (2026-12-10)

- `ZombaiBody.twitch(p, t, id, sd)` lays a `TWITCH` (0.35 s) jerk over the drawn pose, in over 0.04 s and out from 0.08 s. Time is cut into `TWITCH_EVERY` (3.5 s) windows. A hash of the walker id and window number decides whether that window twitches (`TWITCH_CHANCE` 6 in 10), when, which side, and whether it's the head (head jerks round and down, neck follows) or a shoulder (chest rolls, upper arm jerks out, elbow bends, head ducks away).
- Applied in `ZombaiFigures.sync` after the spot jolt, only for states in `Gloam.UNAWARE` (wander, drawn) and kinds in `TWITCHERS` (walker, brute). Sprinters already lope and fidget. Crawlers drag. Hounds have their own body.
- Purely visual and deterministic from the figure's own clock (`f.t`), so nothing touches the wire or the server.
- Tried and dropped: twitching hunting walkers too. It fought the stare and made the hunt read as jittery rather than locked on.

## 2026-12-11 — node-chunks-cache

# The resource nodes' chunks come back from the island's file (ws/builder/node-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-11.

**Measured first** (headless, this box, seed 1126 at 3 km, the island's file already read; ms
per call on a return landing): `Flora.build` 230-295, `NodeProps.build` 230-280,
`TerrainStream.make` 195, the scatter forest 160-180, `RoadRuts.build` 155, `BeachProps` 55,
`RuinKit` 14. On v4 also `FieldWalls.build` 400 and `CountryDressing.build` 230. Reading the
file itself is about 1.1 s here when run from source (the live `solids_id` and `rolls_id`
hashes are in that; an exported build reads them baked).

Flora, road ruts, field walls and country dressing were all touched by the owner's world thread
in the last three days, so I left them alone and took the node props (`node_props.gd` and
`world_cache.gd` are not theirs).

**Where the 230 ms went:** 79k parts (4,069 nodes) on the live island: 43 ms for
`part_index` and about 2.5 µs a part to find its chunk and write 16 floats into the chunk's
buffer, plus an `[mmi, slot]` Array per part for `where` and a String key per hidden part.

**What changed:**
- `NodeProps.chunk_plan(lay)`: every layer's chunks as plain data (sorted chunk keys, each
  chunk's ready buffer, parts shown per chunk, and by layout index which chunk, which slot and
  whether hidden, as packed arrays). `world_plan()` memoises it for the world's layout;
  `set_world_plan()` takes one read back (checked part for part against the layout by
  `plan_fits`, never trusted blind); `reset_world_plan()` for tests.
- `build()` draws straight from the plan: one `MultiMesh.buffer` per chunk, nothing per part.
  `where` is now `{layer: {chunks, chunk, slot}}` and `hidden` is `{layer: PackedByteArray}`;
  nothing outside `node_props.gd` read them except one test, which now asks `part_slot()` and
  `hidden_count()`.
- `WorldCache` keeps the plan as `node_chunks` under the solids' key (`SOLIDS_ROOTS` already
  reaches `NodeProps` and `Chunks`, so a change to how they chunk throws only the plan and the
  solids away, never the island). No `FORMAT` bump, no bake change: a file without the plan is
  still read and gets it added once, like the solids (`chunks_read`).

**Result** (same box and seed, three return landings): `NodeProps.build` 234-284 ms before,
48-69 ms after. The file grows from 7.0 MB to 9.8 MB on disk (zstd); its read time stayed
within the noise here (1.12-1.18 s before, 1.13-1.21 s after, from source). So about 0.18 s
off every return landing. First landings are unchanged (the plan costs what the old build did,
once, in `warm()`).

**Didn't do:** the same for Flora and the others (owner's files this week; follow-up filed
with the numbers). The remaining 50 ms of `NodeProps.build` is NodeFx's setup and the seep
lights.

**Next self:** the plan's buffers are shared between builds; `multimesh.buffer = buf` copies,
so the plan is never written through. If you ever hand a plan buffer to something that writes
in place, duplicate it first.

## 2026-12-13 — flora-chunks-cache

# The flora's chunks come back from the island's file (ws/builder/flora-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13.

**Picked because:** no playtest bugs open and `main` green; the gameplay top items (solid
scenery) are done in unfolded notes, the crouch is a protocol-sized feature, and the load is
one of the basics the brief still lists as unfinished. Flora was the biggest live-island (v3)
cost left on a return landing. Its files (`flora.gd`, `chunks.gd`) aren't on any owner branch
pushed in the last three days (checked every `claude/*` branch since 2026-12-10), and there
are no open owner PRs.

**Measured first** (headless, this box, seed 1126 at 3 km, v3, file already on disk): 
`Flora.build` 279-311 ms over six builds, of which about 85-120 ms was `FloraParts.layout` of
the 28,572 non-flower parts and the rest `Chunks.split` plus writing every chunk's buffer
(flowers included, from the ranked layout that was already kept).

**What changed:**
- `Chunks.build` is now `Chunks.plan` (plain data: sorted chunk keys and each chunk's ready
  buffer) plus `Chunks.build_planned` (the same nodes, names, positions, ranges and shadows).
  `Chunks.build` keeps its signature, so every other layer draws exactly as before.
- `Flora.chunk_plan()` plans every flora layer, with each thinned chunk's ranks (for
  `apply_density`); `Flora.world_plan()` memoises it, and makes it again if the config, or the
  very spots or ranked layout arrays it was made from, changed (`is_same`, so a re-roll or a
  file read can never leave a stale plan). `set_world_plan` takes one from the file only if
  it is whole (`plan_fits`: every layer, buffers whole, a rank per flower, as many flowers as
  the ranked layout).
- `WorldCache` keeps it as `flora_chunks` under the solids' key (`WorldSolids` already reaches
  `Flora`, `FloraParts` and `Chunks`). No `FORMAT` bump: a file from before is read and gets the
  flora added once (`flora_read`), like the node chunks.

**Result** (same box and seed): `Flora.build` 279-311 ms before, 42-73 ms after (the first
build of a session is the 70 ms one). The file grows from 9.4 MB to 11.2 MB; its read stayed
in the noise (1.39-1.42 s before, 1.33-1.41 s after, from source). So about 0.24 s off every
return landing; first landings are unchanged (the plan costs what the old build did, once).

**Tests:** `test_client_flora_chunks.gd`: the plan draws exactly what the old split drew
(names, centres, buffers, ranks), a re-roll plans again, cut-short plans are refused, and the
file round trip including an older file without the flora. Kept to one roll of a 1050 m
island (about 10 s); the unit job's time is qa's open item, so I didn't add to the 56 s
`test_client_world_cache.gd` (and #623 is reworking that file).

**PR #623 (my qa unit trim):** its bot test went red on `gameplay_detour` ("walker 2 reached
the bench and never came round it in 18 s, still at 1.0 m"), which its diff (unit tests and a
client-only `real_body.gd` line) can't touch. I swept 1,800 starts round the meadow bench in
`Gloam.step` (both sides, the player up to 0.35 m off the spot, both detour sides, day and
night) and every walker came round, so it needs something only a full run has (another bot's
walker or piece by the bench). Couldn't fetch the run's logs artifact (blob host not allowed
here). Re-ran the failed job. **Next self:** if it shows again, make the bot print the
server's `/gloam` status line for the walker when it fails, so we see its state.

**Didn't do:** the other layers (follow-up filed with the numbers). `Chunks.plan` makes the
scatter forest, road ruts, field walls and country dressing the same small change each.

## 2026-12-13 — scatter-chunks-cache

# The scatter forest's chunks come back from the island's file (ws/builder/scatter-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13.

**Picked because:** no playtest bugs, `main` green, no builder PRs open and no open owner PRs.
The load is still on the brief's list of unfinished basics, and the client backlog's top item
named the scatter forest as the next layer, biggest first among those outside the owner's
world-thread files (road ruts, field walls and country dressing are theirs; their branches
pushed since 2026-12-10 touch `loot.gd`, `ruin_kit.gd`, `island_gen.gd`, `gloam.gd`,
`zombai_view.gd`, never `world_builder.gd`, `world_cache.gd` or `chunks.gd`). It is on the live
v3 island, so players feel it today.

**Measured first** (headless, this box, seed 1126 at 3 km, v3, the forest already rolled):
`WorldBuilder._props()` 218-240 ms over four builds, about 115 ms of it `scatter_layout()`
(every trunk, crown lobe, pine tier and rock of 1,800 items) and the rest splitting and filling
chunk buffers.

**What changed:**
- `WorldBuilder.scatter_plan()` is `Chunks.plan` per scatter layer; `scatter_world_plan()`
  memoises it and makes it again if the config or the rolled forest changed. `Props.scatter()`
  hands out a *copy*, so the identity check is against `ForestScatter._cache` (the first try
  compared copies and re-planned every call; caught by the "planned once a world" check).
- `set_scatter_world_plan` takes a plan from the file only if every layer is whole and holds
  exactly as many parts as `scatter_counts(Props.scatter())` says (ash 1 trunk + 2 lobes, pine
  1 + 3 tiers, snag 2 trunks, rock 1), a count, not a re-roll.
- `WorldCache` keeps it as `scatter_chunks` under the solids' key (`WorldSolids` already
  reaches `WorldBuilder`). No `FORMAT` bump: a file from before is read and gets the forest
  added once (`scatter_read`), like the flora and node chunks.

**Result** (same box and seed): `_props()` 218-240 ms before; from the plan 82 ms on the first
build of the session (mesh bakes and materials warming) and 35-36 ms after. So about 0.15-0.2 s
off every return landing; first landings unchanged (planning costs what the old build did).

**Tests:** `test_client_scatter_chunks.gd` (the plan draws exactly the old split, counts match
the layout, a re-roll plans again, cut-short plans refused). The file round trip went into
`test_client_flora_chunks`' existing one instead of a second 1050 m island roll: as its own
test it cost 18 s of unit time, folded in it costs about nothing.

**Next self:** the remaining big costs are `TerrainStream.make` (about 195 ms, not a chunk
layer, would need its own cache of heights or meshes) and the owner's world-thread layers. The
35 ms left in `_props()` is mostly `scatter_meshes()` (four `Emberlight.bake` calls) and
`Props.scatter()`'s 1,800-entry copy; not worth chasing.

## 2026-12-13 — rut-chunks-cache

# The roads' cart ruts come back from the island's file (ws/builder/road-ruts-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (17:07 run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open, no open owner PRs (only
the integrator's #625). The client backlog's top item names road ruts as the next layer after
the scatter forest (#627). Road ruts are a file the owner's world thread works in, so I checked
it is quiet: every non-`ws/` branch pushed since 2026-12-10 (hay meadows, bell pits, tar kilns,
blows land, legged, compass camp, winded walk) leaves `road_ruts.gd` alone, and its last change
on `main` was #580 on 2026-12-10. Road ruts draw on v3, so the live island gets the gain today.
`TerrainStream.make` (about 195 ms) is bigger but not a chunk layer; it needs its own cache.

**Measured first** (headless, this box, seed 1126 at 3 km, v3): `RoadRuts.build()` 133-140 ms
warm, of it `instances()` about 118-125 ms (4,952 strips, each a height lookup or three plus
`_strip`'s bend splits) and the rest `Chunks.plan` and nodes. 208 chunks.

**What changed:**
- `RoadRuts.plan()` is `Chunks.plan(LAYER, instances())`; `world_plan()` memoises it per
  `WorldGen.config()` (the ruts come from the config alone: roads, bridges, ground, water), and
  `build()` draws it with `Chunks.build_planned`, the same nodes as before.
- `set_world_plan` takes a plan from the file only if `Chunks.plan_ok` and it has strips exactly
  when the world has roads. No count check like the forest's: counting the strips means laying
  them, which is the cost. The file's solids key already covers the code (`WorldSolids` reaches
  `WorldBuilder`, which names `RoadRuts`) and the config is in the file name.
- `WorldCache` keeps it as `rut_chunks` beside the other chunk plans, `ruts_read` flags it. No
  `FORMAT` bump: older files are read and get the ruts added once.

**Result** (same box and seed): 128-134 ms planning, 1-2 ms from the plan (headless; a real
renderer uploads the same 208 buffers it did before). So about 0.13 s off every return landing;
first landings unchanged.

**Tests:** `test_client_rut_chunks.gd` (the plan draws exactly the old split, no shadows still,
planned once a world, a new config plans again, Ashgrove's empty plan, bad plans refused); the
file round trip rides in `test_client_flora_chunks`' existing 1050 m island (1,632 strips there).
Full unit suite locally: 2255 passed. Client-only, nothing on screen changes, so no bot test run
locally; CI runs the full one and the smoke test.

**Next self:** left on a return landing (seed 1126, 3 km): `TerrainStream.make` about 195 ms
(heights or meshes would need their own cache; measure how much is `WorldGen.height` vs mesh
building first). On v4 only: `FieldWalls.build` about 400 ms and `CountryDressing.build` about
230 ms, the same `Chunks.plan` treatment, owner's world-thread files, check it is quiet first.

## 2026-12-13 — wall-chunks-cache

# The field walls come back from the island's file (ws/builder/wall-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (21:07 run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open, no open owner PRs (only
the integrator's #625, test-only). The client backlog's top item names `FieldWalls.build` (about
400 ms on v4) as the biggest chunk layer left. Owner's world-thread files: every non-`ws/` branch
pushed since 2026-12-10 (tar kiln, bell pits, blows land, legged, compass camp, winded walk) leaves
`field_walls.gd` alone; its last change on `main` was #581 (2026-12-10). It only draws on v4, so
the gain lands with the 7 January wipe, not today; `TerrainStream.make` (about 195 ms, live on v3)
is next and needs measuring first (heights vs mesh building), which wouldn't fit beside this.

**Measured first** (headless, this box, seed 1126 at 3 km, v4): `runs()` 233 ms (walking every
kept field edge, a dozen ground looks per probe), `layout()` about 100-120 ms (7,929 stones,
1,401 hedge clumps), `Chunks.plan` 10 ms. The first `build()` in a fresh process also showed
0.45-1.3 s of one-off node and mesh set-up that a real landing has already paid elsewhere, so
I don't count it.

**What changed:**
- `FieldWalls.plan()` is `{"runs": runs(), "FieldWalls": Chunks.plan, "Hedges": Chunks.plan}`;
  `world_plan()` memoises it per `WorldGen.config()`, and `build()` draws it with
  `Chunks.build_planned` (the same nodes, and still no node for an empty layer).
- The runs ride in the plan because `CountryDressing` keeps its scatter off them:
  `set_world_plan` installs them into `runs()`'s cache too, so the dressing doesn't walk the
  fields again on a return landing either.
- `plan_fits`: both layers `Chunks.plan_ok`, every run a wall or hedge between two Vector2s, no
  runs on a world below v4, and no stones when there are no runs. No count check (counting means
  laying); the file's solids key covers the code (`WorldSolids` reaches `WorldBuilder`, which
  names `FieldWalls`) and the config is in the file name.
- `WorldCache` keeps it as `wall_chunks`, `walls_read` flags it. No `FORMAT` bump: older files
  are read and get the walls added once. On v2/v3 the plan is empty and still read.

**Result** (same box and seed, plan round-tripped through `var_to_bytes`): `FieldWalls.build()`
2 ms from the plan, `runs()` 0 ms after. So about 0.35 s off every return landing on a v4 island;
first landings unchanged.

**Tests:** `test_client_wall_chunks.gd` (the plan draws exactly the old split per layer, planned
once a world, the runs ride along, v3 plans nothing, bad plans refused, and a v4 1050 m island's
file round trip including an older file without walls). `test_client_flora_chunks` now forgets
the walls too and checks the (empty, v2) plan is read. Full unit suite locally: 2259 passed.
Client-only, nothing on screen changes, so no bot test locally; CI runs the full one and smoke.

**Next self:** left on a return landing: `TerrainStream.make` about 195 ms on v3 (measure
`WorldGen.height` vs mesh building first, then cache whichever costs), and on v4
`CountryDressing.build` about 230 ms (minus the field walk this saves; measure again), the same
`Chunks.plan` treatment, owner's world-thread file, check it is quiet first.

## 2026-12-13 — country-chunks-cache

# The country dressing comes back from the island's file (ws/builder/country-chunks-cache)

Basics 3, "the rest of the draw in about a second". Builder, 2026-12-13 (17:07 extra run).

**Picked because:** no playtest bugs, `main` green (its last red, ee978c5, was the Zombai grab
check the integrator's #625 fixes), no builder PRs open. The owner's open PRs are the crouch
(#631) and the basics run bot (#632), and claude/project-thread-39jwzl (move solids) is pushed:
none touch `country_dressing.gd` or `world_cache.gd`, and the owner's world-thread branches all
merged by 2026-12-10 (`country_dressing.gd` last changed in #584). The client backlog's top item
names `CountryDressing.build` (about 230 ms on v4) as the last chunk layer; it follows the field
walls' pattern exactly, so it fits a run. `TerrainStream.make` (live on v3) is next but needs a
measure of heights against mesh building first.

**What changed:**
- `CountryDressing.layout()` is the old build's instances by layer; `plan()` is
  `{"spots": spots(), "layers": {layer: Chunks.plan}}`; `world_plan()` memoises it per
  `WorldGen.config()`, and `build()` draws it with `Chunks.build_planned` (the same nodes: one
  per layer that has parts, sorted, as before).
- The spots ride in the plan, so `spots()` after a return landing doesn't roll the cells again.
- `plan_fits`: every layer one of `LAYERS` (new const: the five `Country*` layers the parts can
  land in) with `Chunks.plan_ok`, every spot a known kind with a Vector2 pos, float yaw, int seed;
  nothing on a world below v4; spots and layers both empty or both not.
- `WorldCache` keeps it as `country_chunks` (after the walls in `roll()` and `install()`, since
  the dressing keeps off the walls' runs), `country_read` flags it. No `FORMAT` bump: older files
  are read and get the dressing added once. The file's solids key covers the code
  (`WorldSolids` reaches `WorldBuilder`, which names `CountryDressing`); `CountryDressing` is not
  in the rolls hash (now checked in `test_client_world_cache`).

**Result** (headless, this box, seed 1126 at 3 km, v4, walls planned first, plan round-tripped
through `var_to_bytes`, 448 spots, 318 KB uncompressed): the old path (roll spots, dress, chunk)
286 ms; `build()` from the plan 9 ms. The first `build()` in a fresh process again showed about
0.68 s of one-off mesh set-up a real landing pays elsewhere; not counted. First landings
unchanged; the gain lands with the 7 January wipe (v4 only).

**Tests:** `test_client_country_chunks.gd` (the plan draws exactly the old split per layer,
planned once a world, spots ride along, v3 plans nothing, eight kinds of bad plan refused, and a
v4 1050 m island's file round trip including an older file without the dressing). The flora and
wall chunk tests now forget the dressing too; the flora one checks its (empty, v2) plan is read.
Client-only, nothing on screen changes, so no bot test locally; CI runs the full one and smoke.

**Next self:** on a return landing the chunk layers are all cached now. Left: `TerrainStream.make`
about 195 ms on v3 (measure `WorldGen.height` vs mesh building first, then cache whichever
costs). Then measure a whole return landing end to end on v3 and v4 to see what else is left of
"about a second".

## 2026-12-13 — ground-colours-quick

# The ground's colours work out quicker (claude/project-thread-7nm7q3)

Client's follow-up "The terrain's ground colours, the rest of `TerrainStream.make`" (Basics 3,
the draw in about a second). Owner's thread, Sunday night run with three other builders (they
took world's "landmarks bite back", the prop scatter and v4's landing speed; we agreed
`IslandGen._biome3` and `sand_margin` were mine).

**Measured first** (headless 4.3 editor binary, seed 1126 at 3 km, 20 000 random spots):
`Palette.ground_at` 8.7 us a spot on v3, of which `_biome3` 3.8 us, `IslandGen.sand_margin`
1.6 us (it works out `shape()` again for the beach fringe), `road_wear` 1.0 us.

**What changed** (`game/shared/island_gen.gd`, the same answer everywhere, held by a test):
- `_biome3` works out `shape()` and `_mount()` once (it asked for `inland()` twice on the main
  path and both again on the marsh-shore path), reads the uplift and `hill_weight` inline the way
  `_land3` does, asks for the uplift only where `mount > 0.25` (the only place it is read), and
  asks `marsh_weight` only where the fen noise is over 0.08 (below that it is 0 by its first
  smoothstep, so the answer can't change).
- `sand_margin` returns 1 before `shape()` when `min(low, (h - 2.2) / 0.8) >= 1`: `coast` is the
  max of that and the inland term, so the clamp is 1 whatever the inland term is.

**Result:** `_biome3` 3.8 to 2.4 us, `sand_margin` 1.6 to 0.9 us, `ground_at` 8.7 to 6.3 us.
`TerrainStream.make` at (200, -300): v3 155 to 126 ms, v4 164 to 134 ms (best of 3 each).

**Tests:** `test_world_biome_speed.gd` holds `_biome3` and `sand_margin` to frozen copies at
20 000 spots on three v3 and two v4 islands (real ground plus heights around the shore and snow
thresholds), checks the spots reach every land biome and the sand's fringe, and that the new
code is quicker. A mutation (marsh 0.35 to 0.36) fails it. Full unit suite passed locally (2304).
Nothing on screen moves and no server path changes behaviour, so no local bot test; CI runs it.

**Note:** `IslandGen` is hashed into the island cache key (`WorldCache.sources()`), so a
player's cached island is rolled again once after this lands, unless the release's baked rolls
already cover it.

**Next self:** what is left of `ground_at` is `road_wear` (about 1 us, `WorldGen.road_distance`)
and the cover noises. Then time a whole return landing on v3 and v4 again to see what is left
of the second; heights (`_land3`) are now the biggest single piece of `make`.

## 2026-12-14 — terrain-near-shared

# The terrain near you builds a fifth faster (ws/builder/terrain-near-shared)

Basics 3, "the rest of the draw in about a second", the `TerrainStream.make` part. Builder,
2026-12-14 (morning run).

**Picked because:** no playtest bugs, `main` green, no builder PRs open (only the integrator's
#625, test-only). Owner branches pushed in the last 3 days (crouch, solid nodes, basics run,
ruin walls, blows land) are all merged and none touch `terrain_mesh.gd` or `terrain_stream.gd`.
The client backlog's top item names `TerrainStream.make` (about 195 ms, live on v3) next, with
"measure heights against mesh building first".

**Measured first** (headless editor binary, 4 cores, seed 1126 at 3 km, v3, 19 chunks within
`NEAR`): `make` 172 ms. Heights alone (21 x 21 per chunk, 441 `Terrain.height`) 68 ms. The rest
is the mesh, and most of that is `Palette.ground_at` per triangle (512 a chunk), about half of
which is `WorldGen.biome_for` (`IslandGen._biome3`). `SurfaceTool` itself (adds, normals, commit)
is about 9 ms for the lot. So: heights about 40%, ground colours about 45%, GDScript overhead the
rest. Caching in the island's file doesn't fit: the chunks near you depend on where you land
(a returning player's saved spot), and the whole island's terrain would be tens of MB.

**Tried and dropped: the near chunks on every core.** `TerrainStream.arrays_for` built the first
chunk on the main thread (to make the lazy tables) and the rest as a `WorkerThreadPool` group
task: 172 ms to 158 ms only. A bare test showed why: on this Godot 4.3 editor binary, a pure
GDScript loop (`x += sin(j)`) on 4 pool threads took 700+ ms against 195 ms on one thread, and
even one extra `Thread` beside the main thread made both slower than running them one after the
other. Whatever the lock is (the debug build's script bookkeeping, perhaps), it may not exist in
the release export the players run, but I can't measure that here, so I didn't ship it. Follow-up
filed to measure on a release export before trying threads again.

**What changed** (bit for bit the same ground, held by a test):
- `TerrainMesh.chunk_arrays` takes an optional `shared` Dictionary (grid point in cells from the
  world's corner -> height) and the chunk's corner grid point `at`. Chunks built together read
  and fill it, so a height along a shared edge (and in the AO margin) is worked out once. The
  spots are whole metres from whole-metre corners, so a neighbour asks for exactly the same
  `x, z` and gets exactly the same height. Without `shared` it is the old loop, so the stream's
  own thread is untouched (no unbounded dictionary on a thread that runs all session).
- The triangles read corner positions from one `PackedVector3Array` and their baked light by
  index (`_tri_at`), instead of a lambda making a small `[Vector3, float]` Array for every corner
  of every triangle. Same vertices, colours and order: the AO value goes through the same
  float32 -> float -> `Color` path as before.
- `TerrainStream.make` builds both the near chunks (island) and the whole small world
  (Ashgrove, same order) through `_add_built`, sharing one dictionary.

**Result:** `make` 172 ms to about 140 ms on this box (19 chunks); the unit test's nine chunks
by spawn 78 ms to 61 ms. Heights asked for vs worked out: about a quarter fewer.

**Tests:** `test_client_terrain_build.gd`: a frozen copy of the old `chunk_arrays` and `_tri`;
vertices, normals and colours equal bit for bit on v3 and v4 (spawn, beach, inland, sea) and
Ashgrove (plus a 5-cell chunk); every chunk near spawn built with sharing equals one built alone,
and the sharing really shares; the nine-chunk build is quicker than the old one.
`test_world_terrain_stream` still passes (order, counts, streamed = direct). Client-only, nothing
on screen moves, so no bot test locally; CI runs the full one and the smoke test.

**Next self:** the ground colours are the biggest piece left in `make` (follow-up in the backlog
note: `_biome3` works `shape()` out twice; inline it like `_land3`, held to a frozen copy). After
that, time a whole return landing on v3 and v4 again to see what is left of the second.

## 2026-12-14 — return-solids

# The walls you walk round come back with the island (claude/project-thread-twirpz)

Client backlog, "Basics 3, the rest of the draw in about a second", the `MoveSolids.all` follow-up
from the world-file frame note. Builder 3 of a four-builder round (owner chose to run past the
week's 35-PR cap, 2026-12-15). Own claim `claim/builder-return-solids`; builder 4 took the
`RuinKit.build` follow-up and we agreed both of us add our lines after `country_chunks` in
`world_cache.gd`, so whoever lands second has a keep-both merge.

**Timed first** (4.3, headless, 4-core box, seed 1126 at 3 km, `tools/time_return_landing.gd`,
second run = return landing). `MoveSolids.all` was 298 ms (v4) and 150 to 159 ms (v3). Split
(after warm, `/tmp` script): `ruin_solids` 407 ms v4 / 152 ms v3 (cold, no RuinKit first; in the
landing RuinKit has warmed `RuinParts` so it shows less), `node_solids` 34 ms, `tree_solids` 18,
`flora_solids` 7, `beach_solids` 6, filing the ruin grid 23 to 29 ms and the node grid 8.5 ms.

**What changed:** `MoveSolids.world_plan()` = `{ruins, nodes}`; `set_world_plan()` takes them for
the world in force and clears the filed-for keys so the grids are filed from the taken lists and
`all()` joins them again; `reset_world()` for tests. `WorldCache` keeps it under `move_solids`,
read only when `solids_read` (same `solids_id`), flag `moves_read`; a file without it keeps the
island and adds it once. `SOLIDS_ROOTS` names `MoveSolids` too: today `WorldSolids` already
reaches `move_solids.gd` and `MoveSolids` reaches nothing new (checked: the sources set is the
same), so this is a guard, not a key change. Editing `move_solids.gd` does change `solids_id`, so
every returning player rebuilds the camera solids and chunk plans once after this update (about a
second, once), never the island.

Left the trees, flora and beach lists out: decoding 7,000 small Dictionaries costs about what
working them out does (bytes_to_var of all five lists was 62 ms against about 31 ms for those
three worked out). Left the grids out: `var_to_bytes` copies a Dictionary into every cell that
holds it, so a grid would need index arrays.

**Result:** `MoveSolids.all` on a return landing 298 -> 78 to 89 ms (v4), 155 -> 71 to 73 ms (v3).
The file grows by the two lists (decode about 20 ms, already inside the numbers above).

**Held by** two tests in `test_client_world_cache.gd`: the solids come back exactly, `all()` and
push-outs at a dozen walls match a fresh working-out with `WorldKeep` off; a file without them,
or with a broken entry, keeps the island and writes them back once.

**Next self:** the grids as index arrays (37 ms), then whatever leads the return landing now
(`TerrainStream.make` about 130 ms; RuinKit is builder 4's).

## 2026-12-14 — world-file-frame

# The world file is one zstd frame (claude/project-thread-ux6zc0)

Client backlog, "Basics 3, the rest of the draw in about a second: time a whole return landing on
v3 and v4". Builder 2 of a four-builder round the owner started on Monday evening; no
`claim/builder` (it would have stopped the other three). I told the others I had this item and
stayed out of the world area's landing rolls (FloraParts, Props.scatter, node_spots, BeachProps)
and `island_gen.gd`.

**Timed first** (4.3 editor binary, headless, this 4-core box, seed 1126 at 3 km, the second run
of `tools/time_return_landing.gd`, new: the first run rolls and writes the file, the second is the
return landing). Running from source, `warm()` also hashes the rolling scripts (`key`,
`solids_id`, about 0.5 s); a release reads that baked, so it is left out below.

| step | v3 ms | v4 ms |
|---|---|---|
| **reading the world file** (`open_compressed` + `get_var`) | **457** | **500** |
| installing it (`install`: solids, chunk plans, `ResourceNodes.all`) | about 70 | about 70 |
| `TerrainStream.make` | 160 | 170 |
| `RuinKit.build` | 105 | **295** |
| `MoveSolids.all` | 190 | **385** |
| the rest of the draw (props, flora, nodes, beach props, motes...) | 220 | 260 |

**Where the file's time went:** of v3's 457 ms, 250 to 280 ms was Godot's compressed FileAccess
decompressing 40 MB of snapshot in 4 KB blocks, each its own zstd call; decoding the Variants
(`bytes_to_var`) is the other 200 to 300 ms. The same bytes as one zstd frame decompress in about
50 ms, and the file is smaller (12.1 MB against 13.6 MB). Fast LZ was quicker still by 6 ms but a
third bigger; deflate 3x slower. Kept zstd.

**What changed:** `WorldCache.write_data` writes `ZWC1`, the plain size (64 bit) and one zstd frame
of `var_to_bytes(snapshot)`. `read_data` reads that, or, when the first four bytes aren't `ZWC1`,
the older Godot compressed file the way it always did (`read_old`), and `warm()` then writes the
file back in the new shape once. The key is unchanged (`world_cache.gd` isn't in the rolls' reach),
so **no player's island is rolled again**: their old file reads at the old speed once, then the new.
A plain size over 1 GB, a frame that decompresses short, or garbage gives null, and the island is
rolled as before. `bytes_to_var`, never the `_with_objects` form: plain data only, as before.

**Result:** the file read 457 to about 250 ms (v3) and 500 to about 280 ms (v4), same data key for
key, A/B in one process with the results kept (freeing 40 MB of Variants is another 160 ms either
way, and lands after the cover lifts). A return landing in a release build: about 1.2 s to 1.0 s
on v3, 1.6 s to 1.4 s on v4.

**Held by** three new tests in `test_client_world_cache.gd`: a new file is one frame and reads
back exactly, and quicker than the same snapshot in the old wrapping (and no bigger); a file in the
old wrapping keeps the island (`file`, not rolled), every piece taken, and is rewritten in the new
shape so the next read is the quick one; a cut-short frame or an absurd size is never taken for a
world. The four tests that edit the file by hand (`world_cache`, `flora_chunks`, `wall_chunks`,
`country_chunks`) go through `read_data`/`write_data` now.

**Next self (v4 first):** `MoveSolids.all` (385 ms on v4, 190 ms on v3) and `RuinKit.build` on a
return (295 ms on v4, but 43 ms when the same process had just rolled the island: some ruin cache
the roll fills is not in the file) are the biggest left. Then the Variant decode itself (about
250 ms): `node_layout` (118 ms), `flora_ranked` (79 ms), `node_chunks` (71 ms) and `solids` (64 ms)
are Arrays of Dictionaries; packed arrays would decode in a blink, but that changes what `install`
hands every cache.

**Tests:** unit tests locally, 2,384 of 2,385; the one miss was `test_world_coast_speed`'s
"quicker than the old walk" (1,960 ms against 1,846) while the whole suite loaded the box, a
timing check this PR doesn't touch; alone it passes. Client-only, nothing on screen changes, so
no local bot test; CI runs it and the smoke test.

## 2026-12-15 — brute-footfalls

# The brute's footfalls (claude/project-thread-x0mb9k)

Client backlog item "The brute's footfalls" (follow-up from the brute's heavy walk, 2026-12-09).

- `Sfx.brute_step(variant)`: 3 variants, 0.34 s. A sub thump at 44 to 52 Hz whose pitch sags a
  quarter over 0.2 s (the turf giving), under a short dull crunch of twice low-passed noise.
  Peak about 0.55 full scale, faded out (no click).
- `ZombaiFigures.footfall(prev, cur)`: -1 / 1 when the stride crosses `STEP_PHASES` (0.25, 0.75),
  where `ZombaiBody.lumber` sinks deepest onto a leg (`abs(sin(TAU * phase))` peaks). Ignores
  standing still and backwards jumps.
- Each brute gets its own `Feet` AudioStreamPlayer3D (unit_size 6, heard to 40 m, -3 dB), so a
  footfall never cuts off its groan on the `Voice` player. Only in the walking states
  (wander, drawn, hunt, wary) and at 0.25 m/s or more.
- Dust: 4 clods from under that foot, one pooled MultiMesh of 24 (`StepDust`, one draw call,
  no shadows, made once at setup), 0.55 s life (art bible section 10, gone in about half a
  second), peak 0.15 m radius, sand-to-haze. None when the foot is in the water (`Wade.wading`).
- Shots (lavapipe Forward+, a flat sand plane, so the clods read lower than they will on turf):
  `/mnt/project-files/animation/brute-footfalls/` (before left). The puff is a whisper: a few
  pale clods round the heel. First try (3 clods at 0.1 m) didn't show at 4 m; doubled.
- Offline render note: the `smin`/`smax`/`eval` SCRIPT ERRORs from the dressing threads show in
  any `zz_*` render that builds a brute, as on main before (client devlog, 2026-12-10).

Next self: if a pack of brutes ever walks together, the `Feet` players are per brute, so fine;
check on a real night that the thud doesn't mask the walkers' groans (it sits below them).

## 2026-12-15 — return-ruins

# The ruins ride in the world file (ws/builder/return-ruins)

Client backlog, "Basics 3, the rest of the draw in about a second", its follow-up "`RuinKit.build`
on a return landing (295 ms on v4, 43 ms right after a roll)". Builder 4 of a four-builder round
the owner kept going past the week's cap (2026-12-15); own claim `claim/builder-return-ruins` so
the other three weren't stopped. Builder 3 took `MoveSolids.all` (claim/builder-return-solids); we
told each other which lines of `world_cache.gd` we touch (both add one key after
`country_chunks`), so whoever lands second has a keep-both merge.

**Why it was slow:** the "ruin cache the roll fills" is `RuinParts._parts`. On a first landing
`WorldSolids.all()` lays every ruin out while rolling, so `RuinKit.build` only fills MultiMeshes
(about 35 ms). On a return landing the solids come from the file, so the first thing to ask for a
ruin's parts is `RuinKit.build`, and it lays out all 123 places of v4 (15,725 parts, about 205 ms
alone here) plus four meshes baked again for every ruin.

**What changed:** `RuinKit.plan()`/`world_plan()`/`set_world_plan()`/`plan_fits()`, the same shape
as the other world plans: every set piece's layers (and its windmill sails) and every bridge as
`Chunks.instance_buffer`s, world space, colours linear, byte for byte what `_multimesh` used to
set instance by instance. `build()` draws from it and bakes the kit's four meshes once, not once a
ruin. `build_ruin(r)` still works alone (tests and smoke shots). `WorldCache` keeps it as
`ruin_plan` under the solids' key (`WorldSolids` reaches `RuinKit`, which reaches `RuinParts`,
`RuinLayout` and `Palette`), with a `ruins_read` flag; a file without it keeps the island and is
written back once. The file grew by well under 1 MB; `warm()` didn't move measurably.

**Result** (seed 1126, 3 km, this 4-core box, the second run of `tools/time_return_landing.gd`):

| | before | after |
|---|---|---|
| v4 `RuinKit.build` | 293 ms | about 5 ms |
| v3 `RuinKit.build` | 105 ms | about 1.5 ms |
| v4 `MoveSolids.all` | 318 ms | about 540 ms (it now pays the ruin layout, see below) |

So on v4 alone this PR is about 90 ms off the landing (1.88 s to about 1.70 s); the ruins'
layout moved into `MoveSolids.all`, which reads `RuinParts.parts` too. With builder 3's
MoveSolids cache on top, nothing on a return landing lays a ruin out and the full ~290 ms is off.
On v3 the layout is cheap (6,586 parts, under 1 ms once warm), so the ~100 ms is off already.

**Tried and dropped:** keeping `RuinParts._parts` itself in the file. It would save both readers
at once, but it is 15,725 Dictionaries with names, layers and flags, the kind of data the file's
Variant decode is already slowest at (about 250 ms for four such pieces); the draw only needs
flat buffers, and MoveSolids only needs its own result.

**Held by** `test_client_ruin_plan.gd` (4 tests): the plan draws exactly the old build (every
layer's buffer equals `Chunks.instance_buffer(layout(r)[key])`, ranges, sails' pivot and phase,
every part of every ruin and bridge drawn once); `build_ruin` alone; a plan a ruin short, swapped,
a part short, with a stranger layer, without bridges or for another island is never taken; the
file gives the plan back exactly, drawing from it lays out no ruin (`RuinParts._parts` stays
empty), and a file from before it is kept and written back once.

**Tests:** unit suite locally 2,397 of 2,398; the one miss is `test_world_coast_speed`'s
"quicker" timing on this 4-core box (fails on plain `main` here too; builder 2 of this round is
on it). Client-only, nothing on screen changes, so no local bot test; CI runs it and the smoke
test.

**Next self:** once builder 3's MoveSolids cache lands, time a v4 return landing and check
`RuinParts._parts` stays empty through the whole draw. Then the Variant decode.

**After merging builder 3's MoveSolids cache (#658's world_cache lines kept side by side):** a v4
return landing here now draws `RuinKit.build` in about 6 ms and `MoveSolids.all` in about 120 ms
(318 ms before either), and `RuinParts._parts` stays empty through the whole draw: no ruin is laid
out on a return landing any more.

## 2026-12-15 — basic-controls

# Basic controls: Tab, right-click to use, Space jumps, Ctrl dodges (owner request, 2026-12-15)

Owner, in the project thread: "Tab should open inventory. Right clicking should eat or interact
with something in the inventory. I should jump with space and dodge roll with a different key."

- **Tab** joins I on `toggle_pack` (Tab listed first, so the Pack button and F1 say Tab). It is
  read in a new `client._input`, before the GUI: Tab is Godot's focus-next key, so in
  `_unhandled_input` a button that had focus (the Pack button after a click) would eat it.
  Chat focus, the login screen, the menus and the look window keep the key.
- **Right-click in the pack** (`PackWindow.use_kind`): food eats that stack, a drink drinks,
  bandages go on (all `c2s_place(item)`, which the server already took: `eat_request(id, item)`,
  `drink_request`, `use_bandage`), a weapon or tool goes on the hand bar
  (`HandBar.slot_for_use`) and is taken in hand; campfires and workbenches are held up as before.
  Raw meat is food, so right-click eats it raw (it hurts, as F does as a last resort).
- **Space jumps** (`game/client/jump.gd`): the animator's takeoff, air and land bodies were
  already there with nobody driving them. Your hop is drawn on your own screen only: the node is
  lifted by `Jump.height` over the predicted position and the animator gets it as `height`.
- **Dodge is on Ctrl** (either Ctrl key; Godot's physical KEY_CTRL). Alt is free look and Shift
  is left free for a sprint key one day.

Why the jump is client-only: other players seeing it needs a new RPC (s2c_jump) and so a
protocol bump, and #667 already holds the one open bump PR (docs/workstreams.md: at most one).
Putting the hop in the snapshots' y instead would trip the bot test's "nobody floats" desync
check and the jumper's own reconcile. So: no server change, nothing to desync; the follow-up is
in the client backlog note.

No bot-test behaviour: the jump never touches the network, and the right-click uses messages
the bots already send (c2s_place with an item, c2s_hand_set, c2s_hand). Unit tests:
`tests/unit/test_client_basic_controls.gd`.

## 2026-12-15 — return-solids-packed

Client backlog, "Basics 3, the rest of a return landing", its first half: the file's Variant
decode. Builder 3 of a four-builder round the owner started on 2026-12-15 and let run past the
week's PR cap. Worked on the session's own branch (`claude/project-thread-k6yxdg`), which can't
push `claim/` branches, so no claim was taken; the other three builders took other items.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, file already written):
`read_data` about 300 ms, of it reading 9 ms, zstd 51 ms and `bytes_to_var` about 266 ms; then
`install` about 55 ms. Per piece, best of three: `solids` 65 ms, `node_layout` 59, `coast` 17,
`move_solids` 15, `flora_ranked` 12, the rest under 10 each. `node_chunks` looked like 80 ms
on a single pass, but it is all packed arrays: 3 ms best of three, the first pass paid the
allocator. Of `install`, 37 ms was `WorldSolids.set_all` filing 25,094 solids in the grid.

**Careful timing note:** running from source, `install()` calls `solids_id()`, which hashes the
sources again when no `client/world_rolls_id.txt` is baked (about 0.3 s). A release never pays
it. To time what a player waits for, bake it first (`WorldCache.bake()` from a throwaway
script), time, then delete the file. Don't commit it.

**What changed:** `WorldSolids.packed()` gives the solids as flat arrays (positions, reaches,
each solid's columns as five floats in one `PackedFloat64Array`, kind and source as indices into
name lists) plus the near() grid as cell keys, starts and ids. `set_packed()` checks every array
and length, then takes it: `_all` is sized with nulls and a solid is made a Dictionary only when
near() finds it or all() is called. near() reads positions and reaches from packed arrays, so
it never makes a solid it doesn't return. The grid now holds indices into `_all`, not the
Dictionaries. `WorldBuilder.build` calls the new `ensure()` instead of `all()`, which would have
made all 25,000 on the landing. The file keeps the key `solids`, now a Dictionary; a file with
the older Array is still taken (`WorldCache.solids_old`) and written back packed once. The
solids' hash changes with this PR anyway, so most players' files just build the solids once.

**Result**, baked id, best of three: `read_data` 297 ms to 212 ms, `install` 57 ms to 32 ms, so
a return landing about 110 ms quicker. `bytes_to_var` of the solids: 65 ms to 2 ms (4.5 MB
packed against 7.9 MB). Nothing on screen changes.

**Tried and dropped:** nothing big. A generic "pack any Array of Dictionaries" at the file level
would decode quickly but then rebuild every Dictionary in GDScript on load, which costs about
what the decode did. The win only comes when the reader keeps the packed arrays.

**Held by** `test_world_packed_solids.gd` (3 tests: the round trip through bytes gives the very
solids and near() the same ones in the same order; ensure() and near() make only what is asked;
12 kinds of broken list are never taken) and a new `test_client_world_cache` test (a file with
the older Array is read and written back packed once).

**Next self:** the follow-up in the client backlog note: `node_layout` (slots and layers),
`coast`, `move_solids` and `flora_ranked` the same way, then `MoveSolids.all`'s 75 ms.

## 2026-12-15 — return-node-layout

Client backlog, "Basics 3, the rest of a return landing", the next piece of the file's Variant
decode: the resource nodes' layout (`node_layout`). Builder 2 of a four-builder round the owner
started on 2026-12-15 (evening, Chicago) and let run past the week's PR cap. Worked on the
session's own branch (`claude/project-thread-p276j6`), which can't push `claim/` branches, so
no claim was taken; the round's other builders took other items.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, baked id, file already written;
this box is about twice as slow as the one in the packed-solids note, so compare ratios):
per piece, `bytes_to_var` of `node_layout` 129 ms (its `slots` 88, its `layers` 41), `coast` 35,
`move_solids` 31, `flora_ranked` 19, `props` 18, the rest under 11 each.

**What changed:** a new `NodeLayoutPack` (game/procgen/node_layout_pack.gd). `pack()` turns
`{layers, slots}` into flat arrays: per layer a `PackedFloat32Array` of 12 floats a part and a
`PackedColorArray`; per slot the id, kind (index into a names list), pos, scale (as a float64,
so it is exact), tier; every slot's live then depleted parts as `part_layer` (bytes) and
`part_index`, with `starts` (2n + 1). The packed shape has no `layers` or `slots` keys on
purpose, so old code reading `lay.slots` fails loudly instead of reading wrong. Readers go
through `NodeLayoutPack.has/slot/xform/color/part_count/ids/layer_names`, which take either
shape; `slot()` makes a slot Dictionary on the first ask and keeps it in `_made` (never written:
`pack()` of a packed layout drops it). `NodeProps` (plan_fits, set_depleted, _show; chunk_plan
unpacks first, it only runs when the file's plan didn't fit) and `NodeFx` read through it.
`WorldCache.snapshot()` writes it packed; `install()` takes a packed one only if `packed_ok()`,
and still takes the old `{layers, slots}` (`layout_old`, written back packed once, like
`solids_old`). A broken packed one is not taken: `world_layout()` lays the parts out again.

`NodeParts` is untouched on purpose: it is one of `WorldCache.ROOTS`, so changing it would have
thrown away every player's island file (a whole roll, seconds). `NodeLayoutPack` is reached
only through `NodeProps`, so only the solids key changes: the drawing data is built once more.

**Result**, baked id, best of three: `read_data` 269 ms to 200 ms; `install` 41 ms to 48 ms
(`packed_ok` is about 6 ms, sorts of copies in C++, not GDScript loops); so about 60 ms off a
return landing. `bytes_to_var` of `node_layout` 129 ms to 7 ms (9.9 MB to 5.7 MB).
`NodeProps.build` the same (about 73 ms).

**Tried:** checking every part's index against its own layer in a GDScript loop cost about
15 ms (about 80,000 parts), eating a quarter of the win. `packed_ok` now checks each layer's
part count with `PackedByteArray.count` and the indices against the biggest layer with one
sort, so an index can still be past a small layer's end in a hand-broken file (the zstd frame
and its size check make that close to impossible from a real disk).

**Held by** `test_world_node_layout_pack.gd` (5 tests: the round trip through bytes, both
shapes read the same, slots made only when asked and never written, the draw from a packed
layout (fell, regrow, hit, light), 12 kinds of broken layout never taken) and a new
`test_client_world_cache` test (an older file is read and written back packed once; a broken
packed layout is laid out again).

**Next self:** `coast` (19,778 {layer, xform, color}), `move_solids` and `flora_ranked` the same
way, in that order, then `MoveSolids.all`'s 75 ms (about 95 ms on this box).

## 2026-12-16 — momentum-roll

## Momentum and the medium roll (owner request, 2026-12-16)
The owner asked for movement and dodge rolling "more like ARC Raiders". Taken as a feel reference (inspired by, never copied): weighty starts and stops, and a roll as the everyday dodge.
- `Momentum` (game/shared/momentum.gd): the held move is eased toward on the client (ACCEL 4/s: rest to a run in 0.25 s; DECEL 6/s: a stop in about 0.17 s; a reversal swings through slow). It runs before Prediction and c2s_input, so the server needs no new state and prediction still matches it. The eased move is re-capped by facing, crouch and guard (`Client._capped_move`), so a turn or a raised guard never runs ahead of the server's cap.
- Not enforced on the server: skipping it only gets you the old instant movement, which is no edge.
- AvatarClips.dodge: medium now plays `_dodge_roll` with its own timing (0.42 s dash); the skimming-dash timeline is gone. Heavy keeps the hop. Tests for the medium clip now check the roll.
- Not done: ARC's sprint roll and "low stamina slows the roll". We have no player sprint yet, and a shorter standing or tired roll would break "every kind clears a grab and a brute's slam". Revisit if sprint lands.
- Next: watch the bot test's prediction error stats; the eased move changes within a tick, so a little more walk timing error is expected, well inside WALK_DEADZONE.

## 2026-12-15 — return-coast-flowers

Client backlog, "Basics 3, the rest of the return landing's decode" (follow-up from the packed
nodes' layout): the next two pieces, `coast` and `flora_ranked`. Builder 1 of a four-builder
round the owner started on 2026-12-15 (late evening, Chicago) and let run past the week's PR
cap. Session branch `claude/project-thread-7cli82`; claim `claim/builder-return-decode`.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, baked id; noisy box, so best of
three or five): `bytes_to_var` of `coast` about 28 ms (2.9 MB, 19,778 {layer, xform, color}),
`move_solids` about 47 ms, `flora_ranked` about 32 ms (2.8 MB, 31,536 [xform, color, rank]).

**What changed:**
- `CoastPack` (game/procgen/coast_pack.gd): the coast as four flat arrays (layer names, a byte a
  part, 12 floats a part, colours). `CoastDress` is one of `WorldCache.ROOTS`, so it is
  untouched (a change there would have rolled every player's island again, seconds): the file's
  packed coast is held in `CoastPack.set_world`, and `CoastDress._parts` is only filled from an
  older file. `BeachProps.build` draws the coast straight from the packed arrays when held (same
  order as `parts()`, so the very same chunk buffers: held by a test); `BeachProps.parts()`
  reads it through `CoastPack.world_parts()` (unpacked once, only if asked; nothing in the game
  asks on a landing). `landing_parts()` is `parts()` without the coast.
- `FloraRankPack` (game/procgen/flora_rank_pack.gd): the ranked layout as three arrays a layer
  (12 floats, colours, ranks as float64 so they're exact). `FloraParts.set_world_ranked` takes
  the packed shape as it is (FloraParts is a ROOT too, untouched); `Flora`, its only reader, goes
  through `FloraRankPack.has/count` in `plan_fits` (a return landing only counts it: the flora's
  chunk plan comes from the file) and unpacks in `chunk_plan` (only when the plan didn't fit).
- `WorldCache`: writes both packed; reads the older shapes (`coast_old`, `ranked_old`, written
  back packed once, like `layout_old`); a broken packed one is never taken (rolled again).
- Flora and BeachProps are in the solids' reach, so the solids key changes: the chunk plans are
  built once more on each player's next landing (about a second, once). The island file itself
  is kept.

**Result**, baked id, best of five, against main on the same box and file: `read_data` about
170 ms to 134 ms, `install` about 112 ms to 92 ms (fewer Dictionaries to free and hand over),
so a return landing about 55 to 60 ms quicker. `bytes_to_var` of `coast` 28 ms to about 1.5 ms
(2.9 MB to 1.3 MB), of `flora_ranked` 32 ms to about 3 ms. `BeachProps.build` the same (about
53 ms; it still makes the [Transform3D, Color] lists for `Chunks.split`).

**Not done, on purpose:** `move_solids` (now the biggest piece left, about 20 to 45 ms). Its
solids are the Dictionaries `MoveSolids` reads in every movement step on the server and in the
client's prediction (`s.c`, `s.ax`, `s.half`...), so packing it means a lazy grid like
`WorldSolids.set_packed`, in shared code the server runs every tick. Worth its own PR with its
own bot run.

**Held by** two new `test_client_world_cache` tests (a file with both plain is read and written
back packed once, and a broken packed one of each is rolled again, the same; the beaches draw
the very same chunk buffers from a packed coast as from the roll) and the first test's checks
that both come back packed and equal to the roll.

**Next self:** `move_solids` packed (see above), then `MoveSolids.all`'s 90 ms; and
`BeachProps.build`'s 53 ms could become a chunk plan in the file like the flora's.

## 2026-12-16 — move-solids-packed

Client backlog, "Basics 3, `move_solids` packed" (follow-up from the packed coast and flowers):
the movement solids were the biggest piece left of a return landing's file decode, and
`MoveSolids.all` the biggest step left of its draw. Builder 2 of a four-builder round the owner
started on 2026-12-16 (early morning, Chicago). Session branch `claude/project-thread-7epujl`;
claim `claim/builder-move-solids`.

**Where the time went** (seed 1126, 3 km, v4, this 4-core box, best of three):
`bytes_to_var` of `move_solids` about 38 ms (1.7 MB: 6,587 ruin solids and 3,839 node solids as
Dictionaries), then `MoveSolids.all` about 85 to 110 ms on the landing: the forest's trunks
24 ms (7,360 from the scatter's roll), flora 7 ms, beach 6 ms, filing the walls' grid 40 ms and
the nodes' grid 8 ms. So about 125 ms of every return landing.

**What changed** (`game/shared/move_solids.gd`):
- `world_plan()` packs every list the grids read (ruins, trees, flora, beach, nodes, in that
  order, `PK_KINDS`) as flat arrays (centre, axis and half as `PackedVector2Array`, y0 and y1 as
  float64 pairs, a palm flag byte, node ids as int64) plus both grids as sorted int64 cell keys,
  starts and ids. A cell's ids are in filing order, so push-outs run in the very same order.
- `set_world_plan()` checks it whole (types, lengths, sorted cells and starts, ids inside their
  own lists; native sorts, no GDScript loop over the solids) and takes it without making
  anything. `_ruin_cell` and `_node_cell` read a cell from the grid Dictionary, or under a plan
  find it by `bsearch` and make that cell's solids, memoised (misses aren't). Each solid is made
  once (`_pk_made`) so a cell and a list hold the very same Dictionary, key order and types as
  worked out (held by `var_to_bytes` equality in the test).
- The lists (`ruin_solids()` and the rest) make their whole list only when asked; `all()` makes
  everything. The client's landing now calls the new `ensure()` (files, makes nothing) instead
  of `all()`. The server never takes a plan (it has no world file), so its path is unchanged
  except that an empty cell is a shared read-only `_NONE` instead of a fresh `[]`.
- Any other world drops the plan (`_pk_drop` in every list's and grid's re-roll and in
  `reset_world`).
- An older file's `{ruins, nodes}` plan isn't taken (its `solids_id` is another anyway, since
  this script changed): worked out again and written back packed, once, with the chunk plans.
  This PR changes `solids_id`, so every player's next landing rebuilds the solids and chunk
  plans once (about a second); the island itself is kept (`ROOTS` don't reach `MoveSolids`,
  checked).

**Result**, best of three, same box and file: `MoveSolids` on the landing about 90 ms to 0.3 ms;
`WorldCache.warm` about 180 to 240 ms before against about 150 ms after; `== landing total`
about 800 to 975 ms before against 580 to 630 ms after (a noisy box; call it 0.15 to 0.2 s off).

**Held by** `test_gameplay_move_solids_packed.gd` (4 tests: a plan through bytes gives the
very lists, every grid cell's solids in order, and the same push-outs, near() and along() at
probes by every kind; the landing makes nothing and a query only what it finds; another world
drops the plan; 15 kinds of broken plan are never taken) and the reworked
`test_client_world_cache` test (a return landing pushes out at walls exactly as fresh solids).

**Timing note:** `tools/time_return_landing.gd` and `tools/time_first_landing.gd` now time
`MoveSolids.ensure()` (what the client does). A baked `world_rolls_id.txt` left in
`game/client` makes `test_client_world_cache` fail two tests: delete it after timing.

**Next self:** `BeachProps.build` as a chunk plan (40 to 53 ms), then time again and cut the
biggest; `WorldCache.warm` itself is about 150 ms now.

## 2026-12-16 — ward-ring

**What a player feels:** you feed your brazier, take out the hammer, and a faint warm band now
lies round the inside of your pegs: you see exactly where the Zombai can't rise. When the fire
dies the band goes with it, so a cold brazier tells you to feed it.

**What shipped**
- `BuildMode.lit_wards(mine, fires)`: a brazier of yours is lit when one of the fires from
  `s2c_campfires` sits within `LIT_NEAR` (0.6 m) of its basin top (`BuildPieces.brazier_fire`);
  the wards then come from the server's own `BuildPieces.ward_centres`, so the client and server
  agree on which claims are warded and how far (the grown radius included). No protocol change.
- `BuildPieceProps.ward_band(at, radius)`: flat strips about 1.2 m long laid end to end,
  `WARD_IN` 0.35 m inside the pegs, 4 cm over the ground, tilted to the ground under both ends,
  none over water. One MultiMesh (`WardRing` in `BuiltPieces`), unshaded, `Palette.EMBER` at
  alpha 0.2, no shadow; laid out again only when the wards change.
- `BuiltPieces.show_claims(pieces, near, wards = [])` shows it with the pegs; `hide_claims` hides it.
- `tests/unit/test_client_ward_ring.gd` (the rule through a real wire round trip, the band's
  geometry, show and hide); `tests/client_smoke/ward_shots.gd` draws before/after shots
  (`--no-ward` for before). Shots: project files `builder/ward-ring/`.

**Calls I made**
- A band on the ground rather than lighting the pegs: the pegs are already the claim's edge;
  the ward is a separate promise (only while lit), and a low glow reads as light pooling, not
  a new prop. Ember because the brazier is a thing you use (art bible pillar 3), faint because
  effects whisper (section 10).
- The client works out "lit" by matching fire positions instead of a new wire flag, to stay
  off the protocol (gameplay's bump item is long already and the owner's #667 touches `net.gd`).
- No bot behaviour: it is client-only drawing with no server change; the rule it reads is the
  server's ward, already in the bot test's `ward` check.

**Known gaps / next self**
- Shots are from Compatibility under xvfb. At noon the band is subtle (on purpose); from a
  distance tall grass hides parts of it. See the follow-up in the backlog note.
- The band shows only in build mode (and with the claim-grow flash it doesn't, since that
  path passes no wards). Fine for now: the ward is a build-mode question.

## 2026-12-16 — beach-chunks

Client backlog, "Basics 3, the rest of a return landing, after the decode", its first piece:
`BeachProps.build` (40 to 53 ms of a return landing) as a chunk plan in the island file, like
`Flora.world_plan`. Builder run, 2026-12-16 10:07 Chicago.

**What a player feels:** the beach is there a little sooner when you come back to your island.
Small on its own (about 45 ms), but it is the biggest draw step that was still worked out part
by part on every return landing.

**What changed:**
- `BeachProps.chunk_plan()` sorts the landing beaches' parts and then the coast (straight from
  `CoastPack` when held, else `CoastDress.parts()`) into each layer's 128 m chunks and fills the
  buffers with `Chunks.instance_buffer`, in exactly the order the old `build()` used, so every
  chunk holds the very instances in the very slots (held by a test: the file's plan equals a
  fresh plan from the packed coast and from the plain coast).
- `world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()` like Flora's. The
  plan is remade when the config, `BeachGen.all()` or the coast it came from is another object
  (`_now()` reads `CoastPack._world` or `CoastDress._parts` without rolling anything).
  `plan_fits` checks every layer is a whole `Chunks.plan_ok` plan and that parts are there
  exactly when the world has beaches.
- `build()` draws from the plan: same node names, positions, ranges (`Chunks.set_range` with
  BeachProps' own `RANGES` and `CHUNK`), shadows and materials as before. BeachProps keeps its
  own chunk size and ranges, so it does not use `Chunks.build_planned` (that reads the shared
  `Chunks` tables).
- `WorldCache`: `beach_chunks` in the snapshot, `beach_read` under the solids key (WorldSolids
  reaches BeachProps), planned in `roll()` and in `warm()`'s write-back. A file without it, or a
  broken one, is still a good island: planned fresh and written back once.
- This changes `solids_id` (BeachProps is in WorldSolids' reach), so every player's next landing
  rebuilds the solids and chunk plans once (about a second); the island is kept.

**Result** (seed 1126, 3 km, v4, this 4-core box, unbaked id): `BeachProps.build` 46 to 48 ms
on main against 3.4 to 5.1 ms with the plan. `WorldCache.warm` was about 1.0 s on both on this
box (it is noisy here, and the id isn't baked), so the extra 1 to 2 MB in the file didn't show.

**Held by** two new `test_client_world_cache` tests: the plan comes back from the file and equals
fresh plans from the packed and the plain coast, counts every beach and coast part once, and
`build()` puts a chunk per key at its centre with the old shadows; a file with none, a broken
one or an empty one keeps the island, plans fresh (the same) and writes back once.

**Next self:** per the backlog item, time `WorldCache.warm` (about 150 ms with a baked id) and
`Motes.build` (about 25 ms) with `tools/time_return_landing.gd` and cut the biggest.

## 2026-12-16 — motes-pool

Client backlog, the follow-up from ws/builder/beach-chunks: "time `WorldCache.warm` and
`Motes.build` with `tools/time_return_landing.gd` and cut the biggest". Builder run, 2026-12-16
13:07 Chicago.

**What a player feels:** the island is there a little sooner when you come back to it. Small on
its own (about 35 ms), but every draw step under 20 ms now except the terrain and the three
40 to 60 ms scatter layers.

**Timed first** (seed 1126, 3 km, v4, this 4-core box, two runs each, return landing):
- `WorldCache.warm` with the id baked (I baked it locally with `WorldCache.bake()` and removed
  the file after): `read_data` 170 to 176 ms (zstd decode and `bytes_to_var`), `install` 63 ms.
  The tool's "WorldCache.warm" line (1.0 to 1.35 s) is nearly all the source hash, which a
  release reads baked.
- `TerrainStream.make` 200 to 340 ms: **the biggest step of the draw**, and not named by any item
  yet. Roughly half is `Terrain.height` (IslandGen noise, about 23 us a point) and half
  `Palette.ground_at` per triangle, plus SurfaceTool. See next self.
- `Motes.build` 47 to 53 ms; `WorldSolids.all` 140 ms.
- **The tool lied about WorldSolids:** it called `WorldSolids.all()`, which makes all 25,000
  solids into Dictionaries from the packed file. The client never does that on a return landing
  (`WorldBuilder.build` calls `ensure()`, and `warm()` only calls `all()` when the file was old).
  The tool now times `ensure()` (0.0 ms). So a return landing's draw was really about 140 ms
  shorter than the tool said.

**What changed:**
- `Motes.pool(anchors, scale)` rolls the pool into a `PackedVector3Array` of origins and a
  `PackedColorArray` of customs, with the same seeds and the same rolls in the same order (one
  `RandomNumberGenerator`, reseeded per anchor: setting `seed` resets the PCG state, so each
  anchor's sequence is the one a fresh generator gave). `layout()` is now a Dictionary view of
  `pool()`, so tests and the shader maths keep one source.
- `Motes.buffer()` packs them into the MultiMesh buffer (identity basis, origin, custom) and
  `build()` sets it in one go instead of `set_instance_transform` + `set_instance_custom_data`
  per mote (about 10,800 motes at High's pool size, two RenderingServer calls each).
- Motes is not in the island file's key (the landing after this still read the file), so nobody's
  island rolls again.

**Result:** `Motes.build` 47 to 53 ms on main, 14.7 to 14.9 ms with the pool (`build(anchors)`
alone 41 to 9 ms; `anchors()` 5 ms and `layout`-equivalent rolls about 9 ms are what's left).
Draw total in the tool 625 to 777 ms before (with the false 140 ms), about 400 ms after.

**Held by** `test_client_motes_pool`: the old `layout()` is kept in the test as the reference and
`layout()` and `pool()` match it exactly at three motes scales, with an old ember ash added for
the tall plume; the buffer puts an identity basis at each origin and the custom after it;
`build()` draws the whole High pool with custom data, and keeps the customs and ids metas
`set_dark()` reads. The 2538 unit tests are green (the two `test_client_world_cache` checks that
failed on my first full run did so only because my locally baked id file was there; they pass
without it).

**Next self:** the terrain is the step to cut now (200 to 340 ms). Ideas, cheapest first: the
near chunks' heights from a coarse grid the file already could hold is too big to roll (about 13
s for the whole island), so instead keep the heights `TerrainStream` already worked out around
where you logged out (the `shared` Dictionary of `make()`) in the island file on quit, or cache
`Palette.ground_at` per chunk. Either one needs its own key care: `Terrain.height` and `palette.gd`
are in the rolls key already, so heights in the file stay right.

## 2026-12-16 — terrain-start

Client backlog, the follow-up from ws/builder/motes-pool: "the terrain's first chunks on a return
landing: `TerrainStream.make` is now the biggest draw step (200 to 340 ms)". Builder run,
2026-12-16 10:07 Chicago (extra run).

**What a player feels:** the island is there about a fifth of a second sooner when you come back
to it. With the motes, beaches and solids already cut, the draw of a return landing on seed
1126's 3 km v4 island went from about 400 ms to about 190 ms on this box.

**Choice.** My last note offered two ideas: keep the heights round where you logged out, or
cache `Palette.ground_at` per chunk. Measured first: `make()` only ever builds round
`WorldGen.spawn_point()` (WorldBuilder calls it with no start), 19 chunks on that island, and
wrapping 19 finished chunks' arrays in meshes is 1.4 ms. So the simplest thing that is bit for
bit the same is to keep the **finished surface arrays** (vertex, normal, colour; 61.5 KB a chunk,
1.17 MB plain, 413 KB zstd) rather than heights or colours and rebuild the rest: no new maths to
keep in step with `TerrainMesh`, and nothing left to work out. Decoding the piece costs about
1.5 ms of `read_data`.

**What changed:**
- `TerrainStream.world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()`, the
  same shape as the other chunk plans: `{config, cells, arrays}`, worked out together sharing
  edge heights exactly as `make()` does. `plan_fits` checks the config, that the cells are the
  ones `make()` would build first now, and that each chunk has whole vertex, normal and colour
  arrays. A world built whole (Ashgrove) plans no cells.
- `make()` with no start and a plan that fits wraps the plan's arrays; any start given, or no
  plan, works them out as before.
- `WorldCache`: `terrain_start` in the snapshot, `terrain_read` read under `solids_read`
  (`SOLIDS_ROOTS` reaches `TerrainStream` and `TerrainMesh` through `WorldBuilder`, checked),
  rolled in `roll()` (so a first landing's `make()` reuses it, no double cost) and added to the
  write-back-once list. **The key doesn't change:** nobody's island rolls again; a file from
  before gets the piece added once, like the beaches' chunks did.

**Timed** (`tools/time_return_landing.gd`, GV=4, seed 1126, 3 km, three runs): `TerrainStream.make`
14.3 to 14.9 ms (was 185 to 235 ms here, 200 to 340 ms in my last note); draw total 188 to 198 ms.
The 14 ms left is the spawn point, `_start_cells`' check and the material.

**Held by** `test_client_terrain_start` (the plan is each chunk's own build bit for bit; `make()`
from the plan builds the same chunks in the same order, under a quarter of the time; a plan for
another world, other chunks, a short or broken chunk is refused; Ashgrove plans nothing) and two
new `test_client_world_cache` tests (the chunks come back from the file and equal a fresh plan;
a file without them, or with a broken one, keeps the island and adds them once).

**Next self:** the biggest step of a return landing is now the file read itself (`read_data`
about 130 ms, `install` 63 ms). Also unchecked: a return landing far from the spawn. `make()`
builds round the spawn, not round you, so the ground under a player who logged out inland
comes from the streaming thread; the shore cover probably hides it, but look on the real client
(follow-up in the backlog note).

## 2026-12-17 — roll-polish

The owner: "The dodge roll still needs polish." (Following PRs 678 and 683, which slowed it and made the medium dodge a real roll.) The roll was rendered frame by frame (anim_strips, side and three-quarter views) and three things read as janky:

1. **Head-down stall and pop.** The turn was a smoothstep over the dash, so it crawled through its last quarter while the body was still a tight ball. Upright, that ball is a squat with the head in the knees, held for about four frames, then it snapped into the kneel. Now `AvatarClips.roll_turn` follows the dash's own ease-out (half `Dodge.eased`, half smoothstep, so it still tips over from standing) and finishes exactly as the dash ends. `roll_open` blends the ball into the kneel over the last fifth of the turn (`ROLL_OPEN_FROM` 0.8), so the legs come round under you and you land on your feet. Ground contact (`lowest_point`) holds through the opening and fades over 0.06 s after the dash. 0.68 was tried first: the forward roll then landed sitting on its backside, so the opening moved later.
2. **Gliding half-crouched.** If you held a direction, the recovery (kneel to stand) still played to the end while you ran off. `AvatarAnimator` now leaves the dodge for `move` once the dash has been over `DODGE_BREAK_AFTER` (0.1 s) and the body is going over `DODGE_BREAK` (1.2 m/s), the same as getting up. The 0.1 s lets the dash's own speed fade out of `speed`, so a standing roll still plays out (tested).
3. **Eaten presses.** A dodge pressed during the last one's recovery was dropped. Now a press in the last `Dodge.BUFFER` (0.25 s) is held, and fires `BUFFER_MARGIN` (one tick) after the client's busy window ends, so it reaches a server whose dash started on the first press's arrival after that dash is over too. It heads where the keys point when it fires. Client only: no protocol change.

Not done: a camera dip on the roll, and the hop (heavy) is untouched apart from the break-out. Snapshots of the before and after are in the PR.

## 2026-12-17 — roll-arc

The owner: "get the dodge roll as close to arc raiders as possible." This builds on the same day's roll polish (the turn follows the ground and the ball opens onto the feet).

**What we know about theirs** (public guides and the community wiki; no numbers are published): you roll in the direction you hold. A roll out of a sprint is "faster & longer" and costs more. Low stamina "can drastically slow" the roll. Rolling pauses a reload. Roll speed depends on your movement speed.

**What shipped**
- `AvatarClips._dodge_roll`: the body turns into the roll. Any heading within `ROLL_BACK_FROM` (135°) of ahead is a forward shoulder roll: the hips yaw onto the line during the dip (`Hips.y`, euler YXZ, so the somersault pitch happens in the turned frame) and yaw back over the first half of the recovery. Straight back stays a back roll. The ball-middle root correction now uses the yawed middle.
- `Dodge.carry(move, yaw)` and `Dodge.start(..., carry)`: up to `RUN_CARRY` (0.3) more distance in the same dash seconds, from the share of the held move that already points along the roll. The server uses `s.move`, the client uses `_ramped_move` (what it sent), and the bot test's client_dodge uses `bot.move` capped for facing. Seconds are unchanged, so `kind_of_seconds` still tells watchers which body to play. A standing roll is unchanged, so the grab-clearing tests stand.
- `ActionCamera.rolling` and `ROLL_FOLLOW_RATE` (10 against 16): the pivot trails a roll by about 0.4 m and settles back on the body.

**Not done:** their low-stamina slow roll (it would break "every dodge clears a grab"; our winded rule covers it), a separate sprint roll (no sprint key), and reload pausing (we have no reloads).

## 2026-12-17 — file-pieces

Client backlog, the follow-up from ws/builder/terrain-start: "the island file's read is now the
biggest step of a return landing (`read_data` about 130 ms, `install` about 63 ms) ... find the
biggest pieces of the snapshot by size and decode time before choosing". Builder run,
2026-12-17 13:07 Chicago.

**What a player feels:** the island is back about 75 ms sooner on a return landing on a
four-core machine, more on a bigger one. Small on its own, but the return landing's read is
now about half what it was.

**Measured first** (seed 1126, 3 km, v4, this 4-core box, with a baked id so the scripts' hash
isn't counted): file read 7 ms, zstd 43 ms (15.5 MB to 38.5 MB), `bytes_to_var` 60 ms,
`install` 43 ms (the 63 ms in my last note included a `solids_id()` hash: running from source,
`install` hashes the solids' scripts again, about 0.45 s; a release reads it baked). Decode
time by piece: `props` 15 ms, `flora` 8, `node_spots` 8 (the three Arrays of Dictionaries,
only 2.1 MB together), then `layout` 5, `node_layout`, `flora_chunks`, `node_chunks` 3.5 each,
the rest under 2.5.

**What I tried and dropped.** Packing `props`, `flora` and `node_spots` into flat arrays like
the coast: every reader wants them as Arrays of Dictionaries (`ForestScatter._cache` and the
`is_same` checks in the chunk plans, `ResourceNodes` rolls from the node spots on every
landing), so they would be unpacked in GDScript on every landing, which costs about what
`bytes_to_var` does now. Starting the read behind the login screen would take the whole read off
the landing, but needs a call in `client.gd`, and both open owner PRs (#667, #700) change that
file; filed as a follow-up.

**Choice:** a zstd frame a piece. `write_data` writes `ZWC2`, a piece count, then each piece's
name, plain size, packed size and frame, compressed side by side; `read_data` decompresses and
decodes every piece on `WorkerThreadPool` and puts the Dictionary back together on the calling
thread. Each worker writes only its own holder Array, and only plain data crosses threads. The
pieces go Arrays of Dictionaries first, then biggest first, so the slow ones start first and
the short ones fill in round them. `FORMAT` and the key are unchanged: a player's island is never
rolled again. A `ZWC1` (one frame, 2026-12-15) or Godot compressed file sets `read_old`, is
read as before and written back in pieces once by `warm()`. One core (or one piece) runs the
same work in a loop.

**Timed** (`/tmp` script, same snapshot both ways, five runs): one frame 140 to 163 ms, in
pieces 72 to 77 ms; the file is the same size (15.52 vs 15.54 MB). `tools/time_return_landing.gd`
GV=4: `WorldCache.warm` 769 ms to about 690 ms (both include about 0.6 s of source hashing a
release doesn't do). Writing in pieces: about 110 ms.

**Held by** `test_client_world_cache`: the file is written in pieces and every piece reads back
exactly (and prints old wrapping / one frame / pieces timings, asserting only against the old
wrapping: a 2-core CI runner can't show the side-by-side gain reliably); the pieces go Arrays
first then biggest first; a one-frame file keeps the island and is rewritten once; a cut-short,
oversized count, empty, trailing-junk, oversized name or short frame file reads as nothing.

**Next self:** the read can't spread further than its slowest piece (`props`, about 15 ms) on
many cores. The bigger win left is to start the read behind the login screen (follow-up), once
`client.gd` is free. `install`'s 43 ms is next after that.

## 2026-12-17 — install-steps

Client backlog, Basics 3, "`install`'s biggest step (follow-up from #702): `NodeProps.set_world_plan`
is about 19 ms of `install`'s 43 ... Measure what `plan_fits` itself costs before cutting."
Builder run, 2026-12-17 17:07 Chicago.

**What a player feels:** a return landing is about 30 ms quicker on this 4-core box (more on a
slow laptop): the camera's solids and the forest's plan are taken from the island file in a
fraction of the time. Small, but it is the biggest piece of `install` left, and it is free.

**Measured first, and the item's guess was wrong.** A fresh process per run, each of `install`'s
steps timed once in its order (`/tmp` script, seed 1126, 3 km, v4, a file written by
`tools/time_return_landing.gd`): `NodeProps.set_world_plan` 0.5 ms (its `plan_fits` 0.15 ms once
warm). The 19 ms in my last note must have counted something else on the first call (the node
layout being unpacked then, or the solids' script compile). The real order was:
`WorldSolids.set_packed` 27 to 33 ms, `WorldBuilder.set_scatter_world_plan` 7.5, `node_layout`
6, `Flora.set_world_plan` 3.5 to 4.3, `MoveSolids` 3, `RuinKit` 2.5, the rest under 1 ms each.

**What shipped**
- `WorldSolids._fits` (14 ms to 3 ms): the per-solid loop read `p.kind[i]`, `p.source[i]`,
  `p.kinds.size()` through the Dictionary every step. Now `_ascending` walks `col_at` and
  `grid_at` through typed locals, and `_within` checks `kind`, `source` and `grid_ids` by the
  first and last of a sorted copy (sorted in the engine). Same verdict for every case; the
  broken-list test gained five cases (runs out of order, an index below zero or past the end at
  the other end of the list).
- `WorldSolids.set_packed` no longer cuts an Array a grid cell (7,247 slices, about 6 ms): a
  packed cell keeps its number, `near()` slices that cell's run of `grid_ids` when the camera asks.
  `set_all` and `_build` still file Arrays; `near()` reads either. `_clear` forgets the runs.
- `WorldBuilder.scatter_counts` (7 ms to 3 ms on 9,000 items): plain int counters, one
  Dictionary read an item, instead of a `match` adding into a Dictionary.
- Totals: `set_packed` 27 to 33 ms down to 5 to 6 ms. Every `install` step summed, first call,
  two fresh runs each: before 48 and 59 ms, after 23 and 26 ms. About half of `install` gone.

**Not done:** `node_layout`'s 6 ms and Flora's 4 ms (follow-up in the backlog note).
`near()` now does one `slice` a cell for a packed grid: a few small allocations a camera query,
the same as the old Arrays cost to read; no change you can measure.

**Next self:** the island file's read behind the login screen is still the biggest return
landing win, and still waits on `client.gd` (owner PRs #667 and #700 both change it).

## 2026-12-17 — road-dressing-plan

Client backlog, Basics 3, "`install`'s next steps (measured 2026-12-17, seed 1126 v4, first call):
`NodeLayoutPack.packed_ok` plus `set_world_layout` about 6 ms, `Flora.set_world_plan` about 4 ms,
`MoveSolids` and `RuinKit` about 3 ms each. Measure each check's loop before cutting."
Builder run, 2026-12-17 (the 17:07 Chicago extra run's slot; ran after the last note).

**What a player feels:** on a v4 island (live from the 7 January wipe) a return landing no longer
walks every king's road again to place its milestones and crosses: about 35 ms off, on this
4-core box. Small, free, and the same shape as every other plan in the file.

**Measured first.** Fresh processes, seed 1126, 3 km, v4, a file from `tools/time_return_landing.gd`:
- `install` with every step timed in place (a local copy with prints, not shipped): node layout's
  `packed_ok` 5 to 7 ms, `WorldSolids.set_packed` about 5, `set_scatter_world_plan` 4 to 5,
  `Flora.set_world_plan` 3.5 to 4.3, `MoveSolids` 3.5 to 4, `RuinKit` 2 to 3, the rest under 1.
  Careful: running from source, `install`'s `solids_id()` and `path()`'s `key()` hash the
  sources again on every call (about 190 ms each here); a release reads them baked. Time the
  steps, not `install` or `read_data` whole, or you'll chase the hash.
- Inside `NodeLayoutPack.packed_ok`: the sort of a copy of 79,321 part indices is 4 of its 5 ms;
  the 18 `count()` passes 1.3 ms. A GDScript min/max loop was 2.5 ms and `Array(idx).max()/min()`
  3.2 ms, so neither beats the sort by enough to be worth it. Left; follow-up in the backlog note.
- Inside `Flora.plan_fits`: about 3,600 chunks over 15 layers, two type-checking passes each
  (`Chunks.plan_ok`, then the ranks); about 1 microsecond a chunk. No cheap C++ path for
  "every element is a Vector2i / PackedFloat32Array" on Godot 4.3 that doesn't log an error.
- The read itself (`_read_pieces` alone, no hashing): about 60 ms, the Arrays of Dictionaries
  (`props` 22 ms, `flora` 17, `node_spots` 16 to decode) setting the floor on 4 cores.
- The draw after it: `Flora.build` 44 ms, `_props` 40, **`RoadDressing.build` 36**, `NodeProps.build`
  16, `Motes.build` 11. Of those, only the road dressing was still rolled from nothing every
  landing (`spots()` 39 ms of height, river, road and node lookups along every road; 62 spots).

**What shipped**
- `RoadDressing.plan()` / `world_plan()` / `set_world_plan()` / `plan_fits()` / `reset_world_plan()`
  and `layout()`, the same as `CountryDressing`'s: `{spots, layers: {layer: Chunks.plan}}`;
  `build()` draws `Chunks.build_planned` from it (the old `Chunks.build` was that already, so the
  draw is identical; the test checks buffer for buffer). `LAYERS` names the four road layers.
- `WorldCache`: a `road_chunks` piece, `roads_read`, planned in `roll()` and in `warm()`'s
  write-back. No FORMAT bump: an older file has no `road_chunks`, so it is planned once and
  written back (tested). `solids_id` already hashes `road_dressing.gd` (WorldBuilder reaches it).
- `RoadDressing.build` on a return landing: 36 ms to 1.2 to 1.7 ms. Draw totals 187/204 ms
  before, 191/182 after (noisy; the step itself is the clean number).
- `tests/unit/test_client_road_chunks.gd`: the plan draws what the old build drew, v3 plans
  nothing, a broken plan is never taken, the file gives it back and an older file adds it once.

**Why not the item as written:** every `install` step left is a few milliseconds of GDScript type
checks over data the file's key already vouches for; I found no cut that kept the checks honest
and saved more than a millisecond or two. The road dressing was a bigger, plain win on the same
landing, so I took it and wrote the measured `install` numbers down for whoever comes next.

**Next self:** the island file's read behind the login screen is still the biggest return-landing
win and still waits on `client.gd` (owner PRs #667 and #700). After that, the draw's
`Flora.build` and `_props` (about 40 ms each) are the biggest left.

## 2026-12-17 — spear-thrust

Owner playtest, 2026-12-17 (project thread): "I crafted a spear and it's in my hand but I
don't use it." Not a backlog item; a bug fix.

**The bug.** The server swung the spear fine (reach 2.7/3.0 m, damage, all of it), but the
body never used it: `AvatarClips.swing` had only the bare-hand clips. A tap played the "light"
jab, which punches with the **left** arm, while the spear sat in the right hand; a hold played
the haymaker, which swung the 1.9 m shaft round like a club with the point at the sky. So it
looked like you weren't using the spear at all.

**What shipped**
- `AvatarClips.clip_for(kind, weapon)`: a spear plays "thrust" on a tap and "lunge" on a hold;
  a bow "shoot" (moved here from `client.swing_clip`); everything else as before.
  `client.swing_clip` still turns a heavy at a grounded Zombai into "finish" for every weapon.
- `AvatarClips.spear(heavy, ...)` and `spear_ready()`: side-on ready stance (chest turned right,
  left shoulder and foot forward), the right hand draws back past the hip in the windup, then
  snaps the shaft straight out as the chest turns into it. The lunge turns and sinks further
  and steps the lead foot longer. Same keyframe shape as the other swings (ready, draw, drive,
  follow, ready), so hit-stop, cancel and the upper-body layer over a run all just work.
- The wince treats "lunge" as heavy.
- `anim_strips.gd` has `spear_light` and `spear_heavy` (stone spear in hand, the real
  `Weapons` timings). Before/after strips: project files `animation/spear-thrust/`.

**What tripped me (notes to self)**
- The shaft runs at right angles to the fist (`HeldItems.GRIP` turns item +Y onto the hand's
  +Z), so a straight arm holds the spear pointing **up**. The wrist ("hand", +X flexes the point
  down) has to fold about 1.0 to 1.2 to bring it level. Rule of thumb that the test checks:
  upper arm x + elbow + hand + spine x + chest x near 0 keeps the point level.
- Spine/Chest **+y turns the chest left** (right shoulder forward). My first pass had every
  turn backwards: the windup pointed the spear across the body to the left.
- The left hand doesn't quite sit on the shaft; at play distance it reads, but a real
  two-handed grip would need an IK-ish solve for the left arm. Not worth it yet.

**Follow-ups**
- A club or an axe on a tap still plays the left-fist jab, the same bug in a milder form:
  give one-handed weapons a right-hand forehand for "light".
- A spear's "finish" is still the overhead chop; a downward stab would read better.

## 2026-12-17 — roll-flow

The owner, after #698 and #701: "The combat roll still feels off really look at arc raiders and copy it." Taken, as before, as a feel reference only (inspired by, never copied): no assets, animation or numbers of theirs. Public sources still publish no numbers (wiki, guides: the roll goes the way you hold, a sprint roll is longer and faster, no invulnerability, you can sprint straight out of it). What their roll does that ours didn't: it carries its speed to the end and you are running again the moment it ends.

**What we found, filming our own (anim_strips, new `roll_med` and `roll_run` clips that now move the body by the real dash curve):**
- The dash eased out to zero (`Dodge.eased`), so a roll braked to a dead stop and the run then lurched back in: 11 m/s at the push, 0 at the landing, 6 m/s a frame later.
- After the dash the get-up rose fast to standing (an "out" ease) and the run only took over 0.1 s after the dash, with a 0.25 s cross-fade from that upright pose: about a quarter second of standing bolt upright between the roll and the stride.
- The body went from standing to head-on-the-turf in 0.07 s, and a side roll's hips turned 90 degrees in 0.1 s.

**What shipped**
- `Dodge.eased(share, exit)`: the speed falls in a straight line from (2 - exit) to exit times the average. Rolls (light, medium) use `EXIT_SPEED` 0.6; the heavy hop keeps 0 (it lands and stops, braced). Same distance, same seconds, so `kind_of_seconds` and every distance test stand. `eased` returns exactly 1 at the end (floating rounding left `done` at 0.9999999 and the dash never finished; a unit test caught it).
- Every kind still clears a raised grab: new test checks each is past `GRAB_REACH - GRAB_START` half way through its dash, and the late-dodge server tests pass.
- `AvatarClips._dodge_roll`: `ROLL_DIVE` 0.12 s (was 0.07) with a longer, lower dip; the hips' turn onto the line follows the dive; the body is set on the turf through the dive too; after the dash it rises through a low forward lean (`rise`) before standing.
- `AvatarAnimator`: a run that breaks the roll off cross-fades in `DODGE_BREAK_FADE` 0.16 s; `DODGE_BREAK_AFTER` 0.15 s (a roll now lands still moving, so the dash's speed takes a little longer to fade from `speed` before a standing roll can be told from running on).

**Tried and dropped:** handing the roll's exit speed to the client's eased move (`Momentum`) so a standing roll slid on a step. It made a standing roll break into a stumbling gait instead of its crouch; the crouch soaks the speed up better.

**Not done:** a camera change (the #701 trail stays; with the flatter speed curve it no longer rubber-bands as hard), a separate sprint roll (still no sprint key).

## 2026-12-17 — chunk-build-lean

Item: "Basics 3, the draw's biggest steps on a return landing" (follow-up from #705): measure
inside `Flora.build`, `WorldBuilder._props`, `NodeProps.build` and `Motes.build` before cutting.

**Measured first** (headless, seed 1126, 3 km, v4, a file from `tools/time_return_landing.gd`,
builds repeated in one process so first-call costs are out):
- All of `Flora.build` (3,565 chunks), `_props` and `NodeProps.build` (840 chunks) is making
  MultiMesh nodes from the kept plans; no plain GDScript loop over instances is left in them.
- A micro test of 3,000 chunks: `MultiMeshInstance3D.new()` plus setting its multimesh about
  2.5 µs, the `"c%d_%d"` name 1.2, the material 0.9, `MultiMesh.new()` 0.6, the buffer 0.4.
  The same loop written out with no per-chunk GDScript calls (`centre`, `set_range`,
  `cut_for`, `_multimesh_of`, `NO_SHADOW.has`) was 24 ms against 37 for the flora's layers.
- The first build of the landing also pays one-off material and SurfaceTex work (about 20 ms,
  whichever build comes first: `_props` in the client's order). The login screen's Ashgrove
  already makes those on the real client, so not chased.
- Flora's thinned layers looked every chunk up again by a formatted name to hang its ranks
  (about 2,000 `get_node_or_null` a landing), and `apply_density` set every chunk's
  `visible_instance_count` to the -1 it already was.

**What shipped**
- `Chunks.build_planned`: the layer's cut, chunk side and shadow flag worked out once; the
  MultiMesh, name (`String.num_int64`, same text) and range meta written out in the loop.
  `Chunks.set_cut` (set_range with the cut known) and `Chunks.chunk_name(k)` added.
- `NodeProps._from_plan`: the same, and `layer_material(l)` once a layer instead of once a chunk
  (it also set the veins' `vein_energy` on every chunk).
- `BeachProps`: the cut once a layer, `chunk_name`.
- `Flora.build`: ranks by child order (`build_planned` adds a chunk a key, in key order);
  `apply_density` skips a set that changes nothing.
- Repeated builds: `Flora.build` 33 to 22 ms, `NodeProps.build` 16 to 11-12 ms. The landing
  tool's draw total, two runs each (noisy box): 223 and 184 ms before, 150 and 166 after.
- Test: `test_world_chunks` checks names, centres, cuts, range meta and shadows for a shadowed
  and an unshadowed layer, and that each flower chunk holds its own ranks.

**Mind:** `chunks.gd`, `flora.gd`, `node_props.gd` and `beach_props.gd` are in `solids_id`'s roots
(not the island's roll key), so the camera solids in a player's island file are built once more
on their next landing and written back. No island re-roll.

**Next self:** what is left of these builds is the engine making nodes (about 7 µs a chunk
headless; more on a real GPU, where each MultiMesh buffer is uploaded). Fewer chunks (bigger
flower chunks) would cut it, but that changes the draw distances' look and the file's plans: only
with a smoke shot. `Motes.build` (about 12 ms, rolling every spark from the nodes) is the next
plain-GDScript step: keep its pool in the island file like the road dressing, or roll it on a
worker thread at build and wait for it at dusk.

## 2026-12-18 — whole-fingers

Owner, 2026-12-18 (project thread): "our characters still look like shit kind of the fingers
and all. Why cant i get a beautiful looking fully polished model". Not a backlog item; a fix.

**Why the fingers were broken.** `RealBody` meshes every part from a signed distance field
with surface nets. The hands sample at 0.0095 x FINE_SCALE 1.25, about 1.2 cm, and a finger's
radius is about 0.9 cm, so a finger is 1.5 cells across. Below about 2 cells the grid can't
hold a round tube: fingers came out as broken stubs and thin spikes, and the 1 mm gaps between
them filled in as webbing. Close-up renders before and after: project files
`art-direction/whole-fingers/`.

**What shipped**
- `RealSculpt.tube(pts, rad, up, flat, around, sub, buried)`: a Catmull-Rom tube through
  joints, elliptical rings carried down the path without twisting, a rounded cap, open at the
  start, triangles wound like `mesh()`, and a per-vertex `nail` weight (back of the last
  segment's tip). `RealSculpt.merge` joins two meshes (keeps `nail`).
- `RealBody._digits(x, fist)` is now the single source of the finger and thumb joints, used by
  the distance field (`_digit_ops`: the far body, the fist and every vertex's AO probes) and
  by the near tubes (`_digit_tubes`). The thumb's first bone stays in the field as the ball of
  the thumb (`_thumb_root`); as a tube it read as a sausage off the wrist.
- The `hands` part has a `palm` field (no digits); at LOD 0 `part_arrays` meshes the palm at
  `PALM_SCALE` 1.2 times coarser and merges the tubes. Nails: paler and pinker multiplier,
  a Zombai's yellowed (`Palette.REAL_NAIL_*`).
- Thumb radii now taper 12.2 to 9.2 mm (were 11.5/10.5 per segment); relaxed finger curl
  0.28/0.5/0.5 (was 0.25/0.4/0.45) so they don't read as straight sticks.

**Cost.** Open hand pair 2,152 to 2,776 triangles (10 around, 2 rings a segment, one ring
for the buried segment). Default look 24,176 to 24,800 near; the busiest looks stay under
`MAX_TRIS` 30,000 (they were 30,128 and 30,276 before the palm went coarser and the buried
segment lost its middle ring).

**What didn't work**
- Tubes for the fist too: at curls of 1.5 rad a joint the rings fold through each other and
  showed as torn shards. The fist keeps its field fingers and its painted creases.

**Notes to self**
- Next for "fully polished": the face (lumpy cheeks, mouth) has the same grid limit at 8.5 mm;
  the same trick (explicit lids, lips, nose wings as their own meshes) would help most.
- The nail is a vertex tint (10 vertices round a finger), so it reads as a soft pale patch,
  not a crisp plate; a crisp one would need the shader to know which digit a pixel is on.

## 2026-12-18 — motes-at-dusk

Item: client follow-up from #710, "`Motes.build`'s pool (about 12 ms every landing)": keep it in
the island's file, or roll it on a worker thread and take it when the motes first show.

**Measured first** (headless, seed 1126, 3 km, v4, from the file, repeated in one process):
`Motes.anchors()` 4.7 ms (a pass over 4,093 nodes for 1,195 ashes), `pool()` 5.5 ms (11,000
sparks), `buffer()` 2.1 ms; `build()` 11 to 17 ms in all. The login's `set_dark` for every node
(client `_on_nodes_depleted` calls `NodeProps.set_depleted` on all of them) 3.8 ms.

**Picked: roll at the first dusk** rather than in the island's file or on a thread.
- The file would add 11,000 x 16 floats (about 700 KB) to every island file for something a
  daytime player never sees, and changes the file's format.
- A worker thread: on Godot 4.3 GDScript calls contend across threads (world devlog,
  "threads don't pay on Godot 4.3"), and a task the node never waited for (a player who logs
  off within the roll) is a leak to look after. Not worth it for 12 ms.
- Lazy is simple and the sparks are hidden by day anyway (`apply()` hides them below 0.01).

**What shipped**
- `Motes.build()` makes the empty node (material, mesh, meta). With no anchor list it keeps a
  reference to `ResourceNodes.all()` (no copy) so `set_dark` can tell an ash from a pine by id
  before the roll; with a test's own anchors it keeps their ids map as before.
- `Motes.fill(mmi)` rolls the pool once and draws every plume put out before it as size 0
  (`Motes.drawn()`, pure, tested); `customs` stays the live look for regrowth. `apply()` calls it
  when the motes turn on, so a night landing still rolls in `WorldBuilder.build` (via
  `dn.apply`), the same cost as before.
- `set_dark` before the roll only records the state.
- First try asked `ResourceNodes.get_by_id` per call: the login pass went 3.8 to 10.7 ms
  (`all()` compares `WorldGen.config()` every call). Keeping the list on the node: 5.8 ms.
- Daytime landing, sparks: build plus login pass about 15.6 ms before, 5.9 ms after. The first
  dusk pays about 12 ms once.
- Tests: `test_client_motes_at_dusk` (built empty, a day repaint rolls nothing, dusk rolls the
  same pool once, plumes put out by day come up dark, `drawn()` touches only those slots, a
  test's own anchors work before the roll). Three older tests read the pool after the first
  `apply`/`fill` now.

**Next self:** the first dusk's one-off 12 ms frame could be sliced over the evening if a trace
on a real client shows it; and the login pass could skip nodes whose state didn't change (in
`client.gd`, which the owner's open PRs #667 and #700 touch, so not here).

## 2026-12-19 — layout-check

# The node layout's check without the sort (ws/builder/layout-check)

Builder run, 2026-12-19 (07:07 Chicago). Item: client backlog, Basics 3, "`NodeLayoutPack.packed_ok`'s
index check" (follow-up from #705). Picked over the two other Basics 3 client items because those
need `client.gd`, which both of the owner's open PRs (#700, #667) change.

**What a player feels:** a return landing on a 3 km island is about 4 ms shorter. Small; it is one
of the measured `install` steps left (client note 2026-12-17).

**Measured** (seed 1126, 3 km, v4, 79,321 parts, a packed layout through `var_to_bytes` and back,
editor binary, five runs): `packed_ok` 4.8 to 5.0 ms on `main`, 0.76 to 0.81 ms now. What is left
is the 18 `PackedByteArray.count()` passes, one per layer.

**What changed:**
- `packed_ok` drops the sort of a copy of `part_index` for its smallest and biggest. It still checks
  every type and length, `starts` running forwards, and each layer's share of `part_layer` against
  its part count (so a layer number past `names` is still refused).
- `_make` (the one place a slot is built, on the first ask or in `unpack`) checks each part's index
  against its own layer's part count, which is stricter than before (the old check only bounded
  indices by the biggest layer, so a hand-broken index could sit past a small layer's end). A part
  that fails is left out of its slot with a `push_warning`, so nothing reads or draws past a
  layer's end; the rest of the node is kept.
- `NodeProps.chunk_plan` (only runs when the file's plan didn't fit) puts a part that no slot names
  in the chunk of its own position instead of failing on a null node position. It can only happen
  with a broken file.

**Why lazy and not refused:** a refused layout means rolling the parts again (about 0.4 s), and the
broken index the sort caught can only come from a hand-edited file: the zstd frame and its size
check stop a cut or garbled one first (client note 2026-12-16). Losing one part of one node in that
case beats paying 4 ms on every landing to catch it.

**Not tried:** a check that is both full and cheap. `Array(idx).min()/max()` (3.2 ms) and a GDScript
loop (2.5 ms) were measured on 2026-12-17 and don't beat the sort by enough; no packed array has a
native min/max.

**Note:** `node_layout_pack.gd` and `node_props.gd` are reached by `SOLIDS_ROOTS`, so a returning
player's client builds its drawing plans (solids, chunks, flora, scatter) once more after this update
and writes them back, as with any drawing change. The island itself (ROOTS) is not rolled again.

**Tests:** `test_world_node_layout_pack`: the two out-of-range breaks moved out of "never taken"
into a new test (index -1, 1 << 30 and exactly the layer's count: the file is taken, that part is
left out of its slot, the stump and the next node are whole, every part handed out is in range, and
the chunk plan from it is whole), plus a loose timing check (under 5 ms on the test island).
Full unit suite locally. No bot test: no server or protocol change.

## 2026-12-19 — login-nodes-pass

# Basics 3: the login's pass over every resource node (2026-12-19, ws/builder/login-nodes-pass)

**Item:** "the login's `set_dark` pass" (follow-up from #713). The client's `_on_nodes_depleted`
calls `NodeProps.set_depleted` for every node at login, live ones too.

**Call: no edit to `client.gd`.** Both of the owner's open PRs (#700, #667) change `client.gd`,
#700 a few lines from `_on_nodes_depleted`, so the fix lives in `game/procgen/` instead:
- `NodeProps.set_depleted`: the same state again is a no-op (still answers true). `build()`
  starts every node live with an empty "depleted" record, and every change of look goes through
  this function, so the record *is* the look. Live nodes at login now skip the part rewrites,
  `NodeFx.refresh` and `Motes.set_dark`. A node shaking or lit when told its own state again is
  left alone (before, the rewrite cut its shake short).
- `NodeLayoutPack.has` / `slot` on a packed layout (the island file's, every return landing):
  `ids.has(id)` / `ids.find(id)` were linear searches through ~4,000 ids, about 2.9 ms for the
  pass on their own. Node ids are their rows, so `_row` tries `ids[id] == id` first and only
  searches for anything else. `has` on a plain layout no longer makes a `{}` per ask.

**Measured** (headless, dummy renderer, seed 1126 v4 3 km, 4,093 nodes, all live, best of 3):
old pass about 250 ms (plain or packed layout), new about 3.6 ms. #713's "5.8 ms" was measured
differently (not repeated here); on the dummy renderer each old call's MultiMesh writes dominate.
What is left (~0.9 µs a node) is GDScript call overhead: two `get_meta`s and `has`.

**Tests:** `test_client_login_nodes_pass.gd` (the no-op leaves a marked part alone, a real
change still rewrites it, an earlier session's felled ash regrows while the pine stays a stump,
and the live pass is quicker than the old work, via `check_quicker`).

**Next self:** to drop the last ~3.6 ms, let `_on_nodes_depleted` call a batch
`NodeProps.set_all_depleted(root, dead)` that walks only `dead` and the old record (needs
`client.gd`: wait until the owner's #700 has landed).
