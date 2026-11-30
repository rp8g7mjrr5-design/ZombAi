# Base building plan (owner-approved, 2026-11-29)

The owner asked to "start thinking about base building" and approved this plan ("I like it",
2026-11-29). It fills in `docs/vision.md` "Surviving, building, getting stronger" and roadmap
Phase 3; where the two differ in detail, this file is the newer word. The full write-up is the
Claude Doc "ZombAi base building plan".

## The six decisions (owner-approved)
1. **Grid for structure, free for props.** Foundations, walls, doorways, doors, floors and roofs
   snap to a 3 m grid set by the first foundation (its position and turn are free). Chests,
   benches and fires stay free placement, as today.
2. **Where you can build:** milestone 1, within 20 m of your own workbench. Milestone 2 replaces
   that with the claim marker (vision, "Claimed land").
3. **How the Zombai get in:** they push straight at their target and bash whatever piece is in
   the way (doors and timber first). No full pathfinding.
4. **Decay:** no upkeep. A claim whose whole faction stays away 14 real days crumbles.
5. **Size cap:** 400 pieces per claim to start; raised only when the render budget and the load
   test prove more.
6. **Wipes clear bases** (the old world is archived, as the vision says).

## Two gaps to close first
- **Nothing blocks movement.** `Movement.step` only follows the terrain; `WorldSolids` is for
  the camera. Pieces (and then ruin walls) need server-side movement solids for players and
  walkers, built from the same parts the client draws.
- **Placed things are saved on characters** (`characters.bench`, migration 0009) and only come
  back when their owner logs in. A base needs an add-only world table (world id, faction id,
  kind, tier, grid cell, turn, hit points), with the same shape in `JsonStore` for worlds hosted
  on a player's machine, loaded at server start whoever is online. Benches move into it; the
  old column stays untouched for old saves.

## Pieces and tiers
Build mode opens while you hold a **hammer** (hand recipe: 2 ash wood, 1 stone, 2 plant fibre).
Each piece's cost comes straight from the pack as it goes down; there are no piece items.

| Piece | Timber cost | For |
| --- | --- | --- |
| Foundation | 4 pine, 2 stone | Levels a slope with legs |
| Wall | 4 pine | Shelter; the line the Zombai hit |
| Doorway | 3 pine | A wall with an opening |
| Door | 2 ash, 2 plant fibre | Opens for the owner's faction only |
| Floor and roof | 3 pine | Flat lid or a second storey |
| Sloped roof | 3 pine, 2 plant fibre | Reads as a home from far off |
| Chest (free placement) | 4 ash | 20 slots, owner's faction only |

| Tier | Made from | Hit points | Broken by |
| --- | --- | --- | --- |
| Timber | Pine and ash | 400 | A walker in about 40 s |
| Stone | Stone plus the timber piece | 1,500 | Brutes only; walkers never |
| Iron-bound | Iron and fittings from ruins (Phase 4) | 3,000 | Siege-type Zombai only |

Upgrade and repair in place with the hammer (a repair costs half a piece). Taking a piece down
refunds it all in its first 60 s, half after. All numbers are starting values in one data file.

## Placement on hills
- A foundation sits level at the highest ground under it; timber legs (stone footings at the
  stone tier) reach down to the terrain, up to 2.5 m. Past that: "Too steep here."
- A neighbouring foundation sits at the same level or 1 m up or down, so bases terrace up the
  pine hills.
- Not on water or marsh, a resource node, a king's road or a ruin's pad. A red ghost always
  gives one short reason, like the bench's.
- Support, not physics: every piece must reach a foundation through other pieces; two storeys
  at most to start. Break what holds something up and what hangs falls.

## Pressure
- Each hammer blow is a noise (`Gloam.noise`), so building draws walkers.
- A walker blocked by a piece beats on it, with a visible shake, splinters and a crack sound.
- Lit fires keep walkers off (`Gloam.FIRE_KEEPAWAY`), so a fire inside a hut defends it.
- A roof over you and a fire inside speed warmth and rest recovery.
- Only while an owner is online (vision). PvP raiding stays a server rule, off by default, and
  uses the same piece hit points.

## Milestones
**1. "A roof over your head" (roadmap Week 03).** Done when a bot builds a timber hut on a
slope, a walker breaks a wall, the hut is still there after a server restart, and a walled hut
fits the render budget. Small PRs, in order:
1. Server movement collision against placed pieces, for players and walkers.
2. The world structures table and `JsonStore` shape, loaded at boot, benches moved in.
3. The hammer and build mode: ghost, grid snap, legs on slopes, the six timber pieces, chunked
   wire sync (pieces near you, then changes only), merged meshes per chunk.
4. Doors that open for the owner, chests, taking pieces down.
5. Walkers bash pieces in their way; hit points, repair, the breaking-wall look.
6. Bot test: build on a hill, a walker breach, restart, reconnect; render budget check.

**2. "Stake your land" (Week 04).** The claim marker and protection, the stone tier, the
palisade, then threat and night rounds at your walls.

**3. "Hold the walls" (Phase 3 close, Phase 4).** The Tolling, barricades, braziers, the bell,
the ember hearth; then iron-bound pieces, a gatehouse and arrow slits from ruin loot.

*Fun:* the hut is a two-minute loop that pays (a roof, a door, a fire inside), it turns the
night from something you run from into something you hold, and the first walker hammering on
your door is the moment worth clipping.
