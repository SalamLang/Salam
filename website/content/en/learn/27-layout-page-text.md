---
title: Pages and text
part: Web pages
summary: The shape of a page, headings, paragraphs, line breaks and every text level element: emphasis, quotes, code, edits, dates, abbreviations and mixed direction text
seo_title: HTML text elements in Salam: headings, paragraphs, emphasis and quotes | Lesson 25
description: Writing the text of a web page in Salam's page language: the page block and its settings, headings, paragraphs, line breaks, bold, strong, italic, emphasis, mark, code, keyboard, quotes, block quotes, preformatted text, time, edits, abbreviations, ruby and bidirectional text, with every element, attribute and an example for each.
keywords:
lead: Most of a web page is text, and HTML has an element for every kind of text: a heading, a paragraph, a quotation, a piece of code, a date. In Salam you write them with plain readable names and the compiler turns them into the HTML tags. This lesson shows each one with an example you can run.
---

## The shape of a page {#shape}

A `page:` block holds everything on the page. Before the first element you can set things that belong to the page itself: `title` is the text on the browser tab, `lang` and `dir` say which language and which direction the text has, and `background`, `color` and the other style properties at that level paint the whole page. Everything else is an element. An element opens with its name and a colon and closes with `end`, and what goes between is attributes and child elements, written as `name = value` with no commas.

The text of an element is its `content` attribute. It is always plain text: a `<` or an `&` in it is shown as it is and never becomes markup, so text that comes from a user can never break the page. Put several words in one string, or build a string with `+` from constants and numbers.

{{example.web-text-article}}

The preview above is the real page the compiler built. The `global` line is a style rule for the whole page, and you will meet it again in the style lessons; here it only gives the page a readable font and a comfortable width.

## Headings {#headings}

Headings give a page its outline. `heading` takes a `size` from 1 to 6, and `h1` to `h6` are the same thing under their HTML names. Use a single level 1 for the title of the page and then go down one level at a time: a level 3 belongs under a level 2, not directly under a level 1. Browsers draw the levels in decreasing sizes, but choose the level for its meaning and change the size with CSS. When a heading has a subtitle, wrap both in a `heading group` as the example above does.

## Paragraphs, breaks and rules {#paragraphs}

`paragraph` is a block of text, and browsers leave space above and below it. Inside a paragraph, `break` starts a new line, which is right for an address or a poem and wrong as a way to add space, because empty space is a job for CSS. `line` draws a horizontal rule between two topics, and `word break` marks where a long word may be cut if it does not fit.

A paragraph can hold child elements next to its own `content`. The `content` text always comes first, and the children follow in the order you write them. So a sentence with a bold word in the middle is written as the first part in `content`, then the bold element, then a `span` with the rest. The `span` is a neutral container: it adds no meaning and no look of its own, which makes it the element for styling a few words.

## Emphasis and inline text {#inline}

Inline elements live inside a line of text. Several of them look alike in the browser and differ in meaning, and the meaning is what screen readers and search engines use. `strong` is important text and `bold` is only bold type. `emphasis` is stress, the word you say louder, and `italic` is a different voice, such as a foreign word. `mark` highlights what is relevant right now, `strikethrough` shows what is no longer true, and `small` is for small print. `subscript` and `superscript` raise and lower text for formulas. `code`, `keyboard`, `sample` and `variable` are the four ways to write about computers.

{{example.web-text-inline}}

> [!NOTE]
> Pick the element for what the text _is_, not for how it looks. Looks change in CSS in one place, but the meaning stays with the text, and a reader that cannot see your page, such as a screen reader, depends on it.

## Quotations, code and preformatted text {#quotes}

`quote` is a short quotation inside a sentence and browsers add the quotation marks. `block quote` is a longer quotation set apart from the text. Both can take a `cite` attribute with the address of the source, and `cite` as an element names a work such as a book or a film. For a listing where every space and line break matters, use `preformatted`: it shows its text in a monospace font and keeps the layout exactly. Write a line break inside the string as `\n`.

{{example.web-text-quote}}

## Edits, dates and abbreviations {#edits}

`deleted` and `inserted` show what was taken out and what was put in, and both accept a `datetime` and a `cite`. `time` holds a date or a time in words for people and in a fixed format in its `datetime` for programs, and `data` does the same for any other value. An `abbreviation` keeps its full form in `title`, and `definition` marks the word that a sentence defines.

{{example.web-text-edits}}

## Mixed directions and ruby {#direction}

A page in English often contains a Persian name, and a Persian page often contains an English one. Browsers decide the order of such text by a standard algorithm that usually works, but a name at the edge of a sentence can still pull the punctuation to the wrong side. Wrap a piece of text of unknown direction in `isolate` and it is laid out on its own, without affecting its neighbours. `direction override` is the blunt tool: it forces one direction whatever the characters say. `ruby` places a small annotation, usually a pronunciation, above the base text.

{{example.web-text-direction}}

## Reference: every text element {#reference}

Each element below is shown with a short example. Wherever an element has attributes of its own they are listed under it, and the attributes that every element has are in [the lesson on the head and global attributes](/learn/layout/page/head/). The examples are checked by the compiler, so you can paste any of them inside a `page:` block. Persian names work in any file, and the Persian lessons use them.

### `heading` _(Persian: `سرتیتر`; HTML: `<h1>`)_ {#el-heading}

A heading. The `size` attribute chooses the level, from 1 (the largest and most important) to 6. Search engines and screen readers build the outline of your page from its headings, so use one level 1 per page and do not skip levels.

```salam
heading: size = 2 content = "Our story" end
```

#### `size` {#at-heading-size}

```ref
alt: اندازه
accepts: [int]
```

The heading level as a whole number from 1 to 6. Without it the heading is level 1, and a number outside the range is cut to the nearest level, so 7 gives a level 6.

```salam
heading: size = 3 content = "Opening hours" end
```

### `h1` _(HTML: `<h1>`)_ {#el-h1}

A level 1 heading written with its HTML name. `heading` with `size = 1` produces exactly the same tag.

```salam
h1: content = "Welcome" end
```

### `h2` _(HTML: `<h2>`)_ {#el-h2}

A level 2 heading, used for the main sections under the page title.

```salam
h2: content = "Features" end
```

### `h3` _(HTML: `<h3>`)_ {#el-h3}

A level 3 heading, used for subsections of a level 2 section.

```salam
h3: content = "Speed" end
```

### `h4` _(HTML: `<h4>`)_ {#el-h4}

A level 4 heading.

```salam
h4: content = "Benchmarks" end
```

### `h5` _(HTML: `<h5>`)_ {#el-h5}

A level 5 heading.

```salam
h5: content = "Method" end
```

### `h6` _(HTML: `<h6>`)_ {#el-h6}

A level 6 heading, the smallest of the six.

```salam
h6: content = "Footnote" end
```

### `heading group` _(Persian: `گروه سرتیتر`; HTML: `<hgroup>`)_ {#el-heading-group}

Groups a heading with its subtitle or tagline so they count as one heading in the outline.

```salam
heading group:
    h1: content = "Salam" end
    paragraph: content = "A language for the web and beyond" end
end
```

### `paragraph` _(Persian: `پاراگراف`; HTML: `<p>`)_ {#el-paragraph}

A paragraph of text. It is the element you will use most. Browsers put space above and below it.

```salam
paragraph: content = "Salam compiles to fast native code." end
```

### `span` _(Persian: `تکه`; HTML: `<span>`)_ {#el-span}

A neutral inline container with no meaning of its own. Use it to style or script a few words inside a line of text.

```salam
paragraph:
    content = "The total is "
    span: content = "42" color = "crimson" end
end
```

### `break` _(Persian: `شکست`; HTML: `<br>`)_ {#el-break}

A line break inside a paragraph. It is a void element, so it takes no content. Use it for poems and addresses, not to add vertical space.

```salam
paragraph:
    content = "First line"
    break: end
    span: content = "Second line" end
end
```

Void element, it cannot have children

### `line` _(Persian: `خط`; HTML: `<hr>`)_ {#el-line}

A thematic break, drawn as a horizontal rule. It marks a change of topic between paragraphs.

```salam
line: end
```

Void element, it cannot have children

### `word break` _(Persian: `شکست واژه`; HTML: `<wbr>`)_ {#el-word-break}

Marks a place where the browser may break a very long word if it needs to. It is invisible otherwise.

```salam
paragraph:
    content = "super"
    word break: end
    span: content = "cali" end
    word break: end
    span: content = "fragilistic" end
end
```

Void element, it cannot have children

### `bold` _(Persian: `پررنگ`; HTML: `<b>`)_ {#el-bold}

Draws attention to text with bold type without saying it is important, such as a product name in a review.

```salam
paragraph:
    content = "Try the "
    bold: content = "Pro" end
    span: content = " plan." end
end
```

### `strong` _(Persian: `قوی`; HTML: `<strong>`)_ {#el-strong}

Text of strong importance. Browsers show it in bold and screen readers may stress it.

```salam
paragraph:
    strong: content = "Warning:" end
    span: content = " this cannot be undone." end
end
```

### `italic` _(Persian: `کج`; HTML: `<i>`)_ {#el-italic}

Text set apart from its surroundings in tone or voice, such as a technical term or a thought. Browsers show it in italics.

```salam
paragraph:
    content = "The word "
    italic: content = "salam" end
    span: content = " means peace." end
end
```

### `emphasis` _(Persian: `تاکید`; HTML: `<em>`)_ {#el-emphasis}

Stress emphasis, the word you would say louder. Browsers show it in italics and screen readers stress it.

```salam
paragraph:
    content = "I said "
    emphasis: content = "never" end
    span: content = "." end
end
```

### `underline` _(Persian: `زیرخط`; HTML: `<u>`)_ {#el-underline}

Text with an unarticulated annotation, such as a misspelling mark. Do not use it for links, because readers expect underlined text to be clickable.

```salam
paragraph:
    content = "Check the "
    underline: content = "speling" end
    span: content = " here." end
end
```

### `strikethrough` _(Persian: `خط خورده`; HTML: `<s>`)_ {#el-strikethrough}

Text that is no longer accurate or relevant, drawn with a line through it, such as an old price.

```salam
paragraph:
    strikethrough: content = "$20" end
    span: content = " $15 today" end
end
```

### `small` _(Persian: `ریز`; HTML: `<small>`)_ {#el-small}

Side comments and small print, such as copyright lines and legal notes. Browsers show it one size smaller.

```salam
small: content = "Prices include VAT." end
```

### `mark` _(Persian: `برجسته`; HTML: `<mark>`)_ {#el-mark}

Highlights text because it is relevant right now, like a search match. Browsers paint it with a yellow background.

```salam
paragraph:
    content = "Results for "
    mark: content = "salam" end
    span: content = ": 12 pages" end
end
```

### `subscript` _(Persian: `زیرنویس`; HTML: `<sub>`)_ {#el-subscript}

Text set lower than the line, as in chemical formulas.

```salam
paragraph:
    content = "H"
    subscript: content = "2" end
    span: content = "O" end
end
```

### `superscript` _(Persian: `بالانویس`; HTML: `<sup>`)_ {#el-superscript}

Text set higher than the line, as in exponents and footnote marks.

```salam
paragraph:
    content = "E = mc"
    superscript: content = "2" end
end
```

### `code` _(Persian: `کد`; HTML: `<code>`)_ {#el-code}

A short piece of computer code inside text. Browsers use a monospace font.

```salam
paragraph:
    content = "Call "
    code: content = "println" end
    span: content = " to print." end
end
```

### `keyboard` _(Persian: `صفحه کلید`; HTML: `<kbd>`)_ {#el-keyboard}

Text the user types, usually a key or a shortcut.

```salam
paragraph:
    content = "Press "
    keyboard: content = "Ctrl + S" end
    span: content = " to save." end
end
```

### `sample` _(Persian: `نمونه خروجی`; HTML: `<samp>`)_ {#el-sample}

Sample output from a program, shown in a monospace font.

```salam
paragraph:
    content = "The program printed "
    sample: content = "Hello, World" end
end
```

### `variable` _(Persian: `متغیر`; HTML: `<var>`)_ {#el-variable}

The name of a variable in a formula or in programming text. Browsers show it in italics.

```salam
paragraph:
    content = "The area is "
    variable: content = "w" end
    span: content = " times " end
    variable: content = "h" end
end
```

### `abbreviation` _(Persian: `کوته‌نوشت`; HTML: `<abbr>`)_ {#el-abbreviation}

An abbreviation or acronym. Put the full form in `title` so it shows when the pointer rests on it.

```salam
abbreviation: title = "HyperText Markup Language" content = "HTML" end
```

### `definition` _(Persian: `تعریف`; HTML: `<dfn>`)_ {#el-definition}

The term being defined in a sentence that defines it.

```salam
paragraph:
    definition: content = "Salam" end
    span: content = " is a compiled language with a built in page language." end
end
```

### `cite` _(Persian: `نام اثر`; HTML: `<cite>`)_ {#el-cite}

The title of a creative work, such as a book, a film or a paper. It is not for the name of a person.

```salam
paragraph:
    content = "I loved "
    cite: content = "The Little Prince" end
    span: content = "." end
end
```

### `quote` _(Persian: `نقل قول`; HTML: `<q>`)_ {#el-quote}

A short quotation that stays inside a paragraph. Browsers put quotation marks around it.

```salam
paragraph:
    content = "She said "
    quote: content = "see you soon" end
    span: content = " and left." end
end
```

#### `cite` {#at-quote-cite}

```ref
alt: منبع نقل
accepts: [url]
```

The address of the page the quotation comes from. It is not shown, but tools can read it.

```salam
quote: cite = "https://example.com/talk" content = "less is more" end
```

### `block quote` _(Persian: `نقل قول بلند`; HTML: `<blockquote>`)_ {#el-block-quote}

A longer quotation set apart from the text around it, usually indented.

```salam
block quote:
    content = "Simplicity is the ultimate sophistication."
end
```

#### `cite` {#at-block-quote-cite}

```ref
alt: منبع نقل
accepts: [url]
```

The address of the source of the quotation.

```salam
block quote: cite = "https://example.com/essay" content = "Make it simple." end
```

### `preformatted` _(Persian: `پیش‌قالب`; HTML: `<pre>`)_ {#el-preformatted}

Text that keeps its spaces and line breaks exactly, shown in a monospace font. It is the right choice for code listings and ASCII art.

```salam
preformatted: content = "line one\n    line two" end
```

### `time` _(Persian: `زمان`; HTML: `<time>`)_ {#el-time}

A date or a time. The readable text can be anything, and `datetime` gives the exact value for programs.

```salam
time: datetime = "2026-10-26" content = "26 October 2026" end
```

#### `datetime` {#at-time-datetime}

```ref
alt: زمان دقیق
accepts: [datetime]
```

The machine readable date or time, such as `2026-10-26` or `2026-10-26T09:30`.

```salam
time: datetime = "2026-10-26T09:30" content = "9:30 in the morning" end
```

### `data` _(Persian: `داده`; HTML: `<data>`)_ {#el-data}

Links readable text to a value a program can use, such as a product number. `value` is required.

```salam
data: value = "4021" content = "Green tea" end
```

Required: `value`

#### `value` {#at-data-value}

```ref
alt: مقدار
accepts: [string]
```

The machine readable value. It is required.

```salam
data: value = "7" content = "seven" end
```

### `deleted` _(Persian: `حذف شده`; HTML: `<del>`)_ {#el-deleted}

Text that was removed from a document. Browsers draw it with a line through it.

```salam
paragraph:
    content = "Meet at "
    deleted: content = "5 pm" end
    inserted: content = "6 pm" end
end
```

#### `cite` {#at-deleted-cite}

```ref
alt: منبع نقل
accepts: [url]
```

The address of a page that explains why the text was removed.

```salam
deleted: cite = "https://example.com/changes" content = "old text" end
```

#### `datetime` {#at-deleted-datetime}

```ref
alt: زمان دقیق
accepts: [datetime]
```

When the text was removed, as a date or a date and time.

```salam
deleted: datetime = "2026-10-26" content = "old text" end
```

### `inserted` _(Persian: `افزوده`; HTML: `<ins>`)_ {#el-inserted}

Text that was added to a document. Browsers underline it.

```salam
inserted: content = "New in this version" end
```

#### `cite` {#at-inserted-cite}

```ref
alt: منبع نقل
accepts: [url]
```

The address of a page that explains why the text was added.

```salam
inserted: cite = "https://example.com/changes" content = "new text" end
```

#### `datetime` {#at-inserted-datetime}

```ref
alt: زمان دقیق
accepts: [datetime]
```

When the text was added, as a date or a date and time.

```salam
inserted: datetime = "2026-10-26T09:30" content = "new text" end
```

### `ruby` _(Persian: `آوانما`; HTML: `<ruby>`)_ {#el-ruby}

Annotation for East Asian and other scripts, a small pronunciation guide shown above or beside the base text. It holds the base text plus `ruby text` elements.

```salam
ruby:
    content = "漢"
    ruby text: content = "han" end
end
```

### `ruby text` _(Persian: `متن آوانما`; HTML: `<rt>`)_ {#el-ruby-text}

The small annotation text of a `ruby`.

```salam
ruby:
    content = "東京"
    ruby text: content = "Tōkyō" end
end
```

Only inside: `ruby`

### `ruby parenthesis` _(Persian: `پرانتز آوانما`; HTML: `<rp>`)_ {#el-ruby-parenthesis}

Parentheses shown only by browsers that cannot draw ruby, so the annotation still reads as `漢(han)`.

```salam
ruby:
    content = "漢"
    ruby parenthesis: content = "(" end
    ruby text: content = "han" end
    ruby parenthesis: content = ")" end
end
```

Only inside: `ruby`

### `isolate` _(Persian: `جداساز جهت`; HTML: `<bdi>`)_ {#el-isolate}

Isolates a piece of text from the direction of the text around it. It is the safe way to put a name of unknown direction, such as a username, inside a sentence.

```salam
paragraph:
    content = "User "
    isolate: content = "محمد" end
    span: content = " left a comment." end
end
```

### `direction override` _(Persian: `جهت اجباری`; HTML: `<bdo>`)_ {#el-direction-override}

Forces the direction of its text, ignoring what the characters say. `dir` is required.

```salam
direction override: dir = "rtl" content = "abc 123" end
```

Required: `dir`

## Try it yourself {#practice}

- Write a recipe page with a level 1 title, an ordered list of steps and a `time` for the cooking time.
- Take the article above and add a `block quote` with a `cite` and a `mark` on the sentence you want people to notice.
- Change a `strong` to a `bold` and a `bold` to a `strong`. Does the page look different? What would a screen reader do?
