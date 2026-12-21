---
title: Protocols and formats: JSON, protobuf, gRPC and JSON-RPC
part: API projects
summary: One API project, many ways to call it: choose the body formats with [api] formats, serve protobuf over plain HTTP, add gRPC and JSON-RPC with the rpc folder, keep protobuf field numbers in rpc.lock, read the error mapping and tune compression
seo_title: API protocols in Salam: JSON, msgpack, XML, protobuf, gRPC, JSON-RPC and compression | Lesson
description: How a Salam API project speaks more than one protocol: [api] formats (json, msgpack, xml, form, csv, protobuf), content negotiation with 406 and 415, the rpc folder for gRPC and JSON-RPC 2.0, rpc.lock and the .proto file, the error table, gzip, brotli and zstd compression, and the codes E360, E363, E364, E375 and E376.
keywords:
lead: A handler never sees bytes. It reads req.Input() and returns a value, and the edge of the program decides how that value travels: as JSON, as protobuf over plain HTTP, as a gRPC message or as a JSON-RPC call. This lesson shows every format and protocol the framework knows, with real requests and real answers, the file that keeps protobuf field numbers stable, how errors are mapped, and how compression is chosen.
---

## One handler, many protocols {#why}

An API project (`type = "api"`, see [the first lesson](/learn/api-start/)) writes its handlers once. How the bytes look is decided at the edge, by the format of the body and by the protocol of the call. Inputs, outputs, validation, middleware, errors and languages ([data](/learn/api-data/), [errors](/learn/api-errors/), [middleware](/learn/api-middleware/)) work the same for all of them. Two folders hold handlers:

- `routes/`: called by method and path (`POST /users`). Formats: JSON by default, and the ones you list in `[api] formats`.
- `rpc/`: called by name (`Users.Find`). Protocols: JSON-RPC 2.0 over HTTP and gRPC over HTTP/2.

A project may have both. They call the same `services` with the same inputs and outputs, so the logic is written once and each handler is a few lines. The examples below use the starter that `salam init --type=api --rpc fmt` writes (the next lesson on [tools](/learn/api-tools/) shows its tree); only `salam.toml` changes.

## Body formats: [api] formats {#formats}

```
[api]
formats = ["json", "msgpack", "xml", "form", "csv", "protobuf"]
```

| format     | Content-Type and Accept                                    | in               | out                                    |
| ---------- | ---------------------------------------------------------- | ---------------- | -------------------------------------- |
| `json`     | `application/json`                                         | yes              | yes                                    |
| `msgpack`  | `application/msgpack`                                      | yes              | yes                                    |
| `xml`      | `application/xml`                                          | yes              | yes                                    |
| `form`     | `application/x-www-form-urlencoded`, `multipart/form-data` | yes              | no                                     |
| `csv`      | `text/csv`                                                 | no               | a `Vector` or `api.Page` of flat items |
| `protobuf` | `application/x-protobuf`, `application/protobuf`           | POST, PUT, PATCH | yes                                    |

- `json` is always on and is the default, whether you list it or not.
- The request body is decoded by its `Content-Type`; a type that is not listed is answered with 415 `unsupported_media_type`. The answer is encoded by `Accept`; when nothing in the header fits, the answer is 406 `not_acceptable`.
- A name that is not in the table is the error E376.

The same route, asked in four ways (three users were created first):

```
$ curl -s localhost:8080/users/1
{"id":1,"name":"User 1","email":"u1@example.com"}
$ curl -s localhost:8080/users/1 -H 'Accept: application/xml'
<?xml version="1.0" encoding="UTF-8"?>
<response><id>1</id><name>User 1</name><email>u1@example.com</email></response>
$ curl -s localhost:8080/users -H 'Accept: text/csv'
id,name,email
1,User 1,u1@example.com
2,User 2,u2@example.com
3,User 3,u3@example.com
$ curl -s localhost:8080/users/1 -H 'Accept: application/msgpack' | xxd
00000000: 83a2 6964 01a4 6e61 6d65 a655 7365 7220  ..id..name.User
00000010: 31a5 656d 6169 6cae 7531 4065 7861 6d70  1.email.u1@examp
00000020: 6c65 2e63 6f6d                           le.com
```

Bodies go in the same way. These three requests create three users:

```
$ curl -s localhost:8080/users -H 'Content-Type: application/json' -d '{"name":"Sara","email":"sara@example.com","password":"salam-salam-12"}'
$ curl -s localhost:8080/users -d 'name=Form+User&email=f@example.com&password=salam-salam-9'
{"id":4,"name":"Form User","email":"f@example.com"}
$ curl -s localhost:8080/users -H 'Content-Type: application/xml' -d '<user><name>Xml</name><email>x@example.com</email><password>salam-salam-12</password></user>'
{"id":1,"name":"Xml","email":"x@example.com"}
```

`curl -d` sends `application/x-www-form-urlencoded`, which is the `form` format. In a project that does not list `form` the same command is the most common first mistake, 415:

```
$ curl -s -i localhost:8080/users -d '{"name":"Sara"}'
HTTP/1.1 415 Unsupported Media Type
{"error":{"status":415,"code":"unsupported_media_type","lang":"en","message":"This content type is not supported","request_id":"8add776d-3"}}
$ curl -s -i localhost:8080/users/1 -H 'Accept: image/png'
HTTP/1.1 406 Not Acceptable
{"error":{"status":406,"code":"not_acceptable","lang":"en","message":"No answer can be given in the requested format","request_id":"8adef435-8"}}
```

A body that is an unknown name in the setting stops the check: `formats = ["json", "protobuff"]` gives

```
error[E376]: [api] formats has no format named 'protobuff'
 --> ./salam.toml:9:1
  = help: the formats are json, msgpack, xml, form, csv and protobuf
```

## Uploads and files {#files}

Two more kinds of body do not need a format name. A multipart body with a file is read into an input field of type `api.Upload` (it holds the `name`, the `type`, the `size` and the bytes; `[api] upload_limit` caps one file, and a file over it is the field error `too_large`). A handler whose result type is `api.FileResponse` answers with a file instead of a value:

```
pub func Get(_req: Request): api.FileResponse throw:
    mut f := try api.File("data/report.csv")
    f.name = "report.csv"
    ret f
end
```

A missing file is the normal 404 answer. `api.FileIn(dir, name)` takes a filename that came from the client and keeps it inside the folder. The file is sent with `Range`, `ETag` and 304 support, from its compressed copy when one exists, and with `Content-Disposition: attachment` when a download name is set. `salam routes` prints such a route as `-> api.FileResponse`. An rpc method cannot return it (E363), and the OpenAPI document lists the answer as binary.

A large upload does not have to sit in memory. Call `http.SetSpoolThreshold(bytes)` from `net.http` once (for example in `Start`): a request body above that size is written to a temporary file while it arrives, and so are the file parts of a multipart body. `http.SetSpoolDir(dir)` picks the folder, the system temp folder otherwise. An `api.Upload` then has `OnDisk()` true and `path` set, and `Save(path)` moves the file instead of copying bytes; the temporary files are removed when the handler returns. `http.SetRouteMaxBody("/upload", bytes)` sets the body limit of one path prefix and is checked against `Content-Length` before any byte is read, so a too large body is answered 413 at once. Spooling is off by default. A 60 MB upload to a server with it off peaked at 176 MB of memory; with a 1 MiB threshold the peak stayed at 1.8 MB, also for a 1 GB upload (Linux x64, native build, `curl -F`).

## Protobuf over plain HTTP {#protobuf-http}

`formats = ["protobuf"]` reads and writes the same messages as gRPC with no `rpc/` folder. The input of every POST, PUT and PATCH route and the result of every route become messages; their field numbers come from `rpc.lock` (below). Request and answer of `POST /users`, with the bytes written by `printf` (field 1 is the name, 2 the email, 4 the password; every text starts with its length):

```
$ printf '\012\004Sara\022\020sara@example.com\042\016salam-salam-12' | \
    curl -s -D h.txt -o b.bin localhost:8080/users \
    -H 'Content-Type: application/x-protobuf' -H 'Accept: application/x-protobuf' --data-binary @-
$ head -1 h.txt
HTTP/1.1 201 Created
$ xxd -p b.bin
08011204536172611a1073617261406578616d706c652e636f6d
```

The answer reads as: `08 01` field 1 (`id`) is 1, `12 04 Sara` field 2 (`name`), `1a 10 sara@...` field 3 (`email`). Rules worth knowing:

- A result that is not a struct is wrapped, because protobuf has only messages: `Vector<UserView>` is `UserViewList { repeated UserView items = 1; }`, and `str`, `int`, `i64`, `bool`, `float` are `StringValue`, `Int32Value`, `Int64Value`, `BoolValue`, `DoubleValue` with the field `value = 1` (the bytes of `google/protobuf/wrappers.proto`).
- An error answer is always JSON, whatever `Accept` says. Posting the same user twice gives `422` with `Content-Type: application/json` and the field error `taken`.
- proto3 does not send zero values, so a required field that is left out reads as `""`, 0 or `false`. Use a validated type ([data lesson](/learn/api-data/)) to refuse it; the rules still run on protobuf input, and a short password sent as protobuf is the same 422 `length` as in JSON.
- A path field (`PUT /users/:id`) may be left out of the body; sent in both places it is `duplicate_key`.
- A body that is cut short, declares a length past its end, holds a zero byte in a string or nests deeper than 32 messages is 400 `malformed_body`. A request with `\012\004Sa` (four bytes promised, two sent) is exactly that.
- A `char` travels as a `string`. A route with an `api.Upload` input takes no protobuf body (415).
- `[api.output]` (`keys`, `envelope`, `omit_empty`) shapes the text formats only, never protobuf.
- A type that has no protobuf form, such as `Vector<Vector<int>>`, is E375 at check time: `'Vector<Vector<int>>' has no protobuf form`, with the line of the handler.

## The rpc folder: gRPC and JSON-RPC {#rpc-folder}

Everything in `rpc/` is called by name. One file is one service, named after the file in PascalCase (`users.salam` is `Users`, `user_accounts` is `UserAccounts`); each `pub func` that takes `req: Request` is a method, with the same handler shape as a route:

```
pub func Find(req: Request): UserView throw:
    args := try req.Input() as UserRef
    ret try services.Find(args.id)
end

pub func Create(req: Request): UserView throw:
    args := try req.Input() as CreateUser
    ret try services.Create(args)
end
```

The input is the request message, the output the response message. `req.Header` reads the metadata and `req.SetHeader` writes trailing metadata. Settings go under `[rpc]`:

```
[rpc]
package = "shop.v1"
transports = ["jsonrpc", "grpc"]
port = 50051
jsonrpc_path = "/rpc"
```

- `package`: the protobuf package, so the gRPC path of `Users.Find` is `/shop.v1.Users/Find`.
- `transports`: `"jsonrpc"` and `"grpc"`. Without the key only JSON-RPC is on.
- `port`: the gRPC port (default 50051), overridden by the environment variable `GRPC_PORT`. JSON-RPC answers on the HTTP port, so `PORT=0` does not move gRPC.
- `jsonrpc_path`: where JSON-RPC listens (default `/rpc`).

Middleware reaches methods with the keys `"rpc:Users"` and `"rpc:Users.Create"`, and `salam routes` lists them after the routes:

```
$ salam routes
POST   /sessions       Login       -> SessionView          rate_limit
GET    /users          SearchUsers -> api.Page<UserView>   rate_limit
POST   /users          CreateUser  -> UserView             rate_limit
GET    /users/:id      UserRef     -> UserView             rate_limit
DELETE /users/:id      UserRef     -> -                    rate_limit, auth
rpc    Users.Create    CreateUser  -> UserView             rate_limit
rpc    Users.Find      UserRef     -> UserView             rate_limit
```

Two checks guard the folder. A file without a method is E360 (`'rpc/users.salam' has no method; add a pub func that takes req: Request`). The folder of a file is not part of the name, so `rpc/users.salam` and `rpc/admin/users.salam` are the same service, which is E364: `'rpc UserList' is answered by both 'rpc/admin/user_list.salam' and 'rpc/user-list.salam'`. A method with no input or no result uses the empty message, so `Ping` in `salam new rpc Orders` (no input, no result) is served over gRPC too.

## JSON-RPC 2.0 {#jsonrpc}

The method name is `Service.Method`, the parameters are the input, and the result is the output. Requests go to `POST /rpc`:

```
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":1,"method":"Users.Create","params":{"name":"Sara","email":"sara@example.com","password":"salam-salam-12"}}'
{"jsonrpc":"2.0","result":{"id":1,"name":"Sara","email":"sara@example.com"},"id":1}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":3,"method":"Users.Find","params":{"id":99}}'
{"jsonrpc":"2.0","error":{"code":-32004,"message":"No user has this id","data":{"status":404,"code":"user_not_found","lang":"en","message":"No user has this id","request_id":"8add776d-3"}},"id":3}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":4,"method":"Users.Nope","params":{}}'
{"jsonrpc":"2.0","error":{"code":-32601,"message":"This method does not exist","data":{"status":404,"code":"method_not_found","lang":"en","message":"This method does not exist","request_id":"8add776d-4"}},"id":4}
$ curl -s localhost:8080/rpc -d '{"jsonrpc":"2.0","id":5,"method":"Users.Create","params":{"name":"Sara","email":"sara@example.com"}}' -H 'Accept-Language: fa'
{"jsonrpc":"2.0","error":{"code":-32602,"message":"یک فیلد معتبر نیست","data":{"status":422,"code":"validation_failed","lang":"fa","message":"یک فیلد معتبر نیست","request_id":"8add776d-5","fields":[{"field":"password","code":"required","message":"گذرواژه الزامی است"}]}},"id":5}
```

- `error.message` is the translated message and `error.data` holds the whole error object of the [errors lesson](/learn/api-errors/) (`status`, `code`, `lang`, `fields`). The language comes from `Accept-Language` and the project's `[api.i18n]` settings, as for routes.
- A batch is an array of requests and is answered with an array. A request without an `id` is a notification and gets no answer: a batch of two requests, one of them a notification, returns one element.
- A body that is not JSON is `-32700` with 400 `malformed_body` in `data` and `"id":null`. `GET /rpc` is the usual 404: only POST is a call.
- The JSON-RPC endpoint reads the body as it is: unlike routes it does not decode `Content-Encoding`, and it does not need a `Content-Type` header.
- With the Persian source of the starter the method is `Users.یافتن`: the service name follows the filename (`users.salam`), the method name is the function's own.

## gRPC {#grpc}

gRPC runs on its own port with HTTP/2 and is served by `std/grpc`. The server prints both lines at start, and on SIGTERM or SIGINT it stops taking connections, lets running calls finish (up to ten seconds), closes the gRPC port and then calls your `Stop()`:

```
$ PORT=0 HOST=127.0.0.1 GRPC_PORT=50077 ./shop
listening on http://127.0.0.1:46279
grpc listening on port 50077
```

Any gRPC client works. Without one, `curl` can speak the protocol: a gRPC message is a zero byte, a four byte length and the protobuf bytes. `08 01` is "field 1 is 1", the `id` of `UserRef`:

```
$ printf '\000\000\000\000\002\010\001' | curl -s --http2-prior-knowledge \
    -H 'content-type: application/grpc' --data-binary @- \
    http://127.0.0.1:50051/shop.v1.Users/Find -D - | strings
HTTP/2 200
content-type: application/grpc+proto
grpc-accept-encoding: identity,gzip
Sara
sara@example.comgrpc-status: 0
x-request-id: 8add776d-b
```

The answer message follows the headers, and `grpc-status: 0` is the end. A failing call has no message, only trailers. The language comes from the `accept-language` metadata, and `content-language` says which one was used:

```
$ printf '\000\000\000\000\002\010\143' | curl -s --http2-prior-knowledge \
    -H 'content-type: application/grpc' -H 'accept-language: fa' --data-binary @- \
    http://127.0.0.1:50051/shop.v1.Users/Find -D - -o /dev/null
HTTP/2 200
content-type: application/grpc+proto
grpc-status: 5
grpc-message: %DA%A9%D8%A7%D8%B1%D8%A8%D8%B1%DB%8C %D8%A8%D8%A7 ...
content-language: fa
grpc-status-details-bin: CAUSLNqp2KfYsdio2LHbjCDYqNinINin24zZhiDYtNmG2KfYs9mHINmG24zYs9iq...
```

- `grpc-message` is the translated message, percent-encoded as the protocol demands (the `%DA%A9...` bytes are the UTF-8 text).
- `grpc-status-details-bin` is a `google.rpc.Status`: the field errors go in `google.rpc.BadRequest` (one violation per field), and the code and language in `google.rpc.ErrorInfo` and `google.rpc.LocalizedMessage`. An empty request to `Users/Create` in Persian ends with `grpc-status: 3` (`INVALID_ARGUMENT`) and three violations there.
- An unknown method is `grpc-status: 12` with `grpc-message: unknown method /shop.v1.Users/Nope`. A message that stops in the middle is status 13 with `the request ended in the middle of a message`.
- Compression per message (`grpc-encoding: gzip`) is part of `std/grpc`, announced with `grpc-accept-encoding: identity,gzip`.

## The .proto file {#proto}

Clients in other languages need the schema. `salam build --proto=FILE` writes the `.proto` file of every service, and of the routes too when `protobuf` is in `formats`. The flag builds the project for this computer and runs the program once to write the file (the next lesson covers [all the build flags](/learn/api-tools/)):

```
$ salam build --proto=shop.proto
$ cat shop.proto
syntax = "proto3";

package shop.v1;

service Users {
  rpc Find(UserRef) returns (UserView);
  rpc Create(CreateUser) returns (UserView);
}

message UserRef {
  int32 id = 1;
}

message UserView {
  int32 id = 1;
  string name = 2;
  string email = 3;
}

message CreateUser {
  string name = 1;
  string email = 2;
  optional int32 age = 3;
  string password = 4;
}
```

Types map as: `str` to `string`, `int` to `int32`, `i64` to `int64`, `float` to `double`, `bool`, a `Vector` to `repeated`, a `HashMap` with a scalar key to `map`, a struct to a message, an enum to a `string` with the member name, `api.Page<T>` to `TPage`, and a field with a default (or `T?`) to `optional`. A validated type is its base type; the checks live in the server. With `protobuf` in `formats` the file also lists each route above its message, for example `// POST /users takes CreateUser and returns UserView`.

## rpc.lock: numbers that never change {#lock}

A protobuf field number must never change, so the compiler keeps them in `rpc.lock` next to `salam.toml`. A check or a build writes it when gRPC or `protobuf` is on. **Commit it.** Without it the numbers are given again in the order of the fields. Each line is `Message.field = number type`, with the protobuf type, so a change of type can be found without the old source:

```
CreateUser.name = 1 string
CreateUser.email = 2 string
CreateUser.age = 3 int32
CreateUser.password = 4 string
```

Remove `age` from the input and add `phone: str = ""`, then run `salam check .`:

```
CreateUser.name = 1 string
CreateUser.email = 2 string
CreateUser.age = 3 int32 reserved
CreateUser.password = 4 string
CreateUser.phone = 5 string
```

- A new field gets the next free number. A removed field keeps its number as `reserved`, and the number is never given again.
- Reordering the fields of a struct or adding one never breaks a client. Renaming a struct starts a new message whose numbers begin again at 1.
- A change of type that is not wire compatible is E375. Put `UserRef.id = 1 string` in the lock while the field is an `int`:

```
error[E375]: field 'UserRef.id' changed type; protobuf clients would read it wrong
 --> ./rpc.lock:1:1
  = help: it was string and is now int32; keep the old type, or give the field a new name so it gets a new number
```

Names in a `.proto` file are ASCII. In a Persian project each service, method or message whose name is not an identifier is written in Latin letters followed by `_` and eight hex digits (the 32 bit FNV-1a hash of its UTF-8 text), with the real name in a comment, and a field becomes `field_N` with the real name as `json_name`. The hash depends on the text alone, so it stays until the name itself changes. The gRPC path then is `/shopfa.v1.Users/Yaftn_86558394`. Message names do not travel on the wire, so this never affects a client.

## Errors over gRPC and JSON-RPC {#errors}

The status of the error object decides the code in each protocol:

| HTTP status     | gRPC                     | JSON-RPC `error.code`                 |
| --------------- | ------------------------ | ------------------------------------- |
| 400, 422        | `INVALID_ARGUMENT` (3)   | -32602                                |
| 401             | `UNAUTHENTICATED` (16)   | -32001                                |
| 403             | `PERMISSION_DENIED` (7)  | -32003                                |
| 404             | `NOT_FOUND` (5)          | -32004 (-32601 for an unknown method) |
| 409             | `ALREADY_EXISTS` (6)     | -32009                                |
| 413, 429        | `RESOURCE_EXHAUSTED` (8) | -32029                                |
| 501             | `UNIMPLEMENTED` (12)     | -32601                                |
| 503             | `UNAVAILABLE` (14)       | -32050                                |
| 504             | `DEADLINE_EXCEEDED` (4)  | -32040                                |
| 500             | `INTERNAL` (13)          | -32603                                |
| unreadable body | 13 for a cut message     | -32700                                |

So the same `throw api.Fail(404, "user_not_found")` in a service is a 404 on `GET /users/99`, `NOT_FOUND` on `/shop.v1.Users/Find` and `-32004` on `Users.Find`. Guards and middleware that throw are mapped the same way: with `"rpc:Users.Create" = ["auth"]` in `[middleware]`, a call without a token is `grpc-status: 16` over gRPC and `-32001` over JSON-RPC.

## Compression {#compression}

Compression is on by default for HTTP answers. Settings:

```
[api.compression]
enabled = true
encodings = ["br", "zstd", "gzip"]
min_size = "1kb"
skip = ["/login*"]
```

- The encoding is chosen from the client's `Accept-Encoding` and its q values; for a tie the order of `encodings` decides. Every answer of a compressible type carries `Vary: Accept-Encoding`.
- Only answers that are worth it are compressed: at least `min_size`, of a compressible type (JSON, text, XML; not msgpack), and not already encoded. Protobuf and files that are already compressed (images, archives) are sent as they are.
- Answers made per call use fast levels (Brotli 4, Zstandard 3, gzip 6). A file in `public/` is served from a `.br`, `.zst` or `.gz` copy next to it when one exists.
- `skip` lists paths that never compress: an exact path, or a prefix that ends in `*`. Use it for an answer that holds a secret and also repeats what the client sent, because the compressed size can leak the secret (the BREACH attack).
- `enabled = false` turns compression off. An empty `encodings = []` does not: it means the default list.
- gRPC has its own per message compression and ignores these settings.

With `min_size = "100b"` the user list is compressed, and the encoding follows what the client accepts:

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

Request bodies sent with `Content-Encoding: br`, `zstd` or `gzip` are decoded before `req.Input()`, and `body_limit` applies to the decoded size, so a small compressed body cannot grow into a huge one (413 over the limit, 415 for an encoding the server does not know):

```
$ printf '{"name":"Zed","email":"z@example.com","password":"salam-salam-7"}' | gzip | \
    curl -s localhost:8080/users -H 'Content-Type: application/json' -H 'Content-Encoding: gzip' --data-binary @-
{"id":6,"name":"Zed","email":"z@example.com"}
```

## Common mistakes {#mistakes}

| Symptom                                     | Cause and fix                                                                                                                                |
| ------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| 415 `unsupported_media_type` from `curl -d` | cURL sends a form body. Add `-H 'Content-Type: application/json'`, or list `form`.                                                           |
| 406 `not_acceptable`                        | The `Accept` header names only formats the project does not serve. Add the format or fix the header.                                         |
| E376 in `salam.toml`                        | A name in `formats` is not one of the six.                                                                                                   |
| E375 on a handler                           | A type with no protobuf form (`Vector<Vector<int>>`). Change the type, or take `protobuf` and `grpc` out.                                    |
| E375 in `rpc.lock`                          | A field changed type. Keep the old type, or use a new field name.                                                                            |
| E364                                        | Two files give one service name. Rename one or join them.                                                                                    |
| E360 in `rpc/`                              | The file has no `pub func` that takes `req: Request`.                                                                                        |
| E363                                        | A result that is not a type of `outputs/`: a model, or `api.FileResponse` in an rpc method. Return an output type, or use a route for files. |
| gRPC call to the wrong port                 | gRPC listens on `[rpc] port` (50051) or `GRPC_PORT`, not on `PORT`.                                                                          |
| `-32700` for a gzip body at `/rpc`          | JSON-RPC does not decode `Content-Encoding`. Send it plain.                                                                                  |
| Numbers changed after a rebuild             | `rpc.lock` was not committed. Commit it.                                                                                                     |

## Summary {#summary}

| You want                       | You write                                                                   |
| ------------------------------ | --------------------------------------------------------------------------- |
| another body format            | `[api] formats = [...]`; the client picks with `Content-Type` and `Accept`  |
| protobuf without gRPC          | `formats = ["json", "protobuf"]`, commit `rpc.lock`                         |
| gRPC and JSON-RPC              | `rpc/name.salam` and `[rpc]` with `package` and `transports`                |
| call a method                  | `POST /rpc` with `Service.Method`, or `/package.Service/Method` over HTTP/2 |
| the schema for other languages | `salam build --proto=FILE`                                                  |
| stable field numbers           | `rpc.lock`, written by the compiler                                         |
| smaller answers                | `[api.compression]`; `enabled = false` turns it off                         |

Next: [layers](/learn/api-layers/) shows how the code behind these handlers is organised, and [tools](/learn/api-tools/) covers the commands, clients, tests and deployment.
