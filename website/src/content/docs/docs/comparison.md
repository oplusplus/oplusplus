---
title: Compared with other Luas
description: How fast O++ is next to LuaJIT, Luau and standard Lua, as normal programs and as WebAssembly.
---

The [benchmarks on the front page](/#benchmarks) compare O++ with standard Lua and LuaJIT, one program at a time. This page compares more engines, on average.

## Normal programs

26 programs: ten from [Are We Fast Yet](https://github.com/smarr/are-we-fast-yet), a set made for comparing languages, and 16 of [Luau's own](https://github.com/luau-lang/luau/tree/master/bench/tests). Average speed, where Lua 5.1 counts as 1:

| Engine | With its compiler | Only interpreting |
|---|---:|---:|
| LuaJIT | 4.1× | 2.0× |
| O++ | 4.1× | 1.3× |
| Luau | 2.8× | 1.7× |
| Lua 5.5 | none | 1.3× |
| Lua 5.1 | none | 1.0× |

This was measured once, on x86-64 in December 2026, with a version between 0.4 and 0.4.1. O++ hadn't been tuned for these programs then. It has since been tuned on a few of them, so repeating it wouldn't be a fair test.

## WebAssembly

In a browser, O++ makes WebAssembly while a program runs, and the browser turns that into machine code. LuaJIT is missing here, as we know of no WebAssembly version of it. Luau's compiler only makes code for processors, so only its interpreter runs.

Average speed on 55 programs, where standard Lua 5.5 as WebAssembly counts as 1:

| Engine | Node | Chromium | Firefox |
|---|---:|---:|---:|
| **O++** | **3.6×** | **3.4×** | **3.4×** |
| Luau (interpreter) | 1.3× | 1.4× | 1.5× |
| O++ (interpreter) | 1.2× | 1.2× | 1.0× |
| Lua 5.5 | 1.0× | 1.0× | 1.0× |
| Wasmoon (Lua 5.4) | 1.0× | 1.0× | 0.9× |

These are geometric means. A few very large gains lift O++'s: in the typical case (the median) it is 2.8× in Node and 2.6× in both browsers.

O++ was the fastest in 45 of the 55 programs in Node and in Chromium. Firefox has 54 programs, as `sieve` took Lua 5.5 and Wasmoon more than 100 seconds there; O++ was the fastest in 42 of them and Luau in 11.

[Fengari](https://github.com/fengari-lua/fengari), a Lua 5.3 written in JavaScript, only ran in Node, with 46 programs that it got right: 0.15× on average, so about 7 times slower than standard Lua.

### Where O++ is slower

Milliseconds in Node, lower is better:

| Program | O++ | O++ (interpreter) | Lua 5.5 | Luau |
|---|---:|---:|---:|---:|
| `sieve` | 1,871 | 1,567 | 4,594 | **796** |
| `meteor` | 630 | 458 | **325** | 514 |
| `coroutine-ring` | 590 | 482 | 1,501 | **315** |

`sieve` and `coroutine-ring` mostly switch between coroutines, which O++'s compiled WebAssembly can't do itself. In all three, making the code costs more than it gains.

### How it was measured

- **Programs:** the same ones as on the front page, except four that read their input or print times. Two more don't count: `partialsums` prints something slightly different in Lua 5.4 and 5.5, and `http` failed in at least one engine everywhere. O++ has been tuned on many of the others.
- **Bit operations:** four programs use LuaJIT's `bit` library. O++ has it built in, the others get it from extra Lua code. Without those four, O++ is at 3.0× on average in Node and 2.9× in both browsers.
- **Engines:** O++ after 0.6.2 in LuaJIT mode, Lua 5.5, Luau 0.751 with `-O2`, [Wasmoon](https://github.com/ceifa/wasmoon) 1.16.0 and fengari-web 0.1.4. We compiled Lua and Luau with Emscripten and `-O3`; Wasmoon and Fengari are the published packages.
- **Time:** the median of three runs (one for Fengari) on an Intel Core i7-13620H, in December 2026. It includes starting the engine, but not downloading and compiling it.
