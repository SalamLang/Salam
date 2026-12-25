#!/usr/bin/env bash
# Salam Programming Language (2018-2026) - build a self-contained libsalam_opencv_shim
#
#   tools/ci/build-opencv-shim.sh <platform-key> <out-dir>
#
# OPENCV_VERSION and OPENCV_SHA256 pin the OpenCV source.
set -euo pipefail

key=$1
out=$2
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
ver=${OPENCV_VERSION:?}
sum=${OPENCV_SHA256:?}
work=${WORK:-"$PWD/opencv-work"}
jobs=${JOBS:-4}

mkdir -p "$work" "$out/$key"
out=$(CDPATH='' cd -- "$out" && pwd)
cd "$work"
if [ ! -d "opencv-$ver" ]; then
    curl -fL --retry 3 --max-time 600 -o opencv.tar.gz \
        "https://github.com/opencv/opencv/archive/refs/tags/$ver.tar.gz"
    if command -v sha256sum >/dev/null 2>&1; then
        echo "$sum  opencv.tar.gz" | sha256sum -c -
    else
        echo "$sum  opencv.tar.gz" | shasum -a 256 -c -
    fi
    tar -xzf opencv.tar.gz
    rm -f opencv.tar.gz
fi

common=(
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    -DCMAKE_CXX_VISIBILITY_PRESET=hidden
    -DCMAKE_C_VISIBILITY_PRESET=hidden
    -DCMAKE_VISIBILITY_INLINES_HIDDEN=ON
)
shim_flags=()
case $key in
macos-aarch64)
    common+=(-DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0)
    common+=(-DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_SYSTEM_PROCESSOR=arm64)
    lib=libsalam_opencv_shim.dylib
    ;;
macos-x86_64)
    common+=(-DCMAKE_OSX_ARCHITECTURES=x86_64 -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0)
    common+=(-DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_SYSTEM_PROCESSOR=x86_64)
    common+=(-DWITH_KLEIDICV=OFF -DWITH_CAROTENE=OFF)
    lib=libsalam_opencv_shim.dylib
    ;;
linux-*-gnu)
    shim_flags+=("-DCMAKE_SHARED_LINKER_FLAGS=-static-libstdc++ -static-libgcc -Wl,--exclude-libs,ALL -Wl,--as-needed")
    lib=libsalam_opencv_shim.so
    ;;
windows-*)
    common+=(-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded)
    lib=salam_opencv_shim.dll
    ;;
*)
    echo "unsupported key $key" >&2
    exit 1
    ;;
esac

gen=()
if command -v ninja >/dev/null 2>&1 && [[ $key != windows-* ]]; then
    gen=(-G Ninja)
fi

cmake -S "opencv-$ver" -B "build-$key" ${gen[@]+"${gen[@]}"} "${common[@]}" \
    -DCMAKE_INSTALL_PREFIX="$work/inst-$key" \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_WITH_STATIC_CRT=ON \
    -DBUILD_LIST=core,imgproc,imgcodecs,features2d,objdetect,videoio,highgui,dnn \
    -DBUILD_TESTS=OFF -DBUILD_PERF_TESTS=OFF -DBUILD_EXAMPLES=OFF -DBUILD_DOCS=OFF \
    -DBUILD_opencv_apps=OFF -DBUILD_JAVA=OFF -DBUILD_opencv_python3=OFF -DBUILD_opencv_python2=OFF \
    -DBUILD_ZLIB=ON -DBUILD_PNG=ON -DBUILD_JPEG=ON -DBUILD_TIFF=ON -DBUILD_WEBP=ON \
    -DBUILD_OPENJPEG=ON -DBUILD_PROTOBUF=ON -DWITH_PROTOBUF=ON \
    -DWITH_FFMPEG=OFF -DWITH_GSTREAMER=OFF -DWITH_GTK=OFF -DWITH_QT=OFF -DWITH_OPENGL=OFF \
    -DWITH_OPENCL=OFF -DWITH_IPP=OFF -DWITH_ITT=OFF -DWITH_TBB=OFF -DWITH_OPENMP=OFF \
    -DWITH_EIGEN=OFF -DWITH_LAPACK=OFF -DWITH_OPENEXR=OFF -DWITH_JASPER=OFF -DWITH_AVIF=OFF \
    -DWITH_CUDA=OFF -DWITH_VA=OFF -DWITH_VA_INTEL=OFF -DWITH_1394=OFF -DWITH_OPENVINO=OFF \
    -DWITH_ADE=OFF -DWITH_IMGCODEC_HDR=ON -DWITH_WAYLAND=OFF -DWITH_OBSENSOR=OFF \
    -DOPENCV_GENERATE_PKGCONFIG=OFF -DOPENCV_FORCE_3RDPARTY_BUILD=ON
cmake --build "build-$key" --config Release --parallel "$jobs"
cmake --install "build-$key" --config Release

cfg=$(find "$work/inst-$key" -name OpenCVConfig.cmake | head -1)
cmake -S "$root/std/opencv/native" -B "shim-$key" ${gen[@]+"${gen[@]}"} "${common[@]}" ${shim_flags[@]+"${shim_flags[@]}"} \
    -DOpenCV_DIR="$(dirname "$cfg")" -DOpenCV_STATIC=ON
cmake --build "shim-$key" --config Release --parallel "$jobs" --target salam_opencv_shim

built=$(find "shim-$key" -name "$lib" -type f | head -1)
if [ -z "$built" ]; then
    echo "no $lib was built" >&2
    exit 1
fi
cp "$built" "$out/$key/$lib"
case $key in
linux-*)
    strip --strip-unneeded "$out/$key/$lib"
    objdump -p "$out/$key/$lib" | grep NEEDED
    ;;
macos-*)
    xcrun strip -x "$out/$key/$lib"
    otool -L "$out/$key/$lib"
    ;;
esac
ls -l "$out/$key/$lib"
