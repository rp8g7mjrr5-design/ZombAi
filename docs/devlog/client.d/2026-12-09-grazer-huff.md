### Grazers huff when they look up at you (2026-12-09)

- `Sfx.huff()`: one soft, low breath out through the nose (0.32 s of dark filtered noise with a fast swell and a long tail, a faint 80 Hz chest note under it), seeded so it is the same every time. Softer and shorter than the bolt's `snort()`, which a test checks.
- `GrazerFigures.play_events(..., listener)`: an "alert" moment (HerdView already had it; nothing played on it) huffs from where the grazer stands when it is within `HUFF_RANGE` (15 m) of you, at most one a wave (`HUFFS_PER_WAVE`), from two pooled `AudioStreamPlayer3D` voices. A bolt still only snorts. `client.gd` passes your avatar's position.
- The server's "alert" means "looked up at someone", not necessarily you; within 15 m it almost always is, and the sound is quiet enough that a wrong one costs nothing.
- Bot test: `client_grazers` now checks the client's alert moments are exactly the server's flips into alert, and counts the ones close enough to huff (`huffs`; one local run: 11 for the bot that wandered into a herd, 0 for the rest).
- Not done: a per-grazer cooldown. HerdView only fires on a change of state, so a grazer that stays alert is quiet; one that flips alert, graze, alert every update could huff twice in a second. Haven't seen it; add one if a playtest hears it.
