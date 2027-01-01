---
title: Library
description: Every function that O++ programs can use, with its parameters and results.
sidebar: { order: 1.5 }
---

<!-- Made by website/library.opp; change that one. -->

O++ has all of Lua 5.5's library and 15 functions more. Square brackets mean that an argument can be left out.

:::note
O++'s own functions need O++ 0.8 or newer, and [O++ programs](/docs/guides/opp/): files that end in `.opp`, or `opp --opp`.
:::

## O++'s own

They return something new and leave their arguments alone. Wrong arguments are an error. [More about them](/docs/guides/opp/#library).

### `table.map(t, f, ...)`

Gives a table: the same keys with `f(value, key, ...)` as values. Where that is nil, the key is missing.

```lua
local prices = table.map({ 1, 2, 3 }, x -> x * 10)
print(table.concat(prices, " "))
```

```text
10 20 30
```

### `table.filter(list, f, ...)`

Gives a list: the values for which `f(value, index, ...)` is true.

```lua
local even = table.filter({ 1, 2, 3, 4 }, x -> x % 2 == 0)
print(table.concat(even, " "))
```

```text
2 4
```

### `table.reduce(list, f [, init])`

Gives a value: `f(result, value, index)` from value to value. Without `init` the first value is the start, and an empty list is an error.

```lua
print(table.reduce({ 1, 2, 3 }, |sum, x| -> sum + x, 0))
```

```text
6
```

### `table.find(list, value [, from])`

Gives a whole number or nil: the index of the first equal value.

```lua
print(table.find({ "a", "b", "c" }, "b"), table.find({ "a" }, "z"))
```

```text
2	nil
```

### `table.keys(t)`

Gives a list: the keys, in no particular order.

```lua
local names = table.keys({ b = 1, a = 2 })
table.sort(names)
print(table.concat(names, " "))
```

```text
a b
```

### `table.values(t)`

Gives a list: the values, in no particular order.

```lua
local ages = table.values({ ann = 31, bob = 27 })
table.sort(ages)
print(table.concat(ages, " "))
```

```text
27 31
```

### `table.merge(a, b, ...)`

Gives a table: one table with the keys of all. Later ones win.

```lua
local options = table.merge({ port = 80, host = "a" }, { port = 8080 })
print(options.port, options.host)
```

```text
8080	a
```

### `string.split(s [, sep [, limit]])`

Gives a list: the parts between `sep`, which is plain text and `","` if left out. At most `limit` parts; the last one has the rest. With `""`, a list of bytes.

```lua
print(table.concat(("a,b,,c"):split(), "|"))
print(table.concat(("k=v=w"):split("=", 2), "|"))
```

```text
a|b||c
k|v=w
```

### `string.trim(s [, chars])`

Gives a string: `s` without the spaces, tabs and line ends at its ends, or without the characters in `chars`.

```lua
print("[" .. ("  hello \n"):trim() .. "]", ("--x--"):trim("-"))
```

```text
[hello]	x
```

### `string.starts_with(s, prefix)`

Gives true or false: whether `s` begins with this plain text.

```lua
print(("main.opp"):starts_with("main"))
```

```text
true
```

### `string.ends_with(s, suffix)`

Gives true or false: whether `s` ends with this plain text.

```lua
print(("main.opp"):ends_with(".lua"))
```

```text
false
```

### `math.clamp(x, min, max)`

Gives a number: `x`, or the limit that it is beyond.

```lua
print(math.clamp(12, 0, 10), math.clamp(5, 0, 10))
```

```text
10	5
```

### `math.round(x)`

Gives a number: the nearest whole number. From the middle it goes away from 0. Too large ones stay floats.

```lua
print(math.round(2.5), math.round(-2.5), math.round(2.4))
```

```text
3	-3	2
```

### `math.sign(x)`

Gives 1, -1 or 0: the sign of a number.

```lua
print(math.sign(-3), math.sign(0), math.sign(7))
```

```text
-1	0	1
```

### `math.lerp(a, b, t)`

Gives a number: the value between `a` (`t` = 0) and `b` (`t` = 1). Beyond those, it goes on in the same direction.

```lua
print(math.lerp(0, 10, 0.25))
```

```text
2.5
```

The functions in `string` also work as methods: `s:trim()` is `string.trim(s)`.

## Basic functions

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`_G`](https://www.lua.org/manual/5.5/manual.html#pdf-_G) | a table | the table with all global variables |
| [`_VERSION`](https://www.lua.org/manual/5.5/manual.html#pdf-_VERSION) | "Lua 5.5" | the version of Lua that programs can count on |
| [`assert(v [, message])`](https://www.lua.org/manual/5.5/manual.html#pdf-assert) | its arguments | an error with `message` if `v` is nil or false |
| [`collectgarbage([option [, ...]])`](https://www.lua.org/manual/5.5/manual.html#pdf-collectgarbage) | depends on `option` | controls the garbage collector. `"count"` gives the memory in use in KB |
| [`dofile([path])`](https://www.lua.org/manual/5.5/manual.html#pdf-dofile) | what the file returns | runs a file |
| [`error(message [, level])`](https://www.lua.org/manual/5.5/manual.html#pdf-error) | doesn't return | raises an error. `level` 2 blames the caller, 0 adds no place |
| [`getmetatable(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-getmetatable) | a table or nil | the metatable of `v`, or its field `__metatable` |
| [`ipairs(t)`](https://www.lua.org/manual/5.5/manual.html#pdf-ipairs) | values for a `for` loop | goes over `t[1]`, `t[2]` and so on, up to the first nil |
| [`load(chunk [, name [, mode [, env]]])`](https://www.lua.org/manual/5.5/manual.html#pdf-load) | a function, or nil and a message | compiles a string, or the pieces that a function gives |
| [`loadfile([path [, mode [, env]]])`](https://www.lua.org/manual/5.5/manual.html#pdf-loadfile) | a function, or nil and a message | compiles a file without running it |
| [`next(t [, key])`](https://www.lua.org/manual/5.5/manual.html#pdf-next) | a key and its value, or nil | the entry after `key`. `next(t) == nil` means that `t` is empty |
| [`pairs(t)`](https://www.lua.org/manual/5.5/manual.html#pdf-pairs) | values for a `for` loop | goes over all entries, in no particular order, or as the metamethod `__pairs` says |
| [`pcall(f, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-pcall) | true and the results, or false and the error | calls `f(...)` and catches errors |
| [`print(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-print) | nothing | writes its arguments with tabs between them and a line end |
| [`rawequal(a, b)`](https://www.lua.org/manual/5.5/manual.html#pdf-rawequal) | true or false | `a == b` without metamethods |
| [`rawget(t, key)`](https://www.lua.org/manual/5.5/manual.html#pdf-rawget) | the value or nil | `t[key]` without metamethods |
| [`rawlen(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-rawlen) | a whole number | `#v` without metamethods |
| [`rawset(t, key, value)`](https://www.lua.org/manual/5.5/manual.html#pdf-rawset) | `t` | `t[key] = value` without metamethods |
| [`require(name)`](https://www.lua.org/manual/5.5/manual.html#pdf-require) | what the module returned, and where it was found | loads a module once. O++ also finds `.opp` files |
| [`select(n, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-select) | the arguments from number `n` on | with `"#"`, how many there are |
| [`setmetatable(t, mt)`](https://www.lua.org/manual/5.5/manual.html#pdf-setmetatable) | `t` | sets or, with nil, removes the metatable |
| [`tonumber(v [, base])`](https://www.lua.org/manual/5.5/manual.html#pdf-tonumber) | a number or nil | turns a string into a number |
| [`tostring(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-tostring) | a string | turns any value into text |
| [`type(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-type) | a string | `"nil"`, `"boolean"`, `"number"`, `"string"`, `"table"`, `"function"`, `"thread"` or `"userdata"` |
| [`warn(message, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-warn) | nothing | writes a warning to standard error, if warnings are on |
| [`xpcall(f, handler, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-xpcall) | as `pcall` | calls `f(...)`; `handler` gets the error first and can add a traceback |

## Strings

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`string.byte(s [, i [, j]])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.byte) | whole numbers | the bytes from `i` to `j`. Only the first byte without them |
| [`string.char(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.char) | a string | the string with these bytes |
| [`string.dump(f [, strip])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.dump) | a string | a Lua function as bytecode, which `load` takes |
| [`string.find(s, pattern [, from [, plain]])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.find) | start, end and captures, or nil | looks for a pattern, or with `plain` for the text itself |
| [`string.format(format, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.format) | a string | fills in `%d`, `%s`, `%5.2f`, `%q` and so on |
| [`string.gmatch(s, pattern [, from])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.gmatch) | a function for a `for` loop | goes over all matches |
| [`string.gsub(s, pattern, new [, n])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.gsub) | the new string and the number of matches | replaces matches by a string, a table's entries or a function's results |
| [`string.len(s)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.len) | a whole number | its length in bytes, as `#s` |
| [`string.lower(s)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.lower) | a string | with small letters, ASCII only |
| [`string.match(s, pattern [, from])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.match) | the captures or the match, or nil | looks for a pattern |
| [`string.pack(format, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.pack) | a string | values as bytes |
| [`string.packsize(format)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.packsize) | a whole number | the length of what `string.pack` gives |
| [`string.rep(s, n [, sep])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.rep) | a string | `s` `n` times, with `sep` between |
| [`string.reverse(s)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.reverse) | a string | the bytes backwards |
| [`string.sub(s, i [, j])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.sub) | a string | the bytes from `i` to `j`. Negative numbers count from the end |
| [`string.unpack(format, s [, from])`](https://www.lua.org/manual/5.5/manual.html#pdf-string.unpack) | the values, and where it stopped | reads what `string.pack` wrote |
| [`string.upper(s)`](https://www.lua.org/manual/5.5/manual.html#pdf-string.upper) | a string | with capital letters, ASCII only |

## Tables

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`table.concat(list [, sep [, i [, j]]])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.concat) | a string | joins strings and numbers, with `sep` between |
| [`table.create(n [, fields])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.create) | a table | an empty table with room for `n` list elements |
| [`table.insert(list, [at,] value)`](https://www.lua.org/manual/5.5/manual.html#pdf-table.insert) | nothing | adds a value at the end or at `at` |
| [`table.move(a, from, to, at [, b])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.move) | `b`, or `a` without it | copies `a[from]` to `a[to]` to `at` and the places after it |
| [`table.pack(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-table.pack) | a table | a list of the arguments, with their number in `n` |
| [`table.remove(list [, at])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.remove) | the value | takes out the last element or the one at `at` |
| [`table.sort(list [, less])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.sort) | nothing | sorts the list itself by `<` or by `less(a, b)` |
| [`table.unpack(list [, i [, j]])`](https://www.lua.org/manual/5.5/manual.html#pdf-table.unpack) | the values | the elements as separate values |

## Numbers

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`math.abs(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.abs) | a number | without its sign |
| [`math.acos(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.acos) | a float | the arc cosine, in radians |
| [`math.asin(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.asin) | a float | the arc sine, in radians |
| [`math.atan(y [, x])`](https://www.lua.org/manual/5.5/manual.html#pdf-math.atan) | a float | the arc tangent of `y / x`, in radians, in the right quadrant |
| [`math.ceil(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.ceil) | a number | the next whole number that is not below `x` |
| [`math.cos(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.cos) | a float | the cosine of an angle in radians |
| [`math.deg(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.deg) | a float | radians as degrees |
| [`math.exp(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.exp) | a float | `e ^ x` |
| [`math.floor(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.floor) | a number | the next whole number that is not above `x` |
| [`math.fmod(a, b)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.fmod) | a number | the rest of a division that rounds towards 0 |
| [`math.frexp(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.frexp) | `m` and `e` | `x = m * 2 ^ e`, with `m` from 0.5 to 1 |
| [`math.huge`](https://www.lua.org/manual/5.5/manual.html#pdf-math.huge) | infinity | larger than any other number |
| [`math.ldexp(m, e)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.ldexp) | a float | `m * 2 ^ e` |
| [`math.log(x [, base])`](https://www.lua.org/manual/5.5/manual.html#pdf-math.log) | a float | the logarithm, natural without `base` |
| [`math.max(x, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.max) | a number | the largest argument |
| [`math.maxinteger`](https://www.lua.org/manual/5.5/manual.html#pdf-math.maxinteger) | 2^63 - 1 | the largest integer |
| [`math.min(x, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.min) | a number | the smallest argument |
| [`math.mininteger`](https://www.lua.org/manual/5.5/manual.html#pdf-math.mininteger) | -2^63 | the smallest integer |
| [`math.modf(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.modf) | two numbers | the whole part and the fraction |
| [`math.pi`](https://www.lua.org/manual/5.5/manual.html#pdf-math.pi) | 3.14159... | the number pi |
| [`math.rad(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.rad) | a float | degrees as radians |
| [`math.random([m [, n]])`](https://www.lua.org/manual/5.5/manual.html#pdf-math.random) | a number | a float from 0 up to 1, or an integer from 1 to `m` or `m` to `n` |
| [`math.randomseed([x [, y]])`](https://www.lua.org/manual/5.5/manual.html#pdf-math.randomseed) | the two seeds | starts `math.random` anew |
| [`math.sin(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.sin) | a float | the sine of an angle in radians |
| [`math.sqrt(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.sqrt) | a float | the square root |
| [`math.tan(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.tan) | a float | the tangent of an angle in radians |
| [`math.tointeger(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.tointeger) | an integer or nil | the same number as an integer, if there is one |
| [`math.type(x)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.type) | `"integer"`, `"float"` or nil | what kind of number it is |
| [`math.ult(a, b)`](https://www.lua.org/manual/5.5/manual.html#pdf-math.ult) | true or false | `a < b` for integers without a sign |

## Input and output

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`io.close([file])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.close) | as `file:close` | closes a file, or the standard output |
| [`io.flush()`](https://www.lua.org/manual/5.5/manual.html#pdf-io.flush) | the file | writes what is still waiting for the standard output |
| [`io.input([file])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.input) | a file | the standard input, or sets it |
| [`io.lines([path, ...])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.lines) | values for a `for` loop | goes over the lines of a file, and closes it at the end |
| [`io.open(path [, mode])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.open) | a file, or nil, a message and a number | opens a file. Modes: `"r"`, `"w"`, `"a"`, `"r+"`, `"w+"`, `"a+"`, and `b` at the end for bytes |
| [`io.output([file])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.output) | a file | the standard output, or sets it |
| [`io.popen(command [, mode])`](https://www.lua.org/manual/5.5/manual.html#pdf-io.popen) | a file, or nil and a message | starts a program and reads what it writes, or writes to it |
| [`io.read(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-io.read) | what was read, or nil at the end | reads from the standard input, as `file:read` |
| [`io.stderr`](https://www.lua.org/manual/5.5/manual.html#pdf-io.stderr) | a file | for messages about errors |
| [`io.stdin`](https://www.lua.org/manual/5.5/manual.html#pdf-io.stdin) | a file | what the program gets |
| [`io.stdout`](https://www.lua.org/manual/5.5/manual.html#pdf-io.stdout) | a file | what the program writes |
| [`io.tmpfile()`](https://www.lua.org/manual/5.5/manual.html#pdf-io.tmpfile) | a file | a file that is gone when the program ends |
| [`io.type(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-io.type) | `"file"`, `"closed file"` or nil | whether `v` is a file |
| [`io.write(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-io.write) | the file | writes strings and numbers to the standard output |
| [`file:close()`](https://www.lua.org/manual/5.5/manual.html#pdf-file:close) | true, or nil and a message | closes it. For `io.popen` also how the program ended |
| [`file:flush()`](https://www.lua.org/manual/5.5/manual.html#pdf-file:flush) | the file | writes what is still waiting |
| [`file:lines(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-file:lines) | a function for a `for` loop | goes over the lines, without closing the file |
| [`file:read(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-file:read) | what was read, or nil at the end | `"l"` is a line (also without an argument), `"L"` one with its end, `"a"` all the rest, `"n"` a number, and a number that many bytes |
| [`file:seek([from [, offset]])`](https://www.lua.org/manual/5.5/manual.html#pdf-file:seek) | the new position | moves from `"set"`, `"cur"` or `"end"` |
| [`file:setvbuf(mode [, size])`](https://www.lua.org/manual/5.5/manual.html#pdf-file:setvbuf) | true | how it is buffered: `"no"`, `"full"` or `"line"` |
| [`file:write(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-file:write) | the file, or nil and a message | writes strings and numbers |

## System

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`os.clock()`](https://www.lua.org/manual/5.5/manual.html#pdf-os.clock) | a float | the processor time used, in seconds |
| [`os.date([format [, time]])`](https://www.lua.org/manual/5.5/manual.html#pdf-os.date) | a string or table | a time as text, or as a table with `"*t"` |
| [`os.difftime(a, b)`](https://www.lua.org/manual/5.5/manual.html#pdf-os.difftime) | a float | the seconds from `b` to `a` |
| [`os.execute([command])`](https://www.lua.org/manual/5.5/manual.html#pdf-os.execute) | true or nil, `"exit"` or `"signal"`, and a number | runs a command in the system's shell |
| [`os.exit([code [, close]])`](https://www.lua.org/manual/5.5/manual.html#pdf-os.exit) | doesn't return | ends the program |
| [`os.getenv(name)`](https://www.lua.org/manual/5.5/manual.html#pdf-os.getenv) | a string or nil | a variable of the environment |
| [`os.remove(path)`](https://www.lua.org/manual/5.5/manual.html#pdf-os.remove) | true, or nil and a message | deletes a file |
| [`os.rename(old, new)`](https://www.lua.org/manual/5.5/manual.html#pdf-os.rename) | true, or nil and a message | renames or moves a file |
| [`os.setlocale([locale [, category]])`](https://www.lua.org/manual/5.5/manual.html#pdf-os.setlocale) | a string or nil | sets or gives the system's language rules |
| [`os.time([t])`](https://www.lua.org/manual/5.5/manual.html#pdf-os.time) | a whole number | the seconds since 1970, now or for a table with `year`, `month`, `day` |
| [`os.tmpname()`](https://www.lua.org/manual/5.5/manual.html#pdf-os.tmpname) | a string | a name for a temporary file |

## UTF-8

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`utf8.char(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.char) | a string | the characters with these numbers |
| [`utf8.charpattern`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.charpattern) | a string | a pattern for one character |
| [`utf8.codepoint(s [, i [, j [, lax]]])`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.codepoint) | whole numbers | the numbers of the characters from byte `i` to `j` |
| [`utf8.codes(s [, lax])`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.codes) | values for a `for` loop | goes over the characters: the byte where each begins, and its number |
| [`utf8.len(s [, i [, j [, lax]]])`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.len) | a whole number, or nil and a position | how many characters there are |
| [`utf8.offset(s, n [, i])`](https://www.lua.org/manual/5.5/manual.html#pdf-utf8.offset) | two whole numbers or nil | the bytes where character `n` begins and ends |

## Coroutines

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`coroutine.close([co])`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.close) | true, or false and the error | ends a coroutine that waits, and closes its variables |
| [`coroutine.create(f)`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.create) | a coroutine | one that will run `f` |
| [`coroutine.isyieldable([co])`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.isyieldable) | true or false | whether it can wait here |
| [`coroutine.resume(co, ...)`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.resume) | true and the values, or false and the error | goes on with it |
| [`coroutine.running()`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.running) | a coroutine, and whether it is the main one | the one that runs |
| [`coroutine.status(co)`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.status) | a string | `"running"`, `"suspended"`, `"normal"` or `"dead"` |
| [`coroutine.wrap(f)`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.wrap) | a function | one that goes on with the coroutine at each call |
| [`coroutine.yield(...)`](https://www.lua.org/manual/5.5/manual.html#pdf-coroutine.yield) | what `resume` passes | waits, and gives values to the one who called `resume` |

## Modules

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`package.config`](https://www.lua.org/manual/5.5/manual.html#pdf-package.config) | a string | the characters that paths are made of |
| [`package.cpath`](https://www.lua.org/manual/5.5/manual.html#pdf-package.cpath) | a string | where `require` looks for C libraries |
| [`package.loaded`](https://www.lua.org/manual/5.5/manual.html#pdf-package.loaded) | a table | the modules that are loaded, by name |
| [`package.loadlib(path, name)`](https://www.lua.org/manual/5.5/manual.html#pdf-package.loadlib) | a function, or nil and a message | a function of a C library |
| [`package.path`](https://www.lua.org/manual/5.5/manual.html#pdf-package.path) | a string | where `require` looks for Lua files |
| [`package.preload`](https://www.lua.org/manual/5.5/manual.html#pdf-package.preload) | a table | functions that load a module, by name |
| [`package.searchers`](https://www.lua.org/manual/5.5/manual.html#pdf-package.searchers) | a list | the functions that `require` looks with |
| [`package.searchpath(name, path [, sep [, rep]])`](https://www.lua.org/manual/5.5/manual.html#pdf-package.searchpath) | a path, or nil and a message | looks for a file as `require` does |

## Debugging

From Lua 5.5. Each name links to the Lua manual.

| Call | Gives | What it does |
|---|---|---|
| [`debug.debug()`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.debug) | nothing | reads commands and runs them, until `cont` |
| [`debug.gethook([co])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.gethook) | the hook, its mask and count | the hook that is set |
| [`debug.getinfo([co,] f [, what])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getinfo) | a table or nil | about a function or a level of the stack: name, file, line |
| [`debug.getlocal([co,] level, n)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getlocal) | its name and value, or nil | a local variable |
| [`debug.getmetatable(v)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getmetatable) | a table or nil | the metatable, without asking `__metatable` |
| [`debug.getregistry()`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getregistry) | a table | the table for C libraries |
| [`debug.getupvalue(f, n)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getupvalue) | its name and value, or nil | a variable from outside that `f` uses |
| [`debug.getuservalue(u [, n])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.getuservalue) | the value, and whether it has one | a value that belongs to a userdata |
| [`debug.sethook([co,] hook, mask [, count])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.sethook) | nothing | calls `hook` at calls, returns, lines or every `count` instructions |
| [`debug.setlocal([co,] level, n, value)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.setlocal) | its name or nil | changes a local variable |
| [`debug.setmetatable(v, mt)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.setmetatable) | `v` | sets the metatable of any value |
| [`debug.setupvalue(f, n, value)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.setupvalue) | its name or nil | changes a variable from outside |
| [`debug.setuservalue(u, value [, n])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.setuservalue) | `u` or nil | changes a value that belongs to a userdata |
| [`debug.traceback([co,] [message [, level]])`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.traceback) | a string | the calls that led here |
| [`debug.upvalueid(f, n)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.upvalueid) | a userdata or nil | tells whether two functions share a variable |
| [`debug.upvaluejoin(f1, n1, f2, n2)`](https://www.lua.org/manual/5.5/manual.html#pdf-debug.upvaluejoin) | nothing | makes `f1` use the variable of `f2` |
