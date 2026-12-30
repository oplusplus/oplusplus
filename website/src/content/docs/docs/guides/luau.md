---
title: Luau programs
description: How to run programs written in Luau, the Lua of Roblox, and what differs.
sidebar: { order: 5 }
---

[Luau](https://luau.org) is the Lua that Roblox made for its games. O++ runs programs written for Luau 0.751, outside of Roblox:

```sh
opp --luau script.luau
```

:::note
Luau mode is newer than release 0.6.2. Until the next release, you have to [build O++ yourself](/docs/install/#build-from-source).
:::

The mode also turns on by itself for files that end in `.luau`, and when `opp` is started through a link with `luau` in its name. In Blood it is `vm.use_luau()`, and in C `opp_luau(L)`.

As with the [other modes](/docs/guides/lua-51/), it is for a whole interpreter: Luau code can't load modules that need Lua 5.5.

## What works

- **Luau's syntax:** `continue`, `+=` and the like, `if a then b else c` as a value, `` `Hi {name}` ``, `const`, attributes such as `@native`, and the number forms `0b101` and `1_000`.
- **Types** can be written wherever Luau takes them. O++ reads them and goes on **without checking them**. For that, use Luau's own `luau-analyze`.
- **Loops without `pairs`**, `for k, v in t do`, and `__iter`.
- **Luau's library:** `bit32`, `buffer`, `vector`, `table.freeze`, `string.split`, `math.clamp`, `coroutine.close`, `debug.info` and the rest. What Luau's own program lacks, such as `io` and `load`, isn't there either.
- **`require`** with paths from the file that asks, such as `require("./shapes")`, and names from `.luaurc`.
- **Error messages** have Luau's words.
- **The compiler** works for all of this, on x86-64, ARM64 and in the [playground](/playground/), where you can choose Luau as the language.

## What doesn't

- **Roblox's objects,** such as `game`, `workspace` and `Instance`. They are part of Roblox, not of Luau.
- **Classes,** which Luau 0.751 has but keeps turned off.
- **Luau's options** for its own program, such as `-O2` and `--codegen`, its bytecode, and its C interface.

## What differs

- **The order of keys** that aren't list elements can be another one in loops over tables. Luau doesn't promise any, but some programs count on it.
- **Zeros in vector keys:** `vector.create(0, 0, 0)` and `vector.create(-0, 0, 0)` are the same key, and a loop may give either of them.
- **Very deep recursion** can stop a few calls sooner or later than in Luau.
- **A function that needs more than 255 registers** gives another error message, or none.
- **Files with several mistakes** may get the message for another one of them.

## How it is tested

Luau has 48 test files that its own program can run alone or in parts. O++ passes 44. The others need the order of keys, the exact depth of recursion or the limit of registers. Thousands of random programs also have to print the same as with Luau, with and without the compiler.
