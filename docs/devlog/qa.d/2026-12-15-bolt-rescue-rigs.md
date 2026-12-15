# 2026-12-15 builder: bolt and rescue false alarms (ws/builder/bolt-rescue-rigs)

`main` went red at defef60 (run 49439079756) with two bot-test problems, both in test rigs:

1. `gameplay_bolt` on *_4: "one hound down of 3 and the rest bolted: Hound 9 falls; 1 of its
   pack back off. The last one bolts." The reply itself proves the cause: "1 of its pack back off"
   is `_cow_pack`'s count of packmates still standing, so of 3 only 2 stood when our first
   `/gloam fell` landed. One had gone down earlier to someone else's blow (only `Gloam.strike`
   removes a bound hound; another bot swinging nearby is the likely source, the same kind of
   interference as #570/#571's noise). Our fell was then the pack's second down and its last one
   rightly bolts (HOUND_BOLT_DOWNS = 2). Fix: `gameplay_bolt.backed_off(reply)` reads the count;
   fewer than pack-1 on the first fell, or 0 on the second, is counted `lost_mate` and skipped.
   Game code untouched.
2. `gameplay_rescue` on *_7: "a fists haymaker landed on walker 26 reaching for someone else,
   but it never reeled (still recover)". I could not prove this one: CI artifacts are on a host
   this session's network can't reach, and the job log has no server lines. Reading
   `Gloam.strike`, a haymaker on that rig walker either rescues (stagger) or, in recover, staggers
   anyway; the only path that leaves it un-reeled is a winding grab whose prey is already us,
   which only an earlier blow from us can cause (any blow by the bound player sets prey = by).
   So the bot now (a) marks `meddled` when s2c_gloam_hits names our walker for anything other
   than our pending haymaker, and counts instead of failing; (b) swings only while the wire shows
   the grab with at least our heavy windup + 0.35 s left (counts `late` if the grab closes first);
   (c) on a real failure the message now carries the pre-blow state, windup left and how many
   wires came after, so if it recurs without `meddled` the next run knows whether the wire
   simply never showed the stagger.

Earlier red runs on main (5d2c0d1 "no walker came to the fire", 25cc005 night posts) are
the ones #652/#655 fixed; this run's main already has those.

Tests: `test_gameplay_bolt.test_a_pack_another_player_broke_first_is_counted_not_failed`
(server fell after a player-2 strike reads 1 and bolts), and two in `test_gameplay_rescue`
(a jab first leaves the haymaker meeting poise; the rig's 3 s windup leaves room for two swings).

Next self: if `gameplay_rescue` fails again with "0 wires after", the problem is wire delivery,
not the strike; if `meddled` shows up often in stats, look for which behaviour on *_7 swings
while it holds `wildlife_stalking`.
