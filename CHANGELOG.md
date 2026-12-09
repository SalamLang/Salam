# Changelog

<!-- markdownlint-disable MD024 -->

All notable changes to the Salam compiler and standard library. Salam is before 1.0, so a minor release can change behaviour; anything that can break existing code is listed under "Behaviour changes" with the pull request that made it. Entries are written when a change merges, so the Unreleased section is always current.

## Unreleased (after 0.7.4)

### Added

- Group and peer states: an element with `group = true` (Persian `گروه = درست`) lets its descendants write `group hover scale = 1.1`, `group focus visible opacity = 1`, `group focus within:` and so on, which become `.marker:hover .child` rules, and an element with `peer = true` (`همتا = درست`) lets the siblings after it write `peer checked background = ...` or `peer focus visible outline = ...`, which become `.marker:checked ~ .sibling` rules. The marker is a generated class, unique for every use of a component. The value must be fixed text and a group or peer style without its marker is an error (E018), and the native toolkit ignores these attributes.
- Three style properties for gradient text and glows: `clip text = true` (Persian `برش متن`) emits `-webkit-background-clip:text;background-clip:text;color:transparent`, `drop shadow = 0, 0, 14, "#4ecde259"` (`سایه پیکره`) emits `drop-shadow(0 0 14px #4ecde259)` and joins the same `filter` chain as `blur`, `brightness` and the other filter functions, and `mask image` (`تصویر نقاب`) takes the same gradients as `background` and emits `-webkit-mask-image` and `mask-image`. A radial gradient can now carry its size: `radial("ellipse 60% 55%", [50%, 40%], "black 0%", "transparent 75%")` gives `radial-gradient(ellipse 60% 55% at 50% 40%,...)`, and `"circle 40px"` gives a circle radius. The filter chain now ends with `var(--salam-f-drop-shadow,)`.
- Ranges are values: `r := 1 to 5` builds a `Range<T>` (Persian `بازه<T>`) with integer bounds of one type, fields `lo` and `hi` and a `Contains` method. `each i in r:` walks it from `lo` to `hi` inclusive and counts down when `hi` is smaller, as `repeat a to b in i` does, and a range can be written in place (`each i in 0 to n - 1:`) or passed to a function. Bounds of different types or non-integers are E002, and `each i, x in r` is E065. Inside a `repeat` header and a `switch` label `to` keeps its old meaning.
- Slices of `str` and `Vector<T>`: `s[a:b]`, `s[a:]`, `s[:b]` and `s[:]` give a new `str` or a new `Vector<T>` (a shallow copy the caller frees). A `str` slice counts bytes, like `Substr`, which is unchanged. A start above the end is E168 for literals, and a bound outside `0..len` stops the program with a message that names the slice. Slices of arrays and `T[]` are still views.
- Destructuring nests: `a, (b, c) := t` and `(p, q), (r, s) := pairs` take nested tuples apart, with `_` and `mut` at any depth, and a match arm may nest tuple patterns, as in `(1, (x, 2))`. A nested group needs at least 2 names.
- Struct destructuring: `P { x, y } := p` declares `x` and `y` from the fields of `p`, `P { y = height } := p` renames one, and `{ x, y } := p` takes the struct type from the value. Fields can nest with `{ ... }` or `( ... )`. A type name that does not match the value is E075 and a value that is not a struct is E076.

- A generic function with explicit type arguments is a function value: `f := id<int>` has type `func (int) int`, so it can be called, passed to a `func (int) int` parameter, or stored in a struct field or a `Vector`. The parser reads `name<Type>` as a value when it ends the expression (at a line end, `)`, `,`, `]` or `}`). A bare generic name is still E073.
- A `focus visible` style state (Persian `تمرکز آشکار`), written as a prefix (`focus visible outline = 2, "solid", "#4ecde2"`) or a block (`focus visible: ... end`), emits a `:focus-visible` rule: the ring a keyboard user sees, which a mouse click does not show. It works in components, pages, SSR and the native toolkit, where it shows when focus came from the keyboard.
- Component hooks: `on mount:` (Persian `هنگام ورود:`), `on unmount:` (`هنگام خروج:`) and `on change a, b:` (`هنگام تغییر الف، ب:`), written directly in a component's body. In a web build mount runs once after the instance first appears, after the update that drew it, so its elements exist. Unmount runs once when the instance leaves: an `if` turns false, a keyed row is removed, or the route changes. A change hook runs after mount and again after an update in which one of the values it names changed. A lambda that a mount or change hook returns is its cleanup. It runs before that hook runs again, and when the instance leaves, newest first. So a timer started in `on mount:` and stopped by its returned lambda stops exactly once. Hooks of a row or a route component see that instance's own state and parameters. One exception: a value taken from the route is read when the code runs, so in `on unmount` and in a cleanup it already holds the next route's value; copy it to a local in `on mount` and let the cleanup use the copy. A misplaced hook, `on change` without names, names on `on mount` or `on unmount`, and a cleanup returned from `on unmount` are E294. A static page, the native toolkit and server rendered pages do not run hooks yet: the first two report E294, and SSR leaves them out. `salam format` and `salam translate` keep them.
- Keyframe animations: `animation Name:` (Persian `پویانمایی`) at the top level holds frames, `from:` (`از:`), `to:` (`تا:`) and `at 50%:` or `at 0%, 100%:` (`در ۵۰٪:`), of animatable style attributes, plus the settings `duration`, `delay`, `easing`, `repeat` (a count or `forever`), `alternate` and `fill` (`none`, `start`, `end`, `both`). Each becomes a CSS `@keyframes` rule. `play = Name` (Persian `پخش`) runs it on an element, `play = Name, 2s` overrides the duration and `play = Name, 2s, 300ms` the delay too. The rule applies only when the user allows motion (`prefers-reduced-motion: no-preference`). A property that cannot be animated is E200. A frame outside 0 to 100, an unknown setting or a bad setting value, a duplicate name and `play` naming no animation are E295. `salam translate` converts the keyword, the frames and the settings.

- `dyn` values can be taken apart again: `match a:` with arms `Dog d:` and `Cat c:` (and `else:`) picks by the concrete type, and `a as Dog` is a checked downcast that stops the program with a message on a mismatch. Each vtable gains one trailing 8 byte type id; method slots are unchanged, so existing `dyn` code behaves the same. Type patterns work in a match statement, not in a match expression.

### Changed

- Smaller JavaScript (#4796): a struct is copied by one generated function per struct instead of an inline function at every use, and consecutive state updates are one call. On the 40 example apps this is 6.5% smaller, 2.5% gzipped.
- Style fixes (#4794, #4798, #4799, #4800): a rule between two breakpoints is written as `(width >= 1024px) and (not (width >= 1536px))`, which browsers accept; a negative size with a unit such as `inset = -50%` no longer fails with E018 in a component that has state; and when an `if` in a component is decided at build time, the winning value keeps its unit and values with several parts (padding, border, gradients, shadows) are no longer dropped.
- A minified web build now leaves out the CSS and JavaScript a page cannot use: element rules for tags that never appear, design variants and sizes that are never set, unread design tokens, and the parts of the page runtime nothing calls (keyed list code is dropped when there is no keyed list). A counter page with the shadcn design goes from 56 KB to 26 KB (15.4 KB to 8.3 KB gzipped). A page that can create markup the compiler cannot see (raw DOM or JavaScript calls, a `script` element, lazy parts, server rendering) keeps all of its element CSS. `--no-minify` keeps everything.
- Lambda parameters may be typed and untyped in one list, `(a, b: int)`, when the callee fixes the untyped ones. An untyped lambda also takes its parameter types from a struct literal field, an assignment to a `func`-typed variable or field, and the `ret` of a function that returns a `func` type.
- Named arguments work for calls through an interface value, pick the overload that accepts the given names, and may skip a parameter whose default is a constant expression of literals (`2 * 3`).

- Named arguments work for a lambda held in an immutable variable (`area(h = 3, w = 4)`). A function-typed parameter still has no names (E334).
- `"""` strings take `${{ expr }}` holes like `"..."` strings, and `\u{...}` is accepted in char literals up to `\u{7F}`. The messages for an unterminated or empty `${{` hole are now the same in every compiler stage, so the Persian text also shows when the compiler is built from the seed.
- `salam translate` keeps the `go` statement and `fallthrough` (Persian `برو` and `عبور`) instead of transliterating them, and a Persian `پرتاب خطا` followed by `،` is read as the keyword.
- Warning W336 (a started task writes a `mut` global without a lock) now follows plain calls into functions of the same file, three levels deep, and treats channel and `sync` calls as synchronization. It stays a warning. (#4644)

- A file with more than 100 errors (or 100 warnings) prints the first 100 and then one line saying the rest are not shown. The exit code and `--diag-format` output are unchanged. Reporting 16000 errors in one file took about 7 seconds, because every report re-read the source from its first line; it now takes under half a second.
- A top-level `if` (conditional compilation) and a statement `if` share one parser, so a missing `end` gives the same "missing 'end'" message and `elif` gets the same "write 'else'" hint in both.
- The soft words `go`, `spawn`, `use`, `operator`, `Self` and `throws`, and the link kinds, are read in the file's own language: `go` in an English file and `برو` in a Persian one. A foreign spelling used to be accepted by the parser in either file; it is now an ordinary name there, so it ends in the usual "words next to each other are read as one name" error.
- After a syntax error inside a function, the compiler no longer piles on the errors that error causes: unused variable and parameter (E059, E062), a missing final `ret` (E071), unreachable or no-effect statements (E070, E110), mixed array elements (E056) and unknown names (E001) are not reported for that function, and unused functions and imports (E066) are not reported while a syntax error is open. Other functions are still checked in full, so a real error elsewhere still shows.

### Fixed

- The web router keeps a `_layout` mounted while the pages inside it change (#4807): routes that share a layout with variables, hooks or stateful components are built as one layout whose `Outlet` swaps the page, nested layouts included, so the layout's variables, input values, focus, scroll position and `on mount:` run once, and a layout only starts again after the route leaves it. A page's own `on mount:` and `on unmount:` still run on every visit, and a page with route parameters still starts fresh. Programs with a stateful layout also lose a copy of the layout per route in the generated JavaScript.
- The web router no longer removes an `aria-current` the author wrote on a link (#4806): it removes only the `aria-current="page"` it set itself, and sets one only on links that have none, so `aria current = "page"` on a menu link stays on its sub pages.
- `-9223372036854775808` and `-170141183460469231731687303715884105728` are now the smallest `i64` and `i128`. They were silently read as positive unsigned numbers.
- The compiler no longer panics when a print argument negates the largest `i64` magnitude, such as `println -(9223372036854775808 as u64)`.
- The E148 and W149 help no longer says a release build assumes signed arithmetic never overflows: it skips the check and the value wraps.
- A `--ui=native` build stops when a page reports an error while its components are expanded, such as an unknown component parameter. It used to print the error, exit with 0 and still write the program.
- `salam explain` finds `E348`, `W154`, `W344` and `W346` again: a stray line in the catalog had shifted every entry after `E339`.
- `page.route.Query` and `nav.Query` decode every `%XX` of a name or value as a UTF-8 byte, so `q=%D8%A8%D8%A7%D8%B2%D8%A7%D8%B1` reads as `بازار` and `%20` as a space. Only `/ % & = # ? +` were decoded before. A web page hid this by decoding the address first, but it gave up on the whole address when any escape in it was not valid UTF-8 (`&x=%E9`), and then every value showed percent encoded. `+` is still a space, and a malformed escape and `%00` stay as written. `nav.Unescape` and `nav.Param` are unchanged. (#4801)
- A component in a keyed `each` that keeps a variable made from a parameter (`all := preview(item.media) as Vector<Media>`) and also reads that parameter in a handler no longer stops the first render with `Cannot read properties of undefined`. The parameter is now stored for the row before the variable is made. (#4795)
- A component instance that leaves out a callback parameter whose only use is a handler calling it (`click = (): close() end` with no `close` given) builds. The handler used to become an empty function, which was E061.
- A negative size written in a layout (`top = -160`, `margin top = 0 - 8`) was refused as a quoted size (E018) because the folded value is stored as text. It is a plain size now.
- A component variable set once from a call that reads no parameter or other variable (`id := next_id("x") as str`) is made once per instance instead of on every render, so an id built that way stays the same across renders.
- A lambda that holds `if n < items.Len():` no longer breaks the header of the `on change` hook after it: a `(` straight after a name or `)` is a call, not the start of a lambda.
- A component parameter given a fixed value at its use site (`Modal: open = true`), or left at its default, may be the condition of an `if` in the component, also negated (`if not searchable:`) and inside handlers and local lambdas. That condition used to be E068 ("always true" or "always false"), since the value is fixed for that one instance.
- An `svg` element whose markup comes from state (`svg: content = chart_svg end`) shows the drawing. The markup used to be escaped as text, so the page showed its source instead. It is now cleaned by the new `web.svgsafe.Clean`, which keeps SVG shapes, paint and text and drops scripts, event handlers, `foreignObject` and `javascript:` links, and inserted as markup, the same way in the browser, in SSR and in a static build.
- A history-mode SPA (`web = "spa"` without `mode = "hash"`) loads its style sheet and script on a deep link such as `/users/3`. The page links `index.css` and `index.js` from the route base (`/index.css`, or `/app/index.css` with `base = "/app/"`) instead of relative to the current path, where the server answered with the page itself. Hash mode and absolute links are unchanged.
- A gradient stop written as text, as in `background = linear(90, "#4ecde2", "#76f7b4")` or `"#4ecde2 40%"`, is read like the bare colour. It used to fail with "is not a colour stop", so a `#` colour could not be used in a gradient inside a layout.
- A browser or `--platform=js` build that pulls in `os.Exit` or an `abort` no longer warns "js backend: 'exit' is not supported yet". Both stop the program with a Salam panic (`exit 3`, `abort`) when they run.

### Behaviour changes

- A `_layout` is no longer rebuilt on every page change (#4807, #4831): its variables keep their values, an open menu or drawer stays open, and its `on mount:` does not run again until the route leaves the layout. A layout that must reset when the page changes should clear the variable from the page, or compare `page.route.path` with the path it last saw. Reads of `page.route` inside the layout still update on every change.
- A component is not an element, so an attribute written directly in its body, or in an `if` or `each` of the body, is now E437: `content`, events, styles and state blocks such as `hover:`. A component with variables that change used to drop its events and styles without a message, and one without them put the attributes on whatever element was around the use. Move them into an element, such as `box:`. Page settings such as `title` and `description` stay allowed, except in a component with variables that change or a hook outside a route file, where they were never applied and are now E437 too.
- `nav.Query` and `page.route.Query` return decoded text (#4803): code that puts a value back into an address must encode it again.
- `mask image` is a standard style property now: it takes `none` or the gradients and `image("a.png")` that `background` takes. A raw CSS text such as `"url(a.png)"` or `"linear-gradient(...)"` is E018.
- A `"""` string holding `${{` now interpolates; write `$${{` to keep the characters. No such string existed in the repository.

- A `switch` arm that can reach the next arm without ending in `break`, `ret`, `continue` or `throw` is an error (E339, Persian message with `عبور`): running on into the next arm must be written with `fallthrough` (`عبور`), alone on the last line of the arm. An empty arm that only stacks labels is the same case; write `1, 2:`. `salam check --fix` adds `fallthrough`, which keeps the program exactly as it behaved. `--lint=no-fallthrough` and `lint-no-fallthrough` are accepted and do nothing (the rule is always on); `match` is unchanged. Migrating the repository also found two missing `break`s in the switch-lint fixer, which wrote `>` for `<` and `<=` (#4610).

- Signed integer overflow is a runtime error in development builds (#4634): `+ - *`, unary `-`, `++ --`, compound assignments and `/ %` of the minimum value by -1 on `i8 i16 i32 i64` stop with `runtime error: signed integer overflow in addition at main.salam:4` and exit code 1, on the C, LLVM, native, vm and tree backends. Before, the result wrapped silently. Unsigned arithmetic and explicit casts still wrap; code that wants wrapping uses unsigned types or `math.WrappingAdd/Sub/Mul`. `--release` emits no checks. The JS backend still wraps. `--no-overflow-trap` turns the checks off for one build.
- `else if cond:` is an error (E424, Persian `وگرنه اگر شرط:`): a chain of conditions is written `else cond:`, one keyword for the job. The fix-it removes the `if`, and `salam check --fix` applies it. `else cond:`, `else:` and chains inside an if expression are unchanged. The repository itself, its docs, books and lessons now use `else cond:` everywhere. (#4581)
- A `match` on an integer, `char` or `str` without an `else` arm is error E342 (it was warning W342). A value that matches no arm stops the program at runtime, and such a `match` cannot list every value. For a statement `match` the fix-it adds `else: end` and `salam check --fix` applies it; an expression `match` needs an `else` arm with a value you choose. Enum and Variant matches keep E079 and E080. (#4641)
- A method called on a type parameter that has no bound is error E341 (it was warning W341): `func Call<T>(a: T): int: ret a.Size() end`. An unbounded `T` has no methods, so the body only worked for the types that happened to have one. Declare an interface with the method and bound the parameter, `func Call<T: Sized>(a: T)`. The implicit type parameters of a function whose parameters have no written type are not checked. (#4642)
- A lambda that writes a captured `mut` local and never reads it is error E339: the lambda changes its own copy, nothing looks at it and the variable outside never changes. Lambdas that also read the variable (counters) keep warning W330 when code outside uses it. Keep shared state in a one-element `Vector`, behind a pointer, or return the value. ()
- A lambda that writes a captured `mut` local and never reads it is error E348: the lambda changes its own copy, nothing looks at it and the variable outside never changes. Lambdas that also read the variable (counters) keep warning W330 when code outside uses it. Keep shared state in a one-element `Vector`, behind a pointer, or return the value. (#4643)

## 0.7.4 (2026-12-01)

### Behaviour changes

- A default build of several input files uses the native backend when the first file defines the entry function and includes or imports all the others, directly or through another file, and `--backend=native` and `--backend=llvm` accept such a build. Other builds of several files are unchanged: an entry function only in a later file stays on the C backend, and listing a sibling file of the first file's package is still an error. `--entry` and `--linker-script` on a target that is not freestanding are ignored with a warning by every backend (before, C and LLVM ignored them silently and `--backend=native` refused them) and no longer keep a build off the native backend (#4442).
- A struct that holds a new heap string must be freed. Error E250 now also covers `mut` structs that get a string through a field assignment, and a method that frees fields (`user.Free()`) satisfies it for exactly those fields. When a method of your struct frees one of its `str` fields with `mem.Free`, every value stored in that field that is not already a new string, including the default, is stored as a private copy, so freeing it is always safe (#4444).
- Results of the getters and helpers in `encoding.json`, `regex`, `conv`, `str.CharAt`, `time`, `Error.ToStr`, `log`, `fs`, `io` and the `db` packages are always new strings that the caller owns, so freeing them is safe. A struct built from one of them, such as `Box { s = json.Get(text, "a") }`, is error E250 until the field is freed or the struct is returned or stored (#4444).
- An unknown `--backend` value is an error instead of being ignored.
- `--timeout` is accepted only by `salam run` with `--backend=vm` or `--backend=tree`, and by `salam test`; `build`, compiled runs and other commands refuse it instead of ignoring it.
- The package cache keeps at most 2048 MB of objects and drops the oldest ones past that; `SALAM_PKG_CACHE_MAX_MB` changes the limit and 0 removes it. A cached object is stored only after the program that used it linked.
- The commands `salam exec` and `salam jit` are removed, and so are `--interp` and `--jit` on `salam run`. Both interpreters are now values of `--backend` on `salam run`: `salam run app.salam --backend=vm` (bytecode VM, what `exec` did) or `--backend=tree` (tree walker, what `SALAM_VM=0` selected). `salam build`, `obj` and the other building commands refuse `vm` and `tree`. `salam test --interp` is now `salam test --backend=vm` or `--backend=tree`; without it tests are compiled as `salam build` compiles, natively where that is the default. `salam llvm --jit` is unchanged (#4424). The `--generator` option that change added was merged into `--backend` before any release.
- Headings and links have one name each in a `page:` block. The elements `h1` to `h6` and `a` are removed and give error E305, whose help names the replacement. Write `heading:` with `size = 2` (Persian `سرتیتر:` with `اندازه = ۲`) and `link:` (Persian `پیوند:`). `heading` now requires `size` (error E005 without it), and a size outside 1 to 6 is error E306 instead of being cut to the nearest level. The second spellings of that attribute, `level` and `سطح`, are removed. The built HTML still uses `h1` to `h6` and `a` tags, so CSS selectors in style rules are unchanged (#4421).
- The native backend and its built-in linker are the default on x86-64 and AArch64 Linux, Windows and macOS, for development and `--release` builds. `--backend=llvm` and `--backend=c` select the earlier backends. LLVM or C is still used automatically with `--asan`, `--lto`, `-O<n>`, `--emit-c`, `--cc`, several input files that the first one does not all include, `--export` of the entry function, a library with `export_pub`, `--export` or `--link-object`, a `--release` native page app on a compiler with LLVM, targets and hosts the native backend does not cover, and for a program it cannot build.
- Packages of several files, `--lib`, `--export`, `--protect` and `--link-object` now build with the native backend by default. `--backend=native` and `--backend=llvm` used to ignore `--export`, the sibling files of a package's entry file and `--protect` string encryption, and the C backend ignored `--link-object`; all of them are honored now. `--backend=native` with `--entry` or `--linker-script` on a freestanding target, and `--backend=native` or `--backend=llvm` with several input files that the first one does not all include, are now errors instead of dropping them (#4431).
- `salam build --platform=web --ssr` passes `--backend`, `--cc`, `--release` and `--protect` on to the server build, which ignored them before. A source file that cannot be read ends a native or LLVM build with exit code 1 and "build aborted", as with the C backend (#4430).
- Development builds through the native and LLVM backends on x86-64 Linux keep standard library and downloaded package code as objects in the same user wide cache and link them with the built-in linker. A package is compiled to an object again only when the code the program needs from it, the compiler, the code generator or the target changes. Calls between these objects are not inlined, `--release` builds are unchanged, and `--no-pkg-cache` or `SALAM_PKG_CACHE=0` turns it off. See `docs/design/LIBRARY_CACHE.md`.
- Development builds through the C backend on Linux compile standard library and downloaded packages whole and keep their objects in a user wide cache (`~/.cache/salam/pkgcache`), so every program reuses them. Unused code is removed by the linker there; `--release` builds are unchanged. `--no-pkg-cache` or `SALAM_PKG_CACHE=0` turns it off and `salam deps clean-build` empties it.

### Performance

- Builds spend less time in the frontend: large scopes are searched through a name index, and the LLVM and native backends no longer read and parse every library file a second time to find its link lines. On the machine used for the measurement, building `tests/en/webframework/authapi.salam` took 3.9 to 4.1 s of user CPU instead of 6.3 to 6.5 s (four builds each, load average 9 to 18), with a byte identical program. A small program such as hello world does not change noticeably.

## 0.7.3 (2026-11-27)

### Security

- A string containing `</script>` no longer breaks out of a built web page. `</` and `<!` are escaped in emitted JavaScript, styles of a server rendered page cannot close their element, runtime `url` values of components such as the sidebar menu button and command item links refuse script addresses, chart colours are escaped, and the documentation generator escapes its title and data (#4320).

### Behaviour changes

- A value filled in while the page runs into `href`, `src`, `action`, `formaction` or `poster` that starts with `javascript:`, `vbscript:` or `data:` is written as `#`. A page that sets a `data:` address while it runs no longer gets that resource (#4320).
- Every row that an `each` renders in a `page:` or a `component` needs a key that uses the loop's item or index, otherwise it is error E292, on every target. Write `key = i` or `key = item.id` (Persian `کلید`) on the row element or, newly accepted inside a loop, on the component use; every `if`/`else` branch and every row of a turn needs one, and a nested `each` needs keys of its own. A constant, `id`, `data-key` or a key on an element nested inside the row no longer identifies rows, and warning W138 is gone. To migrate, run `salam check --fix` (it adds `key = <index>`, adding an index to the header when there is none, which keeps the old by-position behaviour), then key rows that move by an identifier of the item. A project that also builds with 0.7.2 or older must put the key on the row's root element, because those versions reject `key` on a component use (#4331).
- Empty parentheses on a component declaration are error E270. Write `component App:` (Persian `بخش برنامه:`) when there are no parameters; `component App(a: str):` is unchanged, and so are uses such as `App:` and function declarations. To migrate, delete the `()`.
- On Windows a `page:` program built with `--ui=native` is a GUI program and opens no console window; build with `--subsystem=console` to keep one. `salam run` is unchanged (#4304).

## 0.7.2 (2026-11-27)

### Behaviour changes

- The commands `salam js` (and `emit-js`), `salam web`, `salam page build` and `salam app` are removed. Use `salam build` and `salam run` with `--platform`: `salam build a.salam --platform=js`, `salam build [page|dir] --platform=web [--inline] [--ssr[=DIR]]`, `salam build --platform=android|ios app.salam -o DIR -- [app options]` and `salam run --platform=android|ios` to install and start it. `salam page` alone (the page REPL) stays.

### Fixed

- Calling a `pure` function that returns a `str` (including `str.Trim`, `str.Substr` and `str.Concat`) more than once with the same argument no longer frees the same memory twice. Only `pure` functions returning plain scalars let the C and LLVM optimizers merge calls, and a `pure` method that assigns to a field of `this` is error E013 (#4248).

## 0.7.1 (2026-11-25)

### Behaviour changes

- A page writes names in one language. A Persian page with an English element, attribute, style property or style keyword (`button`, `title`, `layout = "row"`) is error E301, E302 or E303, and an English page with a Persian one is the same error; each carries `help: write 'X'` and a fix for `salam check --fix`. Colours, numbers, units, IDs, content and `data x` / `aria x` attributes are not checked.
- No design system is applied by default. A page gets the shadcn design only when you ask: `design = "shadcn"` as the first line of the `page:` block (Persian code: `طراحی = "شد سی ان"`), or a project default `design = "shadcn"` in `design.toml` or the `[design]` table of `salam.toml`. The page wins over the project file; with neither, components keep their behaviour with a minimal look, the same as `design = "none"`. The shadcn design brings theme tokens (light, dark, auto; palettes), restyled `button`, `input`, `select`, `table`, `dialog` and more, plus new elements (card, badge, alert, tabs, accordion, sheet, popover, tooltip, dropdown menu, switch, toast, command, calendar, carousel, sidebar, chart and others) with their events; `theme`, `palette` and `design tokens` customize it. To keep the old look of an existing page, add the setting. See `docs/design/DESIGN_SYSTEMS.md` (#4066, #4068, #4081).

### Fixed

- Release builds compile again on Windows, 32-bit Android and 32-bit Linux: one C type per Win32 extern, `ioctl` takes a `usize` request, and the LLVM backend no longer declares `sigaction` twice when a program imports `os.signal` (#4241, #4242, #4245).

## 0.7.0 (2026-11-24)

### Security

- sshd and sftpd no longer fall back to a built-in host key derived from a public constant. A missing or unreadable `host_key_file` stops `Listen`; with no file the server makes a random key for that run. OpenSSH ed25519 keys now load (#3739).
- SFTP and FTP clients can no longer write or create links outside the root; the jail check fails closed, symlink targets are resolved and checked, Windows backslashes are treated as separators (#3742).
- `net/http` no longer crashes on a very large `Content-Length`, and `GET`, `HEAD` and `OPTIONS` bodies are read instead of being parsed as the next request. Header lines with whitespace before the colon and folded lines get 400 (#3737, #3743).
- sshd and sftpd serve connections concurrently, with a login grace time of 120 s by default, so one idle connection no longer blocks everyone (#3746).
- Installers check the download against the published sha256 and refuse a mismatch. `SALAM_SKIP_CHECKSUM=1` skips the check (#3733).
- `SECURITY.md` describes how to report a vulnerability (#3734).

### Behaviour changes

- `fs.Permissions` returns the real mode bits (for example 420 for `rw-r--r--`), the same number `fs.Chmod` takes. `Stat`, `ModTime` and friends no longer start a shell (#3745).
- `ssh.ServerConfig.host_seed` and `sshd.Config.host_seed` are removed; use `host_key_file` or `host_key_hex` (#3739).
- Float to integer casts saturate at the target range and turn NaN into 0, on every backend and for every width (#3752).
- `MIN / -1` is `MIN` and `MIN % -1` is 0 for every signed width; signed `+ - *` wrap on every backend, the LLVM backend no longer assumes they cannot overflow (#3749).
- Slices are bounds checked when they are made and when a `T[]` parameter is indexed, except in `--release` builds (#3747).
- Casting an integer to an enum checks the value: a constant that is not a member is error E023, a runtime value panics with `value 105 is not a valid Day` (not in `--release`) (#3751).
- An unknown or malformed escape in a string or char literal is error E260 (`"\d"` must be written `"\\d"` or as a raw string). `\x` needs 2 hex digits, `\u` 4, `\U` 8; surrogates and values above 10FFFF are rejected (#3759).
- A source file with a NUL byte or invalid UTF-8 is error E261, a UTF-8 BOM is accepted, and an unreadable file says so instead of reporting a missing `main` (#3760).
- Two packages that declare the same name, or a local package named like a std package, are an error instead of silently merging (#3748).
- Types are identified by their declaration, so a local `struct a_Item` is no longer the same type as `a.Item` (#3758).
- Expressions taller than 512 nodes and if/else chains of more than 256 arms are errors instead of crashing the compiler (#3750).
- `salam test` reports a test that crashes as FAIL, runs the rest of the file, and exits non-zero (#3740, #3763).
- A program killed by a fatal signal keeps the output it had buffered, names the signal, and still dies by that signal (#3756).

### Fixed

- `fs.ReadAllBytes` and `fs.WriteAllBytes` read and write files with NUL bytes; the MD5, SHA-1, SHA-256 and SHA-512 file helpers hash the real bytes and no longer leak (#3744).
- The native backend computed signed `/`, `%` and `>>` wrongly on narrow integer constants (#3755).
- A float cast in a struct literal member is evaluated once (#3752).

### Release and tooling

- A release now waits for the native backend gate on its own commit and stops if it failed (#3727).
- Readme badges for workflows that are turned off are removed (#3764); the platform notes no longer say the 32-bit Linux releases embed LLVM (#3736).
