# 2026-12-20: the health bot check forgives a real grab (on ws/builder/ground-cost)

CI on PR 728 (a world-only change, bit-identical ground) failed the bot test with
`bot84249_6: [gameplay_vitals] health after the fight should hold at 70: Health 55/100, ... in combat.`
A walker's grab is 15 points (`guard.gd`), so a walker grabbed the bot while the check waited out
its own `/hurt 30` fight. That's play, not a healing bug.

`gameplay_vitals` now:
- keeps `_ceiling`, the lowest health it was hit to since its `/hurt 30` (from the `/vitals`
  answers and from `net.vitals_changed`, so a grab that started and ended inside the wait counts);
- on an "in combat" answer at HEAL, waits out the new fight again (`MAX_REWAITS` 4, then lets
  the heal step go with stat `heal_skipped` instead of failing);
- wants health held at `max(min(70, ceiling), cap)` once out of combat. Health rising in combat,
  or dropping with no hit seen, still fails.

Unit test `test_qa_vitals_outside_hit.gd` (6). Not run locally: the full bot test (CI runs it).
Next time: if `heal_skipped` shows up often in CI logs, keep the vitals bot away from walkers
instead (the knock-down step already waits on "wildlife_stalking").
