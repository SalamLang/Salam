#!/bin/sh
# Checks how the app build tool reads its options and salam.toml, and the
# manifest it writes. Needs the Android NDK or a staged android-sysroot folder.
#
# Usage: SALAM=<compiler> [APP_TOOL_CHECK_BRANCH=1] tools/bash/app-tool-check.sh WORKDIR
# APP_TOOL_CHECK_BRANCH=1 says the compiler is built from this checkout, so it
# is also checked for what the last release cannot do yet.

set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
WORK=$1
mkdir -p "$WORK/app/pics"
WORK=$(cd "$WORK" && pwd)
failed=0

expect() {
    if ! grep -qF -- "$2" "$1"; then
        echo "app-tool-check: '$2' is missing from $1" >&2
        failed=1
    fi
}

refuse() {
    want=$1
    shift
    if sh "$ROOT/tools/bash/build-android-app.sh" "$@" >"$WORK/refuse.txt" 2>&1; then
        echo "app-tool-check: accepted: $*" >&2
        failed=1
    fi
    expect "$WORK/refuse.txt" "$want"
}

mkdir -p "$WORK/release/mobile"
cp -R "$ROOT/compiler/mobile/tool" "$ROOT/compiler/mobile/apk" "$WORK/release/mobile/"
"$SALAM" check "$WORK/release/mobile/tool/main.salam" --no-color || {
    echo "app-tool-check: the tool does not compile outside the source tree" >&2
    failed=1
}

cp "$ROOT/examples/mobile/camera/main.salam" "$WORK/app/main.salam"
echo picture >"$WORK/app/pics/a.txt"
printf '\357\273\277[app]\r\nid = "ir.test.cfg"\r\nname = "Cfg App"\r\nversion = 1.10\r\nbuild = 7 # seven\r\n' >"$WORK/app/salam.toml"
cat >>"$WORK/app/salam.toml" <<'TOML'
category = "Utility"
assets = "ignored"
[app.mobile]
permissions = [
    "contacts",
    "bluetooth",
]
[android]
min_sdk = 21
orientation = "portrait"
category = "game"
assets = "pics"
password = "x"
odd_key = 1
TOML

sh "$ROOT/tools/bash/build-android-app.sh" "$WORK/app/main.salam" --out "$WORK/out" --name Mine --dry-run >"$WORK/dry.txt" 2>"$WORK/dry.err"
for line in "id=ir.test.cfg" "name=Mine" "version=1.10" "build=7" "min_sdk=21" "orientation=portrait" "category=game" \
    "abi=arm64-v8a" "permissions=contacts bluetooth" "assets=$WORK/app/pics"; do
    expect "$WORK/dry.txt" "$line"
done
expect "$WORK/dry.err" "password is ignored"
expect "$WORK/dry.err" "unknown key odd_key"

refuse "unknown argument" "$WORK/app/main.salam" --out "$WORK/out" --nope
refuse "must be 14" "$WORK/app/main.salam" --out "$WORK/out" --min-sdk 9
refuse "unknown ABI" "$WORK/app/main.salam" --out "$WORK/out" --abi mips
refuse "unknown permission" "$WORK/app/main.salam" --out "$WORK/out" --permission moon
refuse "no such file" "$WORK/none.salam" --out "$WORK/out"

sh "$ROOT/tools/bash/build-android-app.sh" "$WORK/app/main.salam" --out "$WORK/out" --abi x86_64 \
    --scheme myapp --link-host example.com --no-apk >"$WORK/build.txt" 2>&1 || {
    cat "$WORK/build.txt" >&2
    exit 1
}
manifest=$WORK/out/project/app/src/main/AndroidManifest.xml
for text in 'android:screenOrientation="portrait"' 'android:appCategory="game"' 'android:scheme="myapp"' \
    'android:host="example.com"' 'permission.CAMERA"' 'permission.READ_CONTACTS"' 'permission.BLUETOOTH_SCAN"'; do
    expect "$manifest" "$text"
done
[ -f "$WORK/out/project/app/src/main/assets/assets/a.txt" ] || {
    echo "app-tool-check: the assets folder was not copied" >&2
    failed=1
}
[ "$failed" = 0 ] && echo "app-tool-check: ok"
plug=$WORK/plug
mkdir -p "$plug/app" "$plug/dep/android/java/ir/test/dep"
cp "$WORK/app/main.salam" "$plug/app/main.salam"
printf '[dependencies]\n"example.com/t/dep" = { path = "../dep" }\n' >"$plug/app/salam.toml"
printf '[package]\nname = "my-dep"\n[plugin.android]\ndependencies = ["com.google.code.gson:gson:2.11.0"]\n' >"$plug/dep/salam.toml"
echo 'package ir.test.dep; public class Empty {}' >"$plug/dep/android/java/ir/test/dep/Empty.java"
sh "$ROOT/tools/bash/build-android-app.sh" "$plug/app/main.salam" --out "$plug/out" --abi x86_64 --no-apk >"$WORK/plug.txt" 2>&1 || {
    cat "$WORK/plug.txt" >&2
    exit 1
}
expect "$plug/out/project/settings.gradle.kts" 'include(":salam_my_dep_0")'
expect "$plug/out/project/app/build.gradle.kts" 'implementation(project(":salam_my_dep_0"))'
expect "$plug/out/project/salam_my_dep_0/build.gradle.kts" 'implementation("com.google.code.gson:gson:2.11.0")'
expect "$plug/out/project/salam_my_dep_0/src/main/java/ir/test/dep/Empty.java" 'class Empty'
expect "$plug/out/project/salam_my_dep_0/build.gradle.kts" 'compileOnly(project(":salam_bridge"))'
expect "$plug/out/project/salam_bridge/src/main/java/ir/salamlang/plugin/SalamEvents.kt" 'object SalamEvents'
mkdir -p "$plug/dep/android/libs" "$plug/dep/android/jniLibs/x86_64"
: >"$plug/dep/android/libs/vendor-1.0.jar"
: >"$plug/dep/android/libs/reader.aar"
: >"$plug/dep/android/jniLibs/x86_64/libvendor.so"
sh "$ROOT/tools/bash/build-android-app.sh" "$plug/app/main.salam" --out "$plug/out" --abi x86_64 --no-apk >"$WORK/plug.txt" 2>&1 || {
    cat "$WORK/plug.txt" >&2
    exit 1
}
expect "$plug/out/project/salam_my_dep_0/build.gradle.kts" 'implementation(files("libs/vendor-1.0.jar"))'
expect "$plug/out/project/salam_my_dep_0/build.gradle.kts" 'compileOnly(files("libs/reader.aar"))'
expect "$plug/out/project/app/build.gradle.kts" 'implementation(files("../salam_my_dep_0/libs/reader.aar"))'
for file in libs/vendor-1.0.jar libs/reader.aar src/main/jniLibs/x86_64/libvendor.so; do
    [ -f "$plug/out/project/salam_my_dep_0/$file" ] || {
        echo "app-tool-check: the plugin file $file was not copied" >&2
        failed=1
    }
done
mv "$plug/dep/android/libs/reader.aar" "$plug/dep/android/libs/a b.aar"
refuse "rename it" "$plug/app/main.salam" --out "$plug/out" --no-apk
rm "$plug/dep/android/libs/a b.aar"
printf '[plugin.android]\ndependencies = ["a:b:1\\")"]\n' >"$plug/dep/salam.toml"
refuse "group:artifact:version" "$plug/app/main.salam" --out "$plug/out" --no-apk
printf '[plugin.android]\ndir = "../app"\n' >"$plug/dep/salam.toml"
refuse "inside the package" "$plug/app/main.salam" --out "$plug/out" --no-apk

pip=$WORK/pip
mkdir -p "$pip"
printf 'import device.pip\n\nfunc main:\n    println pip.Enter()\nend\n' >"$pip/main.salam"
sh "$ROOT/tools/bash/build-android-app.sh" "$pip/main.salam" --out "$pip/out" --abi x86_64 --no-apk >"$WORK/pip.txt" 2>&1 || {
    cat "$WORK/pip.txt" >&2
    exit 1
}
expect "$pip/out/project/app/src/main/AndroidManifest.xml" 'android:supportsPictureInPicture="true"'
if grep -qF supportsPictureInPicture "$manifest"; then
    echo "app-tool-check: an app without device.pip asks for picture in picture" >&2
    failed=1
fi
widget=$WORK/widget
mkdir -p "$widget"
cp "$WORK/app/main.salam" "$widget/main.salam"
printf '[widget.today]\ntitle = "Today & tomorrow"\ndescription = "%%s of %%d"\nsize = "3x2"\n' >"$widget/salam.toml"
sh "$ROOT/tools/bash/build-android-app.sh" "$widget/main.salam" --out "$widget/out" --abi x86_64 --no-apk >"$WORK/widget.txt" 2>&1 || {
    cat "$WORK/widget.txt" >&2
    exit 1
}
src=$widget/out/project/app/src/main
expect "$src/AndroidManifest.xml" 'ir.salamlang.widget.Widget_today'
expect "$src/res/xml/salam_widget_today.xml" 'android:minWidth="180dp"'
expect "$src/res/values/salam_widget_strings.xml" 'Today &amp; tomorrow'
expect "$src/res/values/salam_widget_strings.xml" 'formatted="false">"%s of %d"'
expect "$src/java/ir/salamlang/widget/Widget_today.kt" 'SalamWidget("today")'
printf '[widget.Today]\ntitle = "x"\n' >"$widget/salam.toml"
refuse "lower case" "$widget/main.salam" --out "$widget/out" --no-apk
printf '[widget.today]\ntitle = "x"\nsize = "9x1"\n' >"$widget/salam.toml"
refuse "size is from" "$widget/main.salam" --out "$widget/out" --no-apk

agenda=$WORK/agenda
mkdir -p "$agenda"
printf 'import device.agenda\n\nfunc main:\n    println agenda.RequestAccess()\nend\n' >"$agenda/main.salam"
sh "$ROOT/tools/bash/build-android-app.sh" "$agenda/main.salam" --out "$agenda/out" --abi x86_64 --no-apk >"$WORK/agenda.txt" 2>&1 || {
    cat "$WORK/agenda.txt" >&2
    exit 1
}
for permission in READ_CALENDAR WRITE_CALENDAR; do
    if ! grep -qF "$permission" "$agenda/out/project/app/src/main/AndroidManifest.xml"; then
        echo "app-tool-check: an app that only asks for calendar access does not declare $permission" >&2
        failed=1
    fi
done
if grep -qF READ_CALENDAR "$manifest"; then
    echo "app-tool-check: an app without device.agenda asks for the calendar" >&2
    failed=1
fi

hello=$WORK/hello
mkdir -p "$hello"
printf 'page:\n    paragraph:\n        content = "Hello"\n    end\nend\n' >"$hello/main.salam"
sh "$ROOT/tools/bash/build-android-app.sh" "$hello/main.salam" --out "$hello/out" --abi x86_64 --release --no-apk >"$WORK/hello.txt" 2>&1 || {
    cat "$WORK/hello.txt" >&2
    exit 1
}
camera=$WORK/out/project/app/src/main/jniLibs/x86_64/libsalamapp.so
small=$hello/out/project/app/src/main/jniLibs/x86_64/libsalamapp.so
if ! grep -qaF ir.salamlang.host.Camera "$camera"; then
    echo "app-tool-check: the camera app lost the camera code" >&2
    failed=1
fi
rules=$ROOT/compiler/mobile/host/android/project/app/shell-core.pro
grep -aoE 'ir\.salamlang\.host\.[A-Za-z]+' "$small" | sort -u >"$WORK/classes.txt"
expect "$WORK/classes.txt" ir.salamlang.host.Host
while read -r class; do
    if ! grep -qF -- "-keep class $class " "$rules"; then
        echo "app-tool-check: a page with one paragraph carries $class, which is not in the small shell" >&2
        failed=1
    fi
done <"$WORK/classes.txt"
for set in "${rules%/*}"/shell-*.pro; do
    sed -n 's/^-keep class ir\.salamlang\.host\.\([A-Za-z]*\) .*/\1/p' "$set" >"$WORK/set.txt"
    while read -r class; do
        if [ ! -f "${rules%/*}/src/main/java/ir/salamlang/host/$class.kt" ]; then
            echo "app-tool-check: ${set##*/} keeps $class, which is not in the Android shell" >&2
            failed=1
        fi
    done <"$WORK/set.txt"
done
if readelf -SW "$small" | grep -qF .symtab; then
    echo "app-tool-check: a release library kept its symbol table" >&2
    failed=1
fi
if ! readelf -SW "$small" | grep -qF .dynamic; then
    echo "app-tool-check: the library has no section headers, so Android would refuse it" >&2
    failed=1
fi
if readelf -W --dyn-syms "$small" | grep -E ' (FUNC|OBJECT) .* [0-9]+ [A-Za-z_]' | grep -vE ' (JNI_On|Java_)'; then
    echo "app-tool-check: the library exports more than its JNI functions" >&2
    failed=1
fi

images=$WORK/images
mkdir -p "$images/plain" "$images/video" "$images/map"
cp "$hello/main.salam" "$images/plain/main.salam"
printf 'page:\n    video:\n        source = "a.mp4"\n        poster = "a.png"\n    end\nend\n' >"$images/video/main.salam"
printf 'page:\n    map view:\n        latitude = "35.7"\n        longitude = "51.4"\n        zoom level = "3"\n        tile url = "tiles/{z}/{x}/{y}.png"\n    end\nend\n' >"$images/map/main.salam"
pages='video map'
if [ "${APP_TOOL_CHECK_BRANCH:-0}" = 1 ]; then
    pages="plain $pages"
fi
for page in $pages; do
    (cd "$images/$page" && "$SALAM" build main.salam --ui=native --backend=c --emit-c --release --target=x86_64-linux-android24 --output=app --log-level=warn) >"$images/$page.txt" 2>&1 || {
        cat "$images/$page.txt" >&2
        failed=1
    }
    left=no
    if grep -rqF 'left out of this build' "$images/$page"; then
        left=yes
    fi
    want=no
    if [ "$page" = plain ]; then
        want=yes
    fi
    if [ "$left" != "$want" ]; then
        echo "app-tool-check: the $page page: image decoders left out: $left, expected $want" >&2
        failed=1
    fi
done

exit "$failed"
