**Item:** Basics 2: fighting pays into crafting (gameplay backlog, top item).

**Fun:** a walker you beat now leaves you something you use: the first one each login always
drops cloth, and that cloth becomes a bandage that nearly fills your bar in one press, which
is exactly what you want in the next fight.

**What shipped (ws/builder/walker-cloth):**
- `Gloam.drops_cloth(downs_before, dry, roll)`: the first put-down in a login always, then
  `CLOTH_CHANCE` 0.4, never more than `CLOTH_PITY` 3 in a row without. About 49% over many.
  Rolled on `Server.loot_rng`; per-login counters `gloam_downs` (already there) and
  `cloth_dry` on the session.
- `Server._walker_spoils(id)` runs where `_land_swing` counts a put-down: `give_item("cloth")`
  plus the hunt's `s2c_gather_result` toast. No protocol change, no migration (items are
  strings in `inventory_items`).
- Items `cloth` and `cloth_bandage` (ITEMS, ITEM_ORDER, PackGrid 1x1 stacks of 10, icons in
  `ItemIcons`: a torn square of undyed wool with a darned seam; a folded linen pad bound with
  fibre). Recipes: `cloth` = 5 plant fibre at a bench; `cloth_bandage` = 1 cloth + 1 fibre,
  anywhere. The bench route costs the same fibre per health as fibre bandages (6 for 70 vs
  3 for 35), so the walker route is the cheap one and the bench is the fallback.
- `Vitals.CLOTH_BANDAGE_HEAL` 70 over the same 4 s; `apply_bandage(v, heal)`,
  `bandage_heal(item)`, `pick_bandage(v, has_plain, has_cloth)`: H (still `c2s_place("bandage")`)
  uses the cloth one only when you're missing more than a fibre one heals, or it's all you
  have. `c2s_place("cloth_bandage")` names it outright.
- `Crafting.INTERMEDIATES = ["cloth"]`: the first item both made by one recipe and used by
  another; `test_recipes_are_well_formed` allows only these.
- Client: hauls that arrive while `in_fight()` keep their sound but hold the toast until the
  fight is over (owner direction 10, no words in a fight). This covers the hunt's toast too.
- Tests: `test_gameplay_walker_cloth.gd` (rules, recipes, the H pick, healing on the server,
  six real put-downs through `_land_swing`). Bot: `gameplay_gloam` checks its walker (the
  first in that login) leaves cloth that lands in the pack; passed locally in a 130 s,
  8-bot websocket run (`cloth_toasts=1 cloth_in_pack=True`).

**Calls made:** cloth goes straight into the killer's pack, like the hunt, because there are
no ground pickups yet ("Dropping puts the stack on the ground" is still open); when those
land, a walker could drop it at its feet instead. The guaranteed first drop is per login, so
relogging resets it; a walker is real work, so that is not worth guarding.

**Notes to next time:**
- The cloth icon's torn edge is a regular zigzag; roughen it if it reads as a pattern.
- Loot tables could hold cloth on bodies (grade 2+) once the village lands.
- Combat 4 (wear and repair) may want cloth for grip wraps.
