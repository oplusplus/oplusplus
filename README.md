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

With [Homebrew](https://brew.sh) on Macs and Linux, or [Scoop](https://scoop.sh) on Windows, which also update it later:

```sh
brew install lutvzn/tap/oplusplus

scoop bucket add oplusplus https://github.com/lutvzn/scoop-bucket
scoop install oplusplus/oplusplus
```

Linux has packages, too, which also install the C library:

```sh
sudo apt install ./oplusplus_0.7_amd64.deb          # Debian, Ubuntu
sudo dnf install ./oplusplus-0.7-1.x86_64.rpm       # Fedora, AlmaLinux
opp script.lua
```

The other downloads are archives to unpack: `opp-0.7-…`. Windows, Mac and ARM64 versions are new, and [differ in a few ways](https://oplusplus.org/docs/dev/platforms/).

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

## Run Lua 5.1, LuaJIT and Luau programs

```sh
opp --lua51 script.lua
opp --luajit script.lua
```

Lua 5.1 mode brings back what later versions dropped, such as `setfenv`, `module`, `unpack`, `loadstring` and `arg`, prints `10 / 2` as `5`, and lets loops assign to their variable. LuaJIT mode has LuaJIT's syntax, `ffi`, `string.buffer`, `jit` with its profiler, and the options `-j`, `-O` and `-b`. Either also turns on when a script's first line names `lua5.1` or `luajit`, or when `opp` is called through a link with such a name. In Blood they are `vm.use_lua51()` and `vm.use_luajit()`, in C `opp_lua51(L)` and `opp_luajit(L)`.

Luau mode (`opp --luau`, or any file that ends in `.luau`) runs programs written for [Luau](https://luau.org) 0.751: its syntax, its library with `buffer` and `vector`, and types, which it reads but doesn't check. In Blood it is `vm.use_luau()`, in C `opp_luau(L)`. [What differs](https://oplusplus.org/docs/guides/luau/).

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

There are 61 benchmarks that others wrote: 29 that LuaJIT's author collected for LuaJIT, and 32 of [Luau's](https://github.com/luau-lang/luau/tree/master/bench/tests). Those 32 are all of Luau's that run in Lua 5.5 and LuaJIT as they are; the others need Luau's own syntax or library. O++ has been tuned on LuaJIT's, and on several of Luau's.

| Typical speed (median) | vs PUC Lua | vs LuaJIT | vs Luau with its compiler, 57 of them |
|:--|--:|--:|--:|
| x86-64, all 61 | **4.6×** | **0.97×**: ahead in 22, level in 10, behind in 29 | **1.70×**: ahead in 50, level in 1, behind in 6 |
| x86-64, LuaJIT's 29 | **4.7×** | **0.97×**: ahead in 10, level in 5, behind in 14 | **1.94×**: ahead in 22, level in 0, behind in 3 |
| x86-64, Luau's 32 | **4.1×** | **0.98×**: ahead in 12, level in 5, behind in 15 | **1.52×**: ahead in 28, level in 1, behind in 3 |
| ARM64, all 61 | **3.5×** | **0.90×**: ahead in 19, level in 5, behind in 37 | **1.77×**: ahead in 50, level in 2, behind in 5 |

O++ is faster than PUC Lua in all 61 on x86-64, and in all 61 on ARM64. Large numbers often come from loops where work disappears: O++ and LuaJIT do once what stays the same in every round, and don't create objects that nothing needs. Larger programs gain less.

[`bench/programs`](bench/programs) has 20 larger programs: 12 that work with well-known Lua libraries, and 8 ordinary ones. There O++ is typically 2.1× as fast as PUC Lua and 1.23× as fast as LuaJIT on x86-64: ahead in 16, level in 0, behind in 4. But we've looked for what slowed many of them down. On 15 other libraries, timed on 27 December 2026 before we had looked at any of them, with the code shortly before release 0.4.1, O++ was typically **1.09×** as fast as LuaJIT: from 2.93× (lua-bert) down to 0.52× (lua-graph). Expect something like that from your own programs. [`bench/programs.sh`](bench/programs.sh) measures their elapsed time.

![Bar chart of O++ speed on x86-64 compared with PUC Lua on 61 benchmarks: from 49.4× for array3d down to 1.42× for meteor.](assets/speed-dark.svg)

![Bar chart of O++ speed on x86-64 compared with LuaJIT on the same benchmarks: from 3.25× for fixpoint-fact down to 0.65× for sieve.](assets/speed-luajit-dark.svg)

The x86-64 values are the CPU cycles used by PUC Lua 5.5.1 (`-O2`) or LuaJIT 2.1 divided by those used by O++, the median of 5 runs (3 for PUC Lua) on an Intel Core i7-13620H. The ARM64 ones compare elapsed time, the median of 5 runs on one of GitHub's Linux machines (ARM Neoverse N2). On those with their other processor, a Neoverse V3, O++ was typically at 0.92× of LuaJIT, measured shortly before release 0.6. This is release 0.7. Next to LuaJIT, O++ runs in LuaJIT mode. Luau 0.751 (`-O2 --codegen`, its own compiler) and O++ in Luau mode run the same files, the median of 5 runs, measured in the same way; three benchmarks that read their input and one that prints times are left out there. Small files in [`bench/compat`](bench/compat) add what the benchmarks need and an engine lacks, such as the `bit` library for Lua 5.5.

[`bench/luajit.sh`](bench/luajit.sh) and [`bench/luau.sh`](bench/luau.sh) download the benchmarks and measure wall time. [`bench/vs-luau.py`](bench/vs-luau.py) compares with Luau. [`bench/run.sh`](bench/run.sh) does so for O++'s own small ones, which are not counted here. `bench/chart.py` draws the charts from this table.

<details>
<summary>Benchmark values</summary>

| Benchmark | From | x86-64 vs PUC Lua | x86-64 vs LuaJIT | x86-64 vs Luau | ARM64 vs PUC Lua | ARM64 vs LuaJIT | ARM64 vs Luau |
|:--|:--|--:|--:|--:|--:|--:|--:|
| array3d | LuaJIT | 49.4× | 1.50× | 20.3× | 28.5× | 0.93× | 15.8× |
| mandelbrot-bit | LuaJIT | 31.1× | 0.96× | 16.3× | 27.7× | 0.92× | 16.7× |
| spectral-norm | LuaJIT | 30.8× | 0.96× | 2.20× | 18.9× | 0.98× | 2.79× |
| spectral-norm | Luau | 25.7× | 0.93× | 2.09× | 15.6× | 1.06× | 2.49× |
| nbody | LuaJIT | 25.3× | 1.73× | 4.93× | 14.0× | 1.58× | 4.90× |
| recursive-fib | LuaJIT | 14.5× | 1.07× | 8.67× | 10.1× | 1.26× | 7.57× |
| scimark-fft | LuaJIT | 13.9× | 0.85× | 1.94× | 8.26× | 0.69× | 2.53× |
| matrixmult | Luau | 13.9× | 1.02× | 5.72× | 8.50× | 0.78× | 6.80× |
| n-body | Luau | 11.9× | 0.86× | 2.31× | 6.76× | 0.73× | 2.31× |
| scimark-lu | LuaJIT | 11.6× | 0.90× | 3.37× | 8.67× | 0.69× | 4.51× |
| scimark-sor | LuaJIT | 11.5× | 0.95× | 3.77× | 9.61× | 1.30× | 5.32× |
| ray | LuaJIT | 10.7× | 0.77× | 2.77× | 7.49× | 0.93× | 3.07× |
| mandel | Luau | 9.75× | 0.99× | 2.55× | 6.79× | 0.73× | 2.58× |
| mandelbrot | LuaJIT | 9.62× | 1.01× | 1.52× | 6.92× | 0.98× | 1.55× |
| scimark | Luau | 8.76× | 0.74× | 2.51× | 6.13× | 0.55× | 3.23× |
| fixpoint-fact | Luau | 7.48× | 3.25× | 1.47× | 5.40× | 2.43× | 1.25× |
| life | Luau | 6.71× | 0.85× | 1.81× | 5.00× | 0.62× | 3.19× |
| nsieve-bit-fp | LuaJIT | 6.47× | 1.04× | 1.40× | 4.86× | 1.01× | 1.19× |
| recursive-ack | LuaJIT | 6.39× | 0.83× | 1.90× | 4.48× | 0.61× | 1.66× |
| fannkuch | Luau | 6.18× | 0.90× | 1.42× | 5.59× | 0.69× | 1.42× |
| partialsums | LuaJIT | 6.02× | 0.86× | 0.91× | 3.98× | 0.76× | 0.85× |
| 3d-raytrace | Luau | 5.74× | 0.82× | 1.57× | 3.58× | 0.64× | 1.77× |
| 3d-morph | Luau | 5.56× | 1.16× | 1.48× | 4.47× | 0.89× | 1.44× |
| math-partial-sums | Luau | 5.48× | 0.97× | 1.00× | 4.12× | 0.93× | 0.99× |
| trig | Luau | 5.46× | 0.75× | 1.43× | 3.72× | 0.75× | 1.14× |
| queen | Luau | 5.03× | 1.02× | 1.90× | 4.29× | 0.79× | 2.26× |
| euler14-bit | LuaJIT | 4.84× | 1.17× | 17.1× | 3.00× | 0.84× | 12.1× |
| chameneos | LuaJIT | 4.68× | 0.95× | 1.81× | 2.92× | 0.76× | 1.47× |
| basic | Luau | 4.66× | 0.69× | 2.58× | 3.20× | 0.70× | 2.09× |
| nsieve-bit | LuaJIT | 4.65× | 1.03× | 0.60× | 2.69× | 0.71× | 0.50× |
| scimark-sparse | LuaJIT | 4.59× | 1.09× | 1.85× | 3.09× | 1.08× | 2.27× |
| 3d-cube | Luau | 4.41× | 1.33× | 1.41× | 3.12× | 1.49× | 1.53× |
| tictactoe | Luau | 4.34× | 1.25× | 1.28× | 4.98× | 0.97× | 1.34× |
| fannkuch | LuaJIT | 4.13× | 1.00× | 1.55× | 4.26× | 0.76× | 1.85× |
| coroutine-ring | LuaJIT | 4.07× | 1.18× | 1.45× | 2.87× | 0.85× | 1.54× |
| md5 | LuaJIT | 4.05× | 0.93× | 0.94× | 2.68× | 0.81× | 1.09× |
| richards | Luau | 3.88× | 0.91× | 3.29× | 3.55× | 0.90× | 3.51× |
| controlflow-recursive | Luau | 3.85× | 1.05× | 2.24× | 2.74× | 1.04× | 1.80× |
| fannkuch-redux | Luau | 3.81× | 0.93× | 1.54× | 3.49× | 0.66× | 1.81× |
| binary-trees | Luau | 3.60× | 1.34× | 1.70× | 3.84× | 1.32× | 1.97× |
| heapsort | Luau | 3.57× | 0.96× | 1.61× | 3.20× | 1.05× | 1.68× |
| k-nucleotide | LuaJIT | 3.50× | 0.97× | – | 3.12× | 0.85× | – |
| sum-file | LuaJIT | 3.36× | 1.35× | – | 2.52× | 1.14× | – |
| raytrace | Luau | 3.29× | 0.73× | 1.10× | 2.40× | 0.92× | 1.19× |
| cdx | Luau | 3.24× | 0.95× | 1.17× | 2.98× | 0.84× | 1.16× |
| nsieve | LuaJIT | 3.16× | 0.96× | 2.87× | 2.91× | 0.82× | 3.84× |
| pidigits-nogmp | LuaJIT | 3.13× | 0.95× | 3.55× | 3.01× | 0.90× | 3.06× |
| http | Luau | 3.09× | 1.05× | 1.50× | 2.47× | 0.83× | 1.33× |
| regex | Luau | 3.03× | 1.44× | 1.31× | 2.14× | 1.07× | 1.32× |
| binary-trees | LuaJIT | 2.96× | 1.03× | 1.58× | 3.10× | 0.97× | 1.80× |
| luau_interp | Luau | 2.90× | 2.02× | 1.37× | 2.14× | 2.48× | 1.12× |
| ack | Luau | 2.68× | 0.81× | 1.74× | 2.34× | 0.69× | 1.27× |
| typeset | Luau | 2.39× | 1.12× | 1.10× | 2.23× | 1.19× | 1.56× |
| sieve | Luau | 2.36× | 0.65× | 0.80× | 1.94× | 0.61× | 0.81× |
| fasta | LuaJIT | 2.34× | 0.94× | 2.25× | 2.31× | 0.84× | 1.94× |
| air | Luau | 2.08× | 1.30× | 1.92× | 1.76× | 1.06× | 1.59× |
| series | LuaJIT | 2.00× | 0.90× | – | 1.83× | 0.78× | – |
| qt | Luau | 1.92× | 1.02× | 0.77× | 1.67× | 1.69× | 0.86× |
| compiler-physics | Luau | 1.65× | 1.32× | 0.88× | 1.57× | 1.24× | 0.77× |
| revcomp | LuaJIT | 1.46× | 1.13× | – | 1.48× | 1.11× | – |
| meteor | LuaJIT | 1.42× | 1.33× | 1.19× | 1.02× | 1.23× | 0.98× |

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
- `%Z` in `os.date` prints an offset in the browser.

## License

MIT, see `LICENSE`. O++ follows the design of [PUC Lua](https://www.lua.org), which has the same license, so its copyright notice is included. Decimal numbers are printed with [Russ Cox's method](https://research.swtch.com/fp), under the license in `LICENSE-fpfmt`.

O++ runs on FreeBSD thanks to [bellhyve](https://github.com/bellhyve), who ported Blood to it and maintains [the fork](https://github.com/bellhyve/blood/tree/freebsd) and [its packages](https://github.com/bellhyve/blood-freebsd-port).
