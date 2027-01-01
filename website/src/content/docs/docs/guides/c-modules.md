---
title: Modules written in C
description: Load LPeg, LuaSocket and other C modules with require.
sidebar: { order: 5 }
---

`require` loads modules written for Lua's C API, such as LPeg, LuaSocket, lua-cjson and LuaFileSystem.

Compile them for Lua 5.5 and put them where `package.cpath` looks. The headers are in `native/lua` in the source, and in `include` in the download.

```sh
clang -O2 -shared -fPIC -Inative/lua lfs.c -o lfs.so
LUA_CPATH="./?.so" opp script.lua
```

This works in the `opp` command, and in Blood programs that depend on `native/` and are built with `--export-rt`.

## Speed

Modules that do much in each call run as fast as in standard Lua. Each access to a Lua value costs more, so encoding JSON, for example, takes two to three times as long.

## Not supported yet

- **Yielding across C calls:** `lua_callk`, `lua_pcallk` and `lua_yieldk` with a continuation.
- **Lua files as C's `FILE*`**, which `lfs.lock` and `lfs.setmode` want.
- **Hooks** set from C.
- **Modules built for other versions**, such as Lua 5.1.

Creating and resuming coroutines from C works.

:::caution
A mistake in a C module can crash the whole process, as in any Lua.
:::
