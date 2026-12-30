# The project file, salam.toml

`salam.toml` sits in the project folder. `salam build`, `salam run`, `salam bundle`,
`salam sign`, `salam serve` and the phone app scripts read it. Paths in it are relative to the folder
that holds it. Key names are English. A command line option wins over the file.

The Windows and signing settings of `salam build` are read when it builds a project folder
(`salam build` or `salam build DIR`). A build of a single file takes them from options,
except `--sign`, which also reads the `salam.toml` next to that file.

## Package and project

| table                          | keys                                                                                                                                                                                                                              | read by                                                               |
| ------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| `[package]`                    | `name`, `version`, `salam` (oldest compiler, such as `">=0.7.0"`), `kind` (`"lib"` builds a shared library)                                                                                                                       | the package manager and `salam build`; see [PACKAGES.md](PACKAGES.md) |
| `[lib]`                        | `export_pub`                                                                                                                                                                                                                      | library builds                                                        |
| `[project]`                    | `type` (`cli`, `api`, `dsl`, `fullstack`), `platforms`, `web` (`static`, `spa`, `ssr`)                                                                                                                                            | `salam build`, `run` and `check`                                      |
| `[web]`                        | `router` (`history`, `hash`), `base`, `server`, `storage`, `pwa` and its keys, `sitemap`, `sitemap_paths`, `sitemap_lastmod`, `robots`, `csp`, `static_pages`, `security`, `server_header`, `cors`, `long_cache`, `[web.headers]` | page builds of a project folder                                       |
| `[lint]`                       | `max_elements`, `max_depth`, `max_handler`, `max_props`                                                                                                                                                                           | page builds of a project folder                                       |
| `[design]`                     | `design`                                                                                                                                                                                                                          | page builds                                                           |
| `[format]`                     | `line-width`                                                                                                                                                                                                                      | `salam format` and editor formatting                                  |
| `[test]`                       | `dirs`, `exclude`, `backend`, `flags`                                                                                                                                                                                             | `salam test` with no path; see [TESTING.md](TESTING.md)               |
| `[feature_files]`              | feature name to the files and folders that exist only with it                                                                                                                                                                     | `salam build`, `run`, `check`, `test`, `routes`, `migrate`; see below |
| `[features]`, `[profile.NAME]` | `default` and one list of required features per feature; `features`, `default_features`, `debug`, `optimize`, `backend`                                                                                                           | `salam build`, `run`, `check` and `test`; see below                   |
| `[dependencies]`, `[native]`   | see [PACKAGES.md](PACKAGES.md)                                                                                                                                                                                                    | the package manager                                                   |

## [fullstack]: an API and a site in one folder

A folder whose `salam.toml` has `type = "fullstack"` holds two ordinary projects, usually written by `salam init --type=fullstack`.

```toml
[project]
type = "fullstack"

[fullstack]
api = "api"
web = "web"
```

`api` and `web` name the two folders; the values above are the defaults. At the root:

- `salam run` starts both and stops both on Ctrl+C, or when one of them ends. `--port` sets the port of the site; the API takes its port from `[api] port`. `PORT` in the environment is not passed to either.
- `salam check`, `salam test` and `salam build` run in `api`, then in `web`, and stop at the first failure. `test` skips a folder without `tests/`. `build` puts a single page app in `web/dist`.
- `--platform` and `--output` are refused; run those commands in one of the folders.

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

These keys shape what a page server (`web = "ssr"`) sends and what the build writes next to the pages. They are
explained in [design/ROUTING.md](design/ROUTING.md) and in the lesson on
[server rendering](https://www.salamlang.ir/learn/layout/server-rendering/#settings).

| key               | meaning                                                                                                                                                                                                                                                     |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sitemap`         | the site address, such as `"https://example.com"`; writes `sitemap.xml` and a `robots.txt` that names it                                                                                                                                                    |
| `sitemap_paths`   | a `server func` that returns `Vector<str>`; a page server adds these paths to `sitemap.xml`, for parameter routes                                                                                                                                           |
| `sitemap_lastmod` | `"build"` or a date such as `"2026-12-01"`; adds a `lastmod` to `sitemap.xml`; `og updated time` on a route wins                                                                                                                                            |
| `robots`          | `"noindex"` leaves a page out of the sitemap (set on the page); a `robots.txt` or `sitemap.xml` in `public/` is never replaced                                                                                                                              |
| `csp`             | `"strict"` writes handlers as `data-salam-on-click` attributes, so a policy needs no `'unsafe-inline'`                                                                                                                                                      |
| `static_pages`    | `true` leaves the script out of routes that are plain markup (`--ssr` builds)                                                                                                                                                                               |
| `security`        | `"strict"` adds `nosniff`, `X-Frame-Options: DENY`, a `Referrer-Policy` and `frame-ancestors 'none'`                                                                                                                                                        |
| `server_header`   | `false` removes `Server` and `X-Powered-By`                                                                                                                                                                                                                 |
| `cors`            | an origin, `"*"` or `"none"` for `Access-Control-Allow-Origin` of `/assets/*` and fonts                                                                                                                                                                     |
| `long_cache`      | folders whose files get a year of caching, such as `["fonts", "/img/"]`                                                                                                                                                                                     |
| `isolated`        | `true` sends `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` (`salam serve DIR`, which then runs the reloading dev server, and the `_headers` of `--ssr`), so `crossOriginIsolated` and `SharedArrayBuffer` work |
| `[web.headers]`   | one `Name = "value"` per header; a sub table such as `[web.headers."/admin/*"]` is for the paths it matches                                                                                                                                                 |

`mode` and `base` in `page:` still work. When `page:` sets a `mode` that differs from
`router`, the build stops with E264.

### Files larger than localStorage

`storage = "indexeddb"` lets the files under `/salamfs` grow past the roughly
5 MB of `localStorage`: a file over 256 KB, or one that does not fit, goes to
IndexedDB. Files that are already saved stay where they are until the program
writes them again. The program starts after the stored files are in memory, and
large files are written just after the call returns (`web.storage` has
`Flush`). Without the key the output is the same as before. Taking the key away
hides the files in IndexedDB but does not delete them.

### An installable app

`pwa = true` makes `salam build --platform=web` write `manifest.webmanifest`
and the service worker `sw.js` next to the page. The name, icon, description,
orientation and category come from `[app]`.

| key                | meaning                                                                       |
| ------------------ | ----------------------------------------------------------------------------- |
| `pwa`              | `true` writes the manifest and the worker, `false` removes them from browsers |
| `short_name`       | the name under the icon; the app name by default                              |
| `theme_color`      | the color of the window frame                                                 |
| `background_color` | the color shown while the app starts; `splash_color` of `[app]` by default    |
| `display`          | `standalone` (the default), `fullscreen`, `minimal-ui` or `browser`           |
| `shortcuts`        | a table of names and paths for the menu of the icon                           |
| `share_target`     | the path that receives a shared `title`, `text` and `url` as query parameters |
| `share_files`      | the file types to receive as well, such as `["image/*", ".pdf"]`              |
| `precache`         | more files or folders of the output to save for offline use                   |
| `offline`          | a path to show when a page that was not saved is opened offline               |
| `maskable_icon`    | a second PNG icon, with a margin, that the system may crop to its own shape   |
| `icons`            | PNG files for the manifest, such as `["icon-96.png", "icon-512.png"]`         |

With no `icons`, a square PNG `icon` in `[app]` of 512 pixels or more is
shrunk by area averaging to 48, 72, 96, 128, 144, 152, 192, 256, 384 and 512
pixels (a size above the source is never made), and `maskable_icon` to 192
and 512. With `icons`, the build copies exactly those files, one entry for each
size, and makes none. Every icon is kept by the service worker for offline use.

The worker saves the pages, scripts and styles of the build. With a connection
every page still comes from the network, so a visitor never gets an old page
from a working server. Without one, or when the server takes over 5 seconds,
the saved copy is shown. A new build is saved in the background and used once
all tabs are closed, or at once through `web.pwa`. Server functions and other
requests are never saved. The development server never installs a worker.

A page that uses `device.launcher` reads shares and shortcuts through it, and it
cleans the address afterwards. `share_files` needs that package: the service
worker then takes the files and hands them to the page, and nothing of a share
reaches the server. `shortcuts` and `share_target` must be paths of the app;
the build leaves out anything else with a warning.

The worker also shows push messages. A message is JSON with `title`, `body`,
`url` and `tag`, all optional, or plain text that becomes the body. A click on
the notice opens `url` when it is on the same site, and the app otherwise.
`web.pwa` `Subscribe` gives the subscription that `webpush.SubscriptionFrom`
reads on the server.

`device.transfer` downloads and uploads through this worker with Background
Fetch, in browsers that have it, so they go on after the tab is closed.

To stop, write `pwa = false` and publish: `sw.js` then removes itself and the
saved files from each browser that visits. Keep it published for some months.
When only the key is taken out, browsers that have the app keep the old worker,
and the build warns while `sw.js` is still in the folder.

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

| key                                                                                                                                 | meaning                                                                     |
| ----------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| `id`                                                                                                                                | reverse domain identifier, `com.example.notes`; `salam bundle` needs it     |
| `name`                                                                                                                              | name people see; the Windows product name                                   |
| `version`                                                                                                                           | `1.2.0`                                                                     |
| `build`                                                                                                                             | build number of a phone app                                                 |
| `description`                                                                                                                       | Windows file description, package description                               |
| `author`, `publisher`                                                                                                               | Windows company, maintainer of the `.deb`                                   |
| `copyright`                                                                                                                         | copyright line                                                              |
| `icon`                                                                                                                              | a `.png` or `.ico` file; Windows builds embed either, bundles convert a PNG |
| `main`                                                                                                                              | entry file for `salam bundle`, `main.salam` by default                      |
| `assets`                                                                                                                            | folder packed into a desktop bundle                                         |
| `category`                                                                                                                          | desktop menu category, or a phone store category                            |
| `engine`, `runtime`                                                                                                                 | web view engine of a desktop bundle, see [DESKTOP.md](DESKTOP.md)           |
| `icon_bg`, `splash_color`, `splash_icon`, `orientation`, `permissions`, `permission`, `fonts`, `scheme`, `link_host`, `share_types` | phone apps, see [MOBILE.md](MOBILE.md)                                      |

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

Take every `[app]` key. `[android]` adds `min_sdk`, `target_sdk`, `tv`, `abi`, `keystore` and
`key_alias`; `[ios]` adds `min_ios`, `team`, `profile`, `sign_identity` and `ipa`.
`[app.mobile]`, `[app.android]` and `[app.ios]` still work. See [MOBILE.md](MOBILE.md).

## [features]: build features

A feature is a name that the code tests with a top-level `if NAME:`. Each feature that is on is passed to the compiler as `-DNAME`, so `-D` keeps working and a feature is nothing more than a written down set of those flags.

```toml
[features]
default = ["catalog"]
catalog = []
commerce = ["catalog"]
sms = []
order_sms = ["commerce", "sms"]
```

| key       | meaning                                                              |
| --------- | -------------------------------------------------------------------- |
| `default` | the features that are on when no option says otherwise               |
| any other | a feature; its value is the list of features it needs, `[]` for none |

Options of `salam build`, `salam run`, `salam check` and `salam test` (and `serve`, `obj`, `llvm`, `js`, `web`):

| option                  | meaning                                                                         |
| ----------------------- | ------------------------------------------------------------------------------- |
| `--features=a,b`        | turn `a` and `b` on in addition to `default`; the features they need come along |
| `--no-default-features` | start from no feature instead of `default`                                      |

The project file is the `salam.toml` of the folder given on the command line, or of the folder of the file, or the nearest one above it. The rules:

- A feature that needs another one turns it on. A cycle is fine.
- An unknown name in `--features`, or in a list, is an error that lists the names the project has. So is a value that is not a list of names.
- `default` is not a feature: `--features=default` is an error.
- A feature name is spelled like any other name: letters (Persian too), digits and `_`, not starting with a digit. `-` is refused.
- `--features` with no `[features]` table is an error. A project without the table builds as before.
- The text and the functions in the branch of an `if` for a feature that is off are not in the program.
- Other commands refuse `--features` and `--no-default-features`.

### [profile.NAME]: a named set of options

```toml
[profile.shop-a]
features = ["commerce", "order_sms"]
default_features = false

[profile.release-small]
debug = false
optimize = "s"
backend = "c"
```

`salam build --profile=shop-a` (also `run`, `check`, `test`) reads the table of that name.

| key                | meaning                                                                            |
| ------------------ | ---------------------------------------------------------------------------------- |
| `features`         | features to turn on, added to `--features`                                         |
| `default_features` | `false` starts from no feature instead of `default`, like `--no-default-features`  |
| `debug`            | `false` builds like `--release` (no `SALAM_SAFE`); `true` changes nothing          |
| `optimize`         | `0`, `1`, `2`, `3`, `"s"` or `"z"`, the `-O` level of the LLVM and native backends |
| `backend`          | `auto`, `c`, `llvm` or `native`                                                    |

An option on the command line wins over the profile (`--release`, `-O2`, `--backend=...`; `--features` adds to the profile's list). An unknown profile name or key, or a value of the wrong type, is an error.

### Feature names in the program

`SALAM_FEATURES` (Persian `سلام ویژگی‌ها`) is the text of the features that are on, after the required ones are added, joined with commas. `SALAM_KNOWN_FEATURES` (`سلام همه ویژگی‌ها`) lists every feature of `[features]` the same way. Both are empty without a `[features]` table. They are fixed when the program is built.

```salam
func main:
    println "features: " + SALAM_FEATURES
end
```

### Checking every profile

`salam check --all-profiles` runs `check` once for each `[profile.NAME]` table, with the other options unchanged, and exits 1 when any of them fails. It cannot be used with `--profile`, and the project must have at least one profile.

### [feature_files]: files that belong to a feature

```toml
[feature_files]
commerce = ["routes/shop/", "migrations/002_orders.sql"]
```

A path is a file or a folder (ends in `/`) relative to the folder of `salam.toml`. A listed file is part of the project when at least one feature that lists it is on; otherwise the compiler does not read it, so it adds no route, type, function or page, and `salam migrate` does not see a listed migration. A file that no list names is always part of the project. A key that is not a feature, a path that does not exist and a path outside the project are errors. `salam routes` and `salam migrate` take `--profile` and `--features` like the build commands.

An `include` of a file that is off is an error that names the features to turn on.

A migration added later than a higher numbered one is still applied, and `salam migrate down` undoes migrations in the order they were applied, which the `seq` column of the migration table records (issue #6471, RFC 0001).

### Optional dependencies

```toml
[dependencies]
"github.com/me/log" = "v1.0.0"
"github.com/me/pay" = { version = "v1.0.0", optional = true }

[features]
default = []
commerce = ["dep:github.com/me/pay"]
```

- `optional = true` marks a dependency that is used only when a feature asks for it, and `dep:PATH` in the list of a feature does that. `dep:` can only name an entry of `[dependencies]` with `optional = true`, and every optional dependency must be named by at least one feature; both are errors otherwise. A feature name cannot contain `:`.
- `salam.lock` records every dependency, optional or not (`salam add` and `salam update` download all of them to get the checksums), so every profile uses the same versions and checksums. The optional dependencies of a package that you depend on are not followed.
- `salam deps` downloads the required dependencies and the optional ones of the features that are on. It takes `--features`, `--no-default-features`, `--profile` and `--all-features`; `--all-features` turns on every feature of the project, and with it every optional dependency. Dependencies that are off are listed as `(optional, off)`.
- Importing an optional dependency whose feature is off is an error that names the features that would turn it on.
- `salam deps audit` skips an optional dependency that is off and was not downloaded.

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
