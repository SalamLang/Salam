#!/usr/bin/env python3
import argparse
import json
import os
import subprocess
import sys
import time

SCHEMA = "salam.compileperf.v2"
OLD_SCHEMA = "salam.compileperf.v1"
DEFAULT_BASELINE = "tools/ci/compile-perf-baseline.json"
EPILOG = """
The baseline is a file in the repository (tools/ci/compile-perf-baseline.json),
so a run on any machine compares against the same numbers and a stale cache
cannot turn a pass into a regression. CPU limits are scaled by the ratio of a
small fixed calibration loop measured now and when the baseline was recorded,
which absorbs most of the difference between runner machines.

To accept a real change (a deliberate slowdown, or after a speed up), run the
compile time workflow by hand or run this script locally with --update, and
commit the new baseline in a pull request that explains the change.
"""


def measure(salam, path, runs, timeout):
    best = None
    for _ in range(runs):
        p = subprocess.run(
            [salam, "check", path, "--time-report=json", "--no-color", "--log-level=error"],
            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=timeout,
        )
        report = None
        for line in p.stderr.decode("utf-8", "replace").splitlines():
            line = line.strip()
            if line.startswith("{") and '"salam.timereport.v1"' in line:
                report = json.loads(line)
        if report is None:
            raise RuntimeError("no time report from salam check %s (exit %d)" % (path, p.returncode))
        if not report["phases"]:
            raise RuntimeError("salam check %s read nothing; is the file there?" % path)
        entry = {
            "cpu_ms": round(report["cpu_ns"] / 1e6, 1),
            "wall_ms": round(report["wall_ns"] / 1e6, 1),
            "rss_mb": round(report["peak_rss"] / 1048576, 1),
            "phases": {k: round(v["cpu_ns"] / 1e6, 1) for k, v in report["phases"].items()},
        }
        if best is None or entry["cpu_ms"] < best["cpu_ms"]:
            best = entry
    return best


def calibrate():
    best = None
    for _ in range(5):
        t0 = time.process_time()
        x = 0
        for i in range(1500000):
            x = (x * 31 + i) & 0xFFFFFF
        t = (time.process_time() - t0) * 1000
        if best is None or t < best:
            best = t
    return round(best, 1)


def scale_for(base_cal, cur_cal):
    if not base_cal or not cur_cal:
        return 1.0
    return min(3.0, max(0.5, cur_cal / base_cal))


def compare(base, cur, cpu_tol, rss_tol, floor_ms, scale=1.0):
    problems = []
    rows = []
    for name, c in cur.items():
        b = base.get(name)
        if b is None:
            rows.append((name, "total cpu", None, c["cpu_ms"], "new"))
            continue
        checks = [("total cpu", b["cpu_ms"] * scale, c["cpu_ms"], cpu_tol, "ms"), ("peak rss", b["rss_mb"], c["rss_mb"], rss_tol, "MB")]
        for ph, v in c["phases"].items():
            if ph in b["phases"] and max(b["phases"][ph], v) >= 5 * floor_ms:
                checks.append(("phase " + ph, b["phases"][ph] * scale, v, cpu_tol, "ms"))
        for label, old, new, tol, unit in checks:
            limit = old * (1 + tol)
            slack = floor_ms if unit == "ms" else 2.0
            bad = new > limit and new - old > slack
            rows.append((name, label, old, new, "REGRESSED" if bad else "ok"))
            if bad:
                problems.append("%s %s: %.1f -> %.1f %s (+%.0f%%, limit +%.0f%%)" % (name, label, old, new, unit, (new / old - 1) * 100, tol * 100))
    return rows, problems


def main():
    ap = argparse.ArgumentParser(description="Per-phase compile time and peak memory of salam check against the baseline in the repository", epilog=EPILOG, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("salam")
    ap.add_argument("--files", default="tools/ci/compile-perf-files.txt")
    ap.add_argument("--baseline", default=DEFAULT_BASELINE)
    ap.add_argument("--update", action="store_true")
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--cpu-tolerance", type=float, default=0.30)
    ap.add_argument("--rss-tolerance", type=float, default=0.15)
    ap.add_argument("--floor-ms", type=float, default=100.0)
    ap.add_argument("--timeout", type=int, default=900)
    ap.add_argument("--output", default="")
    args = ap.parse_args()

    salam = os.path.abspath(args.salam)
    args.baseline = os.path.abspath(args.baseline)
    if args.output:
        args.output = os.path.abspath(args.output)
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
    with open(args.files) as f:
        paths = [l.strip() for l in f if l.strip()]
    cur = {}
    for path in paths:
        cur[path] = measure(salam, path, args.runs, args.timeout)
        e = cur[path]
        print("%-52s cpu %9.1f ms  rss %7.1f MB  %s" % (path, e["cpu_ms"], e["rss_mb"], " ".join("%s=%.0f" % kv for kv in e["phases"].items())))

    cal = calibrate()
    doc = {"schema": SCHEMA, "calibration_ms": cal, "files": cur}
    if args.output:
        with open(args.output, "w") as f:
            json.dump(doc, f, indent=2, sort_keys=True)
            f.write("\n")

    base = None
    base_cal = None
    if os.path.exists(args.baseline):
        with open(args.baseline) as f:
            loaded = json.load(f)
        if loaded.get("schema") in (SCHEMA, OLD_SCHEMA):
            base = loaded["files"]
            base_cal = loaded.get("calibration_ms")

    status = 0
    if args.update:
        with open(args.baseline, "w") as f:
            json.dump(doc, f, indent=2, sort_keys=True)
            f.write("\n")
        print("compile-perf: baseline written to %s (calibration %.1f ms); commit it in a pull request" % (args.baseline, cal))
    elif base is None:
        print("compile-perf: no usable baseline at %s; run with --update and commit the result" % args.baseline)
    else:
        scale = scale_for(base_cal, cal)
        print("compile-perf: calibration %.1f ms now, %s ms in the baseline, cpu limits scaled by %.2f" % (cal, base_cal, scale))
        rows, problems = compare(base, cur, args.cpu_tolerance, args.rss_tolerance, args.floor_ms, scale)
        for name, label, old, new, verdict in rows:
            if verdict != "ok":
                print("%-10s %s %s: %s -> %.1f" % (verdict, name, label, "-" if old is None else "%.1f" % old, new))
        for p in problems:
            print("REGRESSION " + p)
        if problems:
            print("compile-perf: if the change is deliberate, refresh %s with --update and commit it" % args.baseline)
        status = 1 if problems else 0
        print("compile-perf: %d checks, %d regressions" % (len(rows), len(problems)))
    return status


if __name__ == "__main__":
    sys.exit(main())
