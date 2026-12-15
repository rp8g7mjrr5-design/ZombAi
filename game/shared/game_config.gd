class_name GameConfig
## Constants shared by server, client, and bots. Changing world constants changes the world
## for everyone, so treat WORLD_SEED as permanent.

const PROTOCOL_VERSION := 29 ## v29: c2s_attack_aimed (the swing with the camera's pitch and shoulder: only a blow to the head puts a Zombai down, Gloam.zone_of) on Net/Play; s2c_gloam's kind value also carries the limbs a walker has lost (Gloam.WIRE_LIMBS). v28: c2s_crouch / s2c_crouch (the crouch, Crouch) on Net/Play. v27: no new RPCs; s2c_pieces carries each piece's tier (ten values a piece: the stone tier, milestone 2), so older clients, which read nine, are told to update; c2s_place takes "upgrade". v26: no new RPCs; s2c_pieces carries each piece's hit points (BuildPieces.WIRE_STRIDE, nine values a piece: walkers bash what is in the way, Building 5), so older clients, which read eight, are told to update. v25: c2s_chest / s2c_chest (the chest, Building 4b) on Net/Play. v24: c2s_build / s2c_pieces (base building: the hammer and build mode, BuildPieces) on Net/Play. v23: s2c_held (what everyone else holds at rest, and the snap when theirs breaks) on Net/Play. v22: s2c_drops (a dropped stack lies on the ground for anyone, GroundDrops) on Net/Play; c2s_place takes "pickup". v21: no new RPCs; s2c_gloam carries each walker's kind (Gloam.KIND_ORDER: the sprinter, Combat 5), seven values a walker, so older clients, which read six, are told to update. v20: s2c_wear (wear and repair, Wear) on Net/Play; a repair is c2s_craft("repair_<item>"). v19: c2s_hand / c2s_hand_set / s2c_hands (the hand bar, HandBar) on Net/Play; you fight with what you hold on keys 1 to 4. v18: c2s_block / s2c_block (the block, Guard) on Net/Play; right click now blocks and a held left click swings heavy. v17: s2c_sack (the sack you drop when knocked down) on Net/Play. v16: c2s_dodge / s2c_dodge (the dodge) on Net/Play. v15: s2c_benches (workbenches players set down) on Net/Play; c2s_place takes "workbench". v14: no new RPCs; s2c_needs also carries "thirst" and c2s_place takes "drink", so clients without the thirst mark and the drink key are told to update. v13: the grid pack on Net/Play: c2s_pack_move, c2s_pack_drop, s2c_pack. v12: s2c_needs (hunger, the first survival need) on Net/Play; c2s_place also takes "eat" and "cook". v11: no new RPCs; the client builds whatever world s2c_world names (an island), so older clients, which always drew Ashgrove, are told to update. v10: s2c_gloam (the Gloam walkers in view, 5 Hz) and s2c_gloam_hits (a blow landed on walkers) on Net/Play. v9: s2c_world (the world config), c2s_place / s2c_place_result / s2c_campfires on Net/Play. v8: c2s_set_look / s2c_look (character customization) on Net/Play. v7: s2c_vitals, c2s_attack / s2c_swing / s2c_swing_hits / s2c_attack_refused on Net/Play. v6: s2c_wildlife (grazers in view, 5 Hz) on Net/Play. v5: s2c_roster, c2s_unstuck / s2c_unstuck_result on Net/Play. v4: skills on Net/Play (s2c_skills, s2c_xp, s2c_level_up, s2c_level_up_seen). v3: Net/Play (timed gather, pack, nodes, crafting), ack_seq in snapshots
const DEFAULT_PORT := 7777
const TICK_RATE := 20
const TICK_DT := 1.0 / TICK_RATE

const WORLD_SEED := WorldDefaults.WORLD_SEED ## (WorldDefaults: kept out of the island cache's key)
const WORLD_HALF_SIZE := WorldDefaults.WORLD_HALF_SIZE ## The playable world is a square from -256 to +256 metres.
const SPAWN_POINT := WorldDefaults.SPAWN_POINT
const UNSTUCK_COOLDOWN := 60.0 ## seconds between "Return to Spawn Meadow" uses, per player
const UNSTUCK_NEAR := 12.0 ## metres: closer than this to spawn, the button says you are already there

const VIEW_RANGE := 120.0 ## metres: how far away players see others gather (and later fight, build)

const WALK_SPEED := 6.0 ## metres per second
const AUTOSAVE_SECONDS := 30.0
const WORLD_TIME_SYNC_SECONDS := 60.0 ## how often the server re-sends the world clock

const NAME_MIN := 3
const NAME_MAX := 16
const PASSWORD_MIN := 4
const PASSWORD_MAX := 64
const CHAT_MAX := 200
const CHAT_COOLDOWN := 0.5 ## seconds between messages from one player
