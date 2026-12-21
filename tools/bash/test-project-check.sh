#!/bin/sh
# 'salam check' of a file of a page project finds the project from the path of
# that file and judges it the way the build does, from any folder, also a
# component that no route uses and a server func that a static build skips.

set -u

salam=${1:-}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac
lang=${SALAM_TEST_LANG:-en}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
export SALAM_STD="$root/std"

app="$work/app"
mkdir -p "$app/pages" "$app/components" "$app/stores" "$app/server" "$app/lib"

if [ "$lang" = fa ]; then
    cat >"$app/main.salam" <<'SRC'
// زبان: فارسی
صفحه:
    عنوان = "آزمون"
    نمای مسیر: پایان
پایان
SRC
    cat >"$app/stores/format.salam" <<'SRC'
// زبان: فارسی
همگانی ناپایا پیدا := درست

همگانی تابع قاب(متن: رشته): رشته:
    برگشت "[" + متن + "]"
پایان
SRC
    cat >"$app/components/card.salam" <<'SRC'
// زبان: فارسی
تابع آرایش(متن: رشته): رشته:
    برگشت "کارت " + متن
پایان

همگانی بخش کارت(نام: رشته):
    پاراگراف:
        محتوا = قاب(آرایش(نام))
    پایان
پایان
SRC
    cat >"$app/pages/index.salam" <<'SRC'
// زبان: فارسی
همگانی بخش خانه:
    کارت:
        نام = "علی"
    پایان
پایان
SRC
    cat >"$app/server/ping.salam" <<'SRC'
// زبان: فارسی
سرور تابع پینگ(متن: رشته): رشته:
    برگشت قاب(متن)
پایان
SRC
    cat >"$app/lib/util.salam" <<'SRC'
// زبان: فارسی
همگانی تابع دوبرابر(ن: صحیح): صحیح:
    برگشت ن * 2
پایان
SRC
    cat >"$app/components/stamp.salam" <<'SRC'
// زبان: فارسی
همگانی بخش مهر:
    پاراگراف:
        محتوا = قاب("م")
    پایان
پایان
SRC
    cat >"$app/components/title.salam" <<'SRC'
// زبان: فارسی
همگانی بخش عنوانک(سطح: صحیح):
    سرتیتر:
        اندازه = سطح
        محتوا = "ع"
    پایان
پایان
SRC
    cat >"$app/components/panel.salam" <<'SRC'
// زبان: فارسی
همگانی بخش تابلو(سرنویس: رشته، سطرها: بردار<رشته>، گزینش: تابع(رشته)، باز: منطقی):
    ضربه := 0
    جعبه:
        اگر باز:
            دکمه:
                محتوا = "{سرنویس} {ضربه}"
                کلیک = ():
                    ضربه++
                    گزینش(سرنویس)
                پایان
            پایان
        پایان
        هر ش، سطر در سطرها:
            پاراگراف:
                کلید = ش
                محتوا = قاب(سطر)
            پایان
        پایان
    پایان
پایان
SRC
    cat >"$app/components/banner.salam" <<'SRC'
// زبان: فارسی
همگانی بخش نوار:
    جعبه:
        اگر پیدا:
            پاراگراف:
                محتوا = "سلام"
            پایان
        پایان
    پایان
پایان
SRC
    cat >"$work/badge.salam" <<'SRC'
// زبان: فارسی
همگانی بخش نشان(شماره: صحیح):
    متن := ندارد(شماره)
    پاراگراف:
        محتوا = متن
        رنگگ = "red"
    پایان
پایان
SRC
    cat >"$app/plain.salam" <<'SRC'
// زبان: فارسی
تابع آغاز:
    چاپ‌خط گمشده
پایان
SRC
else
    cat >"$app/main.salam" <<'SRC'
page:
    mode = "hash"
    Outlet: end
end
SRC
    cat >"$app/stores/format.salam" <<'SRC'
pub mut shown := true

pub func framed(s: str): str:
    ret "[" + s + "]"
end
SRC
    cat >"$app/components/card.salam" <<'SRC'
func decorate(s: str): str:
    ret "card " + s
end

pub component Card(name: str):
    paragraph:
        content = framed(decorate(name))
    end
end
SRC
    cat >"$app/pages/index.salam" <<'SRC'
pub component Home:
    Card:
        name = "ali"
    end
end
SRC
    cat >"$app/server/ping.salam" <<'SRC'
server func Ping(text: str): str:
    ret framed(text)
end
SRC
    cat >"$app/lib/util.salam" <<'SRC'
pub func twice(n: int): int:
    ret n * 2
end
SRC
    cat >"$app/components/stamp.salam" <<'SRC'
pub component Stamp:
    paragraph:
        content = framed("s")
    end
end
SRC
    cat >"$app/components/title.salam" <<'SRC'
pub component Title(level: int):
    heading:
        size = level
        content = "t"
    end
end
SRC
    cat >"$app/components/panel.salam" <<'SRC'
pub component Panel(title: str, rows: Vector<str>, pick: func(str), open: bool):
    taps := 0
    box:
        if open:
            button:
                content = "{title} {taps}"
                click = ():
                    taps++
                    pick(title)
                end
            end
        end
        each i, row in rows:
            paragraph:
                key = i
                content = framed(row)
            end
        end
    end
end
SRC
    cat >"$app/components/banner.salam" <<'SRC'
pub component Banner:
    box:
        if shown:
            paragraph:
                content = "hi"
            end
        end
    end
end
SRC
    cat >"$work/badge.salam" <<'SRC'
pub component Badge(n: int):
    text := nothing(n)
    paragraph:
        content = text
        colr = "red"
    end
end
SRC
    cat >"$app/plain.salam" <<'SRC'
func main:
    println gone
end
SRC
fi

run() {
    dir=$1
    shift
    (cd "$work/$dir" && "$salam" "$@" --no-color --log-level=warn </dev/null) >"$work/out.log" 2>&1
}

fail() {
    echo "$1: failed"
    sed 's/^/  /' "$work/out.log" | head -12
}

clean() {
    name=$1
    dir=$2
    file=$3
    shift 3
    if run "$dir" check "$file" "$@" && grep -q "^$file" "$work/out.log" &&
        ! grep -v ': no errors$' "$work/out.log" | grep -q '\[ERROR\]\|^error\|^خطا'; then
        echo "$name: ok"
    else
        fail "$name"
    fi
}

frame=app/main.salam

fixed() {
    name=$1
    dir=$2
    file=$3
    shift 3
    cp "$work/$frame" "$work/main.before"
    if run "$dir" check "$file" --fix "$@" && cmp -s "$work/main.before" "$work/$frame"; then
        echo "$name: ok"
    else
        fail "$name"
    fi
}

broken() {
    name=$1
    dir=$2
    file=$3
    shift 3
    if run "$dir" check "$file"; then
        fail "$name"
        return
    fi
    for want in "$@"; do
        grep -q "$want" "$work/out.log" || {
            fail "$name"
            return
        }
    done
    echo "$name: ok"
}

clean "component from outside" . app/components/card.salam
clean "component from inside" app components/card.salam
clean "component from its folder" app/components card.salam
clean "component for the web" . app/components/card.salam --platform=web
clean "main from outside" . app/main.salam
clean "page from outside" . app/pages/index.salam
clean "store from outside" . app/stores/format.salam
clean "server from outside" . app/server/ping.salam
clean "lib without main" app lib/util.salam
clean "unused component with a number" . app/components/title.salam
clean "unused component with state and rows" . app/components/panel.salam
clean "unused component reading a store" . app/components/banner.salam
clean "unused component without parameters" . app/components/stamp.salam

fixed "fix of main for the web" . app/main.salam --platform=web
fixed "fix of the project folder" app .
fixed "fix of a lib file" app lib/util.salam
cp -R "$root/tests/$lang/page/projects/todo" "$work/todo"
frame=todo/main.salam
fixed "fix of a frame with components" todo main.salam --platform=web
fixed "fix of a folder with components" todo .

broken "plain file is checked itself" app plain.salam 'plain.salam'

cp "$work/badge.salam" "$app/components/badge.salam"
if [ "$lang" = fa ]; then
    unknown=ندارد
    wrong=رنگگ
    lost=گمشده
else
    unknown=nothing
    wrong=colr
    lost=missing
fi
broken "unused component" . app/components/badge.salam "$unknown" "$wrong"
broken "unused component from inside" app components/badge.salam "$unknown" "$wrong"
rm "$app/components/badge.salam"

if [ "$lang" = fa ]; then
    sed 's/برگشت قاب(متن)/برگشت قاب(متن) + گمشده/' "$app/server/ping.salam" >"$work/ping.salam"
else
    sed 's/ret framed(text)/ret framed(text) + missing/' "$app/server/ping.salam" >"$work/ping.salam"
fi
cp "$work/ping.salam" "$app/server/ping.salam"
broken "server func body" . app/server/ping.salam "$lost"

if [ "$lang" = fa ]; then
    cat >"$app/lib/radio.salam" <<'SRC'
// زبان: فارسی
بسته رادیو

واردسازی رابط گرافیکی.دستگاه

همگانی تابع نزدیک(): صحیح:
    یافته := دستگاه.دستگاه های بلوتوث()
    ن := یافته.طول()
    یافته.آزاد()
    برگشت ن
پایان
SRC
    cat >"$app/components/receiver.salam" <<'SRC'
// زبان: فارسی
فراخوانی رادیو "@/lib/radio"

همگانی بخش گیرنده:
    ن := 0
    دکمه:
        کلیک = (): ن = رادیو.نزدیک() پایان
        محتوا = "نزدیک " + ن
    پایان
پایان
SRC
    nobrowser=خطا۳۵۰
else
    nobrowser=E350
    cat >"$app/lib/radio.salam" <<'SRC'
package radio

import gui.device

pub func nearby(): int:
    found := device.BluetoothDevices()
    n := found.Len()
    found.Free()
    ret n
end
SRC
    cat >"$app/components/receiver.salam" <<'SRC'
include radio "@/lib/radio"

pub component Receiver:
    n := 0
    button:
        click = (): n = radio.nearby() end
        content = "near " + n
    end
end
SRC
fi
broken "lib call a browser cannot make" . app/components/receiver.salam "$nobrowser" 'lib/radio.salam:'
rm "$app/lib/radio.salam" "$app/components/receiver.salam"
if (cd "$work" && "$salam" check app/server/ping.salam --log-level=off </dev/null) >"$work/out.log" 2>&1; then
    fail "server func body with logging off"
else
    echo "server func body with logging off: ok"
fi

if [ "$lang" = fa ]; then
    cat >"$app/components/pick.salam" <<'SRC'
// زبان: فارسی
همگانی بخش گزین(اندیس: صحیح):
    پاراگراف:
        محتوا = ["تنها"][اندیس]
    پایان
    پاراگراف:
        محتوا = ["تنها"][اندیس + ۱]
    پایان
پایان
SRC
    cat >"$app/pages/index.salam" <<'SRC'
// زبان: فارسی
همگانی بخش خانه:
    کارت:
        نام = "علی"
    پایان
    پاراگراف:
        شناسه = "status"
        محتوا = "آ"
    پایان
پایان
SRC
    cat >"$app/components/status.salam" <<'SRC'
// زبان: فارسی
همگانی بخش وضعیت:
    برچسب:
        برای = "name"
        محتوا = "نام"
    پایان
    ورودی:
        شناسه = "name"
    پایان
    پاراگراف:
        شناسه = "status"
        محتوا = "ب"
    پایان
پایان
SRC
    cat >"$work/twice.salam" <<'SRC'
// زبان: فارسی
همگانی بخش دوبار:
    پاراگراف:
        شناسه = "status"
        محتوا = "ب"
    پایان
    پاراگراف:
        شناسه = "status"
        محتوا = "پ"
    پایان
پایان
SRC
else
    cat >"$app/components/pick.salam" <<'SRC'
pub component Pick(index: int):
    paragraph:
        content = ["only"][index]
    end
    paragraph:
        content = ["only"][index + 1]
    end
end
SRC
    cat >"$app/pages/index.salam" <<'SRC'
pub component Home:
    Card:
        name = "ali"
    end
    paragraph:
        id = "status"
        content = "a"
    end
end
SRC
    cat >"$app/components/status.salam" <<'SRC'
pub component Status:
    label:
        for = "name"
        content = "name"
    end
    input:
        id = "name"
    end
    paragraph:
        id = "status"
        content = "b"
    end
end
SRC
    cat >"$work/twice.salam" <<'SRC'
pub component Twice:
    paragraph:
        id = "status"
        content = "b"
    end
    paragraph:
        id = "status"
        content = "c"
    end
end
SRC
fi
clean "unused component indexing by a number" . app/components/pick.salam
clean "unused component sharing an id with a page" . app/components/status.salam
cp "$work/twice.salam" "$app/components/twice.salam"
broken "unused component with an id written twice" . app/components/twice.salam "status"
rm "$app/components/pick.salam" "$app/components/status.salam" "$app/components/twice.salam"

native="$work/native"
mkdir -p "$native/components"
printf '[project]\ntype = "dsl"\nplatforms = ["linux"]\n' >"$native/salam.toml"
if [ "$lang" = fa ]; then
    cat >"$native/main.salam" <<'SRC'
// زبان: فارسی
صفحه:
    پاراگراف:
        محتوا = "الف"
    پایان
پایان
SRC
    cat >"$native/components/unused.salam" <<'SRC'
// زبان: فارسی
واردسازی ریاضی
واردسازی زمان

تابع آرایش(متن: رشته): رشته:
    برگشت "کارت " + متن
پایان

همگانی بخش بی‌استفاده(هنگام: زمان.تاریخ زمان):
    پاراگراف:
        محتوا = آرایش("ب") + ریاضی.قدرمطلق(-۱)
    پایان
پایان
SRC
    code='خطا\[خطا۱۱۱\]'
    element='کاشی'
else
    cat >"$native/main.salam" <<'SRC'
page:
    paragraph:
        content = "a"
    end
end
SRC
    cat >"$native/components/unused.salam" <<'SRC'
import math
import time

func decorate(s: str): str:
    ret "card " + s
end

pub component Unused(at: time.DateTime):
    paragraph:
        content = decorate("b") + math.Abs(-1)
    end
end
SRC
    code='error\[E111\]'
    element='Tile'
fi

clean "unused component using an import and a helper" . native/components/unused.salam
clean "native project with that component" native main.salam

sed "s/paragraph:/$element:/;s/پاراگراف:/$element:/" "$native/main.salam" >"$work/tile.salam"
cp "$work/tile.salam" "$native/main.salam"
broken "project error with its code and source line" native main.salam "$code" "$element:"

site="$work/site"
mkdir -p "$site/components"
if [ "$lang" = fa ]; then
    cat >"$site/main.salam" <<'SRC'
// زبان: فارسی
صفحه:
    زبان = SITE_LANG
    تابلو: پایان
پایان
SRC
    cat >"$site/components/board.salam" <<'SRC'
// زبان: فارسی
همگانی بخش تابلو:
    جعبه:
        جهت = (SITE_DIR برابر "rtl") ? "راست به چپ" : "چپ به راست"
        پاراگراف:
            محتوا = "سلام"
        پایان
    پایان
پایان
SRC
else
    cat >"$site/main.salam" <<'SRC'
page:
    lang = SITE_LANG
    Board: end
end
SRC
    cat >"$site/components/board.salam" <<'SRC'
pub component Board:
    box:
        direction = SITE_DIR == "rtl" ? "rtl" : "ltr"
        paragraph:
            content = "hi"
        end
    end
end
SRC
fi
broken "constants without salam.cfg" . site/components/board.salam SITE_LANG
printf 'const SITE_LANG = "%s"\nconst SITE_DIR = "ltr"\n' "$lang" >"$site/salam.cfg"
clean "component with constants of salam.cfg" . site/components/board.salam
clean "component with constants from inside" site/components board.salam
clean "main with constants of salam.cfg" site main.salam
if run . check site/components/board.salam '-dSITE_LANG="upwards"'; then
    fail "a constant given with -d wins"
else
    echo "a constant given with -d wins: ok"
fi

if [ "$lang" = fa ]; then
    cat >"$app/lib/shade.salam" <<'SRC'
// زبان: فارسی
بسته سایه

همگانی تابع pаint(ن: صحیح): صحیح:
    برگشت ن + ۱
پایان
SRC
    for side in left right; do
        cat >"$app/lib/$side.salam" <<SRC
// زبان: فارسی
بسته $side

فراخوانی سایه "@/lib/shade"

همگانی تابع برو(ن: صحیح): صحیح:
    برگشت سایه.pаint(ن) * ۲
پایان
SRC
    done
    cat >"$app/components/pair.salam" <<'SRC'
// زبان: فارسی
فراخوانی left "@/lib/left"
فراخوانی right "@/lib/right"

همگانی بخش جفت:
    ن := 0
    دکمه:
        کلیک = (): ن = left.برو(ن) + right.برو(ن) پایان
        محتوا = "ن " + ن
    پایان
پایان
SRC
else
    cat >"$app/lib/shade.salam" <<'SRC'
package shade

pub func pаint(n: int): int:
    ret n + 1
end
SRC
    for side in left right; do
        cat >"$app/lib/$side.salam" <<SRC
package $side

include shade "@/lib/shade"

pub func go(n: int): int:
    ret shade.pаint(n) * 2
end
SRC
    done
    cat >"$app/components/pair.salam" <<'SRC'
include left "@/lib/left"
include right "@/lib/right"

pub component Pair:
    n := 0
    button:
        click = (): n = left.go(n) + right.go(n) end
        content = "n " + n
    end
end
SRC
fi
run . check app/components/pair.salam
if [ "$(grep -c 'lib/shade.salam:[0-9]*:' "$work/out.log")" = 1 ]; then
    echo "a lib warning shows once: ok"
else
    fail "a lib warning shows once"
fi
rm "$app/lib/shade.salam" "$app/lib/left.salam" "$app/lib/right.salam" "$app/components/pair.salam"

if [ "$lang" = fa ]; then
    cat >"$app/lib/shade.salam" <<'SRC'
// زبان: فارسی
بسته سایه

واردسازی رابط گرافیکی.دستگاه

همگانی تابع نزدیک(ن: صحیح): صحیح:
    یافته := دستگاه.دستگاه های بلوتوث()
    ک := یافته.طول()
    یافته.آزاد()
    برگشت ن + ک
پایان
SRC
    for side in left right; do
        cat >"$app/lib/$side.salam" <<SRC
// زبان: فارسی
بسته $side

فراخوانی سایه "@/lib/shade"

همگانی تابع برو(ن: صحیح): صحیح:
    برگشت سایه.نزدیک(ن) * ۲
پایان
SRC
    done
    cat >"$app/components/pair.salam" <<'SRC'
// زبان: فارسی
فراخوانی left "@/lib/left"
فراخوانی right "@/lib/right"

همگانی بخش جفت:
    ن := 0
    دکمه:
        کلیک = (): ن = left.برو(ن) + right.برو(ن) پایان
        محتوا = "ن " + ن
    پایان
پایان
SRC
else
    cat >"$app/lib/shade.salam" <<'SRC'
package shade

import gui.device

pub func nearby(n: int): int:
    found := device.BluetoothDevices()
    k := found.Len()
    found.Free()
    ret n + k
end
SRC
    for side in left right; do
        cat >"$app/lib/$side.salam" <<SRC
package $side

include shade "@/lib/shade"

pub func go(n: int): int:
    ret shade.nearby(n) * 2
end
SRC
    done
    cat >"$app/components/pair.salam" <<'SRC'
include left "@/lib/left"
include right "@/lib/right"

pub component Pair:
    n := 0
    button:
        click = (): n = left.go(n) + right.go(n) end
        content = "n " + n
    end
end
SRC
fi
broken "lib call a browser cannot make, in a lib two libs include" . app/components/pair.salam "$nobrowser" 'lib/shade.salam:'
rm "$app/lib/shade.salam" "$app/lib/left.salam" "$app/lib/right.salam" "$app/components/pair.salam"
