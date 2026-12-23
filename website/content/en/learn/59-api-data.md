---
title: Inputs, outputs and checked types
part: API projects
summary: Describe what an API call reads and returns with plain structs: inputs and outputs, checked value types, defaults, optional fields, rules, paging, enums with data and the written form of every answer
seo_title: API inputs, outputs and validation in Salam: checked types, rules, paging and JSON shape | Lesson
description: Inputs and outputs of an API project in the Salam programming language: the inputs/ and outputs/ folders, req.Input(), where fields come from, checked types with length, range, format, pattern and values, defaults and optional fields, rules, api.Paging and api.Page, enums that carry data, keys camel, envelope data, and the errors E362, E363, E367, E369, E372, E373 and W373.
keywords: Salam API, input validation, req.Input, validated types, api.Page, api.Paging, JSON output, camelCase keys, envelope
lead: In an API project the contract with the client is two folders of plain structs: what a call reads and what it gives back. This lesson shows how a handler reads a typed input from the path, the query or the body, how checked types and rules say what valid means, what every kind of failure looks like on the wire, and how an output is built from a model without leaking it. Every example comes from one small project that was built and called with curl.
---

## The contract is two folders of plain structs {#contract}

An API project keeps what a client sends and what it gets back in two folders, apart from the code that does the work. `inputs/` holds one struct per call, `outputs/` one struct per answer, `types/` the checked value types both use, and `models/` the data the server keeps. The first two hold fields, `rule`s and a `check`, nothing else: no I/O and no other methods. The compiler reads them to build the checks, the OpenAPI document, the `.proto` file and the clients, so one description serves HTTP, gRPC and JSON-RPC. This lesson uses a small project, `shelf`, made with [salam init --type=api](/learn/api-start/):

```
shelf/
  salam.toml
  main.salam
  types/values.salam
  inputs/products.salam
  models/product.salam
  outputs/products.salam
  services/products.salam
  routes/products/index.salam
  routes/products/[id].salam
  routes/accounts.salam
  routes/orders.salam
  routes/notes.salam
  locales/en.toml
```

```
$ salam routes
POST   /accounts        Register       -> Registered              -
POST   /notes           NewNote        -> NoteView                -
POST   /orders          Order          -> OrderView               -
GET    /products        SearchProducts -> api.Page<ProductView>   -
POST   /products        NewProduct     -> ProductView             -
GET    /products/:id    ProductRef     -> ProductView             -
```

Each line is a call, the input it reads, the output it returns and the middleware on it (none here). The routes themselves are the subject of [the routes lesson](/learn/api-routes/); this one is about the data.

## Inputs: one struct per call {#inputs}

A handler reads its input with `try req.Input() as T`. `T` must be a struct of `inputs/`, one input per call, named after what the call does (`NewProduct`, `SearchProducts`, `ProductRef`). The call fills the fields, checks them all and either gives you a valid struct or throws one error that the framework answers with 422.

File `inputs/products.salam` (part):

```
pub struct ProductRef:
    pub id: ProductId
end

pub struct NewProduct:
    pub sku: Sku
    pub title: Title
    pub price: Price
    pub color: Color = ""
    pub email: Contact = ""
    pub phone: str = ""
    pub tags: Vector<str> = Vector {}
    pub note: str? = null
    rule anyof(email, phone)
end
```

File `routes/products/index.salam`:

```
pub func Get(req: Request): api.Page<ProductView> throw:
    args := try req.Input() as SearchProducts
    ret try services.Search(args)
end

pub func Post(req: Request): ProductView throw:
    args := try req.Input() as NewProduct
    req.SetStatus(201)
    ret try services.Create(args) as ProductView
end
```

Reading a type that is not in `inputs/`, for example a model, is the error E372:

```
E372: req.Input() reads a type of inputs/; 'Product' is not one (routes/products/[id].salam:2:17)
  help: declare the struct in inputs/, one input per call
```

## Where the fields come from {#sources}

Over HTTP `req.Input()` fills each field of the input by its name from three places, in this order:

1. the path, when the route has a segment of that name (`routes/products/[id].salam` gives the field `id`);
2. the query string, for `Get` and `Delete`;
3. the body, for `Post`, `Put` and `Patch`, read by its `Content-Type` (JSON by default).

Over gRPC and JSON-RPC the whole input is the message, so the same struct works for every protocol. A request that cannot even be read stops before any field check:

```
$ curl -i localhost:8080/products/abc
HTTP/1.1 400 Bad Request
{"error":{"status":400,"code":"invalid_param","lang":"en","message":"A parameter of the address is not valid","request_id":"8ade29d6-4"}}

$ curl -i 'localhost:8080/products/1?id=2'
HTTP/1.1 400 Bad Request
{"error":{"status":400,"code":"duplicate_key","lang":"en","message":"A field was sent in more than one place","request_id":"8ae5d3a3-11"}}

$ curl -i -X POST localhost:8080/products -H 'content-type: application/json' -d '{bad'
HTTP/1.1 400 Bad Request
{"error":{"status":400,"code":"malformed_body","lang":"en","message":"The request body could not be read","request_id":"8ade29d6-c"}}

$ curl -i -X POST localhost:8080/products -H 'content-type: text/plain' -d x
HTTP/1.1 415 Unsupported Media Type
{"error":{"status":415,"code":"unsupported_media_type","lang":"en","message":"This content type is not supported","request_id":"8ade29d6-d"}}
```

A body larger than `body_limit` (1 MB unless you set it) is answered with 413 `body_too_large`. A path value of the wrong type is 400, the same key in two places is 400, and the same key twice inside one body or query is a field error with the code `duplicate` (below). Three rules are checked at build time:

- a segment of the route needs a field of the same name in the input, and it must be an `int`, a `str` or a checked type built on them (E362);
- the input of a `Get` or `Delete` holds only what a query string can carry: scalars, checked types and `Vector`s of them (E367);
- the input is a struct of `inputs/` (E372).

```
E362: input 'SearchProducts' has no field for the path segment 'id' (routes/products/[id].salam:2:17)
  help: add a field named 'id' to the input, or rename the file

E367: field 'q' of a GET input cannot travel in a query string (routes/products/index.salam:2:17)
  help: a GET or DELETE input holds scalars, types of types/ and Vectors of them; send the rest in the body of a POST, PUT or PATCH
```

## Checked types: one value knows what valid means {#types}

A checked type is a distinct type (`type Name: base ... end`) whose body holds settings. Put them in `types/`; every input, output and model can use them. File `types/values.salam`:

```
pub type ProductId: int
    range = 1 to 2147483647
end

pub type Sku: str
    pattern = "^[A-Z]{3}-[0-9]{3}$"
end

pub type Title: str
    length = 1 to 80
end

pub type Price: int
    range = 1 to 1000000
    message = "The price is between 1 and 1000000"
end

pub type Color: str
    values = "red", "green", "blue"
end

pub type Contact: str
    format = "email"
end

pub type Handle: str
    length = 3 to 32
    func check() throw:
        if this == "admin":
            throw api.Invalid("reserved")
        end
    end
end
```

| setting   | Persian | base           | meaning                                                                   |
| --------- | ------- | -------------- | ------------------------------------------------------------------------- |
| `length`  | طول     | `str`          | number of characters, both ends included: `length = 1 to 80`              |
| `range`   | بازه    | `int`, `float` | smallest and largest value: `range = 18 to 120`                           |
| `format`  | قالب    | `str`          | a built-in format: `format = "email"`                                     |
| `pattern` | الگو    | `str`          | a regular expression, a search: write `^` and `$` to match the whole text |
| `values`  | مقادیر  | `str`, `int`   | the only values allowed: `values = "red", "green"`                        |
| `message` | پیام    | any            | the text of every failure of the type, in the default language            |

- The built-in formats are `email`, `url`, `uuid`, `date`, `datetime`, `time`, `phone` (E.164), `ip`, `hostname`, `slug`, `ulid` and, for Iran, `national_id_ir`, `mobile_ir`, `iban_ir` and `postal_code_ir`.
- `func check() throw` (Persian `بررسی`) runs after the settings, and only when they pass. `api.Invalid(code)` names the failure; its text comes from `locales/` ([the errors lesson](/learn/api-errors/#locales)).
- A distinct type is built on a number, `bool`, `char` or `str`, so there is no checked list type. Check the number of items of a `Vector` in the input's `check`.

A value of a checked type stays valid everywhere, not only at the edge. Turning a plain value into one with `as` checks it, the check can fail, so you write `try`. A constant that passes needs no `try`; one that fails stops the build:

```
title := try text as Title
sku := "ABC-100" as Sku

error[E155]: this call can throw an error: mark it with 'try' to pass the error on, or put it inside a 'try:' block to handle it
  help: 'as Title' checks a validated type and can fail: write 'try x as Title', or handle the error in 'try: ... catch'

error[E369]: "abc" is not a valid 'Sku': it fails pattern pattern=^[A-Z]{3}-[0-9]{3}$
```

Mistakes in a type body are E369: a setting that does not fit the base, a pattern that does not compile, an unknown format.

```
E369: 'range' does not apply to type str
error[E369]: pattern does not compile: [A-
error[E369]: unknown format 'emial'; the formats are email, url, uuid, date, datetime, time, phone, ip, hostname, slug, national_id_ir, mobile_ir, iban_ir, postal_code_ir and ulid
```

## What a failed input looks like {#checks}

The input is checked in two stages and every failure of a stage is collected. First the shape: wrong types, unknown keys, keys sent twice, missing fields and the input's `rule`s. Only when the shape is clean are the values checked: each field of a checked type that was sent gets its settings, then its `check`, then the input's own `check`. All failures of the stage come back as one answer, 422 `validation_failed`, with one entry in `fields` per field:

```
$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":"abc","title":"","price":0,"color":"pink","email":"x"}'
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"5 fields are not valid","request_id":"8ade29d6-8",
 "fields":[
  {"field":"sku","code":"pattern","message":"SKU is not in the expected form","pattern":"^[A-Z]{3}-[0-9]{3}$"},
  {"field":"title","code":"length","message":"Title must be 1 to 80 characters","min":1,"max":80},
  {"field":"price","code":"range","message":"The price is between 1 and 1000000","min":1,"max":1000000},
  {"field":"color","code":"values","message":"Color must be one of: red, green, blue","values":["red","green","blue"]},
  {"field":"email","code":"format","message":"Email is not a valid email address","format":"email"}]}}
```

The `code` is the same English word in every language, for programs; the `message` is in the language of the call, for people; the bounds of the setting (`min`, `max`, `values`, `pattern`, `format`) come with the entry. The value the client sent is never repeated in a message. The shape stage looks like this:

```
$ curl -X POST localhost:8080/products -H 'content-type: application/json' -d '{}'
{"error":{"status":422,"code":"validation_failed","lang":"en","message":"4 fields are not valid","request_id":"8ade29d6-9",
 "fields":[
  {"field":"sku","code":"required","message":"SKU is required"},
  {"field":"title","code":"required","message":"Title is required"},
  {"field":"price","code":"required","message":"Price is required"},
  {"field":"email","code":"anyof","message":"Send at least one of: email, phone","values":["email","phone"]}]}}

$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":1,"title":"T","price":"5","extra":1,"email":"a@b.co"}'
"fields":[
  {"field":"sku","code":"type","message":"SKU has the wrong type"},
  {"field":"price","code":"type","message":"Price has the wrong type"},
  {"field":"extra","code":"unknown","message":"This field is not expected"}]
```

Because the stages are separate, a request that breaks a `rule` shows only the shape problems first; once those are fixed the value problems appear. The field codes are `required`, `type`, `unknown`, `duplicate`, `length`, `range`, `format`, `pattern`, `values`, the rule names, and the codes your own `api.Invalid` and `api.FieldError` throw.

## Defaults mean "not given" {#defaults}

The default of a field is what it holds when the client did not send it, so a default is never checked: `email: Contact = ""` is legal although an empty text is not an email. A field with no default is required, and its absence is the field error `required`. A key whose value equals the default is the same as no key:

```
$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":"ABC-123","title":"T","price":5,"email":"","phone":"1"}'
{"id":6,"sku":"ABC-123","title":"T","price":5,"color":"","created_at":1766000100}

$ curl -X POST localhost:8080/products -H 'content-type: application/json' \
    -d '{"sku":"ABC-123","title":"T","price":5,"email":null,"phone":"1"}'
"fields":[{"field":"email","code":"type","message":"Email has the wrong type"}]
```

JSON `null` is not a way to say "not given" for a plain field; it is a wrong type. For that, use an optional field.

## Optional fields: T? {#optional}

A field of an optional type (`str?`, `Address?`) is absent when the client left the key out or sent `null`. Its default is `null`; read it with `.present` and `.value`. Input `NewNote` and its handler:

```
pub struct NewNote:
    pub text: str
    pub reply_to: str? = null
end

pub func Post(req: Request): NoteView throw:
    args := try req.Input() as NewNote
    mut target := ""
    if args.reply_to.present:
        target = args.reply_to.value
    end
    ret NoteView { is_reply = args.reply_to.present, reply_to = target }
end
```

```
$ curl -X POST localhost:8080/notes -H 'content-type: application/json' -d '{"text":"hi","reply_to":"x"}'
{"is_reply":true,"reply_to":"x"}
$ curl -X POST localhost:8080/notes -H 'content-type: application/json' -d '{"text":"hi","reply_to":null}'
{"is_reply":false,"reply_to":""}
$ curl -X POST localhost:8080/notes -H 'content-type: application/json' -d '{"text":"hi"}'
{"is_reply":false,"reply_to":""}
```

## Several fields together: rules and check {#rules}

A check that needs more than one field belongs to the input. `rule` lines say which fields go together: `rule anyof(a, b)` (at least one is set), `rule oneof(a, b)` (exactly one), `rule allornone(a, b)` (all or none), `rule atmostone(a, b)` (zero or one) and `rule a needs b` (when `a` is set, `b` must be). A field counts as set when its key was present. A failed rule is a field error whose code is the rule name. For anything else, write `func check() throw` in the struct and throw `api.FieldError(field, code)`; it runs after the fields and the rules. Input `Register`:

```
pub struct Register:
    pub handle: Handle
    pub password: str
    pub email: Contact = ""
    pub phone: str = ""
    rule anyof(email, phone)

    func check() throw:
        if this.handle == this.password:
            throw api.FieldError("password", "same_as_handle")
        end
    end
end
```

```
$ curl -X POST localhost:8080/accounts -H 'content-type: application/json' -d '{"handle":"admin","password":"x","email":"a@b.co"}'
"fields":[{"field":"handle","code":"reserved","message":"This handle is reserved"}]

$ curl -X POST localhost:8080/accounts -H 'content-type: application/json' -d '{"handle":"sara","password":"sara","phone":"+98912"}'
"fields":[{"field":"password","code":"same_as_handle","message":"The password must differ from the handle"}]

$ curl -X POST localhost:8080/accounts -H 'content-type: application/json' -d '{"handle":"sara","password":"secret"}'
"fields":[{"field":"email","code":"anyof","message":"Send at least one of: email, phone","values":["email","phone"]}]

$ curl -X POST localhost:8080/accounts -H 'content-type: application/json' -d '{"handle":"sara","password":"secret","phone":"+98912"}'
{"handle":"sara","ok":true}
```

Anything that needs the database, such as "this email is taken", is not an input check: the service throws the same `api.FieldError` and the client gets the same kind of answer ([the errors lesson](/learn/api-errors/#throw)).

## Embedding: api.Paging and your own parts {#embed}

`pub use Name` in a struct brings in the fields of another struct, flat: they are read and written at the same level, not under a key. `api.Paging` is the paging part of a list input: `cursor: str = ""` and `limit: int = 20`. Your own parts work the same way (a `pub use Origin` of a struct in `inputs/`).

```
pub struct SearchProducts:
    pub use api.Paging
    pub q: str = ""
    pub color: Color = ""
end
```

A list answers with `api.Page<T>`, the one shape of a page: `items`, `next` (the cursor of the next page, empty at the end) and `total` (`-1` when it is not counted). Building the page is the service's job:

```
mut page := api.Page {} as api.Page<ProductView>
page.items.Push(p as ProductView)
page.next = str.FromInt(id - 1)
page.total = 5
```

```
$ curl 'localhost:8080/products?limit=2&cursor=2'
{"items":[{"id":3,"sku":"ABC-100","title":"Lamp","price":1200,"color":"red","created_at":1766000000},
          {"id":4,"sku":"ABC-100","title":"Lamp","price":1200,"color":"red","created_at":1766000000}],"next":"4","total":5}
```

The bounds of `limit` are not enforced by `api.Paging`: `?limit=0` and `?limit=500` are accepted as they are, so the service must clamp the number it uses (the scaffold's service compares it with a `max_page` of `config.salam`). A `limit` that is not a number is the field error `type`, and `?limit=2&limit=3` is the field error `duplicate`.

## Nested structs, lists and maps {#nested}

An input may hold structs, `Vector`s and `HashMap`s of structs, and enums. Each level has its own defaults and required fields, and a failure names the full path, with the keys as written to the client:

```
pub struct Address:
    pub city: str
    pub zip: str = ""
end

pub struct Order:
    pub shape: Shape
    pub ship_to: Address
    pub extra: Vector<Address> = Vector {}
    pub labels: HashMap<str, str> = HashMap {}
end
```

```
$ curl -X POST localhost:8080/orders -H 'content-type: application/json' -d '{"shape":"Dot","ship_to":{"city":"Tehran"},"extra":[{"city":"A"},{"zip":"1"}]}'
"fields":[{"field":"extra[1].city","code":"required","message":"City is required"}]

$ curl -X POST localhost:8080/products -H 'content-type: application/json' -d '{"sku":"ABC-123","title":"T","price":5,"phone":"1","tags":"x"}'
"fields":[{"field":"tags","code":"type","message":"Tags has the wrong type"}]
```

A form can put each message next to its input with that path. The keys of a `HashMap` are data, not field names, so they are never renamed or reported as unknown.

## Enums that carry data {#enums}

An enum may be a field of an input or an output. It is written as `encoding/json` writes it: a case with fields is an object with the case name as its only key, a case without fields is just its name.

```
pub enum Shape:
    Dot,
    Rect(w: int, h: int),
    Circle(r: int)
end
```

```
$ curl -X POST localhost:8080/orders -H 'content-type: application/json' -d '{"shape":{"Rect":{"w":2,"h":3}},"ship_to":{"city":"Tehran"},"labels":{"first":"a"}}'
{"shape":{"Rect":{"w":2,"h":3}},"city":"Tehran","first_label":"a","extra_count":0}

$ curl -X POST localhost:8080/orders -H 'content-type: application/json' -d '{"shape":{"Rect":{"w":2}},"ship_to":{}}'
"fields":[{"field":"shape.Rect.h","code":"required","message":"H is required"},
          {"field":"ship_to.city","code":"required","message":"City is required"}]

$ curl -X POST localhost:8080/orders -H 'content-type: application/json' -d '{"shape":"Hexagon","ship_to":{"city":"T"}}'
"fields":[{"field":"shape","code":"values","message":"Shape must be one of: Dot","values":["Dot"]}]
```

Every field of a case is required unless it is optional, and a struct inside a case keeps its defaults. The OpenAPI document lists the cases under `oneOf`. The list in an unknown-case message names only the cases without fields.

## Outputs: what a client gets {#outputs}

A handler's result is one of: a struct of `outputs/`, a `Vector` or `api.Page` of one, a scalar (`str`, `int`, `bool`), `api.FileResponse`, or nothing (then the answer is 204). A model is never a result, so a stored field such as a password hash cannot reach a client by mistake:

```
E363: 'Product' cannot be a result; return a type of outputs/ (routes/products/[id].salam:1:5)
  help: a result is a type of outputs/, a Vector or api.Page of one, str, int, bool or nothing; models stay on the server
```

The model, the output and the conversion with `as`:

```
pub struct Product:
    pub id: ProductId
    pub sku: Sku
    pub title: Title
    pub price: Price
    pub color: str = ""
    pub tags: Vector<str> = Vector {}
    pub created_at: i64 = 0
    pub cost: int = 0
end

pub struct ProductView:
    pub id: ProductId
    pub sku: Sku
    pub title: Title
    pub price: Price
    pub color: str
    pub created_at: i64
end

ret try services.Find(args.id) as ProductView
```

`as` turns a model into an output by copying the fields of the same name, through nested structs and `Vector`s too (`users as Vector<UserView>`). The field `cost` of the model is not in the output, so it is not in the answer. Each field of the output needs a field of the same name and type in the model, or a default:

```
error[E373]: 'Product' has no field 'colour' of type str to fill 'ProductView.colour'
 --> services/products.salam:23:25
```

A field of an output named like a secret (`password`, `token`, `secret`, `hash`, `key`, or a name ending in one) is a warning, because outputs are sent to clients:

```
warning[W373]: output 'ProductView' has a field 'token'; outputs are sent to clients
 --> outputs/products.salam:7:9
  help: leave the field out of the output; keep it in a model, which stays on the server
```

Other result shapes, as the routes `/colors`, `/ping` and `/count` of the project answer them:

```
$ curl localhost:8080/colors
[{"name":"red","hex":"#f00"},{"name":"blue","hex":"#00f"}]
$ curl localhost:8080/ping
"pong"
$ curl localhost:8080/count
42
```

## How an output is written {#shape}

Three settings in `salam.toml` change the written form of every output and the keys of every input, so the Salam code does not change:

```
[api.output]
keys = "camel"
envelope = "data"
omit_empty = true
```

| setting      | values                         | effect                                                                                                                                                                                                                                                        |
| ------------ | ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `keys`       | `"snake"` (default), `"camel"` | with `"camel"`, `created_at` is written `createdAt`, and `shipTo` is read as `ship_to`; the snake spelling is still accepted. Only struct fields are renamed: `HashMap` keys and enum case names are data. The `field` of an error uses the client's spelling |
| `envelope`   | `"none"` (default), `"data"`   | with `"data"` a result is `{"data": ..., "meta": {...}}`; a page puts `next` and `total` in `meta`. Errors keep their own shape                                                                                                                               |
| `omit_empty` | `false` (default), `true`      | leaves out keys whose value is empty, zero, false or null                                                                                                                                                                                                     |

```
$ curl localhost:8080/products/1
{"data":{"id":1,"sku":"ABC-100","title":"Lamp","price":1200,"color":"red","createdAt":1766000000},"meta":{"request_id":"8ae4d6d1-1","lang":"en"}}

$ curl 'localhost:8080/products?limit=2'
{"data":[{"id":1,...},{"id":2,...}],"meta":{"next":"2","total":5,"request_id":"8ae4d6d1-2","lang":"en"}}

$ curl -X POST localhost:8080/orders -H 'content-type: application/json' -d '{"shape":"Dot","shipTo":{}}'
"fields":[{"field":"shipTo.city","code":"required","message":"City is required"}]
```

With `omit_empty` the order answer above has no `first_label` and no `extra_count`, because they are empty and zero.

## Common mistakes {#mistakes}

| code | what happened                                                                                                      | fix                                                    |
| ---- | ------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------ |
| E372 | `req.Input()` reads a struct that is not in `inputs/`                                                              | declare the input there, one per call                  |
| E362 | a route segment has no field of that name in the input, or the field is not `int`, `str` or a checked type of them | add the field or rename the file                       |
| E367 | a `Get` or `Delete` input has a field that a query string cannot carry (a struct)                                  | use scalars and `Vector`s, or make the call a `Post`   |
| E369 | a setting does not fit its base, a pattern does not compile, an unknown format, or a constant that fails its type  | fix the type body or the constant                      |
| E155 | `x as Title` without `try`                                                                                         | write `try x as Title`                                 |
| E363 | a model, or another struct outside `outputs/`, is the result                                                       | return an output and convert with `as`                 |
| E373 | an output field has no field of the same name and type in the model, and no default                                | add it to the model or give the output field a default |
| W373 | an output field is named like a secret                                                                             | keep it in the model                                   |

## Summary {#summary}

| you want                                       | write                                                                             |
| ---------------------------------------------- | --------------------------------------------------------------------------------- |
| read a call's data                             | `args := try req.Input() as NewProduct`, a struct of `inputs/`                    |
| check one value                                | a type in `types/` with `length`, `range`, `format`, `pattern`, `values`, `check` |
| check fields together                          | `rule anyof(a, b)` and `func check() throw` in the input                          |
| make a field optional                          | `pub note: str? = null`, then `.present` and `.value`                             |
| make a field not required                      | give it a default; a default is never checked                                     |
| page a list                                    | `pub use api.Paging` in the input, `api.Page<T>` as the result                    |
| send a choice with data                        | an `enum`, written `{"Rect":{"w":2,"h":3}}`                                       |
| answer without leaking a model                 | an output struct and `try services.Find(id) as ProductView`                       |
| change key case, wrap results, drop empty keys | `[api.output]` with `keys`, `envelope`, `omit_empty`                              |

Next: how every failure is turned into an answer and a message in the caller's language, in [errors and languages](/learn/api-errors/). The routes that carry these inputs are in [routes and handlers](/learn/api-routes/), and the layers that keep models and outputs apart are in [layers and placement](/learn/api-layers/).
