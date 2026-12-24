### Ducking at a low door (ws/builder/duck-low-door)

**Picked** the first client item outside the owner's open PRs. The three above it, and most of the other
areas' tops, need `client.gd`, `server.gd`, `gloam.gd` or `net.gd` (#667, #700).

**Checked first.** By the numbers a walking head tops out at 1.74 m, 8 cm into the hut's 1.66 m lintel. A
run already carries it about 0.1 m lower, so it barely touches.

**Built.** Looks only: no server, wire or island-file change, and `client.gd` is untouched.
- `LowDoor` reads the camera's solids (`WorldSolids`) under and just ahead of a body and says how far
  the head must dip. A part that starts under 1.45 m is a wall, so nobody ducks at a wall. It never
  builds the solids itself.
- `AvatarClips.duck` bends the back, sinks the hips 12 cm at most and solves the legs again, so planted
  feet stay put. `AvatarAnimator` eases it in fast and out slower, and takes off what a crouch or a run
  already lowers.

**Measured.** A query is about 46 us on average inside ruins, up to 1.3 ms when a body looks round itself
again (each metre walked). Debug editor build.

**Where else it ducks** on seed 1126, v4: townhouse and hall floors that sag, wreck deck beams, orchard
boughs, a landing's jetty planks.

**Notes to next self**
- The shots are my own render of one woodcutter's hut in plain light, not the real client, and there are
  no noon, golden hour or night shots. Only the pose changed, no colour or light.
- The first-person feel (the over-the-shoulder camera does not dip) is unjudged on a real client.
- Only the move pose ducks: a dodge or a knock-down under a lintel does not.
- Player-built doorways are not read (they are not in `WorldSolids`).

**Tested.** All 2,697 unit tests. No bot test locally: nothing on the server or the wire changed.

Shot: `/mnt/project-files/animation/low-door/duck-before-after.png` (left before, right after; walk, then run).
