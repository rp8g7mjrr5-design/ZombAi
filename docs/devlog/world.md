# Devlog: world workstream

Newest entries at the bottom. Each run appends what it built, what didn't work, and notes to its next run.

## 2026-11-22: day and night sky
**Built.** `game/procgen/sky_clock.gd` (pure maths: day fraction, sun and moon direction, sky/fog/light colours keyed on sun height, star fade, phase name) and `game/procgen/day_night.gd` (a node WorldBuilder adds that repaints the world 4 times a second, plus a code-only sky shader with gradient, sun disk and glow, hashed twinkling stars, and a moon). The old `ProceduralSkyMaterial` is replaced because it can't draw stars or a moon.

**Decisions.**
- One day = 2400 s, from the roadmap. Fraction 0 is midnight, 0.25 sunrise, 0.5 noon.
- Clock source is local Unix time behind `DayNight.now_fraction()`. Every machine's Unix time is near-identical, so players already share the same sky before the server clock exists. Gameplay only has to call `DayNight.sync_to_server()` (request filed in their backlog).
- One DirectionalLight serves as sun by day and moon by night; its energy drops to 0 at the horizon on both sides so the swap is invisible. Moonlight is 0.22 energy with a blue tint and ambient never drops below 0.18, so night is moody but you can still see where you walk.
- Day keys keep the bible's late-afternoon palette (the old sky colours are the 0.30 key); dusk leans ember orange.
- `AIMMO_TIME_OF_DAY` env var pins time for screenshots and tests.

**Tested.** 37 unit tests (4 new, in `tests/unit/test_world_daynight.gd`) with Postgres, 8-bot 180 s websocket bot test passed, client smoke test passed at noon, dusk, and midnight; I looked at all three screenshots. No bot behaviour: the behaviour hook doesn't exist yet (asked qa).

**Didn't do / known.** No lamps yet (nothing to light). Noon sky is a touch pale near the horizon; tune if it reads washed out on a real GPU. Shadows at very low sun angles can get long; the 0.12 energy ramp hides the worst of it.

**Next run.** Biome variety (birch meadows, mossy boulders, wildflowers) is now top of the backlog.

## 2026-11-22: the sky reads the one shared clock
**Built.** `SkyClock` no longer keeps time. Its `DAY_LENGTH`, `day_fraction`, tilted sun path, and `phase_name` are gone; it now maps a day fraction onto `WorldClock` (via `seconds_for_fraction`) and only owns the colour/light keys and star fade. `DayNight` drops `clock_offset`/`sync_to_server` for `set_world_seconds(s)` (store the value and `Time.get_ticks_msec()`, extrapolate with `WorldClock.extrapolate`), `clear_sync()`, `is_synced()`, and `now_world_seconds()`. Before the first sync it uses `WorldClock.now_seconds()`, which has the server's epoch, so the sky no longer jumps when server time arrives (the old Unix-epoch clock ran exactly a quarter day behind WorldClock: midnight on one was sunrise on the other).

**Decisions.**
- The sun direction now comes straight from `WorldClock.sun_direction` (rises +x, 0.35 south lean) instead of my own 28° tilt / -35° azimuth path, because the director ruled one source of truth and gameplay will reason about sun position (night danger, lamps). Shadows point a little differently than yesterday; nothing else depends on it.
- Sky colours key on `WorldClock.sun_elevation` (sin of the angle), not on the light vector's y. Both are 0 at the horizon so dawn/dusk timing is unchanged; noon is a touch brighter at the top key.
- I deleted `SkyClock.phase_name` rather than keep a second set of phase boundaries. Use `WorldClock.phase`.
- The `AIMMO_TIME_OF_DAY` pin stays a fraction (0 midnight) so screenshot scripts keep working.
- The bot behaviour `world_day_night.gd` ships with this, since it is this feature's test: each bot feeds s2c_world_time into DayNight and checks sky time matches server time, never runs backwards, and samples sane colours.

**Tested.** 60 unit tests with Postgres (6 in `test_world_daynight.gd`, rewritten), 8-bot 180 s websocket bot test passed (every bot: 5 sky syncs, ~36 sky checks, 8/8 characters persisted), client smoke test passed; I looked at the world screenshot (live clock, afternoon).

**Known / not done.** The client doesn't call `set_world_seconds` yet (client owns that; request filed in `docs/workstreams/client.md`). Until it does, players see the local wall-clock sky, which matches the server to within clock skew.

**Next run.** Lamps and ember-ash glow at night, driven by `WorldClock.daylight`.

## 2026-11-22: avatars get arms and short legs
**Built.** Answered client's request first (requests before backlog). `AvatarBuilder.build` now adds `ArmL`, `ArmR`, `LegL`, `LegR` as bare `Node3D` pivots, direct children of the root, pivot at shoulder (y 1.04, x ±0.40) or hip (y 0.40, x ±0.14), meshes hanging below: sleeve capsule plus a skin-tone hand, trouser capsule plus a dark boot. The tunic capsule shrank (height 1.2 → 0.96, centre 0.6 → 0.78) so it sits on the legs instead of hiding them. The client's `WalkAnim` swings them with no client change. The name tag is still a direct child of the root.

**Decisions.**
- Left is +X: an avatar faces +Z, so its own left hand is on +X. `WalkAnim` swings ArmL and LegR together, which is the natural gait either way.
- Limbs take no draws from the appearance rng and the existing draw order is unchanged, so every saved character keeps their skin tone and hat (unit-tested by recomputing the old draws).
- Sleeves are the tunic darkened 12%; trousers are the tunic darkened and pulled halfway to a brown so they never clash; boots are one shared dark brown. Limbs use 6 radial segments (bible: 5 to 8).
- I split `build` into pure `parts(seed)` (every mesh as data) and `rig()` (root plus empty pivots). On the headless dummy renderer, freeing a MeshInstance3D with a primitive mesh, an ArrayMesh with a surface, or a Label3D each logs `Parameter "m" is null` (that's why `test_procgen::test_avatar_builds` skips headless). The pure halves let the unit tests and bots check the avatar shape headless with zero engine errors.

**Didn't work.** First try baked every primitive into an ArrayMesh to dodge the headless errors; ArrayMeshes log the same error when freed, so I reverted that.

**Tested.** 84 unit tests with Postgres (5 new in `tests/unit/test_world_avatar.gd`), 8-bot 180 s websocket bot test passed (new behaviour `world_avatar_limbs.gd`: each bot lays out every joining player's real avatar and walks a rig, ~20 avatars and 7 looks per bot, 8/8 characters persisted), client smoke test passed at midday; I looked at the screenshot and the arms, hands, and boots read clearly.

**Known / not done.** No elbows or knees; the limbs are stiff pendulums. Hands don't hold anything yet (tools come with gathering).

**Next run.** Lamps and ember-ash glow at night, driven by `WorldClock.daylight`.

## 2026-11-22: resource-node props
**Built.** Answered gameplay's request (requests before backlog). New `game/procgen/node_props.gd`: `NodeProps.parts(node, depleted)` lays out one node's prop as pure data, `layout(nodes)` packs both looks of every node into six MultiMesh layers with a per-node slot table, `build()` makes the `ResourceNodes` node that `WorldBuilder` adds, and `set_depleted(root, id, on)` swaps a node's look by showing/hiding its instances (collapsed basis), so nothing is created or freed in play. `Props.scatter` now skips decorative trees and rocks within 3 m of a node.

**Looks.** Ember ash: thick trunk, big crown plus a smaller lifted crown, brighter orange than decoration. Pine: four tiers, slightly brighter green. Stone outcrop: a big 2 m boulder, two side chunks and a pale quartz seam on top. Ember-sap seep: a ring of dark stones around a glowing (emissive, shadowless) pool with three glowing shards. Depleted: stumps with a pale cut face, low rubble, a dried dark seep with the rim stones left.

**Decisions.**
- Node props are drawn from `ResourceNodes.all()` exactly (pos/rot/scale), never placed by world, so the server and the picture always agree.
- The scatter clearance check runs after all rng draws for a spot, so the remaining decoration is the same forest minus the spots next to nodes, plus a few extra trees at the end of the list. Nothing is saved from decoration, so this is safe.
- Small per-node variation (crown tint, rubble angles, shard heights) is seeded from the node id, not from the placement rng, so it can never disturb gameplay's list.
- MultiMesh show/hide rather than per-node MeshInstances: 397 nodes, about 3.5k instances in 6 draw calls.

**Didn't work.** First version made the outcrop and seep too small: at 15 m in the smoke shot the outcrop read as an ordinary pebble and the seep was invisible. Scaled the outcrop about 1.5x, raised the seep and added the glowing shards; checked with close-up renders of each kind, live and depleted.

**Tested.** 106 unit tests with Postgres (5 new in `tests/unit/test_world_node_props.gd`: every kind's live and depleted look, props stand on their node, determinism, layout slots, scatter clearance), 8-bot 180 s websocket bot test passed (new behaviour `world_resource_nodes.gd`: 36 nearest-node checks per bot, all 4 kinds seen, 8/8 characters persisted), client smoke test passed (day and night). Rendered close-ups of all four kinds with everything depleted via `set_depleted` on the real renderer; no errors.

**Known / not done.** The decorative ash and a node ash still look alike from far away; the "can gather" hint (follow-up in backlog) should fix that properly. No collision on props (nothing has collision yet). The client has to call `set_depleted` once node state is on the wire (request filed in client backlog).

**Next run.** Lamps and ember-ash glow at night, driven by `WorldClock.daylight` (the sap seeps' emissive material is a natural thing to brighten at night too).

## 2026-11-22: lanterns and the ember ash's night glow
**Built.** New `game/procgen/lamps.gd`. `Lamps.positions()` puts 8 lanterns in a ring about 9 m round spawn (turned by the world seed, on the ground, nudged outward if a resource node is within 2.5 m; none are today). Each lantern is a stone foot, a wooden post, a short arm and a hanging iron-capped glass, drawn as three MultiMesh layers plus one shadowless `OmniLight3D` per lantern. `Lamps.night_glow(frac)` (0 by day, 1 at night) drives everything that glows after dark through `Lamps.apply_glow(world, glow)`, which `DayNight.apply` calls on every repaint: lamp lights and glass, a faint ember emission on the decorative `AshCrowns` and on `NodeAshCrowns`, and the sap seeps (0.9 by day, as before, up to 1.6 at night; they are night-only to gather, so they should be easy to find then). WorldBuilder applies once after building so the first frame is already right.

**Decisions.**
- Lamps key on the sun's height with their own curve (`smoothstep(0.14, -0.06, sun_height)`) rather than `WorldClock.daylight`, because settlers light lanterns *before* it gets dark: at sunset (0.75) they are already about half lit. It still comes from the one shared clock (`SkyClock.sun_height` -> `WorldClock.sun_elevation`), so a unit test checks it is identical from world seconds.
- Ring radius 9 m: decoration keeps 10 m clear and resource nodes 12 m, so the ring sits in open meadow and every new player spawns inside it.
- Lantern lights have no shadows: 8 shadowed omni lights would hurt low-end laptops, and at 11 m range nobody notices.
- Leaf glow is deliberately faint (0.10 emission, 0.14 on gatherable ash): it should feel like warmth, not fairy lights, and it is a quiet hint toward the bible's mystery (the trees are the warm roots of something asleep).
- One `apply_glow` entry point that looks nodes up by name and skips anything missing, so a partial world (tests, bots) never errors.

**Didn't work.** First version used `Basis.scaled()` for part sizes, which scales in world axes after the rotation, so the arm would have stretched wrongly on turned lanterns; switched to `rotation * Basis.from_scale(size)`. Glass at emission 2.4 burned to pure white in the night screenshot and the light pools looked greenish on grass; toned glass down to 1.3 and warmed the flame colour.

**Tested.** 130 unit tests with Postgres (5 new in `tests/unit/test_world_lamps.gd`: ring placement and spacing, determinism, lantern parts and light position, glow follows the clock, glow values), 8-bot 180 s websocket bot test (new behaviour `world_lamps.gd`: lanterns on the ground and off nodes, glow agrees with the server's phase on every time sync, nearest lantern each bot walked past), client smoke test passed; I looked at the midnight and noon screenshots.

**Known / not done.** No flicker yet. Lamps only exist at spawn; once there is a town or paths, extend `positions()` (follow-up in the backlog). Night luminance in the smoke shot rose from about 0.08 to about 0.13, still far below day (0.73); about 0.12 after toning the glass down.

**Next run.** Biome variety (birch meadows near water, mossy boulders, wildflowers).

## 2026-11-22: biome variety (shore birches, mossy boulders, wildflowers)
**Built.** New `game/procgen/flora.gd` (`Flora`). `spots()` (cached) is a second scatter on its own seed (`WORLD_SEED + 401..404`): 260 birches on lake shores, 150 mossy boulders in the pine band, 220 wildflower patches of 12 flowers in the grasslands. `parts(spot)` and `layout()` are pure data; `build()` makes the "Flora" node with seven MultiMesh layers, added by `WorldBuilder` right after the decorative props.

**Looks.** Birch: a slim chalk-white trunk with three dark bark bands and two tall yellow-green crowns, leaning up to about 6° (from a position hash). Boulder: a big squashed grey rock with a green moss hemisphere on top, and on about half of them a small mossy companion. Flowers: thin stems with a little bloom; each patch has one colour from five (yellow, violet, white, ember red, sky blue) with a couple of odd ones mixed in, and each flower sits on its own bit of ground so patches on slopes don't float.

**Decisions.**
- A separate scatter instead of new kinds inside `Props.scatter`, because changing that loop would shift every existing tree. A unit test pins the old scatter at 1800 entries.
- "Near water" means open water (height below the water line) within 9 m in one of 8 directions, plus a height band just above the shore. Height alone would have put birches all over the 0.5 m-high Spawn Meadow.
- Wildflowers cluster where a low-frequency noise mask is high, so they come in meadows, not evenly sprinkled.
- Flora keeps 3 m off resource nodes, 11 m off spawn (outside the lantern ring), 2.2 m off decorative trees/rocks, and off other flora. No collision (nothing has collision yet).
- Flower layers cast no shadows and stop drawing past 90 m: 2,640 tiny instances that nobody can see from further away.
- The look's small variation comes from a hash of the position, never from the placement rng.

**Didn't work.** First probe hung: GDScript couldn't infer types from `Variant` math inside the `match`, the script failed to compile, and a SceneTree script that never reaches `quit()` sits there forever. Always run probes under `timeout`. First flower patches (7 flowers) looked sparse in a close-up render; went to 12 and slightly bigger blooms.

**Tested.** 151 unit tests with Postgres (6 new in `tests/unit/test_world_flora.gd`: every kind grows, each in its biome, clearances, determinism, old forest unchanged, parts), 8-bot 180 s websocket bot test passed (new behaviour `world_flora.gd`: ~58 look-arounds per bot, nearest flora 1.3 m, 8/8 characters persisted), client smoke test passed (day 0.727, night 0.123 luminance). I rendered a close-up of each kind on the real renderer and looked at them: birches around a lake read clearly as a different tree.

**Known / not done.** Flora has no night glow (deliberately: only the ash is warm). The lake water still renders quite pale/white in software GL; worth a look when animated water is built.

**Next run.** Gentle animated water (shader in code), unless a request comes in.

## 2026-11-22: gathering feedback art (node glow and hit reactions)
**Built.** New `game/procgen/node_fx.gd` (`NodeFx`, a Node3D that `NodeProps.build()` adds as `ResourceNodes/Fx`). Public API stays on `NodeProps` as the director asked: `set_highlight(root, id, on)`, `highlighted(root)`, `play_hit(root, id)`. `set_depleted` now records depleted ids in the root's `depleted` meta and tells Fx so a lit or shaking node follows its new look. Layout slots also carry `kind`, `pos`, `scale` so Fx never has to look nodes up.

**Looks.**
- Highlight: a shell made of the node's own current parts, grown 7% about each part's centre, drawn with an unshaded additive fresnel shader in ember gold (`HIGHLIGHT`), with a slow pulse and a 0.15 s fade. Six small MultiMeshes (one per layer, 10 slots each), hidden when nothing is lit.
- Hit: ash and pine shudder from the base (~2.5°, ringing down over 0.6 s; sway axis turned per node by the golden angle so neighbours differ). Ash sheds 7 warm, faintly glowing leaves that drift down with a sway; pine drops 7 needle tufts. Stone jolts (2.5 cm, slight squash, 0.35 s) and throws 6 chips on arcs, one of them pale seam quartz. Sap seeps keep their rim still; the pool swells and settles while 8 glowing droplets splash up. Bits shrink away over their last 0.25 s and never go below the ground.
- All bits share one 64-instance MultiMesh (one draw call) with a tiny shader using `INSTANCE_CUSTOM.r` for glow; the oldest bit is reused when the pool is full.

**Decisions.**
- One lit node at a time: the bible says the prompt shows one target, and it keeps `set_highlight` a no-op when called every frame with the same id.
- No CPUParticles/GPUParticles: my own bits are pure maths (`spawn_bits`, `bit_xform`, `shake`, `shell_xform`), so unit tests and bots check every bit headless, and the headless dummy renderer's free errors never come up.
- Fx only processes while something is fading, shaking or flying; idle it costs nothing.
- Hits on a depleted ash/pine/seep shudder but throw nothing (nothing left to shed); depleted rubble still chips. Bits are seeded per node and hit number, so they are deterministic but vary hit to hit.

**Didn't work.** First leaves spawned inside the crown sphere (radius 1.9 × scale), so a close-up 0.2 s after the hit showed nothing; they now start just outside the crown's lower edge and are a bit bigger. First rim was nearly white against the sky (additive saturating); toned it to `0.08 + 0.6 * rim^2.6`.

**Tested.** 166 unit tests with Postgres (6 new in `tests/unit/test_world_gather_fx.gd`), 8-bot 180 s websocket bot test passed (new behaviour `world_gather_fx.gd`: 45 hits played, 308 bits followed through their whole life, all 4 kinds, 8/8 characters persisted), client smoke test passed (day 0.727, night 0.124). I rendered close-ups of every kind lit, just after a hit and half a second later on the real (software GL) renderer and looked at them: the rim reads, leaves/needles/chips/droplets are visible.

**Known / not done.** Nothing calls this yet: the client wires it to `GatherPrompt.target` and `s2c_gather_result` (request filed in the client backlog). No tool-contact flash; that needs the client's swing (follow-up in my backlog). Pine needle bits are small and dark against a dark forest floor.

**Next run.** Close-up read for the action camera (second backlog item), then item icons.

## 2026-11-23: the Spawn Meadow workbench
**Why this, not the close-up pass.** The worker procedure puts requests from other streams first, and gameplay's workbench request was the oldest open one. It is also a real gap players hit today: `/craft` tells them "the workbench is at the heart of Spawn Meadow" and there was nothing there. The close-up read for the action camera stays next.

**Built.** New `game/procgen/workbench.gd` (`Workbench`), split like `Lamps`: `spot()` (always `Crafting.workbench_pos()`, yaw so local +Z faces spawn), `parts()` and `layout()` are pure data, `build()` makes the "Workbench" node from three MultiMesh layers (wood boxes, stone boxes, log cylinders). `WorldBuilder` adds it after the lanterns.

**Looks.** Three pale ash-wood planks (different tints, slight end offsets) on four squat stone legs with wider feet, side rails and a low back rail, a stone-headed hammer and three stone chips on the top, a chopping block with a pale cut top and a split log leaning on it at the right end, and a woodpile of three logs with cut ends behind. Planks top out at 0.92 m. Each leg and pile sits on the terrain under it so nothing floats on a slope.

**Decisions.**
- Placement comes only from `Crafting.workbench_pos()`, never a copy of the numbers; a unit test and the bot behaviour both check this.
- Faces spawn so a new player sees the long side and the tools first.
- No glow at night yet: the lantern ring is 5 to 12 m away and lights it. Small lantern on the bench is a follow-up if night players can't find it.
- No collision, like everything else so far.

**Didn't work.** First woodpile had two logs overlapping each other along their length and only one cut face; it read as two dark blobs in a close-up render. Rebuilt it as two side by side plus one on top, with cut faces on both ends, and lightened the bark a shade. The first cut-face colour was almost yellow; warmed it down. The split log poked past the 1.7 m footprint the test checks; footprint is now 2.0 m (clearance 2.5 m).

**Tested.** 183 unit tests with Postgres (4 new in `tests/unit/test_world_workbench.gd`: at the crafting spot and on the ground, faces spawn, parts hold together and sit at the right heights, clear of nodes/lanterns/trees/flora/spawn, deterministic). 8-bot 180 s websocket bot test passed twice (new behaviour `world_workbench.gd`: every bot's bench matches the crafting rule, ~173 position checks per bot, all 8 bots stood in crafting range at some point, 8/8 characters persisted). Client smoke test passed (day 0.725, night 0.123); the bench is in the spawn screenshot. I rendered three close-ups (front, back three-quarter, from the lantern ring) on the real renderer and looked at them.

**Next run.** Close-up read for the action camera (backlog item 2), then item icons.

## 2026-11-23: close-up read for the action camera
**Built.** The camera now sits about 3.5 m behind the shoulder, so I looked at what it sees up close and fixed what read flat or broke.
- New `NodeDetail` layer in `NodeProps` (one BoxMesh MultiMesh, shadowless): three root flares on every node ash and pine (and on their stumps), so trees grow out of the slope instead of standing on it like posts; four bark ridges per live trunk (dark fissures on the ash, lighter reddish plates on the pine); six pale quartz studs set along a rising seam across the outcrop's big stone, each laid on the ellipsoid's surface along its normal. Detail parts are appended after every older part and use their own rng (`WORLD_SEED + 227`), so older parts, their order and colours are unchanged (unit test).
- Sap pools: roughness 0.35 -> 0.14, clearcoat on, so they look wet with a moving highlight.
- Avatars: a belt, a small leather pack and a rolled blanket on the back (root parts appended last, no rng draws, so every saved look is unchanged). `parts()` entries now carry an optional `rot`.
- **Seeing inside meshes.** The camera's prop clearance (`ActionCamera.PROP_COLUMNS`, client) was smaller than the props and ignored node scale: ash crowns are 1.9 m round vs a 1.6 m column, the lowest pine tier starts at 1.15 m vs a column from 2.6 m, the stone is taller than its 1.2 m column, seeps have none. A probe found vertices of every kind outside those columns. World now owns the exact shape: `NodeProps.SOLID_COLUMNS`, `solid_columns(kind, scale)` and `inside_solid(p, node, margin)`. A unit test transforms every vertex of every part of every node (live and depleted) and checks it is inside; the tightest miss is about 1.7 cm inside. Request filed in the client backlog to make `inside_prop` call `inside_solid`. I didn't edit `action_camera.gd` myself because it is client-owned.

**Decisions.**
- Hand-made stepped columns (the crown band is split at 2.5 m, pine per tier) rather than one fat column, so the camera isn't pushed in under a canopy for no reason; the vertex test keeps them honest.
- Depleted looks fit inside the live columns, so the camera needs no depleted state.
- Detail boxes cast no shadow: about 2,600 tiny instances that no one would see shadows of.

**Didn't work.** My first seam studs were squarish (0.2 x 0.12) and near-white; in the close-up render they looked like stickers on the rock. Making them long and thin along the seam (0.26–0.32 x 0.08) and a little greyer made them read as a quartz vein. My first probe render put the test avatar in front of the ash. Also, `WorldBuilder.has_method` on a class is a parse error in 4.3, so call static functions directly.

**Tested.** 209 unit tests with Postgres (6 new in `tests/unit/test_world_closeup.gd`; the avatar headwear test now expects 3 more root parts). The 8-bot 180 s websocket bot test passed twice. The new behaviour `world_closeup.gd` looks round in 8 directions every second and checks node detail and the pack on every avatar that joins. It reports `camera_inside_mesh_with_client_columns`: 25 to 59 of about 1,384 looks per bot (2 to 4%) in the second run, which shows the client bug is real. Client smoke test passed (day 0.695, night 0.108, the same as `main` today on this machine: 0.696 / 0.109). I rendered close-ups of the ash, pine, stone, seep and an avatar from behind on the real renderer and looked at them.

**Known / not done.** Decorative scatter trees still have plain trunks and no camera clearance; the same goes for flora, lanterns and the workbench (follow-ups in the backlog). From straight behind, the bedroll mostly hides under the head.

**Next run.** Item icons for the inventory UI, unless the client asks for decoration clearance first.

## 2026-11-23: procedural item icons (and the close-up stat fix)
**Why this.** Item icons were next in my backlog, and the gather toast and the coming inventory window both want them: "+2 ash wood" as plain text is a weaker payoff than a little stack of logs popping up. Client's request (skip ARM_MIN looks in `world_closeup`'s stat) came first as a small bug fix in the same PR.

**Built.**
- New `game/procgen/item_icons.gd` (`ItemIcons`). `shapes(item)` is pure data: a short back-to-front list of circles, capsules, rounded boxes and polygons in a 0..1 square. `image(item, size)` rasterises them with signed distance fields (one anti-aliased edge per shape, a top-left light gradient across each shape, a dark outline round the union of the outlined shapes, a soft drop shadow, a warm halo behind glowing shapes). `texture(item, size)` caches an `ImageTexture`; `tint(item)` gives a matching colour; `has_icon(item)`.
- Icons: ash wood (two pale logs with growth rings and an ember leaf), pine wood (two reddish logs and a needle sprig), stone (a faceted chunk with the outcrop's quartz seam and studs), ember sap (a glowing amber drop with a highlight), stone axe, stone pickaxe (both with lashing), torch (handle, wrap, flame with halo), campfire (stone ring, crossed pine and ash logs, flame). Unknown ids get a cloth bundle, so a retired item in an old save still shows a picture.
- `world_closeup` bot behaviour: the client-column count now skips looks where the client's arm is already at `ARM_MIN` (the bot stands inside a prop's footprint), and the header comment says the columns are shared now. The stat reads 0 on all 8 bots.

**Decisions.**
- SDF maths on an `Image`, not a SubViewport render: it runs headless, so unit tests and bots check every pixel, and there are no imported fonts or textures (hard rule 3).
- Flat shapes with a light gradient and an outline, rather than tiny 3D renders: reads at 24 to 32 px, and it is in our own style (soft, warm, low-poly) rather than any other game's.
- Cost: about 90 ms for a 64 px icon the first time (GDScript per-pixel; a bounding-circle early-out took it from ~135 ms with identical pixels). Cached after that. I asked the client to warm the cache after login instead of on the first toast.

**Didn't work.** The new margin test caught four icons touching the edge on my first try (wood logs' right ends, the pine sprig's top, torch handle, campfire stones; outline plus drop shadow add about 0.06 of the square). Pulled them in; every icon now leaves 3+ px clear at 64 px. First try also failed to compile because `s.h - Vector2(...)` on a Dictionary value can't be type-inferred; typed it explicitly.

**Tested.** 227 unit tests with Postgres (6 new in `tests/unit/test_world_item_icons.gd`: every item has its own icon, sensible coverage and nothing clipped, all icons distinct from each other, glowing items glow and cold ones don't, deterministic and cached, unknown ids get the bundle). 8-bot 180 s websocket bot test passed (new behaviour `world_item_icons.gd`: each bot draws all 8 icons plus every id in its pack at every login, 16 per bot; `camera_inside_mesh_with_client_columns=0` on every bot). Client smoke test passed (day 0.695, night 0.108, same as before). I rendered a sheet of all icons at 128 and 48 px and looked at it: each reads clearly at small size.

**Known / not done.** Nothing shows the icons yet; the client wires them up (request filed). No "selected" variant or slot frame.

**Next run.** Decoration clearance (camera columns for scatter trees, rocks, flora, lanterns, workbench) or roots on scatter trees, unless a request comes in.

## 2026-11-23: the bench lantern and the bench highlight
**Why this.** The client's crafting window shipped ("[E] Use Workbench"), so the workbench follow-up in my backlog is now unblocked, and it is the shortest path to a felt change: a player stepping up to the bench sees it light up the same way a tree in reach does, and a player coming back to the meadow after dark finds the bench by its own lantern instead of hunting for it between the ring lamps. Decoration camera clearance stays next; it only helps once the client calls it, and the bench is something people use every session.

**Built.**
- `Workbench` grows a small iron lantern on the top's back-left corner: foot, glass (new `BenchGlass` layer, emissive in the meadow lanterns' `FLAME`), four corner rods, cap, finial and a carry handle. Lantern parts are appended after every older part, so the bench's old parts keep their index (unit test).
- An `OmniLight3D` "Light" at the glass (range 6 m, energy 1.1 at full night, no shadows). `Workbench.glow_values(glow)` / `apply_glow(bench, glow)`; `Lamps.apply_glow` calls it, so it runs from the one shared clock with no client change.
- `Workbench.set_highlight(bench, on)` / `highlighted(bench)`: a "Highlight" node holding a shell of every bench part grown about its centre (`NodeFx.shell_xform`, two MultiMeshes: boxes and logs), drawn with NodeFx's rim shader (new public `NodeFx.rim_shader()`) at strength 0.8. Fades over 0.15 s with a tween when the bench is in the tree, switches at once otherwise; the same value twice is a no-op. Request filed in the client backlog to call it from `_update_bench`.

**Decisions.**
- A lantern standing on the bench, not a post beside it: it stays inside the footprint and clearance the tests already hold, and it reads as "someone works here at night".
- The shell is always built (35 or so instances, hidden): cheaper than building on demand, and nothing draws while it is hidden.
- Highlight strength 0.8, not 1.0: the bench is large and close to the camera, so a full-strength rim looked louder than a node's.

**Didn't work.** I first tested the in-tree fade from a unit test by adding the bench to `Engine.get_main_loop().root`, but unit tests run during the runner's `_init`, where there is no main loop yet, so it crashed and leaked the bench. Checked the tween path in a throwaway SceneTree script instead (lit to 0.8, back to 0 and hidden) and kept the unit tests on the out-of-tree path.

**Tested.** 243 unit tests with Postgres (6 new in `tests/unit/test_world_bench_lantern.gd`). 8-bot 180 s websocket bot test: the first run failed once in the client's `client_craft_window` behaviour ("window thought the pack was {ash_wood 6, stone 2}, server says 3 ash wood, 1 stone axe", a craft racing the pack update, nothing my change touches); the second run passed clean. Client smoke test passed (day 0.695, night 0.105). New bot behaviour `world_bench_lantern.gd` (lights the bench through `Lamps.apply_glow` on every server time sync and checks lit at night / out in broad day; toggles the highlight whenever the bot enters or leaves crafting range and checks the shell follows). Rendered the bench at noon, at midnight, and at midnight highlighted on the real renderer and looked at them: the glass glows, warm light pools on the planks and the block, the rim reads gold on every edge.

**Known / not done.** Nothing calls `set_highlight` until the client wires it. No flicker yet (follow-up).

**Next run.** Decoration camera clearance (scatter trees, rocks, flora, lanterns, workbench) or roots on scatter trees, unless a request comes in.

## 2026-11-23: camera clearance for decoration
**Why this.** Next in my backlog, and a real thing players see: the client's camera keeps out of resource nodes now, but walk through the forest and it still swings straight through the 1,800 scatter trees and rocks, the birches and boulders, the meadow lanterns and the workbench, and you stare at the inside of a trunk. After this, once the client passes the new solids, the camera slides in in front of a tree the same way it already does for a node.

**Built.**
- New `game/procgen/world_solids.gd` (`WorldSolids`): a solid per decorative thing (2,219 in all: scatter ash/pine/rock, birches, boulders, 8 lanterns, the bench), each one column per drawn part, `[radius, y_from, y_to, offset_x, offset_z]` around that part's own centre. Columns are worked out from the very parts and meshes the world draws (upright, evenly scaled parts from the mesh's own profile; tilted or squashed ones from every vertex), so they can't drift from the art. `near(pos, radius)` reads a 16 m grid (~20 µs per call); `inside(p, solid, margin)`.
- `NodeProps.inside_solid` now accepts these solids too (anything with `columns`), so the client's existing `ActionCamera.clear_arm` works with them as-is; the client only has to add `WorldSolids.near()` to the list it passes (request filed in the client backlog, I didn't touch client files).
- The scatter forest's parts are now pure data: `WorldBuilder.scatter_meshes()` and `scatter_parts(items)`, which `_props()` uses. Same rng, same draw order, so the forest is unchanged.
- `WorldBuilder.build()` warms the solids (~0.15 s on this machine) so the first camera frame doesn't hitch.

**Decisions.**
- Derived columns, not hand-made like the nodes': there are seven kinds of decoration and the vertex test would have to chase every tweak. Derived is exact for the widest vertex and needs no upkeep.
- One column per part rather than stepped bands inside a part: banding by vertex isn't safe (a face between two bands pokes out of the narrower one).
- Wildflowers get no solid: 40 cm stems near the ground, which the camera already keeps clear of.

**Didn't work.** My first fast path treated every upright part as round in plan and took the widest horizontal scale, but a scatter rock is squashed (1.3 x 1.0) and then turned, so its axes skew and a vertex poked out. The every-vertex test caught it on the first run; squashed parts now take the vertex path.

**Tested.** 266 unit tests with Postgres (7 new in `tests/unit/test_world_deco_solids.gd`: a solid per decoration, every vertex of every part inside (over 200k checked), not much fatter than the meshes, near() matches brute force, NodeProps agrees, the client's own clear_arm keeps out of them from beside 300 trees, scatter unchanged and deterministic). 8-bot 180 s websocket bot test passed. New bot behaviour `world_deco_solids.gd` looks round in 8 directions every second with the client's own `clear_arm`, nodes only and nodes plus decoration: with decoration the camera never ended inside anything; nodes only, it ended inside decoration 54 times in 1,392 looks for one bot (about 4%), which is the bug the client's one-line change fixes. Client smoke test passed (day 0.695, night 0.105, same as before).

**Known / not done.** Nothing changes for players until the client passes the solids. The bench's planks get round 0.9 m columns (see the follow-up). Decorative trees still have no roots.

**Next run.** Roots on the scatter trees, or the lantern flame flicker, unless a request comes in.

## 2026-11-23: the level-up burst (Milestone 1, part 1)
**Why this.** Milestone 1 is now current and the director put the level-up burst at the top of my backlog. It is the payoff moment of the whole skills loop: you have been chopping for a minute, the bar fills, and the game should say so loudly enough that you and everyone near you notice. A player will feel their level-up as an event in the world, not a line of text.

**Best in class first (owner direction 6).** The level-up moment players remember is the one that is public: a burst of light others can see across a town makes levelling social and gives newcomers something to want. What people dislike is when it is long or blinding and blocks play, or when it is the same tiny sparkle as every other effect. Ours: short (2 s, you never stop to watch it), warm (the ash leaves' and lanterns' colours, so it belongs to Ashgrove), seen by others, with a ground ring so it reads from above the action camera too, and a light that actually lights the grass around you at night.

**Built.**
- New `game/procgen/level_up_fx.gd` (`LevelUpFx`). Pure maths: `column_at(t)` (shoots up to 5.5 m in a fifth of a second with a pop, holds, thins and fades), `ring_at(t)` (rolls out to 3.2 m in 0.9 s), `light_at(t)`, `sparks(seed)` / `spark_at(s, t)` (28 sparks swirling up from a ring at the feet past the head, streaked, winking out). The node copies those into a column, a disc, a spark MultiMesh and a shadowless OmniLight (range 9 m, peak 2.4).
- `LevelUpFx.play(avatar, seed)` adds or restarts one "LevelUpFx" child on the avatar; it frees itself at the end. A second call mid-burst restarts it rather than stacking.
- Request filed in the client backlog to call it on level-ups (gameplay's skills/XP messages are not there yet).

**Decisions.**
- Column and ring are one-instance MultiMeshes rather than MeshInstance3Ds: on the headless dummy renderer a MeshInstance3D with a mesh logs `mesh_get_surface_count` errors, which fail unit tests and would fail bots. Same trick NodeFx uses.
- Alpha-blended column, not additive (see below). Sparks stay unshaded in their own colour, so they read on any background.

**Didn't work.** My first column was additive like NodeFx's rim glow. At night it looked great; at noon on the real renderer it burnt out to a flat white tube (additive over a bright sky clips). A pale gold alpha-blended column was then almost invisible by day. Mostly lantern orange with a pale core only in the very middle, alpha up to 0.92, reads as a gold pillar by day and still glows by night. From 45 m by broad day it is a thin gold stroke with sparks: visible, not loud (follow-up in the backlog).

**Tested.** 283 unit tests with Postgres (5 new in `tests/unit/test_world_level_up_fx.gd`: column curve, ring and light go out, every spark rises round the avatar and burns out inside the burst, deterministic sparks, play/restart/finish on a real avatar rig with one burst only). 8-bot 180 s websocket bot test passed; new behaviour `world_level_up_fx.gd` plays a burst on the bot's own avatar rig at login and every 9 s, runs it frame by frame, checks sparks, light and clean finish, and restarts every other burst mid-way (21 bursts, 10 restarts, 1,450 frames per bot). Client smoke test passed (day 0.695, night 0.106). Rendered two bursts (0.3 s and 0.9 s in) in the Spawn Meadow at noon, midnight and from 45 m on the real renderer and looked at them; copies in the project files (`world/level-up-day.png`, `world/level-up-night.png`).

**Known / not done.** Nothing plays it until gameplay sends level-ups and the client calls it. No sound (client owns `sfx.gd`).

**Next run.** Milestone 1 part 2: the tier-2 node props (old ember ash, rich stone seam).

## 2026-11-23: Emberlight part 1, the shared shader
**Why this.** Top of my backlog (owner direction 7, the art bible). The level-up burst is waiting in PR #79 (red only because gameplay's v3 bot behaviours starve on emptied nodes, which the integrator flagged for gameplay; nothing for world to fix), and this item doesn't need its code. What a player feels: the valley stops looking like flat-shaded primitives and starts looking painted, with warm sunny sides, blue-leaning shade, darker hollows, and ash leaves that breathe together at night.

**Built.**
- New `game/procgen/emberlight.gd` (`Emberlight`): one shader source, three variants (`solid`, `foliage` with height-weighted wind sway, `glow` with ember veins marked by vertex alpha below 1). Custom `light()`: two soft ramp bands, warm key (`warmth`), `SHADE`-tinted shadow side (`shade_strength`), a rim when looking towards the light. `fragment()`: albedo from vertex colours (instance colours multiply in) with a two-octave world-position value noise ("brush", +-7%), emission swelling with the heartbeat. No texture lookups anywhere (unit test).
- `material(variant, name = "")`: built once, the same instance every call. Five in use after this PR: `solid` (scatter trunks and rocks), `solid/terrain` (rim kept at 0.05 so grazing ground doesn't light up), `foliage` (pine tiers), `foliage/ash_leaf` (ash crowns, with the night glow). `count()` for the 24 budget.
- The heartbeat: global shader parameter `ember_pulse`, registered at runtime by `Emberlight.ensure_globals()` (project.godot is client's), set every frame by `DayNight._process` from `Emberlight.pulse(world_seconds)`: one beat every 4 s of world time, so every client beats together.
- Palette tokens `EMBER`, `EMBER_CORE`, `SMOULDER`, `COLD_ASH`, `SOOT`, `SHADE`, `HAZE` in `palette.gd`.
- Terrain: baked AO per vertex (`TerrainMesh.ao_factor`, from how far a vertex sits below the average of the heights 8 m around it; up to 32% darker in hollows, up to 6% lighter on ridges), still one ground colour per triangle. The chunk now samples a height grid once (441 samples per chunk, down from 1,024).
- Scatter meshes: `Emberlight.bake(mesh, ao, curve)` gives each primitive an ArrayMesh copy with a bottom-dark gradient (trunks 45%, rocks 40%, pine tiers 40%, crowns 35%). Same vertices, so `WorldSolids` and the forest are unchanged (unit test compares).
- `Lamps._set_emission` understands Emberlight materials (sets `emission_energy`), `Lamps.ember_leaf_material()`.

**Decisions.**
- Named variants (`solid/terrain`, `foliage/ash_leaf`) instead of instance uniforms: the ash leaves' night glow is driven from one number for the whole layer, and Godot instance uniforms don't reach MultiMesh instances anyway. Still 4 materials where there were 5 before (terrain plus four scatter StandardMaterial3Ds).
- The pulse goes through a global uniform set each frame rather than a TIME-based sine in the shader: TIME is per-client uptime, and the bible wants the whole valley to beat together.
- Divided light by PI in `light()` to match Godot's own Lambert; the noon smoke shot came out at the same brightness as before (0.703 vs 0.697), which confirms it.
- No new bot behaviour: the art bible (section 7) says art checks belong in unit tests and the smoke test, not in the 8-bot loop, and a shader isn't something a player does over the network. The smoke test covers the real render.

**Didn't work.** My first `ensure_globals()` asked `RenderingServer.global_shader_parameter_get_list()` whether the name existed; in a running game that logs "should never be used outside the editor". Replaced with a static flag. The first bake test compared normals exactly; the ArrayMesh round-trip compresses normals (differences around 1e-5), so it now checks within 0.001. First tuning had shadows too light and crowns too flat; moved the ramp's dark band up (`smoothstep(0.0, 0.15)`) and nudged warmth to 0.10 and shade to 0.30.

**Tested.** 299 unit tests with Postgres (7 new in `tests/unit/test_world_emberlight.gd`: shared materials, scatter on Emberlight within budget, no textures in any variant, the heartbeat's shape and period, bake keeps vertices and darkens the base, terrain AO and gradients, the pulse parameter). 8-bot 180 s websocket bot test passed (8/8 characters persisted). Client smoke test passed (day 0.703, night 0.164; night was 0.103 before, the blue shade term and the wider ramp lift the moonlit side). Rendered noon, golden hour (0.31), midnight and a pine slope on the real renderer before and after and looked at them (copies in the project's `world/emberlight-*.png`).

**Known / not done.** Flora, node props, lamps, workbench, avatars and NodeFx are still StandardMaterial3D (part 2). Nights read green-black, not yet blue-and-ember (part 4's re-key; follow-up filed). Nothing uses the `glow` variant yet; veins come with part 2.

**Next run.** Emberlight part 2 (everything else onto the shared materials, veins on gatherables), unless #79 needs a fix.

## 2026-11-23: Emberlight part 2a, ember veins on every gatherable
**Why this.** Next in my backlog (owner direction 7, the art bible), and #79 (level-up burst) has merged, so nothing of mine was open. Part 2 as written (nodes, flora, lamps, workbench, avatars, NodeFx, a whole-world material count) is too big for one finished run, so I split it: this run moves the resource nodes and the flora onto the shared materials and adds the art bible's signature motif, ember veins on everything you can gather. Lamps, workbench, avatars and NodeFx are part 2b. What a player feels: a node you can use now *glows* (thin ember cracks beating with the valley's heartbeat), plain scenery doesn't, and an emptied node goes dark. "If it glows ember, you can use it" becomes true in the world, not just in the bible.

**Built.**
- `NodeProps` veins: a new `NodeVeins` layer, appended after every older part with its own rng (old parts, order and colours unchanged; the close-up test now checks veins come last). Ash: 3 zig-zag cracks up the trunk between the root flares and the crown; pine: 2; outcrop: 2 lines over the big stone on the faces the quartz seam leaves free; seep: a crack over 3 of the 5 rim stones running in towards the pool. Each crack is two thin boxes between points on the part's real surface (`_crack`), with the flat face along the surface normal. Live look only. `vein_cracks(kind, tier)`: one more crack per tier above 1, read from an optional node `tier` (gameplay's tier-2 nodes can just set it), capped at NodeFx's 10 shell slots.
- Veins are instance colour alpha 0 on the shared `glow` material, so the shader's `vein = 1 - COLOR.a` lights them and the heartbeat swells them. No new material per kind.
- Node layers on Emberlight (`NodeProps.layer_material`): bark, stones, stumps and close-up detail on the forest's `solid`; pine tiers on its `foliage`; ash leaves on a named `foliage/node_ash_leaf` (their night glow is a different number from the decorative leaves', set by `Lamps.apply_glow` as before); sap pools on a named `glow/sap` (whole-surface glow, now beating with the heartbeat); veins on `glow`. Meshes baked with AO like the scatter's.
- Flora (birches, marks, boulders, moss, flowers) all on `solid` with baked AO.
- Materials after this: 8 named Emberlight materials (solid, solid/terrain, foliage, foliage/ash_leaf, foliage/node_ash_leaf, glow, glow/sap), down from 7 StandardMaterial3Ds for nodes plus 7 for flora.

**Decisions.**
- Veins as separate thin boxes, not vertex alpha painted into the trunk/stone meshes: these meshes are 5 to 8 segments round, so a per-vertex vein would smear into a whole glowing face. Boxes give a crisp crack and cost 6 to 10 instances per node in one MultiMesh (about 3,000 instances, one draw call, no shadows).
- Named materials configure themselves once (a `configured` meta), because `layer_material` is called again by tests and by build, and resetting `emission_energy` there would undo `apply_glow` (my first test caught exactly that: sap stuck at its day value).
- Birch crowns stay on `solid`, not `foliage`: the sway is in mesh units, flora uses unit meshes scaled to size, so a birch crown would slide off its trunk. Follow-up filed.
- Vein energy 1.4 instead of the shader's 2.0: at 2.0 the noon render clipped veins to white; 1.4 reads ember orange-gold by day and bright at night.
- No new bot behaviour: art bible section 7 says art checks live in unit tests and the smoke test, not the 8-bot loop, and veins change nothing on the network.

**Didn't work.** First draft had `var ak := a + [...][k]` (an untyped array index), which GDScript can't infer; typed it. The sap pool on Emberlight lost its clearcoat gloss (the shader has no specular) and reads a flatter yellow at noon than before; same brightness, compared side by side with main. Follow-up filed.

**Tested.** 340 unit tests with Postgres (7 new in `tests/unit/test_world_ember_veins.gd`: every live node has veins and every emptied one none, tier 2 has more, veins sit on the bark / stone / rim stone surface, deterministic, every node and flora layer on Emberlight within budget, baking keeps vertices, `apply_glow` still reaches the node leaves and the sap). The existing vertex-by-vertex camera-solid test covers the veins too (it walks every layer). 8-bot 180 s websocket bot test passed (9/9 characters persisted, fun metrics unchanged in kind: median first reward 8.5 s). Client smoke test passed (day 0.703, night 0.167, same as part 1). Rendered an ash, outcrop, seep and pine close up at noon and midnight on the real renderer and looked at them.

**Known / not done.** Lamps, workbench, avatars and NodeFx's bits are still StandardMaterial3D (part 2b). No whole-world material-count test yet (needs part 2b).

**Next run.** Emberlight part 2b (lamps, workbench, avatars, NodeFx onto the shared materials, and the whole-world material count), unless this PR needs a fix.

## 2026-11-23: chunked instancing (Emberlight part 3, qa's render-budget request)
**Why this.** Requests from other streams come first, and qa's render-budget request (primitives 1.98M at the spawn shot against the art bible's 600k) is the top open one; it is also Emberlight part 3 in my backlog. Nothing of mine was open (#88 ember veins merged). What a player feels: smoother frames, especially on the integrated-graphics laptops the art bible targets, with the same forest in the same places.

**Measured first.** On main the spawn shot was 1,998k primitives, 206 to 213 draw calls, 18 materials (part 2a already brought materials from 30 to 18). The scene is ~600k triangles; the frame was 3.3x that because every scatter and flora layer was one MultiMesh spanning the whole 512 m world, so the camera could never cull it and each of Godot's 4 default shadow cascades drew all of it again.

**Built.**
- `game/procgen/chunks.gd` (`Chunks`): `split()` groups a layer's [Transform3D, Color] instances by area; `build()` makes a Node3D named after the layer with one MultiMeshInstance3D per chunk (`c<x>_<z>`), all sharing the layer's mesh and material. Each chunk node sits at its chunk's centre and holds its instances relative to it, so "distance to the chunk" means the same to every renderer.
- Per-layer draw distances from the art bible (flowers 90 m, small props 160 m, trees 300 m), padded by half a chunk diagonal (`cut_of`) so nothing closer than its layer's range ever disappears.
- Chunk sizes per layer: trees 128 m, small props (rocks, moss, birch marks, mossy boulders) 64 m, flowers 32 m.
- No shadows from flower stems and blooms (as before), birch marks and moss.
- The sun uses 2 shadow cascades (`SHADOW_PARALLEL_2_SPLITS`) instead of 4.
- The scatter forest (`WorldBuilder._props`, new `scatter_layout()`) and every flora layer (`Flora.build`) use it. `Lamps.apply_glow` finds the shared material through the first chunk (`Chunks.first_geometry`).
- Ceilings in `tests/client_smoke/render_baseline.json` lowered as qa asked: primitives 2.05M to 650k, materials 30 to 20; baseline reset (with the reason in its `_doc`).

**Result (spawn shot, llvmpipe).** Primitives 2.0M to 613k night / 587k noon (-69%). Draw calls 213 to 273 night / 206 to 257 noon (still under 300). Materials 18. Screenshots side by side with main: same trees, rocks, lamps; shadows a touch softer with 2 cascades.

**What I tried.** 64 m chunks everywhere with 4 cascades: 716k primitives but 342 draw calls (over 300). 64 m with 2 cascades: 525k primitives (under target!) but 326 draw calls. 96 m: 553k / 266. 128 m: 614k / 236, but then a rock 70 m away could vanish because the cut is measured to the chunk, which is why the small layers got smaller chunks and the cut got padded. Every chunk is a draw call in the main pass and in each shadow cascade, so chunk size is a straight trade between triangles and draw calls; I kept draw-call headroom for chunking the node props next.

**Didn't work.** My first "never moves a prop" test read the instances back from the MultiMesh; the headless dummy renderer doesn't keep MultiMesh data (every transform reads back as identity), so the test checks the split the build is made from instead (every instance, same transform and colour, input order within each chunk, chunk node at its centre with the right count).

**Probably also fixed.** Flowers had one `visibility_range_end = 90` on a world-wide MultiMesh, which Godot measures from one point for the whole layer (the world centre), so wildflowers far from the middle of the valley were likely never drawn. Now each 32 m patch is judged on its own. Not verified with a far-away render, so not in the changelog.

**Tested.** 363 unit tests with Postgres (6 new in `tests/unit/test_world_chunks.gd`: split keeps every instance in its chunk; scatter and flora chunked without moving a prop; shadows as set; ranges follow the art bible; the padded cut covers a far-corner prop; night glow still reaches the chunked ash crowns). Client smoke test passed with the new ceilings. 8-bot 180 s websocket bot test: see the PR. No new bot behaviour: art bible section 7 keeps render checks in unit tests and the smoke test, and chunking changes nothing on the network.

**Known / not done.** Node props are still world-wide MultiMeshes (165k triangles, the biggest piece left; follow-up filed with the id-to-chunk mapping it needs). No mid-distance tree mesh yet. Draw-call headroom is 27 at night.

**Next run.** Chunk `NodeProps` (gets the spawn shot under 600k), unless this PR needs a fix.

## 2026-11-23: skill badges (Milestone 1 part 3, first half)
**Run start.** #92 (chunked instancing) had a merge conflict with main in my backlog's "Requests from other streams" (client's new Graphics quality request landed next to my qa line). Merged main in, kept both lines, unit tests and the 8-bot test passed locally, pushed; auto-merge was already on.

**Why this.** Two open PRs are allowed, so I took a new item that doesn't need #92's code. Emberlight 2b touches `lamps.gd`, which #92 also edits, and client's `Quality.flora_density()` request edits the flora placement #92 rewrote, so both wait for #92 to land. Tier-2 node props wait on gameplay (no `tier` in `ResourceNodes` yet). Skill icons are Milestone 1, unblocked (`Skills.ORDER` is on main) and touch nothing #92 does. Fun in one sentence: when a level-up toast or the skills window says Quarrying, the player sees a slate badge with a pick and knows which road moved before reading.

**Built.** `SkillIcons` (`game/procgen/skill_icons.gd`): one round badge per skill (felling green disc with a stump, a stone axe and an ash leaf; quarrying slate-blue with a pick over a seamed stone and chips; tapping deep ember-red with a glowing drop falling from a spout into a bowl, the only badge with a halo; toolcraft warm wood with a hammer across the bench plank and a spark). `texture(skill)` (cached, 64 px default), `image`, `shapes`, `tint`, plain star badge for unknown ids. Drawn through a new public `ItemIcons.rasterise(shapes, size)` (ItemIcons.image now calls it; output unchanged, its tests still pass), so items and skills share one hand. Preview: `/mnt/project-files/world/skill-badges.png`.

**Decisions.**
- Badges are always round discs, unlike the free-standing item icons, so "a road I'm on" and "a thing I carry" never look alike.
- Colour does the work at 24 px (the unit test checks the mean colours are apart); the emblem does it up close.
- No bot behaviour: art bible section 7 and the director's follow-up say art checks live in unit tests, and icons change nothing on the network.
- SkillIcons calls ItemIcons' underscore shape helpers (`_circle`, `_poly`, ...) rather than copying them; GDScript allows it and one copy is better than two.

**Didn't work.** First draft's felling axe head was too small to read next to the stump; enlarged it after looking at the preview.

**Tested.** Unit tests all pass (6 new in `tests/unit/test_world_skill_icons.gd`), 8-bot 3-minute websocket bot test, client smoke test.

**Known / not done.** Item icons for tier-2 materials and new tools wait on gameplay adding them (the item-icon test fails if an `Inventory.ITEMS` id has no icon, so it will be caught). The client has to show the badges (request filed in its backlog).

**Next run.** If #92 has landed: Emberlight part 2b, then client's `Quality.flora_density()` request. Otherwise fix whichever of my PRs needs it.

## 2026-11-23: tier-2 node props (old ember ash, rich stone seam)
**Built.** Milestone 1 part 2, built ahead of gameplay's tier-2 node data (not on `main` yet; the director said to build behind a `tier` field). `NodeProps.parts()` now draws a node with `"tier": 2` and kind `ash` as an **old ember ash** (trunk 1.5x wider and 1.25x taller in older grey bark, two gnarled boughs leaning out at ~40 degrees into two side crowns, a 1.3x main crown and a top knot in a brighter gold `OLD_ASH_LEAF`, five glowing ember pods hanging under the crown rim on the sap glow layer, five long root flares, five bark fissures, four vein cracks; felled: a wide stump with a pale cut), and kind `stone` as a **rich stone seam** (four stones in deep plum-grey `RICH_STONE`, a 3 m by 2.3 m big stone, ten gold `RICH_FLECK` flecks scattered over it, three ember crystals leaning out of its top, three vein cracks; worked out: five dark rubble stones). Both reuse the tier-1 layers and materials, so no new material and no new draw calls. Tier is read once by `NodeProps.tier_of(node)` (kinds without a tier-2 look, pine and seep, stay tier 1 but keep the extra veins). The tier rides through: `solid_columns(kind, scale, tier)` and `inside_solid` (own columns `ash:2`, `stone:2`, so the action camera is right with no client change), `layout()` slots carry `tier`, and NodeFx's hit bits start under the bigger crown / outside the bigger stone (gold leaves from an old ash, gold flecks from a rich seam). Tier-1 nodes are unchanged part for part (unit test).

**Decisions.**
- Landmark by silhouette by day (7 m tall, 3 m crown radius, gold against the orange forest) and by glow at night (pods and crystals on the sap glow material, which already beats with the heartbeat). No extra light: lights are the expensive thing in the render budget.
- No item icons: gameplay hasn't named the two material ids yet, and guessing ids would leave dead icons. The icon unit test fails the moment an id has no icon, so whoever adds them can't miss it; follow-up in my backlog.
- No bot behaviour: tier-2 nodes don't exist in the world yet, and the director moved art checks to unit tests. Once gameplay's data lands, `world_resource_nodes` will lay them out like every other node.
- Wrote the request to gameplay (`tier: 2` on `ash`/`stone` entries, keep ~4 m from other nodes, tell me the item ids).

**Didn't work.** First `RICH_STONE` (0.45, 0.39, 0.45) read black under Emberlight's ramp at noon; (0.62, 0.52, 0.62) went cartoon purple; settled on (0.58, 0.50, 0.57). A local variable `tier` clashed with the pine loop's `for tier in 4` (GDScript forbids shadowing in one function); renamed to `look_tier`.

**Tested.** New `tests/unit/test_world_tier2_props.gd` (9 tests: bigger than tier 1, glow and colours, every vertex inside the tier-2 columns for 60 nodes, columns snug, `inside_solid` reads the tier, highlight-shell and vein budgets per look, veins and flecks on the surface, tier 1 untouched, layout and hit bits carry the tier). Full unit suite with Postgres, 8-bot 180 s websocket bot test, client smoke test. Preview rendered on llvmpipe at noon and night (tier-2 nodes swapped in near the meadow by a scratch script): `/mnt/project-files/world/tier2-node-props.png`.

**Next run.** If gameplay's tier-2 data has landed: icons for the two materials, then look at the real spots from the meadow. Otherwise Emberlight part 2b (lamps, workbench, avatars, NodeFx).

## 2026-11-23 — flora follows the Graphics quality (ws/world/flora-quality)

**Picked** client's request (art bible section 7): read `Quality.flora_density()` when placing flora. Requests come before the top backlog item, and tier-2 icons are still blocked (gameplay hasn't added the tier-2 item ids to `Inventory.ITEMS`). Fun: on an old laptop the grasslands no longer stutter on Low, and the setting answers on the spot when you change it.

**Also fixed red `main`.** My own #100 put four tier-2 colours as literals in `node_props.gd` (15, allowance 11), so qa's art lint failed on `main` after it landed. Moved `OLD_ASH_LEAF`, `OLD_ASH_BARK`, `RICH_STONE`, `RICH_FLECK` into `palette.gd` (same values, the NodeProps constants now point at them). `node_props.gd` is back to exactly 11; no allow-list change needed. Lesson for next run: run the full unit suite *after* the last colour tweak, not before.

**Built.**
- Only the wildflowers thin (`Flora.THINNED`: `FlowerStems`, `FlowerBlooms`). They are most of flora's triangles and have no camera solid. Birches and boulders stay whole on every level: hiding one would leave an invisible wall for `WorldSolids`, and they are landmarks.
- Each flower patch has a stable `Flora.rank()` in 0..1 from its position. `ranked_layout` puts the flower instances in rank order, so inside every chunk the low ranks come first and density is a single `MultiMesh.visible_instance_count` per chunk: no rebuild, no extra draw calls, and a patch is shown or hidden whole (never a stem without its bloom). Each chunk keeps its ranks as `meta("ranks")`.
- `Flora.apply_density(node, d)` sets it; a tiny `QualityWatch` child polls `quality_density()` every 0.5 s, so a Settings change applies live, and the world-build-before-settings order in `client.gd` doesn't matter.
- `quality_density()` loads `res://client/quality.gd` by path rather than naming `Quality`, because the server export leaves `client/` out and procgen scripts must still parse there. Falls back to 1.0.
- `motes_scale()` isn't read yet: there are no motes until part 4. Noted as a follow-up.

**Tested.** New `tests/unit/test_world_flora_quality.gd` (5 tests: rank stable and ~half under 0.5, `shown_count`, ranked layout keeps every part in rank order, Low draws about half with whole patches and birches untouched, the watcher follows `Quality.level` both ways). Full unit suite with Postgres (420 pass), 8-bot 180 s websocket bot test (passed), client smoke test (passed; Medium shot unchanged: night 613k primitives, 273 draw calls). No new bot behaviour: this is a client-only render setting, nothing on the network, and qa's art lint forbids procgen in new behaviours.

**Not measured.** The Low spawn shot: the smoke test only renders Medium. By counting, Low hides ~2,600 of the 5,300 flower instances (about 45k triangles in the scene, more where the flowers are near spawn). Follow-up filed.

**Next run.** Tier-2 icons if gameplay's item ids landed; otherwise Emberlight part 2b (lamps, workbench, avatars, NodeFx + the material-count test).

## 2026-11-23: tier-2 material icons (ws/world/tier2-material-icons)

**Picked** the top backlog item's last piece: gameplay's tier-2 nodes are on `main` and named their materials (`ember_heartwood`, `veinstone`, parked in `Inventory.NEW_ITEMS` until they have icons). A request from another stream, so it comes first. Fun: the first rare thing a player levels toward now pops up in the toast and the pack as its own glowing prize instead of a grey cloth bundle.

**Built.** Two recipes in `ItemIcons`. Ember heartwood: one fat log in the old ash's grey bark (`Palette.OLD_ASH_BARK`), a thin ember crack along it, the cut end's rings around a live coal (`EMBER` with an `EMBER_CORE` centre and a warm halo), and two gold leaves from the old crown (`OLD_ASH_LEAF`). Veinstone: a wider, rounder chunk in `RICH_STONE`, a darker top facet, a zig-zag ember vein with a small halo and a hot core line, and four `RICH_FLECK` gold flecks. `tint()` gives them the old ash's gold and the fleck gold. Every colour comes from `Palette`, so `item_icons.gd` adds no literals for the art lint.

**Decisions.**
- One log, not two: ash wood is two logs, so a single fatter log reads "different and denser" even at 24 px.
- Both glow (unlike stone and pine): the rich seam and old ash glow in the world, and the glow is the "this is worth more" signal.
- `test_world_item_icons` now runs its checks over `ITEM_ORDER` plus `NEW_ITEMS` (deduplicated), so it already covers the move gameplay makes next. New test: each tier-2 icon has more warm pixels than its tier-1 cousin and its own tint.

**Didn't work.** The first heartwood log ran to x 0.99 and clipped (the margin test caught it); shortened it and shrank the cut end.

**Tested.** Unit suite with Postgres (428 pass), 8-bot 180 s websocket bot test (passed, 8 of 8 levelled), client smoke test (passed). Icon sheet checked by eye at 128 px next to ash wood, stone and sap. The night spawn shot is now 624k primitives (613k last run): the tier-2 ring is on `main` now. Chunked `NodeProps` is still the fix; follow-up filed.

**Next run.** Emberlight part 2b (lamps, workbench, avatars, NodeFx, the material-count test), unless a PR of mine needs fixing.

## 2026-11-23, run: ember tool icons (ws/world/ember-tool-icons)

**Picked.** Requests from other streams come first: gameplay asked for icons for `ember_axe` and `ember_pickaxe` (Toolcraft 5). Until now they showed the cloth fallback bundle, which made the biggest crafting reward so far look like junk. Fun: the moment you craft your first ember tool, the pack and the craft toast show a coal-black head with a glowing edge next to your old stone one, so the upgrade reads at a glance.

**Built.** Two recipes in `ItemIcons`, using the stone tools' silhouettes (same hand, same handle angle) so they read as the same tool, upgraded: an `ember_axe` with a broader, bearded coal head, smoulder veins and an ember-hot cutting edge with a small halo, and an `ember_pickaxe` with coal prongs whose tips burn. Both tint toasts `Palette.EMBER`. Every colour comes from `palette.gd` (`SOOT` lightened for the head, `SMOULDER`, `EMBER`, `EMBER_CORE`), so the art lint's allowance for `item_icons.gd` doesn't move. `COAL` is a `static var` because `lightened()` isn't allowed in a const (and `SOOT * 1.6` would also have scaled alpha).

**Didn't work.** First pass: the axe edge's halo (radius 0.26) reached the right border (alpha 0.21, test fails over 0.15); 0.18 keeps it in. The pick's hot tips were too small to count as glowing at 48 px (9 warm pixels); bigger tip triangles and a core line fixed it.

**Tests.** `test_world_item_icons::_all_items` now also covers any `Inventory.UNDRAWN` item that `ItemIcons` has drawn, so the margin and distinctness checks run on the ember tools today, before gameplay moves them into `ITEMS`. New test: each ember tool has its own icon, a halo, more warm pixels than its stone twin and its own tint, and every `UNDRAWN` item is drawn. No new bot behaviour: per art bible section 7 and qa's art lint, art checks live in unit tests and new behaviours must stay art-free. Preview sheet: `/mnt/project-files/world/ember-tool-icons.png` (project files).

**Main was red when I started.** `test_client_skills_window::test_goal_skips_unlocks_not_in_the_world_yet` fails on `main` (bb48678): it expects Toolcraft 5 to stay a "coming soon" unlock, but the ember tools are real now, so the goal picks it. That is client's test (and qa may fix red main), not a world path, so I left it alone; this PR's auto-merge waits until it is fixed. Every other unit test passed.

**Next run.** Emberlight part 2b (lamps, workbench, avatars, NodeFx, the material-count test), unless a PR of mine needs fixing.

## 2026-11-23, run: Emberlight part 2b, everything on the shared materials (ws/world/emberlight-everything)

**Picked.** The top backlog item (tier-2 props) was finished by #100 and #108, so I ticked it; next was Emberlight part 2b: lamps, workbench, avatars and NodeFx on the shared materials, plus the material-count test over the whole built world. Folded in qa's small request to move the skill badge colours into `palette.gd`. Fun: the wanderers, lanterns and bench were the last things still drawn in flat plastic StandardMaterial; now everything a player looks at, starting with their own character, is painted in the same warm light and cool blue shadow as the forest, and the lanterns breathe with the valley.

**Built.**
- `Emberlight.paint(mesh, color, ao, curve)`: like `bake()`, but the vertex colours also carry a colour (stored linear) and an alpha (vein mark). `bake()` now calls the same core with a white tint (as `Vector3.ONE`: `Color.WHITE` would trip the art lint, and `Color.WHITE.srgb_to_linear()` came out 0.996, which broke `test_bake_keeps_vertices`).
- Lanterns: wood and iron on `solid` with baked meshes; glass on one named `solid/lantern_glass` (FLAME emission, `pulse_depth` 0.12 so it breathes gently). The bench lantern shares it, so `Workbench.GLASS_DAY/NIGHT` now equal Lamps' (bench night glass 1.5 -> 1.3; side by side they now match).
- Workbench: all layers on `solid` with baked meshes; the highlight shell still uses NodeFx's rim shader.
- Avatars: each part's mesh painted with its colour and `PART_AO` 0.18, all on `Emberlight.material("solid")`. Before, every part of every avatar made its own StandardMaterial3D (~17 per player).
- NodeFx hit bits: on the veins' shared `glow` material. The old private shader glowed `colour * glow`; now glow goes in instance alpha as a vein, `vein = sqrt(glow / 2)` so the brightness at rest matches (2 x vein^2). Glowing bits now glow ember-orange rather than their own colour (sap droplets and gold flecks were already that colour; ash leaves at 0.25 are faint either way).
- Skill badges: 7 colour literals moved into `Palette.SKILL_*`, `BADGE_INK`, `BADGE_STAR`.

**Decisions.** NodeFx's highlight rim shell stays on its own rim shader: it is an additive overlay, not a surface, and the art bible's budget is about surfaces. Water stays on its own StandardMaterial3D until "gentle animated water". The material-count test builds the real world headless, which logs `Parameter "m" is null` from the dummy renderer for each MeshInstance3D (terrain, water); the test declares that with `expect_error` rather than counting a hand-picked subset. Avatars can't be built headless cleanly for the same reason, so their test checks `material()`, the painting and that `avatar_builder.gd` makes no materials.

**Tested.** Unit suite with Postgres (468 pass), client smoke test (passed: world materials 18 -> 11, night 625k primitives and 277 draw calls, about where main is), 8-bot 180 s websocket bot test (see PR). Ceiling for materials lowered to 12 in `render_baseline.json`. No new bot behaviour: a render-only change, and qa's lint forbids procgen in new behaviours.

**Next run.** Chunked `NodeProps` (the night spawn shot is still 625k, over 600k), or part 4 (golden-hour light and motes), whichever the director has on top.

## 2026-11-23, run: chunked resource-node props (ws/world/chunked-node-props)

**Picked** the top backlog item: chunk `NodeProps`, the biggest thing left in the render budget (night spawn shot 625k primitives against the art bible's 600k). Fun: a lighter frame is smoother camera turns and swings on the machines that were struggling, and it leaves room for part 4's ember motes without going over budget. Nothing on screen changes (before/after noon and night shots are identical by eye: `/mnt/project-files/world/chunked-node-props-*-before-after.png`).

**Built.**
- Each node layer is now a Node3D of chunk MultiMeshes ("c<x>_<z>", like `Chunks.build`). Every part goes in the chunk of its *node's* position, so a tree is never split, and the grid is shifted half a chunk so Spawn Meadow sits in the middle of chunk (0, 0) rather than on the corner of four.
- `layout()` is unchanged (world-space parts indexed by layer and index), so `parts`, slots, NodeFx's shells and every test that reads the layout still work. `build()` records where each part went (meta `where`); `NodeProps.put_xform` / `part_xform` / `part_chunk` / `part_shown` address a part by layout index. NodeFx's shake now writes through `put_xform`.
- Each chunk counts how many of its parts are shown; a chunk with none is hidden. Today that means every stump chunk is off until something is felled. Before, the hidden stumps still cost 20k degenerate triangles in the main pass and both shadow cascades.

**Measured, not guessed** (client smoke test spawn shot, night; main was 277 draw calls / 625k primitives):
- 128 m chunks for every layer: 345k primitives but 335 draw calls (over 300).
- 256 m for every layer: 388k / 302.
- Kept: close-up layers (detail, veins) 128 m with 60 m / 110 m ranges, stones and stumps 256 m with 220 m, tree parts and glows whole: **461k / 286** (noon 435k / 270). Chunks pay where a layer is heavy and short-ranged; the tree layers are light and seen from far off, so chunking them only bought draw calls.
- Primitives ceiling in `render_baseline.json` lowered 650k -> 500k, baseline reset.

**Tested.** Unit suite with Postgres (481 pass; new `test_world_node_chunks.gd`: every part drawn once in its node's chunk, spawn centred, ranges and whole layers, stump chunks hide and come back, gather feedback still runs on chunks). Client smoke test passed. 8-bot 180 s websocket bot test (see PR). No new bot behaviour: render-only, nothing on the network, and qa's lint forbids procgen in new behaviours.

**Next run.** Emberlight part 4 (golden-hour light, night re-key, motes); draw-call headroom is 14, so motes must be one pooled MultiMesh.

## 2026-11-23, run: Emberlight part 4, golden hour, blue nights and ember motes (ws/world/golden-hour-motes)

**Picked** the top unblocked item: Emberlight part 4, with the "nights read green-black" follow-up folded in as the director asked. Fun: the valley now *feels* like a time of day. Mornings and afternoons are long and golden, nights are moonlit blue with the ember things glowing against it, and from dusk on, sparks rising over every ember ash and seep tell you at a glance where the gatherable things are.

**Built.**
- `SkyClock.KEYS` re-keyed (7 keys, was 6). Warm keys now reach up to sun height 0.65 (`Palette.GOLDEN_LIGHT` at 0.30, a warm key at 0.65), so most of the day has warm light; noon is a short, still-warm top of the arc. `WorldClock` (gameplay's) is untouched: the "golden-hour bias" is in the colours, not the sun path, so the server's phases never disagree with the sky. Night keys use new `Palette.MOONLIGHT` (blue key) and `NIGHT_HAZE` (blue fog, never black); moonlight energy 0.22 -> 0.26.
- `ember_night`, a second Emberlight global (0 by day, 1 at night, `SkyClock.night_amount`, eases in through the blue hour after the lamps are lit). The shader drains only *green* paint by it (weighted by g - r) and adds `SHADE` to the shadows, so grass and pines go moonlit blue while ash crowns, bark and lanterns keep their warmth. My first try drained everything and the ash crowns went mauve; the green weighting fixed it.
- Height haze: `fog_height` 3 m, `fog_height_density` 0.035 (Godot's height fog is `1 - exp((y - h) * d)`, independent of distance: about 7% on the meadow floor, 17% at the lake surface, so it reads as haze in the hollows without hiding anything close), plus `fog_sun_scatter` 0.22 so looking into a low sun lights the haze gold. Colour still comes from SkyClock's fog key (HAZE by day, NIGHT_HAZE by night).
- `Motes` (`game/procgen/motes.gd`): one MultiMesh of billboard quads anchored on every gatherable ember ash and ember-sap seep (177 anchors). Rise, drift, twinkle, shrink and fade are all in the vertex shader from TIME and per-instance custom data, so the CPU does nothing per frame. Ash motes start in a ring just outside the crown (2.0 to 2.8 m x scale; the crown is 1.9 m) because motes inside the crown were hidden by the leaves; tier-2 ashes get a plume twice as tall and a wider ring. The pool is built at High (9 per anchor) and interleaved so any prefix covers every anchor; `Quality.motes_scale()` only changes `visible_instance_count` (Low 3, Medium 6, High 9), live on every repaint. Hidden by day (no draw call), one draw call at dusk and night, no shadow pass, `fog_disabled` (fog greyed them).
- Tuning notes: an emission energy of 3 made the filmic tonemapper wash the sparks to a pale grey-green; 1.4 keeps them ember gold. A hard `spot * spot` dot was too small to read at 15 m; a smoothstep halo with an `EMBER_CORE` centre reads as a spark.

**Screenshots** (client, spawn view; motes close up): `/mnt/project-files/world/emberlight4-{golden,dusk,night,noon}-before-after.png`, `/mnt/project-files/world/emberlight4-motes-night.png`. Noon is nearly unchanged by design; golden hour is warmer; night is the big change.

**Decisions.** Motes anchor on gatherable nodes only, not the decorative scatter ashes: "if it glows ember, you can use it", and sparks are a signal, so they only rise over things you can gather. They don't yet know a node is depleted (follow-up). The motes material makes 12 world materials, exactly the ceiling; noted in qa's backlog.

**Tested.** Unit suite with Postgres: everything passes except `test_qa_fun_metrics::test_behaviours_send_play_requests_through_the_bot`, which is red on `main` too (gameplay_roster_v5, fixed by open PR #125, not mine). New `test_world_golden_hour.gd` (9 tests: golden most of the day, warm noon, blue moonlight and haze, night paint in the shader, height haze and sun scatter, motes anchored on ember things only, quality counts and prefix layout, rise and fade maths match the shader, node hidden by day and live quality). Client smoke test passed: night 289 draw calls / 463k primitives (main 286 / 461k; the motes are one draw call and ~3k triangles), noon 272 / 435k, 12 world materials (ceiling 12), day/night luminance 0.712 / 0.214. 8-bot 180 s websocket bot test passed (first reward median 7.3 s, 8 of 8 bots levelled). No new bot behaviour: render-only, nothing on the network, and qa's lint forbids procgen in new behaviours.

**Next run.** The level-up burst readable by day from 45 m (director's note on that item), or moving the `world_*` art checks out of the bot loop.

## 2026-11-23, run: level-up burst readable by day (ws/world/level-up-daylight)

**First, #127 (golden hour and motes).** Its CI run was red only because `main` was red at the time (`gameplay_roster_v5.gd` called a `c2s_` RPC directly; fixed on main by #125). Merged `main` in (one conflict in `docs/workstreams/qa.md`: kept both request lines), re-ran unit tests (526), the 8-bot bot test and the client smoke test locally, all green, pushed. Auto-merge stays on.

**Fun.** When anyone levels up at noon you now see it from across the meadow: before, a level-up 45 m away by day was invisible (I rendered it; the column was lost against the bright grass and haze).

**Built.** `LevelUpFx` reads the sky clock when a burst starts (`sky_daylight()`, from `DayNight.now_fraction()`, so the `AIMMO_TIME_OF_DAY` pin works) or takes an explicit `day` in `play(avatar, seed, day)`. The client call is unchanged.
- `column_at(t, day)`: up to 1.5x wider and 1.2x taller by day; the shader's `day` uniform raises its opacity floor and uses less of the pale core, so it reads deep gold instead of a ghost.
- `beam_at(t, day)`: a slim 24 m beam that shoots up in 0.35 s and fades by 1.6 s; full by day, 0.35 strength at night. It is instance 1 of the column's MultiMesh, strength per instance in custom data, so **no new draw call or material**.
- `column_now` / `beam_now` hold what the last frame drew.

**Didn't work.** First tests read the MultiMesh's instance transforms: the headless dummy renderer doesn't store MultiMesh instance data at all (every transform reads as identity), so those checks were silently meaningless. The old bot behaviour's spark checks have the same blind spot (they "pass" on identity transforms). Tests now read `column_now` / `beam_now` and the pure functions. Next run, a cheap fix for the spark checks: keep the last spark transforms on the node too.

**Looked at.** Rendered main and this branch side by side at noon and midnight from 45 m and 15 m (llvmpipe). At noon from 45 m main shows nothing; the branch shows a gold beam over the treetops. Widened the beam 0.22 -> 0.3 m after the first look; it was a hairline in the haze. Copies in the project files (`world/level-up-daylight-*.png`).

**Tested.** Unit suite with Postgres (520 pass; 3 new in `test_world_level_up_fx.gd`: day column wider/taller with the same timing and bounded, beam height/strength/timing by day and night, `play` reads the pinned sky and an explicit day wins, beam in the column MultiMesh). Bot behaviour `world_level_up_fx.gd` alternates day and night bursts and checks the beam passes 20 m by day and is gone by `BEAM_TIME` (11 day beams per bot). Client smoke test passed. 8-bot 180 s websocket bot test: first run failed once on `gameplay_gather_v3` ("gather ended moved while standing still", bot 2 at (73, 10, -15)), nothing this change touches; the rerun passed. Flagging it as a possible gameplay flake.

**Next run.** Golden hour (#127) should land on its own. Then the milestone-level variant needs the client to pass the level; otherwise the art checks out of the bot loop, or the gather-swing impact puff.

## 2026-11-23, run: art checks out of the bot loop (ws/world/art-free-bots)

**First, #133 (level-up by day).** It had a merge conflict in this devlog only (two entries from parallel runs); merged `main` in, kept both entries in date order, unit suite passed (542), reran the 8-bot test, pushed.

**Picked** the top backlog item: move the `world_*` art checks out of the bot loop (director, art bible section 7). Fun: none a player sees directly; it buys faster, steadier bot runs for every stream (8 bots no longer each build props, bits, lanterns, avatars and icons while "playing"), and the checks got stronger, so fewer broken looks reach players.

**Built.**
- `tests/unit/test_world_walked_world.gd` (10 tests, ~3 s): every resource node's live and depleted look on its spot, every node's close-up detail inside its solid columns, a hit on every node (shell, shake, bits stay near and vanish), 3000+ client camera looks on a 6 m grid round the meadow and a step off each node there (with nodes and decoration, never inside a solid, decoration never lengthens the arm), the lamps and the bench lantern over a whole day of `WorldClock` in 10 s steps, the bench highlight in and out of range, 300 avatar seeds (limbs, pack and bedroll, finite colours), every flora spot, the sky over 1001 fractions, 24 px icons for every item plus an unknown id. Mutation-checked: changing a detail count, the back-part count or the night threshold makes three of them fail.
- `tests/bot_test/behaviours/world_ground_truth.gd`, art-free: every position in every snapshot stands on `Terrain.height` (the server clamps to it, so a gap is a desync), the server clock never runs backwards, something gatherable within 40 m of every spot bots reach, bench passes, distinct appearance seeds.
- Removed 11 behaviours: avatar_limbs, bench_lantern, closeup, day_night, deco_solids, flora, gather_fx, item_icons, lamps, resource_nodes, workbench. Asked qa (their backlog) to drop them from `art_lint_allow.json`.

**Decisions.** Whole-world unit tests over "wherever bots walked": the bots only ever touched the ~60 m round spawn, so the unit tests see more. `world_level_up_fx.gd` stays: open PR #133 edits it and touching it here would conflict; follow-up added. The two camera stats (`camera_inside_*`) went with their behaviours; nothing read them in CI.

**Next run.** `world_level_up_fx.gd` once #133 lands, else the gather-swing impact puff.

## 2026-11-23, run: ember lantern icon (ws/world/ember-lantern-icon)

**Open PRs.** None: #133 and #135 both landed.

**Picked** gameplay's request at the top of "Requests from other streams" (requests come first): draw `ember_lantern` in `ItemIcons` for Toolcraft 3's "Bench sense" recipe, and stop `test_ember_tools_are_drawn_and_burn_hotter_than_stone` failing on any undrawn `Inventory.UNDRAWN` id. Fun: when gameplay ships the lantern, the craft toast and pack slot show a proper lantern on day one, not the grey cloth bundle that says "unfinished".

**Built.**
- `ItemIcons` "ember_lantern": stone foot, two pine posts, stone roof with a carry loop, ember glass with a smoulder-tipped flame inside and a warm halo. Upright and boxy so it reads apart from the slanted torch and the wide campfire at 32 px. Tint `Palette.EMBER_CORE`. No new colour literals (only palette and existing icon constants), so qa's art-lint allowance for `item_icons.gd` is unchanged.
- `test_world_item_icons`: the UNDRAWN loop is gone (only the ember tools are checked, as asked). A `DRAWN_AHEAD` list puts the lantern through every icon check (own icon, fills the square, no clipping, distinct from every other icon); a new test checks it glows and its silhouette differs from the torch and campfire.

**Didn't work.** First draft had a pine crossbar over the glass; at 128 px the crossbar plus the triangular flame read as a letter "A". Dropped the bar and gave the flame a lopsided tip.

**Decisions.** No bot behaviour: the item doesn't exist yet, so players can't do anything new, and icons are art checks, which belong in unit tests (art bible section 7, last run's art-free bots).

**Next run.** The `world_level_up_fx.gd` move into unit tests (#133 has landed), or the gather-swing impact puff.

## 2026-11-23, run: level-up burst checks out of the bot loop (ws/world/level-up-checks-unit)

**Open PRs.** None of world's open.

**Picked** the top unticked backlog item: move `world_level_up_fx.gd`'s checks into `test_world_level_up_fx.gd` now that #133 has landed. Fun: nothing new on screen; it keeps the loudest moment of Milestone 1 (the level-up burst) looking right by checking it far harder than the bots did, and takes one more art build out of every bot, so bot runs for every stream are lighter. Plumbing, kept small.

**Built.**
- `LevelUpFx.sparks_now`: the positions of the sparks the last frame actually drew. Last run found the dummy renderer reads MultiMesh transforms back as identity, so the old bot spark checks passed whatever the sparks did. Mutation-checked: pushing sparks out to 2.6 m fails the new tests (and the old pure one).
- Three unit tests: 64 bursts frame by frame (day and night, a restart mid-burst on a quarter of them, at the meadow, 11 node spots and the 8 tier-2 landmarks), the burst lasting `DURATION` at 15/30/60/144 fps with the beam clearing 20 m, and `sparks_now` matching what's drawn.
- `world_ground_truth.gd` keeps the network part: our own `s2c_level_up` names a real skill at a level above the last one (and at most `Skills.CAP`), and every `s2c_level_up_seen` is about a player we have a snapshot position for (so the client has an avatar to burst over) within `VIEW_RANGE` + 30 m. Removed `world_level_up_fx.gd`.

**Found.** Bots see other players' level-ups from 80 to 105 m, not the 45 m I tuned the daylight beam for. Follow-up added: look at a noon burst from 100 m.

**Decisions.** "Seen without avatar" is a stat, not a failure: a level-up can race a newly joined player's first snapshot, and a flaky world check would block every stream. It read 0 on all 8 bots. Asked qa to drop the behaviour from `art_lint_allow.json` (their file).

**Tested.** Unit suite with Postgres: 587 pass. 8-bot 180 s websocket bot test passed (7 of 8 bots levelled; 1 to 4 level-ups seen per bot). Client smoke test passed.

**Next run.** The gather-swing impact puff, or the far-away level-up look check.

## 2026-11-23, run: level-up beam seen from afar (ws/world/level-up-far-beam)

**Open PRs.** None of world's open. Budget: 28 of 40 world PRs this week before this one.

**Picked** the top unticked backlog item: the bot test sees other players' level-ups from 80 to 105 m, but the daylight beam was tuned at 45 m. Fun: when anyone in the valley levels up at noon you now see a gold stroke over the trees from 100 m and know someone just got stronger, which is the "you see others progress" pull of Milestone 1.

**Looked first, on main** (llvmpipe, 1280x720, bursts at 15, 45, 100 and 150 m, 0.45 s in): at 100 m the noon beam is a faint, haze-coloured 1 px line (0.6 m wide is 0.34 degrees); the 150 m one sat behind a hill. Also found a real bug: the ground ring is an additive quad with fog on, and Godot adds the fog colour over the whole quad, so from ~15 m on the ring drew as a pale flat **square** on the grass (and a white line at 45 m).

**Built.**
- Column shader (shared by column and beam, still one draw call): in the vertex stage it widens the unit cylinder so it is never thinner on screen than `MIN_SPREAD` = 0.007 rad (about 0.8 degrees, 8 px at 720p, 12 px at 1080p). The beam (0.3 m) starts widening at ~43 m; the day column (1.1 m) only past ~160 m, so the close-up look is unchanged. `MODEL_MATRIX` already holds the MultiMesh instance transform in 4.3 (compatibility too), so the radius is its x scale.
- `fog_disabled` on the column, with its own gentle fade (`far_fade`: 1.0 to 60 m, down to 0.65 at 220 m), so a far beam stays ember gold instead of turning haze-coloured. `extra_cull_margin` 1.2 m so a widened beam isn't culled at its old bounds.
- `fog_disabled` on the ring: it is a ring again from any distance.
- `LevelUpFx.drawn_radius` and `far_fade` mirror the shader for tests; the shader's uniforms are set from the same constants.

**Tests.** Three new unit tests: steady on-screen width from 100/150/200 m (and untouched below 40 m and for the day column), the fade only falls and never under its floor, and the column/ring shaders carry the rules (uniforms match the constants, `fog_disabled` on both, cull margin covers 170 m). Mutation check: `MIN_SPREAD` 0.002 fails 3 checks. Unit suite with Postgres: 593 pass. 8-bot 180 s websocket bot test passed (8 of 8 levelled). Client smoke test passed (render budget unchanged). No new bot behaviour: nothing new on the network, and art checks belong in unit tests (art bible section 7, qa's art lint).

**Looked at after.** Same shots: the 100 m beam is a clear gold stroke over the tree line at noon, the 45 m one is a deeper gold (no haze on it), and the ring is a ring. Before/after in the project files (`world/level-up-far-noon-*`, `world/level-up-far-night-*`).

**Didn't do.** The bigger burst for named unlocks and every 10th level still needs the client to pass the level (the backlog item stays). At night the far beam reads pale grey rather than ember; follow-up added.

**Next run.** The gather-swing impact puff, or the milestone burst once the client passes a level.

## 2026-11-23, run: ember night beam (ws/world/night-beam-ember)

**Open PRs.** None of world's open. Budget: 29 of 40 world PRs this week before this one.

**Picked.** The top item (milestone burst) still needs the client to pass the level; the gather impact puff needs the client to call world on each swing's contact. The next item world can do alone is the night beam follow-up. Fun: at night, a level-up across the valley now reads as an ember stroke over the stars (you see someone just got stronger, Milestone 1's "see others progress"), instead of a grey streak you'd take for haze.

**Looked first, on main** (llvmpipe, 1280x720, bursts at 15/45/100 m, 0.45 s in, own render script in a scratch dir): at midnight all three beams are beige-grey (pixel ~(151,145,114) at 100 m). The pale core is mixed in at low alpha, and navy sky shows through most of it.

**Built.**
- Column shader: custom data g flags the beam instance (column 0, beam 1; still one MultiMesh, one material, one draw call). `night = flag * (1 - day)`. At night the beam drops the pale core and leans `NIGHT_BEAM_EMBER` (0.7) towards `SPARK_EMBER`, and its alpha is x(1 + `NIGHT_BEAM_BOOST` 0.6), still under the 0.92 cap. By day `night` is 0, so the day beam and the column at every hour are exactly as before.
- `LevelUpFx.beam_tint(day, beam, body)` mirrors the shader (rgb = ALBEDO, a = alpha factor) for tests. `column_now`/`beam_now` carry the flag because the dummy renderer drops MultiMesh custom data.

**Didn't work.** First try boosted the beam's brightness at night (ALBEDO x2.1, HDR). Filmic clips red first, so the ember turned lemon/olive yellow. Switched the boost to opacity instead; the hue holds. Noted in a comment so nobody tries it again.

**Tests.** Two new unit tests in `test_world_level_up_fx.gd`: the column colour and opacity are unchanged at day 0/0.5/1, the day beam equals the column, the night beam composited over the navy sky at its real far alpha is clearly more saturated and ember-hued (hue < 0.11) than before, no HDR values, and the tint eases with no jump at dusk; and the shader carries the rule (beam flag 1, column 0, uniforms from the constants). Unit suite with Postgres: 607 pass. 8-bot 180 s websocket bot test passed (276 s). Client smoke test passed (render budget unchanged: 609,931 triangles). No new bot behaviour: nothing new on the network, and art checks belong in unit tests. No mutation run this time (the session blocked the scratch revert step); the hue check fails by construction if `NIGHT_BEAM_EMBER` is 0, since the old colour is the "was" side of the same comparison.

**Looked at after.** Midnight: the 15 m and 45 m beams are deep amber, the 100 m one an ember stroke (~(185,133,64), was (151,145,114)). Noon: no visible change (1.6k of 920k pixels differ by more than 8/255, all shimmer and motes timing). Before/after in the project files (`world/level-up-night-beam-*`).

**Next run.** The gather-swing impact puff needs a client call per swing: build world's half (`NodeProps.play_impact(root, id, point)` plus a pure contact-point helper) and file the client request, or the dusk look check added to follow-ups.

## 2026-11-24, run: depleted nodes breathe no sparks (ws/world/depleted-motes)

**Open PRs.** None of world's open. Budget: 30 of 40 world PRs this week before this one.

**Picked.** The milestone burst and the gather impact puff both still need a client call; the tier-2 landmark tuning needs playtest eyes more than code. The motes follow-up is world-only: a felled ember ash or a drained seep kept breathing sparks all night. Fun: at night the sparks over the valley now point only at things you can gather right now, so the motes become a real "go here" signal instead of a lie (art bible: "if it glows ember, you can use it").

**Built.**
- `Motes.set_dark(world, id, dark)`: shrinks that anchor's High-sized slots (`Motes.slots(a, count)`, index `m * count + a`) to size 0 in custom data, and restores the live custom data (kept in the node's `customs` meta) on regrowth. Still one MultiMesh, one draw call, nothing rebuilt, the quality count is untouched. `Motes.is_dark` reads the state (the dummy renderer drops custom data, so tests read the `dark` meta).
- `NodeProps.set_depleted` calls it on its parent (the World), so the client's existing calls (join sync and `s2c_node_state`) drive it with no client change. Safe for pines and outcrops (no anchor), unknown ids, and a NodeProps without a parent.

**Tests.** `test_world_depleted_motes.gd` (4 tests): slots partition the pool and sit by their anchor; depleting an ash, a seep and an old ember ash puts each out and regrowth relights only that one; non-ember nodes and missing worlds are safe; the pool, draw call and quality count are unchanged and the live look is kept. Mutation check: removing the call in `set_depleted` fails 4 checks. Unit suite with Postgres: 633 pass. 8-bot 180 s websocket bot test passed (275 s). Client smoke test passed (render budget ok). No new bot behaviour: nothing new on the network, art checks belong in unit tests.

**Looked at.** Midnight, felled old ember ash 397: on main a plume of sparks still rose over the stump; now none (`world/depleted-motes-night-before-after.png` in the project files). My scratch camera framing was off (far, not on the stump), but the plume's disappearance is the whole difference between the two frames.

**Didn't do.** The plume goes out at once on the last hit; NodeFx's burst covers it. A die-out (sparks in the air finish rising) needs a per-anchor time in the shader; follow-up added.

**Next run.** Still waiting on the client for the milestone burst and impact puff. Otherwise the noon grass saturation follow-up or the mid-distance tree mesh.

## 2026-11-24, owner-directed: grounded art direction (claude/grounded-art-direction)

**Why.** The owner played the build and said the look is "cheesy and looks silly"; they want it heavily inspired by the grounded survival-crafting MMO genre, in low poly, clearly ours, legally safe. Rewrote `docs/art_bible.md` around five pillars and a named "what reads as cheesy" list (section 11), and did a first pass on the worst offenders.

**Built.** Palette: olive and straw grass, dark moss forest floor, dark spruce pines, weathered bark, rust ash crowns (`ASH_LEAF_DRY` for variety), deeper water, old snow; `Palette.CLOTH`, `HAIR`, `skin()`. Ash scatter: thicker trunks, two lopsided lobes per crown (6x2 sphere, so triangles stay in budget). Avatars: earthy cloth, a hood instead of the pointed hat, hair on every non-hooded head (no rng draw added, old seeds keep their draws), head radius 0.24 -> 0.19, quiet eye sockets. Sky: dusty blue keys, `DAY_AMBIENT` 0.36, a whole-frame grade (saturation 0.92, contrast 1.10). Night: moonlit flat ambient (`ambient_color`, `NIGHT_SKY_SHARE`), `NIGHT_LIGHT` 0.55, shader `night_shade` 1.4 so figures turned from the moon are blue-grey, not black. Level-up column translucent (alpha cap 0.92 -> 0.62), 16 sparks, light 1.8.

**Didn't work.** One fat flattened crown lobe read as mushrooms; taller lobes plus a lower side lobe read as trees. 7x3 lobes x2 put night primitives at 518k (ceiling 500k); 6x2 lobes land at 480k. Shrinking the level-up column's radius breaks the "readable at 45 m" tests, so only its opacity changed. In the Compatibility renderer the sky ambient is near nothing at night, so ambient tweaks alone did not lift dark cloth; the shader's night shade did.

**Tests.** Unit 678 pass (no Postgres here). Client smoke passes: primitives 449k noon / 480k night, style baseline rewritten on purpose. Before/after shots in the project files (`art-direction/`).

**Next.** Backlog top item: ground cover patches, wilderness lanterns, level-up sparks, 6-head characters, node ash crowns. Check dark cloth at night on a real GPU (Forward+), CI only sees software GL.

## 2026-11-24, owner-directed: character overhaul (claude/character-overhaul, stacked on the grounded art direction)

**Why.** Owner: "our dudes look fat and silly". The wanderer was a 0.64 m wide capsule about 3.5 heads tall on stubby legs.

**Built.** `AvatarBuilder.parts()` rebuilt as a lean 1.78 m adult about 7 heads tall (constants at the top of the file): a tapered, flattened chest (parts carry `scl` now), a skirt and belt, two-piece arms (sleeve, bracer, hand) and legs (thigh, shin, tall boot, foot), neck, nose, eye sockets, a hood or hair with an optional felt cap, a wool mantle, a chest strap, a pouch and a knife, a framed pack and bedroll inside the arms' swing. The rng draws are unchanged (skin, then style), so every seed keeps its skin, headwear and cloth. `build()` merges each group (body, four limbs) into one mesh (`merged()`), so an avatar is 5 draw calls, not 16 or the 30 the new parts would have been; frame draw calls at spawn 289 to 265.

**Didn't work.** The first build made each part its own node: 316 draw calls at night, over the 300 ceiling with one avatar on screen. Merging fixed it. A hood centred on the head hides the face; set back 6 cm it frames it.

**Tests.** Unit 680 pass (new: lean-adult proportions, merged meshes keep every vertex and colour). Client smoke passes (draw calls 251 noon / 265 night, primitives 449k / 481k). Shots from five angles, day and night, in the project files (`art-direction/characters/`).

**Next.** Client: retune `WalkAnim` for long legs (filed). World: a little build and height variety, beards, two mantle cuts, inside the 5-mesh, 2,000-triangle budget.
## 2026-11-24, run: grazer models (ws/world/grazer-models)

**Picked.** "Procedural critter models" (grazer part). It sat low in the backlog as Milestone 2 build-ahead, but gameplay's two requests made it the top open request from another stream: the herds are on the wire since protocol v6 (#158) and the client has nothing to draw them with. Requests come first, and a living herd past the meadow is the most new fun on my list. **What a player will feel:** the hills outside the meadow are alive, and a herd reads at a glance: heads down means creep closer, a head snapping up means freeze, a white rump bounding over the hill means you rushed it.

**Built.** `Grazers` (`game/procgen/grazers.gd`), a small deer-like grazer, ~1.27 m at the withers, ~1.3 m long: fawn coat, cream belly and pale rump, dark hooves, muzzle and eyes (three new `Palette.GRAZER_*` colours, no literals in the file), tall ears, a short tail.
- Three MultiMesh layers (bodies, head-and-neck, legs with 4 instances per grazer) on Emberlight's shared `solid` material: 3 draw calls and no new material whatever the herd size; capacity 48 (21 today). 620 triangles a grazer (13k for every grazer in the world). Layers stay hidden until fed.
- Poses as pure maths (`pose_for`, `xforms`): graze (head down, slow nibble), alert (head high), amble (diagonal walk), return (bigger trot with a bob), flee (bound: front pair and back pair half a cycle apart, the body leaps and pitches), rest (body down, legs tucked and shortened). The body tilts with the slope front to back (`ground_basis`).
- Client API: `build()`, `feed(root, entries)` with the wire list as it arrives, `tick(root, delta)`. Smoothing lives here so the client's job is three calls: exponential follow (7/s) between the ~5 updates a second, snap past 12 m, facing turns at 6/s, gait phase advances by the distance really travelled (no foot sliding, no treading water when stopped), pose blends at 5/s, but `alert` at 14/s so the freeze cue is instant. Request filed in the client backlog.

**Tried.** First cut was 1,072 triangles (7x4 spheres, 6-sided cylinders with a middle ring); 6x3 spheres, 5-sided ring-less cylinders and a box muzzle tip brought it to 620 with no visible change at 7 m.

**Tests.** `test_world_grazers.gd` (9 tests): cheap and on the shared material; hooves on the ground in every standing pose; poses read (muzzle under 0.6 m grazing, over 1.5 m alert, lying body low with legs above ground); walk pairs and the bound; feed/tick follow the wire (glide, snap, removal, empty list, plain Arrays, unknown state); the head is up within a quarter second; legs don't move when the body doesn't; coat tints vary but stay near white; slopes tilt the body. Unit suite with Postgres: 661 pass. 8-bot 180 s websocket bot test passed (274 s). Client smoke test passed (nothing drawn there yet: night 289 draw calls, 463k primitives, unchanged). No new bot behaviour: nothing new on the network, and art checks belong in unit tests (art lint).

**Looked at.** Noon from 7 m and 22 m and midnight from 5 m, all six states side by side at the first herd's home (`world/grazers-noon.png`, `world/grazers-noon-22m.png`, `world/grazers-night.png` in the project files). Noon: warm fawn reads well against the green hill and the pines. Night: dark silhouettes whose pale rumps catch the moonlight, which is right for animals (no ember on living things).

**Next run.** Nothing shows in game until the client wires the three calls. Then: the dust kick on `flee` and an idle ear flick (follow-ups added), and check the smoke test's draw calls once a herd is in a spawn shot.

## 2026-11-24 (run 2): grazer PR #160 back in line with main

**Why.** #160 went into conflict: the client shipped its own placeholder grazers (#161, `HerdView` + `GrazerFigures`) while #160 waited, and both PRs edited the same request lines in `docs/workstreams/client.md` and `world.md`. Fixed it in this run rather than starting a new item, because a living herd is the biggest fun on the world list and it should land.

**What changed.** Merged `main` in (no rebase). Kept main's request text and marked gameplay's two and the client's one as done/answered. Answered the client's ask directly: `Grazers.part_xforms(pos, yaw, state, gait_phase, gait, size)` has the same signature and `{body, head, legs}` result as `GrazerFigures.part_xforms`, so the client can swap in `Grazers.meshes()` and keep `HerdView`, its dust and its snort. It calls the same `pose_for`/`xforms` maths, with the slope-following ground basis. No pose blending through that path (the client's `HerdView` owns smoothing), so a state change snaps there; `Grazers.feed/tick` still blends if the client prefers it. One test added (`test_part_xforms_is_a_drop_in_for_the_client_placeholder`).

**Tests.** Unit suite with Postgres: 688 pass. 8-bot 180 s websocket bot test passed (276 s). Client smoke test passed (render budget ok; `Grazers` isn't drawn by the client yet, so nothing on screen changed).

**Next run.** If #160 has landed, the client's swap is theirs. Otherwise: noon grass saturation or the mid-distance tree mesh.

## 2026-11-24 (run 3): lantern flames flicker (ws/world/lantern-flicker)

**Picked.** #160 (grazers) has landed. The two top items (milestone level-up burst, gather impact puff) still need a client call. Next on the list was the mid-distance tree mesh, but it adds one draw call per visible chunk and night headroom is 11 (289 of 300); it is a perf item players don't feel, and it needs a careful measuring run of its own. The lantern flicker is world-only, small, and finishable here. **What a player will feel:** coming back to the meadow at night, the eight lanterns and the bench lantern look like real flames: the light pools on the grass breathe, each on its own rhythm, instead of sitting there like electric bulbs.

**Built.**
- `Lamps.flicker(seconds, index)`: pure maths, three sine waves (7.3, 17.3 and 2.9 rad/s) with a golden-angle offset per lantern. Stays inside 1 +- 0.07 (`FLICKER_DEPTH` 0.14) and averages 1, so a night is exactly as bright as before.
- `Lamps.flicker_lights(world, seconds)`: sets `light_energy = steady * flicker` on every lit meadow lantern light and the bench light (index `COUNT`). `apply_glow` (both `Lamps` and `Workbench`) now stores the steady level as `steady_energy` meta on each light. Lights that are off, or that no repaint has set yet, are left alone.
- `DayNight._process` calls it every frame on the same clock as the heartbeat (`now_world_seconds`, so every player sees the same flames), and `apply` calls it right after `apply_glow` so a 0.25 s repaint never shows one steady frame (a ~5% blip four times a second would have read as a tick).
- Cost: 9 `light_energy` sets a frame at night, none by day. No new nodes, materials or draw calls; no colour literals (art lint unchanged).

**Decisions.** Lights only, not the glass: the lantern glass is one shared material across all nine lanterns, so wobbling `emission_energy` would make them all flicker in lock step, which looks worse than steady glass with the heartbeat. Per-lantern glass flicker needs a phase in instance custom data in the `glow` shader; follow-up added. No colour shift with the flicker, because a second flame colour would be a new literal for the art lint and the energy swing alone reads.

**Tests.** `test_world_lantern_flicker.gd` (5 tests): range and mean over 9 lanterns x 100 s; under 2% change per 60 fps frame (worst is about 1.1%); neighbouring lanterns aren't in step (correlation under 0.8); built world lights follow their own flame and re-flicker around a new steady level after a repaint; nothing changes by day or before the first repaint, nothing is created, safe on null and partial worlds. Mutation check: making `_flicker_one` a no-op fails 10 checks. Unit suite with Postgres: 716 pass. 8-bot 180 s websocket bot test passed (278 s). Client smoke test passed (render budget ok). No bot behaviour: nothing on the network.

**Didn't do.** No screenshot pair: a +-7% light swing doesn't show in two stills, and the smoke shots are stills. Worth a look in a real night playtest; if it reads too subtle, raise `FLICKER_DEPTH` to 0.2 (the strobe test allows it).

**Next run.** Milestone burst and impact puff still wait on the client. Otherwise the noon grass saturation follow-up (qa's noon style baseline exists now) or the mid-distance tree mesh with a draw-call measurement.

## 2026-11-24 (run 4): Low draws less far (ws/world/low-draw-distance)

**Picked.** qa's open request "Low barely draws less" (requests come before the backlog). The top backlog items (milestone burst, gather impact puff, ember-tool sparks) still need a client call. **What a player will feel:** on an old laptop with Graphics on Low, the game runs noticeably smoother (fewer hitches while turning the camera across the valley), and the meadow they actually play in looks the same.

**Built.**
- `Chunks.RANGE_SCALES` (Low 0.5, Medium and High 1.0) and `Chunks.range_scale(level)`. `cut_for(range, chunk, scale)` scales the layer's range but not the half-diagonal padding, so nothing inside the shorter range is ever cut.
- `Chunks.quality_range_scale()` reads `Quality.level` by path (`q.get("level")` on the loaded script works in 4.3), 1.0 where `client/` isn't exported, like `Flora.quality_density`.
- `Chunks.build` and `NodeProps._chunked` tag each chunk with its range and chunk size (`set_range`) and cut it for the current level. `Chunks.apply_range_scale(root, scale)` redoes every tagged chunk under a node.
- `Chunks.RangeWatch` (added by `WorldBuilder.build` under the world root) polls every 0.5 s and rescales the whole world when the Graphics setting changes.
- No new nodes drawn, no materials, no colour literals.

**Measured** (client smoke, noon spawn, Low vs Medium): at 0.7, primitives -3%, draw calls -7%, frame -15%. At 0.5, primitives -11% (440k -> 394k), draw calls -14% (275 -> 237), frame -25% (152 -> 114 ms software). I put the Medium, Low 0.7 and Low 0.5 shots side by side: the three look the same, because the far tree line is mostly the whole-world resource-node trees plus haze. So 0.5. The scene triangle count doesn't move (visibility ranges hide, they don't build less), which is why qa's `min_saving` on scene triangles still only sees flora's -11%.

**Didn't do.** The node tree layers are whole MultiMeshes and still draw everything on Low; chunking them costs draw calls, follow-up added. No bot behaviour: nothing on the network, and the art lint forbids procgen in bot behaviours.

**Tests.** `test_world_low_ranges.gd` (5 tests): scales per level and clamping; Low cuts nearer for every ranged chunk and node layer but keeps the padding; whole landmark layers never cut; `Chunks.build` and `NodeProps.build` on Low use the Low cut and `apply_range_scale` puts it back; `RangeWatch` follows Low and High within one poll. Unit suite with Postgres: 731 pass. 8-bot 180 s websocket bot test passed (277 s). Client smoke test passed (render budget ok, style check ok).

**Next run.** qa can raise its Low gate. Then the noon grass saturation follow-up or the mid-distance tree mesh.

## 2026-11-24, less blocky, low-res characters (PR #171 follow-up)
- Owner asked for characters that look less blocky and more "low res". Every body part is now a smooth `loft()` (rings of width/depth along y) or a low-segment ball, no boxes or cylinders. About 2,340 triangles a character, 5 draw calls, unchanged.
- Low-res feel comes from maths in the Emberlight shader: object-space texel grain (`texel_size` 0.055 m on bodies, 0.4 m on terrain, ±9%/±7% brightness). No textures imported.
- First loft pass had inverted winding (back faces drawn, faces looked like masks). The avatar test now checks winding and outward normals.
- The light ramp is now two soft steps instead of one hard band, so rounded shapes read as rounded.
- Next: animation thread builds on `AvatarBuilder.parts()/merged()/rig()`; upper arm/forearm and thigh/shin are separate parts ready for elbow and knee pivots.

## 2026-11-23 — night-lighting-fix

## Night lighting fix (owner playtest 2026-11-24, PR #181)
- Bug: a pale cyan, stair-stepped pool over Spawn Meadow at night on real GPUs. Emberlight's light() added SHADE for every light. In Forward+ a local light's light() runs over whole cluster tiles, including where ATTENUATION is 0, so lanterns tinted whole cluster cells. CI (opengl3, no clusters) only showed a general cyan wash. Now only directional lights paint SHADE. #169's night_shade 1.4 would have made the bug 4x worse.
- To see Forward+ locally: run the client with `--rendering-driver vulkan` and `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` (lavapipe). The CI smoke can't show cluster artefacts.
- Lanterns: attenuation 2.0, range 9, energy 2.6, so they make separate pools. Seeps: one shadowless, distance-faded OmniLight each (NodeProps.SEEP_LIGHTS), lit by Lamps.apply_glow, flickering, dark when depleted. Moon rim x2.5 at full night (`night_rim`). Draw calls unchanged (night 292).
- Next: the style baseline's night numbers are stale (luma 0.18 recorded, about 0.11 now). Re-baseline once the grounded look settles.
- After #169 merged: CI's night style check failed (sat_mean 0.68 -> 0.93). The old night baseline was measured with the lantern SHADE wash, which on the Compatibility renderer showed as a cyan-green cast that propped up the night. I rewrote the night baseline on purpose (see style_baseline.json _doc). In Compatibility the night is now near black for pines and figures. I tried weighting the lanterns' SHADE by ATTENUATION instead of dropping it, and that didn't change the Compatibility shot. I also turned every lantern off, and it was just as dark. So the moon and ambient are what's weak there (pines and avatars get no directional light() at all in a +3 red test), not light limits. Forward+ looks right.

## 2026-11-24 — ground-cover

## Ground cover patches (ws/world/ground-cover)

**Picked.** Top backlog item, owner direction 2026-11-24 (grounded art), step (1): ground cover. Steps (2) lanterns and (3) level-up sparks are next. **What a player will feel:** walking out of Spawn Meadow, the ground has a story (a damp mossy hollow, a sunny straw-coloured rise, a scuffed patch of earth), so the valley reads as a real, old place instead of a flat green carpet.

**Built.**
- `Palette.MOSS`, `DRY_GRASS`, `BARE_EARTH` (all under 0.45 saturation) and `Palette.ground_at(x, z, h, slope, jitter)`: `ground()` plus seeded cover. `Palette.ground()` is unchanged for its other callers.
- `Palette.cover_weights(x, z, h, slope)`: two FastNoiseLite fields seeded from `WORLD_SEED` (cover ~38 m, earth ~22 m). Moss and dry grass are the two ends of one field so they never fight; moss is biased up in the forest band (h 5 to 7 blend) and near the lake shore, dry grass up on the open valley. Bare earth is its own field with a small slope bonus. Each blend capped (`COVER_MAX` 0.65, `EARTH_MAX` 0.6) so the base grass always shows through. Shore, rock (slope > 0.55 or h > 13) and snow get nothing.
- `TerrainMesh._tri` calls `ground_at` with the face centre. Still flat-shaded per face, still one material; build time unchanged within noise (1.84 s).

**Tried.** First pass used narrow smoothstep bands (0.10 to 0.55) and a 14 m earth field: a 1 m step changed a weight by up to 0.43, which reads as hard-edged blotches. Wider bands and a 22 m earth field bring it under 0.2 per metre. `COVER_MAX` 0.55 was almost invisible at the spawn camera; 0.65 reads without turning into a quilt.

**Measured.** Over a +-300 m grid of grassland: moss on ~22%, dry on ~14%, earth ~11%, plain base grass ~25%. Smoke style: noon sat_mean 0.296 -> 0.286, warmth 0.113 -> 0.106, luma 0.536 -> 0.521 (a touch flatter and earthier, as intended; well inside the baseline, so not rewritten). Render budget unchanged (vertex colours only).

**Looked at.** Noon, golden hour (0.29) and midnight from the spawn camera, before and after (project files `world/ground-cover/`). The spawn view is subtle: a straw rise and an earth patch to the right of the bench. Honest note: from the low action camera the patches read most on the mid-ground; a higher shot over the valley would show them better.

**Tests.** `test_world_ground_cover.gd` (6 tests): tokens are muted earthy naturals; the meadow has moss, dry and earth patches in sensible shares with plenty of plain grass; under 0.2 change per metre and never full cover; forest mossier, open valley drier; shore, rock, cliff and snow untouched; deterministic and a built chunk shows several tones on one material. No bot behaviour: nothing on the network, and the art lint keeps procgen out of bots. Unit suite with Postgres: 780 pass. 8-bot 180 s websocket bot test passed (276 s). Client smoke passed (style and render budget ok).

**Next run.** Wilderness lanterns (timber posts, iron and horn lanterns), then rounder level-up sparks.

## 2026-11-24 — hunt-drop-icons

## Hunt drop icons (ws/world/hunt-drop-icons)

**Picked.** Gameplay's open request in `world.d/from-gameplay-first-hunt.md` (requests come before the backlog): icons for `hide` and `raw_meat`, which wait in `Inventory.UNDRAWN` and hold back the kill toast. The owner-direction art steps (wilderness lanterns, level-up sparks) are next. The client's knee/elbow pivot request touches `AvatarBuilder`, which two open owner PRs (#196 fuller characters, #192 skinned animation) are rewriting right now, so I left it for after they land rather than build on code about to move. **What a player will feel:** bringing down a grazer pays off on sight: the pack and the toast show a hide and a cut of meat, not two grey "unknown" bundles.

**Built.**
- `Palette.HIDE_FUR`, `HIDE_FLESH`, `RAW_MEAT`, `MEAT_FAT` (with comments). No colour literals added to `item_icons.gd` (art lint count unchanged).
- `ItemIcons` recipes: `hide` is a ragged fur-up pelt with two leg flaps, fur strokes, the top corner turned back to show the pale flesh side, and a dark hide tie. `raw_meat` is a thick cut with a fat rim, marbling streaks and a bone cross-section. Neither has a halo; `tint()` gives each its own colour.

**Tried.** The first meat put the bone top left with streaks below it, and at 128 px it read as a face (bone = eye, streaks = mouth). Moved the bone to the lower right edge and ran every streak one way. The first hide's flesh corner was too close to the fur at 48 px; lightened `HIDE_FLESH` and darkened `HIDE_FUR` a touch.

**Looked at.** Row of every icon at 128 and 48 px, plus a 256 px close-up: project files `world/hunt-drop-icons-row.png` and `world/hunt-drop-icons-close.png`. No world screenshots: nothing in the 3D world changed.

**Tests.** `test_world_item_icons::test_hunt_drops_are_drawn_earthy_and_never_glow` (own icon, no halo, no ember-bright pixels, own tint, meat dark red off ember's hue, hide muted). The existing fill, margin and distinctness tests pick both up automatically through `Inventory.UNDRAWN`. No bot behaviour: nothing new on the network (the drops are gameplay's, already in their bot test), and the art lint keeps procgen out of behaviours.

**Next run.** Gameplay moves the two into `ITEMS` (request filed). Then wilderness lanterns (owner art step 2), or the client's knee/elbow pivots if #196 and #192 have landed.

## 2026-11-24 — kingdom-generator

## Kingdom generator v1 (ws/world/kingdom-generator)

**Picked.** Top of the backlog: owner direction 8, Phase 1 part 1, the kingdom generator. Gameplay part 3, client parts 1 and 3 and qa part 3 all wait on it. The night-on-Compatibility bug is second; it stays next. **What a player will feel:** nothing yet on the live world (on purpose, it stays Ashgrove). This unblocks the day every world is a new kingdom to explore, with roads to follow and ruins whose danger you can read on the map before you go.

**Built.**
- `WorldGen` (`game/shared/worldgen.gd`, world owns it): the config `{seed, size_m, gen_version}` with `configure`, `apply`, `reset`, `config` and `parse("seed:gen:size")` (sizes by number or `small`/`medium`/`large`). Plain data and pure functions; nothing visual, so the server can read it (art lint passes).
- `gen_version` 0 is Ashgrove: `Terrain.height` keeps its exact old code path, so it is bit-identical (a test compares against a frozen copy of the old formula). Version 0 ignores seed and size. `Terrain.water_level()` and `clamp_to_world()` follow the config (unchanged numbers on 0).
- `gen_version` 1, the kingdom, built once per config in a fixed order: rim (60% coast on one side, else hills all round), spawn (inland, a quarter turn from the coast, the calmest of 24 candidates), lakes (in low ground, away from spawn), one river (a spring in the rim to the sea or the main lake, meandering, kept off the spawn plot), ruins (castle first on the far side, then grades 3, 2, 1 in distance bands from spawn; every world has a burned farmstead and an abandoned village), and roads (a spanning tree over spawn and ruins plus one loop). Height = uplift-driven lowlands and hills with ridges, rim hills, sea, lake beds and a river bed, land bumps fading along roads, then flat pads for spawn and each ruin.
- River and road distances are baked once into 4 m rasters by stamping each segment only into its own box, so `height()` stays cheap (a 1.5 km layout plus ~1,000 node spots in about 0.3 s).
- Biomes: forest, moor, farmland (wild fields), stone hills, plus water, shore and snow. `node_spots()` places nodes on a jittered 12 m grid by each biome's density and mix, off roads, rivers and ruin pads, 6 m apart, with the same 7-node starter ring around spawn as Ashgrove. Ordered and stable per config, so gameplay can use the index as the id.
- `WorldMap` (`game/procgen/world_map.gd`): paints the configured world as a small relief map (biome colours, north-west light, water, roads, ruin discs by grade, spawn). New `Palette.MAP_*` tokens; no colour literals outside the palette. Client's map item can show it as is.

**Tried and fixed.** First pass placed no castle at all: the river raster was capped at 60 m but the castle asked for 78 m of clearance, so every candidate "failed" the river check. Then larger worlds had dry river stretches near spawn, because the spawn plot's 70 m blend (and ruin pads' blends) lifted the river bed. Now the river keeps clear of the plot's blend, and each ruin's blend stops short of the nearest water. Swept seeds 1 to 40 plus two big ones at 1000, 1200 and 1500 m: every check passes on all of them.

**Looked at.** Maps of seeds 1 to 5 next to Ashgrove (project files `world/kingdom-generator/`). Reads like a kingdom: coast or ring of hills, one river, roads joining small pale grade 1 marks near spawn out to the big dark red castle. Honest notes: stone hills are about a quarter of the land and read as grey blobs with hard edges on the map; the highland worlds have little water (lakes only, ~2%); snow shows only on the rim's corners. No 3D shots yet: the world builder still sizes everything from `GameConfig.WORLD_HALF_SIZE` (part 2, chunks) and the client's `--world` flag isn't on `main`.

**Tests.** `test_world_worldgen.gd` (8 tests): Ashgrove default and bit-identical (also after visiting a kingdom); parse and apply; same seed same world, different seeds differ; five seeds each have a dry flat spawn, water, a river that holds water, every node kind (and all reachable on foot by flood fill), the full starter ring, a ruin of every grade, both must-have set pieces, grades further out in order, roads to every ruin, and every ruin reachable on foot; node spots stay off water, roads and pads and 6 m apart, ruin pads are flat; bigger worlds have more ruins and nodes; layout under 2.5 s; the map paints water and all four grade marks. No bot behaviour: nothing is on the wire or playable yet (gameplay's config bump and part 3 make it so; qa's part 3 runs bots on a generated world).

**Next run.** The Compatibility night bug. After that, part 2 (chunks), which also swaps `GameConfig.WORLD_HALF_SIZE` for `WorldGen.half_size()` in the world builder, so the client's `--world` flag can show a kingdom in 3D and I can tune ground colours and flora for its heights.

## 2026-11-24 — kingdom-dressing

## A generated kingdom dresses itself (ws/world/kingdom-dressing)

**Picked.** Requests from other streams come first, and gameplay's (`world.d/from-gameplay-kingdom-placement.md`) was open: the server now puts nodes, herds and the bench on a generated kingdom, but the meadow dressing still centred on `GameConfig.SPAWN_POINT` and sized itself by `GameConfig.WORLD_HALF_SIZE`. Rendering seed 11 from main showed how bad that is: the 512 m Ashgrove terrain chunk floating in fog, no ground at the kingdom's spawn at all, lanterns 330 m away at the origin. The Compatibility night bug stays next. **What a player will feel:** the first time a kingdom runs, they spawn in a lantern-lit meadow next to the bench, and look out over forests that sit where the map says forest, with roads and ruin grounds left open to walk to.

**Built.**
- `Lamps.positions()`, `Workbench.spot()`: centre and face on `WorldGen.spawn_point()`, seeded by the world's seed.
- `WorldBuilder`: terrain and water plane span `WorldGen.half_size()`.
- `Props.scatter()`: Ashgrove keeps its exact code path. A kingdom goes to `_scatter_kingdom`: count scaled by area (`count_for_world`: 0.55 of Ashgrove's density, capped at 9,000), kept per biome (forest 1.0, stone hills 0.32, moor 0.16, farmland 0.10), kind by biome (ash and pine in forest, pines higher up; pines and rocks on stone hills and moor; lone ashes on fields), never on water, shore, snow, within 24 m of spawn, on the king's roads (+2.5 m) or a ruin's pad (+4 m, room for the ruin kit). Seed 11 at 1.2 km: 5,438 items in 0.4 s.
- `Flora`: seed, half size and spawn from `WorldGen`; the cache follows the config (like `ResourceNodes`); on a kingdom, boulders go on forest and stone hills, flowers on fields and moor, roads and ruin pads stay clear, counts scale by area (birches by its square root: shores grow with the water's edge), and 20 tries per spot instead of 60.
- `Palette.ground_at`: on a kingdom, colour comes from the biome (`_kingdom_ground_at`): forest floor, straw-olive meadow on farmland, brown heath (`GRASS` toward `MAP_HEATH`) on moor, thin grass over stone on stone hills, rock on steep slopes, snow only past `WorldGen.SNOW_LINE`. Ground cover patches as on Ashgrove. Before, Ashgrove's height bands painted everything over 17 m (all of the 30 m rim) as snow.

**Ashgrove is bit-identical.** Hashed Props, Flora, Lamps and Workbench outputs on main before touching anything and froze them in `test_world_kingdom_dressing`; they match after a trip to a kingdom too.

**Looked at.** Seed 11, 1.2 km, noon, golden hour, night, from the lantern ring and from 45 m up, before and after: project files `world/kingdom-dressing/`. Spawn meadow with lanterns and bench, a forest edge on two sides, a dark-moss forest band against lighter fields from above, a thin strip of real snow on the far peaks. Night reads (Forward+ was not available here; the shots are opengl3).

**Honest notes / didn't work.**
- Birches: only 60 on seed 11 (Ashgrove has 260). Random sampling rarely lands on the thin shore band, and the 20-try cap stops it. Fine for now; better is to sample along `WorldGen.lakes()` and `rivers()` directly.
- Kingdom flora takes ~1.9 s (biome lookups on every try). With the terrain at 1.2 km (about 5x Ashgrove's chunks) a kingdom's world build is slow; part 2 (chunks) is what fixes startup. Not live yet, so not a player problem today.
- Biome edges are hard lines on the ground (the moisture threshold in `biome_for`), most visible from above. A soft blend over ~15 m in `_kingdom_ground_at` would help.
- No bot behaviour: nothing new is playable or on the wire; the client doesn't load a kingdom yet (client's `--world` flag).

**Next run.** The Compatibility night bug.

## 2026-11-24 — compat-night

## Night on the Compatibility renderer (ws/world/compat-night)

**Picked.** Next on the backlog after the generator and the kingdom dressing: night near black on opengl3 (CI's smoke shots and any player whose GPU has no Vulkan). **What a player will feel:** on an older or Vulkan-less machine, night is a moonlit blue meadow where you can see the pines, the path and your friends, instead of a black screen with lanterns floating in it.

**Root cause.** Not lighting. Godot 4.3's Compatibility renderer treats a spatial shader's `ALBEDO` and `EMISSION` as **sRGB** and linearises them itself (`drivers/gles3/shaders/scene.glsl`, "Convert colors to linear", a cubic approximation in `tonemap_inc.glsl`), and it leaves `source_color` uniforms in sRGB. Forward+ and Mobile take `ALBEDO`/`EMISSION` as linear, and linearise `source_color` uniforms on upload. Every one of our shaders writes linear colours (`Emberlight.paint()` stores vertex colours linear, palette constants are baked with `srgb_to_linear()`), so on Compatibility every colour was linearised twice: a mid tone kept about a fifth of its brightness. By day the bright key hid it (just darker, more saturated); at night everything sits in the tonemapper's toe and went near black.

How I found it: installed `mesa-vulkan-drivers` here, which gives a working **Forward+ on lavapipe** next to opengl3 on llvmpipe, same machine. Then bisected with a scratch scene: grey albedo matched on both renderers, vertex colours and constant emission did not; unshaded swatches (0.02 to 1.0) showed opengl3 putting out exactly `srgb_to_linear` of what Forward+ put out. Reading the 4.3 GLES3 shader source confirmed it.

**Built.**
- `Emberlight.srgb_output()`: true on Compatibility (no `RenderingDevice`, not headless). `RenderingServer.get_current_rendering_method()` doesn't exist in 4.3, and the shader preprocessor's `CURRENT_RENDERER` check broke `#endif` parsing in my test, so the choice is made in GDScript when the shader source is built: `compat_define()` prepends `#define COMPAT_SRGB`. Forward+ and Mobile get byte-identical shaders to before.
- `COMPAT_GLSL`: `compat_decode` (Godot's own cubic) and `compat_encode`, its exact inverse (quadratic first guess, three Newton steps). The usual pow approximation of linear to sRGB left the darks up to 60% off, which is exactly where night lives. A GDScript mirror is unit tested down to linear 0.0005.
- Emberlight (every world surface, terrain, avatars, node props): on Compatibility, `emission_color` is decoded to linear first, then `ALBEDO` and `EMISSION` are encoded once at the end of `fragment()`. Motes and the level-up sparks (linear constants and instance colours, unshaded) encode their `ALBEDO` too.
- `COMPAT_ALBEDO = 0.5`: even with colours right, lit surfaces still came out brighter on Compatibility than on Forward+ (its sky ambient differs; I didn't find exactly where). Scaling only the lit paint brings the spawn shot to Forward+'s brightness: centre luma at night 0.22 vs 0.26, golden hour 0.55 vs 0.54, noon 0.71 vs 0.64.

**Numbers (same night shot, centre luma).** opengl3 before 0.06, after 0.22; Forward+ 0.26. CI smoke night shot luma 0.05 -> 0.19. Before/after/Forward+ triptychs at night, golden hour and noon: project files `world/compat-night/`.

**Style baseline rewritten on purpose** (`tests/client_smoke/style_baseline.json`, as its `_doc` allows for a world PR that changes the look; reason appended there). Night luma 0.05 -> 0.19, noon 0.54 -> 0.67.

**Honest notes / didn't work.**
- Every earlier art pass that was tuned from opengl3 shots (all of mine since this container had no Vulkan) was tuned against colours that were too dark and too saturated. Players on Forward+ always saw the brighter, softer version. From now on the CI shots show what they see.
- Night `neon_share` is now 0.19 on CI (the art bible wants at most 0.10): the ember-ash crowns read saturated orange-red at night, on Forward+ too. It was hidden by the darkening. Follow-up filed.
- Noon on opengl3 is still a touch paler and its sky a touch bluer than Forward+ (sky and fog differ in the GLES3 sky shader, which treats sky `COLOR` as sRGB as well; our sky's colours come from `source_color` uniforms, which happen to come out right). Left alone.
- Not touched: `NodeFx`'s highlight rim and the level-up column and ring. They colour from `source_color` uniforms, which Compatibility already shows about right.
- No bot behaviour: nothing changed on the server or the wire; this is client rendering only. Unit tests cover the maths and the shader sources; the client smoke test covers the real render.

**Tip for next runs:** `apt-get install -y mesa-vulkan-drivers` gives Forward+ here (`--rendering-method forward_plus --rendering-driver vulkan`). Compare against it before trusting an opengl3 shot.

**Next run.** The ember-ash night saturation follow-up is small; then part 2 (chunks) or the material merge before the ruin kit, per the director's order.

## 2026-11-24 — campfire-model
**What:** `CampfireProps` (`game/procgen/campfire_props.gd`), the look of gameplay's placed
campfires (#213), and the `cooked_meat` icon drawn ahead. Gameplay's follow-up asked for "the
placed campfire model (lit, embers, burned-out ash)"; the director's backlog had it as
"Phase 2 build-ahead: the campfire and the cooked meal". Picked it ahead of client's quiet-HUD
beam request because it finishes a feature that is on the server but not yet playable (the
director's priority 1) and this was the stream's last PR of the budget week; the beam request
is next.

**Fun:** the first warm place in a dark world. A fire you set down is a camp: a pool of
orange light on the grass at night, flames that never sit still, and you can read from
across a clearing whether a fire is burning, dying (low flames, slumped logs, dim light) or
cold (charred stubs in grey ash).

**How:**
- Three looks from the time left (`state()`): lit, low (the last 15% of the burn), ash.
  `parts(fire, state)` is pure data: 8 field stones (seeded size, lean, two shades of soot), an
  ash bed, 4 split logs leaned into a low cone (or 3 charred stubs), 5 coals and 3 flame
  tongues. Tallest flame 0.58 m: a cooking fire, not a bonfire.
- Pooled (art bible 7): WorldBuilder adds one hidden "Campfires" node with three MultiMesh
  layers sized for `Campfires.MAX_FIRES` (32) using `visible_instance_count`, all on the
  existing Emberlight `solid` and `glow` materials (glow in instance alpha, like NodeFx's hit
  bits). No new material (`test_world_emberlight_everything` still passes), no shadows (low
  to the ground), and with no fire the node is hidden and draws nothing, so the smoke test's
  draw calls don't move.
- Lights: a pool of 3 omni lights (`LIGHT_POOL`) on the nearest burning fires; faint by day,
  2.3 at night (lanterns 2.6), half for a low fire, flickering twice as deep as a lantern via
  `Lamps.flicker`. `Lamps.apply_glow` and `Lamps.flicker_lights` drive it, so DayNight needed
  no change.
- `sync(node, fires, near)` takes `from_wire(s2c_campfires)`; a fire that leaves the list after
  it had turned low stays as ash for 120 s, one that vanishes while lit (a restart) just goes.
  `animate()` flickers the flames every frame and re-checks lit -> low -> ash on the local clock
  every 0.5 s (the server only sends on change).

**What didn't work / gotchas:**
- The headless renderer doesn't keep MultiMesh instance transforms (`get_instance_transform`
  returns identity), so the flicker test checks `flicker_xform()` maths and the bookkeeping,
  not the buffer. `visible_instance_count` does round-trip headless.
- My first shot script passed a fake `now` to `sync()` while `animate()` uses the engine clock,
  so fires flipped state on the first refresh. Only ever pass `now` in tests that never call
  `animate()`.
- First pass looked toy-like: the logs carried 12% vein glow and read bright orange at noon,
  and the flames were thin white spikes hidden in the logs. Logs are now 4% glow (just a hint
  at night), flames are 40% wider, stones squatter and more tilted.
- **Compatibility renderer:** at Spawn Meadow a fire's light pool can be missing on opengl3
  because GLES3 caps lights per mesh at 8 (`rendering/limits/opengl/max_lights_per_object`) and
  the meadow's terrain chunk already has the 8 lanterns plus the bench. Forward+ (lavapipe) shows
  the pool fine. Away from the meadow it works on both. Flames and coals glow either way.

**Screenshots:** `/mnt/project-files/world/campfire/` (noon, golden hour, night on Forward+ and
Compatibility, before/after; the raw vs cooked meat icon).

**Next run:**
- Client's quiet-HUD request (`world.d/from-client-quiet-hud.md`): a dimmer or shorter level-up
  beam at noon so the calm banner reads.
- Client hook for the fires is filed (`client.d/from-world-campfire-model.md`).
- A few sparks rising off a lit fire (pooled, `Quality.motes_scale()`), and smoke later.

## 2026-11-25 — island-generator
The owner picked an island over the one-coast map, 3 km, beach landings, the Spawn Meadow as a
random place, every place rolling its own layout, and monthly automatic wipes. This PR is the
generator only; nothing changes for players until the official world moves onto an island.

What shipped:
- `game/shared/island_gen.gd` (`IslandGen`), `gen_version` 2. WorldGen still owns the config
  and API and hands the layout to IslandGen, which fills the same `_L` keys so WorldGen's pads,
  rasters, roads and node spots work unchanged. Version 1 is untouched (all its tests pass).
- New API on WorldGen: `is_island()`, `landings()`, `landing_for(key)`, `road_kinds()`;
  `rivers()` gives every river. `Ruins.all()` carries `layout_seed` and `rot` per site.
- `CharacterData.new_for` puts a new character on a landing picked by their name hash
  (`landing_for`); Ashgrove and v1 still give `spawn_point()`.
- `WorldMap` marks every landing. Map sheet of six seeds:
  `/mnt/project-files/world/map-design/island-6-seeds.png`.
- `tests/unit/test_world_island.gd`: sea at the border, landings dry and by the water and
  spread out, must-haves present, grades rise inland, flat pads, no overlaps, unique layout
  seeds, nodes on land and a starter ring at every landing, every place reachable on foot.

Numbers (3 km, this container): layout 0.12 to 0.3 s; node spots 1.7 to 2.1 s (about 4,100
spots); 30 to 38 locations; 7 landings; 2 rivers. A 4 km layout is still well under 2 s.

Tried and changed:
- First landing search rejected every beach: the beach band sits at 0.9 m and the check wanted
  1.0 m. Then a ray that crossed a river stopped there; it now walks over inland water and
  only stops at the sea, and gives up on cliff stretches.
- Mountains at the heart first read as a white starfish on the map (ridge noise at full
  strength); the ridge height now follows the uplift noise, so peaks vary.

Known gaps and notes to next time:
- The client still builds terrain for the whole map at once: a 3 km island is ~2,200 chunk
  meshes. Chunk streaming (world backlog, "a generated map that loads fast") must land before
  the official world moves.
- Roads cross rivers as fords (no bridges yet). Toll bridges sit beside a river, not on a road
  crossing.
- Node spots cost ~2 s at 3 km on the server and again on the client; cache or move to chunks.
- Set pieces should read `layout_seed` and `rot` from `Ruins.all()` so the same kind looks
  different on every site.

## 2026-11-25 — terrain-stream
The second step toward the island going live: a big map must open at once.

Measured on a 3 km island in this container (headless), before -> after:
- Terrain: 29.2 s -> 0.29 s. `TerrainStream` builds the chunks within 160 m of the start up
  front and streams the rest on one background thread out to 680 m (camera far 600 m plus half
  a chunk diagonal), nearest first, and frees chunks past 820 m. The thread only runs
  `TerrainMesh.chunk_arrays` (maths, no RenderingServer); the main thread wraps at most 4
  finished chunks a frame.
- `Props.scatter` is cached per world: it was worked out three times (world, flora, camera
  solids), 1.7 s each on an island. Props build 1.8 s -> 0.17 s, solids 2.1 s -> 0.21 s.
- Ashgrove (64 chunks) is still built whole, in the same order, same props tree for tree.

Still slow on a 3 km island (about 8 s of pure data, all on the main thread today):
node spots 1.9 s, `Props.scatter` 1.6 s, `Flora.spots` 3.4 s, flora meshes 1.2 s, node props 1.0 s.
Next: the client follows `s2c_world` (it doesn't yet: `net.world_config` has no listener), works
those out on a thread behind a short "washing ashore" cover, then builds the world.

Gotcha: freeing a MeshInstance3D on the headless dummy renderer logs `Parameter "m" is null`
once per mesh; tests that free terrain call `expect_error` for it (as the material-budget test does).

Later the same day: `Terrain.height` on an island was 26 us a call, 11 us of it walking all ~40
flat pads. An island now keeps a pad lookup grid (`WorldGen._index_pads`, 64 m cells, pads in
their original order, so heights are identical): 8.7 us a call. That makes every placement pass
3x cheaper on a 3 km island: node spots 1.9 -> 1.1 s, props scatter 1.6 -> 0.9 s, flora spots
3.4 -> 1.7 s. Whole-world build data left: about 5.5 s (was about 42 s with whole terrain).
Version 1 and Ashgrove don't use the grid (their code path is untouched).

## 2026-11-26 — live-world-island
Owner, 2026-11-26, "yes" to moving the live world onto the wiping island once it was ready.
- `Dockerfile`: `AIMMO_WORLD=1126:2:3000`, `AIMMO_WIPE=monthly`. 1126 is only the first seed.
  Unset both (or set them on Railway, which overrides the image) to go back to Ashgrove.
- Protocol v11, with no new RPCs: clients from before #231 always drew Ashgrove whatever
  `s2c_world` said, so they are told to update instead of walking on the wrong ground.
  `net_v10.gd` and `net_play_v10.gd` are frozen.
- Every existing character has `world_id` 0, so their pack is archived and emptied on their
  first login on the island, and they wash up on a beach. The patch notes say so.
- Checked a boot with the live settings locally: world 1 (seed 1126), 34 places, 4,198 nodes,
  next wipe Thursday 3 December 19:00 UTC, clean stop.
- The bot test and CI still run Ashgrove (no AIMMO_WORLD there). Next: bot coverage on an island.

## 2026-11-26 — monthly-wipe
Owner, 2026-11-26: "lets do monthly. Does this happen automatically?" Yes: a server started with
`AIMMO_WIPE=monthly` (or `--wipe=monthly`) on a generated world wipes itself on the first
Thursday of every month at 19:00 UTC.

### How it works
- `WipeSchedule` (shared): pure date maths on Unix seconds, so tests pick any date.
- `WorldWipe` (server): at boot keeps the store's current world until its wipe time, else rolls
  one. The first world takes the AIMMO_WORLD seed; every later one a fresh random seed (never the
  one just played). Gen version and size follow AIMMO_WORLD.
- Migration 0005 (add-only): `worlds` (every world kept forever, `wiped_at` set when it ends),
  `characters.world_id`, `wipe_archive` (position + pack as JSON).
- The wipe at runtime: warnings at 60, 10 and 1 minutes; at the time it saves everyone, sends
  them off with a line, records the new world and calls `use_world` (no restart needed: the
  client already rebuilds for a new `s2c_world`).
- **Lazy per character.** Nothing is bulk-cleared. The first login on a world a character wasn't
  on archives their pack and position, sets every item to qty 0 (rows kept), and washes them up
  on a landing. Someone who never comes back is never touched. A server that was down at wipe
  time wipes when it boots.

### Notes to self
- Off is exactly as before: `world_record` stays `{}` and every new path is a no-op. Ashgrove
  refuses wipes even when asked.
- Turning wipes on for a world whose characters have `world_id` 0 (everyone from before) wipes
  them all on their next login. That's right for a move onto a new island, but it's a production
  change: owner's go-ahead and an announcement first.
- If archiving fails, the pack is left alone and the wipe is retried at their next login.
- Tested on Postgres 16 locally (`test_postgres_keeps_worlds_and_archives`) and on the JSON store.

## 2026-11-26 — starting-beach

Owner, 2026-11-26: "lets think of things to put on our starting beach. random landmarks things to
collect polish out the ocean", then "design the beach stuff and show it to me please". Built on
the island (gen v2) without touching its layout: everything is derived from the landings.

## What shipped
- `BeachGen` (shared, pure): per landing, the seaward direction (lowest ground in 24 directions),
  the waterline, 1 or 2 landmarks (45% two) rolled from shipwreck / lifeboat / old pier / whale
  bones / fishing shack by weight, never the same twice on a beach; 6 pickings; 2 or 3 tide
  pools; 46 shells, pebbles, wrack and sticks; one far wreck 240 to 380 m out on deep water.
  Seed = world seed * 7919 + landing * 131 + 4513.
- Pickings are real nodes (`ResourceNodes.BEACH_KINDS`), all by hand: driftwood (2 ash wood x 2),
  loose stones (1 stone x 3), kelp (2 fibre x 2), washed-up crate (2 pine wood x 2). Appended
  after the tier-2 ring on islands only, so every older id is unchanged (test pins it). A crate
  always sits by the wreck or lifeboat when the beach has one.
- `BeachProps` (client): the landmarks from 8 chunked MultiMesh layers on the shared bark, stone
  and solid materials, the tide pools on the sea material. No new material.
- `Sea` (client): the island's water plane gets a shader: depth-buffer surf that washes up and
  back every 6.5 s, a second band of broken water, shallow green-grey over the sand, a normal-only
  swell. Islands only; Ashgrove's lake keeps its StandardMaterial so the smoke test's shots and
  style baseline are untouched. Tide pools pass instance alpha 0.2 to calm the surf.
- `Palette.WET_SAND` on the last half metre of island beach (terrain vertex colour).

## Decisions
- **Zombai on the beach:** the owner left it open. No extra walkers on the beach: the first
  minute is for finding your feet (fun rule: first reward within 60 s). The dead fisher in the
  shack is the warning. Walkers still rise anywhere outside the world spawn's safe radius, so the
  other landings are not safe havens.
- **Food:** there is no hunger or eating yet, so no crabs, gulls or shellfish. When hunger lands,
  add a shellfish picking to BeachGen.NODE_PLAN (append-only: add it after the current kinds).
- Loose stones by hand do not break "bare hands can't break rock": nothing is broken. One stone a
  pull keeps the pickaxe the way to real stone.
- Landmarks have no camera solids yet (the action camera can clip into the wreck's ribs).

## Notes to self
- Old clients compute fewer nodes; ids past their list are unknown to them and ignored. A new
  client on an old server would show pickings the server refuses ("unknown"); the server deploys
  from the same main, so this only lasts minutes.
- Shots: `tests/client_smoke/beach_shots.gd` renders the real world builder on an island at
  noon, golden hour and night (wide, close and one view per landmark). Use Vulkan via lavapipe
  for Forward+ (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json ... --rendering-driver vulkan`).
- The surf reads `hint_depth_texture`; Compatibility's NDC depth runs -1..1, so `compat_ndc` is
  set from `Emberlight.srgb_output()` (no RenderingDevice).

## 2026-11-26 — burned-farmstead

Builder run, Basics 4: the ruin kit and the burned farmstead (grade 1).

### What shipped
- `game/shared/ruin_layout.gd` (`RuinLayout`): the farmstead's plan as plain data from the site
  alone (`layout_seed`, `rot`, pos): house, barn, well, cart, fence run, rubble, and four loot
  spots (chest by the hearth, crate at the barn's front, sack behind the cart, a body by the
  well). `loot_spots(r)` and `all_loot_spots()` give world points on the ground with
  `ruin_id` and `index`, ready for gameplay's "searchable loot in the ruins" item. Version 1
  kingdoms (no layout_seed) seed from the site position instead.
- `game/procgen/ruin_kit.gd` (`RuinKit`): the kit drawn from that plan in four MultiMesh layers
  (stone, wood, thatch, round) on the shared `Emberlight` solid material, ground-snapped per
  part. The chimney (7.2 m), gable end and the barn's standing frame are "Far" layers drawn to
  900 m, so the farmstead reads from the beach; the rest fades in at 220 m. Well under 400
  parts per farmstead. Colours are all worked out from `Palette` (static vars), so no new
  colour literals.
- `client.gd` adds `RuinKit.build()` to the world right after `WorldBuilder.build()` (both
  places). **Why not inside `WorldBuilder`:** the owner's open beach PR #241 changes
  `world_builder.gd` and `palette.gd`, so I stayed out of both. Once #241 lands, move the call
  into `WorldBuilder.build()` and give the ruins their own palette entries if wanted.

### Tried, didn't work
- First render had the barn's two roof slopes tilted the wrong way (a butterfly roof). Rotation
  about +X by +a takes local +z down, so the +z slope needs `+pitch`. Fixed before the PR.
- Hard-coded colours tripped `test_qa_art_lint` (palette only). Derived them from Palette.

### Known gaps / notes to next self
- No camera solids yet: the action camera can clip into the chimney and walls. Add the ruin parts
  to `WorldSolids` (needs `world_solids.gd`, not in #241) or a small `RuinKit.solids()`.
- No collision for players: you walk through walls, like trees today.
- No bot behaviour: this is art plus data; nothing a player does changed. The loot spots get a
  bot behaviour with gameplay's searchable-loot item (qa's "loot in the bot test").
- Shots: `ruins/` in the project files (seed 1126, the first farmstead, noon and night, plus one
  from 150 m). The 150 m shot shows the chimney and barn as a small silhouette between trees.

## 2026-11-27 — beach-trees

Owner, 2026-11-27: "We need to make sure the map looks correct. Trees shouldnt be on the beach.
Palm trees maybe." Island (gen v2) only for anything that moves; Ashgrove is untouched.

## What shipped
- `WorldGen.near_sand(x, z, r = 5)`: true when "shore" or "water" lies within r (centre, 6 at
  r/2, 10 at r). Skips high ground and any point whose local slope can't reach sand height
  (`SAND_TOP` 2.2) within r, so it costs ~3 height reads for most land. False on Ashgrove.
- Decorative trees and rocks (`Props._scatter_kingdom`) and birches, boulders and flowers
  (`Flora`) skip spots near sand on generated worlds. Same rng draws, so only the beach-side
  ones go. Birches on islands drop from ~60 to ~15: most of them were on the sea beach,
  because their "water within 9 m" rule saw the sea. The rest stand by lakes and rivers; on
  generated worlds the birch looks 5 m further for its water.
- Tree nodes: `WorldGen._trees_off_sand` (island only) walks every ash or pine node spot near
  sand to the nearest free, dry spot within 100 m (rings of 2.5 m, 16 bearings; road, river,
  ruin, spacing and snow rules as for placement). Spots move but are never added or dropped,
  so ids, kinds and counts are unchanged; it draws nothing from the placement rng. The tier-2
  ring around the spawn plot skips sand for trees. Stones and scrub may stay on sand.
  Nothing about nodes is saved (only depletion, in memory), so moving them can't break a save.
  The live island's landing beaches are up to ~70 m deep, which is why the reach is 100 m (30
  and 60 left some starter trees on the sand).
- Palms (`Flora`, kind "palm", appended last so every other spot is where it was): the coast is
  walked by bearing from the island centre (`WorldGen.coast_at`, outline maths only), one look
  per 7 m of coast; a coast noise picks the groves; dry sand only (above the wet band, under
  3 m), clear of landings (`BeachGen.CLEAR` + 6), landmarks, nodes, roads, river mouths and
  ruins. ~115 palms on the live island. Parts: 6 trunk pieces leaning further each (curved,
  seaward), leaf-scar rings, 11 fronds (two dry ones hanging lowest), 3 nuts. New frond mesh
  built with SurfaceTool, both faces, because the shared material culls back faces. Colours
  in `Palette.PALM_*`. Chunked layers with tree draw distances; rings and nuts cast no shadow.
- Dune fringe: `IslandGen.sand_margin` (same rule and wobble as the "shore" biome) and
  `Palette.DUNE_FRINGE` lerp the first band of turf toward sand, so the 4 m terrain
  triangles don't show a hard green/sand staircase at the back of the beach.

## Tried and dropped
- Fronds 0.55 wide looked like spider legs; 0.95 wide with 11 fronds reads as a palm crown.
- Fringe at 0.8 over a 2% band turned whole meadows sandy; 0.65 over ~1.4% looks like dune grass.

## Notes to next run
- Palms are decoration only (no node). If the owner wants to chop them, a "palm" node kind with
  its own stump would fit the beach pickings.
- The blocky sand edge is softened, not gone: terrain colour is one flat colour per 4 m
  triangle. A real fix is per-vertex sand weight, which changes the faceted look everywhere.
- Before/after shots: `/mnt/project-files/beach-trees/` (seed 1126, the live world).

## 2026-11-27 — held-tools

Builder run, world "Basics 2: held tools and weapons."

### Why this item
Top of the basics I could take without touching the owner's open work: PRs #245 to #248 and
recent owner branches touch `client.gd`, `server.gd`, `net.gd`, `palette.gd`, `flora.gd`,
`world_map.gd`, `item_icons.gd` and the node props, so the gameplay items (hunger is the owner's
#245; loot and the bench need `server.gd`) and most client items were out. This one is a new
file only, and it unblocks client's "weapon in your hand". Fun: you see the axe you just made
in your hand and in your friend's, and a stone tool looks like an upgrade.

### What shipped
- `game/procgen/held_items.gd` (`HeldItems`): wooden and stone axe and pickaxe, wooden club,
  stone maul, wooden and stone spear, torch. Low-poly solids, flat shaded on `Carved.material()`
  (no grain), colours derived from `Palette` (no literals, no palette.gd edit because the owner
  has three PRs on it). 1.2x real size (art bible section 3): axes 0.63 m, picks 0.72 m, club
  0.76 m, maul 0.78 m, spears 1.93 to 1.97 m, torch 0.81 m with flame. Each under 400 triangles,
  one surface; the torch has a second surface for its flame on the Emberlight glow material
  (vertex alpha 0), the only glow (direction 11).
- Item space: grip at the origin, haft along +Y, striking side +Z. `GRIP` maps it onto the
  RightHand bone so that with the arm raised forward (rotation.x = -PI/2) the haft points up and
  the edge faces forward: an overhead chop lands edge first. Checked in the unit test.
- `attach(skeleton, id)` adds one `BoneAttachment3D` "HeldItem" on RightHand; same id keeps the
  node (cheap every frame); "", "fists" or anything unknown empties the hand. `held(skeleton)`.
- `tests/unit/test_world_held_items.gd`: every tool, weapon and the torch from Crafting and
  Weapons has a shape, triangle budget, real lengths, heads on the striking side, grip fits the
  carved palm, flat facets, muted solids, only the torch glows, materials, attach and swap.

### Not done / notes to next self
- Nothing is drawn in game yet: client hangs it (request in the backlog note). No bot behaviour,
  because nothing a player does changed (same as the farmstead).
- The headless dummy renderer logs `Parameter "m" is null` for any MeshInstance3D; the attach
  test calls `expect_error` for it.
- Shots (`held-items/` in project files) are from a plain test scene, not the game's sky: the
  torch flame reads bright yellow there because the scene doesn't set the Emberlight heartbeat.
  Check it in game once client draws it; a flicker (scale the flame surface) is client's call.
- The spear is held a third of the way up (0.72 m of shaft behind the hand). If the thrust pose
  looks wrong, move the grip in `parts()` rather than the pose.

## 2026-11-27 — island-flora-faster

Item: world backlog, "Basics 3: flora on the island in chunks" (fewer tries, or per chunk).
Fun: the island is there sooner after you land, with not one plant moved.

### What shipped
- `Flora._scatter` asks its cheap looks first: the spawn ring, then the ground's height and a
  per-kind `ground(x, z, y)` test (height band on Ashgrove and for birches; biome for kingdom
  boulders and flowers, with the flower-meadow noise mask before the biome), then road and ruin
  pads, then slope and the rest, then nodes and blockers, and the 50 us `near_sand` ring last.
  RNG draws are unchanged and every test is a pure filter, so the output is identical.
- `Props.ruin_pads()` / `Props.on_pad()`: the ruin-pad test on a flat `PackedFloat64Array`
  (64-bit on purpose, so the edge compares exactly like `_on_ruin`'s doubles). Used by Flora
  and by the kingdom prop scatter, which also now asks road and pads before `near_sand`.
- Measured warm, after Props and ResourceNodes are built (headless, this box):

  | World | Flora before | after | spots (same hash) |
  |---|---|---|---|
  | Ashgrove | 75 ms | 69 ms | 630 |
  | kingdom 77, 1400 m | 1884 ms | 1022 ms | 2258 |
  | island 1126, 1200 m (clamped to 1500) | 1728 ms | 1067 ms | 2293 |
  | island 1126, 3000 m (live) | 2047 ms | 987 ms | 2351 |

  `Props.scatter` and every `Flora.spots()` hash match before and after on all four.
- `tests/unit/test_world_flora_speed.gd`: a frozen copy of the old scatter must give the same
  spots, in order, on Ashgrove, a kingdom and an island; `on_pad` agrees with `_on_ruin` on
  4000 probes.

### Why not per chunk or fewer tries
Fewer tries (the item's other idea) would move or drop plants, and the solids the camera and
server read come from the same spots; identical output costs no review. Per-chunk flora is
client's warm-up item (WorkerThreadPool behind ShoreCover); this makes that thread's job
shorter. Didn't touch `worldgen.gd` or `island_gen.gd` because the owner's PR #253 changes them.

### Notes to next self
- Where the island's remaining load time goes (3 km, warm): `Props.scatter` about 3.1 s, most
  of it 43,891 tries each paying `Terrain.height` (12 us) plus `biome_for` (12 us), and about
  0.6 s in `near_sand` for 9,557 survivors; the first call also builds ResourceNodes. Flora
  about 1.0 s: birches still take 12,720 tries for 14 trees on an island (2,893 of them pay the
  eight-probe shore ring). Next wins: a coarse height/biome grid shared by both scatters as a
  pre-reject (needs care to stay identical), or let client's warm-up run them off the main
  thread.
- Per-call costs measured here: `Terrain.height` 12 us, `biome_for` 12 us, `near_sand` 50 us,
  `_on_ruin` 11 us (now ~2 us as `on_pad`), `road_distance` 1.6 us, `ResourceNodes.near` 3 us.

## 2026-11-27 — coast-dressing

Owner, 2026-11-27, with a screenshot from the whale-bones landing: "our beaches still look
empty :(". The live island's beaches are up to 100 m deep (the outline's beach band runs from
shape 0.94 to about 1.07), and only the 46 m either side of each landing had anything on it.

## What shipped
- `CoastDress` (procgen, pure, cached per world): walks the coast by bearing every 3 m
  (`WorldGen.coast_at`), finds each beach's cross-section (first dry ground walking in from
  120 m out, back of the "shore" biome), and lays kelp strips on the tide mark, shells and
  pebbles, drift logs (with branch stubs and root plates), rock clusters and boards. About
  12k parts on the live island, on BeachProps' existing layers, meshes and materials (no new
  material or draw-call layer), so BeachProps.parts() just appends them. Clear of the lantern
  ring (BeachGen.CLEAR + 2), landmarks, pickings, roads and river mouths. All rolls are
  drawn up front each step, so a skipped step never shifts the next. Adds ~1.1 s to the
  island world build.
- Dunes: `IslandGen.beach_depth` (0 where the sea starts, 1 at the back of the sand, with
  biome_for's wobble) and `Palette.dune_weight` (that, times "at least 0.7 m above the sea").
  The terrain paints `Palette.DUNE_GRASS` over the back of the beach and `Grass` grows marram
  there, both from the same weight, so the open sand is about the front half of the beach.

## Tried and dropped
- beach_depth from `inland` alone: inland is 0 everywhere past shape 1.0, which is half of
  these beaches, so the dunes never showed. Now from the raw shape.
- `Basis.scaled()` scales in world axes: the first drift logs stood on end like posts. Now
  `basis * Basis.from_scale()`.
- The sand band itself was not narrowed: biome_for decides node placement, and changing it
  re-rolls every node id after the first changed cell. Painting the back as dunes does it
  for the eye without touching gameplay.

## Notes to next run
- Real dune relief (height) would need a terrain change to gen v2. Nodes don't care about
  height, but saved campfires do, so it waits for a new gen_version or a wipe.
- Shots: `/mnt/project-files/beach-dressing/` (seed 1126, landings 2 and 6, before and after).

## 2026-11-27 — beach-loot

Builder run (world area), 2026-11-27: loot spots in the shipwreck and the fishing shack
(Basics 4, follow-up from #241, unblocked when owner PR #253 landed). Fun: the wreck you wake
next to pays out inside your first minute, the first rung of the ruin ladder.

### Why this item
Gameplay's top items (the workbench you build, a knock-down that costs something) and client's
HUD line all touch `server.gd`, `client.gd`, `crafting.gd` or `inventory.gd`, which the owner's
open thirst PR #252 changes, so I left them. This one needs none of those files: the server and
the client both read `RuinLayout.all_loot_spots()`, so appending the beach spots there is the
whole hook.

### What shipped
- `BeachGen.LOOT` / `BeachGen.loot_spots()`: two spots per shipwreck (a chest wedged in the
  hull between two frames, a body under a scrap of sail off the planked side) and per fishing
  shack (the shape under the sail the shack already drew, a sack inside the door). Local
  frame is BeachProps'. A spot still in the surf walks up the beach (against `b.sea`, 0.5 m
  steps, up to 20 m) until the sand is `LOOT_DRY` above the water. Reads no rng, so no beach
  moved (test).
- Ids: `ruin_id = BeachGen.LOOT_ID_BASE (1000000) + beach index * 10 + landmark slot`, so
  `Loot.key` never meets a ruin's and `Loot.grade_of` gives 1 (grade 1 table, as the backlog
  item asked). Gameplay: no table change needed; if the beach should get its own table later,
  key it on `spot.landmark`.
- `BeachProps.loot_parts(spot)`: the chest (tarred wood, rusted bands), the sack, and the body
  (sailcloth over a face-down shape, dark head, boots, a hand) on the shared beach layers. The
  shack's body is flagged `drawn` and drawn by `_shack` as before (test checks a part sits on
  the spot).
- `tests/unit/test_world_beach_loot.gd`: spots per landmark, dry, on the ground, apart, clear
  of the beach pickings (the first try put the chest on the stripped side, where the wreck
  crate already lies: 0.1 m apart; moved into the hull), unique keys, grade 1, drawn on the
  spots, beaches unchanged, and a server search at a wreck that pays and empties the spot.

### Not done / notes to next self
- No bot behaviour: CI's bot test plays Ashgrove, which has no beaches. qa's "the island in the
  bot test" item should search one wreck spot when it lands.
- The lifeboat, pier and whale bones have no spots; add them to `BeachGen.LOOT` if a beach
  feels thin (one line each plus a drawing, if any).
- `loot_command` (the /loot dev command) keys on `ruin_id >= 0`, which beach spots pass, so it
  works on them as on a ruin.
- Shots: `/mnt/project-files/beach-loot/` (seed 1126 landing 0's wreck, seed 3 landing 2's
  shack; noon, golden, night, before and after). The shack's spots are inside, so the outside
  shot barely changes.
- Camera solids for the wreck and shack are still open (separate item); searching inside the
  shack can put the camera in a wall until then.

## 2026-11-28 — biomes-and-hills

Owner, 2026-11-28, with a screenshot of the flat meadow by a landing: "The map feels really
flat in my opinion. We need to have different types of biomes i think. Like forests and
flatlands and others let think of some." The biome list was posted in the thread (meadows,
broadleaf forest, pine hills, marsh, moor, rocky highlands, beaches) and built the same day.

## What shipped
- `WorldGen.ISLAND_HILLS` (3), now `LATEST`. `is_island()` is `gen >= ISLAND`; every
  `_gen == ISLAND` became `>=`. `L.v` carries the version into `IslandGen`.
- `IslandGen._land3` / `_biome3`: same shape, coast, lakes, rivers, landings, location plan,
  roads and carts as v2; only the land and the biomes change. New noises on seed offsets 20 to
  24 (hills, knolls, swell, fen, pool), built only for v3, so v2's noises and rng draws are
  untouched. `test_version_two_islands_are_untouched` pins 1126:2:3000 (heights on a 40 x 40
  grid, node count, biome hash, site count) to what main made before this PR.
  - Base rise 8 m shore to heart, broad swells 1.2 m by the sea to 9 m inland.
  - Pine hills: patches of a 1 km noise (inland 0.1+), billowed knolls at 200 m, 9 to 39 m.
  - Marsh: fen noise, mostly within 30 to 160 m of a river or lake (strong fen anywhere),
    inland 0.07 to 0.6, flattened to 1.0 m +- 2.4 m of pool noise: under the water is a pool.
  - Crags at the heart: 16 + 46 m (v2: 12 + 30).
  - Roads: only the small detail softens near a road now. v2's softening of the big relief
    would cut 30 m trenches through the hills; on v3 the roads climb.
  - Locations: `_site_ok`'s evenness check gets 0.28 x radius more slack on v3 (pads blend).
    Every must-have still lands on seeds 1126, 7, 42, 3 and 99.
  - Snow only where the heart is (`mount > 0.25`); a pine hill's crest above the snow line is
    bare rock ("stone_hills").
- Look: `Palette.PINE_FLOOR`, `MARSH`, `PEAT`; pine hills keep turf to slope 0.9 (rock above),
  marsh goes to peat by the pools and gets no sand fringe. Props: pine hills keep every scatter
  tree (pines to slope 1.4), marsh grows `snag` (a bare grey trunk and a broken limb, Trunks
  layer, no new mesh or draw call, no rng draw) and a few ashes. Grass 0.3 on pine hills, 0.95
  in marsh. Nodes: pine hills mostly pine and stone, marsh mostly scrub (fibre).
- Wipes: `WorldWipe.same_kind` lets a v2 island keep running when the server is configured
  for v3 (no surprise wipe), and `roll` (not first) moves every island to `WorldGen.LATEST`.
  So the live world (Dockerfile still `1126:2:3000`) moves to v3 at Thursday 3 Dec's wipe with
  no Railway change. The Dockerfile is left on 2 on purpose: changing it does nothing until
  the wipe anyway, and the first-world path still honours it.
- Numbers, seed 1126 (3 km): v2 land p50 5.5 m, p90 19 m; v3 p50 5.4 m, p90 33 m, steep
  (slope > 0.8) 1% -> 7.5%. Biomes v3: meadow 24%, forest 21%, pine hills 16%, moor 10%,
  stone 9%, marsh 6%, snow 2%, beach 12%. Layout build 170 ms both.
- Tools: `tests/client_smoke/biome_maps.gd` (top-down maps and numbers per version) and
  `biome_shots.gd` (the same views on v2 and v3, noon, golden, night).

## What didn't work
- First pass let the pine hills reach the snow line: white caps on hills all over the island.
  Snow is now the heart's alone.
- Marsh at 0.9 m +- 2.0 read as a lake from the ground; 1.0 +- 2.4 with the pool noise keeps
  more hummocks. Software GL draws every pool white (the sea shader's sky term), like the lakes.
- Pine hills looked bald: scatter pines stopped at slope 0.8 and the ground turned to rock at
  0.55. Both are raised on pine hills only.

## Known risks / notes to next week
- An installed client older than this PR clamps gen 3 to 2 and would draw the wrong ground.
  Clients self-update on launch and the wipe sends everyone off, so only a client left open
  since before this release and re-logging without a restart is at risk. If it bites, bump the
  protocol (owner PR #252 takes v14 first).
- Steeper ground: nothing limits climbing today; grazers keep under 14 m.

## 2026-11-28 — landmark-camera-solids

Fun: searching a ruin or the wreck you woke beside, the camera slides in front of the wall or
hull instead of showing you the inside of a stone or a black hull from within. Backlog item
"Camera solids for the ruins and beach landmarks" (world), picked because it is world-only
files and every open owner PR (#252 thirst: server, client.gd, crafting, net) stays untouched.

### What shipped
- `WorldSolids.landmark_solids()`: one solid per `RuinKit.parts(r)` part (every ruin with a
  plan) and per `BeachProps.landmark_parts(lm, b)` part (every beach landmark), added to
  `all()` after the workbench, so the existing test's order and the camera's `near()` are
  unchanged for everything else. Ashgrove has none.
- `part_solid(source, xform, mesh)`: the mesh's vertex AABB under the part's transform, cut by
  `box_columns` into cells about `CELL_SIZE` (0.8 m) along each edge's plan length (an upright
  edge is not cut, a column has its own height), at most 16 per axis. One column per cell
  holding its eight corners, so the union holds the whole box and so every vertex (the kit's
  meshes are all unit box, cylinder and sphere, inside their AABB). Why not `solid_of`: one
  column per part round its centre makes a 5 m wall a 2.5 m-radius invisible pillar and the
  camera would pull in a metre off the wall. Cells keep a 0.5 m wall's columns under 0.45 m.
- Parts under 0.3 m every way (ropes, boots) get none. Base = the part's lowest corner under
  its centre.
- `tests/unit/test_world_landmark_solids.gd`: every vertex of every landmark part inside its
  solid on seed 1126, order matches, Ashgrove empty, a long wall cut thin (clear half a metre
  off its face, past its end and above), no column wider than a metre, the camera arm stops in
  front of a wall, and a sweep of camera spots round the real landmarks never ends inside one.

### Not done / notes to next self
- No bot behaviour: nothing a player does or sends changed; the camera is client-only and
  `client_camera_solids.gd` already reads every `WorldSolids` kind.
- Coast dressing (`CoastDress.parts()`) is left out on purpose (follow-up in the backlog note).
- Cost on seed 1126: 955 solids, 2694 columns, built in 17 ms inside the existing
  `WorldSolids.all()` warm-up in `WorldBuilder.build()`. The lying mast (6.5 m) raises
  `_max_reach` to 6.5 m, so `near()` reads a cell or so more per query; negligible.
- Players still walk through walls (no movement collision); that is a gameplay question, not
  this item.

## 2026-12-02 — roadside-shrine

Split "Basics 4: the abandoned village (grade 2) and the small grade 1 landmarks": this run
did the roadside shrine only, the smallest grade 1 kind, so it fits one run. The village and
the woodcutter's hut stay on the backlog.

- `RuinLayout.shrine(layout_seed, site_pos)`: shrine (stepped plinth, pillar, niche, gabled
  stone roof) near the middle, a kneeling bench in front, a handcart (the farmstead's `cart`
  piece) 4.3 to 4.7 m behind, a few plinth stones (`rubble`). Loot: chest (the alms box, at the
  plinth's front), body (beside the bench), sack (past the cart). Everything inside
  `SHRINE_YARD` (7.5 m; the pad is 9). Lean 0.02 to 0.09 rad; about 30% have the roof fallen.
- `RuinKit._shrine` / `_bench`: kit boxes and cylinders only, colours from Palette (new static
  vars CLAY, WAX, MOSS from existing palette colours, so no new literals). Pillar, niche and a
  standing roof are drawn to FAR_RANGE. About 40 parts per shrine. Candles are cold wax, no glow.
- Gameplay needs nothing new: `all_loot_spots()` picks the spots up from the plan, so the
  server fills them, and `WorldSolids.landmark_solids()` gives the camera solids for free.
  This adds loot spots on the live v2 island's two shrines; that is additive (no terrain or
  save change), the same way the farmstead arrived.
- Shots: rendered with the opengl3 driver (CI's). With Vulkan on lavapipe the ruin
  MultiMeshes drew only their shadows (the farmstead too, so not this change; probably the
  visibility-range fade on lavapipe). Use `--rendering-driver opengl3` for ruin shots.
  Before/after at noon, golden hour and night: `/mnt/project-files/world/roadside-shrine/`.

Next: the woodcutter's hut (grade 1) the same way, then the village (grade 2) from the kit.
The alms box reuses the farm chest's size; a smaller "alms" loot look would read better.

## 2026-12-02 — woodcutters-hut

# Woodcutter's hut set piece (ws/builder/woodcutters-hut)

Took the backlog note's follow-up from the roadside shrine run: "Basics 4: the woodcutter's hut
(grade 1)". Same recipe as the shrine, so it fits one run. The village (grade 2) stays.

- `RuinLayout.woodcutter(layout_seed, site_pos)`: a 3.8-4.4 x 3.0-3.4 m log hut near the
  middle of the 12 m pad, door on the front long side, chimney at a random gable end, a third
  `caved` (the back roof slope slumped inside, the ridge sagging). Chopping block 2.6-3.3 m out
  from the door; log pile against a random side wall (local x along the wall, ends out); 3 to 5
  stumps 5.5-9 m out, kept 2 m clear of every piece and loot spot; one felled trunk 6.5-7.5 m
  behind the hut. Loot: crate inside against the back wall (walk in through the door gap),
  body beside the block, sack past the log pile's back end. Everything inside `HUT_YARD` (10.5).
- `RuinKit._hut/_block/_logpile/_stumps`: kit boxes and cylinders only. Wall logs are
  RuinRound cylinders laid down; the side walls sit half a course up so the corners interlock.
  Chimney is a broad firebox to the eaves then a narrower stack, 4.6 m: the far landmark with
  the roof slopes and ridge (all `far`). About 80 to 100 parts per hut. New colours are static
  vars from Palette (HUT_LOGS, SHAKES, FRESH_CUT); FRESH_CUT first came out at 0.46
  saturation and failed the muted check, so it is lerped further toward ROCK.
- GDScript gotcha: `var a := (lambda.call(...) - pos).angle()` fails to parse ("cannot infer
  the type"), so the hut's local-to-pad helper is a static func (`_hut_at`) instead.
- Gameplay needs nothing new, as with the shrine: `all_loot_spots()` reads the plan, the server
  fills the spots, `WorldSolids.landmark_solids()` gives the camera solids. Adds loot spots to
  the live v2 island's two woodcutter's huts: additive, no terrain or save change. Movement is
  not blocked by the walls yet (Building 1), so the crate inside is always reachable.
- Shots (opengl3 driver, live v2 island seed 1126, first hut), before/after at noon, golden
  hour and night: `/mnt/project-files/world/woodcutters-hut/`. On v2 the huts stand in open
  meadow, not forest, so "clearing" reads as a felled patch; on v3 they are placed on forest.

Next: the village (grade 2), the last part of the item, probably split in two runs (the
houses and well first, the church or barn landmark second).

## 2026-12-02 — village-houses

Split "Basics 4: the abandoned village (grade 2)" in two, as the hut's devlog planned: this
run did the houses, the well and the loot; the tall far landmark (a broken church or barn)
is the next run.

- `RuinLayout.village(layout_seed, site_pos)`: a well 0-2.8 m off the middle (the green), 4 or 5
  cottages at 13-16 m from it, each facing it (front +z to the well, within 0.15 rad), sizes
  5.6-7.0 x 4.2-5.0 m. Exactly one keeps its roof (`roof: "whole"`), the rest are about 40%
  "half" (front slope up, back slope fallen in) and 60% "gone". Loot: a chest inside the roofed
  house (at the end away from its table), a crate inside every other house, two bodies on the
  green 2.4-5.5 m from the well, a sack by a cart in the lane between two neighbouring houses.
  7 or 8 spots, everything inside `VILLAGE_YARD` (26 m; the pad is 42).
- **The landmark's side is reserved.** The plan returns `gap` (an angle); no house stands within
  `VILLAGE_GAP` (0.65 rad) of it, and the cart never sits across it. Next run: put the church or
  barn at `gap`, 18-30 m out, and **draw it from the rng after everything else** (after the
  rubble), so every house, loot spot and searched-spot index on an island stays where it is.
  Loot spots are indexed in plan order, so append the landmark's loot at the end of `loot`.
- `RuinKit._cottage`: rubble-stone walls (0.5 m, 2.4 m tall where they stand, some blocks in
  a patchy grey limewash `LIME`, a new static var from STONE and LINEN), a door gap with a
  timber lintel, stepped stone gables (4 steps, each as wide as the roof is at its top: 3 steps
  first poked through the thatch as dark slots in the shots), a thatch roof on a ridge. The
  whole house has its door hanging open inward, a trestle table and a stool. Not burned (no
  CHAR): the village was left, not fired. About 30-40 parts a house, 180-260 a village.
  The whole roof, its ridge and the gables are drawn far (900 m): the roofline reads from
  120 m at golden hour in the shots.
- Gameplay needs nothing new: `all_loot_spots()` reads the plan, the server fills the spots
  from the grade 2 table, `WorldSolids.landmark_solids()` gives the camera solids. This adds
  loot spots to the live v2 island's villages: additive, no terrain or save change, the same
  way the farmstead, shrine and hut arrived. Walls still don't block movement (Building 1).
- Tests: `tests/unit/test_world_village.gd` (loot count and kinds on seeds 1126 and 7, every
  spot on the ground and apart, determinism, 79 seeds of layout: houses face the well, stand
  apart, keep out of the gap, crates and the chest inside, bodies and sack outside; parts
  muted, grounded, far roofline, loot drawn on its spot). Full unit suite: 1202 passed. No bot
  test locally: the change is shared data the server only reads for loot spots, no protocol
  change, and CI's bot test plays Ashgrove (no ruins).
- Shots (opengl3 driver, seed 1126, first village), before/after at noon, golden hour and
  night, wide (40 m), close (on the green) and far (120 m):
  `/mnt/project-files/world/abandoned-village/`.

Next: the village's far landmark (church or barn) at `gap`, the last part of the item.

## 2026-12-02 — village-chapel

The rest of "Basics 4: the abandoned village": its far landmark, the last part of the item.

- **A chapel, not a barn.** The item allowed a church or a barn. I picked a chapel every time:
  farmsteads already have a barn, so a barn silhouette would not tell a village from a
  farmstead at range, and a square tower is the one shape nothing else on the island has.
- `RuinLayout.village()` adds a `chapel` piece at the plan's `gap` (+-0.1 rad), 18-21 m from
  the well, door (+z) to the green within 0.12 rad. Size 5.8-6.6 x 9.5-11 m, a 3.6-4.0 m tower
  behind the far end, 12.5-14 m tall, one belfry face (`broken`, 0-3) fallen. It is drawn from
  the rng **after** the rubble's seed, and its two loot spots (a chest beside the altar, a body
  face down in the aisle) are appended **last**, so every house, spot and `"<ruin_id>:<index>"`
  searched key on the live v2 island is unchanged. `test_the_chapel_moved_no_spot_the_village_had`
  pins three seeds' spots from before this PR (#293) to the centimetre.
- New constants: `VILLAGE_CHAPEL_YARD` (35 m: the chapel and tower stay inside it; the pad is
  42 and flat) and `CHAPEL_WALL` (0.7 m). `VILLAGE_YARD` (26) still bounds the houses.
- `RuinKit._chapel`: dressed stone (`DRESSED`, a little paler than the cottages), three window
  gaps a side with piers broken to different heights, a front gable of eight thin courses with
  the top one or two gone (five thick steps read as a ziggurat in the first shots), 2-3 rafter
  couples left standing, slate heaps and fallen rafters on the floor, pews in two rows with an
  aisle (some gone, some tipped), a stone altar, the tower's four faces (the nave-side face
  closes the back wall's middle, so nothing overlaps coplanar), a belfry beam, the bell on its
  side in the grass (`BELL`, bronze gone green-brown) and stones at the tower's foot. Walls,
  gable, rafters and tower are drawn far (900 m). About 80-100 parts; a village is now well
  inside the test's 450.
- First pass had the tower at 10-11 m: from the green it hid behind the 7.4 m gable. 12.5-14 m
  and a lower gable pitch (0.7) fixed it; from 140 m the tower is the one thing on the skyline.
- Gameplay needs nothing: `all_loot_spots()` reads the plan, the server fills the two new spots
  from the grade 2 table, `WorldSolids.landmark_solids()` gives the camera the walls. Additive
  on the live island like #293. Walls still don't block movement (Building 1). No protocol,
  save or migration change, so no local bot test (CI's plays Ashgrove, which has no ruins).
- Shots (opengl3, seed 1126, first village), before/after at noon, golden hour and night: wide
  (from the green), close (the door) and far (140 m): `/mnt/project-files/world/village-chapel/`.

Next for world: marsh dressing or the prop scatter speed-up (both basics 3).

## 2026-12-02 — props-scatter-speed

## 2026-12-02 — props-scatter-speed

"Basics 3: the prop scatter in half the time". Shipped about a fifth, not half; the rest is a follow-up.

**Measured first** (this container, min of 3, seed 1126, 3 km): `Props._scatter_kingdom` 1.36 s on v2
and 1.66 s on v3; `Flora.generate` 1.07 s and 1.62 s. Per part (v2): `Terrain.height` for the
44k tries 0.62 s, the beach ring (`near_sand`, ~9.7k calls) 0.69 s, slope reads 0.22 s, `biome_for`
0.16 s, everything else under 0.1 s. 42% of tries land in the sea. `Terrain.height` costs about
9 µs (v2) and 12 µs (v3), almost all GDScript overhead: a noise read is 0.3 µs.

**What changed, all exact (the same spots, not just "close"):**
- `WorldGen.open_sea(x, z)`: true only where `IslandGen.shape >= OPEN_SEA_SHAPE` (1.08, where the
  coast's sea fade is whole) and no pad's `pad_grid` cell is there. Past the fade `land` is
  SEA_DEPTH and lakes and rivers only lower it toward beds under the water, so the biome is
  "water", which every Props and Flora test rejects. It costs about 2 µs against 12 to 20 for a
  height plus biome. Props and Flora ask it first; the ring asks it for each ring point.
  Kingdoms and Ashgrove always answer false.
- `WorldGen.near_sand_at(x, z, h, hx, hz)`: near_sand without reading the three heights the
  scatter already read for its slope. `near_sand` now calls it.
- `_sandy` answers false for ground at or above `SAND_TOP` without asking the biome: every
  generator's shore and water are below 2.2 m (kingdom shore < 1.0, island shore < 2.2, v3's
  marsh exception is not sand). Most ring points are on land, so this was the ring's biggest cut.

**After:** Props about 1.0-1.1 s (v2) and 1.32-1.42 s (v3), Flora about 1.0 s and 1.47 s. The
machine's timings wander by 10-15% run to run, so I took mins of three and repeated.

**Held by** `tests/unit/test_world_props_speed.gd`: a frozen copy of the old kingdom scatter and
beach ring, spot for spot on a v2 island (1126, 1.5 km), a v3 island (5) and a kingdom (77);
`open_sea` never says sea where `biome_at` isn't water (12k probes on both 3 km islands);
`near_sand` and `near_sand_at` answer as the old ring. `test_world_flora_speed.gd` now uses
the frozen ring too. Checked by hand that the live 3 km islands (1126 v2 and v3) give 9000
identical spots.

**Didn't do:** a coarse height grid to reject sea or sand (not exact, a tree could move);
micro-tuning `land` (shared angle for shape and cliff, one lake wobble read). Those are small
(about 1 µs of 10) and touch the generator every world reads, so they get their own PR with
the same frozen test. The client already caches all of this on disk after the first join
(`WorldCache`), so this mostly helps the first join after the 3 December wipe and the server.

Next for world: marsh dressing (basics 3), or the follow-up above.

## 2026-12-03 — marsh-dressing

"Basics 3: marsh dressing". v3 islands go live at today's wipe, and their marshes were only
dark sedge colour and grass: from a distance a marsh read as a darker meadow.

**What shipped:** two new `Flora` kinds, v3 only (`WorldGen.gen_version() >= ISLAND_HILLS`):
- `reeds`: a clump of 11 to 15 thin three-sided spikes (8 triangles each) leaning out from one
  root, olive (`Palette.REED`) with some last-year straw (`REED_DRY`), and on most clumps a dark
  seed head or two (`REED_HEAD`). Roots from 0.45 m under the water to 0.9 m above it, slope
  under 0.8, where `WorldGen.marsh_at >= 0.35` (the biome's own threshold).
- `lilies`: a bed of 4 to 8 flat round pads floating at the water line (pos.y is the water,
  not the pool bed), each a few mm higher than the last so they never z-fight, and on about a
  third of beds one off-white lily. Pools 0.45 to 1.7 m deep inside the marsh.
- Seed 1126 (3 km): about 1,440 reed clumps and 95 lily beds. The pools are rarer than I
  expected (about 0.1% of the island), so lilies are few; a follow-up widens them to marshy lake
  edges if they look bare.

**How it finds the marsh:** random tries over the whole island hit marsh about 1 time in 100
(7 µs a look). Instead `_place_marsh` walks a 20 m grid, one `marsh_at` at each cell's middle,
and tries 6 spots only in cells at least 0.2 marshy: 0.22 s on seed 1126 in this container,
where `Props` took 3.5 s on the same run. `WorldCache` stores flora, so a returning join pays
nothing. `IslandGen.marsh_at` / `WorldGen.marsh_at` are new: the same weight `_land3` and
`_biome3` use, but it also answers under the water (where the biome only says "water"), and it
is 0 on v2, kingdoms and Ashgrove. Its first look is the fen noise, so most of an island costs
one noise read.

**Never shifts anything:** the marsh is appended after the palms, so every older spot (and
v2's whole flora, the live island until its wipe) is untouched; `test_world_kingdom_dressing`'s
Ashgrove hash still holds.

**Not solid:** `Flora.is_solid(kind)` (false for flowers, reeds, lilies). `WorldSolids` and
`test_world_deco_solids` use it, so neither the camera nor anything else bumps on a reed.

**Render budget:** reed blades and heads 64 m chunks; blades drawn to 160 m with shadows, heads
and pads to 120 m, lilies to 90 m, none of those three shadowed. A marsh in view is a few
thousand blades at 8 triangles. Not thinned on Low yet (only flowers are, through `ranked_layout`):
if the marsh shows in the Low budget, add reeds to `THINNED` the way flowers are.

**Shots:** noon, golden and night, before and after, of a marsh pool on 1126 v3 at (275, 1028),
rendered with a scratch copy of `tests/client_smoke/biome_shots.gd` under xvfb/opengl3, in the
project files under `world/marsh-dressing/`. A first pass with 9 blades of 6 cm read as a few
stray cattails, so the clumps got 13 blades of 9 cm.

**Asked gameplay** (`docs/workstreams/gameplay.d/from-world-marsh-wade.md`) for the slower wade.

Next for world: the prop scatter speed follow-up, or camera solids for placed workbenches.

## 2026-12-05 — sprinter-figure

**What:** `game/procgen/sprinter_body.gd` (`SprinterBody`), world's "Basics 2: the sprinter's
figure", for gameplay's Combat 5 and client's "the sprinter on screen". Why it's more fun: you
know it's a sprinter from its shape (taller, thin, long arms, bowed and craned) before it moves.

**How, without touching the owner's #314** (`real_body.gd`, `real_sculpt.gd`, still open):
- Shape: `Carved.style` with `zombai`, Lean build (`BUILDS[0]`), no hat or beard, bald or
  cropped. RealBody shapes by build/face/hair only, so the near and far bodies are Lean Zombai
  shapes it already knows how to build. Budget held by the test: near and far triangles under
  `RealBody.MAX_TRIS`/`MAX_TRIS_FAR`, carved under `Carved.MAX_TRIS`.
- Longer limbs: `stretch(sk)` sets new bone rests (upper arm and forearm x1.12, thigh and shin
  x1.06, the head's offset x1.35 for a craned neck) and raises `Hips` by what the legs gained,
  so the ankles stay at 0.06 m. The skin keeps `AvatarSkeleton.skin()`'s bind poses (the
  traveller's rest), so the meshes follow the bones and stretch over the joints' blend zones;
  `AvatarAnimator.apply_pose` sets each bone's position from its rest, so every clip keeps the
  long limbs. About 6 cm taller at the head.
- Hunch: `stance(t, sd)`, spine and chest bowed 0.62 rad between them (walker 0.32), head up to
  look ahead, knees bent, arms hanging forward; a quick breath and a rare head twitch.

**Tried and dropped:**
- Non-uniform node scale for "thin": it shears when the bones rotate. The Lean build is enough.
- Paler near rags: RealBody's Zombai cloth is the `CLOTH` kind, painted in `_paint_cloth` with
  no dye, so the near body can't be recoloured from a style. I only matched the carved far
  figure (`rag`) to that near wool so nothing changes colour at 32 m; it is paler than a walker's
  far clothes. Follow-up filed for after #314.
- Opengl3 renders for shots: the realistic shader looked wrong there; use lavapipe Vulkan
  (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`, xvfb, Forward+), dressed in about 7 s.
- An in-world 40 m shot of the carved far figure: the meadow's hills hid it from every angle I
  tried; the far figure is covered by the unit test instead.

**Shots:** noon and night turnarounds (front, three-quarter, side, back), walker on the left,
sprinter on the right: project files `zombai/sprinter-figure/`.

**Next:** gameplay's Combat 5 (the server side) can go now; client draws it with its gait.

## 2026-12-06 — sprinter-pale-rags

**What:** world's "Basics 2: paler near rags for the sprinter" (follow-up from #330). Why it's more
fun: a pale, thin shape at the treeline is a sprinter at any range, so you know to brace (it is
fast and fragile) before it closes. Before #330's follow-up only the carved far figure was paler;
past 32 m inward it put on the walker's grimed wool.

**How:**
- `RealBody`'s shader gets one float uniform, `rag_bleach` (default 0), on the look material
  (`look_material` reads a style's `rag_bleach`; it is in the material cache key). For the
  `CLOTH` kind only, it greys the colour by `RAG_GREY` (0.4) and lifts it `RAG_LIFT` (2.3) times
  in linear light. Meshes stay shared: no new shape, no rebuild, the walker and traveller
  materials keep 0 (travellers' hoods, caps and wraps are also `CLOTH`, so the default matters).
- `RealBody.bleach(c, amount)` is the same sum on the CPU; `SprinterBody.rag()` uses it, so the
  carved far figure wears what the near body shows and nothing changes colour at 32 m.
- The shader's constants come from the GDScript ones (`%RAG_LIFT%` replaced with `"%.4f"` so a
  whole number would still compile as a float).

**Tried:** lift 2.7 first: at noon the rags got close to the sprinter's pale skin and the holes
stopped reading. 2.3 keeps them apart (bleached rag luminance about 0.47 in sRGB, under bone).

**Shots** (lavapipe Forward+, a bare stage, sprinter left and walker right, before | after):
project files `zombai/sprinter-pale-rags/noon-before-after.png` and `night-before-after.png`.
At night the sprinter now reads clearly lighter than the walker under moonlight.

**Tests:** `test_world_sprinter_body`: the sprinter's material carries the bleach, a walker's and
a traveller's don't, bleaching is paler and greyer but never white, and the far rag equals the
near sum; the shader carries `RAG_LIFT`. Full unit suite green locally (1381 tests, with the 2 new ones, at lift 2.7; the sprinter and real-body tests rerun green at 2.3).

**Next for world:** camera solids for placed workbenches, or the prop scatter speed follow-up.

## 2026-12-07 — market-town

### market town (owner thread: "I feel like im running around in a field of nothing")

**What:** the owner asked for towns, places to loot and randomly generated places. Two findings
drove this PR:
1. **21 of the 32 sites on the live island (seed 1126, v3) are bare pads.** `IslandGen.LOCATIONS`
   places 17 kinds but `RuinLayout` only had plans for 4, so the market town (one per island, a
   must-have), watchtowers, mills, folds, the barber-surgeon, carts and the rest are flat, empty
   circles of grass. That is most of the "field of nothing".
2. **Every ruin vanished when the camera stood inside it.** `RuinKit.build_ruin` set
   `VISIBILITY_RANGE_FADE_SELF` on its MultiMeshes; with the camera inside a layer's AABB
   (walking into a village) the whole layer stopped drawing while its shadows stayed. Seen in
   lavapipe Forward+ standing by a village well on `main` (shot `village-noon-before-after.png`).
   Fade disabled; a test pins it. I didn't check a real GPU, but the camera is inside a
   village's AABB in normal play, so this very likely hit players.

**How (town):** `RuinLayout.town()` from the site's `layout_seed`: a market place (well, hall on
the second widest gap between streets, 2-5 stalls), 3-4 streets 46-56 m long, houses walked down
both sides of every street front-to-street with SAT checks against everything placed
(`_fits`, `rects_overlap`), 13% burned plots, a barricade across one street, bodies, rubble, and
the church (the village chapel piece, bigger, tower 15-17 m) in the widest gap. Houses are 65%
`townhouse` (new: stone ground storey, jettied timber-and-plaster upper storey, shake roof,
chimney; "whole" drawn far, "half" gutted to a frame and rafters, "gone" a shell) and 35% the
village `cottage`. New pieces: `hall`, `stall`, `barricade`, `plot`, `street` (flat trodden earth,
no camera solid: `RuinKit.FLAT_PARTS`). Loot order: strongbox, stalls, houses, barricade,
bodies, church (last two). About 30 spots on seed 1126, grade 3 table.
`RuinLayout.is_bare()` keeps grass off the town's streets, square and floors (cached per config,
one circle test per site off-pad).

**Live island:** additive. The town's pad already exists on v3 (nothing about the land moves),
props, flora and nodes already keep off pads, and no other ruin's loot index changes (the town
had no spots before; a test checks every other key is unchanged in count and unique).

**Tried:** 25% standing houses first: from outside the town read as footings and a tower. 45%
whole / 33% gutted / 22% shells reads as a town. Street earth was too orange at noon; greyed it.

**Numbers:** seed 1126's town is about 1,300 parts in 7 MultiMeshes (boxes, ~16k triangles
near), `RuinKit.parts` 21 ms; `WorldSolids.landmark_solids()` 1.65 s to 1.76 s on that island.

**Next:** the other 13 empty kinds, cheapest first: wrecked carts (on roads, 3-4 an island),
watchtowers (a far landmark), shepherd's fold, barber-surgeon, watermill, fisher's hut, old
meadow; then the bigger grade 3-4 sets (abbey, mine, fort, castle). Small finds between places
(camps, lean-tos, graves) need new sites, so they go behind generator v4 for the 7 January wipe.

## 2026-12-08 — small-finds

### generator v4: small finds between places (owner thread: "keep going")

**What:** `WorldGen.ISLAND_FINDS` (4), now `LATEST`, so the 7 January wipe rolls the next
island on it (`WorldWipe.roll`). Its land is version 3's; `IslandGen._place_finds` adds about 24
grade 1 sites on a 3 km island after every v3 site, with its own rng (`seed * 4877 + 61`), so
every v3 site, id, pad and rng draw is unchanged. Three kinds take turns (`IslandGen.FINDS`):
`travellers_rest` (firering, bedroll; body, sack), `lone_grave` (one opened grave, a spade;
body, crate) and `cairn_cache` (a stone cairn; crate, sack). Each keeps a 3 m patch clear of
grass (`bare`) so you can spot it. `Ruins.is_find` keeps them off the map (stumbled on) but
they are ordinary sites otherwise: loot, a grade 1 guard by day. On 1126 v4: 56 sites, loot
spots 179 → 227.

**Safety:** `test_world_finds` pins 1126 v3 and 7 v3 (terrain, nodes, biomes, sites and loot
spot count) bit-for-bit, and checks v4 keeps every v3 site where it was. The bot test's island
phase now runs a second wave after the v3 and v2 islands: a server on `1126:4:3000` with 4 bots (a wave of its own, because three island servers plus their bots at once starved a 4-core box: bots on v3 timed out). Bots in each wave now wait until every server in it has built its world.

**Note to the next v4 item:** v4 is open until the wipe. Old clients clamp an unknown version to
their own `LATEST`, so a client from before this change would draw a v4 island as v3 (no finds
drawn, but the server still serves their loot): the weekly release before 7 January covers it.

## 2026-12-08 — small-landmarks-2

### small landmarks, part 2a (owner thread: "keep going")

**What:** set pieces and loot for four more kinds that were bare pads on the live island:
`fishers_hut` (grade 1; log hut, boat pulled up, drying rack; crate, sack, the fisher),
`old_meadow` (grade 1; a cold fire ring with 3-5 tents, some fallen; a sack in each standing
tent, a cart with a crate, a body by the fire), `toll_bridge` (grade 2; roofed toll house on the
river side of the pad and a tollgate; chest, crate, the tollman) and `old_mine` (grade 3; adit
in a spoil heap, rails, an ore cart, a half-fallen store house; two crates, a chest, a sack, two
bodies). New RuinKit pieces: boat, rack, tent, firering, tollgate, adit, rails, orecart. On seed
1126 v3 bare sites go 8 → 3 and loot spots 128 → 148.

**Why no generator bump:** all of it is additive set pieces on existing pads; the land, props and
nodes of v3 are untouched, and no existing loot key moves (these kinds had no spots before).

**Not done / known:** the toll bridge has no deck over the river (it would change the land, so v4
only). The "duplicate" old mine on the live island is by design: IslandGen places two old mines
(LOCATIONS count 2.0), and v3 is frozen, so it stays. Next: walled abbey, garrison fort, fallen
castle, then small finds between places behind generator v4.

## 2026-12-08 — small-landmarks

### small landmarks (owner thread, follow-up to #343: "keep going")

**What:** set pieces and loot for five location kinds that were bare pads on the live island:
`wrecked_cart` (grade 1; sack, body, crate), `watchtower` (chest inside, the watchman, a crate
by the woodpile), `shepherds_fold` (crate in the bothy, shepherd by the gate, sack in the pen),
`barber_surgeon` (chest, crate by his trestle, body at the door, sack off the cart) and
`watermill` (crate inside, two sacks, the miller). On seed 1126 v3 bare sites go 21 → 8 (after
#343's town) and loot spots 97 → 128.

**How:** `RuinLayout.wrecked_cart/watchtower/fold/surgeon/watermill`, reusing the cart, cottage,
townhouse, logpile and rubble pieces. New `RuinKit` pieces: `watchtower` (10-12 m stone shaft in
courses, door, slits, charred parapet stubs, one face broken; walls drawn far), `fold` (dry-stone
ring with a gate gap and a tumbled stretch), `wheel` (undershot mill wheel), `millstones`,
`trestle`. The mill reads the river distance field round its site (`_river_side`) so the wheel
stands at the water end.

**Live island:** additive only; these kinds had no loot spots, so no existing key moves (test).

**Still bare:** fisher's hut (island sites, not the beach shacks), old meadow, toll bridge, old
mine, walled abbey, garrison fort, fallen castle.

## 2026-12-08 — strongholds

### strongholds: abbey, fort, castle (owner thread: "keep going")

**What:** set pieces and loot for the last three bare kinds on the live island. New RuinKit
pieces: `curtain` (a wall round any polygon, cut into ~2.4 m lengths that each sit on their
own ground and sink 0.6 m so slopes don't show daylight under them; battlements, a gate gap,
breaches with spilled stones), `cloister` (a ring of columns with arcades and sills, some
fallen into drums) and `graves` (headstones on mounds, some flat, some opened from below).
`watchtower` takes `size`, `wall` and `ladder` now, so the same piece draws corner towers,
gate towers and the castle's 11-12 m keep.
- `walled_abbey` (grade 3, 8 spots): dressed-stone precinct wall, church (the chapel piece at
  8 x 16 m, tower 15-17 m), cloister and well, dormitory, graveyard, a cart in the gate yard.
- `garrison_fort` (grade 3, 9 spots): square curtain with battlements, 4 corner towers and 2 at
  the gate, two barracks, the armoury, a well and a barricade inside the gate.
- `fallen_castle` (grade 4, 14 spots): 6-8 sided curtain about 32 m out, a tower at every
  corner, a gatehouse, the keep (16-18 m, far-drawn), great hall, chapel, stables, well,
  barricade and a 7-10 m breach.
On seed 1126 v3 bare sites go 3 → 0 and loot spots 148 → 179 (v2: 188).

**Budget:** the castle is 880-990 parts (650-750 far-drawn), the fort 500-550, the abbey ~330;
the unit test caps them at 1,400. They are MultiMesh instances, one draw per layer.

**Tried and dropped:** the fort's breach soldier first lay 4 m inside the breach, which put him
on top of the armoury's or barracks' loot when the breach fell behind a building; he now lies
just outside the wall. The barricade's two bodies moved back half a metre from its crate.

**Live island:** additive only; these kinds had no loot keys before, the land is untouched.
Players don't collide with ruin walls (camera solids only), so walls never trap anyone.

## 2026-12-09 — barrow-loot

### Loot by place: the barrow

- New `Loot.PLACES.barrow_tomb`: stone maul, cloth, torch, on top of the grade 1 table.

## 2026-12-09 — barrow-tomb

### Barrow tombs: a sixth small find (generator v4)

- `IslandGen.FINDS` and `Ruins.FINDS` gained `barrow_tomb`, labelled "Barrow". `FIND_COUNT` went from 30 to 34 so each of the six kinds still turns up four or more times on a 3 km island. Finds are placed last on v4, and v4 isn't live, so no live site moves.
- `RuinLayout.barrow_tomb`: one `barrow_mound` piece along the pad's x. Loot is a chest at the doorway and a body by the mound's side. The bare ground is the usual find clearing plus a trodden patch in front of the door.
- `RuinKit._barrow_mound`: three laid cylinders, each shorter and higher, so the mound humps up from a low skirt. Turf is dry grass going to heath. Two stone jambs, a lintel and a dark passage face, plus the blocking slab pulled down in front. Mound and doorway are drawn far.
- What didn't work: one long cylinder read as a fallen log or a pipe. Layering three fixed that.
- Shot: `/mnt/project-files/world/barrow/`.

## 2026-12-09 — battlefield

### The old battlefield (generator v4)

- `IslandGen.BATTLEFIELD` (grade 2, radius 26, farmland or moor, inland 0.2–0.75, ≥200 m from the landing, one per 3 km island), placed by `_place_battlefields` right after the quarries with its own rng (`seed*3329+83`). Of ten good spots, it takes the one whose ground rises and falls least 1.5 radii out: they chose a flat field.
- `RuinLayout.battlefield`: the line across local x facing +z in three runs with gaps where it broke, the trebuchet, banner, two tents (one down), the supply wagon (reused `cart`), and `war_graves`. Loot: a chest in the captain's tent (the chest bias is weapons, which suits it), a crate at the wagon, and two bodies behind the line.
- New RuinKit pieces: `shield_line` (log-and-earth bank, round painted shields propped on its front with iron bosses, some dropped flat or split, spears and pikes stuck in at angles, arrows in the turf in front, a helm), `trebuchet` (two A-frames on sills, braces, axle, the arm canted with its long end and sling on the ground, one front leg snapped, the counterweight box torn off and split with its stones spilled), `war_banner` (a leaning pole, crossbar, faded cloth with ragged tails), and `war_graves` (barrows marked with a spear or a plank cross, one opened from below).
- What didn't work: the first bank was a RuinThatch box and read as a plank deck; it is now RuinRound on its side, half sunk. Shields lying flat or leaning low vanished in the grass, so most now stand propped on the bank's front at 0.15–0.4 rad, 0.9 m across and drawn far. Paint lerped only 0.45 toward old plank broke the 0.45 saturation rule for madder red; it now lerps 0.6–0.8.
- Shots: `/mnt/project-files/world/battlefield/` (line, trebuchet, camp). Landmark shots get `old_battlefield` and an `old_battlefield-far` view at 90 m.
- Next: walkers lying among the shields (risen when you come near) would make it a real fight; a few more in its guard than a usual grade 2.

## 2026-12-09 — beacon-tower

### Beacon tower on the cliffs (generator v4)

- `IslandGen._place_beacons` runs on v4 after the windmills, with its own rng (`seed * 6271 + 41`). It looks at angles where the cliff noise is ≥ 0.55 and spots with shape 0.86 to 0.95 that pass `_site_ok` (radius 12), weighs 16 of them, and takes the highest. The pad's rot points +z inland, so the door faces the island.
- Spots nearer the edge (shape 0.9 to 0.965) mostly fail `_site_ok`'s evenness ring, because the cliff falls away inside 12 m. So the tower stands 50 to 150 m back from the drop. The land there is only about 3 to 4 m over the water, because v3 coasts are low. If it should read as a headland, raise the land under a beacon pad or relax the evenness check for this kind.
- Seed 42 has no cliff spot good enough, so it gets no tower. `count` is 1 and the minimum is 1 only when a spot exists.
- `RuinKit._beacon` builds 4 cylinder courses that narrow slightly, a soot band and broken crown stubs (far), a door and lintel, and slits. `_brazier` is a tipped iron drum with hoops and char. The plan reuses `hut`, `logpile` and `rubble`.
- Shot: `/mnt/project-files/world/beacon/`, taken from the seaward side with the fallen stone in front.

## 2026-12-09 — bench-camera

_Owner-requested extra run past the week's builder budget (project thread "Keep building from the
backlog")._

Item: world "Camera solids for placed workbenches" (follow-ups from #267 and #259). Kept clear of
the world thread's open PR #351 (it touches `ruin_kit.gd`, `ruin_layout.gd`, `island_gen.gd`,
`worldgen.gd`; this one only `world_solids.gd` and one line in `action_camera.gd`).

**Fun:** your own camp never puts the camera inside the furniture.

What changed:
- `WorldSolids.placed_bench_solids()`: one solid per bench in `Benches.placed` (the client keeps it
  from `s2c_benches` in `PlacedBenches.sync`), built by `solid_of` from the very `Workbench.parts`
  that draw it, rebuilt only when the list's text changes. `near_placed(pos, radius)` reads them.
  They're kept out of `near()`/`all()` on purpose: those are the fixed world, cached per world
  config, and unit tests brute-force them.
- `ActionCamera.camera_solids` adds `near_placed`.
- Test: `test_placed_workbenches_keep_the_camera_out` (every vertex inside, found from its spot,
  gone when the bench is, and in `camera_solids`).

Not done: `CoastDress.parts()` solids (driftwood, dune fences): the item says only if the camera is
seen inside one; nobody has reported it.

## 2026-12-09 — birch-sway

### Birch crowns sway (follow-up from the reeds sway)

- `Flora.layer_material("BirchCrowns")` now returns the reeds' world-sway foliage material ("reeds": 0.14 m at the top, t² from the crown's foot). That's no new material, so the node and flora cap stays at 9. The crown's foot sits on the trunk and doesn't move, so it never slides off.
- `test_birch_crowns_sway_with_the_reeds` holds it.

## 2026-12-09 — bridges

### Stone bridges where roads cross rivers (generator v4)

- `IslandGen._place_bridges` runs last in `build` on v4 (after finds and dunes), so no v3 or v4 placement sees a bridge. It walks each road a metre at a time; "wet" is inside `RIVER_HALF_WIDTH + 1.5` of a river and under water + 0.5. A wet run of 2 to 40 m becomes a bridge, with each end pushed out by `_dry_end` (3 m, then on until the bank is 0.6 m over the water, at most 15 m more).
- `bridge_at` gives the deck height and a blend weight. The deck ramps from each bank's height up to water + 1.1 over the first and last 30%, and is level between. `_land3` lifts the land to the deck, so walking, the camera, nodes and the terrain mesh all agree with no new collision code.
- `RuinKit.bridge_parts` draws it from absolute transforms in 2 m segments: a cobbled deck 0.03 above the ground, parapets (12% missing), side walls down to the river bed, a dark arch slab on every third segment over water, and riprap. `WorldSolids.landmark_solids` adds the parapets and walls; the deck is flat (`FLAT_PARTS`).
- Tried first: one "Bridges" multimesh node for all bridges. It vanished, because the visibility range is measured from a node that spans the island. Now each bridge is its own node.
- Tried first: ends where the road left the water. Some banks are below the waterline there, so the deck stepped down into the river. `_dry_end` fixed it.
- Known: the 4 m terrain grid shows a few triangular earth faces beside the raised ends. They are hidden mostly by the side walls. If they read badly in play, add earth-coloured wing walls at each end.
- Counts: 1126 has 4 bridges, 7 has 4, 99 has 3, 5 has 1. Shots: `/mnt/project-files/world/bridges/`.

## 2026-12-09 — chapel-door

### Chapel front dressing (follow-up from #295)

- `RuinKit._chapel_front_dress` adds a plinth either side of the door, alternating long and short quoins up both front corners, jamb blocks and a proud lintel at the door, and a few thin darker courses across each half. Everything is 7 cm proud of the front face.
- It uses its own rng (the piece's seed + 1), so the rest of every chapel (wall tops, gable courses, rafters) is drawn exactly as before. This is a client-only look on the live v3 island: no loot spots or layout change. The new parts are near-range (not `far`); the far silhouette is unchanged.
- `landmark_shots.gd` gets a `chapel-door` view. Before/after: `/mnt/project-files/world/chapel-door/`.

## 2026-12-09 — chapel-loot

### Drowned chapel loot

- `Loot.PLACES.drowned_chapel`: bandage 12, cloth 10, torch 10, waterskin 4, on top of grade 2. New test file `test_world_chapel_loot.gd` (a new file, so it does not conflict with `test_world_loot_by_place.gd` edits).
- The burning ground and the gallows get theirs once their PRs (410, 418) merge, because `test_every_place_is_a_ruin_kind` needs the kind on main first.

## 2026-12-09 — coaching-inn

### Coaching inns (generator v4)

- `IslandGen.INN` (grade 2, radius 22, inland band 0.12 to 0.8, 2 on 3 km). `_place_inns` runs after the battlefield with its own rng (`seed * 3881 + 101`).
  - It picks a point on a road line (not an end) and checks `_site_ok`.
  - The road must run straight through: `road_d` stays within the half width at every 4 m from -20 to +20 along the line's direction.
  - No other road may come within half width + 4 m of the four buildings (`INN_CLEAR`).
  - `rot = -d.angle()`, so local +x runs along the road.
- `RuinLayout.coaching_inn`, with the road along x:
  - At -z: the inn (a townhouse, door to the road) and its stable (a barn).
  - At +z: the smithy (a hut, with a trestle out front for the bench) and a cottage.
  - A well at one end and a cart on the verge.
  - Loot (7): the inn chest, a body at the inn door, a stable sack, a smithy crate, a cottage crate, a cart sack and a body in the road.
- New `RuinLayout.INN_YARD` (20). Built from existing pieces only.
- Shot: `/mnt/project-files/world/coaching-inn/`.

## 2026-12-09 — country-barrow

### Countryside barrows match the barrow find

- `CountryDressing`'s `barrow` now uses the barrow find's three laid cylinders (a low skirt, a body and a top), with the same heath-going turf. Its doorway has a sealing slab (`barrow_seal`) in place of the dark mouth, so a sealed barrow (dressing) reads differently from the broken-into find with its chest.
- Shot: `/mnt/project-files/world/countryside/cb-cd_barrow-noon.png`.

## 2026-12-09 — countryside-more

### Countryside dressing: four more kinds

- `CountryDressing` gained `broken_fence` (farmland), `stumps` (forest, pine hills), `boulders` (moor, pine and stone hills) and `wayside_cross` (farmland, moor), all added to `BY_BIOME`, `KINDS` and `REACH`. Seed 1126 goes from about 230 spots and 1080 parts to 228 spots and about 1390 parts, with more variety per biome.
- Broken fences are rare (about 4 on seed 1126). The farmland is crowded with field walls, and the fence's reach plus `WALL_CLEAR` rules out most cells. I shortened the run to 4 or 5 posts (reach 3.8) to get any at all.
- One box per boulder read as a crate. Two boxes crossed at 45 degrees plus a smaller cap knock the corners off cheaply.
- Shots: `/mnt/project-files/world/countryside/cd2-*` and `cd3-*`.

## 2026-12-09 — countryside

### Countryside dressing (generator v4)

- New `procgen/country_dressing.gd` (`CountryDressing`), client-only like the field walls and road dressing, v4 islands only (`enabled()`); v3 builds an empty node.
- `spots()` draws one candidate per 95 m grid cell (rng `seed * 7019 + 43`), keeps 60%, and picks a kind from the cell's biome table (`BY_BIOME`). Every draw happens per cell whether it's kept or not, so cells never shift each other. Seed 1126 gets about 230 spots and 1080 parts.
- `_ok` keeps each spot (by its `REACH`) clear of the spawn plot, roads, rivers, water, ruin sites, field-wall runs and resource nodes.
- Kinds: haycocks (a new cone mesh, `RuinCone`), scarecrow, plough, skeps, standing stone, barrow, stone circle, dead tree, fallen log. Colours come from Palette and RuinKit, all s < 0.45.
- `build()` chunks each layer as `Country*` with `Chunks.build`; `Chunks.RANGES` gained the five Country layers (180 to 280 m).
- What didn't work: haycocks as stacked boxes read as crates, so they became cones. The first barrow turf was lawn-green against the moor; it's now dry grass going to heath.
- Not solid: players walk through these, the same as field walls.
- Shots: `/mnt/project-files/world/countryside/`.

## 2026-12-09 — deserters-camp

### deserters' camps (generator v4)

`IslandGen.DESERTERS` (grade 2, radius 16, two per 3 km island) is placed after the quarries with
its own rng (`seed*1847+71`). It wants forest or pine hills, at least 200 m from the landing, and
a spot where the road raster reads its cap (40 m): out of sight of every road, which is the
point of a deserters' hideout and makes the woods worth leaving the road for.

`RuinLayout.deserters_camp`: a palisade (new kit piece: a ring of stakes leaning outward with
axe-cut points, an inner binding rail, two tall gate posts, a few stakes gone or fallen), the
lookout (the hunter's blind piece, taller), three tents round a fire ring (existing pieces), a
spear rack (new piece). Loot is richer than a find's, as a grade-2 hideout should be: a chest,
a crate and a sack of plunder, and two bodies. First render's stake tips were small cylinders
that read as flat tops; a block turned on its edge and half sunk gives a chisel point from any
side at no extra cost. Test: `test_world_deserters_camp.gd`. Shot:
`/mnt/project-files/world/deserters-camp.png`.

Next: deserters' camps would be a natural home for a tougher night (more walkers rising near
the plunder), once the gameplay stream wants risk graded by place.

## 2026-12-09 — drowned-chapel

### Drowned chapel (generator v4)

- `IslandGen.DROWNED` (grade 2, radius 16, inland band 0.08 to 0.9, 1 on 3 km). `_place_drowned_chapels` runs after the inns with its own rng (`seed * 4441 + 113`), 180 m or more from the landing. It tries marsh first, then forest or farmland if an island has too little marsh. Seeds 1126, 7 and 99 all place theirs in the marsh. A probe found 140 to 250 marsh spots per seed that pass `_site_ok`.
- `RuinLayout.drowned_chapel`:
  - The chapel piece (tower 11 to 12.5 m, drawn far), a 2 by 3 churchyard to one side, a boardwalk from the door, and the marsh pools.
  - Loot: the chest by the altar, a body in the aisle, a body off the boardwalk, a sack by the graves and a crate by the porch.
- New RuinKit pieces:
  - `_boardwalk`: cross planks on stringers, stakes, some planks gone or sunk. The planks are flat parts.
  - `_marsh_pools`: up to 7 dark pools of peaty water (MARSH toward WATER, darkened, flat, no solid) with reed clumps, kept off the boardwalk and the churchyard.
- What didn't work: without the pools, the flattened pad read as plain grass. The marsh only shows past its edge.
- Shot: `/mnt/project-files/world/drowned-chapel/`.

## 2026-12-09 — field-walls

### field walls and hedgerows (generator v4, client only)

New `game/procgen/field_walls.gd` (`FieldWalls`), added by `WorldBuilder.build` after the flora.
A grid of 62 m fields, each corner jittered 14 m and the whole grid turned by a seeded angle, is
laid over the island; 30% of the edges are kept; an edge is only walked if one of its ends or its
middle is farmland, and then probed every 6 m: a run stands while the ground is farmland, dry,
not steep, off the spawn plot (48 m), roads, river and every site's pad, and outside a 3.6 m gate
gap per edge. A low-frequency noise picks wall or hedge by region. Stones: a broad lower course
and a narrower upper course across the joints, ~9% tumbled into the grass; hedges are dark leaf
clumps with an old thorn standing out now and then. Each stone or clump also keeps off resource
nodes (2.2 m), roads and the river between probes. Chunked (`Chunks`), drawn to 220 m (walls) and
260 m (hedges).

Numbers on 3 km islands (seeds 1126, 7, 99): 6.2 to 7.1 km of wall and 2.9 to 4.1 km of hedge,
9.5k to 11.3k instances, about 0.36 s to generate at world build (most of it `biome_at`).

Tried first: 42% of edges and moor as well as farmland gave 18 km and 0.9 s, a maze. Single-course
1.5 m blocks read as a concrete barrier; two courses read as dry stone. The first run ended a
run half a probe past its last good look, which put wall ends on roads; runs now end at their
last good look. Test: `test_world_field_walls.gd`. Shot: `/mnt/project-files/world/field-walls.png`.

Not done: walls aren't camera solids (they are under the camera's height) and nothing collides
with them, like every other ruin piece.

## 2026-12-09 — fishing-village

### Fishing village (generator v4)

- `IslandGen.FISHING_VILLAGE` (grade 2, radius 24, inland band 0 to 0.4, 1 on 3 km). `_place_fishing_villages` runs after the battlefield with its own rng (`seed * 3571 + 89`), 150 m or more from the landing, through `_site_ok(..., "shore", ...)`. Of 16 sea-shore spots (lake shores are skipped) it takes the one standing furthest back from the wet sand (outline shape 0.975 or more), and caps the pad's blend so it ends before that sand. That keeps `test_world_dunes`' waterline check, which failed on the first try (14 of 1465 points moved by 6 to 8 cm). Local +z faces the nearest wet sand.
- `RuinLayout.fishing_village`:
  - 5 or 6 dwellings in an arc across the landward side, doors toward the water. One is a cottage (whole or half roof) and the rest are fishers' huts.
  - A well in the middle, 3 racks, and 3 boats at the front.
  - Loot (7): the cottage chest (a crate if it has lost its roof), 2 hut crates, 2 sacks under the outer racks and 2 bodies by the outer boats.
- New `RuinLayout.FISHING_YARD` (21.5).
- Only existing kit pieces are used, so there's no new geometry. I tried a jetty and dropped it, because the site pad flattens the ground under it: a jetty inside the pad never reaches water.
- Shot: `/mnt/project-files/world/fishing-village/`.

## 2026-12-09 — land-speed

### The island's ground reads with fewer calls (scatter speed, part of the way)

- Profiled a 3 km v3 island. The forest scatter takes about 1.5 s; of that, `near_sand_at` takes 0.65 s (its 16-point ring), the 25k tries' heights 0.35 s, and `biome_for` 0.17 s. Flora takes about 3 s, nearly all of it `Terrain.height`. So the lever is the cost of one height read.
- `IslandGen._land3` now inlines `shape`, `cliff` (sharing one `atan2`), `_mount`, `hill_weight` and `WorldGen._uplift`. It skips `marsh_weight` where the fen noise is ≤ 0.08, which is that function's own early return. It reads the lakes' wobble once, and only when a lake is within `LAKE_REACH` (radius × 1.4 + 6 m, past the widest a wobble can reach).
- `land()` alone went from about 9 µs to 7 to 8 µs (10 to 25%). It's noisy on this 4-core box, and the full `Terrain.height` path gains less. This is a modest win, not the half the backlog asked for.
- `test_world_land_speed.gd` holds it bit-for-bit to a frozen copy of the old `_land3` at 40k random spots on three v3 islands. The speed check only asks for "no slower than +20%", so a busy CI box can't flake it.
- Next for real speed: the sand ring in `near_sand_at` (16 height reads for each low spot). A coarse cached "lowest ground within r" raster would let most spots skip it, but it has to give the same answers as now. Or move height to a compiled path when GDExtension is on the table.

## 2026-12-09 — late-parry

### Bot test: a late parry answer no longer fails the night wave

- CI on #361 failed in the night wave with `[qa_night_walkers] s2c_block said we parried with no guard raised for it`. The diff touched nothing in combat.
- Root cause: `qa_night_walkers` settles a defence try `DEFENCE_SETTLE` (0.5 s) after the windup it read from s2c_gloam (5 Hz). On a loaded CI box, the server's parry answer can arrive after that, so the bot had already settled the try, lowered its guard and cleared `_try`. The parry then looked like one nobody tried.
- Fix: keep the last try that settled with its guard up. A parry within `LATE_ANSWER` (1.5 s) of it moves that try's count to "parried" and is reported as `late_parries`. A parry with no recent raised try still fails.
- `test_a_late_parry_still_counts_as_a_parry` fails on main's behaviour with the same message as CI, and passes with the fix.

## 2026-12-09 — loot-by-place

### Loot by place

- `Loot.PLACES`: per ruin kind, extra `[item, min, max, weight]` entries drawn together with the grade's table (`table_for(grade, place)`). `Loot.place_of(spot, ruins)` gives a spot's ruin kind, and the server passes it to `roll` in both the search and `/loot`. A place not listed, or a spot outside any ruin, keeps exactly its grade's table, and `roll` without a place behaves as before (default argument).
- This is live on the v3 island too (its places are the same kinds); it's a loot change, not a world change, so nothing moves and nothing is stored.
- Weights are modest, so the grade still decides quality: e.g. the old mine adds stone 22, pickaxe 8, torch 10 to grade 3's 92. The test checks a mine crate holds stone in over 15% of searches, an abbey never does, a hunter's blind sack has over twice a farmstead's hides, and the barber-surgeon's bodies give cloth bandages.
- No bot behaviour: the bot test runs on Ashgrove, which has no ruins; gameplay_loot's stand-in chest ("test:0") has no place, so it is unchanged.
- Next: the orchard's extras get apples once the apples item is on main (PR 383); the manor (PR 387) and the battlefield (PR 385) get their own lines when they land.

## 2026-12-09 — manor

### The manor house (generator v4)

- `IslandGen.MANOR` (grade 3, radius 30, farmland, forest or moor, inland 0.25–0.7, ≥250 m from the landing, one per 3 km island), placed by `_place_manors` right after the quarries with its own rng (`seed*2459+97`).
- `RuinLayout.manor` is composed from pieces that already exist, plus one new piece: a low dressed `curtain` (1.8–2.1 m, no merlons, gate at the front, one breach on the kitchen's side), a big `townhouse` as the house across the back (whole roof 60%), a `cottage` kitchen wing, a `barn` stable, a `well`, a `cart`, and the new `dovecote` in a front corner.
- `RuinKit._dovecote`: a round stone tower with a plinth and a dressed string course, three staggered rows of nesting holes, a low door with a lintel, a stepped conical roof of shakes (60% have half the eaves fallen with bare rafters), and an open lantern on top. Body and roof are drawn far.
- Loot: two chests in the house, a crate in the kitchen, a crate and a sack at the stable, a sack at the cart, a body at the house door and one outside the gate. Grade 3 brings its guard.
- What didn't work: a 2.3–2.7 m wall hid the house from outside; it's now 1.8–2.1 m, a garden wall rather than a fort's. The first test read `RuinLayout.plan().pieces.map(...)` into an inferred var and failed to parse; it's typed now.
- Shots: `/mnt/project-files/world/manor/` (outside, gate, yard).
- Next: a walled kitchen garden or a fishpond in the yard; the house could take a second floor you can climb to once building interiors walk.
- After the battlefield merged, seed 7 had no room left for a manor placed last, so the manor stays placed right after the quarries (before the deserters and the battlefield). The battlefield's shield paint is now capped at saturation 0.4, because on one layout the brightest cloth broke the muted check.

## 2026-12-09 — mill-sails

### windmill sails turn (client only)

`RuinKit._windmill` tags each sail part (`mill_stock`, `mill_rail`, `mill_bar`) with
`spin: {pivot, axis, seed}`: the windshaft's hub in world space and its level axis. `layout()`
skips them; `spin_layout()` groups them by pivot with transforms relative to it, and
`build_ruin` hangs them on a `MillSails` node (new `game/procgen/mill_sails.gd`) placed at the
hub. `MillSails` turns one basis a frame: a drift of 0.16 rad/s (about 40 s a turn) scaled by two
slow sines, floored at 12% so it never quite stops; each mill has its own phase from its seed.
`WorldSolids.landmark_solids` leaves spinning parts out: a still camera solid where a sail once
was would lie. Server and generator untouched; parts() still lists every part, so the windmill
tests and budgets are unchanged. Test: `test_world_mill_sails.gd`.

Sound: `Sfx.mill_creak(variant)` is a stick-slip creak, a train of friction catches at 30 to 55
a second ringing a damped two-pole resonance near 380 Hz over a low sawtooth groan, low-passed
(peak about 0.4, rms 0.075). `MillSails` plays one on its own AudioStreamPlayer3D (55 m, -9 dB)
every 4 to 9 s, sooner in gusts, never while the sails crawl in a lull (`creak_due`). The two
variants are generated once and shared by every mill.

Not tried: per-vertex shader rotation (cheaper, but the sails are MultiMesh instances of the
shared box mesh, so a node is simpler and costs one transform per mill).

## 2026-12-09 — more-finds

### Two more small finds (generator v4)

- `IslandGen.FINDS` and `Ruins.FINDS` gain `hunters_blind` (loot: body and sack) and `charcoal_camp` (loot: body and crate). `FIND_COUNT` goes from 24 to 30, so each of the five kinds still gets about 6 per 3 km island. All of it is v4 only, and v3's fingerprints don't move.
- New RuinKit pieces:
  - `blind`: four poles, a plank floor at 2.2 to 2.7 m with planks missing, rails, and a leaning ladder.
  - `clamp`: 7 stacked earth discs narrowing to a dome, char patches, and a ring of turf sods.
  - The camp reuses `logpile` and `spade`.
- Shots: `/mnt/project-files/world/finds-2/`. The clamp still reads a little stepped up close. A real dome mesh would be smoother if it bothers anyone.
- Not done: a camera solid check for the blind's ladder beyond the generic landmark solids, which cover it.

## 2026-12-09 — old-gallows

### Old gallows (v4)

- `IslandGen.GALLOWS` (grade 1, radius 10, two per 3 km island), `_place_gallows` (seed*4643+127, after the inns): picks a road point, sets the site's rot so its local +x runs along the road and +z faces it, and stands the site `GALLOWS_ROAD` (7.5 m) back from the road. It is kept only if the road really runs past the front and no road runs through the centre (a bend or a junction would put the road through the stage).
- `RuinLayout.old_gallows`: gallows (stage, trap, two posts, beam, braces, 2-3 cut ropes, steps, a fallen ladder), a gibbet to one side (post, arm, strut, chain, a tipped cage of four bars and three bands), and three graves of the hanged behind, sometimes all opened. Loot: two bodies, a sack. Grade 1, so no chest.
- `RuinKit._gallows`, `_gibbet`. The posts, beam, gibbet post and arm are far parts, so the frame reads from down the road.
- I wanted crossroads gallows, but roads only meet in or near towns, where spacing turns them away; roadside it is. A crossroads finder is a follow-up.
- Note to self: the graves hide in tall grass in the shot; that suits a shallow pit of the hanged, but if players miss them, clear the grass on graves.

## 2026-12-09 — orchard

### Old orchards (generator v4)

- `IslandGen._place_orchards` runs on v4 after the beacon, with its own rng (`seed * 3571 + 17`). It places `ORCHARD.count` (2 on 3 km) grade 1 orchards of radius 24 on farmland, 0.08 to 0.5 inland and 120 m off the landing.
- `RuinLayout.orchard` lays out 6 × 5 `fruit_tree` pieces at 5.2 m with jitter: 12% stumps, 13% dead, the rest live. It adds a `hut` press shed past the last row, an `orchard_ladder` against a live tree, and loot: a crate in the shed, a body by the ladder, and a sack under another tree.
- `RuinKit._fruit_tree` is a leaning trunk and three limbs, and for live trees a big crown block plus one per limb. The first crowns were axis-aligned boxes that read as Minecraft cubes. Turning each block 0.55 to 0.75 rad on X and Z makes a faceted clump that sits with the scatter's low-poly ash crowns. Trunks, limbs and crowns are `far`.
- About 150 parts per orchard, mostly crowns on the RuinThatch layer. That's fine at one or two per island.
- Shot: `/mnt/project-files/world/orchard/`.

## 2026-12-09 — quarry

### an old quarry (generator v4)

`IslandGen.QUARRY` (grade 2, radius 20, one per 3 km island) is placed after the orchards with its
own rng (`seed*2741+59`), so v3 and every earlier v4 site stay put. Of `QUARRY_LOOK` (14) good
spots in the hills, moor or forest, it takes the one with the steepest rise `QUARRY_BACK` (42 m)
out in any of 12 directions, and turns the site so the face (local +z) looks into that hill. The
pad flattens the floor; the hill keeps rising behind the face, which is what sells the cut.

Kit pieces: `quarry_face` (three tiers in a horseshoe, two courses each, tapering toward the
mouth: first try was full height all round and the arc's ends stood up like monoliths),
`treadwheel` (wheel of treads, rims and spokes on an axle between trestles, a two-pole jib with a
stay, a hoist rope and a hanging block), `block_stack` (rows 0 is the fallen block), and
`stone_sledge`. New helper `RuinKit._along(d)` stands a part's y axis along a vector. First render
had the stay and hoist ropes standing straight up: I'd forgotten to pass the tilt. New colour
`QUARRY_STONE`, field stone lerped toward linen. Test: `test_world_quarry.gd`. Shot:
`/mnt/project-files/world/quarry.png`.

Stone: `ResourceNodes.quarry_seam_spots()` puts three tier-2 rich seams (stone pickaxe) along
the foot of the face (`QUARRY_SEAMS`, site frame), appended after the beach pickings so no
older node id moves; v4 islands only. That makes the quarry the place to go for stone once
you have a stone pick.

The first CI run failed the island bot test: `gameplay_starting_beach` read the beach pickings
as the last ids in the node list, and the seams now come after them. New
`ResourceNodes.beach_range()` gives their ids; the behaviour and its unit test use it, and
`test_world_quarry` checks it on a v4 island.

## 2026-12-09 — reeds-sway

### Reeds sway (follow-up from #316)

- The blocker was that Emberlight's foliage sway is in mesh units. A reed blade is a unit spike scaled to about 9 cm × 2 m per instance, so the sideways sway was scaled down to almost nothing.
- Emberlight's FOLIAGE block now has `sway_world`. When it's above 0, the sway is in world metres: the bend share is t² up the mesh from `sway_foot` to `sway_tip`, or a fixed `sway_fixed` share for the whole mesh. It uses a slow gust, and the world offset goes through `inverse(mat3(MODEL_MATRIX))` back into mesh units before it is added. `MODEL_MATRIX` includes the MultiMesh instance transform, so the phase varies per clump. The old mesh-unit path is unchanged for everything else.
- `Flora.reed_material` uses named foliage materials "reeds" (tip 0.14 m, t²) and "reed_heads" (`sway_fixed` 0.72², which is the blade's share where the head sits), so heads never come off their blades.
- Checked on Forward+ (lavapipe) and Compatibility: both compile. Two frames 45 apart show the tips moved and the feet fixed (`/mnt/project-files/world/reeds-sway/`).
- `test_world_ember_veins` capped node and flora layers at 8 materials. It's now 9 with the reeds' two, still well inside the art bible's 24.
- The same `sway_world` path can now give the birch crowns a sway (the follow-up noted in `Flora.layer_material`). Not done here.

## 2026-12-09 — road-dressing

### road dressing (generator v4, client only)

New `game/procgen/road_dressing.gd` (`RoadDressing`), added by `WorldBuilder.build`. Walks every
road polyline, dropping a spot every 95 to 165 m on alternating sides, 1.6 m past the road's edge,
facing the road. Kinds by weight: milestone 4, dropped bundles 2, wayside cross, fallen signpost and
cart wheel 1.5 each. A spot is skipped in water, by the river, on the spawn plot (40 m), on a site
(pad + 4 m), on another road, by a resource node, or within 60 m of another (roads overlap near
sites). About 65 spots and 190 to 250 parts per 3 km island, under 10 ms to make; chunked as
RoadStone/RoadWood/RoadRound/RoadThatch at 120 to 200 m. No loot: they are there to be passed, and
the server never needs them. Test: `test_world_road_dressing.gd`. Shots: `/mnt/project-files/world/road-dressing.png`.

Tried: the landmark shot views went in at the end of `_views` first, but main's chapel-door view
now sits after the `FAR` block, so the first patch didn't apply; they now go just before the return.
The roads barely show in the shots: they're a soft colour change at this light. A worn verge or
ruts on the road surface would help both.

## 2026-12-09 — road-surface

### the roads show on the ground (all generated worlds, client only)

Found while dressing the roads (#380): the king's roads were only ever flattened
(`WorldGen._land`'s `road_k`) and drawn on the map (`MAP_ROAD`); the terrain colour never knew
about them, so you couldn't see one underfoot. `Palette._kingdom_ground_at` now lerps toward
`ROAD_TRACK` (packed earth and straw, muted) by `road_wear(x, z)`: `ROAD_WEAR` 0.75 on the track,
fading from a metre inside its edge to `ROAD_VERGE` 1.5 m past it. One raster sample per terrain
triangle. It applies to every generated world, the live v3 island included, because it is a
client-only look and the roads there are just as invisible. 4 m terrain cells make the edge
stepped on a diagonal road; in this low-poly ground it reads as a worn edge.
Test: `test_world_road_surface.gd`. Before and after: `/mnt/project-files/world/road-surface.png`.

## 2026-12-09 — site-loot-2

### Loot by place: manor house and fishing village

- New `Loot.PLACES.manor_house` (cloth, waterskin, stone maul, cooked meat) and `fishing_village` (plant fibre for the nets, cooked meat for the smoked fish, the odd wooden spear).
- The barrow and the coaching inn will get their entries once their PRs merge.

## 2026-12-09 — site-loot

### Loot by place: orchard and battlefield

- `Loot.PLACES.old_orchard` now leads with `apples` (3 to 6, weight 18) ahead of berries, now that the windfalls brought the item in.
- New `Loot.PLACES.old_battlefield`: stone and wooden spears, a stone maul, bandages and a cloth bandage.
- The manor house's entry waits for its PR to merge, because the test requires every place to be in `Ruins.LABELS`.

## 2026-12-09 — wild-herds

### v4: herds across the island and on the hills (owner: "Keep them running")

**What:** on generator v4 `Wildlife.generate` appends `_add_wild_herds` after the six landing
herds: about 14 herds on a 3 km island (scaled by area), homes anywhere on good ground at least
260 m from the landing, 150 m apart, never on a ruin's pad, from their own rng (seed + 308), so
the landing herds are drawn exactly as before. `good_ground` lets v4 grazers stand up to 32 m
(`HILL_HEIGHT`, under the 38 m snow line) instead of 14 m, so the pine hills get herds. Seed 1126
v4: 64 grazers in 19 herds, 9 above 14 m; seed 7: 61 in 18, 19 high. v3 keeps "18 grazers in 5
herds" (pinned in `test_world_wild_herds`), Ashgrove its meadow herds.

**Cost:** `Wildlife.step` for 64 grazers and one player measured about 2.1 ms a tick here against
1.3 ms for v3's 18 (lavapipe container, so slow). s2c_wildlife already sends only the grazers
within VIEW_RANGE of each player, so the wire doesn't grow.

**Note:** the landing herds on v4 also use the higher limit, so a v4 landing herd may now settle
a little higher than its v3 twin would; v4 isn't live yet, so nothing moves under anyone.

### 2026-12-09 — v4: dune relief

**What:** `IslandGen._land3` raises a ridge along the back of the sand on v4 (`V4_DUNE_AT`
0.947 on the outline, ±0.018, about ±24 m, up to `V4_DUNE_H` 2.6 m), shaped by a 90 m noise
(`L.dunes`, offset 25) into humps and gaps, never on cliffs and softened on roads. `L.dunes` is
made only after every site, road and find is placed, so v4's sites stand exactly where v3's do
and a pad on the ridge flattens it. On 1126 about a fifth of the band stands over a metre higher;
the wet sand and the sea are v3's (`test_world_dunes`).

**Tried:** 1.8 m high and ±0.016 wide first: in shots from the landings it barely read, so 2.6 m.
The ridge often falls where the noise keeps it low near landings, so the landing shots
(`beach_shots.gd --gen=4 --view=inland`) still show little of it; a shot aimed at a tall stretch
is a follow-up if it needs judging by eye.

## 2026-12-09 — windfalls

### Windfall apples in the orchards (generator v4)

- New item `apples` (appended to `Inventory.ITEMS` and the end of `ITEM_ORDER`, so no drop index moves): pack shape 1x1 stacking 20, burden 0.03, food 14 hunger (berries 10), eaten after cooked meat and before berries. Procedural icon: a russet apple in front of a yellowing green one, stalks, a leaf, a bruise.
- New node kind `windfall` in `ResourceNodes.ORCHARD_KINDS` (chained into `kind_info` after the beach kinds): 2 apples a gather, 2 charges, back in 300 s, by hand, 1.2 s bar ("Picking up Windfall Apples"), collect swing, a leaf flick for bits and the scrub rustle for shake.
- Placement: `ResourceNodes.windfall_spots()`, v4 islands only, appended after the quarry seams. Every other live fruit tree of each orchard in plan order, at most 4 an orchard, 1.3 m (x tree size) off the trunk on a side picked from the tree's own seed. `beach_range()` now subtracts the windfalls too, and the quarry test's "appended after" bound counts them.
- Look (`NodeProps._windfalls`): ten small apples on the NodeStones lumps, two colours plus one bruised dark, four fallen leaves; picked over, two brown cores. First pass used 9-12 cm apples and they vanished in the grass at noon; 12-16 cm reads (shot: `/mnt/project-files/world/windfalls-close.png`).
- No protocol bump: apples only exist on v4 islands, which go live with the 7 January wipe; whatever wipe build ships v4 should check that every client in the field knows the new item (an older client would see an unknown item name in s2c_pack).
- No bot behaviour: the bot test runs on the live v3 island, which has no orchards. The unit test covers placement, the item and the look.
- Next: the orchard's sack could roll apples (`Loot` sack table), and a few apples in the live crowns would read from further off.

## 2026-12-09 — windmill

### Windmills (generator v4)

- `IslandGen._place_windmills` runs on v4 after the carts and before the finds, with its own rng (`seed * 7919 + 23`), so every v3 site and id stays put. It places `WINDMILL.count` (2 on 3 km, at least 1) grade 2 mills on farmland or moor, in the 0.15 to 0.7 inland band, kept 120 m off the landing. For each mill it weighs `WINDMILL_LOOK` (12) good spots and takes the one that stands highest over the ground 60 m round.
- `RuinLayout.windmill` lays out:
  - The `windmill` piece.
  - A `fallen_sail` off the breast.
  - Millstones beside it.
  - Loot: a crate in the roundhouse, a sack by the ladder, and a body by the fallen sail.
- `RuinKit._windmill`:
  - A 14-segment stone roundhouse with a door gap.
  - Crosstrees and quarter bars.
  - The post, and the boarded body leaning slightly, with a pitched roof.
  - A shaft and three lattice sails at a seeded angle.
  - A tail pole and a ladder.
  - The post, body, roof, shaft and stocks are `far`, so the silhouette shows to 900 m.
- `test_world_finds` now takes the finds as the v4 additions that are finds, because windmills come first.
- Shot: `/mnt/project-files/world/windmill/`.

## Apiary (generator v4)

- New grade 1 site `apiary` (`IslandGen._place_apiaries`, `RuinLayout.apiary`, `RuinKit._skep_bench`). About 1.5 per 3 km island, farmland first, then forest or moor in the band; `APIARY_SPACING` 0.6. v3 is unchanged (tested).
- A skep is three stacked RuinRound cylinders, each narrower, with a dark entrance block at the foot; one skep per apiary lies on its side in front of its bench (tested over ten layouts).
- Known: up close the stacked rounds read a little like tiered cakes. A fourth, thinner ring or a slight taper per round would help, if the round layer ever gets a cone.

## Arrows in the loot (follow-up from the short bow, #421)

- `Loot.PLACES`: arrows (2 to 5 or 2 to 4) at hunters_blind, watchtower, deserters_camp and old_battlefield.
- Adding arrows at weight 8 thinned the blind's hide share enough to fail `test_world_loot_by_place` ("far more hides than a farmstead", 34 to 26 on seed 2026), so the blind's hide weight went from 16 to 24. The blind is still mostly hides.
- `Loot.PLURAL` (just `arrow` for now) so a find reads "4 arrows", not "4 arrow". Other counted items keep their old lines on purpose, because the bot test matches some of them; widen the list one item at a time.
- Test: `test_world_arrow_loot.gd`.

## 2026-12-09 — beacon-knoll

### Beacon on a knoll (2026-12-09)
- v4 only. `BEACON.band` moved from 0.86-0.95 to 0.93-0.975, so the tower is 60 to 75 m from the sea rather than 120 to 185 m.
- The pad is raised `BEACON_LIFT` (7 m) and its blend is up to `BEACON_BLEND` (26 m), held short of rivers and lakes by `_water_gap`, the same rule other pads follow. `_knoll_ok` asks that the knoll's whole foot is on land (land ≥ 0.8 at r+blend+4 all round) and that the sea is within `BEACON_SEA` (70 m) of the foot, seaward.
- Measured on seeds 1126, 7, 99, 4242 and 31337: the tower stands 9.1 to 9.6 m, 7.5 m over the land 20 m out and about 2 m at 40 m. v3 coasts are only about 1.5 to 3 m high, so before this the tower sat on flat ground.
- Tried first: loosening the evenness check alone. I didn't ship it, because the coast has no drop to stand over, so the tower would still read as flat.
- Shots: `/mnt/project-files/world/beacon-knoll/` (from the beach, and over the tower to the sea).
- Next: a path up the knoll if players find the seaward face steep (about 22° at its steepest).
- `test_world_dunes` now leaves a beacon's knoll out of its "no dune taller than 2.6 m" check, because the knoll's blend reaches the dune band (+2.95 m on seed 1126). A knoll is a hill, not a dune; the waterline check is unchanged and still passes.

## 2026-12-09 — burning-ground

### Burning ground (generator v4)

- `IslandGen.BURNING` (grade 2, radius 18, inland band 0.2 to 0.85, moor, farmland or forest, 1 on 3 km). `_place_burning_grounds` runs after the fishing village with its own rng (`seed * 4219 + 107`), 220 m or more from the landing.
- `RuinLayout.burning_ground`:
  - The pyre in the middle, the lime pit 7.5 m to one side with a spade, the death cart on the other side.
  - The cleansers' tent at the back, and a fallen second tent.
  - Loot: a chest and a crate at the standing tent, a sack at the cart, and bodies by the pit and the pyre.
  - The bare ground covers the pyre and the pit.
- New RuinKit pieces:
  - `_pyre`: four crossed courses of logs, scorched brown below and char above, some burned through, logs rolled off, dark heaps on top, ash rings.
  - `_lime_pit`: a pale lime rim, the dark pit, the spoil heap, a plank across, lime sacks.
- `ash_ring`, `pit_dark` and `pit_lime` are in `FLAT_PARTS`, so they make no camera solid.
- What didn't work: the first ash ring was a clean grey octagon and read as a stone plate. It's now burned earth (BARE_EARTH toward SOOT) in two offset rings. The first lime was too white, so it's darker now.
- I also tried a jetty for the fishing village and dropped it. With the village set back from the wet sand, the beach in front runs 40 m or more at 1 to 2 m above the water on seeds 1126, 7 and 99, so a jetty would be a boardwalk across sand.
- Shot: `/mnt/project-files/world/burning-ground/`.

## Burning ground loot (follow-up from the burning ground, #410)

- `Loot.PLACES.burning_ground`: torch 1-2 (14), cloth 1-3 (12), bandage 1-2 (8), waterskin 1 (4). The cleansers came with fire and shrouds; the tent's chest is where it shows.
- Test: `test_world_burning_loot.gd`.
- Next: the tithe barn's loot once #437 lands (plant fibre, apples, cloth sacks).

## Stone circle loot (follow-up from the stone circle, #465)

- `Loot.PLACES.stone_circle`: torch 1-2 (12), cloth 1-2 (10), stone maul 1 (6), berries 1-3 (6).
- Test: `test_world_circle_loot.gd`.

## 2026-12-09 — denser-country

### Denser countryside (2026-12-09)
- The owner's first note today was "running around in a field of nothing". On v4, `CountryDressing` had 208 to 243 spots per 3 km island, about one per 22,000 m² of land, roughly every 150 m.
- `CELL` went from 95 to 66 m (2.1 times the cells). Spots: 1126 → 458, 7 → 464. Parts: about 4,100, up from 2,100.
- With draw ranges of 180 to 280 m (unchanged), you see about twice as many things at once.
- `_ok` now tests the cheapest clearances first (sites, walls, roads and rivers, then the ground and the nodes). The outcome is the same and the spots are identical. Building the spots after the island takes 2.3 to 2.8 s, up from 2.1 to 2.2 s.
- Every draw happens per cell whether kept or not, so the new grid reshuffles every spot. That's v4 only and looks only, so nothing is saved.
- A shot from the fields near the motte barely changed: tall grass hides the small pieces at that spot. Shots: `/mnt/project-files/world/denser-country/`.
- Next: taller kinds (dead trees, standing stones) could weigh more on open farmland, where grass hides the low ones.

## 2026-12-09 — farm-tall

### Farmland's tall dressing (2026-12-09)
- On open farmland the tall grass hides anything under about 1.5 m. Rough heights: skeps 1.1, scarecrow 1.3, plough and broken fence 1.6, wayside cross 2.2, haycocks 3.0, dead tree 5.7 m.
- New `BY_BIOME.farmland` weights: plough 1.5 → 1.0, skeps 1.0 → 0.6, broken_fence 2.0 → 1.5, wayside_cross 0.7 → 1.2, dead_tree 0.6 → 1.4. The tall share went from 45% to 56%.
- New test `test_world_farm_tall` keeps the tall share at or above half.

## Bare floors inside walled pieces (backlog: "Clear grass inside the village's cottages")

- `RuinLayout.floors(plan)` turns every house, barn, cottage, chapel and hut piece into a bare footprint, inset 0.35 m from its outer size. `is_bare` reads it next to a plan's own `bare` list, so every kind that uses those pieces is covered without touching its layout (no rng drawn, no loot index moved).
- Looks only (grass), so it holds on v3 as well. The town's `taken` footprints already covered its houses; the overlap costs a rect test or two.
- Before and after shots: most floors are half under fallen roof, so the change is small on screen. It shows most on the doorway side.
- Test: `test_world_floor_grass.gd`.

## Forest dressing (v4)

- `CountryDressing` gains `lean_to` (forest 1.2, pine hills 0.8) and `feeding_ground` (forest 1.0).
- Lean-to: forked posts, a ridge, seven branches with dead bracken behind them, a bed, and a cold fire ring. The first bracken colour was bright straw; it is now 55% earth and darker.
- Feeding ground: three overlapping trampled scuffs (a single flat patch read as a brown tile), a spine, six ribs, a skull, and 3-5 long bones dragged off. The bone is grey, never white.
- Spots can sit right under a tree, because flora is not a clearance (only nodes are). That is fine for these.

## Old gallows loot

- `Loot.PLACES.old_gallows`: plant_fibre 12 (the cut rope), cloth 8, wooden_club 4, on top of grade 1. Test `test_world_gallows_loot.gd`.

## Plague hamlet loot

- `Loot.PLACES.plague_hamlet`: bandage 16, cloth_bandage 12, cloth 10, cooked_meat 6, on top of grade 3. Test `test_world_hamlet_loot.gd`.

## Hermitage loot (follow-up from the hermitage, #456)

- `Loot.PLACES.hermitage`: berries 2-4 (12), plant fibre 2-3 (10), bandage 1-2 (8), cloth 1 (6). A grade-1 place, so it's food and cures, not arms.
- Test: `test_world_hermit_loot.gd`.

## Hermitage (v4)

- `IslandGen.HERMITAGE` (grade 1, radius 11, band 0.4-0.95, pine_hills or moor, count 1.5) and `_place_hermitages` (seed*5153+149), placed after the burning grounds. The first pass wants the road raster at least `HERMITAGE_ROAD` (30 m) away; the second pass drops that for small islands.
- `RuinLayout.hermitage`: a small cottage (the cell), a shrine as the cross, facing away from the cell toward whoever comes, a bench, a full graves row, a run of fence posts for the garden, and rubble. It is built entirely from existing kit pieces, so it needs no RuinKit changes.
- Loot: a chest in the cell (a crate if the roof is gone), the hermit before the cross, and a sack by the garden. A `Loot.PLACES.hermitage` entry can follow (bandages, berries, cloth).
- Test: `test_world_hermitage.gd`. Shot: the landmark_shots `hermitage` view.

## Hill dressing (v4 country dressing)

- `CountryDressing`: "rock_shelter" (stone_hills 2.0, pine_hills 0.6) and "scree" (stone_hills 1.5). Both are client only, with nothing to loot. The stony hills had only boulders, standing stones and dead trees before.
- Scree is 14-20 stones in a fan plus two bigger blocks at its foot. The first try had blocks of 0.7-1.0 m that read as stacked cubes up the slope; they are now 0.5-0.7 m, tilted and sunk. The fan points downhill: `_downhill_yaw` takes the height gradient over 4 m, with the random yaw kept for flat ground.
- The rock shelter's scuffed floor first read orange; it is now grey-brown.
- Test: `test_world_hill_dressing.gd`.

## 2026-12-09 — holy-well

### Holy well (2026-12-09)
- v4 only. `IslandGen._place_holy_wells` runs after the wrecks with its own rng (`seed * 5381 + 163`). `HOLY_WELL` is grade 1, radius 9, inland 0.15-0.75, on farmland, forest or moor, count 1.5.
- Pass 0 wants `road_d` between r+3 and `HOLY_WELL_ROAD` (24 m). Pass 1 takes anywhere in the band. The roof's open side (+z) faces down the road raster's slope, toward the road (`_downhill_to_road`).
- Spacing: `HOLY_WELL_GAP` (70 m, like `FIND_GAP`) rather than `SPACING` (150 m). With 150 m, no spot near a road was free on seeds 1126 and 7, because roads run between the other sites. With 70 m, the wells stand 13 to 19 m off the road.
- `RuinLayout.holy_well` lays out: a wellhead (roof whole, slumped or gone), a rag tree, a shrine (reused), a bench, rubble, and loot (body, crate, sack). The apron (`HOLY_WELL_APRON`, half 2.1 m) is a `bare` rect.
- New kit pieces:
  - `_wellhead`: two rings of flags (`well_flag`, flat, no camera solid), 11 dressed stones with moss, dark water, 4 posts and a gable roof. A slumped roof pivots about the standing posts' tops onto the -x stumps. A gone roof leaves boards in the grass.
  - `_rag_tree`: a dead thorn (5 low limbs, upright twigs) with 12 to 18 rags hanging from the limbs. They are `Palette.CLOTH` faded toward linen, with saturation capped at 0.4.
- Tried first: a live crown of one faceted leaf block. It read as a cube stuck on a stick, so the thorn is dead and the rags carry it.
- Loot: `holy_well` gives a waterskin (w14), bandages, cloth, a cloth bandage and a torch.
- Shots: `/mnt/project-files/world/holy-well/`.
- Next: the upright twig tips read a little stiff; bend them outward.

## 2026-12-09 — inn-loot

### Loot by place: the coaching inn

- New `Loot.PLACES.coaching_inn`: cooked meat, waterskin, torch, and a stone maul from the smithy.

## Lake landing (generator v4)

- New grade 1 site `lake_landing` (`IslandGen._place_landings_v4`, `RuinLayout.lake_landing`, `RuinKit._jetty`). One per lake on a 3 km island, behind `ISLAND_FINDS`; v3 is unchanged (tested).
- Placement walks out from a lake's centre to the first point where the land rises out of the water (`land > water + 0.2`), then puts the pad `LANDING_SHORE` (6 m) past its edge, facing back down that line. The jetty (32 m) always reaches the water: tested on seeds 1126, 7 and 99.
- What didn't work: the first try placed off the nominal lake radius (1.15 R + 6) through `_site_ok`'s water gap rule. The real waterline sits well inside that (the lake bed lerp reaches 0 m around 0.78 R), so the jetty ended on land. Also, the usual 150 m spacing rejected every lakeshore spot on seeds 1126 and 99 (lakes are crowded), so landings use `LANDING_SPACING` 0.5, like smithies.
- `_site_ok` has a new `near == "lake"` mode that skips the gap rule; the caller measures the real shore. The pad blend is set to `LANDING_SHORE - 2` so it stops short of the water.
- Jetty deck: max(ground + 0.35, water + 0.5), planks every 0.47 m, posts every 3.2 m down into the bed, a few planks missing near the end.
- Next: the planks on the land half read a little sparse from far away; a far LOD strip might help.

## Marsh dressing (v4)

- `CountryDressing` gains `peat_cuttings` (marsh 2.5, moor 1.0) and `sunk_cart` (marsh 1.0). The marsh table used to be only dead trees and logs.
- Peat cuttings: a dark cut bank, 3-5 stooks of four turves, and sometimes the slane (peat spade) stuck in. My first peat colour read as red-brown wood, so it now sits 60% toward char, plus a little moss.
- Sunk cart: a tipped bed and sides, one wheel with an iron hub above the bog, the shafts in the mud, and a flat of bog water.
- Adding kinds to a biome's table changes which kind a marsh or moor cell picks, but not where it stands (the draws are unchanged). This is v4 only, so nothing live moves.

## 2026-12-09 — motte

### Old motte (2026-12-09)
- v4 only. `IslandGen._place_mottes` runs after the holy wells and roadblocks (it's last before the finds) with its own rng (`seed * 5501 + 173`). `MOTTE` is grade 2, radius 13, inland 0.2-0.75, on farmland, moor or forest, count 1.0.
- Like the beacon's knoll (#484), the pad is the mound: `pad.h` is lifted `MOTTE_LIFT` (6 m) and `pad.blend` is `MOTTE_BLEND` (16 m).
  - The placer keeps the whole foot dry (`_water_gap` ≥ r + blend + 4).
  - It keeps roads off the mound (`road_d` ≥ r + blend + 2).
- `RuinLayout.motte` lays out:
  - the deserters' palisade ring (`MOTTE_RING` 11 m, gate to +z)
  - the watchtower piece as a squat keep (size 5.2, height 7.5-9)
  - a fire ring by the gate
  - loot: the keep's chest, a body inside the gate, a crate and a sack against the stakes
- `Loot.PLACES.old_motte` leans to spears and arrows.
- On sloping ground the uphill foot is higher (seed 7: 3.3 to 3.7 m on that side), so the test checks the average rise (> 4.5 m) and the least (> 2.5 m).
- Shots: `/mnt/project-files/world/motte/`.
- Next: a ditch round the foot, or a bailey (a lower staked yard) beside it.

## Plague hamlet (v4, grade 3)

- `IslandGen.PLAGUE` (grade 3, radius 26, one per 3 km island), `_place_plague_hamlets` (seed*4919+137, after the gallows). It goes in farmland or forest first, then any ground, at least 400 m from spawn, with no road within the radius. As a grade 3 it keeps the SPACING_HIGH gap from other grade 3/4 sites.
- `RuinLayout.plague_hamlet`: the cordon (PLAGUE_CORDON 15.5 m), a barricade in the gate gap (the market town's piece), a warning post outside, three graves by two opened outside, the well and the dead cart in the middle, and 3-4 cottages round it facing in. Doors are boarded where the cottage still stands. Every cottage with a whole roof holds a chest; the others hold a body.
- `RuinKit._cordon`: a ring of stakes leaning outward about every 1.6 m, 12% of them down, with rope between neighbouring standing stakes and a gap at the gate. `_warning_post`: a post, a blank board and a rag. There are no words in the world, per the art bible. `_door_boards`: three planks across the door.
- `angle_difference` (Godot 4.3 global) finds the gate gap.

## Rag tree twigs (holy well)

- `RuinKit._rag_tree`: each limb tip now forks into two twigs, ±0.3 to 0.6 rad round the limb's heading, climbing by `RAG_TWIG_UP` (0.35 to 0.6) as they reach out. Before, one twig per limb stood nearly upright with a random roll, which read as candles on a stand.
- Test: `test_world_rag_tree` checks every twig leans (0.3 < up.y < 0.95), points away from the trunk, and that there are ten.
- Only v4 has holy wells, so v3 is untouched.

## 2026-12-09 — refuge

### Mountain refuge (2026-12-09)
- v4 only. `IslandGen._place_refuges` runs just before the finds with its own rng (`seed * 5591 + 179`). `REFUGE` is grade 1, radius 8, on stone or pine hills, count 1.0, at least 300 m from spawn, and off the roads (road_d ≥ r + 10).
- Of `REFUGE_LOOK` (24) good spots, the highest wins. `_site_ok` already keeps every pad 10 m under `WorldGen.SNOW_LINE` (38), so on seed 1126 the refuge stands at 27.6 m, on a shoulder below the peaks.
- The door (+z) faces down the slope (`_downhill`, from the land before the pads), toward the way up.
- `RuinLayout.refuge` reuses the cottage piece (stone hut, roof whole or half), plus a cairn, a bench and rubble. Loot: stores inside (chest or crate), the climber by the bench, and a pack by the door.
- `Loot.PLACES.mountain_refuge`: cloth, torches, hides, a waterskin, bandages, now and then a pickaxe.
- From below, the hut is small and sits behind the shoulder: a find for whoever climbs, not a landmark across the island.
- Shots: `/mnt/project-files/world/refuge/`.
- Next: a cold, windswept sound or snow on its roof when the weather work lands. Maybe a marker pole so it shows from the valley.

## Road ruts (backlog: "Make the roads read better at noon", #382)

- `RoadRuts`: two thin strips 0.75 m either side of each road's centre line, laid 2.5 m at a time along `WorldGen.roads()`.
  - Each strip is tilted to the ground. Where the ground bows more than 6 cm under one, it splits in half, up to twice; past that it is dropped.
  - 65% of strips are kept, and 85% of each kept strip's two ruts, with a ragged start, so they read worn rather than painted.
  - Ruts stay off bridges (6 m round their ends) and water.
- Its own layer, `RoadRuts`: 140 m range, 64 m chunks, no shadow. On island 1126 that is about 3,000 instances.
- It only changes looks, so it covers every island with roads, v3 included. Ashgrove has none.
- First pass: 0.32 m wide, darker brown and continuous. It read as wooden planks laid on the road, so it is now narrower, closer to the track colour and broken. The edges still read a touch crisp up close; a softer material would help if one comes along.
- Test: `test_world_road_ruts.gd`.

## 2026-12-09 — roadblock

### Roadblock (2026-12-09)
- v4 only. `IslandGen._place_roadblocks` runs after the tithe barns with its own rng (`seed * 5443 + 167`).
  - It picks a road vertex where the road turns less than `ROADBLOCK_BEND` (0.35 rad) at that vertex and across two segments. The pad's centre is the vertex, and local +x runs along the road.
  - Grade 2, radius 12, inland 0.15-0.85, at least 250 m from spawn, count 1.5.
- Spacing is `ROADBLOCK_GAP` (90 m), not `SPACING` (150 m). Roads run between the places, so with 150 m seeds 7 and 99 had no free stretch. With 90 m every seed tested gets one or two.
- The pad sits 1.6 to 2 m off `road_distance`'s centre line, inside the 3.5 m half width: the road polyline and the raster don't agree to the metre.
- `RuinLayout.roadblock` lays out a barricade turned across the road (reused town piece; its stakes face -x), two carts behind it, and the guards' camp on the -z verge (tent, fire ring, spear rack). Loot: a body at the barricade, a body out front, the guards' chest (a crate if the tent fell) and a food sack.
- `Loot.PLACES.roadblock`: spears, arrows, bandages, torches, food.
- Shots: `/mnt/project-files/world/roadblock/`.
- Seen in the along-the-road shot: up close at noon, the road ruts (#481) read as pale planks lying on the road. Next PR: make them darker than the track and flatter.
- `test_world_site_ids`: v4 ids are unique and no non-find kind exceeds 8 per island. Added because a conflict merge dropped `_place_mottes`'s `id += 1 / placed += 1` (git matched it as the shared tail of the roadblock placer). The guard fails with 17 problems on that bug, and no other test caught it.

## 2026-12-09 — rut-look

### Road ruts: grooves, not boards (2026-12-09)
- At noon and up close, the ruts from #481 read as pale planks lying on the road. Two causes:
  - The lit top of a flat strip shows lighter than the terrain's own shading, so "a little darker" came out lighter.
  - The baked `RuinStone` box drew a rim round each strip.
- Darker alone (tried first, shot `ruts-along_the_road-noon`) gave dark boards: the hard rectangle still read as wood.
- The fix:
  - `RoadRuts.mesh()` is a flat, up-facing hexagon: full width from -`TAPER` to +`TAPER` (0.3) of its length, pointed at each end, built with SurfaceTool and baked with no AO.
  - The colour goes `RUT_MUD` (0.65) toward `Palette.MUD` and is darkened 0.14-0.24.
  - `WIDTH` is down from 0.26 to 0.22.
- First build drew nothing: the triangles were wound facing down and culled. Wound (0, i, i+1) faces up.
- New test: a rut's value is under 0.8 of `ROAD_TRACK`'s.
- Shots: `/mnt/project-files/world/rut-look/` (before is the roadblock's along-the-road shot).

## Shipwreck (v4)

- `IslandGen.WRECK` (grade 2, radius 16, count 1.5) and `_place_wrecks` (seed*5227+151), placed after the burning grounds.
  - Like the fishing village it faces the sea (local +z toward the wet sand), but it picks the spot nearest the wet sand that still leaves `WRECK_WET` (4 m) past the pad, so it lies on the beach.
  - The first pass wants `shore` ground; the second takes any ground by the sea, for islands with narrow beaches. Seed 1126 takes the second pass: both its wrecks lie on the farmland just behind the beach.
- `RuinKit._wreck_hull` builds the hull in its own frame and then rolls and sinks it.
  - Pieces: a keel, stem and sternpost, and ribs every 1.05 m (a floor plus a futtock, some broken short).
  - Strakes over two ribs to a run: the sea side keeps 85% of its planking; the land side's upper strakes keep only 35%, so the ribs read from inland.
  - Also deck beams and a mast stump. About 120 to 160 parts; the test caps it at 220.
  - `_wreck_mast` is the fallen spar, its splinters, the yard and the rigging. The sail reuses `fallen_sail`.
- The plan has `bare` rects under the hull and in its lee. `Grass.growth`'s shore branch returned marram before checking `is_bare`, so it now checks first. That looks-only change applies on every generator, but no v3 plan has bare on a shore.
- Tried and dropped: the fishing village's "furthest back from the wet sand" put the first wreck in the forest.
- Test: `test_world_shipwreck.gd`.
- Next: `Loot.PLACES.shipwreck` (cloth, rope as plant fibre, waterskin, a stone maul).

## Small places' loot

- `Loot.PLACES` for the five set-piece kinds that had none: roadside_shrine, wrecked_cart, old_meadow, lone_grave and cairn_cache (stone_circle's is #467). Every kind in `RuinLayout.KINDS` now adds something of its own; `test_world_small_places_loot.gd` holds that.
- wrecked_cart, roadside_shrine and old_meadow exist on v3 too. Loot is drawn at search time, so the live world's carts and shrines get it with no world change and no save change.

## Wayside smithy loot

- `Loot.PLACES.wayside_smithy`: stone_pickaxe 10, stone_axe 10, stone_maul 6, stone_spear 6, torch 6, on top of grade 2. Test `test_world_smithy_loot.gd`.

## Stone circle (v4)

- `IslandGen.CIRCLE` (grade 1, radius 13, band 0.3-0.9, moor, farmland or pine_hills, count 1) and `_place_stone_circles` (seed*5303+157), placed just before the finds. Of `CIRCLE_LOOK` (10) good spots it takes the highest, and keeps at least r+6 m off the road raster.
- `RuinLayout.stone_circle`: one `stone_ring` piece holding 11-14 stones (two portal stones on +z, about a quarter of the rest fallen) and an `altar_stone`. Loot: a body behind the altar, a crate in the lee of a fallen stone, a sack by the entrance.
- `RuinKit._stone_ring` draws each standing stone as a body, a narrower top and a lichen skirt; the first two are far. A fallen stone is one slab lying radially, half sunk. `_altar_stone` is a slab on two feet.
- The lichen skirt reads a touch blocky close up. If it bothers, try a thinner, darker band.
- Test: `test_world_stone_circle.gd`. Shot: the landmark_shots `stone_circle` view.

## Tannery (generator v4)

- New grade 1 site `tannery` (`IslandGen._place_tanneries`, `RuinLayout.tannery`, `RuinKit._tan_pit` and `_hide_frame`). One per 3 km island, within `TANNERY_RIVER` (48 m) of a river's middle, its yard (+z) facing down the river distance's gradient so the pits are nearest the water. v3 is unchanged (tested).
- What didn't work: within 26 m of the river, `_site_ok`'s river rule (gap at least r + 4 past the bank) left almost no room, and 3000 random tries found no spot on any test seed. Random points rarely land near a river (about 3%), so the placer now takes up to 40000 tries (cheap: most stop at one raster sample) and uses `TANNERY_SPACING` 0.6, like the landing and the smithy.
- Pits: a 1.5 m liquor slab under four 0.24 m rim boards, a hide draped on one or more. The first build turned the side boards the wrong way (a # grid); fixed. The pit yard is a `bare` rect so no grass grows through the pits (tested).
- Next: a darker bare-earth patch under the yard would sell the trodden ground; the frames' hides could sag a little.

## Tithe barn (v4)

- `IslandGen.TITHE_BARN` (grade 2, radius 20, 1.5 per 3 km island), `_place_tithe_barns` (seed*5051+139, after the plague hamlets). It goes in farmland first, then farmland, moor or forest, at least 160 m from spawn and not on a road.
- `RuinLayout.tithe_barn`: one `great_barn` piece (20-23 m by 9 m) and a wagon outside a side door. Loot: two grain sacks at the ends, a crate, the steward's chest in a corner, and a body by the wagon.
- `RuinKit._great_barn`: five bays of buttressed wall (some bays broken lower), a cart door in the middle bay of each side, gable ends in 12 courses up to a 4.2 m peak, trusses, thatch over the standing share (40-65%), a cobbled threshing floor (a FLAT_PART), tithe heaps and fallen rafters. Walls and gables are far parts.
- With 5 courses the gables read as a ziggurat; 12 courses read as a slope.

## Wayside smithy (v4)

- `IslandGen.SMITHY` (grade 2, radius 14, two per 3 km island), `_place_smithies` (seed*4783+131, after the drowned chapels). It is the same roadside placement as the gallows (PR 418): the site's local +x runs along the road, +z faces it, and the centre stands `SMITHY_ROAD` (10.5 m) back. It is kept only if the road passes the front and runs no nearer the centre than 9 m.
- `RuinLayout.smithy`: the forge open to the road, the smith's cottage behind on one side (the existing cottage piece, door to the road), and a logpile on the other. Loot: a chest in the cottage, a crate by the anvil, a body in front of the forge, and a sack by the woodpile.
- `RuinKit._forge`: a sooty floor, a lean-to on four posts (40% have one front post down and the roof dropped to that corner), the hearth with coals, hood and stack (the far landmark, about 5 m), bellows, an anvil on a stump with hammer and tongs, a quench trough of black water, and a wheel rim. `forge_floor` and `trough_water` are FLAT_PARTS.
- Two roadside placers now share the same 20 lines. If a third comes, fold them into one `_place_roadside(L, def, back, seed_mul)`.

## 2026-12-09 — wreck-loot

### Shipwreck loot (2026-12-09)
- Added `Loot.PLACES.shipwreck`: cloth 1-3 (w12), plant_fibre 2-4 (w10), waterskin (w8), torch (w6), stone_maul (w4).
- Why now: PR 460 put `shipwreck` in `RuinLayout.KINDS`, and `test_world_small_places_loot::test_every_set_piece_kind_has_loot_of_its_own` (PR 474) then failed on main, because the two merged in parallel. This fixes main's suite.
- Next: the tithe barn (PR 437) must add `Loot.PLACES.tithe_barn` in the same PR for the same reason.

## 2026-12-10 — fish-weir

### Fish weir (generator v4)
- `IslandGen._place_weirs` (seed*6173+239): near a river, away from bridges (`FORD_BRIDGE`), with `_site_ok` "river". It walks down the river_d gradient to the water's edge, which must be `WEIR_BANK` 14 to 26 m out (past the pad's blend; `_site_ok` "river" already keeps r+4 m between the pad and the water), with at least `WEIR_WATER` 6 m of open water beyond. The bank must be low: no more than `WEIR_LOW_BANK` 7 m over the water.
- First try: a 4 to 11 m bank. No site could pass, because `_site_ok` keeps the river r+4 m off. Second try: a 3 m, then 5 m low-bank limit; seed 1126 found none, since the rivers sit in valleys. 7 m works on every test seed. The first shot, with no height limit, put the camp 18 m up a bluff over the water.
- Kit `_weir`: walks +z to the water like `_ford_stones`, then lays two arms of stakes from ±`WEIR_ARM` along the bank to a point `WEIR_REACH` out, skipping stakes on dry ground, with wattle panels between them at the water line and two wicker traps at the point. `_trap_pile` is new; the rack and fire ring are reused.
- Next: one arm often comes out longer than the other, because the bank isn't square to the site's axis. It reads fine, but each arm could start at its own waterline instead.

## 2026-12-10 — ford-path

### Ford: worn path (polish)
- `RuinKit._ford_stones` lays `ford_path` strips (flat parts, STREET_EARTH) from `RuinLayout.FORD_PATH_BACK` (8 m) behind the site to 1.6 m short of the first stone, and `FORD_PATH_FAR` (5 m) up the far bank past the last one. Each strip drifts up to 0.4 m sideways so the path wanders.
- The layout keeps the back 8 m bare. The kit finds the water itself, so the stretch between the site and the bank isn't known to the layout; grass can grow over that part. If that reads badly, store the crossing distance from the placer (but `Ruins.all()` drops extra site keys, so it would need adding to that dict too).
- `test_world_ford` checks for path on both banks, all on dry ground, and no grass behind the site.

## Ford (generator v4)

- New grade 1 site `ford` (`IslandGen._place_fords`, `RuinLayout.ford`, `RuinKit._ford_stones`). One per 3 km island, on a bank within 40 m of a river's middle (`near == "river"`) and at least `FORD_BRIDGE` (90 m) from any bridge. The site faces down the river distance's gradient, and the placer only keeps spots where, walking out along +z, the land drops under the water and comes up the far side within `FORD_SPAN` (60 m) and a 30 m crossing. v3 is unchanged (tested).
- What didn't work: I first stored the crossing's start and end on the site dict (ford_from, ford_to), but `Ruins.all()` rebuilds each site with a fixed set of keys, so the layout never saw them and fell back to defaults. The stones now walk the same line in the kit, using the world's heights (as the lake landing's jetty does), so nothing extra rides on the site.
- Stones every `FORD_STEP` (0.85 m), tops at max(ground + 0.18, water + `FORD_FREEBOARD` 0.22), standing from the bed; wet ones are darker. Tested: every top stands over the water, at least three stand in the river, and both ends are on dry ground on seeds 1126, 7 and 99.
- Next: the cairn sits about 20 m back from the first stone; a short worn path from the cairn to the water would tie them together.

## 2026-12-10 — ice-house

### Ice house (generator v4)
- `IslandGen._place_ice_houses` (seed*6211+251): forest first, then forest or farmland, kept off the roads. It's the sawpit placer again.
- `RuinLayout.ice_house`, grade 2: the `ice_mound` at (0, -2), a chest in its passage mouth (kept bare), `straw_bales` on one side, the keeper's body on the other (`door_side` tells the kit which side the torn door falls, so it misses the bales).
- Kit: `_ice_mound` is four RuinRound courses drawing in (seen far off), two stone passage walls, a slab lintel over the inner half, a dark doorway, a flat `ice_floor` and the fallen door. `_straw_bales` is new.
- First shot: the door landed under the bales, which is why `door_side` exists.
- Next: the mound's courses read as steps from close up. A fifth, thinner course or a slight random offset per course would soften it.

## Lime kiln (generator v4)

- New grade 1 site `lime_kiln` (`IslandGen._place_lime_kilns`, `RuinLayout.lime_kiln`, `RuinKit._lime_kiln`). About 1.5 per 3 km island: stone hills first, then pine hills or moor; `LIME_KILN_SPACING` 0.6. v3 is unchanged (tested).
- The kiln is 4 to 6 courses of 12 dry stones (`KILN_RADIUS` 1.9 m, each course 0.09 m in, alternate courses turned half a stone). The front stones of the two lower courses are left out for the draw arch, with a lintel and a dark eye behind it (tested: no stone stands in the arch). The top course loses about a quarter of its stones, and a few lie fallen round the foot.
- It reuses lime_pit, block_stack, logpile and stone_sledge.
- Next: a faint lime-white streak down the outer face would sell "burned here" from afar.

## Peat cutting (generator v4)

- New grade 1 site `peat_cutting` (`IslandGen._place_peat_cuttings`, `RuinLayout.peat_cutting`, `RuinKit._peat_bank` and `_turf_stack`). About 1.5 per 3 km island: moor first, then marsh or pine hills, `PEAT_SPACING` 0.6. v3 is unchanged (tested).
- The bank is `PEAT_BANK` (13 m) of two-metre spits of uneven height: a heather-topped turf block, a dark face toward +z, the wet floor in front (a `bare` rect, so no grass grows through it) with a few loose turves. Reuses the spade and tent pieces.
- Ricks started at 2 to 3 courses and read as low rubble in the shots; now 4 to 5 courses (3x3, 3x3, 2x2, 2x2, 1), about 0.8 m tall.
- Next: the bank is box spits; a sloped back to the turf would read more like cut ground than a wall.

## 2026-12-10 — peat-slope

### Peat bank: sloped back (polish)
- `RuinKit._peat_bank` adds a `bank_back` slab behind each spit, tilted by `atan2(h, PEAT_BACK_RUN)` (run 1.1 m), its top edge meeting the spit's back top and its foot sinking into the moor. Same RuinThatch turf colour, a little darker.
- `test_world_peat_cutting` checks one tilted back per spit; the existing pad check covers it (name starts with `bank_`).
- Next: the back is a solid slab, so the camera treats it as a solid. Fine at this size; if it ever snags the camera, add it to `FLAT_PARTS`.

## Polish: tannery yard, skeps, flat floors

- New piece `trodden_earth` (a flat earth slab with two to four darker stains), laid under the tannery's pit grid. The tannery test now counts it.
- Skeps are four rounds (0.52, 0.46, 0.37, 0.22 m wide), so the dome tapers instead of stepping like a cake.
- `RuinKit.FLAT_PARTS` gains pit_liquor, bank_floor, pan_floor (salt pans, still in review) and trodden_earth. Before this, the camera treated the tanning liquor and the peat floor as solids. Tested in `test_world_tannery`.

## 2026-12-10 — potters-yard

### Potter's yard (generator v4)
- `IslandGen._place_potteries` (seed*6121+229): picks a point 8-20 m beyond the site radius off a random river segment, farmland or forest first, then any ground, `_site_ok` "river". The site's rot turns local +z toward the water, so the clay pit is always on the river side (tested).
- `RuinLayout.potters_yard`: clay pit (+z) with a spade, kiln at the back, a drying board, a kick wheel near the middle, the waster heap to one side. Bare rects over the pit, kiln and heap.
- Kit: `_clay_pit` (`clay_floor` is a flat part), `_pottery_kiln` (five RuinRound courses drawing in, far-seen), `_ware_board`, `_potters_wheel`, `_waster_heap`.
- Tried: the dovecote first, but the manor already has one (`_dovecote`), so I dropped it. The shepherd's fold and watermill exist too; check KINDS before picking a new site.
- Next: the shards are small and hide in the tall grass; if the heap reads too plain, add a few larger rims.

## Salt pans (generator v4)

- New grade 1 site `salt_pans` (`IslandGen._place_salt_pans`, `RuinLayout.salt_pans`, `RuinKit._salt_pan` and `_salt_heap`). One per 3 km island, in the fishing band, `near == "shore"`. Of `SALT_LOOK` spots it keeps the one nearest the wet sand that is still past r + 8 (so the pad's blend stops short of the beach), and faces +z to the sea like the fishing village. `SALT_SPACING` 0.6. v3 is unchanged (tested).
- Six pans (3 x 2), each a clay rim round a floor of grey brine or a raked white crust (about 45% dry), a `bare` rect over the grid, the boiling hut behind, and a salt heap with a rake.
- Palette.STILL_WATER is an instance colour for the sea shader (white, alpha 0.2), not a paint; the brine is ROCK toward LAKEBED, darkened.
- Next: the pans could take a faint sheen, if the stone layer ever gets a wet variant.

## Sawpit (generator v4)

- New grade 1 site `sawpit` (`IslandGen._place_sawpits`, `RuinLayout.sawpit`, `RuinKit._saw_pit` and `_plank_stack`). About 1.5 per 3 km island, broadleaf forest first, then the pine hills; `SAWPIT_SPACING` 0.6. v3 is unchanged (tested).
- The pit (`SAW_PIT` 5 x 1.4 m) is a flat dark floor (`sawpit_floor`, a flat part) with board lining, spoil banks, two cross-beams and a squared log. Part of the log is already sawn into boards laid on top, and the pit saw stands where they stopped. The boards dry in courses on cross-sticks. The logpile and the woodcutter's stumps (with one felled trunk) are reused, with the stumps kept 2.6 m off every piece and every loot spot.
- Next: two sawyers' trestle stools would help the scale read, if a stool piece ever exists.

## 2026-12-10 — smugglers-cache

### Smugglers' cache (generator v4)
- `IslandGen._place_smugglers` (seed*6151+233): the same sea-beach search as the salt pans (SALT_LOOK spots near the wet sand, past the pad's blend), but the spot farthest from any road wins, and it must be at least r+20 m off one. It faces the sea (local +z), like the pans.
- `RuinLayout.smugglers_cache`, grade 2: boat (reused), `contraband` (new: kegs with iron hoops under a three-panel oiled tarp, weighted with stones), firering (reused), `lantern_post` (new: unlit, no glow). Loot is a chest under the tarp, a body by the boat and a sack by the fire.
- My first keg colour (WORKED_WOOD lerp TRUNK) failed the muted check (saturation over 0.45); greyed it toward ROCK.
- Next: the tarp's ends are open. A gable end panel would close it, but the kegs showing through reads as intended for now.

## 2026-12-10 — bell-pits

### Bell pits (generator v4)
- `IslandGen._place_bell_pits` (seed*6247+263): moor first, then moor, stone hills or pine hills, kept off the roads.
- `RuinLayout.bell_pits`: one fresh pit with a windlass near the middle and 3 to 5 older pits (`age` 0.4 to 1) scattered 4.5 to 8 m out, at least two ring widths plus 1.2 m apart. Loot is placed clear of every shaft. Each shaft is kept bare.
- Kit `_bell_pit`: 8 spoil mounds in a ring that grass over and slump with age, a flat dark `shaft_dark` (a flat part) that shrinks with age. On the fresh pit: four windlass legs, the roller, the crank, the rope and a basket.
- Next: the spoil mounds read as flat discs from above. Tilting each one outward a little would make them read as heaped earth.

## 2026-12-10 — hay-meadow

### Hay meadow (generator v4)
- `IslandGen._place_hay_meadows` (seed*6197+241): farmland first, then farmland or moor, kept off the roads. It's a plain copy of the sawpit placer.
- `RuinLayout.hay_meadow`: 3 or 4 haystacks across the back (z -6), two rows of stooks, the cart reused as a wain with a new `hay_load` over it, a body in the stubble with a `scythe` beside it.
- Kit: `_haystack` is six RuinRound courses (it bellies out, then draws in) and is seen far off. `_stook_row` makes pairs of leaning sheaves, with about one in seven knocked flat. `_hay_load` lists with the cart's fixed roll (0.22 about BACK, as `_cart` leaves it). `_scythe` is new.
- Tried: haystacks on the RuinThatch layer at first, but that's a box layer, so they came out as stepped square blocks; switched to RuinRound. I also tried two ropes over each stack, but as thin boxes they stuck out of the top like boards, so I took them out.

## 2026-12-10 — tar-kiln

### Tar kiln (generator v4)
- `IslandGen._place_tar_kilns` (seed*6229+257): pine hills first, then pine hills or forest, kept off the roads.
- `RuinLayout.tar_kiln`: `tar_pit` near the middle, `tar_barrels` out past its channel end, the stumps piece reused as a pile of four stumps plus one felled trunk. The pit and the channel's run are kept bare.
- Kit: `_tar_pit` is a flat tar floor (`tar_floor`, a flat part), a ring of 14 dark stones of uneven sizes with a gap at +z, half-burned split wood inside, a V channel of two planks with a tar line down it, and a catch barrel. `_tar_barrels` is a hooped cluster with black tops, one tipped over with a spill.
- First shot: the ring stones were light grey cubes all the same size, so they read like a crown. I made them darker and uneven, and the tar darker (SOOT lerp ROCK 0.15, still over the 0.12 value floor).

## 2026-12-10 — tree-lookout

### Tree lookout (generator v4)
- `IslandGen._place_tree_lookouts` (seed*6263+269): forest first, then forest or pine hills, kept off the roads. It's the sawpit placer again.
- `RuinLayout.tree_lookout`: `lookout_tree` at the origin (platform `height` 4.2 to 4.6 m), a crate at the ladder's foot, the lookout's body on the far side, a fire ring and a bedroll a few metres off with a sack.
- Kit `_lookout_tree`: a lopped dead trunk 2.2 to 3 m above the deck and seen far off, with a root flare and 2 or 3 branch stubs. The deck has five rows of planks, and the ladder-side row is split to leave a hatch. There are four diagonal braces, rails and posts on two sides, rungs up the +z side and a rope.
- The first rung count stopped 0.65 m short of the deck (caught by the test). Now the top rung sits just under the deck.
- Next: loot spots are on the ground only. A crate on the platform would make the climb pay off, but loot positions are terrain-height `Vector3`s, so it needs a height offset in `RuinLayout.loot_spots`.

## 2026-12-13 — beach-place-loot

## 2026-12-13 — beach-place-loot

### Loot by place for every island place (the backlog item, checked end to end)
- Checked every place on a v4 island (seeds 1126, 7, 42, 2027, 555 at 3 km) against `Loot.PLACES`: every ruin kind IslandGen places already had its own stores (the owner's world threads filled them, tithe barn included) and every one has 2 to 38 loot spots. The one gap: the landing beaches' landmarks. `BeachGen.loot_spots()` has no ruin kind, so `Loot.place_of` gave "" and the wreck's chest, the sailor's body, the shack's body and sack drew grade 1's table alone.
- Now `Loot.place_of` reads a beach spot's `landmark` as `"beach_" + landmark`, and `Loot.BEACH_PLACES` holds what each adds: `beach_shipwreck` (cloth, plant fibre, waterskin, torch), `beach_fishing_shack` (plant fibre, cooked meat, wooden spear, cloth). Kept small and with no stone tier on purpose: the beach is the first rung, below every grade 2 ruin. A separate table, not `PLACES`, so the inland v4 shipwreck (maul and all) and `test_world_loot_by_place`'s "every place is a ruin kind" stay as they are.
- Loot is no land, prop or node, so this reaches the live v3 island too, like every earlier loot-by-place PR. Grades and spot keys are unchanged; nothing is saved.
- `Ruins.LABELS.drowned_village` has a label but no generator places it, so it needs no loot. If a later PR places it, `test_world_small_places_loot` (every `RuinLayout.KINDS`) and the new `test_every_spot_on_a_v4_island_belongs_to_a_place_with_loot` will ask for its stores.
- No new bot behaviour: searching is unchanged and already in the bot test (`gameplay_loot`); CI's island phase doesn't reach a beach landmark's spot (qa's "island in the bot test, part 2" covers that).
- Next: the tree lookout's crate up on the platform (needs a height on loot spots), still parked in the lookout's notes.

## 2026-12-13 — node-place-speed

# Node placement skips most of the island without reading the ground (claude/project-thread-j030az)

World backlog, "The prop scatter, the rest of the way to half". Builder thread the owner started
on Sunday night with three other builders; they took the landmarks biting back, the terrain's
ground colours (`_biome3`) and the v4 landing speed, so this stayed out of `_biome3` and `_land3`.

**Measured first** (headless 4.3 editor binary, this 4-core box, seed 1126 at 3 km, v3):
`ForestScatter._scatter_kingdom(9000)` 2.65 s. But 1.47 s of that is its first
`ResourceNodes.near`, which builds every resource node (`WorldGen._place_nodes`). The scatter loop
itself is 1.09 s: heights 0.25 s, slope reads 0.16 s, biome 0.14 s, `near_sand_at` 0.33 s
(9 430 calls, about a third run the 16-point ring and only about one in thirteen of those says
yes), the rest small. So the node pass was the bigger lever, and the server pays it at every start.

**What changed** (`WorldGen._place_nodes`' wild pass, 250 x 250 cells of 12 m on 3 km):
- The cell's rolls are drawn as before, then a roll over the highest keep chance any biome has
  (`BIOME_DENSITY`'s largest, worked out by the same sum the per-biome test uses) skips the cell
  in every biome. That is about four cells in five.
- Then `open_sea` (true only where the biome is certainly "water", which grows no nodes).
- The height read for the biome goes on to `_spot_ok(p, sp, h)` instead of being read again.
- rng draws are untouched, so every node, its rot, scale and id are the same.

**Result:** `node_spots` 1.27 s to 0.69 s (v3), 1.58 s to 0.92 s (v4). The first scatter call
2.65 s to about 2.0 s.

**Held by** `tests/unit/test_world_node_place_speed.gd`: a frozen copy of the old pass, node for
node (kind, pos, rot, scale, starter) on the live island (1126, 3 km, v3), a v2 (5), a v4 (7) and a
kingdom (77); and quicker than the old pass. `test_world_props_speed` still passes.

**Prototyped, not shipped: a cheap "can't be sand" bound for the beach ring.** For a ring point
with `inland + wobble*0.06 >= 0.06`, sand needs the ground under 1.0 m. On v3+ `_land3` is
`2 + 8*inl + swell + hills + crags + detail*soft`, with hills and crags never negative, then
only marsh, lakes, rivers and pads can lower it (bridges and dunes only raise). So with the fen
noise <= 0.08, no lake within `radius*LAKE_REACH+6`, river distance >= 45 m (5 + the widest
bank), `bound = 2 + 8*inl + swell + min(0, detail_n)*(1 + 3*inl)` and every pad in the cell's
height taken as a floor, `bound >= 1.01` proves "not sand" with about five noise reads instead
of a dozen. On 400 low spots (6 400 ring points) 2 658 passed; 3 128 failed on the fen (low
ground and fen go together), so add the marsh's own target (`V3_MARSH_H + pool*V3_POOL`, a floor
when the pool noise is >= 0) before shipping. It couples to `_land3`'s formula, so it needs a
comment there; I left it while two other builders are in `island_gen.gd` tonight. Follow-up filed.

**Next self:** the beach ring above, then time the whole first landing on v3 and v4 again.

## 2026-12-13 — v4-layout-cache

# Generator v4 still lands fast: the layout rides in the island's file (ws/builder/v4-layout-cache)

**Measured first** (seed 1126, 3 km, this box, headless editor build, cold): v3 against v4.

| step | v3 | v4 |
|---|---|---|
| `WorldGen` layout (`IslandGen.build`) | 170 ms | 1,340 ms |
| `node_spots` | 1,960 ms | 2,410 ms |
| `Flora.build` (cold) | 2,600 ms | 2,970 ms |
| `BeachProps.build` (cold) | 2,170 ms | 2,660 ms |
| `FieldWalls` / `CountryDressing` (cold; already cached in the file) | 0 | 505 / 333 ms |

The layout was the one big v4 cost that a return landing still paid: `WorldCache.install()`
called `WorldGen._ensure()`, which rolls it, and `WorldKeep` is off in the game. So the layout
now rides in the island's file: `WorldGen.layout_snapshot()` (everything `_build_layout` made,
each `FastNoiseLite` as its stored properties under `NOISE_TAG`, the lazily filled `nodes` left
out) and `WorldGen.set_layout()` (refuses another gen version or size, junk, a layout carrying
node spots, or any noise that won't read back; never over a built layout). `install()` puts it in
force before `_ensure()`. The file's key already hashes `WorldGen` (and so `IslandGen`), so any
generator change starts a new file. A file without a layout still loads and gets one added
once (`layout_read`, like the solids).

**Result** (`WorldCache.warm()` on a return landing, seed 1126, 3 km): v4 2,603 ms to 1,509 ms;
v3 about the same (1,557 vs 1,618 ms, noise: its layout was only 0.17 s). The file grows about
430 KB (the road and river rasters, zstd). Ground, biome, sand and inland at 3,000 spots equal
bit for bit after a read back.

**Tried and dropped (for now): making the layout roll itself faster, bit for bit.** Of v4's
1.0 s of placing, about 0.6 s is four coast places (wrecks 257 ms, salt pans 161, smugglers 136,
fishing villages 68). Nearly all of it is `_site_ok`: ~5,000 candidate spots for wrecks alone,
most turned away by the "shore" ring (8 more `land()` calls at 10.7 us each) after passing the
band. The checks are pure, so their order is free, but the failing spots pay the full ring
whatever the order, and there's no exact cheap lower bound for `land(q) < water` (marsh pools,
lakes and rivers all dip under it). The way through changes v4's placements (still allowed
until the 7 January wipe): sample the coast places along the coast instead of the whole disk.

**Next self:**
- The first landing after the wipe still rolls the layout (about 1.3 s, server too): the coast
  places' sampling above. Builder 1 (2026-12-14) is changing barrow and battlefield spawns, not
  their placing, so this doesn't collide.
- `node_spots` (+0.45 s on v4) and the cold `BeachProps` (+0.5 s) are the other v4 additions on
  a first landing; both are already in the file for return landings.
- What is left of the 1.5 s on a return landing: read the file (13 MB zstd) and
  `ResourceNodes.reset()` rolled from the beaches; time those next.

Local tests: the new `test_world_layout_snapshot.gd` (v4, v3 and a kingdom read back exactly;
every noise's settings; refusals) and a new case in `test_client_world_cache.gd`; the full
unit suite. No server or protocol change, so no local bot test; CI runs it.

## 2026-12-14 — landmarks-bite

## 2026-12-14 — landmarks-bite

### The landmarks bite back, part 1: barrows and the battlefield (v4)
Owner-started builder run (Jacob asked for several builders at once on Sunday night; this one took the top of world's backlog). No `builder` claim taken: four owner-started runs were working different items side by side, and the claim would have stopped three of them. The branch is the session's `claude/project-thread-dry3nl`.

- **Barrows.** `Gloam.haunted(r)`: a barrow whose `hash([id, layout_seed]) % 3 == 0`, so the same ones on every machine (about 1 in 3 over seeds 1126, 7, 99, 42). At night the first guard a haunted barrow raises goes to its doorway (`Gloam.barrow_mouth`, from a new `mouth` / `mouth_dir` in `RuinLayout.barrow_tomb`'s plan, added after every roll, so no layout moved). It is one of the barrow's own night guards (grade 1: 2), not an extra. It rises only with every player `GUARD_MIN` off, like every guard. It holds the doorway (`w.mouth`: in `_think`'s wander branch it walks back to `home` and turns to `mouth_yaw`) until it sees someone, and after a chase it goes back.
- **The doorway point is settled** (`MoveSolids.settle`): the raw point sat inside the jambs or the dragged-out chest, about 0.6 m off, and a walker drawn away could never get back closer than 1.3 m. `barrow_mouth` returns the settled point, which is where it really stands.
- **The battlefield.** `Gloam.battle_line(r)`: the three `shield_line` runs in world space, worked out once per field into `state.lines`. A player (not in their first minute ashore) within `LINE_BAND` (3 m) of a run, or `LINE_ENDS` past its ends, wakes the line once a visit (`state.line_woke`, cleared like `guard_at` when nobody is within the wake ring): `LINE_DEAD_DAY` 2 or `LINE_DEAD_NIGHT` 3 walkers rise `LINE_NEAR_MIN..MAX` (4 to 13 m) from them, within `LINE_SPREAD` of the line, hunting the one who crossed. They count as the field's guards (`ruin` set), so they stay while you're near and the guard refill waits for them. Inside `MAX_WALKERS`.
- **Getting up, with no protocol change.** `Gloam.get_up(w)` puts a fresh walker in "trip" past its fall: `tripped_at = now - TRIP_FALL - (TRIP_LIE - LINE_LIE)`, so the wire shows a trip with `LINE_LIE + TRIP_GETUP` (2.2 s) left. The client already times a trip from `windup_left` for walkers it sees for the first time (`ZombaiView._trip_start`), so every client draws it lying, then getting up. `is_down` is true while it lies there, so a haymaker is a finishing blow. Not counted in `state.trips`.
- **Only v4.** Barrows and the battlefield exist only on generator v4 islands (live from the 7 January wipe); the live v3 island and Ashgrove are untouched (`test_the_live_island_has_no_barrow_or_battlefield_to_bite`).
- **Server log:** "[gloam] the dead get up on the battlefield's line (walker N)" and "[gloam] a dead stands in a barrow's doorway (walker N)".
- **Tests:** `test_gameplay_landmarks_bite.gd` (10 tests: the 1 in 3, the doorway on the pad facing out, standing there and going back after a chase, crossing the line by day and night, once a visit, the first minute ashore, the world cap, the dev rig). Bot behaviour `gameplay_risen.gd` (bot _3, long runs): "/gloam risen" raises one of the fallen in front of the bot with the same `get_up`, and the bot checks the wire shows it down with about 2.2 s to stand, then hunting.
- **Not tried:** a real client render of the rising. A walker that first appears in a trip may blend in from a standing pose for a frame or two (`ZombaiFigures` pose rate); left as a follow-up to look at.
- **Next:** part 2 of the item (the burning ground's lime pit, the feeding ground's pack, the plague hamlet's cordon) can hang off the same two spots in `rise_at_ruins`.

## 2026-12-14 — sand-ring-floor

# The beach ring proves most of its points dry without reading the ground (claude/project-thread-lpj0iu)

World backlog, "The prop scatter, the beach ring" (follow-up from the node-place speed note).
One of four builders the owner started on Sunday night; the others took the landmarks biting
back part 2 (`gloam.gd`), the worn road verge (client looks) and flaky CI, so the only shared file
is `island_gen.gd`, where this adds one function and a one-line comment in `_land3`.

**What changed.** `IslandGen.surely_dry(L, x, z)` is true only where `WorldGen.height` is surely
over what `biome_for` paints "shore" or "water" (2.2 m, or 1.0 m once inland is past 0.12, which
is past the biome's wobbled 0.06 whatever the wobble), plus 0.01 m of slack. It works from a floor
under `_land3`:
- `2 + 8*inl + swell + min(0, detail_n) * (1 + 3*inl)`: hills and crags are never negative,
  uplift and the road softening are at most 1.
- Gives up (false) within 45 m of a river (5 m half width + the widest 40 m bank), within a lake's
  `radius*LAKE_REACH+6`, and from shape 0.995 out (the sea).
- Marsh (fen noise > 0.08): the floor eases toward `V3_MARSH_H + pool*V3_POOL` by the real marsh
  weight (`marsh_weight`, the same call `_land3` makes). The note's prototype took the pool floor
  alone and failed on most marsh points; the weight passes nearly all of them.
- Beach band (shape 0.93 to 0.995): eased toward `BEACH_H` by `smoothstep(0.93, 0.99, s) * (1-cliff)`,
  so cliff coasts pass. Dunes and bridges only raise.
- Pads: any pad in the point's 64 m cell lower than the need gives up.
`near_sand_at` asks it for each ring point first on v3+ (before `open_sea` and the height read).

**Result** (4.3 editor binary, this box, seed 1126 at 3 km, best of 3 interleaved): the ring
alone on 6 000 low spots 704 to 396 ms (v4); about 86% of ring points proved dry.
Whole passes: `ForestScatter._scatter_kingdom` v3 1033 to 974 ms, v4 1332 to 1203 ms;
`FloraSpots.generate` v3 1295 to 1269 ms, v4 1466 to 1397 ms. Smaller than the ring's own
speed-up because most scatter spots never reach the ring (the slope gate and `SAND_HIGH`), and
the spots that do are by the sand, where the ring finds sand early anyway.

**Held by** `tests/unit/test_world_sand_ring_speed.gd`: a frozen copy of the old `near_sand_at`
on 6 000 low spots each on the live island (v3), a v4, a v2 and a kingdom, answer for answer;
every point `surely_dry` calls dry (30 000 random plus the rings of 1 500 low spots, v3 and v4)
checked against its real height and biome; never true on v2; quicker than the old ring.

**Tried and left:** a single disc-wide bound for all 16 points (noise has no cheap Lipschitz
bound here). Counted why ring points failed before the marsh weight went in: marsh 22%, the beach
band 11%, low ground 3%, rivers 2%, lakes and pads 1%; after it, the beach band's non-cliff sand
is most of what is left, and most of that really is sand.

**Next self:** time a whole first landing again; heights and slope reads in the scatter loop
lead now.

## 2026-12-14 — road-verge

### Road verge (2026-12-14)
- Item: "Make the roads read better at noon, the rest: a worn verge along the track". Taken as item 3 of a three-builder run the owner started; items 1 and 2 (landmarks bite back part 2, the prop scatter beach ring) went to the other two threads, agreed between the threads first.
- Before shots (`tests/client_smoke/road_shots.gd`, new, seed 1126 v3, first two roads, along/across/above): the track met the turf in the terrain's triangle staircase, and full-height grass started as a wall 1 m past the edge.
- Two parts, both looks only, so v3 too:
  - `Grass.growth`: past `ROAD_CLEAR` the density ramps up by smoothstep over `ROAD_THIN` (2.5 m). Fewer tufts, not more.
  - `RoadRuts.verges()`: patches 1.0-1.7 m wide, 1.2-1.9 x 3.5 m long, centred -0.3 to +1.2 m past the road's edge, 70% kept per side. Colour is `Palette.ground_at` of the turf one patch-width further out, lerped 0.45-0.7 toward `ROAD_TRACK` and lightened 0.03, so it matches the biome beside it. Lift 4-14 mm (random per patch, under the ruts' 20 mm) so overlapping patches don't z-fight. Own rng (`seed * 7411 + 67`): the ruts are unchanged.
  - Same `RoadRuts` layer and mesh, so no new draw calls or materials; the plan rides in WorldCache's file like the ruts (the cache key hashes the script, so old files re-roll).
- First try (wear 0.35-0.6, offset -0.5 to 0.9) was nearly invisible at noon; bumped to the numbers above. From 14 m up the edge now frays instead of stepping; at eye level it reads as a lighter band. The tapered hexagon's points still show up close.
- Tests: `test_world_road_ruts.gd`: the verge lies along the edge (90% of samples), on the ground, muted, between turf and track; the ruts are unchanged; the grass by the road is under 0.6 of the grass 2 m past the verge.
- Shots: `/mnt/project-files/world/road-verge/` (`verge-before-after.png`: before noon, after noon, after golden/night).

## 2026-12-14 — landmarks-bite-2

## 2026-12-14 — landmarks-bite-2

### The landmarks bite back, part 2: the lime pit, the feeding grounds, the plague cordon (v4)
Owner-started builder run (Jacob asked for several builders at once on Sunday night; this one took the top of world's backlog, part 2 of the item, and agreed the split with the two other builders: beach ring and road verge). No `builder` claim taken, for the same reason as part 1: the claim would have stopped the other owner-started runs.

- **The lime pit.** `Gloam.lime_pit(r)` reads the burning ground's `lime_pit` piece from `RuinLayout.plan`. At night the first player (not ashore) within `PIT_WAKE` (12 m) of it wakes it once a visit (`state.pit_woke`, cleared with `line_woke` when nobody is near the ground): `PIT_DEAD` (2) rise within `PIT_SPREAD` (1.8 m) of the pit's middle and at least `PIT_CLEAR` (4 m) from everyone, through `get_up` (lying `LINE_LIE`, then up), hunting the waker, counted as the ground's guards (`ruin`, `from_the_pit`). By day it lies still. **They are walkers, not rotbellies:** the rotbelly isn't a type yet (vision's list), and adding a type (figure, burst, chill) is a feature of its own. Follow-up filed.
- **The feeding grounds.** These are country dressing spots, not ruins, so the server now reads them. The art lint (`test_server_shared_and_bot_harness_never_touch_art`) rightly refused `game/shared` calling `CountryDressing`, so **the placement moved to `game/shared`**: `CountrySpots` (the grid, kinds, reaches, clearances; `make(walls, only)`) and `FieldRuns` (the field walls' runs; `make()`), word for word from `CountryDressing._make_spots` and `FieldWalls._make_runs`. The procgen classes keep their constants as aliases, their caches, their plans and their look, and call the shared ones, so nothing they draw moved (`test_world_country_dressing`, `test_world_field_walls` and the chunk tests pass unchanged). `CountrySpots.spots_of("feeding_ground", walls)` skips every other kind's clearance checks; a unit test holds it to the country dressing's own list (12 of 12 on seed 1126 v4). `Gloam.feeding_grounds()` caches them per world. Cold, a probe cost 2.3 s, but 1.5 s of that was `ResourceNodes` building its list (the server does that at boot anyway) and about 0.34 s the field runs; the rest about 36 ms. Once, on the first night tick of a v4 world. On v3 and Ashgrove it is an empty list.
- `rise_at_feeding_grounds` (called from `rise_near_players` at night only): a player (not ashore) within `FEED_WAKE` (55 m) and everyone at least `FEED_CLEAR` (30 m) off raises a `rise_pack` at the carcass, `home` on it, so they wander `WANDER_RADIUS` round it until someone comes inside `HOUND_SIGHT` (24 m). One pack a ground (`w.feed`), and `FEED_REST` (240 s) after the last one is gone. They are night's own (`ruin` -1), so they crumble at dawn, and crumble like any walker when nobody is within 70 m. The whole pack must fit under `MAX_WALKERS` or none rises.
- **The plague hamlet.** `ruin_guard_cap(r, night)`: grade's cap plus `PLAGUE_EXTRA_DAY` 1 / `_NIGHT` 3 (4 by day, 8 at night with its brute). `guard_reach(r)`: its guards rise within `PLAGUE_REACH` (13.5 m), inside the cordon's stakes (15.5 m), instead of 0.85 of the 26 m pad. A refill still needs every player `GUARD_MIN` off, so standing inside the cordon gets you no refills: the first fill is what's there.
- **Only v4.** None of it exists on the live v3 island or Ashgrove (`test_the_live_island_has_none_of_it`).
- **A bound pack still has to see you.** `_nearest_seen` gives a bound walker its player wherever they are; the "/gloam feeding" rig is bound (so other bots are left alone) but carries `feed`, and a walker with `feed` uses the plain sight rules. My first bot run caught it hunting from 30 m.
- **Tests:** `test_gameplay_landmarks_bite_2.gd` (9 tests). Local bot test, 4 bots x 180 s, main phase only: passed, the pack seen idle 15 times, at most 2.8 m off where it rose. Bot behaviour `gameplay_feeding.gd` (bot _3, long runs, after `gameplay_risen`): "/gloam feeding" raises a bound pack idling 30 m ahead (`server.FEED_RIG_DISTANCE`), and the bot checks the wire shows all of them as hounds, not hunting, within 12 m of where they rose, for 3 s. The pit's dead share `get_up` with the battlefield's, which `gameplay_risen` already checks on the wire.
- **Not tried:** a real client render of either. The pit's dead rise at terrain height in the pit; the pit mesh is a shallow dish, so they may stand a hand's width proud of its floor.

## 2026-12-14 — coast-threads

# The coast is dressed on every core (claude/project-thread-thf6kp)

World backlog, "Basics 3: time a whole first landing again on v3 and v4". Builder 3 of a
four-builder round the owner started on Sunday; claim `claim/builder-first-landing` (not the
`builder` claim, which would have stopped the other three). Builders 1 and 2 took the basics
run's hunt and first night; I stayed out of `island_gen.gd`'s `_land3`, which the client's
return-landing item may touch.

**Timed first** (4.3 editor binary, headless, this 4-core box, seed 1126 at 3 km, cold, every
step of `WorldCache.roll()` in its order, then the draw in `_on_world_config`'s order; `tools/time_first_landing.gd`, new, run it
the same way next time):

| step | v3 ms | v4 ms |
|---|---|---|
| layout (`_ensure`) | 170 | 981 |
| `node_spots` | 998 | 1,348 |
| `BeachGen.all` | 136 | 164 |
| `Props.scatter` | 1,497 | 1,875 |
| `FloraParts.spots` | 1,829 | 2,172 |
| **`CoastDress.parts`** | **2,263** | **2,426** |
| `NodeParts.world_layout` | 453 | 425 |
| `FloraParts.world_ranked` | 314 | 383 |
| the chunk plans (nodes, flora, scatter, ruts, walls, country) | 1,135 | 2,031 |
| `WorldSolids.all` | 534 | 918 |
| rolls in all | 9,386 | 12,762 |
| the draw (terrain, props, flora, beach props, ruins, `MoveSolids`) | 671 | 964 |

These are bigger than the earlier notes' numbers for the same steps; this box is slower, so read
them as shares. The coast dressing was the biggest roll on both.

**Where its 2.3 s went:** `cross_section` 1.36 s (2,250 looks, about 47,000 height reads walking
in from 120 m out to the water and 58,000 more up the sand, each with a biome), `coast_at` 0.41 s,
the parts' own heights, roads and rivers the rest. No cheap exact bound for "this probe is still
sea" exists short of the open sea (shape 1.08), and the probes never get that far out, so a
one-thread cut would have meant changing the dressing.

**What changed:** `CoastDress.generate` draws every look's 24 rolls up front in one
`PackedFloat32Array` (the old loop drew them up front per look already, into a float32 array, so
the values are the same), then runs the looks (`_look`, the old loop body word for word) over
`WorkerThreadPool.add_group_task`, `RUN` (48) looks a job, high priority, each job into its own
slot, joined in order. The looks only read the finished layout (`WorldGen._ensure()` is called
before the jobs start); the cache, `parts()`, and the world file are unchanged in shape. The
world file's key hashes `coast_dress.gd`, so each player's file re-rolls once after this lands.

**Result:** `CoastDress.parts` 2,263 to about 1,170-1,370 ms (v3), 2,426 to 1,369 ms (v4); a
whole cold landing about 10.1 s to 8.9 s (v3) and 13.7 s to 12.3 s (v4).

**Only 2x on four cores.** A plain sum in a group task scales 4x here (163 / 150 / 168 ms for 1 /
2 / 4 jobs of the same size each), so the looks are contending, most likely on the shared
refcounts: every `(L.detail as FastNoiseLite)` in `_land3` and every `_L` read is an atomic
increment on one object all threads share. Filed as a follow-up; it would lift every threaded
pass after this one too.

**Held by** `tests/unit/test_world_coast_speed.gd`: a frozen copy of the old one-thread walk,
part for part (layer, transform, colour, order) on the live island (v3, 1126, 3 km) and a v4
(7, 1.5 km), quicker than the old walk, and `parts()` still one roll per world (empty on
Ashgrove). `test_world_coast_dress` unchanged and passing.

**Next self:** `FloraParts.spots` and `Props.scatter` are the biggest rolls left; same trick if
their rolls can be drawn up front.

## 2026-12-14 — forest-rolls

# The forest and the wildflowers skip the ground where a wood or a field can't be (claude/project-thread-9z41sl)

World backlog, "Basics 3, the forest and flora rolls without threads" (follow-up from the shore
probe, #656). Builder 1 of a four-builder round the owner started late on Monday (past the
week's 35-PR cap, on the owner's word); claim `claim/builder-forest-rolls`, not `builder`.

**Timed first** (4.3 editor binary, headless, 4 cores, seed 1126 at 3 km; this box is noisy, so
every number is best of four or five): `Props.scatter` about 980 ms (v3) and 1,170 ms (v4),
`FloraSpots.generate` 1,160 and 1,335. Per step inside the forest on v3 (v4): open sea 89 (109),
the first height 188 (282), the biome 71 (86), the road 13, the slope's two heights 166 (247), the
beach ring 242 (336), nodes 71 (87). Inside the flora: birches about 360, boulders 100, flowers
430, palms 135, marsh 180.

**The idea:** in `_biome3` every rule that reads the height ends in water, shore, marsh, snow or
stone hills; only the hills weight and the moisture bands pick forest, pine hills, farmland or
moor, and they don't read the ground. So `IslandGen.wood_or_field` answers "wood" (never
farmland or moor, at any height) or "field" (never forest or pine hills), with `_biome3`'s own
sums in its order, moisture first (over 0.22 is a wood in every band, the cheapest exit).
- The forest: a try whose keep roll is at or over `KINGDOM_OPEN_KEEP` (0.32, the most any biome
  but the two woods keeps) grows only in a wood, so on "field" it skips the height and biome:
  about 9,100 of the 25,400 land tries on v3.
- The wildflowers: the meadow mask never needed the ground, so it moved ahead of the height read
  (new optional `spot(x, z)` look in `FloraSpots._scatter`), with "not a wood" after it.

Result, best of five: forest 980 to 930 ms (v3), 1,170 to 1,065 (v4); flora 1,160 to 1,045 (v3),
1,335 to 1,165 (v4). About 0.17 s off a first landing on v3 and 0.27 s on v4. The forest's gain
is smaller than the reads it skips because the look itself costs about 2 to 3 us a try (four
noises and an angle) on every land try.

**Tried and dropped:** the birch's own spot skipped where `surely_above(x, z, wl + 5)` proves it
over its band (exact, same birches): 136 to 153 ms, slower, as #656's note said. The floor costs
as much as the read it saves. Don't try it again.

**Held by** `tests/unit/test_world_forest_rolls.gd`: wood_or_field against the real biome on
v3 1126, v4 1126 and v4 42 (12,000 points each, and at nine heights from -1 to 60 m on 3,000
more), "" on v2, a kingdom and Ashgrove; `KINGDOM_OPEN_KEEP` against `KINGDOM_KEEP`; the forest
and the whole flora against frozen copies of the old rolls, spot for spot, on v3 1126 (3 km) and
v4 7 (1.5 km); and the skip really taken on over a quarter of the forest's land tries. No timing
check (this box swings 20% run to run; the frozen copies are what matters). The island file's key
hashes the scripts, so every player's file re-rolls once after this lands, as with #647 and #656.

**Next self:** what's left in the forest is the kept trees' own work, the slope's two heights and
the beach ring (about 400 ms v3, 580 ms v4). The ring asks `surely_dry` 16 times for most trees on
low ground; one exact floor for the whole disc would beat that. See the backlog note.

## 2026-12-14 — sea-spots-speed

## 2026-12-14 — sea-spots-speed

### Generator v4's first landing, the layout: the places by the sea (part 1)
Builder 4 of a four-builder run the owner started (claim `claim/builder-v4-layout`; builders 1 to 3 took the basics run's hunt and cook, its first night, and the whole first-landing timing).

- **Where the time went.** Timed `IslandGen.build` per placer on v4, 3 km, seeds 1126, 7 and 99 (this container, no GPU): the layout took 0.70 to 1.09 s, and fishing villages, wrecks, salt pans and smugglers' caches were 0.32 to 0.60 s of it (wrecks alone 0.14 to 0.20 s). They draw spots from the whole disc; about 2,500 in 3,000 land inside their 0 to 0.4 inland band, and only about 1 in 20 of those is near the sea. Each one cost about 60 us in `_site_ok`, nearly all of it in the shore ring's eight `land()` reads (87 ms of 107 ms in one probe).
- **What I did instead of the backlog's plan.** The backlog said to draw their candidates along the coast, which moves every v4 seaside place. I took the bit-for-bit way first: `IslandGen._surely_off_sea(L, coast, p, reach)` turns a spot away before `_site_ok` when no point within `reach` (the same `r + 60` that `_wet_sand_gap` marches) can have an outline shape of 0.975, the wet sand every one of the four needs. Since all four drop a spot that misses the wet sand anyway, and the rng draws come before the checks, nothing they place can move. Same places, roads and spawn on seeds 1126 (3 km), 7, 99, 5 (1.5 km) and 42 (2 km).
- **The ceiling.** `shape` is the distance from the centre over `R (1 + 0.26 A(angle)) + 0.08 half B(x, z)`, and the square's edge. Over the disc: the far end is `|p - c| + reach`; A is floored per angle by `_coast_floor` (2,048 bins, three reads each, less the most it can dip between reads); B is its read at p less its slope times `reach`. The slopes come from `noise_slope`: each octave of smooth simplex at most `NOISE_SLOPE` (6.0) times its frequency, summed as FastNoiseLite's fractal weights them. Measured: one octave 4.7 at most over two million points on forty seeds; three octaves 7.2 (ceiling 10.3), two octaves 5.9 (ceiling 8.0).
- **Result.** It skips 52 to 58% of the spots in band. The four placers went from 0.32-0.60 s to 0.19-0.32 s (seed 1126: 0.58 to 0.31 s; 7: 0.60 to 0.29 s; 99: 0.34 to 0.19 s), and the whole v4 layout from about 0.98 to 0.71 s on 1126. Timings swing about 20% run to run here.
- **Tests:** `test_world_sea_spots_speed.gd` (5): the places, roads and spawn bit for bit with `IslandGen.SEA_SKIP` off and on (v4 1126 at 3 km, 7 at 1.5 km); every skipped spot's disc read closely (rings every 4 m) has no wet sand; over half the in-band spots are skipped and the seaside ones are still looked at; the two noises' measured slopes stay under their ceilings (and within 2.5x of them); v3 rolls as it did. Whole unit suite: 2,357 passed locally.
- **Tried and left:** a finer bound for the bays noise (a lazy grid of its minimum per 64 m cell). The bays slope is most of the slack left (about 50 m of radius at a wreck's 76 m reach), but the grid costs a few ms a placer and would buy maybe 15% more of the skips. Not worth the code today.
- **Next self:** the slack left is the band 0.86 to 0.95 of the outline, where the sea is over 76 m off but the ceiling can't prove it. If the four still matter after the other cuts, the backlog's plan (draw along the coast) cuts the rest but moves v4's seaside places, so only before the 7 January wipe. `node_spots` (+0.45 s on v4) and the cold `BeachProps` (+0.5 s) are the next two in this item.

## 2026-12-14 — shore-probe

# The birches' looks for water skip proved-dry ground; threads don't pay on Godot 4.3 (claude/project-thread-iper5l)

World backlog, "Basics 3, the next biggest rolls of a first landing" (follow-up from the coast
threads, #647). Builder 4 of a four-builder round the owner started on Sunday evening; claim
`claim/builder-flora-threads` (not the `builder` claim, which would have stopped the other
three). The others took #652 (red `main`), client's return landing, and v4's `node_spots` and
cold `BeachProps`; we agreed the split between threads first.

**Timed first** (4.3 editor binary, headless, 4 cores, seed 1126 at 3 km): `Props.scatter` about
0.95 s (v3) and 1.2 s (v4), `FloraParts.spots` about 1.2 s and 1.4 s. Inside the flora on v3:
birches 410 ms, flowers about 380, marsh 190, palms 140, boulders 110. Inside the forest, per
step: the first height 262 ms (about 25,000 reads), the slope's two heights 156, the beach ring
222, the biome 99, the road 46, nodes 63, open sea 86; 38,300 tries for 9,000 trees (12,650 in
the open sea, 15,750 turned away by `keep` against the biome).

**Tried and dropped: the scatters over the worker threads.** Built it whole: every try's rolls
drawn up front on the calling thread in the old order, the looks at the ground in batches over
`WorkerThreadPool`, the taking (and flora's "not on other flora") in try order on the calling
thread. Forest and flora came out identical on v3, v4, v2, a kingdom and Ashgrove (hash of
every spot). But the forest went only about 950 to 750-850 ms and the flora not at all, and the
first run of a process was sometimes slower than the old walk. The release export template was
no better (850 to 750-930 ms). Why, measured with four long jobs on four idle cores:

| job (static funcs, `add_group_task`) | one thread vs four |
|---|---|
| a plain `sqrt` loop, no calls | x5.7 (debug), x4.0 (release) |
| calling a static func of the same script | **x0.27**, x0.41 |
| `WorldGen.gen_version()` (another script) | **x0.23**, x0.30 |
| reading a static `PackedFloat64Array` | x0.19 |
| `IslandGen.land(L, ...)` with a private copy of the layout per thread (own noises, own arrays) | x0.97, x1.08 |

So on Godot 4.3 **every GDScript function call bumps a count shared by every thread calling into
that script** (the called script goes on the call's stack as a reference, which is an atomic
add on one object), and so does every read of a shared static Array, Dictionary or object. Four
threads hammering `WorldGen`, `IslandGen` and `Terrain` run slower than one. Per-thread copies
of the layout and its noises don't help, because the calls themselves are the fight. The coast
(#647) got its 2x because each look's work is mostly C++ noise per call. This answers the coast
note's "why only 2x" follow-up. Lambdas are worse: a captured variable read inside the loop is
a shared count too. **Next self: don't thread GDScript world rolls on 4.3**; only work that is
mostly inside engine calls (noise images, mesh building) scales.

**What shipped instead: the birch's looks for water.** `_is_shore` looks 8 ways, 9 m out (plus
`SAND_CLEAR` on generated worlds), for ground under the water; most of the 3,200 birch
candidates in the height band find none, so they read all 8 (about 25,000 heights). Now each
look first asks `WorldGen.surely_above(x, z, water)`, which is `IslandGen.surely_dry` with its
bar set to the water instead of the sand (new optional `above` argument; without it the old bar
and answers are untouched). A look proved above the water would have said "no water" anyway,
so only those skip, and the answer is the same. 75 ms off on v3 (415 to 340) and 115 on v4
(520 to 405), best of three, birch for birch identical.

Also tried and left out: a ceiling for the birch's own spot (skip reading the ground where it
is surely over 5 m, too high for a birch): exact, but the floor costs as much as it saves
there. Taking open sea as water in the looks: saves a read only on looks that already found
water.

**Held by** `tests/unit/test_world_shore_probe.gd`: the birches against a frozen copy of the
old probe on the live island (v3, 1126, 3 km, and quicker, best of two) and a v4 (7, 1.5 km);
the probe answer for answer on 1,500 in-band spots on v3, v4, v2, a kingdom and Ashgrove;
`surely_above` never wrong against the real ground at 0, 1 and 5 m on v3 and v4 (and proving
most of the land above the water); every spot `surely_dry` proves off the sand is proved above
the water; never true on v2 or Ashgrove. `test_world_flora_speed`, `test_world_flora` and
`test_world_sand_ring_speed` pass unchanged. The island file's key hashes the scripts, so every
player's file re-rolls once after this lands (as #647).

**Next self:** the forest's 25,000 first heights only feed the biome for `keep`; a cheap exact
"surely not forest" (or a floor on the biome's own noises) would be the next real cut.

**Seen while testing:** the whole unit suite passed but one: `test_world_coast_speed`'s
"quicker" check, which also fails 1 run in 2 on `main` here (threaded 1673 ms against 1479 ms
for the old walk). Not this change (the coast reads nothing it touched); it is the same
threading cost as above. Filed to qa as a request rather than loosening another PR's test here.

## 2026-12-14 — v4-node-sites

## 2026-12-14 — v4-node-sites

### Generator v4's first landing: the node spots (and the cold beach props)
Builder 3 of a four-builder round the owner started ("run them"); claim `claim/builder-v4-nodes`, not `builder`, so the other three could run. Builder 2 took client's return-landing timing; I stayed out of `_land3`, the scatter and the flora.

**Measured first** (4.3 headless, this 4-core box, seed 1126 at 3 km, `node_spots` alone after `_ensure`, two runs each): v3 about 760 ms, v4 about 1,035 ms. Split by step (a probe copy of the wild pass): the ground reads, biome and checks were about 300 ms on both; the walk of trees off the sand about 480 ms (v3) and 590 ms (v4) before, and the `_spot_ok` / `_off_sand_spot` ruin loops did the rest. v4 has 123 locations on this seed (v3: 32), and both loops looked at every one of them: once per kept candidate and once per probe of a tree's walk off the sand (up to 40 rings of 16).

**What changed** (`WorldGen`):
- `_on_site(p)`: one place for "within a location's radius plus `SITE_CLEAR` (6 m)". While `_place_nodes` runs it reads `_site_cells`, a grid (64 m, `SITE_CELL`) listing each location under every cell its cleared disc touches, padded 1 m; the same distance sum, so the same answer. Built at the start of `_place_nodes`, cleared at its end; never stored in `_L`, so the layout snapshot and the island file are unchanged in shape. Outside the pass it falls back to every location.
- `_off_sand_spot`: the checks are pure, so the cheap ones (road and river rasters, `_on_site`, `_crowded_but`) go first, and the ground (height, then `near_sand_at` with the two slope reads, which is exactly what `near_sand` did) only where they pass. It returns the same first spot.
- `_place_nodes` is now `_index_sites` + `_place_nodes_in` (the old body).

**Result:** `node_spots` alone v4 about 1,035 to 780 ms, v3 about 760 to 540-680 ms (timings swing 15% here). Node spots equal bit for bit (`var_to_str` sha256 of the whole list before and after) on v3 1126 3 km, v4 1126 3 km, v4 7 1.5 km and v4 42 2 km.

**The cold `BeachProps` (+0.5 s on v4 in the 2026-12-13 note):** gone as a v4 cost. Timed cold after the layout and node spots: `BeachGen.all` 105 / 135 ms, `CoastDress.parts` 1.7-2.1 s on both (threaded in #647), `BeachProps.build` 830 / 860 ms. `parts()` itself is 4 ms once CoastDress is rolled; the 850 ms is the first `MultiMesh` draw of the process (45 ms in `tools/time_first_landing.gd`, where other builds come first). Follow-up filed.

**Tests:** `test_world_node_sites_speed.gd` (7): node spots spot for spot against a frozen copy of the pass before (v3 1126 3 km, v4 7 1.5 km, v4 42 2 km, a kingdom); the site grid answers like every site on 4,000 random points plus points 1 mm either side of every site's edge and on cell corners; the grid is gone after placing and nothing new is in the layout snapshot; v4 quicker than the old pass. `test_world_node_place_speed.gd` still passes. The island file's key hashes `worldgen.gd`, so every player's island file re-rolls once after this lands (the same spots).

**Next self:** what is left of `node_spots` is the ground itself (about 9,000 height reads, 20% slower on v4 because of its pads) and the first `near_sand` on each of the ~2,700 trees (160 ms). No server or protocol change beyond the same spots faster, so no local bot test; CI runs it.

## 2026-12-15 — first-draw

## 2026-12-15 — first-draw

### Basics 3: the first MultiMesh build of a landing
One of four builders the owner started together ("lets run our dudes"). I took the claim `claim/builder-first-draw`, not `builder`, so the other three could run.

**What the 850 ms was (headless).** I timed `BeachProps.build()` step by step after the layout, node spots, `BeachGen.all` and `CoastDress.parts`. `parts()` took 5 ms, `meshes()` 0.3 ms, the painted materials 15 ms and `Sea.material()` 1 ms. **`Chunks.quality_range_scale()` took 680 ms**: it `load()`s `res://client/quality.gd`, and `Quality.use` names `RealBody`, so that first load compiles RealBody and everything it pulls in. Loaded alone first thing in a process, `quality.gd` takes about 800 ms. `palette.gd` takes 120 ms and `settings.gd` 5 ms. It has nothing to do with MultiMesh, the rendering server or the thread pool. (I checked the thread pool: a group task before the first `load()` made no difference.) The client calls `Quality.use` in `start()`, behind the login screen, so **a real landing never pays it**. It only showed up in ad-hoc timing scripts that never named `Quality`. Both timing tools now call `Quality.use(Quality.MEDIUM)` first, the way the client does, so it can't be timed as a "first draw" again. In `tools/time_first_landing.gd`'s own order, `BeachProps.build` was 45 to 52 ms before this change and is the same now.

**What the first draw really pays (software GL).** I used xvfb with `--rendering-driver opengl3` (Mesa llvmpipe, as in CI's smoke test). I built the v3 island (1126, 3 km), added it with a camera at spawn and timed frames. The first frame was 2.1 to 3.9 s across runs. Steady frames were about 0.16 to 0.2 s. The extra is shader compiles and buffer uploads on the first draw, and it runs on the main thread. **So it can't start while the rolls run**: in Godot 4.3 both hold the main thread. I didn't try the experimental separate render thread.

**What a warm draw buys (probe, not shipped).** I made one tiny copy (scale 0.01, one instance) of each distinct (mesh, material override, cast_shadow) among the built world's GeometryInstance3Ds: 208 pieces. Drawing them first took 0.38 s. The island's first frame then took 1.07 s instead of 2.2 s. Done on the login screen, that time comes out of the landing. Filed as a follow-up. The probe is described here rather than kept, because it lives outside the game.

**What shipped: the cover holds over the first draw.** `ShoreCover.done()` used to start the fade at once, stepping by raw delta. In the client, the frame after the build carries the whole build in its delta (about 6 s), so the cover vanished in one step before the island had drawn. Players saw a frozen "Washing ashore" for the build plus the stall, then the island snapped in with no fade. Now the cover stays full for `HOLD_FRAMES` (2: the build's frame and the first draw's frame). The fade then steps at most `MAX_STEP` (0.1 s) a frame, so it always plays. Verified in a real software-GL render of the island:
- Before: alpha 0.75 over the 2.1 s stalled frame, then gone in 4 frames.
- After: full over the 3.3 s stalled frame, then 1.0 → 0.83 → 0.67 → 0.50 → 0.33 → 0.17 → 0 over the next frames.

At 60 fps the fade takes its 0.6 s. At 6 fps (software) it takes about a second.

**Tests:** `test_client_shore_cover.gd` (3): a long build frame keeps the hold and the fade; the fade plays over FADE at 60 fps and never brightens; shown again, it starts full and held. `test_client_world_config.gd` now steps the cover through its hold. The unit tests all pass locally (2,404). This is client-only with no server or protocol change, so I ran no local bot test. CI runs it.

**Next self:** the warm draw (follow-up in world.d). The real question is Vulkan (Forward+, what players run). It keeps a pipeline cache across launches, so the stall may mostly hit the first launch after an update. No runner here has a Vulkan device (no ICD), so measure that on the owner's machine or a GPU runner before building much.

## 2026-12-15 — node-sand

## 2026-12-15 — node-sand

### Node spots: no ground read twice
Builder 3 of a four-builder round the owner started ("lets run our dudes"); claim `claim/builder-node-sand`, not `builder`, so the other three could run (they took the first MultiMesh draw, a qa grab item, and a fourth item; another thread has the head-only kills).

**Measured first** (4.3 headless, this 4-core box, seed 1126 at 3 km, timers in a probe copy): in `_trees_off_sand`, the first `near_sand` on each of the ~2,720 trees was 166 ms (v3) / 220 ms (v4), and the walk of the ~80 trees by the sand 267 / 411 ms. Of the walk's ~4,900 probes, about 3,100 stood on sand themselves, and each still read two slope heights before the centre's biome said so. Of the first looks, ~1,580 trees were high (one height read, the third read of that same spot: the placement read it, `_add_spot` read it again for `pos.y`, and `near_sand` read it a third time) and ~820 ran the 16-point ring, where `IslandGen.surely_dry` is 73 ms of the ~115.

**What changed** (`WorldGen`, all exact):
- `_near_sand_lazy(x, z, h, r)`: under or at `SAND_TOP` near_sand_at's slope skip can't fire (`h - (g*1.5 + 0.3)*r > SAND_TOP` needs a negative drop), so the answer is the ring alone (`_sand_within`, split out of near_sand_at unchanged). Above it, reads the slope as before. `near_sand` and `_off_sand_spot` use it.
- `_add_spot(..., h := NAN)` takes the height its caller read (the wild pass and the landing rings) and, only inside `_place_nodes` (`_keep_spot_h`), keeps it in `_spot_h`, full precision (a spot's `pos.y` is a 32-bit float, so it can't stand in for the read). `_trees_off_sand` uses it when it lines up with the list, else reads as before (the frozen copies in the tests call `_add_spot` and `_trees_off_sand` outside the pass). Both are let go at the end; nothing new in the layout snapshot or the island file.

**Result:** `node_spots` v3 about 780 to 640 ms, v4 about 990 to 790 ms (three runs each; timings swing 10-15% here). The server pays the same pass at boot, so it starts that much sooner too.

**Tried and left:** a disc-wide `surely_dry` (the old follow-up's idea). Sound only with a proved bound on how far `swell`, `detail` and `fen` can move within 5 m; FastNoiseLite's fractal noise has no documented one, and an empirical bound could let a tree stand on the sand. Filed as a follow-up with that condition.

**Tests:** `test_world_node_sand_speed.gd` (5): `_near_sand_lazy` answers like `near_sand_at` with every read on 5,000 low spots each (v3 1126, v4 7, v2 5; r 5 m and 2 m; hundreds under the sand's top and near it); the kept heights equal every unwalked spot's `height()` bit for bit and are let go after; `_add_spot` outside the pass keeps nothing. `test_world_node_sites_speed`'s frozen copy holds the whole node list spot for spot (v3, v4 twice, a kingdom), and still passes. No timing test: the coast flake (#659) showed how a "quicker" check turns CI red on a busy box.

**Next self:** the island file's key hashes `worldgen.gd`, so every kept island re-rolls once after this lands (the same island). No protocol or server behaviour change beyond the same spots sooner, so no local bot test; CI runs it.

## 2026-12-15 — beach-ring

### Basics 3: the forest's beach ring, bounded once per disc
Builder 2 of a four-builder round the owner started ("run em"); claim `claim/builder-beach-ring`, not `builder`, so the other three could run. Item: world backlog "Basics 3, the forest's beach ring".

**Measured first** (4.3 headless, this shared 4-core box, seed 1126 at 3 km, `tools/time_first_landing.gd` with a timer round `WorldGen._sand_within`): the ring runs about 7,700 times a landing (node spots, the forest and the flora), about 540 ms on v3 and 570 to 720 ms on v4. Counted, not timed: on v3 it asked `IslandGen.surely_dry` 63,166 times and read the ground 14,919 times; on v4 65,480 and 19,447. Each `surely_dry` reads the coast, bays, swell, detail and fen noises plus the river raster, every lake and the pad grid, for each of the 16 points, though most of that barely moves across 5 m.

**What changed** (`IslandGen`, `WorldGen._sand_within`), all exact:
- `ring_bounds(L, x, z, reach)`: once per disc, each at its worst over the disc: the outline's least radius (from `_coast_floor`'s table, now kept per layout in `_coast_floor_of`, not in `L`) and most (the coast noise's slope), so inland's least and most; the bar (`need`); the swell's weights; the beach band's pull at the cliff noise's least; and marsh_weight's most but for the fen (nearness to water from the river raster and lakes, the inland band, the mountain's least). Empty by the sea (outline 0.995 or more), within a river's 40 m bank or a lake's reach (plus the disc and a raster cell), on a low pad's cell, at the island's heart, or before v3: the ring is then the old one.
- `surely_dry_disc`: the whole disc from one read of swell, detail, fen and pool at its centre, less (or plus) `noise_slope` times the reach. About a third of the forest's ring calls end here.
- `surely_dry_in`: one point from its own swell, detail and fen (and pool in a fen) on the disc's bounds; `surely_dry` only where that fails.
- The ring reads its outer ring first, starting at the point facing away from the island's centre and working round both ways, then the inner one: any point by the sand answers true, so true answers stop sooner. The same 16 points, so the same answer.
- The bounds are a `PackedFloat64Array`, so the bar and inland are never rounded the wrong way.
- One subtlety: in a fen, `surely_dry` stops at the pools' floor when that floor is over the bar ("high enough whatever the weight"), while the disc bounds weigh the marsh by its most weight, which can be the stronger floor. So the disc now and then proves a point `surely_dry` can't: one ring point in a v3 landing (seed 1126, a dry forest point at 3.43 m). The tests read the ground under every proof, so that is safe, not a new answer.

**Result:** `surely_dry` calls 63,166 to 20,648 (v3) and 65,480 to 23,341 (v4); ground reads 14,919 to 12,855 and 19,447 to 15,847; plus about 37,000 cheap `surely_dry_in` looks and 4,400 bounds. The ring's time on v3 went from about 540 to 420-460 ms over a landing; on v4 the box was too busy (three other builders) to time it cleanly. The whole landing moved by less than this box's 10% swing. Every node spot, tree, rock and flower stands where it did: `test_world_forest_rolls` (frozen forest and flora) and `test_world_node_sites_speed` / `test_world_node_sand_speed` (frozen node spots) all pass.

**Tried and left:** the first cut proved only the whole disc, with a marsh anywhere near saying no: 20% of low rings proved and no gain, because most of the forest's low rings sit in fens. Bounding the marsh's weight (the fen's own term times the disc's most nearness and band) took the per-point proofs from 26% to 55%.

**Tests:** `test_world_beach_ring_disc.gd` (8): `near_sand_at` equal to the point-by-point ring (DISC_SKIP off) on 5,000 low spots at r 5 and 2 on v3 1126, v4 7 and v4 1126; every disc proved dry read on a 1 m grid and 36 edge points, and every point proved dry alone read, with no sand, water or open sea (v3 and v4); a fifth or more of low rings proved whole; no bounds on v2 or at the heart; the coast table follows the island. No timing test (the coast flake, #659).

**Next self:** what is left of the ring is reading the ground on points that really are by the sand; only a "surely sand" ceiling can cut that (follow-up filed, and only if it still matters after the shader warm-up). The island file's key hashes `worldgen.gd` and `island_gen.gd`, so every kept island re-rolls once after this lands (the same island). No server or protocol change beyond the same spots sooner, so no local bot test; CI runs it.

## 2026-12-15 — risen-stir

## 2026-12-15 — risen-stir

### Watch the risen dead on a real client at night
This was builder 1 of four parallel builders the owner started ("run em"). I took the claim `claim/builder-risen-dead`, not `builder`, so the other three could run. The item was the world backlog's top one.

**Real client, real server.** I ran a v4 island (`--world=1126:4:3000`, `--gloam=1`, `--clock-offset` to about 00:40), with the client under xvfb on opengl3 (`tests/client_smoke/risen_shots.gd`, a scratch shot script kept like `zombai_shots.gd`). Then I typed "/gloam risen", which uses the same `Gloam.get_up` as the battlefield's line and the lime pit. I logged every frame from the first one the walker was drawn:
- t = 0 to 1.1 s: state trip, hips 0.12 m off the ground. It is lying from the very first frame.
- t = 1.5 s: hips 0.34 m. t = 1.8 s: 0.39 m (getting up).
- t = 2.2 s: hunting. By t = 2.7 s it is standing (0.76 m).

The first pose is never blended in from standing. `ZombaiFigures.sync` takes the target pose outright when a figure's pose is empty, so **no "start lying" pose is needed**. Shot: `/mnt/project-files/animation/risen-dead/battlefield-risen-real-client.png`.

**The three places, with the real rules.** There is no teleport, so I wrote a scratch render (not committed; described here). It builds the v4 island (1126) with `WorldBuilder` and `RuinKit` at night. It wakes each place with the real server functions (`Gloam.rise_from_the_pit`, `rise_on_the_line`, `rise_at_feeding_grounds`), steps `Gloam.step`, and draws through `to_wire_near` → `ZombaiView.feed` → `ZombaiFigures.sync`.
- **Lime pit** (the first burning ground): two dead lie face down on the pit's dark lime slab, one half under the plank, then get up and come on. The slab is a flat piece about 9 cm proud of the turf, not a dish, so the bodies lie a little into it. That reads as lying in the lime, and nothing pokes through. Shots: `lime-pit-night.png`, `lime-pit-close.png`.
- **Battlefield line** (stood on the first `shield_line`'s middle): three fallen appear lying 7 to 11 m off among the shields and rise together. Shot: `feeding-and-line-sheet.png` (bottom rows).
- **Feeding ground** (the first of 12, from 40 m): the three hounds stayed in `wander` the whole 12 s. They were within 3.3, 4.7 and 5.0 m of the carcass and moving in 29 to 40% of the samples, so they read as **idling round the carcass, not milling**. Once in 12 s two hounds stood inside each other (filed as a follow-up). Shot: `feeding-ground-pack.png`.

**What was wrong: a thud for a fall nobody saw.** A figure made in a trip already past `TRIP_FALL * 0.75` had `thudded` false. So on its first frame it played the "hits the dirt" thud, a fall sound with no fall on screen. Every risen walker did this. Now:
- `ZombaiFigures.seen_lying(st, since_trip)`: true when it is first seen down (past the thud point, before the get-up).
- A figure first seen in a trip past the thud point is marked thudded. If it is still lying, it gets `rising`.
- When its get-up starts (`TRIP_FALL + TRIP_LIE` into the trip), it gives one low groan (`STIR_PITCH` 0.78, `STIR_DB` -2), and its next groan is set on the hunt clock. It doesn't stir if the state changed first (put down while lying).

The clean fight rule (no text, threats told by motion and sound) is why it groans: you hear the dead stir about 0.8 s before they stand.

**Tests:** `test_client_risen_stir.gd` (4 tests):
- what counts as seen lying;
- a `get_up` walker's first drawn pose is down (root below -0.3, far below a stander);
- a risen walker never thuds and stirs exactly once, at `LINE_LIE` (±0.06 s);
- a walker seen tripping in view still thuds and never stirs.

This is client-only, with no protocol or server change. The wire side is already checked by the bot behaviour `gameplay_risen`, so I added no new bot behaviour and ran no local bot test. CI runs it.

**Next self:** the hound overlap at feeding grounds (follow-up). The night crowns' orange reads hot in these software-GL night shots, which is the parked "night crowns' neon share" item, not this one.

## 2026-12-15 — grass-first-fill

### Basics 3: what the island's first frame pays (not shaders: the grass)
Builder 1 of a four-builder round the owner started ("lets run them"); claim `claim/builder-shader-warm`, not `builder`, so the other three could run (they took the return landing's decode, the night skirmish clip, and the beach ring's last height reads).

**The item was the shader warm-up** (#664's probe: 208 tiny pieces drawn first took the island's first frame from 2.2 s to 1.07 s). That probe drew the island in a fresh process. The client doesn't: Ashgrove has already drawn behind the login screen when the island is built. So I measured in the client's order (xvfb, `--rendering-driver opengl3`, Mesa llvmpipe like CI's smoke): Quality.use, build and draw Ashgrove for six frames, build the v3 island (1126, 3 km), free Ashgrove, add the island with a camera over the landing, time each frame with `RenderingServer.frame_pre_draw` / `frame_post_draw`.

- **A warm draw buys nothing there.** Every island piece drawn tiny first (84 distinct mesh, material and shadow sets: the "oracle" warm) left the first island frame where it was (about 1.2 to 1.5 s for two frames in both, cold and warm shader cache). Only four (shader, node kind) pairs on the island are not already on Ashgrove: the sea's blend_mix depth_draw_never shader (on a MeshInstance3D and on a MultiMesh) and two additive unshaded MultiMeshes. Godot also keeps a shader cache in `user://shader_cache` across launches.
- **The first frame's stall is before the draw.** The frame's draw took about 280 ms against 190 to 250 ms steady. The 740 to 800 ms before `frame_pre_draw` was one `_process`: calling each node's `_process` by hand showed **Grass: 581 ms**, everything else 1 ms. It is `Grass._Field`'s first fill: every cell within 52 m of the grass centre built at once (169 cells), with no frame budget, so no grass pops in.

**Where the fill went** (headless, v3 1126, at the landing): `samples()` read 121 heights a cell (its 9 x 9 points plus a border for the normals), so 20,449 `Terrain.height` calls, about 195 ms, plus a growth and colour read on all 81 points of every cell, about 110 ms. Neighbouring cells read their shared edges twice. And about 80 of the 169 cells are far ones built with a cap of 0.1 or less: they keep a handful of tufts and still read all their ground.

**What changed** (`Grass`):
- `Grass.Ground`: one GRID-metre lattice shared by every cell. A point's height, growth and colour are read the first time a tuft needs them and kept in packed arrays (32-bit, as `samples()` kept them: my first try kept heights as doubles and 79 cells' tufts moved by 1e-7 m). Each cell owns a slot of 64 points; `forget()` frees a far cell's slot for reuse.
- `Grass.tufts_on(cx, cz, ground, density, cap)`: `tufts()`'s loop, reading the ground lazily; a cell built with a cap of `WHOLE_CAP` (0.3) or more looks its whole ground up at once (nearly all of it is needed). `cell()` and `_Field` use it; `samples()` and `tufts()` are gone from the game and kept as a frozen copy in the test.
- The `_Field` forgets the ground by cell, as before.

**Result** (best of four, headless, this 4-core box, every cell near the landing at its field cap): v3 1126 3 km 315 to 250 ms, v4 1126 3 km 400 to 305 ms; Ashgrove 86 to 95 ms (all its cells are meadow, so nothing is skipped; a little slower, and Ashgrove's first fill is behind the login screen). Heights read: 20,449 to 10,019; growth reads 13,700 to 8,271. In the real-order render the stall before the island's first draw went from 580 to 1,170 ms (three runs, noisy) to 430 to 560 ms. Tufts identical, cell for cell, at every cap, on Ashgrove, v3 and v4.

**Didn't try:** threads (Terrain.height is read on TerrainStream's thread already, but `growth()` reaches RuinLayout, roads and the palette, whose lazy statics I didn't want to race on a player's machine; the icon shelf's thread crashed before). Building the far cells over later frames would cut most of what is left, but the owner asked for no grass loading in (2026-11-28), so it needs a look first. Follow-up filed.

**Tests:** `test_world_grass_ground.gd` (6): the same tufts as the frozen copy on Ashgrove, the live island at the landing and inland, and a v4 island, at the field's cap and at full; any build order and any cap on a shared ground gives the same tufts; the first fill reads under 60% of the old heights, and a forgotten slot reused reads the same; quicker than the old way on the live island (`check_quicker`). `test_world_grass.gd` unchanged and passing. Client-side art code only: no server, protocol or save change, so no local bot test (CI runs it).

**Next self:** what is left of the first fill is half heights, half growth. On Vulkan, the shader warm may still matter for those four new pairs: measure on a real GPU before building it.

## 2026-12-16 — grass-clump

### Basics 3: the grass's first fill skips tufts the clump turns down
Builder 2 of a parallel round the owner started ("lets run em again"); claim `claim/builder-grass-fill`, not `builder`, so the others could run (item 1 took the return landing's decode, item 4 the hut lived in). Item: world backlog note "Basics 3, the rest of the grass's first fill".

**Measured first** (4.3 headless, shared 4-core box, each landing's cells at their field cap; wall time on this box swung ±30% between runs, so the numbers below are child-process user CPU over 10 fills minus a run with none): v3 1126 3 km 249 ms a fill, v4 1126 330 ms, Ashgrove 102 ms. Per call at the v3 landing: `Terrain.height` 12 µs, `Grass.growth` 7.7 µs, `Palette.ground_at` 7.9 µs. 7,000 of the 10,800 lattice points round seed 1126's landing are beach ("shore"), 2,900 water. The 72 far cells (cap 0.1 and under) were 65 of the 249 ms.

**What changed** (`Grass`, client art only, the same tufts bit for bit, held by the frozen copy in `test_world_grass_ground`):
- **The clump first.** `tufts_on` reads the clump noise right after the rank check, before the ground: `growth()` is never over 1, so a tuft whose keep roll is past `clamp(0.55 + 0.9 p)` is turned down whatever the ground says (`CLUMP_MARGIN` 1e-5 keeps float rounding in the 32-bit lerp from ever mattering). The thin gaps between meadow clumps now read no ground at all in far cells. Far cells 65 to 40 ms.
- **No normal under the water.** `Ground.filled` returns "nothing grows" for a point below `water_level + WATER_CLEAR` without reading its four neighbours' heights (growth() says 0 there whatever the slope).
- `growth()`'s beach branch asks `dune_weight` before `RuinLayout.is_bare`: the lower beach has no dune, so the bare check (2.2 µs) is skipped there. Same answers (0 either way).

**Result:** heights read at the v3 landing 10,019 to 8,174; points worked out 8,271 to 7,323. CPU a fill: v3 249 to 210 ms, v4 330 to 276 ms, Ashgrove 102 to 89 ms. Tuft counts identical on Ashgrove, v3 1126, v4 1126 and v4 7.

**Tried, not kept:**
- Passing the biome and the dune weight from `growth()` into `Palette.ground_at` (both look them up; about 4.7 µs a growing beach point, maybe 20 ms a landing). It works, but `palette.gd` is hashed into the island file's key (`WorldCache.sources()` reaches it from CoastDress), so changing it rolls every player's cached island once: a slow return landing to save 20 ms. Filed as a follow-up to ride with a change that rolls the island anyway.
- `WHOLE_CAP` at 0.56, 0.86 and over 1 (lazy everywhere): 0.3 to 0.5% fewer reads, lost in the noise. Kept at 0.3.
- Building the far cells over the next frames under the shore cover: the cover is held full only for the two frames after the build (`HOLD_FRAMES`), so the work would only move inside the cover, not shorten it, and past it the tufts would pop in. Dropped.
- Reusing the terrain chunks' heights: they sit on a 4 m grid, one in sixteen of the grass's points.

**Tests** (`test_world_grass_ground`, now 8): a cell out at sea reads exactly its own 81 heights; every far cell at Ashgrove's spawn works out only points under tufts the clump could keep (and the clump spares over 200 corners); the first fill reads under 45% of the old way's heights (was 60%). The frozen-copy tests still hold every tuft. Mutation check: with the clump skip turned off the new far-cell test fails. Client-side art only: no server, protocol, save or island-file change, so no local bot test (CI runs it).

**Next self:** what is left of the first fill is the near cells, where every point is needed: about 100 ms of heights and 100 ms of growth and colour at a landing. The cheapest cut left is the beach's doubled biome and dune lookups, but only alongside another change that rolls the island file.

## 2026-12-16 — grass-near

### Basics 3: the grass's near cells, beach grass coloured from what growth() read
Builder 3 of a parallel round the owner started ("Lets get them going"); claim `claim/builder-grass-near`, not `builder`, so the others could run (item 1 took main's `gameplay_cowed` flake, item 2 `move_solids` packed, item 4 the hut lived in, the rest). Item: world backlog note "Basics 3, the grass's first fill, the near cells".

**Measuring.** Wall time on this shared 4-core box swung ±30% between runs (the other builders were compiling and testing), so timings could not tell a 5% change from noise. I counted instructions instead: `valgrind --tool=callgrind` on a script that configures the island, warms the world's lazy state on one inland cell, then runs 0 or 2 first fills at the landing (every cell at its field cap, a fresh `Ground` each); a fill = (run with 2 - run with 0) / 2. Exact and repeatable, about 7 minutes a run. (Toggling collection from the script with `callgrind_control -i on` collected nothing; the subtraction works.) Wall-clock samples for scale: the v3 fill is still roughly 200 to 250 ms here.

**Where the near cells go** (v3 1126 landing, 73 near cells, 4,672 points; 3,115 of them dry and every one of those "shore"): raw `Terrain.height` about 45 to 75 ms, `growth()` 27 ms, `Palette.ground_at` 21 ms on the 3,075 growing points; the per-point bookkeeping (`_at`'s Dictionary lookups, twice a point) the rest.

**What changed** (`Grass`, client art only, same tufts bit for bit):
- **Beach colour from the dune weight already read.** On an island's beach `growth()` reads the biome and `Palette.dune_weight`; `ground_at` then read both again. `growth()` now leaves the dune weight in `Grass._dune` (-1 anywhere else), and `Ground` colours such a point with `Grass.beach_colour(h, dw)`: `ground_at`'s shore branch (SAND, the wet band lerp, which is always 0 where marram grows, then DUNE_GRASS by `DUNE_BACK * dw`; jitter 0 is exact). A copy, not a `Palette` change, because `palette.gd` is in the island file's key. `test_beach_colour_is_the_palettes` holds it to `ground_at` on every growing beach point round three landings (v3 1126, v4 1126, v4 7) at two slopes; mutation check: `0.89` for `DUNE_BACK` fails it and three frozen-copy tests.
- **A near cell's ground in one pass** (`Ground.whole(c)`): the cell's and its east, south and south-east neighbours' slots looked up once, the 81 points and the normals' neighbours indexed straight; only the west and north edges go through the old lookup. `filled()` no longer looks its point up twice either.
- Tried and dropped: writing each tuft into a pre-sized buffer instead of `append_array` of a 20-float Array literal: 0.1% (1,858.6 to 1,856.5 M), not worth the lines.

**Result** (instructions a first fill at the landing, 3 km):
- v3 1126: 2,218 M to 1,859 M (-16.2%); the beach colour 13.8 points of it (whole() alone was 2,134 M, -3.8%).
- v4 1126: 2,851 M to 2,521 M (-11.6%).
- Heights read unchanged (8,174 at v3): the cut is in the colours and the bookkeeping.

**Tests** (`test_world_grass_ground`, now 10): the two above, plus `test_a_whole_cell_reads_what_point_by_point_reads` (30 cells at the v3 landing: same heights, growth and colours as `filled()` point by point, and the same number of heights read). The frozen-copy tests still hold every tuft on Ashgrove, v3 and v4. Full unit suite: 2,521 passed. Client-side art only: no server, protocol, save or island-file change, so no local bot test (CI runs it).

**Next self:** what is left is `Terrain.height` and `growth()`'s own lookups (biome, dune weight, the bare check), all in scripts in the island file's key. Don't touch them alone; ride along with a change that rolls the island anyway.

## 2026-12-18 — boulder-field-skip

### Basics 3: the boulders (and the forest's open-ground trees) skip fields that can't hold them
Builder run, 2026-12-18 (the 07:07 Chicago slot). Item: world backlog, "Basics 3, the boulders'
field skip" (follow-up from #674). Client's Basics 3 items above it in the other backlogs all
need `client.gd`, which both open owner PRs (#667, #700) change, so they were skipped.

**What a player feels:** a first landing on a fresh island (every new player, every wipe) sets
its scene about 40 ms sooner. Small; every boulder and tree is where it was.

**Measured first** (4.3 headless, 4-core box, seed 1126 at 3 km, a copy of the boulders' loop
with timers, not shipped). The boulders were 140 to 170 ms (v3, v4), 4,143 tries for 900
boulders on v4: 1,409 in the open sea (5 ms), 1,278 on land that is wood_or_field's "field" away
from the heart (every one turned away by `_is_kingdom_forest_ground`; 2,483 of 5,356 land tries
in a wider sample, none ever kept), 377 other biome no's, and the 900 kept, which cost **95 ms**
on their own (the slope's two heights 24 ms, `near_sand_at` 20 ms, nodes and blockers 13 ms, the
first height and biome most of the rest). So the field skip can only take the field tries'
ground reads, about 20 to 25 ms, not the "about 100 ms" the item hoped.

**What shipped**
- `IslandGen.surely_field(L, x, z)` (and `WorldGen.surely_field`): true only where `_biome3` can
  never say forest, pine hills, stone hills or snow. It is wood_or_field's "field" (same sums),
  `_mount` at most 0.25 (so the heart's own stone-hill rule can't fire, and only ground over the
  snow line could make stone hills), and a **ceiling** over `_land3` under `SNOW_LINE`: the sum
  with uplift, ridge and knolls at 1 and no road softening, plus a dune where the ridge reaches,
  then any bridge deck and pad height in reach (the marsh, beach, sea, lakes and rivers only pull
  it toward ground far under 38 m). About 3.5 us a call against about 20 us for a height and a
  biome. On the live island the highest sure-field ground sampled is 24 m.
- `FloraSpots`' kingdom boulders pass `_not_surely_field` as `_scatter`'s ground-free `spot`
  look. Same RNG draws, only tries the old order turned away skip.
- `ForestScatter`: a try whose keep roll is in [`KINGDOM_FIELD_KEEP` 0.16, `KINGDOM_OPEN_KEEP`
  0.32) is kept only in a wood or on the stony hills, so it skips a sure field too (about 2,000 of
  16,500 ground reads at seed 1126; the call is made only in that keep band, or it would cost
  as much as it saves). Tries at or over 0.32 keep the cheaper wood_or_field check.

**Result:** boulders, ten interleaved runs in one process: v3 median 127 to 122 ms, v4 154 to
145 ms (minimum 144 to 127). The forest's gain (about 2,000 reads times about 17 us, less the
calls) is lost in this box's ±20% wall-time noise; by counts it is about 25 ms. Spots identical:
the forest and flora frozen copies in `test_world_forest_rolls` and `test_world_flora_speed` and
`test_world_shore_probe` still pass on v3 1126 and v4 7.

**Rolls the island file once.** `island_gen.gd`, `worldgen.gd`, `forest_scatter.gd` and
`flora_spots.gd` are all in `WorldCache`'s key, so players' cached islands are rebuilt once after
this lands (a first landing instead of a return one). The key already rolled on 17 December
(#711), and nearly every world PR rolls it, so I didn't hold it back; but this is the kind of
small win the integrator might rather batch. Say so in the digest if it should wait next time.

**Tests:** new `test_world_boulder_skip.gd` (6): the promise against the real ground and biome
on v3 1126, v4 1126, v4 7 and v4 42 at 4 km (no wrong answer, ground always under the snow line,
about half the land answered); round every pad of v4 1126 and up the heart's slopes; no promise on
v2, a kingdom or Ashgrove; `KINGDOM_FIELD_KEEP` is the most `KINGDOM_KEEP` gives a non-wood,
non-stony biome; the same boulders with and without the skip; and the skip is taken on over a
third of the boulders' land tries. Mutation check: `surely_field` with the heart's limit at 0.9
and the ceiling's slack at -30 m fails three of them. Full unit suite run locally (see PR).
Shared world code only, no server rule, protocol or save change, so no local bot test (CI runs it).

**Not done:** calling `surely_field` on every forest try with keep >= 0.16. Most of those are
woods, where it answers false after one noise or several; by the per-call costs (about 12,000
calls) it would cost about what it saves. Estimated from counts, not timed.

**Next self:** the boulders' kept tries (95 ms) are what is left; the slope's two heights and the
beach ring there are the same reads the forest pays per tree. Batch with other first-landing work.

## 2026-12-18 — forest-flora-threads

Builder run, 2026-12-18 (the 13:07 Chicago slot). Item: world backlog, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which both open owner PRs (#667, #700)
change, so they were skipped again.

**What a player feels:** a first landing on a fresh island (every new player, every wipe, and
every player once after this lands, because it rolls the island file) sets its scene about half a
second to a second sooner on a 4-core machine. Every tree, rock and flower is where it was.

**Timed first** (`tools/time_first_landing.gd`, 4.3 headless, 4-core box, seed 1126 at 3 km):
v4 roll 8.9 s + draw 0.8 s = 9.8 s; v3 7.4 + 0.6 = 8.0 s (down from 12.8 / 9.4 on 14 Dec). The
biggest steps now: CoastDress.parts 1.7 to 1.9 s (already threaded), FloraParts.spots 1.5 s,
Props.scatter 1.1 to 1.4 s, WorldSolids.all 0.5 to 0.7 s, the v4 layout 0.5 s, node_spots 0.5 s.

**What shipped**
- `TryRuns` (game/shared): a scatter's tries in batches. The rolls are drawn on the calling
  thread in the old order (every try draws all of its rolls before any look, in both loops), the
  pure looks of a batch run in jobs of 64 on `WorkerThreadPool`, each try into its own slot, then
  the caller walks the slots in order and stops where the old loop stopped. The first batch is
  1,024 tries; later ones are sized from the keep rate so far plus 10%, at most 8,192. `warm()`
  fills the lazy state the looks read first (layout, ResourceNodes and its grid, Ashgrove's
  noises, the island's coast floor via the new `WorldGen.warm_reads`), so the threads only read.
- `ForestScatter._scatter_kingdom`: the try is `_kingdom_try`, same looks, same order. Ashgrove's
  forest stays the old serial loop (small, and its frozen copies are many).
- `FloraSpots._scatter` (birches, boulders, flowers): the try is `_try`; the blockers ("flora
  doesn't stack on flora") are asked only in the ordered walk, on the calling thread, since they
  depend on the spots before. Palms and marsh are unchanged (serial).
- `TryRuns.SIDE_BY_SIDE` (static, default true) turns the threads off, for tests and timing.

**Result** (same process, interleaved, three reps; this VM's wall time swings ±30%): forest v4
1.34 to 1.95 s serial vs 0.99 to 1.03 s side by side; flora 2.1 to 3.2 s vs 1.27 to 1.48 s. In
whole-landing runs against a worktree of main: v3 Props.scatter 1.30 to 0.85 s, FloraParts.spots
1.71 to 1.12 s; v4 1.06 to 0.94 s and 1.46 to 1.29 s. So roughly 0.3 to 1 s off a landing here.

**Why not 4 times faster (the real finding).** A bench: 20,000 calls reading one FastNoiseLite
30 times each: serial 70 ms, four threads **106 ms**; reading it through a static Dictionary
(like `WorldGen._L`): 248 ms serial, **497 ms** threaded; pure maths: 394 to 87 ms. Every Variant
copy of a shared Object or Dictionary bumps its atomic reference count, and four cores fighting
over one cache line undo the threads. With each job reading its own copy of the noise, threaded
beat serial (110 to 83 ms). So the looks scale only as far as their pure maths does; CoastDress's
threads hit the same wall. Filed as the world follow-up "the threads that fight over one counter":
pass each job its own copy of the layout instead of reading `WorldGen._L`. Big, so not in this run.

**Rolls the island file once** (`forest_scatter.gd`, `flora_spots.gd`, `worldgen.gd` are in
`WorldCache`'s key, and the new `try_runs.gd` joins it). The server rolls the same forest on its
own worker threads now (MoveSolids reads `ForestScatter.scatter()` and `FloraSpots.spots()`), so a
server start is a little quicker too. No protocol, save or rule change.

**Tests:** new `test_world_try_runs.gd` (3): the forest and flora side by side equal one thread
walking every try on Ashgrove, v3 1126 1.5 km, v4 1126 2 km and v4 7 1.5 km; `each` answers in
order for 0, 1, 64, 65 and 1,000 tries; `batch` never runs past the tries left and stays in
[64, 8192]. The frozen copies of the old loops (`test_world_forest_rolls`, `test_world_flora_speed`,
`test_world_shore_probe`, `test_world_boulder_skip`) still hold spot for spot. Full unit suite:
2,617 passed. Shared world code with no rule change, so no local bot test (CI runs it).

**Next self:** the counter fight above is the lever for everything threaded (CoastDress 1.7 s too).
Measure it on one look first: `Terrain.height` with a per-job layout copy.

## 2026-12-18 — thread-calls

### Basics 3: why the worker threads barely help, measured (no game change)
Builder run, 2026-12-18 (the 17:07 Chicago slot). Item: world follow-up "the threads that fight
over one counter" (from #718). Client's Basics 3 items still need `client.gd`, which both open
owner PRs (#667, #700) change, so they were skipped again; gameplay's pack item touches
`gloam.gd`, also in #667.

**What a player feels:** nothing yet. This run found that the follow-up's plan (give each worker
job its own copy of the layout) would not have made a landing faster for players, and why, so the
next runs spend their time on the lever that does. I chose to ship the measurement and the
corrected backlog rather than a change I had just shown to be worthless.

**The measurements** (4-core box, Godot 4.3-stable; the editor binary we test with, and the 4.3
**release export template**, which can run a project folder and a `-s` script directly; I pulled
just `templates/linux_release.x86_64` out of the 1 GB `.tpz` with HTTP range reads):
- `tools/bench_thread_calls.gd`, one job vs 8 jobs on WorkerThreadPool, 800,000 steps:
  - pure maths inline: x4.0 editor, x4.3 release (scales);
  - one static GDScript call a step: x0.37 editor, x0.50 release (twice as *slow* on threads);
  - a self call on the job's own object: x0.51 / x0.52 (same);
  - a shared FastNoiseLite: x0.94 editor, **x4.1 release**; the job's own copy: x1.03 / x4.4.
- So #718's finding that one shared noise was slower on threads is the editor's debug checks on
  every Object call (ObjectDB's lock); a release build scales on a shared noise. Per-job copies
  of `WorldGen._L` and its noises: 80,000 `IslandGen.land` calls, serial 570 ms, 8 jobs on the
  shared layout 650 ms, on per-job deep copies 500 ms (editor). Not worth the plumbing.
- The real wall is in the VM: `GDScriptFunction::call` builds `stack[ADDR_STACK_CLASS] =
  Variant(script)` on every call, and a GDScript is RefCounted, so every call does an atomic
  increment and decrement on its script's count. Four cores calling into one script (and the
  looks call WorldGen, IslandGen, Terrain all the time) fight over that one cache line. 4.4-stable
  and 4.5-stable have the same line, so an engine upgrade wouldn't fix it.
- CoastDress (already threaded): threaded 1.35 s vs the same looks on one thread 1.46 s, release.
- A whole cold v4 landing (seed 1126, 3 km, `tools/time_first_landing.gd`): editor 7.8 s, release
  5.9 s; with `TryRuns.SIDE_BY_SIDE` off, 7.9 s and 6.3 s. Players see the release number.

**What didn't work / not tried:** loading a private copy of a script per job
(`ResourceLoader.CACHE_MODE_IGNORE`) would give each job its own count for calls *inside* that
script, but every call out to WorldGen or Terrain still meets the shared one, and two copies of a
class's static state is a trap. Not pursued.

**Next self:** take "fewer calls in the hottest looks": one inlined island height for the looks
(Terrain.height on an island is about ten GDScript calls), same land to the bit, timed on the
release template. Pure-maths looks scale four-fold on threads, so every call removed counts twice.

**Tests:** no game code changed (a tool and notes only), so the unit suite and bot test are as on
main; CI runs them. No changelog fragment: nothing a player sees changed.

**CI fix (2026-12-19, next run):** this PR's bot test failed on a flake outside its diff:
`client_craft_window` on bot_1 predicted "1 pine wood and 1 plant fibre" where the server said
"1 plant fibre". bot_1 is the ground-drops bot: its `c2s_place("pickup")` handed a stack back
between the window's last s2c_inventory and the press. The quiet-moment guard only heard chat
lines; it now also hears pack-changing play requests (`bot.play_sent`: c2s_place,
c2s_pack_drop, c2s_chest, c2s_build). Unit tests in `test_qa_craft_window_race.gd`.

## 2026-12-19 — ground-one-call

### Basics 3: an island height in one call (CoastDress about 1.9 s to 1.1 s)
Builder run, 2026-12-19 (the 21:07 Chicago slot). Item: world "fewer calls in the hottest looks"
(from #719), its first step, CoastDress. Client's Basics 3 items still need `client.gd`, which both
open owner PRs (#667, #700) change, so they were skipped again.

**What a player feels:** washing up on a fresh island (every player after the 7 January wipe) is
about a second shorter, and every other height read on an island (the terrain, the server's
ground checks) is a little cheaper too. Nothing on the island moves.

**What changed:**
- `IslandGen._land3` inlines what it used to call per height: `_ang` (the coast's and cliffs'
  noise, sharing one cos/sin), `WorldGen._sample` (one cell and weights for both the road and
  the river rasters), `bridge_at`, and, with `pads = true`, `WorldGen._pads`.
  `IslandGen.ground(L, x, z)` is that in one call; `WorldGen.height` uses it on islands, and
  `Terrain.height` reads `WorldGen._gen` instead of calling `is_kingdom()`. A height on an island
  went from about ten GDScript calls to four from `Terrain.height`, one from `ground`.
- `WorldGen.coast_at` walks the coast with `shape` and `_ang` inline (about 100 steps a look).
- `IslandGen._biome3` reads the coast's noise inline.
- `CoastDress.cross_section` and its `put` read `IslandGen.ground` and `IslandGen.biome_for`
  straight from the layout.

**Bit for bit:** two traps. `bridge_at` returns a `Vector2`, so its deck and weight are rounded
to float32; the inline version goes through a `Vector2` too (a mutation check with the deck
off by 1 mm failed 230 spots, so the test sees bridges). `_sample`'s `dim - 1.001` and the
`get_noise_2d` arguments convert the same way inline. New `test_world_ground_calls` holds
`Terrain.height` and `IslandGen.ground` to a frozen copy of the old chain (old `_land3` +
`_pads`) on v4 seeds 1126 (3 km) and 7 (1.5 km), v3 1126 and v2 seed 5, at 20,000 random spots
plus rings round every pad and along and beside every bridge, and `coast_at` to its frozen walk
at 720 bearings; `test_world_land_speed`, `test_world_coast_speed` and
`test_world_biome_speed` still hold their frozen copies.

**Timings** (this 4-core box, editor binary, noisy: other runs' numbers swung 20%):
- `CoastDress.generate` (threaded, v4 1126 3 km): about 1.7 s before, 1.1 s after.
- Serial: `coast_at` for all 2,261 looks 377 ms to 135 ms; `cross_section` 1,496 to 1,102 ms;
  80,000 `Terrain.height` about 1,250 to 770 ms.
- Whole cold landing, `tools/time_first_landing.gd`: v4 9.5 s to 8.5 s (CoastDress 1,969 to
  1,192 ms), v3 7.0 s to 6.2 s (1,832 to 968 ms). On the release template it should be about
  a quarter lower again (#719's 7.8 vs 5.9 s); not re-measured this run.

**The island file rolls once.** `island_gen.gd`, `worldgen.gd` and `coast_dress.gd` are in
the island file's key (`WorldCache.sources`), so each player's first landing after this update
is a cold one, as after every change to a roll. The parked grass-fill items ("ride along with a
change that rolls the island anyway") could have ridden here; I kept this PR to one item.

**Next self:** the forest and the flora now lead the roll (`Props.scatter` ~0.9 s,
`FloraParts.spots` ~1.1 s on v4): point their height and biome reads at `IslandGen.ground` /
`IslandGen.biome_for` the same way and count what else they call per try. The cross-section
still walks 120 m of sea per look; a proved bound could skip most of that (backlog note).

## 2026-12-20 — forest-flora-calls

### Basics 3: fewer calls in the forest's and flora's looks
Builder run, 2026-12-20 (the 07:07 Chicago slot). Item: world "fewer calls in the forest's and
flora's looks" (follow-up from #725). Client's Basics 3 items still need `client.gd`, which the
owner's open #667 and #700 change, so they were skipped again; no owner branch touches the
scatters.

**What a player feels:** a fresh island (every player's after the 7 January wipe) lands a little
sooner. Honestly small: the forest gets about 0.1 to 0.3 s quicker, the flora within the noise.

**What changed:**
- `ForestScatter._island_try`: `_kingdom_try` written for islands. It reads `WorldGen._L` through
  `IslandGen.ground`, `biome_for`, `shape` (the open sea), `wood_or_field` and `surely_field`
  straight, samples the road raster inline (`WorldGen._sample`), takes `near_sand_at`'s two quick
  outs inline (only `_sand_within` is still called) and asks `ResourceNodes.any_near`.
  `_kingdom_try` stays for v1 kingdoms.
- `FloraSpots._island_try(mode, mask)`: `_try` for the three kingdom scatters on islands
  (birch, boulder, flowers), with each kind's `spot`, `ground` and `fits` callables written out
  (the birch's eight shore probes read `IslandGen.surely_dry` / `ground` straight). `_try` and its
  callables stay for Ashgrove and v1 kingdoms.
- `FloraSpots._place_marsh` (v3+ islands only, serial) checks `marsh_at`'s fen gate inline per
  cell and reads `IslandGen.marsh_at` / `ground` and `any_near`.
- `ResourceNodes.any_near(pos, r)`: `not near(pos, r).is_empty()` without `all()`'s config
  compare (which builds a Dictionary per call), the list or the sort; about half `near`'s cost.

**Bit for bit:** `test_world_forest_flora_calls` holds each island try to the general one,
try for try (`var_to_bytes` equal) on v4 1126 3 km, v4 7, v3 5 and v2 1126, `any_near` to `near`
at 20,000 points (half of them by a node), and the marsh walk to a frozen copy of the old one on
v4 and v3. Mutations (road clear +0.05, birch probe -0.3 m, flowers' slope 0.49) fail it. The
older whole-scatter tests (`test_world_props_speed`, `test_world_flora_speed`) still pass. A
`str()` fingerprint of `Props.scatter()` and `FloraParts.spots()` on five worlds was unchanged.

**Timings** (this 4-core box, editor binary, noisy: the same run swings 15%):
- Serial, 40,000 tries on v4 1126: forest 1.80 s to 1.35-1.65 s; boulders 1.30 to 1.17 s;
  flowers 0.47 to 0.38 s; birches 1.33 vs 1.50 s (noise; v3 1.49 to 1.27 s).
- Threaded, inside `generate()` on v4 1126: birches about 0.33 s, boulders 0.09 s, flowers 0.22 s,
  palms 0.08 s, marsh 0.31 to 0.26 s.
- `tools/time_first_landing.gd` GV=4, two runs each: `Props.scatter` 962/790 ms before, 676/661
  ms after; `FloraParts.spots` 865/979 before, 887/776 after. Whole landings 7.1-8.6 s either way
  (the noise is bigger than the gain).

**Why it's small:** with the calls round it gone, `IslandGen.ground` itself (`_land3`, about
16 µs a read here) is most of what a kept spot pays, three reads each (the spot and its slope),
and `biome_for` another 7.5 µs. The next lever is inside `_land3` (backlog note), or a bound that
skips the birches' inland tries (the birch scatter always runs all 12,740 tries on v4 1126: it
wants 637 and finds 133).

**The island file does not roll:** none of the changed files are in `WorldCache.sources`' key
(spots are unchanged anyway).

**No bot behaviour:** nothing a player does changed, only how fast the same island is rolled;
the bot test's island phases roll it as before.

## 2026-12-20 — birch-tries

# world: the birches' tries, measured and dropped (2026-12-20, builder run, no code)

Backlog follow-up "The birches' tries" (from ws/builder/forest-flora-calls) asked for a proved
bound that skips the birch scatter's inland tries before the ground read. Tried the obvious
one in `FloraSpots._island_try`: `IslandGen.surely_dry(L, x, z, KINGDOM_WATER + 5.0)` before
`IslandGen.ground`, which is safe (true means the ground is over the birch band, which the read
would turn down) and moved no birch (same tries, `var_to_bytes` equal).

It made the birch tries **slower**, 12,000 tries serial on the editor binary:

| island | without | with | tries it skipped |
|---|---|---|---|
| v4 1126, 3 km | 476 / 521 ms | 496 / 534 ms | 1935 (16%) |
| v4 7, 1.5 km | 441 / 441 ms | 459 / 462 ms | 1713 (14%) |
| v4 42, 2 km | 388 / 382 ms | 404 / 402 ms | 1468 (12%) |

`surely_dry` gives up (false) within 40 m of a river and near every lake, and its swell and
detail floor sits far under the real ground, so it proves "over 5 m" on only one try in seven,
while it costs most of a ground read on the rest. Not shipped.

Note to next self: a birch skip only pays if it costs a fraction of `ground`. The candidates are
a precomputed raster (a coarse "lowest ground in this cell" grid built once per layout, like
`river_d`), or a looser floor that ignores rivers and lakes where the birch only cares about
*above* the band (rivers and lakes pull the land *down*, which is what `surely_dry` guards
against; for an upper bound we'd need the opposite, a ceiling, which `_land3`'s hills and crags
make loose). A cell grid is the one worth trying, and only if the first landing still waits on
`FloraParts.spots`.

## 2026-12-20 — ground-cost

### Basics 3: the ground's own cost
Builder run, 2026-12-20 (the 10:07 Chicago slot). Item: world follow-up "the ground's own cost"
from ws/builder/forest-flora-calls (#727). Client's Basics 3 items still need `client.gd`, which
the owner's open #667 and #700 change; gameplay's top items need `server.gd` (#667). Nothing the
owner has open touches `island_gen.gd`.

**What a player feels:** a fresh island (every player's after the 7 January wipe) is ready
sooner: the cold v4 landing here went from about 7.6-7.9 s to 6.7-7.1 s.

**Profile first (v4 1126 3 km, 40,000 random spots, editor binary):** `IslandGen.ground` was
9.3 µs a read, but its eleven noise reads together are only about 1.2 µs (0.06 to 0.13 µs each,
native). The rest is GDScript. By section: the prelude (angle, coast, bays, shape) 1.2 µs, the
raster cell 0.6, detail to hills 1.8, the marsh 1.2, the coast sums 0.6, the lakes loop 0.7,
the river 0.6, the bridges loop 1.5 (four bridges, read everywhere), the pads 1.5.

**What changed (`_land3` only):** each skip gives the very value the full sum gives, because
the skipped term's weight is exactly 0 there and lerping by 0 or adding a 0 leaves h alone:
- the ridge noise and crags only where `mount > 0` (about 63% of the land is past the heart);
- the hills noise only where `smoothstep(0.10, 0.30, inl) > 0` and `mount < 1`;
- `marsh_weight` inline (same sums, same order) and only for `0.07 < inl < 0.62`, `mount < 1`,
  so the fen noise is not read outside that band. The river sample is read once for the marsh,
  the banks and the bridges. `marsh_weight` itself is unchanged (frozen tests call it);
- the cliff noise, beach, dunes and sea only for `shape >= COAST_FROM` (0.925; the beach starts
  at 0.93, the dune ridge at 0.929, the sea at 0.995);
- the bridges loop only where the river raster says under `BRIDGE_RIVER` (100 m). The bound is
  proved in its comment (a bridge's wet start is under 6.5 m, a bridge reaches at most 60.8 m
  from it, the bilinear sample of a capped distance moves at most sqrt(2) m a metre: 92.5 m) and
  checked: on five islands no bridge spot is past 50 m;
- a pad cell with no pad returns at once, without making an empty list.

**Bit for bit:** `test_world_ground_cost` holds `IslandGen.ground` to a frozen copy of the old
one with `var_to_bytes` on v4 1126 3 km, v4 7 1.5 km, v4 42 2 km, v3 1126 and v3 5: 20,000
random spots, round every pad, and spots walked out to each skip's edge. Mutations (COAST_FROM
0.94, BRIDGE_RIVER 4, the marsh band from 0.08, the hills from 0.01) all fail it.
`test_world_ground_calls` and `test_world_land_speed` still pass. One theoretical gap: where h is
exactly -0.0 before a 0-weight lerp the old sum gave +0.0; equal as numbers, never seen.

**Timings** (this 4-core box, editor binary, noisy):
- `ground` 9.3-9.4 µs to 7.2-7.4 µs a read (random spots, a third of them at sea).
- `tools/time_first_landing.gd` GV=4, two runs each: node_spots 540 to 462 ms, BeachGen 111 to
  79 ms, Props.scatter 724/753 to 675/653 ms, FloraParts.spots 910/934 to 856/817 ms,
  CoastDress.parts 1136/1177 to 883/823 ms; the whole landing 7600/7875 to 7146/6662 ms.

**The island file rolls once:** `island_gen.gd` is in `WorldCache.sources`' key, so a player's
saved island is rolled again once after this update (as it already was by #727, whose note said
otherwise: `forest_scatter.gd`, `flora_spots.gd` and `resource_nodes.gd` are in the key too, see
`WorldCache.sources()`). The rolled data is unchanged.

**No bot behaviour:** nothing a player does changed, only how fast the same island is rolled.

**Next:** the lakes loop and the pad lookup are the biggest non-noise pieces left; both want a
per-layout bound, which means a key in the layout file (backlog note). After that the prelude
(angle, coast noise, shape) is the floor every read pays.

## 2026-12-20 — ruin-columns

### Basics 3: time the landing again, then the ruins' camera columns
Builder run, 2026-12-20 (the 21:07 Chicago slot). Item: world's top, "Basics 3, a first
landing under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667
and #700 change; nothing the owner has open touches `world_solids.gd` or the timer.

**What a player feels:** honestly little: a fresh island lands about 60 ms sooner. The useful
part of this run is the measurement: the timer now quotes what players wait.

**The timer (`tools/time_first_landing.gd`):**
- Its first line says which binary ran (`OS.has_feature("editor")` / `"template_release"`), and
  its header says how to run the release template on a project folder, as the integrator asked
  (from #719).
- It now follows `WorldCache.roll()` step for step. It had skipped `RoadDressing.world_plan`,
  `RuinKit.world_plan`, `BeachProps.world_plan` and `TerrainStream.world_plan`, so their cost
  showed up hidden inside `WorldSolids.all` (RuinKit's parts, 200 ms) and the draw's
  `TerrainStream.make`. Totals are the same work, now in the right lines.
- Getting the template without the 1 GB tpz: the tpz is a zip, so a 40-line Python reader with
  HTTP range requests pulls just `templates/linux_release.x86_64` (66 MB) in a minute.

**Where a cold v4 1126 3 km landing stands** (4-core box, both noisy, a first run after a fresh
import is about 30% slower and was thrown away):
- Release template: roll about 4.85 s, landing about 5.2 s.
- Editor binary: roll about 5.5 to 6.0 s, landing 6.1 to 6.6 s.
- The biggest steps left (editor): FloraParts.spots about 0.7 s, CoastDress.parts 0.55 to 0.58,
  layout 0.56, node_spots 0.47 to 0.53, Props.scatter 0.44 to 0.50, WorldSolids.all 0.42,
  NodeParts.world_layout 0.37 to 0.40, RoadRuts.world_plan 0.38, FieldWalls.world_plan 0.32,
  MoveSolids.ensure 0.31, RuinKit.world_plan 0.24. No single step is over 15% of the whole any
  more: 3 s needs many small cuts or moving whole steps onto threads/behind the login screen.

**What changed (`WorldSolids.box_columns`):** inside `WorldSolids.all`, with RuinKit's parts
paid for by its own plan, the ruins' and beaches' `part_solid` was the biggest piece: about
15,000 parts cut into about 49,500 columns, 137 ms in the old loop (editor). The eight-corner
loop is written out: corner c is `lo` plus its set edges in the old order (a term times 0.0
adds nothing, so `((lo + dx) + dy) + dz` is what the loop summed), the cell steps and the half
diagonal are hoisted out of the inner loop, the list is sized once. 72 ms now. Release template:
`WorldSolids.all` about 400 to 340 ms.

**Bit for bit:** `test_world_solid_columns` holds `box_columns` to a frozen copy of the old one
with `var_to_bytes` on every landmark part of v4 1126 3 km and v3 5 2 km and on 3,000 random
boxes (upright, tipped, flat, identity). Mutation: `p6 := p4 + dy` (the same corner, summed in
another order) fails both, so the test sees float order, not just geometry. One theoretical gap:
where a sum was exactly -0.0 the old `+ 0.0` made it +0.0; never seen in the comparisons.

**The island file:** `world_solids.gd` is under `SOLIDS_ROOTS`, so a saved island's solids are
built again once after this update (WorldCache.warm's `solids_old` path, about 0.4 s); the
solids come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same solids are made.

**Next:** see the timing list above. The cheapest lever left inside `WorldSolids` is the
scatter's `solid_of`/`_column` (backlog note). Bigger: `CoastDress.parts` and `FloraParts.spots`.

## 2026-12-21 — ruts-calls

### Basics 3: the roads' ruts and verges, fewer ground reads
Builder run, 2026-12-21 (the 07:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `road_ruts.gd`.

**What a player feels:** a fresh island lands about 50 to 60 ms sooner. Small; the ruts were one
of the steps the timer listed at about 0.38 s with nothing done to them yet.

**Tried first and dropped: the ruts on the worker threads.** I split both loops into rolls on the
calling thread (in the old order) and jobs whose ground reads ran through `TryRuns.each`, joined
back in order. Bit for bit the same strips, but no quicker at all on this 4-core box (310 to 330 ms
either way, several runs). It agrees with #719's finding: a GDScript call costs about twice as much
on a worker thread, and a strip is almost nothing but calls. Not shipped.

**What shipped (`RoadRuts._strip`):** `_strip` now takes the heights at its two ends instead of
reading them. When a strip bends and splits, its halves get the end heights and the middle height
already read (they used to read them again: two of a split's three reads were repeats). A verge
patch's middle is its centre, whose height the patch already read for its colour; it is taken
when `(q0 + q1) * 0.5 == mid` exactly (float32 halving can miss by a bit, then it reads as
before). Every height is `IslandGen.ground(WorldGen._L, ...)`, the one call `WorldGen.height`
makes on an island (ruts only exist on islands), so one call a height instead of two.

**Numbers** (editor binary, v4 1126 3 km, best of 10 in one process, two runs each, this noisy
box): ruts 92-96 ms to 86-100 ms (no change: ruts rarely split, three reads each are all new);
verges 197-205 ms to 143-167 ms. `RoadRuts.world_plan` 305-370 ms to 242-272 ms over four runs.

**Bit for bit:** `test_world_ruts_calls` holds `ruts()` and `verges()` to a frozen copy of the old
loops with `var_to_bytes` on v4 1126 3 km and v3 5 2 km (about 5,000 of each on the big island).
Mutation: the joined strips reversed (while threaded) failed it.

**Where the verges' time goes now:** with the colour replaced by a constant, verges take about
90 ms, so `verge_colour` (`Palette.ground_at`) is 55 to 75 ms of it. `palette.gd` is in the island
file's key, so that cut rides along with a change that rolls the island anyway (backlog note).

**The island file:** `road_ruts.gd` is reached from `SOLIDS_ROOTS`, so a saved island's solids and
chunk plans are built again once after this update (about 0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same strips are laid.

**Next:** the timer's list (devlog 2026-12-20): `FloraParts.spots`, `CoastDress.parts`, the
layout, `node_spots`, `Props.scatter`. `FieldRuns.make` (about 0.24 s of `FieldWalls.world_plan`,
walking every field edge) has had nothing done to it yet and is worth a profile.

## 2026-12-21 — field-runs-reads

### Basics 3: the field walls' runs, fewer reads
Builder run, 2026-12-21 (the 10:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `field_runs.gd`. Picked `FieldRuns.make` because the
last note named it (about 0.24 s of `FieldWalls.world_plan`, nothing done to it yet).

**What a player feels:** a fresh v4 island lands about 0.1 to 0.2 s sooner (editor binary, this
noisy 4-core box). The server's first feeding-ground lookup (`Gloam.feeding_grounds`) gets the
same cut, and on Ashgrove and v2/v3 worlds it no longer walks the fields at all.

**Where the time went** (editor, v4 1126 3 km): one look along a field edge read the ground three
times (`_ground_ok`'s own `WorldGen.height`, `biome_at`'s, and the loop's `last_h` for the next
look's slope), at about 9 to 11 µs each. Worse, every look that passed the other checks measured
all 123 ruin sites, about 53 µs a look, more than everything else together.

**What shipped (`FieldRuns.make`, `_cut`, `_ground_ok`):**
- One `IslandGen.ground(WorldGen._L, ...)` a look (what `WorldGen.height` calls on an island),
  handed to the slope, the water line and `IslandGen.biome_for`. The look at t = 0 stands exactly
  on corner `a` (`a + dir * 0.0`), so it takes the corner's height.
- A corner's height is read once into a dictionary; up to four edges look at each corner.
- Each edge keeps only the sites whose keep-clear ring comes within a metre of the segment
  (`Geometry2D.get_closest_point_to_segment`); a look lies on the segment to within float noise,
  so a dropped site can never turn a look down. The kept ones run the exact old test.
- The checks are pure, so their order changes no answer: the spawn ring, road and river (about
  2 µs each) now go before the biome.
- `make()` returns `[]` where `enabled()` is false. Its only other reader, Gloam, passes it to
  `CountrySpots.spots_of`, which returns `[]` under the very same condition.

**Numbers** (editor, best of 4 in one process, old copy loaded beside the new): 1126 3 km 300-350
ms to 126-160 ms; seed 7 2 km 86-130 to 46-65; seed 42 1.5 km 59-63 to 31-34. The first cut (one
read a look plus the corner cache, no site filter) alone was only about 20% off; the site loop was
the real cost.

**Bit for bit:** `test_world_field_runs_reads` holds `make()` to a frozen copy of the old walk with
`var_to_bytes` on three v4 islands (1126 3 km, 7 2 km, 42 1.5 km; 327, 167 and 84 runs).
Mutation: shrinking the site filter's slack to -3 m fails all three.

**The island file:** `field_runs.gd` is reached from `SOLIDS_ROOTS` (through `FieldWalls`), not
the rolls' `ROOTS`, so a saved island's solids and chunk plans are built again once after this
update (about 0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same walls are found.

**Next:** the timer's list (devlog 2026-12-20): `FloraParts.spots`, `CoastDress.parts`, the
layout, `node_spots`, `Props.scatter`. Worth a look for the same pattern: any other pass that
loops over all of `WorldGen.ruin_sites()` per look (`CountrySpots._ok` does, per candidate spot).

## 2026-12-21 — country-spots-calls

### Basics 3: v4's country spots, fewer calls
Builder run, 2026-12-21 (the 13:07 Chicago slot). Item: world's top, "Basics 3, a first landing
under 3 s". Client's Basics 3 items still need `client.gd`, which the owner's open #667 and #700
change; nothing the owner has open touches `country_spots.gd` (#667 touches `gloam.gd`, which
calls `CountrySpots.spots_of`, but not this file). Picked it because the last note named it:
`CountrySpots._ok` measured every ruin site and every field wall run for each candidate spot.

**What a player feels:** a fresh v4 island lands about 70 ms sooner (editor binary). Small, but
one of the steps the timer lists with nothing done to it yet. The server's feeding-ground lookup
(`Gloam.feeding_grounds`) shares the code and gets a little quicker too (19 to 16 ms).

**Where the time went** (editor, v4 1126 3 km, this run's landing timer: `CountryDressing.world_plan`
154 ms of a 5.9 s editor landing): `CountrySpots.make` was about 110 ms of it. Every kept spot that
passed the spawn check measured all 123 sites and then all 327 wall runs (`_seg_dist` each), and
read the ground twice in calls through WorldGen (its own height, then `biome_at`'s and `_ok`'s).

**What shipped (`CountrySpots.make`, `_near_lists`, `_ok_at`):**
- Before the walk, every site's and wall run's keep-clear box (grown by `MAX_REACH` 9 m, the stone
  circle, plus a metre and a cell of slack) is listed on each cell of make()'s own 66 m grid. A
  spot is drawn inside its cell, so a site or wall left off the cell's list is farther than any
  kind's reach and could never turn it down. `test_the_near_lists_cover_every_kind` holds
  `MAX_REACH` to the widest `REACH`.
- One `IslandGen.ground(WorldGen._L, ...)` a look (spots only exist on v4 islands), handed to
  `IslandGen.biome_for` and the node check; the six dry-land reads call IslandGen directly.
- `ResourceNodes.any_near` instead of building and sorting `near()`'s list (make() calls
  `ResourceNodes.all()` first, since `any_near` doesn't).
- `_ok` became `_ok_at` (nothing outside the file called it).

**Numbers** (editor, three calls in one process, all within 1 ms of each other): 1126 3 km
109-111 ms to 41 ms; seed 7 2 km 33.6 to 17.4 ms.

**Bit for bit:** `test_world_country_spots_calls` holds `make()` and `spots_of("feeding_ground")`
to a frozen copy of the old walk with `var_to_bytes` on three v4 islands (1126 3 km, 7 2 km,
42 1.5 km). Mutation: dropping the walls' lists changes 1126 from 448 to 471 spots. Shrinking the
lists' slack to minus 6 m changed nothing on 1126, which says how much room the slack has, not
that it is loose.

**Unit run:** 2661 passed. One earlier full run had a timing flake in
`test_world_shore_probe` ("birches grow quicker", 298 against 270 ms on this busy box); nothing
here touches the birches, and it passed on the next run.

**The island file:** `country_spots.gd` is reached through `CountryDressing` from the solids'
roots, so a saved island's solids and chunk plans are built again once after this update (about
0.4 s); they come out the same.

**No bot behaviour:** nothing a player does changed, only how fast the same spots are found.

**Next:** the timer's list: `FloraParts.spots`, `CoastDress.parts`, the layout, `node_spots`,
`Props.scatter` (this run's editor timings: 862, 893, 465, 388, 747 ms, a noisy first pass).

## 2026-12-21 — island-node-trees

### The island drew every tree on it, every frame (ws/builder/island-node-trees)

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

## 2026-12-21 — far-ground-pieces

### The island's ground in 128 m pieces (ws/builder/far-ground-pieces)

**Picked** the draw call half of "v4 ready to freeze": it has a date (the 7 January wipe), and the
owner's open PRs hold `client.gd`, `server.gd` and `gloam.gd`, which most other top items need.

**Built.** `TerrainStream` still builds, streams and drops 64 m chunks. Once all of a 2 x 2 block's
chunks stand, `join_blocks` swaps them for one mesh holding the same triangles, one block a frame.
A joined block is dropped when all of it is past `DROP`. Ashgrove (built whole) is not joined, so
CI's render baseline doesn't move.

The gatherable trees' pieces went from 512 m to 384 m (`NodeProps.ISLAND_CHUNK_SIZES`). Bigger
ground pieces cull less finely, 15k to 40k more triangles a view, and that took seed 2026's charcoal camp
from about 592k to 621k, over the 600k ceiling. The smaller tree pieces give back more than that.

| Seed, view | Before | Ground only | Ground and trees |
|---|---|---|---|
| 7, woodcutter's hut, night (most calls) | 408 calls, 421k | 311 calls, 428k | 297 calls, 296k |
| 2026, charcoal camp, night (most triangles) | 310 calls, 592k | 249 calls, 617k | 246 calls, 479k |
| 1126, landing 0, noon | 346 calls, 397k | 282 calls, 424k | 290 calls, 376k |
| 1126, quarry, night | 301 calls, 508k | 240 calls, 532k | 245 calls, 453k |

The final sizes were measured on 9 views at noon and night (seeds 7, 1126, 2026): worst 297 calls
and 479k. With the ground alone, 144 sampled frames on seeds 7, 42, 2026 and 31337 had a worst of
290 calls; the final sizes were not rerun over all of those.

**Tried:** 256 m ground pieces: 14 fewer calls at the median, 4 at the worst view, up to 41k more
triangles. 256 m tree pieces: fewer triangles still, but about 20 more calls, four of the 18
frames back over 300.

**Notes to next self**
- `island_budget.gd` used to fill the ground only to 600 m, where the game goes to 680 m. It now
  fills like the game (`TerrainStream.fill`), so the "before" column is slightly kind and its
  shots had gaps on the horizon that players never saw.
- A join costs about 0.3 to 0.5 ms on the main thread (editor binary, software GL).
- Your own figure (about 29k triangles, plus its draw calls), walkers and UI are not in these counts, so 297 has no room to spare.
- `test_world_shore_probe::test_surely_above_is_never_wrong` fails on `main` too when its file runs alone, and passes in the whole suite: it leans on state an earlier test leaves behind. Filed for qa.
- The node plan's script changed, so the first landing after the update rolls the island once more.
- Counts come from software GL; frame time on a real GPU was not measured.
- Unjoined chunks keep their arrays in memory until their block is whole, then let them go.

## 2026-12-22 — file-after-landing

### The island file is written after you land (ws/builder/world-file-after-landing)

**Picked** "v4 ready to freeze, the landing times" (dated, 7 January), then the biggest whole step
that could move off a first landing's wait without touching `client.gd` (both of the owner's open
PRs change it).

**Cold first landings, five seeds** (v4, 3 km, release template, one at a time on an idle 4-core
box, before this change and without the file's save, which the tool did not time):

| Seed | Roll | Draw | Landing |
|---|---|---|---|
| 1126 | 4.42 s | 0.30 s | 4.72 s |
| 7 | 4.58 s | 0.31 s | 4.89 s |
| 42 | 5.18 s | 0.43 s | 5.62 s |
| 2026 | 5.17 s | 0.30 s | 5.47 s |
| 31337 | 4.82 s | 0.41 s | 5.22 s |

No seed is far slower than 1126 (42 is worst, 19%). One run each, and 1126's own roll varied from
3.9 to 5.5 s over later runs, so the order of the seeds means little.

**Render budget, five seeds at the final piece sizes** (`island_budget.gd`, every view, noon and
night, 674 frames): triangles at most 498k, all under 600k. Draw calls are **not** all under 300, as
#735's nine views suggested. Four frames are over: seed 2026 lone grave noon 313, seed 1126 ford
night 311 and noon 303, tannery noon 302. Worst elsewhere: 7 297, 31337 293, 42 288.

**Found:** `WorldCache.warm()` saved the island file before letting you ashore, about 0.35 to 0.8 s
of a first landing that `time_first_landing.gd` never timed. Packing the node layout alone was
about 0.18 s.

**Built:** `warm()` calls `save_later()`: a byte copy of most pieces is taken at once, and a
low-priority thread packs the three slowest (coast, node layout, ranked flowers), compresses and
writes. Those three are held by reference; nothing writes to a plain roll after it is laid out. If
that ever changes, copy them first. `finish_save()` waits for the thread before the next save or
read and when the window closes (checked: quitting on the frame after `warm()` keeps the file).

**Measured** (seed 1126, release template, baked id, three pairs, alternating): save plus draw 798,
970, 640 ms before; 493, 533, 480 ms after. About 0.3 s at the median. The file is identical, byte
for byte. The thread ran about 0.17 s past the end of the draw.

**Notes to next self**
- About 0.33 s of the save is still on the wait. About 0.22 s of that is `MoveSolids.world_plan`,
  most of which `MoveSolids.ensure` would work out anyway (it drops from about 0.2 s to 0.03 s
  after it). `WorldSolids.packed` is 0.05 to 0.09 s: it reads statics, so it needs a pure `pack` first.
- `WorldCache` is not in the island file's key: nobody's island is rolled again for this.
- `time_first_landing.gd` now has a `WorldCache.save_later` line, less the source hash a release
  reads baked. Its landing total is not comparable with the table above, which lacks the save.
- The unit runner has no main loop (`Engine.get_main_loop()` is null in `_init`), so the test emits
  the closing signal on a plain node.

## 2026-12-22 — draw-call-room

### The island's forest and flora in bigger pieces (ws/builder/draw-call-room)

**Picked** "Room for you and the dead in the island's draw calls": four views were over 300, two of
them on the live seed, and the owner's open PRs hold `client.gd`, `server.gd` and `gloam.gd`, which
most other top items need.

**Built.** `Chunks.ISLAND_CHUNK_SIZES`, used by `size_of` on an island only: the forest's trees 128 to
160 m, birches 128 to 256 m, rocks, moss and reeds 64 to 128 m. Ashgrove, and so CI's render
baseline, keeps its sizes. Drawing only: v4's land, props and nodes are the same.

**Measured** (`island_budget.gd`, software GL, Medium, scenery only):

| Seed, view | Before | After |
|---|---|---|
| 1126 ford, night | 313 calls, 462k | 271 calls, 461k |
| 1126 tannery, noon | 297 calls, 424k | 283 calls, 445k |
| 1126 watchtower, night | 268 calls, 500k | 255 calls, 554k |
| 2026 lone grave, noon | 313 calls, 398k (grass not full) | 280 calls, 440k |
| 7 woodcutter's hut, night | 297 calls, 313k | 282 calls, 323k |

Every view on seeds 1126, 7, 42, 2026 and 31337, noon and night, 674 frames at the final sizes:
worst 284 calls (2026 windmill, night), worst 554k triangles (1126 watchtower, night).

**Found:** `island_budget.gd` counted a meadow that was still filling. `Grass` builds a few ms of
cells a frame, and after a jump across the island five frames were not enough: up to 26k triangles
short on every view but the first. It now fills in one frame. Triangle counts in older notes are
that much too kind; their draw calls are right.

**Tried**
- Trees at 192 m: no fewer calls than 160 m and up to 37k more triangles. 256 m: up to 73k more than 192 m.
- Trees left at 128 m, only the small layers bigger: 295 at the ford and the lone grave.
- The gatherable trees at 320 m: fewer triangles on 1126, but 302 calls at seed 7's hut (with the
  forest at 192 m). 256 m: 10 to 20 more calls on 1126. Left at 384 m.

**Notes to next self**
- It is a trade: up to about 55k more triangles on a view for 13 to 42 fewer calls. Both have room now.
- On every preset the bigger pieces' padding draws the forest about 23 m farther, the birches about 90 m.
- `--parts=Flora` hides one part's own layers in turn.
- `chunks.gd` changed, so the first landing after the update rolls the island once more.
- Frame time on a real GPU was not measured.
