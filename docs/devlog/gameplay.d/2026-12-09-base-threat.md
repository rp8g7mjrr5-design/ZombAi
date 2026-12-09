# Base threat (2026-12-09)

The building plan's milestone 2 ends with "threat and night rounds at your walls"; the vision
lists base threat as size, noise, light and stored wealth. This lands size, light and wealth:
`BuildPieces.threat(state, owner, lit)` is a point per standing piece, THREAT_LIGHT (6) per lit
brazier, and a point for every THREAT_WEALTH (10) items in that owner's pieces (chests).
`threat_tier` turns it into 0 to 3 extra Zombai a wave (THREAT_STEPS 12, 30, 60: a hut, a
walled camp, a big stocked one).

`Server._threat_rise` runs in `_tick_gloam` after the ordinary rises, once per wave (keyed on
the round number, reset at day): for each logged-in owner within THREAT_HOME (claim radius +
10 m) of their boundary stone, it raises the tier's worth of walkers on a ring at claim radius
+ 4 m (outside the hearth ward, through `Gloam.may_rise_at` so spawn and landings stay clear),
sets them "drawn" at the stone, and sends the owner one system line. They're ordinary walkers
from then on: they see you and hunt, or reach the walls and bash. Offline owners are skipped,
matching the offline guard.

Kept out of gloam.gd: the rise uses `Gloam.rise` and the existing "drawn" state only.

Not yet: noise (hammering) in the score, and the Tolling. Bot: "/raise threat" after the pit
checks the server's score counts at least every own piece the list shows.
