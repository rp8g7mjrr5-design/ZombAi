Done: Request (from world, 2026-12-03): "a slower wade through marsh water" (ws/builder/marsh-wade)
`Wade.factor` in `Movement.step` (server and prediction alike): marsh water on v3 islands is walked at 0.6, with a slosh footstep.

Follow-ups:
- [ ] Walkers in marsh water: if a marsh turns out too safe a place to be chased (walkers keep full speed today, on purpose), slow them less than you, never more.
- [ ] Bot test on a v3 island: one bot wades a marsh pool and checks its pace against `Wade.SPEED` (needs qa's island bot test; Ashgrove has no marsh).
