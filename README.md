<h1 align="center">
  <img src="assets/opp-logo.svg" alt="O++" width="128" height="128">
</h1>

<p align="center">
  <strong>A Lua 5.5 interpreter and JIT compiler written in <a href="https://github.com/anomalyco/blood">Blood</a>.</strong>
</p>

<p align="center">
  <a href="#download">Download</a> · <a href="#build">Build</a> · <a href="#use-from-blood">Use from Blood</a> · <a href="#use-from-c-python-and-others">Use from C &amp; Python</a> · <a href="#speed">Speed</a> · <a href="#test">Test</a>
</p>

Embed O++ as a Blood package or load it as a C library from other languages. Code, commands, and file names spell it `opp`, since Blood and C names cannot contain `+`.

## Download

[Releases](https://github.com/lutvzn/oplusplus/releases) have the `opp` command for x86-64 processors with SSE4.2 and POPCNT, which nearly all since 2011 have:

| System | Needs |
|---|---|
| Linux | glibc 2.34: Ubuntu 22.04, Debian 12 or newer |
| Windows | Windows 10 or newer |
| Intel Mac | macOS 15 or newer |

```sh
tar xf opp-0.4.1-linux-x86_64.tar.gz
opp-0.4.1-linux-x86_64/opp script.lua
```

The Linux download also has the C library. Windows and Mac versions are new, and [differ in a few ways](https://oplusplus.org/docs/dev/platforms/).

## Build

Needs `blood` 0.0.25 and `clang`. `Containerfile` has everything but `blood` itself.

```sh
blood build cli --export-rt -o out/opp     # CLI with the options of lua, and -m to limit memory
bench/pgo.sh                   # profile-guided build of the CLI, for all processors since about 2011
blood build cabi --emit cdylib --emit-header out/opp.h -o out/libopp.so
```

`blood` itself builds for processors with AVX2. Set `BLOOD_CPU=x86-64-v2` for older ones, or `BLOOD_CPU=generic` for ARM64 processors before ARMv8.2. Decimal `%` uses FMA only where the processor has it, in either build.

## Use modules written in C

`require` loads modules written for Lua's C API, such as LPeg, LuaSocket, lua-cjson and LuaFileSystem. Compile them for Lua 5.5, with the headers in `native/lua` (`include` in the download) or your own, and put them where `package.cpath` looks:

```sh
clang -O2 -shared -fPIC -Inative/lua lfs.c -o lfs.so
LUA_CPATH="./?.so" opp script.lua
```

Not supported yet:

- Yielding across C calls (`lua_callk`, `lua_pcallk` and `lua_yieldk` with a continuation). Creating and resuming coroutines from C works.
- `io` files as C's `FILE*`, which `lfs.lock` and `lfs.setmode` want.
- Hooks set from C.

Modules that do much in each call run as fast as in PUC Lua. Each access to a Lua value costs more, so JSON encoding, for example, takes two to three times as long. A mistake in a C module can crash the process, as in any Lua.

A Blood program that depends on `native/` can load them too, if it is built with `--export-rt`.

## Run Lua 5.1 and LuaJIT programs

```sh
opp --lua51 script.lua
opp --luajit script.lua
```

Lua 5.1 mode brings back what later versions dropped, such as `setfenv`, `module`, `unpack`, `loadstring` and `arg`, prints `10 / 2` as `5`, and lets loops assign to their variable. LuaJIT mode has LuaJIT's syntax, `ffi`, `string.buffer`, `jit` with its profiler, and the options `-j`, `-O` and `-b`. Either also turns on when a script's first line names `lua5.1` or `luajit`, or when `opp` is called through a link with such a name. In Blood they are `vm.use_lua51()` and `vm.use_luajit()`, in C `opp_lua51(L)` and `opp_luajit(L)`.

What differs from Lua 5.1 and LuaJIT:

- `setfenv(0, t)` is for the whole program, not for one coroutine, and coroutines have no environment of their own.
- Some error messages are worded differently.
- LuaJIT's bytecode, `-jv`, `-jdump` and trace events are missing, as O++ has its own compiler.
- Modules written in C have to be built for Lua 5.5, also in this mode.

## Use from Blood

Depend on `lua/` (package `opp`). `lua/api.blood` is the interface and `lua/api_tests.blood` a complete example with a Blood function called from Lua.

```blood
let vm = opp.Vm.new()
let r = vm.eval("return 6 * 7", "=example")?   // r[0].as_int() == 42
```

Provide `opp.Native.Off` to only interpret. For machine code, also depend on `native/` (package `opp.native`) and provide `opp.native.X64`; `native/package.blood` says what your program has to allow for that, and `cli/` does it.

## How it gets fast

A function or loop that has run 40 times becomes x86-64 or ARM64 machine code (`lua/jit.blood`), on Linux, Windows and Macs; on other processors everything is interpreted. The busiest numbers of each innermost loop stay in CPU registers. The code of short functions and methods goes straight into the code that calls them, and a loop looks up the methods it uses only once. Hot loops are then recorded, through the calls they make, and compiled as a whole (`lua/trace.blood`): what stays the same is done once, before the loop. What the machine code does not cover, it hands to the interpreter one instruction at a time. Code memory is never writable and executable at once.

## Use from C, Python and others

```c
uint64_t L = opp_open();
if (opp_eval(L, src, src_len, name, name_len) >= 0) x = opp_to_integer(L, -1);
opp_close(L);
```

`opp_limit_memory(L, bytes)` keeps a script from using too much: it gets the error `not enough memory`, which it can catch.

`cabi/ffi.blood` documents each function. `tests/cabi.c` and `tests/cabi.py` are working examples, callbacks included.

## Test

```sh
git clone https://github.com/lua/lua ../lua && git -C ../lua checkout febad3d2
tests/run.sh ../lua
```

This compares O++ with that Lua in five ways, checks Lua 5.1 mode, then tests both interfaces:

- **Lua's own test suite**, in its portable mode. `tests/deviations.sed` lists the checks that are taken out, and why.
- **Real projects** (`tests/real.sh`): the test suites of 16 pure Lua projects, such as Penlight, luacheck, Fennel and Teal. Every test has to end the same way.
- **Random programs** (`tests/fuzz.sh`): new ones on every run. One that differs stays in `out/fuzz`; `SEED` and `COUNT` repeat or extend a run.
- **The benchmarks**, whose output has to match.
- **Lua 5.1 and LuaJIT modes**: `tests/lua51.lua` has to print what Lua 5.1.5 printed, and `luajit.lua`, `bit.lua`, `ffi.lua`, `callbacks.lua`, `buffer.lua`, `syntax.lua` and `rules.lua` in `tests` what LuaJIT did.
- **C modules**: `tests/cmod.c`, a module that uses most of Lua's C API, has to give the same results.

Each part runs on the normal build and on one that compiles everything the first time it runs, which finds mistakes in the machine code sooner. GitHub runs all of it on every push, and weekly.

[`notes`](notes) has what is good to know before changing something.

## Speed

There are 61 benchmarks that others wrote: 29 that LuaJIT's author collected for LuaJIT, and 32 of [Luau's](https://github.com/luau-lang/luau/tree/master/bench/tests). Those 32 are all of Luau's that run in Lua 5.5 and LuaJIT as they are; the others need Luau's own syntax or library. O++ has been tuned on LuaJIT's, and on a few of Luau's.

| Typical speed (median) | vs PUC Lua | vs LuaJIT |
|:--|--:|--:|
| All 61 | **4.7×** | **0.95×**: ahead in 19, level in 10, behind in 32 |
| LuaJIT's 29 | **4.9×** | **0.95×**: ahead in 9, level in 4, behind in 16 |
| Luau's 32 | **4.3×** | **0.96×**: ahead in 10, level in 6, behind in 16 |

O++ is faster than PUC Lua in all 61. Large numbers often come from loops where work disappears: O++ and LuaJIT do once what stays the same in every round, and don't create objects that nothing needs. Larger programs gain less.

[`bench/programs`](bench/programs) has 20 larger programs: 12 that work with well-known Lua libraries, and 8 ordinary ones. There O++ is typically 2.3× as fast as PUC Lua and 1.22× as fast as LuaJIT: ahead in 16, behind in 4. But we've looked for what slowed many of them down. On 15 other libraries, timed on 27 December 2026 before we had looked at any of them, with the code shortly before release 0.4.1, O++ was typically **1.09×** as fast as LuaJIT: from 2.93× (lua-bert) down to 0.52× (lua-graph). Expect something like that from your own programs. [`bench/programs.sh`](bench/programs.sh) measures their elapsed time.

![Bar chart of O++ speed compared with PUC Lua on 61 benchmarks: from 44.0× for array3d down to 1.39× for meteor.](assets/speed-dark.svg)

![Bar chart of O++ speed compared with LuaJIT on the same benchmarks: from 3.18× for fixpoint-fact down to 0.41× for sieve.](assets/speed-luajit-dark.svg)

The values are the CPU cycles used by PUC Lua 5.5.1 (`-O2`) or LuaJIT 2.1 divided by those used by O++, the median of 5 runs (3 for PUC Lua) on an Intel Core i7-13620H. This is release 0.4.1. Next to LuaJIT, O++ runs in LuaJIT mode. Small files in [`bench/compat`](bench/compat) add what the benchmarks need and an engine lacks, such as the `bit` library for Lua 5.5.

[`bench/luajit.sh`](bench/luajit.sh) and [`bench/luau.sh`](bench/luau.sh) download the benchmarks and measure wall time. [`bench/run.sh`](bench/run.sh) does so for O++'s own small ones, which are not counted here. `bench/chart.py` draws the charts from this table.

<details>
<summary>Benchmark values</summary>

| Benchmark | From | vs PUC Lua | vs LuaJIT |
|:--|:--|--:|--:|
| array3d | LuaJIT | 44.0× | 1.34× |
| mandelbrot-bit | LuaJIT | 30.8× | 0.93× |
| spectral-norm | LuaJIT | 30.6× | 0.95× |
| spectral-norm | Luau | 25.9× | 0.92× |
| nbody | LuaJIT | 25.5× | 1.71× |
| recursive-fib | LuaJIT | 14.4× | 1.01× |
| scimark-fft | LuaJIT | 14.3× | 0.84× |
| matrixmult | Luau | 13.6× | 0.99× |
| n-body | Luau | 11.7× | 0.85× |
| scimark-lu | LuaJIT | 11.6× | 0.91× |
| scimark-sor | LuaJIT | 11.3× | 0.94× |
| ray | LuaJIT | 10.8× | 0.78× |
| mandel | Luau | 10.1× | 0.89× |
| mandelbrot | LuaJIT | 9.69× | 1.00× |
| scimark | Luau | 8.52× | 0.64× |
| fixpoint-fact | Luau | 7.27× | 3.18× |
| nsieve-bit-fp | LuaJIT | 6.51× | 1.02× |
| recursive-ack | LuaJIT | 6.36× | 0.83× |
| fannkuch | Luau | 6.13× | 0.89× |
| partialsums | LuaJIT | 5.83× | 0.86× |
| trig | Luau | 5.68× | 0.74× |
| 3d-raytrace | Luau | 5.63× | 0.81× |
| 3d-morph | Luau | 5.50× | 1.15× |
| math-partial-sums | Luau | 5.42× | 0.94× |
| life | Luau | 5.25× | 0.67× |
| queen | Luau | 4.97× | 1.01× |
| fannkuch | LuaJIT | 4.87× | 1.05× |
| euler14-bit | LuaJIT | 4.86× | 1.19× |
| 3d-cube | Luau | 4.82× | 1.37× |
| basic | Luau | 4.80× | 0.71× |
| nsieve-bit | LuaJIT | 4.68× | 1.02× |
| chameneos | LuaJIT | 4.66× | 0.95× |
| scimark-sparse | LuaJIT | 4.58× | 1.09× |
| tictactoe | Luau | 4.35× | 1.25× |
| richards | Luau | 4.33× | 0.89× |
| fannkuch-redux | Luau | 4.16× | 0.88× |
| md5 | LuaJIT | 3.99× | 0.93× |
| coroutine-ring | LuaJIT | 3.88× | 1.09× |
| controlflow-recursive | Luau | 3.68× | 1.03× |
| heapsort | Luau | 3.53× | 1.02× |
| binary-trees | Luau | 3.40× | 1.26× |
| k-nucleotide | LuaJIT | 3.32× | 0.95× |
| raytrace | Luau | 3.17× | 0.71× |
| sum-file | LuaJIT | 3.12× | 1.26× |
| nsieve | LuaJIT | 3.03× | 0.95× |
| http | Luau | 2.96× | 0.98× |
| regex | Luau | 2.91× | 1.51× |
| luau_interp | Luau | 2.85× | 1.97× |
| pidigits-nogmp | LuaJIT | 2.79× | 0.93× |
| ack | Luau | 2.69× | 0.80× |
| binary-trees | LuaJIT | 2.65× | 0.93× |
| cdx | Luau | 2.32× | 0.65× |
| fasta | LuaJIT | 2.29× | 0.91× |
| typeset | Luau | 2.22× | 0.98× |
| series | LuaJIT | 2.01× | 0.90× |
| air | Luau | 1.90× | 1.29× |
| qt | Luau | 1.86× | 1.64× |
| compiler-physics | Luau | 1.56× | 1.24× |
| sieve | Luau | 1.48× | 0.41× |
| revcomp | LuaJIT | 1.41× | 1.13× |
| meteor | LuaJIT | 1.39× | 1.31× |

</details>

## Known limits

- Modules written in C cannot be loaded through `libopp`, or in the playground.
- When the system itself runs out of memory, the process ends. Lua can only catch a limit that you set (`-m`, `Vm.limit_memory`, `opp_limit_memory`). It counts what scripts hold, so the process takes somewhat more.
- The collector works in small steps, but some parts still happen in one go: weak tables, finalizers and long texts. With
  hundreds of thousands of those, a program can pause for tens of milliseconds.
- Each interpreter reserves about 240 MB of address space, not memory, so it does not start under a lower `ulimit -v`. `--no-res` reserves none, except 32 MB once there is machine code, and `--res size` another amount in megabytes; in Blood that is `Vm.with_reserve(bytes)`.
- FreeBSD support is experimental: x86-64 only, and [built from source](https://oplusplus.org/docs/dev/platforms/#freebsd-experimental) with [bellhyve's FreeBSD port of Blood](https://github.com/bellhyve/blood/tree/freebsd).
- Windows and Intel Macs are new, and only have the command. [What differs there](https://oplusplus.org/docs/dev/platforms/).
- ARM64 is new too: O++ [works there](https://oplusplus.org/docs/dev/platforms/#arm64) on Linux, Windows and Macs, but has to be built from source.
- `%Z` in `os.date` prints an offset.

## License

MIT, see `LICENSE`. O++ follows the design of [PUC Lua](https://www.lua.org), which has the same license, so its copyright notice is included. Decimal numbers are printed with [Russ Cox's method](https://research.swtch.com/fp), under the license in `LICENSE-fpfmt`.

O++ runs on FreeBSD thanks to [bellhyve](https://github.com/bellhyve), who ported Blood to it and maintains [the fork](https://github.com/bellhyve/blood/tree/freebsd) and [its packages](https://github.com/bellhyve/blood-freebsd-port).
