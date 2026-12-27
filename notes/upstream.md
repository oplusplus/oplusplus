# For other projects

Problems found in software that O++ builds on or is compared with, kept so that they can be reported, or fixed, later. Nobody has written to these projects about them yet, unless an entry says so.

An entry needs: the version, what happens and what should, the shortest program that shows it, numbers, what is known of the cause and what is a guess, and a fix or a way around it. Search the project's issues first, closed ones too, and add to one that is there instead of opening another. Try it again with the newest version before reporting. Someone reads the text before it is sent.

| Project | Problem | State |
|---|---|---|
| LuaJIT | [Tables filled from several results get a chain of traces](#luajit-tables-filled-from-several-results-get-a-chain-of-traces) | probably [#606](https://github.com/LuaJIT/LuaJIT/issues/606), open; a comment could add to it |
| LuaJIT | [Large `uint64_t` numbers can become the wrong float](#luajit-large-uint64_t-numbers-can-become-the-wrong-float) | not reported; no issue found |
| LuaJIT | [Compiled code says that two C data objects are not the same](#luajit-compiled-code-says-that-two-c-data-objects-are-not-the-same) | not reported; issues not searched yet |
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

## LuaJIT: compiled code says that two C data objects are not the same

Version: `b82d612f`, x86-64 Linux. Not tried with a newer one.

**What happens.** The program prints 515, and 596 with `-joff`. O++ prints 596.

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

**Cause.** Not known. It is right with any one of `-O-fold`, `-O-cse`, `-O-fwd` or `-O-loop`, and wrong with `-O-dce`, `-O-dse`, `-O-narrow`, `-O-abc`, `-O-sink` or `-O-fuse`. A guess: two `p + 1` become one instruction, so what are two objects count as one.

**Also seen**, not made shorter: LuaJIT crashes on the program that `tests/fuzz/ffi.py 920001001` makes (with the generator of 27 December 2026). With the generator as it is since the strings of C data were added to it (same day), it also crashes each time on 1920624357 and 1920624631, and not with `-joff`.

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
