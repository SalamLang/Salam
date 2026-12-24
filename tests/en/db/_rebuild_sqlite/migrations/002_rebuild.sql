-- salam: rebuild
CREATE TABLE new_parents (id INTEGER, note TEXT NOT NULL DEFAULT '', PRIMARY KEY (id));

INSERT INTO new_parents (id, note) SELECT id, note FROM parents;

DROP TABLE parents;

ALTER TABLE new_parents RENAME TO parents;
