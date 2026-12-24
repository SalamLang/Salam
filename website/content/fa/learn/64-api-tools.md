---
title: ابزارها: init، سند، کلاینت، آزمون، مهاجرت و استقرار
part: پروژه‌های API
summary: هر چه پیرامون گرداننده‌هاست: salam init و salam new، salam routes، سند OpenAPI و پرونده‌ی .proto، کلاینت‌های ساخته‌شده‌ی سلام و TypeScript، آزمون درون‌فرایندی با api.Call، مهاجرت‌ها، fix --structure، قاعده‌های حافظه برای گرداننده‌ها و اجرای سرور در تولید
seo_title: ابزارهای API سلام: init، new، routes، OpenAPI، کلاینت، آزمون api.Call، migrate و استقرار | درس
description: ابزارهای پروژه‌ی API سلام: salam init --type=api و salam new، salam routes و --source، سند OpenAPI در [api] docs و --openapi، کلاینت‌های --client=salam و --client=ts، آزمون با api.Call و api.CallRpc، salam migrate، salam fix --structure، قاعده‌های حافظه، PORT و HOST و GRPC_PORT، سلامت و متریک‌ها و گشتی در پروژه‌ی آغازین.
keywords:
lead: درس‌های پیشین گرداننده می‌نوشتند. این درس درباره‌ی کار پیرامون آن‌هاست: شروع پروژه، گذاشتن یک پرونده در جای درست، فهرست‌کردن همه‌ی فراخوانی‌ها، انتشار سند و کلاینت تایپ‌دار برای API، آزمون بی‌درگاه، تغییر پایگاه داده، بردن بک‌اند قدیمی به ساختار تازه و در پایان اجرای برنامه روی سرور. هر فرمان این‌جا اجرا شده و خروجی نشان‌داده‌شده همان است که چاپ کرده.
---

## جعبه‌ابزار {#why}

پروژه‌ی API یک منبع حقیقت دارد، پوشه‌هایی که نوشته‌اید، و ابزارها آن را می‌خوانند و از شما نمی‌خواهند تکرارش کنید. همین پروژه یک سرور، جدول مسیرها، سند OpenAPI، پرونده‌ی `.proto`، دو نوع کلاینت و ابزار آزمون به شما می‌دهد:

| فرمان                                               | کارش                                                                     |
| --------------------------------------------------- | ------------------------------------------------------------------------ |
| `salam init --type=api [--rpc]`                     | یک پروژه‌ی آغازین کارا می‌نویسد                                          |
| `salam new KIND NAME`                               | یک پرونده در پوشه‌ی درست می‌نویسد                                        |
| `salam routes [dir] [--source]`                     | همه‌ی فراخوانی‌ها را فهرست می‌کند، یا کد ساخته‌شده را چاپ می‌کند         |
| `salam build` با `--openapi`، `--proto`، `--client` | سرور را می‌سازد و سندها و کلاینت‌ها را می‌نویسد                          |
| `salam test`                                        | پوشه‌ی `tests/` را روی API درون‌فرایند اجرا می‌کند                       |
| `salam migrate up\|down\|status`                    | گام‌های `migrations/` را اعمال می‌کند                                    |
| `salam fix --structure`                             | بک‌اند قدیمیِ مسیریابی‌شده با دست را به `routes/` و `config.salam` می‌برد |

## شروع: salam init {#init}

```
$ salam init --type=api --rpc --lang=fa shopfa
پروژه‌ی 'shopfa' ساخته شد:
  shopfa/main.salam
  shopfa/config.salam
  shopfa/rpc/users.salam
  shopfa/types/user.salam
  shopfa/inputs/users.salam
  shopfa/outputs/users.salam
  shopfa/models/user.salam
  shopfa/models/session.salam
  shopfa/routes/users/index.salam
  shopfa/routes/users/[id].salam
  shopfa/routes/sessions/index.salam
  shopfa/middleware/auth.salam
  shopfa/services/users.salam
  shopfa/store/users.salam
  shopfa/locales/en.toml
  shopfa/locales/fa.toml
  shopfa/migrations/001_users.sql
  shopfa/migrations/001_users.down.sql
  shopfa/tests/users_test.salam
  shopfa/salam.toml
  shopfa/.gitignore
  shopfa/README.md

گام‌های بعدی:
  cd shopfa
  salam run
```

- `--type=api` پروژه‌ی آغازین این مجموعه است. `--type=http` هنوز خوانده می‌شود و `api` حساب می‌شود.
- `--rpc` پرونده‌ی `rpc/users.salam` و بخش `[rpc]` را اضافه می‌کند (بسته از نام پروژه، `transports = ["jsonrpc", "grpc"]`). بدون آن پوشه‌ی `rpc/` نیست.
- `--lang=fa` کل پروژه را فارسی می‌نویسد (`// زبان: فارسی` در خط اول هر پرونده، کلیدواژه‌ها، نام‌های std و نام فیلدها فارسی) و فارسی را پیش‌فرض `[api.i18n]` می‌گذارد.
- بدون ترمینال و بدون `--name`، پوشه‌ای که خالی نیست یک زیرپوشه به نام پروژه می‌گیرد. `README.md` ساختار و فرمان‌ها را فهرست می‌کند و `.gitignore` پوشه‌ی ساخت و پرونده‌ی اجرایی را پنهان می‌کند.

پرونده‌ی `salam.toml` آغازین کل پیکربندی است:

```
[package]
name = "shopfa"
version = "0.1.0"
salam = ">=0.7.6"

[project]
type = "api"
platforms = ["linux", "macos", "windows"]

[api]
port = 8080

[middleware]
"*" = ["rate_limit"]
"DELETE /users" = ["auth"]

[api.i18n]
default = "fa"
languages = ["fa", "en"]
detect = ["query:lang", "header"]

[rpc]
package = "shopfa.v1"
transports = ["jsonrpc", "grpc"]

[dependencies]
```

`salam run` در همان پوشه می‌سازد و راه می‌اندازد: `PORT=0 HOST=127.0.0.1 salam run` می‌نویسد `listening on http://127.0.0.1:43585` و `grpc listening on port 50051`. `main.salam` پروژه‌ی API به تابع `ریشه` (`main`) نیاز ندارد: کامپایلر یکی می‌سازد که تنظیم‌ها را می‌خواند، مسیرها و سرویس‌ها را ثبت می‌کند و سرو می‌دهد. در `main.salam` فقط `آغاز()` (`Start`)، `آمادگی()` (`Ready`) و `توقف()` (`Stop`) می‌آید.

## افزودن پرونده: salam new {#new}

`salam new` داخل پروژه یک پرونده را در پوشه‌ی درست، با بدنه‌ی آغازین و به زبان پروژه می‌نویسد. روی پرونده‌ی موجود نمی‌نویسد.

```
$ salam new route orders/[id]
routes/orders/[id].salam ساخته شد
$ salam new service billing
services/billing.salam ساخته شد
$ salam new model Invoice
models/invoice.salam ساخته شد
$ salam new input NewInvoice
inputs/new_invoice.salam ساخته شد
$ salam new output InvoiceView
outputs/invoice_view.salam ساخته شد
$ salam new type Money
types/money.salam ساخته شد
$ salam new middleware audit
middleware/audit.salam ساخته شد
$ salam new locale ar
locales/ar.toml ساخته شد
$ salam new rpc Orders
rpc/orders.salam ساخته شد
$ salam new migration add_invoices
migrations/002_add_invoices.sql ساخته شد
migrations/002_add_invoices.down.sql ساخته شد
```

بدنه‌ها، از پرونده‌های نوشته‌شده در پروژه‌ی فارسی:

```
همگانی تابع دریافت(_ری: درخواست): رشته پرتاب خطا:
    برگشت "سلام"
پایان

همگانی تابع billing(متن: رشته): رشته:
    برگشت متن
پایان

همگانی ساختار NewInvoice:
    همگانی نام: رشته = ""
پایان

همگانی گونه Money = رشته

همگانی تابع پیش از(ری: درخواست) پرتاب خطا:
    اگر ری.سرصفحه("Authorization") برابر "":
        پرتاب خطا رابط‌برنامه.شکست(401، "unauthorized")
    پایان
پایان

همگانی تابع پینگ(ری: درخواست):
    ری.تنظیم وضعیت(204)
پایان
```

- اولی `routes/orders/[id].salam` است، سپس `services/billing.salam`، `inputs/new_invoice.salam` (خروجی و مدل هم همین شکل را دارند)، `types/money.salam`، `middleware/audit.salam` و `rpc/orders.salam`. نام camelCase به نام پرونده‌ی snake_case تبدیل می‌شود.
- آغازگر `rpc` یک متد دارد، `پینگ`، بی ورودی و بی نتیجه؛ پس به‌محض ساخته‌شدن روی gRPC هم سرو می‌شود. هر پرونده‌ی تازه `// زبان: فارسی` را در خط اول دارد.
- مهاجرت تازه شماره‌ی بعدی را می‌گیرد و پرونده‌ی بالا و پرونده‌ی خالی پایین را می‌نویسد. `locale` بخش‌های `[messages]` و `[labels]` را با متن خالی می‌نویسد: کلید خالی تا پرشدنش هشدار W371 می‌دهد (`'taken' has no ar text; the en text is shown`).
- گونه‌ها: `route`، `rpc`، `input`، `output`، `type`، `model`، `middleware`، `service`، `migration`، `locale`.

## فهرست فراخوانی‌ها: salam routes {#routes}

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

هر ردیف یک فراخوانی است: متد (یا `rpc`)، مسیر، گونه‌ی ورودی، گونه‌ی خروجی و زنجیره‌ی میان‌افزار به ترتیب اجرا. `-` یعنی هیچ؛ مسیری که پوشه سرو می‌کند `-> public/` نشان می‌دهد. فرمان پروژه را بی‌ساختن می‌خواند، پوشه را به‌عنوان آرگومان می‌گیرد (`salam routes shop`) و پروژه‌ای که خط زبان ندارد به زبان `main.salam` خوانده می‌شود، وگرنه `--lang`.

`salam routes --source` به‌جای آن برنامه‌ی ساخته‌شده را چاپ می‌کند (برای پروژه‌ی آغازین نزدیک چهارصد خط)؛ `SALAM_API_DUMP=1` آن را هنگام ساخت چاپ می‌کند. چند خط اولش نشان می‌دهد کامپایلر از پوشه‌های شما چه درمی‌آورد (در پروژه‌ی فارسی کد ساخته‌شده کلیدواژه‌های انگلیسی با نام‌های فارسی شما دارد):

```
$ salam routes --source | head -24
const __API_SCHEMA := "package shopfa.v1\nservice Users\nrpc یافتن ارجاع‌کاربر نمای‌کاربر\n..."
const __API_LOCK := "ارجاع‌کاربر.id = 1 int32\nنمای‌کاربر.id = 1 int32\n..."

mut تنظیمات := پیکربندی {}

type درخواست = رابط برنامه.درخواست
type پاسخ = رابط برنامه.پاسخ
type مشکل = رابط برنامه.مشکل

func __api_in_0(req: رابط برنامه.درخواست): داده ورود throw:
    mut v := داده ورود {}
    try رابط برنامه.خواندن ورودی(req, v, "رایانامه,گذرواژه")
    ret v
end

func __api_in_1(req: رابط برنامه.درخواست): ارجاع کاربر throw:
    mut v := ارجاع کاربر {}
    try رابط برنامه.خواندن ورودی(req, v, "id")
    ret v
end
```

`تلاش ری.داده() برگردان ارجاع‌کاربر` به صدازدن `__api_in_1` تبدیل می‌شود که ساختار را می‌سازد و با فهرست کلیدهای لازم می‌خواند. برای هر گرداننده یک پوشش هست که فراخوانی را شروع می‌کند، زنجیره را اجرا می‌کند، تابع شما را صدا می‌زند، نتیجه یا خطا را می‌فرستد و فراخوانی را تمام می‌کند. خطاهای درون کد ساخته‌شده به پرونده‌ی مجازی `.salam-api.salam` اشاره می‌کنند.

## سند OpenAPI {#docs}

سند هنگام کامپایل از همان پوشه‌ها ساخته می‌شود: مسیرها از `routes/`، پارامترها و بدنه‌ها از ورودی‌ها، پاسخ‌ها از خروجی‌ها و خطاها از جدول وضعیت. برنامه آن را در `[api] docs` سرو می‌کند (پیش‌فرض `/_docs`، یک صفحه‌ی نمایش) و JSON آن در `/_docs/openapi.json` است؛ `--openapi=FILE` آن را هنگام ساخت می‌نویسد:

```
$ salam build --openapi=openapi.json
$ curl -s -o /dev/null -w '%{http_code}\n' localhost:8080/_docs
200
$ curl -s -o /dev/null -w '%{http_code}\n' localhost:8080/_docs/openapi.json
200
```

با `docs = "/api-docs"` جابه‌جایش کنید (آن‌وقت `/_docs` می‌شود 404) یا با `docs = ""` خاموشش کنید (هر دو مسیر 404). خط توضیحی که درست بالای یک گرداننده باشد خلاصه‌ی آن عملیات می‌شود: `// به یک نفر با نامش خوشامد می‌گوید` بالای `همگانی تابع دریافت` در سند، خلاصه‌ی همان مسیر است. گونه‌های اعتبارسنجی‌شده به قیدهایشان تبدیل می‌شوند. `ساخت‌کاربر` در سند (نام طرح بدون نیم‌فاصله ثبت می‌شود و `title` با فاصله است):

```
"ساختکاربر": {
  "title": "ساخت کاربر",
  "type": "object",
  "properties": {
    "نام": {"type": "string", "minLength": 1, "maxLength": 80},
    "رایانامه": {"type": "string", "format": "email", "minLength": 3, "maxLength": 254},
    "سن": {"type": "integer", "format": "int32"},
    "گذرواژه": {"type": "string", "minLength": 12, "maxLength": 128}
  },
  "required": ["نام", "رایانامه", "گذرواژه"],
  "additionalProperties": false
}
```

هر عملیات پاسخ‌های خطا را هم فهرست می‌کند (400، 413، 415، 422، 429 و 500 برای مسیر دارای بدنه، با طرح مشترک `Error`) و یک `operationId` مثل `get_users_id` می‌گیرد. متدهای `rpc/` در سند OpenAPI نیستند؛ پرونده‌ی `.proto` آن‌ها را توصیف می‌کند (`salam build --proto=FILE`، [درس پروتکل‌ها](/learn/api-protocols/#proto)).

پرچم‌های `--openapi` و `--proto` برنامه را برای همین رایانه می‌سازند و یک بار اجرا می‌کنند تا پرونده را بنویسند؛ اگر نشود، کامپایلر `--openapi and --proto need an API project built for this computer, with the generated main` می‌گوید و پرونده نوشته نمی‌شود.

## کلاینت‌های ساخته‌شده {#clients}

`--client=salam:DIR` و `--client=ts:DIR` (با `salam build` یا `salam check`، تکرارشدنی) پس از بررسی پروژه یک کلاینت می‌نویسند. پروژه را مثل `salam routes` می‌خوانند، پس کلاینت را می‌شود بی‌ساختن سرور نوشت. در پوشه‌ی پروژه و بی پرونده‌ی ورودی اجرا کنید:

```
$ salam build --client=salam:client --client=ts:client
کارخواه client/shopfa.salam نوشته شد
کارخواه client/client.ts نوشته شد
```

**کلاینت سلام** یک پرونده است، `DIR/NAME.salam` که NAME نام بسته است. از std فقط `net/http` و `encoding/json` را لازم دارد. برنامه آن را وارد می‌کند:

```
// زبان: فارسی
فراخوانی فروشگاه "client/shopfa.salam"

تابع نمایش(خ: خطا):
    م := فروشگاه.مشکل خطا(خ)
    سرچاپ "خطا"، فروشگاه.وضعیت خطا(خ)، خ.کد، خ.پیام
    هر ف در م.فیلدها:
        سرچاپ "  فیلد"، ف.فیلد، ف.کد، ف.پیام
    پایان
پایان

تابع ریشه:
    فروشگاه.اتصال("http://127.0.0.1:8097")
    فروشگاه.تنظیم زبان("fa")
    تلاش:
        ک := فروشگاه.ارسال users(فروشگاه.ساخت‌کاربر { نام = "سارا" برگردان فروشگاه.نام‌کاربر، رایانامه = "sara@example.com" برگردان فروشگاه.نشانی‌رایانامه، گذرواژه = "salam-salam-12" برگردان فروشگاه.گذرواژه‌تازه })
        سرچاپ "ساخته شد"، ک.id، ک.نام
        ب := فروشگاه.دریافت users(فروشگاه.جستجوی‌کاربران { حد = 10 })
        سرچاپ "برگه"، ب.اقلام.طول()، ب.مجموع
        ی := فروشگاه.یافتن(فروشگاه.ارجاع‌کاربر { id = ک.id })
        سرچاپ "آر پی سی"، ی.نام
        فروشگاه.دریافت users با id(فروشگاه.ارجاع‌کاربر { id = 99 })
    گرفتن خطا خ:
        نمایش(خ)
    پایان
پایان
```

روی پروژه‌ی آغازین در حال اجرا این را چاپ می‌کند:

```
ساخته شد 1 سارا
برگه 1 1
آر پی سی سارا
خطا 404 user_not_found کاربری با این شناسه نیست
```

- تنظیم‌ها وضعیت بسته‌اند: `اتصال(پایه)` (`Connect`)، `تنظیم زبان(زبان)` (به‌صورت `Accept-Language` فرستاده می‌شود)، `تنظیم سرصفحه(نام، مقدار)` و `تنظیم توکن(توکن)` (`Authorization: Bearer`).
- برای هر مسیر یک تابع: واژه‌ی متد، سپس مسیر؛ در پروژه‌ی فارسی واژه‌ی متد فارسی است (`دریافت`، `ارسال`، `قراردادن`، `وصله`، `حذف`) و پارامتر با `با` می‌آید: `GET /users/:id` می‌شود `دریافت users با id`، `POST /users` می‌شود `ارسال users` و `DELETE /users/:id` می‌شود `حذف users با id`. برای هر متد rpc یک تابع با نامی که در منبع هست (`یافتن`، `ساختن`)؛ اگر دو سرویس نام متد یکسان داشته باشند، نام سرویس جلوی آن می‌آید.
- فراخوانی ساختار ورودی را می‌گیرد (اگر مسیر ورودی ندارد هیچ) و خروجی را برمی‌گرداند. فیلدهای مسیر در مسیر می‌روند، GET و DELETE بقیه را در پرسمان می‌فرستند، POST و PUT و PATCH به‌صورت JSON، و فراخوانی rpc درخواست JSON-RPC 2.0 به `[rpc] jsonrpc_path` است.
- کلاینت فقط گونه‌هایی را اعلام می‌کند که فراخوانی‌هایش به کار می‌برند؛ گونه‌های اعتبارسنجی‌شده نام‌های ساده‌ای هستند (سرور بررسی می‌کند)، به‌علاوه‌ی `برگه<T>` و، با `[api.output] keys = "camel"`، نام‌های `@json` متناظر. ورودی `api.Upload` هنوز پشتیبانی نمی‌شود و چنین مسیری از کلاینت کنار گذاشته می‌شود.
- خطا یک `خطا` پرتاب‌شده با `کد` و `پیام` پاسخ است. `وضعیت خطا(خ)` وضعیت HTTP است و `مشکل خطا(خ)` کل شیء را در یک `مشکل` می‌خواند (`وضعیت`، `کد`، `پیام`، `زبان`، `شناسه درخواست`، `فیلدها`). سروری که نشود به آن رسید وضعیت ۰ و کد `unavailable` می‌دهد.

از `سرور تابع` یک پروژه‌ی جلویی یا از سرویس سلام دیگری به کار ببریدش. **کلاینت TypeScript** `DIR/client.ts` است: یک interface برای هر ساختار، union از رشته‌ها برای هر شمارشی، `Page<T>`، کلاس `ApiError` (`status`، `code`، `lang`، `requestId`، `fields`، `body`، `field(name)`) و کلاس `Client` با یک متد async برای هر فراخوانی. در پروژه‌ی فارسی نام ساختارها و فیلدها فارسی می‌ماند و نام متد از نام تابع سلام با زیرخط می‌آید (`ارسال_users`، `دریافت_users_با_id`، `یافتن`). فقط `fetch` به کار می‌رود و زیر `tsc --strict` کامپایل می‌شود:

```
import { connect, ApiError } from "./client";

async function main() {
  const api = connect("http://127.0.0.1:8097", { lang: "fa" });
  try {
    const u = await api.ارسال_users({ "نام": "سارا", "رایانامه": "sara@example.com", "گذرواژه": "salam-salam-12" });
    console.log("created", u.id, u["نام"]);
    await api.دریافت_users_با_id({ id: 99 });
  } catch (e) {
    if (e instanceof ApiError) console.log(e.status, e.code, e.message);
  }
}
main();
```

```
$ tsc --strict --target es2020 --lib es2020,dom --module commonjs --outDir out use.ts client.ts
$ node out/use.js
created 1 سارا
404 user_not_found کاربری با این شناسه نیست
```

`connect(base, { lang, token, headers, fetch })` کلاینت را می‌سازد؛ `setLang` و `setToken` بعداً عوضش می‌کنند و `fetch` اجازه می‌دهد آزمون یک جعلی بدهد. نسخه‌ی انگلیسی همین درس همین کلاینت‌ها را با نام‌های انگلیسی (`PostUsers`، `postUsers`) نشان می‌دهد.

## آزمون بی‌درگاه {#tests}

پرونده‌های `tests/*_test.salam` API را درون‌فرایند صدا می‌زنند. `api.Call(method, path, body, lang)` (`رابط‌برنامه.تماس`) درخواست را از مسیریاب، میان‌افزار و گرداننده‌های واقعی می‌گذراند؛ `api.CallRpc(method, params, lang)` (`رابط‌برنامه.تماس آر پی سی`) همین را برای متد rpc می‌کند. هیچ‌چیز روی درگاهی گوش نمی‌دهد، پس آزمون‌ها بی‌تداخل موازی اجرا می‌شوند:

```
واردسازی آزمایش

تابع آزمون فیلد جاافتاده():
    ن := رابط‌برنامه.تماس("POST"، "/users"، `{"رایانامه": "sara@example.com", "گذرواژه": "salam-salam-1"}`، "fa")
    آزمایش.ادعای برابری عدد(ن.وضعیت، 422)
    آزمایش.ادعای برابری رشته(ن.فیلد("نام").کد، "required")
پایان

تابع آزمون کاربر ناشناس():
    ن := رابط‌برنامه.تماس("GET"، "/users/42"، ""، "fa")
    آزمایش.ادعای برابری عدد(ن.وضعیت، 404)
    آزمایش.ادعای برابری رشته(ن.کد، "user_not_found")
پایان

تابع آزمون یافتن با آر پی سی():
    ن := رابط‌برنامه.تماس آر پی سی("Users.یافتن"، `{"id": 42}`، "fa")
    آزمایش.ادعای برابری عدد(ن.وضعیت، 404)
پایان
```

```
$ salam test --verbose
=== RUN   آزمون ساخت کاربر
--- PASS: آزمون ساخت کاربر (7.7ms)
=== RUN   آزمون فیلد جاافتاده
--- PASS: آزمون فیلد جاافتاده (0.1ms)
...
ok   tests/users_test.salam: 6 آزمون پذیرفته شد (48.9ms)
$ salam test
ok   tests/users_test.salam: 6 آزمون پذیرفته شد (40.2ms)
موفق: 6 آزمون در 1 پرونده
```

- آزمون تابعی است که نامش با `آزمون` (`test_`) شروع شود. آرگومان آخر هر دو فراخوانی زبان است، پس متن‌های فارسی را هم می‌توانید آزمود.
- نتیجه (`نتیجه‌تماس`) این‌ها را دارد: `وضعیت`، `بدنه` (متن پاسخ)، `کد`، `پیام` و `زبان` شیء خطا، `کد آر پی سی` (کد JSON-RPC)، `فیلدها`، `فیلد(نام)` (مشکل یک فیلد)، `سرصفحه(نام)` و `آزادسازی()`.
- `salam test` آزمون‌ها را با `آغاز` و `توقف` پروژه، تنظیم‌ها، `locales/` و `تنظیمات` اجرا می‌کند، با گزارش دسترسی خاموش. آزمونی که بخواهد بداند `آغاز` اجرا شده مسیری را صدا می‌زند که وضعیتی را که آغاز گذاشته می‌خواند.
- `salam test --run=rpc` آزمون‌هایی را اجرا می‌کند که نامشان `rpc` دارد؛ `--list`، `--jobs=N`، `--format=junit` و بقیه‌ی گزینه‌ها مثل هر پروژه‌ی دیگرند.
- `api.Call` آرگومان سرصفحه ندارد. آزمون مسیر نگهبان‌دار رد شدن را می‌سنجد (`DELETE /users/1` پاسخ 401 می‌دهد)؛ برای راه مجاز به نگهبان چیزی بدهید که آزمون بتواند تنظیم کند، یا تابع سرویس را مستقیم بیازمایید.

## مهاجرت‌ها {#migrate}

`migrations/NNN_name.sql` گام بالا و `NNN_name.down.sql` گام پایین است. گام‌ها را `std/db/migrate` در جدول `schema_migrations` ثبت می‌کند. جفت اول پروژه‌ی آغازین:

```
CREATE TABLE users (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL
);

DROP TABLE users;
```

گام تازه را با `salam new migration add_invoices` بنویسید، SQL را در هر دو پرونده‌ی تازه بگذارید و بعد:

```
$ salam migrate status --database=sqlite:shop.db
مانده: 001_users
مانده: 002_add_invoices
salam migrate: 0 اعمال شده، 2 مانده
$ salam migrate up --database=sqlite:shop.db
اجرا شد: 001_users
اجرا شد: 002_add_invoices
salam migrate: 2 گام اعمال شد
$ salam migrate down --database=sqlite:shop.db
برگردانده شد: 002_add_invoices
$ salam migrate sideways
salam migrate: بگویید چه کند: up، down، status یا diff
```

- `up` هر گام مانده را در تراکنش خودش اعمال می‌کند. `down` آخرین گام اعمال‌شده را برمی‌گرداند. `status` هر دو دسته را فهرست می‌کند. پوشه همین‌جاست یا آرگومان است (`salam migrate status shop`).
- پایگاه داده به این ترتیب پیدا می‌شود: `--database=URL`؛ متغیر محیطی که فیلد `database_url` در `پیکربندی` را پر می‌کند (`env_prefix` به‌اضافه‌ی `DATABASE_URL`، پس با پیشوند `SHOP_` می‌شود `SHOP_DATABASE_URL`)؛ مقدار پیش‌فرض آن فیلد در `config.salam`. `پیکربندی` آغازین چنین فیلدی ندارد، پس `--database` بدهید یا یک فیلد `database_url` اضافه کنید.
- نشانی‌های شناخته‌شده: `sqlite:FILE` (و `sqlite://FILE` یا مسیری که به `.db`، `.sqlite`، `.sqlite3` ختم شود؛ نسبی به پروژه)، `postgres://user:pass@host/db` و `mysql://user:pass@host:3306/db` (`mariadb://` همان است). طرح دیگر رد می‌شود و گذرواژه به‌صورت `***` نشان داده می‌شود: `salam migrate: 'ftp://u:***@h/db' is not a database address salam migrate knows; use sqlite:FILE, postgres://... or mysql://...`.
- کامپایلر هیچ درایور پایگاه داده‌ای را پیوند نمی‌دهد. `salam migrate` برنامه‌ی کوچکی می‌نویسد که درایور و SQL هر گام را وارد می‌کند، می‌سازدش، یک بار اجرایش می‌کند و گزارشش را چاپ می‌کند. sqlite هر جا ساخته شود `libsqlite3` می‌خواهد. نشانی در محیط می‌رود (`SALAM_MIGRATE_TARGET`) و هیچ‌وقت در برنامه نوشته نمی‌شود.
- گام پایین بی پرونده‌ی `.down.sql` رد می‌شود: `001_users has no down step; write migrations/001_users.down.sql`. گامی که شماره‌اش از آخرین اعمال‌شده کمتر باشد رد شده گزارش می‌شود.
- MySQL و MariaDB نمی‌توانند `CREATE`، `ALTER` یا `DROP` را برگردانند: هر کدام همان لحظه ثبت می‌شود. پس `salam migrate` پیش از نخستین دستور هر گام آن را «آغازشده» نشان می‌کند (جدول `schema_migrations_started`) و وقتی گام تمام شد نشان برداشته می‌شود. اگر دستوری بعدی پس از ثبت دستور پیشین شکست بخورد، نشان می‌ماند: خطا می‌گوید چند دستور اعمال شده، هیچ گامی اجرا نمی‌شود و `salam migrate: migration 2 was started and did not finish; check the database by hand, then delete its row from schema_migrations_started` چاپ می‌شود (با `status` هم، با وضعیت خروج ۱). پایگاه داده را درست کنید و بعد ردیف را پاک کنید. گامی که بیش از یک `CREATE`، `ALTER` یا `DROP` داشته باشد هنگام اجرا `salam migrate: warning: ...` چاپ می‌کند، چون به‌تنهایی برگردانده نمی‌شود. در برنامه‌ی خودتان همین‌ها `db.StartedVersion`، `db.ClearStarted` و `db.MigrationWarning` هستند (به [db](/std/db/) نگاه کنید).
- `store/` آغازین داده را در حافظه نگه می‌دارد، پس بی پایگاه داده ساخته می‌شود. انباری روی پایگاه داده همین پرونده‌ها را در `آغاز` با `std/db/migrate` اجرا می‌کند (برای هر جفت `db.AddMigration` و بعد `db.MigrateUp`). برنامه‌ای که در `[db]` مقدار `dialect` دارد به هیچ‌کدام نیاز ندارد: `نگاشت.مهاجرت(c)` همان پرونده‌ها را که درون برنامه ساخته شده‌اند اجرا می‌کند و تاریخچه‌اش با `salam migrate` یکی است. با `salam init --type=api --db=sqlite` انبار روی SQLite و با `db.orm` است و `migrations/` را هنگام شروع سرور با `orm.Migrate` اعمال می‌کند؛ پرونده‌های مهاجرت راه تغییر بعدی این جدول می‌مانند و `[db]` آن‌ها را با مدل `کاربر` می‌سنجد.

### گام‌ها از روی مدل‌ها {#migrate-diff}

وقتی `salam.toml` در بخش `[db]` یک `dialect` دارد و ساختارها `table = "..."` دارند، `salam migrate diff add_bio` آن‌ها را با طرح‌واره‌ای که مهاجرت‌ها می‌سازند مقایسه می‌کند و `migrations/NNN_add_bio.sql` را با `.down.sql` آن می‌نویسد. هیچ پایگاه داده‌ای باز نمی‌شود و چیزی اعمال نمی‌شود: پرونده‌ها را بخوانید و بعد `salam migrate up` را اجرا کنید. تغییری که برگشت‌پذیر نیست، مانند حذف جدول، `.down.sql` ندارد. پوشه همین‌جاست یا آرگومان دوم است. در SQLite تغییری که به بازسازی جدول نیاز دارد ردیف‌ها را نگه می‌دارد، و `diff` آن را وقتی مهاجرت‌ها تریگر، نما یا `CHECK` دارند که از بین می‌رود رد می‌کند.

در چنین پروژه‌ای `salam new model Order` پرونده‌ی `models/order.salam` را با یک جدول می‌نویسد و `salam new query orders` پرونده‌ی خالی `queries/orders.sql` را برای پر کردن می‌سازد. برنامه‌ی کنسولی پرونده‌های مدلش را خودش فراخوانی می‌کند؛ فرمان همان خط را چاپ می‌کند.

ستون NOT NULL که به جدولی موجود افزوده می‌شود پیش‌فرض لازم دارد. تغییر نام `was(new, "old")` می‌خواهد. ستونی که فیلدی ندارد نگه داشته می‌شود مگر `--allow-drop` بدهید (ستون NOT NULL بی پیش‌فرض تا آن را ندهید یا `was` ننویسید فرمان را متوقف می‌کند)، و جدولی که مدلی ندارد نگه داشته می‌شود مگر با `--drop-table=NAME` نامش را بیاورید. تغییری که نتوان بی‌خطر نوشت، مانند تبدیل متن به عدد در SQLite، یا کلید اصلی دیگر، رد می‌شود و آن گام را خودتان می‌نویسید.

وقتی پیش‌فرض یک فیلد عوض شود، `diff` پیش‌فرض تازه را می‌نویسد (در SQLite با بازسازی جدول). مقدارها سنجیده می‌شوند، پس `'18'` دست‌نویس با `18` یکی است، و آنچه سنجیدنی نیست، مانند `CURRENT_TIMESTAMP`، دست نمی‌خورد. ستونی که پیش‌فرض ندارد `0` یا `false` یا `""` نمی‌گیرد. فیلدی که پیش‌فرض ندارد هیچ پیش‌فرضی را حذف نمی‌کند: `diff` می‌گوید که نگه داشته شد.

## بردن بک‌اند قدیمی: salam fix --structure {#fix}

بک‌اندی که با `router.Get(r, "/x/:id", h)` و `os.Env` نوشته شده می‌تواند مکانیکی به ساختار تازه برود:

```
// زبان: فارسی
واردسازی شبکه.اچ تی تی پی
واردسازی شبکه.مسیریاب
واردسازی سیستم عامل

تابع سلام(زمینه: صحیح۶۴):
    اچ تی تی پی.جیسون(زمینه، `{"hello":"` + سیستم عامل.متغیر محیطی("GREETING") + `"}`)
پایان

تابع کالا(زمینه: صحیح۶۴):
    اچ تی تی پی.جیسون(زمینه، `{"id":"` + اچ تی تی پی.پارامتر(زمینه، "id") + `"}`)
پایان

تابع ریشه:
    ناپایا راهبر := مسیریاب.مسیریاب جدید()
    مسیریاب.دریافت(راهبر، "/"، سلام)
    مسیریاب.دریافت(راهبر، "/items/:id"، کالا)
    ناپایا کارساز := اچ تی تی پی.سرور جدید(8081)
    اچ تی تی پی.استفاده(کارساز، راهبر)
    اچ تی تی پی.اجرا(کارساز)
پایان
```

```
$ salam fix --structure --lang=fa
GET / به routes/index.salam منتقل شد
GET /items/:id به routes/items/[id].salam منتقل شد
تابع main برداشته شد: main ساخته‌شده salam.toml را می‌خواند و به مسیرها پاسخ می‌دهد
تابع‌ها و ثابت‌هایی که گرداننده‌ها به کار می‌برند در main.salam می‌مانند؛ پرونده‌های مسیر با نامشان به آن‌ها می‌رسند
در salam.toml مقدار [project] type = "api" گذاشته شد
در salam.toml مقدار [api] port = 8081 گذاشته شد
GREETING از فیلد 'greeting' در Config خوانده می‌شود، در routes/index.salam
برای اطمینان از ساخته شدن پروژه 'salam check .' را اجرا کنید
$ cat routes/index.salam
// زبان: فارسی
واردسازی شبکه.اچ تی تی پی

همگانی تابع دریافت(ری: درخواست):
    زمینه := ری.خام()
    اچ تی تی پی.جیسون(زمینه، `{"hello":"` + تنظیمات.greeting + `"}`)
پایان
$ cat config.salam
// زبان: فارسی
همگانی ساختار پیکربندی:
    همگانی greeting: رشته = ""
پایان
$ salam routes
GET    /             - -> -   -
GET    /items/:id    - -> -   -
$ salam fix --structure
nothing to move: routes and settings are already in their folders
```

انتقال مکانیکی و همیشه شدنی است: هر مسیر ثبت‌شده پرونده‌ای می‌شود که `دریافت` (یا `ارسال`، ...) آن `ری.خام()` و بدنه‌ی گرداننده‌ی قدیمی را صدا می‌زند، پس برنامه بلافاصله کار می‌کند و گرداننده‌ها را یکی‌یکی تایپ‌دار می‌کنید. خواندن‌های `os.Env("NAME")` به فیلدهای `پیکربندی` تبدیل می‌شوند؛ خواندنی می‌ماند، با ذکر دلیل، اگر در خود `config.salam`، در پرونده‌ی include‌شده یا بیرون از تابع باشد، اگر برنامه پس از پرشدن `پیکربندی` محیط را عوض کند، یا اگر `config` پیش‌تر نامی در پروژه باشد. پس از آن `salam check .` را اجرا کنید. بدون `--lang=fa` پیام‌ها به زبان فرمان چاپ می‌شوند و ممکن است انگلیسی باشند.

## قاعده‌های حافظه برای گرداننده‌ها {#memory}

بک‌اند ماه‌ها اجرا می‌شود، پس هر فراخوانی وقتی تمام می‌شود آنچه ساخته آزاد می‌کند: ورودی رمزگشایی‌شده، پاسخ کدگذاری‌شده، رشته‌های خود درخواست و بخش‌های بارگذاری. از این دو قاعده می‌آید.

- **ورودی به اندازه‌ی فراخوانی‌اش زنده است.** گرداننده آن را می‌خواند، رد می‌کند و در خروجی‌اش برمی‌گرداند. متنی که باید بیشتر بماند (در `store/`، در حافظه‌ی نهان، در نخی که از فراخوانی بیشتر عمر می‌کند) نخست با `رشته.رونوشت` (`str.Clone`) کپی می‌شود. سرصفحه و پارامتر مسیر هم همین‌طورند. بستن آن به پرسمان `std/db` کپی نمی‌خواهد.
- **هرگز `mem.Free` یا `آزادسازی همه` را روی متن‌های ورودی رمزگشایی‌شده صدا نزنید.** فهرست‌های ورودی به گرداننده امانت داده می‌شوند: `افزودن`، `گذاشتن` و `رزرو` ابتدا فهرست امانتی را کپی می‌کنند و `آزادسازی` روی فهرست امانتی هیچ نمی‌کند، پس گرداننده می‌تواند نسخه‌ی خودش را هر طور بخواهد عوض کند. فهرستی که گرداننده بزرگش کرده مال خودش است و `defer args.sizes.Free()` چه بزرگ شده باشد چه نه درست است.

انبار پروژه‌ی آغازین الگو را نشان می‌دهد: کاربر تازه رونوشت نگه می‌دارد، نه رشته‌های درخواست.

```
همگانی تابع درج(نام: رشته، رایانامه: رشته، گذرواژه: رشته): کاربر:
    درهم := رمزنگاری.درهم گذرواژه(گذرواژه)
    _ق := همگام سازی.قفل کردن(قفل کاربران)
    ک := کاربر { id = شناسه بعدی، نام = رشته.رونوشت(نام)، رایانامه = رشته.رونوشت(رایانامه)، درهم گذرواژه = درهم }
    شناسه بعدی++
    کاربران.افزودن(ک)
    _ب := همگام سازی.باز کردن قفل(قفل کاربران)
    برگشت ک
پایان
```

هنوز نه: فهرستی که گرداننده می‌سازد و در خروجی برمی‌گرداند در حافظه می‌ماند (برای فهرست کوتاه حدود ۱۰۰ بایت در هر فراخوانی)، چون `store/` ممکن است همان فهرست را نگه داشته باشد. `tools/bash/test-api-rss.sh` در مخزن سلام پروژه‌ی آغازین و `tests/en/api/input_memory` را می‌سازد، هزاران ورودی درست، ردشده و بزرگ می‌فرستد و اگر مجموعه‌ی مقیم رشد کند شکست می‌خورد؛ `ASAN=1` همان فراخوانی‌ها را زیر پاک‌کننده‌ی آدرس اجرا می‌کند. برای ۱۰۰۰ فراخوانی از هر نوع `ok` چاپ کرد.

## اجرا در تولید {#deploy}

```
$ salam build --output=shop-server
$ PORT=8080 HOST=0.0.0.0 ./shop-server
listening on http://0.0.0.0:8080
grpc listening on port 50051
```

- نتیجه یک پرونده‌ی اجرایی است. `PORT` (پیش‌فرض ۸۰۸۰، `0` درگاه آزاد برمی‌گزیند) و `HOST` (پیش‌فرض `127.0.0.1`) نشانی را تعیین می‌کنند و `GRPC_PORT` درگاه gRPC را. برای HTTPS جلویش یک پراکسی معکوس مثل Caddy یا nginx بگذارید؛ سرور HTTP ساده می‌گوید.
- با SIGTERM یا SIGINT سرور اتصال تازه نمی‌گیرد، می‌گذارد فراخوانی‌های در حال اجرا تمام شوند، درگاه gRPC را می‌بندد و `توقف()` را صدا می‌زند.
- تنظیم‌ها هنگام ساخت از `salam.toml` می‌آیند و رازها از محیط. هر فیلد `پیکربندی` از متغیری خوانده می‌شود که نامش پس از `[api] env_prefix` از نام فیلد درمی‌آید و یک بار هنگام شروع بررسی می‌شود. مقدار نادرست شروع را متوقف می‌کند (در پروژه‌ی فارسی خود نام فارسی فیلد با زیرخط به‌جای فاصله، نام متغیر است):

```
$ env 'بیشینه_برگه=abc' PORT=0 ./shopfa
salam: configuration is not valid: بیشینه_برگه has the wrong type
$ echo $?
1
```

- `/_health` تا وقتی فرایند هست 200 می‌دهد. `/_ready` وقتی `آمادگی()` در `main.salam` درست برگرداند (یا نداشته باشد) 200 و وگرنه 503 می‌دهد، و این همان چیزی است که موازنه‌گر بار باید بپرسد. `/_metrics` تا وقتی مسیری برایش ننویسید خاموش است. هر سه را در `[api.ops]` می‌شود جابه‌جا کرد؛ رشته‌ی خالی یکی را خاموش می‌کند.
- گزارش دسترسی به خروجی استاندارد می‌رود، مثل `api method=GET path=/users/1 status=404 ms=0 id=8ae29ee4-2 lang=en` (`[api] access_log`). `id` شناسه‌ی درخواست است که به‌صورت `x-request-id` هم فرستاده می‌شود.

```
[api.ops]
health = "/healthz"
metrics = "/_metrics"
```

```
$ curl -s localhost:8080/healthz
{"status":"ok"}
$ curl -s localhost:8080/_metrics | head -6
# HELP api_requests_total Calls answered, by method, route and status.
# TYPE api_requests_total counter
api_requests_total{method="GET",route="unmatched",status="404"} 1
api_requests_total{method="GET",route="/users/:id",status="404"} 1
api_requests_total{method="GET",route="/users",status="200"} 1
# HELP api_errors_total Calls answered with a status of 500 or more.
```

متریک‌ها متن Prometheus هستند: شمار فراخوانی‌ها به تفکیک متد، الگوی مسیر و وضعیت، شمار پاسخ‌های 500 و بالاتر و یک نمودار میله‌ای زمان برای هر مسیر. با جابه‌جاشدن `health`، `/_health` می‌شود 404.

## گشتی در پروژه‌ی آغازین {#example}

پروژه‌ی آغازین را راه بیندازید (`salam init --type=api --rpc --lang=fa shopfa`، `cd shopfa`، `salam run`) و صدایش بزنید. هر POST به `Content-Type: application/json` نیاز دارد مگر `form` را فهرست کرده باشید. نخست یک بدنه‌ی بد، به فارسی و انگلیسی. نام خالی است، رایانامه دامنه ندارد و گذرواژه کوتاه است؛ گونه‌های اعتبارسنجی‌شده‌ی `types/user.salam` هر سه را یک‌جا جمع می‌کنند:

```
$ curl -s -i localhost:8080/users -H 'Content-Type: application/json' -H 'Accept-Language: fa' \
    -d '{"نام":"","رایانامه":"sara@","سن":9,"گذرواژه":"short"}'
HTTP/1.1 422 Unprocessable Entity
{"error":{"status":422,"code":"validation_failed","lang":"fa","message":"۳ فیلد معتبر نیست","request_id":"8af3e5bd-1","fields":[{"field":"نام","code":"length","message":"نام باید بین ۱ تا ۸۰ نویسه باشد","min":1,"max":80},{"field":"رایانامه","code":"format","message":"ایمیل معتبر نیست","format":"email"},{"field":"گذرواژه","code":"length","message":"گذرواژه باید بین ۱۲ تا ۱۲۸ نویسه باشد","min":12,"max":128}]}}
$ curl -s localhost:8080/users -H 'Content-Type: application/json' -H 'Accept-Language: en' \
    -d '{"نام":"","رایانامه":"sara@","سن":9,"گذرواژه":"short"}'
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"3 fields are not valid","request_id":"8af3e5bd-2","fields":[{"field":"نام","code":"length","message":"Name must be 1 to 80 characters","min":1,"max":80},{"field":"رایانامه","code":"format","message":"Email is not a valid email address","format":"email"},{"field":"گذرواژه","code":"length","message":"Password must be 12 to 128 characters","min":12,"max":128}]}}
```

حالا یک درخواست درست، یک ورود و حذف نگهبان‌دار. مسیر `POST /users` خودش وضعیت 201 را می‌گذارد؛ `DELETE /users/:id` نگهبان `auth` را از `[middleware]` دارد و چون نتیجه ندارد 204 برمی‌گرداند:

```
$ curl -s -i localhost:8080/users -H 'Content-Type: application/json' \
    -d '{"نام":"سارا","رایانامه":"sara@example.com","گذرواژه":"salam-salam-12"}'
HTTP/1.1 201 Created
{"id":1,"نام":"سارا","رایانامه":"sara@example.com"}
$ curl -s localhost:8080/sessions -H 'Content-Type: application/json' \
    -d '{"رایانامه":"sara@example.com","گذرواژه":"salam-salam-12"}'
{"توکن":"352b2e9400fa56521ff98d3b58cffc6d96e739a0815e28186ae7616970aeb977"}
$ curl -s -i -X DELETE localhost:8080/users/1
HTTP/1.1 401 Unauthorized
{"error":{"status":401,"code":"unauthorized","lang":"fa","message":"برای ادامه باید وارد شوید","request_id":"8af3e5bd-6"}}
$ curl -s -i -X DELETE localhost:8080/users/1 -H "Authorization: Bearer $TOKEN" | head -1
HTTP/1.1 204 No Content
```

کاربر حذف‌شده روی JSON-RPC (فراخوانی به همان `سرویس.یافتن` می‌رسد که `GET /users/:id` می‌رسد، پس همان `user_not_found` است)، سپس سند، کلاینت‌ها و آزمون‌های همین پروژه:

```
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":2,"method":"Users.یافتن","params":{"id":1}}'
{"jsonrpc":"2.0","error":{"code":-32004,"message":"کاربری با این شناسه نیست","data":{"status":404,"code":"user_not_found","lang":"fa","message":"کاربری با این شناسه نیست","request_id":"8af3e5bd-8"}},"id":2}
$ salam build --openapi=openapi.json --proto=shopfa.proto --client=salam:client --client=ts:client
$ salam test
ok   tests/users_test.salam: 6 آزمون پذیرفته شد (40.2ms)
موفق: 6 آزمون در 1 پرونده
```

هر چیز از کجا آمد: متن‌های 422 از `types/user.salam` و `locales/`، 401 از `نگهبان` در `middleware/auth.salam`، 404 کاربر ناموجود از `پرتاب خطا رابط‌برنامه.شکست(404، "user_not_found")` در `services/users.salam` و پنج پرونده‌ی تازه (`openapi.json`، `shopfa.proto`، `rpc.lock` و دو کلاینت) فقط از خود پوشه‌ها.

## خطاهای رایج {#mistakes}

| نشانه                                                    | علت و درمان                                                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `--client needs an API project`                          | پوشه `type = "api"` در `[project]` ندارد، یا در پوشه‌ی اشتباه اجرا کرده‌اید. در پوشه‌ی `salam.toml` و بی پرونده‌ی ورودی اجرا کنید. |
| `--proto` چیزی نمی‌نویسد                                 | پروژه متد rpc و قالب `protobuf` ندارد: `this project has no rpc/ methods and no protobuf format`.                                  |
| `salam migrate` پایگاه داده را پیدا نمی‌کند              | `--database=sqlite:file.db` بدهید یا فیلد `database_url` به `پیکربندی` اضافه کنید.                                                 |
| پس از یک فراخوانی در نام ذخیره‌شده زباله هست             | گرداننده متنی از ورودی را نگه داشته. با `رشته.رونوشت` کپی کنید.                                                                    |
| خرابی پس از `آزادسازی همه` در گرداننده (آزادسازی دوباره) | متن‌های ورودی رمزگشایی‌شده را آزاد نکنید؛ چارچوب پایان فراخوانی آزادشان می‌کند.                                                    |
| `configuration is not valid` هنگام شروع                  | متغیر محیطی یک فیلد `پیکربندی` گونه‌ی اشتباه دارد یا فیلد لازمی نیست. پیام نام متغیر را می‌گوید.                                   |
| `/_metrics` می‌شود 404                                   | تا وقتی `[api.ops] metrics` مسیری نگذارد خاموش است.                                                                                |
| درگاه gRPC وقتی دو سرور اجرا می‌شود اشغال است            | به هر کدام `GRPC_PORT` جدا بدهید؛ `PORT=0` فقط HTTP را جابه‌جا می‌کند.                                                             |

## خلاصه {#summary}

| کار                    | فرمان یا تنظیم                                                                                  |
| ---------------------- | ----------------------------------------------------------------------------------------------- |
| پروژه‌ی تازه           | `salam init --type=api [--rpc] [--lang=fa] NAME`                                                |
| پرونده‌ی تازه          | `salam new route\|rpc\|input\|output\|type\|model\|middleware\|service\|migration\|locale NAME` |
| دیدن همه‌ی فراخوانی‌ها | `salam routes [dir]`، `--source` برای کد ساخته‌شده                                              |
| سند API                | `[api] docs` هنگام اجرا، `salam build --openapi=FILE`                                           |
| طرح پروتوباف           | `salam build --proto=FILE`                                                                      |
| کلاینت‌ها              | `--client=salam:DIR`، `--client=ts:DIR`                                                         |
| آزمون                  | `tests/*_test.salam`، `api.Call`، `api.CallRpc`، `salam test`                                   |
| گام‌های پایگاه داده    | `migrations/`، `salam migrate up\|down\|status --database=URL`                                  |
| بک‌اند قدیمی           | `salam fix --structure`                                                                         |
| تولید                  | `PORT`، `HOST`، `GRPC_PORT`، `پیکربندی` از محیط، `/_ready`، `[api.ops]`                         |

درس‌های پیشین: [شروع](/learn/api-start/)، [مسیرها](/learn/api-routes/)، [داده](/learn/api-data/)، [خطاها](/learn/api-errors/)، [میان‌افزار](/learn/api-middleware/)، [لایه‌ها](/learn/api-layers/) و [پروتکل‌ها](/learn/api-protocols/).
