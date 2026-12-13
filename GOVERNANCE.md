# Governance

How decisions are made in the Salam project, and who makes them.

## Roles

| Role           | What it can do                                              | How to get it                                             |
| -------------- | ----------------------------------------------------------- | --------------------------------------------------------- |
| Contributor    | Open issues, proposals and pull requests, review others     | Take part                                                 |
| Triager        | Label, reproduce and close issues (`@SalamLang/triage`)     | A maintainer invites you after useful work on issues      |
| Maintainer     | Review and merge, accept or decline proposals, cut releases | See below (`@SalamLang/maintainers`)                      |
| Project lead   | Settles what maintainers cannot, keeps the direction        | Seyyed Ali Mohammadiyeh, who designed the language        |

## How decisions are made

- **Everyday changes** (bugfixes, tests, documentation, small additions) need a pull request with passing checks.
- **Larger ideas** start as a proposal issue. **Changes that are hard to take back** also need an RFC. Both are described in [docs/design/RFC_PROCESS.md](docs/design/RFC_PROCESS.md).
- Maintainers decide by **lazy consensus**: a proposal with support and no unresolved objection is accepted. An objection states a reason and, when it can, what would resolve it.
- If there is no consensus after a fair discussion, the project lead decides and writes down why.

Decisions are made in public, on GitHub, so that they can be read later. A decision taken in a chat or a call is written into the issue or RFC before it counts. Security reports are the exception and follow [SECURITY.md](SECURITY.md).

## Review

A maintainer's change to the language, a stable std package, the release workflows or this document should be approved by a second maintainer. Other people's pull requests are always reviewed by a maintainer before they are merged.

## Becoming a maintainer

Sustained, careful work over about three months: merged changes, reviews of other people's work and help on issues. A maintainer proposes the person, and they join if no maintainer objects within seven days.

A maintainer can step down at any time. Access is removed after twelve months without activity, and can be given back on request. It can also be removed for breaking the [Code of Conduct](CODE_OF_CONDUCT.md) or misusing access.

## Releases

Any maintainer may prepare a release. What a release may change is set by [docs/STABILITY.md](docs/STABILITY.md).

## Continuity

The project should not depend on one person. At least two people should be able to do each of these: administer the GitHub organization, publish a release, manage the domains and servers, and receive security reports. Gaps are tracked as issues until they are closed.

## Changing this document

By pull request, open for at least seven days, accepted like any other proposal and merged by the project lead.
