---
title: Lua 5.1 and LuaJIT programs
description: What the Lua 5.1 and LuaJIT modes change, and what still differs.
sidebar: { order: 4 }
---

```sh
opp --lua51 script.lua
opp --luajit script.lua
```

A mode also turns on by itself when a script's first line names `lua5.1` or `luajit`, or when `opp` is started through a link with such a name. In Blood they are `vm.use_lua51()` and `vm.use_luajit()`, and in C `opp_lua51(L)` and `opp_luajit(L)`.

A mode is for a whole interpreter: a program for Lua 5.1 can't load a module written for Lua 5.5 and have it follow the newer rules.

## What Lua 5.1 mode changes

- Functions that later versions dropped are back, such as `setfenv`, `module`, `unpack` and `loadstring`.
- Functions with `...` get `arg`.
- `print(10 / 2)` shows `5`, not `5.0`.
- Numbers are exact up to 2^53 and round beyond that.
- Loops may assign to their own variable.
- Syntax that came later, such as `//` and `&`, is refused, and `goto` is an ordinary name where it isn't used as a statement.
- `__len`, `__pairs` and `__gc` of tables are ignored, and `__eq` and `__lt` need the same function in both values.
- LuaJIT's `bit` library is there.

Newer functions, such as `utf8.char` and `string.pack`, stay available.

## What LuaJIT mode adds

- **LuaJIT's syntax:** `goto`, `0b101`, `1LL`, `1i`, and its newer operators such as `+=`, `??`, `?.` and `a ? b : c`.
- **`ffi`:** declare C functions and types, call them, and work with C data, also in compiled code.
- **`string.buffer`**, `table.new` and `table.clear`, through `require`.
- **`jit`:** `jit.on`, `jit.off` and `jit.flush` work for the whole program and for single functions. `jit.profile`, `jit.p`, `jit.zone` and `jit.util` are there.
- **The same random numbers** as LuaJIT for the same seed.
- **LuaJIT's options** `-j`, `-O` and `-b`. See the [command line](/docs/command-line/#luajits-options).

Functions that LuaJIT doesn't have, such as `utf8.char`, are absent, so programs that look for them recognise the right version.

## What still differs

- **Environments:** `setfenv(0, t)` is for the whole program, not for one coroutine, and coroutines have no environment of their own. A function that uses global variables has one more upvalue, `_ENV`.
- **Error messages** are worded differently in some cases.
- **Large remainders:** `%` of whole numbers from 2^52 on is exact, where Lua 5.1 and LuaJIT round.
- **Modules written in C** have to be built for Lua 5.5, in these modes too.
- **LuaJIT's internals:** O++ has its own bytecode and compiler. It can't load LuaJIT's bytecode, `-jv`, `-jdump` and `-bl` are missing, `jit.attach` never reports anything, and the settings of `jit.opt.start` and `-O` have no effect.
- **On Windows,** `ffi.C` finds what `ucrtbase`, `msvcrt`, `kernel32`, `user32` and `gdi32` export. On processors other than x86-64 and ARM64, C can't call back into Lua.
- **Weak tables:** a value that refers to its own weak key doesn't keep it alive. In LuaJIT it does.
