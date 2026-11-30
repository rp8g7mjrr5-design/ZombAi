Done: Basics 2: a knock-down costs something (ws/builder/knockdown-sack)
Half (rounded up) of your two biggest stacks, never tools or weapons, drop in a sack where you fell, saved on the character (migration 0010) and shown to you alone (s2c_sack, protocol v17); E opens it like a crate. On an island you come to at a near beach or 60 m off. The sack is yours only: "anyone after" is a follow-up.

Follow-ups:
- [ ] **Others can open a sack left too long** (the rest of the knock-down item). Today only its owner ever sees or opens it. Letting anyone take it after a while needs the server to change an offline owner's save (`store.find_character_by_name` then `save_character`), plus s2c_sack to everyone in view for those sacks. Do it with a test that the owner, logging in after, finds it gone and nothing duplicated. *Fun: a sack left out at night is someone else's luck.*
- [ ] **The night bot dies, walks back and opens its sack on the island** (with qa's "the island in the bot test"): `gameplay_sack` runs on Ashgrove today, where you still come to in Spawn Meadow; check `Sacks.come_to_spot` (a near landing or 60 m off) on `--world=1126:2:3000`.
