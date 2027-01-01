# Salam language reference

This document is the reference grammar of Salam as the current compiler accepts it. It covers the lexical structure, declarations, statements, expressions, types and operator precedence, in English and in Persian source. It was written from `compiler/lexer`, `compiler/parser` and `compiler/langpack.salam`, and every example program at the end was run through `salam check`. The `page:` and `component` UI language and the layout schema are not covered here (see `docs/LAYOUT_SCHEMA.md` and `docs/LAYOUT_ELEMENTS.md`).

Where the parser accepts something that the language later rejects (for example in the semantic checks), the grammar describes what the parser accepts and the text says what the checks add. Behaviour that is likely to surprise a reader is listed again in the section "Known quirks".

## 1. Notation

The grammar uses EBNF in the W3C style.

| Form        | Meaning                       |
| ----------- | ----------------------------- |
| `A ::= B`   | A is defined as B             |
| `"text"`    | the exact characters          |
| `A B`       | A followed by B               |
| `A \| B`    | A or B                        |
| `[ A ]`     | A is optional                 |
| `{ A }`     | A repeated zero or more times |
| `( A )`     | grouping                      |
| `(* ... *)` | comment                       |

Two special terminals appear in the syntax rules. `TERM` is a statement terminator: a line break that the lexer turned into a terminator (see 2.2). `NL*` means any number of terminators, which the parser skips between items. Keywords are written by their English spelling in capital letters, for example `FUNC`. The Persian spelling of each keyword is in table 2.5.

## 2. Lexical structure

### 2.1 Source text

A source file is UTF-8. A leading byte order mark is accepted. A NUL byte or invalid UTF-8 is error E261. Bidirectional control characters in code are an error. Tabs, spaces and carriage returns separate tokens and are otherwise ignored.

The language of a file is detected from its keywords. `--lang=fa` forces Persian. A file can state it in one of its first 8 lines with `// lang: en` or `// زبان: فارسی`. The two languages are never mixed inside one file: an English keyword in a Persian file, or the other way round, is an error.

### 2.2 Statement terminators and line continuation

Salam has no semicolons. A `;` is an error ("Salam statements end at a newline"). At the end of a line the lexer emits a `TERM` token unless one of the following holds.

- The line ends inside an open `(`, `[` or `{` group.
- The line is empty or the previous token already was a terminator.
- The last token of the line is one that needs something after it: `+ - / % ** == != < > <= >= and or not = += -= *= /= %= **= &= |= ^= <<= >>= | ^ , . : as ( [ {`, or a `*`, `&`, `<<`, `>>` that is written with a space before it and is not the end of a type.

So a long expression continues on the next line when the line ends with an operator or a comma, or when it sits inside brackets. A line that starts with an operator does not continue the previous line.

A block may be written on one line: `if x > 0: println "positive" end`.

### 2.3 Comments

```
LineComment  ::= "//" { any character except line feed }
BlockComment ::= "/*" { any character | BlockComment } "*/"
```

Block comments nest.

### 2.4 Identifiers

```
Ident      ::= IdentStart { IdentStart | Digit }
IdentStart ::= "A".."Z" | "a".."z" | "_" | (* any byte of 128 or more, so any non ASCII letter *)
Digit      ::= "0".."9" | Persian digit | Arabic-Indic digit
```

In English files a name is one word and several words are joined with `_` (a space in an English name is error E234). In Persian files a name may contain spaces and ZWNJ (U+200C); a space and a ZWNJ are the same inside a name, and Arabic `ي` and `ك` equal Persian `ی` and `ک`. A reserved word cannot be a name. A name that starts with `_` marks a value as deliberately unused. The standard library names its functions and methods in PascalCase, and a call that writes one in the old snake_case spelling (`parse_header` for `ParseHeader`) is error E349; `--spelling=warn` makes it the warning W175 and `--spelling=off` silences it. The methods built into `str`, arrays and slices (`len`, `to_int` and the rest) only ever warn (W175) when written in snake_case.

### 2.5 Keywords

English and Persian files have one spelling per keyword. The mapping comes from `compiler/langpack.salam`.

| English     | Persian      | English      | Persian        | English      | Persian   |
| ----------- | ------------ | ------------ | -------------- | ------------ | --------- |
| `func`      | `تابع`       | `ret`        | `برگشت`        | `if`         | `اگر`     |
| `else`      | `وگرنه`      | `until`      | `تا`           | `on`         | `بر`      |
| `mut`       | `ناپایا`     | `const`      | `پایا`         | `type`       | `گونه`    |
| `struct`    | `ساختار`     | `enum`       | `جداشمار`      | `end`        | `پایان`   |
| `import`    | `واردسازی`   | `as`         | `برگردان`      | `true`       | `درست`    |
| `false`     | `نادرست`     | `null`       | `پوچ`          | `this`       | `این`     |
| `break`     | `بشکن`       | `continue`   | `گذر`          | `page`       | `صفحه`    |
| `package`   | `بسته`       | `print`      | `چاپ`          | `println`    | `سرچاپ`   |
| `printerr`  | `نادرست‌چاپ` | `printerrln` | `نادرست‌سرچاپ` | `input`      | `ورودی`   |
| `defer`     | `دیرکن`      | `extern`     | `درون‌داد`     | `interface`  | `میانجی`  |
| `pub`       | `همگانی`     | `inline`     | `درخط`         | `noinline`   | `نادرخط`  |
| `pure`      | `ناب`        | `noret`      | `نابرگشت`      | `deprecated` | `بی‌کاره` |
| `component` | `بخش`        | `repeat`     | `تکرار`        | `impl`       | `کاربست`  |
| `to`        | `تا`         | `by`         | `هر`           | `each`       | `هر`      |
| `in`        | `در`         | `match`      | `همخوان`       | `switch`     | `ترابرد`  |
| `include`   | `فراخوانی`   | `export`     | `برون‌داد`     | `and`        | `و`       |
| `or`        | `یا`         | `not`        | `وارونه`       | `try`        | `تلاش`    |
| `catch`     | `گرفتن خطا`  | `throw`      | `پرتاب خطا`    |              |           |

Notes.

- `until` and `to` are both `تا` in Persian, and `by` and `each` are both `هر`. The parser tells them apart by position: `to` and `by` only appear in the header of `repeat`.
- `catch` and `throw` are two words in Persian (`گرفتن خطا`, `پرتاب خطا`); the lexer joins them.
- The entry function is `main` in English and `ریشه` in Persian.
- Some words are keywords only in a given position and are ordinary names elsewhere: `dyn` (`dynamic`) in a type, `go` (`برو`) at the start of a statement, and `spawn`.
- The comparison words `eq neq lt gt lte gte` are reserved in English files and are errors there. In Persian files they are the operators `برابر نابرابر کوچکتر بزرگتر کوچکتربرابر بزرگتربرابر` (see 7.2).
- Reserved words that other languages use as names (`in`, `to`, `by`, `on`, `type`, `each`, `repeat`, `until`, `match`, `switch`) cannot be names.

### 2.6 Literals

```
IntLit     ::= DecInt | "0x" HexDigits | "0b" BinDigits | "0o" OctDigits
DecInt     ::= Digit { Digit | "_" Digit }        (* a single "_" between digits *)
FloatLit   ::= DecInt "." DecInt [ Exponent ] | DecInt Exponent
Exponent   ::= ("e" | "E") [ "+" | "-" ] DecInt
BoolLit    ::= TRUE | FALSE
NullLit    ::= NULL
CharLit    ::= "'" ( byte | Escape ) "'" | "u'" ( unicode char | Escape ) "'"
StringLit  ::= '"' { char | Escape } '"'
             | "«" { char | Escape } "»"          (* Persian files only *)
             | '"""' { any } '"""'                (* text block, may span lines *)
             | "`" { any except "`" } "`"         (* raw string, no escapes *)
Escape     ::= "\n" | "\t" | "\r" | "\0" | "\a" | "\b" | "\f" | "\v"
             | "\\" | "\'" | '\"' | "\e" | "\x" Hex Hex | "\u" Hex{4} | "\U" Hex{8}
             | "\u{" Hex{1,6} "}"                (* char literals: up to 7F *)
Interp     ::= "${{" Expr "}}"                    (* inside "..." and "«...»" strings *)
```

- An integer literal has type `i32` when it fits, and `i64` when it does not (`3000000000` is an `i64`). Other widths are chosen with `as`, or by the expected type: a literal or constant expression that fits is typed from a parameter, a struct field, an array element, an assignment target or a declared return type (`P { a = 7 }` with a `u8` field, a lambda whose `func() i64` return type is expected). A variable is never narrowed silently. A numeric literal with no digit after its base prefix, an invalid digit, or a trailing or doubled `_` is an error.
- Persian and Arabic-Indic digits are accepted in numbers and may be mixed with ASCII digits. The decimal point is always `.`.
- A `"` string stops at the end of the line. Strings are byte strings: `len` counts bytes. A `"..."` or `«...»` string may hold `${{ expr }}` holes (section 7.4); the other literal forms do not.
- An unknown escape is error E260. `\x` needs 2 hex digits, `\u` 4 and `\U` 8, and surrogates and values above 10FFFF are rejected. `\e` is the ESC byte (27). `\u{...}` takes 1 to 6 hex digits and a closing brace and is valid in strings, and in char literals when the value is at most 7F.
- A `CharLit` holds one byte. A Unicode character is written `u'ب'`.
- Numbers may carry a unit suffix or a `%` and `#rrggbb` colours exist, but those belong to the `page:` language.

### 2.7 Operators and punctuation

```
+  -  *  /  %  **          arithmetic (** is power)
== != < > <= >=            comparison (Persian files write words instead)
and or not                 logical (Persian: و یا وارونه)
&  |  ^  ~  <<  >>         bitwise
=  +=  -=  *=  /=  %=  **=  &=  |=  ^=  <<=  >>=
++ --                      increment and decrement
:=  :  ,  .  ...  (  )  [  ]  {  }  &  @
```

The Persian comma `،` is the same token as `,`. `**` is lexed as two `*` tokens that the parser pairs when they touch, so that `T**` in a type is a pointer to a pointer. `&&`, `||`, `!`, `^^` and `***` are errors that name the word to write instead.

## 3. Program structure

```
Program    ::= NL* [ Metas Package ] { TopItem }
Package    ::= PACKAGE Name TERM
TopItem    ::= Metas ( Import | Include | Extern | Export | TopDecl ) | TopIf
Import     ::= IMPORT DottedName TERM                     (* import encoding.json *)
Include    ::= INCLUDE { [ Ident ] String } TERM          (* include util "util.salam" *)
TopDecl    ::= { FnMod } ( TypeAlias | ConstDecl | EnumDecl | StructDecl
                         | InterfaceDecl | ImplDecl | FuncDecl | GlobalDecl )
GlobalDecl ::= [ MUT ] Name ":=" Expr TERM
Metas      ::= { "@" Ident { String } TERM }              (* annotations such as @fa *)
```

A grouped `import (...)` is an error: write one `import` per line. `import` loads a library by name; `include` loads a file by path.

File order is enforced by the checks, not by the parser.

1. `package`, then `import`, then `include`.
2. Global variables and constants (E084, E085).
3. `type`, `struct`, `enum`, `interface`, `impl`, all before the first function (E087).
4. Private functions, then `pub` functions; once a `pub` function appears, only `pub` functions may follow (E088). The entry function `main` is exempt.

Unused variables, parameters, imports and functions are errors (E059, E066, E082). A function body must not be empty (E061).

## 4. Declarations

```
FnMod        ::= PUB | INLINE | NOINLINE | PURE | NORET | DEPRECATED

FuncDecl     ::= FUNC FuncName [ TypeParams ] [ "(" [ Params ] ")" ]
                 [ ":" Type ] [ Throws ] Block
FuncName     ::= Name | OperatorName                       (* func +(other: T): T: ... *)
Params       ::= Param { "," Param }
Param        ::= Name [ "&" ] [ ":" Type ] [ "=" Expr ]
Throws       ::= THROW                                      (* func f(): T throw: ... *)
TypeParams   ::= "<" TypeParam { "," TypeParam } ">"
TypeParam    ::= Name [ ":" Name { "+" Name } ]

ConstDecl    ::= CONST Name ":=" Expr TERM
TypeAlias    ::= TYPE Name "=" Type TERM
               | TYPE Name ":" Type TERM { Setting | FuncDecl } END   (* distinct type *)
Setting      ::= Name "=" Expr { "," Expr } TERM            (* length = 1 to 80, see below *)

EnumDecl     ::= ENUM Name [ TypeParams ] ":" NL*
                 { Metas EnumMember ( "," | TERM ) } { Metas { FnMod } FuncDecl } END
EnumMember   ::= Name [ "(" Field { "," Field } ")" ] [ "=" Expr ]
Field        ::= Name ":" Type

StructDecl   ::= STRUCT Name [ TypeParams ] ":" NL* { StructMember } END
StructMember ::= Metas { FnMod } ( FieldDecl | FuncDecl | StaticMember | EmbedField )
FieldDecl    ::= Name ":" Type [ "=" Expr ] TERM
StaticMember ::= CONST Name ":=" Expr TERM | "static" FuncDecl

InterfaceDecl ::= INTERFACE Name [ TypeParams ] ":" NL* { InterfaceItem } END
InterfaceItem ::= [ MUT ] FUNC Name "(" [ Params ] ")" [ ":" Type ] TERM
                | USE Name TERM

ImplDecl     ::= IMPL DottedName ON Type ":" NL* { FuncDecl } END
```

Notes.

- A distinct type with settings (`length`, `range`, `format`, `pattern`, `values`, `message`) or a `func check() throw` is a validated type: `as` to it checks the value and is written with `try`, and `Validate(v)` checks a whole value. `as` from one struct to another copies the fields with the same name. See [design/VALIDATED_TYPES.md](design/VALIDATED_TYPES.md).
- A typed declaration of a variable (`x: int = 1`) was removed. `name: Type = value` exists only for struct fields and parameters (a parameter has no `=` value in a declaration that is a method of an interface).
- A parameter without a type makes a top-level function generic (each such parameter gets its own type parameter). Methods and interface parameters must be typed.
- `&` after a parameter name marks it a reference parameter: `func bump(c &: Counter)`.
- A type parameter bound is an interface name or one of the built-in constraints `Ordered`, `Numeric`, `Equatable` and `Hashable` (Persian `مرتب`, `عددی`, `برابرپذیر`, `هش‌پذیر`). `Ordered` accepts numbers, `str` and `char`; `Numeric` numbers; `Equatable` numbers, `str`, `char`, `bool` and enums; `Hashable` integers, `str`, `char`, `bool` and enums. A type that does not satisfy one is E002.
- A `const` name is one word. A top-level `const` must be computable at compile time (E167).
- The body of a generic function or method is checked at the declaration for calls on a parameter whose type is a type parameter, or on the element of a `Vector<T>` parameter: a method missing from the bound is E017, a method called on a parameter with no bound is E341 (an unbounded type parameter has no methods; declare an interface and bound it). Everything else in the body is checked when an instance is made.
- A function with no `":" Type` has no result. `main` returns the exit code, `0` when it has no `ret`.
- A `dyn I` value carries a type id in its vtable. `match a:` with arms `Dog d:` (a concrete struct that implements `I` and a name for its copy) and an optional `else:` selects by the concrete type; the form is a statement, arms take no `if` guard. `a as Dog` is the checked cast: it yields the `Dog` or stops the program with a message. Targets must be structs; E077 reports a malformed type-pattern match and E002 a target that does not implement the interface.
- An interface may have type parameters (`interface Container<T>`). `dyn Container<int>` and a bound `<C: Container<int>>` instantiate it; `impl Container<int> on X`, `use Container<int>` and default methods in a generic interface are not supported.
- A method of a generic struct may have its own type parameters (`func Map<U>(f: func (T) U): Vector<U>`). They are inferred from the call's arguments; one specialization is compiled per distinct set of arguments.
- An error found while checking a generic instance carries a note `instantiated from file:line` naming the call that created it.
- A struct field and a method need `pub` to be used from another package. `this` is the receiver. A method that changes `this` is written `mut func`.
- An enum whose members have `(...)` data is an enum with payloads and is matched with `match`. A plain enum member may have an explicit integer value.
- An enum may declare methods after its members (`pub func Flip(): Dir: ... end`). They are the same as an `impl` block for the enum, so `this` is the value, `mut func` is not allowed, and an enum with type parameters takes its methods in an `impl` block.
- A `struct` may contain `rule` members; they are checked by the semantic pass only.

## 5. Types

```
Type        ::= FuncType | TupleType | DynType | NamedType
NamedType   ::= DottedName [ "<" Type { "," Type } ">" ] { Suffix }
Suffix      ::= "*" | "[" [ Expr ] "]"                 (* pointer, array, slice *)
FuncType    ::= [ EXTERN ] FUNC "(" [ Type { "," Type } ")" [ Type ] [ THROW ]
TupleType   ::= "(" Type "," Type { "," Type } ")" { Suffix }   (* 2 to 8 elements *)
DynType     ::= "dyn" DottedName { Suffix }
```

- Primitive type names: `bool char str uchar i8 i16 i32 i64 i128 u8 u16 u32 u64 u128 usize f32 f64` plus the aliases `int` (`i32`), `uint`, `float` (`f64`) and `size`. Persian names: `منطقی نویسه رشته صحیح۸ صحیح۱۶ صحیح۳۲ صحیح صحیح۶۴ صحیح۱۲۸ طبیعی۸ طبیعی۱۶ طبیعی۳۲ طبیعی طبیعی۶۴ طبیعی۱۲۸ اندازه اعشار۳۲ اعشار اعشار۶۴`.
- `T[]` is a slice, `T[N]` an array, `T*` a pointer, `T**` a pointer to a pointer.
- In a cast, a star before a number, or one after a number type written with a space before it and a value after it on the same line, is a product: `n as f64 * rate` is `(n as f64) * rate`, as `n as f64 ** 2` is a power. Written against the type, as in `p as u8*`, the star makes a pointer.
- A generic function with explicit type arguments is a value: `f := id<int>` has type `func (int) int` and can be called, passed, stored in a struct or a `Vector`. A bare generic name is E073, and a function with a reference parameter or an inferred return type cannot be used this way.
- Containers are generic library types: `Vector<T>`, `HashMap<K, V>` (Persian `وکتور`, `نگاشت`). An empty one is written with a struct literal and a cast: `Vector {} as Vector<int>`. A generic struct literal takes its type arguments from the field values (`Box { v = 3 }` is a `Box<i32>`), or they are written after the name (`Box<i64> { v = 3 }`, the same as `Box { v = 3 } as Box<i64>`).
- Tuples are values: `(i32, str)`. Fields are `t.0`, `t.1`. `a, (b, c) := t` destructures nested tuples; `P { x, y } := p` takes named fields out of a struct.
- A range `a to b` is a value of the generic struct `Range<T>` (fields `lo`, `hi`, method `Contains`); it includes both ends and counts down when `b < a`. `each i in r` walks it.
- A function type is `func (int, int) bool`. Lambdas have such a type. Where a function type is expected (an argument, an assignment, a typed declaration, a `ret` or a struct field), the name of a function with one signature is a value of that type; a generic, variadic, throwing or `server` function, or one with a reference parameter, needs a lambda. Elsewhere the name of a function is its address.

## 6. Statements

```
Block       ::= ":" NL* { Statement } END
Statement   ::= PrintStmt | VarDecl | ConstDecl | IfStmt | UntilStmt | RepeatStmt
              | EachStmt | MatchStmt | SwitchStmt | ReturnStmt | DeferStmt
              | ThrowStmt | TryBlock | BreakStmt | ContinueStmt | GoStmt
              | Destructure | ExprStmt

PrintStmt   ::= ( PRINT | PRINTLN | PRINTERR | PRINTERRLN ) Expr { "," Expr } TERM
VarDecl     ::= [ MUT ] Name ":=" Expr TERM
Destructure ::= DTarget { "," DTarget } ":=" Expr TERM          (* tuple *)
              | [ DottedName ] "{" FieldTake { "," FieldTake } "}" ":=" Expr TERM   (* struct *)
              | Target { "," Target } "=" Expr { "," Expr } TERM
DTarget     ::= [ MUT ] Name | "(" DTarget "," DTarget { "," DTarget } ")" | "{" FieldTake { "," FieldTake } "}"
FieldTake   ::= [ MUT ] Name | Name "=" DTarget
              | Target { "," Target } "=" Expr { "," Expr } TERM
IfStmt      ::= IF Expr Block-body { ELSE Expr Block-body } [ ELSE Block-body ] END
UntilStmt   ::= UNTIL Expr Block                           (* a while loop *)
RepeatStmt  ::= REPEAT Expr [ TO Expr [ BY Expr ] ] [ IN Name ] Block
EachStmt    ::= EACH [ Name "," ] Name IN Expr Block
MatchStmt   ::= MATCH Expr ":" NL* { MatchArm } END
MatchArm    ::= ( Pattern { "," Pattern } [ IF Expr ] | ELSE ) Block
SwitchStmt  ::= SWITCH Expr ":" NL* { Case } END
Case        ::= ( CaseItem { "," CaseItem } | ELSE ) Block
CaseItem    ::= [ RelOp ] Expr [ TO Expr ]
ReturnStmt  ::= RET [ Expr { "," Expr } ] TERM
DeferStmt   ::= DEFER Statement
ThrowStmt   ::= THROW Expr TERM
TryBlock    ::= TRY ":" NL* { Statement } CATCH [ Name ] ":" NL* { Statement } END
BreakStmt   ::= BREAK [ IntLit ] TERM
ContinueStmt ::= CONTINUE TERM
GoStmt      ::= "go" Call TERM
ExprStmt    ::= Expr TERM
Pattern     ::= Literal | Name | DottedName [ "(" Pattern { "," Pattern } ")" ]
              | DottedName "{" Name { "," Name } "}" | "(" Pattern { "," Pattern } ")"   (* tuples nest *)
RelOp       ::= ">" | ">=" | "<" | "<=" | "==" | "!="
```

Where `Block-body` in `IfStmt` is `":" NL* { Statement }`: an `if` chain has a single `end` for all its arms.

Notes.

- `print`, `println`, `printerr` and `printerrln` are statements: no parentheses around the argument list, and at least one argument (`println ""` prints an empty line). Arguments are separated by commas and joined with a space.
- `input "prompt"` is an expression that may only be the value of a declaration or an assignment (E296).
- `until C:` repeats while `C` is true. There is no `while` keyword.
- `else cond:` is else if; `else if cond:` is an error (E424) with a fix-it that removes the `if`. `elif` is an error that suggests `else`. The whole chain has one `end`.
- `repeat n:` runs `n` times. `repeat n in i:` counts `i` from 0 to `n-1`. `repeat a to b in i:` counts from `a` to `b` inclusive and counts down when `a` is larger. `by` gives a positive step. `each v in xs`, `each i, v in xs` (index and value, or key and value for a map).
- A `switch` arm must end with `break`, `ret`, `continue` or `throw`, or with `fallthrough` alone on its last line, which runs on into the next arm. An arm that can reach the next arm without one of these (including an empty arm that only stacks labels, which is written `1, 2:`) is error E339; `salam check --fix` adds `fallthrough`, which keeps the behaviour. `--lint=no-fallthrough` is accepted and does nothing. Each label has its own `end`, `else` is last. `break N` leaves `N` enclosing loops and switches. `match` has no fallthrough and its arms are expressions.
- A `match` can be used as an expression (`s := match d: ... end`); the value of an arm is its last expression.
- A `match` on an enum or a `Variant` must cover every case or end with `else` (E079, E080). A `match` on an integer, `char` or `str` without `else` is error E342, because a value that matches no arm aborts the program at runtime; the fix-it adds `else: end` to a statement `match` and `salam check --fix` applies it.
- `try:`/`catch e:` handles a thrown error; `try f()` as an expression propagates it inside a function declared with `throw`.
- A statement that has no effect (E110) and an unused value are errors.
- `x = x + 1` and the other self-updates are error E162: write `x++` or `x += n`. `0 - x` is E304: write `-x`.

## 7. Expressions

### 7.1 Grammar

```
Expr        ::= Assignment
Assignment  ::= Unary-or-binary [ AssignOp Expr ]        (* right associative *)
AssignOp    ::= "=" | "+=" | "-=" | "*=" | "/=" | "%=" | "**=" | "&=" | "|=" | "^=" | "<<=" | ">>="
Binary      ::= Expr BinOp Expr
Cast        ::= Expr AS Type
Unary       ::= ( "-" | NOT | "~" ) Expr | ( "++" | "--" ) Expr | TRY Expr [ CATCH Expr ]
Postfix     ::= Expr ( "++" | "--" | [ TypeArgs ] "(" [ Args ] ")" | "[" Index "]" | "." Member )
TypeArgs    ::= "<" Type { "," Type } ">"                (* map<int, str>(v, f); the "<" touches the name *)
Args        ::= Arg { "," Arg }
Arg         ::= Expr | Name "=" Expr                     (* named arguments follow the positional ones *)
Index       ::= Expr | [ Expr ] ":" [ Expr ]             (* a[i], a[lo:hi], a[:hi], a[lo:] *)
RangeExpr   ::= Expr TO Expr                              (* lowest binary level; not inside repeat or switch labels *)
Member      ::= Name | IntLit                            (* tuple field t.0 *)
Primary     ::= Literal | Name | THIS | "(" Expr ")" | "(" Expr "," Expr { "," Expr } ")"
              | ArrayLit | StructLit | Lambda | MatchExpr | IfExpr | "&" Name | InputExpr
IfExpr      ::= IF Expr ":" Expr { ELSE Expr ":" Expr } ELSE ":" Expr END
ArrayLit    ::= "[" [ Expr { "," Expr } ] "]"
StructLit   ::= TypeName [ "<" Type { "," Type } ">" ] "{" [ Name "=" Expr { "," Name "=" Expr } ] "}"
Lambda      ::= "(" [ LParam { "," LParam } ] ")" [ THROW ] ":" { Statement } END
LParam      ::= Name [ ":" Type ]                        (* the type may be left out only in a call argument whose parameter type is known *)
InputExpr   ::= INPUT Expr
```

- A struct literal needs the type name directly before `{` (`Point { x = 1 }`). In a condition of `if`, `until`, `each`, `match` and `switch`, a name followed by `{` is not a struct literal.
- A lambda has no `func` and no return type: `(x: i32): ret x * 2 end`. Its value is the `ret` expression. When every parameter type is left out (`(x): ret x * 2 end`) the lambda must be a call argument, and the callee's function-typed parameter supplies the types; for a generic callee the arguments before it decide, and its result type is inferred from the lambda. Lambdas capture the variables around them by value. A lambda may carry the `throw` marker after its parameters, `(n: i32) throw: ... end`, and then may use `throw` and `try`; its type is `func (i32) i32 throw`. A lambda without the marker is accepted where a throwing function type is expected; the reverse is E012.
- A lambda has no `func` and no return type: `(x: i32): ret x * 2 end`. Its value is the `ret` expression. When every parameter type is left out (`(x): ret x * 2 end`) the lambda must be a call argument, and the callee's function-typed parameter supplies the types; for a generic callee the arguments before it decide, and its result type is inferred from the lambda. Lambdas capture the variables around them by value. A lambda that assigns a captured `mut` local and never reads it is error E339 (the write is lost); one that also reads it, or whose variable is used outside, gets warning W330. A lambda that grows a captured Vector or HashMap (or a struct holding one) whose variable is used afterwards is error E377: growing may reallocate the storage that the outer variable still points at.
- A lambda has no `func` and no return type: `(x: i32): ret x * 2 end`. Its value is the `ret` expression. When every parameter type is left out (`(x): ret x * 2 end`) the lambda must be a call argument, and the callee's function-typed parameter supplies the types; for a generic callee the arguments before it decide, and its result type is inferred from the lambda. Lambdas capture the variables around them by value. A lambda that assigns a captured `mut` local and never reads it is error E348 (the write is lost); one that also reads it, or whose variable is used outside, gets warning W330. A lambda that grows a captured Vector or HashMap (or a struct holding one) whose variable is used afterwards is error E377: growing may reallocate the storage that the outer variable still points at.
- `&name` is the address of a function, for callbacks that take a raw pointer.
- `a[lo:hi]` on a `str` or a `Vector<T>` makes a new value (a copy; a `str` slice counts bytes, like `Substr`). On an array or a `T[]` it is a view. A bound outside `0..len`, or a start above the end, is E168 for literals and a runtime stop otherwise.
- `size(T)` is the size of a type and `len(x)` the length of a string, array or container (Persian `اندازه(...)`, `طول(...)`).
- A call may have a newline after `(`, after each `,` and before `)`.
- A named argument `name = value` fills the parameter of that name of a function or method declared with `func`, or of a lambda held in an immutable variable, or of a method called through an interface value; it may skip a parameter that has a literal default. Positional arguments come first. Errors E330 to E336 cover an unknown name, a repeated argument, too many positional arguments, a positional argument after a named one, an unsupported callee, a missing required parameter and a skipped default that is not a literal.
- An `if` expression has the value of the first branch whose condition is true; the final `else:` is required and every branch must have the same type (E021). It is the ternary `c ? a : b` written with words, may span several lines, and `else cond:` adds more branches.

### 7.2 Operator precedence and associativity

From the loosest to the tightest binding. This is the table `bp_of` in `compiler/parser/parser_expr.salam`.

| Level | Operators                                           | Associativity |
| ----- | --------------------------------------------------- | ------------- |
| 1     | `=  +=  -=  *=  /=  %=  **=  &=  \|=  ^=  <<=  >>=` | right         |
| 2     | `try` (prefix)                                      | prefix        |
| 3     | `or`                                                | left          |
| 4     | `and`                                               | left          |
| 5     | `==  !=`                                            | none          |
| 6     | `<  >  <=  >=`                                      | none          |
| 7     | `\|`                                                | left          |
| 8     | `^`                                                 | left          |
| 9     | `&`                                                 | left          |
| 10    | `<<  >>`                                            | left          |
| 11    | `+  -`                                              | left          |
| 12    | `*  /  %`                                           | left          |
| 13    | `as` (cast)                                         | left          |
| 14    | unary `-` `not` `~`                                 | prefix        |
| 15    | `**`                                                | right         |
| 16    | prefix and postfix `++  --`                         | n/a           |
| 17    | call `()`, index `[]`, member `.`                   | left          |

In Persian files the comparison operators are the words `برابر` (`==`), `نابرابر` (`!=`), `کوچکتر` (`<`), `بزرگتر` (`>`), `کوچکتربرابر` (`<=`) and `بزرگتربرابر` (`>=`); the symbols are errors there. `کوچکتر برابر` and `بزرگتر برابر` written with a space are accepted. The logical words are `و`, `یا` and `وارونه`.

Consequences, each checked against the compiler:

- `1 + 2 * 3 << 1` is `(1 + 6) << 1`, which is 14.
- `10 - 2 as i64` casts the `2` first (`as` binds tighter than `-` and `*`), and `-3 as u8` negates first, then casts.
- `2 ** 3 ** 2` is 512 and `-2 ** 2` is -4, because `**` binds tighter than unary minus and is right associative.
- `a < b == c` is `(a < b) == c`. Comparisons of one level do not chain: `a < b < c` and `a == b == c` are parse errors ("comparisons cannot be chained"); write `a < b and b < c`.
- `x & 1 == 0` is `(x & 1) == 0`: the bitwise operators bind tighter than comparison, as in Rust and Go.
- `not a == b` is `(not a) == b`: `not` binds tighter than comparison.
- `++` and `--` cannot sit next to another sign (`a ++ + b`, `- -x`); the parser says so and asks for parentheses. There is no unary `+`.

### 7.3 Typing rules that look like syntax

Operands of `and`, `or` and `not` must be `bool`, conditions must be `bool` (no truthy integers), and the bitwise operators need integer operands. Arithmetic on two numeric operands is computed in the wider type (an `f64` operand gives `f64`, else `f32`, else the larger integer width); integers of different signedness have no common type and need a cast. Promotion only widens: assignments, arguments and `ret` never narrow, so `y += 1.5` on an integer `y` is E002. Integer `/` truncates.

### 7.4 String interpolation

`"n=${{n}}"` is `("n=" + (n))`: the text between `${{` and `}}` is an expression, lexed and parsed like any other, and the string becomes a `+` chain, exactly like a ```text block hole.`$${{` is the literal characters `${{`. A hole must close on its own line and may not be empty. `"""`strings interpolate too; backtick raw strings and`u"..."` do not. Section 2.6 lists which literal forms interpolate.

## 8. Known quirks

These are how the compiler behaves today. They are listed here so nobody has to rediscover them. Some may change; check `CHANGELOG.md`.

1. `until` is the while loop: it runs while the condition is true. There is no `while`.
2. `else cond:` is else if; `else:` is the final branch. One `end` closes the whole chain.
3. A `switch` body that reaches the next label must say `fallthrough` (E339); otherwise it ends with `break`. Every label is closed by its own `end`. `match` has no fallthrough.
4. Bitwise `& | ^` bind tighter than comparisons (levels 7 to 9 against 5 and 6), so `x & mask == 0` means `(x & mask) == 0`. Parentheses are still welcome for readers.
5. Comparisons of one level are not associative: `a < b < c` is a parse error.
6. `not` binds tighter than comparison: `not a == b` is `(not a) == b`.
7. An integer literal is `i32` when it fits and `i64` otherwise; a wide API wants an explicit `as i64`, except where the expected type already says so (see the literal rules above).
8. Typed variable declarations (`x: int = 1`) do not exist; use `x := 1` or `x := 1 as i64`. Type annotations remain on parameters and struct fields.
9. `x = x + 1` and similar self-updates are error E162.
10. Unused variables, parameters, imports and functions are errors.
11. Strings are bytes. `len` counts bytes, and a `char` literal is one byte.
12. A block can start on the same line as its header (`if c: stmt end`), but a brace never opens a block.
13. In Persian files `تا` is both `until` and `to`, and `هر` is both `each` and `by`.
14. `print` and `println` take their arguments without parentheses; wrapping them is an error.
15. Lambdas capture by value and cannot declare a return type.
16. `println` of a plain enum value prints its member name (`Sat`); `x as int` prints the number. A value that matches no member (made with a cast) prints as its number. Enums with data print as `Circle(r = 3)`. An enum inside a struct or a Vector still prints as its number.
17. Warnings never fail a build: `salam check` and `salam run` exit 1 only for errors. `salam check --ownership=warn` shows the ownership problems as warnings (W142, W143, W144, W163, W344, W346) and still exits 0.
18. A runtime panic in a development build ends with the file and line of the failing source (`at main.salam:7`) for an array or Vector index, a division or remainder by zero, `Pop`, `Get`, `Set`, `Insert`, `RemoveAt` and `Ref` on a Vector, and a `match` with no matching arm. A `--release` build keeps the short messages.
19. In a development build a signed integer operation that overflows is a runtime error: `+`, `-`, `*`, unary `-`, `++`, `--`, the compound assignments, and `/` or `%` of the minimum value by -1 on `i8`, `i16`, `i32`, `i64` and `size` print `runtime error: signed integer overflow in addition at main.salam:4` (or subtraction, multiplication, negation, division, modulo) and exit with code 1. Unsigned arithmetic and explicit casts wrap. `math.WrappingAdd`, `WrappingSub` and `WrappingMul` wrap on purpose, `CheckedAdd`, `CheckedSub` and `CheckedMul` report the overflow, `SaturatingAdd`, `SaturatingSub` and `SaturatingMul` clamp. A `--release` build emits no checks and wraps. The JS backend stops with the same message without the file and line, and does not check `size`, which is a JavaScript number there.

## 9. Example programs

Each program below passes `salam check`.

### 9.1 Declarations

```salam fragment
package demo

import str
include util "util.salam"

const LIMIT := 10
mut counter := 0

type Meters = i64
type Id: i64
    pub func Raw(): i64:
        ret this as i64
    end
end

enum Color:
    Red, Green = 5, Blue
end

enum Shape:
    Circle(r: f64)
    Rect(w: f64, h: f64)
    Empty
end

interface Area:
    func Area(): f64
end

struct Point<T>:
    pub x: T
    pub y: T
    pub func Sum(): T:
        ret this.x + this.y
    end
end

impl Area on Rect2:
    func Area(): f64:
        ret this.w * this.h
    end
end

struct Rect2:
    pub w: f64 = 1.0
    pub h: f64 = 2.0
end

pub func twice(n: i32, k: i32 = 2): i32:
    ret n * k
end

pub func bump(c &: i32):
    c++
end

pub func Pair(): (i32, str):
    ret 1, "a"
end

func main:
    println str.FromInt(1 as i64), util.U(), LIMIT, counter
    ret 0
end
```

The program above needs a second file `util.salam` that declares `package util` and a `pub func U(): i32`.

### 9.2 Statements and expressions

```salam
enum Day:
    Mon, Tue, Wed
end

struct P:
    pub x: i32 = 0
    pub y: i32 = 0
end

func divmod(a: i32, b: i32): (i32, i32):
    ret a / b, a % b
end

func fails(n: i32): i32 throw:
    if n < 0:
        throw "negative"
    end
    ret n
end

func main:
    a := 1
    mut b := 2
    b += a
    b++
    p := P { x = 1, y = 2 }
    v := [1, 2, 3]
    w := v[0:2]
    q, r := divmod(7, 2)
    f := (x: i32): ret x * 2 end
    if a > 0: println "pos" end
    if a > 5:
        println "big"
    else a > 2:
        println "mid"
    else:
        println "small"
    end
    until b < 10:
        b++
        if b == 7: continue end
        if b == 9: break end
    end
    repeat 3:
        print "x"
    end
    repeat 4 in i:
        println i
    end
    repeat 1 to 10 by 3 in j:
        println j
    end
    each e in v:
        println e
    end
    each i, e in v:
        println i, e
    end
    d := Day.Tue
    s := match d:
        Day.Mon: "m" end
        Day.Tue, Day.Wed: "tw" end
    end
    switch a:
        1:
            println "one"
            break
        end
        2 to 4, 9:
            println "few"
            break
        end
        > 10:
            println "many"
            break
        end
        else:
            println "other"
        end
    end
    try:
        n := try fails(1)
        println n
    catch e:
        println e
    end
    defer println "bye"
    println s, w, q, r, f(2), p.x + p.y
    ret 0
end
```

### 9.3 Types, generics and dynamic dispatch

```salam
import mem

struct Box<T>:
    pub v: T
end

interface Shape:
    func Area(): f64
end

struct Sq:
    pub s: f64 = 2.0
    pub func Area(): f64:
        ret this.s * this.s
    end
end

func apply(f: func (i32) i32, n: i32): i32:
    ret f(n)
end

func total(xs: i32[]): i32:
    mut t := 0
    each x in xs:
        t += x
    end
    ret t
end

func area(s: dyn Shape): f64:
    ret s.Area()
end

func main:
    grid := [1, 2, 3, 4]
    println grid[0]
    m := HashMap {} as HashMap<str, i32>
    m.Put("a", 1)
    v := Vector {} as Vector<(i32, str)>
    v.Push((1, "x"))
    bx := Box { v = 3 } as Box<i32>
    pt := mem.Allocate(8 as u64) as i32*
    println total(grid), apply((x: i32): ret x + 1 end, 1), m.Get("a"), bx.v, area(Sq {}), pt[0]
    long := 1 +
        2 +
        3
    println long, 7 as f64 / 2.0, (1, 2).0
    mem.Free(pt as void*)
end
```

### 9.4 Persian source

```salam
// زبان: فارسی
پایا بیشینه := ۱۰

ساختار نقطه:
    همگانی ایکس: صحیح = ۰
    همگانی ایگرگ: صحیح = ۰
پایان

جداشمار رنگ: قرمز، سبز پایان

تابع دوبرابر(ن: صحیح): صحیح:
    برگشت ن * ۲
پایان

تابع ریشه:
    ناپایا ک := ۰
    ن := نقطه { ایکس = ۳، ایگرگ = ۴ }
    اگر ک بزرگتر ۱۰ و ک کوچکتر ۲۰:
        سرچاپ "بین"
    وگرنه ک برابر ۰:
        سرچاپ "صفر"
    پایان
    تا ک کوچکتر ۳:
        ک++
    پایان
    تکرار ۱ تا ۵ هر ۲ در ای:
        سرچاپ ای
    پایان
    هر ش، م در [۱، ۲]:
        سرچاپ ش، م
    پایان
    ر := رنگ.سبز
    متن := همخوان ر:
        رنگ.قرمز: "الف" پایان
        رنگ.سبز: "ب" پایان
    پایان
    سرچاپ متن، دوبرابر(ن.ایکس)، بیشینه، ن.ایگرگ
    ترابرد ک:
        ۳:
            بشکن
        پایان
    پایان
    برگشت ۰
پایان
```
