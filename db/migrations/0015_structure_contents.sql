-- Base building, Building 4b (docs/research/base_building_plan.md): a chest's contents, kept
-- with its world_structures row so they are there after a restart whoever is online.
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
--
-- contents: JSON text of item id -> count ('' for anything that holds nothing).

ALTER TABLE world_structures ADD COLUMN IF NOT EXISTS contents TEXT NOT NULL DEFAULT '';
