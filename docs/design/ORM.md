# A built-in ORM for Salam

Status: accepted design (2026-12-22), being implemented in the order of section 13. Rows 2 to 4 are done. Builds on `API_SHAPE.md`.

## Goal

An API or console project describes its data once, as Salam structs. The
compiler knows those structs, so it writes the SQL and the row mapping while
building, and reports a wrong column, type or query as a build error.

The choices behind this design:

- Models are the source of truth. Migrations are written from them.
- Common operations are generated. Every other query is written in a `.sql`
  file and checked by the compiler.
- SQLite, PostgreSQL and MySQL are supported from the first release.
- There is no reflection at runtime and no generated file to commit.

Not part of this design: a query builder, lazy loading, automatic joins over
relations, and one query language for SQL and non-SQL stores.

## Contents

1. What exists today
2. Turning it on
3. Models
4. Using it
5. Queries in `.sql` files
6. Column types
7. Compile time checks
8. Runtime
9. Migrations
10. Layers
11. Non-SQL stores
12. Risks
13. Order of work
14. Open points

## 1. What exists today

| piece                                  | where                                                          |
| -------------------------------------- | -------------------------------------------------------------- |
| drivers with bound parameters          | `std/db/sqlite`, `postgres`, `mysql`                           |
| connection pool                        | `std/db/pool.salam`                                            |
| SQL parser, checker and schema catalog | `std/db/sql`                                                   |
| typed functions generated from queries | `std/db/sql/sql_gen.salam`, `salam sql generate`               |
| `salam migrate up`, `down`, `status`   | `std/db/migrate.salam`, `compiler/driver/driver_migrate.salam` |
| code derived from a type               | `compiler/semantic/sema_derive*.salam`                         |
| validated types, `T?`                  | the language                                                   |

What is missing: a struct is not tied to a table, rows are read by column
index, migrations are written by hand and nothing compares them with the
structs.

## 2. Turning it on

```toml
# salam.toml, in an API or a console project
[db]
dialect = "postgres"      # sqlite | postgres | mysql
```

With `[db]`, the project has three folders:

```
models/        structs; those with a table are stored
queries/       .sql files
migrations/    001_users.sql, 001_users.down.sql, ...
```

The checks of section 7 apply to every stored struct whose nearest `salam.toml`
has `[db]`. A console program includes its `models/` files like any other.

A project has one dialect. Tests run on the same database kind as production,
because the SQL in `queries/` is written for it.

## 3. Models

```salam
// models/user.salam
pub struct User:
    table = "users"
    pub id: UserId = 0
    pub email: Email
    pub name: Name
    pub age: Age = 18
    pub bio: str? = null
    unique(email)
    index(name, age)
end
```

A struct with `table = "..."` is stored. Other structs in `models/` are left
alone.

| member                                | Persian (proposed) | meaning                         |
| ------------------------------------- | ------------------ | ------------------------------- |
| `table = "users"`                     | `جدول`             | the table of this struct        |
| `key(...)`                            | `کلید`             | the primary key, see below      |
| `unique(a, b)`                        | `یکتا`             | a unique constraint             |
| `index(a, b)`                         | `نمایه`            | an index                        |
| `references(author, User, "cascade")` | `ارجاع`            | a foreign key and its on delete |
| `was(name, "full_name")`              | `پیشتر`            | the column was renamed          |

These words mean something only inside a struct body, as `rule` and the
settings of a validated type do. They stay legal names elsewhere.

- A column has the name of its field. The field tag `@db "full_name"` gives
  another name. The parser accepts the tag today and ignores it.
- A field default is also the column default, except for a made key: its `0`
  or `""` only means "not made yet" and is never written to the schema.
- Generated SQL and migrations always quote table and column names for the
  dialect, so a name that is an SQL keyword, or a Persian name, is safe.

### Keys

A key may be of any column type, have several columns, or not exist.

| the table has                   | written as                       |
| ------------------------------- | -------------------------------- |
| an integer the database numbers | `pub id: UserId = 0`             |
| a UUID made by the program      | `key(id, "uuid7")`, or `"uuid4"` |
| a ULID made by the program      | `key(id, "ulid")`                |
| a value the caller gives        | `key(code)`                      |
| a key of several columns        | `key(user_id, group_id)`         |
| no primary key                  | `key()`                          |

```salam
// types/ids.salam
pub type OrderId: str
    format = "uuid"
end

// models/order.salam
pub struct Order:
    table = "orders"
    pub id: OrderId = ""
    pub total: i64
    key(id, "uuid7")
end

pub struct Membership:
    table = "memberships"
    pub user_id: UserId
    pub group_id: GroupId
    pub joined: i64
    key(user_id, group_id)
end

pub struct AuditLine:
    table = "audit_log"
    pub at: i64
    pub message: str
    key()
end
```

- Without `key(...)`, the key is the field `id`. A stored struct with neither
  is a build error, so a key is never left out by accident: a table without one
  says `key()`.
- An integer key with the default `0` is numbered by the database. With no
  default the caller gives it. The same holds for `id` without `key(...)`.
- A `str` key with the default `""` needs a maker (`"uuid4"`, `"uuid7"` or
  `"ulid"`), or an empty key could be stored: that is a build error. With no
  default the caller gives it, such as a country code.
- A made key is made when the field holds `0` or `""`, and kept when the caller
  set it, so rows can be imported with their IDs. PostgreSQL columns are
  `GENERATED BY DEFAULT AS IDENTITY` for this, and its sequence does not move
  past imported numbers: reset it after an import, or later inserts collide.
  This moves it past the largest `id` of `users`, and also works when the table
  is empty (run it while nothing else is inserting):

  ```sql
  SELECT setval(pg_get_serial_sequence('"users"', 'id'),
      greatest(coalesce(max("id"), 0) + 1, 1), false) FROM "users";
  ```

  The first argument is read as a table name, so a name with capitals needs the
  inner double quotes. The second is the column name as stored.

- A default is not validated, as with inputs.
- UUID and ULID come from `std/encoding/uuid` and `std/encoding/ulid`.
  `"uuid7"` and `"ulid"` sort by creation time, `"uuid4"` does not.
- Every key column is written NOT NULL. SQLite would otherwise accept NULL in a
  key that is not an integer.
- `references` follows the key it points to, with its column types. A key of
  several columns is written `references((user_id, group_id), Membership)`.
  Pointing at a table with `key()` is a build error.

## 4. Using it

```salam
// store/users.salam
mut g_pool := orm.NewPool(10, openDatabase)

pub func Register(u: User): User throw:
    c := try orm.Acquire(g_pool)
    defer c.Release()
    ret try orm.Insert(c, u)
end

pub func Find(c: orm.Session, id: UserId): User? throw:
    ret try orm.Get<User>(c, id)
end
```

| call                            | result          | notes                        |
| ------------------------------- | --------------- | ---------------------------- |
| `orm.Insert(c, value)`          | `T`             | the stored row, with its key |
| `orm.Get<T>(c, key...)`         | `T?`            | one argument per key column  |
| `orm.Update(c, value)`          | `bool`          | all columns, found by key    |
| `orm.Delete<T>(c, key...)`      | `bool`          |                              |
| `orm.Page<T>(c, cursor, limit)` | `orm.PageOf<T>` | in key order, see below      |
| `orm.Migrate(c)`                | `int`           | applies what is pending      |

All of them throw. Calling one with a struct that has no table is a build
error. The number and types of the key arguments are checked against the key:

```salam
order := try orm.Get<Order>(c, orderId)
member := try orm.Get<Membership>(c, userId, groupId)
```

The number and types of those arguments depend on `T`, so these are not plain
generic functions: the compiler resolves each call, as it does `jsonenc`.

`orm.Page` takes a cursor, `""` for the first page, and returns `items` and
`next`, the cursor of the page after (`""` at the end). The cursor is a string
that holds every key column, so it works for UUID and composite keys (integer and text
key columns only), and an
API handler passes `api.Paging.cursor` straight through.

A table with `key()` has `Insert` only. `Get`, `Update`, `Delete` and `Page` on
it are build errors, because no single row can be named; read and change it
with queries.

### Connections and transactions

`orm.Session` is what a generated function runs on. A handler runs on its own
thread, so no connection is shared:

- `orm.NewPool(limit, open)` makes an `orm.Pool`.
- `orm.Acquire(pool)` returns a session on one connection, given back with
  `Release()`.
- `orm.Begin(pool)` returns a session inside a transaction, which keeps one
  connection until `Commit()` or `Rollback()`. Releasing it without a commit
  rolls back.
- A console program uses a pool of one.

A session is a small value (pool, slot, sequence number), not an interface: an
interface value is allocated on each call and never freed. The sequence number
makes a copy that outlives `Release` refuse to run.

```salam
pub func Transfer(source: AccountId, target: AccountId, amount: i64) throw:
    tx := try orm.Begin(g_pool)
    defer tx.Release()
    try queries.Withdraw(tx, source, amount)
    try queries.Deposit(tx, target, amount)
    try tx.Commit()
end
```

## 5. Queries in `.sql` files

```sql
-- queries/users.sql
-- name: UserByEmail :one
SELECT * FROM users WHERE email = :email;

-- name: Adults :many
SELECT id, name FROM users WHERE age >= :min_age ORDER BY name LIMIT :max_rows;
```

A file that writes `import queries` (Persian `پرسمان ها`) gets these files of
its project, compiled during the build. Nothing is generated on disk.

```salam
import queries

found := try queries.UserByEmail(c, email)          // User?
adults := try queries.Adults(c, 18, 20)             // Vector<AdultsRow>
```

| kind        | result                    |
| ----------- | ------------------------- |
| `:one`      | the row, or `null` (`T?`) |
| `:many`     | `Vector<T>`               |
| `:exec`     | nothing                   |
| `:execrows` | changed rows, `i64`       |

- When the result columns are exactly the columns of a model's table, the type
  is that model. Otherwise it is `<Name>Row`, a type of the importing package.
- A `:name` parameter becomes a function parameter of that name, in order of
  first appearance. A name used twice is one Salam parameter, bound twice where
  the dialect uses `?`.
- A parameter has the model's custom type when it is compared with that column,
  listed in `IN (...)` or written to it. Anywhere else, such as inside `LIKE`,
  it has the plain type.
- `?` and `$1` are build errors: every parameter needs a name.
- PostgreSQL must be able to work out each parameter's type. Where it cannot,
  such as an argument of `CONCAT`, the query builds but fails when it runs; write
  `:part::text`, or join with `||`.
- A `::` cast and text inside a string are never parameters.
- `-- name:` headers are the ones `salam sql generate` reads today.
- `SELECT *` on one table is sent to the database with the columns named, so a
  column added later does not shift what is read.

## 6. Column types

The diff writes these types and the build check accepts them.

| Salam                        | SQLite               | PostgreSQL       | MySQL           |
| ---------------------------- | -------------------- | ---------------- | --------------- |
| `i8`, `i16`, `u8`            | INTEGER              | SMALLINT         | SMALLINT        |
| `int`, `u16`                 | INTEGER              | INTEGER          | INT             |
| `i64`, `u32`                 | INTEGER              | BIGINT           | BIGINT          |
| `f64`                        | REAL                 | DOUBLE PRECISION | DOUBLE          |
| `bool`                       | INTEGER              | BOOLEAN          | TINYINT(1)      |
| `str` with a maximum length  | TEXT                 | VARCHAR(n)       | VARCHAR(n)      |
| `str` without one, enum      | TEXT                 | TEXT             | TEXT            |
| `str`, format `uuid`         | TEXT                 | UUID             | CHAR(36)        |
| `str`, format `ulid`         | TEXT                 | CHAR(26)         | CHAR(26)        |
| `str`, format `decimal(p,s)` | INTEGER(p,s), scaled | NUMERIC(p,s)     | DECIMAL(p,s)    |
| `u64`                        | refused              | NUMERIC(20,0)    | BIGINT UNSIGNED |
| numbered key                 | INTEGER PRIMARY KEY  | identity         | AUTO_INCREMENT  |

### Custom types

A short text, a big counter or a percentage is a validated type, which Salam
already has. No new type system is needed: the ORM reads the base type and the
settings.

```salam
pub type ShortText: str
    length = 0 to 255
end

pub type Percent: int
    range = 0 to 100
end

pub type ViewCount: i64
    range = 0 to 9000000000000
end
```

| type        | column in PostgreSQL | from                             |
| ----------- | -------------------- | -------------------------------- |
| `ShortText` | VARCHAR(255)         | the maximum of `length`          |
| `Percent`   | SMALLINT             | an `int` range that fits 16 bits |
| `ViewCount` | BIGINT               | the base `i64`                   |

- `length`, `range`, `values`, `pattern` and `check` are enforced by the type
  itself, when a value is built and when a row is read.
- Changing a setting that changes the column type, such as a longer `length`,
  shows up in `salam migrate diff`.
- Database `CHECK` constraints for `range` and `values` are written only with
  `checks = true` under `[db]`. They protect against other programs writing
  the same tables, at the price of a migration whenever a setting changes.
- An `int` range narrows the column, an `i64` range does not.
- A distinct or validated type without these settings has the column type of
  its base. `ulid` is a new built-in format.
- A plain enum is stored as the name of its case.
- `T?` is a nullable column. Every other field is NOT NULL.
- `n` in `VARCHAR(n)` is the maximum `length`. MySQL cannot put a unique key or
  an index on plain TEXT, so there a unique, indexed or key `str` with no
  maximum length is a build error. The same holds for a `str` with a default
  other than NULL, because TEXT takes no plain default there.
- `diff` writes the type of the table above. The build check is wider: it takes
  any column of the same kind that can hold every value, so `INTEGER` passes
  for a `Percent` and `VARCHAR(255)` for a maximum length of 254, but `INT`
  fails for an `i64`. It reads the SQL type name, not only the broad kind of the
  catalog.
- `diff` always writes foreign keys as table constraints: MySQL ignores a
  `REFERENCES` written on a column.
- Exact decimals and `u64` have their own rules, below.
- A `time.DateTime` field (also `time.DateTime?`) is a time column:

  | database   | column      | what is stored                 |
  | ---------- | ----------- | ------------------------------ |
  | SQLite     | INTEGER     | seconds since 1970             |
  | PostgreSQL | TIMESTAMPTZ | the instant                    |
  | MySQL      | DATETIME    | UTC, whatever the session says |

  Values are whole seconds: fractions are dropped. A time cannot be a key. A
  time column in a SQLite migration cannot have a text default such as
  `CURRENT_TIMESTAMP`. `diff` does not write a change of a column to or from a
  time, because the stored values would not survive it. On MySQL, `NOW()` and
  `CURRENT_TIMESTAMP` follow the session time zone, while the ORM reads a
  `DATETIME` as UTC: SQL written outside the ORM should use `UTC_TIMESTAMP()`.

- A `Vector<u8>` field (also `Vector<u8>?`, or an alias of it) is a
  blob column:

  | database   | column   | what is stored |
  | ---------- | -------- | -------------- |
  | SQLite     | BLOB     | the bytes      |
  | PostgreSQL | BYTEA    | the bytes      |
  | MySQL      | LONGBLOB | the bytes      |

  Empty bytes and NULL stay different. A blob cannot be a key, because keys are
  also page cursors. SQLite and PostgreSQL take `unique` and `index` on a blob
  (PostgreSQL refuses a value too large for its index at runtime), while on
  MySQL it is a build error. The check also takes `BLOB` and `MEDIUMBLOB` on
  MySQL, which hold 64 KB and 16 MB. `diff` does not write a change of a column
  to or from a blob. In `queries/`, a parameter or result that is a blob column
  is a `Vector<u8>`, also through `COALESCE`, `MIN` and `MAX`. Another function
  of a blob, such as `hex(data)`, is read as text.

  `db.Args` takes bytes with `sql.AddBlob`, which copies them, and a row gives
  them back with `Blob(col)` as a new vector. In a route of an API project
  whose row texts are freed after the answer (section 12 of `API_SHAPE.md`),
  the bytes of the rows that `db.orm` and `queries/` read are freed with them.
  Such a vector is lent (`db.HeldBlob`): `Free()` on it or on a copy does
  nothing to the bytes, and `Push`, `Insert` or `Reserve` move it to a buffer
  of its own first. That buffer belongs to the program again, so free a vector
  you grew. Everywhere else (console programs, a route that may keep a row, and
  your own calls of `Blob(col)`) the bytes belong to the caller, who calls
  `Free()` when done, or else they stay allocated.

### Exact decimals

Money is a validated `str` with a `decimal(precision,scale)` format:

```salam
pub type Price: str
    format = "decimal(12,2)"
end
```

`p` is 1 to 65 and `s` is 0 to `p`. The value is canonical text: ASCII digits,
exactly `s` digits after the point, at most `p - s` before it, no `+`, spaces,
exponent, extra leading zeros or `-0.00`. So `"12.50"` is a `Price` and `"12.5"`
is not. Equal values are equal text, and the text is what the database gives
back and what JSON carries. No floating point number is involved anywhere.

- It is built and checked like every validated type: a wrong constant is a
  build error, a wrong value at runtime throws. A field default is not checked
  by the type, so the ORM checks every value again when it is bound and when a
  row is read.
- `<` and `>` on two such values compare text, not numbers. Use `decimal.Cmp`.
- Arithmetic is `std/decimal`: `decimal.Parse(price as str, ok)`, then
  `ToStr` and cast back. `ToStrFixed` rounds, so call it only when rounding is
  meant.
- The field type is not `decimal.Dec`. A validated type cannot be built on a
  struct, a `Dec` owns memory that every reader of a row would have to free, and
  JSON would carry its limbs and not the number.
- A decimal cannot be a key.
- PostgreSQL takes a precision up to 65 here, MySQL also needs a scale of at
  most 30. SQLite has no exact decimal type, so a value is kept as the whole
  number of its smallest unit (`12.50` is `1250`) in a column declared
  `INTEGER(p,s)`, and `p` is at most 18. The declared type keeps the scale: a
  change of scale cannot go unnoticed. SQL written outside the ORM sees the
  scaled number.
- Values are bound as numbers (`sql.AddDecimal`). MySQL documents that it
  compares a decimal column with a string as floating point, which could match
  neighbouring values, so in hand written SQL write number literals without
  quotes.
- On SQLite, arithmetic in SQL does not know `p`. `balance = balance + :amount`
  can write more than `p` digits, and every later read of that row then throws.
  PostgreSQL and MySQL refuse the write. Check the amount first.

### u64

A `u64` field, also a validated type on `u64`, is `BIGINT UNSIGNED` on MySQL and
`NUMERIC(20,0)` on PostgreSQL. It is bound and read as exact digits, and a value
that does not fit throws. SQLite has only signed 64 bit integers, so it is a
build error there. A `u64` cannot be a key, because a database numbers keys and
page cursors are `i64`. A `range` on a `u64` type cannot go above the largest
`i64` yet.

### Exact columns in `queries/`

A column of an exact type (`NUMERIC` or `DECIMAL` on PostgreSQL and MySQL,
`BIGINT UNSIGNED` on MySQL, `INTEGER(p,s)` on SQLite) keeps its exactness in expressions: it is never read
as `f64` or `i64`.

- A column selected as it is, has its model type. A parameter compared with it,
  assigned to it, or added to or taken from it (`balance = balance - :amount`)
  has that type too. This also works inside a row value, as in keyset paging on
  `(total, id)`.
- On PostgreSQL and MySQL another expression, such as `SUM(total)` or
  `total * :factor`, is exact text as `str`, and its other parameters are `str`
  holding a number. A `UNION` cannot mix an exact column with another type.
  PostgreSQL itself guesses the type of a parameter from what stands next to
  it, and it refuses `COALESCE(:v, 0)` for a value with a fraction and
  `:a + :b` altogether. Write `COALESCE(:v, 0.0)` or `CAST(:a AS NUMERIC) + :b`.
- On SQLite the database only sees scaled integers, so the scale of anything
  else would be wrong, and it is a build error: a literal other than `0` or
  `NULL`, a column of another scale or of no known scale (a column of a
  subquery or CTE), a function such as `ABS`, `SUM` as a result,
  multiplication and division. Compare, add or assign a parameter directly to
  the column (`total > :min`, not `total > 100`), or compute in the program.

## 7. Compile time checks

The compiler builds a schema catalog from `migrations/*.sql`, up files only,
in number order. Then:

| case                                                      | result      |
| --------------------------------------------------------- | ----------- |
| a model's table or column is in no migration              | build error |
| a column cannot hold the field, or nullability differs    | build error |
| a NOT NULL column without default that the model lacks    | build error |
| a unique constraint of the model is missing               | build error |
| the primary key of the table differs from the model's key | build error |
| a query names an unknown table or column                  | build error |
| a query compares a column with a value of another type    | build error |
| a nullable or defaulted column that the model lacks       | allowed     |

Errors point at the field or at the line of the `.sql` file, and say to run
`salam migrate diff` when that is the fix. Diagnostic codes are assigned in the
batch that adds them.

The language server shows the same errors, including those in `.sql` files,
which are checked again when a `.salam` file is edited or saved. It reads the
`.sql` files from disk, so unsaved changes in them are not seen.

The editor renames a query: the `-- name:` line, every `queries.X` and every
`XRow`, in open and closed files of the project. Renaming from `XRow` asks for a
new name that ends in `Row`. The rename is tried first on a copy of the project,
and is refused, changing nothing, when:

- the new name is not a query name, starts with `_`, or is taken by another
  query, row type or struct;
- a file that uses the queries does not build before the rename or after it, or
  the copy cannot resolve something outside the project folder;
- a mention of the old name is left that the editor cannot edit, such as one in
  a branch that is not compiled;
- a `.sql` file has unsaved changes. The server asks to be told about open
  `queries/*.sql` files (dynamic registration). An editor that does not support
  that shows the server only the saved files, so save `.sql` files first.

A rename also starts on the name in the `-- name:` line of the `.sql` file,
in an editor that lets the server register rename for those files. Files of the
project are found by their folder, so a file outside it that includes one of
them is not checked. The copy holds `.salam`, `.sql`, `.toml`, `.json`,
`.lock` and `.cfg` files, and at most 40 files that use the queries are checked.

The editor also refuses a field rename that would leave the project not
building, which includes a stored field without `@db`, because its column would
change. Adding `was(new, "old")` would not help: the project still does not build
until `salam migrate diff` has written the migration. Write such a rename by
hand, with `was(...)` and `salam migrate diff`.

## 8. Runtime

- A small package, `std/db/orm` (Persian `نگاشت`, proposed), holds `Pool`,
  `Session` and the errors. The rest is derived per model. `db.ArgsTx` gained
  `Changes`, `LastInsertId` and `Error` for it.
- Values are always bound, never put into the SQL text.
- A unique violation has the error kind `AlreadyExists`, so "email taken" needs
  no query before the insert, which two requests could both pass.
- A validated type is checked again when a row is read, so an `Email` can
  always be trusted. A bad row throws with the table, column and key.
- Opening a driver that is not the project's `dialect` fails.

## 9. Migrations

```
$ salam migrate diff add_bio
wrote migrations/004_add_bio.sql
wrote migrations/004_add_bio.down.sql
```

`diff` compares the models with the catalog of the existing migrations. It
needs no database and applies nothing: you read the files, edit them if needed
and run `salam migrate up`.

- It loads the models without the checks of section 7 and without compiling
  `queries/`, so it works when they disagree and in a new project.
  Function bodies are not compiled, in the program or in its packages, so code
  that already uses a new column does not stop it. A constant used as a default,
  also in arithmetic, is written as its value.
  A default that calls a function or reads a variable cannot be written in SQL,
  so the column gets none.
- A column that no field names is kept and reported. It is dropped only with
  `--allow-drop`. A NOT NULL one with no default stops `diff`, because the
  build check would fail.
- A rename looks like a drop and an add. Write `was(new, "old")`, and remove it
  once the migration exists.
- A table that no model describes is listed and left alone. It is dropped only
  when named: `--drop-table=old_logs`.
- A new NOT NULL column with no default, on a table that may hold rows, is
  refused with a hint to add a default.
- What SQLite cannot `ALTER` (a column type, nullability, a foreign key) is
  written as a table rebuild: a new table, a copy of the rows, a drop and a
  rename, with the indices made again. A column that no field names is carried
  over. The file is marked `-- salam: rebuild`, and the migrator then turns
  foreign keys off for that step, so dropping the old table does not delete
  child rows, checks them before committing and turns them on again. Keep the
  mark when you edit the file, and do not run such a file with another tool
  while foreign keys are on.
- A rebuild is refused when it could lose something the catalog does not hold:
  any trigger or view in the migrations, and `CHECK`, `COLLATE`, generated
  columns, `AUTOINCREMENT`, `WITHOUT ROWID`, `STRICT`, `ON UPDATE`, partial or
  expression indices on the table.
- A decimal column only grows: a larger precision with the same scale, or on
  PostgreSQL and MySQL also a larger scale when the digits before the point stay.
  There is no down file, because narrowing rounds. Every other change to or from
  a decimal or `u64` column is refused.
- The other type changes it writes are integer to text, and integer to `f64`, which
  is exact up to 2^53. Text to a number and `f64` to text are refused. The down
  file copies the text of an integer back into the integer column.
- A change of the primary key is refused on every database.
- Indices and foreign keys that `diff` wrote are named `uq_`, `ix_` and `fk_`
  plus the table and columns. Only those names are dropped again.
- A default is written when a table or column is created, and again when the
  default of the field no longer matches the one in the migrations. PostgreSQL
  and MySQL get `ALTER COLUMN ... SET DEFAULT`, SQLite a table rebuild. The
  values are compared, not the text: `18`, `'18'` and `(18)` are the same, and
  so are `TRUE` and `1`.
- A column that has no default in the migrations does not get one when the
  default of the field is `0`, `0.0`, `false` or `""`: such a default is mostly
  there so that the struct can be built, and migrations written by hand, the
  starter of `salam init` among them, have none. Any other value is written.
  Where the type or nullability of the column changes, MySQL and SQLite write
  the whole column again, and then it carries the default of the field.
- A default in the migrations that `diff` cannot compare, such as
  `CURRENT_TIMESTAMP`, a function or any other expression, is left alone. So is
  the default of a column the database numbers, and a field whose default is not
  a literal or an enum case (a constant, or the value of an optional field),
  which is not written either.
- A field with no default never removes one: it could have been written by hand
  for `ADD COLUMN`. `diff` says that it is kept; remove it with a migration of
  your own.
- A changed default that cannot be written (a SQLite table that cannot be
  rebuilt, a MySQL `TEXT`, `BLOB` or `JSON` column) is reported, and the other
  changes are still written.
- An enum is written as `VARCHAR` of its longest case on PostgreSQL and MySQL.
- Before writing, the SQL is applied to the catalog: a second `diff` must find
  nothing, and a down file, when there is one, must restore the old shape. A
  change that cannot be undone gets no down file.
- Hand written triggers, views and data fixes stay as they are.

`orm.Migrate(c)` applies the migrations that were put into the program at
build time, so a console tool ships as one file. It returns how many ran,
refuses to run inside a transaction and shares its history with
`salam migrate`. The program applies them on the session it is given; the
command takes its database URL from `--database` or the environment.

## 10. Layers

In an API project, `orm` and `queries` are used in `store/` (W361 covers
them). `services/` calls `store/`, and a transaction over several writes is one
function of `store/`. A model is still never the result of a handler.

## 11. Non-SQL stores

Redis and the search engines have no common query language, and this design
does not invent one. Each gets a typed store in its own client package, over
ordinary structs and the JSON derive. It is not part of `std/db/orm`: there is
no model, no `[db]` setting and no compiler support.

```
users := redis.NewStore<int, User>(client, "user")
try users.Put(7, value)
found := try users.Get(7)          // User?
removed := try users.Delete(7)     // bool

movies := meilisearch.NewStore<str, Movie>(search, "movies")
hits := try movies.Search("carol", 5)
```

| method   | Redis    | Meilisearch                        |
| -------- | -------- | ---------------------------------- |
| `Put`    | `SET`    | add or replace, waits for the task |
| `PutFor` | `SETEX`  |                                    |
| `PutAll` |          | one task for many documents        |
| `Get`    | `GET`    | get a document                     |
| `Has`    | `EXISTS` | get a document                     |
| `Delete` | `DEL`    | delete and wait                    |
| `Search` |          | `Search` and `SearchWith`          |

The rules both follow:

- The id type is a type argument of the store, not of each call, so one store
  has one kind of id. A string or any integer works.
- A missing record is an empty `T?` or `false`. Everything else is thrown: no
  connection, a refused command, a failed task, or stored JSON that is not the
  struct. Decoding ignores unknown keys, so a removed field does not break old
  records.
- An id cannot change where a request goes. Redis keys are `prefix:id` with
  `%` and `:` of the id escaped; the commands themselves are length prefixed.
  Meilisearch IDs and index names must be letters, digits, `-` and `_`, which
  is the server's own rule, checked before a request. This also keeps an empty
  id from turning a document path into the list of all documents.
- Meilisearch keeps the id inside the document, in the field `key` (`id` by
  default). `Put` adds it when the struct lacks it and refuses a different one.
  It is always sent as the primary key, so the server does not guess one.
- A stored record that lacks a field the struct has now gets that field's
  default, or the empty value.
- The caller owns the texts of a returned struct. Unlike SQL rows they are not
  handed to the current call (section 12), so an API handler does not free
  them by itself.
- A store holds no state of its own besides the client. A Redis client is one
  connection and belongs to one thread.

Elasticsearch, OpenSearch, Typesense and MongoDB have the same store, made
with `NewStore<K, T>` of their package:

```
films := elasticsearch.NewStore<str, Film>(client, "films")
docs := opensearch.NewStore<int, Film>(search, "films")
shows := typesense.NewStore<str, Film>(ts, "films")
people := mongodb.NewStore<int, User>(mc.DB("app").Coll("users"))
```

| method   | Elasticsearch, OpenSearch           | Typesense                | MongoDB                  |
| -------- | ----------------------------------- | ------------------------ | ------------------------ |
| `Put`    | index, waits for the refresh        | upsert                   | `ReplaceOne` with upsert |
| `PutAll` | `_bulk`                             | import, action upsert    | one batch of upserts     |
| `Get`    | get the source                      | get a document           | `FindOne`                |
| `Has`    | get without the source              | get a document           | `FindOne` of `_id`       |
| `Delete` | delete                              | delete                   | `DeleteOne`              |
| `Search` | `multi_match`, `SearchWith` any DSL | `query_by`, `SearchWith` | `$text`, `SearchWith`    |

The rules above hold for them too, with these differences:

- Elasticsearch and OpenSearch use the id as `_id`, percent encoded in the
  path, and keep it in the field `key` too. An empty id, `.` and `..` are
  refused. An index name that is empty or could name several indices or another
  route (`, * / ? #`, a leading `_`, `-` or `+`, spaces) is refused. A 404 is a
  missing document only when the server says so; a missing index is thrown.
  A search that timed out or lost a shard is thrown. `refresh` is `wait_for`
  by default.
- Typesense wants `id` to be a string, so the store writes it as one and turns
  it back into a number when the struct's `id` is a number. With another `key`
  field the value's field must equal the id. An empty id, `.`, `..`, `export`,
  `import` and `search` are refused, since they are other routes.
- MongoDB maps a struct through its JSON form into BSON, so there is one mapping
  for all stores and the field names are the JSON ones. The cost: a
  `time.DateTime` or a byte list is stored as JSON writes it, not as a BSON date
  or binary; a whole decimal such as `1.0` is stored as an integer; NaN and
  Infinity become null; a `u64` above the signed 64 bit range is refused. A
  document from another program that holds a BSON date, ObjectId, decimal128 or
  a double in an integer field may not decode, and that is thrown.
- No value of a MongoDB filter is built from text: the id is one BSON value, so
  `$ne` as an id is only a string. A key that starts with `$` is refused at any
  depth of a stored value. The filter given to `SearchWith` is the caller's own.
- `Search` on MongoDB needs a text index on the collection and throws without
  one.

Not done: a Redis index for searching.

## 12. Risks

- **Memory.** A row reader is given a `Session` and nothing else, so it hands
  each text and blob it reads to the current call (`db.HeldText`,
  `db.HeldBlob`). The API wrapper frees them after the answer is sent, only for a route where the compiler can
  show that nothing keeps them past the call (API_SHAPE.md, section 12). Any
  other route, and a program that is not an API project, keeps them as before.
  A list of rows is freed by the code that makes it or, when returned, by the
  wrapper only if the compiler can show that the call made it.
- **Bootstrap.** The compiler and the `std` it imports must still build with the
  previous release.

## 13. Order of work

Each row is one pull request from `main`. None is stacked on another.

| #   | work                                                                                                                                            |
| --- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | this document                                                                                                                                   |
| 2   | `std/db/sql`: keys, unique constraints, indices, foreign keys and default text in the catalog                                                   |
| 3   | `std/db/sql`: `:name` parameters                                                                                                                |
| 4   | `std/db/orm`: `Session`, pools, errors; the existing generator binds its parameters; check that PostgreSQL takes bound text for a `UUID` column |
| 5   | compiler: model members, `[db]`, the checks of section 7, the `ulid` format (also `std/core/validate.salam`)                                    |
| 6   | compiler: `Insert`, `Get`, `Update`, `Delete`, then `Page` on its own                                                                           |
| 7   | compiler: `queries/`                                                                                                                            |
| 8   | `salam migrate diff` and embedded migrations                                                                                                    |
| 9   | freeing of rows, `salam init` starters, `salam new model` and `query`, LSP, docs in `en` and `fa`                                               |
| 10  | later: non-SQL adapters (done, section 11; a Redis search index is not), blob columns                                                           |

Done means:

- the generated SQL of each dialect has golden tests, and so has each
  diagnostic;
- a project goes from models to `diff`, `up`, every operation, a rolled back
  transaction and `down`, with a numbered, a UUID, a ULID, a natural, a
  composite and no key, on SQLite, PostgreSQL and MySQL;
- `diff` run twice reports no change, and after `up` the columns, nullability
  and unique keys of the live database match the models;
- list and get handlers hold their memory in `tools/bash/test-api-rss.sh`, also
  with AddressSanitizer;
- `run-tests.sh api init` passes from a clean checkout.

## 14. Open points

- The Persian spellings in sections 3 and 8.
- Whether the database should make UUIDs itself where it can, instead of the
  program.
- `Page` pages by key, so with `"uuid4"` or a natural key the order is stable
  but not the order of creation. Ordering by another column is a query in
  `queries/` unless that proves too common.
- `Update` writes all columns. Writing only some is a query.
- A unique violation is found from the words of the database. A server that
  answers in another language gives `Io`. Reading SQLSTATE and the MySQL error
  number would fix that.
