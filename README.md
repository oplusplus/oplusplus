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

[Releases](https://github.com/lutvzn/oplusplus/releases) have the `opp` command for ARM64 processors, and for x86-64 ones with SSE4.2 and POPCNT, which nearly all since 2011 have:

| System | Needs |
|---|---|
| Linux | glibc 2.34: Ubuntu 22.04, Debian 12 or newer |
| Windows | Windows 10 or newer, on ARM64 Windows 11 |
| Mac | macOS 15 or newer |

```sh
tar xf opp-0.5-linux-x86_64.tar.gz
opp-0.5-linux-x86_64/opp script.lua
```

The Linux downloads also have the C library. Windows, Mac and ARM64 versions are new, and [differ in a few ways](https://oplusplus.org/docs/dev/platforms/).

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
| x86-64, all 61 | **4.6×** | **0.95×**: ahead in 20, level in 8, behind in 33 |
| x86-64, LuaJIT's 29 | **4.6×** | **0.95×**: ahead in 9, level in 4, behind in 16 |
| x86-64, Luau's 32 | **4.4×** | **0.94×**: ahead in 11, level in 4, behind in 17 |
| ARM64, all 61 | **3.5×** | **0.90×**: ahead in 18, level in 7, behind in 36 |

O++ is faster than PUC Lua in all 61 on x86-64, and in all 61 on ARM64. Large numbers often come from loops where work disappears: O++ and LuaJIT do once what stays the same in every round, and don't create objects that nothing needs. Larger programs gain less.

[`bench/programs`](bench/programs) has 20 larger programs: 12 that work with well-known Lua libraries, and 8 ordinary ones. There O++ is typically 2.2× as fast as PUC Lua and 1.21× as fast as LuaJIT on x86-64: ahead in 16, behind in 4. But we've looked for what slowed many of them down. On 15 other libraries, timed on 27 December 2026 before we had looked at any of them, with the code shortly before release 0.4.1, O++ was typically **1.09×** as fast as LuaJIT: from 2.93× (lua-bert) down to 0.52× (lua-graph). Expect something like that from your own programs. [`bench/programs.sh`](bench/programs.sh) measures their elapsed time.

![Bar chart of O++ speed on x86-64 compared with PUC Lua on 61 benchmarks: from 43.7× for array3d down to 1.41× for meteor.](assets/speed-dark.svg)

![Bar chart of O++ speed on x86-64 compared with LuaJIT on the same benchmarks: from 3.25× for fixpoint-fact down to 0.65× for sieve.](assets/speed-luajit-dark.svg)

The x86-64 values are the CPU cycles used by PUC Lua 5.5.1 (`-O2`) or LuaJIT 2.1 divided by those used by O++, the median of 5 runs (3 for PUC Lua) on an Intel Core i7-13620H. The ARM64 ones compare elapsed time, the median of 5 runs on one of GitHub's Linux machines (ARM Neoverse V3). On those with their other processor, a Neoverse N2, O++ was typically at 0.87× of LuaJIT, tried shortly before the release. This is release 0.5. Next to LuaJIT, O++ runs in LuaJIT mode. Small files in [`bench/compat`](bench/compat) add what the benchmarks need and an engine lacks, such as the `bit` library for Lua 5.5.

[`bench/luajit.sh`](bench/luajit.sh) and [`bench/luau.sh`](bench/luau.sh) download the benchmarks and measure wall time. [`bench/run.sh`](bench/run.sh) does so for O++'s own small ones, which are not counted here. `bench/chart.py` draws the charts from this table.

<details>
<summary>Benchmark values</summary>

| Benchmark | From | x86-64 vs PUC Lua | x86-64 vs LuaJIT | ARM64 vs PUC Lua | ARM64 vs LuaJIT |
|:--|:--|--:|--:|--:|--:|
| array3d | LuaJIT | 43.7× | 1.34× | 26.8× | 0.86× |
| mandelbrot-bit | LuaJIT | 30.9× | 0.95× | 23.9× | 0.97× |
| spectral-norm | LuaJIT | 30.8× | 0.96× | 21.5× | 0.91× |
| spectral-norm | Luau | 25.8× | 0.93× | 17.9× | 1.00× |
| nbody | LuaJIT | 25.5× | 1.69× | 14.8× | 1.36× |
| recursive-fib | LuaJIT | 14.4× | 1.03× | 9.23× | 0.99× |
| scimark-fft | LuaJIT | 13.9× | 0.86× | 10.3× | 0.95× |
| matrixmult | Luau | 13.6× | 1.02× | 9.58× | 0.84× |
| n-body | Luau | 12.2× | 0.85× | 7.48× | 0.71× |
| scimark-lu | LuaJIT | 11.6× | 0.90× | 10.0× | 0.83× |
| scimark-sor | LuaJIT | 11.5× | 0.95× | 8.27× | 1.31× |
| ray | LuaJIT | 10.7× | 0.77× | 8.44× | 0.93× |
| mandel | Luau | 10.4× | 0.88× | 6.64× | 0.71× |
| mandelbrot | LuaJIT | 9.59× | 1.01× | 5.82× | 1.02× |
| scimark | Luau | 8.71× | 0.72× | 7.28× | 0.63× |
| life | Luau | 7.38× | 0.93× | 5.15× | 0.61× |
| fixpoint-fact | Luau | 7.34× | 3.25× | 5.12× | 2.48× |
| nsieve-bit-fp | LuaJIT | 6.51× | 1.04× | 4.32× | 1.05× |
| recursive-ack | LuaJIT | 6.41× | 0.83× | 3.30× | 0.44× |
| fannkuch | Luau | 6.15× | 0.89× | 5.80× | 0.76× |
| partialsums | LuaJIT | 5.88× | 0.86× | 3.58× | 0.89× |
| 3d-raytrace | Luau | 5.65× | 0.81× | 4.12× | 0.66× |
| trig | Luau | 5.62× | 0.73× | 3.56× | 0.73× |
| 3d-morph | Luau | 5.52× | 1.15× | 4.02× | 0.93× |
| math-partial-sums | Luau | 5.26× | 0.94× | 3.69× | 0.89× |
| queen | Luau | 5.02× | 1.02× | 4.35× | 0.57× |
| euler14-bit | LuaJIT | 4.87× | 1.15× | 3.06× | 0.81× |
| 3d-cube | Luau | 4.73× | 1.35× | 3.48× | 1.70× |
| basic | Luau | 4.73× | 0.68× | 3.37× | 0.74× |
| chameneos | LuaJIT | 4.64× | 0.94× | 2.67× | 0.74× |
| nsieve-bit | LuaJIT | 4.63× | 1.03× | 2.99× | 0.71× |
| scimark-sparse | LuaJIT | 4.61× | 1.09× | 3.35× | 1.11× |
| richards | Luau | 4.45× | 0.88× | 4.43× | 0.84× |
| tictactoe | Luau | 4.36× | 1.25× | 4.92× | 1.04× |
| fannkuch | LuaJIT | 4.13× | 1.00× | 4.34× | 0.85× |
| coroutine-ring | LuaJIT | 4.04× | 1.15× | 2.64× | 0.87× |
| md5 | LuaJIT | 3.99× | 0.92× | 2.49× | 0.79× |
| fannkuch-redux | Luau | 3.81× | 0.93× | 3.72× | 0.73× |
| controlflow-recursive | Luau | 3.67× | 1.04× | 3.11× | 1.09× |
| heapsort | Luau | 3.58× | 0.95× | 3.55× | 1.10× |
| binary-trees | Luau | 3.49× | 1.27× | 3.77× | 1.37× |
| k-nucleotide | LuaJIT | 3.37× | 0.94× | 3.33× | 0.90× |
| raytrace | Luau | 3.19× | 0.70× | 2.52× | 0.97× |
| sum-file | LuaJIT | 3.16× | 1.29× | 2.42× | 1.21× |
| nsieve | LuaJIT | 3.12× | 0.94× | 2.98× | 0.82× |
| pidigits-nogmp | LuaJIT | 3.12× | 0.95× | 2.67× | 0.88× |
| cdx | Luau | 3.12× | 0.89× | 2.68× | 0.82× |
| http | Luau | 3.06× | 1.03× | 2.45× | 0.79× |
| luau_interp | Luau | 2.88× | 2.02× | 2.59× | 2.55× |
| regex | Luau | 2.88× | 1.45× | 2.44× | 1.27× |
| binary-trees | LuaJIT | 2.72× | 0.95× | 2.94× | 0.98× |
| ack | Luau | 2.68× | 0.80× | 2.61× | 0.74× |
| sieve | Luau | 2.34× | 0.65× | 1.70× | 0.63× |
| fasta | LuaJIT | 2.33× | 0.94× | 2.27× | 0.94× |
| typeset | Luau | 2.32× | 1.05× | 2.42× | 1.22× |
| series | LuaJIT | 2.00× | 0.90× | 1.73× | 0.87× |
| air | Luau | 1.95× | 1.31× | 1.96× | 1.23× |
| qt | Luau | 1.85× | 1.00× | 1.79× | 1.58× |
| compiler-physics | Luau | 1.54× | 1.18× | 1.52× | 1.27× |
| revcomp | LuaJIT | 1.42× | 1.14× | 1.45× | 1.00× |
| meteor | LuaJIT | 1.41× | 1.32× | 1.33× | 1.70× |

</details>

## Known limits

- Modules written in C cannot be loaded through `libopp`, or in the playground.
- When the system itself runs out of memory, the process ends. Lua can only catch a limit that you set (`-m`, `Vm.limit_memory`, `opp_limit_memory`). It counts what scripts hold, so the process takes somewhat more.
- The collector works in small steps, but some parts still happen in one go: weak tables, finalizers and long texts. With
  hundreds of thousands of those, a program can pause for tens of milliseconds.
- Each interpreter reserves about 240 MB of address space, not memory, so it does not start under a lower `ulimit -v`. `--no-res` reserves none, except 32 MB once there is machine code, and `--res size` another amount in megabytes; in Blood that is `Vm.with_reserve(bytes)`.
- FreeBSD support is experimental: x86-64 only, and [built from source](https://oplusplus.org/docs/dev/platforms/#freebsd-experimental) with [bellhyve's FreeBSD port of Blood](https://github.com/bellhyve/blood/tree/freebsd).
- Windows and Intel Macs are new, and only have the command. [What differs there](https://oplusplus.org/docs/dev/platforms/).
- ARM64 is new too: O++ [works there](https://oplusplus.org/docs/dev/platforms/#arm64) on Linux, Windows and Macs, but was only tested on GitHub's machines.
- `%Z` in `os.date` prints an offset.

## License

MIT, see `LICENSE`. O++ follows the design of [PUC Lua](https://www.lua.org), which has the same license, so its copyright notice is included. Decimal numbers are printed with [Russ Cox's method](https://research.swtch.com/fp), under the license in `LICENSE-fpfmt`.

O++ runs on FreeBSD thanks to [bellhyve](https://github.com/bellhyve), who ported Blood to it and maintains [the fork](https://github.com/bellhyve/blood/tree/freebsd) and [its packages](https://github.com/bellhyve/blood-freebsd-port).
