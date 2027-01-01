---
title: Moving from Lua to O++
description: How to turn Lua programs into O++, what to watch for, and how compatible both are.
sidebar: { order: 2 }
---

Programs for Lua 5.5 run as they are. Rename the file, and then change it as you like:

```sh
mv main.lua main.opp
opp main.opp
```

For older programs there are [Lua 5.1 and LuaJIT modes](/docs/guides/lua-51/). They can't be combined with O++: such a program has to run on Lua 5.5 first.

## Shorter ways to say it

| Lua | O++ |
|---|---|
| `if x == nil then x = 5 end` | `x = x ?? 5`, or `x = 5` in the parameter list |
| `a and a.b and a.b.c` | `a?.b?.c` |
| `if f then f(x) end` | `f?.(x)` |
| `function(a, b) return a < b end` | <code>&#124;a, b&#124; -> a < b</code> |
| `n = n + 1` | `n += 1` |
| `goto continue` and `::continue::` | `continue` |
| `s:match("^%s*(.-)%s*$")` | `s:trim()` |
| `s:sub(1, #x) == x` | `s:starts_with(x)` |
| `select("#", ...)` loops over tables | `table.map`, `filter`, `reduce` |

## What to watch for

- **`or` isn't `??`.** They differ for `false`: `x or true` is always true, `x ?? true` keeps `false`. That is often a mistake that `??` repairs, but check it.
- **Leave `a and b or c` alone.** `a and b ?? c` is `false` if `a` is, not `c`.
- **`a and a.b` isn't quite `a?.b`.** If `a` is `false`, the first is `false` and the second an error.
- **Lists with holes:** `table.filter` and `reduce` stop at the first nil, and the result of `table.map` has a hole where the function returned nil. To leave values out, use `filter`.
- **`pairs` has no order**, so neither have `table.keys` and `values`. Sort them if it matters.
- **Several results:** `table.map` keeps only the first one of each call. `x -> f(x)` passes on all.
- **Extra arguments:** `table.map(t, tostring)` calls `tostring(value, key)`. Functions that use a second argument need `x -> f(x)`, such as `tonumber`, for which it is the base.

## What it saves

- **Programs** that handle settings, lists and text get clearly shorter. Four small examples went from 120 lines to 88 and print the same. They are in [`tests/opp/examples`](https://github.com/oplusplus/oplusplus/tree/main/tests/opp/examples).
- **Libraries** hardly change. In 14 of them, with 38,824 lines, a script replaced what it could within a line: 398 places, which made the text 0.3% shorter. 252 were `+=` and the like, 112 short functions, 29 `?.` and 5 `??`.
- **Their own tests** still passed afterwards but for one mistake of the kind described above: `file and file:read()` had become `file?.:read()`, and `file` could be `false`.

## How compatible it is

- **Syntax:** every valid Lua 5.5 program has the same meaning. 7,483 Lua files from public projects compile to exactly the same code in both.
- **Lua's own tests** pass in O++.
- **Real programs:** the tests of 16 Lua projects, such as Penlight, Teal, luacheck and Fennel, give the same results in O++, but for one: it checks that `a,b->a->b` is a syntax error, which it no longer is.
- **`require` looks in one more place:** the program's own folder, for `.lua` and `.opp` files. Only modules that Lua doesn't find get there.
- **The library has 15 more fields.** Programs that add their own `table.map` or `string.split` just replace them. Those that only add what is missing get ours, which may take other arguments.
- **Error messages** for wrong syntax can differ.
- **Speed** is the same: the additions become the same instructions as the Lua code that they replace.

Other engines:

| | Differs from O++ |
|---|---|
| Lua 5.5 | has none of the additions |
| LuaJIT's newest syntax | `??`, `?.`, `->` and `+=` are written the same. `&&`, <code>&#124;&#124;</code>, `!`, `!=` and `a ? b : c` are not in O++ |
| Luau | has `+=` and `continue`, but `if a then b else c` as a value, types and `` `{x}` `` are not in O++. `table.find` and `string.split` are the same for ordinary arguments; `table.clone`, `freeze` and others are missing |

## Where O++ programs run

| | |
|---|---|
| The `opp` command on all systems | yes |
| Blood programs | `vm.use_opp()` before any code runs |
| C, Python and others through `libopp` | `opp_opp(L)` before any code runs |
| The [playground](/playground/) | yes, choose O++ |
| With `-joff` | yes |
| As bytecode | `string.dump` and `load` work. Lua 5.5 mode also runs it, if it doesn't use the new library functions |

## Known limits

- This is a preview, so details can change.
- Modules written in Lua 5.5 share the program's mode. A `.lua` file that is loaded by an O++ program is O++ too.
- There are no types, classes or string templates.
- `table.map` and the others can't be stopped early. Use a loop with `break`.
- Editors and formatters for Lua mark the new syntax as wrong.
