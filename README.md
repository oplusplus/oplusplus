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

[Releases](https://github.com/oplusplus/oplusplus/releases) have the `opp` command for ARM64 processors, and for x86-64 ones with SSE4.2 and POPCNT, which nearly all since 2011 have:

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
sudo apt install ./oplusplus_0.8_amd64.deb          # Debian, Ubuntu
sudo dnf install ./oplusplus-0.8-1.x86_64.rpm       # Fedora, AlmaLinux
opp script.lua
```

The other downloads are archives to unpack: `opp-0.8-…`. Windows, Mac and ARM64 versions are new, and [differ in a few ways](https://oplusplus.org/docs/dev/platforms/).

## Build

Needs `blood` 0.0.30 and `clang`. `Containerfile` has everything but `blood` itself.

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

## Write O++ programs

O++ is becoming a language of its own, on top of Lua 5.5. Its files end in `.opp`. Lua 5.5 scripts run as they are and only need another name:

```sh
mv main.lua main.opp
opp main.opp
opp --opp main.lua      # the same without another name, also for -e and standard input
```

This is a preview: details can still change. It adds `a ?? b` (`b` if `a` is nil), `a?.b` (nil if `a` is nil), short functions, `+=` and the like, `continue`, default values for parameters, and 15 functions such as `table.map`, `string.split` and `math.clamp`:

```lua
local function names(users, fallback = "anonymous")
  local result, count = {}, 0
  for _, user in ipairs(users) do
    if user.hidden then continue end
    count += 1
    result[count] = user.profile?.name ?? fallback
  end
  return table.map(result, name -> name:trim())
end
```

The documentation has [the whole language](https://oplusplus.org/docs/guides/opp/), [the library](https://oplusplus.org/docs/guides/library/) and [what to know when moving from Lua](https://oplusplus.org/docs/guides/from-lua/).

`require` also finds `.opp` files in the program's folder. In Blood this mode is `vm.use_opp()`, in C `opp_opp(L)`, and the playground has it too.

Three tools for O++ and Lua 5.5 files are part of `opp` ([more about them](https://oplusplus.org/docs/guides/tools/)):

```sh
opp --check             # finds mistakes without running the program, also as JSON
opp --test              # runs the tests in files that end in _test.opp
opp --fmt .             # sets the spacing
```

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
| x86-64, all 61 | **4.7×** | **1.00×**: ahead in 22, level in 14, behind in 25 | **1.77×**: ahead in 50, level in 2, behind in 5 |
| x86-64, LuaJIT's 29 | **4.7×** | **1.00×**: ahead in 10, level in 7, behind in 12 | **2.14×**: ahead in 22, level in 1, behind in 2 |
| x86-64, Luau's 32 | **4.1×** | **0.99×**: ahead in 12, level in 7, behind in 13 | **1.59×**: ahead in 28, level in 1, behind in 3 |
| ARM64, all 61 | **3.5×** | **0.91×**: ahead in 19, level in 5, behind in 37 | **1.81×**: ahead in 50, level in 2, behind in 5 |

O++ is faster than PUC Lua in all 61 on x86-64, and in all 61 on ARM64. Large numbers often come from loops where work disappears: O++ and LuaJIT do once what stays the same in every round, and don't create objects that nothing needs. Larger programs gain less.

[`bench/programs`](bench/programs) has 20 larger programs: 12 that work with well-known Lua libraries, and 8 ordinary ones. There O++ is typically 2.1× as fast as PUC Lua and 1.32× as fast as LuaJIT on x86-64: ahead in 17, level in 0, behind in 3. But we've looked for what slowed many of them down. On 15 other libraries, timed on 27 December 2026 before we had looked at any of them, with the code shortly before release 0.4.1, O++ was typically **1.09×** as fast as LuaJIT: from 2.93× (lua-bert) down to 0.52× (lua-graph). Expect something like that from your own programs. [`bench/programs.sh`](bench/programs.sh) measures their elapsed time.

![Bar chart of O++ speed on x86-64 compared with PUC Lua on 61 benchmarks: from 51.0× for array3d down to 1.42× for meteor.](assets/speed-dark.svg)

![Bar chart of O++ speed on x86-64 compared with LuaJIT on the same benchmarks: from 3.30× for fixpoint-fact down to 0.76× for basic.](assets/speed-luajit-dark.svg)

The x86-64 values are the CPU cycles used by PUC Lua 5.5.1 (`-O2`) or LuaJIT 2.1 divided by those used by O++, the median of 5 runs (3 for PUC Lua) on an Intel Core i7-13620H. The ARM64 ones compare elapsed time, the median of 5 runs (3 for PUC Lua) on one of GitHub's Linux machines (ARM Neoverse N2). On those with their other processor, a Neoverse V3, O++ was typically at 0.92× of LuaJIT, measured shortly before release 0.6. This is release 0.8. Next to LuaJIT, O++ runs in LuaJIT mode. Luau 0.751 (`-O2 --codegen`, its own compiler) and O++ in Luau mode run the same files, the median of 5 runs, measured in the same way; three benchmarks that read their input and one that prints times are left out there. Small files in [`bench/compat`](bench/compat) add what the benchmarks need and an engine lacks, such as the `bit` library for Lua 5.5.

[`bench/luajit.sh`](bench/luajit.sh) and [`bench/luau.sh`](bench/luau.sh) download the benchmarks and measure wall time. [`bench/vs-luau.py`](bench/vs-luau.py) compares with Luau. [`bench/run.sh`](bench/run.sh) does so for O++'s own small ones, which are not counted here. `bench/chart.py` draws the charts from this table.

<details>
<summary>Benchmark values</summary>

| Benchmark | From | x86-64 vs PUC Lua | x86-64 vs LuaJIT | x86-64 vs Luau | ARM64 vs PUC Lua | ARM64 vs LuaJIT | ARM64 vs Luau |
|:--|:--|--:|--:|--:|--:|--:|--:|
| array3d | LuaJIT | 51.0× | 1.59× | 21.7× | 29.8× | 0.96× | 16.0× |
| spectral-norm | LuaJIT | 31.5× | 1.01× | 2.31× | 19.3× | 0.95× | 2.81× |
| mandelbrot-bit | LuaJIT | 31.4× | 0.97× | 16.4× | 27.9× | 0.91× | 17.5× |
| spectral-norm | Luau | 26.9× | 0.98× | 2.20× | 16.0× | 1.03× | 2.52× |
| nbody | LuaJIT | 25.6× | 1.75× | 5.00× | 13.8× | 1.59× | 4.91× |
| recursive-fib | LuaJIT | 14.6× | 1.03× | 8.74× | 9.88× | 1.25× | 7.82× |
| scimark-fft | LuaJIT | 14.6× | 0.91× | 2.14× | 8.27× | 0.69× | 2.55× |
| matrixmult | Luau | 14.1× | 1.03× | 5.74× | 8.48× | 0.77× | 6.80× |
| n-body | Luau | 12.2× | 0.88× | 2.37× | 6.67× | 0.74× | 2.32× |
| scimark-lu | LuaJIT | 11.6× | 0.90× | 3.39× | 8.71× | 0.67× | 4.62× |
| scimark-sor | LuaJIT | 11.6× | 0.96× | 3.85× | 9.61× | 1.30× | 5.61× |
| ray | LuaJIT | 11.3× | 0.81× | 2.91× | 7.63× | 0.94× | 3.14× |
| mandel | Luau | 10.0× | 0.98× | 2.62× | 6.77× | 0.75× | 2.59× |
| mandelbrot | LuaJIT | 9.71× | 1.01× | 1.53× | 6.89× | 0.98× | 1.55× |
| scimark | Luau | 8.90× | 0.90× | 2.54× | 6.41× | 0.67× | 3.29× |
| fixpoint-fact | Luau | 7.50× | 3.30× | 1.46× | 5.48× | 2.45× | 1.24× |
| life | Luau | 7.42× | 0.94× | 2.00× | 5.56× | 0.68× | 3.51× |
| nsieve-bit-fp | LuaJIT | 6.60× | 1.06× | 1.42× | 4.87× | 0.99× | 1.18× |
| trig | Luau | 6.52× | 0.91× | 0.78× | 3.76× | 0.84× | 0.57× |
| recursive-ack | LuaJIT | 6.38× | 0.82× | 1.88× | 4.48× | 0.59× | 1.66× |
| fannkuch | Luau | 6.19× | 0.90× | 1.43× | 5.74× | 0.69× | 1.42× |
| partialsums | LuaJIT | 6.05× | 0.87× | 0.92× | 3.99× | 0.76× | 0.84× |
| 3d-raytrace | Luau | 5.91× | 0.84× | 1.63× | 3.69× | 0.65× | 1.81× |
| 3d-morph | Luau | 5.67× | 1.17× | 1.49× | 4.59× | 0.91× | 1.45× |
| math-partial-sums | Luau | 5.45× | 0.98× | 1.00× | 4.21× | 0.93× | 0.99× |
| queen | Luau | 5.03× | 1.02× | 1.90× | 4.27× | 0.79× | 2.27× |
| basic | Luau | 5.01× | 0.76× | 2.81× | 3.50× | 0.82× | 2.28× |
| 3d-cube | Luau | 4.98× | 1.46× | 1.66× | 3.49× | 1.61× | 1.79× |
| euler14-bit | LuaJIT | 4.87× | 1.16× | 17.1× | 3.01× | 0.84× | 12.6× |
| nsieve-bit | LuaJIT | 4.66× | 1.03× | 0.70× | 2.70× | 0.68× | 0.49× |
| chameneos | LuaJIT | 4.65× | 0.96× | 1.86× | 2.93× | 0.78× | 1.49× |
| scimark-sparse | LuaJIT | 4.62× | 1.09× | 1.86× | 3.16× | 1.04× | 2.29× |
| tictactoe | Luau | 4.30× | 1.25× | 1.26× | 5.05× | 0.99× | 1.34× |
| fannkuch | LuaJIT | 4.14× | 1.00× | 1.55× | 4.23× | 0.78× | 1.86× |
| coroutine-ring | LuaJIT | 4.02× | 1.15× | 1.74× | 2.84× | 0.85× | 1.53× |
| md5 | LuaJIT | 3.96× | 0.93× | 0.97× | 2.70× | 0.82× | 1.10× |
| richards | Luau | 3.91× | 0.91× | 3.35× | 3.57× | 0.91× | 3.52× |
| controlflow-recursive | Luau | 3.84× | 1.06× | 2.20× | 2.74× | 1.04× | 1.81× |
| fannkuch-redux | Luau | 3.78× | 0.93× | 1.56× | 3.52× | 0.67× | 1.82× |
| binary-trees | Luau | 3.56× | 1.33× | 1.73× | 3.83× | 1.33× | 1.97× |
| raytrace | Luau | 3.55× | 0.77× | 1.18× | 2.51× | 1.00× | 1.30× |
| sum-file | LuaJIT | 3.54× | 1.40× | – | 2.45× | 1.09× | – |
| heapsort | Luau | 3.54× | 0.96× | 1.77× | 3.41× | 1.05× | 1.84× |
| cdx | Luau | 3.45× | 1.01× | 1.22× | 3.12× | 0.86× | 1.23× |
| k-nucleotide | LuaJIT | 3.42× | 0.95× | – | 3.16× | 0.86× | – |
| binary-trees | LuaJIT | 3.34× | 1.13× | 1.81× | 3.45× | 1.06× | 2.03× |
| nsieve | LuaJIT | 3.27× | 0.99× | 2.76× | 3.00× | 0.81× | 3.39× |
| sieve | Luau | 3.19× | 0.88× | 1.07× | 2.80× | 0.87× | 1.11× |
| http | Luau | 3.15× | 1.07× | 1.54× | 2.57× | 0.84× | 1.38× |
| pidigits-nogmp | LuaJIT | 3.13× | 0.96× | 3.57× | 3.02× | 0.89× | 3.09× |
| regex | Luau | 2.98× | 1.45× | 1.31× | 2.22× | 1.10× | 1.38× |
| luau_interp | Luau | 2.97× | 2.23× | 1.38× | 2.24× | 2.44× | 1.17× |
| ack | Luau | 2.69× | 0.81× | 1.68× | 2.34× | 0.70× | 1.28× |
| typeset | Luau | 2.45× | 1.09× | 1.16× | 2.33× | 1.18× | 1.65× |
| fasta | LuaJIT | 2.37× | 0.95× | 2.28× | 2.30× | 0.87× | 1.99× |
| air | Luau | 2.19× | 1.41× | 2.05× | 1.87× | 1.08× | 1.66× |
| series | LuaJIT | 2.00× | 0.90× | – | 1.85× | 0.78× | – |
| revcomp | LuaJIT | 1.96× | 1.12× | – | 1.94× | 1.12× | – |
| qt | Luau | 1.93× | 1.00× | 0.79× | 1.71× | 1.58× | 0.86× |
| compiler-physics | Luau | 1.88× | 1.33× | 0.95× | 1.81× | 1.31× | 0.80× |
| meteor | LuaJIT | 1.42× | 1.36× | 1.18× | 1.01× | 1.22× | 1.03× |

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
