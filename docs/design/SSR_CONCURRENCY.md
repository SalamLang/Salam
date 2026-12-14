# Concurrent page renders in the generated server

## The problem

The generated page server renders one page at a time. `ssrpage.PageBegin` takes a global mutex and the page state (`_pg_*` in `std/net/internal/ssrpage` plus the call cache, the style table and the row cursors) lives in package globals. Static files and server function calls run on their own threads and are not held, but two page renders never overlap. PR 4922 bounded the damage of a hanging backend: an http call made during a render is cut off at the render budget (`SALAM_RENDER_TIMEOUT_MS`, 3000 ms by default) and a page request that waits longer than the budget for its turn gets 503. Renders still take turns, so a page that is slow because of CPU or a blocking call that is not http holds every other page for its whole duration.

## What the language gives us

- No thread-local globals. A package global is one value for the process. The sync package has mutexes, condition variables and atomics, nothing keyed by thread.
- `PageActive` and `rendergate.Remaining` already identify "my thread" by comparing `pthread_self` (or `GetCurrentThreadId`) with a stored owner. That works for one owner at a time, not for many.
- The generated render function calls `PageBegin`, then a long list of `Page*` helpers (`PageHtml`, `PageStyle`, `PageSlot`, `PageCur`, `PageBack`, `PageAdd`, `PageSplice`, ...), then `PageRespond` and `PageEnd`. Those calls are emitted by `compiler/sal_layout/layout_ssr.salam` and `layout_lower.salam`, and `std/web/page.salam` uses them too.
- The http server accepts on one thread, hands each connection to the event loop or to a thread per connection, and calls the render function on that thread.
- `fork` is available on Linux and macOS (`os/process`), not on Windows or wasm.

## Options

### A. A per-render context passed through generated code

Turn the `_pg_*` globals into a struct and give every `Page*` helper a context argument. This is the cleanest result and works on every backend, but it changes the signature of about 40 std functions that the emitter, `std/web/page.salam`, the interpreter, the js and wasm backends and the tests all call by name. The generated code of every existing site changes, the previous release seed cannot compile the new calling convention, and the compiler and std have to land together (see the std bootstrap gap). It is the right long term shape and the largest change by far.

### B. Thread-local storage as a language or std feature

Add `thread` globals, or a `threadlocal` std package (`pthread_key_create` / `TlsAlloc`, `__thread` in the C backend, a TLS segment in the native backend, `thread_local` globals in LLVM, a per-thread map in js and the interpreter). Every backend needs its own support, the native backend needs relocations for each OS and architecture, and wasm has no threads at all. Page state then becomes per thread with no change to the helpers. It is also a language feature with its own syntax, checker rules and docs, and the work is bigger and riskier than the problem.

### C. Pre-fork workers sharing the listening socket

Bind the listening socket once, fork N-1 copies of the process before any server thread exists, and let each process run its own accept loop on the inherited socket. The kernel hands every new connection to one of the processes blocked in `accept`. Each process has its own `_pg_*` globals, so renders in different processes overlap with no change to the page helpers, the emitter, the other backends or the generated code. It needs `fork`, so it works on Linux and macOS and falls back to the current single process on Windows and wasm.

Costs: memory is multiplied by N, and in-memory state is per process. A global or cache that user code changes is not shared; session tokens are signed with a secret that is made before the fork, so a token from one worker is valid in all of them. Threads that user code starts before the server runs exist only in the first process. A process that has already accepted a connection keeps it, so a hung render still holds the connections that landed on that process, while new connections go to the others when those are waiting in `accept`.

## Choice

C, behind `SALAM_SSR_WORKERS`, off by default (unset means 1). It gives real parallelism now, touches only the std http server and the page server entry point, works unchanged for every backend that builds the generated server (C, LLVM and native all call the same std code), and degrades to the old behaviour where `fork` does not exist. A and B stay open as the way to get parallel renders inside one process; A is the one to pick when the page helpers are next reworked, because it also removes the global mutex.

## Implementation

- `http.RunBackgroundWorkers(s, n)` in `std/net/http/server.salam`: binds, claims the server slot, forks `n - 1` children, then every process starts its accept loop on the shared descriptor. With `n <= 1` it is `RunBackgroundPort`. Children set a flag read by `http.IsWorker`.
- A child starts a watcher thread that checks `getppid` once a second and calls `_exit` when the first process is gone, so workers never outlive the server. Zombie children are reaped by whoever owns the parent (init when the parent is killed).
- `ssr.PrimeSecret` makes the session secret before the fork so every worker signs and verifies with the same one.
- `ssrpage.PageServe` reads `SALAM_SSR_WORKERS` (clamped to 1 to 64, ignored when the dev reload server is on) and prints the "listening" line from the first process only.
- Every worker has its own render gate and render budget, so the 504 and 503 behaviour of PR 4922 holds per process.

## Verification

`tools/bash/test-ssr-workers.sh` (in the default runner): four workers answer a burst of requests from more than one process, a session token from one worker is accepted by all, a burst of eight CPU heavy pages finishes faster with four workers than with one (reported, not enforced, because the box may be loaded), and the workers are gone after the server is stopped. `test-ssr-concurrency.sh` and `test-ssr-rss.sh` run unchanged with the setting unset.

## What remains

- A worker that crashes is not restarted.
- Work spreading is the kernel's: there is no hand-off of a connection from a busy worker to an idle one, so one hung render still delays the connections already accepted by that process (the render budget bounds it).
- In-process parallel rendering (options A or B).
