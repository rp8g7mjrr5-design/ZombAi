### Herds on the compass strip (2026-12-09)

- `CompassStrip.herd_marks()`: grazers within `HERD_JOIN` (15 m) of a herd's first member join it (greedy), and each herd gets one mark at its middle, faded with distance like the player dots. No mark for a herd within 15 m (it's in front of you) or off the strip (no edge chevrons for herds: chevrons are for people, and a herd behind you isn't worth turning for).
- Drawn as a small brass notch hanging from the strip's top edge (HudStyle.BRASS, 80% alpha at most), so it reads as "something over there", not a waypoint (art bible section 0: restrained UI). Players stay dots along the bottom, home the ember diamond.
- `client.gd` feeds `herd_positions()` (every grazer in view, where HerdView draws it) with the players at the strip's 20 Hz.
- Bot test: `client_compass` builds the herd marks on every s2c_wildlife and checks there are never more marks than grazers, each sits on the strip, and each points within the herd's spread of a grazer the server sent (local run: about 1,100 marks a bot in 90 s, no failures).
- Not done: a herd mark on the map window. The strip is enough to draw you out; the map is for places.
