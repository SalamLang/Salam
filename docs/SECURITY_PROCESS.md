# Handling a security report

For maintainers. The public policy is in [../SECURITY.md](../SECURITY.md).

## Rules

- Nothing about an unfixed vulnerability goes into a public issue, pull request, commit message, branch name or chat.
- A security fix is not merged through the normal public pull request flow. It is developed in the advisory's temporary private fork and reviewed there.

## Steps

1. **Acknowledge** the report within a few days, on the draft advisory.
2. **Reproduce** it on the latest release and on `main`, and for a hosted service also on that service, using your own test accounts. If it does not reproduce or is not a vulnerability, say why and close it.
3. **Rate** it with CVSS and list the affected versions.
4. **Fix** it in the temporary private fork, with a regression test. Run the relevant tests locally: the public CI does not run on the private fork.
5. **Release** a version with the fix. For a hosted service, deploy the fix and rotate any secret that may have been exposed.
6. **Publish** the advisory with affected and fixed versions, a workaround if there is one, and credit. Request a CVE when it applies.
7. **Follow up**: tell users whose data was affected, and add a test or check so the same class of problem is caught again.

## Regular checks

- Weekly: open alerts under the repository's Security tab (code scanning, secret scanning, Dependabot).
- Each release: re-run the checks listed in [design/SECURITY_REVIEW_PLAN.md](design/SECURITY_REVIEW_PLAN.md) that depend on the compiler, when a backend changed.
