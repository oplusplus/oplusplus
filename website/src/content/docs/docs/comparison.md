---
title: Compared with other Luas
description: How fast O++ is next to LuaJIT, Luau, standard Lua and Blood's own Lua, as normal programs and as WebAssembly.
---

The [front page](/#benchmarks) shows O++ against one other engine at a time, for each benchmark. This page compares more engines, on average.

## Normal programs

The front page has the current numbers against standard Lua, LuaJIT and Luau. This older comparison also shows them without their compilers.

26 programs: ten from [Are We Fast Yet](https://github.com/smarr/are-we-fast-yet), a set made for comparing languages, and 16 of [Luau's own](https://github.com/luau-lang/luau/tree/master/bench/tests). Average speed, where Lua 5.1 counts as 1:

| Engine | With its compiler | Only interpreting |
|---|---:|---:|
| LuaJIT | 4.1× | 2.0× |
| O++ | 4.1× | 1.3× |
| Luau | 2.8× | 1.7× |
| Lua 5.5 | none | 1.3× |
| Lua 5.1 | none | 1.0× |

This was measured once, on x86-64 in December 2026, with a version between 0.4 and 0.4.1. O++ hadn't been tuned for these programs then. It has since been tuned on a few of them, so repeating it wouldn't be a fair test.

## Blood's own Lua

[Blood](https://github.com/anomalyco/blood), the language that O++ is written in, comes with a small Lua 5.1 interpreter for scripts that you don't trust: [`pkg/lua`](https://github.com/anomalyco/blood/tree/dev/pkg/lua). It always counts steps and limits memory, as O++ does with [`--sandbox`](/docs/command-line/#sandbox).

Speed on eight small programs, where `pkg/lua` counts as 1:

| Program | O++ | O++ (interpreter) | O++ `--sandbox` |
|---|---:|---:|---:|
| fields and methods | 552× | 8.6× | 2.4× |
| sieve | 86× | 4.4× | 1.5× |
| closures | 79× | 3.2× | 0.7× |
| mandelbrot | 73× | 4.3× | 1.0× |
| fib | 70× | 3.3× | 0.8× |
| word count | 6.5× | 5.7× | 2.0× |
| sort with a function | 4.4× | 2.1× | 1.3× |
| strings | 4.0× | 2.8× | 1.5× |
| **Average** (geometric mean) | **35×** | **3.9×** | **1.3×** |

O++'s compiler gains most in short loops and calls, and least where built-in functions do the work. In the sandbox O++ only interprets and counts each instruction, so it is slower than `pkg/lua` in two of the eight.

Speed isn't all that counts here. `pkg/lua` has no `unsafe` code and makes no machine code, so there is less to trust. Its test program is also smaller, 0.5 MB instead of 4.3 MB. It has no coroutines, and frees memory only between runs.

We wrote these programs for this comparison, and they are too small to stand for real ones. It was measured once, in January 2027 on an Intel Core i7-13620H: processor time without starting, the median of four runs. O++ was a version after 0.8 in Lua 5.1 mode, and `pkg/lua` the one in Blood 0.0.30. Both were built with `--opt 3`, without the tuning that O++'s downloads get, and the limits were raised so that no program reached them.

## WebAssembly

In a browser, O++ makes WebAssembly while a program runs, and the browser turns that into machine code. LuaJIT is missing here, as we know of no WebAssembly version of it. Luau's compiler only makes code for processors, so only its interpreter runs.

Average speed on 55 programs, where standard Lua 5.5 as WebAssembly counts as 1:

| Engine | Node | Chromium | Firefox |
|---|---:|---:|---:|
| **O++** | **3.5×** | **3.3×** | **3.5×** |
| Luau (interpreter) | 1.3× | 1.3× | 1.6× |
| O++ (interpreter) | 1.2× | 1.2× | 1.0× |
| Lua 5.5 | 1.0× | 1.0× | 1.0× |
| Wasmoon (Lua 5.4) | 1.0× | 1.0× | 1.0× |

These are geometric means. A few very large gains lift O++'s: in the typical case (the median) it is 2.8× in Node, 2.6× in Chromium and 2.8× in Firefox.

O++ was the fastest in 45 of the 55 programs in Node and in Chromium. Firefox has 54 programs, as `sieve` took Lua 5.5 and Wasmoon more than 100 seconds there; O++ was the fastest in 42 of them and Luau in 12.

[Fengari](https://github.com/fengari-lua/fengari), a Lua 5.3 written in JavaScript, only ran in Node, with 46 programs that it got right: 0.15× on average, so about 7 times slower than standard Lua.

### Where O++ is slower

Milliseconds in Node, lower is better:

| Program | O++ | O++ (interpreter) | Lua 5.5 | Luau |
|---|---:|---:|---:|---:|
| `sieve` | 1,873 | 1,587 | 4,551 | **806** |
| `meteor` | 621 | 452 | **324** | 512 |
| `coroutine-ring` | 602 | 479 | 1,505 | **312** |

`sieve` and `coroutine-ring` mostly switch between coroutines, which O++'s compiled WebAssembly can't do itself. In all three, making the code costs more than it gains.

### How it was measured

- **Programs:** the same ones as on the front page, except four that read their input or print times. Two more don't count: `partialsums` prints something slightly different in Lua 5.4 and 5.5, and `http` failed in at least one engine everywhere. O++ has been tuned on many of the others.
- **Bit operations:** four programs use LuaJIT's `bit` library. O++ has it built in, the others get it from extra Lua code. Without those four, O++ is at 3.0× on average in Node, 2.8× in Chromium and 3.0× in Firefox.
- **Engines:** O++ 0.7 in LuaJIT mode, Lua 5.5, Luau 0.751 with `-O2`, [Wasmoon](https://github.com/ceifa/wasmoon) 1.16.0 and fengari-web 0.1.4. We compiled Lua and Luau with Emscripten and `-O3`; Wasmoon and Fengari are the published packages.
- **Time:** the median of three runs (one for Fengari) on an Intel Core i7-13620H, in December 2026. It includes starting the engine, but not downloading and compiling it.

### All results in Chromium

How many times as fast as the others O++ is with its compiler. The front page shows these values.

| Benchmark | From | vs Lua 5.5 | vs Luau |
|---|---|---:|---:|
| euler14-bit | LuaJIT | 29.3× | 27.7× |
| nsieve-bit | LuaJIT | 25.2× | 18.4× |
| mandelbrot-bit | LuaJIT | 24.3× | 19.4× |
| md5 | LuaJIT | 22.2× | 18.1× |
| spectral-norm | LuaJIT | 14.2× | 6.08× |
| mandelbrot | LuaJIT | 13.1× | 7.37× |
| spectral-norm | Luau | 12.7× | 5.10× |
| nbody | LuaJIT | 12.7× | 6.79× |
| ray | LuaJIT | 11.6× | 5.41× |
| array3d | LuaJIT | 10.9× | 10.4× |
| scimark-lu | LuaJIT | 8.46× | 6.64× |
| scimark-sor | LuaJIT | 7.48× | 5.41× |
| scimark-fft | LuaJIT | 6.73× | 4.67× |
| matrixmult | Luau | 6.68× | 5.19× |
| n-body | Luau | 5.24× | 2.97× |
| 3d-morph | Luau | 4.04× | 2.70× |
| math-partial-sums | Luau | 3.90× | 1.84× |
| trig | Luau | 3.76× | 2.05× |
| life | Luau | 3.69× | 3.59× |
| scimark | Luau | 3.42× | 2.61× |
| nsieve-bit-fp | LuaJIT | 3.16× | 2.61× |
| scimark-sparse | LuaJIT | 3.14× | 2.73× |
| fannkuch | Luau | 3.01× | 2.64× |
| fannkuch-redux | Luau | 2.97× | 2.91× |
| queen | Luau | 2.93× | 2.95× |
| fannkuch | LuaJIT | 2.86× | 3.35× |
| pidigits-nogmp | LuaJIT | 2.64× | 1.63× |
| controlflow-recursive | Luau | 2.60× | 2.98× |
| 3d-raytrace | Luau | 2.51× | 1.69× |
| binary-trees | LuaJIT | 2.40× | 2.09× |
| 3d-cube | Luau | 2.34× | 1.64× |
| binary-trees | Luau | 2.23× | 1.88× |
| heapsort | Luau | 2.21× | 2.61× |
| chameneos | LuaJIT | 2.20× | 0.63× |
| nsieve | LuaJIT | 2.19× | 2.80× |
| qt | Luau | 2.08× | 1.82× |
| richards | Luau | 2.03× | 1.85× |
| mandel | Luau | 1.93× | 1.07× |
| ack | Luau | 1.91× | 2.32× |
| tictactoe | Luau | 1.87× | 1.55× |
| recursive-fib | LuaJIT | 1.85× | 2.10× |
| fasta | LuaJIT | 1.79× | 1.56× |
| recursive-ack | LuaJIT | 1.79× | 1.98× |
| raytrace | Luau | 1.64× | 1.07× |
| coroutine-ring | LuaJIT | 1.61× | 0.49× |
| sieve | Luau | 1.52× | 0.41× |
| regex | Luau | 1.35× | 1.10× |
| air | Luau | 1.21× | 1.12× |
| fixpoint-fact | Luau | 1.11× | 0.63× |
| cdx | Luau | 1.11× | 0.88× |
| typeset | Luau | 1.08× | 0.85× |
| basic | Luau | 1.07× | 0.91× |
| luau_interp | Luau | 1.02× | 0.85× |
| compiler-physics | Luau | 0.67× | 0.57× |
| meteor | LuaJIT | 0.48× | 0.73× |
