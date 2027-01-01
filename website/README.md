# Site

The source of [www.salamlang.ir](https://www.salamlang.ir). The generator is written in
Salam (`build.salam`) and turns shared templates plus per-language content into
static HTML. All text is in the generated HTML; the small `site.js` only
toggles the theme, the mobile menu and the copy buttons.

```
website/
├── build.salam          generator
├── build.sh             checks the examples, then runs the generator
├── templates/
│   ├── base.html        page shell: head, header, footer
│   └── pages/*.html     one file per page; the file name is the URL
├── content/<lang>/
│   ├── *.txt            strings for that language
│   ├── examples/        Salam programs shown on the site, with their .out
│   └── static/          folders copied as-is into that language's output
└── assets/              css, js, fonts (Vazirmatn, Vazir Code), images
```

## Build

```sh
sh website/build.sh          # every language in content/
sh website/build.sh fa       # one language
```

The output goes to `website/dist/<lang>/`. Preview it with
`salam serve website/dist/fa`.

`build.sh` compiles the generator while the API JSON for the std pages is
written, runs `salam doc` for the packages in parallel and starts the example
previews in parallel too. Results that only depend on the compiler and `std/`
(the API JSON and the example previews) are kept in `website/.cache/` and are
dropped as soon as either changes, so a repeat build only renders the pages.
Delete `website/.cache/` to force a full rebuild.

`build.sh` first runs every example and compares its output with the `.out`
file next to it, so the site never shows code that does not compile or output
that is out of date. It also refuses a std package that has no page in both
languages, with `check-std-coverage.salam`. The generator fails on any `{{key}}` a
template uses that the content does not define.

## Content files

```
# comment
key = one line of text
key <<
several lines,
HTML allowed
>>
```

A std page URL keeps the slashes of the package path, so `net/udp` is
`/std/net/udp/` and not `/std/net-udp/`; the dashed form is only the folder
under `std-examples/` and the API JSON file. The import name and the label on
the page are dotted, though: `import net.udp`, shown as `net.udp`.

Values are inserted as HTML. Keys ending in `_cmd` are shell commands and are
escaped automatically. Keys containing `_code_<lang>`, for example `ai.api_code_python`, are
syntax highlighted at build time (`python`, `javascript`, `typescript`, `bash`, `json`, `yaml`, `toml`, `c`, `cpp`, `java`, `go`, `rust`, `php`). `<page>.title` and `<page>.description` fill the
`<title>` and meta tags. `site.dir` (`rtl` or `ltr`) and `site.lang` set the
page direction and language, and `site.digits = fa` prints the version in
Persian digits.

The Agent page links to the desktop builds on the Salam release itself:
`agent.release` is the release page and `agent.download` the filename prefix
the download links append to, for example
`{{agent.download}}windows-x86_64-setup.exe`. The agent carries the same
version as `VERSION` (kept in sync by `tools/salam/update-version.salam`), and
the compiler release workflow builds it and publishes its files in the same
release as the compiler. The deploy workflow looks up the newest published
release that actually carries the agent files and passes it in as
`SITE_AGENT_TAG` and `SITE_AGENT_VERSION`; without them the links fall back to
`v<VERSION>`. Releases up to 0.5.6 kept the agent in a separate `agent-v<VERSION>`
release, and the lookup still finds those until a newer one ships it.

SEO: each page's `<page>.title` is the full `<title>` (write the whole
phrase, including the brand), `<page>.description` the meta description and
`<page>.keywords` its keywords (falling back to `site.keywords`). The
generator builds the JSON-LD graph (`Organization`, `WebSite`,
`ComputerLanguage`, `SoftwareApplication`, `WebPage`, `BreadcrumbList`) and
`site.webmanifest` from the
`site.*` keys. `faq.N.q` / `faq.N.a` become both the visible FAQ on the home
page (`{{faq.html}}`) and its `FAQPage` structured data, so the two never
disagree. Put a Search Console token in `site.google_verification`.

For AI tools, each language also gets an `llms.txt` (the site description, then
every page, lesson and std package as a link with its summary, plus links to
the agent skill, the Claude Code plugin and the MCP server) and an
`llms-full.txt` with the text of every lesson and std page in Markdown. Their
headings and descriptions come from the `llms.*` keys, the agent links from
`link.skill`, `link.claude_plugin` and `link.mcp`.

Examples: `examples/name.salam` becomes `{{example.name}}`, a code window with
the highlighted code and, when `name.out` exists, its output. The highlighter
takes its word lists from `extensions/tree-sitter-salam/keywords.json`, which
`extensions/tools/gen_syntaxes.salam` generates from the lexer tables, so
`code.keywords`, `code.types` and `code.builtins` are filled at build time.
`check-code-words.salam` fails the build when the lexer has a keyword the
list lacks.
Code in Persian script is shown right to left, other code left to right,
whatever the page direction.

## Instructors

`content/instructors.txt` holds every instructor, course and session for both
languages; `/teachers/`, `/teachers/<slug>/`, the home and community pages, the
sitemap and the structured data are all built from it. To add a session, add a
`[session]` block at the end of its `[course]`. To add an instructor, add a
`[teacher some-slug]` block followed by its courses and sessions, and put the
photo (square, about 460 px) in `assets/img/teachers/`. Sessions are numbered
by their order, and the counts are computed.

```
[teacher some-slug]
name.fa = ...
name.en = ...
photo = some-slug.jpg
github = https://github.com/...

[course some-id]
title.fa = ...
title.en = ...
language = fa

[session]
title.fa = ...
title.en = ...
length = 12:34
date = 2026-01-31
aparat = https://www.aparat.com/v/...
youtube = https://www.youtube.com/watch?v=...
```

Every line but the block headers, `name`, and a course's `title` is optional.
A teacher also takes `role`, `bio`, `city`, `topics` (`a | b`), `achievement`
and `experience` (`title | place`, repeatable), all with `.fa` and `.en`, plus
`company`, `website`, `linkedin`, `telegram`, `youtube`, `instagram`, `x` and
`email`. A course takes `summary.fa`, `summary.en`, `level.fa` and `level.en`; a
session takes `summary.fa`, `summary.en` and `video` for a link on another
host. Addresses must start with `https://`. The build fails on an unknown key,
a misplaced block or a missing photo. The page text itself is in
`content/<lang>/teachers.txt`.

## Lessons

Each file in `content/<lang>/learn/` is one lesson, published at
`/learn/<name>/` (the file `07-loops.txt` becomes `/learn/loops/`; the number
only sets the order, and `23a-testing.txt` is `/learn/testing/`, after lesson
`23-threads.txt`). Lessons about the page language have names that start
with `layout-` and live under `/learn/layout/`. After that prefix, `page-`,
`style-`, `events-` and `design-` open one more level, so
`34-layout-style-text.txt` becomes `/learn/layout/style/text/` and
`40-layout-state.txt` becomes `/learn/layout/state/`. Each lesson has a `.txt`
file for this generator and a `.md` file of the same name for the app.

When a lesson changes its address, add the old and the new one to
`content/moved.tsv` and to the address maps in `deploy/nginx/`, which answer
the old address with a permanent redirect. The generator also writes a redirect
page at every old address, for the time before nginx is updated. A lesson
defines `lesson.part`, `lesson.title`,
`lesson.summary`, `lesson.seo_title`, `lesson.description`, `lesson.lead` and a
`lesson.body` block. The body is HTML: every `<h2 id="...">` becomes an entry
in the lesson's contents list, and `{{example.name}}` inserts a checked
example. The generator builds the `/learn/` overview, the sidebar and the
previous/next links from the lesson files, grouped by `lesson.part`.

An example can have a `.sample` file instead of `.out`: the page shows it as the
output, but the generator does not compare it. The testing lessons show
`salam test` runs this way, and `SALAM=./salam sh tools/ci/check-learn-tests.sh`
runs their commands again (`--update` rewrites the files).

An example without a `.out` file is not run: a `page:` program is built with
`salam build --platform=web`, anything else is type-checked with `salam inspect`.

A `page:` example (one whose source has a line that is exactly `page:` or
`صفحه:`) also gets a live preview: the generator builds it with `$SALAM build --platform=web
--inline` and puts the result in a sandboxed `<iframe srcdoc>` under the code,
sized to its content. Scripts run in the preview, but links and form submits
are blocked, so a click can never load the site into the frame. The compiler
is taken from `SALAM`, which `build.sh` always exports.

### Reference snippets

The web lessons (under `/learn/layout/`: `page`, `style` and `events`) end with a reference of every
element, attribute, CSS property and event. Each row has a short example in an
element with `class="snip"` (`<code class="snip">` in a table cell,
`<pre class="code snip">` for a block). `tools/salam/check-snippets.salam` compiles all of
them in both languages, so a renamed attribute or a changed Persian name fails
the build instead of shipping a wrong example. A snippet is an element
expression such as `link: url = "/" content = "Home" end`; the checker wraps it
in `page: ... end` and adds `import gui.ui` when it names `ui.Event`. A snippet that
contains its own `page:` line is built as it stands.

`SALAM="$PWD/salam" ./salam run tools/salam/check-snippets.salam [lesson.txt ...]` runs the
check by hand.

## Magazine

Each file in `content/<lang>/blog/` is one article in Markdown, published at
`/blog/<name>/` (`18-is-salam-faster-than-c-and-rust.md` becomes
`/blog/is-salam-faster-than-c-and-rust/`; the number only sets the order). A
Persian article uses the same filename as its English twin, so the two pages
get each other's `hreflang` link. The file starts with a front matter block:

```
---
title: The H1 of the article
seo_title: The <title> tag, about 60 characters
description: The meta description, about 150 characters
keywords: phrase one, phrase two
category: compiler
summary: One or two sentences for the cards and the lead
date: 2026-11-11
updated: 2026-12-01
---
```

`category` must be one of the words in `blog.categories` (in `blog.txt`),
whose labels are `blog.cat.<word>`. `updated` is optional. The body supports
`##`/`###` headings (give every `##` an id, `## Heading {#id}`, and keep the
IDs the same in both languages; they build the contents list), paragraphs,
`**bold**`, `*italic*`, `` `code` ``, links, `-` and `1.` lists, pipe tables,
`> [!NOTE]`, `> [!TIP]` and `> [!WARNING]` callouts, `---`, a few inline tags
(`<bdi>`, `<kbd>`, `<sub>`, `<sup>`) and `{{example.name}}` on a line of its own.

A ` ```salam ` block must be a whole program. `check-blog-code.sh` (run by
`build.sh` with the examples) compiles every one of them, and when the block
is followed by a ` ```output ` block it runs the program and compares the
output. Mark a partial snippet ` ```salam fragment ` to skip the check. Other
languages (` ```rust `, ` ```go `, ` ```python `, ...) are highlighted and not
compiled. Salam code in Persian script is laid out right to left.

The generator also writes `/blog/` (cards grouped by category, with the
`blog.featured` articles first), `/blog/atom.xml`, the `BlogPosting` JSON-LD
of every article, and adds the articles to `sitemap.xml`, the site map page and
`llms.txt`. `blog.home_posts` picks the cards shown on the home page.

## Adding English (salamlang.org)

1. Copy `content/fa` to `content/en` and translate the `.txt` files.
2. Set `site.lang = en`, `site.dir = ltr`, `site.locale = en_US`,
   `site.digits = en` and `site.url = https://salamlang.org`.
3. Replace the Persian examples with English ones and regenerate their `.out`
   files (`salam run x.salam > x.out`).
4. Add a second deploy job for `dist/en` in
   `.github/workflows/website-deploy.yml`.

The CSS only uses logical properties (`margin-inline-start`, `inset-inline-end`
and so on), so the same design works in both directions.

## Deploy

`.github/workflows/website-deploy.yml` builds on every pull request that
touches the site. On `main` it publishes the server rendered app in
`website/app/` for both languages; see [deploy/README.md](deploy/README.md).
The pages this generator writes are the fallback of that app.

The site is served from `www.salamlang.ir`; the bare `salamlang.ir` redirects
there, and English is at `en.salamlang.ir`. The nginx configuration is in
`deploy/nginx/`.

CSS and JS URLs carry a content hash (`?v=...`), so long caching is safe.
