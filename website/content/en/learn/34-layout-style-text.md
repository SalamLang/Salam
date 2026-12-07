---
title: Text and fonts
part: Web pages
summary: Text properties of the page language: font, size, weight, colour, alignment, line height, decoration, clipping and shadows
seo_title: Salam page language: text and fonts | Salam course
description: Style text in the Salam page language: font family, font size and weight, colour, text align, line height, decoration, transform text, max lines, ellipsis and text shadow. Text properties are inherited and work on web and native.
keywords:
lead: Text properties are inherited: set them once on an outer box and every text inside takes them. This lesson covers the properties that change how text looks and how it is cut.
---

## Font, size and colour {#basics}

`font` takes a list of families, written as `font = "Vazirmatn", "sans"` or as an array `font = ["Vazirmatn", "sans"]`; a single string with a comma inside, such as `"Vazirmatn, sans"`, is an error; the words `sans`, `serif`, `mono` and `system` name the generic ones, and the first family that exists is used. `font size` is a length, `font weight` is a word (`light`, `normal`, `bold`, `black`) or a number from 100 to 900, and `italic` is true or false. `line height` is a number of times the font size.

{{example.dsl-text}}

## Inheritance {#inherit}

Properties of text are passed down to children: `color`, `font`, `font size`, `font weight`, `italic`, `line height`, `letter spacing`, `text align` and the others in the text part of the [reference](/learn/layout/style/reference/#text). Box properties such as `padding` are not inherited.

## Alignment and direction {#align}

`text align` is `start`, `center`, `end` or `justify`. Start and end follow the text direction, so the same page works in English and in Persian. `direction` is `auto`, `ltr` or `rtl`.

Without a setting the page is right to left when its `lang` is a right to left language (Persian, Arabic, Hebrew, Urdu and the like) or the source is written in Persian, and left to right otherwise. That default reaches every element, headings and input placeholders included. The `dir` attribute (`ltr`, `rtl` or `auto`) on the page or on any element, and the `direction` property, change it for that element and its children. Only `auto` looks at the text: the element takes the direction of its first strong letter, so Persian text is right to left and Latin text is left to right.

## Cutting and shadows {#clip}

`ellipsis = true` keeps one line and ends it with three dots. `max lines = 2` does the same for two lines. `white space = "keep"` keeps spaces and newlines. `transform text` changes the case, and `text shadow` takes x, y, blur and colour.

{{example.dsl-text-clip}}

> [!NOTE]
> Next: [colours and backgrounds](/learn/layout/style/backgrounds/).
