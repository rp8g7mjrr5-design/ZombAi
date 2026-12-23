class_name IslandGen
## Generator v2: the island (owner, 2026-11-26: "Lets do an island", 3 km, wash up on a
## random beach with nothing, every place rolls random so it never looks the same).
##
## WorldGen owns the config and the public API; for `gen_version` 2 it hands the layout and
## the land to this file. The layout lives in WorldGen's own `_L` Dictionary with the same keys
## version 1 uses (`half`, `dim`, `pads`, `lakes`, `river_d`, `road_d`, `ruins`, `roads`,
## `spawn`, `wobble`, ...), so WorldGen's shared helpers (pads, rasters, roads, node spots)
## work on both. Version 2 adds `landings`, `rivers` (several) and `road_kinds`.
##
## The island, in order:
## 1. The shape: a ragged island in the middle of the square, sea all round, a few cliff
##    coasts, flat beaches elsewhere. "Inland" runs 0 at the shore to 1 at the island's heart.
## 2. The land in bands: meadows and farmland by the sea, forest and moor in the middle,
##    stone hills and snowy peaks around the heart (which sits a little off centre).
## 3. Rivers from the high ground to the sea (1 on a small island, 2 or 3 on bigger ones),
##    and lakes in the middle band.
## 4. Landings: 4 to 8 beach spots spread round the coast, where new characters wash up.
## 5. Locations from the pool in LOCATIONS: the must-haves first, then a random mix, each
##    only where its rules fit; danger (grade) rises with how far inland it is. Each site gets
##    its own `layout_seed` and `rot`, so the set piece built on it differs every world.
## 6. Roads: a spanning tree over landings and locations (water crossings cost more), plus
##    a loop; links to grade 1 places are tracks, the rest king's roads. Wrecked carts last,
##    on the roads.
## Plain data and pure functions only (the server reads this file). Frozen once a live
## world runs on it: new looks go in a new gen_version.
##
## Version 3 (`L.v` 3, owner 2026-11-28: "The map feels really flat ... We need to have
## different types of biomes ... forests and flatlands and others") keeps every step above
## and changes only the land and the biomes (`_land3`, `_biome3`): meadows stay low and gently
## rolling by the sea, broadleaf forest rolls a little more, **pine hills** rise in patches as
## real 15 to 40 m hills, **marsh** lies flat and wet along stretches of river and lake shore
## with pools in it, the moor rolls in long swells, and the heart's crags stand twice as tall.
## Version 2 islands are untouched (their branches are the old code, line for line).

const SIZE_MIN := 1500.0
const SIZE_MAX := 4000.0
const SIZE_DEFAULT := 3000.0
## Server setting "Map size" (vision, "Server rules").
const SIZES := {"small": 1500.0, "medium": 3000.0, "large": 4000.0}

const ISLAND_RADIUS := 0.84 ## the island's mean radius, as a fraction of the half size
const SEA_DEPTH := -10.0
## Past this shape() the coast's sea fade (`land`'s smoothstep up to 1.08 - 0.05 x cliff) is
## whole: the ground is SEA_DEPTH before the lakes and rivers, which only lower it toward beds
## that are under the water too (WorldGen.open_sea). Keep it at or above that fade's top.
const LAKE_REACH := 1.4 ## a lake reaches its land out to radius * 1.15 * 1.15 + 6 m at most (its wobble is within ±1); this leaves room
const OPEN_SEA_SHAPE := 1.08
const COAST_FROM := 0.925 ## `shape` under this is inland of the beach band, the dunes and the sea (see `_land3`)
const BEACH_H := 0.9 ## the flat beach band's height above the sea
const HEART_REACH := 0.62 ## mountains rise within this fraction of the radius from the heart
const LANDING_R := 10.0
const LANDING_BLEND := 24.0
const REF_AREA := 9.0e6 ## counts in LOCATIONS are for a 3 km island (9 km²)
const SPACING := 150.0 ## metres between two locations' edges on a 3 km island
const SPACING_HIGH := 300.0 ## between two grade 3 or 4 locations

## Version 3's land (owner 2026-11-28). Heights in metres.
const V3_BASE_RISE := 8.0 ## how much the land rises from the shore to the heart
const V3_SWELL := Vector2(1.2, 9.0) ## broad swells: this high by the sea, this high at the heart
## Version 4: a low ridge of dunes along the back of the sand ("dune relief", follow-up from
## #253), so a beach has a back edge you climb over. Centred this far out on the outline (the
## beach band runs 0.93 to 0.99), this wide either side, this high at most; broken into
## humps and gaps by L.dunes, and never on cliffs or roads.
const V4_DUNE_AT := 0.947
const V4_DUNE_HALF := 0.018
const V4_DUNE_H := 2.6
## Version 4: a stone bridge wherever a road crosses a river (parked follow-up "bridges where
## roads cross rivers"). The land under its deck rises to the deck, so you walk across dry;
## RuinKit.bridge_parts draws the stone over it. Half its width, how far past the water each
## end reaches onto the bank, the deck's least height over the water, and the longest
## crossing that is still a river (anything longer is a lake or a bay: no bridge).
const BRIDGE_HALF := 2.4
const BRIDGE_REACH := 3.0
const BRIDGE_CLEAR := 1.1
const BRIDGE_MAX := 40.0
## No bridge reaches ground this far (the river raster's distance) from a river, so `_land3` skips
## the bridges there. Proof: a bridge's wet start had the raster's distance under
## RIVER_HALF_WIDTH + 1.5 (_place_bridges), every point a bridge reaches is within BRIDGE_MAX +
## BRIDGE_REACH + 15 m (its two dry ends, _dry_end) + BRIDGE_HALF + 0.4 m (its side) = 60.8 m of
## that start, and the raster's bilinear sample of a capped distance changes by at most sqrt(2) m
## a metre: 6.5 + 1.415 * 60.8 = 92.5 m, under this. test_world_ground_cost checks the margin.
const BRIDGE_RIVER := 100.0
const BRIDGE_DRY := 0.6 ## a bridge's end sits where the bank is this far over the water
const V3_HILL_FLOOR := 9.0 ## a pine-hill patch's lowest hill
const V3_HILL_PEAK := 30.0 ## and how much more its tallest crests add
const V3_MOUNT := Vector2(16.0, 46.0) ## the heart: its base lift, and its crags on top
const V3_MARSH_H := 1.0 ## the marsh floor's mean height above the water
const V3_POOL := 2.4 ## how deep the pool noise cuts (anything under the water is a pool)
const V3_MARSH_NEAR := Vector2(30.0, 160.0) ## metres from a river or lake where marsh fades out
const DRY_SLACK := 0.01 ## metres of room surely_dry leaves for rounding
const CEIL_SLACK := 0.01 ## and surely_field's ceiling, under the snow line
const V3_SITE_SLACK := 0.28 ## a site's pad may sit on ground this much (x its radius) more uneven than v2's

## The location pool (the map plan, 2026-11-26). Each entry:
## grade, radius (the flat pad, metres), band (inland range), ground (biomes it may stand on,
## empty = any land), near ("river", "shore" or ""), count (on a 3 km island, scaled by area
## and rolled +-40%), must (at least this many on every island), chance (of appearing at all).
## Data only: a new kind is a new entry here plus a label in Ruins.LABELS.
const LOCATIONS := {
	"fallen_castle": {"grade": 4, "radius": 60.0, "band": [0.55, 0.9], "ground": [], "near": "", "count": 1.0, "must": 1},
	"market_town": {"grade": 3, "radius": 70.0, "band": [0.35, 0.7], "ground": ["farmland", "forest", "moor"], "near": "", "count": 1.0, "must": 1},
	"old_mine": {"grade": 3, "radius": 26.0, "band": [0.5, 0.95], "ground": ["stone_hills"], "near": "", "count": 2.0, "must": 1},
	"walled_abbey": {"grade": 3, "radius": 38.0, "band": [0.45, 0.85], "ground": ["moor", "forest", "farmland"], "near": "", "count": 1.0, "must": 0},
	"garrison_fort": {"grade": 3, "radius": 45.0, "band": [0.55, 0.9], "ground": [], "near": "", "count": 1.0, "must": 0},
	"abandoned_village": {"grade": 2, "radius": 42.0, "band": [0.2, 0.55], "ground": ["farmland", "forest", "moor"], "near": "", "count": 3.0, "must": 1},
	"barber_surgeon": {"grade": 2, "radius": 14.0, "band": [0.12, 0.45], "ground": [], "near": "", "count": 2.0, "must": 1},
	"watermill": {"grade": 2, "radius": 18.0, "band": [0.12, 0.65], "ground": [], "near": "river", "count": 2.0, "must": 0},
	"toll_bridge": {"grade": 2, "radius": 16.0, "band": [0.2, 0.7], "ground": [], "near": "river", "count": 1.0, "must": 0},
	"watchtower": {"grade": 2, "radius": 14.0, "band": [0.25, 0.6], "ground": [], "near": "", "count": 2.0, "must": 0},
	"shepherds_fold": {"grade": 2, "radius": 20.0, "band": [0.3, 0.65], "ground": ["moor"], "near": "", "count": 2.0, "must": 0},
	"burned_farmstead": {"grade": 1, "radius": 22.0, "band": [0.05, 0.35], "ground": ["farmland"], "near": "", "count": 4.0, "must": 1},
	"woodcutters_hut": {"grade": 1, "radius": 12.0, "band": [0.05, 0.45], "ground": ["forest"], "near": "", "count": 3.0, "must": 0},
	"fishers_hut": {"grade": 1, "radius": 10.0, "band": [0.0, 0.14], "ground": [], "near": "shore", "count": 3.0, "must": 0},
	"roadside_shrine": {"grade": 1, "radius": 9.0, "band": [0.05, 0.5], "ground": [], "near": "", "count": 2.0, "must": 0},
	## The old Spawn Meadow, now one more place you might stumble on (owner, 2026-11-26).
	"old_meadow": {"grade": 1, "radius": 30.0, "band": [0.1, 0.45], "ground": ["farmland", "forest"], "near": "", "count": 1.0, "must": 0, "chance": 0.7},
}
## Version 4: windmills on the rises of the open farmland and moor, the island's tallest
## wooden landmark, its sails seen from far off (owner 2026-12-07, "a field of nothing").
## Grade 2, on the map. Placed after the carts and before the finds, with their own rng, so
## every version 3 site is where it was; each takes the most prominent of a few spots.
const WINDMILL := {"kind": "windmill", "grade": 2, "radius": 14.0, "band": [0.15, 0.7], "ground": ["farmland", "moor"], "count": 2.0}
const WINDMILL_LOOK := 12 ## spots weighed for each windmill; the one standing highest over its surroundings wins
## Version 4: a beacon tower on a cliff headland, the coast's landmark: a ruined round tower
## seen from the sea and from far along the shore. Grade 2, on the map. Placed after the
## windmills with its own rng; it takes the highest good spot over the cliffs.
const BEACON := {"kind": "beacon_tower", "grade": 2, "radius": 12.0, "count": 1.0, "cliff": 0.55, "band": [0.93, 0.975]}
const BEACON_LOOK := 16 ## good spots weighed; the highest wins
const BEACON_LIFT := 7.0 ## metres the knoll under the tower rises over the land around it
const BEACON_BLEND := 26.0 ## metres over which the knoll falls back to the land
const BEACON_SEA := 70.0 ## the sea must be within this of the knoll's foot, seaward
## Version 4: old orchards in the farmland, rows of gnarled fruit trees gone wild round a
## cider press, so the open fields have something to walk to and some shade. Grade 1, on the
## map. Placed after the beacon with their own rng.
const ORCHARD := {"kind": "old_orchard", "grade": 1, "radius": 24.0, "band": [0.08, 0.5], "ground": ["farmland"], "count": 2.0}
## Version 4: an old stone quarry cut into a hillside, the kingdom's walls came out of it: a
## stepped face of pale worked stone, the masons' treadwheel crane still standing over it, cut
## blocks stacked for carts that never came. Grade 2, on the map. Placed after the orchards
## with its own rng; of QUARRY_LOOK good spots, the one with the steepest hill behind it wins,
## and the face is turned into that hill.
const QUARRY := {"kind": "quarry", "grade": 2, "radius": 20.0, "band": [0.35, 0.9], "ground": ["pine_hills", "moor", "stone_hills", "forest"], "count": 1.0}
const QUARRY_LOOK := 14
## Version 4: the old battlefield, where the kingdom's last field army stood and broke: a line
## of shields and spears across open ground, the army's broken trebuchet behind it, its camp
## and its graves. Grade 2, on the map. Placed after the quarries with its own rng, on the
## flattest of a few open spots well away from the landing.
const BATTLEFIELD := {"kind": "old_battlefield", "grade": 2, "radius": 26.0, "band": [0.2, 0.75], "ground": ["farmland", "moor"], "count": 1.0}
const BATTLEFIELD_LOOK := 10 ## good spots weighed; the flattest wins
## Version 4: coaching inns, a hamlet on the king's road: the inn and its stable on one side,
## the smithy and a cottage on the other, the road running straight through. Grade 2, on the
## map. Placed after the battlefield with their own rng, on a straight stretch of road.
const INN := {"kind": "coaching_inn", "grade": 2, "radius": 22.0, "band": [0.12, 0.8], "count": 2.0}
const INN_CLEAR := [Vector2(-4.0, -10.0), Vector2(8.5, -9.0), Vector2(-9.0, 8.4), Vector2(3.0, 9.0)] ## its buildings, off any other road
## Version 4: a drowned chapel, a marsh parish's church the water came up round when the dikes
## went untended: the nave and its bell tower standing in the reeds, the churchyard half under,
## a boardwalk out to the door. Grade 2, on the map. Placed after the inns with its own rng, in
## the marsh (or, on an island with too little marsh, the forest at its edge).
const DROWNED := {"kind": "drowned_chapel", "grade": 2, "radius": 16.0, "band": [0.08, 0.9], "count": 1.0}
const PLAGUE := {"kind": "plague_hamlet", "grade": 3, "radius": 26.0, "band": [0.2, 0.85], "count": 1.0}
const SMITHY := {"kind": "wayside_smithy", "grade": 2, "radius": 13.0, "band": [0.06, 0.9], "count": 2.0}
const SMITHY_SPACING := 0.5 ## of SPACING: how close a smithy may stand to other sites
const SMITHY_ROAD := 10.5 ## metres from the smithy site's centre to the road its forge opens onto (its +z)
const BURNING := {"kind": "burning_ground", "grade": 2, "radius": 18.0, "band": [0.2, 0.85], "ground": ["moor", "farmland", "forest"], "count": 1.0}
## Version 4: a hermitage, where a holy man or woman lived apart in the high country: a small
## stone cell, a wayside cross they prayed at, a little walled garden and the graves of the
## ones who came before. Grade 1, on the map, up in the hills or on the moor, away from the
## roads, so the climb has something at the top. Placed after the burning grounds with its own rng.
const HERMITAGE := {"kind": "hermitage", "grade": 1, "radius": 11.0, "band": [0.4, 0.95], "ground": ["pine_hills", "moor"], "count": 1.5}
const HERMITAGE_ROAD := 30.0 ## metres: the nearest road is at least this far from a hermitage (road_d caps at 40)
## Version 4: a stone circle, older than the kingdom: a ring of standing stones on a rise, some
## fallen, a flat altar stone in the middle and two tall portal stones at its entrance. Grade 1,
## on the map, the moor's far landmark. Placed with its own rng on the highest of a few spots.
const CIRCLE := {"kind": "stone_circle", "grade": 1, "radius": 13.0, "band": [0.3, 0.9], "ground": ["moor", "farmland", "pine_hills"], "count": 1.0}
const CIRCLE_LOOK := 10 ## spots weighed; the highest wins
## Version 4: a shipwreck, a merchantman that came ashore in a storm and was never got off:
## its hull lying heeled over on the sand with half its planking gone so the ribs show, the
## mast snapped and lying beside it, cargo strewn up the beach. Grade 2, on the map, the
## coast's far landmark. Placed after the burning grounds with its own rng, on the sea's shore,
## its keel along the beach.
const HOLY_WELL := {"kind": "holy_well", "grade": 1, "radius": 9.0, "band": [0.15, 0.75], "ground": ["farmland", "forest", "moor"], "count": 1.5}
const HOLY_WELL_GAP := 70.0 ## metres to any other pad's edge: a wayside spring, closer than a location (SPACING)
const HOLY_WELL_ROAD := 24.0 ## metres: pilgrims came off the road; the well's heart is within this of one (road_d caps at 40)
const WRECK := {"kind": "shipwreck", "grade": 2, "radius": 16.0, "band": [0.0, 0.4], "count": 1.5}
const WRECK_LOOK := 12 ## spots by the sea weighed; the one nearest the wet sand (past WRECK_WET) wins
const WRECK_WET := 4.0 ## metres past the pad's edge the wet sand must stay, for the blend
const TITHE_BARN := {"kind": "tithe_barn", "grade": 2, "radius": 20.0, "band": [0.12, 0.85], "count": 1.5}
const TANNERY := {"kind": "tannery", "grade": 1, "radius": 11.0, "band": [0.12, 0.8], "count": 1.0}
const TANNERY_RIVER := 48.0 ## metres: at most this far from the river's middle to the site's centre (the pits want water)
const TANNERY_SPACING := 0.6 ## of SPACING: a tannery is small, and the riverbanks are where everyone built
const APIARY := {"kind": "apiary", "grade": 1, "radius": 9.0, "band": [0.08, 0.7], "count": 1.5}
const APIARY_SPACING := 0.6 ## of SPACING: a few hives and a hut, small enough to sit near a neighbour
const PEAT_CUT := {"kind": "peat_cutting", "grade": 1, "radius": 12.0, "band": [0.3, 0.92], "count": 1.5}
const PEAT_SPACING := 0.6 ## of SPACING: a cutting is a scar in the moor, not a settlement
const SALT_PANS := {"kind": "salt_pans", "grade": 1, "radius": 12.0, "band": [0.0, 0.4], "count": 1.0}
const SALT_LOOK := 12 ## spots by the sea weighed; the one nearest the wet sand (but past the pad's blend) wins
const SALT_SPACING := 0.6 ## of SPACING: pans and a boiling hut, small beside a fishing village
const SAWPIT := {"kind": "sawpit", "grade": 1, "radius": 11.0, "band": [0.15, 0.85], "count": 1.5}
const SAWPIT_SPACING := 0.6 ## of SPACING: a sawpit is a clearing, not a settlement
const FORD := {"kind": "ford", "grade": 1, "radius": 10.0, "band": [0.12, 0.8], "count": 1.0}
const FORD_SPAN := 60.0 ## metres: the most a ford's stones may run from the site to the far bank
const FORD_BRIDGE := 90.0 ## metres: no ford this near a bridge (who would wade?)
const LIME_KILN := {"kind": "lime_kiln", "grade": 1, "radius": 11.0, "band": [0.25, 0.9], "count": 1.5}
const LIME_KILN_SPACING := 0.6 ## of SPACING: a kiln and its stacks, small beside a quarry
const POTTERY := {"kind": "potters_yard", "grade": 1, "radius": 11.0, "band": [0.1, 0.8], "count": 1.5}
const POTTERY_SPACING := 0.6 ## of SPACING: a potter's yard is a workplace, not a settlement
const SMUGGLERS := {"kind": "smugglers_cache", "grade": 2, "radius": 10.0, "band": [0.0, 0.4], "count": 1.0}
const SMUGGLERS_SPACING := 0.6 ## of SPACING: a hidden landing, small and out of the way
const ICE_HOUSE := {"kind": "ice_house", "grade": 2, "radius": 10.0, "band": [0.15, 0.85], "count": 1.0}
const ICE_SPACING := 0.6 ## of SPACING: one mound in the trees, not a settlement
const FISH_WEIR := {"kind": "fish_weir", "grade": 1, "radius": 10.0, "band": [0.1, 0.8], "count": 1.0}
const WEIR_BANK := Vector2(14.0, 26.0) ## metres from a weir's site out to the water's edge: past the pad's blend, not too far back
const WEIR_LOW_BANK := 7.0 ## metres: the most a weir's camp may stand above the river
const WEIR_WATER := 6.0 ## metres of open water past the edge, at least, so the weir stands in the river
const TAR_KILN := {"kind": "tar_kiln", "grade": 1, "radius": 11.0, "band": [0.15, 0.85], "count": 1.5}
const TAR_SPACING := 0.6 ## of SPACING: a burner's pit in the pines, not a settlement
const TREE_LOOKOUT := {"kind": "tree_lookout", "grade": 1, "radius": 9.0, "band": [0.15, 0.85], "count": 1.5}
const LOOKOUT_SPACING := 0.6 ## of SPACING: one tree and a cold camp, not a settlement
const BELL_PITS := {"kind": "bell_pits", "grade": 1, "radius": 12.0, "band": [0.2, 0.9], "count": 1.0}
const BELL_SPACING := 0.6 ## of SPACING: a scatter of shafts on the moor, not a settlement
const HAY_MEADOW := {"kind": "hay_meadow", "grade": 1, "radius": 12.0, "band": [0.12, 0.8], "count": 1.5}
const HAY_SPACING := 0.6 ## of SPACING: a field at haymaking, not a settlement
const MOTTE := {"kind": "old_motte", "grade": 2, "radius": 13.0, "band": [0.2, 0.75], "ground": ["farmland", "moor", "forest"], "count": 1.0}
const MOTTE_LIFT := 6.0 ## metres the motte's flat top stands over the land round it
const MOTTE_BLEND := 16.0 ## metres over which its steep sides fall back to the land
## Version 4: the bailey, the motte's lower yard: a staked ring on the flat at the mound's foot,
## where the garrison lived. Grade 1, so the yard is the easy half and the keep above it the hard
## one. Placed after everything else, in the clear ground the motte's own spacing keeps round it,
## so no other site, pad or id moves.
const BAILEY := {"kind": "motte_bailey", "grade": 1, "radius": 15.0}
const BAILEY_OUT := 46.0 ## metres from the mound's middle to the yard's: its edge meets the mound's foot
const BAILEY_BLEND := 6.0 ## metres: short, so the yard never eats the mound's slope away
const BAILEY_STEP := 3.5 ## metres: the most the land round the yard's edge may stand over or under it
const BAILEY_CLIMB := 1.0 ## how much a metre of extra climb to the keep weighs against a metre of uneven yard
const STAIR_CLEAR := 2.5 ## metres: the clearing halfway up a bailey's stair, where neither pad keeps the trees off it
const REFUGE := {"kind": "mountain_refuge", "grade": 1, "radius": 8.0, "ground": ["stone_hills", "pine_hills"], "count": 1.0}
const REFUGE_LOOK := 24 ## good spots weighed; the highest wins, the last shelter below the snow
const ROADBLOCK := {"kind": "roadblock", "grade": 2, "radius": 12.0, "band": [0.15, 0.85], "count": 1.5}
const ROADBLOCK_GAP := 90.0 ## metres to any other pad's edge: roads run between the places, so the full SPACING leaves no stretch free
const ROADBLOCK_BEND := 0.35 ## radians: the road may turn at most this much across the barricade (a straight stretch)
const LANDING := {"kind": "lake_landing", "grade": 1, "radius": 9.0, "count": 1.0}
const LANDING_LOOK := 12 ## tries per landing round the lakes' shores
const LANDING_SPACING := 0.5 ## of SPACING: a landing is small, and a lake's shore draws its neighbours close
const LANDING_SHORE := 6.0 ## metres from the landing's pad edge to the water; its blend stops 2 m short
const GALLOWS := {"kind": "old_gallows", "grade": 1, "radius": 10.0, "band": [0.08, 0.85], "count": 2.0}
const GALLOWS_ROAD := 7.5 ## metres from the gallows site's centre to the road it stands beside (its +z)
## Version 4: a fishing village, a huddle of fishers' huts and a cottage or two on the shore,
## the boats drawn up below them and the racks between. Grade 2, on the map: the coast's town.
## Placed after the battlefield with its own rng, on a shore with the sea in front of it.
const FISHING_LOOK := 16 ## spots by the sea weighed; the one furthest back from the wet sand wins
const FISHING_VILLAGE := {"kind": "fishing_village", "grade": 2, "radius": 24.0, "band": [0.0, 0.4], "count": 1.0}
## Version 4: a manor house, the seat of a lord of the old kingdom: the house, its kitchen, stable
## and dovecote inside a low wall round a yard. Grade 3, on the map, the richest find outside the
## castle and the town. Placed after the quarries with its own rng, in the settled middle band.
const MANOR := {"kind": "manor_house", "grade": 3, "radius": 30.0, "band": [0.25, 0.7], "ground": ["farmland", "forest", "moor"], "count": 1.0}
const QUARRY_BACK := 42.0 ## metres out where the hill behind the face is measured
## Version 4: deserters' camps, where soldiers who threw down the king's colours when the
## kingdom fell dug in: a ring of sharpened stakes, a lookout, tents round a cold fire, and
## what they plundered. Grade 2, on the map. Hidden: only where the nearest road is out of
## sight (the road raster's cap). Placed after the quarries with their own rng.
const DESERTERS := {"kind": "deserters_camp", "grade": 2, "radius": 16.0, "band": [0.25, 0.85], "ground": ["forest", "pine_hills"], "count": 2.0}
## Placed after the roads, on them.
const CART := {"kind": "wrecked_cart", "grade": 1, "radius": 6.0, "count": 4.0}
## Version 4: small finds in the open land between the places, so a walk across the island
## turns something up (owner 2026-12-07: "I feel like im running around in a field of
## nothing"). Grade 1, a few metres across, never on the map: you stumble on them. Placed last,
## with their own rng, so every earlier site, pad and id is what version 3 makes.
const FINDS := ["travellers_rest", "lone_grave", "cairn_cache", "hunters_blind", "charcoal_camp", "barrow_tomb"]
const FIND_RADIUS := 5.0 ## metres: a find's pad
const FIND_COUNT := 34.0 ## on a 3 km island, scaled by area
const FIND_GAP := 70.0 ## metres between a find's pad and any other pad's edge


# ---------------------------------------------------------------------------------------
# Layout

## Fills WorldGen's layout `L` for an island of `size` metres from `seed`. Called once per
## config by WorldGen._build_layout.
static func build(L: Dictionary, seed: int, size: float) -> void:
	var half := size * 0.5
	L.rim = "island"
	L.radius = half * ISLAND_RADIUS
	L.coast_n = _ang_noise(seed + 11)
	L.cliff_n = _ang_noise(seed + 12)
	L.bays = WorldGen._noise(13, 2.2 / size, 2)
	L.landings = []
	L.rivers = []
	L.road_kinds = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6151 + 29
	L.center = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * half * 0.04
	L.heart = L.center + Vector2.from_angle(rng.randf() * TAU) * L.radius * rng.randf_range(0.05, 0.2)
	if int(L.get("v", 2)) >= 3:
		# Own seed offsets (20+), so version 2's noises and rng draws are unchanged.
		L.hills = WorldGen._noise(20, 1.0 / 1000.0, 2) ## where the pine hills are
		L.knolls = WorldGen._noise(21, 1.0 / 200.0, 3) ## the hills themselves
		L.swell = WorldGen._noise(22, 1.0 / 420.0, 2) ## broad rolls everywhere
		L.fen = WorldGen._noise(23, 1.0 / 520.0, 2) ## where the marsh is
		L.pool = WorldGen._noise(24, 1.0 / 38.0, 2) ## the marsh's pools and hummocks
	_place_lakes(L, rng, size)
	_place_rivers(L, rng, size)
	_place_landings(L, rng, size)
	L.spawn = (L.landings[0] as Vector2) if not L.landings.is_empty() else L.center
	L.spawn_ang = ((L.spawn as Vector2) - (L.center as Vector2)).angle()
	_place_locations(L, rng, size)
	_place_roads(L, rng, size)
	_place_carts(L, rng, size)
	if int(L.get("v", 2)) >= 4:
		_place_windmills(L, seed, size)
		_place_beacons(L, seed, size)
		_place_orchards(L, seed, size)
		_place_quarries(L, seed, size)
		_place_manors(L, seed, size)
		_place_deserters(L, seed, size)
		_place_battlefields(L, seed, size)
		_place_fishing_villages(L, seed, size)
		_place_inns(L, seed, size)
		_place_drowned_chapels(L, seed, size)
		_place_gallows(L, seed, size)
		_place_plague_hamlets(L, seed, size)
		_place_smithies(L, seed, size)
		_place_burning_grounds(L, seed, size)
		_place_hermitages(L, seed, size)
		_place_stone_circles(L, seed, size)
		_place_wrecks(L, seed, size)
		_place_tithe_barns(L, seed, size)
		_place_mottes(L, seed, size)
		_place_refuges(L, seed, size)
		_place_holy_wells(L, seed, size)
		_place_roadblocks(L, seed, size)
		_place_tanneries(L, seed, size)
		_place_landings_v4(L, seed, size)
		_place_apiaries(L, seed, size)
		_place_peat_cuttings(L, seed, size)
		_place_salt_pans(L, seed, size)
		_place_sawpits(L, seed, size)
		_place_fords(L, seed, size)
		_place_lime_kilns(L, seed, size)
		_place_hay_meadows(L, seed, size)
		_place_bell_pits(L, seed, size)
		_place_tree_lookouts(L, seed, size)
		_place_tar_kilns(L, seed, size)
		_place_weirs(L, seed, size)
		_place_ice_houses(L, seed, size)
		_place_smugglers(L, seed, size)
		_place_potteries(L, seed, size)
		_place_finds(L, seed, size)
		_place_baileys(L, seed)
		# The dunes rise only now, so every site, road and find is placed on v3's land; a pad
		# that reaches the ridge flattens it as it flattens everything.
		L.dunes = WorldGen._noise(25, 1.0 / 90.0, 2) ## where the dune ridge stands tall, low or breaks
		_place_bridges(L)
	WorldGen._index_pads(L)


## Smooth noise around the coast: sample it at (cos a, sin a) for angle a.
static func _ang_noise(s: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 3
	return n


static func _ang(n: FastNoiseLite, a: float) -> float:
	return n.get_noise_2d(cos(a) * 1.4, sin(a) * 1.4)


# ---------------------------------------------------------------------------------------
# Shape and land

## How far out (x, z) lies: under 1 on the island, over 1 at sea. The square's edge is
## always sea.
static func shape(L: Dictionary, x: float, z: float) -> float:
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var r: float = L.radius * (1.0 + 0.26 * _ang(L.coast_n, a)) + L.half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z)
	var s := p.length() / maxf(r, 1.0)
	var edge := maxf(absf(x), absf(z)) / (L.half as float) / 0.95
	return maxf(s, edge)


## 0 at the shore, 1 at the island's centre (0 at sea).
static func inland(L: Dictionary, x: float, z: float) -> float:
	return clampf(1.0 - shape(L, x, z), 0.0, 1.0)


## 0..1: how much of a cliff the coast is at (x, z).
static func cliff(L: Dictionary, x: float, z: float) -> float:
	var a := (Vector2(x, z) - (L.center as Vector2)).angle()
	return smoothstep(0.18, 0.45, _ang(L.cliff_n, a))


## The land before the flat pads.
static func land(L: Dictionary, x: float, z: float) -> float:
	if int(L.get("v", 2)) >= 3:
		return _land3(L, x, z)
	var s := shape(L, x, z)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var u := WorldGen._uplift(x, z)
	var road_k := 1.0 - smoothstep(WorldGen.ROAD_HALF_WIDTH, WorldGen.ROAD_SOFT, WorldGen._sample(L.road_d, x, z))
	var soft := 1.0 - 0.85 * road_k
	var detail: float = (L.detail as FastNoiseLite).get_noise_2d(x, z) * (2.5 + 5.0 * u)
	var rr := 1.0 - absf((L.ridge as FastNoiseLite).get_noise_2d(x, z))
	var dh: float = Vector2(x, z).distance_to(L.heart) / (L.radius * HEART_REACH)
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	var h := 2.0 + 9.0 * inl + 6.0 * u * inl + mount * (12.0 + 30.0 * rr * rr * rr * (0.5 + 0.7 * u)) * soft + detail * soft
	# The coast: a flat beach band, or a cliff where the cliff noise says so, then the sea.
	var c := cliff(L, x, z)
	var beach := smoothstep(0.93, 0.99, s) * (1.0 - c)
	h = lerpf(h, BEACH_H, beach)
	if L.has("dunes"):
		var ridge := 1.0 - absf(s - V4_DUNE_AT) / V4_DUNE_HALF
		if ridge > 0.0:
			var tall := clampf((L.dunes as FastNoiseLite).get_noise_2d(x, z) * 1.6 + 0.55, 0.0, 1.0)
			h += V4_DUNE_H * smoothstep(0.0, 1.0, ridge) * tall * (1.0 - c) * soft
	var sea := smoothstep(0.995, 1.08 - 0.05 * c, s)
	h = lerpf(h, SEA_DEPTH, sea)
	for l in L.lakes:
		var d: float = Vector2(x, z).distance_to(l.center)
		var lr: float = l.radius * (1.0 + (L.wobble as FastNoiseLite).get_noise_2d(x * 2.0, z * 2.0) * 0.15)
		var k := 1.0 - smoothstep(lr * 0.55, lr * 1.15 + 6.0, d)
		if k > 0.0:
			h = lerpf(h, WorldGen.LAKE_BED, k)
	var rd := WorldGen._sample(L.river_d, x, z)
	if rd < WorldGen.RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - WorldGen.KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(WorldGen.RIVER_HALF_WIDTH, WorldGen.RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, WorldGen.RIVER_BED), k)
	return h


## The biome at (x, z) with ground height h: water, shore, snow or one of WorldGen.BIOMES.
## Bands by how far inland, broken up by moisture.
static func biome_for(L: Dictionary, x: float, z: float, h: float) -> String:
	if h < WorldGen.KINGDOM_WATER - 0.2:
		return "water"
	if int(L.get("v", 2)) >= 3:
		return _biome3(L, x, z, h)
	var inl := inland(L, x, z) + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	if h < WorldGen.KINGDOM_WATER + 1.0 or (h < 2.2 and inl < 0.06):
		return "shore"
	if h > WorldGen.SNOW_LINE:
		return "snow"
	var u := WorldGen._uplift(x, z)
	if h > WorldGen.SNOW_LINE - 9.0 or (u > 0.74 and inl > 0.4):
		return "stone_hills"
	var m: float = (L.moist as FastNoiseLite).get_noise_2d(x, z)
	if inl < 0.3:
		return "forest" if m > 0.2 else "farmland"
	if inl < 0.6:
		return "forest" if m > -0.1 else "moor"
	return "moor" if m < 0.05 else "forest"


## How far up an island's beach (x, z) is: 0 out where the sea starts (the outline's 1.07, past
## its 1.0, since the beach runs on beyond it) to 1 at the back of the sand where the "shore"
## biome ends (inland 0.06, with biome_for's wobble).
static func beach_depth(L: Dictionary, x: float, z: float) -> float:
	var inl := 1.0 - shape(L, x, z) + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	return clampf((inl + 0.07) / 0.13, 0.0, 1.0)


## How far (x, z) with ground height h is past the beach: 0 at the sand's edge (and on it),
## 1 a band inland (about 0.8 m up or about a seventieth of the way to the heart, whichever the edge
## is made of). Same rule and wobble as biome_for's "shore", so the two always agree.
static func sand_margin(L: Dictionary, x: float, z: float, h: float) -> float:
	var low := (h - (WorldGen.KINGDOM_WATER + 1.0)) / 0.8
	var high := (h - 2.2) / 0.8
	if minf(low, high) >= 1.0:
		return 1.0 # high enough that how far inland can't matter (coast >= high): skip shape()
	var inl := inland(L, x, z) + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	var coast := maxf(high, (inl - 0.06) / 0.014)
	return clampf(minf(low, coast), 0.0, 1.0)


# ---------------------------------------------------------------------------------------
# Version 3: biomes with their own relief (owner 2026-11-28)

## How much of a pine-hill patch (x, z) is in, 0..1: patches of the hills noise, never on the
## coast's first band nor in the heart's crags (which have their own relief).
static func hill_weight(L: Dictionary, x: float, z: float, inl: float, mount: float) -> float:
	var n: float = (L.hills as FastNoiseLite).get_noise_2d(x, z)
	return smoothstep(0.02, 0.24, n) * smoothstep(0.10, 0.30, inl) * (1.0 - mount)


## 0..1: how close the heart is (the crags), as version 2's `mount`.
static func _mount(L: Dictionary, x: float, z: float) -> float:
	var dh: float = Vector2(x, z).distance_to(L.heart) / (L.radius * HEART_REACH)
	return smoothstep(0.0, 1.0, 1.0 - dh)


## How much of a marsh (x, z) is, 0..1: where the fen noise is high, mostly along rivers and
## lake shores, on low ground (not the hills, the heart or the beach).
static func marsh_weight(L: Dictionary, x: float, z: float, inl: float, hill: float, mount: float) -> float:
	var f: float = (L.fen as FastNoiseLite).get_noise_2d(x, z)
	var fen := smoothstep(0.08, 0.30, f)
	if fen <= 0.0:
		return 0.0
	var d := WorldGen._sample(L.river_d, x, z)
	for l in L.lakes:
		d = minf(d, Vector2(x, z).distance_to(l.center) - float(l.radius))
	var near := 1.0 - smoothstep(V3_MARSH_NEAR.x, V3_MARSH_NEAR.y, d)
	# Strong fen marks a marsh even away from water (a fen in a hollow); weak needs a river.
	var w := fen * maxf(near, smoothstep(0.30, 0.45, f) * 0.85)
	w *= smoothstep(0.07, 0.14, inl) * (1.0 - smoothstep(0.45, 0.62, inl))
	return w * (1.0 - hill) * (1.0 - mount)


## How much of a marsh (x, z) is on version 3, 0..1 (0 on version 2, which has none). The same
## weight `_land3` and `_biome3` use, for the marsh's own dressing (Flora's reeds and lily pads),
## so it is right under the water too, where the biome only says "water".
static func marsh_at(L: Dictionary, x: float, z: float) -> float:
	if int(L.get("v", 2)) < 3:
		return 0.0
	if (L.fen as FastNoiseLite).get_noise_2d(x, z) <= 0.08:
		return 0.0 # the cheap look first: most of an island is no fen at all
	var i := inland(L, x, z)
	var m := _mount(L, x, z)
	return marsh_weight(L, x, z, i, hill_weight(L, x, z, i, m), m)


## The ground at (x, z) with the flat pads: what WorldGen.height answers on an island, to the
## last bit, in as few GDScript calls as it can (one, on version 3 and up). Every call costs
## twice as much on the worker threads as on one (devlog world, 2026-12-18), so the looks that
## read thousands of heights while an island is built (CoastDress first) read them here.
## `L` must be WorldGen's built layout (WorldGen._ensure() first).
static func ground(L: Dictionary, x: float, z: float) -> float:
	if int(L.get("v", 2)) >= 3:
		return _land3(L, x, z, true)
	return WorldGen._pads(x, z, land(L, x, z))


static func _land3(L: Dictionary, x: float, z: float, pads := false) -> float:
	# surely_dry() works from a floor under this sum: keep it true when this changes.
	# shape(), cliff(), _mount(), hill_weight(), _ang(), bridge_at(), WorldGen._uplift(),
	# WorldGen._sample() and (with `pads`) WorldGen._pads() inline, shape and cliff sharing the
	# one angle from the centre: the same sums in the same order, so the same land to the last
	# bit (test_world_land_speed and test_world_ground_calls hold it), only fewer calls.
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var ca := cos(a) * 1.4 # _ang's spot on the coast's noises, shared by the coast and the cliffs
	var sa := sin(a) * 1.4
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * (L.coast_n as FastNoiseLite).get_noise_2d(ca, sa)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z)
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var inl := clampf(1.0 - s, 0.0, 1.0)
	var u := clampf((L.uplift as FastNoiseLite).get_noise_2d(x, z) * 0.85 + 0.5, 0.0, 1.0) # WorldGen._uplift
	# WorldGen._sample's cell and weights, the same for the roads' and the river's rasters.
	var dim: int = L.dim
	var fx := clampf((x + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var fz := clampf((z + half) / WorldGen.RASTER_CELL, 0.0, dim - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var ri := iz * dim + ix
	var road_d: PackedFloat32Array = L.road_d
	var road := lerpf(lerpf(road_d[ri], road_d[ri + 1], tx), lerpf(road_d[ri + dim], road_d[ri + dim + 1], tx), tz)
	var road_k := 1.0 - smoothstep(WorldGen.ROAD_HALF_WIDTH, WorldGen.ROAD_SOFT, road)
	var soft := 1.0 - 0.85 * road_k # only the small bumps go: the roads climb the hills, never cut trenches
	var detail: float = (L.detail as FastNoiseLite).get_noise_2d(x, z) * (1.0 + 3.0 * u * inl)
	var swell: float = (L.swell as FastNoiseLite).get_noise_2d(x, z) * lerpf(V3_SWELL.x, V3_SWELL.y, smoothstep(0.05, 0.6, inl))
	var dh: float = Vector2(x, z).distance_to(L.heart) / (radius * HEART_REACH) # _mount
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	# The ground's own cost (2026-12-20): a term whose weight is surely 0 here is not read. Each
	# skip below gives the very value the full sum gives (a 0 weight times anything finite is 0),
	# so the land is the same to the last bit (test_world_ground_cost).
	var crags := 0.0 # past the heart's reach (most of an island) the crags are mount 0 x anything
	if mount > 0.0:
		var rr := 1.0 - absf((L.ridge as FastNoiseLite).get_noise_2d(x, z))
		crags = mount * (V3_MOUNT.x + V3_MOUNT.y * rr * rr * rr * (0.5 + 0.7 * u))
	var hill := 0.0 # hill_weight: 0 on the coast's first band (inl 0.10) and in the crags (mount 1)
	var hill_in := smoothstep(0.10, 0.30, inl)
	if hill_in > 0.0 and mount < 1.0:
		hill = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * hill_in * (1.0 - mount)
	var hills := 0.0
	if hill > 0.0:
		var b := 1.0 - absf((L.knolls as FastNoiseLite).get_noise_2d(x, z)) # rounded crests
		hills = hill * (V3_HILL_FLOOR + V3_HILL_PEAK * b * b)
	var h := 2.0 + V3_BASE_RISE * inl + swell + hills + crags + detail * soft
	var river_d: PackedFloat32Array = L.river_d # WorldGen._sample of the river, read once for the marsh and the banks
	var rd := lerpf(lerpf(river_d[ri], river_d[ri + 1], tx), lerpf(river_d[ri + dim], river_d[ri + dim + 1], tx), tz)
	# marsh_weight inline, asked only where it can be over 0: inside its inland band (0.07 to
	# 0.62), off the crags, and where the fen noise could make one (most of an island is no fen).
	var wet := 0.0
	if inl > 0.07 and inl < 0.62 and mount < 1.0:
		var f: float = (L.fen as FastNoiseLite).get_noise_2d(x, z)
		if f > 0.08:
			var fen := smoothstep(0.08, 0.30, f)
			if fen > 0.0:
				var d := rd
				for l in L.lakes:
					d = minf(d, Vector2(x, z).distance_to(l.center) - float(l.radius))
				var near := 1.0 - smoothstep(V3_MARSH_NEAR.x, V3_MARSH_NEAR.y, d)
				var w := fen * maxf(near, smoothstep(0.30, 0.45, f) * 0.85)
				w *= smoothstep(0.07, 0.14, inl) * (1.0 - smoothstep(0.45, 0.62, inl))
				wet = w * (1.0 - hill) * (1.0 - mount)
	if wet > 0.0:
		var pool: float = (L.pool as FastNoiseLite).get_noise_2d(x, z)
		h = lerpf(h, V3_MARSH_H + pool * V3_POOL, smoothstep(0.0, 0.7, wet))
	# The coast, the lakes and the rivers, as version 2. Inland of COAST_FROM the beach band
	# (from 0.93), the dune ridge (from V4_DUNE_AT - V4_DUNE_HALF) and the sea (from 0.995) all
	# weigh 0, and lerping by 0 leaves h as it is: the cliff noise is not read.
	if s >= COAST_FROM:
		var c := smoothstep(0.18, 0.45, (L.cliff_n as FastNoiseLite).get_noise_2d(ca, sa))
		var beach := smoothstep(0.93, 0.99, s) * (1.0 - c)
		h = lerpf(h, BEACH_H, beach)
		if L.has("dunes"):
			var ridge := 1.0 - absf(s - V4_DUNE_AT) / V4_DUNE_HALF
			if ridge > 0.0:
				var tall := clampf((L.dunes as FastNoiseLite).get_noise_2d(x, z) * 1.6 + 0.55, 0.0, 1.0)
				h += V4_DUNE_H * smoothstep(0.0, 1.0, ridge) * tall * (1.0 - c) * soft
		var sea := smoothstep(0.995, 1.08 - 0.05 * c, s)
		h = lerpf(h, SEA_DEPTH, sea)
	var wobble := INF # read once, and only when a lake is in reach
	for l in L.lakes:
		var d: float = Vector2(x, z).distance_to(l.center)
		if d >= float(l.radius) * LAKE_REACH + 6.0:
			continue # past the widest a lake's wobble can take its shore: no change here
		if wobble == INF:
			wobble = (L.wobble as FastNoiseLite).get_noise_2d(x * 2.0, z * 2.0)
		var lr: float = l.radius * (1.0 + wobble * 0.15)
		var k := 1.0 - smoothstep(lr * 0.55, lr * 1.15 + 6.0, d)
		if k > 0.0:
			h = lerpf(h, WorldGen.LAKE_BED, k)
	if rd < WorldGen.RIVER_CAP:
		var bank := clampf(10.0 + 0.5 * maxf(h - WorldGen.KINGDOM_WATER, 0.0), 10.0, 40.0)
		var k := 1.0 - smoothstep(WorldGen.RIVER_HALF_WIDTH, WorldGen.RIVER_HALF_WIDTH + bank, rd)
		h = lerpf(h, minf(h, WorldGen.RIVER_BED), k)
	if rd < BRIDGE_RIVER and L.has("bridges"): # past BRIDGE_RIVER from a river no bridge reaches
		for br in L.bridges: # bridge_at: the first bridge that reaches (x, z)
			var ba: Vector2 = br.a
			var ab: Vector2 = (br.b as Vector2) - ba
			var len2 := ab.length_squared()
			var t := (Vector2(x, z) - ba).dot(ab) / len2
			if t < 0.0 or t > 1.0:
				continue
			var side := absf((Vector2(x, z) - ba).cross(ab)) / sqrt(len2)
			if side > BRIDGE_HALF + 0.4:
				continue
			var low := minf(float(br.ha), float(br.hb))
			var top := maxf(WorldGen.KINGDOM_WATER + BRIDGE_CLEAR, low)
			var deck := maxf(lerpf(float(br.ha), float(br.hb), t), lerpf(low, top, smoothstep(0.0, 0.3, minf(t, 1.0 - t))))
			# Through a Vector2 as bridge_at returns it, so the deck and its weight round the same.
			var bv := Vector2(deck, 1.0 - smoothstep(BRIDGE_HALF - 0.3, BRIDGE_HALF + 0.4, side))
			if bv.y > 0.0:
				h = lerpf(h, maxf(h, bv.x), bv.y)
			break
	if not pads:
		return h
	# WorldGen._pads: only the pads that reach this cell, in the same order.
	var pad_list: Array = L.pads
	var grid: Variant = L.get("pad_grid")
	if grid != null:
		# Most cells hold no pad: a miss returns at once, with no empty list made for it.
		var here: Variant = (grid as Dictionary).get(Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL))))
		if here == null:
			return h
		for pi in here:
			var pad: Dictionary = pad_list[pi]
			var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, Vector2(x, z).distance_to(pad.c))
			if k > 0.0:
				h = lerpf(h, pad.h, k)
		return h
	for pad in pad_list:
		var k := 1.0 - smoothstep(pad.r, pad.r + pad.blend, Vector2(x, z).distance_to(pad.c))
		if k > 0.0:
			h = lerpf(h, pad.h, k)
	return h


## True only where version 3+ ground (x, z) is certainly not beach sand, water nor open sea:
## WorldGen.height there is surely over what biome_for paints "shore" or "water". Found from a
## floor under `_land3` (plus the pads) with about five noise reads instead of a dozen, for the
## beach ring that keeps trees off the sand (WorldGen.near_sand_at), which asks it tens of
## thousands of times while an island is built. False says nothing; a true is always right
## (test_world_sand_ring_speed holds the ring to a frozen copy). It leans on how `_land3` is
## summed: hills, crags, dunes and bridges never lower the land, and only the marsh, the beach
## band, the sea, lakes, rivers and pads can pull it down. Change `_land3` and
## check this still holds. With `above` (metres), the bar is that height instead: true only
## where the ground is surely higher than `above`, sand or not (WorldGen.surely_above).
static func surely_dry(L: Dictionary, x: float, z: float, above := NAN) -> bool:
	if int(L.get("v", 2)) < 3:
		return false
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * _ang(L.coast_n, a)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z)
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	if s >= 0.995:
		return false # the sea starts pulling the land down here
	var inl := 1.0 - s
	# biome_for: "shore" or "water" needs the ground under 2.2 m, or under 1 m once the wobbled
	# inland is past 0.06 (inl 0.12 is past it whatever the wobble).
	var need := WorldGen.KINGDOM_WATER + 1.0 if inl >= 0.12 else WorldGen.SAND_TOP
	if not is_nan(above):
		need = above
	need += DRY_SLACK
	if WorldGen._sample(L.river_d, x, z) < WorldGen.RIVER_HALF_WIDTH + 40.0:
		return false # a river's bank (40 m at most) may cut it down to the bed
	for l in L.lakes:
		if Vector2(x, z).distance_to(l.center) < float(l.radius) * LAKE_REACH + 6.0:
			return false
	# 2 + rise + swell + hills + crags + detail: hills and crags are never below 0, and the detail
	# is at worst its noise times (1 + 3 * inl) (uplift is at most 1, the road softening at most 1).
	var swell: float = (L.swell as FastNoiseLite).get_noise_2d(x, z) * lerpf(V3_SWELL.x, V3_SWELL.y, smoothstep(0.05, 0.6, inl))
	var dn: float = (L.detail as FastNoiseLite).get_noise_2d(x, z)
	var low := 2.0 + V3_BASE_RISE * inl + swell + minf(dn, 0.0) * (1.0 + 3.0 * inl)
	if low < need:
		return false
	# A marsh eases the land toward its pools' floor by its weight, as in _land3.
	if (L.fen as FastNoiseLite).get_noise_2d(x, z) > 0.08:
		var floor_h := V3_MARSH_H + (L.pool as FastNoiseLite).get_noise_2d(x, z) * V3_POOL
		if floor_h < need:
			var mount := _mount(L, x, z)
			var wet := marsh_weight(L, x, z, inl, hill_weight(L, x, z, inl, mount), mount)
			low = lerpf(low, floor_h, smoothstep(0.0, 0.7, wet))
			if low < need:
				return false
		else:
			low = minf(low, floor_h) # high enough whatever the weight
	# The beach band eases it toward the beach's height, unless the coast is a cliff (the dunes
	# only add to it, and the sea is further out).
	if s > 0.93:
		var c := smoothstep(0.18, 0.45, _ang(L.cliff_n, a))
		if lerpf(low, BEACH_H, smoothstep(0.93, 0.99, s) * (1.0 - c)) < need:
			return false
	# Bridges only raise the land; a pad eases it toward its own height.
	if L.has("pad_grid"):
		var cell := Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL)))
		for i in L.pad_grid.get(cell, []):
			if float(L.pads[i].h) < need:
				return false
	else:
		for pad in L.pads:
			if float(pad.h) < need:
				return false
	return true


## The beach ring's shared bounds (WorldGen._sand_within): what surely_dry works out once per
## point that is nearly the same across a small disc, worked out once for the whole disc of
## `reach` metres round (x, z), each at its worst over the disc. Then `surely_dry_disc` can prove
## the whole disc dry from one read of each noise at its centre, and `surely_dry_in` a single
## point of it from its own swell, detail and fen alone, instead of surely_dry's coast, bays,
## river, lakes and pads again for each of the ring's 16 points. Empty where the disc can't share
## them (by the sea, a river's bank, a lake's shore, a low pad, the island's heart, or before
## version 3): the ring then asks surely_dry point by point, as before.
## [need, inland least, inland most, swell weight least, swell weight most, beach band's pull,
##  a marsh's nearness to water at most, a marsh's inland band at most]
## Every bound holds at every point of the disc and leans the same way as surely_dry's floor, so a
## true from either means that ground is surely over the sand: the ring's answers stay the same
## (test_world_beach_ring_disc holds them to the point-by-point ring and reads the ground under
## every proof). In a fen these weigh the marsh where surely_dry stops at the pools' floor, so now
## and then they prove a point surely_dry can't (one ring point in a v3 landing). It leans on how `_land3` is
## summed, like surely_dry: change either and check this still holds. DISC_SKIP off is the old
## ring, for that test and for timing.
static var DISC_SKIP := true
static func ring_bounds(L: Dictionary, x: float, z: float, reach: float) -> PackedFloat64Array:
	var none := PackedFloat64Array()
	if not DISC_SKIP or int(L.get("v", 2)) < 3:
		return none
	var o := Vector2(x, z) - (L.center as Vector2)
	var far := o.length()
	if far <= reach * 2.0:
		return none # at the island's heart the disc's angles span too much (and no sand there)
	# A river's bank or a lake's shore near the disc: leave it to surely_dry. The river field is
	# sampled from a 4 m raster, so give it a cell's room on top of the disc.
	var rd := WorldGen._sample(L.river_d, x, z)
	if rd < WorldGen.RIVER_HALF_WIDTH + 40.0 + reach * 1.5 + WorldGen.RASTER_CELL:
		return none
	for l in L.lakes:
		if Vector2(x, z).distance_to(l.center) < float(l.radius) * LAKE_REACH + 6.0 + reach:
			return none
	var half: float = L.half
	var radius: float = L.radius
	# The outline: shape's least and most over the disc, from the coast noise across the disc's
	# angles (`_ang` reads it on a circle of 1.4) and the bays noise across its width.
	# The least uses the coast's floor table (`_coast_floor`, as `_surely_off_sea`), which is far
	# tighter than the noise's slope; the most only sets how far inland the disc may reach.
	var a := o.angle()
	var span := asin(reach / far)
	var coast_n: FastNoiseLite = L.coast_n
	var coast := _coast_floor_of(L)
	var w := TAU / COAST_BINS
	var least := INF
	for i in range(int(floor((a - span + PI) / w)) - 1, int(floor((a + span + PI) / w)) + 2):
		least = minf(least, coast[posmod(i, COAST_BINS)])
	var most := _ang(coast_n, a) + noise_slope(coast_n) * 1.4 * span
	var bays: FastNoiseLite = L.bays
	var bn := bays.get_noise_2d(x, z)
	var db := noise_slope(bays) * reach
	var r_lo: float = radius * (1.0 + 0.26 * least) + half * 0.08 * (bn - db)
	var r_hi: float = radius * (1.0 + 0.26 * most) + half * 0.08 * (bn + db)
	if r_lo <= 1.0:
		return none
	var box := maxf(absf(x), absf(z))
	var s_hi := maxf((far + reach) / r_lo, (box + reach) / half / 0.95)
	if s_hi >= 0.995:
		return none # the sea may start pulling the land down within the disc
	var s_lo := maxf((far - reach) / r_hi, maxf(box - reach, 0.0) / half / 0.95)
	var inl_lo := 1.0 - s_hi
	var inl_hi := clampf(1.0 - s_lo, 0.0, 1.0)
	# The highest bar any point of the disc sets (surely_dry: 1 m once inland is past 0.12).
	var need := WorldGen.KINGDOM_WATER + 1.0 if inl_lo >= 0.12 else WorldGen.SAND_TOP
	need += DRY_SLACK
	# Every pad on a cell the disc touches.
	if L.has("pad_grid"):
		var c0 := Vector2i(int(floor((x - reach) / WorldGen.PAD_CELL)), int(floor((z - reach) / WorldGen.PAD_CELL)))
		var c1 := Vector2i(int(floor((x + reach) / WorldGen.PAD_CELL)), int(floor((z + reach) / WorldGen.PAD_CELL)))
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				for i in L.pad_grid.get(Vector2i(cx, cz), []):
					if float(L.pads[i].h) < need:
						return none
	else:
		for pad in L.pads:
			if float(pad.h) < need:
				return none
	# The beach band, eased most where the cliff noise is lowest across the disc.
	var pull := 0.0
	if s_hi > 0.93:
		var cliff_n: FastNoiseLite = L.cliff_n
		var c := smoothstep(0.18, 0.45, _ang(cliff_n, a) - noise_slope(cliff_n) * 1.4 * span)
		pull = smoothstep(0.93, 0.99, s_hi) * (1.0 - c)
	# marsh_weight's most over the disc but for the fen itself: how near water (the least distance
	# to a river or a lake's edge) and how far inland it lies.
	var d := rd - reach * 1.5 - WorldGen.RASTER_CELL
	for l in L.lakes:
		d = minf(d, Vector2(x, z).distance_to(l.center) - reach - float(l.radius))
	var near := 1.0 - smoothstep(V3_MARSH_NEAR.x, V3_MARSH_NEAR.y, d)
	var dh := (Vector2(x, z).distance_to(L.heart) + reach) / (radius * HEART_REACH) # _mount's least
	var band := smoothstep(0.07, 0.14, inl_hi) * (1.0 - smoothstep(0.45, 0.62, inl_lo)) * (1.0 - smoothstep(0.0, 1.0, 1.0 - dh))
	var out := PackedFloat64Array()
	out.append_array([need, inl_lo, inl_hi, lerpf(V3_SWELL.x, V3_SWELL.y, smoothstep(0.05, 0.6, inl_lo)),
		lerpf(V3_SWELL.x, V3_SWELL.y, smoothstep(0.05, 0.6, inl_hi)), pull, near, band])
	return out


## surely_dry's floor from a disc's shared bounds `b` (ring_bounds), the swell and detail noise
## there (at their least) and, where the fen noise `f` (at its most) may make a marsh, the pools'
## floor (at its least): false where it isn't over the bar. A marsh eases the land toward the
## pools' floor by at most marsh_weight's most (the fen's, times the disc's nearness and band).
static func _floor_over(b: PackedFloat64Array, sw: float, dn: float, f: float, marsh_floor: float) -> bool:
	var need := b[0]
	var low := 2.0 + V3_BASE_RISE * b[1] + sw * (b[3] if sw >= 0.0 else b[4]) + minf(dn, 0.0) * (1.0 + 3.0 * b[2])
	if low < need:
		return false
	if f > 0.08:
		if marsh_floor < need:
			var wet := smoothstep(0.08, 0.30, f) * maxf(b[6], smoothstep(0.30, 0.45, f) * 0.85) * b[7]
			low = lerpf(low, marsh_floor, smoothstep(0.0, 0.7, wet))
			if low < need:
				return false
		else:
			low = minf(low, marsh_floor)
	return b[5] <= 0.0 or lerpf(low, BEACH_H, b[5]) >= need


## True only where no point within `reach` of (x, z) can be beach sand, water or open sea, from
## the disc's bounds `b` (ring_bounds, for the same disc) and one read of the swell, detail and
## fen (and pool) noises at its centre, less (or plus) the most they can move across it
## (`noise_slope`). False says nothing: the ring then looks point by point.
static func surely_dry_disc(L: Dictionary, x: float, z: float, reach: float, b: PackedFloat64Array) -> bool:
	if b.is_empty():
		return false
	var marsh_floor := 0.0
	var fen: FastNoiseLite = L.fen
	var f := fen.get_noise_2d(x, z) + noise_slope(fen) * reach
	if f > 0.08:
		var pool: FastNoiseLite = L.pool
		marsh_floor = V3_MARSH_H + maxf(pool.get_noise_2d(x, z) - noise_slope(pool) * reach, -1.0) * V3_POOL
	var swell_n: FastNoiseLite = L.swell
	var detail_n: FastNoiseLite = L.detail
	return _floor_over(b, swell_n.get_noise_2d(x, z) - noise_slope(swell_n) * reach,
		detail_n.get_noise_2d(x, z) - noise_slope(detail_n) * reach, f, marsh_floor)


## surely_dry for one point (x, z) of a disc whose shared bounds are `b` (ring_bounds): its own
## swell, detail and fen reads (and its pool's, in a fen). Every point says false when `b` is
## empty; surely_dry then decides it. A true is always right.
static func surely_dry_in(L: Dictionary, b: PackedFloat64Array, x: float, z: float) -> bool:
	if b.is_empty():
		return false
	var marsh_floor := 0.0
	var f: float = (L.fen as FastNoiseLite).get_noise_2d(x, z)
	if f > 0.08:
		marsh_floor = V3_MARSH_H + (L.pool as FastNoiseLite).get_noise_2d(x, z) * V3_POOL
	return _floor_over(b, (L.swell as FastNoiseLite).get_noise_2d(x, z), (L.detail as FastNoiseLite).get_noise_2d(x, z), f, marsh_floor)

## Version 3's biomes. Water, shore and snow as version 2; then the crags (stone hills), the
## marsh, the pine hills, and the lowland by moisture: meadow ("farmland") by the sea, broadleaf
## forest in the damp, moor further in.
static func _biome3(L: Dictionary, x: float, z: float, h: float) -> String:
	# shape() and _mount() worked out once (they were asked for twice on most paths), hill_weight()
	# and WorldGen._uplift() inline as in _land3, and marsh_weight() asked only where the fen noise
	# could make a marsh: the same sums in the same order, so the same biome everywhere
	# (test_world_biome_speed holds it to a frozen copy), only fewer calls. The terrain colours
	# each triangle by this, so it is most of what building the ground near you costs.
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * (L.coast_n as FastNoiseLite).get_noise_2d(cos(a) * 1.4, sin(a) * 1.4)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z) # _ang inline
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var i := clampf(1.0 - s, 0.0, 1.0) # inland()
	var inl := i + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	var dh: float = Vector2(x, z).distance_to(L.heart) / (radius * HEART_REACH) # _mount
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	var fen: bool = (L.fen as FastNoiseLite).get_noise_2d(x, z) > 0.08 # else marsh_weight is 0
	if h < WorldGen.KINGDOM_WATER + 1.0 or (h < 2.2 and inl < 0.06):
		# Low ground inland in a marsh is marsh (its hummocks), not beach.
		if fen and inl > 0.08 and h > WorldGen.KINGDOM_WATER - 0.2:
			var hill0: float = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * smoothstep(0.10, 0.30, i) * (1.0 - mount)
			if marsh_weight(L, x, z, i, hill0, mount) > 0.35:
				return "marsh"
		return "shore"
	if h > WorldGen.SNOW_LINE:
		# Old snow on the heart's peaks only; a pine hill's crest that high is bare rock.
		return "snow" if mount > 0.25 else "stone_hills"
	if mount > 0.25:
		var u := clampf((L.uplift as FastNoiseLite).get_noise_2d(x, z) * 0.85 + 0.5, 0.0, 1.0) # WorldGen._uplift
		if h > WorldGen.SNOW_LINE - 11.0 or (mount > 0.35 and h > 22.0 + 6.0 * u):
			return "stone_hills"
	var hill: float = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * smoothstep(0.10, 0.30, i) * (1.0 - mount) # hill_weight
	if fen and marsh_weight(L, x, z, i, hill, mount) > 0.35:
		return "marsh"
	if hill > 0.4:
		return "pine_hills"
	var m: float = (L.moist as FastNoiseLite).get_noise_2d(x, z)
	if inl < 0.32:
		return "forest" if m > 0.22 else "farmland"
	if inl < 0.6:
		return "forest" if m > -0.05 else "moor"
	return "moor" if m < 0.05 else "forest"




## What _biome3 makes of (x, z) once no rule about the ground's height applies: "wood" where it
## would be pine hills or forest, "field" where it would be farmland or moor, from the hills
## weight and the moisture bands alone, read without the ground. Every branch that reads the
## height ends in water, shore, marsh, snow or stone hills, so on "wood" the biome is never
## farmland or moor, and on "field" never forest or pine hills, at any height. "" on version 2
## (no promise). Scatters ask it before reading the ground for a spot they would keep only in a
## wood (ForestScatter) or only in a field (FloraSpots' wildflowers). Same sums in the same order
## as _biome3, so it agrees to the last bit (test_world_forest_rolls holds it).
static func wood_or_field(L: Dictionary, x: float, z: float) -> String:
	if int(L.get("v", 2)) < 3:
		return ""
	var m: float = (L.moist as FastNoiseLite).get_noise_2d(x, z)
	if m > 0.22:
		return "wood" # moist enough for a forest in every band, or pine hills
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var half: float = L.half
	var radius: float = L.radius
	var r: float = radius * (1.0 + 0.26 * (L.coast_n as FastNoiseLite).get_noise_2d(cos(a) * 1.4, sin(a) * 1.4)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z) # _ang inline
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var i := clampf(1.0 - s, 0.0, 1.0) # inland()
	var dh: float = Vector2(x, z).distance_to(L.heart) / (radius * HEART_REACH) # _mount
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	var hill: float = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * smoothstep(0.10, 0.30, i) * (1.0 - mount) # hill_weight
	if hill > 0.4:
		return "wood" # pine hills
	var inl := i + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	if inl < 0.32:
		return "field" # farmland: m > 0.22 was a forest, above
	if inl < 0.6:
		return "wood" if m > -0.05 else "field"
	return "field" if m < 0.05 else "wood"


## True only where _biome3 surely never says forest, pine hills, stone hills or snow at (x, z),
## found without reading the ground: wood_or_field's "field" (never forest or pine hills, at any
## height), away from the heart (_mount at most 0.25, so only ground over SNOW_LINE could make
## stone hills), and a ceiling over `_land3` there (plus its pads and bridges) under SNOW_LINE.
## False says nothing; a true is always right. For scatters that keep a try only in a wood or on
## the stony hills (FloraSpots' boulders): about half an island's land tries are such fields.
## It leans on how `_land3` is summed, as surely_dry does from below: change `_land3` and check
## this still holds (test_world_boulder_skip holds it against the real ground).
static func surely_field(L: Dictionary, x: float, z: float) -> bool:
	if int(L.get("v", 2)) < 3:
		return false
	var m: float = (L.moist as FastNoiseLite).get_noise_2d(x, z)
	if m > 0.22:
		return false # wood_or_field's first "wood"
	var radius: float = L.radius
	var dh: float = Vector2(x, z).distance_to(L.heart) / (radius * HEART_REACH) # _mount
	var mount := smoothstep(0.0, 1.0, 1.0 - dh)
	if mount > 0.25:
		return false # _biome3's stone hills by the heart need no snow line
	var p := Vector2(x, z) - (L.center as Vector2)
	var a := p.angle()
	var half: float = L.half
	var r: float = radius * (1.0 + 0.26 * (L.coast_n as FastNoiseLite).get_noise_2d(cos(a) * 1.4, sin(a) * 1.4)) + half * 0.08 * (L.bays as FastNoiseLite).get_noise_2d(x, z) # _ang inline
	var s := maxf(p.length() / maxf(r, 1.0), maxf(absf(x), absf(z)) / half / 0.95)
	var i := clampf(1.0 - s, 0.0, 1.0) # inland()
	var hill: float = smoothstep(0.02, 0.24, (L.hills as FastNoiseLite).get_noise_2d(x, z)) * smoothstep(0.10, 0.30, i) * (1.0 - mount) # hill_weight
	if hill > 0.4:
		return false # pine hills
	var inl := i + (L.wobble as FastNoiseLite).get_noise_2d(x * 1.3, z * 1.3) * 0.06
	if inl >= 0.6 and m >= 0.05 or inl >= 0.32 and inl < 0.6 and m > -0.05:
		return false # wood_or_field's other "wood"s
	# The ceiling: _land3's sum with each term at its most (uplift, the ridge and the knolls at
	# 1, the road's softening at none), then what can only lift it: a dune, a bridge's deck and
	# the pads. The marsh, the beach, the sea, lakes and rivers only pull it toward ground far
	# under the snow line.
	var bar := WorldGen.SNOW_LINE - CEIL_SLACK
	var swell: float = (L.swell as FastNoiseLite).get_noise_2d(x, z) * lerpf(V3_SWELL.x, V3_SWELL.y, smoothstep(0.05, 0.6, i))
	var top := 2.0 + V3_BASE_RISE * i + swell + hill * (V3_HILL_FLOOR + V3_HILL_PEAK) + mount * (V3_MOUNT.x + V3_MOUNT.y * 1.2)
	if top > bar:
		return false
	top += maxf((L.detail as FastNoiseLite).get_noise_2d(x, z), 0.0) * (1.0 + 3.0 * i)
	if L.has("dunes") and absf(s - V4_DUNE_AT) < V4_DUNE_HALF:
		top += V4_DUNE_H
	if top > bar:
		return false
	if L.has("bridges") and not (L.bridges as Array).is_empty():
		var br := bridge_at(L, x, z)
		if br.y > 0.0 and br.x > bar:
			return false
	if L.has("pad_grid"):
		for k in L.pad_grid.get(Vector2i(int(floor(x / WorldGen.PAD_CELL)), int(floor(z / WorldGen.PAD_CELL))), []):
			if float(L.pads[k].h) > bar:
				return false
	return true

# ---------------------------------------------------------------------------------------
# Water

static func _place_lakes(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var want := clampi(int(round(size * size / REF_AREA * 2.0)) + rng.randi_range(0, 1), 1, 4)
	var tries := 0
	while L.lakes.size() < want and tries < 300:
		tries += 1
		var r := rng.randf_range(26.0, 60.0)
		var p: Vector2 = L.center + Vector2.from_angle(rng.randf() * TAU) * L.radius * rng.randf_range(0.3, 0.75)
		var inl := inland(L, p.x, p.y)
		if inl < 0.25 or inl > 0.65:
			continue
		if land(L, p.x, p.y) > 16.0:
			continue
		var ok := true
		for l in L.lakes:
			if p.distance_to(l.center) < l.radius + r + 120.0:
				ok = false
		if ok:
			L.lakes.append({"center": p, "radius": r})


static func _place_rivers(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var want := 1 if size < 2000.0 else (2 if size < 3500.0 else 3)
	var base := rng.randf() * TAU
	for i in want:
		var a := base + TAU * float(i) / want + rng.randf_range(-0.5, 0.5)
		var src: Vector2 = L.heart + Vector2.from_angle(a + rng.randf_range(-0.4, 0.4)) * L.radius * rng.randf_range(0.25, 0.4)
		# The mouth: walk out along the angle until the sea.
		var mouth: Vector2 = L.center
		var dir := Vector2.from_angle(a)
		var r: float = L.radius * 0.5
		while r < L.half * 1.4:
			mouth = (L.center as Vector2) + dir * r
			if shape(L, mouth.x, mouth.y) > 1.04:
				break
			r += 8.0
		var length := src.distance_to(mouth)
		var n := maxi(8, int(length / 40.0))
		var d := (mouth - src) / maxf(length, 1.0)
		var side := Vector2(-d.y, d.x)
		var phase := rng.randf() * 1000.0
		var pts := PackedVector2Array()
		for k in n + 1:
			var t := float(k) / n
			var p := src.lerp(mouth, t)
			p += side * (L.wobble as FastNoiseLite).get_noise_2d(phase + t * 900.0, 0.0) * 1.6 * minf(90.0, length * 0.08) * sin(PI * t)
			pts.append(p)
		L.rivers.append(pts)
		WorldGen._stamp(L.river_d, pts, WorldGen.RIVER_CAP)
	L.river = L.rivers[0]


# ---------------------------------------------------------------------------------------
# Landings

static func _place_landings(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var n := clampi(int(round(size / 450.0)), 4, 8)
	var base := rng.randf() * TAU
	for i in n:
		var best := Vector2.INF
		for attempt in 40:
			var a := base + TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / n
			if attempt >= 12:
				a += rng.randf_range(-0.4, 0.4) * TAU / n
			var p := _beach_on_ray(L, a)
			if p == Vector2.INF:
				continue
			if _landing_ok(L, p):
				best = p
				break
		if best == Vector2.INF:
			continue
		L.landings.append(best)
		L.pads.append({"c": best, "r": LANDING_R, "blend": LANDING_BLEND, "h": maxf(land(L, best.x, best.y), 1.4)})


## The first dry beach spot walking out from the centre along angle `a`, a little inland of
## the waterline, or Vector2.INF if this stretch is a cliff.
static func _beach_on_ray(L: Dictionary, a: float) -> Vector2:
	var dir := Vector2.from_angle(a)
	var r: float = L.radius * 0.6
	var last_dry := Vector2.INF
	var last_r := 0.0
	while r < L.half * 1.4:
		var p: Vector2 = (L.center as Vector2) + dir * r
		var h := land(L, p.x, p.y)
		if h < WorldGen.KINGDOM_WATER + 0.3:
			if shape(L, p.x, p.y) > 0.95:
				break # the sea
			last_dry = Vector2.INF # a river or a lake: keep walking
		elif h < 4.5:
			if last_dry == Vector2.INF or r - last_r > 4.5:
				last_dry = p
			last_r = r
		else:
			last_dry = Vector2.INF
		r += 4.0
	if last_dry == Vector2.INF or r - last_r > 40.0:
		return Vector2.INF # a cliff coast, or no low ground by the water
	return (L.center as Vector2) + dir * maxf(last_r - 14.0, 0.0)


static func _landing_ok(L: Dictionary, p: Vector2) -> bool:
	if cliff(L, p.x, p.y) > 0.25:
		return false
	var h := land(L, p.x, p.y)
	if h < 0.6 or h > 5.0:
		return false
	if WorldGen._water_gap(p) < 30.0:
		return false
	for q in L.landings:
		if p.distance_to(q) < 200.0:
			return false
	return true


# ---------------------------------------------------------------------------------------
# Locations

## The plan: [kind, ...] with the must-haves first (deadliest first), then the random mix
## shuffled. Counts scale with the island's area and roll +-40%.
static func _plan(rng: RandomNumberGenerator, size: float) -> Array:
	var area := size * size / REF_AREA
	var musts: Array = []
	var extra: Array = []
	for g in [4, 3, 2, 1]:
		for kind in LOCATIONS:
			var e: Dictionary = LOCATIONS[kind]
			if int(e.grade) != g:
				continue
			var chance := float(e.get("chance", 1.0))
			var want := int(round(float(e.count) * area * rng.randf_range(0.6, 1.4)))
			if rng.randf() >= chance:
				want = 0
			if kind == "fallen_castle":
				want = 1 if size < 3500.0 else 2
			want = maxi(want, int(e.must))
			for i in want:
				(musts if i < int(e.must) else extra).append(kind)
	# Shuffle the extras with our own rng (Array.shuffle uses the global one).
	for i in range(extra.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = extra[i]
		extra[i] = extra[j]
		extra[j] = t
	return musts + extra


static func _place_locations(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id := 0
	for kind in _plan(rng, size):
		var e: Dictionary = LOCATIONS[kind]
		var site := _find_site(L, rng, kind, e, spacing)
		if site.is_empty():
			continue
		site.id = id
		_add_site(L, site)
		id += 1


static func _find_site(L: Dictionary, rng: RandomNumberGenerator, kind: String, e: Dictionary, spacing: float) -> Dictionary:
	var r := float(e.radius)
	var band: Array = e.band
	var near := str(e.near)
	for attempt in 500:
		var slack := attempt / 500.0 * 0.12 # widen the band a little when it's hard
		var p: Vector2
		if near == "river" and not L.rivers.is_empty():
			var line: PackedVector2Array = L.rivers[rng.randi() % L.rivers.size()]
			var k := rng.randi_range(1, line.size() - 2)
			var along := line[k + 1] - line[k]
			var off := Vector2(-along.y, along.x).normalized() * (r + rng.randf_range(12.0, 30.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			p = line[k] + off
		else:
			p = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * L.radius * sqrt(rng.randf()) * 1.05
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) - slack or inl > float(band[1]) + slack:
			continue
		if not _site_ok(L, p, r, int(e.grade), near, e.ground, spacing):
			continue
		return {"kind": kind, "grade": int(e.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU}
	return {}


static func _site_ok(L: Dictionary, p: Vector2, r: float, grade: int, near: String, ground: Array, spacing: float) -> bool:
	var h := land(L, p.x, p.y)
	if h < 1.5 or h > WorldGen.SNOW_LINE - 10.0:
		return false
	if shape(L, p.x, p.y) > 0.97:
		return false
	if not ground.is_empty() and not ground.has(biome_for(L, p.x, p.y, h)):
		return false
	var gap := WorldGen._water_gap(p)
	if near == "lake":
		pass # the caller measured the real shore (_place_landings_v4)
	elif near == "river":
		if gap < r + 4.0 or WorldGen._sample(L.river_d, p.x, p.y) > r + 45.0:
			return false
	elif gap < r + 8.0:
		return false
	if near == "shore":
		var sea := false
		for k in 8:
			var q := p + Vector2.from_angle(TAU * k / 8.0) * (r + 40.0)
			if land(L, q.x, q.y) < WorldGen.KINGDOM_WATER:
				sea = true
				break
		if not sea:
			return false
	for pad in L.pads:
		var g := spacing
		if grade >= 3 and int(pad.get("grade", 0)) >= 3:
			g = SPACING_HIGH * spacing / SPACING
		if p.distance_to(pad.c) < pad.r + r + g:
			return false
	var even := 6.0 + r * (0.12 + (V3_SITE_SLACK if int(L.get("v", 2)) >= 3 else 0.0))
	for k in 6:
		var q := p + Vector2.from_angle(TAU * k / 6.0) * r
		if absf(land(L, q.x, q.y) - h) > even:
			return false
	return true


static func _add_site(L: Dictionary, site: Dictionary) -> void:
	var c: Vector2 = site.pos
	var r: float = site.radius
	var ph := land(L, c.x, c.y)
	var blend := clampf(WorldGen._water_gap(c) - r - 2.0, 6.0, r * 0.8 + 14.0)
	L.pads.append({"c": c, "r": r, "blend": blend, "h": ph, "grade": site.grade})
	site.pos = Vector3(c.x, ph, c.y)
	L.ruins.append(site)


# ---------------------------------------------------------------------------------------
# Roads and carts

static func _place_roads(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	var pts: Array = []
	var grades: Array = []
	for q in L.landings:
		pts.append(q)
		grades.append(0)
	for s in L.ruins:
		pts.append(Vector2(s.pos.x, s.pos.z))
		grades.append(int(s.grade))
	var n := pts.size()
	if n < 2:
		return
	var cost := func(a: int, b: int) -> float:
		var pa: Vector2 = pts[a]
		var pb: Vector2 = pts[b]
		var wet := 0
		for k in range(1, 12):
			var q := pa.lerp(pb, k / 12.0)
			if land(L, q.x, q.y) < WorldGen.KINGDOM_WATER + 0.5:
				wet += 1
		return pa.distance_to(pb) * (1.0 + wet * 0.8)
	var linked := {0: true}
	var edges: Array = []
	while linked.size() < n:
		var best := [-1, -1, INF]
		for a in linked.keys():
			for b in n:
				if linked.has(b):
					continue
				var d: float = (pts[a] as Vector2).distance_to(pts[b])
				if d > best[2]:
					continue
				d = cost.call(a, b)
				if d < best[2]:
					best = [a, b, d]
		linked[best[1]] = true
		edges.append([best[0], best[1]])
	# One extra link closes a loop between two grade 2+ places, so the heart has two ways in.
	var extra := [-1, -1, INF]
	for a in n:
		for b in range(a + 1, n):
			if grades[a] < 2 or grades[b] < 2:
				continue
			var used := false
			for e in edges:
				if (e[0] == a and e[1] == b) or (e[0] == b and e[1] == a):
					used = true
			var d: float = (pts[a] as Vector2).distance_to(pts[b])
			if not used and d < extra[2] and d < L.half * 0.6:
				extra = [a, b, d]
	if extra[0] >= 0:
		edges.append([extra[0], extra[1]])
	for e in edges:
		var line := WorldGen._road_line(rng, pts[e[0]], pts[e[1]])
		L.roads.append(line)
		var track: bool = grades[e[0]] == 1 or grades[e[1]] == 1
		L.road_kinds.append("track" if track else "king")
		WorldGen._stamp(L.road_d, line, WorldGen.ROAD_CAP)


## Version 4's bridges: walks every road a metre at a time and puts one over each stretch where
## it runs in a river (inside the river's half width and a little more), from BRIDGE_REACH
## before the water to BRIDGE_REACH after it. Each is {a, b: Vector2 (its ends on the banks),
## ha, hb: the banks' heights there}; set last, so nothing placed before it sees a bridge.
static func _place_bridges(L: Dictionary) -> void:
	var out: Array = []
	var wet_at := WorldGen.RIVER_HALF_WIDTH + 1.5
	for line in L.roads:
		var pts := line as PackedVector2Array
		var start := Vector2.INF
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var n := maxi(1, int(ceil(a.distance_to(b))))
			for k in n:
				var p := a.lerp(b, float(k) / float(n))
				var wet := WorldGen._sample(L.river_d, p.x, p.y) < wet_at and land(L, p.x, p.y) < WorldGen.KINGDOM_WATER + 0.5
				if wet and start == Vector2.INF:
					start = p
				elif not wet and start != Vector2.INF:
					var dir := (p - start).normalized()
					var span := start.distance_to(p)
					if span > 2.0 and span < BRIDGE_MAX and dir != Vector2.ZERO:
						var e0 := _dry_end(L, start, -dir)
						var e1 := _dry_end(L, p, dir)
						out.append({"a": e0, "b": e1, "ha": land(L, e0.x, e0.y), "hb": land(L, e1.x, e1.y)})
					start = Vector2.INF
	L.bridges = out


## From where a road leaves the water, BRIDGE_REACH on and then on again until the bank stands
## clear of the water (BRIDGE_DRY over it), at most BRIDGE_REACH + 15 m: where a bridge's end
## sits on the ground.
static func _dry_end(L: Dictionary, p: Vector2, dir: Vector2) -> Vector2:
	var e := p + dir * BRIDGE_REACH
	for i in 15:
		if land(L, e.x, e.y) >= WorldGen.KINGDOM_WATER + BRIDGE_DRY:
			break
		e += dir
	return e


## The bridge deck over (x, z): x is the deck's height, y how much of the land rises to it (1
## on the deck, falling to 0 just past its edge); (-INF, 0) off every bridge.
static func bridge_at(L: Dictionary, x: float, z: float) -> Vector2:
	for br in L.bridges:
		var a: Vector2 = br.a
		var b: Vector2 = br.b
		var ab := b - a
		var len2 := ab.length_squared()
		var t := (Vector2(x, z) - a).dot(ab) / len2
		if t < 0.0 or t > 1.0:
			continue
		var side := absf((Vector2(x, z) - a).cross(ab)) / sqrt(len2)
		if side > BRIDGE_HALF + 0.4:
			continue
		# Up from each bank to its height over the water in the first and last third, level between.
		var low := minf(float(br.ha), float(br.hb))
		var top := maxf(WorldGen.KINGDOM_WATER + BRIDGE_CLEAR, low)
		var deck := maxf(lerpf(float(br.ha), float(br.hb), t), lerpf(low, top, smoothstep(0.0, 0.3, minf(t, 1.0 - t))))
		var k := 1.0 - smoothstep(BRIDGE_HALF - 0.3, BRIDGE_HALF + 0.4, side)
		return Vector2(deck, k)
	return Vector2(-INF, 0.0)


## Version 4's small finds (FINDS), spread over the land between the places: on firm ground,
## off the water, away from spawn and FIND_GAP clear of every other pad. The kinds take turns,
## so every island has some of each.
static func _place_windmills(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 23
	var want := maxi(1, int(round(float(WINDMILL.count) * size * size / REF_AREA)))
	var r: float = WINDMILL.radius
	var band: Array = WINDMILL.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_rise := -INF
		var looked := 0
		for attempt in 400:
			if looked >= WINDMILL_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 120.0:
				continue
			if not _site_ok(L, p, r, 2, "", WINDMILL.ground, spacing):
				continue
			looked += 1
			# How far it stands over the ground 60 m round: a mill wants the wind.
			var h := land(L, p.x, p.y)
			var around := 0.0
			for k in 8:
				var q := p + Vector2.from_angle(TAU * k / 8.0) * 60.0
				around += land(L, q.x, q.y)
			var rise := h - around / 8.0
			if rise > best_rise:
				best_rise = rise
				best = p
		if best == Vector2.INF:
			continue
		_add_site(L, {"id": id, "kind": WINDMILL.kind, "grade": int(WINDMILL.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1


static func _place_beacons(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6271 + 41
	var want := maxi(1, int(round(float(BEACON.count) * size * size / REF_AREA)))
	var r: float = BEACON.radius
	var band: Array = BEACON.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_h := -INF
		var looked := 0
		for attempt in 600:
			if looked >= BEACON_LOOK:
				break
			var a := rng.randf() * TAU
			if smoothstep(0.18, 0.45, _ang(L.cliff_n, a)) < float(BEACON.cliff):
				continue # a beach here, not a cliff
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(a) * float(L.radius) * rng.randf_range(0.7, 1.0)
			var s := shape(L, p.x, p.y)
			if s < float(band[0]) or s > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if not _site_ok(L, p, r, 2, "", [], spacing) or not _knoll_ok(L, p, r):
				continue
			looked += 1
			var h := land(L, p.x, p.y)
			if h > best_h:
				best_h = h
				best = p
		if best == Vector2.INF:
			continue
		# The door faces inland, the beacon's back to the sea.
		var inward := ((L.center as Vector2) - best).angle()
		var site := {"id": id, "kind": BEACON.kind, "grade": int(BEACON.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - inward} # the pad's +z inland
		_add_site(L, site)
		# A knoll: the pad stands BEACON_LIFT over the land and falls back over BEACON_BLEND,
		# short of any river or lake, so the tower reads as guarding the sea.
		var pad: Dictionary = L.pads[L.pads.size() - 1]
		pad.h = float(pad.h) + BEACON_LIFT
		pad.blend = minf(BEACON_BLEND, maxf(float(pad.blend), WorldGen._water_gap(best) - r - 2.0))
		site.pos = Vector3(best.x, float(pad.h), best.y)
		id += 1


## A beacon's knoll fits here: all round its foot is land, and the sea is close seaward.
static func _knoll_ok(L: Dictionary, p: Vector2, r: float) -> bool:
	var foot := r + BEACON_BLEND + 4.0
	for k in 8:
		var q := p + Vector2.from_angle(TAU * k / 8.0) * foot
		if land(L, q.x, q.y) < 0.8:
			return false
	var out := (p - (L.center as Vector2)).normalized()
	var q := p + out * (foot + BEACON_SEA)
	return land(L, q.x, q.y) < WorldGen.KINGDOM_WATER


static func _place_orchards(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 3571 + 17
	var want := maxi(1, int(round(float(ORCHARD.count) * size * size / REF_AREA)))
	var r: float = ORCHARD.radius
	var band: Array = ORCHARD.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 300:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 120.0:
			continue
		if not _site_ok(L, p, r, 1, "", ORCHARD.ground, spacing):
			continue
		_add_site(L, {"id": id, "kind": ORCHARD.kind, "grade": int(ORCHARD.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1


static func _place_quarries(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 2741 + 59
	var want := maxi(1, int(round(float(QUARRY.count) * size * size / REF_AREA)))
	var r: float = QUARRY.radius
	var band: Array = QUARRY.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_rise := -INF
		var best_up := Vector2.UP
		var looked := 0
		for attempt in 600:
			if looked >= QUARRY_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if not _site_ok(L, p, r, 2, "", QUARRY.ground, spacing):
				continue
			looked += 1
			# The hill it is cut into: the steepest rise QUARRY_BACK out, of 12 ways round.
			var h := land(L, p.x, p.y)
			for k in 12:
				var u := Vector2.from_angle(TAU * k / 12.0)
				var q := p + u * QUARRY_BACK
				var rise := land(L, q.x, q.y) - h
				if rise > best_rise:
					best_rise = rise
					best = p
					best_up = u
		if best == Vector2.INF:
			continue
		# Local +z (the face) into the hill: (0, 1).rotated(-rot) == best_up.
		_add_site(L, {"id": id, "kind": QUARRY.kind, "grade": int(QUARRY.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - best_up.angle()})
		id += 1


static func _place_deserters(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 1847 + 71
	var want := maxi(1, int(round(float(DESERTERS.count) * size * size / REF_AREA)))
	var r: float = DESERTERS.radius
	var band: Array = DESERTERS.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 400:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 200.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < WorldGen.ROAD_CAP - 0.5:
			continue # within sight of a road: they would have been found
		if not _site_ok(L, p, r, 2, "", DESERTERS.ground, spacing):
			continue
		_add_site(L, {"id": id, "kind": DESERTERS.kind, "grade": int(DESERTERS.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1


## The distance from p to the nearest wet sand or sea (outline shape 0.975 and up, which v4
## leaves as v3 made it), marched out 16 ways in 2 m steps up to `reach`.
static func _wet_sand_gap(L: Dictionary, p: Vector2, reach: float) -> float:
	var best := reach
	for k in 16:
		var u := Vector2.from_angle(TAU * k / 16.0)
		var d := 0.0
		while d < best:
			var q := p + u * d
			if shape(L, q.x, q.y) >= 0.975:
				best = d
				break
			d += 2.0
	return best


## The spots by the sea (fishing villages, wrecks, salt pans, smugglers' caches) draw their
## candidates from the whole island and keep one only if `_wet_sand_gap` finds the sea's wet
## sand within `reach`. Most candidates lie far inland, and `_site_ok`'s shore ring spent about
## 0.4 s of every v4 landing turning them away, eight land reads each. `_surely_off_sea` turns
## them away first, from a ceiling on `shape` over the whole disc of `reach` round p: true only
## where no point within `reach` can reach the wet sand's 0.975, so it never turns away a spot
## the old checks kept, and every rng draw and every place stays bit for bit as it was
## (test_world_sea_spots_speed). False says nothing. It leans on how `shape` is summed (the
## coast noise round the centre, the bays noise, the square's edge); change `shape` and check
## this still holds. SEA_SKIP off is the old way, for that test.
static var SEA_SKIP := true
const WET_SHAPE := 0.975 ## the outline shape where `_wet_sand_gap` meets the wet sand
const COAST_BINS := 2048 ## angle bins in `_coast_floor`'s table
## A ceiling on how steep one octave of FastNoiseLite's smooth simplex gets at frequency 1
## (measured: 4.7 over two million points on forty seeds; 6 leaves room).
const NOISE_SLOPE := 6.0


## A ceiling on how fast `n` changes per unit of its input: each octave's slope at most
## NOISE_SLOPE times its frequency, weighted as the fractal sums them (a fractal is scaled by
## one over the sum of its octaves' amplitudes).
static func noise_slope(n: FastNoiseLite) -> float:
	if n.fractal_type == FastNoiseLite.FRACTAL_NONE:
		return NOISE_SLOPE * n.frequency
	var amp := 1.0
	var freq := 1.0
	var amps := 0.0
	var sum := 0.0
	for i in n.fractal_octaves:
		amps += amp
		sum += amp * freq
		amp *= n.fractal_gain
		freq *= n.fractal_lacunarity
	return NOISE_SLOPE * n.frequency * sum / amps


## `_coast_floor(L)`, made once per island layout and kept while the same layout is asked (the
## beach ring asks for it thousands of times while an island is built). Kept here, not in `L`,
## so the layout snapshot and the island file never change shape.
static var _coast_floor_L: Dictionary = {}
static var _coast_floor_n: FastNoiseLite = null
static var _coast_floor_tab := PackedFloat32Array()
static func _coast_floor_of(L: Dictionary) -> PackedFloat32Array:
	if not is_same(L, _coast_floor_L) or not is_same(L.coast_n, _coast_floor_n) or _coast_floor_tab.is_empty():
		_coast_floor_tab = _coast_floor(L)
		_coast_floor_L = L
		_coast_floor_n = L.coast_n
	return _coast_floor_tab


## A floor under the coast noise (`_ang(L.coast_n, a)`) in each of COAST_BINS equal angle bins
## from -PI: the least of its reads at both ends and the middle, less the most it can dip
## between them (a quarter bin of arc on the noise's circle of radius 1.4, at its slope).
static func _coast_floor(L: Dictionary) -> PackedFloat32Array:
	var n: FastNoiseLite = L.coast_n
	var w := TAU / COAST_BINS
	var dip := noise_slope(n) * 1.4 * w * 0.25
	var out := PackedFloat32Array()
	out.resize(COAST_BINS)
	var prev := _ang(n, -PI)
	for i in COAST_BINS:
		var a := -PI + w * i
		var mid := _ang(n, a + w * 0.5)
		var nxt := _ang(n, a + w)
		out[i] = minf(prev, minf(mid, nxt)) - dip
		prev = nxt
	return out


## True only if no point within `reach` of p has an outline `shape` of WET_SHAPE or more, so
## `_wet_sand_gap(L, p, reach)` is surely `reach`: the far end of the disc from the centre, over
## the least the island's radius can be on the disc (the coast noise's floor across the disc's
## angles, the bays noise's read at p less its slope times `reach`), and the square's edge.
## `coast` is `_coast_floor(L)`.
static func _surely_off_sea(L: Dictionary, coast: PackedFloat32Array, p: Vector2, reach: float) -> bool:
	if not SEA_SKIP:
		return false
	var half: float = L.half
	if (maxf(absf(p.x), absf(p.y)) + reach) / half / 0.95 >= WET_SHAPE - 1e-4:
		return false
	var o := p - (L.center as Vector2)
	var far := o.length()
	if far <= reach:
		return false
	var span := asin(reach / far)
	var w := TAU / COAST_BINS
	var a := o.angle()
	var lo := int(floor((a - span + PI) / w)) - 1
	var hi := int(floor((a + span + PI) / w)) + 1
	var least := INF
	for i in range(lo, hi + 1):
		least = minf(least, coast[posmod(i, COAST_BINS)])
	var bays: FastNoiseLite = L.bays
	var b := bays.get_noise_2d(p.x, p.y) - noise_slope(bays) * reach
	var r: float = L.radius * (1.0 + 0.26 * least) + half * 0.08 * b
	if r <= 1.0:
		return false
	return (far + reach) / r < WET_SHAPE - 1e-4


static func _place_fishing_villages(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 3571 + 89
	var want := maxi(1, int(round(float(FISHING_VILLAGE.count) * size * size / REF_AREA)))
	var r: float = FISHING_VILLAGE.radius
	var band: Array = FISHING_VILLAGE.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var reach := r + 60.0
	var coast := _coast_floor(L)
	var id: int = L.ruins.size()
	for n in want:
		# Of FISHING_LOOK spots by the sea, the one standing furthest back from the wet sand, so
		# the pad's blend can end before it and the waterline stays v3's.
		var best := Vector2.INF
		var best_wet := -INF
		var looked := 0
		for attempt in 2000:
			if looked >= FISHING_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if _surely_off_sea(L, coast, p, reach):
				continue # nowhere near the sea: the checks below would turn it away
			if not _site_ok(L, p, r, 2, "shore", [], spacing):
				continue
			var wet := _wet_sand_gap(L, p, reach)
			if wet >= reach:
				continue # a lake's shore, not the sea's
			looked += 1
			if wet > best_wet:
				best_wet = wet
				best = p
		if best == Vector2.INF:
			continue
		# Face the sea: local +z toward the nearest wet sand.
		var sea := Vector2.DOWN
		var near := INF
		for k in 16:
			var u := Vector2.from_angle(TAU * k / 16.0)
			var d := 0.0
			while d < near:
				var q := best + u * d
				if shape(L, q.x, q.y) >= 0.975:
					near = d
					sea = u
					break
				d += 2.0
		_add_site(L, {"id": id, "kind": FISHING_VILLAGE.kind, "grade": int(FISHING_VILLAGE.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - sea.angle()})
		var pad: Dictionary = L.pads[L.pads.size() - 1]
		pad.blend = clampf(best_wet - r - 1.0, 2.0, float(pad.blend)) # end before the wet sand
		id += 1


static func _place_manors(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 2459 + 97
	var want := maxi(1, int(round(float(MANOR.count) * size * size / REF_AREA)))
	var r: float = MANOR.radius
	var band: Array = MANOR.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 400:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 250.0:
			continue
		if not _site_ok(L, p, r, 3, "", MANOR.ground, spacing):
			continue
		_add_site(L, {"id": id, "kind": MANOR.kind, "grade": int(MANOR.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1


static func _place_drowned_chapels(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4441 + 113
	var want := maxi(1, int(round(float(DROWNED.count) * size * size / REF_AREA)))
	var r: float = DROWNED.radius
	var band: Array = DROWNED.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for ground in [["marsh"], ["forest", "farmland"]]:
		var placed := 0
		for attempt in want * 1200:
			if placed >= want:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 180.0:
				continue
			if not _site_ok(L, p, r, 2, "", ground, spacing):
				continue
			_add_site(L, {"id": id, "kind": DROWNED.kind, "grade": int(DROWNED.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			id += 1
			placed += 1
		if placed >= want:
			return


## Old mottes: a raised earth mound, its flat top ringed with stakes round a stone keep, out in
## the farmland or moor. The pad itself is the mound: lifted MOTTE_LIFT over the land and falling
## back over MOTTE_BLEND, kept off rivers and lakes like every pad.
static func _place_mottes(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5501 + 173
	var want := maxi(1, int(round(float(MOTTE.count) * size * size / REF_AREA)))
	var r: float = MOTTE.radius
	var band: Array = MOTTE.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 1500:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 300.0:
			continue
		if WorldGen._water_gap(p) < r + MOTTE_BLEND + 4.0:
			continue # the mound's foot must stay dry
		if WorldGen._sample(L.road_d, p.x, p.y) < r + MOTTE_BLEND + 2.0:
			continue # no road runs up and over it
		if not _site_ok(L, p, r, 2, "", MOTTE.ground, spacing):
			continue
		var site := {"id": id, "kind": MOTTE.kind, "grade": int(MOTTE.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU}
		_add_site(L, site)
		var pad: Dictionary = L.pads[L.pads.size() - 1]
		pad.h = float(pad.h) + MOTTE_LIFT
		pad.blend = MOTTE_BLEND
		site.pos = Vector3(p.x, float(pad.h), p.y)
		id += 1
		placed += 1


## A bailey for each motte, on whichever side of the mound the land lies most level and nearest
## the mound's own foot, dry and off the roads. The motte turns to face it, so its gate looks down on the yard; the yard's local -z
## is toward the mound and its outer gate at +z. A motte with no such side stands alone.
static func _place_baileys(L: Dictionary, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6029 + 223
	var r: float = BAILEY.radius
	L.clearings = []
	for motte in L.ruins.duplicate():
		if str(motte.kind) != str(MOTTE.kind):
			continue
		var c := Vector2(motte.pos.x, motte.pos.z)
		var turn := rng.randf() * TAU
		var layout_seed := rng.randi() & 0x7FFFFFFF
		var best := Vector2.INF
		var least := INF
		for k in 24:
			var p := c + Vector2.from_angle(turn + TAU * k / 24.0) * BAILEY_OUT
			var step := _bailey_step(L, p, c, r)
			if step > BAILEY_STEP:
				continue
			# Level ground first, then the side the mound falls away from least: an easy climb.
			var bad := step + BAILEY_CLIMB * absf(float(motte.pos.y) - MOTTE_LIFT - land(L, p.x, p.y))
			if bad < least:
				least = bad
				best = p
		if best == Vector2.INF:
			continue
		var away := (best - c).normalized()
		motte.rot = PI * 0.5 - away.angle()
		_add_site(L, {"id": L.ruins.size(), "kind": BAILEY.kind, "grade": int(BAILEY.grade), "pos": best, "radius": r,
			"layout_seed": layout_seed, "rot": PI * 0.5 - away.angle()})
		(L.pads[-1] as Dictionary).blend = BAILEY_BLEND
		# The stair up to the keep's gate (RuinLayout.bailey) crosses the gap between the two pads.
		var mid := c + away * (float(MOTTE.radius) + BAILEY_OUT - r) * 0.5
		L.clearings.append({"pos": Vector3(mid.x, 0.0, mid.y), "radius": STAIR_CLEAR})


## How far the land round a bailey's edge at `p` strays from its middle, in metres (the side
## against the mound at `c` left out), or INF where the yard can't stand: wet, on a road, on the
## snow or against another pad.
static func _bailey_step(L: Dictionary, p: Vector2, c: Vector2, r: float) -> float:
	var h := land(L, p.x, p.y)
	if h < 1.5 or h > WorldGen.SNOW_LINE - 10.0 or shape(L, p.x, p.y) > 0.97:
		return INF
	if WorldGen._water_gap(p) < r + BAILEY_BLEND + 2.0 or WorldGen._sample(L.road_d, p.x, p.y) < r + BAILEY_BLEND + 2.0:
		return INF
	for pad in L.pads:
		if (pad.c as Vector2) != c and p.distance_to(pad.c) < float(pad.r) + float(pad.blend) + r + BAILEY_BLEND:
			return INF
	var step := 0.0
	for k in 12:
		var q := p + Vector2.from_angle(TAU * k / 12.0) * (r + BAILEY_BLEND)
		if q.distance_to(c) > float(MOTTE.radius) + MOTTE_BLEND:
			step = maxf(step, absf(land(L, q.x, q.y) - h))
	return step


## Mountain refuges: a stone hut on the highest good ground of the hills, the last shelter below
## the snow (_site_ok keeps every pad 10 m under WorldGen.SNOW_LINE). Of REFUGE_LOOK spots on
## stone or pine hills, the highest wins; no road comes up here.
static func _place_refuges(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5591 + 179
	var want := maxi(1, int(round(float(REFUGE.count) * size * size / REF_AREA)))
	var r: float = REFUGE.radius
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_h := -INF
		var looked := 0
		for attempt in 4000:
			if looked >= REFUGE_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			if p.distance_to(L.spawn) < 300.0 or WorldGen._sample(L.road_d, p.x, p.y) < r + 10.0:
				continue
			if not _site_ok(L, p, r, 1, "", REFUGE.ground, spacing):
				continue
			looked += 1
			var h := land(L, p.x, p.y)
			if h > best_h:
				best_h = h
				best = p
		if best == Vector2.INF:
			continue
		# The door turned down the slope, toward the way up.
		_add_site(L, {"id": id, "kind": REFUGE.kind, "grade": int(REFUGE.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - _downhill(L, best)})
		id += 1


## The angle (x, z plane) straight down the slope at p, from the land before the pads.
static func _downhill(L: Dictionary, p: Vector2) -> float:
	var e := 3.0
	var gx := land(L, p.x + e, p.y) - land(L, p.x - e, p.y)
	var gz := land(L, p.x, p.y + e) - land(L, p.x, p.y - e)
	var g := Vector2(-gx, -gz)
	return g.angle() if g.length() > 0.001 else 0.0
## Roadblocks: a barricade thrown across a road on a straight stretch, the road running through
## the site's heart along its local +x, the guards' camp on the -z verge.
static func _place_roadblocks(L: Dictionary, seed: int, size: float) -> void:
	if L.roads.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5443 + 167
	var want := maxi(1, int(round(float(ROADBLOCK.count) * size * size / REF_AREA)))
	var r: float = ROADBLOCK.radius
	var band: Array = ROADBLOCK.band
	var spacing := ROADBLOCK_GAP * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 600:
		if placed >= want:
			break
		var line: PackedVector2Array = L.roads[rng.randi() % L.roads.size()]
		if line.size() < 5:
			continue
		var i := rng.randi_range(2, line.size() - 3)
		var d := (line[i + 1] - line[i - 1]).normalized()
		var d_wide := (line[i + 2] - line[i - 2]).normalized()
		if absf(d.angle_to(d_wide)) > ROADBLOCK_BEND or absf((line[i] - line[i - 1]).angle_to(line[i + 1] - line[i])) > ROADBLOCK_BEND:
			continue
		var p := line[i]
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 250.0:
			continue
		if not _site_ok(L, p, r, 2, "", [], spacing):
			continue
		var rot := -d.angle() # local +x along the road
		if rng.randf() < 0.5:
			rot += PI
		_add_site(L, {"id": id, "kind": ROADBLOCK.kind, "grade": int(ROADBLOCK.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rot})
		id += 1
		placed += 1


## Lake landings: a fisher's boathouse on a lake's shore, its jetty (the pad's +z) running out
## over the water. A spot is found by walking out from a lake's heart to where the land comes
## up out of the water, then LANDING_SHORE metres on past the pad's edge; the jetty points back
## along that line, so it always reaches the water. The pad's blend stops short of the shore.
static func _place_landings_v4(L: Dictionary, seed: int, size: float) -> void:
	if L.lakes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5653 + 181
	var want := mini(L.lakes.size(), maxi(1, int(round(float(LANDING.count) * size * size / REF_AREA))))
	var r: float = LANDING.radius
	var spacing := LANDING_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var water := WorldGen.water_level()
	var placed := 0
	for attempt in LANDING_LOOK * 8:
		if placed >= want:
			break
		var lake: Dictionary = L.lakes[rng.randi() % L.lakes.size()]
		var out := Vector2.from_angle(rng.randf() * TAU)
		var c: Vector2 = lake.center
		var shore := -1.0
		var d := float(lake.radius) * 0.4
		while d < float(lake.radius) * LAKE_REACH + 6.0:
			if land(L, c.x + out.x * d, c.y + out.y * d) > water + 0.2:
				shore = d
				break
			d += 1.0
		if shore < 0.0:
			continue
		var p := c + out * (shore + r + LANDING_SHORE)
		if p.distance_to(L.spawn) < 150.0 or WorldGen._sample(L.road_d, p.x, p.y) < r + 4.0:
			continue
		if WorldGen._sample(L.river_d, p.x, p.y) < r + 20.0:
			continue
		if not _site_ok(L, p, r, 1, "lake", [], spacing):
			continue
		_add_site(L, {"id": L.ruins.size(), "kind": LANDING.kind, "grade": int(LANDING.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - (-out).angle()})
		(L.pads[-1] as Dictionary).blend = LANDING_SHORE - 2.0
		placed += 1


static func _place_gallows(L: Dictionary, seed: int, size: float) -> void:
	if L.roads.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4643 + 127
	var want := maxi(1, int(round(float(GALLOWS.count) * size * size / REF_AREA)))
	var r: float = GALLOWS.radius
	var band: Array = GALLOWS.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var half := WorldGen.ROAD_HALF_WIDTH
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 600:
		if placed >= want:
			break
		var line: PackedVector2Array = L.roads[rng.randi() % L.roads.size()]
		if line.size() < 3:
			continue
		var i := rng.randi_range(1, line.size() - 2)
		var d := (line[i + 1] - line[i - 1]).normalized()
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var rot := -d.angle() # local +x along the road
		if side < 0.0:
			rot += PI
		# Local +z is (0, 1).rotated(-rot): the road's side of the site.
		var toward := Vector2(0.0, 1.0).rotated(-rot)
		var p := line[i] - toward * GALLOWS_ROAD
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 120.0:
			continue
		if not _site_ok(L, p, r, 1, "", [], spacing):
			continue
		# The road runs past the front, and no road runs through the gallows itself.
		if WorldGen._sample(L.road_d, p.x + toward.x * GALLOWS_ROAD, p.y + toward.y * GALLOWS_ROAD) > half + 1.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < half + 4.0:
			continue
		_add_site(L, {"id": id, "kind": GALLOWS.kind, "grade": int(GALLOWS.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rot})
		id += 1
		placed += 1


static func _place_plague_hamlets(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4919 + 137
	var want := maxi(1, int(round(float(PLAGUE.count) * size * size / REF_AREA)))
	var r: float = PLAGUE.radius
	var band: Array = PLAGUE.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	# Out in the farmland or the forest, well away from spawn: the hamlet the kingdom shut in.
	for ground in [["farmland", "forest"], []]:
		var placed := 0
		for attempt in want * 1500:
			if placed >= want:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 400.0:
				continue
			if not _site_ok(L, p, r, int(PLAGUE.grade), "", ground, spacing):
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 2.0: # the cordon stands off the road
				continue
			_add_site(L, {"id": id, "kind": PLAGUE.kind, "grade": int(PLAGUE.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			id += 1
			placed += 1
		if placed >= want:
			return


static func _place_smithies(L: Dictionary, seed: int, size: float) -> void:
	if L.roads.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4783 + 131
	var want := maxi(1, int(round(float(SMITHY.count) * size * size / REF_AREA)))
	var r: float = SMITHY.radius
	var band: Array = SMITHY.band
	# Half the usual gap: a smith worked the road between places, often in sight of the next.
	var spacing := SMITHY_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var half := WorldGen.ROAD_HALF_WIDTH
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 1500:
		if placed >= want:
			break
		var line: PackedVector2Array = L.roads[rng.randi() % L.roads.size()]
		if line.size() < 3:
			continue
		var i := rng.randi_range(1, line.size() - 2)
		var d := (line[i + 1] - line[i - 1]).normalized()
		var rot := -d.angle() # local +x along the road
		if rng.randf() < 0.5:
			rot += PI
		var toward := Vector2(0.0, 1.0).rotated(-rot) # local +z: the road's side
		var p := line[i] - toward * SMITHY_ROAD
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
			continue
		if not _site_ok(L, p, r, 2, "", [], spacing):
			continue
		# The road runs past the forge's open front, and no road runs through the yard.
		if WorldGen._sample(L.road_d, p.x + toward.x * SMITHY_ROAD, p.y + toward.y * SMITHY_ROAD) > half + 1.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < SMITHY_ROAD - 1.5:
			continue
		_add_site(L, {"id": id, "kind": SMITHY.kind, "grade": int(SMITHY.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rot})
		id += 1
		placed += 1


static func _place_burning_grounds(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4219 + 107
	var want := maxi(1, int(round(float(BURNING.count) * size * size / REF_AREA)))
	var r: float = BURNING.radius
	var band: Array = BURNING.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 800:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 220.0:
			continue
		if not _site_ok(L, p, r, 2, "", BURNING.ground, spacing):
			continue
		_add_site(L, {"id": id, "kind": BURNING.kind, "grade": int(BURNING.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1


static func _place_hermitages(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5153 + 149
	var want := maxi(1, int(round(float(HERMITAGE.count) * size * size / REF_AREA)))
	var r: float = HERMITAGE.radius
	var band: Array = HERMITAGE.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for pass_i in 2:
		# Away from the roads first; on a small island with roads everywhere, anywhere high.
		var road_min := HERMITAGE_ROAD if pass_i == 0 else 0.0
		for attempt in want * 800:
			if placed >= want:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 200.0:
				continue
			if road_min > 0.0 and WorldGen._sample(L.road_d, p.x, p.y) < road_min:
				continue
			if not _site_ok(L, p, r, 1, "", HERMITAGE.ground, spacing):
				continue
			_add_site(L, {"id": id, "kind": HERMITAGE.kind, "grade": int(HERMITAGE.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			id += 1
			placed += 1


## Holy wells: just off a road, so pilgrims could step aside to the spring, on low green ground;
## where no road comes near enough, anywhere in the band.
static func _place_holy_wells(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5381 + 163
	var want := maxi(1, int(round(float(HOLY_WELL.count) * size * size / REF_AREA)))
	var r: float = HOLY_WELL.radius
	var band: Array = HOLY_WELL.band
	var spacing := HOLY_WELL_GAP * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	var placed := 0
	for pass_i in 2:
		for attempt in want * 800:
			if placed >= want:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			var road := WorldGen._sample(L.road_d, p.x, p.y)
			if road < r + 3.0 or (pass_i == 0 and road > HOLY_WELL_ROAD):
				continue
			if not _site_ok(L, p, r, 1, "", HOLY_WELL.ground, spacing):
				continue
			# The roof's open side (+z) toward the road it served.
			var toward := _downhill_to_road(L, p)
			_add_site(L, {"id": id, "kind": HOLY_WELL.kind, "grade": int(HOLY_WELL.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - toward})
			id += 1
			placed += 1


## The angle from p toward the nearest road, down road_d's slope (the raster's gradient).
static func _downhill_to_road(L: Dictionary, p: Vector2) -> float:
	var e := 2.0
	var gx := WorldGen._sample(L.road_d, p.x + e, p.y) - WorldGen._sample(L.road_d, p.x - e, p.y)
	var gz := WorldGen._sample(L.road_d, p.x, p.y + e) - WorldGen._sample(L.road_d, p.x, p.y - e)
	var g := Vector2(-gx, -gz)
	return g.angle() if g.length() > 0.001 else 0.0

static func _place_stone_circles(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5303 + 157
	var want := maxi(1, int(round(float(CIRCLE.count) * size * size / REF_AREA)))
	var r: float = CIRCLE.radius
	var band: Array = CIRCLE.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_h := -INF
		var looked := 0
		for attempt in 3000:
			if looked >= CIRCLE_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 200.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 6.0:
				continue
			if not _site_ok(L, p, r, 1, "", CIRCLE.ground, spacing):
				continue
			looked += 1
			var h := land(L, p.x, p.y)
			if h > best_h:
				best_h = h
				best = p
		if best == Vector2.INF:
			continue
		_add_site(L, {"id": id, "kind": CIRCLE.kind, "grade": int(CIRCLE.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1


static func _place_wrecks(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5227 + 151
	var want := maxi(1, int(round(float(WRECK.count) * size * size / REF_AREA)))
	var r: float = WRECK.radius
	var band: Array = WRECK.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var reach := r + 60.0
	var coast := _coast_floor(L)
	var id: int = L.ruins.size()
	for n in want:
		# Of WRECK_LOOK spots by the sea, the one nearest the wet sand that still leaves the pad
		# room to blend out before it (WRECK_WET), so the hull lies on the beach and the waterline
		# stays v3's.
		var best := Vector2.INF
		var best_wet := INF
		for pass_i in 2:
			# On the beach itself first; an island whose beaches are all too narrow takes the
			# ground behind one.
			var ground: Array = ["shore"] if pass_i == 0 else []
			var looked := 0
			for attempt in 2000:
				if looked >= WRECK_LOOK:
					break
				var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
				var inl := inland(L, p.x, p.y)
				if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
					continue
				if _surely_off_sea(L, coast, p, reach):
					continue # nowhere near the sea: the checks below would turn it away
				if not _site_ok(L, p, r, 2, "shore", ground, spacing):
					continue
				var wet := _wet_sand_gap(L, p, reach)
				if wet >= reach:
					continue # a lake's shore, not the sea's
				if wet < r + WRECK_WET:
					continue
				looked += 1
				if wet < best_wet:
					best_wet = wet
					best = p
			if best != Vector2.INF:
				break
		if best == Vector2.INF:
			continue
		# Face the sea: local +z toward the nearest wet sand, so the keel (local x) runs along the beach.
		var sea := Vector2.DOWN
		var near := INF
		for k in 16:
			var u := Vector2.from_angle(TAU * k / 16.0)
			var d := 0.0
			while d < near:
				var q := best + u * d
				if shape(L, q.x, q.y) >= 0.975:
					near = d
					sea = u
					break
				d += 2.0
		_add_site(L, {"id": id, "kind": WRECK.kind, "grade": int(WRECK.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - sea.angle()})
		var pad: Dictionary = L.pads[L.pads.size() - 1]
		pad.blend = clampf(best_wet - r - 1.0, 2.0, float(pad.blend))
		id += 1


## Tanneries: a tanner's shed and pits beside a river, downstream of anyone who had a choice.
## The yard faces the water (+z), so the pits are nearest it.
static func _place_tanneries(L: Dictionary, seed: int, size: float) -> void:
	if L.rivers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5711 + 191
	var want := maxi(1, int(round(float(TANNERY.count) * size * size / REF_AREA)))
	var r: float = TANNERY.radius
	var band: Array = TANNERY.band
	var spacing := TANNERY_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for attempt in want * 40000:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var rd := WorldGen._sample(L.river_d, p.x, p.y)
		if rd > TANNERY_RIVER:
			continue
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
			continue
		if not _site_ok(L, p, r, int(TANNERY.grade), "river", [], spacing):
			continue
		# Toward the river: the way its distance falls fastest.
		var e := 2.0
		var g := Vector2(WorldGen._sample(L.river_d, p.x + e, p.y) - WorldGen._sample(L.river_d, p.x - e, p.y),
			WorldGen._sample(L.river_d, p.x, p.y + e) - WorldGen._sample(L.river_d, p.x, p.y - e))
		var toward := (-g).angle() if g.length() > 0.001 else rng.randf() * TAU
		_add_site(L, {"id": L.ruins.size(), "kind": TANNERY.kind, "grade": int(TANNERY.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - toward})
		placed += 1
## Apiaries: a beekeeper's hut and benches of straw skeps in the fields, the farmland first, then
## any open ground in the band.
static func _place_apiaries(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5779 + 193
	var want := maxi(1, int(round(float(APIARY.count) * size * size / REF_AREA)))
	var r: float = APIARY.radius
	var band: Array = APIARY.band
	var spacing := APIARY_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["farmland"], ["farmland", "forest", "moor"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(APIARY.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": APIARY.kind, "grade": int(APIARY.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Peat cuttings: a long cut bank in the moor and the turves stacked to dry, out on the open
## ground; marsh or the pine hills where the island has no moor to spare.
static func _place_peat_cuttings(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5843 + 197
	var want := maxi(1, int(round(float(PEAT_CUT.count) * size * size / REF_AREA)))
	var r: float = PEAT_CUT.radius
	var band: Array = PEAT_CUT.band
	var spacing := PEAT_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["moor"], ["moor", "marsh", "pine_hills"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(PEAT_CUT.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": PEAT_CUT.kind, "grade": int(PEAT_CUT.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Salt pans: shallow clay pans on the flat ground just behind a beach, where the sea was let in
## and left to dry, and the hut where the brine was boiled. Of SALT_LOOK spots by the sea, the
## one nearest the wet sand that still leaves room for the pad's blend; the pans face the sea.
static func _place_salt_pans(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5903 + 199
	var want := maxi(1, int(round(float(SALT_PANS.count) * size * size / REF_AREA)))
	var r: float = SALT_PANS.radius
	var band: Array = SALT_PANS.band
	var spacing := SALT_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var reach := r + 60.0
	var coast := _coast_floor(L)
	for n in want:
		var best := Vector2.INF
		var best_wet := INF
		var looked := 0
		for attempt in 3000:
			if looked >= SALT_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if _surely_off_sea(L, coast, p, reach):
				continue # nowhere near the sea: the checks below would turn it away
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(SALT_PANS.grade), "shore", [], spacing):
				continue
			var wet := _wet_sand_gap(L, p, reach)
			if wet >= reach or wet < r + 8.0:
				continue # a lake's shore, or so near the sand the blend would reach it
			looked += 1
			if wet < best_wet:
				best_wet = wet
				best = p
		if best == Vector2.INF:
			continue
		var sea := Vector2.DOWN
		var near := INF
		for k in 16:
			var u := Vector2.from_angle(TAU * k / 16.0)
			var d := 0.0
			while d < near:
				var q := best + u * d
				if shape(L, q.x, q.y) >= 0.975:
					near = d
					sea = u
					break
				d += 2.0
		_add_site(L, {"id": L.ruins.size(), "kind": SALT_PANS.kind, "grade": int(SALT_PANS.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - sea.angle()})


## Sawpits: a pit for sawing planks in a clearing of the woods, the broadleaf forest first, then
## the pine hills.
static func _place_sawpits(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6007 + 223
	var want := maxi(1, int(round(float(SAWPIT.count) * size * size / REF_AREA)))
	var r: float = SAWPIT.radius
	var band: Array = SAWPIT.band
	var spacing := SAWPIT_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["forest"], ["forest", "pine_hills"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(SAWPIT.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": SAWPIT.kind, "grade": int(SAWPIT.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Fords: stepping stones across a river where no bridge was built, from a bank site facing
## the water (+z). Walking out along +z from the site the land must drop into the river and rise
## out the other side within FORD_SPAN; RuinKit._ford_stones walks the same line to lay them.
static func _place_fords(L: Dictionary, seed: int, size: float) -> void:
	if L.rivers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6067 + 227
	var want := maxi(1, int(round(float(FORD.count) * size * size / REF_AREA)))
	var r: float = FORD.radius
	var band: Array = FORD.band
	var spacing := 0.6 * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var water := WorldGen.water_level()
	var placed := 0
	for attempt in want * 40000:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		var rd := WorldGen._sample(L.river_d, p.x, p.y)
		if rd > 40.0:
			continue
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
			continue
		var near_bridge := false
		for b in (L.get("bridges", []) as Array):
			if p.distance_to(((b.a as Vector2) + (b.b as Vector2)) * 0.5) < FORD_BRIDGE:
				near_bridge = true
		if near_bridge:
			continue
		if not _site_ok(L, p, r, int(FORD.grade), "river", [], spacing):
			continue
		var e := 2.0
		var g := Vector2(WorldGen._sample(L.river_d, p.x + e, p.y) - WorldGen._sample(L.river_d, p.x - e, p.y),
			WorldGen._sample(L.river_d, p.x, p.y + e) - WorldGen._sample(L.river_d, p.x, p.y - e))
		if g.length() < 0.001:
			continue
		var dir := -g.normalized()
		var z_in := -1.0
		var z_out := -1.0
		var z := 0.0
		while z < FORD_SPAN:
			var q := p + dir * z
			var h := land(L, q.x, q.y)
			if z_in < 0.0 and h < water:
				z_in = z
			elif z_in >= 0.0 and h > water + 0.2:
				z_out = z
				break
			z += 0.5
		if z_in < 0.0 or z_out < 0.0 or z_out - z_in > 30.0:
			continue
		_add_site(L, {"id": L.ruins.size(), "kind": FORD.kind, "grade": int(FORD.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - dir.angle()})
		placed += 1


## Lime kilns: a squat stone kiln where the limestone was burned for mortar, out in the stone
## hills first, then the pine hills or the moor.
static func _place_lime_kilns(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5953 + 211
	var want := maxi(1, int(round(float(LIME_KILN.count) * size * size / REF_AREA)))
	var r: float = LIME_KILN.radius
	var band: Array = LIME_KILN.band
	var spacing := LIME_KILN_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["stone_hills"], ["stone_hills", "pine_hills", "moor"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(LIME_KILN.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": LIME_KILN.kind, "grade": int(LIME_KILN.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Potter's yards: by a river, where the clay is, in the fields or the woods first, then any
## open ground. Turned so the clay pit (local +z) faces the water.
static func _place_potteries(L: Dictionary, seed: int, size: float) -> void:
	if L.rivers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6121 + 229
	var want := maxi(1, int(round(float(POTTERY.count) * size * size / REF_AREA)))
	var r: float = POTTERY.radius
	var band: Array = POTTERY.band
	var spacing := POTTERY_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["farmland", "forest"], []]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var line: PackedVector2Array = L.rivers[rng.randi() % L.rivers.size()]
			if line.size() < 3:
				continue
			var k := rng.randi_range(1, line.size() - 2)
			var along := line[k + 1] - line[k]
			var off := Vector2(-along.y, along.x).normalized() * (r + rng.randf_range(8.0, 20.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := line[k] + off
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(POTTERY.grade), "river", ground, spacing):
				continue
			var to_water := -off.normalized()
			_add_site(L, {"id": L.ruins.size(), "kind": POTTERY.kind, "grade": int(POTTERY.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - to_water.angle()})
			placed += 1


## Smugglers' caches: a hidden landing at the back of a sea beach. Of SALT_LOOK spots by the
## sea with the wet sand in reach, the one farthest from any road wins; it faces the sea.
static func _place_smugglers(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6151 + 233
	var want := maxi(1, int(round(float(SMUGGLERS.count) * size * size / REF_AREA)))
	var r: float = SMUGGLERS.radius
	var band: Array = SMUGGLERS.band
	var spacing := SMUGGLERS_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var reach := r + 60.0
	var coast := _coast_floor(L)
	for n in want:
		var best := Vector2.INF
		var best_road := -INF
		var looked := 0
		for attempt in 3000:
			if looked >= SALT_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if _surely_off_sea(L, coast, p, reach):
				continue # nowhere near the sea: the checks below would turn it away
			var road := WorldGen._sample(L.road_d, p.x, p.y)
			if road < r + 20.0:
				continue
			if not _site_ok(L, p, r, int(SMUGGLERS.grade), "shore", [], spacing):
				continue
			var wet := _wet_sand_gap(L, p, reach)
			if wet >= reach or wet < r + 8.0:
				continue
			looked += 1
			if road > best_road:
				best_road = road
				best = p
		if best == Vector2.INF:
			continue
		var sea := Vector2.DOWN
		var near := INF
		for k in 16:
			var u := Vector2.from_angle(TAU * k / 16.0)
			var d := 0.0
			while d < near:
				var q := best + u * d
				if shape(L, q.x, q.y) >= 0.975:
					near = d
					sea = u
					break
				d += 2.0
		_add_site(L, {"id": L.ruins.size(), "kind": SMUGGLERS.kind, "grade": int(SMUGGLERS.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - sea.angle()})


## Ice houses: a great house's ice store, a turfed mound in the shade of the woods first, then
## out in the farmland where the house's parkland was.
static func _place_ice_houses(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6211 + 251
	var want := maxi(1, int(round(float(ICE_HOUSE.count) * size * size / REF_AREA)))
	var r: float = ICE_HOUSE.radius
	var band: Array = ICE_HOUSE.band
	var spacing := ICE_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["forest"], ["forest", "farmland"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(ICE_HOUSE.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": ICE_HOUSE.kind, "grade": int(ICE_HOUSE.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Fish weirs: a V of stakes and wattle out into a river from its bank, away from the bridges.
## The site stands on the bank and faces the water (local +z).
static func _place_weirs(L: Dictionary, seed: int, size: float) -> void:
	if L.rivers.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6173 + 239
	var want := maxi(1, int(round(float(FISH_WEIR.count) * size * size / REF_AREA)))
	var r: float = FISH_WEIR.radius
	var band: Array = FISH_WEIR.band
	var spacing := 0.6 * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var water := WorldGen.water_level()
	var placed := 0
	for attempt in want * 40000:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		if WorldGen._sample(L.river_d, p.x, p.y) > 30.0:
			continue
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
			continue
		if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
			continue
		var near_bridge := false
		for b in (L.get("bridges", []) as Array):
			if p.distance_to(((b.a as Vector2) + (b.b as Vector2)) * 0.5) < FORD_BRIDGE:
				near_bridge = true
		if near_bridge:
			continue
		if land(L, p.x, p.y) > water + WEIR_LOW_BANK:
			continue # a weir wants a low bank you can wade off, not a bluff over the river
		if not _site_ok(L, p, r, int(FISH_WEIR.grade), "river", [], spacing):
			continue
		var e := 2.0
		var g := Vector2(WorldGen._sample(L.river_d, p.x + e, p.y) - WorldGen._sample(L.river_d, p.x - e, p.y),
			WorldGen._sample(L.river_d, p.x, p.y + e) - WorldGen._sample(L.river_d, p.x, p.y - e))
		if g.length() < 0.001:
			continue
		var dir := -g.normalized()
		var z_in := -1.0
		var z := 0.0
		while z < WEIR_BANK.y + 0.5:
			var q := p + dir * z
			if land(L, q.x, q.y) < water:
				z_in = z
				break
			z += 0.5
		if z_in < WEIR_BANK.x or z_in > WEIR_BANK.y:
			continue
		var open := true
		var w := z_in
		while w < z_in + WEIR_WATER:
			var q := p + dir * w
			if land(L, q.x, q.y) >= water:
				open = false
				break
			w += 0.5
		if not open:
			continue
		_add_site(L, {"id": L.ruins.size(), "kind": FISH_WEIR.kind, "grade": int(FISH_WEIR.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": PI * 0.5 - dir.angle()})
		placed += 1


## Tar kilns: where pine stumps were burned down for tar, in the pine hills first, then the
## broadleaf woods.
static func _place_tar_kilns(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6229 + 257
	var want := maxi(1, int(round(float(TAR_KILN.count) * size * size / REF_AREA)))
	var r: float = TAR_KILN.radius
	var band: Array = TAR_KILN.band
	var spacing := TAR_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["pine_hills"], ["pine_hills", "forest"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(TAR_KILN.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": TAR_KILN.kind, "grade": int(TAR_KILN.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Tree lookouts: a sentry's platform built up a dead tree, in the broadleaf woods first, then
## the pine hills.
static func _place_tree_lookouts(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6263 + 269
	var want := maxi(1, int(round(float(TREE_LOOKOUT.count) * size * size / REF_AREA)))
	var r: float = TREE_LOOKOUT.radius
	var band: Array = TREE_LOOKOUT.band
	var spacing := LOOKOUT_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["forest"], ["forest", "pine_hills"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(TREE_LOOKOUT.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": TREE_LOOKOUT.kind, "grade": int(TREE_LOOKOUT.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Bell pits: a scatter of shallow shafts sunk for coal or ironstone, out on the moor first,
## then the stone hills or the pine hills.
static func _place_bell_pits(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6247 + 263
	var want := maxi(1, int(round(float(BELL_PITS.count) * size * size / REF_AREA)))
	var r: float = BELL_PITS.radius
	var band: Array = BELL_PITS.band
	var spacing := BELL_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["moor"], ["moor", "stone_hills", "pine_hills"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(BELL_PITS.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": BELL_PITS.kind, "grade": int(BELL_PITS.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


## Hay meadows: a field caught at haymaking, out in the farmland first, then the moor's edge.
static func _place_hay_meadows(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6197 + 241
	var want := maxi(1, int(round(float(HAY_MEADOW.count) * size * size / REF_AREA)))
	var r: float = HAY_MEADOW.radius
	var band: Array = HAY_MEADOW.band
	var spacing := HAY_SPACING * SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var placed := 0
	for ground in [["farmland"], ["farmland", "moor"]]:
		for attempt in want * 1500:
			if placed >= want:
				return
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r + 3.0:
				continue
			if not _site_ok(L, p, r, int(HAY_MEADOW.grade), "", ground, spacing):
				continue
			_add_site(L, {"id": L.ruins.size(), "kind": HAY_MEADOW.kind, "grade": int(HAY_MEADOW.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			placed += 1


static func _place_tithe_barns(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 5051 + 139
	var want := maxi(1, int(round(float(TITHE_BARN.count) * size * size / REF_AREA)))
	var r: float = TITHE_BARN.radius
	var band: Array = TITHE_BARN.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	# The abbey's great barn stood in its best fields: farmland first, then any open ground.
	var placed := 0
	for ground in [["farmland"], ["farmland", "moor", "forest"]]:
		for attempt in want * 1200:
			if placed >= want:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 160.0:
				continue
			if not _site_ok(L, p, r, int(TITHE_BARN.grade), "", ground, spacing):
				continue
			if WorldGen._sample(L.road_d, p.x, p.y) < r - 4.0:
				continue
			_add_site(L, {"id": id, "kind": TITHE_BARN.kind, "grade": int(TITHE_BARN.grade), "pos": p, "radius": r,
				"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
			id += 1
			placed += 1
		if placed >= want:
			return


static func _place_inns(L: Dictionary, seed: int, size: float) -> void:
	if L.roads.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 3881 + 101
	var want := maxi(1, int(round(float(INN.count) * size * size / REF_AREA)))
	var r: float = INN.radius
	var band: Array = INN.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var half := WorldGen.ROAD_HALF_WIDTH
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 600:
		if placed >= want:
			break
		var line: PackedVector2Array = L.roads[rng.randi() % L.roads.size()]
		if line.size() < 3:
			continue
		var i := rng.randi_range(1, line.size() - 2)
		var p := line[i]
		var d := (line[i + 1] - line[i - 1]).normalized()
		var inl := inland(L, p.x, p.y)
		if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 150.0:
			continue
		if not _site_ok(L, p, r, 2, "", [], spacing):
			continue
		var ok := true
		for t in range(-20, 21, 4): # the road runs straight through
			var q := p + d * float(t)
			if WorldGen._sample(L.road_d, q.x, q.y) > half:
				ok = false
				break
		var rot := -d.angle() # local +x along the road
		for c in INN_CLEAR: # and no other road runs into the buildings
			var w: Vector2 = p + (c as Vector2).rotated(-rot)
			if ok and WorldGen._sample(L.road_d, w.x, w.y) < half + 4.0:
				ok = false
		if not ok:
			continue
		_add_site(L, {"id": id, "kind": INN.kind, "grade": int(INN.grade), "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rot})
		id += 1
		placed += 1


static func _place_battlefields(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 3329 + 83
	var want := maxi(1, int(round(float(BATTLEFIELD.count) * size * size / REF_AREA)))
	var r: float = BATTLEFIELD.radius
	var band: Array = BATTLEFIELD.band
	var spacing := SPACING * clampf(size / SIZE_DEFAULT, 0.6, 1.0)
	var id: int = L.ruins.size()
	for n in want:
		var best := Vector2.INF
		var best_rough := INF
		var looked := 0
		for attempt in 600:
			if looked >= BATTLEFIELD_LOOK:
				break
			var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
			var inl := inland(L, p.x, p.y)
			if inl < float(band[0]) or inl > float(band[1]) or p.distance_to(L.spawn) < 200.0:
				continue
			if not _site_ok(L, p, r, 2, "", BATTLEFIELD.ground, spacing):
				continue
			looked += 1
			# The field they chose to stand on: the least rise and fall across it.
			var h := land(L, p.x, p.y)
			var rough := 0.0
			for k in 8:
				var q := p + Vector2.from_angle(TAU * k / 8.0) * r * 1.5
				rough += absf(land(L, q.x, q.y) - h)
			if rough < best_rough:
				best_rough = rough
				best = p
		if best == Vector2.INF:
			continue
		_add_site(L, {"id": id, "kind": BATTLEFIELD.kind, "grade": int(BATTLEFIELD.grade), "pos": best, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1


static func _place_finds(L: Dictionary, seed: int, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 4877 + 61
	var want := maxi(3, int(round(FIND_COUNT * size * size / REF_AREA)))
	var turn := rng.randi_range(0, FINDS.size() - 1)
	var id: int = L.ruins.size()
	var placed := 0
	for attempt in want * 60:
		if placed >= want:
			break
		var p: Vector2 = (L.center as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(L.radius) * sqrt(rng.randf())
		if p.distance_to(L.spawn) < 90.0:
			continue
		if not _site_ok(L, p, FIND_RADIUS, 1, "", [], FIND_GAP):
			continue
		_add_site(L, {"id": id, "kind": FINDS[(placed + turn) % FINDS.size()], "grade": 1, "pos": p, "radius": FIND_RADIUS,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1


static func _place_carts(L: Dictionary, rng: RandomNumberGenerator, size: float) -> void:
	if L.roads.is_empty():
		return
	var want := maxi(1, int(round(float(CART.count) * size * size / REF_AREA * rng.randf_range(0.6, 1.4))))
	var r: float = CART.radius
	var placed := 0
	var id: int = L.ruins.size()
	for attempt in want * 40:
		if placed >= want:
			break
		var line: PackedVector2Array = L.roads[rng.randi() % L.roads.size()]
		var p := line[rng.randi_range(0, line.size() - 1)]
		var h := land(L, p.x, p.y)
		if h < 1.5 or h > WorldGen.SNOW_LINE - 10.0 or inland(L, p.x, p.y) > 0.65:
			continue
		var ok := WorldGen._water_gap(p) > r + 6.0
		for pad in L.pads:
			if ok and p.distance_to(pad.c) < pad.r + r + 80.0:
				ok = false
		if not ok:
			continue
		_add_site(L, {"id": id, "kind": CART.kind, "grade": 1, "pos": p, "radius": r,
			"layout_seed": rng.randi() & 0x7FFFFFFF, "rot": rng.randf() * TAU})
		id += 1
		placed += 1
