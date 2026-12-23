CREATE TABLE items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    code TEXT NOT NULL UNIQUE,
    ticket TEXT NOT NULL,
    name TEXT NOT NULL,
    off INTEGER NOT NULL,
    big INTEGER NOT NULL,
    price REAL NOT NULL,
    live INTEGER NOT NULL,
    "full note" TEXT,
    extra TEXT,
    seen INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX items_name_off ON items (off, name);
