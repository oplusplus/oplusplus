---
title: The O++ language
description: What O++ adds to Lua 5.5, feature by feature.
sidebar: { order: 1 }
---

O++ is Lua 5.5 with some additions. Everything in the [Lua 5.5 manual](https://www.lua.org/manual/5.5/) holds, and this page has the rest.

```sh
opp main.opp
opp --opp main.lua   # without the ending
```

:::note
This is a preview, and it needs O++ 0.8 or newer. Details can still change before it is final.
:::

```lua
local function names(users, fallback = "anonymous")
  local result, count = {}, 0
  for _, user in ipairs(users) do
    if user.hidden then continue end
    count += 1
    result[count] = user.profile?.name ?? fallback
  end
  return table.map(result, name -> name:trim())
end
```

Coming from Lua? See [moving from Lua](/docs/guides/from-lua/).

## A value for nil: `??`

`a ?? b` is `a`, or `b` if `a` is nil. Unlike `or`, it keeps `false`. `b` only runs if it is needed.

```lua
local color = options.color ?? true   -- false stays false
```

It binds as `or` does, from left to right: `1 + n ?? 5` is `(1 + n) ?? 5`, and `false ?? 1 or 2` is `(false ?? 1) or 2`.

## Stop at nil: `?.`

If what is before `?.` is nil, the whole chain after it is nil, and nothing in it runs.

| Syntax | What it does |
|---|---|
| `a?.b`, `a?.[k]` | a field, or nil if `a` is nil |
| `a?.(x)` | calls `a`, if it isn't nil |
| `a?.:m(x)` | calls a method, if `a` isn't nil |
| `a:m?.(x)` | calls a method, if `a` has it |
| `a?.b = c` | does nothing if `a` is nil, and `c` doesn't run |

`a?.b.c` is nil if `a` is nil, but an error if only `a.b` is. `a?.b?.c` allows both. `false` isn't nil, so `false?.b` is an error.

## Short functions: `->`

| Syntax | What it is |
|---|---|
| `x -> x + 1` | a function that returns an expression |
| <code>&#124;a, b&#124; -> a + b</code> | the same with several parameters |
| <code>&#124;&#124; -> 7</code> | without any |
| <code>&#124;a, ...&#124; -> f(...)</code> | with more arguments. `...rest` works too |
| `x -> do ... end` | with statements |

- `x -> f(x)` returns all results of `f`, `x -> (f(x))` only the first.
- A function with `do` returns nothing unless it has a `return`.

## Change a variable: `+=`

`+=`, `-=`, `*=`, `/=`, `//=`, `%=`, `^=` and `..=`.

```lua
count += 1
text ..= "\n"
list[next()] += f()   -- next() runs once
```

- They are statements with one variable on the left, and no values.
- The place is looked up first, then the right side runs: if `f` changes `list` or the index, the result still goes to the first place.
- `a += b` on a table uses its `__add`, as `a = a + b` does.
- There is no `&=`, `|=`, `~=` (which compares), `<<=` or `>>=`, and no `++`.

## Next round: `continue`

`continue` goes on with the next round of the innermost `while`, `for` or `repeat` loop. It has to be the last statement of its block, as `break` in old versions of Lua.

```lua
for _, line in ipairs(lines) do
  if line:starts_with("#") then continue end
  run(line)
end
```

- Variables with `<close>` are closed, as at the end of a round.
- In `repeat ... until x`, `continue` still checks `x`. `x` can't use a local variable that `continue` skipped; that is an error when the program is loaded.
- `continue` is an ordinary name everywhere else: `continue = 1` and `continue()` still work.

## Default values for parameters

```lua
local function connect(host, port = 80, path = "/")
```

- The default is for arguments that are left out or nil. `false` stays `false`.
- It is an expression that runs at each call that needs it, so `t = {}` is a new table each time.
- It sees the parameters before it, `self` and the variables around the function: `function area(w, h = w)`. It doesn't see the parameters after it: their names mean a variable outside there.
- After a parameter with a default, all others need one too, but for `...`. `b = nil` is fine.
- Short functions can't have any.

## Library

All of these return something new and leave their arguments alone.

| Tables | |
|---|---|
| `table.map(t, f, ...)` | a table with the same keys and `f(value, key, ...)` as values. Where that is nil, the key is missing |
| `table.filter(list, f, ...)` | a list of the values for which `f(value, index, ...)` is true |
| `table.reduce(list, f [, init])` | `f(result, value, index)` from value to value. Without `init` the first value is the start, and an empty list is an error |
| `table.find(list, value [, from])` | the index of the first equal value, or nil |
| `table.keys(t)`, `table.values(t)` | lists, in no particular order |
| `table.merge(a, b, ...)` | one table with the keys of all. Later ones win |

- `filter`, `reduce` and `find` go through a list up to its first nil, as `ipairs` does. `map`, `keys`, `values` and `merge` go through all keys, as `pairs` does.
- The results have no metatable, and tables in them are not copied.

| Strings | |
|---|---|
| `string.split(s [, sep [, limit]])` | a list of the parts between `sep`, which is `","` if left out. At most `limit` parts; the last one has the rest. With `""`, a list of bytes |
| `string.trim(s [, chars])` | `s` without the spaces, tabs and line ends at its ends, or without the characters in `chars` |
| `string.starts_with(s, x)`, `string.ends_with(s, x)` | true or false |

- They work as methods: `line:trim():split(";")`.
- `sep`, `chars` and `x` are plain text, not patterns.
- They work on bytes. `split` by a UTF-8 character is fine, but `chars` shouldn't have any beyond ASCII.

| Numbers | |
|---|---|
| `math.clamp(x, min, max)` | `x`, or the limit that it is beyond |
| `math.round(x)` | the nearest whole number. From the middle it goes away from 0: 2.5 gives 3, -2.5 gives -3. Too large ones stay floats |
| `math.sign(x)` | 1, -1 or 0 |
| `math.lerp(a, b, t)` | the value between `a` (`t` = 0) and `b` (`t` = 1). Beyond those, it goes on in the same direction |

## Modules

`require("lib.shapes")` works as in Lua. If nothing is found that way, it looks in the folder of the program for these files, in this order:

1. `lib/shapes.lua` and `lib/shapes/init.lua`
2. `lib/shapes.opp` and `lib/shapes/init.opp`

- It doesn't matter in which folder you start the program. With `-e`, `-i` and standard input, the current folder counts.
- If there are both `shapes.lua` and `shapes.opp`, the first one is loaded.
- All of a program runs as O++, its `.lua` modules too. Other Lua libraries work unchanged.
- `require("./shapes")`, relative to the file that asks, doesn't exist, and `.luau` files can't be loaded.
- For programs that look: this is a fifth function in `package.searchers`. `package.path` is unchanged.

In version 0.8, programs needed `package.path = "./?.opp;" .. package.path` at their start. That still works.
