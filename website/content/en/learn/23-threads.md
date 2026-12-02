---
title: Concurrency
part: Larger programs
summary: Threads with spawn and join, sharing data safely, channels and parallel loops
seo_title: Threads and concurrency in Salam | Lesson 23 of the Salam course
description: Concurrency in Salam: starting threads with spawn and join, passing data to a thread, protecting shared data with a mutex or an atomic counter, wait groups, channels and parallel loops with pool.
keywords:
lead: A Salam program can do several things at once, across the cores of the processor. This lesson starts a thread, hands it data, and then shows the tools that keep threads from stepping on each other.
---

## spawn and join {#spawn}

`spawn(function)` starts the function on a new thread and gives back its handle, a number. `join(handle)` waits for that thread to finish. Until you join it, the thread and `main` run side by side, and `main` should not read what the thread is still writing.

{{example.threads}}

Every thread you start should be joined exactly once. If `main` returns while a thread is still running, that thread is stopped in the middle of its work.

## Giving a thread its own data {#data}

A thread function may take no parameters, or exactly one pointer: `spawn(function, data)`. The pointer is how each thread gets its own piece of the work, and it is also where the thread leaves its result. The data has to stay alive while the thread runs, so it lives on the heap: allocate it with `mem.Allocate` and free it after `join`.

{{example.threads-arg}}

The two threads each sum half of the numbers from 1 to 1000. They never touch the same memory, so they need no coordination at all. That is the easiest kind of concurrent program to get right.

## Shared data and the mutex {#mutex}

When two threads change the same variable, their updates can collide. `count += 1` is really three steps (read, add, write), and if two threads read the same old value, one of the additions is lost. Take the lock out of the next example and the total comes out below 200000, and different on every run.

A mutex from the `sync` package fixes this: between `sync.Lock` and `sync.Unlock` only one thread at a time can be inside. Keep that stretch short, and release the mutex with `sync.Destroy` when the program no longer needs it.

{{example.threads-mutex}}

## Atomic counters {#atomic}

For a single number that many threads bump, the `atomic` package is lighter than a mutex. `atomic.Add` does the read, the add and the write as one step that nothing can interrupt. `atomic.Load` reads the value, and `Store`, `Swap` and `CompareAndSwap` cover the other usual needs.

{{example.threads-atomic}}

## Waiting for a group {#waitgroup}

With many threads, one variable per handle gets awkward. Put the handles in a `Vector<i64>` and join them in a loop. A `sync.WaitGroup` answers a related question, "have all of them finished their part?": `sync.Add` sets how many to wait for, each worker calls `sync.Done` when it is finished, and `sync.Wait` blocks until the count reaches zero.

{{example.threads-waitgroup}}

## Channels {#chan}

A channel from the `chan` package carries values from one thread to another, so the threads share nothing but the channel itself. `init(n)` gives it room for `n` values; `send` waits while it is full and `recv` waits while it is empty. After `close()` nothing more can be sent, and once the remaining values are taken, `recv` sets its `ok` argument to `false`. That is the signal for a worker to stop.

{{example.threads-chan}}

The two workers take jobs in whatever order they happen to get them, but the sum does not depend on that order, so the output is the same on every run. With `init(0)` the channel holds nothing: `send` waits until a receiver takes the value, so the two threads meet. `recv_timeout` and `send_timeout` give up after a number of milliseconds.

## Parallel loops {#pool}

Often all you want is to run the same loop body over many indices on all the cores. `pool.ParallelFor(n, workers, body)` calls `body(i)` for every `i` from 0 to `n - 1` on `workers` threads and returns when all of them are done. `pool.ParallelForAuto` uses one worker per core, and `pool.CPUCount()` tells you how many cores there are.

{{example.threads-pool}}

A lambda captures the variables around it by value, so the body cannot add to a local `total`. Instead each call writes its own slot of shared memory, and `main` adds the slots up after the loop.

## Tasks with go {#go}

`spawn` starts one operating-system thread per call and nothing limits how many. For many small jobs, write `go` before a function call: it runs the call as a task on a shared pool with one worker per core and a bounded queue, and waits when the queue is full, so a fast loop cannot pile up unlimited work. `pool.GoWait()` waits for every task. The file needs `import pool`.

```
import pool

func main:
    repeat 100 in i:
        go work(i)
    end
    pool.GoWait()
end
```

The arguments are worked out when the `go` line runs, not when the task starts, so `go work(i)` inside a loop sends each turn's own value. `go` stays an ordinary name everywhere else, so a variable called `go` keeps working. For a result, an error, a limit of your own or a task that waits on other tasks, use `pool.Async`, `pool.NewGroup` and `pool.NewElastic` from [pool](/std/pool/).

## Tasks that return a value {#task}

A `go` call has no result. When a job should hand back a value, start it with `pool.StartTask(p, sample, fn)` and collect it with `pool.AwaitTask(t)`. The second argument is a sample value that only fixes the type, so `0` makes a `Task<int>` and `""` a `Task<str>`. `pool.TaskDone(t)` checks without waiting and `pool.DiscardTask(t)` frees the task. A task has no error channel, so put the status in the value you return.

{{example.task-value}}

## More tools {#more}

| Need                                     | Reach for                                                |
| ---------------------------------------- | -------------------------------------------------------- |
| Many readers, an occasional writer       | `sync.RWMutex` with `RLock` and `WLock`                  |
| Sleeping until a condition holds         | `sync.CondVar` with `WaitCond`, `Signal` and `Broadcast` |
| At most N threads at once                | `sync.Semaphore` with `Acquire` and `Release`            |
| Setup that must run only once            | `sync.Once` with `sync.Do`                               |
| A one-time stop signal                   | `atomic.Flag` with `TestAndSet`                          |
| Cancelling work, or giving it a deadline | `ctx.WithCancel`, `ctx.WithTimeout` and `ctx.IsDone`     |
| A thread with deep recursion             | `thread.SpawnStack`, which sets the stack size           |

## Rules of thumb {#rules}

- Join every thread you spawn, and read its results only after the join.
- Data that two threads both change needs a mutex, an atomic or a channel. Data that only one thread touches needs nothing.
- Threads reach shared state through globals or through the pointer given to `spawn`. A lambda's captured variables are copies.
- Free what you create: `sync.Destroy`, `sync.DestroyWaitGroup`, `atomic.DestroyI64` and a channel's `free()`.
- If the output must be the same on every run, print from `main` after the joins, not from inside the workers.

> [!NOTE]
> Each of these packages has a full page in the library reference: [thread](/std/thread/), [sync](/std/sync/), [atomic](/std/atomic/), [chan](/std/chan/), [pool](/std/pool/) and [ctx](/std/ctx/).
