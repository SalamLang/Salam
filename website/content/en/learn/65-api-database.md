---
title: Tables from structs: the built-in ORM
part: API projects
summary: A struct with table = "..." is a table: migrations written for you, Insert, Get, Update, Delete and pages, your own SQL checked while the program is built, and transactions
seo_title: Salam ORM: structs as tables, migrate diff, typed SQL queries | Lesson
description: Store Salam structs in SQLite, PostgreSQL or MySQL: [db] in salam.toml, salam migrate diff, orm.Migrate, orm.Insert, Get, Update, Delete and Page, queries/*.sql checked at build time, and transactions.
keywords: Salam ORM, salam migrate diff, orm.Insert, import queries, typed SQL
lead: You describe a table once, as a struct. The compiler writes the SQL for it, and refuses to build a program whose structs or queries disagree with the database. This lesson builds a small console program that does all of it. Every command here was run, and the output shown is what it printed.
---

## A struct is a table {#model}

The ORM is turned on by a `[db]` section in `salam.toml`. The dialect is `sqlite`, `postgres` or `mysql`.

```toml
[package]
name = "shop"
version = "0.1.0"

[db]
dialect = "sqlite"
```

`salam new model user` writes `models/user.salam`. Fill it in:

```salam
pub type Email: str
    length = 3 to 120
end

pub struct User:
    table = "users"
    pub id: int = 0
    pub email: Email = "a@b.c"
    pub name: str = ""
    pub age: int = 18
    unique(email)
end
```

A struct with `table` is stored; other structs are left alone. `id` is the key, and an integer key is numbered by the database. A validated type such as `Email` is checked again when a row is read, and `unique(email)` becomes a unique index. A console program includes its model files itself.

## The migration is written for you {#migrate}

Make the folder for your own queries first, then compare the structs with what the migrations build so far:

```
salam new query users
salam migrate diff create_users
```

It opens no database. It writes `migrations/001_create_users.sql` and the matching `.down.sql` for you to read:

```sql
CREATE TABLE "users" (
    "id" INTEGER PRIMARY KEY,
    "email" TEXT NOT NULL DEFAULT 'a@b.c',
    "name" TEXT NOT NULL DEFAULT '',
    "age" INTEGER NOT NULL DEFAULT 18
);

CREATE UNIQUE INDEX "uq_users_email" ON "users" ("email");
```

## Your own SQL {#queries}

Simple reads and writes need no SQL. For the rest, write it in `queries/users.sql`. A name line makes the statement a function:

```sql
-- name: Adults :many
SELECT * FROM users WHERE age >= :age ORDER BY name;
```

`queries.Adults(c, age)` returns a list of `User`, because `SELECT *` covers the whole struct. `:one` returns one row or nothing, and `:exec` only runs. The statement is checked against the migrations while the program is built, so a misspelled column stops the build at the line of the `.sql` file:

```
error[E470]: queries/users.sql:8: no column named "agee" in this statement
```

## The program {#program}

This is all of `main.salam`:

```salam
import db
import db.sqlite
import db.orm
import queries

include user_model "models/user.salam"

func open(): dyn db.BoundConnection:
    ret sqlite.Open("shop.db")
end

func work(c: orm.Session) throw:
    println "applied", try orm.Migrate(c)

    ann := try orm.Insert(c, user_model.User { email = "ann@example.com" as user_model.Email, name = "Ann", age = 31 })
    _bob := try orm.Insert(c, user_model.User { email = "bob@example.com" as user_model.Email, name = "Bob", age = 17 })
    println "added", ann.id, ann.name

    mut found := (try orm.Get<user_model.User>(c, ann.id)).Unwrap()
    found.age = 32
    println "updated", try orm.Update(c, found)

    adults := try queries.Adults(c, 18)
    each u in adults:
        println "adult", u.name, u.age
    end

    page := try orm.Page<user_model.User>(c, "", 1)
    println "first page", page.items.Len(), "more", page.next != ""

    try:
        _again := try orm.Insert(c, user_model.User { email = "ann@example.com" as user_model.Email })
    catch e:
        println "taken", e.kind == ErrorKind.AlreadyExists
    end

    println "deleted", try orm.Delete<user_model.User>(c, ann.id)
end

func both(p: orm.Pool) throw:
    t := try orm.Begin(p)
    defer t.Release()
    _c := try orm.Insert(t, user_model.User { email = "cid@example.com" as user_model.Email, name = "Cid" })
    try t.Commit()
end

func main:
    mut p := orm.NewPool(2, open)
    try:
        c := try orm.Acquire(p)
        defer c.Release()
        try work(c)
        try both(p)
    catch e:
        println "failed", e.message
    end
    orm.Close(p)
end
```

`orm.Migrate` applies the migrations, which were put into the program while it was built. A pool gives each caller its own connection, and `defer c.Release()` returns it even when something throws. Writes between `orm.Begin` and `Commit` happen together or not at all.

```
salam run main.salam
```

```
applied 1
added 1 Ann
updated true
adult Ann 32
first page 1 more true
taken true
deleted true
```

Run it a second time and it stops at the first insert, because `ann` and `bob` are already there; delete `shop.db` to start over. A broken unique rule is its own error kind, `AlreadyExists`, so there is no need to look first.

## When the struct changes {#change}

Add a field to `User`:

```salam
pub bio: str? = null
```

The build now stops, because the database has no such column:

```
error[E465]: column 'bio' of table 'users' is in no migration; add it with a migration
```

`salam migrate diff add_bio` writes the step, and `salam run` applies it. A rename needs `was(new, "old")` in the struct, so that the data is kept. See [the tools lesson](/learn/api-tools/#migrate-diff) for what `diff` refuses to do.

## In an API project {#api}

The same structs, migrations and queries work in an API project, where `orm` and `queries` belong in `store/`; `salam check` warns (W361) when another layer imports them. The texts and `Vector<u8>` blobs of the rows a route reads are freed after the answer is sent, when the compiler can show that nothing keeps them past the call. It also reads every method of the project, so one method that stores into such a global keeps the texts for every route. A route that stores a text, list, map or struct in a global keeps them, so a login that records a session does not free the rows it read.
