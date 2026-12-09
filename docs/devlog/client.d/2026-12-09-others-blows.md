## 2026-12-09 — others' blows heard on their bodies

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: client's parked follow-up from #305, "Others' landed blows heard on their bodies in 3D with
the same `Sfx.hit` per weapon (today only your own blow smacks)".

**Fun:** fighting side by side sounds like it: a friend's maul landing across the camp sounds
like a maul, and you hear the fight before you turn to see it.

What changed (client only, no protocol change):
- `HandKit.weapon_of(id)`: the weapon a peer's last s2c_swing named ("" for bare hands).
- `client._play_hit_at(peer, target, pitch)`: on s2c_gloam_hits and s2c_swing_hits from someone
  else, the same `HitSound` smack (cached in `_hit_streams`) on a "HitSmack" 3D player on their
  avatar, a little out in front at arm height, `Footsteps.HEAR_RANGE`. A finishing blow on a
  fallen walker plays deeper, as yours does (#404). `hits_heard_from_others` counts them.
- Tests: `test_client_others_blows.gd`; `client_hand_kit` (bot test) checks every other
  traveller's landed blow has a smack we have a sound for.
