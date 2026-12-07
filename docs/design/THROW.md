# One keyword for failing functions (W234)

A function that can fail is marked with `throw` after its return type (or after
the parameters when there is none), and fails with the statement `throw`:

```salam
func parse port(text: str): int throw:
    if text == "":
        throw Error.New(ErrorKind.InvalidArgument, "empty port")
    end
    ret text.ToInt()
end
```

In Persian code both are `پرتاب خطا`:

```salam
تابع درگاه(متن: رشته): صحیح پرتاب خطا:
    اگر متن برابر "":
        پرتاب خطا "درگاه خالی است"
    پایان
    برگشت متن.به صحیح()
پایان
```

The signature form is accepted wherever it was accepted before: functions,
methods, interface methods and function types.

## Lambdas

A lambda marks itself the same way, after its parameters, and may use `throw`
and `try`:

```salam
half := (n: int) throw:
    if n % 2 != 0:
        throw "odd: " + n
    end
    ret n / 2
end
```

Its type is the function type with the marker, `func (int) int throw`, and a
call needs `try` or a `try:` block (E155). A lambda without the marker passes
where a throwing function type is expected, and takes the marker implicitly
there; a throwing lambda passed where a plain function type is expected is
E012. The return type is inferred from the first `ret` (or from the expected
function type); a `throw` that comes first is typed once the first `ret` is
seen. Lowering is the same enum rewrite as for functions, so every backend
supports it.

## The old spelling

`throws` (Persian `خطادار`) used to mark the signature. It is not a keyword
any more, so it can be used as a name. In a signature it is the error E237,
with a quick fix that writes `throw`:

```
error[E237]: 'throws' is no longer a keyword; write 'throw'
 --> a.salam:1:21
  |
1 | func f(x: int): int throws:
  |                     ^
  |
  = help: write 'throw' after the signature, for example 'func f(): int throw:'
  = fix: Write 'throw'
```

## History

1. Stage 1 (#3640, in 0.6.18): the parser accepted `throw` in a signature,
   `throws` warned with W234, and all examples, tests, docs and editor
   grammars moved to `throw`.
2. Stage 2: the CI seed moved to 0.6.18, the first release that reads `throw`
   in a signature. `std/` and the scripts the released compiler runs were
   converted, and the `throws` keyword was removed.
