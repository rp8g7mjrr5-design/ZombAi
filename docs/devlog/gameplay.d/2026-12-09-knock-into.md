## 2026-12-09 — knocked into

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: follow-up from the shove (#453). A shoved walker that comes up against another of the dead
on its feet knocks it off balance.

- `Gloam._knock_into(state, now)` runs every step after the moves: each walker still inside its
  shove (`shove_until`) checks the others within their two radii (+5 cm), and each it touches
  goes through `stumble` (so the usual rules hold: not a crawler or hound, not one already down,
  not inside its steady time). Each shove knocks each walker once (`knocked`). `state.knocks`
  counts them.
- "/gloam pair" (dev, bots): a second bound walker rises `PAIR_GAP` (1.1 m) straight behind the
  first; "/gloam rest" lays it to rest too, whether or not the first still stands.
- gameplay_bow's hunting round is now a pair. When the first staggering arrow shoves the front
  one while the second stands within reach behind it, the wire must show the second stumble
  (`knocked_into`).
- Also in this PR, a fix to the sneak's bot check (from #443): a local run failed "walker 3 rose
  with its back to us by day but saw us (hunt)". There was no ambush in the server log, so the
  walker was hunting, but another bot had crossed in front of it. The check now fails only
  when the hunting walker faces us (a hunter faces its prey) and otherwise counts
  `turned_to_others`.

Local bot run: `knocked_into=1 shoved_m=0.22 unseen_behind=1 turned_to_others=0`.
