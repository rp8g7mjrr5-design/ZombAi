-- The hand bar (game/shared/hand_bar.gd; Combat 3, roadmap Phase 2): what is on keys 1 to 4 and which one is in hand.
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
-- hand_bar: HandBar.to_save, e.g. "stone_spear,wooden_axe,,|0" (four item ids, then the held slot, -1 for bare hands).
-- The slots only name items; the items themselves stay in inventory_items.
-- Every character saved before this migration has '' and gets HandBar.default_for(their pack) at login:
-- their best weapon first and in hand, so they swing what they swung before.

ALTER TABLE characters ADD COLUMN IF NOT EXISTS hand_bar TEXT NOT NULL DEFAULT '';
