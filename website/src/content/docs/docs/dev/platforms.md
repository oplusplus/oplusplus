---
title: Windows, Macs and ARM64
description: How far O++ is on Windows, Macs and ARM64 processors, how it is built for them, and what differs from Linux on x86-64.
---

O++ makes machine code for x86-64 and ARM64 processors, on Linux, Windows and Macs. The [downloads](/docs/install/) are for x86-64 so far.

| System | State |
|---|---|
| **Linux** | the full test suite runs for every change |
| **Windows 10 or newer** | Lua's own tests and our benchmarks run on Windows Server 2025 for every change |
| **macOS 15 or newer, Intel** | the same, on macOS 15 |
| **Linux, ARM64** | the full test suite runs for every change to the code, on Ubuntu 24.04 |
| **Windows 11, ARM64** | Lua's own tests, the FFI and random programs run for every change to the code |
| **macOS 15, Apple's processors** | the same |

An x86-64 processor needs SSE4.2 and POPCNT, which nearly all since 2011 have. On ARM64, any 64-bit processor will do.

## Building

On ARM64, Linux and Macs build O++ [as usual](/docs/install/#build-from-source). Blood has no compiler for Intel Macs or for Windows on ARM64, so Linux does the compiling for those and for Windows. The other system only needs Clang, to link the result and to run the tests.

```sh
tests/cross.sh          # on Linux: writes out/cross, for x86-64
tests/cross.sh arm64    # the same for ARM64
tests/port.sh ../lua    # on Windows (Git Bash) or the Mac: builds out/opp and tests it
```

## How the machine code differs

- **Windows passes values to C functions in other registers,** wants 32 bytes of the stack for them, and expects twelve more registers to stay as they were. Machine code follows Linux's rules inside and only changes over where it is entered and where it calls C.
- **Memory for machine code** comes from `VirtualAlloc` on Windows and `mmap` elsewhere. In both, a page can be written or run, never both at once.
- All of this is in `native/sys.c`, `Asm.modulo` and the start of `lua/jit.blood`.

## ARM64

The compilers are written once, in terms of a small set of operations. `lua/asm.blood` writes them as x86-64 instructions and `lua/arm.blood` as ARM64 ones. `tests/encode.sh` compares each of those with what Clang makes of the same line of text.

- **Comparisons are the main difference.** The two processors set their flags in different ways, so the assembler remembers what set them last and picks the condition from that. Where it can't know, the code is thrown away and interpreted.
- **New machine code** has to be cleared from the instruction cache before it runs.
- **`nan`** is written without a sign, where x86-64 mostly writes `-nan`. Standard Lua does the same.
- **C's `char`** has no sign on ARM64 Linux, so the FFI's `char` hasn't either, as in LuaJIT.

## What is different on Windows

- **The download is only the command**, as on Macs. The C library hasn't been built for either yet, and both lack the last tuning step of the Linux build, which made O++ about 5% faster in a test under Wine.
- **C modules don't load.** They expect a `lua55.dll`, and the way O++ runs C code on its own stack is only written for Linux and macOS.
- **`io.popen` waits** until the command has ended before Lua can read from it. A command that is written to starts when the file closes.
- **No address space is reserved** at the start, because Windows counts it as memory in use. `--res` still reserves some.
- **`package.path`** only has the current folder. Standard Lua also looks next to the program.
- **Text files** work as in standard Lua: without `b` in the mode, lines end in `\r\n` in the file and in `\n` in Lua.
- **The last digits of `math.sin` and similar functions** can differ from Linux, as they come from the system's C library. Standard Lua has the same differences.
