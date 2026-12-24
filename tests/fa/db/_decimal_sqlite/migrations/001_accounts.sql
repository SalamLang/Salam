CREATE TABLE "accounts" (
    "id" INTEGER PRIMARY KEY,
    "balance" INTEGER(18,2) NOT NULL DEFAULT 0,
    "overdraft" INTEGER(18,2)
);
