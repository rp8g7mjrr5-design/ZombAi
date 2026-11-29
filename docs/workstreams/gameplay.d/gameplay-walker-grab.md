Done: **Basics 2: the first walker is a real threat** (qa request, 2026-11-25) (ws/builder/walker-grab)
Bare-handed haymakers no longer break a walker's grab (`Gloam.BREAK_POISE`); every crafted weapon's heavy still does. Dodge and the beach check split out below.

Follow-ups:
- [ ] **Basics 2: a dodge** (split from the walker-threat item): `c2s_dodge(yaw)`, a short dash through `Vitals.spend("dodge")` that cancels your swing in windup, in the next protocol bump after the owner's #252. *Fun: a misread grab has a way out that you earn.*
- [ ] **Basics 2: no walkers on a fresh player's beach** (client's request, split from the walker-threat item): walkers rise near players' spawns only outside `Gloam.SAFE_RADIUS` round the world spawn; on the island you wash up on a random beach. Give a player's first minutes after washing ashore the same grace. Needs `server.gd`, so after #252 lands. *Fun: your first minute is for looking round, not running.*
