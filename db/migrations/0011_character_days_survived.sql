-- Days survived (game/shared/nights.gd; Basics 2, roadmap Phase 2): the nights a character lives through.
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
-- days_survived: nights lived through in the current run (a knock-down ends it, a wipe starts a new one).
-- best_days_survived: the longest run this character ever had, kept across wipes.
-- night_seen: the night being lived through now (its id; minus its id after a fall in it; 0 for none).
-- Every character saved before this migration starts at 0 on all three.

ALTER TABLE characters ADD COLUMN IF NOT EXISTS days_survived INTEGER NOT NULL DEFAULT 0;
ALTER TABLE characters ADD COLUMN IF NOT EXISTS best_days_survived INTEGER NOT NULL DEFAULT 0;
ALTER TABLE characters ADD COLUMN IF NOT EXISTS night_seen INTEGER NOT NULL DEFAULT 0;
