# O++ JIT optimization handoff

## Resume safely

Work paused after two OpenCode server restarts during an optional Python
rerun of `tests/fuzz/mixed.py` (300 seeds starting at 150827999, four
concurrent workers, extended timeouts). The cause is unknown. **Do not
restart that script or automatically resume interrupted jobs.** The full
suite had already passed. Start with read-only inspection. Ask the user
before resuming heavy tests or builds. Run one bounded check at a time.

## References

Consult `references/` whenever in doubt or when the user requests it. It
contains the upstream sources for comparison:

- `references/lua`: Lua, from https://github.com/lua/lua
  (commit `febad3d2559631411aaa9916597617ed5a76a185`).
- `references/luajit`: LuaJIT, from https://luajit.org/git/luajit.git,
  revision `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`. See
  `src/lj_opt_mem.c`, `lj_opt_narrow.c`, `lj_record.c`, `lj_trace.c`, and
  `vm_x64.dasc`.
- `references/blood`: anomalyco Blood, from
  https://github.com/anomalyco/blood (commit
  `37743b769c9addf5c6ed0357caede6d6e8979992`).

`references/` is gitignored and its checkouts are local reference copies;
do not edit them. If a reference checkout does not exist, ask the user
before cloning or pulling it; do not fetch any of them unprompted.

## Problems in other projects

When something is wrong in LuaJIT, Blood or another project that we use or compare
with, add it to `notes/upstream.md`, which says what an entry needs. Do not write
to those projects unless the user asks for it.

## Cross-mode optimizations

If an optimization can be applied to multiple modes without changing their
behavior, apply it to all of them. For example, an optimization taken
from LuaJIT's source that also works in the default Lua 5.5 mode without
diverging from Lua 5.5 semantics or introducing bugs should be implemented
there too. Verify every affected mode (default Lua 5.5, `--lua51`, and
`--luajit`) with focused tests and matching deterministic outputs.

## Why LuaJIT is faster: what is known

LuaJIT's side was read from `references/luajit` and small trace dumps of
LuaJIT (`ray 2 16`, `md5 2`, `scimark-sor 5`, `scimark-fft 2`,
`recursive-ack 9`, `coroutine-ring 200000`). O++'s side was checked on
2026-12-25 with `out/opt-dump --luajit` (`ray 2`, `md5 20`,
`recursive-ack 7`, `coroutine-ring 20000`, `scimark-fft 2`). The inputs are
tiny, so startup is overrepresented, and `opt-dump` is about an hour older
than commit `c66ef67`. Only the benchmarks that say so below were profiled.

LuaJIT has a more complete trace compiler: DCE, loop copy-substitution,
split, sink and assembly (`lj_trace.c:725`), folding, CSE and bounds-check
elimination (`lj_opt_fold.c`), alias analysis, forwarding and dead stores
(`lj_opt_mem.c`), invariant hoisting (`lj_opt_loop.c`), narrowing
(`lj_opt_narrow.c`) and trace-wide register allocation (`lj_asm.c`). O++ has
a smaller subset in `Trace.emit`, `Trace.lives`, `Out.one` and `places`.
That this explains the gaps is not shown.

By benchmark, in user cycles. Elapsed time gives nearly the same (medians of 15
runs, 2026-12-25): only programs with much memory differ, as the kernel's share
is not in user cycles.

- **recursive-fib (FIBx, was 0.68x), recursive-ack (0.75x, was 0.64x):**
  no trace starts, since neither has a loop: all of it is in `jit.blood` code,
  which puts calls of a function in itself up to 5 deep (`Vm.paste_call`), about
  as LuaJIT unrolls them. fib had only 12% more instructions than LuaJIT, but
  42% more cycles: the processor waited, for values just written to memory and
  for long code. Now `n - 1` after `n >= 2` is not checked for 2^53
  (`Gen.floors`), a value stays in rax over a jump that is the only way in
  (`Gen.brings`), a result is computed right into the caller's register
  (`straight` in `paste_call`), and calls of itself return without a jump in
  between. Before that: returns to the same function jump straight back
  (`Gen.selfs`, `Gen.hand_back`), and frames are written 16 bytes at a time
  (`Gen.put_wide`). Left in fib: real calls and returns, sums that are checked
  for 2^53, and mispredicted jumps. In ack, a return looked at three fields of
  the frames and then at the types of the caller's registers. Now a call by
  machine code leaves a number in the new frame's `cdst` (`Gen.passes`), and
  that alone tells where to go on, past the checks. `debug.setlocal` clears
  these numbers. Left in ack: checks of the arguments' types on entry, of what
  function the tail call has, and of `- 1` for 2^53.
- **ray (0.79x, was 0.57x):** 96% machine code. Before returns were
  recorded it had 1.8 times LuaJIT's instructions and 6 times its stores. Traces no longer load the record of a
  function that they know: its number is not given to another one
  (`Closure.traced`), and it can still be collected. Tried and taken out:
  liveness across branches and calls, as in LuaJIT's `snap_usedef`, for what
  exits write. 12% fewer stores, but only 1% faster, and md5 and chameneos
  got 3 to 4% slower.
  The main difference was returns. `group:intersect` loops over its
  children and calls itself. LuaJIT records through the return into the
  caller (`IR_RETF` in `lj_record_ret`: a guard on the caller, then the frame
  is dropped): 45 of its 126 traces do that, and 100 link to the one `ipairs`
  loop. O++ stopped there, so the return and the next `ipairs` step ran in
  `jit.blood` code. A scratch LuaJIT with only that turned off (`NYIRETL`
  instead of `IR_RETF`), `ray 5`, five runs each:

  | | Cycles | Instructions | Stores |
  | --- | ---: | ---: | ---: |
  | LuaJIT | 1766M | 6.8G | 210M |
  | LuaJIT without it | 2423M | 9.6G | 495M |
  | O++ (`8cce647`, untuned) | 2796M | 12.6G | 1301M |

  So it is worth up to about 60% of the gap; less is likely, as LuaJIT then
  falls back to its interpreter and O++ to compiled code. Extra instructions
  with one LuaJIT optimization off (one run each): fold 26%, fwd 16%, cse 15%,
  loop 12%, abc 6%, sink 0%. How much weaker O++'s versions are is not measured.
  Now side traces end at such a return (`Vm.rec_leave`): `IR_FROM` checks the
  caller, `IR_POP` stores the results and drops the frame, and what follows is
  a side trace of its own in the caller's frame. So no exit has to bring back
  a dropped frame. All returns to one place share that trace (`Done.after`).
  1.27x faster, 25% fewer stores. Not covered: root traces, varargs, and calls
  that want another number of results than they get. It did nothing for
  `recursive-ack` and `recursive-fib`, where no trace starts.
- **md5 (0.86x, was 0.59x):** three causes. The byte loop was recorded while
  its list was being filled, so later rounds, which overwrite, left it each
  time; `Vm.usual` now records it anew (also nsieve, 0.83x to 0.93x). Every
  guard kept its own snapshot, which kept values alive and 64 bits wide; in
  side traces, guards that rarely fail now share one (`Trace.share`). And
  overflow checks look at the one operand that can be large (`k` = 5). Left:
  6% hashes the long string, which LuaJIT samples, and tables' packed
  integers are unpacked for each load.
- **pidigits-nogmp (0.97x, was 0.68x):** 39% was in `Asm.loose_modulo`, for
  `x % 2^36` on floats, and `/ 2^36` was a real division. `IR_MOD` now computes
  `a - floor(a / b) * b` in place, and powers of two multiply by the inverse
  (`inverse` in `lua/tcode.blood`). In Lua 5.5 mode only for `a > 0` and powers
  of two from 1 on, where that equals `fmod`; the rest still calls. Left: 1.3
  times LuaJIT's instructions, partly bounds checks, which LuaJIT hoists.
- **coroutine-ring (1.13x, was 0.58x):** it was not the switches. `token == n`
  compares an integer with a float, and `==` had no machine code for that, so
  each round went through the interpreter.
- **scimark-fft (0.82x, was 0.69x):** 1.57 times LuaJIT's instructions, now
  1.33. Found in its traces: a rule for `IR_OFS` in `Trace.emit` that matched
  but did not apply skipped the look for the same instruction, so `v[j]` was
  checked twice; `rec_spans` gave up moving bounds checks out of a loop once
  it was made anew for any reason, now only if one failed (`Done.past`); a
  variable step was checked each round, now once before the loop (`k` = 5 in
  `Trace.tighten`); `i + 1` was kept for ways out only (`Trace.late`). Left:
  short loops are entered often, and each entry loads and checks all from the
  stack, while LuaJIT's side traces keep registers (`given` does so only for
  plain ways out); values in memory in the inner loop, for lack of registers.
- **array3d (1.13x, was 0.77x):** 2.4 times LuaJIT's instructions and 7 times
  its stores, now 1.4 and 3.5. `y` and `z` do not change in the inner loop, but
  `(z*ny + y)*nx` and their range checks were made each round: only loads were
  moved out. `Trace.hoist` now does that for sums and comparisons too, as
  `lj_opt_loop.c` does by copying the loop. And `self.changed = true` was
  written each round; a store of what is there already is now left out
  (`Trace.has`), as in `lj_opt_dse_ahstore`. LuaJIT does all of it in floats
  and has no check for `x*x`. Left: the check that `x*x` stays a whole number,
  the size and end of the list, which are loaded and written for each element.
  The 1.13x is user cycles, as in the rest of this list. In elapsed time LuaJIT
  was ahead until the list no longer got copied on its way from 32 to 64 MB:
  Blood's runtime raises glibc's `M_MMAP_THRESHOLD` to 32 MB, so `realloc`
  could not move the pages. The tool now keeps glibc's adaptive threshold
  (`opp_s_keep_malloc`): 54.3 to 41.7 ms, LuaJIT 50.4. Fixed thresholds were
  worse: 1 MB made lists of 200,000 that come and go take 1.9 times as long,
  16 MB slowed nsieve and euler14-bit by 7%. `libopp` still copies, as malloc
  belongs to the host program there.
- **k-nucleotide (0.97x, was 0.76x):** the hash of strings longer than 4 bytes
  ended in a multiplication, after which the last characters are only in its
  upper bits, but buckets go by the lower ones. `GGTAAA` and `GGTAAC` shared
  one, and 50,000 keys like `item_00042` had 50 strings to look at for each
  one found, now 1.4. Up to 2.1 times as fast for 20,000 such keys, the same
  for 200,000, and up to 23% slower for 500,000: the old hash put neighbours
  next to each other in memory. Twice as many buckets did not help. The hash
  is in `hash_bytes` and `loop_text`, which must agree. Left: cache misses in
  the string pool, and LuaJIT still makes such keys 2 to 3 times as fast.
- **scimark-sor (0.94x):** not rechecked. Cross-iteration forwarding closed
  most of the gap.

**Programs that nothing was tuned for** (`bench/programs.sh`, 2026-12-25, `7aa6d27` against `main`
`c66ef67`, both tuned builds, elapsed time, medians of 12): 12 that use the
libraries in `out/real` and 8 ordinary ones. The branch is 1.12x as fast on the
29 benchmarks, but 0.98x (Lua 5.5 mode) and 0.99x (`--luajit`) on these. Only
moses (1.21x) and a CSV reader (1.07x) gained; most lost 2 to 6%. In a check of
nine of them the loss was there with `6c95c7f`, the interpreter commit, and the
JIT commits after it changed little. Against LuaJIT they are at 0.61x, or 0.78x
without middleclass (0.005x: LuaJIT compiles all of it). Much of their time is
in `Vm.run`, `Vm.native`, `Strs.intern` and `Match.go`, not in machine code.

The event system (0.12x, now ahead) was all `...`: recording stopped at every
function that has it. The number of arguments is always the same in a loop's
code, so `...` is values like any other (`OP_VARARGPREP` and `OP_VARARG` in
`Vm.record`). With more arguments than parameters the function's registers are
above them, `Level.gap` slots further up than usual. `select` with a number from
1 on or `'#'` is recorded too. Not yet: a loop inside a function with `...` that
is hot by itself, and returns from one that the recording began in.

Edit distance (`leven`, 0.27x, now ahead) had three: `math.min` with three
arguments was not recorded, nor was reading an entry at 0 (`c[j - 1]` with `j` =
1), nor adding to a list whose table has something in the hash part. Now such an
entry is found with `IR_FIND`, and `IR_GONE` makes sure that the hash part does
not have the key after the new one, which `Table.absorb` would move. A loop must
not be recorded in a round that reads entry 0, though: its own code would be for
that round only (nsieve-bit got 1.8 times as slow). `Vm.too_soon` puts it off.
Left: small lists that grow leave the loop each time they are full.

The class library (`lib_class`, 0.005x, now level) had one: a field looked for
through `__index` tables that end at an `__index` function stopped the
recording, as for every method of a subclass in middleclass. Now that function
is called in the loop (`Vm.rec_get`), and `rawget` with a string is recorded.
Not yet: `__index` functions for keys that are no strings, and `__newindex`.

`inspect` (0.28x, now 0.32x) has no single cause. `type` had no machine code
outside loops' own code, so each call left it: 1.18x for inspect, and 1.03 to
1.16x for fennel, serpent, JSON, lustache, semver, penlight and luacheck. The
names are in `Vm.area` from `KINDS` on. Other built-in functions still leave
(`getmetatable`, `rawget`, `next`, `tostring`, most of `string`). Left in
inspect, against LuaJIT: `gsub` with patterns, `table.sort` with a function, and
adding new keys to a table.

`..`, `tostring` of numbers and strings, and `string.rep` with a changing count
are recorded now: C functions in `native/ffi.c` (`loop_join`, `loop_rep`) write
the text at the free end of the string pool and `text_id` makes it a string. They
give up, and the interpreter does it, when that needs a collection or more
memory, since loops keep addresses in the pool; such ways out are not counted
(`NO_TEXT`). Floats only in the old modes and with up to 6 decimals. Small loops
are 1.2 to 3 times as fast, but none of the 20 programs changed by more than about
3%: their loops stop at other things (`new key`, `string.format`, `gsub`,
`table.sort`, other iterators). LuaJIT leaves out strings that nobody needs
(`"a" .. b` in a loop that only takes its length), and we make them.

New keys that are strings, tables or functions are now added in loops
(`Vm.rec_key`, `loop_key` in `native/ffi.c`), and `getmetatable` of a table is
recorded. If the table has to grow, or another key would have to move, the
interpreter does it: loops may have that key's address. `IR_KEYED` says that what
was known to be missing may be there now. Tables with fewer than 8 nodes still
stop the recording, as they grow most of the time (probably why JSON still stops). Only
`lru` gained (1.09x to 1.12x). Loops that do nothing else got 1.1x: compiled code
adds a key in 25 ns anyway. inspect's `countCycles` stops at other things: it
calls itself, and its values have several types. How often a reason to stop comes
up says little about what it costs. Look at where the time goes first.

The game of life (0.49x, now 0.99x) had one: `a % b` of whole numbers was only
recorded for a constant `b`, and its sizes are variables, so its main loop was
never compiled. Now also for a variable above 0, and `//` too (`OP_MOD` in
`Vm.record`). What is less than `b` already is not divided. Writing the sizes as
constants showed the gain (102 to 48 ms) before any code was written. Not
recorded: a divisor below 0.

The word counter (0.55x, now 0.66x) spends its time in calls of built-in functions,
not in patterns or in anything that loops could record: LuaJIT takes 34 ms,
and only 41 without its compiler. `need_any`, `need_str` and `need_func` gave the argument
back through memory, written in two parts and read as one, for which the
processor waits at each argument. They are always in place now: `rawequal` went
from 31 to 21 ns (LuaJIT's interpreter: 11). `gmatch` loops take a round without
a call (`Vm.gmatch_step`, 64 to 36 ns), classes such as `%a` are looked up in a
table, and `upper` makes no buffer. The CSV reader got 1.17x, lustache 1.05x.
Look for the same waits elsewhere: in `perf annotate`, a 16-byte load right after
a call that is hot. Left: calls from machine code go back to the interpreter
each time, `find` and `next` gained little, and `Match.new` clears 512 bytes.

`inspect` again (0.33x, now 0.49x): 42% was `buf:put(s)` of `string.buffer`, which
left compiled code for the method and once more for the call. Copies of
`inspect.lua` with parts taken out showed that (1.55 to 0.90 ms without the
work in `put`) before any code was written. A small loop did not, as loops record
`put`. Now `OP_SELF` finds methods of files and buffers through `chain_from`
(`has_methods`), and `put` of one string calls `loop_put` (`N_PUT` in
`Gen.natives`): 1.02 ms, and LuaJIT 0.44. Next there: `"\n" .. rep(indent, level)`,
about 0.2 ms; the rest is spread out. Not done: `put` with more or other
arguments, other methods, and `b.put` without a call.

Two ideas from LuaJIT were measured and not built. Its traces go on after a call
that they cannot record (`lj_record_stop` with `LJ_TRLINK_STITCH`): with
`-Ominstitch=100000` it was 1.03 times as slow on the 20 programs without
penlight (inspect, JSON, words, lustache and serpent 1.08 to 1.18, teal 0.87),
and it has an interpreter to fall back to where we have compiled code. Putting
the parts of `a .. b` into a `string.buffer` one by one: at most 5% of inspect,
the only program here that uses one.

Built-in functions that machine code calls without leaving, in all modes (`Gen.helper`,
which calls the C functions of loops): `tostring`, `tonumber`, `string.char`
with one argument, `rep`, `upper`, `lower`; in place `getmetatable` and `rawget`;
and `pcall(f, ...)`. As a last argument, `f(tostring(x))`, they count as one
result (`single`). words 1.27x, rx 1.25x, inspect 1.11x, others up to 1.08x
(untuned builds). Counting calls by function showed what to take. Still leaving most often:
`find`, `gsub`, `gmatch`, `format`, `match`, whose code is in Blood; `insert`
when a list has to grow, `tostring` of tables, `next`, `concat`, `sort`.

Patterns (`gsub` was 27% of JSON's time and 30% of the CSV reader's): every search tried the whole matcher at each
character, as LuaJIT and Lua do too. After the first miss `Vm.skip` now goes to the next byte that the pattern can start
with (`Start` in `lua/pattern.blood`; sets get a table of 256 bits once they come up again). `find`, `match`, `gmatch` and
`gsub` use it. The first try is the whole matcher, so bad patterns give the same errors; only `gsub` with a pattern that begins with a set
looks for that first, as a miss there gives no error either. `gsub` copies what is between
matches in one go, makes nothing if nothing changes, and keeps its buffer and the captures (`vm.spare`, `vm.found`) for the next
call. 100 characters without a match: 1,039 to 78 ns (LuaJIT 406), with a set 2,330 to 201 (1,522). JSON, penlight and inspect
1.1x, CSV, serpent and fennel 1.03 to 1.07x. Left: short calls, 70 ns for an empty string against LuaJIT's 45.

One-byte strings: 27% of decoding JSON was `text_id` for `str:sub(i, i)`. Now the string of byte `c` always has id `c` + 1 and is
never freed (`Strs.new`), so nothing is looked up: `IR_BYTE` with type STR in loops, a short way in `Gen.short_sub`, and checks in
`intern`, `substring` and `text_id`. JSON 1.13x, decoding 0.83 to 0.63 ms; none of the other 19 programs clearly gained. Left in
JSON, against LuaJIT: ways out of short loops (12% of decoding), `string.format` (up to 1.10x for encoding), `table.insert`
(1.07x), joining and storing strings.

Dijkstra (0.75x), profiled only: 1.5 times LuaJIT's instructions and 2.3 times its stores, 71% machine code. Its inner loops (up and
down the heap, over the edges) are level with LuaJIT or ahead when each is timed alone. Together they are short loops, entered and
left all the time, as the loop around them is never compiled: it stops at `h[n] = nil` ("store of nil"), at new entries of `d` ("new
element") and at `h[i] = { nd, e.to }` (tables made in a loop can't be kept: "a table is needed"). In a small loop over edges a
`t[1] = nil` around it costs us 3.2 to 6.8 ms and LuaJIT nothing, and storing a new table 3.2 to 7.9, LuaJIT about 5 to 6.6. Copies
without the first two: 128 to 110 ms, LuaJIT 97 to 88. Without the first alone: 126.

Profiled again on `893b5dd`, by piece of machine code (40 searches, 730 ms, LuaJIT 538): the loop down the heap 30%, and it is as tight as LuaJIT's; `run`'s own
code and shared parts about 26%; adding to `d` in the interpreter and `Table` about 10%. Over 100 recordings stop at `d[e.to] = nd`, a new number key in the hash
part. With `d` filled before: 136 to 113 ms, LuaJIT 98 to 89. So `loop_key` takes number keys too now
(small loops 1.2 to 1.9x), and an entry of the hash part that was cleared is filled again without it (46 to 2 ms, LuaJIT 6). Dijkstra got only 1.04x of the hoped
for 1.1 to 1.2x (0.72x to 0.75x; 1.08x in 5.5 mode), and none of the other 19 programs gained. In small tables, small numbers still stop the recording: such a
table is often a list soon, and a loop recorded before that leaves each round (`pcall` got 5% slower).

semver (0.82x to 1.11x), profiled in copies of the library with parts taken out: sorting was level, parsing took 2.8 ms against LuaJIT's 1.6. 28% of that was `..`:
it builds its error messages for each number, needed or not, and each `..` outside of loops' own code left machine code. Now that calls `loop_join`
(`Gen.join`), as `tostring` does. `string.format`: a specification that is one letter skips the parser, the buffer is kept (`vm.spare`), and `%q` copies runs:
83 to 72 ns, and `%d.%d` 104 to 72 (LuaJIT 19, compiled). semver, serpent and JSON 1.07 to 1.10x, inspect 1.06x, lustache 1.05x, CSV 1.04x. Left in a join: about
100 cycles, much of it the hash, with two waits for bytes that were just written.

To pass LuaJIT there, counting the instructions that the interpreter still ran for each version showed what to do: `{ ... }` with 5 to 8 fields, a field that is set
to nil where nothing is (`g.place` gives the node `NOWHERE`), `return f(...)`, and `assert(x, f())` all left machine code. Now they do not. And the last 64 joins of two
strings are remembered (`JOINS` in `Vm.area`, emptied when strings are freed): each `..` with the same two strings again takes no hash. Parsing 2.49 to 1.57 ms, LuaJIT
1.58. Of the others, rx gained 1.16x and teal 1.11x (0.92x now). Offsets after `Vm.area` (`VM_CONT` to `VM_BLOB`) move when it grows. Left in semver: `match` and `format`,
whose code is in Blood, so each call goes through the interpreter.

A wrong flag, from the edit distance work (`21f0bc2`) on, and easy to reach from `893b5dd` on: `IR_PUSH` into a cleared list always cleared `T_ODD`, so the list
seemed one longer, a key could be in both parts, and `pairs` never ended. `tests/fuzz/clears.py` finds this, about 1 in 1,000 programs, as a timeout.

Of the three, `t[k] = nil` is recorded now for entries that are there (`IR_CLEAR`: it moves the end of the list back, and what was known
to be there is looked at again). The small loop: 7.0 to 3.8 ms, LuaJIT 4.9; Dijkstra and the other programs do not gain. Tables that loops
make and store: the first recording finds that a table is needed (`Trace.needs`), the next one makes it with `IR_MAKE` from the free tables,
as `Gen.new_table` does. The small loop: 8.1 to 5.8 ms, LuaJIT 6.6. Nothing in Dijkstra, not even in the copy without the other two, nor in
any of the 20 programs; kept because such loops are common. So the outer loop not being compiled is not what costs most in Dijkstra; short
loops entered and left are still the guess, not shown. Not yet: tables with a metatable, more than 16 elements or 4 fields.

`upper` and `lower` went byte by byte, looking up the text's address each time, so they could not be vectorized: 1,000 characters took 900 ns,
now 320, and with the JIT off 2,600 and now 360 (`flip_case`, `loop_case`). Left for long strings: all of the text is hashed, LuaJIT samples.

Objects that loops make and keep (`meta` 0.70x to 2.5x, `oop` 0.95x to 2.2x): `setmetatable` was only recorded for tables that are not made. Now also after
`IR_MAKE`, with a real store. Going from the loop in the main chunk to the same loop in a function showed something larger: `OP_SETTABUP`, so `a.x = v`
for an outer `a` and every store to a global, was only recorded for C data. Such loops were never compiled: `count = count + 1` 4.2 to 0.5 ns.
Of the 20 programs only `lru` gained (1.09x). Try small tests in a function too, not just in the main chunk. Not yet: `setmetatable` for other tables.

`pcall` (0.85x to 1.7x) was not the calls: `t[k] = nil` where there is nothing stopped the recording. Now that checks that nothing is there and does
nothing, or in a list without a metatable stores nil whatever is there. None of the 20 programs gained.

A crash, in version 0.3 too: a table that is only made in a loop and is in itself (`local t = {} t.y = t`) made `Trace.used` call itself
without end. `Trace.holds` finds it now, and the table is really made. `tests/fuzz/objects.py` finds this. `made.py` had made empty programs
in the container, whose Python is older, and those are all the same: `fuzz.sh` now says when a generator fails.

A wrong `#t`, much older: with lists of 16 bytes for each value (all lists, once one has held a whole number too large to pack, such as
`1 << 60`), a loop that filled a slot again after it was cleared left the end of the list where it was. `IR_CLEAR` with `k` = 1 moves it.
`tests/fuzz/clears.py` finds this; half of its programs for 5.5 begin with such a number.

A wrong result from `79a8c82` on, found by a random program: `c + 1` then `+ 65537` is made one sum, which counts on the look at
`c` that comes with `c + 1` (`k` = 5). If nothing else read `c + 1`, `Out.one` left out the look too, and sums past 2^53 were not
rounded. Only in the old modes. An instruction with a way out must not be left out because its result is not needed.

Ten libraries that nobody had looked at (2026-12-25, `266b4ce`, `--luajit`, medians of 5, against LuaJIT): markdown 1.68x, etlua 1.37x, tiny-ecs 1.13x, bump 0.86x,
xml2lua 0.84x, Jumper 0.68x, ftcsv 0.54x, tinyyaml 0.43x, LuLPeg 0.12x, pure_lua_SHA 0.02x; median 0.76x. The libraries are in `out/fresh`, the programs in
`out/fresh-programs` (not in git). Once tuned for, they are no fair test: take others. tinyyaml was `table.remove(t, 1)`, slower than in 0.3 since lists are packed:
`Table.shift` unpacked and packed each value. Now it moves whole cells, 16.5 to 0.5 us for 1,000 entries, tinyyaml 350 to 202 ms. Left, only looked at in a profile:
LuLPeg takes 797 ms here and 176 in 5.5 mode, probably as it uses
the FFI if there is one ("index of userdata").

SHA-2 (0.02x to 0.35x, 2,115 to 97 ms) was no gap in the compiler at first: the library tells LuaJIT from Lua by `({false, [1] = true})[1]`, which we had
as Lua does. LuaJIT begins with a copy of a table with all constant items, so other values win (`Comp.constructor`, only with `mode.binary`; not covered: a
key that is no constant before a constant item, `{ [k] = 5, 7 }`). Then it used the FFI, and that was slower still, until: shifts and rotations of 64 bits in loops
(`IR_BIT` with `k` from 64 on, `Vm.rec_bits`), `int32_t(x)` and the like (`C_SMALL`; such C data has its number in place), `s:byte(i, j)` with floats as places, room for 56
instead of 24 values in memory (`SPILLS`; `ROUNDS` is now at the end of `Vm.area`), and `Vm.other_type`: a loop recorded with a table in a variable that
has C data later was left each round, as ways out that make something do not count themselves. That last one is still so for all other guards: such a way out never gets code of its own.
Also as LuaJIT now: `bit` functions with a float next to a 64-bit integer take all of its bits. Left, per hash, 1.2 to 5 times LuaJIT's time: `blake2s`, `sha512` and `blake2b` most.
None of the other nine libraries, the 20 programs or the 29 benchmarks changed.

LuLPeg (0.09x to 0.32x, 2026-12-26) keeps its sets of characters in a C struct of booleans whose metatype has an `__index` function, as it uses the FFI if there is one.
A number key on such a struct went through three Lua functions of the FFI each time, and loops stopped there; now `Vm.own_index` gives the `__index` function for
it, in all loops. A loop that had read a *false* C boolean was rejected: the opposite comparison got `k` = 1, which on `IR_EQ` also means a string that must not
change. And a way out after such a read now goes on after it, so the C data that was read from is not made just to leave. A loop rebuilt because a list outgrew it
is rebuilt at most 3 times, not 30. Left, against LuaJIT (3x): loops are rebuilt for many function identity guards, `unpack` with 3 arguments and `tonumber`
leave the loop. Also tried: side code for ways out that make something (CNEW and tables), so that they count and get traces of their own. No gain on LuLPeg
or small loops that make tables, so it was not kept.

Closures made anew (2026-12-26): ftcsv's parser calls a local function of its own from the loop, so each parse made a new one. A call of a function with
upvalues is guarded by its identity, so the loop was recorded anew 30 times and then left every round. Once such a guard fails, the function's prototype gets
`F_ANEW`, and calls of it are guarded by the prototype and, for each upvalue, `IR_UPIS`: it is the same upvalue, or it is open at the same slot of the loop's
frame. Variables of that frame must then be read from the slot even if nothing assigns to them (`rec_up`), as each closure's are others:
`tests/fuzz/closures.py` finds that in half of its programs. 36 to 1 ns a round, ftcsv 1.1x. Also then: `string.find` without magic characters, or with
`plain`, is C code (`loop_find`) in loops and compiled functions: 45 to 11 ns.

LuaJIT, unlike O++, does not see `debug.upvaluejoin` in compiled code (LuaJIT issue 214, closed: not supported).

The rest of batch 1 (2026-12-26, 0.75 to 0.80 on the ten libraries):
- Pasted code cannot call a metamethod, so `__lt` in Jumper's recursive heap sent the rest of each call to the interpreter. After 64 of those a function is compiled without pasting (`Gen.pasted_event`): Jumper 1.2x.
- Loops stopped at a missing field below a class without `__index`, at nil stored under a metatable, and at new keys under a metatable. All are recorded now, and compiled functions add such keys (`Asm.no_newindex`).
- That let one loop grow 339 side traces and made Jumper 27% slower: the only limit was 1,000 traces in all. LuaJIT's `maxside` of 100 per loop is in (`MAX_SIDE`). Recording more is not always faster: time the program.
- Compiled functions made substrings of at most 4 bytes, and only ones that existed; the rest went to the interpreter. Now C makes them (`Gen.sub_string`): tinyyaml 1.1x, ftcsv 1.06x.
- A side trace with a table not yet made at its link left for the interpreter on every pass, uncounted, so it never got better. It is recorded anew with the table made: LuLPeg 1.1x.
- A way out to the interpreter costs about 9 ns (measured with `rawset`), so counting ways out says little. Pattern matching is about as fast as LuaJIT's on xml2lua's patterns.
Left: SHA-2 spends about 30% of its time compiling functions, 30 of 83 times again because a loop in them was traced; `unpack` with a range and FFI struct reads leave compiled functions (LuLPeg).

Batch 3 (2026-12-26, 0.54 to 0.83). What was slow, and is now in compiled code: `bit` with floats, `string.char`, `byte` and
`concat` passed to a call, 64-bit integers stored into smaller C numbers, `table.insert`, strings turned into C pointers (that
went through the FFI's Lua code), and `string.format` with `%s`, `%d`, `%x`, `%X` (the message of an `assert` is made on each
call) and `tonumber` with a base. A pattern set was rebuilt on every use when two shared a cache slot; which do depends on the
strings' ids, so one mode can be much slower than another on the same program. Left: md5 (casts and reading C data are not
compiled), utf8-lua (generates Lua code at run time; spread out), cw-lua (spread out).

Random programs found four bugs, three of them from the number keys that loops add: a cleared entry taken for a new key, one
refilled after the list had reached its key, and a sum given a look without a way out (older). When loops keep addresses into a
table, ask what the interpreter may move or add while they do.

Not as LuaJIT, in the interpreter too: `tonumber` with a base takes no `0x` and no fraction, and wraps large values instead of
rounding them; `string.format` rejects `%03s`; some arithmetic errors do not name the variable.

Batch 4 (2026-12-26, 0.65 to 0.71, left there). Now in compiled code: `string.char` with up to six whole numbers (base64
encoding 138 to 88 ms) and `string.find` of one class or set, as `"%S"` (dkjson 108 to 80 ms). Adding a side trace rebuilt the
lists of what all loops of its function keep alive, which grew with the square of their number (libdeflate 5%). A `find` that
found nothing gave `nil`s with old bits, which compared as unequal: `nil` has no bits.

Left: libdeflate spends about a third of its time compiling. Many copies of a function with variables of their own, as methods
made by a constructor, are slow: with 100 heaps a small program is 4 times LuaJIT's time, with 8 half of it. The compiled
function leaves at the upvalue that differs on each call. Stopping loops from pasting it did not help, nor did its guard on the
upvalue. `return unpack(t)` leaves machine code, and loops inside functions with `...` are not compiled (glue).

Batch 5 (2026-12-26, 0.70 to 0.81). Only one thing: a tail call of an object with `__call`, as `return Class{ ... }`, stopped
the recording of the loop around it (LOOP 444 to 103 ms). Left, not looked at further: `rawget` with a key that is no string
(LOOP's way to find a superclass), lua-string 0.42x and HC 0.49x.

Batch 6 (2026-12-26, 0.56 to 0.63, left there). Most of it was the FFI: what the engine could not do itself went through the
Lua code in `ffi_lua.blood`, at 100 to 1,500 ns a time. The engine and loops now do: a sum with a C array (arrays had no element
size), a struct's `static const` names, `ffi.copy` (from a string too, in loops only from a constant one), `==` between pointers
and with `nil`, `void *` where another pointer is wanted, `ffi.new` of a fixed array of numbers, and structs with `__gc`. bitser
0.16 to 0.27, strung 0.07 to 0.12. `string.format` of `%02x` and the like went through the general parser and two new buffers:
lua-colors 0.79 to 0.97. Left: strung reads and writes C structs in functions, which compiled functions do through the
interpreter's lookup; bitser recurses. luaqrcode (0.51) spends 30% compiling. Compiling a function after 100 calls instead of
20 took it from 90 to 73 ms, but made nbody 2.2 times as slow and bitser 18% slower. It compiles some functions 20 times, once
for each loop traced in them; that would take patching finished code. Reserving the assembler's buffer changed nothing.

Batch 7 (2026-12-26, 0.67 to 0.80). Recorded in loops now: `unpack(t)` of a short list, a step of `ipairs` called by hand, a missing key
past a metatable without `__index`, and a constant table as a key. Compiled functions take `getmetatable` of a number. And the old modes
were wrong: `table.insert`, `remove`, `concat`, `move`, `sort` and `unpack` called `__index`, `__newindex` and `__len` there and took userdata,
and the `ipairs` iterator returned one `nil` at the end instead of nothing. cron-lua 0.36 to 0.79, lua-class-system 0.41 to 0.75, coil 0.47 to 0.58.
Left: luafun (0.38) leaves a loop that many function pipelines share, 440,000 times; the ways into the others stop at things like `getmetatable`
and `unpack(t, i, j)`, and recording `ipairs` there gained nothing. In coil a compiled function that calls a built-in it does not know
(`coroutine.wrap`) runs its rest in the interpreter, and each new coroutine clears a 19 KB stack (7% of its time). `#{1, nil, 3}` is 3 here and 1
in LuaJIT: both are borders.

Batch 8 (2026-12-26, 0.70 to 0.81; three runs of four gave 0.81, one 0.79). Loops now make tables with room for the fields that they
get afterwards (classic 105 to 49 ms). Compiled functions call an `__index` function for a missing field or method (stateful 189 to 137 ms).
Pasted functions know a string's methods and compiled `pairs` takes a table with a metatable (30log 76 to 66 ms). The `__metatable`
field stays in machine code. Knowing string methods first made semver 10% slower, for two reasons. There is no way back into machine code
between a call that was compiled as giving one result and the instruction after it, so when `format` left in `assert(x, fmt:format(y))`,
the rest of the function ran in the interpreter: it now steps over one more instruction. And `format` left each time for `%q`, which it
now writes for strings without control characters. Left: date 0.47 (`gsub`, `find`, `unpack`, and `(n > 0 and floor or ceil)(n)`), stateful
0.51, hump 0.63 (collections; `math.max` of an integer and a float is not recorded).

Batch 9, the last (one library, luapower's heap: 0.18 to 0.33, left). Its heap of C structs took 44 times LuaJIT's time: `t[i] = t[j]`
went through the FFI's Lua code, and no loop with it was compiled. The engine and loops copy the bytes now (433 to 135 ms for that part,
LuaJIT 10). Left: the loop leaves 120,000 times at ways out that have to make references to structs, which never get code of their own;
compiled functions read C struct fields through the interpreter; and a compiled function does not expect the closures that each heap
has of its own. Tried without gain: trying side paths again that failed at a `return`, and side paths that return to a caller that
wants another number of results. Also seen: two anonymous structs declared by the same text are one type here and two in LuaJIT, as
the FFI keeps the types that it has parsed.

All nine batches, looked at again (2026-12-26, `e4a8ed3`, `--luajit`, geometric means against LuaJIT). Three builds in one run, on the 69 drawn
programs that run on all of them: 0.62 with the build from before the batches (`4966444`), 0.65 with the one that each batch was first measured
with, 0.78 at the end. So programs that nobody had tuned for gained about 6%, and the rest came from looking at them: expect about 0.65 for a
new library. 23 of all 81 are ahead of LuaJIT, 11 below 0.5. The 20 programs gained 1.05x (1.07x with `--luajit`), `lru` most (2x); the 29
benchmarks did not change.

What these numbers do not show: all of these programs keep little alive. With 100,000 small tables more in memory (made in `LUA_INIT`, the time for
that taken off), batch 7 goes from 0.80 to 0.74 and batch 8 from 0.86 to 0.76: O++ takes 1.12 and 1.18 times as long, LuaJIT 1.03 and 1.05.
classic takes 1.72 times as long, hump 1.43. A likely cause, not shown: loops that store objects leave while the collector marks, as they have no
write barrier. Estimate the gain before building one.

Loops with more than 100 ways are slower since `MAX_SIDE` (60 ways and 4 functions: 145 to 235 ms), and then as slow as LuaJIT's. Not as LuaJIT, in the
interpreter too: `tonumber("-0", 10)` gives 0, not -0.

Three general costs, step 1: leaving compiled code (2026-12-26, `e4a8ed3` to `g11p`, the 81 programs with `--luajit`: 0.76 to 0.83 of LuaJIT's speed, its share of the
time 13.0 to 7.0%). Counting why compiled code is left, over all programs, showed that only a quarter were calls of built-in functions, and that getting out and in
cost more than the work. So:
- `Vm.go_on` does what machine code left for and goes back in, without `Vm.run` (`step_one` has the instructions that it knows). What it does not know costs
  a little more than before, as it is tried first: add an instruction there if a program leaves for it all the time (`gmatch` loops were 5% slower until then).
- Compiled functions: `return f(...)` and `return unpack(t)`, numbers in C data (`loop_spot`: a small table of places in `Vm.area`), `==` of objects without `__eq`,
  `<` of strings, `table.remove(t, i)`, and `__index` functions of strings and for number keys. Ways in skip the type checks of registers that are not read any more.
- Free tables are in five lists by their number of nodes. With one list, `{ x = 1 }` after `{}` left each time. A loop asks for a size too, and the
  interpreter has to fill that list (`nodes_for`), or the loop leaves for good. Such a loop counted list elements as fields: `{ i, 2 }` got two nodes that count
  for the collector, and Dijkstra had one more full collection (1.2 times as long).
- Without gain and taken out: remembering which built-in function a call that was compiled blindly turned out to make, and compiling again with that.
memoize 2.1x, lua-string 1.7x, lua-colors 1.6x, allen 1.4x. Slower: `sha2` and luaqrcode (0.95 to 0.97), which compile more, knife 0.96x, k-nucleotide 0.96x (1.4% more
instructions; not looked into). A share alone is no measure, as it grows when others shrink. Left most often: `find` and `gsub` with patterns, new keys in tables that are full.

Step 2: compiling (2026-12-26, `caee3ca` to `h4p`, 0.826 to 0.847). 81 programs made 2,722 first compiles of functions and 3,289 repeats, most of those because a
loop in the function had got code of its own. Now each loop head in a function's code has room for a jump (`Asm.gap`), and `Vm.aim_loop` puts one to the loop's code there.
Compiling takes 11% fewer cycles, sha2 is 1.30x, libdeflate 1.21x, luaqrcode 1.16x. A function is still compiled again when a loop's code is thrown out or it gives up.
Mind two things there. A loop's code that leaves at its own start comes back *behind* the round counter, or both send each other round for ever. And the jump at the
start of a round goes to `Head.save`, not `Head.out`, as numbers in registers are lost otherwise (`tests/heads.lua`).
- Without gain and taken out: other thresholds for `HOT_EXIT` (75: +0.002, with as many programs slower as faster; 12: -0.014; more for loops with many ways: +0.001),
  and tighter loops in `Gen.flow`, `Gen.live` and `Trace.places` (+0.001). The profile of both compilers is flat, so only compiling less will help.
- A broken build of this took 10 GB and froze the computer twice. Run a new build over all programs with little memory first.

Step 3: strings and patterns (2026-12-26, `5683914` to `n1p`, +0.002 to +0.005 of LuaJIT's speed, so hardly anything). Strings from 32 bytes on are hashed in four parts
that do not wait for each other (`hash_bytes` and `text_id` must agree). `Match.go` does not call itself for captures (`Match.or_back` puts them back where it tries
several ways), and goes on after `x*` and `x+` only where the character is that has to come next. xml 1.08x, md, i18n-lua and yaml 1.05x.
- Without gain and taken out: `table.concat` with the kept buffer, and remembering which bytes a set has while it runs over a text.
- The cost is in many small pieces. Not tried: patterns translated once instead of read each time, and `find`, `match` and `gsub` with patterns without leaving compiled code.

All three steps together: 0.757 to 0.854 on the 81 programs (median 0.806 to 0.875), 1.05x on the 20 known ones, 1.00x on the 29 benchmarks.

The check on 20 libraries that nobody had looked at (2026-12-26, measured once, `n1p` against `b9` and LuaJIT; programs in `out/goal/batches/final`): 0.802 to 0.879, median 0.843 to
0.891, 1.10x as fast, against 1.13x on the 81. So general costs carry over to other code, unlike tuning for single programs (1.06x). 7 of the 20 are ahead of LuaJIT. Slowest: liluat 0.34 (and
0.95x of before), lua-algorithms 0.45, lua-classy 0.54, cparser 0.70; not looked into. One, lua-template, did not run in either: `_ENV` was visible in the older modes, as the compiler
calls the hidden place of the globals that. A program's own `_ENV` has another name now (`Comp.own_name`).

The slowest of those 20, looked at then (2026-12-26, untuned builds, `j0` to `j5`, against LuaJIT; they are no unseen programs any more): liluat 0.33 to 0.65, lua-algorithms 0.45 to
0.69, lua-classy 0.51 to 0.90, the 81 programs 0.836 to 0.840, none slower by more than 3%. They had nothing in common, but none of the four causes was about one library:
- `setfenv` on a function that nothing had called yet threw away all machine code of the program: `debug.upvaluejoin` did, whenever the old variable was one that nothing assigns to, as every
  chunk's `_ENV`. Now only if loops (`Closure.traced`) or other functions (`Closure.pasted`) know that very function. Such a function's number is not given to another one until all code goes.
- A text that `load` gets again (the last 16, until a collection ends: `Vm.texts`) is not compiled again: a new function with the same code. Alone, either of the two made liluat slower or gained nothing.
- A loop was not recorded if an inner `for` loop's first check could come out differently, though a `break` left that in its first round (shellsort). Now only `OP_FORLOOP` and loops that do not run count.
- With the keys x, y, w and h a table of 4 nodes has one of them in another's place, so each new object left its loop: a key would have had to move, and loops may have its address. In hash parts
  of up to `SMALL_HASH` nodes no key moves any more (`Table.place`, `loop_key` and `Asm`'s shared code must agree). For all sizes it made lookups in a table of 60,000 whole numbers 40% slower.
- Shellsort then still took 3.6 times LuaJIT's time (198 ms, now 59 and LuaJIT 56): an inner `for` loop that counts down by a variable was recorded for that one step, so each of 121 steps got a side
  path of its own, up to `MAX_SIDE`. Now it checks that the step is below 0, as it did for steps above 0. And one that counts down and runs once stopped the recording ("long loop").
Left: liluat's generated code gets a new `_ENV` for each page, so its loops are recorded again.

Pointers (2026-12-26, after 0.4, untuned builds): `p - q`, `p < q`, `1 + p` and `p + 1LL` went through the FFI's Lua code and stopped every loop, so `while p < e do ... p = p + 1 end`
took about 700 times LuaJIT's time (1,154 to about 3 ms for 3 million steps). Now the engine and loops do them (`Vm.pointer_math`, `Vm.same_pointers`, `Vm.rec_distance`), and compare addresses and
`uint64_t` without a sign by turning the highest bit round. Walking is at 0.6 to 0.7x of LuaJIT's speed, distances and sums are ahead. Left: `if p + i % 9 == q` (6 times LuaJIT's time), as the way out has
to make the C data of the sum, and such ways out get no code of their own.

A wrong result, in 0.4 and older (with `C[1][k]` through an `__index` function from `8060c0e` on, in small loops in 0.3 too): a new field of an object that only a loop makes (`IR_NEWKEY`) did not look
at `__newindex` of its metatable. `rec_key` did, for tables that exist. `tests/fuzz/classes.py` found it, once in all the programs run before the release and after.

Another one, new in 0.4 (from `800de84` on): `cdst`, which `Gen.passes` uses for the quick way back, stayed in the frame when a tail call put another closure of the same function there. The caller went on
with r13 at that closure's upvalues. Tail calls to anything but the running closure clear it now, in `Gen.tail_call` and twice in `lua/run.blood`. `tests/fuzz/recurse.py` found it, 3 times in 3,750 programs.
Whatever puts another function into a frame has to do that.

Ways out of loops that make something (2026-12-27, after 0.4.1; 81 programs 0.852 to 0.859 of LuaJIT's speed, median 0.875 to 0.893). A loop left where C data, a table or a part of a string
is not made yet went through the interpreter each time and was never counted. Now such ways out are counted, and the code after them gets only the parts, in stack slots from `PARTS` on
(`bare`, `parts`, `Vm.again`), as `lj_snap_replay` does; an open list of values at a way out no longer stops that either. C data that is really needed is made in machine code (`IR_BOX`).
A pointer walk with a condition 1,351 to 16 ms, knife 1.33x, lua-class-system 1.24x, heap 1.22x, luafun 1.19x. What to mind: one object in two variables has to stay one, and when code after a
way out goes round by itself, the parts have to go round too (`Trace.next_parts`). A threshold of 200 instead of 25 for ways out with tables gave less.

C data in compiled functions (2026-12-27; 81 programs 0.852 to 0.861 with the step before, bitser and strung 1.24x, heap 1.15x more, lulpeg 1.09x). `Vm.find_spots` follows the types of C data through a
function's registers, from what is in them now, and `Gen.c_place` and `Gen.c_sum` read, write and add in place after a look at the type; results that are C data are made there too (`Asm.new_box`, shared with
`IR_BOX`). `Ties.types` keeps the types alive whose numbers are in machine code. Numbers alone gained nothing on real programs, though small functions got 4 to 5 times as fast: pointers, sums, struct copies and
calls of methods did. Also: a look for `t[nil]` no longer leaves, and `tonumber` of C data does not run Lua code. Not built: `ffi.copy`, `ffi.cast`, `ffi.new` and `ffi.string` without leaving (45 to 80 ns
each, about 0.005 on the average; md5-lua would gain most). Trap: `IR_BOX` and `IR_MAKE` begin with the same lines; a scripted edit hit the wrong one.

Many copies of a function (2026-12-27; 81 programs 0.863 to 0.890, median 0.906 to 0.935; binaryheap 2.1x, knife 1.8x, luafun 1.3x, lua-lockbox 1.25x). Loops knew a function that is made anew by its code, but
wanted each upvalue to be the very same one, so 100 objects made by a constructor got up to 100 side paths, tried one after another. Now `Vm.ups_of` remembers which upvalues of a function differ between its
closures, and only those are found through the closure at run time (`IR_UPAT`, `Vm.moves`), closed or still on the stack. Two closures may share a variable, so a store through one ends what is known of the others.
Small loops 3 to 5 times as fast with 100 copies; with 2 to 8 copies some are slower (heap 0.96). Compiled functions do not have this: with many copies they make real calls instead of pasted ones, about 6 ns
each, and only 11 of the 81 programs come there. `tests/fuzz/copies.py` tests it.

Compiling less (2026-12-27; 81 programs 0.892 to 0.915, median 0.937 to 0.956; luaqrcode 1.23x, libdeflate 1.17x, heap 1.14x). A function was still compiled again whenever the code of one of its loops was
thrown out to be recorded anew, or the loop was given up: 828 times over the 81 programs, 2.6% of the time, now 60. `Vm.free_loop` puts the fillers back where the jumps to the loop's code were, so the loop
counts its rounds in the function's code again, and `Vm.pass_loop` jumps over that count for good. The latter only for functions whose code was made while no loop in them had code of its own (`Head.plain`).
The first code of a function knows a little less than one made later: beholder 0.97x, and the edit distance (`leven`) 0.95x. And `Vm.traced` went through all loops for each recorded instruction; `Vm.begins` now says first whether there can be one.
What is left is flat: first compiles 4%, side paths 3% (5,700, 164,000 cycles each; only 14% of them run less than 30 times).

Patterns (2026-12-27; 81 programs 0.922 to 0.968, median 0.963 to 1.050; md 1.59x, xml 1.51x, smallfolk and lua-utf8-simple 1.38x, 13 others 1.05 to 1.34x, none slower). The matcher itself took 35 to 50% of
the programs with most patterns, and what is around a call most of the rest. Now a pattern is translated once it has been tried twice (`Plan` in `lua/pattern.blood`: steps, and a bit for each byte of a set), for 128 patterns, until
strings are freed; one with a mistake stays with the old matcher, which gives the error when it gets there. And `loop_match`, `loop_got` and `loop_gsub` in `native/ffi.c` go through the same steps for compiled functions and
loops: `match`, `find` with captures, and `gsub` with a string. -1 (0 for `gsub`) says that the interpreter has to do it. `match` of a word 58 to 23 ns (LuaJIT 42), `gsub` that finds nothing 49 to 11 (87).
Traps: sets made by trying all 256 bytes made i18n-lua 1.33x slower, as patterns that share a place in the table are translated again and again. Blood puts larger fields of a struct first, whatever the order they are written in,
so C has to declare them that way. And a loop that was recorded with a plain pattern takes the end of a match from the pattern's length: it needs `loop_find` to refuse others. `tests/fuzz/patterns.py` finds that now.
Left: `gsub` with a function or a table, `gmatch` outside of a `for`, and calls as `return s:match(p)` still leave.

Closures made in loops, estimated and not built (2026-12-27): recording stops at them 369 times in 37 of 81 programs, but one costs 12 to 20 ns here and 25 to 56 in LuaJIT. If all of them took 20 ns less, the average would
go up by 0.008. Copies of three libraries without the closures: lua-simple-xml-parser 47.6 to 48.6 ms, lua-colors 39.5 to 38.5, lua-fsm 78 to 63 (that is without making them at all). LuaJIT gains more from that, 93 to 49.

All steps of 2026-12-27 together, in one run (tuned builds, 0.4.1 against `30e1231`, `--luajit`): 0.840 to 0.949 on the 81 programs (median 0.869 to 1.012), 1.07x on the 20 known ones, 1.00x on the 29 benchmarks.
On 15 libraries that nobody had looked at (measured once): 0.988 to 1.058, median 0.993 to 1.088, so 1.07x as fast, against 1.13x on the 81. None got slower by more than 3%, 8 of the 15 are ahead of LuaJIT.
lua-bert (2.9x) lifts that average: without it, 0.91 to 0.98. Slowest: lua-graph 0.52, pdf-lua 0.72, lua-channels 0.72 (not faster than before); not looked into.

Looked at and not built: a write barrier in loops, which leave while the collector marks. A build that ignored marking altogether gained 0.775 to 0.781 with 100,000 tables in memory on batches 7 and 8 (hump
1.17x, no other above 5%), and nothing without them. What a full memory costs there is the marking itself. `FULL=1 out/goal/all.sh` measures with a full memory.

Jumper and lua-graph (2026-12-27, branch `graphs`; jumper 794 to 513 ms, LuaJIT about 400; lua-graph 107 to 101, LuaJIT 53; 81 programs 0.966 to 0.984, the 15 newer libraries 1.064 to 1.108; binary-heaps 2.0x).
Small copies of jumper's heap pointed at the recursion, but a heap with loops in jumper itself gained little: the copies' objects all had the same layout. Try the likely fix in the program itself before building it.
- Loops check in which node a field is, as LuaJIT does (`IR_HREFK`). Jumper's nodes get 9 fields in changing order, so half have 8 nodes and half 16, and each mix had side paths of its own. `Vm.shapes` now remembers where
  each instruction found its field, and once objects *with the same metatable* differ, `IR_FIND` looks for it. Different metatables do not count: those are told apart anyway, and lua-class-system lost 16%.
- A function without loops that calls itself only right before it returns nothing: its start counts as the start of a loop (`Gen.rounds`), and the call links back to it with a new frame. `IR_ROOM` looks for room before
  the call, as after it an endless recursion takes all memory. Only for the start of a function: loops inside recursive functions got slower with it. `tests/fuzz/descend.py` tests both.
- `{}` gets room for the fields that the function surely sets afterwards (`room_at` in `lua/code.blood`), so `tests/ready.sh make` has to run after changes there. `setmetatable(t, m)` as a statement stays in machine code.
- A side path that found a list full by chance was never tried again; now once more, later.
Slower: libdeflate 0.95, lua-class-system and luafun 0.96, and with 5.5 semantics leven 0.93 and events 0.94. Left in lua-graph: about 60% is compiling, 556 pieces for 80 loops, many short algorithms, no single cause.

strung-lua and utf8-lua (2026-12-27, branch `cdata`; strung 263 to 129 ms, LuaJIT 50; utf8-lua 256 to 162, LuaJIT 101; 81 programs 0.986 to 1.005, csv 1.16x, the 20 known ones 1.01x, the 29 benchmarks 1.00x,
the 15 newer libraries 1.116 to 1.120).
- C data in compiled functions and loops: calling a type such as `const char *` with a string (`loop_ctext`; 166 to 17 ns), `ffi.copy` and `ffi.string` with a length (`SP_COPY`, `SP_STRING`, `loop_bytes`), and constants of a struct
  (`SP_CONST`). `Vm.call_spot` finds such calls. `loop_ctext` gives up when copies of dead strings wait to be freed, as only the interpreter does that. Left in strung: `C.malloc`, new structs with `__gc`, `p == nil`.
- `Gen.c_data` believed that a register has a table if one was in it when the function was compiled, also where `spots` knew better. Which one was in it depends on when that is: bitser got 1.25 times as slow by an unrelated change.
- Loops in a coroutine that read or write a variable on the stack of another one stopped the recording: 5 times as fast now (`Vm.elsewhere`, `IR_UPAT`). utf8-lua alone got 10% slower by that, as its loops died with their functions.
- utf8-lua keeps functions that it makes with `load` in a weak table, so each collection cost it all of them. LuaJIT keeps a function for as long as a trace knows it (`gc_traverse_trace`); we do not, and doing so gave only 233 ms. Now
  `Vm.texts` outlives three collections after its last use, with the code of the functions, unless the program itself calls `collectgarbage()`. The functions are new ones, so a program cannot see it.
- `tests/fuzz.sh` asks LuaJIT's interpreter where its compiler disagrees with us: the C data programs hit mistakes of LuaJIT's compiler about once in 500.
- Not as LuaJIT, found on the way: `collectgarbage("setpause", n)` changes nothing here.

towers and permute of "Are We Fast Yet" (2026-12-27, branch `towers`; towers 401 to 202 ms, LuaJIT 51; Luau's `qt` 393 to 249, richards 216 to 149, recursive-fib 1.16x; 81 programs 1.009 to 1.011, the 20 known ones 1.00x,
the 15 newer libraries 1.121 to 1.115):
- Machine code wants 1,112 free slots for a call (`Asm.limits`), the interpreter made the stack longer only below 857. A new stack has 1,200, so at a depth of 90 to 340 slots each real call went through the interpreter. It looked
  as if `error` in a function was to blame, as such a function is not pasted. `Vm.widen` makes room when machine code has left. Longer stacks have to go through `Vm.has_spare` too, or waiting coroutines keep them: 649 MB, not 113.
- `t[n] = nil` for the last element left compiled functions each time (`Gen.set_slot`), so each pop of a stack did. Now only if the element before is nil too.
- `o.next = v` where `next` was cleared before stopped the recording ("new key") in tables of fewer than 8 nodes. It is stored in place now.
- An older crash: loops keep the number of a function without upvalues (`Level.cl`), but nothing kept that number from being given to another one. `rec_enter` marks all of them as `traced` now.
- `tests/fuzz/stacks.py` tests all this. A list with holes has several borders: do not ask for its length in random programs.
Left in towers: spread over real calls and fields. permute has no single cause, and LuaJIT takes 25 to 290 ms for it from run to run: time it more than once.

Registers kept between pieces of loop code, measured and not built (2026-12-27): ways out write all values to the stack before the next piece, which may take some from their registers (`Vm.given`). All of that, with looking up where to go,
is 2.6% of the time of the 81 programs (median 1.1%, lpriorityqueue 19%, fannkuch 31%), so at most 1.03x, and 1 to 1.5% is likely. Going back into a loop is through the stack in LuaJIT too (`asm_tail_link`).

raytrace of Luau's benchmarks (2026-12-27, branch `raytrace`; 5.5 mode 412 to 338 ms, `--luajit` 314 to 288, LuaJIT about 200; the 81 programs 1.006 to 1.005, the 29 benchmarks 1.00x):
- A function that is compiled again without guesses about number types also lost the nested built-in calls (`single`), so `max(a, min(b, c))` left compiled code each time. `Vm.paste` runs then too now, and `max`, `min`, `abs` and `atan`
  count as giving one result. Two traps, both found by `tests/fuzz/nested.py`: a way through `Gen.natives` that returns early skips what a `LONE` call has to do at the end, and a `LONE` call of an object with `__call` has to leave.
- Older: `math.max` and `math.min` did not make numbers of strings in the old modes.
- Without gain and taken out: pasting `g` in `f(g(x))` (small tests 1.3 to 1.8x, the 81 programs 0.981 to 0.980), keeping pasted functions once guesses are dropped, and reading ahead while marking (the wait only moved to the read).
Left: the collector takes about a third of the time once warm, 85 ms a round, but LuaJIT's takes about as much (78, of which `free` is half; a stripped LuaJIT hid that). We collect 1.9 times as often, as we allocate 1.7 times as much
(307 against 178 MB a round): LuaJIT leaves out more short-lived tables. Per freed object ours costs no more (about 190 cycles against 235). So look at the allocations, not at the collector.
In 5.5 mode, coordinates mix integers and floats, and each mix gets a side path of its own; loads that take
either are only possible in the old modes, as a program can see the type in 5.5.

After a memory peak (2026-12-27, branch `peak`): a sweep looks at every slot there ever was, and slots were never given back. After 3 million small tables a loop that makes tables took 6.4 s instead of 0.09, for each collection of 1 MB walked
over 3 million empty slots; peaks of strings and functions slowed down tables too. Now `Vm.pause` waits for `SLOT_PAUSE` bytes per slot at least, and `Vm.trim` cuts off the empty slots at the end after each sweep, if they are more than half. With 32 instead of 16 bytes
the longer pause made so many new slots that memory grew. One live object at the end still keeps all slots before it, which happens easily: anything made right after the peak does it. Then the pause helps (0.24 s, LuaJIT 0.37), and `Vm.strip` frees what the empty slots still hold
(389 to 248 MB; the slots themselves are 183). Blood's allocator keeps a quarter of the most small blocks there ever were, from 4 to 64 MB (`slab_keep_limit`). `Vm.trim` is called after `Vm.sweep`, not in it: that made the sweep's loop slower (8% in a loop that only makes tables). To test such changes: a build with `TRIM` and `PEAK` 0, `GC_CHECK`, and `GC_MIN`, `GC_SMALL` and `GC_STEP` of some KB.

A crash, in 0.4 and older, that `tests/fuzz/nested.py` found once in about 8,000 programs: a function pasted into itself calls a built-in function in place, as `return add(a, 1)` with `add = math.max`, and `add` becomes a Lua function later.
`Gen.call` then made a real call from the pasted code, without the frames of the pasted functions. In pasted code it leaves now, which makes them. A call that is not `OP_CALL` with k has to be one of a built-in function there.

sieve of Luau's benchmarks (2026-12-28, branch `sieve`; 2,027M to 1,631M cycles in untuned builds, LuaJIT 1,061M): it is a chain of up to 168 coroutines, not a sieve over a list. `Vm.mark_exec` cleared the unused slots of each
coroutine's stack, 1,200 of them, in every round of marking. Only the last round needs that (`Gc.last`, `Vm.wipe`), also for coroutines that were marked in an earlier round and did not run since. Without those, random programs on a build that
stops at a freed table in a stack found nothing in 2,100 tries, so the slots below where a coroutine waits seem to be always written; do not count on it. In tuned builds 2,586M to 1,645M (0.4.1 was slower than an untuned build: training made that loop slow); the 81 programs 1.014 to 1.015, `coil` 1.07x, the 29 benchmarks 1.00x.
Switches are level with LuaJIT. Left: about 3,000 cycles in the interpreter for each new coroutine, which leaves compiled code 4 or 5 times, and 19 KB of stack for each.
To test the collector: `collectgarbage("step")` is always a full collection here, and below 1 MB in use so is every other one (`GC_SMALL`).

scimark of Luau's benchmarks (2026-12-28, branch `scimark`; it uses the FFI in LuaJIT mode). Two causes, neither about scimark:
- The first use of the FFI took 10 ms: `lua/ffi_lua.blood` was compiled from source, and its main function, which runs once, became machine code because of its short loops. Now it is in `lua/ready.blood` as the other library code is
  (run `tests/ready.sh make` after changes), and that function has `F_SLOW`: 19.7M to 6.6M cycles. The chunk name `=[ffi]` alone says that its integers wrap (`Vm.load`). About a fifth of what is left is `sound`, checking our own code.
- Loops over C arrays loaded `v[x - 1]` and `v[x]` again, which the round before had written or read, and so waited for the store. `IR_PEEK` now compares base, index and offset (`Trace.c_address`), as loads from lists do, and constant
  offsets go into the instruction, so neighbours share one `IR_ADDR`. SOR's loop 154M to 104M, LuaJIT 90M. Unlike LuaJIT, we do not assume that different types never share memory (its manual says that it does).
- `tests/carray.lua` and `tests/fuzz/carray.py` test this; both find a build in which stores no longer end the search. Do not read arbitrary bits as `double` there: LuaJIT takes some NaNs for other values (its issue 348, closed).
Tuned builds: scimark 144.5M to 122.6M cycles for 7 rounds (LuaJIT 86.7M), sha2 1.09x, the 81 programs 1.019 to 1.022, the 29 benchmarks 1.00x. The program is 0.4 MB larger.
Left: FFT and the sparse matrix have loops of a few rounds, where the way in (type, then address of each C array) takes longer than the loop. A `lea` for each access could go into the load.

cdx of Luau's benchmarks (2026-12-28, branch `cdx`; quick builds, `--luajit`: 1,485M to 1,080M cycles, LuaJIT 960M): loops with `<` between strings were never compiled ("comparison of something else"), which is every search tree with string keys. They
call `loop_order` now, as compiled functions did. `math.modf` with one result (`N_MODF`) is done as `floor` is. `tests/order.lua` and `tests/fuzz/order.py` test both; each finds a build with a wrong comparison. Left in cdx: closures made for each motion, and
about a fifth of the time for compiling. Not as LuaJIT, in the interpreter too: `math.floor`, `ceil` and `modf` give 0 where LuaJIT gives -0.

Loops that found no more tables (2026-12-28, branch `tables`): `IR_MAKE` takes a free table of the size recorded in its `k`. When a later recording asks for a larger one at the same place (`vm.real`), the interpreter refills only the free tables of that size, so the
older loop left at each object, for ever (143,000 times in `classic`, not counted because of `UNCOUNTED`). `Vm.trace_exit` now refills the size that the loop wants. classic 1.29x, a variant of it 2x. `tests/restock.lua` measures it: a build without the fix takes 3 times as long.

life of Luau's benchmarks (2026-12-28, branch `life-rounds`; tuned builds, 280M to 203M cycles, LuaJIT 190M): `Vm.usual` recorded the loop anew for a rare way through it. It went by how often the first round leaves at a condition, but the first round runs again each time a
later one has left, and rounds that go on were not counted. Now a loop in doubt counts them first (`Vm.put_turn`: 8 bytes in the loop that do nothing until then) and is only recorded anew if fewer than `GOES_ROUND` went on while that way was taken `HOT_EXIT` times. A new
recording that goes the rare way again is refused up to 8 times (`Vm.is_rare`; events needs it). cron-lua 1.41x, tween-lua 1.11x, heap 1.08x, libdeflate 1.06x, the 81 programs 1.009 to 1.018, the known `life` 1.13x.
ecs is 0.89x. Two systems go through one loop, which is made for one of them, and the other leaves it in each round. Before, the loop happened to be recorded again for the better one; with the systems swapped in the program it was always as slow. A loop for each would solve that.
LuaJIT does not record a loop anew for a more common way either (`trace_hotside` only adds side traces).
fannkuch is 0.95x with `--luajit`: other loops are chosen, 24 traces instead of 68. The 8 bytes in each loop cost nothing that can be measured there.
Tried before that: only looking at how often later rounds leave. classic (22 of 25) and life (21 to 25) look the same then, and events, md5 and nsieve got slower.
Before believing that a rule is better or worse for a program, change the program a little (swap two branches, other sizes): classic and ecs were fast by luck.

ecs and lualinq, 13% and 5% slower in 0.5 than in 0.4.1 (2026-12-28, branch `cleanups`):
- Strings get numbers in the order in which they are first seen, and a field's node goes by that number. So a few names more in the program or in O++ itself move fields, and objects from two constructors have the same layout or not, by chance.
  The same build takes 266 to 307M cycles for ecs that way, and 403 to 436M for lualinq. **Compare builds over several numberings**: `out/goal/luck.sh NEW OLD 0 5` runs the 81 programs with that many strings more, `luck.py` averages.
  Over 20 of them lualinq had lost 1%, so nothing, but ecs 13%.
- ecs: the loop of a system was made for one layout and had a side path of its own for each condition in the other. `Vm.shapes` had seen both by then, but only a new recording uses that, and `life-rounds` refuses the one that used to come by luck. Now
  a side path from a layout check makes the loop anew (`Vm.spread`), if objects with the same metatable differ there. With that switched off by one condition: ecs 1.12x, flux 1.04x, jumper 1.03x, the 81 programs 1.001x, algorithm-implementations 0.97x.
- That its systems share one loop, as `TODO.md` said, was not the reason. At first glance the numbers fitted.
- A stack overflow: Lua looks for room for a tail call above the caller's registers, before it moves the arguments down. We looked after that and got one call further.

basic and trig of Luau's benchmarks, and queen on ARM64 (2026-12-28, branch `trig-basic-queen`):
- basic (0.68x on the website) is really at about 0.87x: LuaJIT takes 385M cycles in some runs and 540M in most, O++ always 570M. Look at the spread of LuaJIT too before calling a program slow. Its profile is flat.
- trig: in LuaJIT mode there is no `table.create`, so the list grows, and each time `Table.mostly_nil` counted all of its elements. It stops at a quarter now. Around each call of `sin` a loop stored and loaded all registers in use; now it stores a value once
  and loads it when something reads it before the next call (`Trace.soon`, `Out.saved`). 14% fewer instructions, but hardly fewer cycles: the processor hides such stores. What is left is adding to the list, and page faults, which depend on when the old list is freed.
- Without gain and taken out: passing over 64 cells without objects at once when marking a list. Lists with a few tables took twice as long.
- queen is level with LuaJIT on x86-64 (205M cycles against 208M) with 1.4 times its instructions. ARM's large cores run so many at once that the number of instructions decides there: 5.7M a round against 3.95M. Now a value on the stack and its type
  are one `stp`, x17 keeps the type for the next one (`Asm.tag`), and long padding is jumped over: 5.2M. fib 10% fewer, ack 2%.
- `out/goal/arm/count.py` counts instructions from the log of `qemu-aarch64-static -d in_asm,exec,nochain -D LOG`, and shows the pieces that run most. Two run lengths, so that the start drops out.
- `tests/fuzz/ccalls.py`: loops with C calls while many values are in use. A build in which ways out do not count as readers fails 7 of 60.
On GitHub's ARM64 machine (LuaJIT took 99 ms for queen, so one of the slower ones), 61 benchmarks against `221eab6` in the same run: 1.022x as fast, 0.887 to 0.906 of LuaJIT, median 0.865 to 0.880. recursive-fib 1.37x, fannkuch and mandelbrot 1.08x,
trig 1.07x, queen 1.06x; meteor 0.96x, nsieve-bit 0.97x. basic is at 0.72x there.
That ack runs 2.8 times LuaJIT's instructions was wrong: a copy of it without the parentheses around the inner call was counted. The benchmark runs 55.7 per call against 38.8, but takes 2.1 times as long.

Calls on ARM64 (2026-12-28, branch `arm-calls`): Neoverse N1, N2 and N3 only hand a value from a store on to a load that begins at the start or in the middle of what was stored (their optimization guides, "Store to Load Forwarding"; x86-64 takes any part).
`Gen.itself` wrote frames 16 bytes at a time so that `F_CL` and `F_CDST`, which are read soon after, were at a quarter. Now they are at the start of a store: mind that when fields of `Frame` move. Also: jumps to a jump go where that one goes (`Asm.shorten`, both processors),
a shift and the addition after it are one instruction (`Asm.add_shifted`), and `Asm.scale` multiplies without the overflow that `times` works out. 54.2 instructions per call, x86-64 as fast as before. The emulator cannot show waits: on GitHub's machine (part 0xd49, 61 benchmarks, `1741abb` in the same run) recursive-ack takes 46 ms instead of 57 (LuaJIT 27), the others 0.97 to 1.03x; 0.908 to 0.916 of LuaJIT, median 0.883 to 0.887.

A smaller program (2026-12-29, branch `smaller`; Linux x86-64, tuned, without names: 3.70 to 2.75 MB, LuaJIT 0.6):
- A `b"..."` given to a function as a slice becomes instructions that write its bytes to the stack: 174 KB of compiled FFI library took 339 KB of code. A constant `[u8; N]` that is sliced (`X[..]`) is stored as data (`tests/ready.lua` writes them so).
- The browser's compiler (180 KB) was in every program. `std.os.target() is .Wasm && vm.jit.web` leaves it out, but only written in place: as a function of its own it was not inlined, and all of it stayed.
- `--lto full` in `bench/pgo.sh`: 3.23 to 2.75 MB, and faster on `bench/*.lua` (1.04x, `-joff` 1.09x). With `--opt s` as well 2.31 MB, but one benchmark at 0.58x with `-joff`. A profile only fits the options and code that it was made with: with an old one LTO looked slower.
- The 81 programs: 1.037 to 1.068 of LuaJIT, none slower by more than 3%. The browser's module: 3.25 to 2.90 MB. `libopp.so`: 4.15 in 0.5, now 3.50 MB, but 3.98 with `--lto full`, so it is built without.
- Tried and taken out: the FFI library compressed with deflate. Blood's unpacker is 51 KB, so the program got 56 KB smaller (untuned), but its download 32 KB larger, and the first use of the FFI 0.65 ms slower.
- Compressed (tuned program, 2,753 KB): xz with its x86 filter 970, Brotli 11 1,046, zstd 19 1,095, gzip 1,275, LZ4 1,456, Snappy 1,775. Releases use xz from now on.
- Left: about 1.9 MB is our own code; 175 KB are Blood's tables of places for traps (`.blood_loc`, `.blood_blame`), and the compiled FFI library is twice as large as its source.

Before 0.6: Luau's `mandel` had been 1.57 times as slow since the first loops for WebAssembly (`500cf9a`), on processors too, and neither the 81 programs nor the 29 benchmarks showed it. `calls` in `Vm.run` is also false while a loop is recorded, so `warm = calls`
after a tail call was not what had been there. Whoever changes `Vm.run` for browsers has to run the 61 benchmarks of the website on a processor as well (`out/cycles-luau.py`).

Lost objects, from 0.3 to 0.6 (found by a review, fixed on 29 December 2026): `table.remove(t, 1)` moved elements of a list with more than `GC_PIECE` slots down past the place up to which the collector had marked it,
and they were freed. **Whatever moves elements within a table has to call `Tabs.changed` first**, in compiled code `Gen.wrote`. The stress build (`GC_PIECE` = 8) finds this at once, but no test took objects from the front of a list.
A test that also inserts hides it, as that marks the list as changed. `table.sort` lost objects too: its working table did not have its length while `__index` still gave the values. What holds a value while Lua code runs has to be where the collector looks (`tests/hold.lua`). The top bit of `Table.absent` says that there is no `__tostring`, for compiled `tostring` and `%s`.

`life` and `3d-cube` of Luau's benchmarks were 9% slower in 0.7 than in 0.6.2 (2026-12-30, branch `slower55`), in 5.5 mode and partly with `--luajit`: with room for 4,000 instead of 2,000 instructions, one recording that went round a `while` loop
inside a called function until it was full cost 20M cycles, as each instruction looks through those before it. Now one that goes back within a function (`Trace.again`) stops at 2,000 as before; straight code still has 4,000 (sha3, blake2b, `tests/crowded.lua`).
The work on Luau was only compared on the 81 programs and the 29 benchmarks, which did not show it: compare the 61 benchmarks of the website in 5.5 mode as well after any change to the compilers.

**How to measure small gains**: a new binary alone can move the average of the 81 programs by 0.006 and one program by 5%. An identical copy gives the same average to 0.001. So compare with
the same code that has the change turned off by one condition, not with the build before.

A crash, in 0.4 and older: a function that calls itself more than once and also ends with a tail call of another function, as `if n == 0 then return f(n) end return d(f, n - 1) + d(f, n - 1)`.
A function pasted for a tail call is not `within` the one that makes it, so the span in which `Gen.settle` leaves out the store of the called function ended too early, and the frame for the next real
call had no function. `tests/fuzz/recurse.py` has such calls now. The first fix gave wrong results: without a span, the look at the function before the call must stay.

`tests/fuzz.sh` gives each random program 2 GB: one of `mixed` adds to the list that it goes over, for ever. Without `LUAJIT` set, O++ is its own reference there, and three crashes count as "same".

The loss had two causes: `Vm.in_place` was tried for every call of a built-in
function (now only for those that it knows, `in_place_id`), and tuned builds
trained as much on the interpreter alone as on the usual mix (now 1 to 20 in
`bench/pgo.sh`). About 2% is left, no more than between two tuned builds of the
same code, which differ by 1 to 3%, and by 25% for lib_json.

Next, if continuing: look first at how much time is outside machine code
(`perf report -s sym`), and at whether a hot loop is left every round; that is
how coroutine-ring and md5 were found. `ray` is about 95% machine code. Sharing snapshots inside loops is not tried yet. Keep LuaJIT-specific number/bit rules guarded by mode.

## Bytecode is checked when it is loaded

`sound` in `lua/verify.blood` refuses binary chunks that our compiler could not have made, as machine code trusts the instructions. Whoever adds an instruction, gives a
bit of one a meaning, or changes how loops, constructors or `...` are compiled has to teach it that, or valid chunks no longer load (`tests/bytecode.lua`). It was tried
on 15,250 valid chunks in the three modes and on about 20,000 damaged ones without a crash; before the last rules about 25 in 7,200 crashed. Two things it does not see:
upvalues that are still open when a loop or a constructor reuses their register, and wrong types that the interpreter would report anyway.

## ARM64

Started 2026-12-28. The interpreter, C modules, the FFI and callbacks work on ARM64 Linux, Macs and Windows (`.github/workflows/arm64.yml` runs the tests on real machines; the branch
`arm64-ci` is for trying things there). So does the compiler, for functions and loops, on all three.
- `jit.blood` and `tcode.blood` are written once, in terms of `Asm`: `j.m(FADD, reg, base, distance)` and the like. The operations' numbers are x86-64's encoding, so its bytes did not change; `lua/arm.blood` writes the
  same for ARM64, often as several instructions. **A new operation needs both**, and a line in `tests/encode/main.blood`, which `tests/encode.sh` compares with what clang makes of the text next to it (on any processor).
- What instructions leave in the flags is the main difference. `Asm.flags` says what they are from, `Asm.cond` chooses ARM64's condition. Where it cannot know, the code is given up, and in the eager build (`LOUD`) that stops
  the program with a number (see `give_up`). After a label nothing is known: `j.compared()` says that all jumps to it come from a comparison. x16, x17, x9 and v31 are for `arm.blood` alone, x18 is the system's.
- Where the compilers copy a register first, as x86-64 overwrites an operand, `Asm.origin` takes the copy out again. Only where all entries are labels (`Asm.join`), and never for rax, as `Gen.held` goes by where the code ends.
- Conditional jumps reach 1 MB: longer functions are not compiled (`finish` is false). After code is written the instruction cache is cleared (`native/sys.c`). Macs need no `MAP_JIT` as long as the program is not "hardened".
- The emulator found all mistakes in the encoder's use; the real machines found none after that. `tests/alone.py OPP COUNT` runs random programs against the same build's interpreter, for systems without another Lua.
- A side piece that ends with a jump to another loop and has parts to hand on (`IR_BACK` after `IR_LINK`) also got the end of a loop, which nothing reached. It is left out now.
- `opp_arm_call` and `do_call` in `native/ffi.c` place arguments for C. Macs differ: variable arguments are always on the stack, small ones there take only their size, and a struct of `float`s is
  aligned to 4. Windows has floats of variable arguments in integer registers. `tests/abi.py SEED DIR` makes random C functions with structs; it found the Mac's `float` rule after all fixed tests passed.
- LuaJIT's compiler for ARM64 is wrong for some of these calls, its interpreter is right: compare with `-joff`.
- Blood: `BLOOD_CPU=generic`, as its default wants ARMv8.2. It has no compiler that runs on ARM64 Windows, so that is cross-compiled. It cannot tell the processor at build time: `Native.target() & 1`.
- Ctrl-C did not stop loops that are only interpreted, on any processor (`-joff`): backwards jumps look at `JC_STOP` now.
- NaN is written `nan` on ARM64 where x86-64 writes `-nan`, as in C Lua.
- Speed (2026-12-28, GitHub's `ubuntu-24.04-arm`, tuned builds, 61 benchmarks against LuaJIT's ARM64 compiler): 0.894 to 0.946 (median 0.855 to 0.905), where x86-64 has 1.02; interpreted 0.16, C Lua 5.5 0.19. Two things gave
  that: a copy and the instruction that overwrites it are one (`Asm.origin`, 1.05x; mandelbrot 1.9x, scimark-sor 1.55x), and `INT_AT`, which lists add to whole numbers, stays in x25 (`Asm.take_int`, 1.01x; fannkuch 1.16x, nsieve-bit 1.14x).
  Left, furthest behind x86-64's ratio: recursive-ack 0.53, queen 0.56, life 0.65, euler14-bit 0.68, array3d 0.69; looked at the first two: ordinary calls, checks and stores, no single cause. `times` always works out the overflow, also where nobody asks.
- GitHub's ARM64 machines have different processors (parts 0xd84 and 0xd49; the second took 1.3 times as long for everything), so never compare two runs. On 0xd49 the same build is at 0.88 of LuaJIT (two runs, 0.881 and 0.893), not 0.946. `BASES` in the `speed` job builds older commits and measures them in the same run.

## Luau

`--luau`, a file that ends in `.luau`, or a link with such a name (`LUAU` in `lua/mode.blood`): the rules of 5.1, with Luau 0.751's syntax and library. Its program and its source decide.
- Syntax (2026-12-29): `lua/luau.blood` has the scanner, the statements, types (read and forgotten) and the messages; expressions, tables, `for` and assignments are shared with `lua/parse.blood`, which asks for `mode.luau`.
- `tests/fuzz/luausyntax.py` damages sources and compares what both compilers say, also the words: 32,000 were the same. Set `LUAU` for `tests/fuzz.sh`, or O++ is its own reference.
- Not the same: Luau names the ASCII character that some others look like; it takes more than 200 variables if few are in use at a time; which of several mistakes in an attribute's arguments comes first;
  how many registers were missing; and `until` may use a constant that `continue` jumped over in an inner function.
- A variable declared in a condition (`if local x = ...`) is not at the next register in an expression, so its scope is started by hand (`Comp.bind`), without an entry for the debugger.
- There are no tail calls: `return f(x)` is a normal call, so an endless recursion ends with an error.
- Library and behaviour (2026-12-29): `lua/lib_luau.blood`. All libraries and what a module exports are frozen (`T_FROZEN`; `Table.open()` is what compiled stores ask).
- Luau's limits decide what programs see, so they are ours too: 8,000 values for a built-in function (`LUAU_SLOTS`), 20,000 and 200 nested calls, 511 bytes of a message from the library (`Vm.as_told`; `error` itself does not cut).
- `==` asks `__eq` even for one and the same object. `x ^ 0.5` and `x ^ 3` are computed in another way if the exponent is a constant (`Vm.pow_k`). No coroutine can wait inside a metamethod (`Vm.in_event`, and `Asm.switch_code`, which
  the stress build found: it compiled a `yield` that the others only interpreted).
- Not the same: the order of keys in the hash part (`basic` and `tables` of Luau's tests); a coroutine that gives back too many values is dead here and "suspended" there; `tonumber("nan(12)")`, and `tonumber("0b11", 2)`, where the C library decides;
  `pairs({}) == next`; and the words when a template gets longer than 1 GB.
- **Run Luau's benchmarks after changes** (`out/goal/luau/bench.py`): they check their results. `string.format("%x", n)` was wrong from 2^31 on, and only they noticed.
- Browsers give a worker about 500 KB of stack, half of what Node has, and V8's optimized code for the parser took up to 800 KB for the 1,000 nested parentheses that Luau takes. So parentheses, `else if` chains and `do` blocks are read in
  loops (`Comp.opens`). Whether such a test passes changes with what V8 has optimized: measure the stack with `--no-liftoff --no-wasm-lazy-compilation` and `--stack-size`. Still too much there: about 350 functions in each other.
- Test in Chromium, and with the eager module, before a push: a loop over a table in a compiled function failed only in the latter.

- The compiler (2026-12-30). In a program its globals come through a metatable, so what looked like a call of an unknown function was `bit32.band`: `gen.hint` finds library functions through `vm.t.chain`. `bit32`, `buffer`, `//` with fractions,
  `typeof`, `math.random`, `clamp`, `round`, `sign`, `pow` and `for k, v in t` for tables without a metatable run in functions and loops; `lerp`, `map`, `noise`, `deg`, `isnan` and the like in loops. In the browser functions call `luau_native` in `web/step.c`.
- In the old modes a whole number may be `INT` or `FLT`. What a loop's code says about a result has to be what the interpreter stores, or garbage comes out. The sign of a nan can be seen, too (`string.format`), so `x % 0` is left to the processor.
- `math.random` cuts its arguments to 32 bits before it looks at them. Only random programs showed that (`tests/fuzz/luaumath.py`). `os.clock` is the time that went by, not the processor's.
- Loops may have 212 values in memory instead of 56 (`SPILLS`, `in_area`; the last places are at the end of `Vm.area`) and 4,000 instructions instead of 2,000, in all modes: sha3 653 to 29 ms, blake2b 329 to 36. For that `Trace.used` finds what is read in one go: it took a time that grew with the square.
- A jump to a label that was never placed went to somewhere: `Asm.finish` gives up now, and the eager build stops with 17. In `Gen.natives` say what is not done in `fits`; a `return` in the middle leaves such a label. A side piece whose loop is retired, but still in `jat`, sent control round for ever (`Vm.leads_back`).
- Against Luau 0.751 (quick build, 67 programs, medians): 2.9 times as fast as its interpreter; its `--codegen` 2.3 on the average. Still leaving: `table.create`, `buffer.create`, `table.clear`, `find` and `clone`, string templates, and `sort` with a function.
- Vectors (2026-12-30, `lua/vector.blood`): a userdata of its own kind that never changes, so no other mode has to know of them; none of those got slower (81 programs 0.9999, 29 benchmarks 1.00). As keys of tables the first equal
  vector that was used stands for all (`Vm.vec_key`). Loops keep three floats and make the object only where something needs one (`IR_VNEW`, `IR_VBOX`), rounded to 32 bits after each step (`IR_F32`), which is what 32-bit arithmetic gives.
  Compiled functions, also in browsers, call `vec_do` in `native/ffi.c`; numbers keep their fast way, as that is only tried once an operand is a userdata.
- `buffer.readvectorf32x3` keeps all bits of a nan, 64-bit floats do not: loops leave for them. Only programs that read overlapping bytes found it.
- Vectors must not be looked at for `__gc` when they are made: that list grew with each and made the interpreter up to 30 times as slow.
- Luau's two benchmarks with vectors in objects are level with its interpreter, as a fifth to a third of the time goes to freeing vectors, which Luau has in the value itself.
- Chosen in the playground (`how` = 3, also in share links as `&how=3`), in C by `opp_luau`, in Blood by `vm.use_luau()`. Its module is 3.4 MB instead of 2.9 with all of Luau in it.
- `tests/alone.py` ran Luau programs without `--luau` until then, so both sides gave the same syntax error. Look at what a test prints before believing it.

- Speed (2026-12-30): what left compiled functions most often, counted over Luau's 70 benchmarks, showed what to do. Luau's own `assert` was unknown to both compilers, as it has another number than the others' (qoi 4.2x, stinky-richards 1.9x);
  `setmetatable` as an argument or a result left each time in all modes, as it was not in `single` (chess 1.13x, cdx 1.10x), and `math.noise` was only in loops (voxelgen 1.19x). `table.move` and `table.create` go through whole cells now, in all
  modes that have them (`Tabs.copy_list`, `Table.fill`; vibechess 1.44x). A hash part that gets keys one by one begins with 4 nodes, not 1 (sat 1.15x, the 81 programs 1.006x): but not for numbers up to 64, which would then never move into
  the list (lua-lru lost 6%). classic is 18% slower with that, but not because of it: the loop in `Object:is` is recorded once or three times,
  by which object comes when its counter runs out, before and after. With 0 to 88 calls of `is` more before its main loop, the build from before is in the slow state in 16 of 32 cases, the new one in 5, and 1.11x as fast on average.
  Left: a fifth of compiler-physics, sat and typeset is compiling in runs of 0.2 s, without one cause; functions that make closures (air), and coroutines (sieve).
- A wrong result in all versions up to 0.6.2, in 5.5 mode, that `changes` found: `n >= n - 0.0` with `n` = `math.maxinteger` was compared after rounding in loops, and the recorder rounded too (`Vm.num_less`), so it noted the opposite of what
  the program did, and the loop was wrong for small numbers as well. Now such loops leave above 2^53 (`Trace.exact`; `tests/rounded.lua`). Whatever the recorder works out by itself has to be what the interpreter does.
- A crash in all versions with `return unpack(t)` in compiled code (0.6.2 too), if `unpack` is a field that is something else later, also nothing: the way through `Gen.natives` that returns early left out the look whether there is a function at
  all. The stress build's `counts` failed by chance once tables got another layout. `tests/swapped.lua` puts other things in the place of 35 built-in functions, in 8 kinds of call.
- `tests/fuzz/moves.py` runs in three modes. It did not find a missing `Tabs.changed`; only `tests/queue.lua` with the stress build does.

## O++ mode

`--opp`, or a file that ends in `.opp` (`OPP` in `lua/mode.blood`): Lua 5.5 with additions, which all become instructions that were there before. Language: `website/src/content/docs/docs/guides/opp.md`.
- Valid Lua 5.5 has to keep its meaning. With `--opp` all 7,483 valid Lua files of `out/corpus` gave the same code, byte for byte: repeat that after changes to the parser.
- `t[k] += f()` copies `t` and `k` first (`own_copy`), as `f` may assign to them. LuaJIT mode doesn't.
- `OPP_PRELUDE` has the library, itself in O++. Run `tests/ready.sh make` after changes. Functions with `...` get no code for their loops, so what does the work has none. Their errors are meant for the caller's caller, and `Vm.push_where`
  leaves out their own lines.
- Modules: `Vm.add_home_searcher` puts a fifth function into `package.searchers`. `vm.lib.home` is the program's folder.
- Tools: `cli/tools.blood` has `--check`, `--fmt` and `--test` as a program in O++ (`TOOLS`, and `TESTS` for what test files see). It runs in a state of its own and asks `tool` for what it can't do itself. `Vm.look` compiles
  a text and notes its tokens and names (`Comp.noting`): whoever adds syntax to the parser has to note the names that it uses, and say in `TOOLS` what spaces it gets. `tests/tools.sh OPP show > tests/opp/tools.txt` after a change, and read the difference.
  The formatter compares the words before it writes; "please report this" in a run over `out/corpus` is a mistake in it. An interruption goes through `pcall`, so a test that hangs ends its file.
- `website/library.opp` has every function of the library: `opp website/library.opp make` writes the page and the end of `llms.txt`, and without `make` it checks them, and all examples in the guides that have a block with their output.
- `tests/opp.sh` tests it, `tests/fuzz/opp.py` writes random programs in O++ and the same in Lua 5.5, and `tests/opp/examples` has pairs of programs.
- `a and b or c` must not become `a and b ?? c`: that is `false` if `a` is.
- With `--opp` in front of a script, `arg[-1]` is the option. Programs that start themselves again by that fail. To run real projects in O++, make a build in which `LUA55` has `opp: true`.

## Sandbox

`--sandbox` and `--steps` (`lua/box.blood`), with the limits of Blood's own `pkg/lua`.
- Steps are counted through a bit in the hook mask (`HOOK_BOX`), so nothing is compiled and programs without a sandbox pay nothing. Whatever makes a new `Exec` or clears `hmask` has to keep that bit: coroutines and finalizers do.
- A limit is an ordinary error (`Vm.over`) that leaves no steps, so whatever catches it fails again at its next instruction; `Vm.call` fails at the end too if `lib.why` is set. Each outermost run starts anew (`box_reset`). The command line then ends with code 1.
- Work in built-in functions counts as steps, 16 bytes or elements each (`Match.work`, `Vm.effort`), and what they make in buffers has to ask `Vm.fits`. **A new built-in function that loops over sizes that a script chooses needs one of them**: `load(os.date)` and
  `table.sort` with a false `__len` took all memory until then. Time is only looked at between instructions.
- No limit ends the compiler (`load`), so nothing in it may take time that grows with the square of the source. Chains of `elseif`, `or`, `break` and inner functions did, as in C Lua (`Comp.concat_jumps`, `Comp.leave_block`, `Comp.decide`).
  Left: 32,767 labels and many blocks or jumps take about 6 s, as each is compared with all.
- Blood's own `pkg/lua` (`d1a22ce`, 2 January 2027, and 0.0.30) held against 100 such programs, each stopped within 0.3 s, and the state worked after each. Compiling can take it to about 130 MB with its limit of 64.
- `opp.sandbox` (`lua/sandbox.blood`) has the interface of Blood's `pkg/lua`, `opp_sandbox` is for C. Not as `pkg/lua`: no `hash_key`, as our string hash has no key, and the differences between it and Lua 5.1.
- `BOX_GLOBALS` is a list of what stays. A new library function that reaches files or commands through a table that stays (`string`, `table`, ...) is not stopped by it.
- `tests/sandbox.sh` tests it, also that nothing goes on after a limit.

## WebAssembly

The playground's module (`web/`). `web/opp.mjs` runs it as `opp`, in Node or in a browser, and `tests/web.sh` tests it against the normal build's interpreter (also on GitHub, job `web`).
- `web/web.c` has the parts of `native/ffi.c` that need no system (`OPP_WEB`), with a small stand-in for C's library: `string.buffer` and C data work, calls of C functions do not. A slice's length has 32 bits there.
- Pointers take the lower 4 of the same 8 bytes: `VM_STK`, `T_ARR`, `N_SIZE` and the like hold there too.
- What differs from the normal build: the last bit of `sin`, `tan`, `log` and `10^23`, as there is no C library (`MAY` in `tests/web.py`). `tests/alone.py` compares the module with itself: about half of the `ffi` programs stop at their first C function.
- Speed (2026-12-28, 57 benchmarks): 0.40 of the normal build's interpreter, median.
- Loops get code there, too (2026-12-28): `lua/wloop.blood` makes a module of what `lua/trace.blood` recorded, with one function for each piece, and `lua/wasm.blood` writes the bytes. `page_add` gives its slot in the module's table,
  which is what `jat` and `side` have; each piece returns the slot of the next one or 0 (`opp_w_run`). Values are locals, as the browser finds the registers. `Native.target() & 16` says so, and `Jit.web`.
  Against the build before, whole runs in Node: the 16 larger programs that need no files 1.85x (1.01 to 5.6x), sums 5.8x, floats 4.2x, lists 5.1x.
- What it took so that short programs do not lose: the browser compiles our recorder itself when it is first used, 6 to 13 ms. So nothing is recorded before `WEB_FIRST` rounds or `WEB_WAIT`, and `Vm.can_pay` keeps the time for modules (100 us and 60 for each KB) to a
  share of what has passed and what loops have saved. Without it dijkstra made 775 modules, 1.1 s instead of 0.5. A loop that does too little each time it is entered gives up its code (`Vm.enter_web`).
- The interpreter's loop leaves its fast part for each round that is counted: only one of about 7 is (`SKIPPED`). And `Vm.run` returns now and then (`REENTER`), as browsers have a better version of a function only for its next call: brain and life 1.6x from that alone,
  also with nothing recorded. So a build that never records is the fair one to compare with, not `-joff`.
- The same build took 535 or 1,010 ms for one program, by the path that it was started with: check a surprising number with another path.
- `lua/loops.blood` has what is about loops and not about a processor: when one is recorded, what is done to the recording, what happens when its code is left. `tcode.blood` and `wloop.blood` make code of it. Moving it there left x86-64's code as it was
  (`out/goal/arm/bytes.sh`; `cmp rdi, imm32` with the address of a C function of ours still shows up as a difference).
- **A module that the engine refuses turns the compiler off without a word**, and all tests still pass, as the interpreter does the rest. For the first days addresses (`is_place`, 32 bits) were stored and added as if they had 64, in 15 of 65 tests. Now
  `web/opp.mjs` stops there (`OPP_DEBUG`), the page still goes on. `Web.bits` widens addresses: use it, not `Web.val`, where 64 bits are wanted.
- When the code area was full (32 MB, 256 KB in the eager build) nothing got code any more, as it is `jit_compile` that empties it on processors. Now the next recording does (`Vm.trace_start`, `tests/area.lua`).
- Node loses what was written to a pipe when it exits: send the output of a build that explains itself to a file. Without that a count of the instructions that tests reach was wrong. All that can be reached now are, by fixed tests, but `IR_TRUNC`.
- What loops still lose against x86-64 there is not in the recorder, which stops at the same places: x86-64 has compiled functions around them (fannkuch, tictactoe: 4.7 times as fast). Counting rounds and calls less often gained nothing.
- `tests/encode.mjs` runs 483 small modules, one for each instruction and constant size. The normal build records too late for random programs: test those with the eager one, and one with only `WEB_FIRST` and `WEB_PURSE` changed.
- Functions get code too (2026-12-28): `lua/wfunc.blood` writes a module for each, from what `Gen` in `jit.blood` finds out. What of `jit.blood` is about Lua and used by both: `Vm.paste` (functions put into others), `infer`, `facts`, `call_type` and
  `guess_*` (types), `find_floors` and `never_wide` (sums that need no check), `find_spots`. What is about processors and not used: registers (`homes`, `live`), `natives`, `helper`, frames written 16 bytes at a time (`itself`), `selfs`, `passes`.
- What a function does with tables, calls and strings is one C function for each whole instruction in `web/step.c`, called through the module's table (`Fun.steps`; 0 = the interpreter does it, with nothing changed). Numbers, comparisons, fields that are there and list
  elements are in the function's own code. A function that calls itself stays in its module. Larger code than `LARGEST` is refused: V8 took 3 GB to compile one main function of 2.2 MB.
- What gained most was not more instructions but that code goes on in code: loops that end in their caller or inside a function that they called go on in that function's code (`Web.push_level`, the end for `IR_POP`), queen 2.5x and ray 2.8x. And calls out of code
  of functions that have none have to count (`Vm.now_called`), as do wrong guesses about numbers (`Vm.guessed_wrong`).
- Against loops alone in Node: 12 programs with many calls 1.33x (0.90 to 2.9x), fib 5x. Left: coroutines (`yield` and `wrap` go through the interpreter), and loops in functions that have no code.
- `tests/funcs.lua` tests them. A first version found none of four builds with mistakes: check that a test reaches what it is for. In the older modes 2^53 - 1 is a whole number only if it is written as one.
- Other browsers (2026-12-29): Firefox and WebKit pass the same tests, in a container (`out/goal/wasm/br.sh`, `long.sh`, `brbench.sh`). What a program that always makes new functions with `load` found: V8 keeps about 20 KB for each module, so they count for more
  than their code (`PER_MODULE`), and records of dead loops made each recording slower until all code went; Firefox allows 16,000 modules and does not look for unused ones, unless large buffers want room, so a refused module is tried
  twice (`page_add`); WebKit went to 2.8 GB. Such programs gain nothing from code, so each module is dearer the more there were (`Vm.paid`). An engine that refuses new modules just goes on interpreted (`web/test.mjs`).
- A loop that cannot be recorded gives its function code (`Vm.code_around`), also if that is called only once, as main chunks are. And functions may take 120 KB instead of 60 (`LARGEST`). Both together 1.03x on the average of 57 benchmarks (fannkuch 1.55x, chameneos 1.40x,
  typeset 1.36x, http 1.21x, basic 1.17x), none below 0.96x. Two names for the same module differ by less than 1% there, but in browsers `http` of Luau's benchmarks fails by itself: its cache asks whether `os.clock` moved.
  Not tried: `yield` and `resume` without leaving code. `coroutine-ring` and Luau's `sieve` are 0.8x with the compiler for that reason.
- `Trace.emit` gives 0 where nothing has to be done, but also for the length of a table that is not made. `for a, b in ipairs(l) do ... l = { a, b } end` compared with that 0 in the next round: on processors the loop was just left each time, WebAssembly refused the
  module. Such a loop is no longer recorded like that (`tests/newlist.lua`). It came up in one of 9,300 random programs, and there in one of 5 runs, as time decides what gets code: repeat a program that differs before believing that it is right.
- **Run nothing without a memory limit**: a test runner that did so used up 16 GB.

## FreeBSD (experimental)

Tried on 2026-12-28 in a virtual machine (15.1, x86-64) with the fork `bellhyve/blood`, whose packages are at 0.0.24; the official Blood has no BSD target. The full suite passed with these checks adapted: two loader messages and the system's
name in `tests/ffi.txt`, the sign of NaN in `ipairs.lua` (its `printf` leaves it out), `numbers.lua` and the `format` programs compared with our own interpreter (its `%a` writes the smallest numbers in another way), and 600,000 instead of
400,000 KB of address space (its `malloc` rounds up). It needs `/bin/bash` and the GNU tools first in `PATH`, also `stat`.
- `MAP_STACK` there makes a stack that grows by itself, and there is no `MAP_NORESERVE`. `dlsym` needs `RTLD_DEFAULT` to look everywhere. `clock` counts in steps of 1/128 s, so `os.clock` asks `clock_gettime`.

## Goal and working tree

Improve the weakest O++ results on https://oplusplus.org/#benchmarks
while preserving Lua semantics and benchmark output. Use the live rankings;
the `sum-file` and `revcomp` priorities in `TODO.md` were stale.

The changes below are uncommitted. Review `git diff -- lua tests` before
editing. Leave the existing `notes/status.md` and `TODO.md` alone. No
published results have been updated.

- `lua/trace.blood`: compare array offsets across loop iterations so a load
  can reuse a preceding load or store. An intervening store that might
  alias the read must still block forwarding. Allow one extra recursive
  level on side traces and link to compiled loops in callees.
- `lua/tcode.blood`: propagate low-32-bit demand through unchecked integer
  arithmetic and bit operations. Preserve full values for guards, snapshots
  and other consumers. Rebuild caller frames at nested trace links after
  checking stack and frame capacity.
- `lua/jit.blood`: reuse fixed recursive upvalues, specialize constant
  packed-list reads, compact call-frame setup, and reduce coroutine state
  copying. Machine-code exits restore deferred stack and frame metadata.
  Only apply inlined-prototype checks when `s.pasted_at(i) != 0`; removing
  this guard previously caused a bounds failure in `Gen.check_code`.
- `tests/calls.lua` and `tests/loops51.lua`: regression cases for recursive
  calls, packed lists, aliased array updates, signed bit results, nested
  methods, and coroutine transfers across garbage collections.

## Measurements and verification

Local profile-guided builds, pinned to CPU 4, median user CPU cycles.
Speedups compare the second round with the first optimized build.

| Benchmark | Second-round speedup | Final O++ speed relative to LuaJIT |
| --- | ---: | ---: |
| `scimark-sor` | 1.53× | 0.94× |
| `ray` | 1.06× | 0.56× |
| `scimark-fft` | 1.05× | 0.71× |
| `recursive-ack` | 1.00× | 0.64× |
| `md5` | 1.00× | 0.59× |
| `coroutine-ring` | 1.01× | 0.56× |

The first round improved `recursive-ack` by 18.9% and `md5` by 6.1%.
The second round produced no clear additional gain on either or on
`coroutine-ring`. Broader recursive inlining slowed `recursive-ack` and
was discarded. The retained recursive change targets side traces.

`out/stage-suite.log` ends in `all passed`: 66 Lua test passes, eager JIT,
real projects, Blood and C API checks. Of 4,200 fuzz cases, 4,198 matched
and two `mixed` cases timed out in the reference run. The optional rerun
was interrupted. Deterministic outputs matched the prior build across
both benchmark sets; `series` reports timing and was excluded from exact
comparison.

## Open issue and local artifacts

`euler14-bit` took about 3.5% more cycles (229.26M → 237.43M). The next
step, once approved, is a small isolated comparison using the existing
`out/opt-s5`, `out/opt-wide`, `out/opt-orig`, and `out/opt-flat` binaries.
These respectively represent the current changes, forced wide arithmetic,
the previous `jit.blood`, and the previous recursive recording limit.
Their comparison was interrupted. Verify artifact availability first.

- PGO binaries: `out/opt-base-src/out/opp` (original),
  `out/opt-new-src/out/opp` (first round), `out/opt-final-src/out/opp`
  (second round). These are snapshots; later edits require a fresh build.
- Local harness: `out/opt-cycles.py`. Benchmark arguments: `bench/luajit.sh`.
- LuaJIT reference: `references/luajit`, revision
  `b82d612fe6d4d9901e63cb9fb9d7ddd201b03180`. See `src/lj_opt_mem.c`,
  `lj_opt_narrow.c`, `lj_record.c`, `lj_trace.c`, and `vm_x64.dasc`.
- Use `~/.blood/toolchains/v0.0.30/blood`, which `workspace.blood` pins.
  PGO builds used `localhost/opp-release` with Clang 22 and `bench/pgo.sh`.
