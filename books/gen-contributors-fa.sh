#!/usr/bin/env sh
set -eu

MIN="${MIN:-3}"

git shortlog -sn --no-merges HEAD |
    sed 's/^ *\([0-9][0-9]*\)\t\(.*\)$/\1|\2/' |
    awk -F'|' -v min="$MIN" '
    function canon(n,   l) {
        l = tolower(n)
        if (l ~ /^seyyed ali mohammadiyeh/ || l == "max base") return "Seyyed Ali Mohammadiyeh (Max Base)"
        if (l == "dadmehr" || l == "dadmehr emami") return "Dadmehr Emami"
        if (l == "kotbi abderrahmane") return "Kotbi Abderrahmane"
        if (l == "anuradha fernando") return "Anuradha Fernando"
        return n
    }
    {
        n = $2
        if (n ~ /\[bot\]/ || n ~ /@/ || n == "Copilot" || n == "Restyled.io" || n == "Step Security Bot") next
        c[canon(n)] += $1
    }
    END {
        for (n in c) if (c[n] >= min) printf "%d|%s\n", c[n], n
    }' |
    sort -t'|' -k1,1nr -k2,2 |
    awk -F'|' '{ printf "\\lr{%s} & \\lr{%d} \\\\\n", $2, $1 }' |
    sed -e ':a' -e 's/\(& \\lr{[۰-۹]*\)0/\1۰/;ta' -e 's/\(& \\lr{[۰-۹]*\)1/\1۱/;ta' \
        -e 's/\(& \\lr{[۰-۹]*\)2/\1۲/;ta' -e 's/\(& \\lr{[۰-۹]*\)3/\1۳/;ta' \
        -e 's/\(& \\lr{[۰-۹]*\)4/\1۴/;ta' -e 's/\(& \\lr{[۰-۹]*\)5/\1۵/;ta' \
        -e 's/\(& \\lr{[۰-۹]*\)6/\1۶/;ta' -e 's/\(& \\lr{[۰-۹]*\)7/\1۷/;ta' \
        -e 's/\(& \\lr{[۰-۹]*\)8/\1۸/;ta' -e 's/\(& \\lr{[۰-۹]*\)9/\1۹/;ta'
