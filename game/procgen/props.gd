class_name Props
## Deterministic placement of trees and rocks: forwards to `ForestScatter` (game/shared), where
## the roll moved so the server knows where every trunk stands (MoveSolids.tree_solids). Same
## seed, same forest, on every machine; nothing about the roll changed.

const NODE_CLEARANCE := ForestScatter.NODE_CLEARANCE
const KINGDOM_SPAWN_CLEAR := ForestScatter.KINGDOM_SPAWN_CLEAR
const KINGDOM_ROAD_CLEAR := ForestScatter.KINGDOM_ROAD_CLEAR
const KINGDOM_RUIN_CLEAR := ForestScatter.KINGDOM_RUIN_CLEAR
const KINGDOM_DENSITY := ForestScatter.KINGDOM_DENSITY
const KINGDOM_MAX := ForestScatter.KINGDOM_MAX
const KINGDOM_KEEP := ForestScatter.KINGDOM_KEEP


## See ForestScatter.scatter: {pos, scale, kind: "ash"|"pine"|"snag"|"rock", rot}, cached.
static func scatter(count: int = 1800) -> Array:
	return ForestScatter.scatter(count)


static func count_for_world(count: int = 1800) -> int:
	return ForestScatter.count_for_world(count)


static func _scatter_kingdom(count: int) -> Array:
	return ForestScatter._scatter_kingdom(count)


static func _on_ruin(x: float, z: float, ruins: Array) -> bool:
	return ForestScatter._on_ruin(x, z, ruins)


static func ruin_pads(ruins: Array) -> PackedFloat64Array:
	return ForestScatter.ruin_pads(ruins)


static func on_pad(x: float, z: float, pads: PackedFloat64Array) -> bool:
	return ForestScatter.on_pad(x, z, pads)
