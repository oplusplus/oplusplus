# To do

In this order. Background is in [`notes/status.md`](notes/status.md).

- [ ] **Find out why `gc` got 15% slower** (and `trees` 4%). It came with the change that lets a compiled loop go on inside a function's machine code (`framed` in `lua/tcode.blood`). Check first whether it is the change itself or only how the tuned build turned out.
- [ ] **Release 0.4**
  - [ ] Rebuild the downloads for Linux, Windows and Intel Macs. The ones built before 25 December have the `nan` bug and must not be published.
  - [ ] Test them, and add the `nan` fix and the new benchmark numbers to the release notes.
  - [ ] Look at them together before publishing.
  - [ ] Publish, then update the README, install page, website and article.
- [ ] **Compile loops that read files line by line** (`io.lines()`, `gmatch`). The slowest benchmark against LuaJIT, `sum-file` (0.49x), needs this.
- [ ] **Other benchmarks far behind LuaJIT:** `ray` 0.53x, `revcomp` 0.54x, `md5` 0.55x, `recursive-ack` 0.55x, `coroutine-ring` 0.56x, `scimark-sor` 0.62x.
- [ ] **Make `ecs` fast again with a separate loop for each system.** It is 0.89x since 28 December (`life-rounds`). Its systems `move` and `life` go through one loop in tiny-ecs. The compiled loop is made for one of them, and the other leaves it in every round.
  - [ ] Keep one compiled loop for each function that the loop calls, and choose on the way in, since the function stays the same until the loop ends.
  - [ ] Check that it no longer matters which system comes first: `tiny.world(move, life, draw)` took 257M cycles before and 295M now, `tiny.world(life, move, draw)` 295M both times.

- [ ] **After 0.5: try what x86-64-v3 processors can do.** Two separate experiments, each kept only if it clearly gains
  something; compare as described under "How to measure small gains" in `AGENTS.md`. Expected: little, as v2 cost 0.4% on
  average when it was chosen (24 benchmarks, `sieve` 3%).
  1. The whole program built with `BLOOD_CPU=x86-64-v3` in `bench/pgo.sh`, against the v2 build of the same code. If it
     pays, decide how to ship it, since the download has to run on processors since about 2011.
  2. AVX's three-operand instructions for floats in machine code, where `Jit.newer` is set (it already checks for AVX), so
     that copies go away as they did on ARM64 (`Asm.origin`). Look at `n-body`, `mandel` and `scimark` first. The code
     for older processors stays, and the eager build (`OLD_CPU`) has to keep testing it.

  Not planned: v4 (AVX-512). There is no processor here to test it on, and it is mostly for many equal values at once.

## LuaJIT-gap implementation plan

See `AGENTS.md` for the verified hypothesis and trace findings. Do these as
independent, reversible phases; validate one benchmark group at a time.

- [ ] **0. Isolate the `euler14-bit` regression first**
  - [ ] Compare existing `out/opt-s5`, `out/opt-wide`, `out/opt-orig`, and `out/opt-flat` on `euler14-bit` only.
  - [ ] Confirm the 3.5% slowdown is from low-bit narrowing/wide arithmetic, not noise, before adding more changes.
- [ ] **1. Strengthen the mode-neutral trace optimizer**
  - [ ] In `lua/trace.blood`, add a shared alias helper for load/store forwarding: same table+key/offset aliases; distinct `IR_NEW`/`IR_CNEW` tables do not; disjoint known offsets do not; stop on calls, FFI writes, metamethods, or unknown mutations.
  - [ ] Extend `Trace.displacement` to normalize `IR_OFS(IR_ADD(...))` and loop-carried index expressions.
  - [ ] Add conservative bounds/congruence analysis and remove redundant `IR_BOUND`, `IR_WITHIN`, and overflow checks; hoist invariant checks and merge constant bounds, but never cross loop-carried wraps or type changes.
  - [ ] Add fold/CSE rules for constant bit ops/shifts/rotates/masks/`TRUNC`, string/byte loads, constant `ADD`/`SUB`/`MUL` reassociation, commutative-op canonicalization, and redundant float/floor/ceil/low-32 conversions.
  - [ ] In `lua/tcode.blood`, extend low-bit demand through folded operations and safe loads; use 32-bit code until a full value is needed for guards, snapshots, stores, or conversions.
  - [ ] Improve `Out.one`/`places`: fewer moves/sign extensions, more `IR_ELEM` load/store memory-operand fusion, better spill selection around calls.
  - [ ] Add focused tests for aliasing, bounds-check removal, signed wraparound, and narrowing. Verify default Lua 5.5, `--lua51`, and `--luajit` when semantics allow.
- [ ] **2. Improve recursive trace coverage without broad inlining**
  - [ ] Do not increase `RECURSE` globally; the earlier broad change slowed `recursive-ack` and `ray`.
  - [ ] Specialize the baseline self-call path in `Gen.itself`/`Gen.call` (`lua/jit.blood`) to reduce frame setup/checks for known self-recursion.
  - [ ] Then allow extra recursive frames only on side traces started from caller snapshots, with IR-size/frame budgets and existing `IR_LINK` back into compiled callee loops.
  - [ ] Consider a function-entry/hot-call recursion-loop trace (`TAILREC`/`UPREC`/`DOWNREC` equivalent) for cases like `recursive-ack`.
  - [ ] Measure `recursive-ack` and `ray` separately; revert changes that improve one while hurting the other.
- [ ] **3. Close Ray’s remaining trace gaps**
  - [ ] Record hot outer-loop built-ins: `string.char` in `Trace.rec_string`, and either record `io.write` or add trace stitching for unsupported C calls.
  - [ ] Improve side-trace coverage for polymorphic method/field calls; avoid duplicated table-shape/metatable guards across repeated call sites.
  - [ ] Revisit `HOT_EXIT=25` and side-trace budgets only after alias/forwarding work.
- [ ] **4. Optimize coroutine switching (`coroutine-ring`)**
  - [ ] First profile whether cost is trace recording stopping at `N_RESUME`/`N_YIELD` or per-switch work in `Asm.switch_code`.
  - [ ] If switching dominates: shrink saved/restored state, specialize the common plain-Lua one-value path, and reduce waiting-frame rebuild work.
  - [ ] If trace coverage dominates: add probe/continuation support for resume/yield or limited trace stitching so loops do not fall back to baseline JIT code.
  - [ ] Keep pending-GC/finalizer coroutine tests passing.
- [ ] **5. PGO and verification after each phase**
  - [ ] Run focused deterministic output checks against LuaJIT and the reference build.
  - [ ] Measure only affected benchmarks with `out/opt-cycles.py`, CPU 4, one benchmark/check at a time.
  - [ ] Rebuild PGO snapshots only after behavior is clean.
  - [ ] Run the staged suite; do **not** resume the interrupted 4-worker mixed-fuzz rerun.
- [ ] Start with step 0, then phase 1: the optimizer work is shared by most benchmarks and needs no new trace-control mechanism.
