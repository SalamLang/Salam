"""Drives the Salam editor app (android/) on a running emulator.

Checks that no button lies under the status bar, the navigation bar or the
keyboard, then makes a web page, runs it and taps its button in the preview.

Usage: python3 tools/ci/android-editor-smoke.py APK OUTDIR
"""

import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

ADB = os.environ.get("ADB", "adb")
PKG = "ir.salamlang.app"


def adb(*args, check=True, binary=False):
    done = subprocess.run([ADB, *args], capture_output=True, timeout=180)
    if check and done.returncode != 0:
        sys.exit(f"adb {' '.join(args)}: {done.stderr.decode(errors='replace')}")
    return done.stdout if binary else done.stdout.decode(errors="replace")


def bounds(node):
    return tuple(int(n) for n in re.findall(r"-?\d+", node.get("bounds", "")))


def nodes():
    adb("shell", "rm", "-f", "/sdcard/ui.xml", check=False)
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml", check=False)
    text = adb("exec-out", "cat", "/sdcard/ui.xml", check=False)
    try:
        return list(ET.fromstring(text).iter("node"))
    except ET.ParseError:
        return []


def names(node):
    return (node.get("text", ""), node.get("content-desc", ""))


def wait_for(label, timeout=90):
    end = time.time() + timeout
    seen = []
    while time.time() < end:
        seen = nodes()
        for node in seen:
            if label in names(node):
                return node
        time.sleep(1)
    shown = [n for node in seen for n in names(node) if n]
    sys.exit(f"'{label}' did not appear; on screen: {shown}")


def tap(label):
    left, top, right, bottom = bounds(wait_for(label))
    adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))


def shot(out, name):
    with open(os.path.join(out, name + ".png"), "wb") as f:
        f.write(adb("exec-out", "screencap", "-p", binary=True))


def bar(kind):
    found = re.findall(
        r"type=" + kind + r"\b[^\n]*?frame=\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\][^\n]*?visible=true",
        adb("shell", "dumpsys", "window"),
    )
    frames = [tuple(int(n) for n in f) for f in found]
    return next((f for f in frames if f[3] > f[1]), None)


def check_clear(screen, keyboard=False):
    status = bar("statusBars")
    low = bar("ime") if keyboard else bar("navigationBars")
    if not status or not low:
        sys.exit(f"{screen}: no frame for the system bars (status {status}, bottom {low})")
    bad = []
    count = 0
    for node in nodes():
        if node.get("package") != PKG or node.get("clickable") != "true":
            continue
        left, top, right, bottom = bounds(node)
        if right <= left or bottom <= top:
            continue
        count += 1
        if top < status[3] or bottom > low[1]:
            bad.append((names(node), (left, top, right, bottom)))
    if bad or count == 0:
        sys.exit(f"{screen}: {count} controls, under a bar: {bad} (status {status}, bottom {low})")
    print(f"ok   {screen}: {count} controls clear of the bars")


def main():
    apk, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    try:
        run(apk, out)
    finally:
        shot(out, "last")
        with open(os.path.join(out, "logcat.txt"), "w") as f:
            f.write(adb("logcat", "-d", check=False))


def run(apk, out):
    adb("install", "-r", apk)
    adb("shell", "pm", "clear", PKG)
    adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity")
    wait_for("Settings")
    end = time.time() + 180
    while any("Preparing" in name for node in nodes() for name in names(node)):
        if time.time() > end:
            sys.exit("the standard library was not ready in time")
        time.sleep(2)
    check_clear("home")
    shot(out, "home")

    tap("＋ New file")
    tap("English")
    tap("Web page")
    tap("Create")
    wait_for("Run")
    check_clear("editor")
    shot(out, "editor")

    editor = next(n for n in nodes() if n.get("class", "").endswith("EditText"))
    left, top, right, _ = bounds(editor)
    adb("shell", "input", "tap", str((left + right) // 2), str(top + 60))
    end = time.time() + 30
    while not bar("ime"):
        if time.time() > end:
            sys.exit("the keyboard did not open")
        time.sleep(1)
    time.sleep(1)
    check_clear("editor with the keyboard", keyboard=True)
    shot(out, "keyboard")

    tap("Run")
    wait_for("Reload")
    wait_for("Taps: 0")
    check_clear("preview")
    tap("Tap me")
    wait_for("Taps: 1")
    shot(out, "preview")
    print("ok   preview: the page runs and its button works")


if __name__ == "__main__":
    main()
