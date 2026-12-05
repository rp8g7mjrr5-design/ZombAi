-- Wear and repair (game/shared/wear.gd; Combat 4, roadmap Phase 2): how worn each tool and weapon is.
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
-- wear: Wear.to_save, JSON text like {"wooden_club":37} (uses so far, only items with some wear).
-- The items themselves stay in inventory_items; a broken one is taken from there like any used-up item.
-- Every character saved before this migration has '' and all their tools and weapons load at full condition.

ALTER TABLE characters ADD COLUMN IF NOT EXISTS wear TEXT NOT NULL DEFAULT '';
