# Where things stand

Last updated on 27 December 2026. Replace this page when it's out of date, instead of adding to it.

## Now

- **Newest release: [0.4.1](https://github.com/lutvzn/oplusplus/releases/tag/v0.4.1)**, published on 27 December 2026 from `c206145`. It fixes two crashes and two kinds of wrong results in 0.4. The README and the website are up to date with it, the article isn't.
- **Speed against LuaJIT**, typical (median), measured with 0.4.1: 0.95 times as fast on the 61 published benchmarks (LuaJIT's 29 and 32 of Luau's), where O++ is behind in 32, 1.67 times on our own 16, which are no longer published, and 1.22 times on 20 larger programs. On 15 libraries that nobody had tuned for: 1.09 times.
- **Tests before the release:** the full suite, and about 100,000 random programs in all three modes without a mistake in O++.

## Next

Nothing is decided. Candidates:

- **The slowest libraries and programs:** `inspect`, Dijkstra and the word counter among ours, and those in [`AGENTS.md`](../AGENTS.md).
- **A smaller program:** the Linux one is 3.2 MB without the names of its functions, LuaJIT 0.6. The Mac one still has those names.

[`TODO.md`](../TODO.md) is older than 0.4.

## Smaller things that are known

- `putf` of LuaJIT's `string.buffer` takes about 16 times as long as in LuaJIT, and `put` 1.5 to 2.5 times.
- `--lua51` passes extra arguments of `xpcall` on, as LuaJIT does. Real Lua 5.1 doesn't.
- A stack overflow comes at the same depth as in standard Lua for most functions. Those with `...` go deeper, and so do `__index` functions that call themselves.
- Programs that load many short pieces of code grow by up to about 40 MB, as the room for machine code is only used again once it's full.

## Not tested

The Windows and Mac downloads on a normal computer (GitHub tests their programs, on Windows Server 2025 and macOS 15), a real processor without AVX2 (only emulated), and the playground in Firefox, Safari and on phones.

## Put off

ARM processors, since there is no hardware to test on. More plans are in the [documentation](../website/src/content/docs/docs/dev/plans.md).
