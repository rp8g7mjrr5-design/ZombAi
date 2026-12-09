## 2026-12-09 — finish the fallen

_Owner-requested non-stop run (project thread "Improve combat and zombie gameplay")._

Item: our own, from the clumsy dead and the crawler. Trips were an opening only in that a walker
can't grab from the ground; now the opening pays.

**Fun:** knocking a walker over (a heavy on a stumble, a pile-up) becomes a move you go for,
because the haymaker that follows finishes it.

What changed:
- `Gloam.GROUND_HEAVY` 2.0: in `Gloam.strike`, a heavy (`stagger`) on a walker that `is_down`
  (face down in a trip, past the first 60% of the fall and before half the get-up; or any
  crawler) does double. The result carries `grounded`. A club haymaker (25) finishes any fallen
  walker (30); two bare-handed ones finish a fresh crawler.
- Client: `ZombaiView.grounded(id, now)` mirrors `is_down`; your smack on a fallen one plays at
  `FINISH_PITCH` 0.78 (deeper). Nothing on screen beyond the existing fall and hit.
- Tests: `test_gameplay_finish_fallen.gd`; `gameplay_crawler` now finishes its crawler with two
  bare haymakers on the ground instead of resting it. Local 150 s bot run passed.

Notes: if fights get too easy at night, lower GROUND_HEAVY before touching walker health.
