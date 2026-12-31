---
title: Known limits
description: What O++ does not do, or does differently from standard Lua.
---

- **Modules written in C** can't be loaded through `libopp` or in the playground. See also [what they can't do yet](/docs/guides/c-modules/#not-supported-yet).
- **Memory:** when the system itself runs out, the process ends. Lua can only catch a limit that you set.
- **Pauses:** the garbage collector works in small steps, but weak tables, finalizers and long texts are still handled in one go. With hundreds of thousands of those, a program can pause for tens of milliseconds.
- **Address space:** each interpreter reserves about 240 MB of addresses, which is not memory in use. It does not start under a lower `ulimit -v`, unless you [change that](/docs/command-line/#reserve-addresses).
- **`os.date`:** `%Z` prints an offset instead of a name in the browser.

## Scripts you don't trust

O++ is not a sandbox. Run scripts from strangers in a separate process that the system restricts.

- **Bytecode:** `load` also takes bytecode, unless its third argument is `"t"`. In Luau mode only source is taken. O++ checks it and refuses damaged files, but someone could still build a file that gets past the checks. Releases before 0.4 didn't check the instructions at all.
- **`ffi` and C modules** can read and write any memory, as in LuaJIT.
- **Machine code:** a mistake in the compilers could let a script do harm. `-joff` turns them off.

## Mistakes in release 0.6.2

Release 0.7 fixes these, so please update:

- **Crash:** `return t.unpack(x)` in a compiled function can crash O++ if `t.unpack` is no longer a function. This is in older releases too.
- **Wrong results:** in Lua 5.5 mode, compiled loops can compare whole numbers beyond 2^53 with floats wrongly. This is in older releases too.
- **`__close`** is skipped when a C function fails.

## Mistakes in release 0.6.1

Release 0.6.2 fixes these:

- **Lost data:** in LuaJIT mode, `buffer.decode` can lose tables if the data has 64-bit integers or complex numbers and the program has not used the FFI yet.
- **Crashes:** `ffi.new("int &", x)`, `ffi.string(p, -1)`, and C data after `debug.setmetatable`.
- **`os.time`** is an hour off for times that are skipped when the clocks change, and with `isdst` in a few places such as Dublin.

## Mistakes in release 0.6

Release 0.6.1 fixes these, so please update:

- **Lost objects:** `table.remove` from the front or middle of a list with more than about 4,000 elements can make O++ free objects that are still in use. This is in all releases from 0.3 on. `table.sort` can do the same if an `__index` function gives it the elements.
- **`math.modf`:** once a function is compiled, `return math.modf(x)` gives only the whole part. This is in 0.5 and 0.6.
- **`os.time`** with `isdst = false` is an hour off in summer.

## Mistakes in release 0.4

Release 0.4.1 fixes these, so please update:

- **Crash in recursive functions:** O++ can crash on a function that calls itself more than once and also ends with a call of another function, such as `return visit(node)`.
- **Crash after replacing a built-in function:** a function that calls itself and uses, for example, `math.max` through a variable can crash once that variable has a Lua function.
- **Tail calls:** in rare cases, a function uses the variables of another copy of itself.
- **`__newindex` in loops:** some compiled loops ignore it when they add a field to an object made in the same loop.
- **Memory peaks:** after a program has held millions of objects for a moment, making new ones can take 70 times as long.

## Mistakes in release 0.3

Release 0.4 fixes these, so please update:

- **`nan` in loops:** in some compiled loops, `x ~= x` doesn't notice that `x` has become `nan`.
- **`pairs`:** in rare cases, a loop over a table with whole-number keys skips entries.
- **Endless compiling:** O++ can hang on a function that ends with nested calls to itself, such as `return f(f(x - 1))`.
- **Lists in Lua 5.1 mode:** [two mistakes](/docs/dev/8-byte-lists/#mistakes-it-uncovered) with pointers and with `#`.

Found something else? [Open an issue](https://github.com/oplusplus/oplusplus/issues).
