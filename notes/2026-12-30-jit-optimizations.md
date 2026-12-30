# 2026-12-30 — O++ JIT and runtime optimization pass

## Context

This pass continued work toward the goal in `GOAL.md`: reach at least 1.00× LuaJIT
on every published benchmark on x86-64 and ARM64 while preserving deterministic
output and Lua semantics. The starting point was the `goal-rt28` snapshot. The
candidate after review fixes was `out/goal-fix30` (the earlier `out/goal-final29`
had three confirmed wrong-result bugs). That one still **wrote to wrong memory**:
see "Memory bug found after the review". `a40aa84` fixes it, and `16132cb` merged
everything into `main`.

## What changed and why

- **AVX scalar arithmetic (`lua/asm.blood`, `lua/tcode.blood`)**
  - Added `Asm.vflt3` for VEX-encoded three-operand scalar double arithmetic
    (`addsd`, `subsd`, `mulsd`, `divsd`, min/max) and used it when `Jit.newer`
    is available.
  - Why: the SSE two-operand path copied a live XMM register before every
    float operation. Removing those copies directly reduces instruction count
    in `ray`, `luau.raytrace`, `luau.trig`, and `luau.scimark`; non-AVX CPUs keep
    the old path.

- **Power-of-two scaling (`lua/asm.blood`)**
  - `Asm.scale` now emits a shift for power-of-two multipliers instead of a
    multiply-by-immediate.
  - Why: table, frame, thread, and hot-trace sizes are powers of two; shifts
    are shorter and avoid multiply latency.

- **Range-based exactness checks (`lua/loops.blood`)**
  - `Trace.tighten` now recognizes an exact-checked arithmetic base with
    multiple small constant offsets (`base + c`), checks the base against
    2^46, and drops the individual 2^53 guards on its offsets.
  - Why: in old-number modes, sequential index expressions such as
    `i * 16 + 1 ... i * 16 + 16` generated a full overflow check for every
    offset. The base guard already proves all offsets exact.

- **Hoisted constant bounds checks (`lua/tcode.blood`)**
  - `IR_BOUND` and `IR_AMONG` now scan forward through pure operations for the
    largest constant bound on the same length/table and emit one guard at the
    first occurrence; later checks that are already implied are skipped.
  - Why: vector-style reads (`v[1]`, `v[2]`, `v[3]`) lowered to repeated
    bounds checks. Hoisting to the maximum bound removes redundant comparisons
    in `ray`, `luau.raytrace`, and related array-heavy traces.

- **Consecutive packed-list append fast paths (`lua/tcode.blood`)**
  - Consecutive `IR_PUSH` operations on the same packed list with consecutive
    constant-offset keys now share one capacity check and reuse the established
    `T_N` invariant instead of reloading and comparing the length each time.
  - Why: `luau.trig` fills a packed list 16 entries per loop iteration and was
    dominated by the generic push guard sequence. The fast path removes most of
    that per-element bookkeeping while keeping a fallback to the original
    checks for other configurations.

- **Self-referential `__index` cache (`lua/table.blood`, `lua/meta.blood`,
  `lua/jit.blood`, `lua/tcode.blood`, `lua/gc.blood`, `lua/ffi.blood`)**
  - Added `SELF_INDEX` in the free bit 6 of `Table.absent`. When a metatable's
    `__index` points to the table itself, the interpreter and generated
    `Tabs.chain` helper can skip re-searching the metatable for the `__index`
    key.
  - Invalidation was added to interpreter table updates, replacements, clears,
    weak-table clearing, compiled `Gen.set_field`, the shared variable-key
    `g.place` store helper, and trace `IR_STORE` paths. The last of these
    wrote to a wrong address until `a40aa84`.
  - The cache is disabled for Wasm builds to avoid having to update every Web
    backend store path; it remains correct because those paths never set the
    bit.
  - Why: `luau.basic` spends a large share of its time in the generated
    metatable-chain helper resolving methods; skipping one hash lookup per
    method miss is a general win for class/method-heavy programs.

- **Node address calculation (`lua/jit.blood`)**
  - `Asm.node` now computes `24 * index` with one multiply instead of a
    `lea`/shift chain before adding the node array base.
  - Why: node walking is hot in table field lookups and the chain helper.

- **GC pacing (`lua/gc.blood`)**
  - This pass first raised the uncommitted 2× lasting-heap allowance to 3×.
    Review showed that raised `mem.lua` peak RSS from 217 MB to 290 MB, and
    restoring 2× in `goal-fix30` kept peak RSS at 217 MB; the apparent
    `luau.raytrace` gain disappeared, confirming it came from the extra memory.
  - Final choice: keep **2×** the lasting heap (deliberately above the
    committed baseline of 1.25×/1.5×, below the rejected 3×).

- **Review fixes and regression coverage**
  - `lua/tcode.blood`: clear list-length/bounds memo (`b_len`, `push_ok`) at
    the `IR_LOOP` start and each unrolled round so short-loop copies cannot
    skip a needed bounds check; consolidated the four duplicated list-safety
    predicates (`list_safe`) and key base/offset splitting (`key_add`).
  - `lua/jit.blood`: clear `SELF_INDEX` in shared `g.place` when storing
    `__index`, including replacing an existing valued key.
  - `lua/lib_base.blood`, `lua/jit.blood`: reverted the spare-slot
    `coroutine.wrap` upvalue cache because `debug.setupvalue` and
    `debug.upvaluejoin`/shared upvalues can make it stale; calls read the
    upvalue cell again. This gives up about 2% on `sieve` for safety.
  - `lua/ffi.blood`, `lua/ffi_lua.blood`: `ffi_lua.blood` now returns
    `hooks, make`, and `ffi.blood` marks `make` `F_SLOW` by its actual proto
    id instead of source line 58, failing loudly if the return contract
    changes; `lua/ready.blood` was regenerated.
  - Added `tests/bounds.lua`, `tests/idx2.lua`, `tests/idx3.lua`,
    `tests/wrapup.lua`, `tests/appends.lua`, and `tests/tighten.lua`, and
    included them in `tests/run.sh`.
  - Removed an unused experimental `lea_idx_disp` helper and updated the GC
    pause comment to the retained 2× rule.

## Memory bug found after the review

Present in `out/goal-ix28`, `goal-final29`, `goal-fix30` and commit `22d82b6`; fixed
in `a40aa84`. No release had it.

- **What happened:** a loop that stores through a changing text key, such as
  `t["k" .. i % 50] = i`, wrote to unrelated memory. It crashed, never ended, or
  changed data: one program printed `4rue`, as clearing bit 0x40 turns `t` into `4`.
- **Cause:** after such a store the loop clears `SELF_INDEX` in the table's `absent`.
  `Trace.reads` did not say that the store needs the table, so the table's register
  could hold something else by then, and the bit was cleared at a wrong address.
- **Fix:** `marks` in `lua/loops.blood` says which table a store has to clear the bit
  of. `Trace.reads` and `IR_STORE` in `Out.one` both ask it.
- **Rule:** whatever `Out.one` reads for an instruction, `Trace.reads` has to give.
- **How it was found:** GitHub's Windows jobs, x86-64 and ARM64, in random `clears`
  programs. The full suite on Linux had passed. Windows reserves no address space;
  `--no-res` does the same on Linux and made one program crash in 30 of 30 runs. The
  hang on ARM64 Windows is probably the same bug, but was not reproduced.
- **Tests:** `tests/marks.lua` crashes the unfixed build at once in 5.5, `--lua51` and
  `--luajit`. `tests/run.sh` also runs 360 random programs from a fixed seed with
  `--no-res`; `OPTS` in `tests/alone.py` passes such options on.
- **Speed:** no clear change on eight small benchmarks, nor for a loop of such stores
  (258 ms in `goal-boundmax2-28`, from before the cache, and 260 ms with the fix).

## Measured effect

Measured with `goal-fix30`, which has the memory bug above. Measure again before
publishing any of this.

Controlled alternating 7-run x86-64 hardware user-space cycle medians,
`out/goal-rt28` → final `out/goal-fix30`, pinned to CPU 4:

| Workload | Previous | Current | Change |
|---|---:|---:|---:|
| `luau.trig` | 379.1M | 315.1M | 16.9% faster |
| `luau.basic` | 569.7M | 524.6M | 7.9% faster |
| `ray` | 1799.4M | 1719.6M | 4.4% faster |
| `luau.scimark` | 104.3M | 101.2M | 3.0% faster |
| `luau.n-body` | 190.7M | 188.9M | 1.0% faster |
| `partialsums` | 321.4M | 320.3M | 0.3% faster |
| `luau.raytrace` | 984.2M | 983.7M | 0.0% (gain was 3× GC) |
| `luau.sieve` | 1158.6M | 1198.4M | 3.4% slower (wrapper cache removed) |

`mem.lua` peak RSS on the same day: `goal-sieve-base` 163 MB,
`goal-rt28` 217 MB, `goal-final29` (3×) 290 MB, `goal-fix30` (2×) 217 MB.

A separate single diagnostic sweep of all 61 benchmarks had no output
mismatches; its ratios were noisy under CPU frequency drift, so the paired
table is the authoritative measurement here. The earlier `goal-final29` table
(measured with 3× GC) is superseded: its `raytrace` gain came from the extra
memory allowance.

## Verification

- `out/goal-check28.py out/goal-fix30` and the eager/CD build
  (`/tmp/opencode/eager-fix30/opp-eager`) passed in Lua 5.5, `--lua51`,
  `--luajit`, and `--luau`, including chains, heads, returns, funcs,
  bytecode, loops/loops51, carray, array constructors, and generated ready
  libraries.
- The six new regression scripts match `-joff` in all four modes on both the
  normal and eager builds; the old `goal-final29` fails `bounds`, `idx2`,
  `idx3`, and `wrapup`, while `goal-fix30` gives `23815.5 41`, `0 0`,
  `wrong 0`, and `old/new` respectively.
- Full `tests/run.sh /src/references/lua` in the container with `COUNT=10
  SEED=1` ended `all passed`: 66 Lua test pairs, eager build, 5.1/Luau/LuaJIT
  compatibility tests, C API/ABI, real projects, 380 random-program cases
  (`37 kinds × 10`, all `same`), encode checks, and `blood test lua`.
- That suite did not find the memory bug. With the fix (`a40aa84`), all GitHub jobs
  passed: Linux, Windows and Mac on x86-64 and ARM64, and the browser build.
- The overall goal is not yet met: the latest full 61-benchmark sweep still
  had roughly 34 below 1.00×, the five-run full comparison is still to run,
  and native ARM64 measurements remain blocked on this x86-64 host.
