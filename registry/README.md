# Salam package registry

Three files, all changed by pull request.

- `index.toml`: the packages `salam search` lists, and the `[[publisher]]`
  records: a publisher name, an `ed25519:` public key, and the module prefixes
  that publisher may sign (`modules = ["github.com/alice/"]`).
- `sums.txt`: `module@version sum` lines, the published checksum of a
  version's files (`salam deps sums` prints them).
- `sigs.txt`: `module@version publisher commit ed25519:signature` lines, the
  detached signature of a version (`salam deps sign` prints them).

## Becoming a publisher

```sh
salam deps keygen alice --key=alice.key
```

writes the private key to `alice.key` (keep it out of Git and out of logs) and
prints the `[[publisher]]` block for `index.toml`. After a release tag exists:

```sh
salam deps sign github.com/alice/tool@v1.2.0 --key=alice.key
```

downloads that tag, signs its tree sum and commit, and prints one line for
`sigs.txt`. Send both as a pull request.

## What a signature proves

The signature covers the module, the version, the commit and the tree
checksum, so it binds the exact files of a tag to the holder of the publisher
key. It does not prove the code is safe, and it is only as good as the review
of the `[[publisher]]` entry. There is no key revocation and no transparency
log yet; see docs/PACKAGES.md.
