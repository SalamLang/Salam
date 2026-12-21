# Web Workers, threads and Wasm

Design notes for [#5681](https://github.com/SalamLang/Salam/issues/5681).

## What a worker is not

A browser worker is not a thread that shares the memory of the program. It runs
its own script, and what is sent to it is copied. A closure, a pointer or a
container of the page cannot be sent.

So `thread`, `pool` and `chan` cannot be mapped onto workers without changing
what they mean: `spawn` takes a function with what it captured, and `chan` and
`sync` expect one memory. They keep reporting that the browser build does not
support them.

## Step 1: a worker is a second program (done)

`web.worker` starts a script and passes text both ways:

- the page: `Start`, `Post`, `OnMessage`, `OnError`, `Stop`
- the worker: `Receive`, `Reply`

The script is an ordinary `salam build --platform=js` output. Its `main` runs at
once because a worker has no document. Values travel as text, with
`encoding.json` for anything structured. Nothing changes in the compiler and no
special headers are needed.

## Step 2: one build for both (not done)

- A project lists its worker sources, and the web build writes each as its own
  script next to the pages, and the service worker saves them for offline use.
- Today the worker is built by hand and copied next to the page.

## Step 3: typed jobs (not done)

A job function with copyable arguments and result, called from the page as if it
were local. The compiler would have to check that the types can be copied, that
the function captures nothing and that it uses no global the page changes, and
then write the messages. This is the first point where something like `pool`
can exist in a browser, as a new API and not as `spawn`.

## Shared memory and Wasm threads (not done)

Real threads need a `SharedArrayBuffer`, atomic operations in the backend and in
`sync`, a memory shared between the instances, and a stack for each thread. They
belong to the Wasm target, not to the JavaScript one.

A browser gives `SharedArrayBuffer` only to a page served with:

```text
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

These must stay opt-in. With them the browser refuses every image, frame and
script of another origin that does not allow it. When Wasm threads arrive, one
project setting should make the dev server and the server rendering send both
headers.
