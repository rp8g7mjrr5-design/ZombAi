-- Base building, Building 2 (docs/research/base_building_plan.md): what players build belongs
-- to the world, not to whoever built it. Loaded at server start whoever is online, so a
-- friend's camp is there when you walk past. Workbenches move in first; Building 3's pieces
-- (and their grid cell) join with their own add-only columns.
-- Rule: migrations are add-only. Never DROP or RENAME anything that holds player data.
--
-- world_id: the worlds row it stands on (0 on a server without wipes). world: the world spec
-- it was built on ("seed:gen_version:size_m"), so two worlds sharing one database never see
-- each other's buildings. owner: the builder's lower-case character name (a faction id later).
-- A structure taken away or moved is never deleted: removed_at is set and it stops loading.
-- characters.bench (migration 0009) stays as it was for old saves: a bench found there moves
-- into this table at its owner's next login.

CREATE TABLE IF NOT EXISTS world_structures (
    id          BIGSERIAL PRIMARY KEY,
    world_id    BIGINT      NOT NULL DEFAULT 0,
    world       TEXT        NOT NULL,
    owner       TEXT        NOT NULL,
    kind        TEXT        NOT NULL,
    tier        INTEGER     NOT NULL DEFAULT 0,
    pos_x       DOUBLE PRECISION NOT NULL,
    pos_y       DOUBLE PRECISION NOT NULL,
    pos_z       DOUBLE PRECISION NOT NULL,
    turn        DOUBLE PRECISION NOT NULL DEFAULT 0,
    hp          INTEGER     NOT NULL DEFAULT 0,
    placed_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    removed_at  TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS world_structures_standing ON world_structures (world_id, world) WHERE removed_at IS NULL;
