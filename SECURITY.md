# Security policy

## Supported versions

Salam is before 1.0. Security fixes go into the latest release and into `main`. Older releases are not patched, so update to the newest version first.

## Reporting a vulnerability

Please do not open a public issue, pull request or discussion for a security problem.

Report it privately through GitHub: <https://github.com/SalamLang/Salam/security/advisories/new> (or open the repository's **Security** tab and choose **Report a vulnerability**).

Please include:

- the Salam version (`salam version`) or the address of the hosted service,
- your platform,
- the smallest program or request that shows the problem,
- what an attacker gains from it.

## What happens next

1. You get an answer within a few days.
2. We reproduce the problem and agree on its severity with you, using CVSS.
3. The fix is prepared in private, in the advisory's temporary fork.
4. The fix is released, then the advisory is published with the affected and fixed versions. We request a CVE through GitHub when it applies, and credit you if you want that.

We follow coordinated disclosure. We aim to publish within 90 days of your report. If a fix needs longer, we tell you why and agree on a new date.

Published advisories are listed at <https://github.com/SalamLang/Salam/security/advisories>.

## Testing in good faith

We will not pursue action against research that follows this policy: test only your own accounts and data, do not read, change or delete other people's data, do not degrade a service for others, and give us time to fix the problem before you publish it. If you are unsure whether a test is allowed, ask first through a private report.

## What is in scope

- The compiler and its backends (generated programs that are memory unsafe because of a compiler bug).
- The standard library, especially `std/net`, `std/tls`, `std/ssh`, `std/sshd`, `std/ftpd`, `std/crypto`, `std/jwt`, `std/db` and `std/archive`.
- The installers, the release packages and the workflows that build and publish them.
- The services run by the project: salamlang.ir and en.salamlang.ir (including the registration form), ai.salamlang.ir and ai-api.salamlang.ir (including sign in), mcp.salamlang.ir and editor.salamlang.ir.

Bugs that need a program to already misuse the language (for example freeing a buffer twice by hand) are normal bugs, not vulnerabilities, unless the standard library makes them easy to trigger from untrusted input.

Denial of service by sheer traffic, social engineering and physical attacks are out of scope.

## Cryptography status

The cryptography, TLS, SSH, JWT and VPN packages in `std/` are experimental until they have had a review. No independent security audit of Salam has been done yet. The scope and method are in [docs/design/SECURITY_REVIEW_PLAN.md](docs/design/SECURITY_REVIEW_PLAN.md), and the tier of each package is in [docs/STD_TIERS.md](docs/STD_TIERS.md).

Maintainers: the steps for handling a report are in [docs/SECURITY_PROCESS.md](docs/SECURITY_PROCESS.md).
