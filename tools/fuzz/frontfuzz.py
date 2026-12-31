#!/usr/bin/env python3
import argparse
import concurrent.futures
import os
import random
import re
import resource
import shutil
import subprocess
import sys
import tempfile
import time

TOKENS = [
    "(", ")", "[", "]", "{", "}", ":", "end", "func ", "struct ", "if ", "each ", "match ",
    '"', '"""', "`", "//", "/*", "\\", "\r\n", "\n", "\t", "    ",
    " ", "​", "‌", "‍", "⁠", "﻿", "‮", "ـ",
    "َ", "۱", "؛", "“", "”", "\u0000", "\xff", "\U0001f600",
    "x := ", "ret ", "println ", "as ", "=>", "?", "??", "<", ">", "&&", ";",
]


SNIPPET = re.compile(rb"^\s*(\d+\s*)?\|")


def mutate(rng, data):
    for _ in range(rng.randint(1, 3)):
        if not data:
            data = b"func main:\nend\n"
        kind = rng.randrange(7)
        i = rng.randrange(len(data) + 1)
        j = min(len(data), i + rng.randint(1, 40))
        if kind == 0:
            data = data[:i] + data[j:]
        elif kind == 1:
            data = data[:j] + data[i:j] + data[j:]
        elif kind in (2, 3):
            tok = rng.choice(TOKENS).encode("utf-8", "surrogatepass") if rng.random() < 0.9 else bytes([rng.randrange(256)])
            data = data[:i] + tok + data[i:]
        elif kind == 4:
            data = data[:i]
        elif kind == 5:
            lines = data.split(b"\n")
            if len(lines) > 2:
                a, b = rng.randrange(len(lines)), rng.randrange(len(lines))
                lines[a], lines[b] = lines[b], lines[a]
            data = b"\n".join(lines)
        else:
            lines = data.split(b"\n")
            if lines:
                k = rng.randrange(len(lines))
                lines[k] = lines[k].replace(b")", b"", 1) if rng.random() < 0.5 else lines[k].replace(b"end", b"", 1)
            data = b"\n".join(lines)
    return data


def classify(rc, out, timed_out):
    if timed_out:
        return "HANG"
    if rc < 0 or rc >= 128:
        return "CRASH"
    if rc not in (0, 1):
        return "BADEXIT"
    lines = [ln for ln in out.lower().split(b"\n") if not SNIPPET.match(ln)]
    low = b"\n".join(lines)
    if any(ln.startswith((b"panic:", b"salam panic:")) for ln in lines):
        return "ICE"
    for word in (b"internal error", b"internal compiler error", b"segmentation fault", b"assertion failed", b"stack overflow"):
        if word in low:
            return "ICE"
    return ""


def run_one(salam, path, timeout, env):
    try:
        p = subprocess.run(
            [salam, "check", path, "--no-color", "--log-level=error"],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout, env=env, cwd=os.path.dirname(path),
        )
        return p.returncode, p.stdout, False
    except subprocess.TimeoutExpired as e:
        return 0, e.stdout or b"", True


def cpu_seconds(salam, path):
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    subprocess.run(
        [salam, "check", path, "--no-color", "--log-level=error"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300,
    )
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    return (after.ru_utime - before.ru_utime) + (after.ru_stime - before.ru_stime)


def scaling(salam, limit):
    work = tempfile.mkdtemp(prefix="salam-scaling.")
    best = {}
    for n in (40000, 80000):
        path = os.path.join(work, "s%d.salam" % n)
        with open(path, "w") as f:
            f.write("func main:\n    println (1\n")
            for i in range(n):
                f.write("    x%d := %d\n" % (i, i))
            f.write("end\n")
        best[n] = min(cpu_seconds(salam, path) for _ in range(2))
    shutil.rmtree(work, ignore_errors=True)
    ratio = best[80000] / max(best[40000], 0.05)
    print("scaling: 40000 lines %.2fs cpu, 80000 lines %.2fs cpu, ratio %.2f (limit %.1f)" % (best[40000], best[80000], ratio, limit))
    return 1 if ratio > limit else 0


def main():
    ap = argparse.ArgumentParser(description="Mutation fuzzing of the lexer, parser and semantic analysis through salam check")
    ap.add_argument("salam")
    ap.add_argument("--corpus", nargs="*", default=["tests/en", "tests/fa", "tests/conformance"])
    ap.add_argument("--seconds", type=int, default=60)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--jobs", type=int, default=2)
    ap.add_argument("--timeout", type=int, default=20)
    ap.add_argument("--keep", default="")
    ap.add_argument("--scale", type=float, default=0.0)
    args = ap.parse_args()

    if args.scale > 0:
        return scaling(os.path.abspath(args.salam), args.scale)

    files = []
    for root in args.corpus:
        for dirpath, _dirs, names in os.walk(root):
            for n in names:
                p = os.path.join(dirpath, n)
                if n.endswith(".salam") and os.path.getsize(p) < 30000:
                    files.append(p)
    files.sort()
    if not files:
        print("frontfuzz: no corpus files found", file=sys.stderr)
        return 2

    salam = os.path.abspath(args.salam)
    env = dict(os.environ)
    work = tempfile.mkdtemp(prefix="salam-frontfuzz.")
    deadline = time.time() + args.seconds
    rng = random.Random(args.seed)
    state = {"n": 0, "bad": 0}
    if args.keep:
        os.makedirs(args.keep, exist_ok=True)

    def job(idx, seed_file, data):
        d = os.path.join(work, "j%d" % idx)
        os.makedirs(d)
        path = os.path.join(d, "f.salam")
        with open(path, "wb") as f:
            f.write(data)
        rc, out, to = run_one(salam, path, args.timeout, env)
        verdict = classify(rc, out, to)
        if verdict:
            print("%s seed=%d #%d from %s (exit %d)" % (verdict, args.seed, idx, seed_file, rc))
            print(out[-300:].decode("utf-8", "replace").strip())
            if args.keep:
                shutil.copy(path, os.path.join(args.keep, "%s_%d_%d.salam" % (verdict.lower(), args.seed, idx)))
        shutil.rmtree(d, ignore_errors=True)
        return bool(verdict)

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        pending = set()
        idx = 0
        while time.time() < deadline:
            while len(pending) < args.jobs * 2 and time.time() < deadline:
                src = rng.choice(files)
                with open(src, "rb") as f:
                    data = mutate(rng, f.read())
                idx += 1
                pending.add(pool.submit(job, idx, src, data))
            done, pending = concurrent.futures.wait(pending, return_when=concurrent.futures.FIRST_COMPLETED)
            for d in done:
                state["n"] += 1
                state["bad"] += 1 if d.result() else 0
        for d in concurrent.futures.as_completed(pending):
            state["n"] += 1
            state["bad"] += 1 if d.result() else 0

    shutil.rmtree(work, ignore_errors=True)
    print("frontfuzz: %d inputs, %d bad (seed %d)" % (state["n"], state["bad"], args.seed))
    return 1 if state["bad"] else 0


if __name__ == "__main__":
    sys.exit(main())
