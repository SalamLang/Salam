# Layout schema

The layout DSL (`layout: ... end`) is driven by data in `std/layout/`. The
compiler reads those files at startup, so adding an HTML element or attribute
usually means adding a schema entry and tests, with no compiler change. The
full list of elements is in `docs/LAYOUT_ELEMENTS.md`.

```
std/layout/
  base.salam        the schema structs below
  categories/       content categories (flow, phrasing, interactive, ...)
  elements/         one LayoutElement per element or context variant
  attributes/       LayoutAttribute entries (global and element-scoped)
  style/            CSS properties (LayoutAttribute with destination = "css")
  values/           LayoutValue entries grouped into enums
std/layoutgen/      Salam generator functions (Node in, Output out)
```

Any schema file may hold any mix of `LayoutCategory`, `LayoutElement`,
`LayoutAttribute` and `LayoutValue` consts. Names come from the `@en` and
`@fa` lines. The first `@en` spelling is the canonical name unless `name` is
set. Spaces, `_`, `-` and ZWNJ are ignored when names are compared. A page
accepts only the names of its own language, see "One language per page"
below.

An English file has one official spelling for each attribute and element
name, the one with spaces: `font size`, not `font_size` or `font-size`.
The loose comparison above still finds the name, and the compiler then
reports E235 with `help: write 'font size'`, for attributes, state prefixed
attributes (`hover background`) and elements (`word break`). Only names the
schema knows are checked, so a component parameter such as `change_value`
keeps its underscore. Persian files are not checked.

CSS values are the exception. An English file accepts only the `@en`
spellings of keywords and units, ASCII digits, `,` and `%`. A Persian file
accepts both, plus Persian digits, `،` and `٪`.

## One language per page

A Persian page (`صفحه:`, a Persian file) writes only Persian names, an
English page (`page:`) only English names. Three errors report the other
language, each with `help: write 'X'` (the exact replacement) and a safe fix
that `salam check --fix` applies:

| code | what                                                                                  |
| ---- | ------------------------------------------------------------------------------------- |
| E301 | an element name of the other language (`button` in a Persian page, `دکمه` in English) |
| E302 | an attribute or style property name of the other language, with its state prefix      |
| E303 | a style keyword value of the other language (`layout = "row"` in a Persian page)      |

A name spelled the same in both languages passes, and so does a name with no
spelling in the page language. Free text is never checked: IDs, content, URLs,
class names, user component names, `data x` and `aria x` attributes, colours,
numbers and units. The full rule and its exceptions are in
`docs/design/ONE_LANGUAGE.md`.

## Elements

```salam fragment
@en "link" "a"
@fa "پیوند"
pub const link := LayoutElement {
    generated_name = "a"
    categories = ["flow", "phrasing", "interactive", "palpable"]
    children = ["#transparent"]
    forbidden_descendants = ["#interactive"]
    required = ["url"]
}
```

| field                   | meaning                                                                                                                                                                 |
| ----------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`                  | canonical name; needed when several variants share a spelling                                                                                                           |
| `generated_name`        | HTML tag                                                                                                                                                                |
| `kind`                  | `Normal` (`<x>...</x>`), `Void` (`<x>`, no children), `RawText` (unescaped text, for `script`/`style`), `Virtual` (no tag, a generator decides)                         |
| `categories`            | WHATWG content categories this element belongs to                                                                                                                       |
| `parents`               | allowed direct parents (element names or `#category`)                                                                                                                   |
| `path`                  | exact parent chain, nearest first, e.g. `["row", "table header"]`                                                                                                       |
| `ancestors`             | at least one ancestor must match                                                                                                                                        |
| `children`              | allow-list for direct children; `"text"` permits text content, `"#transparent"` inherits the parent's rules, `"none"` allows nothing                                    |
| `forbidden`             | deny-list for direct children (checked before `children`)                                                                                                               |
| `forbidden_descendants` | deny-list for the whole subtree                                                                                                                                         |
| `required`              | attributes that must be present (emitted first)                                                                                                                         |
| `when`                  | `"attr"` or `"attr=value"`: this variant applies only then                                                                                                              |
| `unique`                | `"parent"` or `"document"`: at most one there                                                                                                                           |
| `generator`             | `heading`, `media`, `supports`, `cascade_layer`, `scope_style`, `custom_property`, `style`, `global`, `script`, `font_face` (built-in) or a function in `std/layoutgen` |
| `placement`             | `"head"` sends the tag to `<head>`                                                                                                                                      |
| `position`              | `"first"`: must be the first element inside its parent (E125)                                                                                                           |
| `styled`                | `false` rejects CSS attributes on this element                                                                                                                          |
| `native`                | `""` (portable), `"skip"` (web metadata, W166 and ignored with `--ui=native`) or `"no"` (needs a browser, E165 with `--ui=native`)                                      |

### Context variants

Several consts can share a spelling. The compiler picks the variant whose
`parents`, `path`, `ancestors` and `when` rules all hold, preferring the one
with the most rules, then falls back to the variant with no rules. A schema
where two rule-less variants share a spelling is rejected. Example: `header`
is `<header>` by default and `<thead>` inside `table`:

```salam fragment
@en "header" "thead"
@fa "سرصفحه"
pub const table_header := LayoutElement {
    name = "table header"
    generated_name = "thead"
    parents = ["table"]
    children = ["row", "#script-supporting"]
    unique = "parent"
}
```

## Attributes

```salam fragment
@en "url"
@fa "نشانی"
pub const url := LayoutAttribute {
    generated_name = "href"
    value_type = "url"
    elements = ["link", "head link"]
}
```

| field            | meaning                                                                                                                                                                                                                 |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `generated_name` | HTML attribute name; empty means the attribute only feeds the generator. A `*` (`data-*`) makes a pattern whose names are prefixes: `data user id` becomes `data-user-id`                                               |
| `destination`    | `html`, `content`, `class`, `style`, `css`, `dir`, `lang`, `meta`, or `html_or_css` (a bare number becomes the HTML attribute, anything with a unit becomes CSS; used for `width`/`height` on images, media and canvas) |
| `value_type`     | see below                                                                                                                                                                                                               |
| `allowed`        | for `enum`: a value group name or a comma list                                                                                                                                                                          |
| `elements`       | scope; empty means every element                                                                                                                                                                                        |
| `multiple`       | the value is a space-separated list, each item validated                                                                                                                                                                |
| `default`        | emitted when the attribute is absent (scoped attributes only)                                                                                                                                                           |
| `native`         | `""` (portable), `"skip"` (only matters on the web; W166 with `--ui=native`) or `"no"` (needs a browser; E165 with `--ui=native`)                                                                                       |

`native` only matters when a page is checked for the native target
(`salam check --ui=native`); the web output never changes. An attribute that
is scoped only to `"no"` or `"skip"` elements needs no `native` of its own.
See `docs/design/NATIVE_UI.md`.

The same name may be declared once per scope. Lookup tries the element-scoped
entry first, then the global one. Unknown attributes are errors, and so are
CSS attributes on unstyled elements.

Value types: `string`, `token` (one word, no spaces), `int`, `uint`, `float`,
`ufloat`, `number`, `bool`, `url`, `absolute_url`, `relative_url`, `email`,
`color`, `length`, `enum`, `lang`, `dir`, `mime`, `date`, `time`, `datetime`,
`duration`, `idref` (must name an `id` in the same layout), `charset`,
`srcset`, `media_query`, `code` (event handler JavaScript), `ulength`
(non-negative size: a bare number, a CSS length or a CSS function), `bool_enum`
(`true`/`false` like a boolean, or one of the `allowed` values, as for
`hidden = "until-found"`).

`css` is the value type of CSS properties. `allowed` lists what a value may be: the type words `length`, `percentage`, `number`, `integer`, `time`, `angle`, `color`, `image`, `string`, `ident`, `ratio`, `easing`, `flex` and `resolution`, plus `@group` for keyword values defined in `values/`. `maxN` allows up to N space-separated values (as in `margin`) and `list` a comma list (as in `transition-property`). CSS-wide keywords and `var()`/`var()`, `env()` and `attr()` are always accepted, and math functions when their result type fits. The full table is in `docs/CSS_PROPERTIES.md`.

## Functions

```salam fragment
@en "rotate"
@fa "چرخش"
pub const css_fn_rotate := LayoutFunction { generated_name = "rotate" args = "angle" }
```

A CSS function used inside a `css` value is looked up in `functions/`, by any
of its names, and printed under `generated_name`. `args` lists its
comma-separated arguments, separated by `;`. Each one is an `allowed` spec,
optionally prefixed with `?` (may be left out), `*` (zero or more) or `+`
(one or more). Several consts with the same `generated_name` are overloads,
tried in order. A function with no `args` is only renamed. `url()` is
special: its argument is copied as written.

Two spec forms help inside functions. `set:A|B` takes space-separated parts
in any order; `seq:A|B` takes them in order. A part is alternatives joined by
`+`, with `*N` or `*N-M` for a count. In `seq:` a part without a count is
required once and a trailing `?` makes it optional. A part starting with `/`
comes after a `/`. `seq:number+percentage*3|/number+percentage` is the modern
`rgb()` syntax.

## Values

```salam fragment
@en "jalali date"
@fa "تاریخ شمسی"
pub const it_jalali_date := LayoutValue { group = "input_type" generated_value = "jalali date" generator = "jalali_date" }
```

`group` ties the value to an `enum` attribute's `allowed`. A `generator` on a
value replaces the element's generator when that value is chosen, and the
attribute itself is not printed.

## Generators

A std generator is a function in `std/layoutgen`:

```salam fragment
pub func jalali_date(n: Node): Output:
    mut o := Output {}
    o.html = "<input type=\"text\"" + n.attrs + ClassAttr(n, n.uid) + ">"
    o.js = "salamJalaliDate(document.querySelector(\"." + n.uid + "\"));"
    o.shared_js = JALALI_JS
    ret o
end
```

`Node` carries `name`, `tag`, `uid` (stable per page: `elm_1`, `elm_2`, ...),
`class_name`, `attrs` (the HTML attributes the default generator would print),
`content`, `inner` (rendered children), `parents` (nearest first) and every
raw attribute via `Get`/`Has`. `Output` has `html`, `css`, `js`, `head`, plus
`shared_css`/`shared_js`, which are emitted once per page no matter how many
elements use them. All generator calls on a page run in one batch in the
compiler's interpreter. If one fails, the build reports E123.

`design` and `theme` are schema attributes with no `elements` list, so they are
valid on every element; `palette` and `design tokens` list `["page"]`. When an
element sets `design`, the compiler adds the marker attribute `data-ds-off` (the
element and everything under it, until a nested `design` says otherwise) or
`data-ds-on` to each element of that scope, and tells `design_page` through the
node keys `ds-scoped` and `ds-first`. `layoutgen.Emit` then limits the design
rules of a generator to elements without `data-ds-off` (or, when the page has no
design, to elements with `data-ds-on`) and `EmitFor` copies the marker onto the
parts a generator builds itself (the `data-slot` elements and icons). The
`*_MIN_CSS` constants hold the rules a component needs with no design, and they
are never limited. See `docs/design/DESIGN_SYSTEMS.md`.

## Tests

Every layout test lives under `tests/{en,fa}/layout/`, split by subject:

| directory     | holds                                                       |
| ------------- | ----------------------------------------------------------- |
| `elements/`   | one element or attribute family per file                    |
| `style/`      | CSS emission: properties, lengths, selectors, global styles |
| `components/` | components and `include`                                    |
| `pages/`      | whole-page output: root content, direction, titles          |
| `errors/`     | everything that must be rejected                            |

A success test is a page build plus `// EXPECT:` substrings, with
`// EXPECT-NOT:` for text that must not appear. A success `// EXPECT:` is
matched only against the lines the page adds to the empty page's output, so
the base style sheet cannot satisfy it; `// EXPECT-BASE:` (Persian `انتظار پایه`)
checks the whole output, for defaults such as `<html lang="en" dir="ltr">`. Tests
build with `--no-minify`; a `// MINIFIED` line builds the page minified and pruned,
the way a normal build does. A minified page has no empty page to compare with,
so such a test uses `// EXPECT-BASE:` and `// EXPECT-NOT:` only. A failure test is
`// EXPECT: E0xx` plus `// EXPECT-MSG:`. A `.salam` file left directly in
`tests/{en,fa}/layout/` belongs to no subdirectory and so would never run;
the runner reports that as a failure rather than skipping it. Run the lot, or
one directory:

```sh
sh tools/bash/run-tests.sh page
sh tools/bash/run-tests.sh page/errors
```

`compiler/tests_port/layout_test.salam` fails if the schema has problems
(unknown categories or elements in lists, duplicate entries, ambiguous
variants). Those problems also show up as warning W124 when a layout is
compiled.
