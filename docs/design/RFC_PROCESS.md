# The RFC process

Small changes need no RFC: open a pull request. An RFC is for a change that
is hard to take back and affects many people, so it is discussed before the
code is written. Who decides is described in
[../../GOVERNANCE.md](../../GOVERNANCE.md).

## Start with a proposal

For a new idea, open a proposal issue first. It is short: the problem, the
idea, and who it affects. Maintainers answer it with one of:

- **accepted**: small enough to implement directly, so open a pull request;
- **needs an RFC**: the idea is wanted but the design needs the steps below;
- **declined**: with the reason.

## When to write one

- A new language feature or keyword, or a change to what existing syntax means.
- A breaking change as described in [STABILITY.md](../STABILITY.md).
- A new top-level std package, or an incompatible change to a stable one
  (see [STD_TIERS.md](../STD_TIERS.md)).
- A change to the command line that scripts depend on.
- A change to the Persian or English naming of a concept (see
  [naming-standard.md](naming-standard.md)).

A bugfix, a new function in an existing package, a diagnostic that only
improves its text, and documentation do not need one.

## How it works

1. Copy [../rfcs/0000-template.md](../rfcs/0000-template.md) to
   `docs/rfcs/NNNN-short-name.md`, where `NNNN` is the next unused number.
2. Fill in every section. Show real code in both English and Persian when the
   change touches the language. Say what happens to existing programs.
3. Open a pull request with the file alone. The discussion
   happens on that pull request.
4. After at least seven days with no unresolved objection, a maintainer
   merges it as `accepted`, or closes it as `rejected` with the reason added
   to the file. A change of mind goes through a new pull request that edits
   the status.
5. The implementation pull request links the RFC. The RFC status moves to
   `implemented` in the same pull request, and the CHANGELOG entry links both.

The status is the `Status:` line at the top of the file: `draft`, `accepted`,
`rejected`, `implemented` or `withdrawn`.

An RFC does not replace the documentation. When it is implemented, the
behaviour is described in [LANGUAGE_SPEC.md](../LANGUAGE_SPEC.md), `SKILL.md`
and the other normal places, and the RFC stays as the record of why.
