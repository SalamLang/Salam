# The project file, salam.toml

`salam.toml` sits in the project folder. `salam build`, `salam run`, `salam bundle`,
`salam sign`, `salam serve` and the phone app scripts read it. Paths in it are relative to the folder
that holds it. Key names are English. A command line option wins over the file.

The Windows and signing settings of `salam build` are read when it builds a project folder
(`salam build` or `salam build DIR`). A build of a single file takes them from options,
except `--sign`, which also reads the `salam.toml` next to that file.

## Package and project

| table                        | keys                                                                                                        | read by                                                               |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| `[package]`                  | `name`, `version`, `salam` (oldest compiler, such as `">=0.7.0"`), `kind` (`"lib"` builds a shared library) | the package manager and `salam build`; see [PACKAGES.md](PACKAGES.md) |
| `[lib]`                      | `export_pub`                                                                                                | library builds                                                        |
| `[project]`                  | `type` (`cli`, `http`, `dsl`), `platforms`, `web` (`static`, `spa`, `ssr`)                                  | `salam build`, `run` and `check`                                      |
| `[web]`                      | `router` (`history`, `hash`), `base`, `server`                                                              | page builds of a project folder                                       |
| `[lint]`                     | `max_elements`, `max_depth`, `max_handler`, `max_props`                                                     | page builds of a project folder                                       |
| `[design]`                   | `design`                                                                                                    | page builds                                                           |
| `[format]`                   | `line-width`                                                                                                | `salam format` and editor formatting                                  |
| `[test]`                     | `dirs`, `exclude`, `backend`, `flags`                                                                       | `salam test` with no path; see [TESTING.md](TESTING.md)               |
| `[dependencies]`, `[native]` | see [PACKAGES.md](PACKAGES.md)                                                                              | the package manager                                                   |

## [project] web and [web]

`web` says how a page project is served. The source is the same for every
value; see [design/APP_SHAPE.md](design/APP_SHAPE.md).

| `web`    | build                                                         |
| -------- | ------------------------------------------------------------- |
| `static` | one HTML file per route (the default; `page` is the old name) |
| `spa`    | one page that switches routes in the browser                  |
| `ssr`    | `dist/server` renders every page, plus `dist/public`          |

`[web]` holds the settings that depend on where the app is hosted:

| key      | meaning                                                                                               |
| -------- | ----------------------------------------------------------------------------------------------------- |
| `router` | `history` (clean paths, the default) or `hash` (`#/path`, any static host); `hash` with `ssr` is E310 |
| `base`   | the path the app is served under, such as `/app`                                                      |
| `server` | address of the server that answers server funcs when the build has none; a `server` in `page:` wins   |

`mode` and `base` in `page:` still work. When `page:` sets a `mode` that differs from
`router`, the build stops with E264.

## [lint]

The limits of the size warnings W321 to W326 in page code. A value raises or
lowers a limit; a rule cannot be turned off.

| key            | default | warning                                      |
| -------------- | ------- | -------------------------------------------- |
| `max_elements` | 40      | W321: a component or route has more elements |
| `max_depth`    | 6       | W322: elements nest deeper                   |
| `max_handler`  | 8       | W324: an event handler has more statements   |
| `max_props`    | 8       | W325: a component has more parameters        |

W323 (the same 6 or more elements twice in one file) and W326 (a route of more
than 15 elements that uses no component) have fixed limits.

## [format]

`salam format` wraps lines longer than 100 characters. `line-width` changes the
limit, from 40 to 1000; `salam format --line-width=N` wins over it.

```toml
[format]
line-width = 120
```

The formatter keeps line breaks that are already in the file, so a higher limit
does not join lines that were wrapped before. A string or a comment longer than
the limit stays on one line.

## [app]: the identity every platform shares

| key                                                                                                                  | meaning                                                                     |
| -------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| `id`                                                                                                                 | reverse domain identifier, `com.example.notes`; `salam bundle` needs it     |
| `name`                                                                                                               | name people see; the Windows product name                                   |
| `version`                                                                                                            | `1.2.0`                                                                     |
| `build`                                                                                                              | build number of a phone app                                                 |
| `description`                                                                                                        | Windows file description, package description                               |
| `author`, `publisher`                                                                                                | Windows company, maintainer of the `.deb`                                   |
| `copyright`                                                                                                          | copyright line                                                              |
| `icon`                                                                                                               | a `.png` or `.ico` file; Windows builds embed either, bundles convert a PNG |
| `main`                                                                                                               | entry file for `salam bundle`, `main.salam` by default                      |
| `assets`                                                                                                             | folder packed into a desktop bundle                                         |
| `category`                                                                                                           | desktop menu category, or a phone store category                            |
| `engine`, `runtime`                                                                                                  | web view engine of a desktop bundle, see [DESKTOP.md](DESKTOP.md)           |
| `icon_bg`, `splash_color`, `splash_icon`, `orientation`, `permissions`, `permission`, `fonts`, `scheme`, `link_host` | phone apps, see [MOBILE.md](MOBILE.md)                                      |

## [windows]

Takes every `[app]` key, which then applies to Windows only, and:

| key                                                         | meaning                                                                   |
| ----------------------------------------------------------- | ------------------------------------------------------------------------- |
| `subsystem`                                                 | `console` or `windows` (no console window)                                |
| `icon`                                                      | `.ico` or `.png` file for the program                                     |
| `manifest`                                                  | application manifest file                                                 |
| `version`, `company`, `description`, `product`, `copyright` | version resource                                                          |
| `sign_tool`                                                 | `auto` (default), `signtool` or `osslsigncode`                            |
| `sign_cert`                                                 | certificate file: `.pfx` or `.p12`, or a certificate used with `sign_key` |
| `sign_key`                                                  | private key file, osslsigncode only                                       |
| `sign_thumbprint`                                           | SHA-1 thumbprint of a certificate in the Windows store, signtool only     |
| `sign_command`                                              | your own signer: a list, the program and then one argument per item       |
| `timestamp_url`                                             | RFC 3161 timestamp server, `none` to leave the timestamp out              |

When the file has no `[windows]` value, the version, product name, description, company,
copyright and icon come from `[app]`.

## [macos]

Takes every `[app]` key, and:

| key                                            | meaning                                                                                 |
| ---------------------------------------------- | --------------------------------------------------------------------------------------- |
| `sign_identity`                                | codesign identity, such as `Developer ID Application: NAME (TEAMID)`, or `-` for ad-hoc |
| `entitlements`                                 | entitlements property list                                                              |
| `hardened_runtime`                             | `true` by default                                                                       |
| `timestamp_url`                                | timestamp server; Apple's is used when empty                                            |
| `notarize`                                     | `true` sends the signed file to Apple and staples the ticket                            |
| `notary_profile`                               | keychain profile made with `xcrun notarytool store-credentials`                         |
| `notary_key`, `notary_key_id`, `notary_issuer` | App Store Connect API key file, its id and issuer, used without a profile               |

## [linux]

Takes every `[app]` key, and `gpg_key`: the GPG key that writes a detached `.asc`
signature next to each package.

## [android] and [ios]

Take every `[app]` key. `[android]` adds `min_sdk`, `target_sdk`, `abi`, `keystore` and
`key_alias`; `[ios]` adds `min_ios`, `team`, `profile`, `sign_identity` and `ipa`.
`[app.mobile]`, `[app.android]` and `[app.ios]` still work. See [MOBILE.md](MOBILE.md).

## [serve]: the dev server

`salam serve` and `salam run` of a page project read these keys. Command line options win: a `--proxy` replaces `proxy`, and `--proxy-strip` turns `proxy_strip` on.

| key           | meaning                                                                                                                                                                               |
| ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `proxy`       | list of `"/path=URL"` rules, or a table of path to URL; requests under the path go to that backend (see `salam serve --proxy`), every other path is served by the dev server as usual |
| `proxy_strip` | `true` cuts the matched path off before forwarding, so `/api/users` reaches `URL/users`                                                                                               |

```toml
[serve]
proxy = ["/api=http://127.0.0.1:8080", "/auth=http://127.0.0.1:9000"]
proxy_strip = false
```

The table form `[serve.proxy]` with `"/api" = "http://127.0.0.1:8080"` lines means the same.

## Passwords and tokens

Passwords and tokens are never read from `salam.toml`. A key such as `sign_password`,
`pfx_password`, `notary_password` or `keystore_pass` is ignored with a warning. Use:

| secret                                              | where it comes from                                                              |
| --------------------------------------------------- | -------------------------------------------------------------------------------- |
| Windows certificate or key password, GPG passphrase | `SALAM_SIGN_PASSWORD`, `SALAM_SIGN_PASSWORD_FILE` or `--sign-password-file=FILE` |
| Apple notary credentials                            | the macOS keychain (`notary_profile`) or the API key file                        |
| Android keystore                                    | `SALAM_KEYSTORE_PASS`, `SALAM_KEY_PASS`                                          |

## Signing happens only when asked

The signing keys do nothing until a command has `--sign` (`salam build --sign`,
`salam bundle --sign`) or is `salam sign`. A `sign_command` in a project you did not
write runs that program on your computer, so read the file before you pass `--sign`.
[DESKTOP.md](DESKTOP.md#signing) has the full guide.
