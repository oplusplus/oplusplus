# Review of the 2026-12-30 JIT optimization pass

Reviews the uncommitted work that `2026-12-30-jit-optimizations.md` describes, on top of `6375770`.
Line numbers are those of the working tree at the time of the review. No code was changed.

**Verdict: fix 1, 2 and 3 before committing.** Each gives wrong results in `out/goal-final29`. The scripts
at the end show it. They are right with `-joff` and in the earlier build `out/goal-sieve-base`.

## Must fix

### 1. Loops read past the end of short lists

`lua/tcode.blood:489`, unrolling at `:1914`.

- `Out.one` remembers which list lengths were checked (`b_tab`, `b_max`, `b_len`). A short loop's body is written
  2 to 8 times in a row, and that memory is not cleared between the copies. If each round reads another list, the
  later copies skip the check.
- The `IR_LOOP` test at line 489 never runs: `trace_compile` handles loop starts itself, not through `Out.one`.
- `bounds.lua`: 41 of 4,000 lists are short, compiled code finds 20 and reads memory beyond the others.
  Seen in 5.5, `--lua51` and `--luajit`; `--luau` was not tried with this script.
- Fix: `o.b_len = 0` and `o.push_ok = false` in the `IR_LOOP` branch of `trace_compile` and at the start of each `_round`.

### 2. A new `__index` stored through a variable key is missed

`lua/jit.blood:7682` (`OP_SETTABLE`), shared code `g.place` at `:700`.

- `t[k] = v` with `k = "__index"` overwrites the value without clearing `SELF_INDEX`: `g.place` clears `T_ABSENT` only
  for new or emptied entries, not on the way to `done` for one that has a value.
- `idx2.lua`: 91 to 100 of 100 lookups give the old method, in all four modes. `idx3.lua`: 35 of 3,000 are wrong.
- `tests/chains.lua` only stores with `Class.__index = v`, which `Gen.set_field` handles.
- Fix: clear the bit in `g.place` also when the key is found with a value.

### 3. A `coroutine.wrap` function keeps its old coroutine

`lua/lib_base.blood:393`, `lua/jit.blood:6837` (`Gen.wrapped`).

- The thread number is copied to a spare slot after `up[0]`. `debug.setupvalue(w, 1, co2)` changes only the upvalue, so
  compiled calls go on with the old coroutine.
- `wrapup.lua`: prints "old" instead of "new" after the change. Seen in 5.5, `--lua51` and `--luajit`; `--luau` was not tried.
- Fix: read the upvalue again, as before (the copy gained about 2% on `sieve`), or update the slot wherever an
  upvalue can be set, `lua_setupvalue` included.

## Should fix

### 4. Much more memory

`lua/gc.blood:480` (`Vm.pause`).

- The note says that the allowance went from 2x to 3x the lasting heap. The committed code has 1.25x, and 1.5x for small heaps.
- `mem.lua`, one run each, 400,000 small tables kept:

  | Build | Peak memory | Time |
  | --- | ---: | ---: |
  | `goal-sieve-base` | 163 MB | 0.73 s |
  | `goal-rt28` | 217 MB | 0.64 s |
  | `goal-final29` | 290 MB | 0.67 s |

- These builds differ in other ways too, so the times are not the effect of this change alone.
- Fix: the committed value, or one in between on purpose, and correct the note. Decide this before measuring speed again,
  as part of the gains may come from the extra memory.

### 5. No tests for the risky shortcuts

`tests/chains.lua`, `tests/run.sh`.

- Not tested: checks left out for known lengths, grouped appends, and the new rule in `Trace.tighten`.
- `goal-check28.py` is reported to pass on the build that has bugs 1 to 3.
- Fix: add the scripts below as tests and one for appends, then run `tests/run.sh` with the eager build, and the random programs.

### 6. A function found by its line number

`lua/ffi.blood:40`.

- `make` of `ffi_lua.blood` gets `F_SLOW` through `line_at(...) == 58`. One line more above it, and nothing or the wrong
  function is marked, without an error.
- Fix: leave this loop out, or find the function in a way that fails loudly.

### 7. One list of instructions written four times

`lua/tcode.blood:491`, `:907`, `:949`, `:1010`.

- Each copy says which instructions cannot change a list. They have to stay in step, and a mistake in one gives bugs like
  number 1. Splitting a key into base and offset is there twice as well.
- Fix: one function for each. About 25 lines less.

## Tried without finding a mistake

- Appends in groups, also after clearing entries: same as the interpreter in all four modes.
- Products too large for the new 2^46 check: same results, and about as fast as before (0.085 and 0.088 s).

## Not checked

- Nothing was built, and none of the fixes above were tried.
- The full suite, the eager build, random programs, ARM64 and the browser build were not run.
- `lua/gc.blood` was saved one minute after `goal-final29` was built. The note describes a comment change there.

## Scripts

Run each with and without `-joff`; the output has to be the same (`mem.lua` reports peak memory and time instead).

### `bounds.lua`

```lua
-- Rows of different lengths: is each row's own length checked?
local function f(rows, n)
  local s, miss = 0, 0
  for i = 1, n do
    local t = rows[i]
    local a = t[1]
    local b = t[4]
    if b then s = s + b else miss = miss + 1 end
    s = s + a
  end
  return s, miss
end
local long, mixed = {}, {}
for i = 1, 4000 do long[i] = {1.5, 2.5, 3.5, 4.5, 5.5, 6.5} end
for i = 1, 4000 do mixed[i] = i % 97 == 0 and {1.5, 2.5} or {1.5, 2.5, 3.5, 4.5, 5.5, 6.5} end
for _ = 1, 20 do f(long, 4000) end
for _ = 1, 3 do print(f(mixed, 4000)) end
```

### `idx2.lua`

```lua
-- `__index` replaced through a variable key, in compiled functions called from a loop that is not compiled itself.
local C = {} C.__index = C
function C.get() return 1 end
local D = {get = function() return 2 end}
local o = setmetatable({}, C)
local function get(t, k) return t[k] end
local function put(t, k, v) t[k] = v end
local function round(d)
  if d > 0 then
    put(C, "__index", C)
    local a = get(o, "get")()
    put(C, "__index", D)
    local b = get(o, "get")()
    local x, y = round(d - 1)
    return x + (a == 1 and 0 or 1), y + (b == 2 and 0 or 1)
  end
  return 0, 0
end
for _ = 1, 5 do print(round(100)) end
```

### `idx3.lua`

```lua
local C = {} C.__index = C
C.x = 1
local D = {x = 2}
local o = setmetatable({}, C)
local names = {"__index", "other"}
local bad = 0
for i = 1, 3000 do
  local k = names[i % 2 + 1]
  C[k] = i % 4 < 2 and C or D
  local want = C.__index == C and 1 or 2
  if o.x ~= want then bad = bad + 1 end
end
print("wrong", bad)
```

### `wrapup.lua`

```lua
local w = coroutine.wrap(function() while true do coroutine.yield("old") end end)
local co2 = coroutine.create(function() while true do coroutine.yield("new") end end)
local function go(n) local r for i = 1, n do r = w() end return r end
print(go(500))
print(debug.setupvalue(w, 1, co2))
print(go(500))
```

### `mem.lua`

```lua
local keep = {} for i = 1, 400000 do keep[i] = {i, tostring(i)} end
local t = os.clock()
for i = 1, 2e7 do local x = {i} keep[i % 1000 + 1] = x end
for l in io.open("/proc/self/status"):lines() do if l:find("VmHWM") then io.stderr:write(l, " ", os.clock() - t, "\n") end end
```

## Author follow-up verification

I re-ran the review scripts against `out/goal-final29` and compared each
against the same build with `-joff`. The review's findings are confirmed.

### Reproduced results

| Script | Expected (`-joff`) | `goal-final29` JIT | Modes affected |
|---|---|---|---|
| `bounds.lua` | `23815.5 41` on all runs | `23815.5 20` on all runs | 5.5, `--lua51`, `--luajit`, `--luau` |
| `idx2.lua` | `0 0` per line | `0 100` per line | 5.5, `--lua51`, `--luajit`, `--luau` |
| `idx3.lua` | `wrong 0` | `wrong 35` | 5.5, `--lua51`, `--luajit`, `--luau` |
| `wrapup.lua` | `old`, `new`, `new` | `old`, `old`, `old` | 5.5, `--lua51`, `--luajit`; `--luau` matched |

### Corrections and additions to the earlier optimization note

- **Findings 1–3 are genuine wrong-result bugs.** The earlier
  `2026-12-30-jit-optimizations.md` note described the optimizations and
  reported that `goal-check28.py` passed, but that check missed these cases.
  The note's implication that semantics were preserved was therefore too
  strong; the three fixes are required before any commit.
- **Finding 1 (bounds across unrolled loop copies):** the `IR_LOOP` cleanup in
  `Out.one` is bypassed because `trace_compile` handles `IR_LOOP` directly,
  and short-loop copies reuse `b_tab`/`b_len` state. Confirmed by
  `bounds.lua` reporting `20` misses instead of `41` in compiled execution
  while `-joff` consistently reports `41`.
- **Finding 2 (variable-key `__index` replacement):** `Gen.set_field` and
  constant-node trace stores clear `SELF_INDEX`, but the compiled variable-key
  store path through `g.place` updates an existing valued node without
  clearing it. `tests/chains.lua` only covered the constant-field path.
- **Finding 3 (`coroutine.wrap` upvalue cache):** the spare-slot thread cache
  is not updated by `debug.setupvalue`. This fast path came from earlier
  uncommitted work in the working tree, not this optimization pass, but it is
  present in `goal-final29` and my verification failed to cover it.
- **Finding 4 (GC pause and memory):** the local working tree already had a
  `2×` lasting-heap allowance before this pass, so the note's “2× to 3×” was
  relative to `goal-rt28`, not to committed `6375770` (`1.25×`, or `1.5×` for
  small heaps). The note also understated the memory effect: the review
  measured peak RSS rising from 217 MB to 290 MB and the single memory test
  slightly slower (`0.64 s` to `0.67 s`). The GC allowance should be decided
  explicitly, and speed measurements repeated after that decision because
  some observed gains may come from the extra memory.
- **Finding 5 (test coverage):** the note's “partial coverage” was accurate
  only as a warning, not as adequate verification. There are no regression
  tests for unrolled short-loop bounds, variable-key `__index` mutation,
  wrapped-coroutine upvalue replacement, grouped appends, or
  `Trace.tighten`.
- **Findings 6–7 (code quality):** the earlier note did not mention the
  line-number-based `F_SLOW` lookup in `ffi.blood` (from earlier uncommitted
  work) or the duplicated list-safety/key-splitting logic introduced in
  `tcode.blood`. Both should be addressed before committing; consolidating
  the duplicated checks would also reduce the chance of another bug like
  finding 1.

### What remains valid from the optimization note

- The list of changes and their intended purpose is accurate.
- The controlled paired performance measurements against `goal-rt28` are real,
  subject to the GC/memory caveat above; `trig`, `basic`, `ray`, and
  `raytrace` in particular may include a memory-pacing contribution.
- The note correctly recorded that the work is uncommitted, that
  `goal-final29` was built just before a comment-only GC edit, and that the
  full five-run suite and native ARM64 measurements were not done.

### Resolution (author, same day)

All seven findings were addressed in working-tree candidate `out/goal-fix30`
(HEAD remains uncommitted at `6375770`):

1. **Bounds memo across unrolled copies (fixed).** `lua/tcode.blood` now clears
   `o.b_len` and `o.push_ok` in the `IR_LOOP` branch of `trace_compile` and at
   the start of each unrolled `_round`. `tests/bounds.lua` matches `-joff` in
   all four modes and on the eager build, reporting `23815.5 41`; old
   `goal-final29` reported `23815.5 20`.
2. **Variable-key `__index` store (fixed).** Shared `g.place` in `lua/jit.blood`
   clears `T_ABSENT & ~SELF_INDEX` when the stored key is string `__index`,
   including the existing-valued-node path (`done`). `tests/idx2.lua` gives
   `0 0` and `tests/idx3.lua` gives `wrong 0` in all four modes; old
   `goal-final29` gave `0 100` and `wrong 35`.
3. **`coroutine.wrap` spare-slot cache (fixed by reverting cache).** The
   spare-slot optimization in `lua/lib_base.blood` / `Gen.wrapped` was removed:
   reading the upvalue cell again fixes `debug.setupvalue` (and avoids stale
   state from `debug.upvaluejoin`/shared cells). Cost: about 2% on `sieve`.
   `tests/wrapup.lua` gives `old/new` in 5.5, `--lua51`, and `--luajit`
   (`--luau` lacks `debug.setupvalue` and skips that branch cleanly).
4. **GC pause / memory (decided).** The final candidate keeps **2×** the
   lasting heap (not 3×, not the committed 1.25×/1.5×). `mem.lua` peak RSS is
   217 MB for `goal-fix30`, down from 290 MB for 3× `goal-final29` and equal to
   `goal-rt28`; the 3×-only `raytrace` gain disappeared in the paired
   measurement, confirming it was memory-driven. The optimization note now
   states the committed baseline and this deliberate choice correctly.
5. **Tests added.** `bounds.lua`, `idx2.lua`, `idx3.lua`, `wrapup.lua`,
   `appends.lua`, and `tighten.lua` were added to `tests/` and listed in
   `tests/run.sh`. `appends.lua` covers grouped packed-list pushes
   with clears/overwrites; `tighten.lua` covers arithmetic near the new 2^46
   base guard and old-mode 2^53 exactness limits.
6. **Line-number lookup removed.** `ffi_lua.blood` now returns `hooks, make`;
   `lua/ffi.blood` marks `make` `F_SLOW` via the returned function's proto id
   and fails loudly if the contract or source differs. `lua/ready.blood` was
   regenerated with `tests/ready.sh make`.
7. **Duplicate predicates consolidated.** `list_safe` and `key_add` in
   `lua/tcode.blood` replace the four duplicated list-safety lists and key
   base/offset splitting.

Verification: `out/goal-check28.py` passed on `out/goal-fix30` and on the eager
build (`/tmp/opencode/eager-fix30/opp-eager`) in all four modes; the new
regression scripts matched `-joff` in all four modes on both builds. Full
`tests/run.sh /src/references/lua` in the container with `COUNT=10 SEED=1`
ended `all passed` (66 Lua test pairs, eager build, compatibility/C API/real
projects, 380 random programs all `same`, encode, `blood test lua`).

Remaining open items: the five-run full 61-benchmark comparison and native
ARM64 measurements; the overall parity goal is not yet met.

## A bug that this review missed

Loops that store through a changing text key wrote to unrelated memory, from
`goal-ix28` to commit `22d82b6`. The review checked that `IR_STORE` clears `SELF_INDEX`,
but not that the table is still in its register there: `Trace.reads` did not name it.
GitHub's Windows jobs found it, and `a40aa84` fixes it (`marks` in `lua/loops.blood`,
`tests/marks.lua`). The cause, the tests and the speed are in
`2026-12-30-jit-optimizations.md`.

When an instruction's code reads another value, compare it with `Trace.reads`. And run
random programs with `--no-res`, not only the normal way.

Two more corrections: `appends.lua` as first added did not reach the grouped appends, as
`t[#t + 1]` reads the length again each time; it has loops with `t[i * 4 + 1]` and so on
now. And all of this is in `main` since `16132cb`.
