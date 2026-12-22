---
title: مسیرها و کنترل‌کننده‌ها: فایل به‌جای نشانی
part: پروژه‌های API
summary: سمت HTTP یک پروژه‌ی API را بنویسید: مسیر فایل همان نشانی است، نام تابع همان روش است، بخش‌های [id] و ([اختیاری]) و [...rest]، شکل کنترل‌کننده و Request، HEAD و OPTIONS و ۴۰۵، اسلش پایانی و پوشه‌ی public
seo_title: مسیرها و کنترل‌کننده‌ها در پروژه‌های API سلام: فایل به‌جای نشانی، [id]، بخش اختیاری و باقی مسیر، Request، public/ | درس
description: مسیرهای HTTP در بک‌اند سلام: فایل‌های routes/ نشانی می‌شوند، کنترل‌کننده‌های Get و Post و Put و Patch و Delete، پارامترهای مسیر، بخش‌های اختیاری با نوشتار ([name])، باقی مسیر [...path]، req.Input() از مسیر و پرسمان و بدنه، متدهای Request، ۴۰۵ و OPTIONS، trailing_slash، سرو کردن پرونده‌های public/ و خطاهای E360 تا E368 و E372 و E284.
keywords: مسیرها در سلام, مسیر API, پارامتر مسیر, بخش اختیاری, پوشه public, آموزش برنامه نویسی فارسی
lead: در پروژه‌ی API جدول مسیریابی‌ای برای نگه‌داری نیست. مسیر فایل همان نشانی است و نام یک تابع در فایل همان روش HTTP است. این درس یک پروژه‌ی کوچک می‌سازد که از هر نوع مسیر استفاده می‌کند، نشان می‌دهد سرور به هر نشانی چه جوابی می‌دهد، بعد شکل کنترل‌کننده، آنچه یک Request می‌دهد، جای آمدن ورودی یک فراخوانی و سرو شدن پرونده‌های public/ در کنار مسیرها را می‌گوید.
---

## مسیر فایل همان نشانی است {#url}

هر فایل `routes/` یک نشانی است و `index.salam` نشانی پوشه‌اش را می‌دهد. پروژه‌ی این درس یک سرویس خبری کوچک است:

```
routes/index.salam
routes/me.salam
routes/search.salam
routes/users/index.salam
routes/users/[id].salam
routes/users/[id]/posts.salam
routes/news/([category])/[slug].salam
routes/news/latest.salam
routes/docs/([topic]).salam
routes/files/[...path].salam
routes/wiki/([...rest]).salam
routes/tags/[id].salam
routes/v2/users/index.salam
```

با `salam routes` ببینید کامپایلر از آن‌ها چه ساخته (ستون‌ها روش، نشانی، گونه‌ی ورودی، گونه‌ی خروجی و میان‌افزار هستند):

```
GET    /                         -            -> ساده           -
GET    /docs/:topic?             ارجاع موضوع  -> پژواک موضوع    -
GET    /files/*path              ارجاع پرونده -> پژواک پرونده   -
GET    /me                       -            -> کیست           -
GET    /news/:category?/:slug    ارجاع خبر    -> پژواک خبر      -
GET    /news/latest              -            -> ساده           -
GET    /search                   جستجو        -> پژواک جستجو    -
PATCH  /tags/:id                 تغییرنام     -> عنوان          -
GET    /users                    -            -> ساده           -
POST   /users                    -            -> ساده           -
GET    /users/:id                ارجاع کاربر  -> پژواک کاربر    -
DELETE /users/:id                ارجاع کاربر  -> -              -
GET    /users/:id/posts          ارجاع کاربر  -> پژواک کاربر    -
GET    /v2/users                 -            -> ساده           -
GET    /wiki/*rest?              ارجاع ویکی   -> پژواک ویکی     -
```

| فایل                                    | نشانی                    |
| --------------------------------------- | ------------------------ |
| `routes/index.salam`                    | `/`                      |
| `routes/users/index.salam`              | `/users`                 |
| `routes/users/[id].salam`               | `/users/:id`             |
| `routes/users/[id]/posts.salam`         | `/users/:id/posts`       |
| `routes/news/([category])/[slug].salam` | `/news/:category?/:slug` |
| `routes/docs/([topic]).salam`           | `/docs/:topic?`          |
| `routes/files/[...path].salam`          | `/files/*path`           |
| `routes/v2/users/index.salam`           | `/v2/users`              |

- نام هر بخش از حرف‌های ASCII، رقم، `-` و `_` است. در پروژه‌ی فارسی هم همین‌طور: پوشه‌ها و فایل‌های `routes/` با ASCII نوشته می‌شوند.
- `[name]` یک پارامتر است: یک بخش با هر متن. `([name])` بخش اختیاری است و `[...name]` باقی مسیر. هر دو پایین‌تر توضیح داده می‌شوند.
- `[api] prefix = "/api"` در `salam.toml` همه‌ی مسیرها را زیر `/api` می‌برد؛ `salam routes` آن‌وقت `/api/users` و مانند آن را فهرست می‌کند. نشانی‌های مستندات، سلامت و سنجه بیرون از پیشوند می‌مانند.
- نسخه یک پوشه است، `routes/v2/`؛ چیز دیگری لازم نیست.
- نام ثابت بر پارامتر برتری دارد: `routes/news/latest.salam` به `/news/latest` پاسخ می‌دهد، با اینکه `/news/:slug` هم می‌توانست جور شود. دو فایلی که به یک روش و مسیر پاسخ بدهند خطاست، E364 را پایین ببینید.
- مسیرها هنگام ساخت معلوم‌اند. کامپایلر ثبتشان می‌کند، برای هر کنترل‌کننده یک پوشاننده؛ `router.Get(...)`ای برای نوشتن نیست.

## روش‌ها {#methods}

در فایل مسیر، `pub func`ای که `Get`، `Post`، `Put`، `Patch` یا `Delete` نام دارد کنترل‌کننده‌ی همان روش HTTP است. املای فارسی‌شان `دریافت`، `ارسال`، `قراردادن`، `وصله` و `حذف` است. `routes/users/index.salam`:

```
// زبان: فارسی
همگانی تابع دریافت(_ری: درخواست): ساده:
    برگشت ساده { مسیر = "/users"، یادداشت = "فهرست" }
پایان

همگانی تابع ارسال(ری: درخواست): ساده:
    ری.تنظیم وضعیت(201)
    برگشت ساده { مسیر = "/users"، یادداشت = "ساخته شد" }
پایان
```

تابع‌های دیگر فایل کمکی‌اند: کمکیِ خصوصی باید یکی از کنترل‌کننده‌ها صدایش بزند (استفاده‌نشده E066 است) و فایلی که فقط کمکی دارد E360 است. یک فایل می‌تواند همه‌ی روش‌ها را تعریف کند؛ هر فایل `Get` خودش را دارد. کارهایی که سرور دور آن‌ها می‌کند:

- **HEAD** را `Get` جواب می‌دهد، با سرصفحه‌ها و بدون بدنه.
- **OPTIONS** با ۲۰۴ و سرصفحه‌ی `Allow` که روش‌های فایل را فهرست می‌کند جواب داده می‌شود.
- **هر روش دیگر** ۴۰۵ با همان سرصفحه‌ی `Allow` می‌گیرد.

```
curl -i -X OPTIONS localhost:8080/users
HTTP/1.1 204 No Content
Allow: GET, HEAD, POST, OPTIONS

curl -i -X PUT localhost:8080/users
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, POST, OPTIONS
{"error":{"status":405,"code":"method_not_allowed","lang":"fa","message":"این روش در این نشانی مجاز نیست","request_id":"8af2935c-10"}}

curl -i -X DELETE localhost:8080/users/7/posts
HTTP/1.1 405 Method Not Allowed
Allow: GET, HEAD, OPTIONS
```

نشانی‌ای که نه مسیری دارد و نه پرونده‌ای در `public/`، با همین شکل خطا ۴۰۴ و کد `not_found` می‌گیرد. وقتی `[api] cors` مبدأ صداکننده را فهرست کرده باشد، یک فراخوانی OPTIONS با `Access-Control-Request-Method` سرصفحه‌های `Access-Control-Allow-*` را هم می‌گیرد ([درس آغاز](/learn/api-start/#toml) را ببینید).

## شکل یک کنترل‌کننده {#handler}

هر کنترل‌کننده یک شکل دارد: یک پارامتر `req: Request`، یک نتیجه یا هیچ، و `throw` وقتی می‌تواند شکست بخورد. `routes/users/[id].salam`:

```
// زبان: فارسی
همگانی تابع دریافت(ری: درخواست): پژواک‌کاربر پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان ارجاع‌کاربر
    برگشت پژواک‌کاربر { مسیر = "/users/:id"، id = داده‌ها.id }
پایان

همگانی تابع حذف(ری: درخواست) پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان ارجاع‌کاربر
    سرچاپ "حذف شد"، داده‌ها.id
پایان
```

- کنترل‌کننده‌ای که `req` را نمی‌خواند آن را `_req` نام می‌گذارد (`_ری`)، همان قاعده‌ی همیشگی پارامتر استفاده‌نشده.
- کنترل‌کننده‌ای با امضای دیگر E361 است، با پیام `a handler takes one parameter, req: Request` (فارسی: `کنترل کننده یک پارامتر می گیرد، ری: درخواست`) و راهنمای `write 'pub func Get(req: Request): Result throw:'; name it _req when the handler does not read it`.
- نتیجه در قالبی که مشتری خواسته نوشته می‌شود، با وضعیت ۲۰۰. کنترل‌کننده‌ی بی‌نتیجه ۲۰۴ بدون بدنه جواب می‌دهد: `DELETE /users/7` بالا `HTTP/1.1 204 No Content` می‌دهد.
- گونه‌ی نتیجه یک ساختار `outputs/` است، یا `Vector` یا `api.Page` از آن، یا `str`، `int` یا `bool`. مدل، یا هر گونه‌ی دیگر، E363 است: `'Thing' cannot be a result; return a type of outputs/`. خروجی‌ها موضوع [درس داده](/learn/api-data/) هستند.
- `req.SetStatus(201)` وضعیت موفقیت دیگری می‌گذارد؛ فراخوانی‌ای که شکست بخورد از راه `throw` پاسخ می‌دهد ([خطاها](/learn/api-errors/)).
- کنترل‌کننده پروتکلش را نمی‌شناسد: همین تابع می‌تواند متد `rpc/` هم باشد ([پروتکل‌ها](/learn/api-protocols/)).

## آنچه یک Request می‌دهد {#request}

`Request` یک دستگیره روی یک فراخوانی است، پس `req` با مقدار پاس داده می‌شود و تنظیم‌گرهایش همان یک فراخوانی را عوض می‌کنند. میان‌افزار همین `req` را می‌گیرد. `routes/me.salam` چند چیز را می‌خواند:

```
// زبان: فارسی
همگانی تابع دریافت(ری: درخواست): کیست:
    ری.تنظیم سرصفحه("X-Served-By"، "news")
    برگشت کیست {
        کاربر = ری.سرصفحه("X-User")،
        زبان = ری.زبان()،
        پروتکل = ری.پروتکل()،
        شناسه دارد = ری.شناسه().طول() بزرگتر 0،
        نشانی کارخواه دارد = ری.کارخواه().طول() بزرگتر 0،
        نشست = ری.کوکی("session")،
    }
پایان
```

```
curl -i localhost:8080/me -H 'X-User: ada' -H 'Cookie: session=abc'
HTTP/1.1 200 OK
Content-Type: application/json
X-Served-By: news

{"کاربر":"ada","زبان":"fa","پروتکل":"http","شناسه دارد":true,"نشانی کارخواه دارد":true,"نشست":"abc"}
```

| فراخوانی                                         | چه می‌دهد                                                                                     |
| ------------------------------------------------ | --------------------------------------------------------------------------------------------- |
| `try req.Input() as T`                           | ورودیِ کاملاً سنجیده (بخش‌های بعد و [درس داده](/learn/api-data/))                               |
| `req.Auth() as T`                                | آنچه نزدیک‌ترین `Guard` زنجیره برگرداند ([میان‌افزار](/learn/api-middleware/))                |
| `req.Header("name")`                             | یک سرصفحه‌ی درخواست (روی gRPC فراداده)؛ وقتی نیست `""`                                        |
| `req.Cookie("name")`                             | یک کوکی (فقط HTTP)؛ وقتی نیست `""`                                                            |
| `req.Client()`                                   | نشانی مشتری                                                                                   |
| `req.Id()`                                       | شناسه‌ی درخواست، همان که در سرصفحه‌ی `X-Request-Id`، گزارش‌ها و پاسخ‌های خطا هست              |
| `req.Lang()`                                     | زبان این فراخوانی؛ `en` مگر آنکه `[api.i18n]` چیز دیگری بگوید ([خطاها](/learn/api-errors/))   |
| `req.T("key")`                                   | یک پیام `locales/` به آن زبان                                                                 |
| `req.Protocol()`                                 | `"http"`، `"grpc"` یا `"jsonrpc"`                                                             |
| `req.Context()`                                  | یک `ctx.Context` که در مهلت `[api] timeout` یا وقتی مشتری برود تمام می‌شود؛ به کار کند بدهیدش |
| `req.SetStatus(201)`                             | وضعیت موفقیت دیگر                                                                             |
| `req.SetHeader(name, value)`                     | یک سرصفحه‌ی پاسخ (روی gRPC فراداده‌ی پایانی)                                                  |
| `req.SetCookie(cookie)`، `req.ClearCookie(name)` | کوکی‌های پاسخ (فقط HTTP)                                                                      |
| `req.SetLang(lang)`                              | زبان پاسخ                                                                                     |
| `req.Raw()`                                      | `http.Context` خام، برای کنترل‌کننده‌ی کم‌پیش‌آمدی که پاسخش را خودش می‌نویسد                  |

کامپایلر `req.Input()` و `req.Auth()` را می‌شناسد: `T` در `req.Input() as T` باید گونه‌ای از `inputs/` باشد (E372) که به مسیر بخورد (E362، E367)، و آن در `req.Auth() as T` باید همان باشد که یک `Guard` زنجیره‌ی کنترل‌کننده برمی‌گرداند (E366).

`req.Raw()` راه خروج است برای رویدادهای فرستاده‌شده از سرور، WebSocket یا یک صفحه‌ی HTML. پس از صدا زدنش کنترل‌کننده پاسخ را خودش می‌نویسد و نتیجه ندارد؛ `salam routes` خروجی‌اش را `-` نشان می‌دهد. فایل `routes/page.salam` (در درخت بالا نیست) در فهرست با `-` برای ورودی و خروجی می‌آید:

```
// زبان: فارسی
واردسازی شبکه.اچ تی تی پی

همگانی تابع دریافت(ری: درخواست):
    اچ تی تی پی.اچ تی ام ال(ری.خام()، "<h1>سلام</h1>")
پایان
```

```
curl -i localhost:8080/page
HTTP/1.1 200 OK
Content-Type: text/html; charset=utf-8

<h1>سلام</h1>
```

## ورودی از کجا می‌آید {#input}

`req.Input() as T` هر فیلد `T` را با نامش، از سه جا و به این ترتیب پر می‌کند:

1. از مسیر، وقتی مسیر بخشی به همان نام دارد؛
2. بعد از رشته‌ی پرسمان، برای `Get` و `Delete`؛
3. یا از بدنه، برای `Post` و `Put` و `Patch`، که با `Content-Type` رمزگشایی می‌شود (JSON همیشه؛ قالب‌های دیگر را در [درس داده](/learn/api-data/) ببینید).

پارامتر مسیر به فیلدی با همان نام بدل می‌شود. `inputs/refs.salam` پروژه ورودی `[id]` را دارد:

```
// زبان: فارسی
همگانی ساختار ارجاع‌کاربر:
    همگانی id: صحیح
پایان
```

```
curl -s localhost:8080/users/7
{"مسیر":"/users/:id","id":7}

curl -s localhost:8080/users/7/posts
{"مسیر":"/users/:id/posts","id":7}

curl -s -i localhost:8080/users/abc
HTTP/1.1 400 Bad Request
{"error":{"status":400,"code":"invalid_param","lang":"fa","message":"یکی از پارامترهای نشانی معتبر نیست","request_id":"8af2935c-4"}}
```

فیلد مسیر باید `int`، `str` یا گونه‌ی سنجیده‌ای از آن‌ها باشد (گونه‌ای از `types/`، [درس داده](/learn/api-data/)). بخشی از مسیر که در ورودی فیلدی همنام ندارد E362 است: `input 'Find' has no field for the path segment 'id'`، با راهنمای `add a field named 'id' to the input, or rename the file`. ورودی `Get` یا `Delete` از رشته‌ی پرسمان می‌آید، پس فقط مقدارهای ساده، گونه‌های سنجیده و `Vector`ی از آن‌ها را نگه می‌دارد؛ فیلد ساختاری E367 است:

```
// زبان: فارسی
همگانی ساختار بازه:
    همگانی از: صحیح = 0
    همگانی تا: صحیح = 10
پایان

همگانی ساختار جستجو:
    همگانی بازه: بازه
پایان
```

```
خطا[خطا۳۶۷]: فیلد 'بازه' از ورودی GET نمی تواند در رشته پرس و جو فرستاده شود
  = راهنما: ورودی GET یا DELETE مقدارهای ساده، گونه های types/ و وکتورهای آن ها را نگه می دارد؛ بقیه را در بدنه POST، PUT یا PATCH بفرستید
```

رشته‌ی پرسمان فیلدهای `جستجو` در `routes/search.salam` را پر می‌کند و کلید تکراری یک `Vector` را:

```
// زبان: فارسی
همگانی ساختار جستجو:
    همگانی q: رشته
    همگانی limit: صحیح = 10
    همگانی tags: وکتور<رشته> = وکتور {}
پایان
```

```
curl -s 'localhost:8080/search?q=salam&limit=3&tags=a&tags=b'
{"q":"salam","حد":3,"برچسب":["a","b"]}

curl -s 'localhost:8080/search?q=salam'
{"q":"salam","حد":10,"برچسب":[]}

curl -s 'localhost:8080/search?limit=3'
{"error":{"status":422,"code":"validation_failed","lang":"fa","message":"یک فیلد معتبر نیست","request_id":"8af2935c-16","fields":[{"field":"q","code":"required","message":"Q الزامی است"}]}}

curl -s 'localhost:8080/search?q=a&limit=many'
{"error":{"status":422,"code":"validation_failed", ... "fields":[{"field":"limit","code":"type","message":"نوع Limit درست نیست"}]}}
```

فیلدی که پیش‌فرض دارد اختیاری است و فیلد بی‌پیش‌فرض الزامی (`q` بالا). کلید پرسمانی که ورودی ندارد نادیده گرفته می‌شود. بدنه هم همین‌طور خوانده می‌شود. `routes/tags/[id].salam` فیلد `id` را از مسیر و عنوان را از بدنه‌ی JSON می‌گیرد:

```
// زبان: فارسی
همگانی تابع وصله(ری: درخواست): عنوان پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان تغییرنام
    برگشت عنوان { id = داده‌ها.id، عنوان = داده‌ها.عنوان }
پایان
```

```
curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"عنوان":"خبر"}'
{"id":3,"عنوان":"خبر"}

curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"id":4,"عنوان":"خبر"}'
{"error":{"status":400,"code":"duplicate_key","lang":"fa","message":"یک فیلد در بیش از یک جا فرستاده شده است","request_id":"8af2935c-19"}}

curl -s -X PATCH localhost:8080/tags/3 -H 'Content-Type: application/json' -d '{"عنوان":"خبر","extra":1}'
{"error":{"status":422,"code":"validation_failed", ... "fields":[{"field":"extra","code":"unknown","message":"این فیلد پذیرفته نمی‌شود"}]}}

curl -s -i -X PATCH localhost:8080/tags/3 -H 'Content-Type: text/plain' -d 'x'
HTTP/1.1 415 Unsupported Media Type
```

کلیدی که در دو جا (مسیر و بدنه) فرستاده شود ۴۰۰ است، کلیدی که ورودی نمی‌شناسد ۴۲۲ با `unknown`، و نوع بدنه‌ای که سرور نتواند بخواند ۴۱۵. همه‌ی خطاهای فیلد جمع می‌شوند، برای هر فیلد یک پیام؛ [درس خطاها](/learn/api-errors/) کاملشان را نشان می‌دهد.

## بخش‌های اختیاری {#optional}

`([name])` یک بخش را اختیاری می‌کند، چه نام فایل باشد چه نام پوشه، پس می‌تواند وسط یک مسیر بنشیند. کامپایلر برای هر شکل یک مسیر مشخص ثبت می‌کند، پس جور شدن همچنان جست‌وجوی جدول است، و `salam routes` هر دو را در یک ردیف نشان می‌دهد (`/news/:category?/:slug`). فایل `routes/news/([category])/[slug].salam`:

```
// زبان: فارسی
همگانی تابع دریافت(ری: درخواست): پژواک‌خبر پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان ارجاع‌خبر
    برگشت پژواک‌خبر { مسیر = "/news/:category?/:slug"، دسته = داده‌ها.category، نشانه = داده‌ها.slug }
پایان
```

با این ورودی

```
// زبان: فارسی
همگانی ساختار ارجاع‌خبر:
    همگانی category: رشته = ""
    همگانی slug: رشته
پایان
```

```
curl -s localhost:8080/news/tech/hello
{"مسیر":"/news/:category?/:slug","دسته":"tech","نشانه":"hello"}

curl -s localhost:8080/news/hello
{"مسیر":"/news/:category?/:slug","دسته":"","نشانه":"hello"}

curl -s localhost:8080/news/latest
{"مسیر":"/news/latest","یادداشت":""}

curl -s -i localhost:8080/news/a/b/c
HTTP/1.1 404 Not Found
```

- وقتی دو بخش هست، هم `category` پر می‌شود هم `slug`. وقتی یکی هست، همان بخش الزامی (`slug`) را پر می‌کند و فیلد اختیاری پیش‌فرضش را نگه می‌دارد، پس به فیلد اختیاری پیش‌فرض بدهید.
- فایل ثابت بر پارامتر برتری دارد: `routes/news/latest.salam` به `/news/latest` پاسخ می‌دهد.
- `routes/docs/([topic]).salam` همین را با نام فایل نشان می‌دهد: `/docs` می‌دهد `{"مسیر":"/docs/:topic?","موضوع":""}` و `/docs/intro` می‌دهد `"موضوع":"intro"`.
- مستندات ساخته‌شده هر شکل را مسیر جدایی فهرست می‌کند (`/news/{category}/{slug}` و `/news/{slug}`).
- دو بخش اختیاری که به نشانی‌های یکسان بخورند E368 است: با `routes/docs/([a])/([b]).salam` نشانی `/docs/x` می‌تواند هر دو را بگیرد و کامپایلر می‌گوید `optional segments make '/docs/:b' and '/docs/:a' match the same addresses`، با راهنمای `keep one optional segment there, or make one of them required`.
- فقط شکل `([name])` هست. فایل یا پوشه‌ای به نام `[[name]]` E284 است: `'routes/docs/[[topic]].salam' is not a valid route file name`.
- پرانتز و کروشه در نام فایل در ویندوز، macOS و لینوکس مجازند، اما پوسته نقل‌قول می‌خواهد: `salam new route 'news/([category])'`.

## باقی مسیر {#rest}

`[...path]` باقی مسیر را، یک بخش یا بیشتر، می‌گیرد و فیلد ورودی `path` را بدون `/` آغازین پر می‌کند. `routes/files/[...path].salam` با ورودی `ارجاع‌پرونده` (فیلد `path: رشته`):

```
curl -s localhost:8080/files/a/b/c.txt
{"مسیر":"/files/*path","نشانی":"a/b/c.txt"}

curl -s -i localhost:8080/files
HTTP/1.1 404 Not Found

curl -s -i localhost:8080/files/
HTTP/1.1 404 Not Found
```

دست‌کم یک بخش باید باشد، پس `/files` پیدا نمی‌شود. `([...rest])` باقی اختیاری است: مسیر بدون آن هم جواب می‌دهد. در `routes/wiki/([...rest]).salam` با `rest: رشته = ""`:

```
curl -s localhost:8080/wiki
{"باقی":""}

curl -s localhost:8080/wiki/a/b
{"باقی":"a/b"}
```

مسیریاب باقی را به‌صورت متن جور می‌کند، پس ابزار درست برای یک سرور پرونده یا یک دریافت‌کننده‌ی همه‌چیز است. اگر متن نام یک پرونده است از `api.FileIn` (پایین‌تر) استفاده کنید که نامی را که از پوشه‌اش بیرون برود رد می‌کند.

## اسلش پایانی {#slash}

```
[api]
trailing_slash = "ignore"
```

`"ignore"` (پیش‌فرض) `/users/` را مثل `/users` جواب می‌دهد و `/users/7/` را مثل `/users/7`. `"redirect"` نشانی اسلش‌دار را با ۳۰۸ به نشانی بی‌اسلش می‌برد و رشته‌ی پرسمان را نگه می‌دارد:

```
curl -i 'localhost:8080/big/?a=1&b=2'
HTTP/1.1 308 Permanent Redirect
Location: /big?a=1&b=2
```

## پرونده‌ها: public/ و نتیجه‌ی پرونده {#public}

پوشه‌ای به نام `public/` کنار `main.salam` پرونده‌ها را همان‌طور که هستند سرو می‌کند: یک وب‌سایت، یک برنامه‌ی تک‌صفحه‌ای، تصویرها، یک بارگیری. GET یا HEADی که هیچ مسیری برنمی‌دارد از این پوشه جواب داده می‌شود، در `/` و بدون `[api] prefix`، پس مسیر همیشه بر پرونده برتری دارد. پروژه‌ی آزمونِ این قابلیت این‌ها را دارد:

```
public/index.html
public/app.svg
public/about/index.html
public/docs/index.html
public/private/plan.txt
routes/about.salam
routes/report.salam
routes/data/[...path].salam
```

```
salam routes
GET    /about         -      -> رشته                      stamp
GET    /data/*path    دارایی -> رابط برنامه.پاسخ پرونده   stamp
GET    /report        -      -> رابط برنامه.پاسخ پرونده   stamp
GET    /*             -      -> public/                   stamp
GET    /private/*     -      -> public/                   stamp, key
GET    /docs/*        -      -> public/                   -
```

```
curl -i localhost:8080/
HTTP/1.1 200 OK
Content-Type: text/html; charset=utf-8
Cache-Control: no-cache
ETag: "e-6b259e62"
Accept-Ranges: bytes
X-Stamp: yes

<h1>home</h1>

curl -i localhost:8080/about
HTTP/1.1 200 OK
Content-Type: application/json
"مسیر"

curl -i localhost:8080/docs
HTTP/1.1 308 Permanent Redirect
Location: /docs/

curl -i localhost:8080/none.txt
HTTP/1.1 404 Not Found
Content-Type: application/json
```

- پوشه با `index.html`اش پاسخ می‌دهد و هرگز فهرست نمی‌شود؛ بدون اسلش آخر با ۳۰۸ می‌رود. `/about` همان مسیر بالاست، چون مسیر بر پرونده‌ی `public/about/index.html` برتری دارد.
- نوع از نام پرونده می‌آید و `ETag` (با `[api] etag`) به `If-None-Match` ۳۰۴ می‌دهد. یک `Range` با ۲۰۶ و `Content-Range: bytes 0-4/774` جواب داده می‌شود. `Cache-Control: no-cache` باعث می‌شود مرورگر دوباره بپرسد و ۳۰۴ بگیرد؛ یک میان‌افزار `After` می‌تواند عمر بلندتری بگذارد.
- `salam build` کنار هر پرونده‌ی متنی (HTML، CSS، JavaScript، JSON، SVG، قلم‌ها و مانند آن، ۲۵۶ بایت یا بیشتر) نسخه‌های `.br`، `.zst` و `.gz` می‌نویسد و فقط وقتی نسخه کوچک‌تر باشد؛ نسخه‌ای که تازه‌تر از پرونده است دوباره نوشته نمی‌شود. سرور نسخه‌ای را می‌فرستد که `Accept-Encoding` ترجیح می‌دهد، با `Content-Encoding` و `Vary: Accept-Encoding` و نوع پرونده‌ی اصلی: برای `app.svg` (۷۷۴ بایت) نسخه‌ی Brotli ۱۲۹ بایت است. این نسخه‌ها در پوشه‌ی `public/` خودتان نوشته می‌شوند، پس تصمیم بگیرید سامانه‌ی نسخه‌بندی‌تان نگهشان دارد یا نه.
- نام‌هایی که با `.`، `\` یا `:` شروع شوند، مسیر بالاتر از پوشه (`/../salam.toml`، `/%2e%2e/salam.toml`)، اسلش دوتایی و پیوندهایی که از پوشه بیرون بروند همه ۴۰۴ هستند.
- پرونده‌ها مثل مسیرها از `[middleware]` می‌گذرند. در پروژه‌ی بالا `"*" = ["stamp"]` به هر پرونده یک سرصفحه می‌افزاید، `"/private" = ["key"]` یک پوشه را نگهبانی می‌کند (`/private/plan.txt` بدون کلید ۴۰۱ است و با کلید ۲۰۰) و `"/docs" = ["-stamp"]` یک نام را برمی‌دارد. کلیدی که برای پرونده‌ها قابل دنبال کردن نباشد، یا به هیچ مسیر و پرونده‌ای نخورد، E374 است.
- سرور `public/` را در پوشه‌ی کاری‌اش و بعد کنار فایل اجرایی‌اش می‌جوید. اگر هیچ‌کدام نداشته باشند، هنگام آغاز `salam: no public folder in ... or next to the program in ...; its files are not served` را چاپ می‌کند و ادامه می‌دهد.
- `salam test` هم `public/` را نصب می‌کند: `api.Call("GET", "/docs/index.html", "", "en")` پرونده را پیدا می‌کند.

کنترل‌کننده هم می‌تواند پرونده بفرستد. `api.File(path)` یک پرونده را می‌خواند، `api.FileIn(folder, name)` `name` را درون `folder` می‌خواند و نامی را که از آن بیرون برود رد می‌کند؛ هر دو وقتی پرونده نباشد خطا پرتاب می‌کنند و گونه‌ی نتیجه `api.FileResponse` است. گذاشتن `name` مرورگر را به بارگیری وامی‌دارد:

```
// زبان: فارسی
همگانی تابع دریافت(_ری: درخواست): رابط‌برنامه.پاسخ پرونده پرتاب خطا:
    ناپایا پ := تلاش رابط‌برنامه.پرونده("data/report.csv")
    پ.نام = "گزارش.csv"
    برگشت پ
پایان
```

```
curl -i localhost:8080/report
HTTP/1.1 200 OK
Content-Type: text/csv; charset=utf-8
Content-Disposition: attachment; filename="__________.csv"; filename*=UTF-8''%DA%AF%D8%B2%D8%A7%D8%B1%D8%B4.csv

curl -i localhost:8080/data/report.csv
HTTP/1.1 200 OK
Content-Type: text/csv; charset=utf-8
```

مسیر دوم `routes/data/[...path].salam` است که `try api.FileIn("data", args.path)` را برمی‌گرداند (در فارسی `تلاش رابط‌برنامه.پرونده پوشه("data"، داده‌ها.path)`). نامی مثل `../salam.toml` یا پرونده‌ای که نیست ۴۰۴ است.

## خطاهایی که کامپایلر برای مسیرها می‌دهد {#diagnostics}

`salam check` پیش از اجرای سرور پیدایشان می‌کند. `salam explain E360` برای هر کدام یک نمونه‌ی غلط و یک نمونه‌ی درست می‌دهد.

| کد   | پیام                                                                                                                                                    | راه‌حل                                                                                                          |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------- |
| E360 | `'routes/ping.salam' has no handler; add pub func Get, Post, Put, Patch or Delete` (در `rpc/`: `has no method; add a pub func that takes req: Request`) | تابعی را `Get`، `Post`، `Put`، `Patch` یا `Delete` نام بگذارید؛ فایل‌های کمکی را به `lib/` یا `services/` ببرید |
| E361 | `a handler takes one parameter, req: Request`                                                                                                           | `pub func Get(req: Request)` بنویسید؛ اگر نمی‌خوانیدش `_req`                                                    |
| E362 | `input 'Find' has no field for the path segment 'id'`، یا `path field 'id' must be int or str`                                                          | فیلدی همنام بخش بیفزایید؛ گونه‌اش `int`، `str` یا گونه‌ی سنجیده باشد                                            |
| E363 | `'Thing' cannot be a result; return a type of outputs/`                                                                                                 | یک خروجی، یک `Vector` یا `api.Page` از آن، `str`، `int`، `bool` یا هیچ برگردانید                                |
| E364 | `'GET /news' is answered by both 'routes/news.salam' and 'routes/news/index.salam'`                                                                     | برای روش و مسیر یک کنترل‌کننده نگه دارید؛ نام ثابت بر `[param]` برتری دارد، دو `[param]` نه                     |
| E366 | `req.Auth() as T needs a Guard in this chain that returns T`                                                                                            | در `[middleware]` میان‌افزاری را که `Guard`اش `T` برمی‌گرداند پیش از آن ببندید                                  |
| E367 | `field 'range' of a GET input cannot travel in a query string`                                                                                          | مقدارهای ساده و `Vector` بگذارید، یا داده را در بدنه‌ی `Post`، `Put` یا `Patch` بگیرید                          |
| E368 | `optional segments make '/docs/:b' and '/docs/:a' match the same addresses`                                                                             | آنجا یک بخش اختیاری نگه دارید                                                                                   |
| E372 | `req.Input() reads a type of inputs/; 'Thing' is not one`                                                                                               | ساختار را در `inputs/` اعلام کنید، برای هر فراخوانی یک ورودی                                                    |
| E284 | `'routes/docs/[[topic]].salam' is not a valid route file name`                                                                                          | حرف، رقم، `-` و `_` یا `[id]` و `[...rest]` و `([id])` به کار ببرید                                             |

اجرای واقعی E364 روی دو فایل که هر دو به `GET /news` پاسخ می‌دهند (در پروژه‌ی فارسی پیام فارسی است):

```
خطا[خطا۳۶۴]: به 'GET /news' هم 'routes/news.salam' و هم 'routes/news/index.salam' پاسخ می‌دهند
  = راهنما: برای این روش و مسیر یک کنترل کننده نگه دارید؛ نام ثابت بر [param] پیروز می‌شود، اما دو [param] نه
```

## جمع‌بندی {#summary}

| می‌خواهید                | بنویسید                                                                                                    |
| ------------------------ | ---------------------------------------------------------------------------------------------------------- |
| یک نشانی                 | یک فایل زیر `routes/`؛ `index.salam` پوشه‌اش است؛ `[api] prefix` جلویش می‌آید                              |
| یک روش                   | `pub func Get`، `Post`، `Put`، `Patch`، `Delete` با `(req: Request)`                                       |
| یک پارامتر               | `[id].salam` و فیلد ورودی‌ای به نام `id` (`int`، `str` یا گونه‌ی سنجیده)                                   |
| بخش اختیاری              | `([name])`، با پیش‌فرض روی فیلد ورودی                                                                      |
| باقی مسیر                | `[...path]` (یک بخش یا بیشتر)، `([...rest])` (صفر یا بیشتر)                                                |
| پرسمان و بدنه            | همان ساختار ورودی: پرسمان برای `Get` و `Delete`، بدنه برای `Post` و `Put` و `Patch`؛ کلید در دو جا ۴۰۰ است |
| یک وضعیت                 | `req.SetStatus(201)`؛ بی‌نتیجه ۲۰۴ است                                                                     |
| HEAD، OPTIONS، ۴۰۵       | خودکار، از روی روش‌هایی که فایل تعریف کرده؛ `Allow` فهرستشان می‌کند                                        |
| قاعده‌ی اسلش             | `[api] trailing_slash = "ignore"` یا `"redirect"`                                                          |
| پرونده‌های ایستا         | پوشه‌ی `public/`؛ مسیرها برنده‌اند؛ با `[middleware]` نگهبانی‌اش کنید                                      |
| یک پرونده از کنترل‌کننده | `api.File` یا `api.FileIn`، با نتیجه‌ی `api.FileResponse`                                                  |
| پاسخ خودتان              | `req.Raw()`، بعد خودتان بنویسید و هیچ برنگردانید                                                           |

گام بعد: [ورودی، خروجی و گونه‌ها](/learn/api-data/)، که می‌گوید یک فیلد چه می‌تواند داشته باشد و نتیجه چطور نوشته می‌شود.
