#!/bin/sh
# Builds tests/$SALAM_TEST_LANG/ssr/forms (en by default), starts the generated
# server and posts plain urlencoded forms to /_salam/form/<name> with curl, as a
# browser without JavaScript does: success redirects, validation errors, a
# wrong origin, a wrong content type, an open redirect and a field of the wrong
# type.
#   usage: test-ssr-forms.sh [salam]

set -u

salam=${1:-}
lang=${SALAM_TEST_LANG:-en}
root=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
[ -n "$salam" ] || salam="$root/salam"
case "$salam" in /* | [A-Za-z]:*) ;; *) salam="$root/$salam" ;; esac

work=$(mktemp -d)
pid=""
cleanup() {
    [ -z "$pid" ] || kill "$pid" 2>/dev/null
    rm -rf "$work"
}
trap cleanup EXIT INT TERM
export SALAM_STD="$root/std"
cd "$work" || exit 1

cp -R "$root/tests/$lang/ssr/forms" site
"$salam" build site --platform=web --ssr="$work/dist" --no-color --log-level=error --lang="$lang" >build.log 2>&1 || {
    cat build.log
    exit 1
}

case "$lang" in
en)
    contact=Contact
    subscribe=Subscribe
    evil=Evil
    count=Count
    f_name=name
    f_mail=email
    f_target=target
    f_n=n
    f_nj=n
    lit=/contact
    litp=/contact
    m_name=name
    m_mail=email
    m_out=out
    f_tags=tags
    f_terms=terms
    termsv=a\&b
    avatar=Avatar
    spool=Spool
    f_topic=topic
    f_photo=photo
    amp=q\&a
    ampv='q&amp;a'
    other='Other things'
    ;;
fa)
    contact=%D8%AA%D9%85%D8%A7%D8%B3
    subscribe=%D8%A7%D8%B4%D8%AA%D8%B1%D8%A7%DA%A9
    evil=%D8%A8%D8%AF%D8%AE%D9%88%D8%A7%D9%87
    count=%D8%B4%D9%85%D8%A7%D8%B1
    f_name=%D9%86%D8%A7%D9%85
    f_mail=%D8%A7%DB%8C%D9%85%DB%8C%D9%84
    f_target=%D9%85%D9%82%D8%B5%D8%AF
    f_n=%D9%86
    f_nj=ن
    lit=/%D8%AA%D9%85%D8%A7%D8%B3
    litp=/تماس
    m_name=نام
    m_mail=ایمیل
    m_out=خروجی
    f_tags=برچسب
    f_terms=شرایط
    termsv='الف&ب'
    avatar=%D8%A2%D9%88%D8%A7%D8%AA%D8%A7%D8%B1
    spool=%DA%A9%D9%85%20%D8%AD%D8%AC%D9%85
    f_topic=موضوع
    f_photo=عکس
    amp='پرسش&پاسخ'
    ampv='پرسش&amp;پاسخ'
    other='چیزهای دیگر'
    ;;
esac

PORT=0 HOST=127.0.0.1 ./dist/server >srv.log 2>&1 &
pid=$!
tries=0
until grep -q "listening on" srv.log 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -lt 100 ] || {
        echo "server did not start"
        cat srv.log
        exit 1
    }
    sleep 0.1
done
port=$(sed -n 's/.*127.0.0.1:\([0-9]*\).*/\1/p' srv.log | head -1)
base="http://127.0.0.1:$port"

post() {
    path=$1
    shift
    curl -s -m 10 -o body.html -D head.txt -w '%{http_code}' -X POST "$@" "$base/_salam/form/$path"
}
postat() {
    path=$1
    shift
    curl -s -m 10 -o body.html -D head.txt -w '%{http_code}' -X POST "$@" "$base$path"
}
loc() {
    tr -d '\r' <head.txt | sed -n 's/^[Ll]ocation: //p'
}
has() {
    grep -qF -- "$1" body.html && echo "  has $2" || echo "  MISSING $2"
}
hasnot() {
    grep -qF -- "$1" body.html && echo "  UNEXPECTED $2" || echo "  lacks $2"
}

echo "== form in the page"
curl -s -m 10 "$base/" >page.html
grep -q 'method="post"' page.html && echo "  has method post"
grep -q 'action="/_salam/form/' page.html && echo "  has action"

echo "== success"
echo "status $(post "$contact" -d "$f_name=Ann&$f_mail=a%40b.c")"
echo "  location: $(loc)"

echo "== success, optional field sent, same origin header"
echo "status $(post "$contact" -H "Origin: $base" -d "$f_name=Ann&$f_mail=a%40b.c&x=1&$f_name=Bob")"
echo "  location: $(loc)"

echo "== validation errors"
echo "status $(post "$contact" -d "$f_name=&$f_mail=zz")"
has "<li>" error-list
has "&lt;b&gt;" escaped-message
hasnot "<b>" raw-markup
grep -q 'no-store' head.txt && echo "  no-store"

echo "== errors next to the fields and the typed values kept"
if [ "$lang" = fa ]; then
    f_note=%DB%8C%D8%A7%D8%AF%D8%AF%D8%A7%D8%B4%D8%AA
    f_agree=%D9%85%D9%88%D8%A7%D9%81%D9%82%D9%85
else
    f_note=note
    f_agree=agree
fi
echo "status $(post "$contact" -H "Referer: $base/" -d "$f_name=Ann&$f_mail=zz&$f_note=%3Cb%3Ehi&$f_agree=yes")"
has 'class="field-error"' error-span
has 'role="alert"' alert
has 'value="Ann"' name-kept
has 'value="zz"' email-kept
has '&lt;b&gt;hi</textarea>' note-kept
has 'checked' checkbox-kept
has 'aria-invalid="true"' invalid-mark
hasnot '<script src' bundle-script
grep -q 'no-store' head.txt && echo "  no-store"
echo "status $(post "$contact" -H "Referer: $base/" -d "$f_name=&$f_mail=a%40b.c")"
has 'class="field-error"' error-span
hasnot 'value="Ann"' other-value
hasnot 'checked' checkbox-clear
echo "status $(post "$subscribe" -H "Referer: $base/" -d "$f_mail=")"
has "<ul>" error-list
hasnot "field-error" no-spans
echo "status $(post "$contact" -H "Referer: $base/missing" -d "$f_name=&$f_mail=a%40b.c")"
has "<li>" error-list

echo "== the chosen option is kept"
echo "status $(post "$contact" -H "Referer: $base/" --form-string "$m_name=Ann" --form-string "$m_mail=zz" --form-string "$f_topic=$amp")"
has "value=\"$ampv\" selected" posted-option-selected
hasnot 'value="help" selected' default-option
echo "status $(post "$contact" -H "Referer: $base/" --form-string "$m_name=Ann" --form-string "$m_mail=zz" --form-string "$f_topic=$other")"
has "<option selected>$other<" option-by-text
hasnot 'value="help" selected' default-option
echo "status $(post "$contact" -H "Referer: $base/" --form-string "$m_name=Ann" --form-string "$m_mail=zz" --form-string "$f_topic=unknown")"
has 'value="help" selected' default-kept

echo "== a multiple select is left alone, a checkbox value with & stays checked"
echo "status $(post "$contact" -H "Referer: $base/" --form-string "$m_name=Ann" --form-string "$m_mail=zz" --form-string "$f_tags=blue" --form-string "$f_terms=$termsv")"
hasnot 'value="blue" selected' multiple-untouched
grep -q 'value="[^"]*&amp;[^"]*"[^>]* checked\|checked[^>]*value="[^"]*&amp;' body.html && echo "  has checkbox-with-amp" || echo "  MISSING checkbox-with-amp"

echo "== uploaded file"
printf 'file text' >pic.txt
refused() {
    sed -n 's/.*<li>.*<\/strong>: \(.*\)<\/li>.*/\1/p' body.html | while IFS= read -r line || [ -n "$line" ]; do echo "  $line"; done
}
upload() {
    echo "status $(post "$avatar" --form-string "$m_name=Ann" --form-string "$m_out=$work/$1" -F "$f_photo=@pic.txt;type=text/plain;filename=../up/me.txt")"
    refused
    cmp -s pic.txt "$work/$1" && echo "  saved file matches" || echo "  saved file differs"
}
upload kept.txt
echo "status $(post "$spool" -d '')"
upload spooled.txt
{
    printf -- '--b\r\nContent-Disposition: form-data; name="%s"\r\n\r\nAnn\r\n' "$m_name"
    printf -- '--b\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' "$m_out" "$work/none.txt"
    printf -- '--b\r\nContent-Disposition: form-data; name="%s"; filename=""\r\n\r\n\r\n--b--\r\n' "$f_photo"
} >empty.txt
echo "status $(post "$avatar" -H "Content-Type: multipart/form-data; boundary=b" --data-binary @empty.txt)"
refused
echo "status $(post "$avatar" -d "$m_name=Ann&$m_out=$work/none.txt&$f_photo=pic.txt")"
[ ! -e "$work/none.txt" ] && echo "  nothing saved without a file"

echo "== a file above the body limit"
head -c 1100000 /dev/zero >big.bin
echo "status $(post "$avatar" --form-string "$m_name=Ann" --form-string "$m_out=$work/big.out" -F "$f_photo=@big.bin")"
[ ! -e "$work/big.out" ] && echo "  nothing saved"

echo "== no result goes back to the referring page"
echo "status $(post "$subscribe" -H "Referer: $base/news?x=1" -d "$f_mail=a%40b.c")"
echo "  location: $(loc)"
echo "status $(post "$subscribe" -d "$f_mail=a%40b.c")"
echo "  location: $(loc)"
echo "status $(post "$subscribe" -H "Referer: http://other.example/news" -d "$f_mail=a%40b.c")"

echo "== wrong origin"
echo "status $(post "$contact" -H "Origin: http://evil.example" -d "$f_name=a&$f_mail=a@b")"
echo "status $(post "$contact" -H "Origin: null" -d "$f_name=a&$f_mail=a@b")"
echo "status $(post "$contact" -H "Referer: http://evil.example/x" -d "$f_name=a&$f_mail=a@b")"
echo "status $(post "$contact" -H "Sec-Fetch-Site: cross-site" -d "$f_name=a&$f_mail=a@b")"
echo "status $(post "$contact" -H "Sec-Fetch-Site: same-origin" -d "$f_name=a&$f_mail=a@b")"

echo "== redirect target must stay on the site"
echo "status $(post "$evil" -d "$f_target=//evil.example")"
echo "  location: $(loc)"
echo "status $(post "$evil" -d "$f_target=https://evil.example")"
echo "  location: $(loc)"
echo "status $(post "$evil" -d "$f_target=/done%3Fa%3D1")"
echo "  location: $(loc)"

echo "== bad requests"
echo "status $(post "$contact" -d "$f_name=a")"
has "missing argument" missing-field
echo "status $(post "$count" -d "$f_n=5")"
has "bad arguments" non-text-field
echo "status $(post "$contact" -H "Content-Type: application/json" -d '{}')"
echo "status $(post nope -d 'x=1')"
echo "status $(curl -s -m 10 -o /dev/null -w '%{http_code}' "$base/_salam/form/$contact")"

echo "== literal action path"
curl -s -m 10 "$base$lit" >page.html
grep -qF "action=\"$litp\"" page.html && echo "  has literal action"
echo "status $(postat "$lit" -d "$f_name=Ann&$f_mail=a%40b.c")"
echo "  location: $(loc)"
echo "status $(postat "$lit" -d "$f_name=&$f_mail=zz")"
has "<li>" error-list
echo "status $(postat "$lit/" -d "$f_name=Ann&$f_mail=a%40b.c")"
echo "status $(postat "$lit" -H "Origin: http://evil.example" -d "$f_name=a&$f_mail=a@b")"
echo "status $(postat "$lit" -H "Content-Type: application/json" -d '{}')"
echo "status $(postat /nope -d 'x=1')"
echo "status $(postat "$lit/more" -d 'x=1')"
echo "status $(postat /shop/nope -d 'x=1')"
echo "status $(postat "/shop/deep$lit" -d "$f_name=Ann&$f_mail=a%40b.c")"
echo "  location: $(loc)"
echo "status $(postat "/shop$lit" -H "Origin: http://evil.example" -d "$f_name=a&$f_mail=a@b")"
echo "status $(curl -s -m 10 -o /dev/null -w '%{http_code}' "$base$lit")"

echo "== multipart form"
echo "status $(postat "$lit" --form-string "$m_name=Ann" --form-string "$m_mail=a@b.c")"
echo "  location: $(loc)"
echo "status $(post "$contact" --form-string "$m_name=" --form-string "$m_mail=zz")"
has "<li>" error-list
printf 'data' >up.txt
echo "status $(postat "$lit" --form-string "$m_name=Ann" --form-string "$m_mail=a@b.c" -F "file=@up.txt")"
echo "  location: $(loc)"
echo "status $(post "$contact" --form-string "$m_name=Ann")"
has "missing argument" missing-field
echo "status $(post "$contact" -F "$m_name=@up.txt" --form-string "$m_name=Ann" --form-string "$m_mail=a@b.c")"
has "missing argument" file-does-not-fill-a-field
echo "status $(post "$contact" -H "Origin: http://evil.example" --form-string "$m_name=Ann" --form-string "$m_mail=a@b.c")"

echo "== a body of many distinct fields stays fast"
awk -v n=80000 -v a="$f_name=Ann&$f_mail=a%40b.c&" 'BEGIN { printf "%s", a; for (i = 0; i < n; i++) printf "k%d=&", i; printf "x=1" }' >many.txt
echo "status $(post "$contact" -m 10 --data-binary @many.txt)"
echo "  location: $(loc)"

echo "== the json call still works"
tok=$(curl -s -m 10 "$base/_salam/session" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
echo "status $(curl -s -m 10 -o body.html -w '%{http_code}' -X POST -H 'Content-Type: application/json' -H "X-Salam-Token: $tok" -d "{\"args\":{\"$f_nj\":7}}" "$base/_salam/fn/$count")"
cat body.html
echo
who="\"$m_name\":\"Ann\",\"$m_out\":\"$work/forged.txt\""
forged="{\"args\":{$who,\"$f_photo\":{\"path\":\"/etc/hostname\"}}}"
echo "status $(curl -s -m 10 -o body.html -w '%{http_code}' -X POST -H 'Content-Type: application/json' -H "X-Salam-Token: $tok" -d "$forged" "$base/_salam/fn/$avatar")"
[ ! -e "$work/forged.txt" ] && echo "  a json call reaches no file"
