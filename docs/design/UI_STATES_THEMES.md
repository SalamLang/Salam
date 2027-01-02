# Variants, conditions, themes and tokens

Status: proposed design (2026-11-16), extends `UI_DSL.md` ("States and
conditions", "Value syntax"). Every rule works on the web target and on the
native target, or it is not added (the rule of `UI_DSL.md`). Diagnostic codes
are allocated here from E172 and W172 on; E167 to E169 stay reserved. If a
code is taken by the time a step lands, renumber it in the table of the PR
that lands it and in this file.

The two sections come from one finding: when this was written, the editor
playground could not be written in the standard. (Since then its interface
moved to page state: `editor/page.salam` and `ui.salam`.) It toggled class names from code (`seg-btn active`,
`toggle on`), uses descendant selectors (`:root[data-theme="light"] .dd-item`),
keeps `@media` rules in a raw string, recolours icons with `mask-image`, sets
CSS custom properties from script, and picks light or dark colours with a
`data-theme` attribute. All of that is one idea: style that depends on
something. This file gives it one syntax.

## 1. Variants and conditions

### What React and QML do

React has no styling of its own: a class name is computed in JavaScript
(`className={active ? "btn on" : "btn"}`) and the style sheet is somewhere
else, so nothing checks that the class exists. Libraries add variants
(cva, Tailwind `data-[state=on]:`), still as strings. QML has `states:
State { when: cond; PropertyChanges {...} }`, typed and checked, but
verbose, and it has no screen or container conditions.

### What we do

A condition is written once, next to the attributes it changes, and the
compiler knows every condition when the page is compiled. There is no class
name and no selector.

```salam
component Seg(items: Vector<str>, value: str, pick: func (str)):
    row:
        radius = 8
        border = 1, "solid", theme.color.border
        each _, it in items:
            button: key = it content = it click = (): pick(it) end
                padding = 7, 14
                background = "transparent"
                color = theme.color.muted
                hover color = theme.color.fg
                transition = 150ms
                if it == value:
                    background = theme.color.accent
                    color = theme.color.on accent
                    font weight = "semibold"
                end
            end
        end
    end
end
```

Decision (2026-11-16): there is no `when` keyword. `if condition:` ... `end`
inside an element whose body holds style attributes only (also state
prefixes: `hover background = ...`) is the conditional style block, and
`else` and `else cond:` work as for any `if`. An `if` whose body holds
elements, text or `each` stays the structural `if`. The compiler tells the
two apart by scanning the body, not by a keyword; a body that mixes style
attributes with elements is E175 (split it into two `if` blocks). Several
`if` blocks may follow each other. A style `if` only sees declarations that
come before it, so a later declaration of the same attribute is a duplicate
attribute error. The condition is copied into each attribute it guards, so it
must not change state. A condition is a Salam expression of
type `bool`, or one of the environment conditions below, joined with `and`,
`or`, `not`.

A style condition must have no side effects. The compiler lowers a style
`if` into one conditional value per attribute, so each attribute reads the
condition by itself; a condition that changes state (`if next():`) could give
different answers to different attributes of the same block. Keep it to
reads of variables, comparisons and pure calls. Source order decides
precedence: an `if` block overrides only attributes written before it, and an
attribute written after the block replaces what the block set. An attribute
that has no earlier value is simply not declared while the condition is false.

| condition | true when |
| --- | --- |
| any `bool` expression (`it == value`, `open`, `count > 3`) | the expression is true; it is reactive: a write to a name it reads re-evaluates it and nothing else (R1 and R3 of `UI_DSL.md`) |
| `dark` | the colour scheme in use is dark (section 2) |
| `screen width < 900`, `screen height >= 600` | the window (web: viewport) size in pixels; `<`, `<=`, `>`, `>=`, and `a <= screen width < b` |
| `compact`, `regular`, `wide` | named width classes: below 600, 600 to 1024, above 1024; one place to change them (`screen classes` in the theme, section 2) |
| `landscape`, `portrait` | window shape |
| `touch`, `mouse` | primary input kind |
| `reduced motion`, `high contrast` | user settings; section 2 and the accessibility section of `UI_COMPONENTS.md` |
| `rtl`, `lang = "fa"` | text direction, page language |
| `container width < 400`, `container height ...` | the nearest ancestor with `container = true` |
| `in card hover`, `in card focus within`, `in card active` | a state of the nearest ancestor whose `group = card` |

Environment words are recognised inside an `if` condition in a page or a
component. Persian spellings are accepted too (`تیره`, `فشرده`, `عریض`,
`لمسی`, `عرض صفحه`, `حرکت کم`). The bare words are `dark`, `light`,
`compact`, `regular`, `wide`, `touch`, `mouse`, `landscape`, `portrait`,
`reduced motion`, `high contrast`, `rtl`, `ltr`, `screen width` and
`screen height`. A variable, state or parameter declared with the same name
keeps its meaning (`dark := false` and `if dark:` read the variable), and a
bare one-word env word in an element `if` reads the variable of that name, so
existing pages do not change.

The same values are also members of the reserved name `page` (`صفحه`):
`page.width`, `page.height`, `page.compact`, `page.regular`, `page.wide`,
`page.landscape`, `page.portrait`, `page.dark`, `page.light`, `page.touch`,
`page.mouse`, `page.reduced motion`, `page.high contrast`, `page.rtl` and
`page.ltr` (Persian `صفحه.عرض`, `صفحه.ارتفاع`, `صفحه.فشرده`, ...). These
work in style `if` blocks and in element `if` blocks, because they cannot
collide with a declared name: inside a page or a component `page` cannot be
declared as a variable, parameter or loop name (E253), and an unknown member
is E254. They are also read-only values in content, attributes, component
parameters and handlers (`content = "w " + page.width`), and a reader is drawn
again when the window changes. The router members (`page.route.GoTo`, `page.route` and the rest, see the router
design) are not window values and are never E254. Outside pages and
components `page` is an ordinary name.

Status:

- Web: every word is kept as one hidden value, filled from `matchMedia` and
  the window size before the first paint and refreshed on resize and on
  scheme, motion and pointer changes; a change re-renders the views. A style
  `if` on the page block, an element or an element inside a component whose
  condition uses only environment words, `and`, `or`, `not` and comparisons
  of `page.width`/`page.height` with numbers, and whose values are constant,
  is compiled to a CSS `@media` rule on that element's class instead
  (`page.width >= 400 and page.height < 900` becomes
  `@media (width >= 400px) and (height < 900px)`), so it needs no script.
  The `@media` text is part of the class key, so two elements with the same
  base style but different conditions get different classes. An earlier
  branch of an `if` chain that does not set the property still blocks the
  later ones (`not (...)` is added to their queries). Not lowered, and kept
  on the script path: `page.rtl`, `page.ltr`, comparisons with a non-integer
  number, values that read a variable or parameter, and conditions mixed with
  state; on the page block itself those stay E129 for now, as for any
  page-level state. An `if` that shows or hides elements always uses the
  script path. `visible = false` that a later block turns back with
  `visible = true` is written as a rule that holds only while that condition is
  false (`@media not (width < 900px)`), so the element keeps its own layout
  when it is shown.
- A `pub const` of an included package with a literal value (`theme.SOFT`
  after `include theme "lib/theme.salam"` in the entry file) is a compile time
  value in a style, like a constant of the file itself.
- A component used in the entry `page:` block outside any route, whose
  variables call functions of the program or are looped over with `each`, is
  rendered by the script. The static prerender fills it in a routed project; a
  project without routes shows it once the script has run.
- Native: the compiler injects the same hidden values and a setter, registered
  with `Builder.Env`; `gui.ui` calls it before the first frame and again on
  `Resized` and `ColorSchemeChanged` with the logical window size, so the
  scopes that read a value re-run and the layout is computed at the new size.
  `touch`, `reduced motion` and `high contrast` are false on desktop for now
  (the only OS query for the last two spawns a process per call).
- `container width`, `in card hover` and `lang = "fa"` are planned and not
  implemented yet.

### Rules

1. **Cascade is flat.** No selectors, no specificity. The order of strength
   is: base attributes, then every style `if` block in source order, then state
   prefixes in the fixed order of `UI_DSL.md` (a state prefix inside a style `if`
   counts as a state prefix). Later wins at the same level.
2. **No descendant selectors.** A parent never styles a descendant by name.
   Use a parameter (`Seg(compact = true)`), a `group` condition
   (`in card hover`), or a theme token. This is what removes
   `:root[data-theme="light"] .dd-item.sel` (the theme does it) and
   `.controls .seg-btn` (the button reads `if screen width < 1025` itself).
3. **Container conditions.** `container = true` marks an element as a query
   container; `container = "card"` names it and `if card width < 400`
   targets that one. A container condition with no container ancestor is
   E174. A container's own size must not depend on its children's reaction to
   the condition (no loop): a rule that changes the container's size is
   evaluated once per frame, the second evaluation uses the new size, and a
   third change in the same frame is ignored with the trace line
   `container loop`.
4. **Values can be conditional too**, for one attribute: any expression,
   `padding = if wide: 24 else: 12 end`. Prefer a style `if` for more than one
   attribute.
5. **Structure** stays `if`: a condition that adds or removes elements is an
   `if` with elements, not a style `if` (a style `if` never changes the tree, so
   state, focus and text survive it).
6. **Mobile menu.** `body.menu-open .controls { transform: translateX(0) }`
   becomes state plus a condition:

   ```salam
   menu := false

   page:
       header:
           button: id = "menu-toggle" content = "Menu" click = (): menu = !menu end
               visible = false
               if compact: visible = true end
           end
           nav: id = "controls" position = "fixed", end = 0, top = 0
               width = 330
               translate = 0
               if compact and not menu: translate = 110%, 0 end
               transition = 300ms
           end
       end
   end
   ```

7. **Runtime values replace JS-set custom properties.** `--row-a` set from a
   drag handler is `rows = row_a, 6, 1fr` with `row_a := 1fr` as state; the
   gutter writes `row_a` and nothing else re-runs (R4).
8. **Other editor leftovers**, each one standard property: `tab size = 4`
   (text, number of spaces), `touch action = none | pan x | pan y | pinch |
   auto` (which gestures the element keeps; section 10 of
   `UI_BEHAVIOUR.md`), `will change` is not added: the compiler decides
   layers and the web output emits `will-change` itself for elements that
   have a running transition or an animation.

### Targets

- **web**: a static style `if` on environment conditions becomes `@media` and
  `@container` rules in the page sheet. A reactive style `if` becomes one boolean
  attribute per distinct condition on the element (`data-w3`) set by the
  existing patch step; the sheet has `[data-w3]{...}`. Names are generated and
  per component, never written by the user and never in the DOM API, so
  nothing can collide. `dark` becomes `@media (prefers-color-scheme: dark)`
  unless the page forces a scheme (section 2), when it becomes
  `[data-scheme=dark]`.
- **native**: `Style` is computed as `Default`, `Inherit`, base patch, then
  the patch of each true style `if` block, then states. Each reactive condition is
  a dependency of the element's style scope; environment conditions are
  window signals (resize, scheme, input kind) that restyle only elements that
  name that condition. Container conditions are checked after layout; a
  crossing restyles the subtree and lays out again once.

### State blocks

A state can also be written as a block. It is an alias of the prefixed form:

```salam
button:
    background = "blue"
    hover:
        background = "navy"
        padding = 12
    end
    focus within:
        border = 2, solid, red
    end
end
```

means `hover background = navy`, `hover padding = 12` and
`focus within border = 2, solid, red`. Every state of the prefix table
(`hover`, `focus`, `focus within`, `active`, `disabled`, `checked`, `invalid`,
`placeholder`, `selection`, `open`, and the Persian names written with spaces) works as
a block name. The parser rewrites the block into prefixed attributes, so the
web sheet and the native state patches are the ones the prefixed form makes.
Inside a conditional block the cascade stays base, conditional blocks in source
order, then states.

A state block holds style attributes only (E230) and does not nest (E231).
`before` and `after` are not state blocks: they are web-only pseudo content, not
part of the state table, and have no native meaning.

### Group and peer states

React and Tailwind style a child by the state of an ancestor (`group-hover`) or
of an earlier sibling (`peer-checked`). The page language has the same, with
no class names to invent:

```salam
box:
    group = true
    box:
        group hover scale = 1.1
        group focus visible opacity = 1
        group focus within:
            color = "#4ecde2"
        end
    end
end
input:
    peer = true
end
label:
    peer focus visible outline = 2, "solid", "#4ecde2"
    peer checked background = "#4ecde2"
end
```

`group = true` (Persian `گروه = درست`) and `peer = true` (`همتا = درست`) give
the element a generated marker class, taken from the same sequence as the other
generated classes, so every use of a component gets its own marker. A style
attribute may start with `group` or `peer` (`گروه`, `همتا`) followed by any
state except `placeholder` and `selection`, in the same language as the state
word, and the block form (`group hover:`) works like the other state blocks.
`open` (Persian `باز`) is the state of a `details` or `dialog` that has its `open`
attribute, so `group open` lets a child follow the open state of its ancestor
(a plus and a minus icon in a summary, for example) and emits `[open]`.
`group` emits `.marker:hover .child{...}` for every enclosing element with
`group = true` (any of them lights the child, as in Tailwind). `peer` emits
`.marker:checked ~ .child{...}` for every earlier sibling with `peer = true`.
The specificity is that of the state rule of the element itself plus one class.

Limits: the value must be fixed text (a variable, a runtime expression or an
`if` condition is error E018), a group or peer style without a matching marker
is a build error, and the native toolkit ignores these attributes. `group = card`
and `in card hover`, the named form listed in the table of conditions, is still
planned; `group` takes only `true` or `false` today.

### Diagnostics

| code | kind | message |
| --- | --- | --- |
| E172 | reserved | not emitted: a declared name of the same spelling wins over the environment word |
| E253 | error | `'page' is reserved inside pages and components, it reads the window (page.width, page.height, page.dark, ...); choose another name` |
| E254 | error | `'page' has no property '<name>'; use width, height, dark, ...` |
| E497 | error | `a value of 'page' follows the window, so it cannot be changed` |
| E173 | error | `a style 'if' condition must be a bool or an environment condition, found <type>` |
| E174 | error | `'container' condition used outside an element marked container` |
| E175 | error | `an 'if' cannot hold style attributes together with elements; split it into two 'if' blocks` |
| W176 | warning | `style 'if' condition is always true or always false` |
| E177 | error | `no ancestor has group 'card'` |
| E230 | error | `a 'hover' block holds style attributes only; move elements and conditions out of it` |
| E231 | error | `state blocks cannot be nested: 'focus' inside 'hover'; write the state prefix on each attribute instead` |

### Implementation note

The first implementation lowers a style `if` in the parser into one
conditional value per attribute (`x = c ? v : <earlier value of x>`, an empty
text meaning no declaration when there is no earlier value), so both targets
reuse the runtime style values. Attribute names are matched by their written
spelling. Environment conditions will need real `@media` rules on the web.

### Decisions taken

| # | decision |
| --- | --- |
| V1 | `if cond:` blocks of style attributes inside an element (no new keyword); no class names, no selectors, no descendant rules |
| V2 | flat cascade: base, style `if` in source order, then states |
| V3 | environment conditions are words (`dark`, `compact`, `touch`, `screen width < n`), usable on both targets |
| V4 | container queries through `container = true or "name"` |
| V5 | ancestor state through `group = name` and `in name hover` |
| V6 | a style `if` never changes the tree; the body decides: attributes only means style, elements mean structure |
| V7 | JS custom properties become state read in an attribute value |
| V8 | add `tab size`, `touch action`; do not add `will change` |

### First implementation steps

1. Parser: style `if` blocks in the layout block grammar, `group` and `container`
   attributes; a style flag on the `if` node (lowered like state prefixes in
   `sema_layout_fold.salam`). Test: errors E172 to E177 in `tests/*/page/errors`.
2. Web: static environment conditions to `@media`/`@container`; reactive ones
   to the boolean attribute. Test: build, check the sheet text.
3. Native: `ui.Builder.When(id, cond)` patch layer, window signals for
   screen, scheme and input kind; container check after `flow` layout.
   Test: `tests/*/ui` with `SALAM_UI_SCRIPT` steps `resize 500 400`,
   `scheme dark`.
4. Port `seg-btn`, `toggle`, the mobile menu and the light theme of the
   editor; delete `global: selector` uses.

## 2. Theming and design tokens

### What React and QML do (themes)

React has no theme: libraries bring one (CSS variables, a context provider,
MUI `createTheme`), checked by TypeScript at best. CSS has custom properties,
untyped and global strings. QML has `palette` and `Material.theme`, typed, but
one fixed set of names. Dark mode is `prefers-color-scheme` or a class set by
JavaScript, and the page needs both.

### What we do (themes)

A **theme** is a named, typed set of tokens. A token is read as
`theme.group.name` anywhere a value is accepted. The group fixes the type;
every value is checked at compile time by `gui.style` like any attribute.

```salam
theme Light:
    scheme = light
    color:
        bg = "#f4f6fa"
        panel = "#ffffff"
        fg = "#1b2030"
        muted = "#5f6878"
        accent = "#ff7a18"
        on accent = "#2a1402"
        border = "#d8dde7"
    end
    space: sm = 4, md = 8, lg = 16 end
    radius: sm = 4, md = 8 end
    font: body = "Vazirmatn", system, sans  code = mono end
    size: body = 15, small = 13, title = 24 end
    time: fast = 150ms, slow = 300ms end
    shadow: card = [0, 4, 12, rgba(20, 30, 60, 0.18)] end
    screen classes: compact = 600, wide = 1024 end
end

theme Dark extends Light:
    scheme = dark
    color: bg = "#0f1115", panel = "#161922", fg = "#e6e9ef", muted = "#9aa4b8" end
end
```

- Groups: `color`, `space`, `radius`, `size`, `font`, `time`, `shadow`,
  `easing`, `screen classes`. A group name may carry a user group
  (`color:` entries can be any name). Names may have spaces (`on accent`)
  and Persian names (`رنگ`, `پس زمینه`) like attributes.
- `extends` copies the parent's tokens and overrides some. Every theme that
  is selectable must define, directly or by `extends`, all tokens of the
  first theme in the file (the base). A missing one is E178.
- A theme is a compile-time value, not a runtime object: tokens in static
  attributes are folded when only one theme can reach them.

### Choosing a theme

```salam
page:
    theme = "auto"
    box: theme = "Contrast"
        button: theme color accent = "#e11d48" content = "Delete" end
    end
end
```

- `theme = auto` (the default when the program declares themes with both
  schemes): use the theme whose `scheme` matches the system, `Light` or
  `Dark`, and follow changes. `theme = Dark` pins one. `theme = expr`
  where `expr` is state (`mode := auto`) switches at runtime.
- `theme = Name` on any element themes that subtree. `theme color accent =
  red` overrides one token for the subtree: per-component theming without
  a second theme. A component declares the tokens it reads in its own
  `theme` block of defaults (`component Button: theme color accent =
  theme.color.primary`), so a user can restyle one instance from outside.
- A program with no `theme` gets the built-in `Light`/`Dark` pair of the
  standard component set (`UI_COMPONENTS.md`). `light dark(a, b)` still works
  for a one-off colour.

### Targets (themes)

- **web**: each theme becomes a rule of custom properties on a scheme
  attribute, `[data-theme=Dark]{--t-color-bg:#0f1115;...}`; a token read is
  `var(--t-color-bg)` (the compiler writes both; the user never sees them).
  `auto` adds `@media (prefers-color-scheme: dark)` rules; a pinned theme
  sets `color-scheme` and the attribute on the root. Subtree themes set the
  attribute on that element. Tokens fold to literals when only one theme
  exists. The first paint is correct without script (the attribute is set
  inline from the stored choice only when the program stores one, see
  `UI_BEHAVIOUR.md` on storage).
- **native**: `Style` values holding a token keep the token id; switching
  theme marks the elements that read tokens (a bit per token group in the
  scope, same mechanism as state, R1), restyles only them and repaints. The OS
  scheme comes from `gui.window` (`ColorSchemeChanged`, already exists);
  `reduced motion` and `high contrast` likewise.
- Tokens are animatable: with `transition` on, a theme switch cross fades the
  colours that change (oklab, `color.Lerp`), on both targets.

### Typed access from code

`theme.color.accent` is also readable in Salam code of a handler or value as
a `str` of the canonical text (not a CSS string), and `set_theme(Dark)`
writes the page's theme state. Tokens never produce CSS text in user
code.

### Diagnostics (themes)

| code | kind | message |
| --- | --- | --- |
| E178 | error | `theme 'Dark' lacks token 'color.on accent' defined by 'Light'` |
| E179 | error | `token 'color.accent' is not a colour: <gui.style error>` (the group's type) |
| E180 | error | `no token 'theme.color.brand2'` (with the nearest name as a hint) |
| E181 | error | `'extends' cycle: Dark, Light, Dark` |
| W182 | warning | `token 'space.lg' is never used` (only for themes in the page's own file) |
| W183 | warning | `'fg' on 'bg' has contrast 2.9:1, below 4.5:1 for text` (only when both resolve statically; see accessibility) |

### Decisions taken (themes)

| # | decision |
| --- | --- |
| T1 | typed token groups in `theme Name:` blocks; read as `theme.group.name` |
| T2 | `extends` for light/dark and brand variants; all tokens must exist (E178) |
| T3 | `theme = auto` follows the OS; `theme = Name` or state pins it; subtree `theme` on any element |
| T4 | `theme color accent = red` overrides one token for a subtree (per component theming) |
| T5 | web uses custom properties as an output detail, native keeps token IDs; the user never writes `var()` |
| T6 | keep `light dark(a, b)` for one-offs |
| T7 | theme switches animate through `transition`; `reduced motion` turns it off |
| T8 | breakpoints are tokens (`screen classes`), so `compact` means one thing everywhere |
| T9 | contrast check W183 at compile time for static pairs |

### First implementation steps (themes)

1. Parse `theme` declarations (top level, like `component`), check token
   types with `gui.style.Parse` by group; E178 to E181.
2. Resolve `theme.g.n` in attribute values; web emits custom properties and
   the root attribute; native keeps a token table in `gui.ui`.
3. Built-in `Light` and `Dark` for the standard components; tests for
   switching on both targets (`tests/*/ui` with `scheme dark`).
4. Port the editor's `:root[data-theme="light"]` rules to a `Light` and
   `Dark` pair; delete the raw sheet string.
