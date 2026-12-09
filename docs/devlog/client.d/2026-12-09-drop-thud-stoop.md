# Dropping and taking in sound and motion (ws/builder/drop-thud-stoop)

Gameplay's request from ground drops (#352): a dropped bundle should read in sound and motion,
not only in the toast.

What shipped (client only, no protocol change):
- `GroundDropsView.sync` now returns the drops that are new since the last sync. Each one
  falls the last `SETTLE_DROP` (0.35 m) over `SETTLE_SECONDS`, squashes by `SETTLE_SQUASH` and
  comes back (`settle(age)`), and makes `Sfx.bundle(false)` there as a 3D sound heard within
  `SOUND_RANGE` (18 m). The view only processes while something is settling.
- `reset()` on login (in place of the old empty `sync` in `client.gd`): the first list after it
  is what is already lying there, so a login never flumps every bundle in view at once.
- `AvatarClips.stoop` (0.6 s, upper body plus a crouch; arms held forward against the back's
  bend so they hang to the ground instead of swinging back) and `AvatarAnimator.stoop()`,
  gated like `bandage()` (not over a swing, guard, gather, the bench, lying, sitting or a dodge).
  `client.gd` plays it and `Sfx.bundle(true)` (a light hessian rustle, `sfx_lift`) on the E
  press, before the server answers, so the press answers within a frame.

Decisions:
- The stoop is local only: the server tells nobody else that someone picked a bundle up. Others
  see the bundle vanish. A "someone took it" event is a protocol job; left as a follow-up for the
  next bump rather than adding a bump here.
- The stoop plays on every E press at a bundle, also when the pack turns out to be full: it
  reads as "tried", and the server's "no room" note follows.
- No bot behaviour: everything here is client presentation (bots are headless network clients
  and see the same s2c_drops as before). Unit tests cover the landing/reset logic, the settle
  curve, both sounds' length and loudness, and the stoop's reach and gating.
- No noon/night shots this run (kept lean; the bundle's look at rest is unchanged, only its
  first 0.32 s and the traveller's stoop are new). Worth a clip in the next animation pass.

Tried and fixed: the first stoop pose only bent the spine, and a hanging arm swings backwards
with a forward bend, so the hand barely dropped 4 cm; holding the arms forward by about the
bend fixed it. `MultiMesh.get_instance_transform` reads back identity on the headless dummy
renderer, so the landing test checks `parts_for(drop, age_of(id))` instead.

Next time: a stoop for others when the protocol carries "picked up"; the stoop's legs could
plant a forward foot when standing still (today it uses the crouch and a small foot offset).
