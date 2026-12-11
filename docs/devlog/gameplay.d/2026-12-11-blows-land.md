# Your blows land when they land, and a jab knocks a walker back a step (claude/project-thread-l3cbq9)

Owner's thread, 2026-12-11: "We need the combat to be better. It's not really fun."

**Diagnosis (read the code, measured the timeline):**
1. Every "that hit" cue came a full round trip late. The swing is predicted on the press
   (SwingPrediction, #297) and the whoosh comes at the blow, but the smack, the hit-stop
   (HitFeel), the camera dip and the walker's jerk all waited for `s2c_gloam_hits`, which the
   server sends when *its* copy of the swing lands (half a round trip after yours started) and
   which reaches you half a round trip later. On the live world (WebSocket through Railway)
   that is 80 to 200 ms after the weapon had already passed through the walker on screen: the
   blow reads as a miss, then a late smack plays on the follow-through, and the hit-stop
   freezes the arms in the recovery instead of at the impact. That is the "swinging at air"
   feeling. Local play (ENet on localhost) hides it, which is why it slipped past.
2. A light blow on a walker did nothing physical. `Gloam.strike` with `stagger = false` only
   took health and set it hunting: it kept walking straight into you. The heavy blow's shove (2026-12-09),
   the crawler kick, the sprinter check and the hound swat all exist, but the plain walker,
   the one you fight most, ate jabs like a sponge.

**What changed:**
- `ImpactPrediction` (client, new): on the frame your own predicted swing reaches its blow, it
  checks the walkers you see against the server's swing, made stricter (`REACH_MARGIN` 0.25 m
  shorter, `ARC_SHARE` 0.8 of the arc), and if one is surely in it plays the smack, the hit-stop
  (`HitFeel.blow_landed`), the dip and the jerk (`ZombaiView.pre_struck`) right then.
  `s2c_gloam_hits` for your blow then calls `impact.confirm()`: no second smack or hit-stop,
  and `ZombaiView.struck(..., jerked)` keeps the jerk already played but still applies the reel,
  the fall or the kill. Unit test proves every "sure" hit is also a server hit for every melee
  weapon and attack (no smack on a walker that took nothing, given the same positions). Bows
  are left to the server (the arrow flies). Grazers are left to the server too (fights with
  the dead were the complaint; grazers can follow the same pattern if hunting feels soft).
- `Gloam.JAB_HITCH`: a light blow on a plain walker in hunt, drawn, wander or wary knocks it back
  `JAB_SHOVE` 0.3 m and holds it `JAB_HITCH` 0.4 s, at most once per `JAB_EVERY` 1.2 s. Never in
  a grab windup (poise still guards it: a jab never saves you from a grab you didn't read),
  not the brute, sprinter, crawler or hound (they have their own answers), it doesn't knock
  the one behind it (`nudge` flag skips `_knock_into`), and it doesn't set `staggered_at`, so it
  sets up no follow-through. The client mirrors it in `ZombaiView.struck` (`hitch_at`, and
  `_follows_through` ignores a stagger that was a hitch).
- `/gloam hitch` rig and `gameplay_jab_hitch` bot behaviour.

**Left alone on purpose:** the HitFeel numbers (the owner set about 60 ms for a heavy, tests pin
it). They were never too small; they were late.

**Known gaps / next:**
- The kill itself (the walker going over) still waits for the server: the client doesn't know
  a walker's health. If kills feel late, send walker health in the wire (protocol bump) and
  predict the down too.
- If the server's rate limit and the client's mirror disagree (someone else jabbed it), the
  client may show a hitch the server didn't do for STAGGER_HOLD at most.
- Not played on a real connection by me (no display here): worth a session on the live world
  with someone at 100+ ms.
