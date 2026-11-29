Item: "Basics 2: a safe first minute on the beach" (gameplay backlog, client's request split from #266).

What shipped:
- `Gloam.in_grace / grace_left` (pure): ASHORE_GRACE 60 s after washing up, while within ASHORE_RADIUS 40 m (same as SAFE_RADIUS) of the landing point. `Gloam.step` takes players with an optional `ashore: Vector3` key; such a player is never noticed (sight filter), a hunt on them is dropped, nothing rises for them, and `rise_spot` / `guard_spot` reject spots inside any landing's ring. Bound `/gloam` walkers ignore it (the bot test's gameplay_gloam fights right after a reconnect, inside the grace).
- Server: `came_ashore(id)` on login and in `knock_down`; `gloam_players` passes `ashore` while in grace and ends a grace that ran out for good (walking back to the landing doesn't restart it). Striking a walker ends it (`_land_swing`). Swing, gather and loot noise are skipped while in grace, so a walker isn't drawn up to stand beside someone it may not notice.
- `/gloam status` with no walker of yours: "... Ashore: N s of quiet left." Bot behaviour `gameplay_ashore_grace` (bot *_5, first login) checks it; *_3 is avoided because gameplay_gloam fails on a stray "No walker" reply in its STATUS step.

Calls I made (no questions asked):
- Grace on every login, not only the very first: a returning player at their old spot also deserves not to log in into a hunt. The rise timer already delayed first rises (0.5 to 1x the beat); this covers walkers already standing there and ruin guards.
- Ends on leaving 40 m, not just time, so walking into a ruin in your first minute is a real ruin (guards see you).
- No on-screen text for the grace (clean fight: no words in a fight). The first minute is just quiet.
- Did not add the "one walker by night at the wreck or shack" part: only if beach loot proves too easy. Left as a follow-up.

Tests: unit `test_gameplay_ashore_grace.gd` (8 tests); all 1128 unit tests pass locally; 45 s websocket bot test passed twice (grace_left 58 on *_5).

Notes to next self: the night phase bots log in at Spawn Meadow and walk 55 m out, past the 40 m ring, so their grace ends before their post; if NIGHT_PLAY ever shrinks or POST_RADIUS drops under 40 m, the night phase's "some grabs" check will feel it first.
