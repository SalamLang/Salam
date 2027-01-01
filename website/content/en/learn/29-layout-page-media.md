---
title: Links, images and media
part: Web pages
summary: Links and anchors, images with alt text and responsive sources, image maps, audio and video with subtitles, frames, embeds, canvas, SVG and math
seo_title: HTML links, images, audio, video, iframe and canvas in Salam | Salam course
description: How to add links, images, picture and srcset, image maps, audio, video and subtitle tracks, iframes, embed and object, canvas, SVG and MathML to a web page in Salam's page language, with every element, every attribute and a working example for each.
keywords:
lead: A page is more than text: it links to other pages, shows pictures, plays sound and video and draws shapes. This lesson covers the elements for all of that, and the attributes that make them fast, accessible and safe.
---

## Links {#links}

A `link` takes the reader somewhere. Its `url` is required and its `content` is the text the reader clicks. The address can point to another site, to a file next to your page, or to a place on the same page: a `url` that starts with `#` scrolls to the element whose `id` is the rest of it. Two more kinds are worth knowing. `mailto:` opens the mail program with a new message, and `tel:` offers to call the number on a phone.

{{example.web-media-links}}

The attributes in the example each do one job. `target` says where the page opens: `new` is a new tab (the HTML word is `_blank`, and both work), `same` is the current tab, and `parent` and `top` matter only inside frames. `rel` describes the relationship to the target. With `noopener` the new tab cannot reach back to your page, which matters for a link to a site you do not control, and `nofollow` asks search engines not to count the link. `download` makes the browser save the file instead of showing it, and its value is the suggested filename. `type` is the kind of file you expect and `hreflang` the language of the target page. Both are hints. `ping` lists addresses that are told when someone follows the link, and `referrer policy` controls how much of your address the target site is given.

> [!NOTE]
> Write link text that makes sense on its own, such as "the house rules", and not "click here": screen readers can read out a list of all the links on a page. A link cannot contain another link or a button, and the compiler reports an error (E116) if you try. It also refuses addresses like `javascript:` that would run code (E018).

## Images {#images}

`image` shows a picture. The `url` is required. The text description is the `alt` attribute, and `content` sets the same attribute, so you can write whichever reads better. The description is what a screen reader says and what the browser shows when the file cannot be loaded. Describe what the picture tells, not what it is: "A red kite over green hills", not "image". If the picture is only decoration, give it an empty description, `alt = ""`, and screen readers will skip it. When you give neither, the compiler writes the empty one for you.

{{example.web-media-image}}

Always set `width` and `height` to the real size of the file. The browser then reserves the space before the picture arrives, and the text below does not jump when it does. `loading = "lazy"` tells the browser to fetch the picture only when the reader scrolls near it, which saves data for pictures far down the page. Leave the first picture on the page at the default, `eager`. `decoding` chooses whether decoding may happen off to the side (`async`) and `fetch priority` lets you mark the most important picture as `high`.

The long text in `url` is a data address: the whole picture written as text, so the example needs no extra file. The compiler accepts data addresses for images, audio, video and fonts and refuses the rest. In your own pages you will usually write a filename or an address instead.

## One picture, many sizes {#responsive}

A phone and a large monitor do not need the same file. `srcset` lists several versions of the picture, and the browser picks one. There are two ways to describe them. With density descriptors, as in the example, each file is marked `1x`, `2x` and so on, and the browser chooses by the pixel density of the screen. With width descriptors, `photo-480.jpg 480w, photo-960.jpg 960w`, each file is marked with its real width, and `sizes` tells the browser how wide the picture will be drawn, for example `sizes = "(max-width: 600px) 100vw, 600px"`. The `url` stays as the fallback for browsers that do not know `srcset`.

{{example.web-media-srcset}}

The files in this example do not exist, so the browser draws nothing. It still decides which one it would load, and the function named after `error =` runs when that file cannot be loaded. To see which file it asked for, open the Network tab of the browser's developer tools and load the page again. On a screen with twice the pixels you find the second name there.

When the versions are not the same picture, for example a wide crop for a desktop and a tall one for a phone, use `picture`. Inside it, each `source` has a `media` condition and a `srcset`, and the browser takes the first source whose condition is true. The last child is always a normal `image`: it is the fallback and it carries the description. A `source` can also have a `type`, such as `image/webp`, so that browsers that do not know the format skip it.

{{example.web-media-picture}}

## Clickable image maps {#maps}

An image map makes parts of one picture into separate links. The `image` names the map with `use map = "#shapes"`, and an `image map` with `name = "shapes"` holds one `area` per hotspot. An `area` has a `shape`: `rect` with the coordinates `left,top,right,bottom`, `circle` with `center-x,center-y,radius`, `poly` with the corners as `x1,y1,x2,y2` and so on, or `default` for everything not covered. The coordinates are in pixels of the picture as it is drawn. An `area` is a link, so it also takes `url`, `target`, `rel`, `download`, `ping` and `referrer policy`, and it needs `alt`, the text for people who cannot click the picture.

{{example.web-media-map}}

In the example each area also has a `click` handler that writes into the paragraph. The older `ismap` attribute is different: on an image inside a link it makes the browser send the clicked coordinates to the server, which then decides what to do.

## Audio and video {#media}

`audio` and `video` play sound and moving pictures without any plug-in. Add `controls` or the reader gets no way to start them. Give the file with `url` or, better, with one or more `source` children, each with its `type`. The browser takes the first one it can play, so list the best format first. The `content` text is shown only by a browser that cannot play the element at all.

{{example.web-media-audio}}

`preload` says how much to fetch before the reader presses play: `none`, `metadata` (only the duration and size) or `auto`. `loop` starts again at the end, and `muted` starts silent. `autoplay` starts at once, but browsers usually refuse it for sound, so it works reliably only together with `muted`. A `video` also has `width` and `height`, a `poster` picture shown until it plays, and `plays inline`, which stops phones from forcing it to full screen.

{{example.web-media-video}}

The `track` element adds text to a video or an audio file from a WebVTT file. Its `kind` is `subtitles` (a translation), `captions` (speech and sounds, for the deaf), `descriptions`, `chapters` or `metadata`. `srclang` is the language of the text, `label` is the name in the menu, and `default` turns it on at the start. The file in the example does not exist. Real pages need captions for anything that is spoken.

## Frames and embedded objects {#frames}

`web view` shows another page inside yours. The page can be an address in `url` or a short document written in `srcdoc`. Give it a `title` so screen readers can announce it, and a `width` and `height`. Use `loading = "lazy"` for frames far down the page.

{{example.web-media-iframe}}

A frame can bring a stranger's code into your page, so lock it down with `sandbox`. An empty `sandbox = ""` removes every permission: no scripts, no forms, no popups. You then give back only what the frame needs, by listing words such as `allow-scripts` or `allow-forms`, separated by spaces. Never combine `allow-scripts` with `allow-same-origin` for a page you do not trust. `allow` is a separate list for browser features, such as `"fullscreen; camera"`, and `allow fullscreen` permits the full screen button. `name` gives the frame a name for scripts, and `referrer policy` works as for links.

`embed` and `object` place an external resource, such as a PDF, into the page. Both take a `url`, a `type` and a size. `embed` has no content. `object` shows its `content` when the browser cannot display the file, which is the place for a download link, and its `form` and `name` attributes connect it to a form. For a PDF, a plain `link` is often the better choice.

## Canvas, SVG and math {#drawing}

`canvas` is a blank rectangle you draw on with code. Set its size with the `width` and `height` attributes, which are the number of pixels of the drawing surface. A size set with CSS only stretches those pixels, and the drawing turns blurry. The drawing itself is a function in the attribute `draw`. It gets a `ui.Painter`, the drawing tool: `FillStyle` sets the color and `FillRect` paints a rectangle from its left, top, width and height. The example stamps a square where you click. `e.local_x` and `e.local_y` are the click position inside the canvas, and the click handler adds them to the list `spots`. Whenever a variable that `draw` reads changes, the canvas is cleared and `draw` runs again, so it paints one square for every item of the list. The Clear button only empties the list.

{{example.web-media-canvas}}

Text inside the canvas element, if you add some, is shown only when the browser cannot draw, and screen readers cannot see into the drawing. Put any information the drawing carries into the page as text as well.

`svg` draws with shapes that stay sharp at every size. The `content` of an `svg` is the markup of its shapes, written as it is, and it is not escaped, so use it only for markup you wrote yourself. `view box` is the coordinate system inside, four numbers `min-x min-y width height`, and `width` and `height` are the size on the page. The drawing scales to fit. `xmlns` is only needed when the SVG is a file of its own. `math` works the same way for mathematics, with MathML in its `content`: `mi` for a name, `mo` for an operator, `mn` for a number, `mfrac` for a fraction and `msup` for a power.

{{example.web-media-svg}}

## Reference: links, images and media {#reference}

Every element of this lesson is below, with its attributes and a short example. The examples are checked by the compiler, so you can paste any of them inside a `page:` block. Files such as `photo.jpg` in the examples are only names, you need your own files to see them. The attributes that every element has, such as `id` and `title`, are in [the lesson on the head and global attributes](/learn/layout/page/head/).

### Links {#ref-links}

### `link` _(Persian: `پیوند`; HTML: `<a>`)_ {#el-link}

A link (HTML `a`). The required `url` is where it goes and the `content` is the text to click. It can hold text, an image or other inline content, but not another link or a button.

```salam
link: url = "/guide" content = "Read the guide" end
```

Required: `url`

#### `type` {#at-link-type}

```ref
alt: نوع
accepts: [mime]
```

A hint about the kind of file at the address, as a MIME type such as `application/pdf`. The browser may use it before it has fetched the file. It does not change what the file is.

```salam
link: url = "notes.pdf" type = "application/pdf" content = "Notes (PDF)" end
```

#### `download` {#at-link-download}

```ref
alt: دانلود
accepts: [string]
```

Makes the browser save the target instead of opening it. The value is the filename to suggest; an empty value keeps the original name. It works for files from your own site.

```salam
link: url = "report.pdf" download = "report-2026.pdf" content = "Save the report" end
```

#### `rel` {#at-link-rel}

```ref
alt: رابطه
accepts: [token (list)]
```

A space separated list of words that describe how the target relates to this page, such as `noopener` (the new page cannot control this one), `noreferrer`, `nofollow` (search engines should not count the link) or `external`.

```salam
link: url = "https://example.org" target = "new" rel = "noopener nofollow" content = "A site we do not vouch for" end
```

#### `referrer policy` {#at-link-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of this page's address is sent to the target: `no-referrer` (nothing), `same-origin`, `origin` (only the site), `strict-origin-when-cross-origin` and others. Use `no-referrer` when the address of your page is private.

```salam
link: url = "https://example.com" referrer policy = "no-referrer" content = "Leave quietly" end
```

#### `ping` {#at-link-ping}

```ref
alt: پینگ
accepts: [url (list)]
```

A space separated list of addresses that the browser notifies when the link is followed. It is used for click counting. Some browsers ignore it.

```salam
link: url = "/offer" ping = "https://example.com/count" content = "See the offer" end
```

#### `hreflang` {#at-link-hreflang}

```ref
alt: زبان مقصد
accepts: [lang]
```

The language of the target page, as a language code such as `fa` or `en`. It is a hint for browsers and search engines.

```salam
link: url = "/fa/" hreflang = "fa" content = "Persian version" end
```

#### `url` {#at-link-url}

```ref
alt: نشانی
accepts: [url]
```

The address the link goes to, required. It can be a full address (`https://...`), a filename next to the page, a place on this page (`#id`), `mailto:` or `tel:`. Addresses that run code, such as `javascript:`, are refused.

```salam
link: url = "#prices" content = "Jump to the prices" end
```

#### `target` {#at-link-target}

```ref
alt: هدف
accepts: [enum: target]
```

Where the page opens: `new` (or `_blank`) for a new tab, `same` (`_self`) for the current one, `parent` and `top` for the enclosing frame or the whole window.

```salam
link: url = "https://example.com" target = "new" content = "Open in a new tab" end
```

### Images and maps {#ref-images}

### `image` _(Persian: `تصویر`; HTML: `<img>`)_ {#el-image}

A picture (HTML `img`). The `url` is required. It has no children. Give it a description in `alt` or `content`, and its `width` and `height`.

```salam
image: url = "photo.jpg" content = "The garden gate in spring" width = 320 height = 200 end
```

Required: `url` · Void element, it cannot have children

#### `width` {#at-image-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the picture. A bare number means pixels. Set it, with `height`, to the real size of the file so the browser can reserve the space before the picture loads.

```salam
image: url = "photo.jpg" alt = "Gate" width = 240 height = 150 end
```

#### `height` {#at-image-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the picture, in pixels when it is a bare number. Together with `width` it lets the browser keep the picture's shape while it loads.

```salam
image: url = "photo.jpg" alt = "Gate" width = 240 height = 150 end
```

#### `srcset` {#at-image-srcset}

```ref
alt: مجموعه منبع
accepts: [srcset]
```

A list of picture files for the browser to choose from, separated by commas. Each item is an address followed by `1x`, `2x` (screen density) or `480w`, `960w` (file width in pixels).

```salam
image: url = "photo-480.jpg" alt = "Gate" srcset = "photo-480.jpg 480w, photo-960.jpg 960w" sizes = "480px" end
```

#### `sizes` {#at-image-sizes}

```ref
alt: اندازه‌ها
accepts: [string]
```

How wide the picture will be drawn, so the browser can pick from a `srcset` that uses `w` descriptors. A list of conditions with widths, ending with a default, for example `(max-width: 600px) 100vw, 600px`.

```salam
image: url = "photo-480.jpg" alt = "Gate" srcset = "photo-480.jpg 480w, photo-960.jpg 960w" sizes = "(max-width: 600px) 100vw, 600px" end
```

#### `crossorigin` {#at-image-crossorigin}

```ref
alt: میان‌مبدا
accepts: [enum: crossorigin]
```

Whether the request for a picture from another site carries credentials: `anonymous` (none) or `use-credentials`. It is needed when a script reads the pixels of a picture from another site.

```salam
image: url = "https://cdn.example.com/map.png" alt = "Map" crossorigin = "anonymous" end
```

#### `referrer policy` {#at-image-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of this page's address is sent when the picture is requested. The words are the same as for a link: `no-referrer`, `origin`, `same-origin` and so on.

```salam
image: url = "https://img.example.com/a.png" alt = "Ad" referrer policy = "no-referrer" end
```

#### `loading` {#at-image-loading}

```ref
alt: بارگذاری
accepts: [enum: loading]
```

When to fetch the picture: `eager` at once (the default) or `lazy` only when the reader scrolls close to it. Use `lazy` for pictures below the first screen.

```salam
image: url = "footer-photo.jpg" alt = "The team" width = 320 height = 180 loading = "lazy" end
```

#### `decoding` {#at-image-decoding}

```ref
alt: رمزگشایی
accepts: [enum: decoding]
```

Whether the browser may decode the picture off to the side: `async` (yes, so the page is not held up), `sync` (decode together with the rest) or `auto` (the browser decides, the default).

```salam
image: url = "big.jpg" alt = "A large panorama" width = 640 height = 200 decoding = "async" end
```

#### `fetch priority` {#at-image-fetch-priority}

```ref
alt: اولویت دریافت
accepts: [enum: fetch_priority]
```

A hint about how urgent the picture is: `high`, `low` or `auto`. Mark the main picture of the page `high`.

```salam
image: url = "hero.jpg" alt = "The harbour at dawn" width = 640 height = 260 fetch priority = "high" end
```

#### `use map` {#at-image-use-map}

```ref
alt: نقشه
accepts: [string]
```

Connects the picture to an `image map`. The value is a `#` followed by the `name` of the map.

```salam
image: url = "plan.png" alt = "Floor plan" use map = "#rooms" end
image map: name = "rooms"
    area: shape = "rect" coords = "0,0,50,50" alt = "Kitchen" url = "#kitchen" end
end
```

#### `ismap` {#at-image-ismap}

```ref
alt: نقشه سمت سرور
accepts: [bool]
```

A boolean. On an image inside a `link`, it makes the browser add the click position to the address, so a server can decide what the click meant. Rarely needed today.

```salam
link: url = "/where"
    image: url = "map.png" alt = "Map" ismap = true end
end
```

#### `url` {#at-image-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the picture file, required. It can be a filename, a full address or a data address for small pictures.

```salam
image: url = "images/kite.png" alt = "A red kite" end
```

#### `alt` {#at-image-alt}

```ref
alt: جایگزین
accepts: [string]
```

The text description of the picture. Screen readers read it, and the browser shows it if the file cannot be loaded. Use an empty value (`alt = ""`) for a picture that is only decoration.

```salam
image: url = "chart.png" alt = "Rainfall by month, highest in March" end
```

#### `content` {#at-image-content}

```ref
alt: محتوا
accepts: [string]
```

Another way to write `alt`: the text you give as `content` becomes the description. Use whichever reads better; do not give both.

```salam
image: url = "logo.png" content = "Salam logo" end
```

### `picture` _(Persian: `عکس`; HTML: `<picture>`)_ {#el-picture}

A container that lets the browser choose between several versions of a picture. It holds `source` elements and ends with the normal `image`, which is the fallback and carries the description.

```salam
picture:
    source: media = "(min-width: 700px)" srcset = "wide.jpg" end
    image: url = "narrow.jpg" alt = "The harbour" end
end
```

### `source` _(Persian: `منبع`; HTML: `<source>`)_ {#el-source}

One candidate file for a `picture`, an `audio` or a `video`. The browser uses the first one whose conditions it meets and whose `type` it understands. It has no content.

```salam
video: controls = true
    source: url = "intro.webm" type = "video/webm" end
    source: url = "intro.mp4" type = "video/mp4" end
end
```

Only inside: `picture`, `video`, `audio` · Void element, it cannot have children

#### `width` {#at-source-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the picture file of this candidate, in pixels. It helps the browser keep the right shape before the file arrives.

```salam
picture:
    source: srcset = "wide.jpg" media = "(min-width: 700px)" width = 1200 height = 600 end
    image: url = "narrow.jpg" alt = "The harbour" end
end
```

#### `height` {#at-source-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the picture file of this candidate, in pixels. Give it together with `width`.

```salam
picture:
    source: srcset = "square.jpg" media = "(max-width: 400px)" width = 400 height = 400 end
    image: url = "wide.jpg" alt = "The harbour" end
end
```

#### `url` {#at-source-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the audio or video file. Inside a `picture` use `srcset` instead.

```salam
audio: controls = true
    source: url = "song.mp3" type = "audio/mpeg" end
end
```

#### `srcset` {#at-source-srcset}

```ref
alt: مجموعه منبع
accepts: [srcset]
```

The picture files of this candidate inside a `picture`, written like the `srcset` of an image.

```salam
picture:
    source: srcset = "photo.avif 1x, photo-2x.avif 2x" type = "image/avif" end
    image: url = "photo.jpg" alt = "Gate" end
end
```

#### `sizes` {#at-source-sizes}

```ref
alt: اندازه‌ها
accepts: [string]
```

How wide the picture will be drawn, as for an image, used with `w` descriptors in `srcset`.

```salam
picture:
    source: srcset = "s-480.jpg 480w, s-960.jpg 960w" sizes = "(max-width: 600px) 100vw, 600px" end
    image: url = "s-480.jpg" alt = "Gate" end
end
```

#### `type` {#at-source-type}

```ref
alt: نوع
accepts: [mime]
```

The file type of this candidate, as a MIME type such as `image/webp` or `video/mp4`. A browser that does not know it skips the candidate without fetching.

```salam
picture:
    source: srcset = "photo.webp" type = "image/webp" end
    image: url = "photo.jpg" alt = "Gate" end
end
```

#### `media` {#at-source-media}

```ref
alt: رسانه
accepts: [media_query]
```

A media condition, written as in CSS. The candidate is used only while the condition is true, such as `(min-width: 700px)` or `(orientation: portrait)`.

```salam
picture:
    source: media = "(orientation: portrait)" srcset = "tall.jpg" end
    image: url = "wide.jpg" alt = "The harbour" end
end
```

### `image map` _(Persian: `نقشه تصویر`; HTML: `<map>`)_ {#el-image-map}

A set of clickable regions for an image (HTML `map`). The `name` is required and an `image` points at it with `use map`. Its children are `area` elements.

```salam
image map: name = "rooms"
    area: shape = "circle" coords = "40,40,30" alt = "Kitchen" url = "#kitchen" end
end
```

Required: `name`

#### `name` {#at-image-map-name}

```ref
alt: نام
accepts: [string]
```

The name of the map, required. An `image` refers to it as `use map = "#name"`.

```salam
image map: name = "shapes"
    area: shape = "rect" coords = "0,0,40,40" alt = "Box" url = "#box" end
end
```

### `area` _(Persian: `ناحیه`; HTML: `<area>`)_ {#el-area}

One clickable region of an `image map`. It is a link: it takes `url`, `target` and the other link attributes, and its `shape` and `coords` say where it is. It has no content.

```salam
image map: name = "m"
    area: shape = "rect" coords = "10,10,90,60" alt = "Home" url = "/" end
end
```

Void element, it cannot have children

#### `url` {#at-area-url}

```ref
alt: نشانی
accepts: [url]
```

Where a click on the region goes. Same kinds of address as for a link.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Contact" url = "mailto:hi@example.com" end
end
```

#### `coords` {#at-area-coords}

```ref
alt: مختصات
accepts: [string]
```

The points of the region as numbers separated by commas, in pixels of the picture. For `rect`: `left,top,right,bottom`. For `circle`: `x,y,radius`. For `poly`: `x1,y1,x2,y2,...`.

```salam
image map: name = "m"
    area: shape = "poly" coords = "10,60,50,10,90,60" alt = "Roof" url = "#roof" end
end
```

#### `shape` {#at-area-shape}

```ref
alt: قالب ناحیه
accepts: [enum: area_shape]
```

The shape of the region: `rect`, `circle`, `poly`, or `default` for everything not covered by another area.

```salam
image map: name = "m"
    area: shape = "circle" coords = "50,50,30" alt = "Sun" url = "#sun" end
end
```

#### `target` {#at-area-target}

```ref
alt: هدف
accepts: [enum: target]
```

Where the page opens, with the same words as for a link: `new`, `same`, `parent`, `top`.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Docs" url = "https://example.com" target = "new" end
end
```

#### `download` {#at-area-download}

```ref
alt: دانلود
accepts: [string]
```

Saves the target as a file instead of opening it, as for a link. The value is the suggested filename.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Menu" url = "menu.pdf" download = "menu.pdf" end
end
```

#### `rel` {#at-area-rel}

```ref
alt: رابطه
accepts: [token (list)]
```

How the target relates to the page, with the same words as for a link, such as `noopener` or `nofollow`.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Partner" url = "https://example.org" target = "new" rel = "noopener" end
end
```

#### `referrer policy` {#at-area-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of this page's address is sent to the target, as for a link.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Away" url = "https://example.com" referrer policy = "no-referrer" end
end
```

#### `ping` {#at-area-ping}

```ref
alt: پینگ
accepts: [url (list)]
```

Addresses that are notified when the region is followed, as for a link.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Offer" url = "/offer" ping = "https://example.com/count" end
end
```

#### `alt` {#at-area-alt}

```ref
alt: جایگزین
accepts: [string]
```

The text for the region, for people who cannot click on the picture. Screen readers read it as the name of the link. Always give it.

```salam
image map: name = "m"
    area: shape = "rect" coords = "0,0,50,50" alt = "Open the kitchen page" url = "/kitchen" end
end
```

### Audio and video {#ref-av}

### `audio` _(Persian: `صدا`; HTML: `<audio>`)_ {#el-audio}

A sound player. Add `controls` so the reader can start it. Give the file with `url` or with `source` children. The `content` is shown only by a browser that cannot play audio.

```salam
audio: controls = true url = "song.mp3" content = "Your browser cannot play audio." end
```

#### `url` {#at-audio-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the sound file. Use `source` children instead when you offer several formats.

```salam
audio: url = "rain.ogg" controls = true end
```

#### `crossorigin` {#at-audio-crossorigin}

```ref
alt: میان‌مبدا
accepts: [enum: crossorigin]
```

Whether the request for a file from another site carries credentials: `anonymous` or `use-credentials`. Needed when a script analyses the sound.

```salam
audio: url = "https://cdn.example.com/a.mp3" controls = true crossorigin = "anonymous" end
```

#### `preload` {#at-audio-preload}

```ref
alt: پیش‌بارگذاری
accepts: [enum: preload]
```

How much to fetch before the reader presses play: `none` (nothing), `metadata` (only the length) or `auto` (as much as the browser likes).

```salam
audio: url = "long-talk.mp3" controls = true preload = "metadata" end
```

#### `autoplay` {#at-audio-autoplay}

```ref
alt: پخش خودکار
accepts: [bool]
```

A boolean. Start playing as soon as possible. Browsers ignore it for sound unless the element is also `muted` or the reader has already interacted with the page.

```salam
audio: url = "ambient.mp3" autoplay = true muted = true loop = true end
```

#### `loop` {#at-audio-loop}

```ref
alt: حلقه
accepts: [bool]
```

A boolean. When the sound ends, start again from the beginning.

```salam
audio: url = "rain.ogg" controls = true loop = true end
```

#### `muted` {#at-audio-muted}

```ref
alt: بی‌صدا
accepts: [bool]
```

A boolean. Start with the sound off. The reader can turn it on in the controls.

```salam
audio: url = "rain.ogg" controls = true muted = true end
```

#### `controls` {#at-audio-controls}

```ref
alt: کنترل‌ها
accepts: [bool]
```

A boolean. With `true` the browser shows its own play, pause, volume and position controls. Without them the player is invisible.

```salam
audio: url = "song.mp3" controls = true end
```

### `video` _(Persian: `ویدیو`; HTML: `<video>`)_ {#el-video}

A video player. Add `controls` so the reader can start it, and give `width` and `height`. The file comes from `url` or from `source` children, and subtitles from `track` children.

```salam
video: width = 320 controls = true poster = "cover.jpg"
    source: url = "clip.mp4" type = "video/mp4" end
end
```

#### `width` {#at-video-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the player in pixels. Set it, with `height`, to keep the page from jumping when the video loads.

```salam
video: url = "clip.mp4" controls = true width = 480 height = 270 end
```

#### `height` {#at-video-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the player in pixels.

```salam
video: url = "clip.mp4" controls = true width = 480 height = 270 end
```

#### `url` {#at-video-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the video file. Use `source` children instead when you offer several formats.

```salam
video: url = "clip.mp4" controls = true width = 320 end
```

#### `crossorigin` {#at-video-crossorigin}

```ref
alt: میان‌مبدا
accepts: [enum: crossorigin]
```

Whether the request for a file from another site carries credentials: `anonymous` or `use-credentials`. Needed when a script reads the frames, or when subtitles come from another site.

```salam
video: url = "https://cdn.example.com/v.mp4" controls = true crossorigin = "anonymous" width = 320 end
```

#### `preload` {#at-video-preload}

```ref
alt: پیش‌بارگذاری
accepts: [enum: preload]
```

How much to fetch before the reader presses play: `none`, `metadata` or `auto`. `metadata` is a good choice for a page with many videos.

```salam
video: url = "clip.mp4" controls = true preload = "metadata" width = 320 end
```

#### `autoplay` {#at-video-autoplay}

```ref
alt: پخش خودکار
accepts: [bool]
```

A boolean. Start at once. Browsers allow it only for a video that is also `muted`.

```salam
video: url = "loop.mp4" autoplay = true muted = true loop = true plays inline = true width = 320 end
```

#### `loop` {#at-video-loop}

```ref
alt: حلقه
accepts: [bool]
```

A boolean. When the video ends, start again from the beginning.

```salam
video: url = "loop.mp4" controls = true loop = true width = 320 end
```

#### `muted` {#at-video-muted}

```ref
alt: بی‌صدا
accepts: [bool]
```

A boolean. Start with the sound off.

```salam
video: url = "clip.mp4" controls = true muted = true width = 320 end
```

#### `controls` {#at-video-controls}

```ref
alt: کنترل‌ها
accepts: [bool]
```

A boolean. With `true` the browser shows its play, pause, volume, position and full screen controls.

```salam
video: url = "clip.mp4" controls = true width = 320 end
```

#### `poster` {#at-video-poster}

```ref
alt: پوستر
accepts: [url]
```

A picture shown in place of the video until it plays. Give it a filename or address.

```salam
video: url = "clip.mp4" controls = true poster = "cover.jpg" width = 320 end
```

#### `plays inline` {#at-video-plays-inline}

```ref
alt: پخش درجا
accepts: [bool]
```

A boolean. On phones that would otherwise open every video in full screen, keep it playing inside the page.

```salam
video: url = "clip.mp4" controls = true plays inline = true width = 320 end
```

### `track` _(Persian: `شیار`; HTML: `<track>`)_ {#el-track}

A text track for a `video` or `audio`: subtitles, captions, descriptions or chapters, from a WebVTT file. The `url` is required. It has no content.

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "talk.en.vtt" kind = "subtitles" srclang = "en" label = "English" end
end
```

Required: `url` · Only inside: `video`, `audio` · Void element, it cannot have children

#### `url` {#at-track-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the WebVTT file, required.

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "captions/talk.vtt" kind = "captions" srclang = "en" label = "Captions" end
end
```

#### `kind` {#at-track-kind}

```ref
alt: نوع شیار
accepts: [enum: track_kind]
```

What the text is: `subtitles` (a translation of the speech), `captions` (speech and sounds, for deaf readers), `descriptions` (what is seen, for blind readers), `chapters` (titles for navigation) or `metadata` (for scripts, not shown).

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "talk.vtt" kind = "chapters" srclang = "en" label = "Chapters" end
end
```

#### `srclang` {#at-track-srclang}

```ref
alt: زبان شیار
accepts: [lang]
```

The language of the text, as a language code such as `en` or `fa`. Required for `subtitles`.

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "talk.fa.vtt" kind = "subtitles" srclang = "fa" label = "Persian" end
end
```

#### `label` {#at-track-label}

```ref
alt: برچسب
accepts: [string]
```

The name of the track in the player's menu, for example `English`.

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "talk.vtt" kind = "subtitles" srclang = "en" label = "English (UK)" end
end
```

#### `default` {#at-track-default}

```ref
alt: پیش‌فرض
accepts: [bool]
```

A boolean. Turn this track on when the video starts, unless the reader has chosen another. Use it on one track only.

```salam
video: url = "talk.mp4" controls = true width = 320
    track: url = "talk.vtt" kind = "subtitles" srclang = "en" label = "English" default = true end
end
```

### Frames and embedded objects {#ref-frames}

### `web view` _(Persian: `نمایش وب`; HTML: `<iframe>`)_ {#el-iframe}

A frame that shows another page inside this one. The page is an address in `url` or a short document in `srcdoc`. Give it a `title` and a size, and lock it down with `sandbox`.

```salam
web view: url = "https://example.com/widget" title = "Widget" width = 400 height = 240 sandbox = "allow-scripts" end
```

#### `width` {#at-iframe-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the frame. A bare number means pixels. Browsers give a frame 300 pixels by default.

```salam
web view: url = "https://example.com/embed" title = "Embedded" width = 480 height = 270 end
```

#### `height` {#at-iframe-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the frame. A bare number means pixels. The default is 150 pixels.

```salam
web view: url = "https://example.com/embed" title = "Embedded" width = 480 height = 270 end
```

#### `name` {#at-iframe-name}

```ref
alt: نام
accepts: [string]
```

A name for the frame, so that scripts can find it as a named window. The page language accepts only the four words (`new`, `same`, `parent`, `top`) as the `target` of a link.

```salam
web view: name = "preview" title = "Preview" width = 300 height = 160 srcdoc = "<p>Empty</p>" end
```

#### `referrer policy` {#at-iframe-referrer-policy}

```ref
alt: سیاست ارجاع
accepts: [enum: referrer_policy]
```

How much of this page's address is sent when the frame's page is requested, with the same words as for a link.

```salam
web view: url = "https://example.com/embed" title = "Embedded" width = 300 height = 160 referrer policy = "no-referrer" end
```

#### `loading` {#at-iframe-loading}

```ref
alt: بارگذاری
accepts: [enum: loading]
```

When to load the frame: `eager` at once or `lazy` when the reader scrolls close to it. Use `lazy` for a frame far down the page.

```salam
web view: url = "https://example.com/map" title = "Map" width = 400 height = 240 loading = "lazy" end
```

#### `srcdoc` {#at-iframe-srcdoc}

```ref
alt: محتوای سند
accepts: [string]
```

A complete small document, written as HTML text, to show in the frame instead of loading an address. It is escaped for you.

```salam
web view: title = "Note" width = 300 height = 80 srcdoc = "<p style='font-family:sans-serif'>Hello from the frame</p>" end
```

#### `allow fullscreen` {#at-iframe-allow-fullscreen}

```ref
alt: اجازه تمام‌صفحه
accepts: [bool]
```

A boolean. With `true` the page in the frame may go full screen.

```salam
web view: url = "https://example.com/player" title = "Player" width = 400 height = 240 allow fullscreen = true end
```

#### `sandbox` {#at-iframe-sandbox}

```ref
alt: قرنطینه
accepts: [string]
```

Restrictions for the frame. An empty value removes every permission. Words separated by spaces give some back: `allow-scripts`, `allow-forms`, `allow-popups`, `allow-same-origin` and others. Do not give `allow-scripts` and `allow-same-origin` together to a page you do not trust.

```salam
web view: url = "https://example.com/form" title = "Form" width = 400 height = 240 sandbox = "allow-forms allow-scripts" end
```

#### `allow` {#at-iframe-allow}

```ref
alt: اجازه
accepts: [string]
```

A list of browser features the frame may use, separated by semicolons, such as `fullscreen`, `camera`, `microphone` or `geolocation`. The default is to allow none for pages from another site.

```salam
web view: url = "https://example.com/call" title = "Video call" width = 400 height = 300 allow = "camera; microphone" end
```

#### `url` {#at-iframe-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the page to show in the frame. Use `srcdoc` instead for a short document written right here.

```salam
web view: url = "https://example.com/embed" title = "Embedded page" width = 400 height = 200 end
```

### `embed` _(Persian: `جاسازی`; HTML: `<embed>`)_ {#el-embed}

Places an external resource, such as a PDF, into the page (HTML `embed`). The `url` is required. It has no content, so there is no fallback text.

```salam
embed: url = "report.pdf" type = "application/pdf" width = 400 height = 300 end
```

Required: `url` · Void element, it cannot have children

#### `width` {#at-embed-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the embedded area, in pixels when it is a bare number.

```salam
embed: url = "report.pdf" type = "application/pdf" width = 500 height = 300 end
```

#### `height` {#at-embed-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the embedded area, in pixels when it is a bare number.

```salam
embed: url = "report.pdf" type = "application/pdf" width = 500 height = 300 end
```

#### `url` {#at-embed-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the resource, required.

```salam
embed: url = "slides.pdf" type = "application/pdf" width = 400 height = 300 end
```

#### `type` {#at-embed-type}

```ref
alt: نوع
accepts: [mime]
```

The MIME type of the resource, such as `application/pdf`. It helps the browser choose how to show it.

```salam
embed: url = "report.pdf" type = "application/pdf" width = 400 height = 300 end
```

### `object` _(Persian: `شیء`; HTML: `<object>`)_ {#el-object}

An external resource shown in the page, with fallback content (HTML `object`). The `url` is required. If the browser cannot show the file, it shows the children instead, which is the place for a link to download it.

```salam
object: url = "report.pdf" type = "application/pdf" width = 400 height = 300
    link: url = "report.pdf" content = "Download the report" end
end
```

Required: `url`

#### `width` {#at-object-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the object, in pixels when it is a bare number.

```salam
object: url = "chart.svg" type = "image/svg+xml" width = 320 height = 200 content = "A chart" end
```

#### `height` {#at-object-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the object, in pixels when it is a bare number.

```salam
object: url = "chart.svg" type = "image/svg+xml" width = 320 height = 200 content = "A chart" end
```

#### `type` {#at-object-type}

```ref
alt: نوع
accepts: [mime]
```

The MIME type of the resource, such as `application/pdf` or `image/svg+xml`.

```salam
object: url = "chart.svg" type = "image/svg+xml" width = 300 height = 200 content = "A chart" end
```

#### `name` {#at-object-name}

```ref
alt: نام
accepts: [string]
```

A name for the object, for scripts and forms.

```salam
object: url = "chart.svg" type = "image/svg+xml" name = "chart" width = 300 height = 200 content = "A chart" end
```

#### `url` {#at-object-url}

```ref
alt: نشانی
accepts: [url]
```

The address of the resource, required. It becomes the `data` attribute in HTML.

```salam
object: url = "chart.svg" type = "image/svg+xml" width = 300 height = 200 content = "A chart" end
```

#### `form` {#at-object-form}

```ref
alt: فرم
accepts: [idref]
```

The `id` of a form this object belongs to. The compiler checks that an element with that id exists on the page.

```salam
box: id = "order" end
object: form = "order" url = "widget.svg" type = "image/svg+xml" width = 200 height = 100 content = "Widget" end
```

### Drawing {#ref-drawing}

### `canvas` _(Persian: `بوم`; HTML: `<canvas>`)_ {#el-canvas}

A blank drawing surface (HTML `canvas`). You draw on it with code, in a function that you give to its `draw` attribute. Set its size with the attributes, not with CSS.

```salam
canvas: id = "pad" width = 300 height = 150 background = "#f1f5f9" end
```

#### `width` {#at-canvas-width}

```ref
alt: عرض
accepts: [ulength]
```

The width of the drawing surface in pixels. This is the number of pixels you draw on. A width set with CSS only stretches them.

```salam
canvas: width = 400 height = 200 border = 1px, "solid", "#94a3b8" end
```

#### `height` {#at-canvas-height}

```ref
alt: ارتفاع
accepts: [ulength]
```

The height of the drawing surface in pixels. The default is 150.

```salam
canvas: width = 400 height = 200 border = 1px, "solid", "#94a3b8" end
```

### `svg` _(Persian: `اس‌وی‌جی`; HTML: `<svg>`)_ {#el-svg}

A vector picture written in place (HTML `svg`). Its `content` is the markup of the shapes, inserted as written and not escaped, so use only markup you wrote yourself. The picture stays sharp at every size.

```salam
svg: view box = "0 0 100 100" width = 120 height = 120 content = "<circle cx='50' cy='50' r='40' fill='tomato'/>" end
```

#### `view box` {#at-svg-view-box}

```ref
alt: جعبه دید
accepts: [string]
```

The coordinate system inside the picture: four numbers, `min-x min-y width height`. The shapes are drawn in these units and scaled to the `width` and `height` on the page.

```salam
svg: view box = "0 0 200 100" width = 200 height = 100 content = "<rect width='200' height='100' fill='#ccfbf1'/>" end
```

#### `width` {#at-svg-width}

```ref
alt: عرض
accepts: [string]
```

The width of the picture on the page, such as `120` or `50%`.

```salam
svg: view box = "0 0 100 100" width = 50% height = 100 content = "<circle cx='50' cy='50' r='40' fill='gold'/>" end
```

#### `height` {#at-svg-height}

```ref
alt: ارتفاع
accepts: [string]
```

The height of the picture on the page, such as `120`.

```salam
svg: view box = "0 0 100 100" width = 100 height = 100 content = "<circle cx='50' cy='50' r='40' fill='gold'/>" end
```

#### `xmlns` {#at-svg-xmlns}

```ref
alt: فضای نام
accepts: [absolute_url]
```

The XML namespace address, `http://www.w3.org/2000/svg`. It is only needed when the SVG is saved as a file of its own. Inside a page you can leave it out.

```salam
svg: xmlns = "http://www.w3.org/2000/svg" view box = "0 0 100 100" width = 100 height = 100 content = "<circle cx='50' cy='50' r='40' fill='teal'/>" end
```

### `math` _(Persian: `ریاضی`; HTML: `<math>`)_ {#el-math}

A mathematical formula written in MathML (HTML `math`). Its `content` is the markup, inserted as written: `mi` for a name, `mn` for a number, `mo` for an operator, `mfrac` for a fraction, `msup` for a power, `msqrt` for a square root.

```salam
math: content = "<msqrt><mi>x</mi></msqrt><mo>=</mo><mfrac><mn>1</mn><mn>2</mn></mfrac>" end
```

## Try it yourself {#practice}

- Write a page with a table of contents: a list of links that point with `#` to three headings further down. Add a link at the bottom that goes back to the top.
- Draw your own picture in an `svg`: a house from a `rect`, a `polygon` for the roof and a `circle` for the sun. Then change the `width` and `height` but keep the `view box`, and watch it scale.
- Change the image map so that the red square is a `link` to a heading on the same page, and add a third hotspot with `poly`.
- Open the canvas example, add a color to `Spot` and make every second stamp red, and add a second button that fills the whole canvas.
