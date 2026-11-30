-- The sack you drop when knocked down (game/shared/sacks.gd; Basics 2, "a knock-down costs something").
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
-- What this character dropped and hasn't fetched yet, as JSON {"x","y","z","items"} ('' for none).
-- Every character saved before this migration has none.

ALTER TABLE characters ADD COLUMN IF NOT EXISTS sack TEXT NOT NULL DEFAULT '';
