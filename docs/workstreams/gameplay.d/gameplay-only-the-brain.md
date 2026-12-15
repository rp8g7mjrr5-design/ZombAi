Done: owner request (2026-12-15, project thread): "zombai only die if you attack the brain ... arms and legs could come off and they crawl" (claude/project-thread-780c9n)
Only a blow to the head takes a Zombai's health (`Gloam.zone_of` from the camera's pitch and shoulder, sent with `c2s_attack_aimed`, protocol v29); limbs come off and a legless one crawls.

Follow-ups:
- [ ] Say where a blow landed on the frame: the client can work out the zone from its own camera (the server only tells through the next s2c_gloam, up to 0.2 s later), so a head blow could crunch differently from a chest blow at once.
- [ ] Bots fight with the plain `c2s_attack` (whole body). Move qa_night_walkers and the basics run's fights to `c2s_attack_aimed` so the nightly runs play the real rule.
- [ ] Balance after a playtest: `Gloam.HEAD_FROM` (1.4 m), `HEAD_MULT` (1.5), `ARM_SHARE` and `LEG_SHARE`. The camera at rest aims at the chest at fight range, so the head needs a small lift.
