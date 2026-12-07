---
title: match and switch
part: Control flow
summary: Choosing between cases with match and switch: values, strings, enums, data and guards, struct patterns, fallthrough and switch inside loops
seo_title: match and switch in Salam | Lesson 8 of the Salam course
description: Choosing between cases in Salam: the match expression and statement, matching strings and enums, patterns that pull out data, guards with if, struct patterns, and the switch statement with ranges, comparison labels, fallthrough, break, break 2 and continue.
keywords:
lead: When a value has several possible cases, reach for match or switch instead of a chain of ifs. match compares a value against patterns and checks that you have covered every case; switch is a statement in the style of C, with ranges, comparisons and fallthrough.
---

## match {#match}

`match` is an expression: it compares a value against the cases and gives back the result of the branch that matched. Each branch is a pattern, a colon, the result and `end`. Several cases can share one branch by separating them with commas, and `else` catches everything left over.

{{example.match-values}}

When match gives back a value, every branch has to produce one, all of the same type.

## match as a statement {#statement}

match can also stand on its own as a statement. A branch may then hold several lines, closed by its `end`. The subject does not have to be a number: strings work too, and are compared by their contents. The example plays back a list of commands, the way a small command-line tool or chat bot would.

{{example.match-command}}

Unlike a switch, a match branch never falls into the next one; exactly one branch runs. The patterns for a number or a string are exact values. Ranges such as `1 to 9` and comparisons such as `< 0` are not match patterns: for those use `switch`, shown below.

## Matching an enum {#enum}

Over an enum, the patterns are the names of its cases. The bare name `Spring` is enough, and the full `Season.Spring` works too. match checks that no case has been left out:

{{example.match}}

Delete the `Winter` branch and the program no longer compiles, and the error names the missing case. So when you add a case to an enum later, the compiler shows you every match that has to learn about it. An `else` branch turns that check off, so leave it out when you can list every case.

## Pulling out data, and guards {#data}

When enum cases carry data, a pattern can take that data apart: `Cash(a)` binds the amount to `a`, and `_` skips a value you do not need. `Card c` binds the whole case, so its fields are reached as `c.amount`. A branch can also add a guard: `if` and a condition after the pattern. The guard can use the names the pattern bound, and if it is false, matching goes on to the next branch.

{{example.match-data}}

A guarded branch does not count as covering its case, which is why `Cash(a)` appears a second time without a guard. Enums with data are introduced in the [enums lesson](/learn/enums/).

## Struct patterns {#struct-patterns}

match can test a struct against its fields. `x = 0` means the field has to equal zero, and a bare name such as `y` binds the field's value to a variable of that name. Because patterns carry conditions, a final `else` is required.

{{example.match-struct}}

## Tuple patterns {#tuple-patterns}

A pattern may be a tuple. Match on `(x, y)` and write the arms as `(0, 0)`, `(0, _)` or `(_, 0)`: each position holds a value to compare, a name to bind, or `_` for a part you do not care about. Patterns nest, so a tuple can hold an enum case with its own data, and `P { x = 1 }` matches a struct by one field.

{{example.match-tuple}}

## switch {#switch}

`switch` is a statement for choosing between cases. A case label can be one value, several values separated by commas, or a range such as `1 to 3`. A case that can reach the next one must end with `break` (or `ret`, `continue`, `throw`), or with `fallthrough` when running on into the next case is what you want. Leaving all of them out is error E339, so a forgotten `break` cannot slip by.

{{example.switch}}

A switch label may begin with a comparison operator, such as `>= 90`. `switch true` takes the place of a chain of ifs: every label is a condition, and the first one that holds runs.

{{example.switch-true}}

## Falling through on purpose {#fallthrough}

Running on into the next case is handy when each case adds to the ones below it, and you ask for it by writing `fallthrough` alone on the last line of the case. In this subscription plan, Premium has everything Standard has and more, and Standard has everything Basic has. Ordering the cases from the richest down and ending each one but the last with `fallthrough` lists each plan's features with no repetition.

{{example.switch-fallthrough}}

A switch on an enum must cover every case or have an `else`; otherwise it is error E103, just as with match. A switch on anything else that finds no matching label simply does nothing.

## switch inside a loop {#switch-loop}

Inside a switch, `break` leaves the switch only, not the loop around it. To leave the loop as well, write `break 2`. `continue` is not caught by the switch: it goes straight to the next turn of the loop. The example averages sensor readings, skips the value that means "offline" and stops at the end marker.

{{example.switch-loop}}

## match or switch? {#choose}

| Situation                                                    | Use                                              |
| ------------------------------------------------------------ | ------------------------------------------------ |
| You need a value back                                        | `match`                                          |
| Enum cases carry data, or you need guards or struct patterns | `match`                                          |
| Ranges such as `10 to 19`, or labels such as `>= 90`         | `switch`                                         |
| One case should continue into the next                       | `switch` with `fallthrough`                      |
| Several statements per case, on a plain enum or value        | either; both check that an enum is fully covered |
| A handful of unrelated conditions                            | `switch true`, or plain `if` and `else`          |

## Things to remember {#rules}

- A match branch never falls through; a switch case runs on only when it ends with `fallthrough`, and a case that reaches the next one without it is error E339.
- Enum patterns are case names, bare (`Spring`) or with the enum in front (`Season.Spring`).
- A match on an enum must cover every case, and so must a switch on an enum (E103), unless there is an `else`.
- A guarded branch, or a struct pattern with a test, does not cover its case on its own.
- `break` in a switch leaves the switch; `break 2` also leaves the loop around it.
- In a switch, `else` must be the last label.
