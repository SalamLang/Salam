# Standard library tiers

Every top-level package in `std/` has a tier. The tier says how much a
program can rely on the package not changing under it, following the rules in
[STABILITY.md](STABILITY.md).

- **stable**: a breaking change follows the deprecation rule in STABILITY.md
  and is listed under "Behaviour changes" in the CHANGELOG.
- **experimental**: the API, the names and the behaviour can change in any
  release, without a warning period. Use it, but pin the compiler version.
- **internal**: used by the compiler to implement a language feature. Do not
  import it directly.

A tier is a statement about change, not about quality. A package can work well
and still be experimental because it is young or because nobody has reviewed
it yet.

## How the tier was decided

The tiers come from evidence in this repository on 2026-12-02, applied the
same way to every package. A package is **stable** only when all of these
hold:

1. At least three programs under `tests/en/` import it.
2. It has a page under `website/content/en/std/`.
3. Its directory was added to the tree before 2026-10-01. The date is the
   first commit that touches `std/<name>`, so for a package that was merged
   into `std/` from somewhere else it is the day of that move.
4. It is not security-sensitive (see below).

Everything else is experimental. The reason for each package is in the
Evidence column. To move a package up, fix the reason: add tests, write the
page, or wait; for security-sensitive code, get a review as described in
[design/SECURITY_REVIEW_PLAN.md](design/SECURITY_REVIEW_PLAN.md). Moving a
package between tiers is a CHANGELOG entry.

Security-sensitive means the package implements cryptography, certificate or
token handling, an authenticated or encrypted protocol, or request signing:
`crypto`, `tls`, `ssl`, `ssh`, `sshd`, `sftpd`, `jwt`, `webpush`, `aws`,
`os.secret`, and in `net` the packages `utls`, `reality`, `vless`, `vmess`,
`trojan`, `shadowsocks`, `tunnel`, `transport`, `vpn`, `socks`, `tun`,
`udprelay`, `doh`, `censor`, `webauthn`, `attest`, `iap`, `webrtc` and `httpproxy`. These stay experimental until a
review is recorded, whatever their test count.

The counts are of test programs, not of test cases, and only count programs
that name the package in an `import` line, so a package that tests reach only
through another package can show a low number. Reproduce a count with:

```sh
grep -rlE "^import net.tcp( |$|\.)" tests/en | wc -l
```

## Top-level packages

| Package       | Tier           | Evidence                                                                     |
| ------------- | -------------- | ---------------------------------------------------------------------------- |
| `ai`          | experimental   | added 2026-11-09                                                             |
| `arabic`      | experimental   | 1 test program import it                                                     |
| `archive`     | stable         | 77 test programs, page, in the tree since 2026-08-06                         |
| `atomic`      | experimental   | 1 test program import it                                                     |
| `audio`       | per subpackage | see the subpackage table below                                               |
| `aws`         | experimental   | security-sensitive, not reviewed                                             |
| `baremetal`   | experimental   | 0 test programs import it; added 2026-11-06                                  |
| `bidi`        | experimental   | 1 test program import it                                                     |
| `bigint`      | stable         | 3 test programs, page, in the tree since 2026-08-18                          |
| `calendar`    | stable         | 10 test programs, page, in the tree since 2026-08-18                         |
| `chan`        | stable         | 10 test programs, page, in the tree since 2026-08-18                         |
| `cli`         | experimental   | 2 test programs import it                                                    |
| `collections` | stable         | 14 test programs, page, in the tree since 2026-06-26                         |
| `color`       | experimental   | 0 test programs import it; added 2026-11-13                                  |
| `compress`    | stable         | 139 test programs, page, in the tree since 2026-08-06                        |
| `config`      | stable         | 5 test programs, page, in the tree since 2026-07-27                          |
| `console`     | experimental   | 0 test programs import it; no page on the site                               |
| `conv`        | stable         | 70 test programs, page, in the tree since 2026-07-27                         |
| `core`        | stable         | 11 test programs, page, in the tree since 2026-06-26                         |
| `cpu`         | experimental   | 1 test program import it; added 2026-11-09                                   |
| `cron`        | experimental   | added 2026-10-24                                                             |
| `crypto`      | experimental   | security-sensitive, not reviewed                                             |
| `ctx`         | experimental   | 2 test programs import it                                                    |
| `data`        | stable         | 24 test programs, page, in the tree since 2026-08-29                         |
| `db`          | per subpackage | see the subpackage table below                                               |
| `debug`       | stable         | 4 test programs, page, in the tree since 2026-08-06                          |
| `decimal`     | experimental   | 2 test programs import it                                                    |
| `dependency`  | experimental   | added 2026-11-05                                                             |
| `dom`         | stable         | 45 test programs, page, in the tree since 2026-07-27                         |
| `encoding`    | per subpackage | see the subpackage table below                                               |
| `env`         | stable         | 26 test programs, page, in the tree since 2026-08-06                         |
| `error`       | experimental   | 2 test programs import it                                                    |
| `events`      | experimental   | added 2026-11-04                                                             |
| `excel`       | stable         | 8 test programs, page, in the tree since 2026-08-06                          |
| `filepath`    | stable         | 99 test programs, page, in the tree since 2026-07-27                         |
| `flag`        | stable         | 5 test programs, page, in the tree since 2026-07-27                          |
| `flamegraph`  | experimental   | added 2026-12-13                                                             |
| `fmt`         | stable         | 13 test programs, page, in the tree since 2026-06-26                         |
| `fs`          | per subpackage | see the subpackage table below                                               |
| `ftp`         | stable         | 8 test programs, page, in the tree since 2026-08-19                          |
| `ftpd`        | experimental   | added 2026-11-14                                                             |
| `google`      | experimental   | 1 test program import it                                                     |
| `graph`       | stable         | 5 test programs, page, in the tree since 2026-08-15                          |
| `graphql`     | stable         | 7 test programs, page, in the tree since 2026-08-10                          |
| `grpc`        | stable         | 3 test programs, page, in the tree since 2026-08-10                          |
| `gui`         | per subpackage | see the subpackage table below                                               |
| `i18n`        | experimental   | 2 test programs import it                                                    |
| `image`       | stable         | 13 test programs, page, in the tree since 2026-08-06                         |
| `io`          | stable         | 59 test programs, page, in the tree since 2026-06-26                         |
| `jwt`         | experimental   | security-sensitive, not reviewed                                             |
| `layout`      | internal       | implements the page: and layout DSL, not imported directly                   |
| `layoutgen`   | internal       | implements the page: and layout DSL, not imported directly                   |
| `llvm`        | stable         | 8 test programs, page, in the tree since 2026-08-03                          |
| `log`         | stable         | 7 test programs, page, in the tree since 2026-07-27                          |
| `map`         | experimental   | 0 test programs import it; no page on the site                               |
| `math`        | stable         | 82 test programs, page, in the tree since 2026-06-26                         |
| `matrix`      | stable         | 55 test programs, page, in the tree since 2026-08-15                         |
| `mem`         | stable         | 310 test programs, page, in the tree since 2026-06-26                        |
| `metatrader`  | experimental   | added 2026-10-29                                                             |
| `nav`         | experimental   | 1 test program import it; added 2026-11-21                                   |
| `net`         | per subpackage | see the subpackage table below                                               |
| `node`        | experimental   | 2 test programs import it                                                    |
| `npy`         | experimental   | 1 test program import it                                                     |
| `opencv`      | stable         | 21 test programs, page, in the tree since 2026-08-06                         |
| `os`          | per subpackage | see the subpackage table below                                               |
| `pool`        | stable         | 21 test programs, page, in the tree since 2026-08-18                         |
| `rand`        | stable         | 10 test programs, page, in the tree since 2026-06-26                         |
| `regex`       | stable         | 10 test programs, page, in the tree since 2026-06-26                         |
| `rpc`         | experimental   | 2 test programs import it                                                    |
| `runtime`     | experimental   | 2 test programs import it                                                    |
| `sftpd`       | experimental   | security-sensitive, not reviewed; 1 test program import it; added 2026-11-14 |
| `sort`        | stable         | 5 test programs, page, in the tree since 2026-07-27                          |
| `ssh`         | experimental   | security-sensitive, not reviewed                                             |
| `sshd`        | experimental   | security-sensitive, not reviewed; added 2026-11-14                           |
| `ssl`         | experimental   | security-sensitive, not reviewed                                             |
| `stats`       | experimental   | 1 test program import it                                                     |
| `store`       | experimental   | added 2027-01-01                                                             |
| `str`         | stable         | 374 test programs, page, in the tree since 2026-06-26                        |
| `sync`        | stable         | 116 test programs, page, in the tree since 2026-06-26                        |
| `telegram`    | stable         | 11 test programs, page, in the tree since 2026-08-06                         |
| `template`    | experimental   | 1 test program import it                                                     |
| `term`        | stable         | 37 test programs, page, in the tree since 2026-08-18                         |
| `testing`     | stable         | 264 test programs, page, in the tree since 2026-06-26                        |
| `text`        | stable         | 4 test programs, page, in the tree since 2026-06-26                          |
| `thread`      | stable         | 6 test programs, page, in the tree since 2026-06-26                          |
| `time`        | stable         | 56 test programs, page, in the tree since 2026-06-26                         |
| `tls`         | experimental   | security-sensitive, not reviewed                                             |
| `tui`         | experimental   | added 2026-11-12                                                             |
| `types`       | experimental   | 2 test programs import it                                                    |
| `unicode`     | stable         | 5 test programs, page, in the tree since 2026-08-18                          |
| `web`         | stable         | 12 test programs, page, in the tree since 2026-06-26                         |
| `webhook`     | experimental   | security-sensitive, not reviewed; added 2026-12-22                           |
| `webpush`     | experimental   | security-sensitive, not reviewed; 2 test programs import it                  |

## Subpackages

These packages have subpackages that are imported on their own (`import
net.http`). Each one gets its own tier by the same rules. The top-level
package of each (`net`, `os`, `db`, `gui`, `audio`, `encoding`, `fs`) has no
tier of its own beyond them. Subpackages named `internal` are not part of the
interface.

| Package             | Tier         | Evidence                                                                      |
| ------------------- | ------------ | ----------------------------------------------------------------------------- |
| `net.attest`        | experimental | security-sensitive, not reviewed; added 2026-12-21                            |
| `net.censor`        | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.devreload`     | experimental | 2 test programs import it; added 2026-11-25                                   |
| `net.dns`           | stable       | 8 test programs, page, in the tree since 2026-08-06                           |
| `net.doh`           | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.email`         | stable       | 7 test programs, page, in the tree since 2026-08-06                           |
| `net.fastcgi`       | experimental | 1 test program import it; added 2026-10-31                                    |
| `net.http`          | stable       | 92 test programs, page, in the tree since 2026-08-06                          |
| `net.http2`         | stable       | 6 test programs, page, in the tree since 2026-08-10                           |
| `net.httpd`         | experimental | added 2026-10-29                                                              |
| `net.httpproxy`     | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.iap`           | experimental | security-sensitive, not reviewed; added 2026-12-21                            |
| `net.metrics`       | experimental | added 2026-12-21                                                              |
| `net.mime`          | stable       | 5 test programs, page, in the tree since 2026-08-06                           |
| `net.nats`          | experimental | added 2026-11-04                                                              |
| `net.oauth.pkce`    | experimental | security-sensitive, not reviewed; added 2026-12-13                            |
| `net.proxy`         | experimental | 2 test programs import it                                                     |
| `net.reality`       | experimental | security-sensitive, not reviewed; 2 test programs import it; added 2026-11-09 |
| `net.router`        | stable       | 69 test programs, page, in the tree since 2026-08-06                          |
| `net.shadowsocks`   | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.socketio`      | stable       | 14 test programs, page, in the tree since 2026-08-29                          |
| `net.socks`         | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.ssr`           | experimental | added 2026-11-22                                                              |
| `net.tcp`           | stable       | 113 test programs, page, in the tree since 2026-08-06                         |
| `net.transport`     | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.trojan`        | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.tun`           | experimental | security-sensitive, not reviewed; added 2026-11-21                            |
| `net.tunnel`        | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.udp`           | stable       | 18 test programs, page, in the tree since 2026-08-06                          |
| `net.udprelay`      | experimental | security-sensitive, not reviewed; 1 test program import it; added 2026-11-26  |
| `net.utls`          | experimental | security-sensitive, not reviewed; 1 test program import it; added 2026-11-09  |
| `net.vless`         | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.vmess`         | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.vpn`           | experimental | security-sensitive, not reviewed; added 2026-11-09                            |
| `net.webauthn`      | experimental | security-sensitive, not reviewed; added 2026-12-18                            |
| `net.webrtc`        | experimental | security-sensitive, not reviewed; added 2026-12-18                            |
| `net.websocket`     | stable       | 25 test programs, page, in the tree since 2026-08-06                          |
| `net.wifi`          | experimental | 1 test program import it; added 2026-11-21                                    |
| `os.applog`         | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.autostart`      | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.desktop`        | experimental | 0 test programs import it; no page on the site; added 2026-11-13              |
| `os.diagnostics`    | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.dl`             | experimental | added 2026-11-05                                                              |
| `os.error`          | stable       | 5 test programs, page, in the tree since 2026-08-06                           |
| `os.lockfile`       | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.mmap`           | experimental | 2 test programs import it; added 2026-11-05                                   |
| `os.platform`       | experimental | 2 test programs import it                                                     |
| `os.power`          | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.process`        | stable       | 12 test programs, page, in the tree since 2026-08-06                          |
| `os.pty`            | experimental | 1 test program import it; added 2026-11-05                                    |
| `os.secret`         | experimental | security-sensitive, not reviewed; 1 test program import it; added 2026-11-26  |
| `os.service`        | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.settings`       | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.shell`          | experimental | 2 test programs import it                                                     |
| `os.signal`         | experimental | added 2026-11-12                                                              |
| `os.temp`           | stable       | 6 test programs, page, in the tree since 2026-08-06                           |
| `os.updater`        | experimental | 1 test program import it; added 2026-11-13                                    |
| `os.user`           | stable       | 4 test programs, page, in the tree since 2026-08-06                           |
| `os.winreg`         | experimental | 1 test program import it; added 2026-11-13                                    |
| `db.clickhouse`     | experimental | added 2026-11-04                                                              |
| `db.elasticsearch`  | experimental | added 2026-10-17                                                              |
| `db.meilisearch`    | experimental | added 2026-10-16                                                              |
| `db.mongodb`        | experimental | added 2026-12-22                                                              |
| `db.mysql`          | stable       | 43 test programs, page, in the tree since 2026-06-26                          |
| `db.opensearch`     | experimental | added 2026-10-17                                                              |
| `db.postgres`       | stable       | 7 test programs, page, in the tree since 2026-08-18                           |
| `db.redis`          | stable       | 10 test programs, page, in the tree since 2026-07-27                          |
| `db.sql`            | experimental | added 2026-10-19                                                              |
| `db.sqlite`         | stable       | 23 test programs, page, in the tree since 2026-06-26                          |
| `db.typesense`      | experimental | added 2026-10-17                                                              |
| `gui.clipboard`     | experimental | 1 test program import it; added 2026-11-13                                    |
| `gui.color`         | experimental | added 2026-11-12                                                              |
| `gui.device`        | experimental | 1 test program import it; added 2026-11-23                                    |
| `gui.drag`          | experimental | 2 test programs import it; added 2026-11-13                                   |
| `gui.drop`          | experimental | 1 test program import it; added 2026-11-13                                    |
| `gui.flow`          | experimental | added 2026-11-12                                                              |
| `gui.notify`        | experimental | 1 test program import it; added 2026-11-13                                    |
| `gui.paint`         | experimental | no page on the site; added 2026-11-10                                         |
| `gui.raylib`        | experimental | added 2026-11-02                                                              |
| `gui.reactive`      | experimental | no page on the site; added 2026-11-09                                         |
| `gui.shortcut`      | experimental | 1 test program import it; added 2026-11-13                                    |
| `gui.style`         | experimental | added 2026-11-12                                                              |
| `gui.tray`          | experimental | 1 test program import it; added 2026-11-21                                    |
| `gui.typeset`       | experimental | no page on the site; added 2026-11-10                                         |
| `gui.ui`            | experimental | added 2026-11-10                                                              |
| `gui.webview`       | experimental | added 2026-11-05                                                              |
| `gui.window`        | experimental | no page on the site; added 2026-11-09                                         |
| `audio.aiff`        | experimental | added 2026-10-19                                                              |
| `audio.au`          | experimental | added 2026-10-19                                                              |
| `audio.codec`       | experimental | added 2026-10-19                                                              |
| `audio.dsp`         | experimental | added 2026-10-19                                                              |
| `audio.flac`        | experimental | added 2026-10-19                                                              |
| `audio.midi`        | experimental | added 2026-10-19                                                              |
| `audio.mp3`         | experimental | added 2026-10-19                                                              |
| `audio.music`       | experimental | added 2026-10-19                                                              |
| `audio.aac`         | experimental | added 2026-12-22                                                              |
| `audio.opus`        | experimental | added 2026-12-18                                                              |
| `audio.synth`       | experimental | added 2026-10-19                                                              |
| `audio.tag`         | experimental | added 2026-10-19                                                              |
| `audio.wav`         | experimental | added 2026-10-19                                                              |
| `web.presentation`  | experimental | added 2026-12-21                                                              |
| `video.h264`        | experimental | added 2026-12-21                                                              |
| `web.pip`           | experimental | added 2026-12-21                                                              |
| `video.mp4`         | experimental | added 2026-12-21                                                              |
| `video.vp8`         | experimental | added 2026-12-18                                                              |
| `video.webm`        | experimental | added 2026-12-21                                                              |
| `encoding.binary`   | stable       | 16 test programs, page, in the tree since 2026-08-06                          |
| `encoding.bson`     | experimental | added 2026-12-22                                                              |
| `encoding.csv`      | stable       | 7 test programs, page, in the tree since 2026-08-06                           |
| `encoding.envfile`  | stable       | 4 test programs, page, in the tree since 2026-08-18                           |
| `encoding.html`     | experimental | 2 test programs import it; added 2026-11-05                                   |
| `encoding.json`     | stable       | 103 test programs, page, in the tree since 2026-08-06                         |
| `encoding.markdown` | experimental | added 2026-11-28                                                              |
| `encoding.msgpack`  | stable       | 5 test programs, page, in the tree since 2026-08-06                           |
| `encoding.parquet`  | experimental | added 2026-12-24                                                              |
| `encoding.protobuf` | stable       | 12 test programs, page, in the tree since 2026-08-06                          |
| `encoding.query`    | stable       | 8 test programs, page, in the tree since 2026-08-06                           |
| `encoding.serde`    | stable       | 3 test programs, page, in the tree since 2026-08-06                           |
| `encoding.slug`     | experimental | added 2026-11-18                                                              |
| `encoding.toml`     | stable       | 5 test programs, page, in the tree since 2026-08-06                           |
| `encoding.ulid`     | experimental | added 2026-11-18                                                              |
| `encoding.url`      | stable       | 5 test programs, page, in the tree since 2026-08-18                           |
| `encoding.uuid`     | experimental | added 2026-11-18                                                              |
| `encoding.value`    | stable       | 39 test programs, page, in the tree since 2026-08-06                          |
| `encoding.xml`      | stable       | 7 test programs, page, in the tree since 2026-08-06                           |
| `encoding.yaml`     | stable       | 3 test programs, page, in the tree since 2026-08-06                           |
| `fs.dir`            | stable       | 16 test programs, page, in the tree since 2026-08-06                          |
| `fs.file`           | experimental | 1 test program import it                                                      |
| `fs.meta`           | experimental | 1 test program import it; added 2026-11-16                                    |
| `fs.path`           | stable       | 18 test programs, page, in the tree since 2026-08-06                          |
| `fs.watcher`        | experimental | added 2026-11-16                                                              |
