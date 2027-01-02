---
title: Use from Blood
description: Run Lua in a Blood program and give it functions to call.
sidebar: { order: 3 }
---

Blood also has a small Lua of its own, `pkg/lua`, which is slower but needs no FFI: [how they compare](/docs/comparison/#bloods-own-lua).

Depend on the `lua/` folder of the [repository](https://github.com/oplusplus/oplusplus), which is package `opp`.

With Blood 0.0.30, say `allow_ffi: true` on that dependency, and also provide `std.os.Libc`. O++ uses it only for the files that `io` opens. Programs written for O++ 0.7.1 and older have to add both.

```blood
let vm = opp.Vm.new()
let r = vm.eval("return 6 * 7", "=example")?   // r[0].as_int() == 42
```

The second argument is the name that error messages use: `@file`, `=label`, or the text itself.

## Call a Lua function

```blood
let _ = vm.eval("function double(x) return 2 * x end", "=example")?
let f = vm.get_global("double")
let r = vm.call(f, [opp.Value.int(21)])?       // r[0].as_int() == 42
```

When `eval` or `call` fails, `vm.err` has the error message with its traceback. The interpreter can still be used after that.

Values are plain copies. One that has to survive later calls needs `vm.pin`, or a place in a Lua table.

## Give Lua a function

`vm.add_host("add")` adds a global function and returns its number. Your program serves it through the `Host` service:

```blood
priv layer MyHost: opp.Host {
    fn call(mut vm: opp.Vm, id: u32, a: opp.Args) -> i64 {
        let .Some(x) = vm.to_int(vm.arg(a, 1)) else { let _ = vm.error("a number is needed"); return -1 }
        let .Some(y) = vm.to_int(vm.arg(a, 2)) else { let _ = vm.error("a number is needed"); return -1 }
        vm.ret(a, opp.Value.int(x + y)).to_i64()
    }
}
```

[`lua/api_tests.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/api_tests.blood) is a complete example, with everything a program has to provide.

## Interpret or compile

Provide `opp.Native.Off` to only interpret. For machine code, also depend on `native/` (package `opp.native`) and provide `opp.native.X64`. [`native/package.blood`](https://github.com/oplusplus/oplusplus/blob/main/native/package.blood) says what your program has to allow for that, and the `cli/` folder shows it in use.

## Useful settings

- `vm.limit_memory(bytes)` limits what scripts can use.
- `vm.use_opp()` turns on [O++](/docs/guides/opp/). `require` then also looks in the folder `vm.lib.home`, which is the current one unless you set it.
- `vm.use_lua51()` and `vm.use_luajit()` turn on [Lua 5.1 or LuaJIT mode](/docs/guides/lua-51/), and `vm.use_luau()` [Luau mode](/docs/guides/luau/).
