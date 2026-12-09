# The hearth ward (2026-12-09)

Roadmap Phase 3: "an ember hearth that stops the Zombai rising inside". The brazier already
keeps walkers off its own few metres (as a campfire); now a lit brazier standing on its
owner's own claim also wards that claim: nothing rises within CLAIM_RADIUS (30 m) of the
stone. Walkers rise 26 to 40 m from a player (Gloam.RISE_MIN/MAX), so for a player at home
most rises still land, just outside the claim, and the walkers have to walk in. That keeps
nights tense (they still come) while the home ground stops spawning them at your back.

`BuildPieces.wards` is a static list of warded stones, recomputed each gloam tick in the
server from the lit braziers (`Server.lit_braziers`: the campfire entries carrying
"brazier"). `Gloam.may_rise_at` got one check, `BuildPieces.warded(x, z)`, so ruin rises,
packs and pairs respect it too. The one-line touch to gloam.gd is the only change there.

Dev word "/raise ward" answers "Warded here: yes|no"; the bot asks after its feed step and
fails only if it lit its own brazier and the server says no.

Tests reset `BuildPieces.wards` in `_clear`; any test that ticks a server's gloam
recomputes it from that server's braziers (empty), so nothing leaks between tests.
