---
title: Use from C, Python and others
description: Load O++ as a shared library, run Lua and exchange values with it.
sidebar: { order: 4 }
---

Any language that can call C functions can use `libopp.so`. It is in the [download](/docs/install/), or you can [build it](/docs/install/#build-from-source).

:::caution
These functions are O++'s own. They are not the C API of standard Lua, which [modules](/docs/guides/c-modules/) use.
:::

## C

```c
#include <stdio.h>
#include <string.h>
#include "opp.h"

int main(void) {
    const char *src = "return 6 * 7", *name = "=example";
    uint64_t L = opp_open();
    if (opp_eval(L, (const uint8_t *)src, strlen(src), (const uint8_t *)name, strlen(name)) >= 0)
        printf("%lld\n", (long long)opp_to_integer(L, -1));
    opp_close(L);
}
```

## Python

```python
import ctypes as C
lib = C.CDLL("./libopp.so")
U = C.c_uint64
lib.opp_open.restype = U
lib.opp_eval.argtypes = [U, C.c_char_p, C.c_size_t, C.c_char_p, C.c_size_t]
lib.opp_to_integer.argtypes, lib.opp_to_integer.restype = [U, C.c_int32], C.c_int64
lib.opp_close.argtypes = [U]

L = lib.opp_open()
src = b"return 6 * 7"
if lib.opp_eval(L, src, len(src), b"=example", 8) >= 0:
    print(lib.opp_to_integer(L, -1))
lib.opp_close(L)
```

[`tests/cabi.c`](https://github.com/oplusplus/oplusplus/blob/main/tests/cabi.c) and [`tests/cabi.py`](https://github.com/oplusplus/oplusplus/blob/main/tests/cabi.py) are longer examples, with functions that Lua calls back.

## How it works

- `opp_open` returns a handle, which is never 0.
- Each interpreter has a stack of values. Index 1 is the first value and -1 the last.
- Strings are bytes with a length. They are copied both ways, so you never hold memory of the interpreter.
- An interpreter may move between threads, but serves one at a time.
- Functions return -1 for a closed handle, for one that another thread is using, and for a wrong index.

## Functions

| Function | What it does |
|---|---|
| `opp_open`, `opp_close` | make and free an interpreter |
| `opp_eval` | runs source text; pushes its results and returns how many, or pushes the error and returns -1 |
| `opp_call` | calls the function below the last `nargs` values; results are as for `opp_eval` |
| `opp_push_nil`, `_boolean`, `_integer`, `_number`, `_string`, `_table`, `_function` | push a value |
| `opp_push_value` | pushes a copy of the value at an index |
| `opp_to_boolean`, `_integer`, `_number`, `_string` | read a value |
| `opp_type`, `opp_len`, `opp_top`, `opp_pop` | type, length, number of values, remove values |
| `opp_get_global`, `opp_set_global` | read and set a global |
| `opp_get`, `opp_set`, `opp_next` | read, set and go through a table, without metamethods |
| `opp_limit_memory` | limits what scripts can use |
| `opp_sandbox`, `opp_stopped` | [take the system away from scripts and limit them](#sandbox) |
| `opp_opp` | turns on [O++](/docs/guides/opp/). Call it before any code runs |
| `opp_lua51`, `opp_luajit`, `opp_luau` | turn on [Lua 5.1, LuaJIT](/docs/guides/lua-51/) or [Luau mode](/docs/guides/luau/) |

[`cabi/ffi.blood`](https://github.com/oplusplus/oplusplus/blob/main/cabi/ffi.blood) describes each one in detail.

## Sandbox

For scripts that you haven't written yourself. This needs a version newer than 0.8.

```c
opp_sandbox(L, 0, 0, 0);   /* instructions, bytes, seconds: 0 is the default */
if (opp_eval(L, src, len, name, name_len) < 0 && opp_stopped(L))
    puts("the script reached a limit");
```

Scripts lose files, commands, modules and `debug`, and get the [same limits as with `--sandbox`](/docs/command-line/#sandbox). Each `opp_eval` and `opp_call` starts counting again. Scripts can't catch a limit, but your program goes on and can use the interpreter again.

Choose the language before `opp_sandbox`, and add your own functions after it. They can do whatever you let them do. Scripts are only interpreted from then on.
