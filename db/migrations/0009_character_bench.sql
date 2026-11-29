-- A workbench of your own (game/shared/benches.gd; Basics 2, "a workbench you build on the island").
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
-- The bench this character set down, as "x,y,z,rot" ('' for none). Every character saved
-- before this migration has none.

ALTER TABLE characters ADD COLUMN IF NOT EXISTS bench TEXT NOT NULL DEFAULT '';
