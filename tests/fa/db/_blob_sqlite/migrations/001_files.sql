CREATE TABLE files (
    id INTEGER PRIMARY KEY,
    data BLOB NOT NULL,
    thumb BLOB,
    seal BLOB NOT NULL
);
