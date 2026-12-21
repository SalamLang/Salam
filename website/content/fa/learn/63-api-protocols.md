---
title: پروتکل‌ها و قالب‌ها: JSON، پروتوباف، gRPC و JSON-RPC
part: پروژه‌های API
summary: یک پروژه‌ی API را به چند شیوه صدا بزنید: قالب بدنه را با [api] formats برگزینید، پروتوباف را روی HTTP ساده سرو کنید، با پوشه‌ی rpc نشانی gRPC و JSON-RPC بسازید، شماره‌ی فیلدهای پروتوباف را در rpc.lock نگه دارید، نگاشت خطاها را بشناسید و فشرده‌سازی را تنظیم کنید
seo_title: پروتکل‌های API در سلام: JSON، msgpack، XML، پروتوباف، gRPC، JSON-RPC و فشرده‌سازی | درس
description: چگونه پروژه‌ی API سلام بیش از یک پروتکل را می‌فهمد: [api] formats (json، msgpack، xml، form، csv، protobuf)، مذاکره‌ی محتوا با 406 و 415، پوشه‌ی rpc برای gRPC و JSON-RPC 2.0، پرونده‌ی rpc.lock و پرونده‌ی .proto، جدول خطاها، فشرده‌سازی gzip و brotli و zstd و کدهای E360، E363، E364، E375 و E376.
keywords:
lead: گرداننده هیچ‌وقت بایت نمی‌بیند. req.Input() را می‌خواند و یک مقدار برمی‌گرداند، و لبه‌ی برنامه تصمیم می‌گیرد آن مقدار چگونه سفر کند: به‌صورت JSON، پروتوباف روی HTTP ساده، پیام gRPC یا فراخوانی JSON-RPC. این درس همه‌ی قالب‌ها و پروتکل‌هایی را که چارچوب می‌شناسد با درخواست و پاسخ واقعی نشان می‌دهد، همراه با پرونده‌ای که شماره‌ی فیلدهای پروتوباف را ثابت نگه می‌دارد، نگاشت خطاها و شیوه‌ی انتخاب فشرده‌سازی.
---

## یک گرداننده، چند پروتکل {#why}

پروژه‌ی API (`type = "api"`، [درس نخست](/learn/api-start/)) گرداننده‌هایش را فقط یک بار می‌نویسد. شکل بایت‌ها در لبه تعیین می‌شود: با قالب بدنه و با پروتکل فراخوانی. ورودی‌ها، خروجی‌ها، اعتبارسنجی، میان‌افزار، خطاها و زبان‌ها ([داده](/learn/api-data/)، [خطاها](/learn/api-errors/)، [میان‌افزار](/learn/api-middleware/)) برای همه یکسان کار می‌کنند. گرداننده‌ها در دو پوشه‌اند:

- `routes/`: با متد و مسیر صدا زده می‌شود (`POST /users`). قالب‌ها: پیش‌فرض JSON و هر چه در `[api] formats` بنویسید.
- `rpc/`: با نام صدا زده می‌شود (`Users.یافتن`). پروتکل‌ها: JSON-RPC 2.0 روی HTTP و gRPC روی HTTP/2.

پروژه می‌تواند هر دو را داشته باشد. هر دو `services` یکسان را با ورودی و خروجی یکسان صدا می‌زنند، پس منطق یک بار نوشته می‌شود و گرداننده در هر پوشه چند خط است. مثال‌های زیر از پروژه‌ای است که `salam init --type=api --rpc --lang=fa shopfa` می‌نویسد (درخت آن در درس [ابزارها](/learn/api-tools/) هست)؛ فقط `salam.toml` عوض می‌شود.

## قالب بدنه: [api] formats {#formats}

```
[api]
formats = ["json", "msgpack", "xml", "form", "csv", "protobuf"]
```

| قالب       | Content-Type و Accept                                      | ورودی            | خروجی                              |
| ---------- | ---------------------------------------------------------- | ---------------- | ---------------------------------- |
| `json`     | `application/json`                                         | بله              | بله                                |
| `msgpack`  | `application/msgpack`                                      | بله              | بله                                |
| `xml`      | `application/xml`                                          | بله              | بله                                |
| `form`     | `application/x-www-form-urlencoded`، `multipart/form-data` | بله              | خیر                                |
| `csv`      | `text/csv`                                                 | خیر              | `وکتور` یا `api.Page` از اقلام تخت |
| `protobuf` | `application/x-protobuf`، `application/protobuf`           | POST، PUT، PATCH | بله                                |

- `json` همیشه روشن و پیش‌فرض است، چه در فهرست بنویسید چه ننویسید.
- بدنه‌ی درخواست با `Content-Type` خوانده می‌شود؛ نوعی که در فهرست نیست پاسخ 415 `unsupported_media_type` می‌گیرد. پاسخ با `Accept` کدگذاری می‌شود؛ وقتی هیچ‌کدام از موارد سرآیند نخواند، پاسخ 406 `not_acceptable` است.
- نامی که در جدول نیست خطای E376 است.

یک مسیر که به چهار شیوه خواسته شده است (پیش از آن سه کاربر ساخته شده بود):

```
$ curl -s localhost:8080/users/1
{"id":1,"نام":"کاربر 1","رایانامه":"u1@example.com"}
$ curl -s localhost:8080/users/1 -H 'Accept: application/xml'
<?xml version="1.0" encoding="UTF-8"?>
<response><id>1</id><نام>کاربر 1</نام><رایانامه>u1@example.com</رایانامه></response>
$ curl -s localhost:8080/users -H 'Accept: text/csv'
id,نام,رایانامه
1,کاربر 1,u1@example.com
2,کاربر 2,u2@example.com
3,کاربر 3,u3@example.com
$ curl -s localhost:8080/users/1 -H 'Accept: application/msgpack' | xxd
00000000: 83a2 6964 01a6 d986 d8a7 d985 acda a9d8  ..id............
00000010: a7d8 b1d8 a8d8 b120 31b0 d8b1 d8a7 db8c  ....... 1.......
00000020: d8a7 d986 d8a7 d985 d987 ae75 3140 6578  ...........u1@ex
```

بدنه‌ها هم همین‌طور فرستاده می‌شوند. این سه درخواست سه کاربر می‌سازند (در پروژه‌ی فارسی نام کلیدها فارسی است):

```
$ curl -s localhost:8080/users -H 'Content-Type: application/json' -d '{"نام":"سارا","رایانامه":"sara@example.com","گذرواژه":"salam-salam-12"}'
$ curl -s localhost:8080/users --data-urlencode 'نام=فرم' --data-urlencode 'رایانامه=f@example.com' --data-urlencode 'گذرواژه=salam-salam-99'
{"id":4,"نام":"فرم","رایانامه":"f@example.com"}
$ curl -s localhost:8080/users -H 'Content-Type: application/xml' -d '<user><نام>علی</نام><رایانامه>ali@example.com</رایانامه><گذرواژه>salam-salam-12</گذرواژه></user>'
{"id":1,"نام":"علی","رایانامه":"ali@example.com"}
```

`curl -d` بدنه را با `application/x-www-form-urlencoded` می‌فرستد، یعنی قالب `form`. در پروژه‌ای که `form` را فهرست نکرده همین فرمان رایج‌ترین خطای شروع است، 415:

```
$ curl -s -i localhost:8080/users -d '{"نام":"سارا"}'
HTTP/1.1 415 Unsupported Media Type
{"error":{"status":415,"code":"unsupported_media_type","lang":"fa","message":"این نوع محتوا پشتیبانی نمی‌شود","request_id":"8aeb087c-1"}}
$ curl -s -i localhost:8080/users/1 -H 'Accept: image/png'
HTTP/1.1 406 Not Acceptable
{"error":{"status":406,"code":"not_acceptable","lang":"fa","message":"پاسخی در قالب خواسته‌شده نمی‌توان داد","request_id":"8ae6e5b6-8"}}
```

نام ناشناس در تنظیم، بررسی را نگه می‌دارد: `formats = ["json", "protobuff"]` این را می‌دهد:

```
خطا[خطا۳۷۶]: formats در [api] قالبی به نام 'protobuff' ندارد
 --> ./salam.toml:9:1
  = راهنما: قالب ها json، msgpack، xml، form، csv و protobuf هستند
```

## بارگذاری و پرونده {#files}

دو نوع بدنه‌ی دیگر نام قالب نمی‌خواهند. بدنه‌ی چندبخشی که پرونده دارد در فیلد ورودی از نوع `api.Upload` (`رابط‌برنامه.بارگذاری`) خوانده می‌شود؛ این نوع نام پرونده، نوع محتوا، اندازه و بایت‌ها را نگه می‌دارد. `[api] upload_limit` اندازه‌ی یک پرونده را محدود می‌کند و پرونده‌ی بزرگ‌تر خطای فیلد `too_large` است. گرداننده‌ای که نوع نتیجه‌اش `api.FileResponse` (`رابط‌برنامه.پاسخ پرونده`) است به‌جای مقدار، پرونده برمی‌گرداند:

```
همگانی تابع دریافت(_ری: درخواست): رابط‌برنامه.پاسخ پرونده پرتاب خطا:
    ناپایا پ := تلاش رابط‌برنامه.پرونده("data/report.csv")
    پ.نام = "گزارش.csv"
    برگشت پ
پایان
```

پرونده‌ای که نیست همان پاسخ 404 معمولی است. `api.FileIn(dir, name)` (`رابط‌برنامه.پرونده پوشه`) نامی را که از کلاینت رسیده در همان پوشه نگه می‌دارد. پرونده با `Range`، `ETag` و 304 فرستاده می‌شود، از نسخه‌ی فشرده‌اش وقتی باشد، و وقتی نام دانلود گذاشته باشید با `Content-Disposition: attachment`. `salam routes` چنین مسیری را با `-> api.FileResponse` چاپ می‌کند. متد rpc نمی‌تواند آن را برگرداند (E363) و سند OpenAPI پاسخ را دودویی می‌نویسد.

بارگذاری بزرگ لازم نیست در حافظه بنشیند. یک بار `http.SetSpoolThreshold(bytes)` از `net.http` را صدا بزنید (مثلاً در `آغاز`): بدنه‌ی درخواستی که از این اندازه بزرگ‌تر باشد هم‌زمان با رسیدن در یک پرونده‌ی موقت نوشته می‌شود، و بخش‌های پرونده‌ی یک بدنه‌ی چندبخشی هم همین‌طور. `http.SetSpoolDir(dir)` پوشه را برمی‌گزیند و در غیر این صورت پوشه‌ی موقت سیستم به کار می‌رود. آن‌گاه `OnDisk()` در `api.Upload` درست است و `path` مقدار دارد، و `Save(path)` به‌جای کپی بایت‌ها پرونده را جابه‌جا می‌کند؛ پرونده‌های موقت وقتی کنترل‌گر برمی‌گردد پاک می‌شوند. `http.SetRouteMaxBody("/upload", bytes)` حد بدنه‌ی یک پیشوند مسیر را تعیین می‌کند و پیش از خواندن هر بایت با `Content-Length` سنجیده می‌شود، پس بدنه‌ی بزرگ‌تر همان لحظه ۴۱۳ می‌گیرد. ذخیره روی دیسک به‌طور پیش‌فرض خاموش است. بارگذاری ۶۰ مگابایتی به سروری که آن را خاموش داشت به ۱۷۶ مگابایت حافظه رسید؛ با آستانه‌ی ۱ مگابایت اوج ۱٫۸ مگابایت ماند، برای بارگذاری ۱ گیگابایتی هم (لینوکس x64، ساخت بومی، `curl -F`).

## پروتوباف روی HTTP ساده {#protobuf-http}

`formats = ["protobuf"]` همان پیام‌های gRPC را بی‌نیاز از پوشه‌ی `rpc/` می‌خواند و می‌نویسد. ورودی هر مسیر POST، PUT و PATCH و نتیجه‌ی هر مسیر پیام می‌شوند و شماره‌ی فیلدهایشان از `rpc.lock` می‌آید (پایین‌تر). درخواست و پاسخ `POST /users` با بایت‌هایی که `printf` می‌نویسد (فیلد ۱ نام، ۲ رایانامه، ۴ گذرواژه؛ هر متن با طولش شروع می‌شود):

```
$ printf '\012\010سارا\022\020sara@example.com\042\016salam-salam-12' | \
    curl -s -D h.txt -o b.bin localhost:8080/users \
    -H 'Content-Type: application/x-protobuf' -H 'Accept: application/x-protobuf' --data-binary @-
$ head -1 h.txt
HTTP/1.1 201 Created
$ xxd -p b.bin
08011208d8b3d8a7d8b1d8a71a1073617261406578616d706c652e636f6d
```

پاسخ این‌طور خوانده می‌شود: `08 01` فیلد ۱ (`id`) برابر ۱ است، `12 08 ...` فیلد ۲ (نام، هشت بایت UTF-8 برای «سارا») و `1a 10 sara@...` فیلد ۳ (رایانامه). نکته‌ها:

- نتیجه‌ای که ساختار نیست بسته‌بندی می‌شود، چون پروتوباف فقط پیام دارد: `Vector<UserView>` می‌شود `UserViewList { repeated UserView items = 1; }` و `رشته`، `صحیح`، `صحیح۶۴`، `منطقی` و `اعشار` می‌شوند `StringValue`، `Int32Value`، `Int64Value`، `BoolValue` و `DoubleValue` با فیلد `value = 1` (بایت‌های `google/protobuf/wrappers.proto`).
- پاسخ خطا همیشه JSON است، هر چه `Accept` بگوید. ثبت دوباره‌ی همین کاربر `422` با `Content-Type: application/json` و خطای فیلد `taken` می‌دهد.
- proto3 مقدار صفر نمی‌فرستد، پس فیلد لازمی که جا بیفتد `""`، ۰ یا `false` خوانده می‌شود. برای ردکردنش گونه‌ی اعتبارسنجی‌شده بگذارید ([درس داده](/learn/api-data/))؛ قاعده‌ها روی ورودی پروتوباف هم اجرا می‌شوند و گذرواژه‌ی کوتاه همان 422 `length` است که در JSON.
- فیلدی که مسیر پرش می‌کند (`PUT /users/:id`) می‌تواند در بدنه نباشد؛ اگر در هر دو جا بیاید `duplicate_key` است.
- بدنه‌ای که نیمه‌کاره بریده شود، طولی بیش از انتهایش اعلام کند، بایت صفر در رشته داشته باشد یا بیش از ۳۲ پیام تودرتو باشد 400 `malformed_body` است. درخواستی با `\012\004Sa` (چهار بایت وعده، دو بایت فرستاده) دقیقاً همین است.
- `نویسه` مثل رشته می‌رود. مسیری با ورودی `api.Upload` بدنه‌ی پروتوباف نمی‌پذیرد (415).
- `[api.output]` (`keys`، `envelope`، `omit_empty`) فقط قالب‌های متنی را شکل می‌دهد، نه پروتوباف را.
- گونه‌ای که شکل پروتوباف ندارد، مثل `Vector<Vector<int>>`، هنگام بررسی E375 است: `'وکتور<وکتور<صحیح>>' شکل پروتوباف ندارد`، با خط گرداننده.

## پوشه‌ی rpc: gRPC و JSON-RPC {#rpc-folder}

هر چه در `rpc/` است با نام صدا زده می‌شود. هر پرونده یک سرویس است و نامش از نام پرونده می‌آید (`users.salam` می‌شود `Users` و `user_accounts` می‌شود `UserAccounts`)؛ هر `همگانی تابع` که `ری: درخواست` بگیرد یک متد است، با همان شکل گرداننده‌ی مسیرها:

```
همگانی تابع یافتن(ری: درخواست): نمای‌کاربر پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان ارجاع‌کاربر
    برگشت تلاش سرویس.یافتن(داده‌ها.id)
پایان

همگانی تابع ساختن(ری: درخواست): نمای‌کاربر پرتاب خطا:
    داده‌ها := تلاش ری.داده() برگردان ساخت‌کاربر
    برگشت تلاش سرویس.ساختن(داده‌ها)
پایان
```

ورودی پیام درخواست و خروجی پیام پاسخ است. `req.Header` (`ری.سرصفحه`) فراداده را می‌خواند و `req.SetHeader` (`ری.تنظیم سرصفحه`) فراداده‌ی پایانی می‌نویسد. تنظیم‌ها زیر `[rpc]` هستند:

```
[rpc]
package = "shopfa.v1"
transports = ["jsonrpc", "grpc"]
port = 50051
jsonrpc_path = "/rpc"
```

- `package`: بسته‌ی پروتوباف؛ پس مسیر gRPC متد `Users.یافتن` در این پروژه `/shopfa.v1.Users/Yaftn_86558394` است (نام ASCII، بخش «پرونده‌ی .proto» را ببینید).
- `transports`: `"jsonrpc"` و `"grpc"`. بی این کلید فقط JSON-RPC روشن است.
- `port`: درگاه gRPC (پیش‌فرض ۵۰۰۵۱) که متغیر محیطی `GRPC_PORT` رویش می‌نشیند. JSON-RPC روی درگاه HTTP پاسخ می‌دهد، پس `PORT=0` درگاه gRPC را جابه‌جا نمی‌کند.
- `jsonrpc_path`: جایی که JSON-RPC گوش می‌دهد (پیش‌فرض `/rpc`).

میان‌افزار با کلیدهای `"rpc:Users"` و `"rpc:Users.ساختن"` به متدها می‌رسد و `salam routes` آن‌ها را پس از مسیرها می‌آورد:

```
$ salam routes
POST   /sessions      داده ورود      -> نمای نشست                      rate_limit
GET    /users         جستجوی کاربران -> رابط برنامه.برگه<نمای کاربر>   rate_limit
POST   /users         ساخت کاربر     -> نمای کاربر                     rate_limit
GET    /users/:id     ارجاع کاربر    -> نمای کاربر                     rate_limit
DELETE /users/:id     ارجاع کاربر    -> -                              rate_limit, auth
rpc    Users.ساختن    ساخت کاربر     -> نمای کاربر                     rate_limit
rpc    Users.یافتن    ارجاع کاربر    -> نمای کاربر                     rate_limit
```

دو بررسی از این پوشه نگهبانی می‌کنند. پرونده‌ی بی‌متد E360 است (`'rpc/users.salam' متدی ندارد؛ یک تابع همگانی تعریف کنید که ری: درخواست بگیرد`). پوشه‌ی پرونده جزو نام نیست، پس `rpc/users.salam` و `rpc/admin/users.salam` یک سرویس‌اند و این E364 است: `به 'rpc UserList' هم 'rpc/admin/user_list.salam' و هم 'rpc/user-list.salam' پاسخ می دهند`. متدی که ورودی یا نتیجه ندارد پیام تهی می‌گیرد، پس `پینگ` در `salam new rpc Orders` (بی ورودی و بی نتیجه) روی gRPC هم سرو می‌شود.

## JSON-RPC 2.0 {#jsonrpc}

نام متد `Service.Method` است، پارامترها ورودی‌اند و نتیجه خروجی است. درخواست‌ها به `POST /rpc` می‌روند:

```
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":1,"method":"Users.ساختن","params":{"نام":"سارا","رایانامه":"sara@example.com","گذرواژه":"salam-salam-12"}}'
{"jsonrpc":"2.0","result":{"id":1,"نام":"سارا","رایانامه":"sara@example.com"},"id":1}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":2,"method":"Users.یافتن","params":{"id":9}}'
{"jsonrpc":"2.0","error":{"code":-32004,"message":"کاربری با این شناسه نیست","data":{"status":404,"code":"user_not_found","lang":"fa","message":"کاربری با این شناسه نیست","request_id":"8ae53434-7"}},"id":2}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":3,"method":"Users.Find","params":{"id":1}}'
{"jsonrpc":"2.0","error":{"code":-32601,"message":"این متد وجود ندارد","data":{"status":404,"code":"method_not_found","lang":"fa","message":"این متد وجود ندارد","request_id":"8ae53434-8"}},"id":3}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":5,"method":"Users.ساختن","params":{"نام":"سارا","رایانامه":"sara@example.com"}}' -H 'Accept-Language: fa'
{"jsonrpc":"2.0","error":{"code":-32602,"message":"یک فیلد معتبر نیست","data":{"status":422,"code":"validation_failed","lang":"fa","message":"یک فیلد معتبر نیست","request_id":"8aeb087c-4","fields":[{"field":"گذرواژه","code":"required","message":"گذرواژه الزامی است"}]}},"id":5}
```

- `error.message` پیام ترجمه‌شده است و `error.data` کل شیء خطای [درس خطاها](/learn/api-errors/) را دارد (`status`، `code`، `lang`، `fields`). زبان از `Accept-Language` و تنظیم‌های `[api.i18n]` می‌آید، مثل مسیرها.
- دسته آرایه‌ای از درخواست‌هاست و با آرایه پاسخ داده می‌شود. درخواست بی `id` اعلان است و پاسخ نمی‌گیرد: دسته‌ای از دو درخواست که یکی اعلان باشد یک عنصر برمی‌گرداند.
- بدنه‌ای که JSON نیست `-32700` است، با 400 `malformed_body` در `data` و `"id":null`. `GET /rpc` همان 404 معمولی است: فقط POST فراخوانی است.
- نقطه‌ی JSON-RPC بدنه را همان‌طور که هست می‌خواند: برخلاف مسیرها `Content-Encoding` را باز نمی‌کند و `Content-Type` هم نمی‌خواهد.
- در پروژه‌ی فارسی نام سرویس از نام پرونده است (`users.salam` می‌شود `Users`) و نام متد همان نام تابع است؛ پس `Users.Find` در بالا ناشناخته است و `Users.یافتن` درست است.

## gRPC {#grpc}

gRPC روی درگاه خودش و HTTP/2 اجرا می‌شود و `std/grpc` سرویسش می‌دهد. سرور هنگام شروع هر دو خط را چاپ می‌کند و با SIGTERM یا SIGINT دیگر اتصال تازه نمی‌گیرد، می‌گذارد فراخوانی‌های در حال اجرا تمام شوند (تا ده ثانیه)، درگاه gRPC را می‌بندد و بعد `Stop()` (`توقف()`) شما را صدا می‌زند:

```
$ PORT=0 HOST=127.0.0.1 GRPC_PORT=50097 ./shopfa
listening on http://127.0.0.1:46279
grpc listening on port 50097
```

هر کلاینت gRPC کار می‌کند. بدون آن هم `curl` این پروتکل را می‌گوید: پیام gRPC یک بایت صفر، طول چهاربایتی و بایت‌های پروتوباف است. `08 01` یعنی «فیلد ۱ برابر ۱»، همان `id` در `ارجاع‌کاربر`:

```
$ printf '\000\000\000\000\002\010\001' | curl -s --http2-prior-knowledge \
    -H 'content-type: application/grpc' --data-binary @- \
    http://127.0.0.1:50097/shopfa.v1.Users/Yaftn_86558394 -D - | strings
HTTP/2 200
content-type: application/grpc+proto
grpc-accept-encoding: identity,gzip
sara@example.comgrpc-status: 0
x-request-id: 8aeb087c-6
content-language: fa
```

پیام پاسخ پس از سرآیندها می‌آید و `grpc-status: 0` پایان است. فراخوانی ناموفق پیام ندارد، فقط تریلر دارد. زبان از فراداده‌ی `accept-language` می‌آید و `content-language` می‌گوید کدام به کار رفته:

```
$ printf '\000\000\000\000\002\010\143' | curl -s --http2-prior-knowledge \
    -H 'content-type: application/grpc' -H 'accept-language: fa' --data-binary @- \
    http://127.0.0.1:50097/shopfa.v1.Users/Yaftn_86558394 -D - -o /dev/null
HTTP/2 200
content-type: application/grpc+proto
grpc-status: 5
grpc-message: %DA%A9%D8%A7%D8%B1%D8%A8%D8%B1%DB%8C %D8%A8%D8%A7 ...
content-language: fa
grpc-status-details-bin: CAUSLNqp2KfYsdio2LHbjCDYqNinINin24zZhiDYtNmG2KfYs9mHINmG24zYs9iq...
```

- `grpc-message` پیام ترجمه‌شده است، با درصدکدگذاری که پروتکل می‌خواهد (بایت‌های `%DA%A9...` همان متن UTF-8‌اند).
- `grpc-status-details-bin` یک `google.rpc.Status` است: خطاهای فیلد در `google.rpc.BadRequest` می‌روند (برای هر فیلد یک تخلف) و کد و زبان در `google.rpc.ErrorInfo` و `google.rpc.LocalizedMessage`. درخواست تهی به `Users/Create` به فارسی با `grpc-status: 3` (`INVALID_ARGUMENT`) و سه تخلف تمام می‌شود.
- متد ناشناس `grpc-status: 12` است با `grpc-message: unknown method /shop.v1.Users/Nope`. پیامی که وسط راه قطع شود وضعیت 13 با `the request ended in the middle of a message` می‌گیرد.
- فشرده‌سازی هر پیام (`grpc-encoding: gzip`) بخشی از `std/grpc` است و با `grpc-accept-encoding: identity,gzip` اعلام می‌شود.

## پرونده‌ی .proto {#proto}

کلاینت‌های زبان‌های دیگر طرح (schema) را می‌خواهند. `salam build --proto=FILE` پرونده‌ی `.proto` هر سرویس را می‌نویسد، و مسیرها را هم وقتی `protobuf` در `formats` باشد. این پرچم پروژه را برای همین رایانه می‌سازد و برنامه را یک بار اجرا می‌کند تا پرونده را بنویسد ([همه‌ی پرچم‌های ساخت](/learn/api-tools/) در درس بعد است). خروجی پروژه‌ی فارسی:

```
$ salam build --proto=shopfa.proto
$ cat shopfa.proto
syntax = "proto3";

package shopfa.v1;

service Users {
  // یافتن
  rpc Yaftn_86558394(Arjaa_karbr_ff5e0c31) returns (Nmay_karbr_7b11c6dc);
  // ساختن
  rpc Sakhtn_6c48bd1e(Sakht_karbr_f2dde4fd) returns (Nmay_karbr_7b11c6dc);
}

message Arjaa_karbr_ff5e0c31 {
  // ارجاع‌کاربر
  int32 id = 1;
}

message Nmay_karbr_7b11c6dc {
  // نمای‌کاربر
  int32 id = 1;
  string field_2 = 2 [json_name = "نام"];
  string field_3 = 3 [json_name = "رایانامه"];
}

message Sakht_karbr_f2dde4fd {
  // ساخت‌کاربر
  string field_1 = 1 [json_name = "نام"];
  string field_2 = 2 [json_name = "رایانامه"];
  optional int32 field_3 = 3 [json_name = "سن"];
  string field_4 = 4 [json_name = "گذرواژه"];
}
```

نگاشت گونه‌ها: `رشته` به `string`، `صحیح` به `int32`، `صحیح۶۴` به `int64`، `اعشار` به `double`، `منطقی` به `bool`، `وکتور` به `repeated`، `نگاشت` با کلید ساده به `map`، ساختار به پیام، شمارشی به `string` با نام عضو، `api.Page<T>` به `TPage` و فیلد دارای مقدار پیش‌فرض (یا `T?`) به `optional`. گونه‌ی اعتبارسنجی‌شده همان گونه‌ی پایه‌اش است و بررسی‌ها در سرور می‌مانند. وقتی `protobuf` در `formats` باشد پرونده بالای هر پیام مسیرش را هم می‌نویسد، مثل `// POST /users takes CreateUser and returns UserView`.

## rpc.lock: شماره‌هایی که عوض نمی‌شوند {#lock}

شماره‌ی فیلد پروتوباف هرگز نباید عوض شود، پس کامپایلر شماره‌ها را در `rpc.lock` کنار `salam.toml` نگه می‌دارد. وقتی gRPC یا `protobuf` روشن باشد، هر بررسی یا ساخت آن را می‌نویسد. **آن را کامیت کنید.** بدونش شماره‌ها دوباره و به ترتیب فیلدها داده می‌شوند. هر خط `Message.field = number type` است، با گونه‌ی پروتوباف، تا تغییر گونه بدون منبع قدیمی پیدا شود:

```
ساخت‌کاربر.نام = 1 string
ساخت‌کاربر.رایانامه = 2 string
ساخت‌کاربر.سن = 3 int32
ساخت‌کاربر.گذرواژه = 4 string
```

فیلد `سن` را از ورودی بردارید، `تلفن: رشته = ""` را اضافه کنید و `salam check .` را اجرا کنید:

```
ساخت‌کاربر.نام = 1 string
ساخت‌کاربر.رایانامه = 2 string
ساخت‌کاربر.سن = 3 int32 reserved
ساخت‌کاربر.گذرواژه = 4 string
ساخت‌کاربر.تلفن = 5 string
```

- فیلد تازه کوچک‌ترین شماره‌ی آزاد را می‌گیرد. شماره‌ی فیلد برداشته‌شده به‌صورت `reserved` می‌ماند و دیگر داده نمی‌شود.
- جابه‌جاکردن فیلدهای یک ساختار یا اضافه‌کردن فیلد هیچ کلاینتی را نمی‌شکند. تغییر نام ساختار پیام تازه‌ای می‌سازد که شماره‌هایش از ۱ شروع می‌شود.
- تغییر گونه‌ای که روی سیم سازگار نباشد E375 است. `UserRef.id = 1 string` را در پرونده‌ی قفل بگذارید در حالی که فیلد `صحیح` است:

```
خطا[خطا۳۷۵]: گونه فیلد 'UserRef.id' عوض شده است؛ کلاینت های پروتوباف آن را اشتباه می خوانند
 --> ./rpc.lock:1:1
  = راهنما: پیش تر string بود و اکنون int32 است؛ گونه قبلی را نگه دارید، یا نام تازه ای به فیلد بدهید تا شماره تازه بگیرد
```

نام‌ها در پرونده‌ی `.proto` ASCII هستند. در پروژه‌ی فارسی هر سرویس، متد یا پیام که نامش شناسه‌ی ASCII نباشد با حرف لاتین نوشته می‌شود و پس از آن `_` و هشت رقم هگز می‌آید (هش ۳۲بیتی FNV-1a از متن UTF-8)، و نام واقعی در توضیح است؛ فیلد هم `field_N` می‌شود و نام واقعی‌اش `json_name`. هش فقط به متن بستگی دارد، پس تا وقتی خود نام عوض نشود ثابت می‌ماند. مسیر gRPC آن‌وقت `/shopfa.v1.Users/Yaftn_86558394` است. نام پیام‌ها روی سیم نمی‌روند، پس این هیچ کلاینتی را تحت تأثیر قرار نمی‌دهد.

## خطا در gRPC و JSON-RPC {#errors}

وضعیت شیء خطا کد هر پروتکل را تعیین می‌کند:

| وضعیت HTTP      | gRPC                     | `error.code` در JSON-RPC        |
| --------------- | ------------------------ | ------------------------------- |
| 400، 422        | `INVALID_ARGUMENT` (3)   | -32602                          |
| 401             | `UNAUTHENTICATED` (16)   | -32001                          |
| 403             | `PERMISSION_DENIED` (7)  | -32003                          |
| 404             | `NOT_FOUND` (5)          | -32004 (برای متد ناشناس -32601) |
| 409             | `ALREADY_EXISTS` (6)     | -32009                          |
| 413، 429        | `RESOURCE_EXHAUSTED` (8) | -32029                          |
| 501             | `UNIMPLEMENTED` (12)     | -32601                          |
| 503             | `UNAVAILABLE` (14)       | -32050                          |
| 504             | `DEADLINE_EXCEEDED` (4)  | -32040                          |
| 500             | `INTERNAL` (13)          | -32603                          |
| بدنه‌ی نخواندنی | 13 برای پیام بریده       | -32700                          |

پس همان `پرتاب خطا رابط‌برنامه.شکست(404، "user_not_found")` در یک سرویس روی `GET /users/99` پاسخ 404 است، روی `/shopfa.v1.Users/Yaftn_86558394` می‌شود `NOT_FOUND` و روی `Users.یافتن` می‌شود `-32004`. نگهبان‌ها و میان‌افزارهایی که خطا پرتاب کنند هم همین‌طور نگاشت می‌شوند: با `"rpc:Users.ساختن" = ["auth"]` در `[middleware]` فراخوانی بدون توکن روی gRPC `grpc-status: 16` و روی JSON-RPC `-32001` می‌دهد.

## فشرده‌سازی {#compression}

فشرده‌سازی پاسخ‌های HTTP به‌طور پیش‌فرض روشن است. تنظیم‌ها:

```
[api.compression]
enabled = true
encodings = ["br", "zstd", "gzip"]
min_size = "1kb"
skip = ["/login*"]
```

- کدگذاری از `Accept-Encoding` کلاینت و مقدار q آن‌ها انتخاب می‌شود؛ در تساوی ترتیب `encodings` تصمیم می‌گیرد. هر پاسخ از نوع فشردنی `Vary: Accept-Encoding` دارد.
- فقط پاسخی فشرده می‌شود که ارزشش را داشته باشد: دست‌کم `min_size`، از نوع فشردنی (JSON، متن، XML؛ msgpack نه) و پیش‌تر کدگذاری‌نشده. پروتوباف و پرونده‌هایی که خودشان فشرده‌اند (تصویر، بایگانی) همان‌طور که هستند فرستاده می‌شوند.
- پاسخ‌هایی که هر بار ساخته می‌شوند سطح سریع دارند (Brotli 4، Zstandard 3، gzip 6). پرونده‌ی `public/` از نسخه‌ی `.br`، `.zst` یا `.gz` کنارش سرو می‌شود، اگر باشد.
- `skip` مسیرهایی را فهرست می‌کند که هرگز فشرده نمی‌شوند: مسیر دقیق، یا پیشوندی که به `*` ختم شود. برای پاسخی به کار ببرید که رازی دارد و چیزی را که کلاینت فرستاده هم تکرار می‌کند، چون اندازه‌ی فشرده می‌تواند راز را لو بدهد (حمله‌ی BREACH).
- `enabled = false` فشرده‌سازی را خاموش می‌کند. `encodings = []` خاموش نمی‌کند: یعنی فهرست پیش‌فرض.
- gRPC فشرده‌سازی خودش را برای هر پیام دارد و این تنظیم‌ها را نمی‌خواند.

با `min_size = "100b"` فهرست کاربران فشرده می‌شود و کدگذاری به آنچه کلاینت می‌پذیرد بستگی دارد:

```
$ curl -s -D - -o /dev/null localhost:8080/users -H 'Accept-Encoding: br, gzip;q=0.5' | grep -iE 'content-encoding|vary'
Vary: Accept-Encoding
Content-Encoding: br
$ curl -s -D - -o /dev/null localhost:8080/users -H 'Accept-Encoding: zstd, gzip' | grep -iE 'content-encoding|vary'
Vary: Accept-Encoding
Content-Encoding: zstd
$ curl -s -D - -o /dev/null localhost:8080/users -H 'Accept-Encoding: gzip' | grep -iE 'content-encoding|vary'
Vary: Accept-Encoding
Content-Encoding: gzip
```

بدنه‌های درخواست که با `Content-Encoding: br`، `zstd` یا `gzip` بیایند پیش از `req.Input()` باز می‌شوند و `body_limit` به اندازه‌ی بازشده اعمال می‌شود، پس بدنه‌ی فشرده‌ی کوچک نمی‌تواند به حجمی عظیم باز شود (413 بالاتر از حد، 415 برای کدگذاری ناشناخته):

```
$ printf '{"نام":"زد","رایانامه":"z@example.com","گذرواژه":"salam-salam-7x"}' | gzip | \
    curl -s localhost:8080/users -H 'Content-Type: application/json' -H 'Content-Encoding: gzip' --data-binary @-
{"id":4,"نام":"زد","رایانامه":"z@example.com"}
```

## خطاهای رایج {#mistakes}

| نشانه                                     | علت و درمان                                                                                                                         |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| 415 `unsupported_media_type` از `curl -d` | cURL بدنه‌ی فرم می‌فرستد. `-H 'Content-Type: application/json'` را اضافه کنید یا `form` را فهرست کنید.                              |
| 406 `not_acceptable`                      | سرآیند `Accept` فقط قالب‌هایی را می‌خواهد که پروژه سرو نمی‌کند. قالب را اضافه کنید یا سرآیند را درست کنید.                          |
| E376 در `salam.toml`                      | نامی در `formats` یکی از آن شش نیست.                                                                                                |
| E375 روی گرداننده                         | گونه‌ای که شکل پروتوباف ندارد (`Vector<Vector<int>>`). گونه را عوض کنید یا `protobuf` و `grpc` را بردارید.                          |
| E375 در `rpc.lock`                        | گونه‌ی یک فیلد عوض شده. گونه‌ی قبلی را نگه دارید یا نام تازه بدهید.                                                                 |
| E364                                      | دو پرونده یک نام سرویس می‌دهند. یکی را تغییر نام بدهید یا یکی‌شان کنید.                                                             |
| E360 در `rpc/`                            | پرونده `همگانی تابع`ی که `ری: درخواست` بگیرد ندارد.                                                                                 |
| E363                                      | نتیجه‌ای که از نوع‌های `outputs/` نیست: یک مدل، یا `api.FileResponse` در متد rpc. نوع خروجی برگردانید، یا برای پرونده مسیر بنویسید. |
| فراخوانی gRPC به درگاه اشتباه             | gRPC روی `[rpc] port` (۵۰۰۵۱) یا `GRPC_PORT` گوش می‌دهد، نه روی `PORT`.                                                             |
| `-32700` برای بدنه‌ی gzip در `/rpc`       | JSON-RPC `Content-Encoding` را باز نمی‌کند. ساده بفرستید.                                                                           |
| شماره‌ها پس از ساخت دوباره عوض شدند       | `rpc.lock` کامیت نشده بود. کامیتش کنید.                                                                                             |

## خلاصه {#summary}

| می‌خواهید              | می‌نویسید                                                                |
| ---------------------- | ------------------------------------------------------------------------ |
| قالب بدنه‌ی دیگر       | `[api] formats = [...]`؛ کلاینت با `Content-Type` و `Accept` برمی‌گزیند  |
| پروتوباف بدون gRPC     | `formats = ["json", "protobuf"]` و کامیت `rpc.lock`                      |
| gRPC و JSON-RPC        | `rpc/name.salam` و `[rpc]` با `package` و `transports`                   |
| صدازدن یک متد          | `POST /rpc` با `Service.Method`، یا `/package.Service/Method` روی HTTP/2 |
| طرح برای زبان‌های دیگر | `salam build --proto=FILE`                                               |
| شماره‌ی ثابت فیلد      | `rpc.lock` که کامپایلر می‌نویسد                                          |
| پاسخ کوچک‌تر           | `[api.compression]`؛ `enabled = false` خاموشش می‌کند                     |

در ادامه: درس [لایه‌ها](/learn/api-layers/) نشان می‌دهد کد پشت این گرداننده‌ها چگونه سازمان می‌گیرد و درس [ابزارها](/learn/api-tools/) فرمان‌ها، کلاینت‌ها، آزمون‌ها و استقرار را می‌گوید.
