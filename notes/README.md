# Notes

Short notes for whoever works on O++ next, people or Claude. They hold what the code doesn't say: where things are, how the work is done, what went wrong and what was tried.

| File | What is in it |
|---|---|
| [status.md](status.md) | where the work stands, and what comes next |
| [workflow.md](workflow.md) | how to build, test, measure and release |
| [lessons.md](lessons.md) | rules that bugs taught, and what was tried without gain |
| [upstream.md](upstream.md) | problems found in LuaJIT and Blood, to report or fix there later |

Things that readers of the website may want to know belong in the [documentation](../website/src/content/docs/docs) instead, mostly under `dev`. This folder is public too, so no private paths, names or addresses.

## What O++ is

A Lua 5.5 interpreter and JIT compiler in [Blood](https://blood-lang.org/), for x86-64 on Linux, Windows and Intel Macs. The goals, in this order:

1. **The same results as standard Lua.** When speed and exactness clash, exactness wins.
2. **Usable from other programs:** as a Blood package, as a C library, and with Lua modules written in C.
3. **As fast as LuaJIT.** Reached on our own benchmarks, not on LuaJIT's.

One engine has three modes: Lua 5.5, Lua 5.1 (`--lua51`) and LuaJIT (`--luajit`). `lua/mode.blood` lists the rules in which they differ. The old modes may use shortcuts that 5.5's 64-bit whole numbers rule out.

## Where things are

| Path | What it does |
|---|---|
| `lua/lex.blood`, `parse.blood`, `code.blood` | source to bytecode |
| `lua/store.blood` | finished functions, in lists that all of them share |
| `lua/op.blood`, `run.blood` | the bytecode, and the interpreter |
| `lua/vm.blood` | the state of an interpreter: stack, calls, coroutines |
| `lua/value.blood`, `table.blood`, `strs.blood` | values, tables, text |
| `lua/meta.blood` | arithmetic and comparisons that aren't simple |
| `lua/gc.blood` | the garbage collector |
| `lua/jit.blood` | compiles functions, one instruction at a time |
| `lua/trace.blood`, `loops.blood` | records hot loops, and decides when to, what to make of a recording, and what happens when its code is left |
| `lua/tcode.blood` | makes machine code from a recording |
| `lua/wloop.blood`, `wasm.blood` | the same for WebAssembly, and the bytes of its instructions |
| `lua/asm.blood` | writes x86-64 instructions |
| `lua/lib_*.blood`, `native.blood`, `pattern.blood` | the standard library |
| `lua/mode.blood`, `ready.blood` | the modes, and their library code in compiled form |
| `lua/ffi*.blood`, `buffer.blood`, `jit_lua.blood` | LuaJIT's `ffi`, `string.buffer` and `jit` |
| `lua/capi.blood`, `native/capi.c` | Lua's C interface, for modules written in C |
| `native/` | everything that touches the system or runs machine code |
| `cli/`, `cabi/`, `web/` | the `opp` command, the C library, the playground |
| `website/` | oplusplus.org. Its benchmark numbers come from the table in the main `README.md` |
