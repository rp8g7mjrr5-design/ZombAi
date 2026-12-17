## 2026-12-17: blows land on what you see (SwingTrack)

The owner, the day after PR 699 (swings aim through the reticle): "combat in general sucks right
now we need to make it more precise". PR 699 fixed where a swing points. This fixes whether a
blow that points at a walker lands on it.

**What was wrong (measured, not guessed).** A throwaway sim (not committed) fed a ZombaiView the
way the live world does (5 sends a second, 50 ms one way, BLEND 0.24 s), pressed a swing aimed
dead at the drawn walker, and checked the server's blow a windup later. Walkers sidestepping or
closing at random angles, 400 tries each:
- spear light at a night walker (3.4 m/s): 51% struck; 48% of all tries the client drew the
  walker inside the swing at the blow (the smack played) and the server missed.
- spear heavy at night: 32% struck. Club heavy by day: 56%. Fists heavy at night: 60%.
Two causes: the walker is drawn about 0.3 s behind the server's (update gap + blend + half a
round trip), and the swing's yaw was frozen at the press while a heavy windup (0.5 to 0.85 s)
let the walker walk out of a 30 degree spear line.

**What changed.**
- `SwingTrack` (shared, pure). `follow`: a swing may turn toward a target at most 120 deg/s of
  windup and 40 deg in all, none after the blow. `remember`/`as_seen`: the server keeps where it
  sent each grazer and walker over the last 0.5 s (at the 5 Hz send) and a blow counts a target
  that is in the swing now, or at a point on its shown path in that window (segments checked at
  quarter steps; a gap over 3 m is a jump and stops the path).
- Client: a melee press that SwingAim settled on a walker or grazer stores the lock; until the
  blow, `_follow_lock` turns `_swing_yaw` after its drawn position and sends it on `c2s_input`
  every tick while tracking (an idle client only sent every 10th). The impact check
  (`_impact_now`) uses the tracked yaw at the blow, not the press's.
- Server: `_on_input` turns `swing.yaw` after the input yaw within `follow`'s bound (from
  `yaw0`), so a client can't spin a blow; `_land_swing` runs targets through `as_seen`.
- ImpactPrediction: REACH_MARGIN 0.25 -> 0.15, ARC_SHARE 0.8 -> 0.9 (the two sides now agree).
- Bots hold their swing's yaw on c2s_input until the blow could land (client.gd does), so a
  bot walking off another way doesn't steer its own blow. New behaviour `client_swing_track`:
  every blow a bot's drawn walkers say landed must be struck on the server (75%+ of 6 or more).

Same sim after: 96 to 100% struck in every case, and 0% "smack but missed". Control (aimed
69 degrees off, no lock): hits barely moved (e.g. spear light 23% -> 23%, club heavy night 35%
-> 53% where the walker walked through the swing on screen), so it isn't just more generous.

**Tried and dropped.** Rewinding to one fixed lag (0.3 s) instead of the path: a walker coming
straight in was checked further away than it is, and a hit you'd have had now could miss.
Checking now OR along the path never takes a hit away.

**For next time.**
- SEEN_SECONDS 0.5 covers a round trip up to about 150 ms. If the live world shows longer, raise
  it a little before anything else; if it reads as too forgiving on hounds, lower it.
- The server tracks toward any input yaw within the bound (it can't know the client's lock). The
  bound is the cheat cap; if it is abused, send the lock id with c2s_attack (a protocol bump).
- Only blows on walkers and grazers use the path. Walkers' grabs on players are unchanged (still
  where the server has you), so this never makes a fight less fair for the player.

**CI note.** The merged branch's bot test failed `gameplay_bow`: "our first walker was shoved back
into the second ... but it never stumbled" (shoved_m=0.8, knocked_into=0). The check expected a
knock whenever the pair's second stood within 1.38 m of ours, in any direction, but the shove runs
straight away from the shooter (`Gloam._shove`), so a second beside or in front is passed by.
`knock_expected` now asks for the second behind ours on that line, within a body's width (unit
tested in test_bot_bow_screen.gd). The same code passed the bot test on the branch before the merge.
