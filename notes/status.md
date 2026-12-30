# Where things stand

Last updated on 29 December 2026. Replace this page when it's out of date, instead of adding to it.

## Now

- **Newest release: [0.6.2](https://github.com/lutvzn/oplusplus/releases/tag/v0.6.2)**, published on 29 December 2026. It fixes what a [third review](review-2026-12-29.md) found: tables lost by `buffer.decode` and `require`, crashes with C data, dates in unusual time zones and smaller differences. The README and the website are up to date with it, the [article](https://lutvzn.com/blog/catching-up-with-luajit/) is about 0.5.
- **In `main`, not released:** Luau mode (`--luau`, for Luau 0.751; [guide](../website/src/content/docs/docs/guides/luau.md)). On Luau's 70 benchmarks O++ is 3.4 times as fast as Luau's interpreter, its `--codegen` 2.3 times; on ten programs that nothing was tuned for, 1.8 and 1.5 times. Two mistakes that 0.6.2 has are fixed, and belong in the next release's notes and in the known limits: `return t.unpack(x)` in compiled code crashes if `t.unpack` is no function any more, and in Lua 5.5 mode loops could compare whole numbers beyond 2^53 with floats wrongly.
- **Speed against LuaJIT**, typical (median) on the 61 published benchmarks, measured with 0.6 (0.6.1 and 0.6.2 are as fast): 0.99 on x86-64, 0.88 on ARM64 (Neoverse N2; 0.5 had been measured on a V3). On 20 larger programs, x86-64: 1.23 times. On 15 libraries that nobody had tuned for, shortly before 0.4.1: 1.09 times.
- **Tests before the release:** the full suite on the exact Linux programs for both processors, 9,300 new random programs without a mistake in O++, LuaJIT's own tests, all archives opened on their own systems, and the packages for both processors installed on Debian, Ubuntu, Fedora and AlmaLinux.
- **Homebrew and Scoop:** 0.6 is in [homebrew-tap](https://github.com/lutvzn/homebrew-tap) and [scoop-bucket](https://github.com/lutvzn/scoop-bucket). Installing, running and removing it was tested on GitHub's Macs, Linux and Windows machines, x86-64 and ARM64. A second Homebrew name `opp` was tried: Homebrew's trust rule refuses it.

## Next

Nothing is decided. Candidates:

- **The slowest libraries and programs:** `inspect`, Dijkstra and the word counter among ours, and those in [`AGENTS.md`](../AGENTS.md).
- **A smaller program:** the Linux one is 2.75 MB without the names of its functions (3.5 in 0.5), LuaJIT 0.6.

More are in [`TODO.md`](../TODO.md).

## Smaller things that are known

- `putf` of LuaJIT's `string.buffer` takes about 16 times as long as in LuaJIT, and `put` 1.5 to 2.5 times.
- `--lua51` passes extra arguments of `xpcall` on, as LuaJIT does. Real Lua 5.1 doesn't.
- A stack overflow comes at the same depth as in standard Lua for most functions. Those with `...` go deeper, and so do `__index` functions that call themselves.
- Programs that load many short pieces of code grow by up to about 40 MB, as the room for machine code is only used again once it's full.

## Not tested

The Windows, Mac and ARM64 downloads on a normal computer (GitHub opens and tests them on its own machines), a real processor without AVX2 (only emulated), and the playground in Safari itself and on phones (Chromium, Firefox and WebKit run its tests on Linux).

## Put off

**WinGet.** Put off on 29 December 2026; nothing was written or sent. From Microsoft's repository, read that day:

- It takes one pull request to [microsoft/winget-pkgs](https://github.com/microsoft/winget-pkgs), "New package: lutvzn.oplusplus version X", with three files (version, installer, description). Our `.zip` files will do: `InstallerType: zip` with `NestedInstallerType: portable`, as `sharkdp.bat` has it.
- `winget validate` and `winget install --manifest` have to pass first. The owner of the account has to accept Microsoft's contributor agreement. Then come automatic checks with a malware scan, and a moderator.
- The risk is that scan: O++ is unsigned, new, and makes machine code. What is flagged is not accepted.
- Every release needs another pull request.

**RISC-V and MIPS.** Blood supports neither. The browser build could run there in a WebAssembly engine; looked up on 29 December 2026, not tried:

- **[iwasm (WAMR)](https://github.com/bytecodealliance/wasm-micro-runtime)** lists 64-bit RISC-V as tested, and MIPS without saying so. `wamrc` translates a module to machine code beforehand. Our compiler would probably not work: the fast JIT is for x86-64 only, and `wasm_table_grow` refuses calls from outside.
- **[WasmEdge](https://wasmedge.org/docs/contribute/source/os/riscv64)** runs on 64-bit RISC-V and also translates beforehand. Nothing found about MIPS. It compiles with LLVM, perhaps too slowly for our many small modules.
- **With our compiler on RISC-V**, look at Node or Wasmtime first. Their state there was not checked.
- **What it takes:** a small C program instead of `playground.js`, with the six functions `page_*` that `web/web.blood` asks for. No C modules, no calls of C functions, and files only if we add them. Always translate the module first, or our interpreter is interpreted itself.
- **First step:** iwasm without our compiler, tested with `qemu-riscv64-static`. MIPS needs its own emulator, and big-endian MIPS a check of how the engine orders bytes.

More plans are in the [documentation](../website/src/content/docs/docs/dev/plans.md).
