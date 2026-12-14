#!/usr/bin/env python3
"""Times the programs tools/bash/native-bench-stage.sh built.

For each benchmark the builds with and without the vectorizers must print the
same, and so must the clang build where there is one; a clang build that
disagrees is left out of the timing. Every build is then run NATIVE_BENCH_REPS
times (11 by default), taking turns so a slow spell of a shared machine hits all
of them. The times are for reading: only a differing output of any two builds, a
failed run or a failed build gives a non-zero exit status.

Usage: native-bench-time.py <dir> [runner]
"""

import math
import os
import platform
import re
import subprocess
import sys
import threading
import time

REPS = int(os.environ.get("NATIVE_BENCH_REPS") or "11")
TIMEOUT = 600
EMPTY = "00_empty"
FLOOR_FACTOR = 5


def cpu_name():
    if sys.platform == "darwin":
        out = subprocess.run(
            ["sysctl", "-n", "machdep.cpu.brand_string"], stdout=subprocess.PIPE, check=False
        )
        return out.stdout.decode("utf-8", "replace").strip()
    if os.path.isfile("/proc/cpuinfo"):
        with open("/proc/cpuinfo", encoding="utf-8", errors="replace") as handle:
            for line in handle:
                if line.lower().startswith("model name"):
                    return line.split(":", 1)[1].strip()
    return os.environ.get("PROCESSOR_IDENTIFIER") or platform.processor()


def find_builds(directory):
    builds = {}
    for entry in os.listdir(directory):
        match = re.match(r"^(.+)\.(on|off|clang)(\.exe)?$", entry)
        if match:
            path = os.path.join(directory, entry)
            os.chmod(path, 0o755)
            builds.setdefault(match.group(1), {})[match.group(2)] = path
    return builds


def output_of(command, directory):
    try:
        done = subprocess.run(
            command,
            cwd=directory,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=TIMEOUT,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        return None, str(error).encode()
    return done.returncode, done.stdout


def time_of(command, directory):
    """Wall time in microseconds and exit status of one run.

    Waiting with a timeout polls with growing sleeps on Linux and macOS, which
    rounds every time up to the next poll, so a timer kills a stuck program and
    the wait itself has no timeout.
    """
    start = time.perf_counter()
    with subprocess.Popen(
        command,
        cwd=directory,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    ) as process:
        watchdog = threading.Timer(TIMEOUT, process.kill)
        watchdog.start()
        status = process.wait()
        elapsed = (time.perf_counter() - start) * 1e6
        watchdog.cancel()
    return elapsed, status


def median(values):
    ordered = sorted(values)
    half = len(ordered) // 2
    if len(ordered) % 2:
        return ordered[half]
    return (ordered[half - 1] + ordered[half]) / 2


def geomean(values):
    return math.exp(sum(math.log(value) for value in values) / len(values))


def show_difference(expected, got):
    lines = [output[1].decode("utf-8", "replace").splitlines() for output in (expected, got)]
    first = 0
    while first < min(len(lines[0]), len(lines[1])) and lines[0][first] == lines[1][first]:
        first += 1
    for label, output, text in (("expected", expected, lines[0]), ("got", got, lines[1])):
        print(
            "    %s (exit %s, from line %d): %s"
            % (label, output[0], first + 1, text[first : first + 4])
        )


def measure(directory, builds, runner):
    results = {}
    differ = []
    mismatch = []
    broken = []
    for name in sorted(builds):
        kinds = builds[name]
        if "on" not in kinds or "off" not in kinds:
            broken.append("%s: a native build is missing" % name)
            continue
        commands = {kind: runner + [path] for kind, path in kinds.items()}
        outputs = {kind: output_of(cmd, directory) for kind, cmd in commands.items()}
        bad = [kind for kind in outputs if outputs[kind][0] != 0]
        if bad:
            for kind in sorted(bad):
                broken.append("%s (%s): exit %s" % (name, kind, outputs[kind][0]))
                print("    %s" % outputs[kind][1].decode("utf-8", "replace")[:300])
            continue
        if outputs["on"] != outputs["off"]:
            print("FAIL %s: the vectorized build prints something else" % name)
            show_difference(outputs["off"], outputs["on"])
            differ.append(name)
            continue
        if "clang" in outputs and outputs["clang"] != outputs["on"]:
            print("::error::%s: the native and clang builds print different output" % name)
            show_difference(outputs["clang"], outputs["on"])
            mismatch.append(name)
            del commands["clang"]
        order = sorted(commands)
        times = {kind: [] for kind in order}
        for rep in range(REPS):
            turn = rep % len(order)
            for kind in order[turn:] + order[:turn]:
                elapsed, status = time_of(commands[kind], directory)
                if status != 0:
                    broken.append("%s (%s): exit %d in repetition %d" % (name, kind, status, rep))
                times[kind].append(elapsed)
        results[name] = times
        sys.stdout.flush()
    return results, differ, mismatch, broken


def report_vectorizers(results):
    print("\n%-36s %10s %10s %6s" % ("benchmark", "vec (us)", "scalar", "ratio"))
    ratios = []
    for name, times in results.items():
        on, off = min(times["on"]), min(times["off"])
        ratios.append(on / off)
        print("%-36s %10d %10d %6.3f" % (name, on, off, on / off))
    print("geometric mean (vec / scalar): %.3f over %d benchmarks" % (geomean(ratios), len(ratios)))


def report_clang(results, floor):
    compared = {name: times for name, times in results.items() if "clang" in times}
    if not compared:
        print("\nno benchmark has a clang build to compare with")
        return
    head = ("benchmark", "native min", "median", "max/min", "clang min", "median", "max/min")
    print("\n%-36s %10s %10s %7s %10s %10s %7s %7s %7s" % (head + ("r(min)", "r(med)")))
    by_min = {}
    by_median = {}
    for name, times in compared.items():
        native, clang = times["on"], times["clang"]
        by_min[name] = min(native) / min(clang)
        by_median[name] = median(native) / median(clang)
        print(
            "%-36s %10d %10d %7.2f %10d %10d %7.2f %7.3f %7.3f"
            % (
                name,
                min(native),
                median(native),
                max(native) / min(native),
                min(clang),
                median(clang),
                max(clang) / min(clang),
                by_min[name],
                by_median[name],
            )
        )
    per_rep = [
        geomean([t["on"][rep] / t["clang"][rep] for t in compared.values()]) for rep in range(REPS)
    ]
    print(
        "geometric mean (native / clang -O3): %.3f of the fastest runs, %.3f of the medians, "
        "%.3f to %.3f across %d single repetitions, over %d benchmarks"
        % (
            geomean(list(by_min.values())),
            geomean(list(by_median.values())),
            min(per_rep),
            max(per_rep),
            REPS,
            len(compared),
        )
    )
    if floor:
        long_ones = [n for n, t in compared.items() if min(t["clang"]) >= FLOOR_FACTOR * floor]
        if long_ones:
            print(
                "without the runs shorter than %d times an empty program: %.3f of the fastest "
                "runs, %.3f of the medians, over %d benchmarks"
                % (
                    FLOOR_FACTOR,
                    geomean([by_min[n] for n in long_ones]),
                    geomean([by_median[n] for n in long_ones]),
                    len(long_ones),
                )
            )
    worst = sorted(by_median, key=by_median.get, reverse=True)[:8]
    print("slowest against clang (medians): %s" % ", ".join("%s %.3f" % (n, by_median[n]) for n in worst))


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    directory = os.path.abspath(sys.argv[1])
    runner = sys.argv[2].split() if len(sys.argv) > 2 else []
    builds = find_builds(directory)
    print("host: %s, %s, %s CPUs" % (platform.platform(), cpu_name(), os.cpu_count()))
    print("%d repetitions of each build, wall times in microseconds" % REPS)
    results, differ, mismatch, broken = measure(directory, builds, runner)
    floor = 0.0
    empty = results.pop(EMPTY, None)
    if empty:
        floor = min(empty.get("clang", empty["on"]))
        print(
            "empty program (process start): native %d us, clang %d us"
            % (min(empty["on"]), min(empty.get("clang", [0])))
        )
    if results:
        report_vectorizers(results)
        report_clang(results, floor)
    failures = os.path.join(directory, "build-failures.txt")
    unbuilt = []
    if os.path.isfile(failures):
        with open(failures, encoding="utf-8") as handle:
            unbuilt = handle.read().splitlines()
    print("")
    for line in unbuilt:
        print("FAIL build: %s" % line)
    for line in broken:
        print("FAIL run: %s" % line)
    print(
        "native bench run: %d compared, %d differ, %d print other than clang (%s), "
        "%d failed runs, %d failed builds"
        % (
            len(results),
            len(differ),
            len(mismatch),
            " ".join(mismatch) or "none",
            len(broken),
            len(unbuilt),
        )
    )
    return 1 if differ or mismatch or broken or unbuilt or not results else 0


if __name__ == "__main__":
    sys.exit(main())
