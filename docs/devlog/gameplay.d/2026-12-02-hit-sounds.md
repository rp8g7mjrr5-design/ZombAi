**A hit sound per weapon and target** (gameplay backlog, follow-up from #301; builder, 10:07 Central).

Every landed blow of yours used to be one `Sfx.thwack()`. Now `Sfx.hit(weapon, target)` builds
ten smacks: bare hands, wooden club, stone maul, wooden spear and stone spear, each on a walker
(`HIT_WALKER`: lower, duller, a little longer) and on a grazer (`HIT_GRAZER`: higher, drier, a
70 Hz thump of the live body). Shapes live in `Sfx.HIT_SHAPES`; the stone tier adds a dry
clack (maul) or bright tick (spear), the spears a short high-passed tear at the front.

Tried first: a fixed gain per shape. The noise and the stone clack stacked up to 0.83 full
scale on the maul against a grazer, far over the 0.35 that `thwack()` keeps. Each sound is now
normalised so its peak is exactly its shape's gain (0.26 fists to 0.42 maul), which also keeps
"knuckles are quieter than the maul" true whatever the noise does.

Client: `client.gd` builds each pair once (`_hit_streams`, keyed by `HitSound.key`) and swaps
it onto the existing `sfx_thwack` player, so `_build_audio()` is untouched (it is the hunk the
parry PR #303 edits). The weapon is `SwingPrediction.weapon_for(pack)`, the server's own pick.
Walkers' own thud on going down (`ZombaiFigures._thud`) still uses `thwack()`.

No bot behaviour: bots don't run the client's audio, and the blow landing itself is already
checked by `gameplay_first_swing` and `gameplay_gloam`; `HitSound.key` is pure and unit tested.
Not listened to by a human yet: the owner's ear is the real test. Next: other players' blows
heard on their bodies in 3D (today only your own blow smacks).
