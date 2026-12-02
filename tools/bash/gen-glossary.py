#!/usr/bin/env python3
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "GLOSSARY_FA_EN.md"

KEYWORD_CONCEPTS = {
    10: "function declaration",
    11: "return from a function",
    12: "conditional",
    13: "else branch",
    14: "loop that runs while its condition is true",
    15: "names the type in an `impl Interface on Type` block",
    16: "mutable binding",
    17: "constant declaration",
    18: "new type built on another type",
    19: "struct declaration",
    20: "enum declaration",
    21: "end of a block",
    22: "import a package",
    23: "type cast",
    24: "boolean true",
    25: "boolean false",
    26: "null value",
    27: "the receiver inside a method",
    28: "leave a loop or switch arm",
    29: "next loop iteration",
    30: "page block (a soft keyword)",
    31: "package declaration",
    32: "print without a newline",
    33: "print with a newline",
    34: "print to standard error",
    35: "print to standard error with a newline",
    36: "read one line from standard input",
    37: "run at scope exit",
    38: "block of foreign function declarations",
    39: "interface declaration",
    40: "public visibility",
    41: "inline function",
    42: "never inline",
    43: "pure function",
    44: "function that does not return",
    45: "deprecated declaration",
    46: "component declaration",
    47: "counting loop",
    48: "implement an interface for a type",
    49: "range bound in `repeat a to b`",
    50: "step of a `repeat` range",
    51: "loop over a collection",
    52: "iteration source",
    53: "pattern match expression",
    66: "logical and",
    67: "logical or",
    68: "logical not",
    108: "switch statement",
    109: "include another source file",
    110: "export a symbol",
    111: "call that may throw",
    112: "catch an error",
    113: "throw an error",
}

COMPARE_CONCEPTS = {
    60: "equal",
    61: "not equal",
    62: "less than",
    63: "greater than",
    64: "less than or equal",
    65: "greater than or equal",
}

CTX_CONCEPTS = {
    "link": "link kind in an extern block",
    "static": "static linking",
    "dynamic": "dynamic linking",
    "framework": "macOS framework linking",
}

BUILTIN_CONCEPTS = {
    "len": "length of a collection or string",
    "hash": "hash of a value",
    "env": "environment variable",
    "args": "command line arguments",
    "lang": "language code of the source",
    "char_code": "character code of a character",
    "char_from_code": "character from a code",
    "spawn": "start a thread",
    "join": "wait for a thread",
    "callhandler": "call a handler",
    "atomic_load": "atomic load",
    "atomic_store": "atomic store",
    "atomic_add": "atomic add",
    "atomic_swap": "atomic swap",
    "atomic_cas": "atomic compare and swap",
    "size": "size of a type",
}

TYPE_CONCEPTS = {
    1: "no value",
    2: "boolean",
    3: "character",
    4: "string",
    5: "Unicode character",
}


def block(src, name):
    m = re.search(r"\b" + name + r"\s*:?=\s*\[(.*?)\]", src, re.S)
    if not m:
        sys.exit("glossary: array %s not found" % name)
    return m.group(1)


def strs(src, name):
    return [
        s.encode().decode("unicode_escape").encode("latin-1").decode("utf8")
        if "\\x" in s
        else s
        for s in re.findall(r'"((?:[^"\\]|\\.)*)"', block(src, name))
    ]


def nums(src, name):
    return [int(x) for x in re.findall(r"\d+", block(src, name))]


def cell(s):
    return "`" + s + "`"


def table(head, rows):
    cols = list(zip(*([head] + rows)))
    w = [max(len(c) for c in col) for col in cols]

    def line(r):
        return "| " + " | ".join(c.ljust(w[i]) for i, c in enumerate(r)) + " |"

    out = [line(head), "| " + " | ".join("-" * x for x in w) + " |"]
    out.extend(line(r) for r in rows)
    return "\n".join(out)


def build():
    lp = (ROOT / "compiler" / "langpack.salam").read_text(encoding="utf8")
    sm = (ROOT / "compiler" / "semantic" / "semantic.salam").read_text(encoding="utf8")
    ke, se = nums(lp, "k_kw_kind_en"), strs(lp, "k_kw_spell_en")
    kf, sf = nums(lp, "k_kw_kind_fa"), strs(lp, "k_kw_spell_fa")
    if len(ke) != len(se) or len(kf) != len(sf):
        sys.exit("glossary: keyword arrays are not index aligned")
    en = dict(zip(ke, se))
    fa = dict(zip(kf, sf))
    missing = [k for k in en if k not in KEYWORD_CONCEPTS]
    missing += [k for k in fa if k not in KEYWORD_CONCEPTS and k not in COMPARE_CONCEPTS]
    if missing:
        sys.exit("glossary: no concept text for keyword kinds %s" % sorted(set(missing)))
    cmp_en = re.findall(r'"([^"]+)"', block(lp, "k_reserved_cmp_en"))
    if len(cmp_en) != 6:
        sys.exit("glossary: expected six comparison words")
    kw_rows = []
    for k in sorted(KEYWORD_CONCEPTS):
        if k in en and k in fa:
            kw_rows.append([KEYWORD_CONCEPTS[k], cell(en[k]), cell(fa[k])])
        elif k in en or k in fa:
            sys.exit("glossary: keyword kind %d has one language only" % k)
    cmp_rows = []
    for i, k in enumerate(sorted(COMPARE_CONCEPTS)):
        cmp_rows.append([COMPARE_CONCEPTS[k], cell(cmp_en[i]), cell(fa[k])])
    ctx_c = re.findall(r'"([^"]+)"', block(lp, "k_ctx_canon_fa"))
    ctx_f = re.findall(r'"([^"]+)"', block(lp, "k_ctx_spell_fa"))
    ctx_rows = [[CTX_CONCEPTS[c], cell(c), cell(f)] for c, f in zip(ctx_c, ctx_f)]
    bi_c = re.findall(r'"([^"]+)"', block(lp, "k_builtin_canon"))
    bi_f = strs(lp, "k_builtin_spell_fa")
    if len(bi_c) != len(bi_f):
        sys.exit("glossary: builtin arrays are not index aligned")
    bi_rows = [[BUILTIN_CONCEPTS[c], cell(c), cell(f)] for c, f in zip(bi_c, bi_f)]
    entry = re.search(r'k_entry_fa\s*:=\s*"([^"]+)"', lp).group(1)
    soft = re.search(r'k_soft_layout_fa\s*:=\s*"([^"]+)"', lp).group(1)

    names = strs(sm, "k_sm_prim_names")
    kinds = nums(sm, "k_sm_prim_kinds")
    langs = nums(sm, "k_sm_prim_langs")
    if not (len(names) == len(kinds) == len(langs)):
        sys.exit("glossary: type arrays are not index aligned")
    groups = {}
    for n, k, lg in zip(names, kinds, langs):
        groups.setdefault(k, {1: [], 2: []})[lg].append(n)
    type_rows = []
    for k in sorted(groups):
        g = groups[k]
        e, f = g[1], g[2]
        if not e or not f:
            sys.exit("glossary: type kind %d has one language only" % k)
        label = TYPE_CONCEPTS.get(k, e[0])
        type_rows.append([label, ", ".join(cell(x) for x in e), ", ".join(cell(x) for x in f)])

    intr = strs(sm, "k_sm_intr_types")
    if len(intr) % 2:
        sys.exit("glossary: intrinsic type list has an odd length")
    intr_rows = [["", cell(intr[i + 1]), cell(intr[i])] for i in range(0, len(intr), 2)]
    intr_rows = [[r[1].strip("`"), r[1], r[2]] for r in intr_rows]
    intr_rows = [["built-in type"] + r[1:] for r in intr_rows]
    meth = strs(sm, "k_sm_intr_methods")
    if len(meth) % 2:
        sys.exit("glossary: intrinsic method list has an odd length")
    meth_rows = []
    for i in range(0, len(meth), 2):
        f, e = meth[i], meth[i + 1]
        meth_rows.append([cell(e), cell(f)])

    lines = []
    lines.append("# Persian and English terms")
    lines.append("")
    lines.append(
        "One table per kind of word, listing the English and the Persian spelling of every\n"
        "language concept the compiler knows. Persian words that cover two English words\n"
        "are explained under the table."
    )
    lines.append("")
    lines.append(
        "This page is generated from `compiler/langpack.salam` and\n"
        "`compiler/semantic/semantic.salam` by `tools/bash/gen-glossary.py`; do not edit it\n"
        "by hand. `python3 tools/bash/gen-glossary.py --check` fails when the page is out of\n"
        "date, and it also fails when a keyword has no description here or a table is not\n"
        "index aligned. The rules for choosing new names are in\n"
        "[design/naming-standard.md](design/naming-standard.md)."
    )
    lines.append("")
    lines.append("## Keywords")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], kw_rows))
    lines.append("")
    lines.append(
        "`until` and `to` share the Persian word `تا`, and `by` and `each` share `هر`; the\n"
        "parser tells them apart by position. The `page` block word is `%s` in Persian.\n"
        "It is a soft keyword, so it can still be used as a name." % soft
    )
    lines.append("")
    lines.append("## Comparison words")
    lines.append("")
    lines.append("Words that stand for the comparison operators.")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], cmp_rows))
    lines.append("")
    lines.append("## Entry function")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], [["entry function name", cell("main"), cell(entry)]]))
    lines.append("")
    lines.append("In Persian source the entry function is `%s %s`." % ("تابع", entry))
    lines.append("")
    lines.append("## Words in `extern` link lists")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], ctx_rows))
    lines.append("")
    lines.append("## Built-in functions")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], bi_rows))
    lines.append("")
    lines.append("## Primitive types")
    lines.append("")
    lines.append(
        "Persian digits and ASCII digits are both accepted in the numeric types, so the\n"
        "Persian column lists both spellings."
    )
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], type_rows))
    lines.append("")
    lines.append("## Built-in types")
    lines.append("")
    lines.append(table(["Concept", "English", "Persian"], intr_rows))
    lines.append("")
    lines.append("## Built-in methods")
    lines.append("")
    lines.append(
        "The English column is the canonical spelling in the compiler. A PascalCase\n"
        "front door for these names is described in\n"
        "[design/naming-standard.md](design/naming-standard.md). These methods are on\n"
        "`Vector`, `HashMap`, `str` and `File` values."
    )
    lines.append("")
    lines.append(table(["English", "Persian"], meth_rows))
    lines.append("")
    lines.append("## Names in the standard library")
    lines.append("")
    lines.append(
        "Every public name in `std/` carries both spellings on the line above it\n"
        "(`@en \"Name\"` and `@fa \"نام\"`). `salam translate` converts a file between the\n"
        "two languages using those names, and `tools/bash/check-fa-names.sh` checks them.\n"
        "Persian multi-word names use spaces, English names are one word."
    )
    lines.append("")
    return "\n".join(lines)


def main():
    text = build()
    if "--check" in sys.argv:
        cur = OUT.read_text(encoding="utf8") if OUT.exists() else ""
        if cur != text:
            sys.exit("glossary: %s is out of date; run tools/bash/gen-glossary.py" % OUT)
        return
    OUT.write_text(text, encoding="utf8")


main()
