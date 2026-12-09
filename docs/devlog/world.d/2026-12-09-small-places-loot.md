## Small places' loot

- `Loot.PLACES` for the five set-piece kinds that had none: roadside_shrine, wrecked_cart, old_meadow, lone_grave and cairn_cache (stone_circle's is #467). Every kind in `RuinLayout.KINDS` now adds something of its own; `test_world_small_places_loot.gd` holds that, with stone_circle excepted until #467 lands. Drop the exception then.
- wrecked_cart, roadside_shrine and old_meadow exist on v3 too. Loot is drawn at search time, so the live world's carts and shrines get it with no world change and no save change.
