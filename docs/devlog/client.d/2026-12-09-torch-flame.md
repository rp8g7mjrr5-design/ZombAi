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
