Done: **Basics 2: the rest of armed nights** ("a knocked-down night bot walks back to its sack in round 3's lull, opens it ...") (ws/builder/night-sack)
The night phase's fourth bot is now the fallen bot: bare-handed with wood and stone, it takes the grabs until it is knocked down, then walks back to its sack in the lull and opens it; every night bot does the same if it falls. A weapon never drops in a sack (Sacks.droppable), so "gets its club back" became "gets its wood and stone back".

Follow-ups:
- [ ] The fallen bot falls in the wave in most runs but sometimes only in the lull (one local run in four fell at 69 s, too late to walk back): if CI's "night sack" line often shows a late fall, start the night phase a little earlier in round 3's wave (`NIGHT_INTO_WAVE`) rather than loosening `NIGHT_SACK_LULL`.
- [ ] Once a knocked-down bot can come back for its sack and repair after, let the worn bot try the repair again after fetching its sack (today `repair.lost` stops it for the night).
