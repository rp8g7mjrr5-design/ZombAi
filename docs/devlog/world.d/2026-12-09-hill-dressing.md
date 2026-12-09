## Hill dressing (v4 country dressing)

- `CountryDressing`: "rock_shelter" (stone_hills 2.0, pine_hills 0.6) and "scree" (stone_hills 1.5). Both are client only, with nothing to loot. The stony hills had only boulders, standing stones and dead trees before.
- Scree is 14-20 stones in a fan plus two bigger blocks at its foot. The first try had blocks of 0.7-1.0 m that read as stacked cubes up the slope; they are now 0.5-0.7 m, tilted and sunk. The fan points downhill: `_downhill_yaw` takes the height gradient over 4 m, with the random yaw kept for flat ground.
- The rock shelter's scuffed floor first read orange; it is now grey-brown.
- Test: `test_world_hill_dressing.gd`.
