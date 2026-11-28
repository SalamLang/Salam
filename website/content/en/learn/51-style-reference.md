---
title: Style vocabulary reference
part: Reference
summary: Every property of the standard page language: values, defaults, states and examples
seo_title: Salam style properties: values, defaults and examples | Salam course
description: A table of all 139 standard properties of the Salam page language for web and native apps, with allowed values, defaults, animation, inheritance and an example. Generated from the property table in the repository.
keywords: 
lead: Every property you can write in the page language is in this table, and every one works on both targets, web and native. Persian names are shown under the English ones.
---

## States {#states}

Any style property can carry one state prefix and then applies only in that state, for example `hover background = "#ffeecc"`. The states are `hover`, `focus`, `focus within`, `active`, `disabled`, `checked`, `invalid`, `placeholder` and `selection`.

## Value forms {#values}

- A bare number uses the natural unit of the property: pixels for lengths, milliseconds for times, degrees for angles.
- Percent: `50%`. Units: `px` `em` `rem` `fr` `vw` `vh` `ms` `s` `deg` `turn`.
- A comma list continues one property: `padding = 8, 16`. Brackets group one item of a repeated property: `shadow = [0, 4, 8, "black"], [0, 1, 2, "red"]`.
- Colours: `"red"`, `"#3366aa"`, `rgb(51, 102, 170)`, `hsl(210, 50%, 40%)`, `mix(red, blue, 30%)`, `light dark(white, black)`.

## Layout of children {#container}

These properties go on the element that holds the children.

#### `layout` {#p-layout}

```ref
alt: چیدمان
```

- **Values:** `column` `row` `grid` `stack` `flow` (keyword)
- **Default:** `column`
- **Animates:** no
- **Inherited:** no

```salam
layout = "row"
```

#### `gap` {#p-gap}

```ref
alt: شکاف
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
gap = 8, 16
```

#### `align` {#p-align}

```ref
alt: تراز
```

- **Values:** `start` `center` `end` `stretch` `baseline` (keyword)
- **Default:** `stretch`
- **Animates:** no
- **Inherited:** no

```salam
align = "center"
```

#### `justify` {#p-justify}

```ref
alt: چینش
```

- **Values:** `start` `center` `end` `between` `around` `evenly` (keyword)
- **Default:** `start`
- **Animates:** no
- **Inherited:** no

```salam
justify = "between"
```

#### `align content` {#p-align-content}

```ref
alt: محتوا تراز
```

- **Values:** `start` `center` `end` `stretch` `between` `around` `evenly` (keyword)
- **Default:** `start`
- **Animates:** no
- **Inherited:** no

```salam
align content = "center"
```

#### `wrap` {#p-wrap}

```ref
alt: پیچش
```

- **Values:** true or false
- **Default:** `false`
- **Animates:** no
- **Inherited:** no

```salam
wrap = true
```

#### `reverse` {#p-reverse}

```ref
alt: معکوس
```

- **Values:** true or false
- **Default:** `false`
- **Animates:** no
- **Inherited:** no

```salam
reverse = true
```

#### `columns` {#p-columns}

```ref
alt: ستون‌ها
```

- **Values:** `none` `auto` `min content` `max content` (track list)
- **Default:** `none`
- **Animates:** no
- **Inherited:** no

```salam
columns = 200, 1fr
```

#### `rows` {#p-rows}

```ref
alt: ردیف‌ها
```

- **Values:** `none` `auto` `min content` `max content` (track list)
- **Default:** `none`
- **Animates:** no
- **Inherited:** no

```salam
rows = "auto", 1fr
```

#### `auto columns` {#p-auto-columns}

```ref
alt: ستون‌های خودکار
```

- **Values:** `auto` `min content` `max content` (track list)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
auto columns = 1fr
```

#### `auto rows` {#p-auto-rows}

```ref
alt: ردیف‌های خودکار
```

- **Values:** `auto` `min content` `max content` (track list)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
auto rows = 100
```

#### `auto flow` {#p-auto-flow}

```ref
alt: جریان خودکار
```

- **Values:** `row` `column` `dense` `row dense` `column dense` (keyword)
- **Default:** `row`
- **Animates:** no
- **Inherited:** no

```salam
auto flow = "column"
```

## A child in its parent {#child}

These properties go on a child and say how it behaves inside its parent.

#### `grow` {#p-grow}

```ref
alt: رشد
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
grow = 1
```

#### `shrink` {#p-shrink}

```ref
alt: جمع‌شدن
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
shrink = 0
```

#### `basis` {#p-basis}

```ref
alt: پایه
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
basis = 200
```

#### `align self` {#p-align-self}

```ref
alt: خود تراز
```

- **Values:** `auto` `start` `center` `end` `stretch` `baseline` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
align self = "end"
```

#### `justify self` {#p-justify-self}

```ref
alt: خود چینش
```

- **Values:** `auto` `start` `center` `end` `stretch` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
justify self = "center"
```

#### `column` {#p-column}

```ref
alt: ستون
```

- **Values:** `auto` (integer)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
column = 2
```

#### `row` {#p-row}

```ref
alt: ردیف
```

- **Values:** `auto` (integer)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
row = 1
```

#### `column span` {#p-column-span}

```ref
alt: گستره ستون
```

- **Values:** integer
- **Default:** `1`
- **Animates:** no
- **Inherited:** no

```salam
column span = 2
```

#### `row span` {#p-row-span}

```ref
alt: گستره ردیف
```

- **Values:** integer
- **Default:** `1`
- **Animates:** no
- **Inherited:** no

```salam
row span = 3
```

#### `order` {#p-order}

```ref
alt: ترتیب نمایش
```

- **Values:** integer
- **Default:** `0`
- **Animates:** no
- **Inherited:** no

```salam
order = -1
```

#### `position` {#p-position}

```ref
alt: موقعیت
```

- **Values:** `normal` `absolute` `fixed` `sticky` (keyword)
- **Default:** `normal`
- **Animates:** no
- **Inherited:** no

```salam
position = "absolute"
```

#### `top` {#p-top}

```ref
alt: بالا
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
top = 10
```

#### `bottom` {#p-bottom}

```ref
alt: پایین
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
bottom = 10
```

#### `start` {#p-start}

```ref
alt: ابتدا
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
start = 10
```

#### `end` {#p-end}

```ref
alt: انتها
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

`end = 10`

#### `left` {#p-left}

```ref
alt: چپ
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
left = 10
```

#### `right` {#p-right}

```ref
alt: راست
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
right = 10
```

#### `inset` {#p-inset}

```ref
alt: فاصله از لبه
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
inset = 0
```

#### `layer` {#p-layer}

```ref
alt: لایه
```

- **Values:** integer
- **Default:** `0`
- **Animates:** no
- **Inherited:** no

```salam
layer = 2
```

## Box {#box}

Size, space, and what happens to content that does not fit.

#### `width` {#p-width}

```ref
alt: عرض
```

- **Values:** `auto` `fill` `fit` `min content` `max content` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
width = 50%
```

#### `height` {#p-height}

```ref
alt: ارتفاع
```

- **Values:** `auto` `fill` `fit` `min content` `max content` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
height = 100% - 20
```

#### `min width` {#p-min-width}

```ref
alt: کمینه عرض
```

- **Values:** `auto` `fit` `min content` `max content` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
min width = 120
```

#### `min height` {#p-min-height}

```ref
alt: کمینه ارتفاع
```

- **Values:** `auto` `fit` `min content` `max content` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
min height = 40
```

#### `max width` {#p-max-width}

```ref
alt: بیشینه عرض
```

- **Values:** `none` `fit` `min content` `max content` (length)
- **Default:** `none`
- **Animates:** yes
- **Inherited:** no

```salam
max width = 600
```

#### `max height` {#p-max-height}

```ref
alt: بیشینه ارتفاع
```

- **Values:** `none` `fit` `min content` `max content` (length)
- **Default:** `none`
- **Animates:** yes
- **Inherited:** no

```salam
max height = 80vh
```

#### `aspect ratio` {#p-aspect-ratio}

```ref
alt: نسبت ابعاد
```

- **Values:** `none` (number)
- **Default:** `none`
- **Animates:** yes
- **Inherited:** no

```salam
aspect ratio = 1.5
```

#### `padding` {#p-padding}

```ref
alt: فاصله
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding = 8, 16
```

#### `padding top` {#p-padding-top}

```ref
alt: فاصله بالا
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding top = 12
```

#### `padding bottom` {#p-padding-bottom}

```ref
alt: فاصله پایین
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding bottom = 12
```

#### `padding start` {#p-padding-start}

```ref
alt: فاصله ابتدا
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding start = 12
```

#### `padding end` {#p-padding-end}

```ref
alt: فاصله انتها
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding end = 12
```

#### `padding left` {#p-padding-left}

```ref
alt: فاصله چپ
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding left = 12
```

#### `padding right` {#p-padding-right}

```ref
alt: فاصله راست
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding right = 12
```

#### `padding x` {#p-padding-x}

```ref
alt: فاصله افقی
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding x = 12
```

#### `padding y` {#p-padding-y}

```ref
alt: فاصله عمودی
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
padding y = 12
```

#### `margin` {#p-margin}

```ref
alt: فضا
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin = 0, "auto"
```

#### `margin top` {#p-margin-top}

```ref
alt: فضا بالا
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin top = 8
```

#### `margin bottom` {#p-margin-bottom}

```ref
alt: فضا پایین
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin bottom = 8
```

#### `margin start` {#p-margin-start}

```ref
alt: فضا ابتدا
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin start = 8
```

#### `margin end` {#p-margin-end}

```ref
alt: فضا انتها
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin end = 8
```

#### `margin left` {#p-margin-left}

```ref
alt: فضا چپ
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin left = 8
```

#### `margin right` {#p-margin-right}

```ref
alt: فضا راست
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin right = 8
```

#### `margin x` {#p-margin-x}

```ref
alt: فضا افقی
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin x = 8
```

#### `margin y` {#p-margin-y}

```ref
alt: فضا عمودی
```

- **Values:** `auto` (length)
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
margin y = 8
```

#### `overflow` {#p-overflow}

```ref
alt: سرریز
```

- **Values:** `visible` `hidden` `scroll` `auto` (keyword)
- **Default:** `visible`
- **Animates:** no
- **Inherited:** no

```salam
overflow = "hidden"
```

#### `overflow x` {#p-overflow-x}

```ref
alt: سرریز افقی
```

- **Values:** `visible` `hidden` `scroll` `auto` (keyword)
- **Default:** `visible`
- **Animates:** no
- **Inherited:** no

```salam
overflow x = "auto"
```

#### `overflow y` {#p-overflow-y}

```ref
alt: سرریز عمودی
```

- **Values:** `visible` `hidden` `scroll` `auto` (keyword)
- **Default:** `visible`
- **Animates:** no
- **Inherited:** no

```salam
overflow y = "scroll"
```

#### `visible` {#p-visible}

```ref
alt: نمایان
```

- **Values:** true or false
- **Default:** `true`
- **Animates:** no
- **Inherited:** no

```salam
visible = false
```

#### `clip` {#p-clip}

```ref
alt: برش
```

- **Values:** true or false
- **Default:** `false`
- **Animates:** no
- **Inherited:** no

```salam
clip = true
```

## Look {#look}

Backgrounds, borders, shadows, filters, transforms and the pointer.

#### `background` {#p-background}

```ref
alt: پس‌زمینه
```

- **Values:** `none` (paint)
- **Default:** `transparent`
- **Animates:** yes
- **Inherited:** no

```salam
background = linear(90, #3366aa, white)
```

#### `background size` {#p-background-size}

```ref
alt: اندازه پس‌زمینه
```

- **Values:** `auto` `cover` `contain` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
background size = "cover"
```

#### `background position` {#p-background-position}

```ref
alt: موقعیت پس‌زمینه
```

- **Values:** `center` `top` `bottom` `start` `end` `left` `right` (length)
- **Default:** `start, top`
- **Animates:** yes
- **Inherited:** no

```salam
background position = "center"
```

#### `background repeat` {#p-background-repeat}

```ref
alt: تکرار پس‌زمینه
```

- **Values:** `true` `false` `x` `y` (keyword)
- **Default:** `false`
- **Animates:** no
- **Inherited:** no

```salam
background repeat = "x"
```

#### `border` {#p-border}

```ref
alt: کادر
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border = 1, "solid", "#3366aa"
```

#### `border top` {#p-border-top}

```ref
alt: کادر بالا
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border top = 2, "dashed", "red"
```

#### `border bottom` {#p-border-bottom}

```ref
alt: کادر پایین
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border bottom = 2, "dashed", "red"
```

#### `border start` {#p-border-start}

```ref
alt: کادر ابتدا
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border start = 2, "dashed", "red"
```

#### `border end` {#p-border-end}

```ref
alt: کادر انتها
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border end = 2, "dashed", "red"
```

#### `border left` {#p-border-left}

```ref
alt: کادر چپ
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border left = 2, "dashed", "red"
```

#### `border right` {#p-border-right}

```ref
alt: کادر راست
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
border right = 2, "dashed", "red"
```

#### `border width` {#p-border-width}

```ref
alt: ضخامت کادر
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
border width = 1, 0
```

#### `border style` {#p-border-style}

```ref
alt: سبک کادر
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (keyword)
- **Default:** `solid`
- **Animates:** no
- **Inherited:** no

```salam
border style = "dashed"
```

#### `border color` {#p-border-color}

```ref
alt: رنگ کادر
```

- **Values:** colour
- **Default:** `current`
- **Animates:** yes
- **Inherited:** no

```salam
border color = "#cccccc"
```

#### `radius` {#p-radius}

```ref
alt: گردی
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
radius = 8
```

#### `radius top start` {#p-radius-top-start}

```ref
alt: گردی بالا ابتدا
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
radius top start = 12
```

#### `radius top end` {#p-radius-top-end}

```ref
alt: گردی بالا انتها
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
radius top end = 12
```

#### `radius bottom end` {#p-radius-bottom-end}

```ref
alt: گردی پایین انتها
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
radius bottom end = 12
```

#### `radius bottom start` {#p-radius-bottom-start}

```ref
alt: گردی پایین ابتدا
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
radius bottom start = 12
```

#### `outline` {#p-outline}

```ref
alt: دورخط
```

- **Values:** `solid` `dashed` `dotted` `double` `none` (width, style, colour)
- **Default:** `0, solid, current`
- **Animates:** yes
- **Inherited:** no

```salam
outline = 2, "solid", "#3366aa"
```

#### `outline offset` {#p-outline-offset}

```ref
alt: فاصله دورخط
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
outline offset = 2
```

#### `shadow` {#p-shadow}

```ref
alt: سایه
```

- **Values:** `none` `inset` (x, y, blur, spread, colour)
- **Default:** `none`
- **Animates:** yes
- **Inherited:** no

```salam
shadow = 0, 4, 8, "#00000040"
```

#### `opacity` {#p-opacity}

```ref
alt: شفافیت
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
opacity = 0.5
```

#### `blur` {#p-blur}

```ref
alt: تاری
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
blur = 4
```

#### `brightness` {#p-brightness}

```ref
alt: روشنایی
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
brightness = 1.2
```

#### `contrast` {#p-contrast}

```ref
alt: کنتراست
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
contrast = 1.5
```

#### `grayscale` {#p-grayscale}

```ref
alt: خاکستری
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
grayscale = 1
```

#### `saturate` {#p-saturate}

```ref
alt: اشباع رنگ
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
saturate = 2
```

#### `sepia` {#p-sepia}

```ref
alt: سپیا
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
sepia = 0.6
```

#### `invert` {#p-invert}

```ref
alt: وارونگی
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
invert = 1
```

#### `hue rotate` {#p-hue-rotate}

```ref
alt: چرخش فام
```

- **Values:** angle
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
hue rotate = 90
```

#### `backdrop blur` {#p-backdrop-blur}

```ref
alt: تاری پشت
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop blur = 4
```

#### `backdrop brightness` {#p-backdrop-brightness}

```ref
alt: روشنایی پشت
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop brightness = 1.2
```

#### `backdrop contrast` {#p-backdrop-contrast}

```ref
alt: کنتراست پشت
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop contrast = 1.5
```

#### `backdrop grayscale` {#p-backdrop-grayscale}

```ref
alt: خاکستری پشت
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop grayscale = 1
```

#### `backdrop saturate` {#p-backdrop-saturate}

```ref
alt: اشباع رنگ پشت
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop saturate = 2
```

#### `backdrop sepia` {#p-backdrop-sepia}

```ref
alt: سپیا پشت
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop sepia = 0.6
```

#### `backdrop invert` {#p-backdrop-invert}

```ref
alt: وارونگی پشت
```

- **Values:** number
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop invert = 1
```

#### `backdrop hue rotate` {#p-backdrop-hue-rotate}

```ref
alt: چرخش فام پشت
```

- **Values:** angle
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
backdrop hue rotate = 90
```

#### `blend` {#p-blend}

```ref
alt: آمیختگی
```

- **Values:** `normal` `multiply` `screen` `overlay` `darken` `lighten` `color dodge` `color burn` `hard light` `soft light` `difference` `exclusion` `hue` `saturation` `color` `luminosity` (keyword)
- **Default:** `normal`
- **Animates:** no
- **Inherited:** no

```salam
blend = "multiply"
```

#### `translate` {#p-translate}

```ref
alt: جابه‌جایی
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
translate = 10, -4
```

#### `rotate` {#p-rotate}

```ref
alt: چرخش
```

- **Values:** angle
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
rotate = 45
```

#### `scale` {#p-scale}

```ref
alt: مقیاس
```

- **Values:** number
- **Default:** `1`
- **Animates:** yes
- **Inherited:** no

```salam
scale = 1.5
```

#### `skew` {#p-skew}

```ref
alt: کجی
```

- **Values:** angle
- **Default:** `0`
- **Animates:** yes
- **Inherited:** no

```salam
skew = 10, 0
```

#### `origin` {#p-origin}

```ref
alt: مبدا
```

- **Values:** `center` `top` `bottom` `start` `end` `left` `right` (length)
- **Default:** `center`
- **Animates:** yes
- **Inherited:** no

```salam
origin = "top", "start"
```

#### `cursor` {#p-cursor}

```ref
alt: نشانگر
```

- **Values:** `auto` `default` `none` `pointer` `text` `move` `grab` `grabbing` `not allowed` `wait` `progress` `crosshair` `help` `resize` `resize x` `resize y` `zoom in` `zoom out` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** yes

```salam
cursor = "pointer"
```

#### `interactive` {#p-interactive}

```ref
alt: تعاملی
```

- **Values:** true or false
- **Default:** `true`
- **Animates:** no
- **Inherited:** yes

```salam
interactive = false
```

#### `selectable` {#p-selectable}

```ref
alt: انتخاب‌پذیر
```

- **Values:** true or false
- **Default:** `true`
- **Animates:** no
- **Inherited:** yes

```salam
selectable = false
```

#### `image fit` {#p-image-fit}

```ref
alt: جاگیری تصویر
```

- **Values:** `fill` `contain` `cover` `none` `scale down` (keyword)
- **Default:** `fill`
- **Animates:** no
- **Inherited:** no

```salam
image fit = "cover"
```

#### `accent` {#p-accent}

```ref
alt: رنگ تاکید
```

- **Values:** colour
- **Default:** `#1a73e8`
- **Animates:** yes
- **Inherited:** yes

```salam
accent = "#3366aa"
```

#### `caret` {#p-caret}

```ref
alt: رنگ نشانگر متن
```

- **Values:** colour
- **Default:** `current`
- **Animates:** yes
- **Inherited:** yes

```salam
caret = "red"
```

#### `scrollbar` {#p-scrollbar}

```ref
alt: نوار پیمایش
```

- **Values:** `auto` `thin` `none` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
scrollbar = "thin"
```

#### `scrollbar color` {#p-scrollbar-color}

```ref
alt: رنگ نوار پیمایش
```

- **Values:** colour
- **Default:** `#00000066, transparent`
- **Animates:** yes
- **Inherited:** yes

```salam
scrollbar color = "#888888", "#eeeeee"
```

## Text {#text}

Text properties are inherited: set them on a box and every text inside takes them.

#### `color` {#p-color}

```ref
alt: رنگ
```

- **Values:** colour
- **Default:** `#000000`
- **Animates:** yes
- **Inherited:** yes

```salam
color = "#333333"
```

#### `font` {#p-font}

```ref
alt: قلم
```

- **Values:** `sans` `serif` `mono` `system` (font family list)
- **Default:** `sans`
- **Animates:** no
- **Inherited:** yes

```salam
font = "Vazirmatn", "sans"
```

#### `font size` {#p-font-size}

```ref
alt: اندازه قلم
```

- **Values:** length
- **Default:** `16`
- **Animates:** yes
- **Inherited:** yes

```salam
font size = 1.25em
```

#### `font weight` {#p-font-weight}

```ref
alt: وزن قلم
```

- **Values:** `thin` `light` `normal` `medium` `semibold` `bold` `black` (number)
- **Default:** `normal`
- **Animates:** yes
- **Inherited:** yes

```salam
font weight = "bold"
```

#### `italic` {#p-italic}

```ref
alt: کج
```

- **Values:** true or false
- **Default:** `false`
- **Animates:** no
- **Inherited:** yes

```salam
italic = true
```

#### `line height` {#p-line-height}

```ref
alt: ارتفاع خط
```

- **Values:** number
- **Default:** `1.5`
- **Animates:** yes
- **Inherited:** yes

```salam
line height = 1.8
```

#### `letter spacing` {#p-letter-spacing}

```ref
alt: فاصله حروف
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** yes

```salam
letter spacing = 0.05em
```

#### `word spacing` {#p-word-spacing}

```ref
alt: فاصله واژه‌ها
```

- **Values:** length
- **Default:** `0`
- **Animates:** yes
- **Inherited:** yes

```salam
word spacing = 4
```

#### `text align` {#p-text-align}

```ref
alt: تراز متن
```

- **Values:** `start` `center` `end` `justify` `left` `right` (keyword)
- **Default:** `start`
- **Animates:** no
- **Inherited:** yes

```salam
text align = "center"
```

#### `decoration` {#p-decoration}

```ref
alt: تزیین متن
```

- **Values:** `none` `underline` `overline` `strike` (keyword)
- **Default:** `none`
- **Animates:** no
- **Inherited:** no

```salam
decoration = "underline"
```

#### `decoration color` {#p-decoration-color}

```ref
alt: رنگ تزیین متن
```

- **Values:** colour
- **Default:** `current`
- **Animates:** yes
- **Inherited:** no

```salam
decoration color = "red"
```

#### `decoration style` {#p-decoration-style}

```ref
alt: سبک تزیین متن
```

- **Values:** `solid` `dashed` `dotted` `double` `wavy` (keyword)
- **Default:** `solid`
- **Animates:** no
- **Inherited:** no

```salam
decoration style = "wavy"
```

#### `decoration thickness` {#p-decoration-thickness}

```ref
alt: ضخامت تزیین متن
```

- **Values:** `auto` (length)
- **Default:** `auto`
- **Animates:** yes
- **Inherited:** no

```salam
decoration thickness = 2
```

#### `transform text` {#p-transform-text}

```ref
alt: دگرگونی متن
```

- **Values:** `none` `upper` `lower` `capitalize` (keyword)
- **Default:** `none`
- **Animates:** no
- **Inherited:** yes

```salam
transform text = "upper"
```

#### `wrap text` {#p-wrap-text}

```ref
alt: پیچش متن
```

- **Values:** true or false
- **Default:** `true`
- **Animates:** no
- **Inherited:** yes

```salam
wrap text = false
```

#### `max lines` {#p-max-lines}

```ref
alt: بیشینه سطرها
```

- **Values:** `none` (integer)
- **Default:** `none`
- **Animates:** no
- **Inherited:** no

```salam
max lines = 2
```

#### `ellipsis` {#p-ellipsis}

```ref
alt: سه‌نقطه
```

- **Values:** true or false
- **Default:** `false`
- **Animates:** no
- **Inherited:** no

```salam
ellipsis = true
```

#### `direction` {#p-direction}

```ref
alt: جهت متن
```

- **Values:** `auto` `rtl` `ltr` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** yes

```salam
direction = "rtl"
```

#### `white space` {#p-white-space}

```ref
alt: فضای سفید
```

- **Values:** `normal` `keep` (keyword)
- **Default:** `normal`
- **Animates:** no
- **Inherited:** yes

```salam
white space = "keep"
```

#### `text shadow` {#p-text-shadow}

```ref
alt: سایه متن
```

- **Values:** `none` (x, y, blur, colour)
- **Default:** `none`
- **Animates:** yes
- **Inherited:** yes

```salam
text shadow = 0, 1, 2, "#00000080"
```

#### `font features` {#p-font-features}

```ref
alt: ویژگی‌های قلم
```

- **Values:** `none` (list of strings)
- **Default:** `none`
- **Animates:** no
- **Inherited:** yes

```salam
font features = "tnum", "ss01"
```

## Motion {#motion}

A change of a property can take time instead of jumping.

#### `transition` {#p-transition}

```ref
alt: گذار
```

- **Values:** `none` (time, easing, delay)
- **Default:** `none`
- **Animates:** no
- **Inherited:** no

```salam
transition = 200ms, "ease out"
```

#### `transition properties` {#p-transition-properties}

```ref
alt: ویژگی‌های گذار
```

- **Values:** `all` (property names)
- **Default:** `all`
- **Animates:** no
- **Inherited:** no

```salam
transition properties = "opacity", "background"
```

#### `tab size` {#p-tab-size}

```ref
alt: اندازه تب
```

- **Values:** integer
- **Default:** `8`
- **Animates:** no
- **Inherited:** yes

```salam
tab size = 4
```

#### `touch action` {#p-touch-action}

```ref
alt: کنش لمس
```

- **Values:** `auto` `none` `pan x` `pan y` `pinch` `manipulation` (keyword)
- **Default:** `auto`
- **Animates:** no
- **Inherited:** no

```salam
touch action = "pan y"
```
