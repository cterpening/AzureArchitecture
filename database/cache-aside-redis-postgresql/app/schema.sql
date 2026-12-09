CREATE TABLE IF NOT EXISTS cache_items (
    owner_id text NOT NULL,
    item_id text NOT NULL,
    value text NOT NULL,
    PRIMARY KEY (owner_id, item_id)
);

-- A row survives a crash between the authoritative commit and Redis DEL.
CREATE TABLE IF NOT EXISTS cache_invalidations (
    owner_id text NOT NULL,
    item_id text NOT NULL,
    PRIMARY KEY (owner_id, item_id)
);
