# Knockback follows the blow (owner request, 2026-12-18)

Owner, in the project thread: "is it possible to make it like physics based. If i hit the zombie on
the left side of the head with a sledgehammer it should get knocked right".

What shipped:
- `game/shared/knockback.gd` (new, pure): `Knockback.push(from, yaw, weapon, kind, target)` is the
  flat way a blow drives a body, its length the weapon's heft. The heavy swing is a right-handed
  haymaker (AvatarClips.swing "heavy"), so its head sweeps across the swinger's front toward their
  left: the push is `line * FORWARD + left_of(line) * sweep`, FORWARD 0.55 (about 60 degrees off
  straight back, never toward you). Thrusts (spears, the bow, every light) push straight along the
  swinger-to-target line, as before. HEFT: maul 1.35, stone pickaxe 1.15, stone axe 1.1, the rest 1.0;
  nothing shoves less than it did.
- `Gloam.strike` takes an optional `knock`; every shove the blow starts (reel, jab hitch, crawler
  kick, sprinter check) goes that way and `metres * heft` far. Without it the old straight shove
  stands, so every older test and the parry shove are unchanged. Server `_land_swing` passes it.
- `_knock_into` needed nothing: it checks contact along any shove, so a sideways sweep now bowls over
  the walker beside the one struck, not only the one behind (test_knockback.gd).
- Client: `client.blow_knocks` works out the same push from the swinger's avatar, yaw (your own:
  `_swing_yaw`) and weapon (HandKit); `ZombaiView.struck(..., knocks)` keeps it in the walker's own
  frame (`push`), `ZombaiBody.knocked` poses the reel with it (head whips and tips the way it goes,
  spine and chest follow, hips lag, the arm on that side flings out, that leg steps out; from behind
  it's thrown forward). A walker put down turns into the blow over `FALL_TURN` (0.3 s, at most 75
  degrees, `fall_yaw`) so its backward fall goes the way it was knocked. No protocol change: the
  client already knew everything it needed.

Bone signs (checked against AvatarAnimator's dangle note, "roll about Z swings the bottom to +X"):
local +X is the body's left; +Z roll tips a bone's top to its right; +Y turns the face to its left.

Didn't do: twisting the walker's real facing on the server (it re-aims at its prey during the reel
anyway); a different arc for the light swing of a club or maul (it plays the jab clip, so it pushes
straight). Grazers still bolt straight away (Wildlife.strike).

Next self: if a weapon ever swings left-to-right (a backhand), give it a negative `SWEEP` and the
whole chain follows. Bot behaviour: `gameplay_knockback` (runs after gameplay_jab_hitch) on a new
rig, "/gloam knock": a walker in reach facing you, recovering from a missed grab for
`KNOCK_RIG_RECOVER`. The "/gloam hitch" rig did not work for a haymaker: its 0.4 s windup let the
walker turn and raise its grab first (poise then shrugs a bare-handed heavy). Local run: knocked
0.7 m across to the bot's left, client reel leaning the same way.
