-- What an item's columns hold under its hand edits (item_overrides): what
-- its source gives, kept as refreshes bring it, for an edit that is reset.
-- `field` is a column of items. An edit made before this table has no row
-- until the next refresh.
CREATE TABLE item_defaults (
    item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
    field   TEXT    NOT NULL,
    value   TEXT,
    PRIMARY KEY (item_id, field)
) WITHOUT ROWID;
