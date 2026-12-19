Done: **Phase 1: five seeds in CI** (ws/builder/five-seeds)
`test_qa_five_seeds` checks five v4 islands at 1.5 km (1126, 7, 42, 2026, 31337) for water, nodes, roads, ruins with loot, landings, herds and bow scrub; about 2.3 s of unit time.

Follow-ups:
- [ ] The basics run's first steps *played* on one of the other four seeds (a short island phase or a fixed second seed), weighed against CI minutes; see the qa devlog note of 2026-12-19.
- [ ] If the basics run ever plays a 1.5 km island: seed 42's fourth landing has its camp's nearest herd at 357 m, past `HUNT_REACH` (350); hunt from the landing's herd instead.
