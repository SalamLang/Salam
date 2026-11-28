---
title: Structs
part: Data and types
summary: Related data together, methods and this, pub and private, printing, copying, static members and embedding
seo_title: Structs and methods in Salam | Lesson 14 of the Salam course
description: Structs in Salam: fields and default values, methods and this, pub and private fields, printing and to_str, mutating methods, static members and constructors, value copies and &amp;: parameters, and composition with use.
keywords: 
lead: A struct gathers several related pieces of data under one name, along with the functions, called methods, that work on them. It is how a Salam program describes the things it deals with: an account, an order, a point on a map.
---

## Declaring a struct {#define}

Every field has a name, a type and, optionally, a default value. A method is a `func` written inside the struct, and inside it `this` refers to the value the method was called on. Fields and methods are private by default; `pub` makes them reachable from outside the struct.

{{example.structs}}

## Creating and printing {#print}

A struct literal names the fields it sets: `Point { x = 3, y = 4 }`. Any field you leave out takes its default value. A field declared without a default has to be given every time, or the compiler stops with `E028: struct literal 'P' requires field 'x'`. A struct can be printed directly, with all of its fields:

{{example.struct-print}}

## Optional fields with T? {#optional}

A field with a default always has a value, so the code that reads it cannot tell "not given" from "given 0". For that, add `?` to the type: `timeout: int?`. Such a field may be left out of a literal and then holds nothing, unless it has its own default, as in `retries: int? = 3`. A plain value is wrapped for you, and `null` empties it again. Read it with `is_some()`, `is_none()`, `unwrap_or(fallback)` or `unwrap()`, or use the fields `present` and `value`.

{{example.struct-optional}}

`int?` is another way to write [`core.Option<int>`](/std/core/#option), and you need no import to use it. Parameters and return types can be optional too. For a local variable write `x := 5 as int?`, or `mut x: int?` and give it a value before reading it. Check `is_some()` before you use `value`: on an empty field it means nothing, and in an empty `str` option it is a null pointer that crashes when used. `unwrap_or` does the check for you.

## Fields that depend on each other {#conditional}

Sometimes a field is optional until another one is given: a user name is fine alone only if there is a password too. Write that as a `rule` inside the struct, and the compiler checks every struct literal against it:

{{example.struct-rules}}

`rule a needs b, c` means that a literal setting `a` must also set `b` and `c`. The other forms take a group: `allornone(a, b)`, `oneof(a, b)` for exactly one, `anyof(a, b)` for at least one, and `atmostone(a, b)`. Breaking a rule stops the build with `E159`.

A `needs` rule can also test a value: `rule use_key == true needs key_pem` applies only when `use_key` is true. The value on the right is a literal or a plain enum member. If the literal's value is not a constant, the compiler assumes it may match and asks for the field.

Otherwise a rule looks at what the literal writes, not at the values, so `user = ""` counts as given. It also checks only the literal: changing a field later is not checked. When a guarantee must always hold, use an [enum with data](/learn/enums/) or a constructor.

## Your own text with to\_str {#to-str}

The printed form shows every field, which is handy while you write a program but not always what a user should see. Give the struct a method `pub func to_str(): str` and `println` uses it instead. It is also used when the struct sits inside another struct, a Vector or an array.

{{example.struct-tostr}}

`Item` has no `to_str` of its own, so it is printed field by field, but its `price` field uses the one from `Money`. To get the text without printing it, call `to_str()` yourself, as the last line does.

## Public and private {#private}

A private field can only be read and written by the struct's own methods. Code outside that tries `acc.balance` gets `E017: field 'balance' is private in struct 'Account' (mark it 'pub')`. That is how a struct protects its rules: here nobody can make the balance negative, because the only way to change it is through `deposit` and `withdraw`, and both check the amount first.

{{example.struct-private}}

A good habit is to make fields private unless there is a reason to expose them, and to give the outside world methods that say what can be done (`deposit`) rather than how the data is stored (`balance`).

> [!NOTE]
> A method cannot have the same name as a field of its struct. That is why the method that returns the balance is called `current` and not `balance`.

## Mutating methods {#mut}

A method that changes the struct's fields is declared `mut func`. As soon as a struct has one, the compiler checks every method: a plain `func` that assigns to a field of `this` is an error (`E105: cannot modify 'this' in method 'reset': declare it 'mut func'`), and a `mut func` can only be called on a variable declared with `mut` (`E106`). So by reading a method's first line you know whether it can change the value.

{{example.struct-mut}}

## Static members and constructors {#static}

`static func` and `const` inside a struct belong to the type rather than to one value; call them through the struct's name. A static func has no `this`, but it can set private fields, which makes it the natural place for constructors. `Account.open` in the example above is one; here is another that builds a ready-made value:

{{example.struct-static}}

## Structs are values {#copy}

Assigning a struct copies it. After `goal := start` the two are separate values, and changing `goal` leaves `start` alone. Passing a struct to a function copies it too, so a function that should change the caller's struct takes it with `&:`. Two structs compare with `==` and `!=` field by field, with no code of your own.

{{example.struct-copy}}

`reset_copy` changed its own copy, which was thrown away when it returned. `reset` took a reference and changed the caller's `goal`. A `&:` parameter is also cheaper for a large struct, because nothing is copied. One exception to "a struct is a value": a Vector or a HashMap field is copied as a handle, so both copies share the same elements (see [sharing and copying](/learn/collections/#copy)).

## Composition with use {#embed}

`use` places one struct inside another and makes its public fields and methods reachable directly. That is composition instead of inheritance: a `Dog` is built from an `Animal` plus a breed.

{{example.struct-embed}}

The embedded struct is also a field of its own, named after its type. If the outer struct defines a method with the same name as an embedded one, its own method wins, and it can still call the embedded version through that field:

{{example.struct-embed-override}}

A literal can set embedded fields directly (`created = ...`), and printing shows the embedded struct as a nested value. `pub use` makes the embedded struct visible outside; a plain `use` keeps it private.

## Where to go next {#more}

- A struct can define operators such as `+` and `==` as methods; see [operator overloading](/learn/custom-types/#operators).
- `match` can take a struct apart by its fields; see [struct patterns](/learn/match/#struct-patterns).
- Generic structs such as `Box<T>` and interfaces that several structs share are in [generics and interfaces](/learn/generics/).

## Rules of thumb {#rules}

- Give fields sensible defaults, so a literal only names what differs.
- Keep fields private and expose methods; use `pub` fields for plain data with no rules to protect.
- Mark every method that changes the struct `mut func`, and declare the variable you call it on with `mut`.
- Put constructors in a `static func`, especially when the value needs checking or has private fields.
- Assignment and parameters copy a struct. Use `&:` when a function must change the caller's value.
