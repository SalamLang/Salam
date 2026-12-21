# RFC 0001: feature owned files and optional dependencies

Status: draft
Author: Seyyed Ali Mohammadiyeh
Date: 2026-12-21
Pull request: the pull request that adds this file

## Summary

`salam.toml` can already name features and profiles. This adds the two parts
that are left of issue #5876: files that exist in the project only when a
feature is on, and dependencies that are downloaded only when a feature asks
for them.

## Motivation

One codebase builds several sites. Today a feature can only switch code inside
a top level `if NAME:`. A route file, a middleware or a migration of the shop
module is still part of every site, and a payment package is downloaded for a
site that sells nothing.

```salam
if commerce:
    import "github.com/me/pay"
end
```

The `if` removes the import from the build. It cannot remove a file under
`routes/`, and it does not stop `salam deps` from fetching the package.

## Design

### Files that belong to a feature

A new table lists paths per feature. A path is a file or a folder (which ends
in `/`), relative to the folder of `salam.toml`.

```toml
[features]
default = []
commerce = []

[feature_files]
commerce = ["routes/shop/", "rpc/cart.salam", "migrations/002_orders.sql"]
```

- A file that no list names is always part of the project.
- A listed file is part of the project when at least one feature that lists it
  is on. Otherwise the compiler does not read it: no route, no type, no
  function, no page.
- A key that is not a feature, a path that does not exist and a path outside
  the project are errors.
- The rule applies everywhere the compiler collects files from a folder:
  `routes/`, `middleware/`, `rpc/`, `types/`, `inputs/`, `outputs/`, `models/`,
  `services/`, `store/`, `pages/`, `components/`, `stores/`, `server/` and
  `migrations/`. An explicit `include` of a file that is
  off is an error that names the feature.

Persian projects use the same table. Feature names may be Persian.

```toml
[features]
default = []
"فروشگاه" = []

[feature_files]
"فروشگاه" = ["routes/shop/", "migrations/002_orders.sql"]
```

```salam
اگر فروشگاه:
    واردسازی "github.com/me/pay"
پایان
```

### Migrations

- A migration of a feature that is off is not pending and is not applied.
- When the feature is turned on later, its migrations are pending, even when
  their numbers are lower than the last applied one. `salam migrate status`
  marks them as late. A feature migration may therefore only depend on
  migrations that are always present or that belong to the same feature.
- Turning a feature off does not run a down step. The applied version stays in
  the table, and `status` shows it as belonging to a feature that is off instead
  of reporting a missing file.
- `down` undoes the migration that was applied last, not the one with the
  highest number. Today it takes the highest number, which is wrong once a late
  migration exists, so the migration table has to record the order of
  application.
- When the migration to undo belongs to a feature that is off, `down` stops and
  names the feature. Run `down` with that feature on, for example
  `salam migrate down --features commerce`.

`salam migrate` takes `--profile` and `--features` like the build commands.

### Optional dependencies

```toml
[dependencies]
"github.com/me/pay" = { version = "^1.0", optional = true }

[features]
commerce = ["dep:github.com/me/pay"]
```

- `dep:PATH` in a feature list turns the dependency on with the feature. It can
  only name an entry of `[dependencies]` that has `optional = true`. A feature
  name cannot contain `:`, so the form is not ambiguous.
- `salam.lock` records every dependency, optional or not, so all profiles share
  one set of versions and checksums.
- `salam deps` downloads the required dependencies and the optional ones of the
  features that are on. `salam deps --all-features` downloads all of them.
- Importing an optional dependency that is off is an error that names the
  feature to turn on.
- `salam deps audit` checks every entry of `salam.lock` that is downloaded.

## Effect on existing code

Nothing changes for a project without `[feature_files]`, `optional` or `dep:`.
A compiler that is older than this change ignores `[feature_files]` and would
build every file. A project that uses it should set `salam` in `[package]` to
the release that adds it, but older compilers check that only while they resolve
dependencies, not on every build, so the pin alone does not protect a project.
Build scripts and CI should use a release that has the feature.

## Backends

The selection happens before semantic analysis, so every backend gets the same
program. The interpreters need nothing of their own.

## Alternatives

- A header line in each file, such as a feature comment: the owner is next to
  the code, but SQL migrations need a second syntax and a folder cannot be
  marked at once.
- A folder per feature (`features/shop/routes/`): clear, but it changes the
  layout that the API and app project shapes define, and one file cannot be
  shared by two features.
- Only `if` blocks, as today: no new syntax, but it cannot remove a route file
  or a migration.
- Separate projects with a shared package: works for libraries, not for routes
  and migrations.

## Open questions

- Should `salam check --all-profiles` also check the set with no feature on?
- Should `salam routes` list the routes of features that are off, marked as
  such, so an admin panel can show them as locked?
- Should a late migration need an explicit `--allow-late` the first time?
- How should the migration table record the order of application: a new column,
  or `applied_at` with a tie break?
