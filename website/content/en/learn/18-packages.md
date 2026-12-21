---
title: Packages and files
part: Larger programs
summary: Packages, include and import, pub and privacy, folder packages and project layout
seo_title: Packages and includes in Salam | Lesson 18 of the Salam course
description: Splitting a Salam program across files: packages, include with aliases and project-root paths, importing standard library packages, pub and private members, packages that span a folder, bilingual names, the order of definitions and the layout of a project.
keywords:
lead: Larger programs are written across several files. Each file belongs to a package, and a package shares with the rest of the program only what it marks pub.
---

## Packages {#package}

A file that begins with `package name` belongs to that package. Only the functions, constants, types and fields marked `pub` can be used from outside it; everything else is an internal detail that you are free to change later without breaking anyone. A file without a `package` line is in the package `main`.

{{example.pkg-lib}}

This file has no `main` of its own, so on its own it does not run; it is meant to be included by a program, as in the next section.

## Including your own files {#include}

`include name "file.salam"` brings in a file of your own project under a short name, and you reach its public members as `name.thing`. The path is relative to the file that does the including.

{{example.pkg-include}}

- The name is optional: `include "lib/money.salam"` is reached as `money.Format(...)`, after the filename. Give it a name whenever the filename is long or unclear.
- A path that starts with `@/` starts at the project root instead of at the current file, so `include "@/lib/money.salam"` means the same file from every folder of the project. Build from the project's folder so the root is where you expect it.
- Do not start a path with `./`. The compiler stops with `E008: include path './lib/money.salam' must not start with './'` and tells you the two spellings it does accept.
- A file that cannot be found is an error too (`E008: included file not found`), never something skipped quietly.

## Importing a library {#import}

Standard library packages are imported by name, without quotes: `import str`, `import os`. A package inside another one is written with a dot, as in `import encoding.json`, and is used through its last part, `json.Get(...)`. In short: `import` is for libraries and `include` is for your own files.

{{example.pkg-import}}

{{example.pkg-dotted}}

An import nobody uses is an error (`E082: unused import`), so the imports at the top of a file always tell the truth about what the file depends on.

## pub and private {#private}

Privacy works on struct members too. In this bank package, `owner` is public but `balance` is not, so the only way to change a balance is through `Deposit` and `Withdraw`, which check every amount. The helper `valid_amount` is private as well. `Account.Open` is a static constructor, the usual way to hand out a ready-made value of a type whose fields are private.

{{example.pkg-bank}}

{{example.pkg-private}}

From the program, `acc.balance` would be refused with `E017: field 'balance' is private in struct 'Account' (mark it 'pub')`, and calling the private helper with `E017: 'valid_amount' is not exported by package 'bank' (mark it 'pub')`. Make something `pub` because other code is meant to use it, not to silence an error: everything public is a promise you have to keep.

## A package across a folder {#folder}

When a package grows, split it across several files in one folder. Name the folder after the package and give it a file of the same name: `shop/shop.salam`. Including that file brings in every other `.salam` file in the folder as part of the same package.

| File               | What it holds                                                                    |
| ------------------ | -------------------------------------------------------------------------------- |
| `pkg-folder.salam` | The program; it includes `shop/shop.salam`                                       |
| `shop/shop.salam`  | `package shop`, `import str`, the private `price_label` and the public `Welcome` |
| `shop/cart.salam`  | `package shop` and the public `Total`                                            |

{{example.pkg-folder}}

The files of one package share everything: `cart.salam` calls the private `price_label` from `shop.salam`, and uses `str` without importing it, because the package already imports it once.

## Names in two languages {#bilingual}

In an English file you write the English names, and a Persian one such as `str.طول` is an error; a Persian file needs the Persian names. Every standard library function carries both: its Persian name is written next to it in the library source with `@fa`. Give your own public functions both names the same way, and Persian files can call them too:

{{example.pkg-bilingual}}

A Persian program that includes this file calls `دوبار(۲۱)` and gets the same 42.

## The order of definitions {#order}

Salam asks for a fixed order of the top-level definitions in every file, so that every file reads the same way, and each step has its own error code:

1. `package`
2. Imports, then includes (an import after an include is `E108`)
3. Constants and global variables (`E084` and `E085` when they come after a function or type)
4. Types: structs, enums, interfaces and `impl` blocks (`E087` when one comes after a function)
5. Functions, private ones first and public ones last

`salam format` tidies a file up and does much of this moving for you.

## Laying out a project {#project}

`salam new shop` creates a folder `shop` with `main.salam`, which holds `main`, and a `salam.toml` that names the project. Every project starts at `main.salam`: inside that folder a bare `salam build` builds that file into a program named after the folder, and a folder without it does not build. From there a project usually grows like this:

- `main.salam` stays short: it reads arguments, calls into the packages and prints results.
- Each area of the program gets a folder that is a package: `cart/cart.salam`, `store/store.salam`, each split into more files as it grows.
- Packages include each other with `@/` paths, so moving a file does not break the includes inside it.
- Each package keeps its public surface small and documents it with `@en` and `@fa` names.

## Everything ships with Salam {#builtin}

The whole library is installed with the compiler, including the database clients such as `db.sqlite`, `db.postgres` and `db.redis`, machine learning (`tensor`, `nn`, `llm`), audio, network services such as `grpc`, `ssh` and `net.websocket`, and `gui.webview`, `opencv` and `excel`. They are imported like any other library with nothing to add first. A library that needs a system library, such as `db.sqlite`, builds or finds it the first time you compile a program that imports it.

## Files that Salam writes {#generated}

Everything the `salam` command creates can be deleted; it is written again the next time it is needed. The ones you meet first:

- `<name>` (`<name>.exe` for a Windows target) is the program, next to the source. `-o FILE` or `--output=FILE` picks another path.
- `.salam-build/` is a scratch folder with the object cache and temporary files. `SALAM_BUILD_DIR` moves it. Builds of different entry files in one folder get their own subfolder.
- `index.html` and `index.css` come from `salam build --platform=web`, `dist/server` and `dist/public` from `--ssr`, and `build/<platform>/` from an app target such as `--platform=android`.
- `salam.lock` records the exact versions and checksums of the packages a project uses (see below). Commit it.
- Downloaded packages are in `~/.salam/pkg` (`SALAM_PKG` moves the folder) and programs built by `salam install` in `~/.salam/bin`.
- Add `.salam-build/` and `dist/` to `.gitignore`; `salam init` and `salam new` write that file for you. `salam deps clean` empties the package folder, and deleting `.salam-build/` or `dist/` is always safe.

The complete list, with the option that writes each file, is [docs/GENERATED_FILES.md](https://github.com/SalamLang/Salam/blob/main/docs/GENERATED_FILES.md).

## Packages from GitHub {#remote}

Packages written by other people live in their own repositories. A package that is not in the standard library is named by its repository and imported with a string: `import "github.com/owner/repo"` binds `repo`, and `import "github.com/owner/repo/sub"` reaches the package in that repository's `sub` folder. Such an import only works inside a project, because the project's `salam.toml` says which version to use and `salam.lock` records exactly what was downloaded, so every machine builds the same code.

| Command                               | What it does                                                                                                                                |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `salam add github.com/owner/repo`     | Adds the newest release (or `@v1.2.0`) to `salam.toml`, downloads it and updates `salam.lock`                                               |
| `salam remove github.com/owner/repo`  | Takes it out of both files                                                                                                                  |
| `salam update`                        | Moves every package, or the ones named, to its newest release with the same major version; `salam update pkg@latest` crosses to a new major |
| `salam deps`                          | Downloads whatever `salam.lock` lists and checks each checksum; run it after cloning a project                                              |
| `salam install github.com/owner/tool` | Builds a program's `main.salam` and puts it in `~/.salam/bin`; with no name it installs the project you are in                              |
| `salam uninstall hello`               | Removes a program `salam install` put there; with no name it lists them                                                                     |
| `salam search websocket`              | Finds packages in the standard library and in the package registry                                                                          |

Packages are kept once per version under `~/.salam/pkg`. Downloading uses Git when it is installed; without Git, packages on GitHub are fetched as an archive and unpacked by Salam itself. A dependency of a dependency is found from that package's own `salam.toml`, and when two of them ask for different versions the newer one is used.

> [!NOTE]
> Adding, updating, writing and publishing packages has a page of its own: [the package manager](/packages/).

> [!NOTE]
> Every standard library package has a page of its own in the [library reference](/std/), and the [next lesson](/learn/rules/) collects the errors the compiler reports, including the ones above.
