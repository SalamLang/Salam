#!/usr/bin/env python3
# Salam Programming Language (2018-2026) - prebuilt native libraries
#
# Builds one static library per target from a [native.<name>] entry of a
# salam.toml (its source-url, source-sha256, sources and cflags), packs each
# as lib<link>-<platform>.tar.gz, writes SHA256SUMS, and prints the
# [native.<name>.prebuilt.<platform>] entries to paste back into the toml.
#
# Cross C compilers: `zig cc` for Linux (musl and glibc), Windows and macOS,
# the Android NDK's clang for Android.
#
#   python3 tools/ci/native-prebuilt.py --manifest std/db/sqlite/salam.toml \
#       --native sqlite3 --tag native-sqlite3-3.53.4 --out dist

import argparse
import gzip
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tarfile
import tomllib
import urllib.request
import zipfile

ZIG_TARGETS = {
    "linux-x86_64-musl": "x86_64-linux-musl",
    "linux-aarch64-musl": "aarch64-linux-musl",
    "linux-i686-musl": "x86-linux-musl",
    "linux-armv7-musl": "arm-linux-musleabihf",
    "linux-riscv64-musl": "riscv64-linux-musl",
    "linux-x86_64-gnu": "x86_64-linux-gnu.2.17",
    "linux-aarch64-gnu": "aarch64-linux-gnu.2.17",
    "linux-i686-gnu": "x86-linux-gnu.2.17",
    "linux-armv7-gnu": "arm-linux-gnueabihf.2.17",
    "linux-riscv64-gnu": "riscv64-linux-gnu.2.27",
    "windows-x86_64-gnu": "x86_64-windows-gnu",
    "windows-i686-gnu": "x86-windows-gnu",
    "windows-aarch64-gnu": "aarch64-windows-gnu",
    "macos-aarch64": "aarch64-macos.11.0",
    "macos-x86_64": "x86_64-macos.10.15",
}

ANDROID_TARGETS = {
    "android-aarch64": "aarch64-linux-android21",
    "android-armv7": "armv7a-linux-androideabi21",
    "android-x86_64": "x86_64-linux-android21",
    "android-i686": "i686-linux-android21",
}

RELEASES = "https://github.com/SalamLang/Salam/releases/download"
CDN = "https://cdn.salamlang.ir/releases"


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def fetch_sources(entry, work):
    url = entry["source-url"]
    want = entry.get("source-sha256", "").lower()
    if not want:
        sys.exit(f"{url}: the manifest has no source-sha256")
    with urllib.request.urlopen(url, timeout=120) as r:
        data = r.read()
    got = sha256(data)
    if got != want:
        sys.exit(f"checksum mismatch for {url}: expected {want}, got {got}")
    src = os.path.join(work, "src")
    os.makedirs(src, exist_ok=True)
    if url.endswith(".zip"):
        zipfile.ZipFile(io.BytesIO(data)).extractall(src)
    else:
        tarfile.open(fileobj=io.BytesIO(data)).extractall(src, filter="data")
    return src


def toolchain(key, zig, ndk):
    if key in ZIG_TARGETS:
        t = ZIG_TARGETS[key]
        return [zig, "cc", "-target", t], [zig, "ar"]
    if not ndk:
        return None, None
    bin_dir = os.path.join(ndk, "toolchains", "llvm", "prebuilt", "linux-x86_64", "bin")
    return [os.path.join(bin_dir, "clang"), "--target=" + ANDROID_TARGETS[key]], [
        os.path.join(bin_dir, "llvm-ar")
    ]


def build_one(key, entry, src, out, zig, ndk):
    cc, ar = toolchain(key, zig, ndk)
    if cc is None:
        print(f"skip {key}: no toolchain", file=sys.stderr)
        return None
    link = entry.get("link", "")
    obj_dir = os.path.join(out, "obj", key)
    os.makedirs(obj_dir, exist_ok=True)
    flags = list(entry.get("cflags", []))
    if not key.startswith("windows-"):
        flags.append("-fPIC")
    objs = []
    for i, rel in enumerate(entry["sources"]):
        obj = os.path.join(obj_dir, f"{os.path.splitext(os.path.basename(rel))[0]}-{i}.o")
        prefix_map = "-ffile-prefix-map=" + os.path.abspath(src) + "=."
        subprocess.run(cc + flags + [prefix_map, "-c", os.path.join(src, rel), "-o", obj], check=True)
        objs.append(obj)
    lib = os.path.join(obj_dir, f"lib{link}.a")
    if os.path.exists(lib):
        os.remove(lib)
    subprocess.run(ar + ["rcs", lib] + objs, check=True)
    name = f"lib{link}-{key}.tar.gz"
    path = os.path.join(out, name)
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.USTAR_FORMAT) as tf:
        info = tf.gettarinfo(lib, arcname=f"lib{link}.a")
        info.uid = info.gid = 0
        info.uname = info.gname = ""
        info.mtime = 0
        info.mode = 0o644
        with open(lib, "rb") as f:
            tf.addfile(info, f)
    with open(path, "wb") as out_file:
        with gzip.GzipFile(filename="", mode="wb", fileobj=out_file, mtime=0) as gz:
            gz.write(raw.getvalue())
    return name


SYSROOT_KEYS = {
    "x86_64": "linux-x86_64-musl",
    "aarch64": "linux-aarch64-musl",
    "i686": "linux-i686-musl",
    "arm": "linux-armv7-musl",
    "riscv64": "linux-riscv64-musl",
}


def write_tar_gz(path, root):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.PAX_FORMAT) as tf:
        entries = []
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames.sort()
            for fn in sorted(filenames):
                full = os.path.join(dirpath, fn)
                if os.path.isfile(full) and not os.path.islink(full):
                    entries.append(full)
        for full in sorted(entries, key=lambda x: os.path.relpath(x, root)):
            info = tf.gettarinfo(full, arcname=os.path.relpath(full, root))
            info.uid = info.gid = 0
            info.uname = info.gname = ""
            info.mtime = 0
            info.mode = 0o644
            with open(full, "rb") as f:
                tf.addfile(info, f)
    with open(path, "wb") as out_file:
        with gzip.GzipFile(filename="", mode="wb", fileobj=out_file, mtime=0) as gz:
            gz.write(raw.getvalue())


def pack_sysroots(src, out, name):
    built = []
    for arch, key in SYSROOT_KEYS.items():
        sr = os.path.join(src, "sr-" + arch)
        if not os.path.isfile(os.path.join(sr, "libc.a")):
            print(f"skip {key}: no {sr}/libc.a", file=sys.stderr)
            continue
        archive = f"{name}-{key}.tar.gz"
        write_tar_gz(os.path.join(out, archive), sr)
        built.append((key, archive, "libc.a"))
    return built


def pack_dirs(src, out, name):
    built = []
    for key in sorted(os.listdir(src)):
        d = os.path.join(src, key)
        if not os.path.isdir(d):
            continue
        files = sorted(os.listdir(d))
        if len(files) != 1:
            sys.exit(f"{d} must hold exactly one library, not {files}")
        archive = f"{name}-{key}.tar.gz"
        write_tar_gz(os.path.join(out, archive), d)
        built.append((key, archive, files[0]))
    return built


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest")
    ap.add_argument("--sysroots", help="a folder of sr-<arch> musl sysroots to pack instead")
    ap.add_argument("--pack", help="a folder of <platform-key>/<library> to pack as they are")
    ap.add_argument("--native", required=True)
    ap.add_argument("--tag", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--targets", default="all")
    ap.add_argument("--zig", default="zig")
    ap.add_argument("--ndk", default=os.environ.get("ANDROID_NDK_HOME", ""))
    a = ap.parse_args()

    os.makedirs(a.out, exist_ok=True)
    if a.sysroots:
        built = pack_sysroots(a.sysroots, a.out, a.native)
    elif a.pack:
        built = pack_dirs(a.pack, a.out, a.native)
    else:
        if not a.manifest:
            sys.exit("--manifest, --sysroots or --pack is needed")
        with open(a.manifest, "rb") as f:
            doc = tomllib.load(f)
        entry = doc.get("native", {}).get(a.native)
        if not entry:
            sys.exit(f"{a.manifest} has no [native.{a.native}]")
        entry.setdefault("link", a.native)
        if not entry.get("sources"):
            sys.exit(f"[native.{a.native}] lists no sources")
        lib = f"lib{entry['link']}.a"

        keys = list(ZIG_TARGETS) + list(ANDROID_TARGETS)
        if a.targets != "all":
            keys = [k.strip() for k in a.targets.split(",") if k.strip()]
        work = os.path.join(a.out, "work")
        src = fetch_sources(entry, work)

        built = []
        for key in keys:
            name = build_one(key, entry, src, a.out, a.zig, a.ndk)
            if name:
                built.append((key, name, lib))
        shutil.rmtree(work, ignore_errors=True)
        shutil.rmtree(os.path.join(a.out, "obj"), ignore_errors=True)
    if not built:
        sys.exit("nothing was built")

    sums = []
    toml = []
    for key, name, lib in built:
        with open(os.path.join(a.out, name), "rb") as f:
            digest = sha256(f.read())
        sums.append(f"{digest}  {name}")
        toml.append(
            f"\n[native.{a.native}.prebuilt.{key}]\n"
            f'urls = ["{CDN}/{a.tag}/{name}", "{RELEASES}/{a.tag}/{name}"]\n'
            f'sha256 = "{digest}"\n'
            f'lib = "{lib}"\n'
        )
    with open(os.path.join(a.out, "SHA256SUMS"), "w") as f:
        f.write("\n".join(sums) + "\n")
    with open(os.path.join(a.out, "prebuilt.toml"), "w") as f:
        f.write("".join(toml).lstrip("\n"))
    print("".join(toml).lstrip("\n"))


if __name__ == "__main__":
    main()
