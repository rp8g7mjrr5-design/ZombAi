# Materials catch light (owner polish list, first item)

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
