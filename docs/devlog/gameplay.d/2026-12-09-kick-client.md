# The kick on the client (2026-12-09)

- `ZombaiView.struck`: a light blow on a crawler whose view isn't clawing, recovering or reeling sets it "stagger" at once (stagger_at, counted in `kicks`), so it rocks back on the frame instead of a fifth of a second later when the next wire says so. Matches `Gloam.strike`'s kick.
- Bot: gameplay_kick feeds its own ZombaiView and requires our jab to draw the crawler reeling.
