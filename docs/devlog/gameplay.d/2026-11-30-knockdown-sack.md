**Item:** Basics 2: a knock-down costs something (weekly review 2026-11-27; roadmap Phase 2,
"death drops a couple of items"). Top unblocked gameplay item after the dodge and the safe
first minute landed. Protocol v17.

**Fun:** a walker is a real risk at last: going down leaves part of your haul lying in the
dark where you fell, and walking back for it (axe still in hand) is a short, tense trip with a
payoff you can see, a sack on the ground and your stacks filling back up.

**What shipped:**
- `game/shared/sacks.gd` (`Sacks`): pure rules. `pick` drops half (rounded up) of the two
  biggest droppable stacks; never `Inventory.ONE_ONLY` (tools, weapons) or a workbench.
  Deterministic on purpose, so a player can learn exactly what a fall costs. `merge`,
  `to_save`/`from_save` (JSON in `characters.sack`), `to_wire`/`from_wire` (s2c_sack:
  [x, y, z, count]), `spot`/`spot_at` (a Loot spot of kind "dropped"), `come_to_spot`.
- **Why not the whole pack, or random items:** the whole pack makes one bad grab cost an
  evening; random draws feel unfair. Two biggest stacks, halved, is the bit you notice.
- **One sack at a time, never lost:** a second fall before you fetch the first moves the
  old sack's things into the new one where you fell this time. No timer, no despawn: the
  sack waits through logouts and restarts (saved at once on the fall and on opening).
- **Only the owner, for now.** The item asked for "only you can open it for a while and
  anyone after". "Anyone after" means the server changing an offline owner's save, which is
  its own careful change (follow-up in the backlog note). Shipping owner-only first keeps it
  impossible to duplicate or lose items.
- **Where you come to:** on an island (`WorldGen.is_kingdom()`), the nearest beach landing
  within 220 m, else 60 m from the fall on good ground outside any ruin, tried first toward
  the nearest landing. 60 m is past `Gloam.LOSE_RADIUS` (22 m), so the walker that put you
  down has lost you, and the ashore grace (60 s within 40 m) covers waking up. Ashgrove keeps
  `unstuck_spot` (Spawn Meadow), so CI's bot test and the old vitals tests are unchanged there.
- Server: `knock_down` takes the drop through `take_item`, writes `character.sack`, saves,
  sends `Vitals.KNOCKED_DOWN_TEXT` (reworded; still the one line the client fades on) and
  `s2c_sack`. `search_start` checks your own sack first (Loot.REACH), then ruin spots;
  `_finish_search` with `Sacks.SPOT_KEY` gives back what the grid pack has room for and
  leaves the rest in the sack. A search running when you go down is cancelled ("dead").
  Login sends s2c_sack with the world state while one lies out. WorldWipe clears it.
- Save: migration `0010_character_sack.sql`, add-only `sack TEXT NOT NULL DEFAULT ''`;
  `CharacterData` default "" so older saves load; `pg_store` writes it as `$12`.
- Protocol v17: `s2c_sack(entries)` on Net/Play; frozen `net_v16.gd` / `net_play_v16.gd`.
- Client: `DroppedSack` draws the ruin kit's hessian sack (Palette.BEDROLL, Emberlight solid,
  a tied neck, no glow, no floating marker: art bible sections 7 and 11). `loot_spots()` puts
  your own sack first, so the existing "[E] Search the sack you dropped" prompt and search bar
  work there; your own sack is never marked "Searched" for a day.
- Bot: `gameplay_sack` (every bot): after gameplay_vitals' /hurt 1000, s2c_sack must arrive
  if the pack held anything droppable; the bot takes the "wildlife_stalking" steering claim,
  walks back, sends c2s_place("search"), must hear "You take back ..." and see the pack grow.
  `gameplay_world_v9` now only judges campfire place results (it failed on the search's).

**Tested:** full unit suite, protocol test (websocket), bot test 8 bots 45 s (found the
world_v9 clash) and 90 s websocket on Postgres: passed; in the log every bot dropped one stack
and the bots with time left walked back and took it.

**Known gaps / next self:**
- No screenshot of the sack: no renderer in this container. It is the ruin sack's shape and
  colour, slightly fuller. Client request filed for noon and night shots.
- Nothing points you back to the sack except memory of where you fell. Fine on Ashgrove's
  meadow and at 60 m; if playtests say people lose it, a dim compass mark (client request).
- The sack's y is the server's position when you fell; on a slope the client draws it at
  that height, which should sit on the ground (server positions follow Terrain.height).

**CI fix (same PR):** the first CI run failed the bot test once: gameplay_gather_v3's payout
check saw ash_wood go 4 to 2 and pine_wood 2 to 1 in the second after a gather, exactly
Sacks.pick's halving. gameplay_vitals' `/hurt 1000` knock-down had landed inside that window.
Before v17 a knock-down left the pack alone, so the race never showed. gather_v3 now notes
Vitals.KNOCKED_DOWN_TEXT (and the "knocked_down_at" meta) and skips that one payout check
when a knock-down falls inside it.
