---
title: Head, scripts and global attributes
part: Web pages
summary: The settings of the page, the head with meta and links, scripts, templates and shadow trees, the attributes every element has, ARIA, data attributes and splitting a site into files
seo_title: The head, scripts and global attributes of a web page in Salam | Salam course
description: What goes around the visible part of a web page in Salam's page language: title, language, direction and icon, meta tags, head links, base, script elements, noscript, template and slot with shadow trees, the global attributes, ARIA, data attributes, components, include and repeat, with every element and attribute explained and shown.
keywords:
lead: A web page is more than what you see. It has a title, a language, a direction, descriptions for search engines, scripts, and a set of attributes that any element can carry. This lesson covers all of that: the head of the page, scripts and templates, the global attributes, ARIA for assistive technology, data attributes, and how to split a site into reusable parts.
---

## Settings of the page itself {#settings}

The first lines inside `page:`, before any element, describe the page and not something on it. `title` is the text on the browser tab, in bookmarks and in a search result. `lang` says which language the text is in, and the values are `en`, `fa` and `ar`. Screen readers choose their voice from it and browsers choose the right quotation marks and word breaks. `dir` sets the direction of the text: `ltr` or `rtl`, or the words `left to right` and `right to left`. `favicon` is the address of the small icon on the tab.

A file written in English starts with `lang = "en"` and `dir = "ltr"`, and a Persian file with `fa` and `rtl`, so you write these two only when the page differs from its file. Any style property written at this level, such as `background`, `color` or `font`, styles the whole page body.

{{example.web-head-settings}}

The page does not show most of what you set here, so it is worth knowing what the compiler builds for you. Every page starts with `<!doctype html>`, then a head that holds `<meta charset="utf-8">`, which makes every letter of every language display correctly, and `<meta name="viewport" content="width=device-width, initial-scale=1">`, which tells phones to use the real screen width instead of pretending to be a wide desktop. You never have to write these two. Without a `title`, the tab says "Salam Page".

## Meta tags, links and base {#head}

Some elements describe the page and are never drawn. You can write them anywhere inside `page:`, and the compiler moves them into the head: `meta`, `head link`, and `base`.

`meta` carries a fact as a pair, `name` and `content`. A `description` is the summary under a search result. `robots` with `noindex` asks search engines to skip the page. `theme-color` colours the browser bar on a phone. For link previews in chat apps, the Open Graph protocol uses `property` instead of `name`: `og:title`, `og:description`, `og:image`. And `http_equiv` lets a tag behave like an HTTP header.

`head link` connects the page to another address and names the relation in `rel`. `stylesheet` loads CSS, `icon` sets an icon, `canonical` says which address is the real one when the same page can be reached in several ways, `preload` asks the browser to start downloading a font or image early, and `alternate` with a `hreflang` points to the translation. Its address is `url`. The name has two words so that it does not clash with `link`, the clickable link in the body.

`base` changes the address that all relative addresses start from. It can help a page that lives deep in a site, but it changes every relative link and file after it, so most pages leave it out.

The example below puts a title, a `description` and a `canonical` link in its head. None of them is drawn, so the page also shows the same texts in the way a search result would. Each text is written once, as a constant, and used in both places, so the head and the page cannot drift apart. To see the tags themselves, open the page and look at its source in the browser.

{{example.web-head-inspect}}

> [!NOTE]
> The compiler already writes the `charset` and the `viewport` tags. Writing a second `charset` only gives the page two of them. Add a `meta` to say something the compiler cannot know: the description, the author, the preview of the page.

## Scripts and noscript {#scripts}

Style properties and event attributes cover most work. The `script` element is kept for raw JavaScript. It holds the code either in `content` or in a file given with `url`. Unlike the elements above, a script stays where you write it, so put it after the elements it changes. If the code contains double quotes, write the string between backticks. Four attributes decide when a script from a file runs. A classic script runs the moment the browser reaches it, and stops the page until it is done. `defer` downloads the file while the page is read and runs it after the whole page is read, in order. `async` runs it the moment it has arrived, in any order, which suits an independent script such as statistics. `type = "module"` makes it an ES module and also waits for the page like `defer`. `nomodule` is the opposite switch: browsers that know modules skip it, so it is a fallback for very old ones. For a script from another site, add `integrity` (a hash of the file you expect) and `crossorigin`, so that a changed file cannot run on your page.

In the example two scripts write into the same paragraph. The module script is written first, but the classic script comes out first, because the module waits for the page.

{{example.web-head-script}}

`noscript` is shown only when scripts are off or blocked. Give it a short message or a plain fallback, so that a visitor without JavaScript sees something useful instead of an empty space. In the preview above the script ran, so you cannot see it.

## Templates, slots and shadow trees {#shadow}

A `template` is a block of elements that the browser reads but does not draw. Scripts copy it to build new pieces of a page. Give it `shadowrootmode` and it becomes something more useful: the private inside of its parent element, called a shadow tree. Styles from the rest of the page do not enter a shadow tree and its styles do not leak out, which makes it a good place for a self-contained widget.

The parent element is the host. Its own children are not drawn directly. They are shown in the `slot` elements of the shadow tree: a slot with a `name` takes the children whose `slot` attribute is that name, and an unnamed slot takes the rest. What you write inside a slot is shown only when nothing was given for it.

{{example.web-head-shadow}}

Here `shadowrootmode = "open"` lets scripts reach the tree through `element.shadowRoot`, and `closed` hides it. Three more attributes, `shadowrootdelegatesfocus`, `shadowrootclonable` and `shadowrootserializable`, are switches for focus, copying and saving, and are listed in the reference. A shadow tree can open a door for outside styles: give an inside element a `part` and the page can style it with `::part(name)`, and `exportparts` passes parts through one more level.

## Attributes that every element has {#global}

A few attributes work on any element, whatever its name. You already know `content`, the text of the element. These are the ones to learn first.

`id` names one element, uniquely in the page. Links, labels and scripts find the element by it, and the compiler checks the IDs that you write in the same page, so a wrong name in `for` or `aria controls` is an error at build time and not a silent bug. `class` is a group name. Salam makes its own classes for your style properties and shares one class between elements with identical styles, so you rarely write one yourself. When you do, remember the rule: two elements with the same class and different style properties are an error (E136), because they would fight over the class. `title` is a tooltip, and it does not show on touchscreens, so it is only a hint. `hidden` hides an element. With `until-found` the element is hidden but the browser can still find its text in a search and open it.

The next group is about how a visitor works with the element. `tabindex = 0` puts an element in the Tab order, and `-1` lets only a script focus it. `accesskey` gives it a shortcut key. `contenteditable` lets the visitor edit its content. `draggable` lets them drag it. `inert` turns an element and everything in it off. `autofocus` moves the cursor into an element when the page opens. The example below makes a note editable and shows its text in a second paragraph. An editable box is not a form field, so it has no `value` and no `bind`. Its `input` handler runs on every keystroke and reads the text with `ui.ById("note").Text()`. For ordinary text entry, an `input` with `bind` is simpler.

{{example.web-head-editable}}

For text input there are hints for phone keyboards: `inputmode` picks the keyboard, `enterkeyhint` labels the Enter key, and `autocapitalize`, `autocorrect`, `spellcheck` and `writingsuggestions` control what the keyboard and the browser do to the text. `lang` and `dir` work on a single element too, so an English name inside a Persian paragraph can carry its own direction. `translatable = "no"` asks translation tools to leave a word, such as a brand name, as it is.

> [!NOTE]
> Do not hide important text only with `title` or `accesskey`. They help some visitors and are invisible to others. Write what matters as ordinary visible text.

## Popovers without a script {#popover}

A popover is a box that stays hidden until something opens it, and then floats above the page. The browser does all the work: no handler, no `hidden` toggling, no z-index. Give the box `popover` and an `id`. Give a button `popover target` with the same id. With `popover = "auto"` the box closes when the visitor clicks outside it or presses Escape, and it closes other auto popovers first. With `manual` it stays until something closes it. A second attribute, `popover target action`, says what the button does: `toggle` (the default), `show` or `hide`.

{{example.web-head-popover}}

## ARIA: when the element is not enough {#aria}

Screen readers and other assistive tools do not see your page. They read what the browser knows about each element: its role, its name, and its state. A `button` is known as a button, a `list` as a list, and nothing more is needed. The first rule of ARIA is to use the native element when one exists. ARIA attributes exist for the cases where you build something by hand or the state changes: `role` names what a plain box is (`progressbar`, `status`, `tablist`), and the attributes written `aria` and a name add a label, a state or a link between elements.

Three are used all the time. `aria label` gives a name to an element without visible text, such as a button that holds only an icon. `aria hidden` hides decoration from screen readers. `aria expanded` and `aria controls` say that a button opens or closes something, and which element it is. The browser does not keep `aria expanded` up to date. Your code must change it each time the state changes, as the example does.

{{example.web-head-aria}}

The handler only flips a variable. `aria expanded = shown` writes `aria-expanded` again each time the variable changes, and the button text and the `hidden` of the list follow the same variable, so the three can never disagree. Any other ARIA attribute is written the same way: `aria`, a space, then the name, such as `aria live` or `aria describedby`.

> [!NOTE]
> A wrong ARIA attribute is worse than none: a `role = "button"` on a box tells the reader that it is a button, but does not make it focusable or answer to the Enter key. When a native `button` can do the job, use it.

## Data attributes {#data}

Sometimes an element needs to carry a small fact that others can read from the page: the id of a record, a price, a mode. For that, write `data`, a space and a name. `data price = "12"` becomes `data-price` in the HTML, and several words are joined with hyphens. Values are always strings. The attribute is invisible. A style sheet can match it with a selector like `[data-mode='dark']`, and a statistics script or an automatic test can find the element by it.

Your own handlers do not need it, because they can use the variables of the page. In the example the component `Choice` makes one button from a name and a price. Its handler uses these two values directly, and the data attributes give the same facts to anyone who reads the HTML. The button is written once and used three times.

{{example.web-head-data}}

Names such as `mode`, `lang`, `view`, `only` and `id` are listed in the reference, but only as examples of the pattern. Any name works. Write the name in English letters if a script has to read it.

## Splitting a site into parts {#parts}

A page that repeats the same box ten times, or ten pages that repeat the same footer, are signs that you need parts. Salam has three tools. A `component` is a named, reusable element with parameters. Inside it, `content: end` marks the place where the children written at the call go. A `const` above the page holds a value that is used in several places. `repeat` on an element writes it that many times. The example below uses all three.

{{example.web-head-component}}

The third tool is `include`, which pulls another file into this one. Put your components, or a footer shared by every page, into a file of their own, and include it with a line inside the `page:` block of each page:

```
pub component Panel(title):
    section:
        heading: size = 3 content = title end
        content: end
    end
end
```

This is `parts.salam`, which contains only the component. It is marked `pub` because pages in other files use it: a component without `pub` is private and can be used only inside the file that defines it, and using it from another file is error E232. A public component may use private helper components of its own file. Then every page that needs it says:

```
page:
    include = "parts.salam"
    Panel: title = "Hours"
        paragraph: content = "Every day from 7 to 19." end
    end
end
```

### `include` {#ga-include}

The path is relative to the file that includes the other one. An included file may hold components and also a `page:` block, whose elements are placed where the `include` is. Including a file that does not exist is a build error, and so is a file that includes itself.

## Reference: head elements and global attributes {#reference}

Below are the elements that live in the head or around it, then the global attributes, ARIA and data attributes. Every example is checked by the compiler. Persian names work in any file, and the Persian lessons use them.

### `page` _(Persian: `صفحه`)_ {#el-page}

The page block itself. It is not an HTML tag: it stands for the whole document. Directly inside it you can set `title`, `lang`, `dir` and `favicon`, any style property (it styles the page body), and then the elements of the page. The compiler writes the `<head>` for you, with `charset` and `viewport` already in it.

```salam
page:
    title = "Corner Bakery"
    lang = "en"
    background = "#fdf6ec"
    paragraph: content = "Fresh bread every morning." end
end
```

#### `favicon` {#at-page-favicon}

```ref
alt: نماد
accepts: [url]
```

The small icon the browser shows on the tab. It takes the address of an image, such as an `.svg`, `.png` or `.ico` file. It becomes a `<link rel="icon">` in the head. Addresses that could run code, such as `javascript:`, are refused.

```salam
page:
    favicon = "/favicon.svg"
    paragraph: content = "The tab has an icon." end
end
```

### `meta` _(Persian: `متا`; HTML: `<meta>`)_ {#el-meta}

Information about the page that is not shown on it: a description for search engines, the colour of the browser bar, the text that a chat app shows when someone shares your link. It goes in the head by itself, wherever you write it. A `meta` has no children.

```salam
meta: name = "description" content = "Fresh bread every morning." end
```

Only inside: `page` · Void element, it cannot have children

#### `name` {#at-meta-name}

```ref
alt: نام
accepts: [string]
```

The kind of information this tag carries. Common names are `description` (the summary under a search result), `viewport`, `theme-color`, `robots` (tell search engines not to index with `noindex`) and `author`. Always paired with `content`.

```salam
meta: name = "robots" content = "noindex" end
```

#### `content` {#at-meta-content}

```ref
alt: محتوا
accepts: [string]
```

The value of the information named by `name`, `property` or `http_equiv`. It is plain text. For `description`, write one or two sentences of about 150 characters.

```salam
meta: name = "author" content = "Ali Rezaei" end
```

#### `property` {#at-meta-property}

```ref
alt: خاصیت
accepts: [string]
```

Used by the Open Graph protocol, which chat apps and social sites read to make a preview card of your link. The names start with `og:`, such as `og:title`, `og:description` and `og:image`. Use `property` instead of `name` for them.

```salam
meta: property = "og:title" content = "Corner Bakery" end
```

#### `charset` {#at-meta-charset}

```ref
alt: نویسه‌گان
accepts: [charset]
```

Declares the text encoding of the file. The compiler already puts `<meta charset="utf-8">` first in every head, and `utf-8` is the only value you want, so you almost never write this yourself.

```salam
meta: charset = "utf-8" end
```

#### `http_equiv` {#at-meta-http-equiv}

```ref
alt: معادل اچ‌تی‌تی‌پی
accepts: [string]
```

Makes the tag act like an HTTP header. `refresh` reloads or redirects after some seconds, `content-security-policy` limits what the page may load, and `x-ua-compatible` is an old setting. Prefer real server headers when you can.

```salam
meta: http_equiv = "content-security-policy" content = "default-src 'self'" end
```

#### `media` {#at-meta-media}

```ref
alt: رسانه
accepts: [media_query]
```

A media query that says when the tag applies. It is mostly used with `theme-color`, so the browser bar can have one colour for light mode and another for dark mode.

```salam
meta: name = "theme-color" content = "#0f766e" media = "(prefers-color-scheme: light)" end
```

### `head link` _(Persian: `پیوند سر`; HTML: `<link>`)_ {#el-head-link}

Connects the page to another file or address and says what the relation is. Style sheets, icons, fonts to load early, the canonical address of the page and the feed of a blog are all written this way. It is called `head link` to keep it apart from `link`, the clickable anchor that goes in the body. `rel` and `url` are required.

```salam
head link: rel = "stylesheet" url = "/site.css" end
```

Required: `rel`, `url` · Only inside: `page` · Void element, it cannot have children

#### `rel` {#at-head-link-rel}

```ref
alt: رابطه
accepts: [token (list)]
```

The kind of relation, as one word or several separated by spaces. The useful ones are `stylesheet`, `icon`, `canonical` (the one true address of this page), `preload` and `preconnect` (start work early), `alternate`, `manifest` and `mask-icon`.

```salam
head link: rel = "canonical" url = "https://example.com/bakery" end
```

#### `type` {#at-head-link-type}

```ref
alt: نوع
accepts: [mime]
```

The MIME type of the linked file, so the browser can skip what it cannot use. Examples: `text/css`, `image/svg+xml`, `font/woff2`.

```salam
head link: rel = "icon" type = "image/svg+xml" url = "/icon.svg" end
```

#### `crossorigin` {#at-head-link-crossorigin}

```ref
alt: میان‌مبدا
accepts: [enum: crossorigin]
```

How a file from another site is requested. `anonymous` sends no cookies, `use-credentials` sends them. Fonts must always be loaded with `anonymous`, even from your own site, or a preload is wasted.

```salam
head link: rel = "preload" as = "font" type = "font/woff2" url = "/fonts/a.woff2" crossorigin = "anonymous" end
```

#### `sizes` {#at-head-link-sizes}

```ref
alt: اندازه‌ها
accepts: [string]
```

For `rel = "icon"`: the pixel sizes of the icon, such as `32x32` or `180x180`, or `any` for a scalable SVG. Several sizes are separated by spaces.

```salam
head link: rel = "icon" sizes = "32x32" url = "/icon-32.png" end
```

#### `as` {#at-head-link-as}

```ref
alt: به عنوان
accepts: [token]
```

For `rel = "preload"`: what kind of file is being loaded, so the browser can set the right priority. Values: `style`, `script`, `font`, `image`, `fetch`.

```salam
head link: rel = "preload" as = "style" url = "/site.css" end
```

#### `media` {#at-head-link-media}

```ref
alt: رسانه
accepts: [media_query]
```

A media query. The linked file is used only when it matches, which is how a print style sheet or a large-screen style sheet is linked.

```salam
head link: rel = "stylesheet" url = "/print.css" media = "print" end
```

#### `referrer policy` {#at-head-link-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of the current address is sent along when the file is requested. Values: `no-referrer`, `origin`, `same-origin`, `strict-origin-when-cross-origin` (the usual default) and `unsafe-url`.

```salam
head link: rel = "stylesheet" url = "https://cdn.example.com/a.css" referrer policy = "no-referrer" end
```

#### `disabled` {#at-head-link-disabled}

```ref
alt: غیرفعال
accepts: [bool]
```

`true` keeps a style sheet linked but switched off. A script can switch it on later. Style sheets are the only thing that honours it.

```salam
head link: rel = "stylesheet" url = "/dark.css" disabled = true end
```

#### `hreflang` {#at-head-link-hreflang}

```ref
alt: زبان مقصد
accepts: [lang]
```

The language of the linked page. With `rel = "alternate"` it points search engines to the translated version of this page.

```salam
head link: rel = "alternate" hreflang = "fa" url = "/fa/" end
```

#### `fetch priority` {#at-head-link-fetch-priority}

```ref
alt: اولویت دریافت
accepts: [enum: fetch_priority]
```

A hint about how important this download is: `high`, `low` or `auto`. Use `high` sparingly, for the one thing the first screen cannot do without.

```salam
head link: rel = "preload" as = "image" url = "/hero.jpg" fetch priority = "high" end
```

#### `integrity` {#at-head-link-integrity}

```ref
alt: یکپارچگی
accepts: [string]
```

A hash of the expected file, written as `sha384-` and the base64 digest. The browser refuses the file if it does not match, so a changed file on someone else's server cannot run on your page. For files from another origin, add `crossorigin` too.

```salam
head link: rel = "stylesheet" url = "https://cdn.example.com/a.css" integrity = "sha384-oqVuAfXRKap7fdgcCY5uykM6+R9GqQ8K/uxy9rx7HNQlGYl1kPzQho1wx4JwY8wC" crossorigin = "anonymous" end
```

#### `imagesrcset` {#at-head-link-imagesrcset}

```ref
alt: مجموعه منبع تصویر
accepts: [srcset]
```

For preloading a responsive image: the same list of files and widths that the image itself has, such as `a-480.jpg 480w, a-960.jpg 960w`. Used with `as = "image"` and `imagesizes`.

```salam
head link: rel = "preload" as = "image" url = "/a-480.jpg" imagesrcset = "/a-480.jpg 480w, /a-960.jpg 960w" imagesizes = "100vw" end
```

#### `imagesizes` {#at-head-link-imagesizes}

```ref
alt: اندازه‌های تصویر
accepts: [string]
```

How wide the preloaded image will be on the page, as a `sizes` value such as `100vw` or `(max-width: 600px) 100vw, 600px`. It lets the browser pick the right file from `imagesrcset`.

```salam
head link: rel = "preload" as = "image" url = "/a-480.jpg" imagesrcset = "/a-480.jpg 480w, /a-960.jpg 960w" imagesizes = "(max-width: 600px) 100vw, 600px" end
```

#### `blocking` {#at-head-link-blocking}

```ref
alt: مسدودکننده
accepts: [enum: blocking (list)]
```

`render` tells the browser not to draw the page until this file has loaded. Use it only for a style sheet that must not flash.

```salam
head link: rel = "stylesheet" url = "/theme.css" blocking = "render" end
```

#### `color` {#at-head-link-color}

```ref
alt: رنگ
accepts: [color]
```

A colour for `rel = "mask-icon"`, the single-colour Safari pinned-tab icon.

```salam
head link: rel = "mask-icon" url = "/mask.svg" color = "#0f766e" end
```

#### `url` {#at-head-link-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the linked file. It is written as `href` in the HTML. Relative addresses (`/site.css`, `css/site.css`) and full ones both work.

```salam
head link: rel = "stylesheet" url = "css/site.css" end
```

### `base` _(Persian: `پایه نشانی`; HTML: `<base>`)_ {#el-base}

Sets the address that every relative link and file on the page is measured from, and the default target of links. There can be only one, and it changes every relative address after it, so use it with care.

```salam
base: url = "https://example.com/docs/" end
```

Only inside: `page` · Void element, it cannot have children

#### `url` {#at-base-url}

```ref
alt: نشانی
accepts: [url]
```

The base address, written as `href` in the HTML. A link to `intro.html` then goes to `https://example.com/docs/intro.html`.

```salam
base: url = "/docs/" end
```

#### `target` {#at-base-target}

```ref
alt: هدف
accepts: [enum: target]
```

Where links open when they do not say otherwise: `_self` (the same tab, the default), `_blank` (a new tab, also `new`), `_parent` or `_top`.

```salam
base: target = "new" end
```

### `script` _(Persian: `اسکریپت سفارشی`; HTML: `<script>`)_ {#el-script}

A piece of JavaScript, either written in `content` or loaded from a file with `url`. It stays where you write it, so put it after the elements it changes. Most Salam pages do not need it, because variables and event attributes cover the usual work, but it is the way to use a JavaScript library.

```salam
script: content = "document.title = 'Hello'" end
```

#### `crossorigin` {#at-script-crossorigin}

```ref
alt: میان‌مبدا
accepts: [enum: crossorigin]
```

How the file is requested when it comes from another origin: `anonymous` or `use-credentials`. It is needed with `integrity`, and for readable error messages from other origins.

```salam
script: url = "https://cdn.example.com/lib.js" crossorigin = "anonymous" end
```

#### `referrer policy` {#at-script-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of your address is sent when the script is fetched. Same values as on `head link`, such as `no-referrer` or `origin`.

```salam
script: url = "https://cdn.example.com/lib.js" referrer policy = "origin" end
```

#### `fetch priority` {#at-script-fetch-priority}

```ref
alt: اولویت دریافت
accepts: [enum: fetch_priority]
```

A hint about how important this script is: `high`, `low` or `auto`.

```salam
script: url = "/analytics.js" fetch priority = "low" async = true end
```

#### `integrity` {#at-script-integrity}

```ref
alt: یکپارچگی
accepts: [string]
```

The expected hash of the script file, as `sha384-` and a base64 digest. If someone changes the file, the browser refuses to run it. Always use it for scripts from a CDN.

```salam
script: url = "https://cdn.example.com/lib.js" integrity = "sha384-oqVuAfXRKap7fdgcCY5uykM6+R9GqQ8K/uxy9rx7HNQlGYl1kPzQho1wx4JwY8wC" crossorigin = "anonymous" end
```

#### `blocking` {#at-script-blocking}

```ref
alt: مسدودکننده
accepts: [enum: blocking (list)]
```

`render` keeps the page from being drawn until this script has run. Only for a script that must run before the first paint.

```salam
script: blocking = "render" content = "document.documentElement.dataset.theme = 'dark'" end
```

#### `type` {#at-script-type}

```ref
alt: نوع
accepts: [string]
```

`module` makes the script an ES module: it can use `import`, it is in strict mode, and it waits until the page has been read, like `defer`. Without it the script is a classic script that runs the moment the browser meets it. Other values, like `application/json`, make the browser keep the text as data without running it.

```salam
script: type = "module" content = "console.log('module')" end
```

#### `nomodule` {#at-script-nomodule}

```ref
alt: بدون ماژول
accepts: [bool]
```

`true` makes browsers that understand modules skip this script. Pair it with a module version to give an old fallback to old browsers.

```salam
script: nomodule = true url = "/legacy.js" end
```

#### `async` {#at-script-async}

```ref
alt: ناهمگام
accepts: [bool]
```

`true` downloads the file while the page is read and runs it as soon as it arrives, in any order. Good for independent scripts such as statistics. It applies only to scripts with a `url`.

```salam
script: url = "/stats.js" async = true end
```

#### `defer` {#at-script-defer}

```ref
alt: با تاخیر اجرا
accepts: [bool]
```

`true` downloads the file while the page is read and runs it after the whole page has been read, in the order written. Good for scripts that need the elements to exist. It applies only to scripts with a `url`.

```salam
script: url = "/app.js" defer = true end
```

#### `url` {#at-script-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the script file, written as `src` in the HTML. A script has either a `url` or its own `content`, not both.

```salam
script: url = "/js/app.js" defer = true end
```

### `noscript` _(Persian: `بدون اسکریپت`; HTML: `<noscript>`)_ {#el-noscript}

Content that is shown only when scripts are switched off or blocked. Use it for a short message or a plain fallback, so a visitor without JavaScript is not left with a blank area.

```salam
noscript: content = "Turn on JavaScript to use the calculator." end
```

### `template` _(Persian: `قالب`; HTML: `<template>`)_ {#el-template}

A block that the browser reads but does not show. Scripts clone it to make new pieces of the page. With the `shadowrootmode` attribute it turns into a shadow root of its parent, which is a private tree of elements with its own styles. See the shadow DOM section above.

```salam
box:
    template:
        shadowrootmode = "open"
        paragraph: content = "I live in a shadow root" end
    end
end
```

#### `shadowrootmode` {#at-template-shadowrootmode}

```ref
alt: حالت ریشه سایه
accepts: [enum: shadow_root_mode]
```

Turns the template into a shadow root of its parent element. `open` lets scripts reach the root through `element.shadowRoot`, `closed` hides it. Without this attribute a template is only inert storage.

```salam
box:
    template: shadowrootmode = "open" paragraph: content = "Inside" end end
end
```

#### `shadowrootdelegatesfocus` {#at-template-shadowrootdelegatesfocus}

```ref
alt: واگذاری تمرکز ریشه سایه
accepts: [bool]
```

`true` makes a click on the non-focusable parts of the shadow tree, and the `focus()` call on the host, move focus to the first focusable element inside.

```salam
box:
    template: shadowrootmode = "open" shadowrootdelegatesfocus = true button: content = "Inside" end end
end
```

#### `shadowrootclonable` {#at-template-shadowrootclonable}

```ref
alt: ریشه سایه کپی‌پذیر
accepts: [bool]
```

`true` lets the shadow root be copied when the host is copied with `cloneNode`. Without it the copy has no shadow tree.

```salam
box:
    template: shadowrootmode = "open" shadowrootclonable = true paragraph: content = "Copied too" end end
end
```

#### `shadowrootserializable` {#at-template-shadowrootserializable}

```ref
alt: ریشه سایه سریال‌پذیر
accepts: [bool]
```

`true` lets the shadow root be included when the host is turned back into HTML by `getHTML()`.

```salam
box:
    template: shadowrootmode = "open" shadowrootserializable = true paragraph: content = "Saved with the host" end end
end
```

### `slot` _(Persian: `جایگاه`; HTML: `<slot>`)_ {#el-slot}

A hole inside a shadow tree where the host's own children are shown. Whatever you write inside the slot is the fallback, used when nothing is given for it.

```salam
box:
    template:
        shadowrootmode = "open"
        slot: content = "Nothing to show" end
    end
end
```

#### `name` {#at-slot-name}

```ref
alt: نام
accepts: [string]
```

Gives the slot a name. A child of the host with the same name in its own `slot` attribute lands in this slot. A slot without a name takes the children that have no `slot`.

```salam
box:
    template: shadowrootmode = "open" slot: name = "title" end end
    heading: size = 2 slot = "title" content = "Hello" end
end
```

### Global attributes: identity, text and style {#ref-global-identity}

These work on every element. The `include` attribute is explained in [the section on splitting a site](#ga-include).

#### `id` {#ga-id}

```ref
alt: شناسه
accepts: [token]
```

A name for one element, unique in the page. It is what links, labels, `aria controls`, scripts and the address fragment (`page.html#intro`) refer to. The compiler checks IDs written in the same page, so a typo in `for` is a build error.

```salam
paragraph: id = "intro" content = "The first paragraph." end
```

#### `key` {#ga-key}

```ref
alt: کلید
accepts: [string]
```

A name that stays with one row of a list while the rows move, written as `data-key` on the web. Every row of an `each` must have one, built from the loop variable or index (E292). A component that keeps its own variables inside `each` follows its row's key, so inserting, removing or reordering rows moves each row's values and the text typed into it with the row. Unlike `id`, it need only differ between the rows of one list.

```salam
list:
    item: key = "milk" content = "Milk" end
    item: key = "tea" content = "Tea" end
end
```

#### `class` {#ga-class}

```ref
alt: کلاس
accepts: [string]
```

A group name that elements can share. In Salam you rarely need it, because the compiler makes classes for your style properties itself and gives the same class to elements with identical styles. Write one when a script or an outside style sheet needs a hook. Two elements with the same class must have the same style properties, or the build stops with error E136.

```salam
paragraph: class = "lead" color = "teal" content = "A class can be shared." end
```

#### `title` {#ga-title}

```ref
alt: عنوان
accepts: [string]
```

Extra information about the element, shown by most browsers as a tooltip when the mouse rests on it. It is not shown on touchscreens, so never put essential text in it. On the page itself, `title` is the text of the browser tab instead.

```salam
paragraph: title = "Opens at 7, closes at 19" content = "Hover to see the hours." end
```

#### `hidden` {#ga-hidden}

```ref
alt: پنهان
accepts: [bool_enum: hidden_state]
```

`true` hides the element: it takes no space and screen readers skip it. `until-found` (`قابل جستجو`) hides it but lets the browser's find-in-page and a link to its id open it. `false` leaves the attribute out. A `visible` style you set yourself can override `hidden`.

```salam
paragraph: hidden = "until-found" content = "Hidden until the search finds me." end
```

#### `content` {#ga-content}

```ref
alt: محتوا
accepts: [string]
```

The text inside the element. It is always plain text, so `<` and `&` show as they are and never become markup. It must come before the child elements. You can build it with `+` from constants and numbers.

```salam
paragraph: content = "Tom & Jerry, 2 < 3" end
```

#### `repeat` {#ga-repeat}

```ref
alt: تکرار
accepts: [uint]
```

Writes the element several times, one after another, from one line. The number must be known when the page is built (a number or a constant). It is handy for sketches and for lists whose items are all alike.

```salam
list:
    item: repeat = 3 content = "A row" end
end
```

### Global attributes: focus, editing and dragging {#ref-global-focus}

#### `tabindex` {#ga-tabindex}

```ref
alt: ترتیب جهش
accepts: [int]
```

Where the element sits in the Tab key order. `0` adds a normally unfocusable element to the natural order, `-1` lets a script focus it but keeps it out of the Tab order, and a positive number jumps the queue, which you should avoid. Buttons, links and inputs are focusable already.

```salam
box: tabindex = 0 content = "Press Tab to reach me." end
```

#### `accesskey` {#ga-accesskey}

```ref
alt: کلید دسترسی
accepts: [token (list)]
```

A key that jumps to or presses the element, used together with a modifier that depends on the browser and system (often `Alt` or `Alt+Shift`). One character, or several to try in order. Use it rarely, since it can clash with keys of the browser and of screen readers.

```salam
button: accesskey = "s" content = "Save (Alt+S)" end
```

#### `autofocus` {#ga-autofocus}

```ref
alt: تمرکز خودکار
accepts: [bool]
```

`true` puts the cursor in this element when the page opens. One per page. Use it on the field the visitor will almost certainly use first, such as a search box, and not on a long page where it would scroll the page away from the top.

```salam
input: type = "search" autofocus = true end
```

#### `contenteditable` {#ga-contenteditable}

```ref
alt: ویرایش‌پذیر
accepts: [enum: content_editable]
```

Lets the visitor edit the element's content directly, like a small text editor. Values: `true`, `false` and `plaintext-only` (no bold or pasted formatting). Read what they typed with `ui.ById("note").Text()` from an `input` handler.

```salam
box: contenteditable = "plaintext-only" content = "Edit this text" end
```

#### `draggable` {#ga-draggable}

```ref
alt: کشیدنی
accepts: [enum: true_false]
```

`true` lets the visitor pick the element up with the mouse and drag it; `false` stops images and links, which are draggable by default, from being dragged. The drag events say what happens next (see the lesson on drag events).

```salam
box: draggable = true content = "Drag me" end
```

#### `inert` {#ga-inert}

```ref
alt: بی‌اثر
accepts: [bool]
```

`true` makes the element and everything in it dead: it cannot be clicked, focused or found, and screen readers skip it. Use it for the part of a page that sits behind an open dialog.

```salam
box: inert = true content = "Nobody can click or focus anything in here" button: content = "Dead button" end end
```

#### `popover` {#ga-popover}

```ref
alt: واشو
accepts: [enum: popover]
```

Turns the element into a popover: hidden until something opens it, then drawn on top of everything else. `auto` closes it when the visitor clicks outside or presses Escape, and closes other auto popovers. `manual` stays until you close it. A button with `popover target` opens it, with no script.

```salam
button: popover target = "tip" content = "Open the tip" end
box: id = "tip" popover = "auto" content = "A tip on top of the page." end
```

### Global attributes: language and text input {#ref-global-text}

#### `dir` {#ga-dir}

```ref
alt: جهت
accepts: [dir]
```

The direction of the text inside the element: `ltr` (`left to right`), or `rtl` (`right to left`). Set it on a piece of text whose direction differs from the page, such as an Arabic quote in an English page. On the page itself the same attribute sets the direction of everything.

```salam
paragraph: dir = "right to left" content = "Text that runs from the right." end
```

#### `lang` {#ga-lang}

```ref
alt: زبان
accepts: [lang]
```

The language of the text inside the element, with the same values as on the page: `en`, `fa` or `ar`. Screen readers pick the right voice from it, browsers pick the right hyphenation and quotation marks, and a translation tool knows what to translate.

```salam
paragraph: lang = "ar" dir = "rtl" content = "مرحبا بالعالم" end
```

#### `translatable` {#ga-translatable}

```ref
alt: ترجمه‌پذیر
accepts: [enum: yes_no]
```

`no` asks automatic translators, such as the one built into a browser, to leave the text alone. Use it for brand names, code and anything that must stay as written. `yes` is the default.

```salam
span: translatable = "no" content = "Salam" end
```

#### `spellcheck` {#ga-spellcheck}

```ref
alt: غلط‌یاب
accepts: [enum: true_false]
```

`true` asks the browser to underline misspelled words while the visitor types in the element. `false` turns it off, for codes, names and passwords. It matters only for editable elements.

```salam
input: type = "textarea" spellcheck = true content = "Teh quick brown fox" end
```

#### `inputmode` {#ga-inputmode}

```ref
alt: حالت ورود
accepts: [enum: input_mode]
```

Chooses which on-screen keyboard a phone shows while typing in an editable element: `numeric`, `decimal`, `tel`, `email`, `url`, `search`, `text` or `none` (no keyboard at all). It only changes the keyboard, not what is accepted.

```salam
input: type = "text" inputmode = "numeric" end
```

#### `enterkeyhint` {#ga-enterkeyhint}

```ref
alt: راهنمای کلید ورود
accepts: [enum: enter_key_hint]
```

Changes the label or icon on the Enter key of a phone's on-screen keyboard: `enter`, `done`, `go`, `next`, `previous`, `search` or `send`. It does not change what the key does.

```salam
input: type = "text" enterkeyhint = "search" end
```

#### `autocapitalize` {#ga-autocapitalize}

```ref
alt: حروف بزرگ خودکار
accepts: [enum: autocapitalize]
```

Which letters a phone keyboard capitalises by itself as the visitor types: `none` or `off`, `sentences`, `words` or `characters`. Use `words` for names and `none` for email addresses and codes.

```salam
input: type = "textarea" autocapitalize = "words" content = "ali rezaei" end
```

#### `autocorrect` {#ga-autocorrect}

```ref
alt: تصحیح خودکار
accepts: [enum: on_off]
```

`on` or `off`: lets a phone keyboard correct what the visitor types (mostly Safari). Turn it off for codes, usernames and anything that is not an ordinary word.

```salam
input: type = "textarea" autocorrect = "off" content = "x_user_42" end
```

#### `writingsuggestions` {#ga-writingsuggestions}

```ref
alt: پیشنهاد نوشتن
accepts: [enum: true_false]
```

`false` asks the browser not to offer its own writing help, such as predictive or AI suggestions, in this editable element. `true` allows it.

```salam
input: type = "textarea" writingsuggestions = "false" content = "A private note" end
```

### Global attributes: microdata {#ref-global-micro}

Microdata marks up facts about a thing, so search engines can show them in rich results.

#### `itemscope` {#ga-itemscope}

```ref
alt: دامنه مورد
accepts: [bool]
```

Starts a microdata item: a group of facts about one thing, such as a person, a recipe or a product. The properties inside it are marked with `itemprop`. Search engines read them to build rich results.

```salam
box:
    item scope = true
    item type = "https://schema.org/Person"
    span: item prop = "name" content = "Ali Rezaei" end
end
```

#### `itemtype` {#ga-itemtype}

```ref
alt: نوع مورد
accepts: [absolute_url (list)]
```

The kind of thing the microdata item describes, as the full address of a vocabulary type, almost always from `https://schema.org/`, such as `https://schema.org/Recipe`. It goes on the same element as `itemscope`.

```salam
box: item scope = true item type = "https://schema.org/Recipe" span: item prop = "name" content = "Barbari bread" end end
```

#### `itemprop` {#ga-itemprop}

```ref
alt: ویژگی مورد
accepts: [token (list)]
```

Names one fact of the microdata item, such as `name`, `telephone` or `image`. The text of the element is the value, and for a link, image or `time` the matching attribute is used.

```salam
box: item scope = true item type = "https://schema.org/Person" span: item prop = "telephone" content = "021-5550123" end end
```

#### `itemid` {#ga-itemid}

```ref
alt: شناسه مورد
accepts: [url]
```

A global name for the item, an address that stands for exactly this thing, so that other data can refer to it.

```salam
box: item scope = true item type = "https://schema.org/Person" item id = "https://example.com/people/ali" span: item prop = "name" content = "Ali Rezaei" end end
```

#### `itemref` {#ga-itemref}

```ref
alt: ارجاع مورد
accepts: [idref (list)]
```

Lets the item use properties that sit elsewhere in the page, outside its element. It holds the IDs of those elements. The compiler checks that each id exists.

```salam
box: item scope = true item type = "https://schema.org/Person" item ref = "phone" end
span: id = "phone" item prop = "telephone" content = "021-5550123" end
```

### Global attributes: shadow trees and scripting {#ref-global-shadow}

#### `slot` {#ga-slot}

```ref
alt: جایگاه
accepts: [token]
```

Puts this element into the named slot of its parent's shadow tree. Without it, the element goes into the unnamed slot. Not to be confused with the `slot` element that makes the hole.

```salam
box:
    template: shadowrootmode = "open" slot: name = "note" end end
    span: slot = "note" content = "Shown in the note slot" end
end
```

#### `part` {#ga-part}

```ref
alt: بخش سایه
accepts: [token (list)]
```

Names a piece inside a shadow tree so that style rules from the page outside can reach it with `::part(name)`. It is the controlled door through the shadow boundary.

```salam
box:
    template: shadowrootmode = "open" button: part = "action" content = "Buy" end end
end
```

#### `exportparts` {#ga-exportparts}

```ref
alt: صادرات بخش
accepts: [string]
```

On a host inside another shadow tree: passes on the `part` names of its own shadow tree, so that the outermost page can style them too. Several names are separated by commas.

```salam
box: exportparts = "action, label" content = "A host that passes its parts on" end
```

#### `is` {#ga-is}

```ref
alt: عنصر سفارشی
accepts: [token]
```

The name of a customised built-in element, defined from JavaScript with `customElements.define("fancy-note", ..., {extends: "p"})`. The element stays a normal `p` and gains the new behaviour. It does nothing until such a definition has been loaded.

```salam
paragraph: is = "fancy-note" content = "A customised paragraph" end
```

#### `nonce` {#ga-nonce}

```ref
alt: نانس
accepts: [token]
```

A one-time secret that the server puts in both the page's content security policy and in each allowed inline `script`. It lets those pass while other inline code is blocked. It must be new on every response, so a fixed value written in the source protects nothing.

```salam
script: nonce = "r4nd0m" content = "console.log('allowed')" end
```

### ARIA attributes {#ref-aria}

The `role` attribute comes first, then the ARIA attributes that Salam knows by name. All others follow the general pattern in the last row.

#### `role` {#ga-role}

```ref
alt: نقش
accepts: [token]
```

Tells assistive technology what the element is, when no native element says it. Examples: `alert`, `status`, `dialog`, `tablist`, `progressbar`. The first rule of ARIA is to use a native element when one exists: a `button` needs no `role`.

```salam
box: role = "status" content = "Saved." end
```

#### `aria label` {#aria-aria-label}

```ref
alt: برچسب دسترسی‌پذیری
accepts: [string]
```

A name for an element that has no visible text, read aloud by screen readers. Typical for a button that holds only an icon. When the element already has visible text, you do not need it.

```salam
button: aria label = "Close the dialog" content = "X" end
```

#### `aria hidden` {#aria-aria-hidden}

```ref
alt: پنهان از دسترسی‌پذیری
accepts: [string]
```

`true` hides the element from screen readers while it stays visible. Use it for decoration, such as an icon next to a word that already says the same. Never on something that can be focused.

```salam
span: aria hidden = "true" content = "(decoration)" end
```

#### `aria expanded` {#aria-aria-expanded}

```ref
alt: باز شده دسترسی‌پذیری
accepts: [string]
```

`true` or `false`: tells whether the thing this button controls is open or closed. A script must change it every time the state changes. Browsers do not do it for you.

```salam
button: aria expanded = "false" aria controls = "menu" content = "Menu" end
list: id = "menu" hidden = true item: content = "Home" end end
```

#### `aria controls` {#aria-aria-controls}

```ref
alt: کنترل‌کننده دسترسی‌پذیری
accepts: [idref (list)]
```

The id of the element this one controls, such as the panel a tab button opens. It helps assistive technology jump between them. It must be the id of an element in the same page.

```salam
button: aria controls = "panel" aria expanded = "true" content = "Details" end
box: id = "panel" content = "The details." end
```

#### `aria pressed` {#aria-aria-pressed}

```ref
alt: فشرده‌شده دسترسی‌پذیری
accepts: [string]
```

For a button that switches something on and off, like a bold button in an editor: `true` when it is on, `false` when off, `mixed` when partly on. The label stays the same, so the screen reader says "Bold, toggle button, pressed".

```salam
button: aria pressed = "true" content = "Bold" end
```

#### `aria valuenow` {#aria-aria-valuenow}

```ref
alt: مقدار کنونی دسترسی‌پذیری
accepts: [number]
```

The current value of a range widget made from plain elements, such as a slider or a progress bar, as a number. It is used with `aria valuemin`, `aria valuemax` and a `role`. The native `progress`, `meter` and range `input` already have it.

```salam
box: role = "progressbar" aria valuenow = 40 aria valuemin = 0 aria valuemax = 100 content = "40%" end
```

#### `aria valuemin` {#aria-aria-valuemin}

```ref
alt: کمینه مقدار دسترسی‌پذیری
accepts: [number]
```

The smallest value of the range, as a number.

```salam
box: role = "slider" tabindex = 0 aria valuemin = 0 aria valuemax = 10 aria valuenow = 3 content = "3 of 10" end
```

#### `aria valuemax` {#aria-aria-valuemax}

```ref
alt: بیشینه مقدار دسترسی‌پذیری
accepts: [number]
```

The largest value of the range, as a number.

```salam
box: role = "progressbar" aria valuemin = 0 aria valuemax = 200 aria valuenow = 50 content = "50 of 200" end
```

#### `aria haspopup` {#aria-aria-haspopup}

```ref
alt: دارای واشو دسترسی‌پذیری
accepts: [string]
```

Warns that activating the element opens a popup, and says what kind: `menu`, `listbox`, `tree`, `grid`, `dialog` or `true` (a menu).

```salam
button: aria haspopup = "menu" content = "Actions" end
```

#### `aria orientation` {#aria-aria-orientation}

```ref
alt: جهت دسترسی‌پذیری
accepts: [string]
```

Says whether a widget such as a toolbar, slider or tab list lies `horizontal` or `vertical`, so screen readers know which arrow keys are expected.

```salam
box: role = "toolbar" aria orientation = "vertical" button: content = "Cut" end button: content = "Copy" end end
```

#### `aria` {#aria-aria}

```ref
alt: دسترسی‌پذیری
accepts: [string]
```

The general pattern. Every other ARIA attribute is written the same way: the word `aria`, a space, then the name, such as `aria live`, `aria describedby`, `aria current`, `aria disabled`, `aria required` or `aria labelledby`. The compiler writes `aria-live` and so on. Values are strings.

```salam
box: aria live = "polite" content = "3 new messages" end
```

### Data attributes {#ref-data}

#### `data mode` {#data-data-mode}

```ref
alt: داده حالت
accepts: [string]
```

A data attribute named `mode`, written as `data-mode`. Pages often use it to keep the current mode, such as `light` or `dark`, where both CSS and scripts can read it.

```salam
box: data mode = "dark" content = "Dark mode on" end
```

#### `data lang` {#data-data-lang}

```ref
alt: داده زبان
accepts: [string]
```

A data attribute named `lang`, written as `data-lang`. It is not the same as the real `lang` attribute: it only carries a value for your own scripts and styles.

```salam
box: data lang = "fa" content = "Version: Persian" end
```

#### `data view` {#data-data-view}

```ref
alt: داده نما
accepts: [string]
```

A data attribute named `view`, written as `data-view`, for example the layout a list is shown in, `grid` or `list`.

```salam
box: data view = "grid" content = "Shown as a grid" end
```

#### `data only` {#data-data-only}

```ref
alt: داده فقط
accepts: [string]
```

A data attribute named `only`, written as `data-only`, often used as a filter flag, such as `data-only` with the value `free` on a button that shows only the free items.

```salam
button: data only = "free" content = "Free only" end
```

#### `data id` {#data-data-id}

```ref
alt: داده شناسه
accepts: [string]
```

A data attribute named `id`, written as `data-id`. It is the usual way to tie a row in the page to a record, such as a product number. Unlike the real `id`, it need not be unique.

```salam
list:
    item: data id = "1042" content = "Barbari bread" end
end
```

#### `data` {#data-data}

```ref
alt: داده
accepts: [string]
```

The general pattern: the word `data`, a space, then any name. Several words become one name with hyphens, so `data user id` is written `data-user-id`. The value can be a variable. In CSS it can be matched with `[data-user-id='7']`. Write the name in English letters if a script has to read it.

```salam
box: data user id = "7" data role = "admin" content = "Ali" end
```

## Try it yourself {#practice}

- Add a `description` and an Open Graph `og:title` to one of your pages, then open the page and find both tags in its source.
- Change the aria example so that the button also toggles `aria pressed`. What does a screen reader announce, and which of the two attributes fits a menu button better?
- Make a component `Card` with a title and a `content: end` slot, use it three times with `repeat` and then move it to its own file with `include`.
- Put a second element with the class `card` and a different colour on the page, and read the error. Then fix it in two ways.
