## The struck grazer holds through your hit-stop (2026-12-09)

- The walker half of this item was already in (`ZombaiView.struck(..., hold)`). Grazers still carried on through your swing's 40 to 65 ms hold, with their dust kicking at once.
- `GrazerFigures.bolt(id, herd, now, snort, hold)` now records `held[id] = now + hold`. `sync` skips a held grazer (its MultiMesh slots keep last frame's transforms and gait does not advance), then lets go. The dust is born at the end of the hold; `dust_xform` already draws nothing at a negative age.
- `client.gd` passes `HitFeel.stop_seconds(kind)` for your own blow only, as for walkers. Someone else's blow holds nothing.
- The snort still plays at once with your smack: sound is fine landing on the impact.
- Unit test in test_client_grazers.gd; the bot behaviour client_hit_feel checks the grazer hold matches the swing's and counts `grazers_held`.
