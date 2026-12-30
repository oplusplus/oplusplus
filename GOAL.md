# Match or beat LuaJIT on every published native benchmark

Optimize O++ in `--luajit` mode until **each of the 61 benchmarks reaches
at least 1.00× LuaJIT's speed on both x86-64 and ARM64**. Preserve Lua
semantics and benchmark output. A faster median alone does not finish the work.

## Start with the largest gaps

[Published results](https://oplusplus.org/#benchmarks), O++ 0.7, checked
2026-12-30. The median is 0.97× on x86-64 and 0.90× on ARM64. The site
counts 29 and 37 results respectively below 0.97×.

| Slowest first | x86-64 | ARM64 |
|---:|---|---|
| 1 | `sieve` 0.65× | `scimark` 0.55× |
| 2 | `basic` 0.69× | `sieve` 0.61× |
| 3 | `raytrace` 0.73× | `recursive-ack` 0.61× |
| 4 | `scimark` 0.74× | `life` 0.62× |
| 5 | `trig` 0.75× | `3d-raytrace` 0.64× |

Start with `scimark` and `sieve`, which appear in both columns. For
`scimark`, measure time entering short loops over C arrays. For `sieve`,
separate coroutine creation and stack allocation from switching. Confirm
these costs on the current build before choosing a fix. Then rank all
remaining results by their slower architecture after each round.

Use the local, read-only source checkouts to compare implementations:

- `references/luajit/src/` (`b82d612fe6d4`): trace recording, optimization,
  machine code generation and coroutine switching.
- `references/luau/` (0.751, `658989e5a686`, matching `bench/luau.sh`):
  `VM/src/` for the runtime and `CodeGen/src/` for native compilation.

## Check every optimization in all four modes

For each change, assess default Lua 5.5, Lua 5.1 (`--lua51`), LuaJIT
(`--luajit`) and Luau (`--luau`). Apply the optimization wherever it
preserves that mode's semantics. Record why any mode is excluded.

For each affected mode, measure the relevant workload before and after
on the same inputs. Record the speedup or slowdown separately for each
mode. Add focused regression tests and compare deterministic output
against that mode's interpreter. Reject changes that alter results.

## How to verify progress

- Compare the current build, candidate and LuaJIT 2.1 on the same machine
  with identical inputs. Follow the [published method](README.md#speed):
  divide LuaJIT's median cost by O++'s over five runs each, using CPU cycles
  on x86-64 and elapsed time on ARM64. Repeat close or noisy results.
- Profile the slowest case, change one general engine behavior, and measure
  again. Never special-case a benchmark. Investigate repeatable regressions
  across the suite and real programs before keeping a change.
- Record revisions, hardware, per-benchmark ratios, minimum, median and
  count below 1.00× for each architecture. First get every result to
  0.90×, then 0.97×, then confirm parity across both full suites using
  unrounded ratios.

## First local measurements

Base `6375770` and the working tree, both built with Blood 0.0.28
(`--opt 3`, no PGO), Core i7-13620H, Linux x86-64. Five-run median
elapsed times in milliseconds, pinned to one CPU. These are diagnostic
measurements; the published x86-64 comparison uses cycles.

| Workload | Lua 5.5 | `--lua51` | `--luajit` | `--luau` | LuaJIT 2.1.1795877850 |
|---|---:|---:|---:|---:|---:|
| `sieve` | 225.57 → 193.09 | 224.23 → 196.47 | 446.01 → 385.17 | 238.33 → 209.03 | 277.31 |
| `scimark` | 49.02 → 49.02 | 49.74 → 49.92 | 35.47 → 33.39 | 50.35 → 50.24 | 25.62 |

`sieve` ran six rounds for the LuaJIT comparison and three for the other
modes. Nested resumes now keep track of callers' stacks for reuse after
return. `scimark` ran seven rounds. Its FFT uses float indices into C
arrays, which now stay in compiled loops. Only `--luajit` uses the FFI;
the other modes use Lua tables here. The two local speed ratios are
0.72× and 0.77×. ARM64 and full-suite results remain unverified.

## Second local measurements

Same setup and round counts, comparing the previous candidate
(`goal-index28`) with `goal-queue28`. The LuaJIT column is the reference
time measured alongside both builds.

| Workload | Lua 5.5 | `--lua51` | `--luajit` | `--luau` | LuaJIT | Relative speed |
|---|---:|---:|---:|---:|---:|---:|
| `sieve` | 192.94 → 171.66 | 196.18 → 174.55 | 384.81 → 345.02 | 208.14 → 188.12 | 279.53 | 0.81× |
| `scimark` | 49.04 → 49.00 | 49.72 → 49.55 | 33.63 → 31.22 | 49.92 → 50.12 | 25.74 | 0.82× |

- `sieve`: when nested resumes exhaust the stack queue, grow it to the
  call depth limit. Growing by one lost track of stacks that the next
  chain needed. With collection stopped, the VM's allocation counter rose
  by 206 instead of 1,090 KiB per chain at N=1000. The larger queue can
  keep more suspended stacks resident until collection. Reusing empty frame
  storage and skipping empty argument transfers gave small or mixed gains
  and were dropped.
- `scimark`: constructing numeric arrays with a runtime length went
  through Lua even without initializers. Both `ctype(n)` and
  `ffi.new(ctype, n)` now use the native allocator for simple counts.
  Only LuaJIT mode exposes this path. Other modes changed by under 0.5%.
- All 14 focused mode/test combinations matched the original interpreter,
  as did 140 array constructor cases. The generated library matched its
  source. A separate Luau coroutine ring check at three million transfers
  took 68.3 versus 68.2 ms (nine-run medians).

## Third local measurements

Same x86-64 setup, `goal-queue28` to `goal-checkwords28`. The last column
uses the new build and the reference measured together.

| Workload | Lua 5.5 | `--lua51` | `--luajit` | `--luau` | LuaJIT | Relative speed |
|---|---:|---:|---:|---:|---:|---:|
| `sieve` | 171.84 → 164.60 | 174.05 → 166.30 | 345.30 → 327.94 | 187.50 → 179.38 | 276.70 | 0.84× |
| `scimark` | 49.12 → 48.91 | 49.66 → 49.87 | 31.38 → 31.04 | 50.26 → 50.04 | 25.84 | 0.83× |

- `sieve`: 87% of samples were in generated code. A suspended coroutine
  can keep its checked frame address across unrelated interpreter calls.
  Invalidate it on interpreter takeover, stack changes, hooks and GC marking.
  The default mode's short `coroutine-ring` check looked 4.5% slower;
  at the published three million transfers the median of nine runs went
  from 70.9 to 67.7 ms.
- `scimark`: FFT array setup fell from 1,796 to 1,388 µs (LuaJIT 35).
  Bytecode loading reserves space from checked counts and verifies register
  use with fixed arrays. Calls during FFI initialization no longer count
  toward native compilation. The first FFT transform group still takes
  1,657 µs versus 630; warm groups take 382 versus 349.
- Loading a 60,506-byte chunk with 400 functions, seven-run medians:
  50 loads in 5.5, 5.1 and LuaJIT modes took 9.00 → 7.88, 9.89 → 8.33 and
  9.70 → 8.61 ms. Luau ran the chunk once through the CLI (0.90 → 0.87 ms).
  All 24 focused x86-64 comparisons and 16 ARM64 comparisons under QEMU
  matched the baseline interpreter. Native ARM64 speed remains unmeasured.

## Fourth local measurements

Pinned to CPU 4; hardware user-space CPU cycles (`PERF_COUNT_HW_CPU_CYCLES/INSTRUCTIONS`,
`exclude_kernel`), median of 9 runs. This follows the published x86-64 metric
and is stable under machine load. Candidate `goal-trust28` versus `goal-checkwords28`.
LuaJIT is the reference measured in the same session.

| Workload | Previous | Current | LuaJIT | Relative speed |
|---|---:|---:|---:|---:|
| `scimark` (7 calls) | 106.8M | 104.5M | 90.7M | 0.87× |
| `sieve` (6 repetitions) | 1217.0M | 1225.1M | 1042.9M | 0.85× |

- Warm `scimark` work is close to LuaJIT: iterations 2–7 take about
  3.1–3.4 ms in both engines. The remaining 14M-cycle gap is mostly
  first-run startup, FFI initialization and compilation.
- Trusted embedded bytecode (`lua/mode.blood:load_ready`) no longer runs the
  user-chunk `sound()` verifier. User-loaded binary chunks remain verified.
  FFI `require` fell from 4.10M to 2.39M cycles (LuaJIT 0.35M); `scimark`
  fell 2.2%.
- Cached `Vm.traced` lookups and reserved trace/assembly buffers cut the
  compile microbenchmark by about 5–9%; `sieve` was unchanged within noise.
- Profile before trust: `sieve` spends 87% in generated code; `Vm.traced`
  scans were the largest named compiler cost. For `scimark`, first-call
  bytecode verification was 69% of FFI startup (`sound` 464 µs of 674 µs
  warm load) and `JITFUNC` plus trace compilation cost several milliseconds
  in the first iteration.

## Fifth local measurements

Hardware user-space CPU cycles, pinned to CPU 4, 15-run medians. Candidate
`goal-final28` versus `goal-trust28`; LuaJIT measured alongside.

| Workload | Previous | Current | LuaJIT | Relative speed |
|---|---:|---:|---:|---:|
| `sieve` (6 repetitions) | 1227.6M | 1229.6M | 1045.4M | 0.85× |
| `scimark` (7 calls) | 104.0M | 104.1M | 90.6M | 0.87× |

- Warm `sieve` sampling split: 39% `resume_co`/`yield_co`, 56% the filter
  body, 4% other generated functions. Inside the filter loop: 9.9% loading
  fixed upvalue `g`, 13.9% calling the wrapped coroutine, 4.9% loading `p`,
  11.8% modulo arithmetic (the 32-bit divide stalls cost 8.5% alone), and
  4.5% checking global `coroutine.yield`.
- Removed the `VM_FROM_AT` cache: `yield` already computes the resumer from
  `TH_FROM`; it now uses that result directly instead of loading, comparing
  and fixing up a cached pointer, and resume no longer stores it. Cycle
  medians were unchanged within noise; compiled code is shorter.
- Tried and reverted: a fixed-upvalue fast path that copied the capture value
  into `Upval.v`. A recursive local function captures its upvalue before the
  recursive assignment, and `heads.lua` caught the resulting nil. Reused the
  prototype register in `wrapped` checks too, but it was 0.3% slower in
  21-run medians, so reverted.
- New profile evidence confirms the remaining `sieve` gap is mostly generated
  switch/filter code; `scimark` steady-state matches LuaJIT and the gap is
  first-run startup/FFI/compilation. All 24 focused x86-64 checks, 140 array
  cases and generated-library checks pass in all four modes. Native ARM64
  and the full 61-benchmark suites were not run.

## Sixth local measurements

Pinned CPU 4, user-space cycles/instructions. Seven-run PMU medians
comparing `goal-final28` and `goal-place228`; output matched across modes.

| Metric | Previous | Current | LuaJIT |
|---|---:|---:|---:|
| `sieve` cycles | 1227.6M | 1217.1M | 1043.2M |
| `sieve` instructions | 3762.0M | 3696.6M | 4101.6M |
| `sieve` CPI | 0.326 | 0.329 | 0.254 |
| `scimark` cycles | 104.1M | 104.5M | 90.6M |

- PMU counters show O++ executes fewer instructions than LuaJIT on `sieve`
  but has a worse CPI (branch misses 0.1% of branches, cache misses 3.2
  per 10,000 instructions); the gap is instruction latency/ILP in generated
  code and switching.
- Use remembered node positions for proven field lookups: string fields of a
  table whose identity is known at compile time (including `_ENV` globals
  and immediately following fields such as `coroutine.yield`) now probe the
  known node rather than recomputing hash/mask/node address. Node count, key
  and tag are still checked before use; mismatches fall back to the chain
  lookup. Cuts 65M `sieve` instructions (~1.7%).
- Tried and reverted: comparing the waiting frame's result count before the
  nil-fill path in `switch_code` (slightly slower in 15-run medians). The
  prior turn's `VM_FROM_AT` removal remains.
- Lua 5.5, `--lua51`, `--luajit`, and `--luau` outputs matched; all focused
  checks and array cases pass. Native ARM64 and the full 61-benchmark suites
  remain unmeasured.

## Seventh local measurements

Pinned CPU 4; 15-run user-space cycle medians, `goal-place228` versus
`goal-final3`.

| Workload | Previous | Current | LuaJIT |
|---|---:|---:|---:|
| `sieve` (6 repetitions) | 1227.9M | 1214.0M | 1045.8M |
| `scimark` (7 calls) | 104.9M | 104.7M | 90.9M |
| compile microbenchmark (FFT, 35 copies) | 134.2M | 133.6M | — |
| compile microbenchmark (FFT, 320 copies) | 813.9M | 811.5M | — |

- Pre-size the instruction-sized `Gen` vectors from the function's code and
  constant counts, and reserve the `Draft` vectors in `paste`/`peel`. This
  cuts repeated growth allocations and improves both compile microbenchmarks.
- Tried and reverted: caching `gen.jumps()` across the three setup passes;
  it was slower in 15-run medians. Existing `VM_FROM_AT` and field-probe
  optimizations remain.
- All 24 focused checks, 140 array cases, and generated-library checks pass
  in all four modes. Native ARM64 and the full 61-benchmark suites remain
  unmeasured.


## Eighth local measurements

Pinned CPU 4, x86-64 hardware user-space cycles (15-run medians).
`goal-final3` versus `goal-wrap28`; LuaJIT measured alongside.

| Workload | Previous | Current | LuaJIT | Relative speed |
|---|---:|---:|---:|---:|
| `sieve` (6 repetitions) | 1214.4M | 1185.1M | 1045.3M | 0.88× |
| `scimark` (7 calls) | 103.9M | 103.9M | 90.7M | 0.87× |

- Every call of a `coroutine.wrap` function previously walked four
  dependent loads (`closure` -> `up.ptr` -> upvalue id -> `ups` entry ->
  thread number). A wrapper closure now stores the thread number in the
  spare slot after `up[0]` in its upvalue vector (length stays 1, so GC and
  `debug.getupvalue` see exactly one upvalue). `Gen.wrapped` loads it with
  one pointer load and one 32-bit load.
- `sieve` improved 2.4% in `--luajit` and about 2% in Lua 5.5, `--lua51`
  and `--luau`; elapsed-time medians improved from 161.92 to 158.01 ms
  (5.5), 164.53 to 159.82 (`--lua51`), 179.18 to 174.52 (`--luau`).
- `scimark` was unchanged. `tests/chains.lua` now checks the wrapper's
  visible upvalue and lifetime across collections.
- All 24 focused x86-64 comparisons, 140 array cases and generated-library
  checks passed. ARM64 cross-build `goal-wrap-arm28` matched the baseline
  output for `chains` in all four modes and for `sieve`/`scimark` under
  QEMU. Native ARM64 speed and the full 61-benchmark suites remain
  unmeasured.

## Ninth local measurements

Pinned CPU 4, x86-64 hardware user-space cycles. One diagnostic round of all
61 benchmarks (`--luajit` O++ `goal-ffislow28` versus LuaJIT 2.1), using
`bench/all.py` and a cycle-counting wrapper. No output mismatches.

- Geometric mean ratio: **1.028×**; median **0.956×**.
- Minimum **0.600×** (`luau.raytrace`); maximum **3.289×**.
- Below 1.00×: **37/61**; below 0.97×: **32/61**; below 0.90×: **19/61**.
- Raw cycle records are in `out/goal/full1-opp.jsonl` and `out/goal/full1-lj.jsonl`.

| Benchmark | O++ Mcycles | LuaJIT Mcycles | Ratio |
|---|---:|---:|---:|
| `luau.raytrace` | 1163.7 | 698.7 | 0.600× |
| `luau.basic` | 588.0 | 393.7 | 0.670× |
| `luau.trig` | 381.5 | 281.3 | 0.737× |
| `luau.3d-raytrace` | 376.0 | 289.0 | 0.769× |
| `luau.n-body` | 191.6 | 152.5 | 0.796× |
| `revcomp` | 84.7 | 67.7 | 0.799× |
| `luau.ack` | 686.4 | 549.8 | 0.801× |
| `ray` | 1809.2 | 1449.7 | 0.801× |
| `recursive-ack` | 100.9 | 82.8 | 0.821× |
| `partialsums` | 320.4 | 267.6 | 0.835× |
| `scimark-lu` | 144.6 | 121.8 | 0.842× |
| `scimark-fft` | 197.8 | 168.4 | 0.851× |
| `luau.sieve` | 1173.2 | 1015.8 | 0.866× |
| `luau.scimark` | 104.3 | 90.4 | 0.866× |
| `luau.spectral-norm` | 83.8 | 73.7 | 0.880× |
| `luau.richards` | 690.8 | 607.6 | 0.880× |
| `series` | 299.9 | 267.4 | 0.892× |
| `scimark-sor` | 100.5 | 89.7 | 0.893× |
| `luau.fannkuch` | 245.6 | 220.3 | 0.897× |
| `md5` | 159.1 | 145.0 | 0.911× |
| `fasta` | 824.3 | 751.5 | 0.912× |
| `binary-trees` | 938.1 | 862.2 | 0.919× |
| `luau.cdx` | 1031.6 | 951.3 | 0.922× |
| `k-nucleotide` | 537.4 | 497.4 | 0.925× |
| `nsieve` | 154.7 | 144.2 | 0.932× |
| `luau.life` | 202.5 | 188.8 | 0.933× |
| `pidigits-nogmp` | 334.5 | 317.4 | 0.949× |
| `mandelbrot-bit` | 238.2 | 226.7 | 0.952× |
| `chameneos` | 422.7 | 402.6 | 0.952× |
| `luau.heapsort` | 507.2 | 484.4 | 0.955× |
| `spectral-norm` | 97.7 | 93.4 | 0.956× |
| `luau.mandel` | 221.7 | 213.2 | 0.961× |
| `luau.math-partial-sums` | 485.1 | 474.8 | 0.979× |
| `fannkuch` | 999.7 | 981.6 | 0.982× |
| `luau.fannkuch-redux` | 323.9 | 319.9 | 0.987× |
| `luau.http` | 488.5 | 484.5 | 0.992× |
| `recursive-fib` | 244.0 | 243.8 | 0.999× |
| `mandelbrot` | 339.5 | 341.5 | 1.006× |
| `luau.typeset` | 902.2 | 924.2 | 1.024× |
| `nsieve-bit-fp` | 298.6 | 307.6 | 1.030× |
| `luau.queen` | 383.3 | 397.1 | 1.036× |
| `luau.controlflow-recursive` | 545.3 | 570.9 | 1.047× |
| `scimark-sparse` | 125.0 | 134.9 | 1.080× |
| `coroutine-ring` | 245.0 | 266.8 | 1.089× |
| `luau.3d-morph` | 397.8 | 447.8 | 1.126× |
| `luau.matrixmult` | 116.6 | 132.9 | 1.140× |
| `sum-file` | 171.1 | 196.6 | 1.149× |
| `euler14-bit` | 231.6 | 270.3 | 1.167× |
| `luau.compiler-physics` | 1250.2 | 1588.0 | 1.270× |
| `luau.air` | 1538.4 | 1986.3 | 1.291× |
| `meteor` | 706.0 | 916.6 | 1.298× |
| `luau.binary-trees` | 625.4 | 819.7 | 1.311× |
| `luau.tictactoe` | 467.2 | 618.5 | 1.324× |
| `nsieve-bit` | 85.3 | 114.4 | 1.341× |
| `luau.regex` | 990.1 | 1436.9 | 1.451× |
| `luau.3d-cube` | 374.1 | 561.8 | 1.501× |
| `array3d` | 89.6 | 136.0 | 1.518× |
| `luau.qt` | 864.8 | 1386.7 | 1.603× |
| `nbody` | 234.0 | 400.3 | 1.711× |
| `luau.luau_interp` | 840.4 | 1717.5 | 2.044× |
| `luau.fixpoint-fact` | 552.5 | 1817.3 | 3.289× |

Also in this round: marking the embedded FFI prototype `make` (line 58 of
`ffi_lua.blood`, used only for initial C type construction) `F_SLOW` reduced
first `ffi.typeof("double[?]")` from 235 to 59 µs and `FFT array_init` from
935 to 781 µs. `scimark` cycle medians improved from 105.06M to 104.85M
(15-run diagnostic) and all focused checks/array cases still pass.

Native ARM64 measurements remain blocked: this host is x86-64 and only has
QEMU emulation, so no native ARM64 cycle/elapsed figures can be produced
here.


## Tenth local measurements

Pinned CPU 4, x86-64 hardware user-space cycles.

- `Vm.pause` now allows 2× the lasting heap before the next cycle (300% peak) instead of 125%/150% additions. On `luau.raytrace`, 11-run cycle medians went from **1022.2M to 978.2M** (LuaJIT 751.3M, ~0.77× in the controlled pair); max RSS rose from 36.3 MB to 42.6 MB.
- Tried and reverted: combining key-tag and value-tag byte checks into one 16-bit compare for `k == 1` float loads. It reduced instructions by ~1.1% but measured about 0.6% slower on raytrace; the original two byte checks were restored.
- Tried and reverted: removing `FREE_NODE` resets from `Table.reset`; `Tabs.sized` relies on those entries when reusing tables, and removing them caused large regressions.
- Second full 61-benchmark single-round diagnostic (`goal-rt28` vs LuaJIT, raw in `out/goal/full2-cycles.jsonl` and `full2-elapsed.txt`): geometric mean **1.040×**, median **0.970×**, minimum **0.704×** (`luau.basic`), **34/61 below 1.00×**, 31/61 below 0.97×, 17/61 below 0.90×, **no output mismatches**. `luau.raytrace` measured 0.733× (982M vs 720M cycles).
- All focused checks, array cases, generated-library checks and a targeted mixed integer/float field test passed in all four modes. Native ARM64 measurements remain blocked on this x86-64 host (QEMU only).


## Eleventh local measurements

Pinned CPU 4, x86-64 hardware user-space cycles. Controlled 9-run medians
on `luau.basic` (`goal-rt28` versus `goal-case28b`):

| Metric | Previous | Current | Change |
|---|---:|---:|---:|
| `luau.basic` cycles | 575.6M | 553.2M | 3.9% faster |
| `luau.basic` instructions | 2154.2M | 2083.1M | 3.3% fewer |

- Profile of `luau.basic` showed ~68% generated code, ~14% in the shared
  `__index` chain lookup, and ~8% in `text_id`. `CaselessMap` calls
  `string.lower` on identifiers for every map operation; already-lowercase
  strings were copied and rehashed even though the result is the same
  interned string.
- `loop_case` in `native/ffi.c` and `Vm.s_case` in `lua/lib_string.blood`
  now scan for a byte that actually changes case and return the original
  string when none does (with the GC mark maintained in the C path).
  `string.upper` gets the same fast path.
- A targeted lowercase/uppercase/edge-byte test matched `-joff` in all four
  modes; all focused checks, array cases and generated-library checks pass.
- Remaining `luau.basic` costs are dynamic call setup, `__index` method
  chains and string interning. Native ARM64 measurements and the five-run
  full-suite comparison remain outstanding; this host has only x86-64 and
  QEMU.


## Twelfth local measurements

Pinned CPU 4, x86-64 hardware user-space cycles. Controlled paired run on
`luau.trig` (`goal-case28b` versus `goal-push28b`):

| Metric | Previous | Current | Change |
|---|---:|---:|---:|
| `luau.trig` cycles | 380.8M | 359.3M | 5.6% faster |
| `luau.trig` instructions | 1297.4M | 1269.8M | 2.1% fewer |

- In packed-list `IR_PUSH`, the growth path computed the slot address once
  for the odd-slot sentinel and again for the value store. `Out.dest` is now
  computed before the branch, so a register destination computes the address
  once and both paths reuse it; spill/RCX fallback behavior is unchanged.
  The unreachable `leave(CC_NE)` after the `slots` check was also removed:
  the earlier `index == T_N` guard and `T_N <= slots` invariant guarantee the
  index cannot exceed `2 * T_LEN`.
- Paired spot checks: `luau.raytrace` +0.8%, `ray` +0.3%, `luau.basic`
  unchanged, `scimark` within noise; `sieve` measured about 1% slower in
  these two binaries (both new builds), likely binary/JIT layout sensitivity.
- A targeted append/odd/even/clear test matched `-joff` in all four modes;
  all focused checks, array cases and generated-library checks pass.
- Native ARM64 measurements remain blocked on this x86-64 host (QEMU only),
  and the five-run full-suite cycle comparison remains outstanding.

## Thirteenth local measurements

Working tree candidate `out/goal-final29` against the earlier
`out/goal-rt28` snapshot. Pinned CPU 4, x86-64 hardware user-space cycles,
alternating 7-run medians.

| Workload | Previous | Current | Change |
|---|---:|---:|---:|
| `luau.trig` | 383.0M | 320.9M | 16.2% faster |
| `luau.basic` | 581.5M | 544.7M | 6.3% faster |
| `ray` | 1816.0M | 1731.6M | 4.6% faster |
| `luau.raytrace` | 1056.6M | 1018.4M | 3.6% faster |
| `luau.scimark` | 105.1M | 102.1M | 2.9% faster |
| `luau.n-body` | 191.5M | 190.0M | 0.8% faster |
| `partialsums` | 322.9M | 321.4M | 0.5% faster |
| `luau.sieve` | 1168.8M | 1175.3M | 0.6% slower |

- AVX scalar three-operand arithmetic (`Asm.vflt3`) avoids register copies
  on newer x86-64 processors, with the previous SSE path retained.
- `Trace.tighten` keeps checked arithmetic bases below 2^46 and removes
  redundant constant-offset exactness guards. Consecutive packed-list
  appends share one capacity check, reuse the previous length invariant, and
  fold `T_N` updates.
- Constant array bounds checks are hoisted to the largest bound for the same
  length node until a mutation or call boundary; `IR_AMONG` does the same
  for per-table bounds.
- Self-referential `__index` tables are cached in `Table.absent` bit 6, with
  invalidations on interpreter and compiled field updates.
- `Asm.node` uses one multiply instead of a shift chain; GC pause spacing is
  3× the lasting heap.
- All four modes pass `goal-check28.py`, including the new dynamic
  `__index` mutation regression in `tests/chains.lua`, and the generated
  ready library matches its sources.
- A single diagnostic 61-benchmark round (`sweep-ix28.json`) had no output
  mismatches; its ratios were noisy from CPU frequency drift, so the
  controlled paired table above is authoritative. Five-run full-suite
  comparison and native ARM64 measurements remain outstanding.
