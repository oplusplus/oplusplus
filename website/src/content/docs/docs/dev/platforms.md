---
title: Windows and Intel Macs
description: How far O++ is on Windows and on Macs with Intel processors, how it is built for them, and what differs from Linux.
---

O++ makes machine code for x86-64 processors on Linux, Windows and Intel Macs. All three have [downloads](/docs/install/).

| System | State |
|---|---|
| **Linux** | the full test suite runs for every change |
| **Windows 10 or newer** | Lua's own tests and our benchmarks run on Windows Server 2025 for every change |
| **macOS 15 or newer, Intel** | the same, on macOS 15 |
| **FreeBSD, x86-64** | [experimental](#freebsd-experimental): tested by hand, no download |

The processor needs SSE4.2 and POPCNT, as on Linux. Nearly all since 2011 have them.

## Building

Blood has no compiler for Intel Macs, so Linux does the compiling for both. The other system only needs Clang, to link the result and to run the tests.

```sh
tests/cross.sh          # on Linux: writes out/cross
tests/port.sh ../lua    # on Windows (Git Bash) or the Mac: builds out/opp and tests it
```

## How the machine code differs

- **Windows passes values to C functions in other registers,** wants 32 bytes of the stack for them, and expects twelve more registers to stay as they were. Machine code follows Linux's rules inside and only changes over where it is entered and where it calls C.
- **Memory for machine code** comes from `VirtualAlloc` on Windows and `mmap` elsewhere. In both, a page can be written or run, never both at once.
- All of this is in `native/sys.c`, `Asm.modulo` and the start of `lua/jit.blood`.

## What is different on Windows

- **The download is only the command**, as on Macs. The C library hasn't been built for either yet, and both lack the last tuning step of the Linux build, which made O++ about 5% faster in a test under Wine.
- **C modules don't load.** They expect a `lua55.dll`, and the way O++ runs C code on its own stack is only written for Linux and macOS.
- **`io.popen` waits** until the command has ended before Lua can read from it. A command that is written to starts when the file closes.
- **No address space is reserved** at the start, because Windows counts it as memory in use. `--res` still reserves some.
- **`package.path`** only has the current folder. Standard Lua also looks next to the program.
- **Text files** work as in standard Lua: without `b` in the mode, lines end in `\r\n` in the file and in `\n` in Lua.
- **The last digits of `math.sin` and similar functions** can differ from Linux, as they come from the system's C library. Standard Lua has the same differences.

## FreeBSD (experimental)

O++ builds and runs on FreeBSD for x86-64 processors, with machine code, C modules and the FFI. The full test suite passed on FreeBSD 15.1 on 28 December 2026, once a few checks that expect Linux were adapted. It doesn't run there for every change, so this may break without anyone noticing.

This is possible thanks to [bellhyve](https://github.com/bellhyve), who ported Blood to FreeBSD and maintains [the fork](https://github.com/bellhyve/blood/tree/freebsd) and [its packages](https://github.com/bellhyve/blood-freebsd-port). The official Blood doesn't support FreeBSD yet. Please report problems with O++ to us, not there.

Install `blood` as [described there](https://github.com/bellhyve/blood-freebsd-port#install), then:

```sh
git clone https://github.com/lutvzn/oplusplus.git
cd oplusplus
mkdir -p out
BLOOD_TOOLCHAIN=local blood build cli --export-rt -o out/opp
```

`BLOOD_TOOLCHAIN=local` uses the Blood that is installed, as the fork can be a version behind the one that O++ asks for.

- **`jit.os` and `ffi.os`** are `BSD`, as in LuaJIT.
- **Not a number** is written `-nan` where standard Lua on FreeBSD writes `nan`.
- **Some tests expect Linux:** GNU tools, `/bin/bash`, and the wording of its messages.
- **OpenBSD and NetBSD** haven't been tried. Blood doesn't support them.
