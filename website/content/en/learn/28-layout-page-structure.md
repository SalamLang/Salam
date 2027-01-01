---
title: Page structure and lists
part: Web pages
summary: Landmarks such as header, nav, main and footer, then lists, definition lists, details, dialogs, figures and addresses, and how to build a whole blog page from them
seo_title: HTML page structure in Salam: landmarks, lists, details and dialog | Salam course
description: How to give a web page a structure that people and screen readers can follow in Salam's page language: box and span, header, nav, main, section, article, aside, footer, search, ordered and unordered lists, definition lists, details, dialog, figure and address, with every element, attribute and an example for each.
keywords:
lead: A page that only uses boxes looks fine in a browser and is a maze for everyone who cannot see it. This lesson shows the elements that name the parts of a page, the elements for lists, and the ones for things that open and close, and it ends with a complete blog page built from them.
---

## Boxes and landmarks {#landmarks}

`box` and `span` are the generic containers. A `box` is a block, it starts on a new line and takes the full width. A `span` sits inside a line of text. Neither one says anything about its content, so they are the right tools when the only reason for the container is styling.

When a part of the page has a job, there is an element that names it. `header` holds the introduction, `nav` a group of navigation links, `main` the content the page is about, `aside` something related but separate, and `footer` the closing part. `section` is a themed group of content that usually starts with a heading, `article` is a piece that makes sense alone, such as a post or a comment, and `search` wraps the controls for searching. Browsers draw all of them like a plain box. The difference is for the people who cannot see the page: a screen reader lists these parts as _landmarks_ and lets its user jump to the main content or to the navigation in one key press. Search engines read the outline in the same way.

{{example.web-structure-landmarks}}

The example puts a `header` and a `nav` above, then a `main` with two sections and an `aside` next to it, then a `footer`. The `id` on each section is what the links `#soil` and `#water` point to: a link that starts with `#` scrolls to the element with that id. The `layout = "row"` and `gap` lines are style properties, and the layout and style lessons explain them.

> [!NOTE]
> A page can have only one `main`, and it cannot sit inside an `article`. The compiler reports an error for a second one (E120). It also refuses a `header` or a `footer` inside another `header` or `footer`, and an `address` inside an `address`. A `header` or `footer` inside an `article` or a `section` is fine: it then belongs to that part and not to the whole page. When a page has two `nav` elements, tell them apart with `aria label`, for example `aria label = "Main"`, so that a screen reader can announce which one it is on.

## Lists {#lists}

`list` is a bullet list. `ordered list` is a numbered one, for steps and rankings where the order matters. Only `item` elements can sit directly inside a list, and an `item` holds the text of the entry in its `content`. To nest a list, put it inside an `item`, after the `content`, as the example does under Olives. Browsers use a different marker for each level.

{{example.web-structure-lists}}

An ordered list has three attributes. `reversed` counts down, so a list of three items is numbered 3, 2, 1. `start` is the number of the first item, and it can be zero or negative. `type` chooses the kind of marker: `1`, `a`, `A`, `i` or `I`. On a single `item`, `value` sets that item's number and the items after it carry on from there, which is why the last chapter above is IX. A bullet list ignores all of these. The marker can also be changed with the CSS property `list style type`, for example `persian` for Persian digits.

`menu` is a list of commands, for example the buttons of a toolbar. It holds `item` elements like `list` does. Do not use it for the links of a site: that is a `nav` with a `list` inside.

## Description lists {#definitions}

A `description list` is for name and value pairs: a glossary, the details of a product, the facts in a profile. A `term` is the name, and the `description` after it is the value. One term can have several descriptions, as the Footer entry in the first list shows, and several terms can share one description. Wrap each group in a `box` when you want to style a group as a unit, or to keep the groups visibly apart, as in the second list.

{{example.web-structure-definitions}}

You always write `term` and `description`. The compiler tells the two situations apart by the parent: directly inside the list they are the plain elements, and inside a `box` that sits directly inside a list they are the variants called `term in box` and `description in box`. They produce the same tags. Outside a description list neither is allowed, and the compiler says so.

## Details and summary {#disclosure}

`details` is a block the reader can open and close, with no script at all. Its first child must be a `summary`, and the compiler refuses it anywhere else. The summary is the line that is always visible and acts as the button. Everything after the summary is hidden until the block is opened. With `open = true` a block starts open. Give several blocks the same `name` and they become an exclusive group: opening one closes the others, which is exactly an accordion. A block without a name stays independent.

{{example.web-structure-details}}

In the example the first two blocks share the name `faq`, and the third has no name. Click them to see the difference. The `global` lines at the top only style the boxes and the pointer. They use plain tag names as selectors.

## Dialog {#dialog}

`dialog` is a box that floats above the page, for a message or a question. It has two ways of appearing. With `open = true` it is shown at once, with no dimming of the page behind it. With a variable, `open = asking`, it is a _modal_: it dims the page, keeps the keyboard focus inside and closes on the Esc key. Set the variable to `true` to open it and to `false` to close it. When the reader closes it, the variable becomes `false` by itself. The attribute `closedby` says what else may close it: `closerequest` (the Esc key and the device's close gesture), `any` (Esc or a click outside) or `none` (only your own code).

{{example.web-structure-dialog}}

The variable `saved` belongs to the page, and the text of the paragraph is another one. No element has to be looked up: the button changes a variable and the page follows. A later lesson is about state, and the same lines also work in native apps.

## Figures and addresses {#figures}

`figure` wraps something that belongs with the text but can stand on its own: a picture, a chart, a listing. The `figure caption` inside it names the figure, and a screen reader connects the two. The image gets its own text description in the `alt` attribute, and the next lesson explains why that is a different thing from the caption. `address` is for contact details of the author of the nearest article or of the whole page, not for any postal address you happen to mention. Browsers set it in italic, and the example turns that off with `italic = false`.

{{example.web-structure-figure}}

## A whole page {#blog}

Here is a blog post that uses most of the elements above. The page `header` holds the name of the site and a `search` with its form. A `nav` follows. The `main` holds one `article`, which has a `header` of its own with the title and the date in a `time` element, and two `section` parts that each start with a level 2 heading. An `aside` next to it lists related reading, and the page `footer` holds the `address`. Read the code from the outside in, and notice that every element has a reason to be there.

{{example.web-structure-blog}}

## Reference: structure and list elements {#reference}

Every element of this lesson is below, with its attributes and a short example. The examples are checked by the compiler, so you can paste any of them inside a `page:` block. The attributes that every element has, such as `id` and `title`, are in [the lesson on the head and global attributes](/learn/layout/page/head/).

### Containers and landmarks {#ref-landmarks}

### `box` _(Persian: `جعبه`; HTML: `<div>`)_ {#el-box}

A generic block container (HTML `div`). It starts on a new line and takes the full width. It has no meaning of its own, so use it only to group things for layout or style when no other element fits.

```salam
box: padding = 12 background = "#f1f5f9" radius = 8
    paragraph: content = "Two paragraphs share one box." end
    paragraph: content = "The box gives them a background." end
end
```

### `section` _(Persian: `بخش`; HTML: `<section>`)_ {#el-section}

A themed group of content, almost always with a heading at its start. A page can have many sections; give each a heading so the outline makes sense.

```salam
section:
    heading: size = 2 content = "Watering" end
    paragraph: content = "Water early in the morning." end
end
```

### `article` _(Persian: `مقاله`; HTML: `<article>`)_ {#el-article}

A self-contained piece that would make sense if it were copied somewhere else: a blog post, a news story, a product card, a comment. Articles can be nested, for example comments inside a post.

```salam
article:
    heading: size = 2 content = "Mulch matters" end
    paragraph: content = "A layer of straw keeps the soil damp." end
end
```

### `aside` _(Persian: `کناری`; HTML: `<aside>`)_ {#el-aside}

Content that is related to the main content but could be removed without breaking it: a sidebar, a note, a pull quote. Screen readers announce it as a complementary landmark.

```salam
aside: padding = 12 background = "#fef9c3" radius = 8
    strong: content = "Tip" end
    paragraph: content = "Water the roots, not the leaves." end
end
```

### `header` _(Persian: `سرصفحه`; HTML: `<header>`)_ {#el-header}

The introduction of the page or of a section: a title, a logo, a menu. Directly in the page it is the banner landmark. Inside an `article` or `section` it introduces only that part. It cannot be placed inside another `header` or `footer`.

```salam
header: background = "#0f766e" color = "white" padding = 12
    heading: size = 1 content = "Garden Notes" margin = 0 end
end
```

### `footer` _(Persian: `پاورقی`; HTML: `<footer>`)_ {#el-footer}

The closing part of the page or of a section: author, copyright, related links. Directly in the page it is the content information landmark. It cannot be placed inside a `header` or another `footer`.

```salam
footer: padding = 12 border top = 1px, "solid", "#cbd5e1" color = "#475569"
    small: content = "Written by hand in Salam." end
end
```

### `nav` _(Persian: `ناوبری`; HTML: `<nav>`)_ {#el-nav}

A group of links for moving around the site or the page. Not every group of links is navigation, only the main ones. When a page has several, tell them apart with `aria label`.

```salam
nav: aria label = "Main" layout = "row" gap = 16
    link: url = "#" content = "Home" end
    link: url = "#" content = "Archive" end
end
```

### `main` _(Persian: `اصلی`; HTML: `<main>`)_ {#el-main}

The content the page exists for. A page can have only one, and it cannot be inside an `article`, `aside`, `header`, `footer` or `nav`. A screen reader can jump straight to it.

```salam
main: max width = 600
    heading: size = 1 content = "Why mulch matters" end
    paragraph: content = "The page content goes here." end
end
```

### `search` _(Persian: `جستجو`; HTML: `<search>`)_ {#el-search}

Wraps the controls used to search the page or the site. It is a landmark of its own, so a screen reader can jump to the search box. Put a form inside it.

```salam
search:
    form: input: type = "search" placeholder = "Search" aria label = "Search the blog" end end
end
```

### `address` _(Persian: `آدرس`; HTML: `<address>`)_ {#el-address}

Contact information for the author of the nearest `article` or of the whole page. It is not for every postal address in a text. Browsers show it in italic; `italic = false` turns that off. It cannot contain another `address`.

```salam
address: italic = false
    content = "Garden Notes"
    break: end
    link: url = "mailto:hello@example.com" content = "hello@example.com" end
end
```

### Lists {#ref-lists}

### `list` _(Persian: `فهرست`; HTML: `<ul>`)_ {#el-list}

A bullet list (HTML `ul`). Use it when the order of the entries does not matter. Only `item` elements can be its direct children.

```salam
list:
    item: content = "Bread" end
    item: content = "Olives" end
    item: content = "Tea" end
end
```

### `ordered list` _(Persian: `فهرست شماره‌دار`; HTML: `<ol>`)_ {#el-ordered-list}

A numbered list (HTML `ol`) for steps and rankings, where the order matters. Its attributes change the counting and the look of the numbers.

```salam
ordered list:
    item: content = "Mix the dough" end
    item: content = "Let it rise" end
    item: content = "Bake" end
end
```

#### `reversed` {#at-ordered-list-reversed}

```ref
alt: معکوس
accepts: [bool]
```

A boolean. With `true` the list counts down, so three items are numbered 3, 2, 1. The items stay in the order you wrote them.

```salam
ordered list: reversed = true
    item: content = "Third place" end
    item: content = "Second place" end
    item: content = "Winner" end
end
```

#### `start` {#at-ordered-list-start}

```ref
alt: شروع
accepts: [int]
```

A whole number, the number of the first item. It may be zero or negative. The default is 1 (or the last number when the list is reversed).

```salam
ordered list: start = 5
    item: content = "Fifth" end
    item: content = "Sixth" end
end
```

#### `type` {#at-ordered-list-type}

```ref
alt: نوع
accepts: [enum: ol_type]
```

The kind of marker: `1` for numbers (the default), `a` or `A` for letters, `i` or `I` for Roman numerals in lower or upper case.

```salam
ordered list: type = "A"
    item: content = "Apples" end
    item: content = "Pears" end
end
```

### `item` _(Persian: `مورد`; HTML: `<li>`)_ {#el-item}

One entry of a `list`, an `ordered list` or a `menu` (HTML `li`). Its text goes in `content`; a nested list goes after it.

```salam
list:
    item:
        content = "Olives"
        list:
            item: content = "Green" end
            item: content = "Black" end
        end
    end
end
```

Only inside: `list`, `ordered list`, `menu`

#### `value` {#at-item-value}

```ref
alt: مقدار
accepts: [int]
```

A whole number. In an ordered list it sets the number of this item, and the items after it continue from there. In a bullet list it has no effect.

```salam
ordered list:
    item: content = "One" end
    item: value = 10 content = "Ten" end
    item: content = "Eleven" end
end
```

### `menu` _(Persian: `منو`; HTML: `<menu>`)_ {#el-menu}

A list of commands, such as the buttons of a toolbar (HTML `menu`). It holds `item` elements like a `list`. Site navigation is a `nav` with a `list`, not a `menu`.

```salam
menu:
    item: button: content = "Cut" end end
    item: button: content = "Copy" end end
    item: button: content = "Paste" end end
end
```

### Description lists {#ref-definitions}

### `description list` _(Persian: `فهرست تعریف`; HTML: `<dl>`)_ {#el-description-list}

A list of name and value groups (HTML `dl`): a glossary, the facts about a product. Its children are `term` and `description` elements, or `box` elements that each wrap one group.

```salam
description list:
    term: content = "Salam" end
    description: content = "A programming language." end
    term: content = "Page" end
    description: content = "What the browser shows." end
end
```

### `term` _(Persian: `واژه`; HTML: `<dt>`)_ {#el-term}

The name part of a group (HTML `dt`). It may be followed by one or more `description` elements. It is allowed directly inside a `description list`, and inside a `box` there.

```salam
description list:
    term: content = "Colour" end
    description: content = "Teal" end
end
```

Only inside: `description list`

### `description` _(Persian: `شرح`; HTML: `<dd>`)_ {#el-description}

The value part of a group (HTML `dd`). A term can have several descriptions. It is allowed directly inside a `description list`, and inside a `box` there.

```salam
description list:
    term: content = "Sizes" end
    description: content = "Small" end
    description: content = "Large" end
end
```

Only inside: `description list`

### `term in box` _(Persian: `واژه`; HTML: `<dt>`)_ {#el-term-in-box}

The same tag as `term`, used when the name sits inside a `box` that wraps one group of a `description list`. You write `term`; the compiler picks this variant from the parent. It is refused anywhere else.

```salam
description list:
    box:
        term: content = "Kind" end
        description: content = "Language" end
    end
end
```

### `description in box` _(Persian: `شرح`; HTML: `<dd>`)_ {#el-description-in-box}

The same tag as `description`, used inside a `box` that wraps one group of a `description list`. You write `description`; the compiler picks this variant from the parent.

```salam
description list:
    box:
        term: content = "Born" end
        description: content = "2018" end
        description: content = "Tehran" end
    end
end
```

### Details, dialog and figures {#ref-widgets}

### `details` _(Persian: `جزئیات`; HTML: `<details>`)_ {#el-details}

A block the reader can open and close without any script. Its first child must be a `summary`, and the rest is hidden until the block is open.

```salam
details:
    summary: content = "More about mulch" end
    paragraph: content = "Straw, bark or leaves all work." end
end
```

#### `name` {#at-details-name}

```ref
alt: نام
accepts: [string]
```

A string that makes `details` blocks with the same name an exclusive group: opening one closes the others. Blocks without a name do not affect each other.

```salam
details: name = "tips"
    summary: content = "Spring" end
    paragraph: content = "Sow seeds." end
end
details: name = "tips"
    summary: content = "Autumn" end
    paragraph: content = "Plant bulbs." end
end
```

#### `open` {#at-details-open}

```ref
alt: باز
accepts: [bool]
```

A boolean. With `true` the block is open when the page loads. The reader can still close it. With a variable, the two follow each other.

```salam
details: open = true
    summary: content = "Read this first" end
    paragraph: content = "It starts open." end
end
```

### `summary` _(Persian: `خلاصه`; HTML: `<summary>`)_ {#el-summary}

The always visible line of a `details` block; it works as the button that opens and closes it. It must be the first child of `details`.

```salam
details:
    summary: content = "Shipping" font weight = "bold" end
    paragraph: content = "Orders leave on Monday." end
end
```

Only inside: `details`

### `dialog` _(Persian: `پنجره گفتگو`; HTML: `<dialog>`)_ {#el-dialog}

A box that floats above the page, for a message or a question. With `open = true` it is shown at once. To show it as a modal give it a variable, `open = asking`, and set the variable.

```salam
dialog: open = true padding = 16 radius = 8
    paragraph: content = "Shown without a script." end
end
```

#### `open` {#at-dialog-open}

```ref
alt: باز
accepts: [bool]
```

A boolean. With `true` the dialog is visible when the page loads, as a normal, non-modal box with no dimmed backdrop. With a variable it is a modal that opens and closes with the variable, and closing it makes the variable false.

```salam
dialog: open = true
    paragraph: content = "I am open." end
end
```

#### `closedby` {#at-dialog-closedby}

```ref
alt: بستن با
accepts: [enum: closed_by]
```

What may close a modal dialog besides your own code: `closerequest` (the Esc key and the device's close gesture), `any` (a close request or a click outside the dialog) or `none` (only code).

```salam
dialog: closedby = "any"
    paragraph: content = "Click outside to close." end
end
```

### `figure` _(Persian: `شکل`; HTML: `<figure>`)_ {#el-figure}

Content that goes with the text but can stand on its own: an image, a chart, a code listing. It may hold one `figure caption`.

```salam
figure:
    preformatted: content = "1 + 1 = 2" end
    figure caption: content = "Listing 1. A sum." end
end
```

### `figure caption` _(Persian: `زیرنویس شکل`; HTML: `<figcaption>`)_ {#el-figure-caption}

The caption of a `figure` (HTML `figcaption`). A figure can have only one.

```salam
figure:
    paragraph: content = "A chart would be here." end
    figure caption: content = "Figure 2. Rain per month." font size = 0.9rem end
end
```

Only inside: `figure`

## Try it yourself {#practice}

- Write the landmarks of your own home page: a `header` with a title, a `nav` with three links, a `main` with two sections and a `footer`. Then add a second `main` and read the error.
- Make a recipe: an `ordered list` of steps and, in a `description list`, the ingredients with their amounts. Make the steps start from 0.
- Build a page with a question and answer for each of three topics using `details`. Give them one `name`, then remove the name from one of them and see what changes.
- Add a button to the blog page that opens a `dialog` asking the reader to subscribe, and let a click outside close it.
