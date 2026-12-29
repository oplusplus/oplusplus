# Where things stand

Last updated on 28 December 2026. Replace this page when it's out of date, instead of adding to it.

## Now

- **Newest release: [0.5](https://github.com/lutvzn/oplusplus/releases/tag/v0.5)**, published on 28 December 2026 from `a99b892`. It adds ARM64 on Linux, Windows and Macs. The README, the website and the [article](https://lutvzn.com/blog/catching-up-with-luajit/) are up to date with it.
- **Speed against LuaJIT**, typical (median) on the 61 published benchmarks, measured with 0.5: 0.95 on x86-64, 0.90 on ARM64 (GitHub's Neoverse V3). On 20 larger programs, x86-64: 1.21 times. On 15 libraries that nobody had tuned for, shortly before 0.4.1: 1.09 times.
- **Tests before the release:** the full suite on the exact Linux programs for both processors, 9,900 new random programs without a mistake in O++, LuaJIT's own tests, and all six archives opened on their own systems.

- **On `main` since 0.5:** a stack overflow after tail calls comes where Lua has it, and loops are made anew when objects have their fields in different places (`ecs` 1.12x).

## Next

Nothing is decided. Candidates:

- **The slowest libraries and programs:** `inspect`, Dijkstra and the word counter among ours, and those in [`AGENTS.md`](../AGENTS.md).
- **A smaller program:** the Linux one is 3.5 MB without the names of its functions, LuaJIT 0.6. The Mac one still has those names.

More are in [`TODO.md`](../TODO.md).

## Smaller things that are known

- `putf` of LuaJIT's `string.buffer` takes about 16 times as long as in LuaJIT, and `put` 1.5 to 2.5 times.
- `--lua51` passes extra arguments of `xpcall` on, as LuaJIT does. Real Lua 5.1 doesn't.
- A stack overflow comes at the same depth as in standard Lua for most functions. Those with `...` go deeper, and so do `__index` functions that call themselves.
- Programs that load many short pieces of code grow by up to about 40 MB, as the room for machine code is only used again once it's full.

## Not tested

The Windows, Mac and ARM64 downloads on a normal computer (GitHub opens and tests them on its own machines), a real processor without AVX2 (only emulated), and the playground in Safari itself and on phones (Chromium, Firefox and WebKit run its tests on Linux).

## Put off

RISC-V, until Blood supports it. More plans are in the [documentation](../website/src/content/docs/docs/dev/plans.md).
