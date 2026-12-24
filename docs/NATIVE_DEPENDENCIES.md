# Native dependencies in the standard library

A Salam program should run on the machine it was built for, or the one it was
cross-compiled for, without the user installing anything there. Every `std`
package that needs code outside Salam picks one of four ways to get it,
in this order of preference.

| Kind                                                     | How                                          | Needed where the program runs   | `--target` builds          |
| -------------------------------------------------------- | -------------------------------------------- | ------------------------------- | -------------------------- |
| A network protocol (MySQL/MariaDB, Postgres, Redis, TLS) | written in Salam                             | nothing                         | work as is                 |
| A small C library (SQLite, zlib, zstd)                   | linked statically through a `[native]` entry | nothing                         | prebuilt archive or source |
| A large C or C++ library (ONNX Runtime)                  | loaded when first used, with `os.dl`         | the library, only for that part | always build               |
| An operating system API (kernel32, Cocoa, GTK, X11)      | `link dynamic`                               | part of the OS                  | need the target's sysroot  |

## Protocols are written in Salam

A database or service that is reached over the network gets a client written
in Salam that speaks its wire protocol, as `std/db/mysql` (`my_wire.salam`),
`std/db/postgres`, `std/db/redis` and `std/tls` do. A program that talks to
MariaDB needs no MariaDB or MySQL client library anywhere, and a cross build
needs nothing extra. (MariaDB accounts that use the `ed25519` authentication
plugin are not supported yet.)

## Small C libraries are linked statically

A C library that is small and portable gets a `[native.<name>]` entry in the
package's `salam.toml` with its sources and their sha256 (see
[PACKAGES.md](PACKAGES.md)). Builds link it statically: from the copy the
compiler carries, a prebuilt archive, or the sources. Run the
**Native libraries** workflow with the manifest, the entry name and the
upstream version. It builds the archive for every platform, publishes a
`native-<name>-<version>` release (mirrored to `cdn.salamlang.ir/releases/`),
and prints the `prebuilt` entries to paste into the manifest. A new upstream
version is a new release; published archives are never replaced.

## Sysroots for `--target` builds

Linking a C library for a `*-linux-musl` target needs musl's start files and
`libc.a`. The Linux and Windows releases of the compiler carry them. A
compiler without them, such as the macOS release, downloads the sysroot for
that target the first time it needs one, from the `[native.musl-sysroot]`
entry in `std/libc/salam.toml`, checked against its sha256 and cached like a
prebuilt library. Run the **Native libraries** workflow with `musl_sysroots`
set, the name `musl-sysroot` and the date as the version to publish new ones.

## Large libraries are loaded at runtime

A library too large to bundle, or one the user brings in a version of their
own choosing, is opened with `os.dl` the first time it is needed, as
`std/ai/ort` does for ONNX Runtime. A program that imports the package always
builds, for any target. If the library is missing, the call that needs it
fails with a message that says what to install. The rest of the program keeps
working. The CEF engine of `gui.webview` still links its shim with
`link dynamic`; it is to move to this.

A `[native]` entry with `runtime = true` names such a library. When a build
imports the package, `salam build` downloads the prebuilt copy for the target,
checks its sha256 and puts it next to the program, where the loader looks
first. Nothing is linked. Setting the entry's `env` variable (for OpenCV,
`SALAM_OPENCV_SHIM`), or `SALAM_NATIVE=system` or `system-first`, skips the
copy. A missing prebuilt only means the program reports the missing library
when it runs.

`std/opencv` works this way. Its shim carries a static OpenCV 4 with core,
imgproc, imgcodecs, features2d, objdetect, videoio, highgui and dnn, and needs
nothing else from the system. It is built without FFmpeg or GStreamer, so on
Linux `videoio` opens cameras and MJPEG AVI files only, and there are no
`imshow` windows. macOS and Windows use their own video and window APIs. Run the **Native libraries** workflow with `opencv_shim` set,
the name `salam-opencv-shim` and `<opencv version>-<n>` as the version to
publish new ones.

## Operating system APIs

Only libraries that are part of the operating system (`kernel32`, `objc` and
the macOS frameworks, GTK and X11 on Linux desktops) are linked with a plain
`link dynamic`.

## Python libraries

NumPy and other Python libraries are not C libraries a program can link. Salam
programs use `std/matrix` for arrays and linear algebra and `std/npy` to read
and write `.npy` and `.npz` files that NumPy produces.
