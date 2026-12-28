# For other projects

Problems found in software that O++ builds on or is compared with, kept so that they can be reported, or fixed, later. Nobody has written to these projects about them yet, unless an entry says so.

An entry needs: the version, what happens and what should, the shortest program that shows it, numbers, what is known of the cause and what is a guess, and a fix or a way around it. Search the project's issues first, closed ones too, and add to one that is there instead of opening another. Try it again with the newest version before reporting. Someone reads the text before it is sent.

| Project | Problem | State |
|---|---|---|
| LuaJIT | [Tables filled from several results get a chain of traces](#luajit-tables-filled-from-several-results-get-a-chain-of-traces) | probably [#606](https://github.com/LuaJIT/LuaJIT/issues/606), open; a comment could add to it |
| LuaJIT | [Large `uint64_t` numbers can become the wrong float](#luajit-large-uint64_t-numbers-can-become-the-wrong-float) | not reported; no issue found |
| LuaJIT | [A whole number stored as a `float` is stored as it is](#luajit-a-whole-number-stored-as-a-float-is-stored-as-it-is): wrong results | not reported; no issue found; a fix is there |
| LuaJIT | [A pointer into an array of bytes loses its address](#luajit-a-pointer-into-an-array-of-bytes-loses-its-address): a crash | not reported; no issue found; a fix is there |
| LuaJIT | [Compiled code says that two C data objects are the same](#luajit-compiled-code-says-that-two-c-data-objects-are-the-same) | not reported; no issue found; may be on purpose |
| Blood | [A list that grows past 32 MB is copied](#blood-a-list-that-grows-past-32-mb-is-copied) | not reported; [#6020](https://github.com/anomalyco/blood/issues/6020), open, is about the same setting |
| Blood | [Code for Intel Macs doesn't compile in pieces](#blood-code-for-intel-macs-doesnt-compile-in-pieces) | not reported; no short program yet |
| Lua-Simple-XML-Parser | [The list of a node's properties has no values](#lua-simple-xml-parser-the-list-of-a-nodes-properties-has-no-values) | not reported; no issue found |

## LuaJIT: tables filled from several results get a chain of traces

Version: `b82d612f` (28 November 2026, the newest on 25 December), x86-64 Linux.

**What happens.** The lexer of [Penlight](https://github.com/lunarmodules/Penlight) (`edd8e20`) has `local findres = {strfind(s,pat,idx)}` in a loop. LuaJIT compiles that line again and again, each trace from exit 0 of the one before. `bench/programs/lib_penlight.lua`, one run each:

| | Time |
|---|---:|
| as it is | 563 ms |
| `-joff` | 61 ms |
| `-Omaxside=0` | 72 ms |
| `-Ominstitch=1000` | 64 ms |

With the collector stopped, three passes of the lexer over one file allocate 227 MB, and 8 MB with `-joff`. The profiler has 72% of the time in the collector.

**Short program.** It shows the chain and twice the memory (111 MB, 61 with `-joff`), but only 1.35 times the time. The one in #606, with `{...}`, still makes about 100 traces.

```lua
local find = string.find
local pats = { "^(%d)(%d)", "^(b)(c)(d)", "^(a)(b)(c)" }
local function scan()
  for _, p in ipairs(pats) do
    local t = { find("abcdefgh", p) }
    if t[1] then return t end
  end
end
collectgarbage("stop")
local mem, c, n = collectgarbage("count"), os.clock(), 0
for i = 1, 200000 do n = n + #scan() end
print(n, os.clock() - c, collectgarbage("count") - mem)
```

**Cause.** From the comments in #606: `rec_tsetm` in `src/lj_record.c` stores the results one by one, but looks at the same unchanged table for each. For those past its first size it records a check of the length that always fails, and each failure starts another trace. That this is what happens to Penlight is a guess: the pattern is the same, and each trace makes a table before it leaves, which would explain the memory.

**Fix.** Not tried. Either `rec_tsetm` lets the table grow while it records, or the table is made with room for all results, whose number is known by then. The optimization that does the second (`LUAJIT_ENABLE_TABLE_BUMP`) is off because it is broken; #606 has a proposal for one of its bugs.

**New for #606:** a real program that gets 9 times as slow, that `string.find` does it too, and the way around it.

## LuaJIT: a replaced `__index` function is sometimes not used

State: not reported, no small example yet.
Version: `b82d612f` (28 November 2026), x86-64 Linux.

`tests/loops51.lua`, in "methods of files", replaces `__index` of the files' metatable between two hot loops that call `f:extra(2)`.
In about 1 of 10 runs LuaJIT prints 2403, 2803 and 3401 instead of 2600, 3000 and 3598: 197 of 200 calls in the second loop seem
to give what the old method gave (6, not 7). It has not happened with `-joff` in 200 runs. That part of the file alone, and a small
program that does the same, were right in 400 and 1,000 runs, so it depends on what was compiled before, or on addresses.

Guess: a trace keeps the method that it found by the old `__index`. Not checked. Next: take parts out of the file until it stops.
When making `tests/loops51.txt` anew, look at the difference: one of ten is wrong.

## LuaJIT: large `uint64_t` numbers can become the wrong float

State: not reported. A search of the issues on 26 December 2026 found none about it.
Version: `b82d612f` (28 November 2026), x86-64 Linux.

**What happens.** In compiled code, `tonumber` of a `uint64_t` from 2^63 on sometimes gives the float next to the nearest one. In the program below that is 25 of 400
numbers, such as 11580069621631654884, which becomes 11580069621631655936 instead of 11580069621631653888. With `-joff` all are right.

```lua
local ffi = require "ffi"
local a, u = ffi.new("uint64_t[400]"), 0x8000000000000401ULL
for i = 0, 399 do a[i] = u u = u * 6364136223846793005ULL + 1442695040888963407ULL end
local m = 0
for i = 0, 399 do m = m + tonumber(a[i]) % 9 end
print(m) --> -1712, and -5808 with -joff
```

**Cause**, read in the source and not tried: `asm_conv` in `lj_asm_x86.h` (line 887) converts it as a signed number and then adds 2^64, so it is rounded twice.

**Fix**: for numbers with the top bit set, halve first and keep the lowest bit (`(x >> 1) | (x & 1)`), convert, and double the result.

Found by a random program (ffi, 700003278). `tests/fuzz.sh` compares with LuaJIT as it is, so this shows up as a difference now and then: try `-joff` first. Another one
(ffi, 700000965) was `ffi.copy` between places that overlap, which C leaves open.

## LuaJIT: a whole number stored as a `float` is stored as it is

State: not reported. A search of the issues on 28 December 2026 found none about it.
Version: `b82d612f` (28 November 2026), x86-64 and ARM64 Linux.

**What happens.** Compiled code that stores an `int64_t` or `uint64_t` into a C `float` writes the number's lower 32 bits, not the float.

```lua
local ffi = require "ffi"
local f = ffi.new("float[1]")
for i = 1, 200 do f[0] = i + 0LL end
print(f[0]) --> 0, and 200 with -joff
```

**Cause.** `xstore_conv` in `lj_opt_fold.c` leaves out a conversion from 64 to 32 bits before a store, as the store takes the lower half anyway. It does not ask whether the 32 bits are a `float`. In `-jdump=i`
the `XSTORE` of type `flt` has the `i64` itself as its operand. On ARM64 some loops with such a store also stopped with an illegal instruction or never ended; probably the same mistake, which was not looked into.

**Fix**, tried with the program above: `if (!irt_is64(fins->t) && !irt_isfp(fins->t) &&`. LuaJIT's own tests were not run with it.

Found by `tests/ffi.lua` on ARM64.

## LuaJIT: a pointer into an array of bytes loses its address

State: not reported. A search of the issues on 27 December 2026 found none about it; #1563 (a stale value from a union) is another problem.
Version: `b82d612f` (28 November 2026, the newest on 27 December), x86-64 Linux.

**What happens.** The program crashes with a segmentation fault, every time. With `-joff` it prints 7, as O++ does.

```lua
local ffi = require "ffi"
local a = ffi.new("uint8_t[16]", 7)
local function f(k)
  local m
  for i = 1, k do
    local p = a + i % 8
    m = p[0]
  end
  return m
end
print(f(200)) --> 7
```

It also crashes with `p[1]`, with a store to `p[0]`, and with `i % 8 + a`. It does not with `uint16_t`, `int32_t` or `double`, nor with any one of `-O-fold`, `-O-cse` or `-O-fwd`.
What is read or written is at address 0 to 7: the index alone.

**Cause**, tried with a changed build. `crec_reassoc_ofs` in `src/lj_crecord.c` (line 717) takes a sum with a constant apart, so that the constant goes into the offset. `a` is always the same array, so `a + i % 8` is a
sum with a constant too: the address of the array (`IR_KPTR` or `IR_KKPTR`). The function knows only `IR_KINT64` and takes anything else for an `IR_KINT`, whose number it reads. For an address that is not the address, which is lost.

```
0009 rbp      p64 ADD    0008  [0x7ffbb318d028]
0011 rbp    + u8  XLOAD  0008                      <- should be 0009
```

**Fix.** Only take numbers. With this the program and three random ones that crashed are right:

```diff
-      (ir->o == IR_ADD || ir->o == IR_ADDOV || ir->o == IR_SUBOV)) {
+      (ir->o == IR_ADD || ir->o == IR_ADDOV || ir->o == IR_SUBOV) &&
+      (IR(ir->op2)->o == IR_KINT || IR(ir->op2)->o == IR_KINT64)) {
```

LuaJIT's own tests were not run with it.

**Way around it.** `a[i % 8]` instead of a pointer, or `-O-fold`.

Found by random programs (ffi, 1920624357, 1920624631 and 2923510655, with `tests/fuzz/ffi.py` as of `111b084`).

## LuaJIT: compiled code says that two C data objects are the same

State: not reported. A search of the issues on 27 December 2026 found none about it.
Version: `b82d612f` (28 November 2026, the newest on 27 December), x86-64 Linux.

**What happens.** Reading a pointer from a struct makes a new object each time, so `z` is the same as `kept` only in the rounds that have just stored it: 100 of 300. With the compiler the program prints 180.
O++ and `-joff` print 100.

```lua
local ffi = require "ffi"
ffi.cdef "typedef struct { int *to; } T;"
local t, n, kept = ffi.new "T", 0, nil
for i = 1, 300 do
  local z = t.to
  if i % 3 == 0 then kept = z end
  n = n + (rawequal(z, kept) and 1 or 0)
end
print(n) --> 100
```

Another one, with a sum: 515, and 596 with `-joff`.

```lua
local ffi = require "ffi"
local p = ffi.new("int[16]") + 0
local keep, kept, n = {}, nil, 0
for i = 1, 300 do
  local z = keep[i % 5 + 1]
  n = n + (rawequal(z, kept) and 1 or 2)
  z = p + 1
  if i % 4 == 0 then kept = z end
  keep[i % 5 + 1] = z
end
print(n)
```

Both are right with any one of `-O-fold`, `-O-cse`, `-O-fwd` or `-O-loop`.

**Cause**, tried with a changed build. `IR_CNEWI`, which makes C data from a number or an address, counts as an ordinary instruction (`src/lj_ir.h`, line 124: "CSE is ok, not marked as A"). If the address does not change, the
loop optimizer takes it out of the loop, and all rounds share one object.

This seems to be on purpose, and the manual says that C data is unsuitable as table keys. But it also says that "the same value *may* be boxed in different cdata objects", so LuaJIT may answer that both ways are fine. It is a
question for the project more than a clear mistake.

**Fix**, if it is one: `AW` instead of `NW` for `CNEWI` in `lj_ir.h`, and `LJFOLD(CNEWI any any)` next to the rule for `CNEW` in `lj_opt_fold.c`. Neither is enough alone; with both, the programs above and two random ones are right.
It makes more objects, and what that costs was not measured properly.

Found by random programs (ffi, 1492919204 and 2923510768, with the same generator).

**Also seen, and gone:** LuaJIT crashed on what `tests/fuzz/ffi.py 920001001` made on 27 December 2026, but not on what the two versions of that day that are in git make. It may have been the lost address above.

## Blood: a list that grows past 32 MB is copied

Version: measured with 0.0.22. 0.0.23 still changes the setting, according to #6020. Linux with glibc.

**What happens.** With the first large block the runtime sets glibc's `M_MMAP_THRESHOLD` to 32 MB. Blocks up to that size are then in the heap, so a list that grows from 32 to 64 MB is copied, with both there at once. With glibc's own threshold, which adapts, `realloc` moves the pages. For LuaJIT's `array3d` benchmark: 54.4 ms and 98 MB as it is, 42.7 ms and 66 MB with glibc's.

**Way around it.** The runtime leaves the setting alone if `GLIBC_TUNABLES` is there: `opp_s_keep_malloc` in `native/sys.c`.

**Fix.** Leave glibc's threshold alone, or let a program say so. Fixed ones were worse here: with 1 MB, lists that come and go took 1.9 times as long. With glibc's, making and dropping lists of a million elements took 8 to 15% longer, so there is a price.

**Missing:** a short program in Blood. #6020 is about a program's own setting that is overwritten; the same change could solve both.

## Blood: code for Intel Macs doesn't compile in pieces

Version: 0.0.23.

**What happens.** What Blood makes for Intel Macs has references between its pieces that clang refuses.

**Way around it.** Join the pieces into one module first: `tests/cross.sh`.

**Missing:** a short program, clang's message, and the cause.

## Lua-Simple-XML-Parser: the list of a node's properties has no values

Version: `2c318f3` (2012, the newest on 26 December 2026), [Cluain/Lua-Simple-XML-Parser](https://github.com/Cluain/Lua-Simple-XML-Parser). Seen in LuaJIT.

**What happens.** Each entry of `node:properties()` should have a `name` and a `value`. The `value` is `nil`.

```lua
local xml = require("xmlSimple").newParser():ParseXmlText('<a x="1"/>')
local p = xml.a:properties()[1]
print(p.name, p.value, xml.a["@x"])  --> x  nil  1
```

**Cause.** `addProperty` in `xmlSimple.lua` stores the value as `self["@" .. name]` and then adds `{ name = name, value = self[name] }` to the list.

**Fix.** `value = value` there, which is also right for a property that is given twice.
