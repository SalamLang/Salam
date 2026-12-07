# Road to 1.0

Salam is at 0.7. This page lists what has to be true before the project calls
a release 1.0, and where each item stands today. After 1.0 a breaking change
needs a new major version (see [STABILITY.md](STABILITY.md)), so the list is
mostly things that are cheap to change now and expensive to change later.

Status is as of 2026-12-02. "Done" names the pull request. "In review" is an
open pull request. "Open" means no merged or open pull request addresses it;
the list was not re-tested item by item for this page, so confirm an item with
a small program before you start on it. An item that has a design decision
open says so.

## Foundations

| Item                                                                                                                                 | Status                                                                                         |
| ------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------- |
| A written language reference with the grammar, operator precedence and known quirks                                                  | Done, [LANGUAGE_SPEC.md](LANGUAGE_SPEC.md) (#4499)                                             |
| A stability policy: what may break, the deprecation rule, how changes are announced, how `salam check --fix` migrations are provided | Done, [STABILITY.md](STABILITY.md) (#4503)                                                     |
| A light RFC process for language changes                                                                                             | Done, [design/RFC_PROCESS.md](design/RFC_PROCESS.md) (#4503)                                   |
| Backend tiers and the divergences between backends                                                                                   | Done, [design/BACKENDS.md](design/BACKENDS.md) (#4501)                                         |
| Standard library tiers, stable and experimental                                                                                      | Done, [STD_TIERS.md](STD_TIERS.md) (#4508)                                                     |
| One Persian term per language concept                                                                                                | Done, [GLOSSARY_FA_EN.md](GLOSSARY_FA_EN.md) (#4513)                                           |
| A CHANGELOG with one section per release                                                                                             | Done (#4498); the draft pull request for the next version is opened by the release job (#4494) |
| A migration path from 0.x: every breaking change before 1.0 lands with a `salam check --fix` rewrite where one is possible           | Ongoing, a rule for each change                                                                |
| Source files without spaces in their names                                                                                           | Done (#4497)                                                                                   |

## The language: decisions that are hard to undo

These are the semantics where the current behaviour is surprising or
silently wrong. Fixing one later breaks programs, so each is decided or fixed
before 1.0.

| Item                                                                                                                                                                                                                                                    | Status                                                                     |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| Type-check the body of a generic function when it is declared, not only when it is used                                                                                                                                                                 | Open                                                                       |
| Compile-time exhaustiveness for `match` on integers and strings, instead of a runtime abort when no arm matches                                                                                                                                         | Open                                                                       |
| One documented numeric promotion rule (`3 * 2.5` is allowed, `y += 1.5` on an integer is not)                                                                                                                                                           | Open                                                                       |
| A closure that assigns to a captured `mut` variable: today the change is silently lost (a lambda that does `total += x` leaves `total` at 0); capture by reference or reject the write                                                                  | Open                                                                       |
| A null dereference behaves the same on every backend: a clean error in development builds, not a segmentation fault on one and a printed value on another                                                                                               | Open, the divergence is listed in [design/BACKENDS.md](design/BACKENDS.md) |
| Signed integer overflow at runtime: a defined rule, a trapping development build and explicit wrapping, checked and saturating operations                                                                                                               | Open                                                                       |
| File and line in every runtime panic (index out of bounds, divide by zero, empty pop, no match arm)                                                                                                                                                     | Open                                                                       |
| A warning does not fail a build unless the program asks for it; `salam check` and `salam run` exit codes follow that                                                                                                                                    | Open                                                                       |
| Visibility: a private type reachable through a `pub` field, and derived printing that shows private fields to other packages                                                                                                                            | Open                                                                       |
| One copy rule for structs, arrays and vectors (today structs and arrays copy and `Vector` values alias) and a visible way to share                                                                                                                      | Open, design decision                                                      |
| Read-only `this` by default, with mutation by opt-in                                                                                                                                                                                                    | Open, design decision                                                      |
| Strings: character based by default with bytes explicit (a Persian word cut by `Substr` splits a letter)                                                                                                                                                | Open, design decision                                                      |
| Data races between `go` tasks and threads: a rule that diagnoses unsynchronized writes to shared `mut` globals                                                                                                                                          | Open                                                                       |
| Consistent strictness: unused variables are errors, so dropping a non-void result and shadowing in an inner block should at least warn                                                                                                                  | Open                                                                       |
| `switch` arms that fall through, the `until` spelling of the while loop, the direction of `repeat a to b` when the bound is computed, and the file order rule: each is a deliberate past decision that the project decides to keep or change before 1.0 | Open, decide and record in an RFC                                          |

Features that only add (string interpolation in ordinary strings, named
arguments, destructuring, ranges and slices as values, methods inside `enum`
blocks, inferred type arguments) can arrive after 1.0 and are not on this
list. The optional type, `Result` and the `?` operator are being designed
separately and are not covered here.

## The compiler

| Item                                                                                                                                                                                                                                                                     | Status                     |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------- |
| Lexer: non-ASCII classified by code point, invisible and look-alike characters rejected, one normalization for names and keywords, no extra probe lex to detect the language, CRLF handled once, better recovery                                                         | Done (#4505, #4507, #4512) |
| Diagnostics: box-drawing reports, full underlines, labels and related locations, multi-line spans                                                                                                                                                                        | Done (#4502, #4515)        |
| Parser: constant-time lookahead, an unclosed bracket does not swallow the rest of the file                                                                                                                                                                               | In review (#4509)          |
| Parser: a missing `end` reported at the block that lacks it; no semantic analysis after a failed parse; recovery that does not eat the next statement; struct literals inside parentheses in conditions; bitwise operators above comparison and non-chaining comparisons | Open                       |
| Every diagnostic has a code, and an index of codes with one page per code in English and Persian                                                                                                                                                                         | Open                       |
| Diagnostics without internal names or duplicated lines                                                                                                                                                                                                                   | Open                       |
| Frontend fuzzing in CI with a time limit                                                                                                                                                                                                                                 | In review (#4514)          |
| Internal compiler errors write a reproduction bundle and say where to report                                                                                                                                                                                             | Open                       |
| Per-phase memory in the compiler: the syntax tree is freed between phases, so builds do not need several gigabytes                                                                                                                                                       | Open                       |
| Compile time and memory tracked nightly                                                                                                                                                                                                                                  | In review (#4517)          |

## Backends and tests

| Item                                                                                                          | Status                                                   |
| ------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------- |
| A curated conformance suite that runs the same programs on every backend and records the accepted differences | In review (#4506)                                        |
| The backend sweep for LLVM, JavaScript and the interpreters on a schedule, not only by hand                   | Open                                                     |
| A struct as a `HashMap` key works or is rejected by the type checker on every backend                         | Open, listed in [design/BACKENDS.md](design/BACKENDS.md) |
| A green `main`: a merge queue that runs the bootstrap, so a std change cannot break it                        | Open                                                     |
| Tests under the address and leak sanitizers on pull requests, not only the leak budget                        | Open                                                     |
| Test coverage reporting (`salam test --cover`) and benchmark functions in `salam test`                        | Open                                                     |
| Every code block in the docs, books and site compiles in CI (the blog already does)                           | Open                                                     |

## Standard library and security

| Item                                                                                                      | Status                                                                         |
| --------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| Each package has a tier, and promoting one is a recorded decision                                         | Done (#4508)                                                                   |
| A written security review plan for the cryptography, TLS, SSH and VPN code                                | Done, [design/SECURITY_REVIEW_PLAN.md](design/SECURITY_REVIEW_PLAN.md) (#4510) |
| The review itself, with the findings and the commit that was reviewed                                     | Open; these packages stay experimental until it is done                        |
| Package signing and provenance on top of the lockfile, and a package audit command                        | Open                                                                           |
| Reproducible builds, and release signing tested with the real tools (it was only tested with a fake tool) | Open                                                                           |

## Tooling and learning

| Item                                                                                                                                                                              | Status                                                                                             |
| --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| A formatter that is idempotent and keeps comments, with format on save documented for every editor                                                                                | Partly done: the check script and the editor notes are in (#4504); a single lossless style is open |
| `salam help <command>` instead of one long help text                                                                                                                              | Open                                                                                               |
| Salam for Python, Go and JavaScript programmers                                                                                                                                   | Done (#4500)                                                                                       |
| Links from every code block on the site to the playground, with the program loaded and the site language passed (there are no per-code error pages yet, see the diagnostics item) | Done (#4523)                                                                                       |
| Outdated books archived or regenerated                                                                                                                                            | Open                                                                                               |

## How an item gets closed

An item is done when its pull request is merged, its behaviour is in
[LANGUAGE_SPEC.md](LANGUAGE_SPEC.md) and the tests exist in both languages
(see [TESTING.md](TESTING.md)), and, if it breaks programs, it follows the
rules in [STABILITY.md](STABILITY.md). When this page is out of date, the
pull request list is right.
