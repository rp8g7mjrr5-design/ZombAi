class_name WorldDefaults
## Ashgrove's fixed numbers: the seed, size and spawn every client and server roll the default
## world from. They live here, not in GameConfig, so the island cache's key (WorldCache) only
## follows the code that really rolls islands: a protocol bump or a tick-rate change in
## GameConfig no longer throws every player's cached island away. GameConfig keeps the same
## names pointing here for everything else.
##
## Changing the seed changes the world for everyone, so treat WORLD_SEED as permanent.

const WORLD_SEED := 20261127
const WORLD_HALF_SIZE := 256.0 ## The playable world is a square from -256 to +256 metres.
const SPAWN_POINT := Vector3(0, 0, 0)
