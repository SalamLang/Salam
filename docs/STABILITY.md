# Stability before 1.0

Salam is before 1.0. The version is `0.MINOR.PATCH`, and the rules below say
what that lets a release change and what it must not. After 1.0 the same
rules tighten: a breaking change then needs a new major version.

## What a release may change

| Release                    | May contain                                                                                                                                    |
| -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Patch (`0.7.4` to `0.7.5`) | Bugfixes, new std functions and new diagnostics that do not reject code that compiled. Anything that can reject working code is a minor change |
| Minor (`0.7.x` to `0.8.0`) | Everything above, plus breaking changes that are listed in the CHANGELOG and follow the deprecation rule below                                 |

Both kinds of release may add a warning (a `W` code) to code that compiled
before. A warning never fails a build unless the program asks for it.

## What can break in a minor release

- Language: syntax can be removed or tightened, and a program that compiled
  can become an error (a new `E` code), as has happened with the page
  element names and with `x = x + 1` (E162).
- Command line: commands and options can be renamed or removed. The 0.7.4
  release removed `salam exec` and `salam jit` in favour of
  `--backend=vm` and `--backend=tree`.
- Standard library: a function, field or package can change its signature,
  its ownership rules (who frees a returned `str`) or its name. Packages that
  are marked experimental in [STD_TIERS.md](STD_TIERS.md) can change in any
  release.
- Behaviour that is not specified: output formats of the compiler, the text of
  diagnostics, the layout of generated C, LLVM IR and objects, and the
  contents of the build and cache directories.

## What is kept

- Code that compiled with the previous minor release and does not trigger a
  documented breaking change keeps compiling and gives the same results.
- A diagnostic code (`E123`, `W123`) keeps its meaning. A code can be retired
  but is not reused for something else.
- The Persian and English spellings stay equivalent: a change lands in both
  languages in the same release.
- The language described in [LANGUAGE_SPEC.md](LANGUAGE_SPEC.md) is the
  reference. A difference between the spec and the compiler is a bug in one of
  them, and the fix is listed in the CHANGELOG.
- Backends keep the guarantees in [design/BACKENDS.md](design/BACKENDS.md).

## Deprecation rule

A breaking change to the language, the command line or a stable std package
goes through three steps whenever the old form can still be recognised:

1. The release that adds the replacement keeps the old form and prints a
   warning that names the replacement.
2. The next minor release can turn the warning into an error. The error says
   what to write instead. The same release limits the experimental package `js` to
   files that import an npm package.
3. After that the old form may be removed from the compiler entirely.

Not everything can follow all three steps. A change that cannot keep the old
form working (a new keyword that was a valid name, a removed command whose
output was a data format) can skip step 1, and it then has to be called out as
described below. Experimental packages and tier 2 backends can skip the
window.

One exception was made on purpose. 0.7.9 removes the `dom` and `web.canvas`
packages in a patch release, without a release that only warns, although `dom`
was marked stable. They worked only in a browser and led programs away from the
page language that runs everywhere. Importing one is an error (E008) that says
what to write instead.

## How a change is announced

Every change that can make existing code or scripts fail goes into
`CHANGELOG.md` under the section of the release, in a `### Behaviour changes`
list, with the pull request number. An entry says what changed, what the
error or warning is called, and how to migrate. Entries are written in the
pull request that makes the change, so the `Unreleased` section is always
complete.

The commit header of such a change uses the `!` form from
[CONTRIBUTING.md](../CONTRIBUTING.md).

## Migrations

When a rewrite can be done mechanically, the diagnostic carries it as a fix,
and `salam check --fix` applies it in place and checks again. The 0.7.3
requirement that every `each` row has a key (E292) shipped this way, and so
did the self-assignment rule E162 (see
[design/SELF_ASSIGN.md](design/SELF_ASSIGN.md)). A breaking change should
come with a fix whenever the old form can be rewritten without guessing. If a
migration needs a decision from the author (which identifier keys a row), the
fix keeps the old behaviour and the CHANGELOG entry says what to improve by
hand.

A project states the oldest compiler it needs with the `salam` key of
`[package]` in `salam.toml` (see [PROJECT_FILE.md](PROJECT_FILE.md)); a
build with an older compiler stops with a message that asks for an upgrade, instead of failing on new syntax.
